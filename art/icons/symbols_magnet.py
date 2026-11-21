"""The Magnetism path's symbols (2026-11-21: the Elemental's eighth path, id Magnet: horseshoe magnets, red and blue
poles, curved field lines, iron filings, bent scrap).

Same rules as symbols.py: ink.Sym primitives in a 0..100 box, cartoon shapes only, no text, no numerals, no real
brands, no blood. Palette keys as in symbols.py (w cream, y gold, o orange, r red, s steel, k dark steel, b blue,
g green, v violet, c cyan, n brown, a light accent, d dark accent). Field lines are smooth open arcs between a red
and a blue pole (never Volt's zigzag bolts or Sound's rings of air), filings are short dark dashes, and every symbol
keeps both pole colours so the set reads as its own on the red disc.
"""

import math

from ink import arrow, star
from symbols import SYM

RED = (235, 45, 55, 255)  # the red pole (Config.Fx.magnet.red)
BLUE = (60, 130, 255, 255)  # the blue pole (Config.Fx.paths.Magnet.accent)
IRON = (62, 64, 72, 255)  # dark iron: filings, scrap
STEEL = (200, 205, 215, 255)


def sym(name):
    def deco(f):
        assert name not in SYM, "symbol drawn twice: " + name
        SYM[name] = f
        return f

    return deco


def horseshoe(S, x, y, s):
    """A horseshoe magnet, its open end up: an iron bend, a red arm, a blue arm, steel tips."""
    S.arc(x, y, s, 0, 180, s * 0.55, IRON, steps=18)
    S.group()
    S.rect(x - s * 1.28, y - s * 1.3, x - s * 0.72, y, RED)
    S.rect(x + s * 0.72, y - s * 1.3, x + s * 1.28, y, BLUE)
    S.group()
    ty = y - s * 1.3
    S.rect(x - s * 1.28, ty - s * 0.25, x - s * 0.72, ty + s * 0.25, STEEL)
    S.rect(x + s * 0.72, ty - s * 0.25, x + s * 1.28, ty + s * 0.25, STEEL)


def field(S, x0, y0, x1, y1, bow, w, c):
    """One curved field line from (x0, y0) to (x1, y1), bowing `bow` out to its left."""
    pts = []
    dx, dy = x1 - x0, y1 - y0
    ln = math.hypot(dx, dy) or 1
    nx, ny = -dy / ln, dx / ln
    for i in range(13):
        t = i / 12
        b = math.sin(t * math.pi) * bow
        pts.append((x0 + dx * t + nx * b, y0 + dy * t + ny * b))
    S.line(pts, w, c)


def filings(S, pts, c=IRON):
    """Short dark dashes, each (x, y, angle in degrees)."""
    for x, y, a in pts:
        r = math.radians(a)
        S.line([(x - 4 * math.cos(r), y - 4 * math.sin(r)), (x + 4 * math.cos(r), y + 4 * math.sin(r))], 3, c)


def plate(S, x, y, w, h, c):
    """A bent plate of scrap: a slanted quad with a rivet."""
    S.poly([(x - w, y - h), (x + w, y - h * 0.6), (x + w * 0.9, y + h), (x - w * 1.1, y + h * 0.7)], c)
    S.circle(x + w * 0.5, y, 2.5, STEEL)


@sym("mg_lodestone")  # Lodestone Shot: a spun slug of filings, red nose, blue tail, filings spiralling behind
def _lodestone(S, p):
    S.poly(star(66, 40, 18, 11, 9), p["a"])
    S.group()
    filings(S, [(18, 74, 30), (28, 66, 60), (36, 60, 20), (24, 84, 80), (44, 54, 50)])
    S.group()
    S.circle(62, 44, 14, BLUE)
    S.circle(70, 36, 11, RED)
    S.group()
    S.circle(73, 33, 3.5, p["w"])


@sym("mg_surf")  # Scrap Surf: a hero rides a scrap plate on a cushion of field lines
def _surf(S, p):
    for k, c in enumerate((RED, BLUE)):
        S.arc(50, 92 + k * 6, 34 - k * 6, 200, 340, 4, c, steps=16)
    S.group()
    plate(S, 50, 70, 32, 6, p["k"])
    S.group()
    # the rider, low and leaning
    S.circle(56, 22, 8, p["w"])
    S.poly([(48, 30), (62, 32), (58, 50), (66, 64), (56, 64), (50, 52), (40, 64), (32, 62), (42, 48)], p["w"])


@sym("mg_attract")  # Attract: an open palm, a blue pole, field lines dragging a robot head in
def _attract(S, p):
    for bow in (-14, 0, 14):
        field(S, 84, 50 + bow, 30, 50, bow * 0.8, 4, BLUE)
    S.group()
    # the robot head being pulled
    S.rect(72, 34, 94, 56, p["s"], 4)
    S.rect(76, 42, 90, 47, IRON)
    S.group()
    # the palm, fingers up
    S.poly([(8, 82), (10, 50), (14, 24), (22, 22), (24, 42), (32, 44), (32, 82)], p["w"])
    S.circle(26, 56, 6, BLUE)


@sym("mg_flip")  # Polarity Flip: a red robot and two blue ones slam together, a clang star where they meet
def _flip(S, p):
    S.poly(star(50, 50, 22, 12, 10), p["y"])
    S.group()
    for x, y, c in ((50, 22, RED), (18, 74, BLUE), (82, 74, BLUE)):
        S.circle(x, y, 12, c)
        S.rect(x - 6, y - 3, x + 6, y + 2, IRON)
    S.group()
    S.poly(arrow(26, 64, 40, 56, 3, 7), p["w"])
    S.poly(arrow(74, 64, 60, 56, 3, 7), p["w"])


@sym("mg_orbit")  # Scrap Orbit: a ring of bolts and plates turning round the hero
def _orbit(S, p):
    S.arc(50, 52, 38, 0, 360, 4, p["a"], steps=32)
    S.group()
    S.circle(50, 32, 9, p["w"])
    S.poly([(40, 42), (60, 42), (62, 74), (38, 74)], p["w"])
    S.group()
    for k in range(5):
        a = math.radians(k * 72 - 20)
        x, y = 50 + 38 * math.cos(a), 52 + 38 * math.sin(a)
        plate(S, x, y, 8, 5, RED if k % 2 == 0 else BLUE)


@sym("mg_ripper")  # Plate Ripper: field-line claws tear the armour plates off a robot's metal skeleton
def _ripper(S, p):
    # the endoskeleton: a ribbed frame
    S.rect(36, 30, 64, 84, p["k"], 3)
    S.group()
    for y in (42, 54, 66):
        S.line([(38, y), (62, y)], 3, STEEL)
    S.circle(50, 20, 10, p["k"])
    S.circle(50, 20, 4, p["y"])
    S.group()
    # the plates flying off
    plate(S, 18, 40, 10, 7, p["s"])
    plate(S, 82, 54, 10, 7, p["s"])
    S.group()
    field(S, 30, 70, 10, 26, 8, 4, RED)
    field(S, 70, 70, 90, 26, -8, 4, BLUE)


@sym("mg_repel")  # Repel Wave: a red pole pushes, a car and a robot fly away down the aim
def _repel(S, p):
    horseshoe(S, 22, 56, 12)
    S.group()
    for r in (22, 32):
        S.arc(22, 46, r, -50, 50, 4, RED, steps=12)
    S.group()
    # a cartoon car tumbling away
    S.poly([(58, 30), (88, 22), (92, 38), (62, 46)], p["b"])
    S.circle(66, 48, 5, IRON)
    S.circle(86, 42, 5, IRON)
    S.group()
    S.poly(arrow(56, 74, 90, 70, 4, 9), p["w"])


@sym("mg_maelstrom")  # Iron Maelstrom: a vortex of field lines crushing cars into a ball of scrap over the block
def _maelstrom(S, p):
    S.poly(star(50, 50, 48, 36, 14), p["a"])
    S.group()
    for k, c in enumerate((RED, BLUE, RED)):
        S.arc(50, 70 - k * 12, 36 - k * 8, 160 + k * 20, 380 + k * 20, 4, c, steps=20)
    S.group()
    # the ball of scrap
    S.circle(50, 30, 16, IRON)
    plate(S, 42, 24, 7, 4, p["s"])
    plate(S, 58, 34, 7, 4, RED)
    plate(S, 50, 40, 6, 3, BLUE)
    S.group()
    # the block below
    for x, h in ((10, 22), (24, 14), (76, 18), (88, 24)):
        S.rect(x - 6, 92 - h, x + 6, 92, p["k"], 1)
