# cursor.py: Capeline's mouse cursors (gaps129, nate: "customize the cursor on capeline. dont use default").
# A comic arrow in the game's gold with a thick ink outline, a cream highlight and a hard drop shadow, and its
# hover look over anything you can press (cream-hot arrow over a little gold burst) and its press look. Roblox
# draws a custom MouseIcon centred on the mouse, so the arrow's tip sits at the image's centre. Drawn at 8x and
# shrunk for clean edges at Roblox's 64 px.
# Run: python3 art/ui/cursor.py  -> art/export/ui/Cursor.png, CursorHover.png, CursorPress.png and
#      art/preview/cursor.png (the three on light and dark city backdrops, at 1x and 3x)
import math
import os

from PIL import Image, ImageDraw, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "export", "ui")
PREVIEW = os.path.join(ROOT, "preview", "cursor.png")
S = 8  # supersampling
SIZE = 64
INK = (17, 17, 17, 255)
GOLD = (255, 210, 60, 255)
GOLD_DARK = (214, 150, 20, 255)
CREAM = (255, 247, 224, 255)
RED = (232, 64, 52, 255)


def arrow(scale=1.0):
    """The arrow's outline (image pixels, tip at the origin): a comic pointer with a short tail."""
    pts = [(0, 0), (0, 21), (5.2, 16.4), (9.0, 25.0), (13.2, 23.2), (9.6, 14.8), (16.4, 14.8)]
    return [(x * scale, y * scale) for x, y in pts]


def poly(d, pts, off, k, fill):
    d.polygon([((x + off[0]) * k, (y + off[1]) * k) for x, y in pts], fill=fill)


def grow(pts, r):
    """The outline pushed out by r (each vertex along its corner's bisector)."""
    n = len(pts)
    cx = sum(p[0] for p in pts) / n
    cy = sum(p[1] for p in pts) / n
    out = []
    for i in range(n):
        p0, p1, p2 = pts[i - 1], pts[i], pts[(i + 1) % n]
        e1 = (p1[0] - p0[0], p1[1] - p0[1])
        e2 = (p2[0] - p1[0], p2[1] - p1[1])
        def nrm(e):
            l = math.hypot(*e) or 1
            return (e[1] / l, -e[0] / l)
        a, b = nrm(e1), nrm(e2)
        # pick the outward side (away from the centre)
        m = (a[0] + b[0], a[1] + b[1])
        ml = math.hypot(*m) or 1
        m = (m[0] / ml, m[1] / ml)
        if (p1[0] + m[0] - cx) ** 2 + (p1[1] + m[1] - cy) ** 2 < (p1[0] - cx) ** 2 + (p1[1] - cy) ** 2:
            m = (-m[0], -m[1])
        cosh = max(0.35, (1 + a[0] * b[0] + a[1] * b[1]) / 2) ** 0.5
        out.append((p1[0] + m[0] * r / cosh, p1[1] + m[1] * r / cosh))
    return out


def burst(d, c, r_out, r_in, n, k, fill, rot=0.0):
    pts = []
    for i in range(n * 2):
        a = rot + i * math.pi / n
        r = r_out if i % 2 == 0 else r_in
        pts.append(((c[0] + math.cos(a) * r) * k, (c[1] + math.sin(a) * r) * k))
    d.polygon(pts, fill=fill)


def draw(kind):
    k = S
    im = Image.new("RGBA", (SIZE * k, SIZE * k), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    tip = (SIZE / 2, SIZE / 2)
    sc = 0.94 if kind == "press" else 1.02
    a = arrow(sc)
    if kind == "hover":
        # a gold comic burst behind the tip: "you can press this"
        burst(d, (tip[0] + 1, tip[1] + 1), 9.5, 5.0, 8, k, INK, rot=0.2)
        burst(d, (tip[0] + 1, tip[1] + 1), 7.6, 3.6, 8, k, GOLD, rot=0.2)
    # hard comic drop shadow, then the ink outline, then the fill
    poly(d, grow(a, 2.4), (tip[0] + 1.6, tip[1] + 1.8), k, (0, 0, 0, 110))
    poly(d, grow(a, 2.4), tip, k, INK)
    fill = CREAM if kind == "hover" else GOLD
    poly(d, a, tip, k, fill)
    # a darker lower half and a cream highlight along the left edge (the comic shading)
    if kind != "hover":
        shade = [(5.2 * sc, 16.4 * sc), (9.0 * sc, 25.0 * sc), (13.2 * sc, 23.2 * sc), (9.6 * sc, 14.8 * sc)]
        poly(d, shade, tip, k, GOLD_DARK)
    hl = [(1.6 * sc, 4.2 * sc), (1.6 * sc, 15.5 * sc), (3.3 * sc, 13.9 * sc), (3.3 * sc, 6.6 * sc)]
    poly(d, hl, tip, k, CREAM if kind != "hover" else GOLD)
    if kind == "press":
        # a small red impact tick at the tip
        for ang in (-2.4, -1.9, -2.9):
            x0, y0 = tip[0] + math.cos(ang) * 3.5, tip[1] + math.sin(ang) * 3.5
            x1, y1 = tip[0] + math.cos(ang) * 7.5, tip[1] + math.sin(ang) * 7.5
            d.line([(x0 * k, y0 * k), (x1 * k, y1 * k)], fill=RED, width=int(1.6 * k))
    return im.resize((SIZE, SIZE), Image.LANCZOS)


def backdrop(w, h):
    bg = Image.new("RGB", (w, h), (0, 0, 0))
    d = ImageDraw.Draw(bg)
    for y in range(h):
        t = y / h
        d.line([(0, y), (w, y)], fill=(int(255 - 60 * t), int(150 - 40 * t), int(110 - 10 * t)))
    for i, (x, bw, bh) in enumerate([(10, 60, 120), (90, 50, 90), (160, 70, 150), (250, 60, 110), (330, 80, 140)]):
        d.rectangle([x, h - bh, x + bw, h], fill=(59, 54, 104))
    d.rectangle([w // 2, 0, w, h // 3], fill=(31, 42, 68))
    d.rectangle([w // 2 + 20, 18, w - 20, h // 3 - 18], fill=(255, 247, 224))
    return bg


def main():
    os.makedirs(OUT, exist_ok=True)
    ims = {}
    for kind, name in (("normal", "Cursor"), ("hover", "CursorHover"), ("press", "CursorPress")):
        ims[kind] = draw(kind)
        ims[kind].save(os.path.join(OUT, name + ".png"))
    # preview: each at 1x over a sky, a building and a cream panel, then the same at 3x
    W, H = 420, 260
    sheet = Image.new("RGB", (W * 3, H * 2), (0, 0, 0))
    for i, kind in enumerate(("normal", "hover", "press")):
        for row, scale in enumerate((1, 3)):
            bg = backdrop(W, H)
            c = ims[kind].resize((SIZE * scale, SIZE * scale), Image.NEAREST if scale > 1 else Image.LANCZOS)
            for (x, y) in ((90, 60), (W * 3 // 4 - 10, 40), (60, H - 80)) if scale == 1 else ((W // 2 - 20, H // 2 - 30),):
                bg.paste(c, (int(x - c.width / 2), int(y - c.height / 2)), c)
            sheet.paste(bg, (i * W, row * H))
    sheet.save(PREVIEW)
    print("wrote", OUT, PREVIEW)


main()
