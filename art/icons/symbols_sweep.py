"""The held beam and breath's symbols (2026-11-23, Everything Left 886): Searing Gaze (Fire's ninth move: a beam
of heat from both eyes) and Rime Breath (Frost's ninth: a roaring cone of frost breath).

Same rules as symbols.py: ink.Sym primitives in a 0..100 box, cartoon shapes only, no text, no numerals, no real
brands, no blood. Original looks: a plain cartoon face in profile-free front view (two eyes, no mask or emblem from
any show), the beam a white-hot bar with an orange glow; the breath a frosty cone from an open mouth.
"""

from symbols import SYM

HOT = (255, 120, 40, 255)  # Config.Abilities.setColor.Fire
CORE = (255, 240, 200, 255)
ICE = (190, 235, 255, 255)  # Config.Abilities.setColor.Frost
DEEP = (90, 150, 210, 255)


def sym(name):
    def deco(f):
        assert name not in SYM, "symbol drawn twice: " + name
        SYM[name] = f
        return f

    return deco


@sym("fi_gaze")  # Searing Gaze: two glowing eyes pour one white-hot beam that splashes sparks on a wall
def _gaze(S, p):
    S.circle(26, 42, 20, p["w"])  # the head
    S.group()
    S.circle(17, 40, 5, HOT)
    S.circle(33, 40, 5, HOT)
    S.group()
    S.poly([(42, 35), (86, 44), (86, 54), (42, 45)], HOT)
    S.group()
    S.poly([(44, 38), (86, 47), (86, 51), (44, 42)], CORE)
    S.group()
    S.rect(86, 26, 94, 82, p["k"])  # the wall it burns
    S.group()
    for x, y in ((80, 36), (78, 62), (72, 30), (74, 68)):
        S.line([(86, 49), (x, y)], 3, CORE)


@sym("fr_breath")  # Rime Breath: a head blows a widening cone of frost that ends in a snowflake burst
def _breath(S, p):
    S.circle(22, 48, 18, p["w"])  # the head
    S.group()
    S.circle(30, 54, 4, DEEP)  # the open mouth
    S.group()
    S.poly([(32, 52), (88, 26), (92, 84), (32, 58)], ICE)
    S.group()
    S.poly([(34, 54), (84, 40), (86, 70), (34, 57)], (235, 250, 255, 255))
    S.group()
    for a, b in (((70, 34), (82, 76)), ((62, 55), (90, 55)), ((70, 76), (82, 34))):
        S.line([a, b], 3, DEEP)
