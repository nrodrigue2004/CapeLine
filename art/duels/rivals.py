"""gaps129 (2026-12-19): draws the rival mobility previews from art/duels/record.luau's seeded fights.

python3 art/duels/rivals.py [tracks.json] [out_dir]
  (defaults /tmp/capeline_rivals.json and /mnt/project-files/capeline/previews/gaps129)

One picture per rival: the fight seen from above (the city's blocks with their heights, the hero's path in blue,
the rival's path coloured by what it is doing, each move labelled where it starts) and its height over time (the
ground or roof under it shaded, the hero's height dashed), so how each one moves and fights reads at a glance.
"""

import json
import math
import os
import sys

from PIL import Image, ImageDraw, ImageFont

SRC = sys.argv[1] if len(sys.argv) > 1 else "/tmp/capeline_rivals.json"
OUT = sys.argv[2] if len(sys.argv) > 2 else "/mnt/project-files/capeline/previews/gaps129"

FONT = "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf"
BOLD = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"


def font(size, bold=False):
    try:
        return ImageFont.truetype(BOLD if bold else FONT, size)
    except OSError:
        return ImageFont.load_default()


BG = (20, 22, 30)
PANEL = (30, 33, 44)
TEXT = (235, 237, 245)
DIM = (150, 155, 172)
HERO = (90, 170, 255)
WALK = (175, 175, 185)
COLORS = {
    "close": (255, 160, 60),
    "chase": (255, 85, 85),
    "escape": (190, 120, 255),
    "flank": (80, 220, 120),
    "aerial": (255, 80, 200),
    "recover": (70, 225, 235),
}
ORDER = ["close", "chase", "flank", "aerial", "escape", "recover"]
WORDS = {
    "close": "goes in",
    "chase": "runs a fleeing hero down",
    "flank": "goes round behind",
    "aerial": "attacks from the air",
    "escape": "gets away",
    "recover": "back in after a knockback",
}
PICK_NAME = {
    "flight": "Flight",
    "speed": "Super-speed",
    "leap": "Leaping",
    "acrobat": "Acrobat",
    "swing": "Swing",
}
PICK_LINE = {
    "flight": "Fights from the air: swoops in, arcs round behind you, dives on you, climbs away when hurt.",
    "speed": "Blitzes in along the street, circles you in a blur, runs up walls, is gone when hurt.",
    "leap": "Bounds in and onto roofs, leaps over you, pounds down from above, leaps to a roof when hurt.",
    "acrobat": "Flips in and over your head to your back, flip-kicks from a double jump, climbs walls.",
    "swing": "Swings in on lines from real buildings, swing-kicks through you, zips up to a roof when hurt.",
}
LABEL = {
    "flight": {
        "close": "swoops in",
        "chase": "flies after",
        "escape": "climbs away",
        "flank": "arcs round behind",
        "aerial": "dives",
        "recover": "rights itself",
    },
    "speed": {
        "close": "blitzes in",
        "chase": "runs it down",
        "escape": "gone in a blur",
        "flank": "circles behind",
        "aerial": "hop kick",
        "recover": "blitzes back",
    },
    "leap": {
        "close": "bounds in",
        "chase": "bounds after",
        "escape": "leaps to a roof",
        "flank": "leaps over",
        "aerial": "pound",
        "recover": "bounds back",
    },
    "acrobat": {
        "close": "flips in",
        "chase": "flips after",
        "escape": "flips away",
        "flank": "flips over",
        "aerial": "flip kick",
        "recover": "flips back in",
    },
    "swing": {
        "close": "swings in",
        "chase": "swings after",
        "escape": "zips away",
        "flank": "swings round",
        "aerial": "swing kick",
        "recover": "line catches",
    },
}
KIND_LABEL = {"wallrun": {"speed": "runs up the wall", "acrobat": "climbs the wall"}, "zip": {"swing": "zips up"}}


def label_for(pick, use, kind):
    if kind in KIND_LABEL and pick in KIND_LABEL[kind]:
        return KIND_LABEL[kind][pick]
    return LABEL.get(pick, {}).get(use, use)


def draw_fight(blocks, f, path):
    W, H = 1800, 1000
    img = Image.new("RGB", (W, H), BG)
    d = ImageDraw.Draw(img)
    pick = f["pick"]
    rows = f["rows"]
    half = f["half"]
    # header
    d.text((40, 24), f"{f['name']}", font=font(40, True), fill=TEXT)
    nw = d.textlength(f["name"], font=font(40, True))
    d.text((40 + nw + 18, 38), f"{f['title']}  ·  {f['path']} path  ·  {f['pers']}", font=font(22), fill=DIM)
    d.text((40, 80), f"Mobility: {PICK_NAME.get(pick, pick)}", font=font(26, True), fill=COLORS["close"])
    d.text((40, 116), PICK_LINE.get(pick, ""), font=font(21), fill=TEXT)

    # ---------- top-down
    mx0, my0, mw, mh = 40, 160, 1000, 740
    d.rounded_rectangle((mx0, my0, mx0 + mw, my0 + mh), 14, fill=PANEL)
    d.text((mx0 + 16, my0 + 10), "From above", font=font(20, True), fill=TEXT)
    xs, zs = [], []
    for r in rows:
        xs += [r[1], r[5]]
        zs += [r[3], r[7]]
    for b in blocks:
        xs += [b[0], b[1]]
        zs += [b[2], b[3]]
    x0, x1 = min(xs) - 10, max(xs) + 10
    z0, z1 = min(zs) - 10, max(zs) + 10
    inner = (mx0 + 20, my0 + 44, mx0 + mw - 20, my0 + mh - 20)
    sc = min((inner[2] - inner[0]) / (x1 - x0), (inner[3] - inner[1]) / (z1 - z0))
    ox = inner[0] + ((inner[2] - inner[0]) - (x1 - x0) * sc) / 2
    oz = inner[1] + ((inner[3] - inner[1]) - (z1 - z0) * sc) / 2

    def P(x, z):
        return (ox + (x - x0) * sc, oz + (z - z0) * sc)

    # ground
    a, b2 = P(x0, z0), P(x1, z1)
    d.rectangle((a[0], a[1], b2[0], b2[1]), fill=(44, 48, 60))
    for b in blocks:
        p0, p1 = P(b[0], b[2]), P(b[1], b[3])
        shade = int(70 + min(1, b[4] / 90) * 70)
        d.rectangle((p0[0], p0[1], p1[0], p1[1]), fill=(shade, shade, shade + 8), outline=(120, 124, 140))
        txt = f"{b[4]}"
        tw = d.textlength(txt, font=font(16))
        d.text(((p0[0] + p1[0]) / 2 - tw / 2, (p0[1] + p1[1]) / 2 - 9), txt, font=font(16), fill=(30, 30, 38))
    # hero path
    hp = [P(r[5], r[7]) for r in rows]
    for i in range(0, len(hp) - 1, 2):
        d.line((hp[i], hp[i + 1]), fill=HERO, width=2)
    # swing / zip lines to their anchors
    for ev in f["events"]:
        if ev["k"] == "travel" and ev["stage"] == 2 and ev.get("ax") is not None and ev["kind"] in (5, 7):
            s = P(ev["x"], ev["z"])
            an = P(ev["ax"], ev["az"])
            d.line((s, an), fill=(240, 240, 255), width=1)
            d.polygon([(an[0], an[1] - 6), (an[0] - 5, an[1] + 4), (an[0] + 5, an[1] + 4)], fill=(240, 240, 255))
    # warn rings (where an attack from the air comes down)
    for ev in f["events"]:
        if ev["k"] == "warn" and ev.get("r"):
            c = P(ev["x"], ev["z"])
            r = ev["r"] * sc
            d.ellipse((c[0] - r, c[1] - r, c[0] + r, c[1] + r), outline=(255, 80, 120), width=2)
    # rival path, coloured by what it is doing
    for i in range(len(rows) - 1):
        a, b = rows[i], rows[i + 1]
        col = COLORS.get(a[8], WALK) if a[8] else WALK
        w = 5 if a[8] else 3
        d.line((P(a[1], a[3]), P(b[1], b[3])), fill=col, width=w)
    # start and end
    s = P(rows[0][1], rows[0][3])
    d.ellipse((s[0] - 7, s[1] - 7, s[0] + 7, s[1] + 7), fill=(255, 255, 255))
    d.text((s[0] + 10, s[1] - 10), "start", font=font(16), fill=TEXT)
    hs = P(rows[0][5], rows[0][7])
    d.ellipse((hs[0] - 6, hs[1] - 6, hs[0] + 6, hs[1] + 6), fill=HERO)
    d.text((hs[0] + 9, hs[1] + 2), "hero", font=font(16), fill=HERO)
    # move labels where each starts (skipping ones that would sit on another)
    placed = []
    starts = []
    prev = ""
    for r in rows:
        if r[8] and r[8] != prev:
            starts.append(r)
        prev = r[8]
    knock_t = f.get("knock")
    for r in starts:
        p = P(r[1], r[3])
        txt = label_for(pick, r[8], r[9])
        if any(abs(p[0] - q[0]) < 70 and abs(p[1] - q[1]) < 22 for q in placed):
            continue
        placed.append(p)
        col = COLORS.get(r[8], WALK)
        d.ellipse((p[0] - 5, p[1] - 5, p[0] + 5, p[1] + 5), fill=col, outline=(0, 0, 0))
        tw = d.textlength(txt, font=font(17, True))
        d.rectangle((p[0] + 8, p[1] - 11, p[0] + 14 + tw, p[1] + 11), fill=(15, 15, 22))
        d.text((p[0] + 11, p[1] - 10), txt, font=font(17, True), fill=col)
    if knock_t:
        for r in rows:
            if r[0] >= knock_t:
                p = P(r[1], r[3])
                d.text((p[0] - 30, p[1] + 10), "knocked back", font=font(16, True), fill=(255, 230, 120))
                break

    # ---------- height over time
    gx0, gy0, gw, gh = 1070, 160, 690, 740
    d.rounded_rectangle((gx0, gy0, gx0 + gw, gy0 + gh), 14, fill=PANEL)
    d.text((gx0 + 16, gy0 + 10), "Height over the fight", font=font(20, True), fill=TEXT)
    t0, t1 = rows[0][0], rows[-1][0]
    top = max(max(r[2] - half for r in rows), max(r[6] - 2.5 for r in rows), 40) * 1.1
    g = (gx0 + 60, gy0 + 50, gx0 + gw - 20, gy0 + gh - 60)

    def G(t, y):
        return (g[0] + (t - t0) / max(0.1, t1 - t0) * (g[2] - g[0]), g[3] - y / top * (g[3] - g[1]))

    for yv in range(0, int(top) + 1, 20):
        p = G(t0, yv)
        d.line((g[0], p[1], g[2], p[1]), fill=(48, 52, 66))
        d.text((g[0] - 42, p[1] - 9), f"{yv}", font=font(15), fill=DIM)
    for tv in range(int(t0), int(t1) + 1, 5):
        p = G(tv, 0)
        d.text((p[0] - 8, g[3] + 8), f"{tv}s", font=font(15), fill=DIM)
    # ground under it
    poly = [G(t0, 0)] + [G(r[0], r[4]) for r in rows] + [G(t1, 0)]
    d.polygon(poly, fill=(70, 74, 90))
    # hero height
    hpts = [G(r[0], r[6] - 2.5) for r in rows]
    for i in range(0, len(hpts) - 1, 2):
        d.line((hpts[i], hpts[i + 1]), fill=HERO, width=2)
    # rival height
    for i in range(len(rows) - 1):
        a, b = rows[i], rows[i + 1]
        col = COLORS.get(a[8], WALK) if a[8] else WALK
        d.line((G(a[0], a[2] - half), G(b[0], b[2] - half)), fill=col, width=4 if a[8] else 3)
    # each move's label over the highest point it reached, nudged up past the labels already there
    boxes = []
    for r in starts:
        hi = r
        for q in rows:
            if q[0] >= r[0] and q[0] <= r[0] + 4 and q[8] == r[8]:
                if q[2] > hi[2]:
                    hi = q
            elif q[0] > r[0] + 0.15 and q[8] != r[8]:
                break
        p = G(hi[0], hi[2] - half)
        txt = label_for(pick, r[8], r[9])
        f14 = font(14, True)
        tw = d.textlength(txt, font=f14)
        y = p[1] - 30
        ok = False
        for _ in range(6):
            box = (p[0] - tw / 2 - 3, y - 2, p[0] + tw / 2 + 3, y + 17)
            if box[1] > g[1] - 4 and not any(not (box[2] < b[0] or box[0] > b[2] or box[3] < b[1] or box[1] > b[3]) for b in boxes):
                ok = True
                break
            y -= 20
        if not ok:
            continue
        boxes.append(box)
        col = COLORS.get(r[8], WALK)
        d.line((p[0], p[1] - 2, p[0], y + 17), fill=col, width=1)
        d.rectangle(box, fill=(18, 20, 28))
        d.text((p[0] - tw / 2, y), txt, font=f14, fill=col)
    if knock_t:
        p = G(knock_t, 0)
        d.line((p[0], g[1], p[0], g[3]), fill=(255, 230, 120), width=1)
        d.text((p[0] + 4, g[1]), "knocked back", font=font(14, True), fill=(255, 230, 120))
    d.text((gx0 + gw - 170, gy0 + 14), "studs up / seconds", font=font(14), fill=DIM)

    # ---------- legend
    lx, ly = 40, 912
    d.line((lx, ly + 12, lx + 30, ly + 12), fill=HERO, width=3)
    d.text((lx + 38, ly), "the hero (fights, runs off and back, gets on a roof, flies)", font=font(17), fill=TEXT)
    lx += 540
    d.line((lx, ly + 12, lx + 30, ly + 12), fill=WALK, width=3)
    d.text((lx + 38, ly), "the rival on foot / fighting", font=font(17), fill=TEXT)
    lx, ly = 40, 940
    for u in ORDER:
        d.line((lx, ly + 12, lx + 30, ly + 12), fill=COLORS[u], width=5)
        d.text((lx + 38, ly), WORDS[u], font=font(17), fill=TEXT)
        lx += 60 + d.textlength(WORDS[u], font=font(17))
    d.text((40, 970), "Red rings: where an attack from the air comes down (shown before it lands).  White lines: a swing or zip line to the roof it caught.  Block numbers: roof heights.", font=font(15), fill=DIM)
    img.save(path)


def main():
    data = json.load(open(SRC))
    os.makedirs(OUT, exist_ok=True)
    for f in data["fights"]:
        name = f"rivals_{f['pick']}_{f['id'].lower()}.png"
        draw_fight(data["blocks"], f, os.path.join(OUT, name))
        print("wrote", os.path.join(OUT, name))


if __name__ == "__main__":
    main()
