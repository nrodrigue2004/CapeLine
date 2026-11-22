"""The Mimic path's symbols (2026-11-21: the Shapeshifter's third path, the copycat: living quicksilver that copies
what it touches and fights: a stretching liquid-metal fist, a pouring puddle, a robot's look worn over the hero, a
skin of brick, steel or water, blade arms, a mirror double, a struck-mirror echo, and a giant chrome copy of a robot).

Same rules as symbols.py: ink.Sym primitives in a 0..100 box, cartoon shapes only, no text, no numerals, no real
brands, no blood. Everything is liquid chrome (silver with a white highlight and a dark rim), mirror glass and the
path's copy-scan cyan. Kept apart from Morph's creatures and tendrils (no fur, no suckers), Size's giants (no
arrows growing), Juggernaut's riveted steel (no rivets) and Reality's printed ink (no halftone, no panels).
"""

import math

from ink import arrow, star
from symbols import SYM

CHROME = (205, 214, 230, 255)
SHINE = (250, 252, 255, 255)
RIM = (70, 80, 100, 255)
CYAN = (60, 240, 255, 255)
GLASS = (170, 235, 250, 255)
BRICK = (178, 84, 62, 255)
MORTAR = (230, 210, 190, 255)
STEEL = (150, 162, 176, 255)
WATER = (70, 165, 255, 255)
ROBOT = (110, 120, 135, 255)
EYE = (255, 80, 60, 255)


def sym(name):
    def deco(f):
        assert name not in SYM, "symbol drawn twice: " + name
        SYM[name] = f
        return f

    return deco


def drop(S, x, y, r, c=CHROME):
    """A bead of quicksilver: a dark rim, the chrome body, a white highlight."""
    S.circle(x, y, r + 2, RIM)
    S.group()
    S.circle(x, y, r, c)
    S.group()
    S.circle(x - r * 0.35, y - r * 0.35, r * 0.3, SHINE)


def scan(S, y, x0=8, x1=92, w=3):
    """A copy-scan line in cyan with little ticks."""
    S.line([(x0, y), (x1, y)], w, CYAN)
    for x in range(int(x0) + 6, int(x1), 14):
        S.line([(x, y - 4), (x, y + 4)], 1.6, CYAN)


@sym("mi_jab")  # Quicksilver Jab: a fist at the end of a long stretching liquid-metal arm
def _jab(S, p):
    S.poly([(6, 66), (60, 46), (64, 58), (8, 78)], RIM)
    S.group()
    S.poly([(8, 68), (60, 49), (62, 56), (10, 75)], CHROME)
    S.group()
    S.line([(14, 70), (56, 52)], 2, SHINE)
    S.group()
    S.rect(58, 30, 90, 62, RIM, 10)
    S.group()
    S.rect(61, 33, 87, 59, CHROME, 8)
    S.group()
    for y in (38, 46, 54):
        S.line([(66, y), (84, y)], 2, RIM)
    S.circle(70, 36, 3, SHINE)
    S.group()
    for x, y in ((20, 86), (34, 84), (46, 82)):
        drop(S, x, y, 3)


@sym("mi_slide")  # Liquid Slide: a quicksilver puddle pours along the street and splashes up into a figure
def _slide(S, p):
    S.ell(6, 70, 72, 90, RIM)
    S.group()
    S.ell(8, 72, 70, 88, CHROME)
    S.group()
    S.line([(16, 78), (54, 78)], 2.5, SHINE)
    S.group()
    # the splash rising into the hero's shape at the end
    S.poly([(62, 78), (70, 40), (82, 40), (90, 78)], CHROME)
    S.group()
    drop(S, 76, 26, 10)
    S.group()
    for x, y in ((60, 34), (92, 30), (66, 16)):
        drop(S, x, y, 3)
    S.poly(arrow(10, 60, 46, 60, 3, 8), CYAN)


@sym("mi_guise")  # Robot Guise: a robot's head worn over the hero's, a cyan scan line sweeping it
def _guise(S, p):
    S.rect(22, 20, 78, 72, RIM, 8)
    S.group()
    S.rect(25, 23, 75, 69, ROBOT, 6)
    S.group()
    S.rect(30, 36, 70, 50, (30, 30, 40, 255), 4)
    S.group()
    S.circle(40, 43, 4.5, EYE)
    S.circle(60, 43, 4.5, EYE)
    S.group()
    S.rect(44, 8, 56, 20, ROBOT)
    S.circle(50, 8, 4, EYE)
    S.group()
    # the copy: the lower half still quicksilver
    S.rect(25, 56, 75, 69, CHROME, 6)
    S.group()
    S.rect(36, 72, 64, 92, CHROME, 4)
    S.group()
    scan(S, 56)


@sym("mi_skin")  # Material Skin: a palm print spreading into three skins: brick, steel and water
def _skin(S, p):
    S.poly([(50, 50), (8, 20), (8, 90)], BRICK)
    S.group()
    for y in (40, 56, 72):
        S.line([(10, y), (40, y)], 2, MORTAR)
    S.group()
    S.poly([(50, 50), (92, 20), (92, 90)], WATER)
    S.group()
    S.poly([(50, 50), (8, 12), (92, 12)], STEEL)
    S.group()
    # the palm
    S.circle(50, 56, 15, RIM)
    S.group()
    S.circle(50, 56, 12, CHROME)
    S.group()
    for k in range(4):
        x = 38 + k * 8
        S.rect(x, 26, x + 6, 46, CHROME, 3)
    S.rect(62, 52, 74, 58, CHROME, 3)
    S.group()
    S.circle(45, 52, 3, SHINE)


@sym("mi_blades")  # Blade Arms: two crossed liquid-metal blades, one turning into a hammer head
def _blades(S, p):
    S.poly([(10, 86), (18, 92), (86, 18), (78, 10)], RIM)
    S.group()
    S.poly([(13, 86), (18, 89), (84, 18), (80, 14)], CHROME)
    S.group()
    S.line([(20, 82), (80, 20)], 2, SHINE)
    S.group()
    S.line([(14, 18), (62, 66)], 8, RIM)
    S.group()
    S.line([(16, 20), (60, 64)], 5, CHROME)
    S.group()
    S.rect(54, 56, 90, 80, RIM, 4)
    S.group()
    S.rect(57, 59, 87, 77, CHROME, 3)
    S.group()
    S.line([(60, 63), (84, 63)], 2, SHINE)
    S.poly(star(84, 18, 8, 3, 4, 0), SHINE)


@sym("mi_double")  # Mirror Double: the hero stepping out of a tall mirror pane, its own mirror copy inside it
def _double(S, p):
    S.rect(10, 8, 52, 92, RIM, 4)
    S.group()
    S.rect(14, 12, 48, 88, GLASS, 2)
    S.group()
    # the reflection: the same caped hero in the glass, tinted copy-scan cyan
    S.poly([(22, 40), (40, 40), (44, 80), (18, 80)], CYAN)
    S.circle(31, 30, 7, CYAN)
    S.rect(24, 40, 38, 66, SHINE, 4)
    S.group()
    S.line([(18, 24), (28, 14)], 2.5, SHINE)
    S.line([(38, 86), (46, 76)], 2, SHINE)
    S.group()
    # the copy stepping out to the right: a cape, a round head, a chrome body, one arm out
    S.poly([(58, 40), (82, 40), (88, 84), (52, 84)], RIM)
    S.group()
    S.circle(70, 28, 9, RIM)
    S.circle(70, 28, 7, CHROME)
    S.group()
    S.rect(60, 38, 80, 68, RIM, 5)
    S.rect(62, 40, 78, 66, CHROME, 4)
    S.group()
    S.rect(62, 66, 69, 90, CHROME, 2)
    S.rect(71, 66, 78, 90, CHROME, 2)
    S.line([(79, 46), (92, 56)], 6, CHROME)
    S.group()
    S.line([(64, 44), (66, 60)], 2, SHINE)
    S.group()
    for x, y in ((54, 96), (90, 12)):
        S.poly(star(x, y, 6, 2, 4, 0), SHINE)


@sym("mi_echo")  # Echo Shot: a palm like a struck mirror, rings rippling out, a shot bouncing back off it
def _echo(S, p):
    for r, w in ((40, 3), (30, 3), (20, 3)):
        S.arc(34, 50, r, -70, 70, w, CYAN)
    S.group()
    S.ell(12, 22, 32, 78, RIM)
    S.group()
    S.ell(14, 25, 30, 75, GLASS)
    S.group()
    S.line([(18, 34), (24, 28)], 2.5, SHINE)
    S.group()
    S.poly(arrow(46, 50, 90, 50, 5, 11), CHROME)
    S.group()
    drop(S, 88, 50, 6)
    S.group()
    a = math.radians(30)
    S.line([(60 + 10 * math.cos(a), 30), (70, 22)], 2, CYAN)


@sym("mi_grand")  # Grand Mimicry: a giant chrome robot pouring up out of a quicksilver pool, scan lines over it
def _grand(S, p):
    S.ell(4, 78, 96, 96, RIM)
    S.group()
    S.ell(6, 80, 94, 94, CHROME)
    S.group()
    S.poly([(26, 86), (30, 36), (70, 36), (74, 86)], CHROME)
    S.group()
    S.rect(34, 12, 66, 36, CHROME, 6)
    S.group()
    S.rect(38, 20, 62, 28, (30, 30, 40, 255), 3)
    S.group()
    S.circle(44, 24, 3, CYAN)
    S.circle(56, 24, 3, CYAN)
    S.group()
    S.line([(30, 44), (8, 26)], 9, CHROME)
    S.line([(70, 44), (92, 26)], 9, CHROME)
    S.group()
    S.line([(36, 44), (44, 74)], 3, SHINE)
    S.group()
    scan(S, 60, 18, 82, 2.5)
    S.group()
    for x, y in ((8, 18), (92, 18)):
        drop(S, x, y, 4)
