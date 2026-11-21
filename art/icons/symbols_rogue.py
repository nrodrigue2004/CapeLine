"""The Rogue rework's symbols (2026-11-21, nate: "For rogue maybe we go trickster, marksman, engineer." and "I think
rogue class needs to have conjured up weapons.", the "Mix" pick): Marksman (id Gunslinger), Engineer (id Gadgeteer)
and Trickster (id Shadow). Every move whose meaning changed gets a new cell on a fresh sheet (icons.py ROGUE); the
old cells stay on their uploaded sheets untouched.

Same rules as symbols.py: ink.Sym primitives in a 0..100 box, cartoon shapes only, no text, no numerals, no faces,
no real brands, no blood. Palette keys as in symbols.py (w cream, y gold, o orange, r red, s steel, k dark steel,
b blue, g green, v violet, c cyan, n brown, a light accent, d dark accent). Every weapon is conjured: drawn as
glowing panels with bright edges and little spark stars round it, never as a real gun. Marksman draws long rifles of
light, scopes and rails; Engineer hex panels, hard-light constructs and a mech; Trickster cards, knives, mirrors and
glitter (apart from Shadow's old ink, kunai and eclipse).
"""

import math

from ink import arrow, star
from symbols import SYM


def sym(name):
    def deco(f):
        assert name not in SYM, "symbol drawn twice: " + name
        SYM[name] = f
        return f

    return deco


def robot(S, p, x, y, s=1.0):
    """A small boxy robot: head, body, two eyes."""
    S.rect(x - 12 * s, y - 8 * s, x + 12 * s, y + 20 * s, p["s"], 4 * s)
    S.rect(x - 9 * s, y - 24 * s, x + 9 * s, y - 9 * s, p["s"], 3 * s)
    S.group()
    S.circle(x - 4 * s, y - 17 * s, 2.2 * s, p["k"])
    S.circle(x + 4 * s, y - 17 * s, 2.2 * s, p["k"])


def twinkle(S, p, pts, r=5):
    """Conjure sparks: little four-point stars round a weapon of light."""
    for x, y in pts:
        S.poly(star(x, y, r, r * 0.35, 4), p["w"])


def rifle(S, p, x0, y0, x1, y1, w=8):
    """A long rifle of light from (x0, y0) (the stock) to (x1, y1) (the muzzle): a glowing body, a bright barrel."""
    S.line([(x0, y0), (x0 + (x1 - x0) * 0.55, y0 + (y1 - y0) * 0.55)], w, p["a"])
    S.group()
    S.line([(x0 + (x1 - x0) * 0.4, y0 + (y1 - y0) * 0.4), (x1, y1)], w * 0.45, p["w"])


def hexagon(S, p, x, y, r, c):
    S.poly([(x + math.cos(math.radians(60 * k + 30)) * r, y + math.sin(math.radians(60 * k + 30)) * r)
            for k in range(6)], p[c])


def card(S, p, x, y, w, h, ang, c="w"):
    a = math.radians(ang)
    ca, sa = math.cos(a), math.sin(a)
    pts = [(-w / 2, -h / 2), (w / 2, -h / 2), (w / 2, h / 2), (-w / 2, h / 2)]
    S.poly([(x + px * ca - py * sa, y + px * sa + py * ca) for px, py in pts], p[c])


def hero(S, p, x, y, s=1.0, c="w"):
    S.circle(x, y - 22 * s, 8 * s, p[c])
    S.rect(x - 9 * s, y - 13 * s, x + 9 * s, y + 12 * s, p[c], 5 * s)
    S.rect(x - 8 * s, y + 12 * s, x + 8 * s, y + 30 * s, p[c], 3 * s)


# ---------------------------------------------------------------- Marksman


@sym("mk_rifle")  # Light Rifle: a long rifle of light, sparks where it was conjured
def _mk_rifle(S, p):
    rifle(S, p, 12, 70, 90, 34, 10)
    S.group()
    S.rect(36, 44, 52, 52, p["d"], 2)
    S.group()
    twinkle(S, p, ((20, 34), (70, 76), (92, 18)))


@sym("mk_grapple")  # Grapple Shot: a light line up to a ledge, an arrow up and over
def _mk_grapple(S, p):
    S.rect(58, 14, 96, 26, p["s"], 2)
    S.group()
    S.line([(24, 84), (66, 26)], 4, p["a"])
    S.group()
    S.poly([(60, 24), (72, 24), (66, 14)], p["w"])
    S.circle(24, 84, 8, p["d"])
    S.group()
    S.poly(arrow(20, 58, 44, 34, 3, 7), p["y"])


@sym("mk_bank")  # Bank Shot: a round of light bouncing between two robots, bright angle lines
def _mk_bank(S, p):
    robot(S, p, 26, 70, 0.55)
    robot(S, p, 76, 40, 0.55)
    S.group()
    S.line([(8, 30), (26, 60), (76, 30), (94, 66)], 4, p["a"])
    S.group()
    twinkle(S, p, ((26, 60), (76, 30)), 6)


@sym("mk_pierce")  # Pierce Shot: one lance of light through three robots in a row
def _mk_pierce(S, p):
    for x in (34, 56, 78):
        robot(S, p, x, 56, 0.45)
    S.group()
    S.line([(4, 52), (98, 52)], 6, p["a"])
    S.group()
    S.line([(4, 52), (98, 52)], 2, p["w"])
    S.poly(star(14, 52, 8, 3, 4), p["y"])


@sym("mk_scope")  # Smoke and Scope: a scope ring over a puff of smoke
def _mk_scope(S, p):
    for x, y, r in ((30, 72, 16), (52, 78, 18), (74, 72, 15)):
        S.circle(x, y, r, p["s"])
    S.group()
    S.circle(50, 38, 24, p["a"])
    S.circle(50, 38, 18, p["k"])
    S.group()
    S.line([(50, 20), (50, 56)], 2.5, p["w"])
    S.line([(32, 38), (68, 38)], 2.5, p["w"])


@sym("mk_flare")  # Flare Roll: a curled roll arrow and a bright flare left behind
def _mk_flare(S, p):
    S.arc(56, 52, 26, 200, 520, 6, p["a"], steps=24)
    S.group()
    S.poly(arrow(70, 74, 86, 70, 3, 8), p["y"])
    S.group()
    S.circle(22, 76, 8, p["w"])
    S.poly(star(22, 76, 16, 4, 8), p["y"])


@sym("mk_weakspot")  # Weak Spot: a robot with a target ring locked on its chest, four ticks
def _mk_weakspot(S, p):
    robot(S, p, 50, 58, 1.1)
    S.group()
    S.circle(50, 66, 12, p["r"])
    S.circle(50, 66, 6, p["w"])
    S.group()
    for dx, dy in ((0, -20), (0, 20), (-20, 0), (20, 0)):
        S.line([(50 + dx * 0.7, 66 + dy * 0.7), (50 + dx * 1.2, 66 + dy * 1.2)], 4, p["y"])


@sym("mk_railbreaker")  # Railbreaker: a giant twin-rail gun of light and a trench torn in the ground
def _mk_railbreaker(S, p):
    S.poly([(4, 82), (96, 70), (96, 80), (4, 92)], p["n"])
    S.group()
    for k in range(4):
        S.poly([(18 + k * 22, 80 - k * 3), (26 + k * 22, 70 - k * 3), (32 + k * 22, 79 - k * 3)], p["k"])
    S.group()
    S.line([(8, 46), (92, 24)], 5, p["a"])
    S.line([(8, 58), (92, 36)], 5, p["a"])
    S.group()
    for k in range(3):
        x = 30 + k * 20
        S.line([(x, 34 - k * 5), (x, 60 - k * 5)], 4, p["w"])
    twinkle(S, p, ((94, 30),), 9)


# ---------------------------------------------------------------- Engineer


@sym("en_rivet")  # Rivet Driver: a hex panel driver over the forearm, glowing rivets flying
def _en_rivet(S, p):
    S.rect(10, 46, 46, 70, p["s"], 6)
    hexagon(S, p, 52, 58, 14, "a")
    S.group()
    for x in (72, 86):
        hexagon(S, p, x, 50 + (x - 72) * 0.4, 6, "w")


@sym("en_bridge")  # Light Bridge: a hero riding a bridge of hex panels that builds ahead
def _en_bridge(S, p):
    for k in range(5):
        hexagon(S, p, 14 + k * 18, 82 - k * 8, 10, "a" if k % 2 == 0 else "d")
    S.group()
    hero(S, p, 40, 42, 0.8)
    S.group()
    S.poly(arrow(64, 40, 92, 26, 3, 7), p["y"])


@sym("en_sentry")  # Sentry Construct: a turret built of hard-light panels on a hex base
def _en_sentry(S, p):
    hexagon(S, p, 50, 80, 20, "d")
    S.group()
    S.rect(36, 44, 64, 70, p["a"], 6)
    S.group()
    S.rect(58, 50, 94, 58, p["w"], 3)
    twinkle(S, p, ((24, 40), (82, 30)))


@sym("en_hook")  # Hook-Shot: a hard-light claw on a cable, biting a robot
def _en_hook(S, p):
    robot(S, p, 76, 58, 0.7)
    S.group()
    S.line([(8, 72), (54, 52)], 4, p["a"])
    S.group()
    for ang in (-40, 0, 40):
        a = math.radians(ang)
        S.line([(54, 52), (54 + math.cos(a) * 12, 52 + math.sin(a) * 12)], 4, p["w"])


@sym("en_piston")  # Piston Fist: a giant fist of light on a piston, punching
def _en_piston(S, p):
    S.rect(8, 44, 40, 60, p["s"], 3)
    S.group()
    S.rect(38, 30, 80, 74, p["a"], 10)
    S.group()
    for y in (40, 52, 64):
        S.line([(44, y), (74, y)], 3, p["d"])
    S.group()
    for k in range(3):
        S.line([(84, 36 + k * 14), (96, 32 + k * 14)], 3, p["y"])


@sym("en_buddy")  # Drone Buddy: a little hex drone over an open hand, a plus spark
def _en_buddy(S, p):
    S.ell(24, 72, 76, 88, p["s"])
    S.group()
    hexagon(S, p, 50, 40, 16, "a")
    S.circle(50, 40, 6, p["w"])
    S.group()
    S.line([(26, 30), (40, 34)], 3, p["w"])
    S.line([(74, 30), (60, 34)], 3, p["w"])
    S.poly(star(82, 60, 7, 2.5, 4), p["g"])


@sym("en_dome")  # Shield Dome: a hex dome over a hero
def _en_dome(S, p):
    S.arc(50, 82, 40, 180, 360, 6, p["a"], steps=20)
    S.group()
    for x, y in ((30, 56), (50, 48), (70, 56), (40, 70), (60, 70)):
        hexagon(S, p, x, y, 7, "d")
    S.group()
    hero(S, p, 50, 62, 0.45)
    S.line([(8, 84), (92, 84)], 4, p["s"])


@sym("en_mech")  # Lightforge Mech: a walking mech of hard light, panels snapping on
def _en_mech(S, p):
    S.rect(32, 20, 68, 56, p["a"], 8)
    S.group()
    S.rect(26, 56, 42, 90, p["d"], 4)
    S.rect(58, 56, 74, 90, p["d"], 4)
    S.group()
    S.rect(10, 26, 30, 50, p["a"], 4)
    S.rect(70, 26, 90, 50, p["a"], 4)
    S.group()
    S.rect(42, 30, 58, 38, p["w"], 2)
    twinkle(S, p, ((14, 14), (88, 12)))


# ---------------------------------------------------------------- Trickster


@sym("tr_knives")  # Trick Knives: three knives of light fanned out, sparks
def _tr_knives(S, p):
    for ang in (-28, 0, 28):
        a = math.radians(ang - 90)
        x1, y1 = 50 + math.cos(a) * 44, 82 + math.sin(a) * 44
        nx, ny = -math.sin(a) * 5, math.cos(a) * 5
        S.poly([(50 + nx, 82 + ny), (x1, y1), (50 - nx, 82 - ny)], p["a"])
    S.group()
    S.circle(50, 84, 7, p["d"])
    twinkle(S, p, ((20, 30), (80, 30)))


@sym("tr_swap")  # Switcheroo: a hero and a see-through decoy, a swap arrow between
def _tr_swap(S, p):
    hero(S, p, 26, 52, 0.85)
    hero(S, p, 74, 52, 0.85, "a")
    S.group()
    S.arc(50, 52, 22, 200, 340, 4, p["y"], steps=12)
    S.arc(50, 52, 22, 20, 160, 4, p["y"], steps=12)


@sym("tr_vanish")  # Vanishing Act: a curtain of glitter where a hero was, stars all round
def _tr_vanish(S, p):
    S.poly([(20, 20), (50, 14), (80, 20), (74, 90), (26, 90)], p["d"])
    S.group()
    S.line([(50, 18), (50, 88)], 3, p["a"])
    S.group()
    twinkle(S, p, ((14, 50), (86, 46), (34, 34), (66, 70), (50, 6)), 6)


@sym("tr_mirrors")  # Mirror Clones: three mirror panes, a copy of the hero in each, one cracked
def _tr_mirrors(S, p):
    for k, x in enumerate((18, 50, 82)):
        S.rect(x - 14, 14, x + 14, 88, p["a"] if k != 1 else p["w"], 3)
    S.group()
    for x in (18, 50, 82):
        hero(S, p, x, 50, 0.55, "d")
    S.group()
    S.line([(70, 20), (80, 46), (90, 34)], 2.5, p["k"])


@sym("tr_chainblade")  # Chain Blade: a curved blade of light on a chain of links
def _tr_chainblade(S, p):
    for k in range(5):
        S.circle(12 + k * 11, 82 - k * 9, 5, p["s"])
    S.group()
    S.poly([(64, 42), (96, 10), (86, 40), (70, 52)], p["a"])
    S.group()
    S.line([(66, 46), (92, 16)], 2.5, p["w"])


@sym("tr_card")  # Trick Card: a glowing card stuck in a robot, about to burst
def _tr_card(S, p):
    robot(S, p, 46, 60, 1.0)
    S.group()
    card(S, p, 62, 50, 22, 30, 20, "a")
    S.group()
    S.poly(star(62, 50, 6, 2.5, 4), p["r"])
    for k in range(3):
        a = math.radians(-60 + k * 30)
        S.line([(76 + math.cos(a) * 8, 40 + math.sin(a) * 8), (76 + math.cos(a) * 18, 40 + math.sin(a) * 18)], 3,
               p["y"])


@sym("tr_trap")  # Card Trap: a ring of standing cards on the ground round a robot
def _tr_trap(S, p):
    S.ell(8, 70, 92, 94, p["d"])
    S.group()
    robot(S, p, 50, 60, 0.6)
    S.group()
    for k, (x, y) in enumerate(((16, 74), (34, 86), (66, 86), (84, 74), (30, 66), (70, 66))):
        card(S, p, x, y - 8, 12, 18, (k - 2.5) * 6, "a" if k % 2 == 0 else "w")


@sym("tr_hall")  # Hall of Mirrors: a ring of tall mirrors, a copy out of each striking in, a star in the middle
def _tr_hall(S, p):
    for k in range(6):
        a = math.radians(k * 60 + 30)
        x, y = 50 + math.cos(a) * 36, 52 + math.sin(a) * 30
        S.rect(x - 7, y - 13, x + 7, y + 13, p["a"], 2)
    S.group()
    for k in range(6):
        a = math.radians(k * 60 + 30)
        S.line([(50 + math.cos(a) * 26, 52 + math.sin(a) * 22), (50 + math.cos(a) * 9, 52 + math.sin(a) * 8)], 3,
               p["w"])
    S.group()
    S.poly(star(50, 52, 12, 4, 4), p["y"])
