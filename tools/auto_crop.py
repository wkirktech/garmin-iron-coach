"""Find the person in each wide (crop-box) clip and tighten its crop box around them.

python tools/auto_crop.py --dir <videos> [--id <video id>] [--write] [--sheet out.png]
  Background per clip: frames from the 2 minutes around the clip that show the same camera shot
  (the edges of the frame match), median'd so the moving person disappears. The clip's frames are
  diffed against it; the person's box is the union over the clip, padded, made 4:3 (the watch's
  240x180), and clamped to the frame.
  Without --write it only prints the boxes; --write updates the crop boxes in moves_local.py.
  --json saves the boxes for tools/crop_review.py (check + fix them by hand, no tokens).
  --sheet saves a before/after picture (old box red, new box green) to check in one look.
Uses the MediaPipe pose model in tools/models/ when present (python -m pip install mediapipe; model:
  storage.googleapis.com/mediapipe-models/pose_landmarker/pose_landmarker_lite/float16/latest/pose_landmarker_lite.task),
  else the background method. Needs ffmpeg + numpy + Pillow.
"""
import argparse, glob, os, re, subprocess, sys
import numpy as np
from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import moves_local

SW, SH = 320, 180          # analysis size (16:9 video)
ASPECT = 240 / 180         # watch clip w/h
PAD = 0.06                 # padding around the person, fraction of frame


def frames(path, a, b, n):
    """n grayscale frames between a and b seconds at SWxSH, as float arrays."""
    out = []
    for t in np.linspace(a, b, n):
        raw = subprocess.run(["ffmpeg", "-v", "error", "-ss", f"{t:.2f}", "-i", path, "-frames:v", "1",
                              "-vf", f"scale={SW}:{SH},format=gray", "-f", "rawvideo", "-"],
                             capture_output=True).stdout
        if len(raw) == SW * SH:
            out.append(np.frombuffer(raw, np.uint8).reshape(SH, SW).astype(np.float32))
    return out


def duration(path):
    r = subprocess.run(["ffprobe", "-v", "error", "-show_entries", "format=duration", "-of", "csv=p=0", path],
                       capture_output=True, text=True)
    return float(r.stdout.strip())


def edge_mask():
    m = np.zeros((SH, SW), bool)
    m[: SH // 8, :] = True                 # thin top strip (wall / ceiling)
    m[:, : SW // 10] = True                # left and right edges
    m[:, -SW // 10:] = True
    return m


EDGE = edge_mask()


def shot_background(path, a, b, ref, dur):
    """Median of the nearby frames that best match ref's shot (edge pixels), so the person drops out."""
    cands = frames(path, max(1, a - 120), min(dur - 1, b + 120), 48)
    scored = sorted(((np.abs(f - ref)[EDGE].mean(), k) for k, f in enumerate(cands)))
    same = [cands[k] for d, k in scored[:12] if d < 14]
    return (np.median(np.stack(same), axis=0) if len(same) >= 6 else None), len(same)


MODEL = os.path.join(HERE, "models", "pose_landmarker_lite.task")
PW, PH = 640, 360          # pose detection size
_pose = None


def dims(path):
    r = subprocess.run(["ffprobe", "-v", "error", "-select_streams", "v", "-show_entries", "stream=width,height",
                        "-of", "csv=p=0", path], capture_output=True, text=True)
    return tuple(map(int, r.stdout.strip().split(",")[:2]))


def pose_box(path, a, b, n=8):
    """(x, y, w, h) fractions around every body landmark the pose model sees across n frames, or None."""
    global _pose
    import mediapipe as mp
    from mediapipe.tasks.python import BaseOptions, vision
    if _pose is None:
        _pose = vision.PoseLandmarker.create_from_options(vision.PoseLandmarkerOptions(
            base_options=BaseOptions(model_asset_path=MODEL), min_pose_detection_confidence=0.3))
    xs, ys = [], []
    vw, vh = dims(path)
    pw, ph = (PW, PH) if vw >= vh else (PH, PW)   # keep the video's shape
    for t in np.linspace(a, b, n):
        raw = subprocess.run(["ffmpeg", "-v", "error", "-ss", f"{t:.2f}", "-i", path, "-frames:v", "1",
                              "-vf", f"scale={pw}:{ph}", "-f", "rawvideo", "-pix_fmt", "rgb24", "-"],
                             capture_output=True).stdout
        if len(raw) != pw * ph * 3:
            continue
        img = mp.Image(image_format=mp.ImageFormat.SRGB, data=np.frombuffer(raw, np.uint8).reshape(ph, pw, 3).copy())
        res = _pose.detect(img)
        for lms in res.pose_landmarks:
            for lm in lms:
                if (lm.visibility or 0) > 0.3 and -0.1 < lm.x < 1.1 and -0.1 < lm.y < 1.1:
                    xs.append(lm.x); ys.append(lm.y)
    if len(xs) < 10:
        return None
    x0, x1, y0, y1 = min(xs), max(xs), min(ys), max(ys)
    y0 -= 0.06                    # landmarks stop at the eyes: room for the top of the head
    return x0, y0, x1 - x0, y1 - y0


def person_box(bg, clip):
    """(x, y, w, h) fractions of the moving/different region over the clip's frames."""
    mask = np.zeros((SH, SW), bool)
    for f in clip:
        mask |= np.abs(f - bg) > 28
    # drop speckle: keep rows/cols with enough hits
    cols = np.where(mask.sum(0) >= 3)[0]
    rows = np.where(mask.sum(1) >= 3)[0]
    if len(cols) < 5 or len(rows) < 5:
        return None
    x0, x1 = np.percentile(cols, [2, 98])
    y0, y1 = np.percentile(rows, [2, 98])
    return x0 / SW, y0 / SH, (x1 - x0) / SW, (y1 - y0) / SH


def fit_box(b, fw=16, fh=9, aspect=ASPECT):
    """Pad, make the box `aspect` (w/h) in real pixels of an fw:fh frame, clamp.
    Wide videos get a 4:3 wide box; tall videos a 3:4 tall box (aspect 0.75)."""
    x, y, w, h = b
    x, y, w, h = x - PAD, y - PAD, w + 2 * PAD, h + 2 * PAD
    pw, ph = w * fw, h * fh              # box in aspect units
    if pw / ph < aspect:                 # too tall: widen
        nw = ph * aspect / fw
        x -= (nw - w) / 2
        w = nw
    else:                                # too wide: heighten
        nh = pw / aspect / fh
        y -= (nh - h) / 2
        h = nh
    if h > 1:                            # can't be taller than the frame: shrink both
        w, h = w / h, 1.0
        y = 0
    if w > 1:                            # or wider
        h, w = h / w, 1.0
        x = 0
    w = min(w, 1.0)
    x = min(max(x, 0), 1 - w)
    y = min(max(y, 0), 1 - h)
    return tuple(round(float(v), 3) for v in (x, y, w, h))


def draw(clip, old, nb):
    im = Image.fromarray(np.min(np.stack(clip), axis=0).astype(np.uint8)).convert("RGB")
    dr = ImageDraw.Draw(im)
    for box, col in ((old, "red"), (nb, "lime")):
        x, y, w, h = box
        dr.rectangle([x * SW, y * SH, (x + w) * SW - 1, (y + h) * SH - 1], outline=col, width=2)
    return im


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--dir", action="append", required=True)
    ap.add_argument("--id", help="only this video id")
    ap.add_argument("--write", action="store_true")
    ap.add_argument("--sheet")
    ap.add_argument("--json", help="save the boxes here (crop_review.py starts from them)")
    a = ap.parse_args()
    rows = [(i, r) for i, r in enumerate(moves_local.MOVES) if len(r) >= 6 and r[1] and (not a.id or r[1] == a.id)]
    vids = {}
    for _, r in rows:
        if r[1] not in vids:
            hits = [p for d in a.dir for p in glob.glob(os.path.join(d, "**", f"*{r[1]}*.mp4"), recursive=True)]
            vids[r[1]] = hits[0] if hits else None
    durs = {vid: duration(p) for vid, p in vids.items() if p}
    new, thumbs = {}, []
    for i, r in rows:
        path = vids[r[1]]
        if not path:
            print(f"#{i} {r[0]}: video not found"); continue
        clip = frames(path, r[2], r[3], 6)
        if os.path.exists(MODEL):
            pb = pose_box(path, r[2], r[3])
            if pb:
                vw, vh = dims(path)
                nb = fit_box(pb) if vw >= vh else fit_box(pb, 9, 16, 0.75)
                new[i] = nb
                print(f"#{i} {r[0]}: {r[5]} -> {nb} (pose)")
                if a.sheet:
                    thumbs.append(draw(clip, r[5], nb))
                continue
        bg, n = shot_background(path, r[2], r[3], clip[len(clip) // 2], durs[r[1]])
        if bg is None:
            print(f"#{i} {r[0]}: only {n} same-shot frames, kept"); continue
        pb = person_box(bg, clip)
        if not pb:
            print(f"#{i} {r[0]}: no person found, kept"); continue
        nb = fit_box(pb)
        new[i] = nb
        print(f"#{i} {r[0]}: {r[5]} -> {nb}")
        if a.sheet:
            thumbs.append(draw(clip, r[5], nb))
    if a.sheet and thumbs:
        cols = 5
        sheet = Image.new("RGB", (cols * SW, ((len(thumbs) + cols - 1) // cols) * SH))
        for k, t in enumerate(thumbs):
            sheet.paste(t, ((k % cols) * SW, (k // cols) * SH))
        sheet.save(a.sheet)
        print("sheet:", a.sheet)
    if a.json:
        import json
        json.dump({str(i): b for i, b in new.items()}, open(a.json, "w"), indent=1)
        print("json:", a.json)
    if a.write and new:
        src = open(moves_local.__file__, encoding="utf-8").read().split("\n")
        # rows are one per line in MOVES order: find each row's line by its "# <index>" comment
        for i, nb in new.items():
            for k, line in enumerate(src):
                if re.search(rf"#\s*{i}\s*$", line):
                    src[k] = re.sub(r"\([\d.]+, [\d.]+, [\d.]+, [\d.]+\)", str(nb), line)
                    break
        open(moves_local.__file__, "w", encoding="utf-8").write("\n".join(src))
        print(f"wrote {len(new)} boxes to moves_local.py")


if __name__ == "__main__":
    main()
