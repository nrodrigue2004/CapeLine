"""The Dark path's symbols (2026-11-21: the Mystic's sixth path: ink, purple-black smoke, void cracks, glowing eyes,
summoned shadow soldiers).

Same rules as symbols.py: ink.Sym primitives in a 0..100 box, cartoon shapes only, no text, no numerals, no real
brands, no blood. Palette keys as in symbols.py (w cream, y gold, o orange, r red, s steel, k dark steel, b blue,
g green, v violet, c cyan, n brown, a light accent, d dark accent). Ink is a near-black violet with a cream sheen so
it reads on the dark disc; glowing eyes are two slanted slits, never a face. Every one is drawn apart from Shadow's
old ink, kunai and eclipse (no crescents, no blades), Soul's ghost flame and chains and Space's stars and rifts.
"""

import math

from ink import arcpts, arrow, star
from symbols import SYM

INKV = (34, 22, 52, 255)  # the path's ink: a near-black violet
GLOW = (215, 150, 255, 255)  # the glow in the dark: eyes, cracks, motes


def sym(name):
    def deco(f):
        assert name not in SYM, "symbol drawn twice: " + name
        SYM[name] = f
        return f

    return deco


def glow(S, p, x, y, r, n=10):
    """A pale comic burst behind an ink silhouette, so the dark shape reads on the dark disc."""
    S.poly(star(x, y, r, r * 0.72, n), p["a"])
    S.group()


def splat(S, x, y, rx, ry, c=INKV, lobes=9, seed=0):
    """A flat ink splat: an ellipse with round blobs bulging off its rim."""
    S.ell(x - rx, y - ry, x + rx, y + ry, c)
    for k in range(lobes):
        a = math.radians(k * 360 / lobes + seed * 17)
        r = 0.22 + 0.12 * ((k * 7 + seed) % 3)
        S.circle(x + math.cos(a) * rx * 0.95, y + math.sin(a) * ry * 0.95, min(rx, ry) * r * 1.6, c)


def slits(S, x, y, s, gap=1.0, c=GLOW):
    """Two slanted glowing eye slits (narrowed, menacing; no face around them)."""
    for side in (-1, 1):
        cx = x + side * s * 0.9 * gap
        S.poly([(cx - side * s * 0.75, y - s * 0.32), (cx + side * s * 0.75, y + s * 0.08),
                (cx + side * s * 0.55, y + s * 0.38), (cx - side * s * 0.7, y + s * 0.05)], c)


def soldier(S, x, y, s, c=INKV):
    """A hooded shadow soldier from the chest up: a pointed hood, broad shoulders, two eye slits."""
    S.poly([(x - s * 1.1, y + s * 1.6), (x - s * 0.95, y + s * 0.5), (x - s * 0.55, y - s * 0.2),
            (x, y - s * 1.15), (x + s * 0.55, y - s * 0.2), (x + s * 0.95, y + s * 0.5),
            (x + s * 1.1, y + s * 1.6)], c)
    S.group()
    slits(S, x, y + s * 0.05, s * 0.22, gap=1.2)


def drips(S, pts, c=INKV):
    """Ink drips hanging down: (x, y top, length) each, a rounded drop at the end."""
    for x, y, h in pts:
        S.line([(x, y), (x, y + h)], 5, c)
        S.circle(x, y + h + 1.5, 4, c)


@sym("d_gloomspike")  # Gloom Spike: a jagged spike of ink bursts up out of a splat, drops flying off it
def _gloomspike(S, p):
    glow(S, p, 50, 44, 40)
    splat(S, 50, 80, 34, 10, seed=1)
    S.group()
    S.poly([(32, 82), (44, 50), (40, 46), (54, 12), (58, 44), (66, 40), (68, 82)], INKV)
    S.group()
    S.line([(52, 22), (50, 44), (55, 62)], 3, GLOW)
    S.group()
    for x, y, r in ((22, 40, 5), (82, 34, 4), (78, 58, 3.5), (18, 62, 3)):
        S.circle(x, y, r, INKV)


@sym("d_umbrawalk")  # Umbra Walk: a hero sinks into one ink pool and rises out of another further on
def _umbrawalk(S, p):
    S.ell(4, 74, 40, 88, INKV)
    S.ell(58, 74, 96, 88, INKV)
    S.group()
    # sinking: only the head and a raised hand stick out of the left pool
    S.circle(22, 70, 7, p["a"])
    S.line([(30, 76), (34, 60)], 5, p["a"])
    S.group()
    # rising: the whole hero, ink still running off it
    S.circle(77, 30, 8, p["w"])
    S.rect(69, 40, 85, 76, p["w"], 5)
    S.group()
    drips(S, [(71, 56, 10), (82, 50, 16)])
    S.group()
    S.poly(arrow(30, 52, 60, 52, 4, 9), GLOW)


@sym("d_legion")  # Umbral Legion: three hooded shadow soldiers rise out of an ink pool, eyes glowing
def _legion(S, p):
    glow(S, p, 50, 50, 44, 12)
    S.ell(6, 76, 94, 94, INKV)
    S.group()
    soldier(S, 24, 60, 13)
    soldier(S, 76, 60, 13)
    S.group()
    soldier(S, 50, 46, 17)
    S.group()
    S.line([(12, 86), (88, 86)], 3, GLOW)


@sym("d_grasp")  # Ink Grasp: a clawed hand of ink reaches up out of the ground and closes
def _grasp(S, p):
    glow(S, p, 50, 42, 40)
    splat(S, 50, 84, 36, 10, seed=2)
    S.group()
    # the arm and palm
    S.poly([(38, 86), (36, 58), (30, 44), (70, 44), (64, 58), (62, 86)], INKV)
    S.group()
    # four hooked fingers and a thumb, curling inward
    for x0, top, bend in ((32, 14, 6), (44, 8, 4), (56, 8, -4), (68, 14, -6)):
        S.line([(x0, 46), (x0 - bend * 0.3, top + 10), (x0 + bend, top)], 7, INKV)
    S.line([(30, 56), (16, 44), (20, 34)], 7, INKV)
    S.group()
    S.line([(42, 76), (48, 62), (44, 52)], 3, GLOW)


@sym("d_dread")  # Dread Pulse: a pair of huge narrowed eyes in a black cloud, dread rings going out
def _dread(S, p):
    S.circle(50, 50, 30, p["a"])
    S.group()
    for r in (46, 38):
        S.arc(50, 50, r, 200, 340, 4, p["a"], steps=18)
        S.arc(50, 50, r, 20, 160, 4, p["a"], steps=18)
    S.group()
    for x, y, r in ((30, 52, 18), (50, 42, 22), (70, 52, 18), (40, 64, 14), (60, 64, 14)):
        S.circle(x, y, r, INKV)
    S.group()
    slits(S, 50, 50, 14, gap=1.05)


@sym("d_veil")  # Pitch Veil: a dome of rolling black smoke sits on the ground, a pair of eyes inside
def _veil(S, p):
    glow(S, p, 50, 56, 42, 12)
    S.poly(arcpts(50, 82, 40, 180, 360, steps=24) + [(90, 82), (10, 82)], INKV)
    for x, y, r in ((18, 70, 10), (34, 52, 12), (54, 44, 13), (72, 54, 12), (84, 70, 9)):
        S.circle(x, y, r, INKV)
    S.group()
    S.arc(50, 82, 30, 210, 330, 3, p["d"], steps=14)
    S.group()
    slits(S, 50, 66, 7, gap=1.1)
    S.group()
    S.line([(4, 84), (96, 84)], 5, p["a"])


@sym("d_siphon")  # Night Siphon: violet motes stream out of a robot's core into a clawed palm
def _siphon(S, p):
    # the robot on the right, its core cracked
    S.rect(66, 20, 92, 46, p["s"], 5)
    S.rect(62, 50, 96, 86, p["s"], 6)
    S.group()
    S.circle(73, 32, 3, p["k"])
    S.circle(85, 32, 3, p["k"])
    S.circle(79, 68, 7, GLOW)
    S.group()
    # the palm on the left
    S.poly([(6, 70), (10, 52), (26, 46), (34, 54), (30, 74), (14, 82)], INKV)
    for x0, y0, x1, y1 in ((12, 52, 8, 38), (20, 48, 18, 32), (28, 48, 30, 34)):
        S.line([(x0, y0), (x1, y1)], 6, INKV)
    S.group()
    # the stream: motes along a curve, bigger near the hand
    for t in range(6):
        u = t / 5
        x = 72 - u * 44
        y = 66 - math.sin(u * math.pi) * 22 - u * 4
        S.circle(x, y, 2.5 + u * 2.5, GLOW)


@sym("d_nightfall")  # Nightfall: a giant shadow hand comes down over a skyline, cracks of void under it
def _nightfall(S, p):
    glow(S, p, 50, 30, 40, 12)
    # the skyline, small under it
    S.poly([(4, 92), (4, 70), (16, 70), (16, 62), (28, 62), (28, 76), (40, 76), (40, 66), (52, 66), (52, 78),
            (64, 78), (64, 60), (78, 60), (78, 72), (96, 72), (96, 92)], p["d"])
    S.group()
    for x0, x1 in ((22, 30), (46, 56), (70, 80)):
        S.line([(x0, 92), ((x0 + x1) / 2, 84), (x1, 92)], 3, GLOW)
    S.group()
    # the hand, palm down, fingers spread, pressing toward the street
    S.poly([(26, 4), (74, 4), (78, 30), (70, 44), (30, 44), (22, 30)], INKV)
    S.group()
    for x0, x1 in ((28, 20), (40, 36), (52, 54), (64, 70)):
        S.line([(x0, 40), (x1, 58)], 8, INKV)
    S.line([(76, 26), (90, 38)], 8, INKV)
    S.group()
    slits(S, 50, 22, 7, gap=1.1)
