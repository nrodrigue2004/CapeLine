"""The Beast path's symbols (2026-11-21, the Shapeshifter class step 1: Powerhouse's new path in Colossus's place).

Same rules as symbols.py: ink.Sym primitives in a 0..100 box, cartoon shapes only, no text, no faces, no real
brands, no blood. Palette keys as in symbols.py (w cream, y gold, o orange, r red, s steel, k dark steel, b blue,
g green, v violet, c cyan, n brown, a light accent, d dark accent).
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


def rake(S, x, y, length, angle, w, c):
    """One claw mark: a long tapered sliver."""
    a = math.radians(angle)
    dx, dy = math.cos(a), math.sin(a)
    nx, ny = -dy, dx
    S.poly([(x - dx * length / 2, y - dy * length / 2),
            (x + nx * w, y + ny * w),
            (x + dx * length / 2, y + dy * length / 2),
            (x - nx * w * 0.4, y - ny * w * 0.4)], c)


@sym("b_claws")  # Feral Claws: three claw rakes
def _claws(S, p):
    for i, x in enumerate((32, 50, 68)):
        S.group()
        rake(S, x, 50 + (i - 1) * 2, 74, 62, 7, p["w"] if i != 1 else p["a"])


@sym("b_pounce")  # Pounce: a paw arcing down onto a target with speed lines
def _pounce(S, p):
    S.arc(50, 70, 36, 200, 320, 5, p["a"])
    S.group().circle(70, 40, 14, p["w"])
    for x, y in ((58, 22), (70, 18), (82, 22), (86, 34)):
        S.circle(x, y, 5, p["w"])
    S.group()
    speedlines(S, p, 18, 46, 40, n=3, gap=8)
    S.group().poly(star(30, 82, 14, 7, 8), p["y"])


@sym("b_roar")  # Primal Roar: open jaws with fangs and sound waves
def _roar(S, p):
    S.poly([(14, 34), (54, 24), (54, 44), (24, 50)], p["w"])
    S.poly([(14, 66), (54, 76), (54, 56), (24, 50)], p["w"])
    S.group()
    for x in (26, 38, 50):
        S.poly([(x - 4, 30 + (x - 26) * 0.2), (x + 4, 28 + (x - 26) * 0.2), (x, 40)], p["a"])
        S.poly([(x - 4, 70 - (x - 26) * 0.2), (x + 4, 72 - (x - 26) * 0.2), (x, 60)], p["a"])
    S.group()
    for r in (12, 22, 32):
        S.arc(58, 50, r + 6, -45, 45, 5, p["y"])


@sym("b_maul")  # Maul: a claw clutching a robot bolt, a throw arrow out
def _maul(S, p):
    S.rect(24, 40, 52, 68, p["s"], 5)
    S.rect(30, 48, 46, 56, p["k"], 3)
    S.group()
    for i, x in enumerate((28, 38, 48)):
        rake(S, x, 36, 26, 80, 5, p["w"])
    S.group().poly(arrow(56, 58, 88, 30, 7, 12), p["y"])


@sym("b_mend")  # Wild Mend: a leaf over a heart-shaped glow, rising sparks
def _mend(S, p):
    S.circle(38, 50, 18, p["g"])
    S.circle(62, 50, 18, p["g"])
    S.poly([(22, 56), (78, 56), (50, 86)], p["g"])
    S.group().poly([(50, 20), (66, 38), (50, 66), (34, 38)], p["w"])
    S.line([(50, 26), (50, 62)], 3, p["a"])
    S.group()
    for x, y in ((22, 22), (80, 20), (84, 70)):
        S.poly(star(x, y, 7, 3, 4), p["y"])


@sym("b_bound")  # Wild Bound: a long leaping arc with paw prints at both ends
def _bound(S, p):
    S.line(arcpts(50, 78, 38, 190, 350), 6, p["a"])
    S.group()
    for x, y in ((16, 80), (84, 80)):
        S.circle(x, y, 7, p["w"])
        for dx in (-7, 0, 7):
            S.circle(x + dx, y - 10, 3.5, p["w"])
    S.group().poly(arrow(70, 44, 84, 64, 5, 10), p["y"])


@sym("b_frenzy")  # Savage Frenzy: a spiral of claw rakes round a spark
def _frenzy(S, p):
    S.poly(star(50, 50, 18, 9, 8), p["y"])
    S.group()
    for k in range(5):
        a = k * 72
        x = 50 + 30 * math.cos(math.radians(a))
        y = 50 + 30 * math.sin(math.radians(a))
        rake(S, x, y, 28, a + 90, 5, p["w"] if k % 2 == 0 else p["a"])


@sym("b_apex")  # Apex Rampage: a crowned claw over a cracked ground
def _apex(S, p):
    S.poly([(10, 82), (30, 72), (44, 84), (58, 70), (74, 82), (90, 74), (90, 92), (10, 92)], p["k"])
    S.group()
    for x in (32, 50, 68):
        rake(S, x, 50, 50, 70, 6, p["w"])
    S.group().poly([(30, 22), (38, 12), (50, 22), (62, 12), (70, 22), (66, 30), (34, 30)], p["y"])
