"""The Gale path's symbols (2026-11-23: the Elemental's tenth path, id Gale, Hero Pass season 2's free path: wind and
air, mint-white streaks, curls of wind, puff rings, a travelling tornado).

Same rules as symbols.py: ink.Sym primitives in a 0..100 box, cartoon shapes only, no text, no numerals, no real
brands, no blood. Palette keys as in symbols.py (w cream, y gold, o orange, r red, s steel, k dark steel, b blue,
g green, v violet, c cyan, n brown, a light accent, d dark accent). Gale is curled streaks of air (never Frost's
snowflakes, Tide's waves or Space's stars), and every symbol keeps a sky-white curl so the set reads as its own on the
mint disc.
"""

import math

from ink import arrow
from symbols import SYM

AIR = (170, 240, 200, 255)  # Config.Abilities.setColor.Gale
SKY = (235, 250, 255, 255)  # Config.Fx.gale.sky
DEEP = (60, 130, 110, 255)  # a deep wind shadow


def sym(name):
    def deco(f):
        assert name not in SYM, "symbol drawn twice: " + name
        SYM[name] = f
        return f

    return deco


def curl(S, x, y, r, c, w=5, a0=0, sweep=300):
    """A hooked curl of wind: an arc that tightens into a hook."""
    S.arc(x, y, r, a0, a0 + sweep, w, c, steps=20)
    a = math.radians(a0 + sweep)
    S.arc(x + r * 0.5 * math.cos(a), y + r * 0.5 * math.sin(a), r * 0.5, a0 + sweep, a0 + sweep + 200, w, c, steps=12)


def streaks(S, x0, x1, ys, c, w=5):
    for y in ys:
        S.line([(x0, y), (x1, y)], w, c)


@sym("ga_dart")  # Gust Dart: a dart of packed air flies right, streaks and a curl behind it
def _dart(S, p):
    streaks(S, 8, 40, (38, 50, 62), AIR)
    S.group()
    S.poly([(40, 40), (90, 50), (40, 60), (50, 50)], SKY)
    S.group()
    curl(S, 26, 50, 10, p["w"], 4)


@sym("ga_jet")  # Jet Stream: a hero rides a long jet of wind across the disc
def _jet(S, p):
    S.poly([(4, 78), (70, 56), (74, 66), (8, 90)], AIR)
    S.group()
    S.poly([(10, 80), (70, 60), (12, 86)], SKY)
    S.group()
    S.circle(70, 26, 8, p["w"])
    S.poly([(62, 36), (76, 34), (84, 52), (66, 56)], p["w"])
    S.group()
    S.poly(arrow(30, 30, 52, 22, 3, 7), p["w"])


@sym("ga_eye")  # Calm Eye: a hero stands still in the middle of a ring of whirling wind
def _eye(S, p):
    S.arc(50, 54, 38, 20, 320, 6, AIR, steps=28)
    S.arc(50, 54, 28, 200, 500, 5, SKY, steps=24)
    S.group()
    S.circle(50, 38, 7, p["w"])
    S.poly([(43, 46), (57, 46), (60, 70), (40, 70)], p["w"])


@sym("ga_updraft")  # Updraft: a robot head thrown up on a column of rising air
def _updraft(S, p):
    S.poly([(30, 94), (70, 94), (62, 40), (38, 40)], AIR)
    S.group()
    for y in (80, 64, 50):
        S.poly(arrow(50, y + 10, 50, y - 6, 3, 6), SKY)
    S.group()
    S.rect(36, 10, 64, 32, p["s"], 4)
    S.rect(40, 18, 60, 23, DEEP)


@sym("ga_front")  # Pressure Front: a flat wall of air shoves two robot heads back
def _front(S, p):
    S.rect(14, 14, 30, 86, AIR, 4)
    S.rect(18, 20, 26, 80, SKY, 3)
    S.group()
    streaks(S, 32, 50, (30, 50, 70), p["w"], 4)
    S.group()
    S.rect(56, 22, 80, 42, p["s"], 3)
    S.rect(60, 58, 84, 78, p["s"], 3)
    S.rect(60, 29, 76, 33, DEEP)
    S.rect(64, 65, 80, 69, DEEP)


@sym("ga_vacuum")  # Low Pressure: streaks of air sucked into a dark pocket from every side
def _vacuum(S, p):
    S.circle(50, 50, 16, DEEP)
    S.circle(50, 50, 8, SKY)
    S.group()
    for a in range(0, 360, 60):
        r = math.radians(a)
        S.poly(arrow(50 + 44 * math.cos(r), 50 + 44 * math.sin(r), 50 + 22 * math.cos(r), 50 + 22 * math.sin(r), 3, 6),
               AIR)


@sym("ga_fair")  # Fair Wind: two curls of wind sweep in behind a running figure
def _fair(S, p):
    curl(S, 26, 40, 14, AIR, 6, 90, 260)
    curl(S, 22, 70, 10, SKY, 5, 90, 260)
    S.group()
    S.circle(66, 24, 8, p["w"])
    S.poly([(58, 34), (72, 34), (78, 58), (90, 74), (80, 78), (68, 62), (58, 80), (48, 76), (60, 56)], p["w"])


@sym("ga_funnel")  # Howling Funnel: a tornado funnel with a car and bricks whirling round it
def _funnel(S, p):
    S.poly([(14, 10), (86, 10), (60, 58), (54, 92), (46, 92), (40, 58)], AIR)
    S.group()
    for y, w in ((22, 30), (38, 20), (54, 11), (70, 6)):
        S.line([(50 - w, y), (50 + w, y + 4)], 4, SKY)
    S.group()
    S.rect(70, 50, 92, 60, p["r"], 3)
    S.circle(74, 62, 3, p["k"])
    S.circle(88, 62, 3, p["k"])
    S.rect(8, 64, 20, 72, p["n"], 1)
    S.rect(12, 40, 22, 47, p["n"], 1)
