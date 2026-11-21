"""The Nature path's symbols (2026-11-21: the Elemental's sixth path, plants: thorns, petals, roots, pollen, bark).

Same rules as symbols.py: ink.Sym primitives in a 0..100 box, cartoon shapes only, no text, no faces, no real
brands, no blood. Palette keys as in symbols.py (w cream, y gold, o orange, r red, s steel, k dark steel, b blue,
g green, v violet, c cyan, n brown, a light accent, d dark accent). Every one is drawn apart from Earth's
(rocks, vines in a loop) and Beast's Wild Mend (a leaf over a heart).
"""

import math

from ink import arcpts, arrow, star
from symbols import SYM, speedlines


def sym(name):
    def deco(f):
        assert name not in SYM, "symbol drawn twice: " + name
        SYM[name] = f
        return f

    return deco


def leaf(S, x, y, length, angle, w, c):
    """A pointed leaf along `angle` from (x, y)."""
    a = math.radians(angle)
    dx, dy = math.cos(a), math.sin(a)
    nx, ny = -dy, dx
    mx, my = x + dx * length * 0.5, y + dy * length * 0.5
    S.poly([(x, y), (mx + nx * w, my + ny * w), (x + dx * length, y + dy * length), (mx - nx * w, my - ny * w)], c)


def thorn(S, x, y, length, angle, w, c):
    """A curved-looking thorn: a long thin spike."""
    a = math.radians(angle)
    dx, dy = math.cos(a), math.sin(a)
    nx, ny = -dy, dx
    S.poly([(x + nx * w, y + ny * w), (x + dx * length, y + dy * length), (x - nx * w, y - ny * w)], c)


def flower(S, x, y, r, n, petal, centre):
    for k in range(n):
        a = k * 360 / n
        S.circle(x + r * math.cos(math.radians(a)), y + r * math.sin(math.radians(a)), r * 0.7, petal)
    S.circle(x, y, r * 0.65, centre)


@sym("n_thorns")  # Thorn Volley: three thorns flying right with speed lines
def _thorns(S, p):
    for i, y in enumerate((30, 50, 70)):
        thorn(S, 34 + (i % 2) * 8, y, 50, 0, 7, p["w"] if i != 1 else p["a"])
    S.group()
    speedlines(S, p, 10, 40, 22, n=3, gap=10)


@sym("n_petalglide")  # Petal Glide: a curling leaf you ride on, a swirl of petals behind it
def _petalglide(S, p):
    S.poly([(14, 66), (40, 56), (74, 54), (90, 44), (80, 62), (50, 72), (20, 74)], p["w"])
    S.line([(22, 70), (82, 50)], 3, p["g"])
    S.group()
    for x, y, s in ((24, 30, 8), (42, 22, 6), (60, 32, 7), (78, 24, 5)):
        leaf(S, x, y, s * 2.2, 30, s * 0.55, p["w"])
    S.group().poly(arrow(30, 46, 70, 40, 4, 9), p["y"])


@sym("n_sprouts")  # Sprout Brood: three sprouts with bud heads coming up out of a seed mound
def _sprouts(S, p):
    S.ell(14, 72, 86, 92, p["n"])
    S.group()
    for x, h in ((30, 36), (50, 22), (70, 36)):
        S.line([(x, 76), (x, h + 10)], 5, p["d"])
        leaf(S, x, 60, 14, -30, 4, p["d"])
        S.circle(x, h, 9, p["w"])
        S.poly([(x - 6, h - 4), (x, h - 14), (x + 6, h - 4)], p["a"])


@sym("n_bramble")  # Bramble Lash: a thorny whip zigzagging between targets
def _bramble(S, p):
    pts = [(12, 78), (34, 40), (56, 66), (86, 24)]
    S.line(pts, 7, p["n"])
    S.group()
    for (x0, y0), (x1, y1) in zip(pts, pts[1:]):
        mx, my = (x0 + x1) / 2, (y0 + y1) / 2
        ang = math.degrees(math.atan2(y1 - y0, x1 - x0))
        thorn(S, mx, my, 12, ang - 90, 3.5, p["w"])
        thorn(S, mx, my, 12, ang + 90, 3.5, p["w"])
    S.group()
    for x, y in ((34, 40), (56, 66), (86, 24)):
        S.poly(star(x, y, 9, 4, 6), p["y"])


@sym("n_roots")  # Root Eruption: thick roots bursting up through a cracked line of ground
def _roots(S, p):
    S.poly([(6, 74), (30, 68), (50, 76), (70, 66), (94, 72), (94, 94), (6, 94)], p["k"])
    S.group()
    for x, lean in ((24, -10), (50, 0), (76, 10)):
        S.poly([(x - 8, 76), (x + lean - 2, 22), (x + lean + 3, 24), (x + 8, 76)], p["n"])
        S.line([(x + lean * 0.4, 50), (x + lean * 0.4 + 10, 40)], 3, p["n"])
    S.group()
    for x in (14, 38, 62, 88):
        S.circle(x, 62, 4, p["s"])


@sym("n_pollen")  # Pollen Burst: an open flower blowing a ring of pollen puffs
def _pollen(S, p):
    flower(S, 50, 52, 12, 6, p["w"], p["y"])
    S.group()
    for k in range(8):
        a = math.radians(k * 45 + 22)
        S.circle(50 + 36 * math.cos(a), 52 + 36 * math.sin(a), 5 if k % 2 else 7, p["y"])
    S.group()
    S.arc(50, 52, 28, 0, 360, 3, p["a"], steps=40)


@sym("n_heartwood")  # Heartwood Bloom: a ring of bark plates round a blossom with rising sparks
def _heartwood(S, p):
    for k in range(6):
        a0 = k * 60 + 6
        S.line(arcpts(50, 54, 34, a0, a0 + 46, steps=6), 9, p["n"])
    S.group()
    flower(S, 50, 54, 11, 5, p["w"], p["g"])
    S.group()
    for x, y in ((22, 18), (50, 10), (78, 18)):
        S.poly(star(x, y, 7, 3, 4), p["y"])


@sym("n_elderwood")  # Elderwood Rising: a great tree on a broken ground, its roots splitting the street
def _elderwood(S, p):
    S.poly([(6, 80), (26, 72), (40, 84), (60, 72), (76, 84), (94, 76), (94, 96), (6, 96)], p["k"])
    S.group()
    S.poly([(40, 82), (44, 40), (56, 40), (60, 82)], p["n"])
    S.line([(42, 80), (20, 90)], 6, p["n"])
    S.line([(58, 80), (82, 90)], 6, p["n"])
    S.group()
    S.circle(50, 28, 20, p["g"])
    S.circle(30, 38, 14, p["g"])
    S.circle(70, 38, 14, p["g"])
    S.group()
    for x, y in ((36, 24), (60, 20), (48, 40), (72, 34), (26, 40)):
        S.circle(x, y, 4, p["w"])
