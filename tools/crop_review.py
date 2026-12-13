"""Check and fix the crop box of every wide (yoga) clip by hand, then save to moves_local.py.

python tools/crop_review.py --dir <videos> [--auto tools/auto_boxes.json] [--id <video id>]
  The picture overlays 4 frames from the clip (darkest pixel wins), so you see every position
  the person takes. Green = the box that will be used (watch shape, 4:3).
  Left-drag: draw a new box     Right-drag: move it     Wheel: bigger / smaller
  Enter or Right arrow: next    Left arrow: back
  A: auto box    O: original box    S: save to moves_local.py    Esc: quit (asks to save)
Then run tools/build_install.py to rebuild the clips and copy the app to the watch.
"""
import argparse, glob, json, os, re, subprocess, sys, tkinter as tk
from tkinter import messagebox
import numpy as np
from PIL import Image, ImageTk

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import moves_local

CW, CH = 960, 540
ASPECT = 4 / 3   # box w/h in pixels


def overlay(path, a, b):
    fr = []
    for t in np.linspace(a, b, 4):
        raw = subprocess.run(["ffmpeg", "-v", "error", "-ss", f"{t:.2f}", "-i", path, "-frames:v", "1",
                              "-vf", f"scale={CW}:{CH}", "-f", "rawvideo", "-pix_fmt", "rgb24", "-"],
                             capture_output=True).stdout
        if len(raw) == CW * CH * 3:
            fr.append(np.frombuffer(raw, np.uint8).reshape(CH, CW, 3))
    return Image.fromarray(np.min(np.stack(fr), axis=0)) if fr else Image.new("RGB", (CW, CH))


class Review:
    def __init__(self, rows, vids, auto):
        self.rows, self.vids, self.auto = rows, vids, auto
        self.boxes = {i: list(r[5]) for i, r in rows}
        for i in self.boxes:
            if str(i) in auto:
                self.boxes[i] = list(auto[str(i)])
        self.k, self.cache, self.changed = 0, {}, False
        self.root = tk.Tk()
        self.cv = tk.Canvas(self.root, width=CW, height=CH, highlightthickness=0)
        self.cv.pack()
        self.info = tk.Label(self.root, font=("Segoe UI", 11), anchor="w", justify="left")
        self.info.pack(fill="x")
        for ev, fn in (("<ButtonPress-1>", self.down), ("<B1-Motion>", self.drag),
                       ("<ButtonPress-3>", self.mdown), ("<B3-Motion>", self.mdrag),
                       ("<MouseWheel>", self.wheel)):
            self.cv.bind(ev, fn)
        for key, fn in (("<Return>", lambda e: self.go(1)), ("<Right>", lambda e: self.go(1)),
                        ("<Left>", lambda e: self.go(-1)), ("a", self.use_auto), ("o", self.use_orig),
                        ("s", lambda e: self.save()), ("<Escape>", self.quit)):
            self.root.bind(key, fn)
        self.root.protocol("WM_DELETE_WINDOW", self.quit)
        self.show()
        self.root.mainloop()

    # ---- drawing ----
    def cur(self):
        return self.rows[self.k]

    def show(self):
        i, r = self.cur()
        if i not in self.cache:
            self.info.config(text="loading frames...")
            self.root.update()
            self.cache[i] = ImageTk.PhotoImage(overlay(self.vids[r[1]], r[2], r[3]))
        self.cv.delete("all")
        self.cv.create_image(0, 0, image=self.cache[i], anchor="nw")
        x, y, w, h = self.boxes[i]
        self.cv.create_rectangle(x * CW, y * CH, (x + w) * CW, (y + h) * CH, outline="#00ff66", width=3)
        self.info.config(text=f"#{i} {r[0]}   ({self.k + 1}/{len(self.rows)})   box {tuple(round(v, 3) for v in self.boxes[i])}\n"
                              "Left-drag new box · Right-drag move · Wheel resize · Enter/→ next · ← back · A auto · O original · S save · Esc quit")

    def set_px(self, x, y, w):
        """Box from pixel x, y, width (height follows the 4:3 shape), kept inside the frame."""
        w = max(40, min(w, CW, CH * ASPECT))
        h = w / ASPECT
        x = min(max(x, 0), CW - w)
        y = min(max(y, 0), CH - h)
        self.boxes[self.cur()[0]] = [round(x / CW, 3), round(y / CH, 3), round(w / CW, 3), round(h / CH, 3)]
        self.changed = True
        self.show()

    # ---- mouse ----
    def down(self, e):
        self.p0 = (e.x, e.y)

    def drag(self, e):
        x0, y0 = self.p0
        w = max(abs(e.x - x0), abs(e.y - y0) * ASPECT)
        self.set_px(x0 if e.x >= x0 else x0 - w, y0 if e.y >= y0 else y0 - w / ASPECT, w)

    def mdown(self, e):
        self.m0 = (e.x, e.y, list(self.boxes[self.cur()[0]]))

    def mdrag(self, e):
        x, y, w, h = self.m0[2]
        self.set_px(x * CW + e.x - self.m0[0], y * CH + e.y - self.m0[1], w * CW)

    def wheel(self, e):
        x, y, w, h = self.boxes[self.cur()[0]]
        cx, cy = (x + w / 2) * CW, (y + h / 2) * CH
        nw = w * CW * (1.05 if e.delta > 0 else 1 / 1.05)
        self.set_px(cx - nw / 2, cy - nw / ASPECT / 2, nw)

    # ---- keys ----
    def go(self, d):
        self.k = (self.k + d) % len(self.rows)
        self.show()

    def use_auto(self, e=None):
        i = self.cur()[0]
        if str(i) in self.auto:
            self.boxes[i] = list(self.auto[str(i)]); self.changed = True; self.show()

    def use_orig(self, e=None):
        i, r = self.cur()
        self.boxes[i] = list(r[5]); self.changed = True; self.show()

    def save(self):
        src = open(moves_local.__file__, encoding="utf-8").read().split("\n")
        n = 0
        for i, b in self.boxes.items():
            for k, line in enumerate(src):
                if re.search(rf"#\s*{i}\s*$", line):
                    src[k] = re.sub(r"\([\d.]+, [\d.]+, [\d.]+, [\d.]+\)", "(" + ", ".join(str(v) for v in b) + ")", line)
                    n += 1
                    break
        open(moves_local.__file__, "w", encoding="utf-8").write("\n".join(src))
        self.changed = False
        self.info.config(text=f"saved {n} boxes to moves_local.py. Next: python tools/build_install.py")

    def quit(self, e=None):
        if self.changed and messagebox.askyesno("Crop review", "Save the boxes to moves_local.py?"):
            self.save()
        self.root.destroy()


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--dir", action="append", required=True)
    ap.add_argument("--auto", default=os.path.join(HERE, "auto_boxes.json"))
    ap.add_argument("--id")
    a = ap.parse_args()
    rows = [(i, r) for i, r in enumerate(moves_local.MOVES) if len(r) >= 6 and r[1] and (not a.id or r[1] == a.id)]
    vids = {}
    for _, r in rows:
        hits = [p for d in a.dir for p in glob.glob(os.path.join(d, "**", f"*{r[1]}*.mp4"), recursive=True)]
        vids[r[1]] = hits[0] if hits else None
    rows = [(i, r) for i, r in rows if vids[r[1]]]
    auto = json.load(open(a.auto)) if os.path.exists(a.auto) else {}
    Review(rows, vids, auto)


if __name__ == "__main__":
    main()
