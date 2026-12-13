"""Build the watch animation frames and launcher icon.

    python tools/make_media.py --dir "C:/Users/you/Videos/Reels" --dir "C:/Users/you/Videos/Yoga"
    python tools/make_media.py                                                # drawn placeholder cards

The moves and seconds to cut come from tools/moves_local.py (your private list, git-ignored),
or tools/moves_example.py (placeholders only) when there is no local list. Each video is found
by its ID anywhere under a --dir (the file name just has to contain the ID).
A move whose video is missing gets a placeholder card instead.

Writes resources-media/ (bitmaps + XML) and source-media/Media.mc (frame lookup).
Both are git-ignored: the videos belong to their creators, so frames cut from them
never go into the public repo.
"""
import argparse
import glob
import os
import shutil
import subprocess
import tempfile

from PIL import Image, ImageDraw, ImageFont

from moves_example import MOVES as EXAMPLE
try:
    from moves_local import MOVES      # your sources, never committed
except ImportError:
    MOVES = EXAMPLE


def check_lists():
    """The private and public lists must match move for move: Program.mc points at moves by
    position, so a move added to one list only shifts every clip after it (or breaks the
    public placeholder build)."""
    bad = []
    for i in range(max(len(MOVES), len(EXAMPLE))):
        a = MOVES[i][0] if i < len(MOVES) else "(missing)"
        b = EXAMPLE[i][0] if i < len(EXAMPLE) else "(missing)"
        if a != b or (i < len(MOVES) and i < len(EXAMPLE) and len(MOVES[i]) != len(EXAMPLE[i])):
            bad.append(f"  #{i}: moves_local '{a}' vs moves_example '{b}'")
    for i, row in enumerate(MOVES):
        if len(row) not in (5, 6):
            bad.append(f"  #{i} '{row[0]}': needs 5 values (or 6 with a crop box), has {len(row)}")
    if bad:
        raise SystemExit("moves_local.py and moves_example.py are out of step:\n" + "\n".join(bad)
                         + "\nAdd new moves at the END of both lists, same name, same order.")

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
RES = os.path.join(ROOT, "resources-media")
SRC = os.path.join(ROOT, "source-media")
FRAMES = 4                 # 6 made an 18 MB app; 4 keeps it ~13 MB (the yoga clips use 4 and look good)
QUALITY = 80              # jpg quality of the frames (the compiler repacks them; app size follows frame count, not this)
W, H = 180, 240            # fits inside the 390 px round screen with text above and below
WIDE_W, WIDE_H, WIDE_FRAMES = 240, 180, 4   # moves with a crop box (yoga, wide videos)
ICON_MOVE = 0              # launcher icon comes from this move's last frame


def font(size):
    for name in ("arialbd.ttf", "DejaVuSans-Bold.ttf"):
        try:
            return ImageFont.truetype(name, size)
        except OSError:
            pass
    return ImageFont.load_default()


def placeholder(text, path, W=W, H=H):
    im = Image.new("RGB", (W, H), (20, 24, 32))
    d = ImageDraw.Draw(im)
    d.rounded_rectangle([4, 4, W - 5, H - 5], 18, outline=(90, 200, 120), width=3)
    f = font(22)
    lines, cur = [], ""
    for w in text.split():
        if d.textlength((cur + " " + w).strip(), font=f) > W - 24:
            lines.append(cur)
            cur = w
        else:
            cur = (cur + " " + w).strip()
    lines.append(cur)
    y = H // 2 - len(lines) * 14
    for ln in lines:
        d.text(((W - d.textlength(ln, font=f)) / 2, y), ln, fill=(230, 230, 230), font=f)
        y += 28
    im.save(path)


def icon(src, path):
    """60x60 launcher icon: a square crop of a frame, or a drawn barbell."""
    if src:
        im = Image.open(src).convert("RGB")
        s = min(im.size)
        im = im.crop(((im.width - s) // 2, 0, (im.width + s) // 2, s)).resize((60, 60), Image.LANCZOS)
    else:
        im = Image.new("RGB", (60, 60), (20, 24, 32))
        d = ImageDraw.Draw(im)
        d.rectangle([8, 28, 52, 32], fill=(220, 220, 220))
        for x in (10, 44):
            d.rectangle([x, 16, x + 6, 44], fill=(90, 200, 120))
    im.save(path)


def crop_filter(path, frac):
    """3:4 crop: full width of a tall video placed by frac (0 top, 1 bottom), or full height
    of a wide video placed by frac (0 left, 0.5 center, 1 right)."""
    out = subprocess.check_output(["ffprobe", "-v", "error", "-select_streams", "v",
                                   "-show_entries", "stream=width,height", "-of", "csv=p=0", path])
    w, h = map(int, out.decode().strip().split(",")[:2])
    if h * 3 >= w * 4:
        ch = w * 4 // 3
        return f"crop={w}:{ch}:0:{int((h - ch) * frac)}"
    cw = h * 3 // 4
    return f"crop={cw}:{h}:{int((w - cw) * frac)}:0"


def cut(path, a, b, yfrac, tmp, m, box=None):
    """Frames from a to b seconds. box = (x, y, w, h) fractions: wide crop, fewer frames."""
    if box:
        vw, vh = map(int, subprocess.check_output(["ffprobe", "-v", "error", "-select_streams", "v",
            "-show_entries", "stream=width,height", "-of", "csv=p=0", path]).decode().strip().split(",")[:2])
        x, y, w, h = box
        c = f"crop={int(vw * w)}:{int(vh * h)}:{int(vw * x)}:{int(vh * y)}"
        if vw * w < vh * h:   # tall box (zoomed-in portrait video): normal tall frames
            W, H, n = globals()["W"], globals()["H"], FRAMES
        else:
            W, H, n = WIDE_W, WIDE_H, WIDE_FRAMES
    else:
        c, W, H, n = crop_filter(path, yfrac), globals()["W"], globals()["H"], FRAMES
    out = []
    for f in range(n):
        t = a + (b - a) * f / (n - 1)
        p = os.path.join(tmp, f"it_{m}_{f}.png")
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-ss", f"{t:.2f}", "-i", path,
                        "-frames:v", "1", "-vf", f"{c},scale={W}:{H}:flags=lanczos", p], check=True)
        out.append(p)
    return out


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--dir", action="append", default=[], help="folder with your videos (searched recursively; repeat for more)")
    a = ap.parse_args()
    check_lists()
    videos = [v for d in a.dir for v in glob.glob(os.path.join(d, "**", "*.mp4"), recursive=True)]

    for d in (RES, SRC):
        shutil.rmtree(d, ignore_errors=True)
    os.makedirs(os.path.join(RES, "drawables"))
    os.makedirs(SRC)

    found = 0
    with tempfile.TemporaryDirectory() as tmp:
        frames = []
        for m, row in enumerate(MOVES):
            name, vid, start, end, yfrac = row[:5]
            box = row[5] if len(row) > 5 else None
            match = [v for v in videos if vid and vid in os.path.basename(v)]
            if match:
                frames.append(cut(match[0], start, end, yfrac, tmp, m, box))
                found += 1
            else:
                p = os.path.join(tmp, f"it_{m}_0.png")
                tall = box and box[2] * 16 < box[3] * 9   # example lists have no video: guess from the box
                placeholder(name, p, *((WIDE_W, WIDE_H) if box and not tall else (W, H)))
                frames.append([p])
        xml, rows = ["<drawables>"], []
        for m, row in enumerate(frames):
            ids = []
            for f, p in enumerate(row):
                fn = f"it_{m}_{f}.jpg"
                Image.open(p).convert("RGB").save(os.path.join(RES, "drawables", fn), quality=QUALITY)
                xml.append(f'    <bitmap id="It{m}_{f}" filename="{fn}" packingFormat="jpg" />')
                ids.append(f"Rez.Drawables.It{m}_{f}")
            rows.append("[" + ", ".join(ids) + "]")
        icon(frames[ICON_MOVE][-1] if len(frames[ICON_MOVE]) > 1 else None,
             os.path.join(RES, "drawables", "launcher_icon.png"))
        xml.append('    <bitmap id="LauncherIcon" filename="launcher_icon.png" />')
        xml.append("</drawables>")
        with open(os.path.join(RES, "drawables", "drawables.xml"), "w") as fh:
            fh.write("\n".join(xml) + "\n")

    with open(os.path.join(SRC, "Media.mc"), "w") as fh:
        fh.write("// Generated by tools/make_media.py. Do not edit.\n"
                 "import Toybox.Lang;\nimport Toybox.WatchUi;\n\n"
                 "module Media {\n"
                 f"    const COUNT = {len(MOVES)};\n"
                 "    function frames(m as Number) as Array<ResourceId> {\n"
                 "        var all = [\n            " + ",\n            ".join(rows) + "\n        ];\n"
                 "        return all[m] as Array<ResourceId>;\n    }\n}\n")
    n = sum(len(r) for r in frames)
    print(f"{len(MOVES)} moves, {found} from video, {n} frames -> resources-media/, source-media/Media.mc")


if __name__ == "__main__":
    main()
