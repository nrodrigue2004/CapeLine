"""The Energy path's symbols (2026-11-21: the Elemental's ninth path, id Energy: magenta-white plasma, hexagon cells
of hard energy, flat kinetic shock rings, a white-hot core).

Same rules as symbols.py: ink.Sym primitives in a 0..100 box, cartoon shapes only, no text, no numerals, no real
brands, no blood. Palette keys as in symbols.py (w cream, y gold, o orange, r red, s steel, k dark steel, b blue,
g green, v violet, c cyan, n brown, a light accent, d dark accent). Energy is round plasma with a white core and
hexagons (never Volt's zigzag bolts, Light's prism rays or the Martial Artist's gold ki flame), and every symbol keeps
the white-hot core so the set reads as its own on the magenta disc.
"""

import math

from ink import arrow, star
from symbols import SYM

PLASMA = (250, 40, 225, 255)  # Config.Abilities.setColor.Energy
HOT = (255, 230, 250, 255)  # the white-hot core (Config.Fx.energy.hot)
DEEP = (120, 20, 120, 255)  # a deep plasma shadow


def sym(name):
    def deco(f):
        assert name not in SYM, "symbol drawn twice: " + name
        SYM[name] = f
        return f

    return deco


def hexagon(S, x, y, r, c, rot=30):
    """A filled hexagon of circumradius r."""
    S.poly([(x + r * math.cos(math.radians(rot + k * 60)), y + r * math.sin(math.radians(rot + k * 60))) for k in range(6)], c)


def orb(S, x, y, r):
    """A plasma orb: a magenta glow with a white-hot core."""
    S.circle(x, y, r, PLASMA)
    S.group()
    S.circle(x - r * 0.12, y - r * 0.12, r * 0.55, HOT)


@sym("en_bolt")  # Kinetic Bolt: a plasma orb with a white core flies right on a tapered plasma tail
def _bolt(S, p):
    S.poly([(8, 50), (60, 32), (60, 68)], p["a"])
    S.group()
    S.poly([(20, 50), (60, 40), (60, 60)], HOT)
    S.group()
    orb(S, 64, 50, 20)
    S.group()
    S.circle(70, 44, 4, p["w"])


@sym("en_bound")  # Pulse Bound: a hero springs up off two flat shock rings on the ground
def _bound(S, p):
    S.ell(14, 78, 86, 94, PLASMA)
    S.ell(28, 82, 72, 90, HOT)
    S.group()
    S.circle(50, 18, 8, p["w"])
    S.poly([(42, 28), (58, 28), (62, 48), (70, 62), (60, 64), (50, 52), (40, 64), (30, 62), (38, 48)], p["w"])
    S.group()
    S.poly(arrow(50, 76, 50, 62, 4, 7), HOT)


@sym("en_sink")  # Kinetic Sink: arrows of incoming hits drawn into a glowing hero, a meter-like halo round it
def _sink(S, p):
    S.arc(50, 52, 40, 0, 360, 5, PLASMA, steps=32)
    S.group()
    for a in (200, 260, 320, 20):
        r = math.radians(a)
        x0, y0 = 50 + 44 * math.cos(r), 52 + 44 * math.sin(r)
        x1, y1 = 50 + 22 * math.cos(r), 52 + 22 * math.sin(r)
        S.poly(arrow(x0, y0, x1, y1, 3, 7), p["w"])
    S.group()
    orb(S, 50, 52, 14)


@sym("en_pitch")  # Primed Pitch: a glowing car flies in an arc and bursts in a star of plasma
def _pitch(S, p):
    S.poly(star(76, 70, 20, 10, 9), PLASMA)
    S.group()
    S.circle(76, 70, 7, HOT)
    S.group()
    S.arc(50, 70, 34, 200, 300, 3, p["a"], steps=12)
    S.group()
    # the primed car, outlined in plasma: a body, a cabin and two wheels
    S.rect(10, 30, 50, 44, PLASMA, 4)
    S.rect(18, 20, 40, 32, PLASMA, 4)
    S.rect(13, 32, 47, 42, p["b"], 3)
    S.rect(21, 23, 37, 31, HOT, 2)
    S.circle(20, 45, 5, DEEP)
    S.circle(40, 45, 5, DEEP)


@sym("en_lance")  # Energy Lance: a spear of white light in a magenta sheath pierces a robot head
def _lance(S, p):
    S.rect(62, 30, 88, 54, p["s"], 4)
    S.rect(66, 38, 84, 43, DEEP)
    S.group()
    S.poly([(6, 66), (80, 38), (84, 42), (10, 72)], PLASMA)
    S.group()
    S.poly([(10, 67), (92, 36), (12, 70)], HOT)
    S.group()
    S.poly(star(92, 36, 9, 4, 6), p["w"])


@sym("en_hex")  # Hex Barrier: a wall of hexagon cells stops two shots
def _hex(S, p):
    for x, y in ((50, 50), (34, 32), (66, 32), (34, 68), (66, 68)):
        hexagon(S, x, y, 11, PLASMA)
    S.group()
    for x, y in ((50, 50), (34, 32), (66, 32), (34, 68), (66, 68)):
        hexagon(S, x, y, 6, HOT)
    S.group()
    S.poly(star(14, 40, 8, 4, 6), p["y"])
    S.poly(star(14, 64, 8, 4, 6), p["y"])


@sym("en_bright")  # Burn Bright: a fist blazing with magenta flame, a little burst on its knuckles
def _bright(S, p):
    for k, x in enumerate((30, 50, 70)):
        S.poly([(x - 9, 66), (x, 10 + k % 2 * 10), (x + 9, 66)], PLASMA)
    S.group()
    S.poly([(40, 66), (50, 30), (60, 66)], HOT)
    S.group()
    S.rect(30, 58, 70, 90, p["w"], 7)
    S.group()
    for x in (38, 50, 62):
        S.line([(x, 60), (x, 70)], 3, DEEP)


@sym("en_nova")  # Go Nova: a white sun bursts over the block, rings racing out over the street
def _nova(S, p):
    S.poly(star(50, 42, 46, 30, 16), PLASMA)
    S.group()
    S.circle(50, 42, 18, HOT)
    S.group()
    S.ell(8, 80, 92, 96, p["a"])
    S.ell(22, 84, 78, 92, PLASMA)
    S.group()
    for x, h in ((12, 16), (24, 10), (78, 12), (90, 18)):
        S.rect(x - 5, 84 - h, x + 5, 84, p["k"], 1)
