"""The Morph path's symbols (2026-11-21: the Shapeshifter's second path, the beast-boy half: original cartoon
creature forms, living tendrils with suckers, extra arms, and the Chimera of every form at once).

Same rules as symbols.py: ink.Sym primitives in a 0..100 box, cartoon shapes only, no text, no numerals, no real
brands, no blood. Palette keys as in symbols.py (w cream, y gold, o orange, r red, s steel, k dark steel, b blue,
g green, v violet, c cyan, n brown, a light accent, d dark accent). The tendrils are teal flesh with pink suckers;
the creatures are stylised silhouettes of our own (no real franchise's look). Kept apart from Beast's claws and
fangs (no claw rakes) and Dark's ink tendrils (never black).
"""

import math

from ink import arrow, star
from symbols import SYM

TEAL = (40, 205, 175, 255)  # the path's living flesh
DEEP = (16, 120, 104, 255)  # its stripes and shadows
PINK = (255, 130, 205, 255)  # suckers, the morph burst
CREAM = (250, 246, 230, 255)
IVORY = (245, 228, 190, 255)


def sym(name):
    def deco(f):
        assert name not in SYM, "symbol drawn twice: " + name
        SYM[name] = f
        return f

    return deco


def puff(S, x, y, r, c=CREAM):
    """A cartoon morph puff: a cluster of round blobs."""
    for k in range(6):
        a = math.radians(k * 60 + 15)
        S.circle(x + math.cos(a) * r * 0.6, y + math.sin(a) * r * 0.6, r * 0.55, c)
    S.circle(x, y, r * 0.6, c)


def tendril(S, pts, w=8, c=TEAL, suckers=True):
    """A living tendril along pts, thinning to the tip, pink suckers along it."""
    n = len(pts) - 1
    for i in range(n):
        S.line([pts[i], pts[i + 1]], max(3, w - i * (w - 3) / max(1, n)), c)
    if suckers:
        S.group()
        for i in range(1, n, 1):
            x, y = pts[i]
            S.circle(x, y, max(1.6, w * 0.22), PINK)


@sym("m_lash")  # Tendril Lash: two tendrils whip out of a fist in a crack of sucker marks
def _lash(S, p):
    S.poly(star(50, 50, 40, 30, 12), p["a"])
    S.group()
    tendril(S, [(26, 74), (40, 56), (60, 50), (78, 30), (88, 22)], 9)
    tendril(S, [(26, 74), (36, 70), (58, 72), (76, 62), (90, 64)], 7)
    S.group()
    S.circle(24, 76, 12, p["w"])
    S.group()
    for x, y in ((84, 14), (94, 30), (94, 56)):
        S.poly(star(x, y, 5, 2, 4, -90), PINK)


@sym("m_wings")  # Wild Wings: a round cartoon hawk spreads its wings out of a morph puff
def _wings(S, p):
    puff(S, 50, 76, 16)
    S.group()
    S.poly([(50, 46), (8, 22), (14, 36), (6, 44), (18, 50), (12, 60), (40, 58)], TEAL)
    S.poly([(50, 46), (92, 22), (86, 36), (94, 44), (82, 50), (88, 60), (60, 58)], TEAL)
    S.group()
    for x0, x1 in ((14, 30), (86, 70)):
        S.line([(x0, 42), (x1, 52)], 3, DEEP)
    S.group()
    S.ell(38, 38, 62, 66, TEAL)
    S.ell(42, 46, 58, 64, CREAM)
    S.circle(50, 32, 10, TEAL)
    S.group()
    S.poly([(46, 34), (54, 34), (50, 42)], p["y"])
    S.circle(46, 29, 2.6, p["k"])
    S.circle(54, 29, 2.6, p["k"])


@sym("m_prowler")  # Prowler Shift: a striped cartoon big cat mid-pounce over a paw print
def _prowler(S, p):
    S.poly(star(50, 50, 42, 32, 12), p["a"])
    S.group()
    # the paw print below
    S.circle(50, 86, 7, p["d"])
    for x, y in ((40, 76), (47, 73), (54, 73), (61, 76)):
        S.circle(x, y, 3, p["d"])
    S.group()
    # the body leaping right, the long tail curling behind
    S.poly([(16, 52), (30, 40), (60, 36), (74, 40), (70, 54), (40, 58)], TEAL)
    S.line([(18, 50), (8, 40), (10, 30)], 5, TEAL)
    S.line([(64, 52), (82, 64)], 6, TEAL)
    S.line([(36, 56), (22, 68)], 6, TEAL)
    S.group()
    for x in (36, 46, 56):
        S.line([(x, 38), (x - 4, 54)], 4, DEEP)
    S.group()
    # the head and ears
    S.circle(78, 36, 11, TEAL)
    S.poly([(70, 28), (72, 16), (78, 26)], TEAL)
    S.poly([(80, 26), (88, 16), (88, 30)], TEAL)
    S.group()
    S.ell(80, 38, 90, 44, CREAM)
    S.circle(76, 33, 2.4, p["k"])
    S.circle(84, 33, 2.4, p["k"])


@sym("m_ramhorn")  # Ramhorn Charge: a heavy horned beast's head charging through a cracked wall
def _ramhorn(S, p):
    # the wall breaking on the right
    S.rect(72, 12, 96, 88, p["s"], 3)
    S.group()
    for x0, y0, x1, y1 in ((72, 30, 86, 40), (72, 56, 90, 50), (72, 74, 84, 86)):
        S.line([(x0, y0), (x1, y1)], 3, p["k"])
    S.group()
    S.poly(arrow(8, 50, 34, 50, 5, 10), p["w"])
    S.group()
    # the head: a broad brow and snout, two curled ivory horns
    S.rect(32, 34, 70, 76, TEAL, 10)
    S.rect(42, 60, 70, 80, CREAM, 8)
    S.group()
    S.line([(38, 36), (26, 24), (22, 40), (32, 46)], 7, IVORY)
    S.line([(64, 36), (76, 22), (82, 36), (74, 44)], 7, IVORY)
    S.group()
    S.circle(46, 48, 3, p["k"])
    S.circle(62, 48, 3, p["k"])
    for x, y in ((90, 18), (94, 70), (86, 92)):
        S.circle(x, y, 3, p["s"])


@sym("m_grab")  # Tendril Grab: a tendril shoots out of the palm and reels in a robot
def _grab(S, p):
    # the robot being reeled in on the right
    S.rect(66, 18, 90, 40, p["s"], 5)
    S.rect(62, 44, 94, 76, p["s"], 6)
    S.group()
    S.circle(74, 29, 3, p["k"])
    S.circle(84, 29, 3, p["k"])
    S.group()
    # the open palm on the left
    S.poly([(6, 66), (10, 50), (26, 44), (34, 52), (30, 72), (14, 80)], p["w"])
    S.group()
    tendril(S, [(30, 56), (44, 46), (56, 54), (68, 58)], 8)
    S.group()
    # the tendril wraps the robot's middle
    S.ell(58, 52, 98, 64, TEAL)
    S.group()
    S.circle(70, 58, 2.6, PINK)
    S.circle(84, 58, 2.6, PINK)
    S.poly(arrow(54, 88, 24, 88, 4, 8), p["a"])


@sym("m_snare")  # Tendril Snare: tendril spikes burst up out of the street and curl over a robot
def _snare(S, p):
    S.poly(star(50, 54, 40, 30, 12), p["a"])
    S.group()
    S.rect(36, 40, 64, 76, p["s"], 6)
    S.circle(45, 52, 3, p["k"])
    S.circle(55, 52, 3, p["k"])
    S.group()
    S.rect(4, 80, 96, 90, p["n"], 3)
    S.group()
    for x0, lean in ((18, 1), (32, 0.6), (68, -0.6), (82, -1)):
        tendril(S, [(x0, 82), (x0 + 4 * lean, 62), (x0 + 14 * lean, 40), (50 + (x0 - 50) * 0.2, 30)], 7)
    S.group()
    for x in (12, 26, 74, 88):
        S.poly([(x - 5, 82), (x, 70), (x + 5, 82)], DEEP)


@sym("m_arms")  # Many Arms: a hero with two more pairs of tendril arms flexing out of its back
def _arms(S, p):
    puff(S, 50, 50, 26, p["a"])
    S.group()
    for side in (-1, 1):
        for k, (dy, reach) in enumerate(((-18, 40), (-2, 44), (14, 38))):
            x0, y0 = 50 + side * 8, 48 + dy * 0.4
            x1, y1 = 50 + side * reach, 48 + dy
            S.line([(x0, y0), ((x0 + x1) / 2, y0 + dy * 0.6 - 6), (x1, y1)], 6 if k == 1 else 5,
                   p["w"] if k == 1 else TEAL)
            S.circle(x1, y1, 6, p["w"] if k == 1 else PINK)
    S.group()
    S.rect(40, 42, 60, 74, p["w"], 6)
    S.circle(50, 32, 9, p["w"])


@sym("m_chimera")  # Chimera Stampede: a giant creature of every form rears over a toppling skyline
def _chimera(S, p):
    S.poly(star(50, 40, 44, 32, 12), p["a"])
    S.group()
    S.poly([(4, 94), (4, 72), (16, 72), (16, 80), (30, 80), (30, 70), (42, 70), (42, 94)], p["d"])
    S.poly([(60, 94), (62, 74), (74, 72), (78, 82), (96, 78), (96, 94)], p["d"])
    S.group()
    # wings behind
    S.poly([(46, 40), (10, 18), (18, 34), (12, 44), (34, 50)], PINK)
    S.poly([(54, 40), (90, 18), (82, 34), (88, 44), (66, 50)], PINK)
    S.group()
    # the rearing body, legs and finned tail
    S.ell(32, 34, 68, 74, TEAL)
    S.line([(40, 70), (36, 88)], 7, TEAL)
    S.line([(60, 70), (64, 88)], 7, TEAL)
    S.line([(64, 64), (80, 66), (88, 58)], 6, DEEP)
    S.poly([(86, 52), (96, 56), (90, 64)], PINK)
    S.group()
    for y in (46, 56):
        S.line([(36, y), (64, y + 2)], 3, DEEP)
    S.group()
    # the head with ivory horns, roaring
    S.circle(50, 26, 12, TEAL)
    S.line([(42, 18), (32, 8), (30, 20)], 5, IVORY)
    S.line([(58, 18), (68, 8), (70, 20)], 5, IVORY)
    S.group()
    S.ell(44, 30, 56, 38, p["k"])
    S.circle(45, 22, 2.4, p["k"])
    S.circle(55, 22, 2.4, p["k"])
