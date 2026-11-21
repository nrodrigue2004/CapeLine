"""The Reality path's symbols (2026-11-21: the Mystic's seventh path, the hero redraws the comic page the world is
printed on: comic panels, pencil sketches, rubber ducks, a panel flipped upside down, a sketched car, glitch cracks,
a cardboard what-if cut-out, and the page tearing open).

Same rules as symbols.py: ink.Sym primitives in a 0..100 box, cartoon shapes only, no text, no numerals, no real
brands, no blood. Palette keys as in symbols.py (w cream, y gold, o orange, r red, s steel, k dark steel, b blue,
g green, v violet, c cyan, n brown, a light accent, d dark accent). Everything is print: white paper, black ink,
the path's magenta and its comic yellow, halftone dots. Kept apart from Dark's ink blots (no drips) and Mind's
pink (no brains or waves).
"""

import math

from ink import arrow, star
from symbols import SYM

PAPER = (252, 248, 236, 255)
INK = (28, 22, 34, 255)
MAGENTA = (240, 40, 140, 255)
YELLOW = (255, 225, 40, 255)
CYAN = (40, 220, 255, 255)
CARD = (196, 150, 96, 255)
DUCK = (255, 215, 40, 255)
BEAK = (255, 130, 30, 255)


def sym(name):
    def deco(f):
        assert name not in SYM, "symbol drawn twice: " + name
        SYM[name] = f
        return f

    return deco


def dots(S, x0, y0, x1, y1, step, r, c):
    """A patch of halftone dots, growing toward the lower right."""
    y = y0
    j = 0
    while y <= y1:
        x = x0 + (step / 2 if j % 2 else 0)
        while x <= x1:
            t = ((x - x0) / max(1, x1 - x0) + (y - y0) / max(1, y1 - y0)) / 2
            S.circle(x, y, r * (0.5 + t), c)
            x += step
        y += step
        j += 1


def panel(S, x0, y0, x1, y1, fill=PAPER):
    """A comic panel: a paper card with a thick ink border."""
    S.rect(x0 - 3, y0 - 3, x1 + 3, y1 + 3, INK, 2)
    S.group()
    S.rect(x0, y0, x1, y1, fill, 1)


@sym("re_panelpop")  # Panel Pop: a little comic panel spinning out, a POW starburst where it lands
def _panelpop(S, p):
    S.poly(star(66, 60, 32, 18, 12, -80), YELLOW)
    S.group()
    S.poly(star(66, 60, 16, 9, 10, -80), MAGENTA)
    S.group()
    pts = [(12, 30), (40, 20), (46, 44), (18, 54)]
    S.poly([(x - 3, y - 3) for x, y in pts[:1]] + [(43, 17), (49, 47), (15, 57)], INK)
    S.group()
    S.poly(pts, PAPER)
    S.group()
    dots(S, 22, 30, 38, 44, 6, 1.6, MAGENTA)
    for x, y in ((56, 18), (88, 28), (90, 88)):
        S.circle(x, y, 3, INK)


@sym("re_unrealstep")  # Unreal Step: a pencil-sketch figure steps out through a wall, a dashed line behind it
def _unrealstep(S, p):
    S.rect(36, 10, 54, 90, p["s"], 2)
    S.group()
    for y in (26, 46, 66):
        S.line([(36, y), (54, y)], 2.5, p["k"])
    S.group()
    for x0 in (6, 16, 26):
        S.line([(x0, 70), (x0 + 6, 70)], 3, INK)
    S.group()
    # the sketch figure: an outline only, half through the wall
    S.circle(66, 26, 9, PAPER)
    S.group()
    S.arc(66, 26, 9, 0, 360, 3, INK)
    S.line([(66, 35), (62, 60)], 4, INK)
    S.line([(48, 44), (82, 40)], 4, INK)
    S.line([(62, 60), (50, 84)], 4, INK)
    S.line([(62, 60), (80, 82)], 4, INK)
    S.group()
    S.poly(arrow(70, 70, 94, 70, 4, 9), MAGENTA)


@sym("re_rubberreality")  # Rubber Reality: a robot redrawn as a squeaky rubber duck in a comic panel
def _rubberreality(S, p):
    panel(S, 10, 14, 90, 86, (255, 240, 248, 255))
    S.group()
    S.ell(24, 46, 72, 78, DUCK)
    S.circle(62, 40, 13, DUCK)
    S.group()
    S.poly([(72, 40), (88, 44), (72, 48)], BEAK)
    S.circle(64, 36, 2.8, INK)
    S.poly([(22, 56), (14, 48), (30, 52)], DUCK)
    S.group()
    for x, y in ((24, 24), (34, 20)):
        S.line([(x, y), (x + 4, y - 6)], 3, MAGENTA)


@sym("re_flippanel")  # Flip Panel: a panel of street turned upside down, a robot falling up out of it
def _flippanel(S, p):
    panel(S, 14, 54, 86, 86)
    S.group()
    dots(S, 20, 60, 80, 80, 8, 2, MAGENTA)
    S.group()
    # the upside-down robot: its head toward the sky
    S.rect(40, 12, 60, 34, p["s"], 4)
    S.circle(50, 40, 7, p["s"])
    S.group()
    S.circle(46, 22, 2.4, p["c"])
    S.circle(54, 22, 2.4, p["c"])
    S.group()
    S.poly(arrow(22, 50, 22, 18, 4, 9), YELLOW)
    S.poly(arrow(78, 50, 78, 18, 4, 9), YELLOW)


@sym("re_sketchdrop")  # Sketch Drop: a pencil-sketched car, half inked in, hurtling down on an arc
def _sketchdrop(S, p):
    S.arc(30, 90, 56, 200, 290, 3, INK)
    S.group()
    # the car: inked body on the right, the left half still a pencil outline
    S.poly([(30, 44), (84, 44), (88, 62), (26, 62)], MAGENTA)
    S.poly([(40, 44), (48, 30), (70, 30), (76, 44)], PAPER)
    S.group()
    S.line([(30, 44), (84, 44), (88, 62), (26, 62), (30, 44)], 3, INK)
    S.line([(40, 44), (48, 30), (70, 30), (76, 44)], 3, INK)
    S.group()
    S.circle(38, 64, 7, INK)
    S.circle(76, 64, 7, INK)
    S.group()
    S.circle(38, 64, 3, PAPER)
    S.circle(76, 64, 3, PAPER)
    S.group()
    # the pencil that drew it
    S.line([(8, 30), (24, 14)], 7, YELLOW)
    S.poly([(6, 32), (4, 38), (10, 34)], INK)


@sym("re_glitchslice")  # Glitch Slice: a diagonal crack of colour-shifted slabs cuts across the panel
def _glitchslice(S, p):
    for k, c in enumerate((CYAN, MAGENTA, YELLOW)):
        o = (k - 1) * 5
        S.poly([(10 + o, 82 + o), (22 + o, 90 + o), (90 + o, 22 + o), (78 + o, 14 + o)], c)
        S.group()
    for x, y, w in ((24, 34, 10), (64, 72, 12), (72, 28, 8), (30, 64, 7)):
        S.rect(x, y, x + w, y + w * 0.6, INK, 0)
    S.group()
    S.line([(14, 86), (86, 14)], 2.5, PAPER)


@sym("re_whatif")  # What-If Double: a cardboard cut-out of the hero on its stand, a question mark over it
def _whatif(S, p):
    S.rect(34, 26, 66, 88, CARD, 4)
    S.group()
    S.circle(50, 24, 13, CARD)
    S.group()
    S.rect(38, 46, 62, 66, MAGENTA, 3)
    S.circle(50, 24, 8, PAPER)
    S.group()
    S.line([(66, 88), (80, 70)], 5, CARD)
    S.group()
    # the question mark: a hook and a dot
    S.arc(80, 18, 8, 180, 450, 4, YELLOW)
    S.line([(80, 26), (80, 32)], 4, YELLOW)
    S.circle(80, 40, 3, YELLOW)


@sym("re_pagetear")  # Page Tear: the page rips open over a skyline, magenta behind, a building folding like paper
def _pagetear(S, p):
    S.rect(6, 8, 94, 92, MAGENTA, 4)
    S.group()
    dots(S, 12, 14, 88, 46, 8, 2, YELLOW)
    S.group()
    # the torn paper edge, jagged, across the top half
    zig = [(6, 52)]
    for i in range(9):
        zig.append((6 + (i + 1) * 9.8, 46 if i % 2 == 0 else 56))
    S.poly(zig + [(94, 92), (6, 92)], PAPER)
    S.group()
    S.line(zig, 3, INK)
    S.group()
    # the skyline printed on the page, one tower folding over like paper
    S.rect(16, 66, 30, 92, INK)
    S.rect(64, 70, 80, 92, INK)
    S.group()
    S.poly([(38, 92), (54, 92), (60, 62), (44, 58)], INK)
    S.poly([(44, 58), (60, 62), (66, 48)], p["s"])
    S.group()
    angle = math.radians(-30)
    S.circle(84 + 4 * math.cos(angle), 20, 3, PAPER)
