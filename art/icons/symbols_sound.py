"""The Sound path's symbols (2026-11-21: the Elemental's seventh path: sound-wave rings, equalizer bars, speaker
cones, musical notes, glass shattering).

Same rules as symbols.py: ink.Sym primitives in a 0..100 box, cartoon shapes only, no text, no numerals, no real
brands, no blood. Palette keys as in symbols.py (w cream, y gold, o orange, r red, s steel, k dark steel, b blue,
g green, v violet, c cyan, n brown, a light accent, d dark accent). Sound waves are open arcs (never Volt's zigzag
bolts or Tide's curling waves), the equalizer bars are flat rounded bars, the notes are cartoon eighth notes, and the
path's lime accent marks the wave fronts so the set reads as its own on the violet disc.
"""

import math

from ink import arrow, star
from symbols import SYM

LIME = (170, 255, 80, 255)  # the path's accent (Config.Fx.paths.Sound.accent): wave fronts, the drop
GRILLE = (46, 34, 66, 255)  # a speaker's dark grille and cone


def sym(name):
    def deco(f):
        assert name not in SYM, "symbol drawn twice: " + name
        SYM[name] = f
        return f

    return deco


def waves(S, x, y, r0, step, n, a0, a1, w, c):
    """Open sound-wave arcs going out from (x, y): n arcs, each step further, between angles a0 and a1."""
    for k in range(n):
        S.arc(x, y, r0 + k * step, a0, a1, w, c, steps=16)


def note(S, x, y, s, c):
    """A cartoon eighth note: an oval head, a stem up its right side and a flag curling off the top."""
    S.ell(x - s, y - s * 0.72, x + s, y + s * 0.72, c)
    S.line([(x + s * 0.85, y - s * 0.2), (x + s * 0.85, y - s * 3.2)], max(2.5, s * 0.42), c)
    S.line([(x + s * 0.85, y - s * 3.2), (x + s * 1.9, y - s * 2.5), (x + s * 2.1, y - s * 1.7)], max(2.5, s * 0.4), c)


def speaker(S, x, y, r, p):
    """A round speaker seen face on: a cream rim, the dark cone, the dust cap."""
    S.circle(x, y, r, p["w"])
    S.circle(x, y, r * 0.78, GRILLE)
    S.circle(x, y, r * 0.3, p["s"])


def bars(S, x0, y_base, heights, w, gap, c):
    """Equalizer bars standing on a base line, rounded tops."""
    for i, h in enumerate(heights):
        x = x0 + i * (w + gap)
        S.rect(x, y_base - h, x + w, y_base, c, 2.5)


@sym("so_clap")  # Sonic Clap: two palms meet and a flat ring of sound bursts from between them
def _clap(S, p):
    S.poly(star(50, 48, 22, 13, 10), p["a"])
    S.group()
    # the two palms, fingers up, tilted toward each other
    S.poly([(20, 84), (22, 52), (26, 22), (34, 20), (36, 40), (44, 46), (42, 84)], p["w"])
    S.poly([(80, 84), (78, 52), (74, 22), (66, 20), (64, 40), (56, 46), (58, 84)], p["w"])
    S.group()
    waves(S, 50, 46, 10, 9, 3, -50, 50, 4, LIME)
    waves(S, 50, 46, 10, 9, 3, 130, 230, 4, LIME)


@sym("so_supersonic")  # Supersonic: a hero streaks ahead through a vapour cone, boom rings behind
def _supersonic(S, p):
    # the vapour cone, its point at the hero
    S.poly([(64, 50), (20, 22), (14, 50), (20, 78)], p["a"])
    S.group()
    for x, r in ((18, 26), (32, 20), (46, 13)):
        S.arc(x, 50, r, -70, 70, 4, LIME, steps=14)
    S.group()
    # the hero, flying flat out
    S.circle(80, 46, 8, p["w"])
    S.poly([(72, 44), (50, 46), (50, 56), (72, 56)], p["w"])
    S.group()
    S.line([(56, 52), (42, 64)], 5, p["w"])


@sym("so_bassdrop")  # Bass Drop: a boot stamps on a speaker cone and a heavy ring of bass rolls out
def _bassdrop(S, p):
    S.ell(6, 70, 94, 92, p["a"])
    S.group()
    S.ell(16, 74, 84, 88, GRILLE)
    S.ell(36, 77, 64, 85, p["s"])
    S.group()
    # the boot coming down
    S.poly([(40, 10), (60, 10), (60, 52), (76, 56), (78, 68), (40, 68)], p["w"])
    S.group()
    S.poly(arrow(24, 22, 24, 52, 4, 9), LIME)
    S.poly(arrow(88, 22, 88, 52, 4, 9), LIME)


@sym("so_shriek")  # Shatter Shriek: a cone of rings blasts from a screaming mouth into a pane that cracks apart
def _shriek(S, p):
    # the mouth: a wide open oval with a cream rim
    S.ell(8, 34, 36, 66, p["w"])
    S.ell(13, 40, 31, 60, GRILLE)
    S.group()
    waves(S, 18, 50, 18, 9, 3, -32, 32, 5, LIME)
    S.group()
    # the pane, broken into shards flying apart
    for pts in (((70, 14), (90, 14), (86, 40), (72, 34)), ((68, 40), (84, 46), (90, 70), (70, 62)),
                ((72, 68), (90, 76), (86, 90), (68, 86))):
        S.poly(list(pts), p["c"])
    S.group()
    S.line([(64, 30), (58, 24)], 3, p["w"])
    S.line([(64, 72), (58, 80)], 3, p["w"])


@sym("so_resonance")  # Resonance: a tuning fork rings over a wall that shivers and cracks
def _resonance(S, p):
    # the wall behind: three courses of bricks, a crack through it
    for y in (58, 72, 86):
        S.rect(10, y - 12, 90, y, p["a"], 2)
    S.group()
    S.line([(56, 46), (48, 62), (58, 74), (50, 88)], 4, GRILLE)
    S.group()
    # the fork: two prongs and a handle
    S.line([(42, 6), (42, 34), (50, 42), (58, 34), (58, 6)], 7, p["s"])
    S.line([(50, 42), (50, 58)], 7, p["s"])
    S.group()
    for side in (-1, 1):
        S.arc(50, 22, 18, 90 - side * 90 - 30, 90 - side * 90 + 30, 4, LIME, steps=10)
        S.arc(50, 22, 27, 90 - side * 90 - 30, 90 - side * 90 + 30, 4, LIME, steps=10)


@sym("so_echo")  # Echo Pulse: a sonar dish of rings, two robot outlines found through a wall
def _echo(S, p):
    S.circle(50, 50, 44, p["a"])
    S.group()
    for r in (16, 28, 40):
        S.arc(50, 50, r, 0, 360, 3, LIME, steps=28)
    S.group()
    # the sweep line
    S.line([(50, 50), (50 + 40 * math.cos(math.radians(-40)), 50 + 40 * math.sin(math.radians(-40)))], 4, p["w"])
    S.group()
    # two found blips with their bright rims
    for x, y in ((70, 34), (30, 66)):
        S.circle(x, y, 7, p["w"])
        S.circle(x, y, 3.5, LIME)


@sym("so_shield")  # Sonic Shield: a dome of ringing sound, a shot bouncing back off it
def _shield(S, p):
    for r in (40, 30):
        S.arc(50, 78, r, 180, 360, 6 if r == 40 else 4, LIME if r == 40 else p["w"], steps=24)
    S.group()
    S.line([(8, 80), (92, 80)], 5, p["w"])
    S.group()
    speaker(S, 50, 62, 12, p)
    S.group()
    # the shot coming in and going back out
    S.poly(arrow(90, 16, 72, 36, 4, 9), p["o"])
    S.poly(arrow(68, 30, 82, 10, 3, 7), p["y"])


@sym("so_bassquake")  # Bassquake: a giant speaker stack slams down, equalizer bars and bass rings blast out
def _bassquake(S, p):
    S.poly(star(50, 50, 48, 36, 14), p["a"])
    S.group()
    waves(S, 50, 52, 30, 8, 2, 200, 340, 5, LIME)
    S.group()
    # the stack: a cabinet with two speakers
    S.rect(30, 18, 70, 84, p["k"], 4)
    S.group()
    speaker(S, 50, 36, 12, p)
    speaker(S, 50, 66, 14, p)
    S.group()
    bars(S, 6, 92, (12, 20, 14), 6, 2, LIME)
    bars(S, 74, 92, (14, 22, 10), 6, 2, LIME)
    S.group()
    note(S, 14, 40, 5, p["w"])
    note(S, 82, 34, 5, p["w"])
