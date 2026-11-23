# faces.py: the skybox's six Roblox faces from art/blender/skybox.py's renders (EL 842, Lane B 2026-11-23).
# Each side face is its plain sky with the clouds kept away from its edges (a soft fade to the face's sides and
# top), so faces meet on plain sky only: the plain sky depends on height alone, so the cube has no seam whichever way
# Roblox orders, turns or mirrors its faces. Up and down are the plain sky.
# Plain python3 with numpy and PIL. -> art/export/sky/<Day|Night>_<Bk|Dn|Ft|Lf|Rt|Up>.png, preview art/preview/sky.png
import os

import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
ART = os.path.dirname(HERE)
RAW = os.path.join(HERE, "raw")
OUT = os.path.join(ART, "export", "sky")
SIDES = {"Ft": "py", "Rt": "px", "Bk": "ny", "Lf": "nx"}


def load(name):
    return np.asarray(Image.open(os.path.join(RAW, name)).convert("RGB")).astype(np.float32)


def smooth(e0, e1, x):
    t = np.clip((x - e0) / (e1 - e0), 0, 1)
    return t * t * (3 - 2 * t)


os.makedirs(OUT, exist_ok=True)
strip = []
for kind in ("day", "night", "cloudy"):
    row = []
    for rb, face in SIDES.items():
        plain, cloudy = load("%s_plain_%s.png" % (kind, face)), load("%s_clouds_%s.png" % (kind, face))
        n = plain.shape[0]
        u = (np.arange(n) + 0.5) / n
        side = smooth(0.03, 0.2, np.minimum(u, 1 - u))[None, :]
        top = smooth(0.04, 0.3, u)[:, None]  # rows from the top: none at the top edge
        m = (side * top)[:, :, None]
        img = plain + (cloudy - plain) * m
        Image.fromarray(np.clip(img, 0, 255).astype(np.uint8)).save(os.path.join(OUT, "%s_%s.png" % (kind.title(), rb)))
        row.append(img)
    for rb, face in (("Up", "up"), ("Dn", "dn")):
        Image.fromarray(load("%s_plain_%s.png" % (kind, face)).astype(np.uint8)).save(
            os.path.join(OUT, "%s_%s.png" % (kind.title(), rb)))
    strip.append(np.concatenate(row, axis=1))
prev = np.concatenate(strip, axis=0)
im = Image.fromarray(np.clip(prev, 0, 255).astype(np.uint8))
im.thumbnail((2048, 1024))
os.makedirs(os.path.join(ART, "preview"), exist_ok=True)
im.save(os.path.join(ART, "preview", "sky.png"))
print("faces: %d files in %s" % (len(os.listdir(OUT)), OUT))
