"""The arsenal 4's weapon symbols (2026-11-21, Everything Left 801): the Trident, the Orb Scepter, the Trick Cards and
Skyrend, drawn the way symbols.py draws the 36 (a silhouette on the family's disc, the pointy end up and right).

Same rules as symbols.py: ink.Sym primitives in a 0..100 box, cartoon shapes only, no text, no faces, no real brands.
Palette keys as in symbols.py (w cream, y gold, o orange, r red, s steel, k dark steel, b blue, g green, v violet,
c cyan, n brown, a light accent, d dark accent).
"""

from ink import rot
from symbols import SYM, handle


def sym(name):
    def deco(f):
        assert name not in SYM, "symbol drawn twice: " + name
        SYM[name] = f
        return f

    return deco


@sym("w_trident")  # three barbed tines on a crescent bar, a long shaft down to the left, a pearl
def _w_trident(S, p):
    handle(S, p, 16, 86, 62, 40, 6)
    S.group()
    cx, cy = 66, 36
    S.poly(rot([(cx - 18, cy + 2), (cx + 18, cy + 2), (cx + 16, cy + 8), (cx - 16, cy + 8)], 45, cx, cy), p["s"])
    for dx, h in ((-14, 22), (0, 30), (14, 22)):
        S.poly(rot([(cx + dx - 3, cy + 2), (cx + dx, cy - h), (cx + dx + 3, cy + 2)], 45, cx, cy), p["s"])
        S.poly(rot([(cx + dx + 2, cy - h + 10), (cx + dx + 8, cy - h + 14), (cx + dx + 2, cy - h + 16)], 45, cx, cy),
               p["s"])
    S.group().circle(cx - 3, cy + 3, 5, p["c"])


@sym("w_scepter")  # a short rod with a four-pronged cage round a glowing orb
def _w_scepter(S, p):
    handle(S, p, 20, 82, 56, 46, 7)
    S.group().rect(22, 74, 34, 84, p["k"], 3)
    S.group()
    for a in (-40, 40):
        S.poly(rot([(64, 30), (70, 52), (62, 52)], a, 64, 36), p["y"])
    S.group().circle(66, 34, 15, p["v"])
    S.circle(61, 29, 5, p["w"])


@sym("w_cards")  # a fanned hand of three cards with diamond pips
def _w_cards(S, p):
    for i, ang in enumerate((-24, 0, 24)):
        card = [(38, 24), (62, 24), (62, 66), (38, 66)]
        S.group().poly(rot(card, ang, 50, 82), p["w"])
        pip = [(50, 34), (56, 45), (50, 56), (44, 45)]
        S.poly(rot(pip, ang, 50, 82), p["r"] if i != 1 else p["a"])


@sym("w_skyrend")  # an oversized slab of a blade with a clipped tip, a ring window and a long hilt
def _w_skyrend(S, p):
    cx, cy = 52, 52
    S.poly(rot([(cx - 12, cy - 42), (cx + 4, cy - 48), (cx + 12, cy - 36), (cx + 12, cy + 8), (cx - 12, cy + 8)], 45, cx, cy),
           p["s"])
    S.group().circle(*rot([(cx, cy + 0)], 45, cx, cy)[0], 5, p["o"])
    S.group().poly(rot([(cx - 18, cy + 8), (cx + 18, cy + 8), (cx + 18, cy + 15), (cx - 18, cy + 15)], 45, cx, cy), p["y"])
    S.poly(rot([(cx - 4, cy + 15), (cx + 4, cy + 15), (cx + 4, cy + 36), (cx - 4, cy + 36)], 45, cx, cy), p["n"])
