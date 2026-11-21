"""The rework's symbols (2026-11-21, nate: "Spirit abilites are kinda lame.", the "Mix" pick): Space (id Pulse, was
Gravity) and Soul (id Spirit). Each move whose meaning changed gets a new cell on a fresh sheet (icons.py REWORK);
the old cells stay on their uploaded sheets untouched.

Same rules as symbols.py: ink.Sym primitives in a 0..100 box, cartoon shapes only, no text, no numerals, no faces,
no real brands, no blood. Palette keys as in symbols.py (w cream, y gold, o orange, r red, s steel, k dark steel,
b blue, g green, v violet, c cyan, n brown, a light accent, d dark accent). Space draws night-sky cuts, portals and
stars (apart from Gravity's old magnets and vortex rings); Soul draws spark cores, ghost hands and ghost flames
(apart from Light's rays and Mind's eyes). The robots' cores are glowing machine hearts: nothing gory.
"""

import math

from ink import arcpts, arrow, flame, star
from symbols import SYM, speedlines


def sym(name):
    def deco(f):
        assert name not in SYM, "symbol drawn twice: " + name
        SYM[name] = f
        return f

    return deco


def core(S, p, x, y, r, glow="c"):
    """A robot's spark core: a bolt-headed ring with a bright heart."""
    S.circle(x, y, r, p["s"])
    S.circle(x, y, r * 0.66, p[glow])
    S.group()
    S.circle(x, y, r * 0.3, p["w"])


def robot(S, p, x, y, s=1.0):
    """A small boxy robot: head, body, two eyes."""
    S.rect(x - 12 * s, y - 8 * s, x + 12 * s, y + 20 * s, p["s"], 4 * s)
    S.rect(x - 9 * s, y - 24 * s, x + 9 * s, y - 9 * s, p["s"], 3 * s)
    S.group()
    S.circle(x - 4 * s, y - 17 * s, 2.2 * s, p["k"])
    S.circle(x + 4 * s, y - 17 * s, 2.2 * s, p["k"])


def portal(S, p, x, y, rx, ry):
    """An upright portal: a rim of light round a hole of night with a star in it."""
    S.ell(x - rx - 4, y - ry - 4, x + rx + 4, y + ry + 4, p["a"])
    S.ell(x - rx, y - ry, x + rx, y + ry, p["k"])
    S.group()
    S.poly(star(x, y, min(rx, ry) * 0.45, min(rx, ry) * 0.16, 4), p["w"])


# ---------------------------------------------------------------- Space


@sym("sp_shards")  # Star Shards: three dark splinters of night sky fanning out, stars inside
def _shards(S, p):
    for ang in (-24, 0, 24):
        a = math.radians(ang)
        x1, y1 = 18 + math.cos(a) * 70, 54 + math.sin(a) * 70
        nx, ny = -math.sin(a) * 6, math.cos(a) * 6
        S.poly([(22, 54), (x1 - nx, y1 - ny), (x1 + 6 * math.cos(a), y1 + 6 * math.sin(a)), (x1 + nx, y1 + ny)], p["k"])
    S.group()
    for x, y in ((62, 32), (70, 56), (60, 76)):
        S.poly(star(x, y, 5, 2, 4), p["w"])


@sym("sp_fold")  # Fold Strike: a page of space creased in two, the hero blinking from one fold to the other
def _fold(S, p):
    S.poly([(10, 24), (50, 34), (50, 86), (10, 76)], p["k"])
    S.poly([(50, 34), (90, 24), (90, 76), (50, 86)], p["d"])
    S.group()
    S.line([(50, 30), (50, 90)], 4, p["w"])
    S.group()
    S.circle(26, 50, 7, p["a"])
    S.circle(74, 50, 7, p["w"])
    S.group()
    S.poly(arrow(32, 64, 70, 64, 3, 8), p["y"])


@sym("sp_gate")  # Portal Gate: two portals, an arrow going into one and out of the other
def _gate(S, p):
    portal(S, p, 24, 52, 14, 28)
    S.group()
    portal(S, p, 76, 52, 14, 28)
    S.group()
    S.poly(arrow(4, 84, 30, 84, 3, 7), p["y"])
    S.poly(arrow(70, 84, 96, 84, 3, 7), p["y"])


@sym("sp_wormhole")  # Wormhole: rings shrinking into a hole, a robot tumbling in
def _wormhole(S, p):
    for r, c in ((42, "a"), (32, "d"), (22, "a"), (12, "k")):
        S.ell(50 - r, 58 - r * 0.45, 50 + r, 58 + r * 0.45, p[c])
    S.group()
    robot(S, p, 68, 30, 0.6)
    S.group()
    S.line(arcpts(50, 58, 30, 200, 320, steps=10, ry=14), 3, p["w"])


@sym("sp_riftburst")  # Rift Burst: space cracking like glass round a point, shards flying out
def _riftburst(S, p):
    S.circle(50, 52, 14, p["k"])
    S.group()
    for k in range(7):
        a = math.radians(k * 51 + 10)
        S.line([(50 + math.cos(a) * 14, 52 + math.sin(a) * 14), (50 + math.cos(a) * 40, 52 + math.sin(a) * 40)], 4,
               p["a"])
    S.group()
    for k in range(4):
        a = math.radians(k * 90 + 40)
        x, y = 50 + math.cos(a) * 44, 52 + math.sin(a) * 44
        S.poly([(x - 5, y - 3), (x + 5, y - 5), (x + 3, y + 5)], p["k"])
    S.poly(star(50, 52, 6, 2, 4), p["w"])


@sym("sp_zeropoint")  # Zero Point: a hero floating loose over a ring, stars drifting round
def _zeropoint(S, p):
    S.ell(18, 78, 82, 92, p["a"])
    S.group()
    S.circle(50, 26, 9, p["w"])
    S.rect(40, 36, 60, 62, p["w"], 6)
    S.line([(42, 40), (22, 30)], 6, p["w"])
    S.line([(58, 40), (78, 30)], 6, p["w"])
    S.group()
    for x, y in ((16, 50), (84, 56), (30, 12), (74, 12)):
        S.poly(star(x, y, 6, 2, 4), p["y"])


@sym("sp_pocket")  # Pocket Dimension: a robot sealed in a sphere of night, lifted high, an arrow up
def _pocket(S, p):
    S.circle(50, 40, 32, p["k"])
    S.group()
    robot(S, p, 50, 44, 0.75)
    S.group()
    S.arc(50, 40, 32, 200, 340, 4, p["a"], steps=12)
    S.poly(star(26, 22, 4, 1.5, 4), p["w"])
    S.group()
    S.poly(arrow(50, 96, 50, 76, 4, 8), p["y"])


@sym("sp_blackrift")  # Black Rift: a jagged tear in the sky over a breaking skyline
def _blackrift(S, p):
    S.poly([(6, 96), (6, 74), (20, 74), (20, 66), (32, 66), (34, 78), (66, 78), (68, 62), (82, 62), (84, 74), (94, 74),
            (94, 96)], p["s"])
    S.group()
    S.poly([(50, 6), (60, 20), (54, 30), (66, 44), (52, 58), (44, 44), (36, 32), (44, 22)], p["a"])
    S.poly([(50, 12), (56, 22), (50, 30), (60, 43), (51, 52), (46, 42), (40, 32), (46, 23)], p["k"])
    S.group()
    for x, y in ((26, 58), (76, 52), (40, 66)):
        S.poly([(x - 4, y - 3), (x + 4, y - 4), (x + 3, y + 3), (x - 3, y + 4)], p["s"])
    S.poly(star(50, 36, 4, 1.5, 4), p["w"])


# ---------------------------------------------------------------- Soul


@sym("so_palm")  # Phantom Palm: an open palm with a see-through ghost palm flying on past it
def _palm(S, p):
    S.rect(14, 40, 40, 74, p["w"], 8)
    for i in range(4):
        S.rect(16 + i * 6, 24 + abs(i - 1.5) * 3, 21 + i * 6, 42, p["w"], 2)
    S.group()
    S.rect(54, 30, 84, 66, p["a"], 9)
    for i in range(4):
        S.rect(56 + i * 7, 14 + abs(i - 1.5) * 3, 62 + i * 7, 32, p["a"], 2)
    S.group()
    speedlines(S, p, 40, 80, 70, n=2, gap=7)


@sym("so_exodus")  # Out of Body: a grey kneeling husk, its glowing soul rising up out of it on a thread
def _exodus(S, p):
    S.rect(18, 62, 42, 92, p["s"], 6)
    S.circle(30, 54, 8, p["s"])
    S.group()
    S.line([(30, 70), (62, 34)], 3, p["c"])
    S.group()
    S.circle(68, 20, 9, p["a"])
    S.rect(58, 30, 78, 56, p["a"], 6)
    S.group()
    S.circle(30, 72, 3, p["c"])


@sym("so_double")  # Spectral Double: the hero and a see-through copy beside it, both striking
def _double(S, p):
    S.circle(34, 26, 9, p["w"])
    S.rect(24, 36, 44, 70, p["w"], 6)
    S.group()
    S.circle(64, 30, 9, p["a"])
    S.rect(54, 40, 74, 74, p["a"], 6)
    S.group()
    S.poly(arrow(44, 50, 70, 50, 3, 7), p["y"])
    S.poly(arrow(74, 56, 96, 56, 3, 7), p["c"])


@sym("so_chains")  # Soul Chains: a ghostly chain hooked through two robots' cores, dragging them in
def _chains(S, p):
    core(S, p, 24, 60, 12)
    S.group()
    core(S, p, 76, 40, 12)
    S.group()
    for i in range(5):
        t = (i + 0.5) / 5
        x, y = 30 + t * 40, 58 - t * 16
        S.ell(x - 5, y - 3.5, x + 5, y + 3.5, p["a"])
    S.group()
    S.poly(arrow(50, 86, 24, 86, 3, 7), p["y"])


@sym("so_soulfire")  # Soul Fire: a cold ghost flame on a core, jumping to a second core
def _soulfire(S, p):
    S.poly(flame(30, 40, 44), p["w"])
    S.group()
    core(S, p, 30, 72, 13)
    S.group()
    S.poly(flame(74, 50, 28), p["c"])
    S.group()
    core(S, p, 74, 74, 9)
    S.group()
    S.line(arcpts(52, 40, 16, 200, 340, steps=10), 3, p["y"])


@sym("so_harvest")  # Soul Harvest: a reaper's crescent of ghost light with cores flying into a heart
def _harvest(S, p):
    S.arc(50, 56, 34, 160, 330, 8, p["a"], steps=16)
    S.group()
    S.poly([(50, 56), (40, 46), (44, 38), (50, 44), (56, 38), (60, 46)], p["r"])
    S.group()
    for x, y in ((16, 20), (84, 22), (82, 80)):
        core(S, p, x, y, 7)


@sym("so_corerip")  # Core Rip: a ghost hand pulling a glowing core out of a robot's chest
def _corerip(S, p):
    robot(S, p, 30, 58, 1.0)
    S.group()
    core(S, p, 60, 46, 10)
    S.group()
    S.rect(70, 36, 92, 56, p["a"], 6)
    S.group()
    S.poly(arrow(40, 76, 88, 76, 3, 8), p["y"])


@sym("so_colossus")  # Soul Colossus: a giant ghost with two fists over a skyline, cores streaming up into it
def _colossus(S, p):
    S.rect(6, 80, 94, 96, p["s"], 2)
    S.group()
    S.rect(30, 26, 70, 62, p["a"], 10)
    S.circle(50, 16, 12, p["a"])
    S.circle(20, 52, 11, p["a"])
    S.circle(80, 52, 11, p["a"])
    S.group()
    S.circle(45, 15, 2.5, p["c"])
    S.circle(55, 15, 2.5, p["c"])
    S.group()
    for x in (34, 50, 66):
        core(S, p, x, 72, 5)
