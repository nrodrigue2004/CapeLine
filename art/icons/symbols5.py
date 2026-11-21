"""The Time path's symbols (2026-11-21: the Mystic's fifth path: clock hands, gears, sand, rewinds, a stopped clock).

Same rules as symbols.py: ink.Sym primitives in a 0..100 box, cartoon shapes only, no text, no numerals, no faces,
no real brands, no blood. Palette keys as in symbols.py (w cream, y gold, o orange, r red, s steel, k dark steel,
b blue, g green, v violet, c cyan, n brown, a light accent, d dark accent). Every one is drawn apart from Light's
(rays, halos), Mind's (eyes, sigils) and Bullet Time's (a bullet and slowed lines).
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


def clock(S, p, x, y, r, minute=0, hour=90, face="w", rim="y"):
    """A clock face: a rim, four ticks, two hands at the given angles (degrees, 0 = twelve, clockwise)."""
    S.circle(x, y, r, p[rim])
    S.circle(x, y, r * 0.84, p[face])
    S.group()
    for k in range(4):
        a = math.radians(k * 90 - 90)
        S.line([(x + math.cos(a) * r * 0.62, y + math.sin(a) * r * 0.62),
                (x + math.cos(a) * r * 0.78, y + math.sin(a) * r * 0.78)], 3, p["k"])
    for ang, length, w in ((minute, 0.7, 3.5), (hour, 0.45, 5)):
        a = math.radians(ang - 90)
        S.line([(x, y), (x + math.cos(a) * r * length, y + math.sin(a) * r * length)], w, p["k"])
    S.circle(x, y, max(2.5, r * 0.08), p["k"])


def gear(S, x, y, r, teeth, c, hole):
    """A gear wheel: square teeth round a disc and a hole in the middle."""
    pts = []
    for k in range(teeth * 2):
        a0 = math.radians(k * 180 / teeth)
        a1 = math.radians((k + 1) * 180 / teeth)
        rr = r if k % 2 == 0 else r * 0.78
        pts += [(x + math.cos(a0) * rr, y + math.sin(a0) * rr), (x + math.cos(a1) * rr, y + math.sin(a1) * rr)]
    S.poly(pts, c)
    S.circle(x, y, r * 0.3, hole)


@sym("t_secondhand")  # Second Hand: a clock hand flying right, its ghost echo behind it
def _secondhand(S, p):
    S.poly(arrow(20, 64, 60, 64, 4, 8), p["a"])
    S.group()
    S.poly(arrow(40, 40, 88, 40, 6, 12), p["y"])
    S.circle(40, 40, 6, p["k"])
    S.group()
    speedlines(S, p, 6, 40, 26, n=3, gap=8)


@sym("t_skip")  # Skip Ahead: a body outline left behind, a dotted gap, the hero further on
def _skip(S, p):
    S.circle(22, 30, 8, p["a"])
    S.rect(14, 40, 30, 70, p["a"], 5)
    S.group()
    for x in (40, 48, 56):
        S.circle(x, 54, 3, p["w"])
    S.group()
    S.circle(76, 30, 9, p["w"])
    S.rect(67, 41, 85, 72, p["w"], 5)
    S.group()
    S.poly(arrow(36, 82, 86, 82, 4, 9), p["y"])


@sym("t_dome")  # Dilation Dome: a dome with a bullet stalled inside it and slow ripples
def _dome(S, p):
    S.poly(arcpts(50, 78, 40, 180, 360, steps=24) + [(90, 78), (10, 78)], p["a"])
    S.group()
    S.arc(50, 78, 30, 200, 340, 3, p["w"], steps=16)
    S.arc(50, 78, 20, 210, 330, 3, p["w"], steps=12)
    S.group()
    S.poly([(38, 56), (58, 50), (64, 56), (58, 62)], p["s"])
    S.group()
    S.rect(8, 78, 92, 86, p["k"], 3)


@sym("t_frozen")  # Frozen Moment: a still frame's four corners round a robot mid-step, a pause mark over it
def _frozen(S, p):
    S.rect(36, 34, 64, 70, p["s"], 6)
    S.circle(50, 26, 9, p["s"])
    S.group()
    for x0, y0, dx, dy in ((14, 14, 1, 1), (86, 14, -1, 1), (14, 88, 1, -1), (86, 88, -1, -1)):
        S.line([(x0, y0 + dy * 16), (x0, y0), (x0 + dx * 16, y0)], 6, p["w"])
    S.group()
    S.rect(42, 44, 47, 60, p["a"], 1)
    S.rect(53, 44, 58, 60, p["a"], 1)


@sym("t_rewind")  # Rewind: a clock with a big arrow curling backwards round it
def _rewind(S, p):
    clock(S, p, 50, 54, 26, minute=300, hour=210)
    S.group()
    S.line(arcpts(50, 54, 38, 300, 420, steps=14), 6, p["y"])
    a = math.radians(300)
    tx, ty = 50 + math.cos(a) * 38, 54 + math.sin(a) * 38
    S.poly([(tx - 10, ty - 2), (tx + 6, ty - 10), (tx + 4, ty + 8)], p["y"])


@sym("t_quicken")  # Quickening: two meshed gears with speed lines and a winged clock hand
def _quicken(S, p):
    gear(S, 38, 56, 22, 8, p["y"], p["k"])
    S.group()
    gear(S, 70, 38, 14, 6, p["a"], p["k"])
    S.group()
    speedlines(S, p, 6, 80, 40, n=2, gap=8)
    S.poly(arrow(60, 76, 92, 64, 3, 8), p["w"])


@sym("t_rust")  # Rust of Ages: a bolt head breaking into rust flakes, years blowing across it
def _rust(S, p):
    S.poly([(30, 30), (60, 30), (72, 50), (60, 70), (30, 70), (18, 50)], p["s"])
    S.group()
    for x, y, r in ((62, 40, 6), (54, 60, 5), (36, 46, 4), (44, 62, 3)):
        S.circle(x, y, r, p["o"])
    S.group()
    for x, y in ((80, 30), (88, 46), (82, 62), (92, 72)):
        S.poly([(x - 4, y - 3), (x + 4, y - 4), (x + 3, y + 3), (x - 3, y + 4)], p["o"])
    S.group()
    speedlines(S, p, 6, 86, 30, n=2, gap=7)


@sym("t_zerohour")  # Zero Hour: a great clock at twelve over a cracked, still street, frozen sparks round it
def _zerohour(S, p):
    S.poly([(6, 80), (28, 74), (44, 84), (62, 74), (80, 84), (94, 78), (94, 96), (6, 96)], p["k"])
    S.group()
    clock(S, p, 50, 40, 30, minute=0, hour=0)
    S.group()
    for x, y in ((14, 18), (86, 18), (12, 62), (88, 60)):
        S.poly(star(x, y, 7, 3, 4), p["a"])
