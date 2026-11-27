# art/clothes/people.py: the side quests' people in outfits of their own (2026-11-18 art pass, nate's pick "Mix
# of bug hunt and art"): every giver, the named helpers a step draws (Wren, Toby, Flint, Finn, Dace, Ambrose,
# Master Hoshi) and every finale villain (the dresses and the costumed villains), so none of them wears another
# character's clothes any more. Each is the classic Roblox Shirt and Pants templates side by side (1170 x 559,
# like the robots' uniforms: Shared.ClothesMap), in full colour (never tinted), with clear areas where the skin
# shows. Faces where the six shared ones do not fit (the old, the kids, a stone face, a machine, a famous face):
# faces.py's face engine with the person's own numbers and extras. PLACEHOLDER ART until nate approves.
# Config.NpcLooks.people holds the ids; Shared.PeopleLooks puts them on (a person's hats, coats, gloves, boots and
# capes stay; the outfit draws the suit, shirt, pants and legs). Original designs only.
# Output: art/export/clothes/people/<Name>.png (+ _Shirt, _Pants), Face_<Name>.png (Face_Vesper_Cracked.png; 256 px
# like faces.py's, perf pass 2026-11-18), and
# art/preview/people_templates.png and people_faces.png. On the body: art/blender/clothed.py people <page>.
# Run: python3 art/clothes/people.py   (PIL only)
import math
import os
import random
import sys

from PIL import Image, ImageDraw

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from trooper import TORSO, RIGHT, LEFT, SIDES4, UT_PX, W, H, shade, diamond  # noqa: E402
from uniforms import T, HAND, LOWER, WHITE, DARK, GOLD, STEEL, chain, plaid_img, scuff  # noqa: E402
import faces  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "export", "clothes", "people")
os.makedirs(OUT, exist_ok=True)
CLEAR = (0, 0, 0, 0)
BLACK = (30, 30, 34)


# ---------------------------------------------------------------- building blocks
def top(t, c, sleeve=HAND, hem=UT_PX):
    """A top: the upper torso (to hem) and sleeves (to row `sleeve`; 0 = sleeveless)."""
    t.torso(c, 0, hem)
    if sleeve > 0:
        t.limbs(c, 0, sleeve)


def suit(t, c, sleeve=HAND):
    """A one-piece on the shirt: the whole torso strip (the pants' lower torso is drawn the same colour)."""
    t.torso(c, 0, 128)
    if sleeve > 0:
        t.limbs(c, 0, sleeve)


def hands(t, c, frm=HAND):
    t.limbs(c, frm, 128, 1.05, 0.88)


def legs(p, c, to=HAND, waist=UT_PX - 4):
    p.torso(c, waist, 128, 1.0, 0.86)
    if to > 0:
        p.limbs(c, 0, to)


def shoes(p, c, frm=HAND, sole=None):
    p.limbs(c, frm, 128, 1.08, 0.82)
    p.limb_band(sole or shade(c, 0.5), 123, 128)


def belt(p, c, buckle=GOLD, y=UT_PX + 2, h=9):
    for s in SIDES4:
        x, yy, w, _ = TORSO[s]
        p.d.rectangle([x, yy + y, x + w - 1, yy + y + h - 1], fill=c)
    fx, fy, _, _ = TORSO["F"]
    p.d.rectangle([fx + 56, fy + y - 1, fx + 72, fy + y + h], outline=buckle, width=3)


def sash(t, c, y0=UT_PX - 14, h=12):
    """A sash or cummerbund round the waist of the shirt."""
    for s in SIDES4:
        x, y, w, _ = TORSO[s]
        t.d.rectangle([x, y + y0, x + w - 1, y + y0 + h - 1], fill=c)
        t.d.line([(x, y + y0 + h // 2), (x + w - 1, y + y0 + h // 2)], fill=shade(c, 0.8))


def buttons(t, x, y0, n, gap, c=GOLD, r=4):
    for k in range(n):
        y = y0 + k * gap
        t.d.ellipse([x - r, y - r, x + r, y + r], fill=c, outline=DARK)


def vneck(t, c, depth=34, wd=26):
    fx, fy, _, _ = TORSO["F"]
    t.d.polygon([(fx + 64 - wd, fy), (fx + 64 + wd, fy), (fx + 64, fy + depth)], fill=c)


def lapels(t, c, depth=60, wd=34, inner=None):
    """Jacket lapels: an open V to `depth` showing `inner` (a shirt) with lapels in `c`."""
    fx, fy, _, _ = TORSO["F"]
    if inner:
        t.d.polygon([(fx + 64 - wd + 8, fy), (fx + 64 + wd - 8, fy), (fx + 64, fy + depth)], fill=inner)
    for s in (-1, 1):
        t.d.polygon([(fx + 64 + s * (wd - 8), fy), (fx + 64 + s * wd, fy), (fx + 64 + s * 10, fy + depth),
                     (fx + 64, fy + depth)], fill=c, outline=shade(c, 0.7))


def tie(t, c, length=60, bow=False):
    fx, fy, _, _ = TORSO["F"]
    if bow:
        t.d.polygon([(fx + 64, fy + 10), (fx + 48, fy + 2), (fx + 48, fy + 18)], fill=c)
        t.d.polygon([(fx + 64, fy + 10), (fx + 80, fy + 2), (fx + 80, fy + 18)], fill=c)
        t.d.ellipse([fx + 59, fy + 5, fx + 69, fy + 15], fill=shade(c, 0.8))
        return
    t.d.polygon([(fx + 59, fy + 4), (fx + 69, fy + 4), (fx + 66, fy + 10), (fx + 62, fy + 10)], fill=shade(c, 0.85))
    t.d.polygon([(fx + 62, fy + 10), (fx + 66, fy + 10), (fx + 71, fy + length), (fx + 64, fy + length + 8),
                 (fx + 57, fy + length)], fill=c)


def badge(t, cx, cy, r, c, ring=DARK):
    t.d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=c, outline=ring, width=2)


def pocket(t, x, y, w, h, c):
    t.d.rectangle([x, y, x + w, y + h], fill=shade(c, 0.92), outline=shade(c, 0.66), width=2)
    t.d.line([(x, y + 5), (x + w, y + 5)], fill=shade(c, 0.66), width=1)


def side_stripes(t, c, r0, r1, wd=6, torso=True):
    t.outer_stripe(c, r0, r1, wd)
    if torso:
        t.torso_sides_stripe(c, 0, UT_PX, wd)


def overlay(t, img, alpha=1.0):
    """Lay a pattern over everything drawn so far, keeping the shading under it (clear areas stay clear)."""
    a = t.im.getchannel("A")
    pat = img.copy()
    pa = pat.getchannel("A").point(lambda v: int(v * alpha))
    pat.putalpha(Image.composite(pa, Image.new("L", (W, H), 0), a))
    t.im.alpha_composite(pat)
    t.im.putalpha(a)


def sheet(fn):
    """A transparent full-template sheet drawn by fn(draw)."""
    im = Image.new("RGBA", (W, H), CLEAR)
    fn(ImageDraw.Draw(im))
    return im


def stars_img(seed, n=160, c=(255, 255, 255), big=(255, 230, 160)):
    rng = random.Random(seed)

    def draw(d):
        for _ in range(n):
            x, y = rng.randrange(W), rng.randrange(H)
            r = rng.choice((1, 1, 1, 2))
            d.ellipse([x - r, y - r, x + r, y + r], fill=c + (220,))
        for _ in range(n // 10):
            x, y = rng.randrange(W), rng.randrange(H)
            d.line([(x - 5, y), (x + 5, y)], fill=big + (255,), width=2)
            d.line([(x, y - 5), (x, y + 5)], fill=big + (255,), width=2)
    return sheet(draw)


def pinstripe_img(c, gap=9):
    return sheet(lambda d: [d.line([(x, 0), (x, H)], fill=c + (110,), width=1) for x in range(0, W, gap)])


def cable_img(c):
    """A fisherman's knit: cable twists in columns."""
    def draw(d):
        for x in range(4, W, 16):
            for y in range(0, H, 10):
                d.arc([x, y, x + 10, y + 12], 200, 340, fill=c + (130,), width=2)
                d.arc([x, y + 5, x + 10, y + 17], 20, 160, fill=c + (90,), width=2)
    return sheet(draw)


def damask_img(c):
    def draw(d):
        for j, y in enumerate(range(0, H, 22)):
            for x in range(-11 if j % 2 else 0, W, 22):
                diamond(d, x + 11, y + 11, 6, 9, None, c + (150,))
                d.ellipse([x + 9, y + 9, x + 13, y + 13], fill=c + (150,))
    return sheet(draw)


def net_img(c, gap=12):
    def draw(d):
        for k in range(-H, W + H, gap):
            d.line([(k, 0), (k + H, H)], fill=c + (120,), width=1)
            d.line([(k + H, 0), (k, H)], fill=c + (120,), width=1)
    return sheet(draw)


def veins_img(c, seed, n=40):
    rng = random.Random(seed)

    def draw(d):
        for _ in range(n):
            x, y = rng.randrange(W), rng.randrange(H)
            pts = [(x, y)]
            a = rng.uniform(0, math.pi * 2)
            for _ in range(rng.randint(4, 8)):
                a += rng.uniform(-0.8, 0.8)
                x += math.cos(a) * rng.uniform(5, 12)
                y += math.sin(a) * rng.uniform(5, 12)
                pts.append((x, y))
            d.line(pts, fill=c + (255,), width=rng.choice((2, 3)))
            d.line(pts, fill=(255, 240, 180, 200), width=1)
    return sheet(draw)


def harlequin_img(c1, c2, line):
    def draw(d):
        for j, y in enumerate(range(-12, H + 24, 24)):
            for i, x in enumerate(range(-8, W + 16, 16)):
                d.polygon([(x, y - 12), (x + 8, y), (x, y + 12), (x - 8, y)], fill=(c1 if (i + j) % 2 else c2) + (255,),
                          outline=line + (255,))
    return sheet(draw)


def checker(t, x, y, w, h, c1, c2, sq=6):
    for j in range(0, h, sq):
        for i in range(0, w, sq):
            t.d.rectangle([x + i, y + j, x + min(w, i + sq) - 1, y + min(h, j + sq) - 1],
                          fill=c1 if ((i + j) // sq) % 2 else c2)


def flames(t, x, y, w, h, c, tip):
    """Racing flames licking up from the bottom of a rectangle."""
    for k in range(0, w, 14):
        ht = h * (0.55 + 0.45 * ((k * 37) % 11) / 10)
        t.d.polygon([(x + k, y + h), (x + k + 7, y + h - ht), (x + k + 14, y + h)], fill=c)
        t.d.polygon([(x + k + 3, y + h), (x + k + 7, y + h - ht * 0.55), (x + k + 11, y + h)], fill=tip)


def front():
    return TORSO["F"]


def back():
    return TORSO["B"]


def wave(d, cx, cy, c, sc=1.0, w=4):
    for k in range(3):
        x = cx - 18 * sc + k * 12 * sc
        d.arc([x, cy - 6 * sc, x + 12 * sc, cy + 6 * sc], 180, 360, fill=c, width=w)


# ---------------------------------------------------------------- the givers
def gus():
    """Janitor Gus: a grey-blue work shirt with a name patch and pen pocket, rolled sleeves, navy work trousers
    with knee pads and work boots."""
    s, p = T(), T()
    c, navy = (110, 140, 165), (40, 52, 78)
    top(s, c, LOWER - 6)
    s.limb_band(shade(c, 0.85), LOWER - 14, LOWER - 6)
    fx, fy, _, _ = front()
    lapels(s, shade(c, 1.1), 22, 30, (225, 225, 220))
    s.d.line([(fx + 64, fy + 22), (fx + 64, fy + UT_PX)], fill=shade(c, 0.7), width=2)
    buttons(s, fx + 67, fy + 32, 4, 17, (220, 220, 210), 3)
    pocket(s, fx + 16, fy + 30, 26, 22, c)
    s.d.rectangle([fx + 20, fy + 24, fx + 23, fy + 34], fill=(200, 40, 40))
    s.d.rectangle([fx + 82, fy + 30, fx + 112, fy + 40], fill=WHITE, outline=(200, 40, 40), width=2)  # name patch
    s.d.line([(fx + 86, fy + 35), (fx + 108, fy + 35)], fill=(200, 40, 40), width=2)
    legs(p, navy, HAND - 12)
    for slots in (RIGHT, LEFT):
        x, y, w, _ = slots["F"]
        p.d.rounded_rectangle([x + 10, y + 46, x + w - 11, y + 66], 4, fill=(60, 64, 70), outline=DARK)
    belt(p, (60, 44, 30), STEEL)
    shoes(p, (70, 50, 34), HAND - 12)
    scuff(s, 5, 40)
    return s.im, p.im


def benny():
    """Valet Benny: a crimson valet jacket with gold buttons, braid at the cuffs and shoulders, a white shirt and
    black bow tie; black trousers with a gold stripe and shined shoes."""
    s, p = T(), T()
    red = (180, 30, 45)
    top(s, red)
    s.limb_band(GOLD, HAND - 8, HAND - 3)
    hands(s, WHITE)
    s.limbs(GOLD, 0, 6, 1.0, 0.9)
    fx, fy, _, _ = front()
    lapels(s, shade(red, 0.75), 40, 30, WHITE)
    tie(s, BLACK, bow=True)
    for x in (fx + 42, fx + 86):
        buttons(s, x, fy + 50, 3, 16, GOLD)
    legs(p, BLACK, HAND - 6)
    p.outer_stripe(GOLD, 0, HAND - 6, 4)
    shoes(p, (14, 14, 16), HAND - 6, (60, 60, 64))
    return s.im, p.im


def scoops():
    """Scoops: a white tee under a pink and mint striped apron with the ice cream cone badge, mint capri pants
    and pink sneakers."""
    s, p = T(), T()
    pink, mint = (240, 120, 180), (140, 220, 190)
    top(s, WHITE, 30)
    s.limb_band(pink, 26, 30)
    fx, fy, _, _ = front()
    for k in range(0, 128, 16):  # the apron's stripes
        s.d.rectangle([fx + k, fy + 20, fx + k + 7, fy + UT_PX], fill=pink)
        s.d.rectangle([fx + k + 8, fy + 20, fx + k + 15, fy + UT_PX], fill=mint)
    s.d.rectangle([fx + 30, fy, fx + 36, fy + 20], fill=pink)
    s.d.rectangle([fx + 92, fy, fx + 98, fy + 20], fill=pink)
    badge(s, fx + 64, fy + 56, 15, WHITE)
    s.d.polygon([(fx + 57, fy + 56), (fx + 71, fy + 56), (fx + 64, fy + 70)], fill=(210, 160, 90))
    s.d.ellipse([fx + 56, fy + 44, fx + 72, fy + 58], fill=pink)
    bx, by, _, _ = back()
    s.d.line([(bx + 30, by + 4), (bx + 98, by + 60)], fill=pink, width=5)
    s.d.line([(bx + 98, by + 4), (bx + 30, by + 60)], fill=pink, width=5)
    legs(p, mint, LOWER + 10)
    p.limb_band(shade(mint, 0.85), LOWER + 4, LOWER + 10)
    shoes(p, pink, HAND, WHITE)
    return s.im, p.im


def dot():
    """Farmer Dot: an olive plaid shirt under a patched denim overall bib with brass clips, rolled sleeves, the
    overall legs to the boots."""
    s, p = T(), T()
    olive, denim = (110, 120, 60), (70, 100, 150)
    top(s, olive, LOWER)
    overlay(s, plaid_img(olive, (60, 66, 30), (200, 190, 120)))
    s.limb_band(shade(olive, 0.8), LOWER - 8, LOWER)
    fx, fy, _, _ = front()
    s.d.rectangle([fx + 26, fy + 34, fx + 102, fy + UT_PX], fill=denim, outline=shade(denim, 0.7))  # the bib
    pocket(s, fx + 46, fy + 44, 36, 24, denim)
    for x in (fx + 30, fx + 98):
        s.d.rectangle([x - 4, fy, x + 4, fy + 36], fill=denim)
        s.d.rectangle([x - 6, fy + 30, x + 6, fy + 38], fill=GOLD, outline=DARK)
    s.d.rectangle([fx + 72, fy + 76, fx + 92, fy + 94], fill=(200, 80, 60))  # a red patch
    bx, by, _, _ = back()
    s.d.line([(bx + 30, by), (bx + 98, by + 70)], fill=denim, width=8)
    s.d.line([(bx + 98, by), (bx + 30, by + 70)], fill=denim, width=8)
    legs(p, denim, HAND - 12)
    p.limb_band(shade(denim, 1.2), HAND - 20, HAND - 12)
    x, y, w, _ = LEFT["F"]
    p.d.rectangle([x + 14, y + 20, x + 34, y + 38], fill=(220, 170, 60))  # a knee patch
    shoes(p, (90, 60, 36), HAND - 12)
    return s.im, p.im


def nell():
    """Skipper Nell: a navy cable-knit fisherman's sweater with the Gull Point ferry badge (a gull over waves),
    yellow oilskin trousers and sea boots."""
    s, p = T(), T()
    navy, oil = (34, 48, 86), (240, 200, 50)
    top(s, navy, HAND)
    overlay(s, cable_img((120, 140, 190)))
    s.limb_band(shade(navy, 0.8), HAND - 10, HAND)
    fx, fy, _, _ = front()
    s.d.rectangle([fx + 36, fy, fx + 92, fy + 10], fill=shade(navy, 0.75))
    badge(s, fx + 90, fy + 40, 16, WHITE)
    s.d.arc([fx + 78, fy + 30, fx + 90, fy + 42], 200, 340, fill=DARK, width=3)  # the gull
    s.d.arc([fx + 90, fy + 30, fx + 102, fy + 42], 200, 340, fill=DARK, width=3)
    wave(s.d, fx + 96, fy + 48, (60, 120, 200), 0.8, 3)
    legs(p, oil, HAND - 16)
    for slots in (RIGHT, LEFT):
        for sd in SIDES4:
            x, y, w, _ = slots[sd]
            p.d.line([(x + 6, y + 10), (x + 10, y + 40)], fill=shade(oil, 0.82), width=2)  # creases
    p.d.rectangle([TORSO["F"][0] + 20, TORSO["F"][1] + UT_PX - 4, TORSO["F"][0] + 30, TORSO["F"][1] + 128],
                  fill=shade(oil, 0.85))
    shoes(p, (40, 70, 60), HAND - 16)
    return s.im, p.im


def pearl():
    """Doc Pearl: a teal wetsuit with coral side panels and white piping, the Reef Station patch (a shell), a dive
    computer on the left wrist, to the ankles."""
    s, p = T(), T()
    teal, coral = (30, 130, 140), (250, 120, 100)
    suit(s, teal, HAND)
    s.torso_sides_stripe(coral, 0, UT_PX, 22)
    s.outer_stripe(coral, 0, HAND, 10)
    s.limb_line(WHITE, 10, 1.0, 2)
    fx, fy, _, _ = front()
    s.d.line([(fx + 64, fy), (fx + 64, fy + UT_PX)], fill=shade(teal, 0.7), width=3)
    badge(s, fx + 92, fy + 30, 14, WHITE)
    for k in range(5):  # a scallop shell
        a = math.radians(200 + k * 35)
        s.d.line([(fx + 92, fy + 38), (fx + 92 + math.cos(a) * 11, fy + 38 + math.sin(a) * 11)], fill=coral, width=2)
    x, y, w, _ = LEFT["F"]
    s.d.rounded_rectangle([x + 18, y + HAND - 18, x + 46, y + HAND - 4], 3, fill=DARK, outline=STEEL)
    s.d.rectangle([x + 24, y + HAND - 14, x + 40, y + HAND - 8], fill=(120, 255, 200))
    hands(s, BLACK)
    legs(p, teal, 128)
    p.torso_sides_stripe(coral, UT_PX - 4, 128, 22)
    p.outer_stripe(coral, 0, HAND, 10)
    p.limb_band(BLACK, HAND, 128)
    return s.im, p.im


def brick():
    """Brick: an old champion's faded charcoal gym tank with a cracked crown-fist mark, grey track pants with a
    red stripe, white hand wraps drawn on the forearms and hands, high tops."""
    s, p = T(), T()
    char, red = (70, 72, 80), (200, 60, 55)
    s.torso(char, 0, UT_PX)
    fx, fy, _, _ = front()
    bx, by, _, _ = back()
    for x0, y0 in ((fx, fy), (bx, by)):
        s.d.rectangle([x0, y0, x0 + 20, y0 + 34], fill=CLEAR)
        s.d.rectangle([x0 + 108, y0, x0 + 127, y0 + 34], fill=CLEAR)
        s.d.ellipse([x0 + 40, y0 - 24, x0 + 88, y0 + 16], fill=CLEAR)
    for sd in ("R", "L"):
        x, y, w, _ = TORSO[sd]
        s.d.rectangle([x, y, x + w - 1, y + 28], fill=CLEAR)
    s.d.ellipse([fx + 40, fy + 36, fx + 88, fy + 84], outline=red, width=4)  # a fist under a crown
    s.d.rounded_rectangle([fx + 52, fy + 52, fx + 76, fy + 72], 4, fill=shade(char, 1.5))
    s.d.polygon([(fx + 52, fy + 50), (fx + 56, fy + 40), (fx + 64, fy + 47), (fx + 72, fy + 40), (fx + 76, fy + 50)],
                fill=GOLD)
    scuff(s, 17, 80, 0.8)  # faded with years of washing
    s.limbs((240, 236, 226), LOWER + 24, 128, 1.0, 0.9)  # hand wraps
    for slots in (RIGHT, LEFT):
        for sd in SIDES4:
            x, y, w, _ = slots[sd]
            for k in range(LOWER + 26, 126, 7):
                s.d.line([(x, y + k), (x + w - 1, y + k + 4)], fill=(200, 196, 186), width=1)
    legs(p, (120, 122, 130), HAND - 8)
    p.outer_stripe(red, 0, HAND - 8, 8)
    p.limb_band(shade((120, 122, 130), 0.8), HAND - 14, HAND - 8)
    shoes(p, WHITE, HAND - 8, red)
    return s.im, p.im


def vanta():
    """Duchess Vanta: a deep purple velvet gown with gold damask, a gold brooch at the collar, long sleeves with
    gold cuffs, the gown's long skirt to the floor."""
    s, p = T(), T()
    plum = (70, 24, 90)
    top(s, plum)
    overlay(s, damask_img((220, 170, 70)), 0.8)
    s.limb_band(GOLD, HAND - 8, HAND)
    fx, fy, _, _ = front()
    vneck(s, CLEAR, 30, 22)
    s.d.polygon([(fx + 64, fy + 30), (fx + 52, fy + 44), (fx + 64, fy + 58), (fx + 76, fy + 44)], fill=GOLD, outline=DARK)
    s.d.ellipse([fx + 58, fy + 38, fx + 70, fy + 50], fill=(160, 220, 255))
    sash(s, shade(plum, 0.7), UT_PX - 12, 10)
    legs(p, plum, 128)
    overlay(p, damask_img((220, 170, 70)), 0.8)
    p.limb_band(GOLD, 120, 128)
    return s.im, p.im


def nora():
    """Nora Bright: a tan belted trench coat over a blue blouse, epaulettes and storm flap, the BHN press pass on a
    lanyard, dark slacks and red sneakers."""
    s, p = T(), T()
    tan, blue = (196, 160, 110), (70, 120, 200)
    top(s, tan)
    s.limb_band(shade(tan, 0.8), HAND - 12, HAND - 6)
    fx, fy, _, _ = front()
    lapels(s, shade(tan, 0.88), 44, 36, blue)
    for x in (fx + 40, fx + 88):
        buttons(s, x, fy + 54, 3, 14, (90, 60, 40), 4)
    sash(s, shade(tan, 0.75), UT_PX - 26, 10)
    s.d.rectangle([fx + 56, fy + UT_PX - 28, fx + 72, fy + UT_PX - 14], outline=(90, 60, 40), width=3)
    s.d.line([(fx + 50, fy + 2), (fx + 60, fy + 40)], fill=(200, 40, 40), width=2)  # the lanyard
    s.d.rectangle([fx + 50, fy + 40, fx + 70, fy + 62], fill=WHITE, outline=DARK)
    s.d.rectangle([fx + 53, fy + 43, fx + 67, fy + 49], fill=(200, 40, 40))
    for sd in (RIGHT, LEFT):
        x, y, w, _ = sd["U"]
        s.d.rectangle([x + 8, y + 24, x + w - 8, y + 36], fill=shade(tan, 0.8))  # epaulettes
    legs(p, (50, 52, 60), HAND - 4)
    shoes(p, (200, 50, 50), HAND - 4, WHITE)
    return s.im, p.im


def okafor():
    """Dr. Okafor: a white lab coat over a teal blouse, pens in the breast pocket, the Ashgrove badge struck
    through with marker (she was fired), slate trousers."""
    s, p = T(), T()
    coat, teal = (240, 242, 244), (40, 150, 150)
    top(s, coat)
    fx, fy, _, _ = front()
    lapels(s, shade(coat, 0.9), 50, 34, teal)
    s.d.line([(fx + 64, fy + 50), (fx + 64, fy + UT_PX)], fill=shade(coat, 0.75), width=2)
    pocket(s, fx + 84, fy + 30, 24, 20, coat)
    for k, col in enumerate(((40, 80, 200), (200, 40, 40), DARK)):
        s.d.rectangle([fx + 88 + k * 6, fy + 22, fx + 91 + k * 6, fy + 34], fill=col)
    s.d.rectangle([fx + 16, fy + 34, fx + 40, fy + 50], fill=(150, 160, 200), outline=DARK)
    s.d.line([(fx + 14, fy + 52), (fx + 42, fy + 32)], fill=BLACK, width=3)
    pocket(s, fx + 14, fy + 70, 28, 22, coat)
    pocket(s, fx + 86, fy + 70, 28, 22, coat)
    legs(p, (70, 76, 90), HAND - 2)
    shoes(p, (240, 240, 240), HAND - 2, (60, 60, 64))
    return s.im, p.im


def ruth():
    """Radio Ruth: a mustard cardigan knitted with radio waves, a cream blouse collar, brown corduroys and walking
    boots."""
    s, p = T(), T()
    mustard, cord = (210, 160, 50), (120, 80, 50)
    top(s, mustard)
    s.limb_band(shade(mustard, 0.8), HAND - 10, HAND)
    fx, fy, _, _ = front()
    vneck(s, (240, 232, 210), 40, 26)
    s.d.line([(fx + 64, fy + 40), (fx + 64, fy + UT_PX)], fill=shade(mustard, 0.7), width=2)
    buttons(s, fx + 68, fy + 50, 3, 16, (120, 80, 50), 3)
    for side in (-1, 1):  # radio waves on each front panel
        cx = fx + 64 + side * 34
        for r in (8, 15, 22):
            s.d.arc([cx - r, fy + 64 - r, cx + r, fy + 64 + r], 210 if side < 0 else -30, 330 if side < 0 else 90,
                    fill=(110, 170, 220), width=3)
    legs(p, cord, HAND - 10)
    for slots in (RIGHT, LEFT):
        for sd in SIDES4:
            x, y, w, _ = slots[sd]
            for k in range(x + 3, x + w, 5):
                p.d.line([(k, y), (k, y + HAND - 10)], fill=shade(cord, 0.82), width=1)
    shoes(p, (70, 50, 36), HAND - 10)
    return s.im, p.im


def moth():
    """Auntie Moth: a plum tunic embroidered with gold moths, a lilac collar, bell sleeves, and a long skirt in a
    paisley of eyes and leaves (clear at the ankles for her sandals)."""
    s, p = T(), T()
    plum, lilac = (110, 40, 90), (190, 150, 220)
    top(s, plum)
    s.limb_band(lilac, HAND - 10, HAND - 2)
    fx, fy, _, _ = front()
    s.d.ellipse([fx + 36, fy - 14, fx + 92, fy + 22], fill=lilac)
    s.d.ellipse([fx + 46, fy - 14, fx + 82, fy + 12], fill=CLEAR)

    def moth_at(d, cx, cy, sc=1.0):
        for k in (-1, 1):
            d.ellipse([cx + k * 2 * sc - (12 * sc if k < 0 else 0), cy - 8 * sc, cx + k * 2 * sc + (0 if k < 0 else 12 * sc),
                       cy + 2 * sc], fill=GOLD)
            d.ellipse([cx + k * 2 * sc - (8 * sc if k < 0 else 0), cy, cx + k * 2 * sc + (0 if k < 0 else 8 * sc), cy + 8 * sc],
                      fill=shade(GOLD, 0.85))
        d.line([(cx, cy - 8 * sc), (cx, cy + 8 * sc)], fill=DARK, width=2)
    for cx, cy in ((fx + 30, fy + 50), (fx + 98, fy + 44), (fx + 64, fy + 82)):
        moth_at(s.d, cx, cy)
    bx, by, _, _ = back()
    moth_at(s.d, bx + 64, by + 50, 2.0)
    skirt = (60, 30, 70)
    legs(p, skirt, HAND - 4)
    rng = random.Random(4)
    for slots in (RIGHT, LEFT):
        for sd in SIDES4:
            x, y, w, _ = slots[sd]
            for _ in range(5):
                px, py = x + rng.randint(6, w - 12), y + rng.randint(6, HAND - 16)
                p.d.ellipse([px, py, px + 10, py + 6], outline=(200, 140, 60), width=2)
                p.d.ellipse([px + 3, py + 1, px + 7, py + 5], fill=(120, 190, 140))
    p.limb_band(lilac, HAND - 10, HAND - 4)
    return s.im, p.im


def tess():
    """Tinker Tess: an orange mechanic's coverall with rolled sleeves, a grease smear, a tool pocket with a wrench,
    the gear patch on the back, knee pads, steel-toe boots."""
    s, p = T(), T()
    org = (230, 120, 40)
    suit(s, org, LOWER - 6)
    s.limb_band(shade(org, 0.8), LOWER - 14, LOWER - 6)
    fx, fy, _, _ = front()
    lapels(s, shade(org, 0.85), 24, 26, (60, 60, 66))
    s.d.rectangle([fx + 62, fy + 22, fx + 66, fy + 128], fill=STEEL)
    pocket(s, fx + 18, fy + 30, 30, 26, org)
    s.d.line([(fx + 30, fy + 18), (fx + 30, fy + 40)], fill=(170, 175, 185), width=4)
    s.d.ellipse([fx + 25, fy + 12, fx + 35, fy + 22], outline=(170, 175, 185), width=3)
    for _ in range(1):
        s.d.ellipse([fx + 78, fy + 60, fx + 110, fy + 74], fill=(60, 50, 44, 200))
    bx, by, _, _ = back()
    gear = (60, 60, 66)
    s.d.ellipse([bx + 40, by + 26, bx + 88, by + 74], fill=gear)
    for k in range(8):
        a = k / 8 * math.pi * 2
        s.d.rectangle([bx + 64 + math.cos(a) * 26 - 4, by + 50 + math.sin(a) * 26 - 4,
                       bx + 64 + math.cos(a) * 26 + 4, by + 50 + math.sin(a) * 26 + 4], fill=gear)
    s.d.ellipse([bx + 56, by + 42, bx + 72, by + 58], fill=org)
    scuff(s, 9, 50)
    legs(p, org, HAND - 12)
    p.d.rectangle([TORSO["F"][0] + 62, TORSO["F"][1] + UT_PX - 4, TORSO["F"][0] + 66, TORSO["F"][1] + 128], fill=STEEL)
    for slots in (RIGHT, LEFT):
        x, y, w, _ = slots["F"]
        p.d.rounded_rectangle([x + 10, y + 46, x + w - 11, y + 66], 4, fill=(60, 60, 66), outline=DARK)
    shoes(p, (40, 36, 34), HAND - 12, STEEL)
    return s.im, p.im


def kiko():
    """Kiko: Master Hoshi's youngest student in a white student's gi with red trim at the collar and cuffs, the
    dojo's willow leaf on the back, white gi trousers."""
    s, p = T(), T()
    gi, red = (246, 244, 238), (210, 50, 50)
    top(s, gi, LOWER + 10)
    fx, fy, _, _ = front()
    s.d.polygon([(fx + 30, fy), (fx + 46, fy), (fx + 90, fy + 70), (fx + 74, fy + 70)], fill=red)  # the crossed collar
    s.d.polygon([(fx + 98, fy), (fx + 82, fy), (fx + 58, fy + 40), (fx + 66, fy + 50)], fill=shade(red, 0.85))
    s.limb_band(red, LOWER + 4, LOWER + 10)
    bx, by, _, _ = back()
    s.d.ellipse([bx + 50, by + 24, bx + 78, by + 70], fill=(90, 160, 90))
    s.d.line([(bx + 64, by + 22), (bx + 64, by + 72)], fill=(40, 90, 50), width=2)
    for k in range(0, 128, 20):
        s.d.line([(fx, fy + k + 4), (fx + 127, fy + k + 8)], fill=shade(gi, 0.9), width=1)
    legs(p, gi, HAND - 6)
    p.limb_band(shade(gi, 0.88), HAND - 10, HAND - 6)
    return s.im, p.im


# ---------------------------------------------------------------- the named helpers
def wren():
    """Wren: Halo Academy's navy school blazer with the gold halo crest on the pocket, a white shirt and a red
    striped tie, a grey pleated skirt (clear knees), knee socks and black shoes."""
    s, p = T(), T()
    navy = (30, 45, 100)
    top(s, navy)
    fx, fy, _, _ = front()
    lapels(s, shade(navy, 0.8), 52, 32, WHITE)
    tie(s, (180, 40, 50), 48)
    s.d.line([(fx + 60, fy + 20), (fx + 68, fy + 16)], fill=GOLD, width=2)
    s.d.ellipse([fx + 80, fy + 30, fx + 106, fy + 44], outline=GOLD, width=3)  # the halo crest
    pocket(s, fx + 80, fy + 46, 26, 20, navy)
    s.limb_band(GOLD, HAND - 6, HAND - 3)
    grey = (120, 124, 132)
    legs(p, grey, 34)
    for slots in (RIGHT, LEFT):
        for sd in SIDES4:
            x, y, w, _ = slots[sd]
            for k in range(x + 4, x + w, 10):
                p.d.line([(k, y), (k, y + 34)], fill=shade(grey, 0.75), width=2)
    p.limbs((240, 240, 240), LOWER + 6, HAND, 1.0, 0.92)
    shoes(p, BLACK, HAND)
    return s.im, p.im


def toby():
    """Toby: a sky blue tee with a rocket on it, red sleeve bands, denim dungaree shorts with a button bib, red
    sneakers."""
    s, p = T(), T()
    sky, denim = (100, 180, 240), (60, 90, 160)
    top(s, sky, 30)
    s.limb_band((220, 60, 60), 24, 30)
    fx, fy, _, _ = front()
    s.d.polygon([(fx + 64, fy + 12), (fx + 72, fy + 28), (fx + 72, fy + 50), (fx + 56, fy + 50), (fx + 56, fy + 28)],
                fill=WHITE, outline=DARK)
    s.d.ellipse([fx + 60, fy + 28, fx + 68, fy + 36], fill=(100, 180, 240), outline=DARK)
    s.d.polygon([(fx + 56, fy + 40), (fx + 48, fy + 54), (fx + 56, fy + 50)], fill=(220, 60, 60))
    s.d.polygon([(fx + 72, fy + 40), (fx + 80, fy + 54), (fx + 72, fy + 50)], fill=(220, 60, 60))
    s.d.polygon([(fx + 58, fy + 52), (fx + 64, fy + 64), (fx + 70, fy + 52)], fill=(255, 180, 60))
    s.d.rectangle([fx + 30, fy + 66, fx + 98, fy + UT_PX], fill=denim, outline=shade(denim, 0.7))
    for x in (fx + 38, fx + 90):
        s.d.ellipse([x - 4, fy + 68, x + 4, fy + 76], fill=GOLD)
    legs(p, denim, 30)
    p.limb_band(shade(denim, 1.2), 24, 30)
    shoes(p, (220, 60, 60), HAND, WHITE)
    return s.im, p.im


def flint():
    """Flint: a young Spark fighter's red sleeveless training top with taped seams and a flame mark, black fight
    shorts with a red waistband, taped hands and ankle wraps."""
    s, p = T(), T()
    red = (200, 50, 45)
    s.torso(red, 0, UT_PX)
    fx, fy, _, _ = front()
    bx, by, _, _ = back()
    for x0, y0 in ((fx, fy), (bx, by)):
        s.d.rectangle([x0, y0, x0 + 14, y0 + 30], fill=CLEAR)
        s.d.rectangle([x0 + 114, y0, x0 + 127, y0 + 30], fill=CLEAR)
        s.d.ellipse([x0 + 44, y0 - 20, x0 + 84, y0 + 12], fill=CLEAR)
    for sd in ("R", "L"):
        x, y, w, _ = TORSO[sd]
        s.d.rectangle([x, y, x + w - 1, y + 26], fill=CLEAR)
    s.d.polygon([(fx + 64, fy + 30), (fx + 52, fy + 66), (fx + 64, fy + 80), (fx + 76, fy + 66)], fill=(255, 170, 60))
    s.d.polygon([(fx + 64, fy + 50), (fx + 58, fy + 68), (fx + 64, fy + 76), (fx + 70, fy + 68)], fill=(255, 235, 150))
    for x in (fx + 20, fx + 106):
        s.d.line([(x, fy + 34), (x, fy + UT_PX)], fill=(230, 230, 220), width=4)  # tape
    s.limbs((236, 232, 222), HAND - 10, 128, 1.0, 0.9)
    legs(p, BLACK, 40)
    for sd in SIDES4:
        x, y, w, _ = TORSO[sd]
        p.d.rectangle([x, y + UT_PX - 4, x + w - 1, y + UT_PX + 6], fill=red)
    p.outer_stripe(red, 0, 40, 6)
    p.limb_band((236, 232, 222), HAND - 10, HAND + 2)
    shoes(p, (60, 60, 66), HAND + 2)
    return s.im, p.im


def finn():
    """Finn: Skipper Nell's deckhand grandson in a navy and white striped jersey under an orange life vest with a
    whistle and reflective bands, rolled canvas trousers and rubber boots."""
    s, p = T(), T()
    navy, vest = (30, 45, 100), (250, 120, 30)
    top(s, WHITE, HAND)
    s.hstripes(navy, 0, UT_PX, period=14, wd=6, limbs_to=HAND)
    for sd in SIDES4:
        x, y, w, _ = TORSO[sd]
        s.d.rectangle([x, y + 4, x + w - 1, y + UT_PX - 6], fill=vest)
        s.d.rectangle([x, y + 40, x + w - 1, y + 46], fill=(230, 230, 230))
        s.d.rectangle([x, y + 66, x + w - 1, y + 72], fill=(230, 230, 230))
    fx, fy, _, _ = front()
    s.d.rectangle([fx + 60, fy + 4, fx + 68, fy + UT_PX - 6], fill=shade(vest, 0.75))
    s.d.rectangle([fx + 82, fy + 20, fx + 94, fy + 26], fill=(200, 205, 215), outline=DARK)
    canvas = (190, 175, 140)
    legs(p, canvas, HAND - 16)
    p.limb_band(shade(canvas, 0.8), HAND - 24, HAND - 16)
    shoes(p, (240, 200, 50), HAND - 16)
    return s.im, p.im


def dace():
    """Dace: the salvage diver, in an orange and black drysuit with a chest harness, a depth gauge, knee plates
    and black dive boots."""
    s, p = T(), T()
    org = (240, 120, 30)
    suit(s, BLACK, HAND)
    for sd in SIDES4:
        x, y, w, _ = TORSO[sd]
        s.d.rectangle([x, y, x + w - 1, y + 40], fill=org)
    s.limbs(org, 0, 34)
    fx, fy, _, _ = front()
    for x in (fx + 34, fx + 94):
        s.d.line([(x, fy), (x, fy + 128)], fill=(60, 60, 64), width=7)
    s.d.line([(fx + 34, fy + 60), (fx + 94, fy + 60)], fill=(60, 60, 64), width=7)
    s.d.ellipse([fx + 56, fy + 52, fx + 72, fy + 68], fill=STEEL, outline=DARK)
    badge(s, fx + 64, fy + 86, 9, (200, 220, 230))
    hands(s, (40, 40, 44))
    legs(p, BLACK, 128)
    for slots in (RIGHT, LEFT):
        x, y, w, _ = slots["F"]
        p.d.rounded_rectangle([x + 8, y + 46, x + w - 9, y + 66], 4, fill=org, outline=DARK)
    p.outer_stripe(org, 0, HAND, 6)
    return s.im, p.im


def ambrose():
    """Ambrose the Astonishing: a faded midnight tailcoat sewn with stars, a gold waistcoat with a watch chain, a
    white shirt front and a red bow tie, striped stage trousers."""
    s, p = T(), T()
    mid = (34, 40, 90)
    top(s, mid)
    overlay(s, stars_img(12, 90, (230, 220, 180)), 0.7)
    fx, fy, _, _ = front()
    s.d.polygon([(fx + 30, fy), (fx + 98, fy), (fx + 90, fy + UT_PX), (fx + 38, fy + UT_PX)], fill=(200, 160, 60))
    s.d.polygon([(fx + 50, fy), (fx + 78, fy), (fx + 64, fy + 40)], fill=WHITE)
    tie(s, (190, 40, 50), bow=True)
    buttons(s, fx + 64, fy + 50, 4, 13, (120, 90, 30), 3)
    chain(s.d, (fx + 40, fy + 66), (fx + 62, fy + 74), (230, 200, 100), 6)
    for sd in (-1, 1):
        s.d.polygon([(fx + 64 + sd * 34, fy), (fx + 64 + sd * 46, fy), (fx + 64 + sd * 26, fy + UT_PX),
                     (fx + 64 + sd * 20, fy + UT_PX)], fill=shade(mid, 0.8))
    s.limb_band(WHITE, HAND - 8, HAND)
    scuff(s, 21, 40, 0.85)
    legs(p, (30, 30, 36), HAND - 4)
    for slots in (RIGHT, LEFT):
        for sd in SIDES4:
            x, y, w, _ = slots[sd]
            for k in range(x + 6, x + w, 12):
                p.d.line([(k, y), (k, y + HAND - 4)], fill=(80, 80, 96), width=2)
    shoes(p, (14, 14, 16), HAND - 4, (60, 60, 64))
    return s.im, p.im


def hoshi():
    """Master Hoshi: a grey-blue master's gi with a dark collar, the dojo's willow crest on the back, wide dark
    hakama trousers with pleats, white tabi."""
    s, p = T(), T()
    gi, dark = (120, 140, 160), (34, 36, 50)
    top(s, gi, HAND - 2)
    fx, fy, _, _ = front()
    s.d.polygon([(fx + 30, fy), (fx + 46, fy), (fx + 90, fy + 78), (fx + 74, fy + 78)], fill=dark)
    s.d.polygon([(fx + 98, fy), (fx + 82, fy), (fx + 58, fy + 42), (fx + 66, fy + 52)], fill=shade(dark, 1.2))
    bx, by, _, _ = back()
    s.d.ellipse([bx + 36, by + 18, bx + 92, by + 74], outline=dark, width=4)
    for k in range(5):
        s.d.arc([bx + 44 + k * 8, by + 30, bx + 64 + k * 8, by + 66], 90, 180, fill=(70, 120, 80), width=3)
    sash(s, dark, UT_PX - 14, 12)
    legs(p, dark, HAND)
    for slots in (RIGHT, LEFT):
        for sd in SIDES4:
            x, y, w, _ = slots[sd]
            for k in range(x + 8, x + w, 14):
                p.d.line([(k, y), (k, y + HAND)], fill=shade(dark, 1.4), width=2)
    shoes(p, (240, 240, 236), HAND, (120, 120, 120))
    return s.im, p.im


# ---------------------------------------------------------------- the finale villains
def halo():
    """Headmaster Halo: a black academic gown with wide gold-trimmed sleeves over a white waistcoat, the gold halo
    crest on the chest and back, grey trousers."""
    s, p = T(), T()
    gown = (30, 30, 40)
    top(s, gown)
    s.limb_band(GOLD, HAND - 14, HAND - 6)
    fx, fy, _, _ = front()
    s.d.rectangle([fx + 36, fy, fx + 92, fy + UT_PX], fill=WHITE)
    tie(s, GOLD, 50)
    for sd in (-1, 1):
        s.d.rectangle([fx + 64 + sd * 28 - 4, fy, fx + 64 + sd * 28 + 4, fy + UT_PX], fill=GOLD)
    s.d.ellipse([fx + 72, fy + 60, fx + 90, fy + 68], outline=GOLD, width=3)
    bx, by, _, _ = back()
    s.d.ellipse([bx + 30, by + 30, bx + 98, by + 54], outline=GOLD, width=6)
    s.d.ellipse([bx + 54, by + 56, bx + 74, by + 76], fill=GOLD)
    legs(p, (90, 90, 100), HAND - 4)
    shoes(p, (14, 14, 16), HAND - 4)
    return s.im, p.im


def redline():
    """Redline: a red racing suit with a black checker band across the chest, white side stripes, flames up the
    shins and the King of the Rooftops' number roundel, black racing gloves and boots."""
    s, p = T(), T()
    red = (220, 40, 40)
    suit(s, red, HAND)
    for sd in SIDES4:
        x, y, w, _ = TORSO[sd]
        checker(s, x, y + 22, w, 14, BLACK, WHITE, 7)
    side_stripes(s, WHITE, 0, HAND, 6)
    fx, fy, _, _ = front()
    badge(s, fx + 64, fy + 66, 16, WHITE)
    s.d.polygon([(fx + 60, fy + 56), (fx + 70, fy + 56), (fx + 62, fy + 66), (fx + 70, fy + 66), (fx + 58, fy + 78),
                 (fx + 62, fy + 68), (fx + 56, fy + 68)], fill=red)
    hands(s, BLACK)
    legs(p, red, 128)
    p.outer_stripe(WHITE, 0, HAND, 6)
    for slots in (RIGHT, LEFT):
        for sd in SIDES4:
            x, y, w, _ = slots[sd]
            flames(p, x, y + LOWER - 10, w, HAND - LOWER + 10, (255, 150, 40), (255, 230, 120))
    p.limb_band(BLACK, HAND, 128)
    return s.im, p.im


def masque():
    """Madame Masque-a-rade: a purple and gold harlequin bodice with a gold collar, long purple gloves, harlequin
    tights and black heeled boots."""
    s, p = T(), T()
    purple = (90, 30, 130)
    suit(s, purple, HAND)
    for sd in SIDES4:
        x, y, w, _ = TORSO[sd]
        s.d.rectangle([x, y, x + w - 1, y + UT_PX], fill=(255, 255, 255, 255))
    pat = harlequin_img((110, 40, 160), (220, 180, 70), DARK)
    hl = Image.new("RGBA", (W, H), CLEAR)
    for sd in SIDES4:
        x, y, w, _ = TORSO[sd]
        hl.paste(pat.crop((x, y, x + w, y + UT_PX)), (x, y))
    s.im.alpha_composite(hl)
    s.d = ImageDraw.Draw(s.im)
    fx, fy, _, _ = front()
    s.d.polygon([(fx + 30, fy), (fx + 98, fy), (fx + 64, fy + 26)], fill=GOLD, outline=DARK)
    s.limbs(shade(purple, 0.8), LOWER - 6, 128, 1.0, 0.85)
    s.limb_band(GOLD, LOWER - 6, LOWER - 2)
    legs(p, purple, HAND - 10)
    pl = Image.new("RGBA", (W, H), CLEAR)
    for slots in (RIGHT, LEFT):
        for sd in SIDES4:
            x, y, w, _ = slots[sd]
            pl.paste(pat.crop((x, y, x + w, y + HAND - 10)), (x, y))
    p.im.alpha_composite(pl)
    p.d = ImageDraw.Draw(p.im)
    shoes(p, (20, 18, 24), HAND - 10)
    return s.im, p.im


def harvest_king():
    """The Harvest King: mustard thresher overalls over a forest green shirt, the wheat crown on the bib, riveted
    straps, corn-yellow knee patches, mud-brown boots."""
    s, p = T(), T()
    forest, mustard = (40, 100, 50), (210, 170, 50)
    top(s, forest, HAND - 4)
    overlay(s, plaid_img(forest, (20, 60, 30), (160, 200, 120)), 0.8)
    fx, fy, _, _ = front()
    s.d.rectangle([fx + 22, fy + 30, fx + 106, fy + UT_PX], fill=mustard, outline=shade(mustard, 0.7))
    s.d.polygon([(fx + 44, fy + 64), (fx + 48, fy + 44), (fx + 56, fy + 58), (fx + 64, fy + 40), (fx + 72, fy + 58),
                 (fx + 80, fy + 44), (fx + 84, fy + 64)], fill=(240, 210, 90), outline=(120, 90, 30))
    for k in range(5):
        s.d.line([(fx + 46 + k * 9, fy + 66), (fx + 46 + k * 9, fy + 80)], fill=(200, 160, 60), width=3)
    for x in (fx + 28, fx + 100):
        s.d.rectangle([x - 5, fy, x + 5, fy + 32], fill=mustard)
        s.d.ellipse([x - 5, fy + 26, x + 5, fy + 36], fill=STEEL, outline=DARK)
    legs(p, mustard, HAND - 12)
    for slots in (RIGHT, LEFT):
        x, y, w, _ = slots["F"]
        p.d.rectangle([x + 12, y + 40, x + w - 13, y + 62], fill=(240, 220, 100), outline=shade(mustard, 0.6))
    shoes(p, (90, 60, 40), HAND - 12)
    scuff(p, 3, 50)
    return s.im, p.im


def bramblebeast():
    """The Bramblebeast (a cartoon crop creature): mossy bark skin knotted with vines and leaves, pumpkin rind
    plates on the chest and shoulders with a glowing seam, root-gnarled hands and feet."""
    s, p = T(), T()
    bark, moss, rind = (90, 70, 46), (70, 130, 60), (240, 140, 40)
    suit(s, bark, 128)
    veins = veins_img((60, 120, 50), 41, 70)
    overlay(s, veins)
    fx, fy, _, _ = front()
    for k in range(4):  # the pumpkin rind plate on the chest, ribbed
        x0 = fx + 22 + k * 21
        s.d.rounded_rectangle([x0, fy + 16, x0 + 20, fy + 80], 9, fill=rind, outline=(150, 80, 20), width=2)
    s.d.line([(fx + 30, fy + 48), (fx + 98, fy + 48)], fill=(255, 230, 120), width=3)
    for slots in (RIGHT, LEFT):
        for sd in SIDES4:
            x, y, w, _ = slots[sd]
            s.d.rounded_rectangle([x + 4, y + 2, x + w - 5, y + 22], 8, fill=rind, outline=(150, 80, 20), width=2)
    s.limbs((70, 50, 30), HAND, 128, 1.1, 0.8)
    leaves = sheet(lambda d: [d.ellipse([x, y, x + 9, y + 5], fill=moss + (255,)) for x, y in
                              [(random.Random(i).randrange(W), random.Random(i * 7).randrange(H)) for i in range(220)]])
    overlay(s, leaves, 0.9)
    legs(p, bark, 128)
    overlay(p, veins)
    overlay(p, leaves, 0.9)
    p.limbs((70, 50, 30), HAND, 128, 1.1, 0.8)
    return s.im, p.im


def brine():
    """Captain Brine: a riveted brass diving rig with portholes and pressure gauges, a teal undersuit, a pirate
    coat's maroon cuffs with gold buttons, the crossed-hooks crew mark and heavy lead boots."""
    s, p = T(), T()
    brass, teal, maroon = (190, 140, 70), (20, 110, 120), (110, 30, 40)
    suit(s, teal, HAND)
    for sd in SIDES4:
        x, y, w, _ = TORSO[sd]
        s.d.rectangle([x, y, x + w - 1, y + 56], fill=brass)
        for k in range(x + 6, x + w, 12):
            s.d.ellipse([k - 2, y + 52, k + 2, y + 56], fill=shade(brass, 0.6))
    fx, fy, _, _ = front()
    for cx in (fx + 40, fx + 88):
        s.d.ellipse([cx - 12, fy + 16, cx + 12, fy + 40], fill=(120, 200, 210), outline=shade(brass, 0.5), width=4)
    s.d.ellipse([fx + 54, fy + 68, fx + 74, fy + 88], fill=WHITE, outline=DARK, width=2)
    s.d.line([(fx + 64, fy + 78), (fx + 70, fy + 72)], fill=(200, 40, 40), width=2)
    s.limbs(maroon, HAND - 22, HAND, 1.0, 0.85)
    for slots in (RIGHT, LEFT):
        x, y, w, _ = slots["F"]
        buttons(s, x + w // 2, y + HAND - 12, 1, 0, GOLD, 4)
    hands(s, brass)
    bx, by, _, _ = back()
    for k in (-1, 1):
        s.d.line([(bx + 64 - k * 18, by + 70), (bx + 64 + k * 14, by + 100)], fill=GOLD, width=6)
    legs(p, teal, HAND - 16)
    shoes(p, (70, 74, 84), HAND - 16, (40, 42, 48))
    p.limb_band(brass, HAND - 16, HAND - 10)
    return s.im, p.im


def pitboss():
    """The Pitboss: a maroon pinstripe tuxedo with gold satin lapels, a white wing-collar shirt and black bow tie,
    a gold cummerbund, gold cufflinks; black trousers with a gold stripe and spats over his shoes."""
    s, p = T(), T()
    maroon = (110, 22, 30)
    top(s, maroon)
    overlay(s, pinstripe_img((230, 190, 120)))
    fx, fy, _, _ = front()
    lapels(s, GOLD, 64, 38, WHITE)
    tie(s, BLACK, bow=True)
    buttons(s, fx + 64, fy + 32, 2, 12, BLACK, 3)
    sash(s, GOLD, UT_PX - 16, 12)
    s.limb_band(WHITE, HAND - 6, HAND)
    for slots in (RIGHT, LEFT):
        x, y, w, _ = slots["F"]
        s.d.rectangle([x + 28, y + HAND - 5, x + 36, y + HAND - 1], fill=GOLD)
    legs(p, BLACK, HAND - 10)
    p.outer_stripe(GOLD, 0, HAND - 10, 5)
    p.limbs((240, 236, 226), HAND - 10, HAND + 6, 1.0, 0.9)  # spats
    shoes(p, (14, 14, 16), HAND + 6)
    return s.im, p.im


def tidewright():
    """The Tidewright (a guardian machine): a bronze and teal plated robe grown with coral and barnacles, wave
    glyphs down the front, the orb crest, a teal skirt of overlapping scale plates."""
    s, p = T(), T()
    bronze, teal = (170, 120, 70), (30, 110, 120)
    suit(s, teal, HAND)
    for sd in SIDES4:
        x, y, w, _ = TORSO[sd]
        for k in range(0, UT_PX, 18):
            s.d.rectangle([x, y + k, x + w - 1, y + k + 14], fill=bronze, outline=shade(bronze, 0.6))
    fx, fy, _, _ = front()
    s.d.rectangle([fx + 50, fy, fx + 78, fy + 128], fill=teal)
    for k in range(5):
        wave(s.d, fx + 64, fy + 12 + k * 22, (120, 255, 230), 0.9, 3)
    rng = random.Random(8)
    for _ in range(26):  # coral and barnacles
        x, y = rng.randrange(fx, fx + 128), rng.randrange(fy, fy + UT_PX)
        if not 48 < x - fx < 80:
            s.d.ellipse([x - 4, y - 4, x + 4, y + 4], fill=(240, 130, 120), outline=(150, 70, 60))
    for slots in (RIGHT, LEFT):
        for sd in SIDES4:
            x, y, w, _ = slots[sd]
            for k in range(0, HAND, 16):
                s.d.rectangle([x, y + k, x + w - 1, y + k + 10], fill=bronze, outline=shade(bronze, 0.6))
    hands(s, bronze)
    legs(p, teal, HAND)
    for slots in (RIGHT, LEFT):
        for sd in SIDES4:
            x, y, w, _ = slots[sd]
            for j, k in enumerate(range(0, HAND, 10)):
                for i in range(-8 if j % 2 else 0, w, 16):
                    p.d.arc([x + i, y + k, x + i + 16, y + k + 14], 0, 180, fill=bronze, width=3)
    shoes(p, bronze, HAND, shade(bronze, 0.5))
    return s.im, p.im


def vesper():
    """Vesper, the Evening Star: a night-sky bodysuit (deep purple to midnight) scattered with stars, the evening
    star crest on the chest in white and lilac, silver gloves and boots."""
    s, p = T(), T()
    deep = (60, 20, 100)
    suit(s, deep, HAND)
    overlay(s, stars_img(3))
    fx, fy, _, _ = front()
    for k, (r, c) in enumerate(((30, (240, 240, 250)), (20, (200, 150, 255)))):
        pts = []
        for i in range(10):
            a = -math.pi / 2 + i * math.pi / 5
            rr = r if i % 2 == 0 else r * 0.42
            pts.append((fx + 64 + math.cos(a) * rr, fy + 46 + math.sin(a) * rr))
        s.d.polygon(pts, fill=c)
    s.torso_sides_stripe((200, 150, 255), 0, UT_PX, 4)
    hands(s, (210, 214, 226), HAND - 8)
    legs(p, deep, HAND - 10)
    overlay(p, stars_img(4))
    p.outer_stripe((200, 150, 255), 0, HAND - 10, 4)
    shoes(p, (210, 214, 226), HAND - 10, (120, 120, 140))
    return s.im, p.im


def catchpole():
    """Catchpole the Spark catcher: an olive ranger shirt under a brown leather harness with net pouches and a
    tracker clip, cargo trousers with knee guards and rope coils at the hip."""
    s, p = T(), T()
    olive, leather = (90, 110, 40), (120, 75, 45)
    top(s, olive, HAND - 6)
    overlay(s, net_img((50, 60, 30)))
    fx, fy, _, _ = front()
    for a, b in (((fx + 10, fy), (fx + 118, fy + UT_PX)), ((fx + 118, fy), (fx + 10, fy + UT_PX))):
        s.d.line([a, b], fill=leather, width=10)
    for x in (fx + 22, fx + 86):
        s.d.rectangle([x, fy + 64, x + 20, fy + 86], fill=shade(leather, 1.15), outline=DARK)
    badge(s, fx + 64, fy + 51, 8, (170, 255, 90))
    sash(s, leather, UT_PX - 12, 10)
    legs(p, (110, 100, 70), HAND - 12)
    for slots in (RIGHT, LEFT):
        x, y, w, _ = slots["F"]
        p.d.rounded_rectangle([x + 10, y + 44, x + w - 11, y + 66], 4, fill=leather, outline=DARK)
        x, y, w, _ = slots["R" if slots is RIGHT else "L"]
        pocket(p, x + 10, y + 12, w - 20, 22, (110, 100, 70))
    shoes(p, (70, 46, 30), HAND - 12)
    return s.im, p.im


def scorch():
    """Sal Scorch: a charcoal suit cracked with glowing magma veins, an orange shirt, flame cuffs, and the Torch
    Crew's torch mark on the back."""
    s, p = T(), T()
    char = (40, 38, 40)
    top(s, char)
    overlay(s, veins_img((255, 120, 30), 5, 50))
    fx, fy, _, _ = front()
    lapels(s, shade(char, 0.8), 54, 32, (240, 130, 40))
    for slots in (RIGHT, LEFT):
        for sd in SIDES4:
            x, y, w, _ = slots[sd]
            flames(s, x, y + HAND - 22, w, 22, (255, 110, 30), (255, 220, 100))
    bx, by, _, _ = back()
    s.d.polygon([(bx + 56, by + 50), (bx + 72, by + 50), (bx + 68, by + 96), (bx + 60, by + 96)], fill=(90, 80, 70))
    s.d.polygon([(bx + 64, by + 10), (bx + 50, by + 50), (bx + 78, by + 50)], fill=(255, 120, 30))
    s.d.polygon([(bx + 64, by + 24), (bx + 57, by + 48), (bx + 71, by + 48)], fill=(255, 230, 120))
    legs(p, char, HAND - 4)
    overlay(p, veins_img((255, 120, 30), 6, 30))
    shoes(p, (20, 18, 18), HAND - 4)
    return s.im, p.im


def censor():
    """The Censor: a black tuxedo crossed with white redaction bars (blank black and white strips, no words), a
    white shirt and black tie, white gloves."""
    s, p = T(), T()
    top(s, BLACK)
    fx, fy, _, _ = front()
    lapels(s, (50, 50, 56), 60, 34, WHITE)
    tie(s, BLACK, 54)
    rng = random.Random(13)
    for sd in SIDES4:
        x, y, w, _ = TORSO[sd]
        for k in range(10, UT_PX, 22):
            if sd == "F" and 30 < k < 64:
                continue
            x0 = x + rng.randint(0, 20)
            s.d.rectangle([x0, y + k, x0 + rng.randint(30, w - 10), y + k + 6], fill=WHITE)
    for slots in (RIGHT, LEFT):
        for sd in SIDES4:
            x, y, w, _ = slots[sd]
            s.d.rectangle([x + 6, y + 30, x + w - 12, y + 35], fill=WHITE)
    hands(s, WHITE)
    legs(p, BLACK, HAND - 4)
    for slots in (RIGHT, LEFT):
        x, y, w, _ = slots["F"]
        p.d.rectangle([x + 8, y + 50, x + w - 16, y + 55], fill=WHITE)
    shoes(p, (14, 14, 16), HAND - 4, (70, 70, 76))
    return s.im, p.im


def holloway():
    """Doctor Holloway: a director's long white lab coat with riveted steel shoulder plates, an indigo shirt and
    tie, the Ashgrove Labs crest (a flask in a gear), steel-trimmed gloves and boots."""
    s, p = T(), T()
    coat, indigo = (244, 244, 246), (60, 50, 150)
    top(s, coat)
    fx, fy, _, _ = front()
    lapels(s, shade(coat, 0.88), 56, 34, indigo)
    tie(s, (30, 30, 40), 50)
    badge(s, fx + 94, fy + 34, 12, (80, 255, 255))
    s.d.polygon([(fx + 90, fy + 28), (fx + 98, fy + 28), (fx + 101, fy + 40), (fx + 87, fy + 40)], fill=indigo)
    for slots in (RIGHT, LEFT):
        s.limb_band((180, 186, 196), 0, 16)
        for sd in SIDES4:
            x, y, w, _ = slots[sd]
            for k in range(x + 8, x + w, 16):
                s.d.ellipse([k - 2, y + 8, k + 2, y + 12], fill=STEEL)
    hands(s, (180, 186, 196))
    legs(p, (40, 40, 50), HAND - 8)
    for sd in SIDES4:  # the coat's long skirts over the lower torso
        x, y, w, _ = TORSO[sd]
        p.d.rectangle([x, y + UT_PX - 4, x + w - 1, y + 128], fill=coat)
    shoes(p, (180, 186, 196), HAND - 8, STEEL)
    return s.im, p.im


def voidhound():
    """The Voidhound (a hunting machine from the stars): a dark starfield shell in plates outlined with
    ultraviolet seams, a hound's-eye crest on the chest, talon-plated hands and paw-plated feet."""
    s, p = T(), T()
    shell, uv = (40, 44, 60), (190, 90, 255)
    suit(s, shell, HAND)
    overlay(s, stars_img(22, 120, (200, 190, 255)))
    for sd in SIDES4:
        x, y, w, _ = TORSO[sd]
        for k in range(0, 128, 32):
            s.d.line([(x, y + k), (x + w - 1, y + k + 10)], fill=uv, width=2)
    fx, fy, _, _ = front()
    s.d.polygon([(fx + 64, fy + 22), (fx + 92, fy + 46), (fx + 64, fy + 70), (fx + 36, fy + 46)], fill=DARK, outline=uv)
    s.d.ellipse([fx + 52, fy + 36, fx + 76, fy + 56], fill=uv)
    s.d.ellipse([fx + 60, fy + 42, fx + 68, fy + 50], fill=WHITE)
    s.limb_line(uv, 20, 1.0, 2)
    s.limb_line(uv, LOWER, 1.0, 2)
    hands(s, (70, 60, 110))
    legs(p, shell, HAND)
    overlay(p, stars_img(23, 60, (200, 190, 255)))
    p.limb_line(uv, LOWER, 1.0, 2)
    p.outer_stripe(uv, 0, HAND, 3)
    shoes(p, (70, 60, 110), HAND, uv)
    return s.im, p.im


def morrow():
    """Morrow the Mirage: a black stage tuxedo lined in violet, a waistcoat of mirror shards, the four card suits
    on the cuffs, white gloves, black trousers with a violet stripe."""
    s, p = T(), T()
    top(s, BLACK)
    fx, fy, _, _ = front()
    s.d.polygon([(fx + 34, fy), (fx + 94, fy), (fx + 86, fy + UT_PX), (fx + 42, fy + UT_PX)], fill=(170, 176, 190))
    rng = random.Random(19)
    for _ in range(26):
        x, y = rng.randint(fx + 40, fx + 86), rng.randint(fy + 4, fy + UT_PX - 6)
        pts = [(x, y), (x + rng.randint(4, 10), y + rng.randint(-6, 6)), (x + rng.randint(-4, 6), y + rng.randint(5, 12))]
        s.d.polygon(pts, fill=rng.choice(((220, 226, 240), (150, 156, 176), (200, 170, 240))), outline=(90, 90, 110))
    lapels(s, (120, 80, 220), 64, 34)
    tie(s, (120, 80, 220), bow=True)
    for slots in (RIGHT, LEFT):
        x, y, w, _ = slots["F"]
        for k, sym in enumerate(("o", "d", "h", "c")):
            cx, cy = x + 10 + k * 14, y + HAND - 14
            if sym in ("o", "d"):
                s.d.polygon([(cx, cy - 5), (cx + 5, cy), (cx, cy + 5), (cx - 5, cy)], fill=(200, 60, 80))
            else:
                s.d.ellipse([cx - 4, cy - 4, cx + 4, cy + 4], fill=WHITE)
    hands(s, WHITE)
    legs(p, BLACK, HAND - 4)
    p.outer_stripe((120, 80, 220), 0, HAND - 4, 4)
    shoes(p, (14, 14, 16), HAND - 4, (70, 70, 76))
    return s.im, p.im


def clawback():
    """Clawback the Repo King: a mustard repo jumpsuit with charcoal shoulder panels and hi-vis bands, the hook mark
    on the back, a name tag with a hook, charcoal gloves and steel-cap boots."""
    s, p = T(), T()
    mustard, charcoal = (230, 190, 60), (55, 58, 66)
    suit(s, mustard, HAND)
    for sd in SIDES4:
        x, y, w, _ = TORSO[sd]
        s.d.rectangle([x, y, x + w - 1, y + 24], fill=charcoal)
        s.d.rectangle([x, y + 70, x + w - 1, y + 78], fill=(230, 230, 230))
    s.limbs(charcoal, 0, 22)
    s.limb_band((230, 230, 230), 40, 46)
    fx, fy, _, _ = front()
    s.d.rectangle([fx + 62, fy + 24, fx + 66, fy + 128], fill=STEEL)
    s.d.rectangle([fx + 80, fy + 34, fx + 108, fy + 46], fill=WHITE, outline=DARK)
    s.d.arc([fx + 86, fy + 36, fx + 96, fy + 46], 0, 270, fill=(200, 80, 40), width=2)
    bx, by, _, _ = back()
    s.d.line([(bx + 64, by + 30), (bx + 64, by + 70)], fill=charcoal, width=10)
    s.d.arc([bx + 44, by + 56, bx + 84, by + 96], 0, 200, fill=charcoal, width=10)
    hands(s, charcoal)
    legs(p, mustard, HAND - 12)
    p.limb_band((230, 230, 230), LOWER - 4, LOWER + 2)
    shoes(p, charcoal, HAND - 12, STEEL)
    return s.im, p.im


def gale():
    """Gale, the Master's fallen student: a teal fighter's top open at the collar with wind swirls, a white sash,
    fighter's wraps on the forearms, wide black hakama."""
    s, p = T(), T()
    teal = (40, 160, 150)
    top(s, teal, LOWER)
    fx, fy, _, _ = front()
    s.d.polygon([(fx + 40, fy), (fx + 88, fy), (fx + 64, fy + 44)], fill=CLEAR)
    for cx, cy in ((fx + 28, fy + 60), (fx + 100, fy + 40), (TORSO["B"][0] + 64, TORSO["B"][1] + 50)):
        for r in (6, 12, 18):
            s.d.arc([cx - r, cy - r, cx + r, cy + r], 200, 520 - r * 8, fill=(200, 255, 245), width=3)
    sash(s, WHITE, UT_PX - 14, 12)
    s.limbs((236, 232, 222), LOWER, HAND + 4, 1.0, 0.9)
    for slots in (RIGHT, LEFT):
        for sd in SIDES4:
            x, y, w, _ = slots[sd]
            for k in range(LOWER + 3, HAND + 4, 7):
                s.d.line([(x, y + k), (x + w - 1, y + k + 4)], fill=(190, 186, 176), width=1)
    legs(p, BLACK, HAND)
    for slots in (RIGHT, LEFT):
        for sd in SIDES4:
            x, y, w, _ = slots[sd]
            for k in range(x + 8, x + w, 14):
                p.d.line([(k, y), (k, y + HAND)], fill=(70, 70, 80), width=2)
    return s.im, p.im


# ---------------------------------------------------------------- the famous fakes (lore step 4, 2026-11-18 art)
# Radiant, Bulwark and Skylance are copies of the city's three famous heroes, so each wears a hero's suit of its
# own design (original marks; no real hero's costume or logo). Their creator look keeps its cape, gloves, boots,
# shoulders, belt and chest emblem as parts on top (Shared.PeopleLooks.strip), so each chest leaves the emblem's
# spot (centre, a little above the middle) as a field the emblem sits in. Bold shapes in two or three colours so
# each reads at a glance on a phone.
EMBLEM_Y = 36  # the creator emblem's centre on the chest (LookKit: 0.25 studs over the upper torso's middle)


def rays(d, cx, cy, r0, r1, n, a0, a1, c, wd=0.09):
    """A fan of n tapered rays from radius r0 to r1 between angles a0 and a1 (radians, 0 = right, y down)."""
    for i in range(n):
        a = a0 + (a1 - a0) * (i + 0.5) / n
        d.polygon([(cx + math.cos(a - wd) * r0, cy + math.sin(a - wd) * r0), (cx + math.cos(a) * r1, cy + math.sin(a) * r1),
                   (cx + math.cos(a + wd) * r0, cy + math.sin(a + wd) * r0)], fill=c)


def radiant():
    """Radiant, the Golden Dawn (a famous fake, the Light path): a gold suit with a white dawn yoke across the
    shoulders and a fan of sunrise rays round the chest emblem, white side panels with a gold seam, white forearms
    banded in gold chevrons; on the back a white rising sun over a horizon line; white legs with gold sun-flare
    stripes and gold boots."""
    s, p = T(), T()
    gold, pale, flare = (250, 196, 40), (255, 236, 150), (255, 246, 120)
    suit(s, gold, HAND)
    fx, fy, _, _ = front()
    bx, by, _, _ = back()
    # the dawn yoke: a white band over the shoulders, dipping to a point under the emblem
    for sd in SIDES4:
        x, y, w, _ = TORSO[sd]
        s.d.rectangle([x, y, x + w - 1, y + 12], fill=WHITE)
    s.d.polygon([(fx, fy), (fx + 127, fy), (fx + 127, fy + 14), (fx + 64, fy + 30), (fx, fy + 14)], fill=WHITE)
    # sunrise rays fanning out round the emblem, a pale glow behind it
    s.d.ellipse([fx + 30, fy + EMBLEM_Y - 34, fx + 98, fy + EMBLEM_Y + 34], fill=pale)
    rays(s.d, fx + 64, fy + EMBLEM_Y, 32, 64, 9, math.radians(-200), math.radians(20), pale, 0.11)
    s.d.ellipse([fx + 36, fy + EMBLEM_Y - 28, fx + 92, fy + EMBLEM_Y + 28], fill=WHITE, outline=shade(gold, 0.8), width=3)
    # the horizon line under the sun and the gold waist band
    s.d.rectangle([fx, fy + 72, fx + 127, fy + 77], fill=WHITE)
    s.d.rectangle([fx, fy + 80, fx + 127, fy + 82], fill=shade(gold, 0.75))
    # white side panels with a gold seam
    s.torso_sides_stripe(WHITE, 0, 128, 30)
    s.torso_sides_stripe(gold, 0, 128, 4)
    # the back: a white rising sun with rays over the horizon line
    rays(s.d, bx + 64, by + 74, 30, 62, 7, math.radians(-180), math.radians(0), WHITE, 0.12)
    s.d.pieslice([bx + 34, by + 44, bx + 94, by + 104], 180, 360, fill=WHITE, outline=shade(gold, 0.8), width=3)
    s.d.rectangle([bx, by + 74, bx + 127, by + 79], fill=WHITE)
    # sleeves: gold upper arm, white forearm with gold chevrons, gold cuffs (Long Cuffs sit over them)
    s.limbs(WHITE, LOWER, HAND, 1.04, 0.9)
    for slots in (RIGHT, LEFT):
        for sd in SIDES4:
            x, y, w, _ = slots[sd]
            for k in (LOWER + 10, LOWER + 30):
                s.d.line([(x, y + k), (x + w // 2, y + k + 10), (x + w - 1, y + k)], fill=gold, width=6)
    s.limb_band(gold, HAND - 4, HAND)
    hands(s, WHITE)
    # legs: gold over the hips, white legs with a gold sun-flare stripe widening down the outer side
    legs(p, WHITE, HAND - 6)
    p.torso(gold, UT_PX - 4, 128, 1.0, 0.86)
    for slots, outer in ((RIGHT, "R"), (LEFT, "L")):
        x, y, w, _ = slots[outer]
        p.d.polygon([(x + w // 2 - 4, y), (x + w // 2 + 4, y), (x + w - 6, y + HAND - 6), (x + 6, y + HAND - 6)],
                    fill=gold)
        p.d.polygon([(x + w // 2 - 2, y + 20), (x + w // 2 + 2, y + 20), (x + w - 18, y + HAND - 6),
                     (x + 18, y + HAND - 6)], fill=flare)
    p.limb_line(gold, LOWER, 0.85, 3)
    shoes(p, gold, HAND - 6, shade(gold, 0.6))
    return s.im, p.im


def bulwark():
    """Bulwark, the Unbreakable (a famous fake, the Colossus path): a royal blue armoured suit with a silver chest
    plate edged in yellow, rivets and segmented belly plates under it, silver armour rings on the upper arms and
    plated forearms; on the back a silver backplate with a yellow hexagon over a spine ridge; blue legs with silver
    thigh and knee plates, a yellow outer stripe and dark steel boots."""
    s, p = T(), T()
    blue, silver, yellow, steel = (36, 92, 205), (190, 196, 208), (255, 214, 40), (70, 76, 90)
    suit(s, blue, HAND)
    fx, fy, _, _ = front()
    bx, by, _, _ = back()

    def plate(d, pts, c=silver):
        d.polygon(pts, fill=c, outline=yellow)
        d.line(pts + [pts[0]], fill=yellow, width=4)

    # the chest plate: a broad shield round the emblem, rivets at its corners
    chest = [(fx + 10, fy + 4), (fx + 118, fy + 4), (fx + 112, fy + 54), (fx + 64, fy + 68), (fx + 16, fy + 54)]
    plate(s.d, chest)
    s.d.line([(fx + 64, fy + 6), (fx + 64, fy + 66)], fill=shade(silver, 0.8), width=2)
    for x, y in ((fx + 18, fy + 12), (fx + 110, fy + 12), (fx + 22, fy + 46), (fx + 106, fy + 46)):
        s.d.ellipse([x - 3, y - 3, x + 3, y + 3], fill=shade(silver, 0.6))
    # segmented belly plates under it
    for row in range(2):
        for col in range(2):
            x0 = fx + 30 + col * 36
            y0 = fy + 72 + row * 15
            s.d.rectangle([x0, y0, x0 + 30, y0 + 11], fill=shade(silver, 0.9), outline=shade(blue, 0.6), width=2)
    # the collar ring and the yellow side seams
    s.d.rectangle([fx + 40, fy, fx + 88, fy + 4], fill=steel)
    s.torso_sides_stripe(yellow, 0, 128, 6)
    # the back: a silver backplate, the yellow hexagon (the Hex Badge's shape, drawn big) and a spine ridge
    plate(s.d, [(bx + 12, by + 4), (bx + 116, by + 4), (bx + 108, by + 84), (bx + 20, by + 84)])
    hexa = [(bx + 64 + math.cos(math.radians(a)) * 26, by + 40 + math.sin(math.radians(a)) * 26)
            for a in range(30, 390, 60)]
    s.d.polygon(hexa, outline=yellow)
    s.d.line(hexa + [hexa[0]], fill=yellow, width=6)
    s.d.rectangle([bx + 60, by + 70, bx + 68, by + 100], fill=shade(silver, 0.75))
    # arms: silver armour rings on the upper arm, plated silver forearms, steel gauntlet cuffs
    for k in range(0, LOWER - 6, 12):
        s.limb_band(silver, k + 2, k + 8)
        s.limb_line(blue, k + 8, 0.6, 2)
    s.limbs(silver, LOWER, HAND, 1.08, 0.86)
    s.limb_line(steel, LOWER + 18, 1.0, 2)
    s.limb_line(steel, LOWER + 36, 1.0, 2)
    s.outer_stripe(yellow, LOWER, HAND, 4)
    hands(s, steel)
    # legs: blue, silver thigh plates and knee plates, a yellow outer stripe, steel boots
    legs(p, blue, HAND - 8)
    for slots in (RIGHT, LEFT):
        x, y, w, _ = slots["F"]
        p.d.rounded_rectangle([x + 8, y + 6, x + w - 9, y + 42], 6, fill=silver, outline=shade(silver, 0.6), width=2)
        p.d.rounded_rectangle([x + 10, y + LOWER - 10, x + w - 11, y + LOWER + 14], 8, fill=silver,
                              outline=yellow, width=3)
        p.d.ellipse([x + w // 2 - 3, y + LOWER, x + w // 2 + 3, y + LOWER + 6], fill=shade(silver, 0.55))
    p.outer_stripe(yellow, 0, HAND - 8, 6)
    shoes(p, steel, HAND - 8, (30, 32, 38))
    return s.im, p.im


def skylance():
    """Skylance, the Silver Streak (a famous fake, the Blade path): an azure speed suit swept by three white
    streaks from the left shoulder to the right hip, each edged with a cyan glow line, a white collar, white
    streaks down the outer sleeves ending in a forward chevron at each wrist; on the back a big white chevron
    pointing up with cyan edges; azure legs with the streak carried on down the thighs and white boots."""
    s, p = T(), T()
    azure, cyan = (40, 140, 225), (90, 250, 255)
    suit(s, azure, HAND)
    fx, fy, _, _ = front()
    bx, by, _, _ = back()

    def streak(d, x, y, w, h, k, wd):
        """A white band sweeping down-right across a face, at offset k, with a cyan line on its lower edge."""
        a = (x + k - 40, y)
        b = (x + k - 40 + wd, y)
        c = (x + k + w * 0.9 + wd, y + h)
        e = (x + k + w * 0.9, y + h)
        d.polygon([a, b, c, e], fill=WHITE)
        d.line([a, e], fill=cyan, width=3)

    # three streaks across the front (cropped to the front face), widest in the middle
    lay = T()
    for k, wd in ((-20, 14), (14, 22), (52, 12)):
        streak(lay.d, fx, fy, 128, 128, k, wd)
    crop = lay.im.crop((fx, fy, fx + 128, fy + 128))
    # leave the emblem's spot clear: a round azure field with a cyan ring
    s.im.alpha_composite(crop, (fx, fy))
    s.d.ellipse([fx + 36, fy + EMBLEM_Y - 28, fx + 92, fy + EMBLEM_Y + 28], fill=azure, outline=cyan, width=4)
    # the white collar and the cyan waist line
    s.d.rectangle([fx + 34, fy, fx + 94, fy + 5], fill=WHITE)
    s.d.rectangle([fx, fy + 86, fx + 127, fy + 89], fill=cyan)
    s.torso_sides_stripe(WHITE, 0, 128, 10)
    # the back: two stacked upward chevrons (the streak's arrowhead), cyan edged, clear of the waist line
    for y0, c in ((8, WHITE), (32, WHITE)):
        pts = [(bx + 18, by + y0 + 34), (bx + 64, by + y0), (bx + 110, by + y0 + 34), (bx + 110, by + y0 + 50),
               (bx + 64, by + y0 + 16), (bx + 18, by + y0 + 50)]
        s.d.polygon(pts, fill=c)
        s.d.line(pts + [pts[0]], fill=cyan, width=3)
    s.d.rectangle([bx, by + 86, bx + 127, by + 89], fill=cyan)
    # sleeves: a white streak down the outer side, a forward chevron at the wrist
    for slots, outer in ((RIGHT, "R"), (LEFT, "L")):
        x, y, w, _ = slots[outer]
        s.d.polygon([(x + 18, y), (x + 46, y), (x + 38, y + HAND - 22), (x + 26, y + HAND - 22)], fill=WHITE)
        s.d.line([(x + 18, y), (x + 26, y + HAND - 22)], fill=cyan, width=3)
        fxl, fyl, fwl, _ = slots["F"]
        s.d.line([(fxl + 6, fyl + HAND - 20), (fxl + fwl // 2, fyl + HAND - 6), (fxl + fwl - 7, fyl + HAND - 20)],
                 fill=WHITE, width=6)
    s.limb_line(cyan, HAND - 2, 1.0, 3)
    hands(s, WHITE)
    # legs: azure, the streak carried down the front of the thighs, a cyan outer line, white boots
    legs(p, azure, HAND - 14)
    for slots in (RIGHT, LEFT):
        x, y, w, _ = slots["F"]
        p.d.polygon([(x + 6, y), (x + 30, y), (x + w - 6, y + 46), (x + w - 22, y + 46)], fill=WHITE)
        p.d.line([(x + 6, y), (x + w - 22, y + 46)], fill=cyan, width=3)
    p.outer_stripe(cyan, 0, HAND - 14, 3)
    p.limb_line(cyan, HAND - 14, 1.0, 3)
    shoes(p, WHITE, HAND - 14, (150, 170, 190))
    return s.im, p.im


def rosa():
    """Nurse Rosa: teal hospital scrubs (a v-neck top with a chest pocket of pens and a penlight, the St. Brigid's
    cross badge in white), a cardigan's grey cuffs for the night shift, a wrist watch, scrub trousers, white
    clogs."""
    s, p = T(), T()
    teal = (70, 170, 165)
    top(s, teal, LOWER - 2)
    s.limb_band((150, 150, 158), LOWER - 12, LOWER - 2)
    fx, fy, _, _ = front()
    vneck(s, shade(teal, 0.8), 30, 22)
    pocket(s, fx + 82, fy + 34, 26, 22, teal)
    for k, col in enumerate(((40, 80, 200), DARK, (230, 230, 236))):
        s.d.rectangle([fx + 86 + k * 6, fy + 26, fx + 89 + k * 6, fy + 38], fill=col)
    s.d.ellipse([fx + 20, fy + 32, fx + 44, fy + 56], fill=WHITE, outline=DARK)
    s.d.rectangle([fx + 30, fy + 36, fx + 34, fy + 52], fill=(200, 50, 60))
    s.d.rectangle([fx + 24, fy + 42, fx + 40, fy + 46], fill=(200, 50, 60))
    bx, by, _, _ = back()
    s.d.ellipse([bx + 46, by + 32, bx + 82, by + 68], fill=WHITE)
    s.d.rectangle([bx + 60, by + 38, bx + 68, by + 62], fill=(200, 50, 60))
    s.d.rectangle([bx + 52, by + 46, bx + 76, by + 54], fill=(200, 50, 60))
    legs(p, teal, HAND - 8)
    for slots in (RIGHT, LEFT):
        x, y, w, _ = slots["F"]
        p.d.line([(x + w // 2, y + 4), (x + w // 2, y + HAND - 12)], fill=shade(teal, 0.85), width=2)
    shoes(p, WHITE, HAND - 8, (200, 200, 206))
    return s.im, p.im


def tilly():
    """Tilly Two-Tone: a getaway driver's two-tone jacket, cherry red on the right and cream on the left down the
    middle, racing stripes on the sleeves, a dice patch on the back, grease-black jeans, high tops."""
    s, p = T(), T()
    red, cream = (200, 40, 50), (240, 226, 196)
    top(s, red)
    fx, fy, _, _ = front()
    s.d.rectangle([fx + 64, fy, fx + 128, fy + UT_PX], fill=cream)
    bx, by, _, _ = back()
    s.d.rectangle([bx, by, bx + 64, by + UT_PX], fill=cream)
    x, y, w, _ = LEFT["F"]
    s.d.rectangle([x, y, x + w, y + HAND], fill=cream)
    for slots, stripe in ((RIGHT, cream), (LEFT, red)):
        for sd in SIDES4:
            x, y, w, _ = slots[sd]
            s.d.rectangle([x + w // 2 - 5, y, x + w // 2 + 5, y + HAND], fill=stripe)
    s.d.line([(fx + 64, fy + 20), (fx + 64, fy + UT_PX)], fill=STEEL, width=4)
    lapels(s, shade(red, 0.8), 20, 20, (40, 40, 44))
    s.d.rounded_rectangle([bx + 44, by + 34, bx + 84, by + 74], 6, fill=WHITE, outline=DARK, width=3)
    for dx, dy in ((54, 44), (74, 64), (64, 54)):
        s.d.ellipse([bx + dx - 4, by + dy - 4, bx + dx + 4, by + dy + 4], fill=DARK)
    sash(s, (40, 40, 44), UT_PX - 10, 10)
    legs(p, (40, 44, 58), HAND - 10)
    shoes(p, (200, 40, 50), HAND - 10, WHITE)
    return s.im, p.im


def night_doctor():
    """The Night Doctor (Dr. Vane): a long black surgeon's coat with a high collar and violet piping, a row of
    glass Spark vials across the chest glowing violet, a silver hex clasp, gloves
    black to the elbow, dark trousers and polished shoes."""
    s, p = T(), T()
    coat, violet = (28, 26, 34), (160, 90, 230)
    top(s, coat)
    s.limb_band(BLACK, HAND - 30, HAND)
    fx, fy, _, _ = front()
    lapels(s, shade(coat, 1.4), 60, 30, (60, 40, 80))
    s.d.line([(fx + 34, fy), (fx + 64, fy + 60)], fill=violet, width=3)
    s.d.line([(fx + 94, fy), (fx + 64, fy + 60)], fill=violet, width=3)
    for k in range(5):
        x0 = fx + 22 + k * 18
        s.d.rounded_rectangle([x0, fy + 70, x0 + 10, fy + 92], 3, fill=(200, 150, 255), outline=(220, 220, 230))
        s.d.rectangle([x0 + 2, fy + 66, x0 + 8, fy + 70], fill=STEEL)
    s.d.line([(fx + 16, fy + 80), (fx + 112, fy + 80)], fill=(70, 60, 50), width=2)
    s.d.regular_polygon((fx + 64, fy + 104, 8), 6, fill=(200, 200, 210), outline=DARK)
    bx, by, _, _ = back()
    s.d.line([(bx + 64, by + 30), (bx + 64, by + UT_PX)], fill=violet, width=3)
    legs(p, (36, 34, 44), HAND - 6)
    p.outer_stripe(violet, 0, HAND - 6, 2)
    shoes(p, (14, 14, 16), HAND - 6, (60, 60, 66))
    return s.im, p.im


def marshal_brass():
    """Marshal Kane Brass: a bounty marshal's brown leather coat over a mustard waistcoat with brass buttons, a
    tin star on the chest, a bandolier of brass cuffs (no guns), a wanted-poster patch on the back, dark denim and
    tall riding boots."""
    s, p = T(), T()
    leather, mustard, brass = (110, 70, 40), (200, 160, 60), (220, 180, 80)
    top(s, leather)
    s.limb_band(shade(leather, 0.75), HAND - 14, HAND - 4)
    fx, fy, _, _ = front()
    lapels(s, shade(leather, 0.8), 70, 36, mustard)
    buttons(s, fx + 64, fy + 46, 4, 14, brass, 4)
    s.d.line([(fx + 12, fy + 4), (fx + 112, fy + UT_PX - 6)], fill=(60, 40, 24), width=10)
    for k in range(5):
        cx, cy = fx + 26 + k * 18, fy + 18 + k * 18
        s.d.ellipse([cx - 5, cy - 5, cx + 5, cy + 5], outline=brass, width=3)
    sx, sy = fx + 96, fy + 34
    pts = []
    for k in range(10):
        a = -math.pi / 2 + k * math.pi / 5
        r = 12 if k % 2 == 0 else 5
        pts.append((sx + math.cos(a) * r, sy + math.sin(a) * r))
    s.d.polygon(pts, fill=(200, 205, 215), outline=DARK)
    bx, by, _, _ = back()
    s.d.rectangle([bx + 40, by + 24, bx + 88, by + 84], fill=(230, 210, 160), outline=(120, 90, 50), width=3)
    s.d.rectangle([bx + 48, by + 32, bx + 80, by + 38], fill=(120, 90, 50))
    s.d.ellipse([bx + 54, by + 44, bx + 74, by + 66], fill=(120, 90, 50))
    s.d.rectangle([bx + 48, by + 72, bx + 80, by + 76], fill=(120, 90, 50))
    legs(p, (50, 60, 90), HAND - 34)
    belt(p, (60, 40, 24), brass)
    shoes(p, (70, 44, 26), HAND - 34, (40, 26, 16))
    return s.im, p.im


def penny():
    """Penny: the fan club president's pink varsity jacket with white sleeves, a big star patch (your fan club's
    mark), a white tee, denim shorts over leggings, high tops."""
    s, p = T(), T()
    pink, blue = (240, 110, 170), (60, 110, 210)
    top(s, pink)
    for slots in (RIGHT, LEFT):
        for sd in SIDES4:
            x, y, w, _ = slots[sd]
            s.d.rectangle([x, y, x + w, y + HAND], fill=WHITE)
    s.limb_band(pink, HAND - 10, HAND)
    fx, fy, _, _ = front()
    s.d.rectangle([fx + 48, fy, fx + 80, fy + UT_PX], fill=WHITE)
    s.d.line([(fx + 48, fy), (fx + 48, fy + UT_PX)], fill=shade(pink, 0.7), width=3)
    s.d.line([(fx + 80, fy), (fx + 80, fy + UT_PX)], fill=shade(pink, 0.7), width=3)
    sash(s, shade(pink, 0.75), UT_PX - 12, 12)
    bx, by, _, _ = back()
    pts = []
    for k in range(10):
        a = -math.pi / 2 + k * math.pi / 5
        r = 30 if k % 2 == 0 else 13
        pts.append((bx + 64 + math.cos(a) * r, by + 56 + math.sin(a) * r))
    s.d.polygon(pts, fill=(255, 220, 80), outline=DARK)
    legs(p, (40, 40, 50), HAND - 10)
    for slots in (RIGHT, LEFT):
        for sd in SIDES4:
            x, y, w, _ = slots[sd]
            p.d.rectangle([x, y, x + w, y + 34], fill=blue)
    shoes(p, WHITE, HAND - 10, (240, 110, 170))
    return s.im, p.im


def juniper():
    """Juniper: a mustard cable-knit lighthouse keeper's jumper with a navy band of waves, a red kerchief, navy
    work trousers, tall rubber boots."""
    s, p = T(), T()
    mustard, navy = (220, 170, 60), (40, 50, 100)
    top(s, mustard)
    overlay(s, cable_img(shade(mustard, 0.85)), 0.7)
    fx, fy, _, _ = front()
    s.d.rectangle([fx, fy + 62, fx + 128, fy + 84], fill=navy)
    for k in range(6):
        wave(s.d, fx + 12 + k * 21, fy + 73, WHITE, 0.6, 3)
    bx, by, _, _ = back()
    s.d.rectangle([bx, by + 62, bx + 128, by + 84], fill=navy)
    s.limb_band(navy, HAND - 10, HAND)
    s.d.polygon([(fx + 40, fy), (fx + 88, fy), (fx + 64, fy + 26)], fill=(200, 50, 50), outline=DARK)
    legs(p, navy, HAND - 40)
    shoes(p, (230, 190, 40), HAND - 40, (60, 50, 30))
    return s.im, p.im


def roxy():
    """Roxy Rumour: a magenta velvet tuxedo jacket with black satin lapels, a gold microphone brooch, a black
    blouse, black cigarette trousers with a magenta side stripe, black heels."""
    s, p = T(), T()
    mag = (190, 30, 100)
    top(s, mag)
    fx, fy, _, _ = front()
    lapels(s, (24, 22, 26), 64, 36, (24, 22, 26))
    buttons(s, fx + 64, fy + 76, 2, 14, GOLD, 4)
    s.d.ellipse([fx + 92, fy + 24, fx + 104, fy + 36], fill=GOLD, outline=DARK)
    s.d.rectangle([fx + 96, fy + 36, fx + 100, fy + 48], fill=GOLD)
    s.limb_band((24, 22, 26), HAND - 12, HAND)
    legs(p, (24, 22, 26), HAND - 6)
    p.outer_stripe(mag, 0, HAND - 6, 4)
    shoes(p, (14, 14, 16), HAND - 6, (190, 30, 100))
    return s.im, p.im


def superfan():
    """The Superfan (Rex Archer): a home-made copy of a hero suit in blue and gold, the stitches showing, a
    lopsided star on the chest cut from felt, a gold belt, blue tights with gold boots."""
    s, p = T(), T()
    blue, gold = (40, 100, 210), (240, 200, 60)
    suit(s, blue)
    fx, fy, _, _ = front()
    pts = []
    for k in range(10):
        a = -math.pi / 2 + 0.2 + k * math.pi / 5
        r = 30 if k % 2 == 0 else 12
        pts.append((fx + 64 + math.cos(a) * r, fy + 54 + math.sin(a) * r))
    s.d.polygon(pts, fill=gold, outline=DARK)
    for k in range(10):
        s.d.line([(fx + 6 + k * 12, fy + 100), (fx + 12 + k * 12, fy + 100)], fill=WHITE, width=2)
    s.limb_band(gold, HAND - 14, HAND)
    for slots in (RIGHT, LEFT):
        for sd in SIDES4:
            x, y, w, _ = slots[sd]
            s.d.line([(x + 4, y + 30), (x + w - 4, y + 30)], fill=WHITE, width=2)
    legs(p, blue, HAND - 36)
    belt(p, gold, (240, 240, 240))
    shoes(p, gold, HAND - 36, shade(gold, 0.6))
    return s.im, p.im


def wrecker():
    """The Wrecker: an olive oilskin salvage coat over a dark diver's rig, bronze buckles, a coil of rope across the
    chest, a lantern hook on the belt, rubber waders."""
    s, p = T(), T()
    olive, rig, bronze = (90, 100, 50), (40, 44, 44), (180, 120, 40)
    top(s, olive)
    fx, fy, _, _ = front()
    s.d.rectangle([fx + 40, fy, fx + 88, fy + UT_PX], fill=rig)
    for k in range(3):
        s.d.rectangle([fx + 40, fy + 30 + k * 28, fx + 52, fy + 38 + k * 28], fill=bronze)
        s.d.rectangle([fx + 76, fy + 30 + k * 28, fx + 88, fy + 38 + k * 28], fill=bronze)
    for k in range(6):
        s.d.ellipse([fx + 8 + k * 18, fy + 6 + k * 16, fx + 24 + k * 18, fy + 22 + k * 16], outline=(200, 180, 130), width=3)
    scuff(s, 21, 60)
    legs(p, rig, HAND - 50)
    belt(p, (60, 40, 24), bronze)
    shoes(p, (50, 60, 40), HAND - 50, (30, 34, 24))
    return s.im, p.im


def glitterbomb():
    """Glitterbomb: a hot pink sequinned stage suit, gold sparkle bursts on the chest and back, white gloves to the
    elbow, pink tights and white boots."""
    s, p = T(), T()
    pink, gold = (240, 80, 170), (255, 220, 100)
    suit(s, pink)
    overlay(s, stars_img(7, 220, (255, 200, 240), gold), 0.8)
    s.limb_band(WHITE, HAND - 34, HAND)
    fx, fy, _, _ = front()
    for cx, cy in ((fx + 64, fy + 54),):
        for k in range(8):
            a = k * math.pi / 4
            s.d.line([(cx, cy), (cx + math.cos(a) * 28, cy + math.sin(a) * 28)], fill=gold, width=4)
        s.d.ellipse([cx - 9, cy - 9, cx + 9, cy + 9], fill=WHITE, outline=gold, width=2)
    bx, by, _, _ = back()
    for k in range(8):
        a = k * math.pi / 4
        s.d.line([(bx + 64, by + 54), (bx + 64 + math.cos(a) * 30, by + 54 + math.sin(a) * 30)], fill=gold, width=4)
    legs(p, pink, HAND - 30)
    overlay(p, stars_img(9, 120, (255, 200, 240), gold), 0.7)
    shoes(p, WHITE, HAND - 30, (230, 230, 240))
    return s.im, p.im


# ---------------------------------------------------------------- the people (Config.NpcLooks.people order)
# ---------------------------------------------------------------- Act 3's gatekeepers and Crane (missions lane, 2026-11-23)
# The Mk II looks (Config.Story.dress RadiantMk2, BulwarkMk2, SkylanceMk2): each famous fake's own suit taken into the
# upgrade's colours by its key colours (every pixel keeps its shading against its key), with glowing circuit traces
# along its seams and a "II" chevron badge over the emblem and on the back. CraneStolen: Silas Crane's body of stolen
# powers, a black armoured suit lit from inside by cyan Spark veins and stars, gold trim and a burst of light.
def _recolour(im, pairs):
    import numpy as np
    a = np.asarray(im.convert("RGBA")).astype(np.float32)
    rgb, al = a[..., :3], a[..., 3:]
    src = np.array([p[0] for p in pairs], np.float32)
    dst = np.array([p[1] for p in pairs], np.float32)
    d = ((rgb[..., None, :] - src[None, None]) ** 2).sum(-1)
    k = d.argmin(-1)
    lum = lambda c: c[..., 0] * 0.3 + c[..., 1] * 0.59 + c[..., 2] * 0.11 + 1.0  # noqa: E731
    ratio = np.clip(lum(rgb) / lum(src[k]), 0.35, 1.4)[..., None]
    near = d.min(-1)[..., None] < 90 ** 2
    out = np.where(near, np.clip(dst[k] * ratio, 0, 255), rgb)
    return Image.fromarray(np.concatenate([out, al], -1).astype(np.uint8), "RGBA")


def _traces(t, c, seed, n=26):
    """Glowing circuit traces: right-angled runs with a pad at each end, over the drawn areas only."""
    rng = random.Random(seed)

    def draw(d):
        for _ in range(n):
            x, y = rng.randrange(W), rng.randrange(H)
            pts = [(x, y)]
            for _ in range(rng.randint(2, 4)):
                if rng.random() < 0.5:
                    x += rng.choice((-1, 1)) * rng.randint(8, 26)
                else:
                    y += rng.choice((-1, 1)) * rng.randint(8, 26)
                pts.append((x, y))
            d.line(pts, fill=c + (255,), width=2)
            for q in (pts[0], pts[-1]):
                d.ellipse([q[0] - 3, q[1] - 3, q[0] + 3, q[1] + 3], fill=c + (255,))
    overlay(t, sheet(draw))


def _mk2_badge(d, cx, cy, c, ink):
    """The Mk II chevron badge: a downward chevron over two bars."""
    d.polygon([(cx - 16, cy - 10), (cx, cy + 2), (cx + 16, cy - 10), (cx + 16, cy - 2), (cx, cy + 10), (cx - 16, cy - 2)],
              fill=c, outline=ink)
    for dx in (-5, 5):
        d.rectangle([cx + dx - 2, cy + 12, cx + dx + 2, cy + 24], fill=c, outline=ink)


class _Wrap:
    def __init__(self, im):
        self.im = im
        self.d = ImageDraw.Draw(im)


def _mk2(fn, pairs, trace, badge, ink, seed):
    sh, pa = fn()
    s, p = _Wrap(_recolour(sh, pairs)), _Wrap(_recolour(pa, pairs))
    _traces(s, trace, seed)
    _traces(p, trace, seed + 1, 18)
    fx, fy, _, _ = front()
    bx, by, _, _ = back()
    _mk2_badge(s.d, fx + 64, fy + EMBLEM_Y - 30, badge, ink)
    _mk2_badge(s.d, bx + 64, by + 18, badge, ink)
    return s.im, p.im


def radiant_mk2():
    """Radiant Mk II: the Golden Dawn's suit in black and gold, the rays electric yellow, orange circuit glow."""
    return _mk2(radiant, [((250, 196, 40), (30, 28, 34)), (WHITE, (236, 186, 56)), ((255, 236, 150), (255, 226, 40)),
                          ((255, 246, 120), (255, 236, 70))], (255, 140, 50), (255, 214, 50), (20, 18, 22), 61)


def bulwark_mk2():
    """Bulwark Mk II: the Unbreakable's armour in charcoal and gold, red edges and red circuit glow."""
    return _mk2(bulwark, [((36, 92, 205), (46, 48, 56)), ((190, 196, 208), (226, 180, 64)),
                          ((255, 214, 40), (214, 44, 40)), ((70, 76, 90), (24, 24, 30))], (255, 70, 50),
                (230, 182, 60), (20, 20, 24), 62)


def skylance_mk2():
    """Skylance Mk II: the Silver Streak's suit in midnight, the streaks ultraviolet edged in cyan glow."""
    return _mk2(skylance, [((40, 140, 225), (32, 30, 62)), (WHITE, (150, 80, 240)), ((90, 250, 255), (80, 255, 255))],
                (90, 255, 255), (150, 80, 240), (16, 14, 30), 63)


def crane_stolen():
    """Silas Crane, Become One: a black armoured suit lit from inside by stolen Sparks (cyan veins and stars over
    plate seams), a cyan burst of light on the chest in a gold ring, gold trim at the collar, belt and cuffs, plated
    black legs with cyan knee lights and a cyan line down each side; on the back the Crane C in gold over a glow."""
    s, p = T(), T()
    black, plate, cyan, gold = (24, 26, 34), (40, 44, 58), (80, 255, 255), (236, 190, 70)
    suit(s, black, HAND)
    overlay(s, net_img(plate, 22))
    overlay(s, veins_img(cyan, 71, 34))
    overlay(s, stars_img(72, 70, (200, 255, 255), cyan))
    fx, fy, _, _ = front()
    bx, by, _, _ = back()
    s.d.ellipse([fx + 30, fy + EMBLEM_Y - 30, fx + 98, fy + EMBLEM_Y + 34], fill=gold)
    s.d.ellipse([fx + 36, fy + EMBLEM_Y - 24, fx + 92, fy + EMBLEM_Y + 28], fill=(14, 16, 22))
    for i in range(12):
        a = i * math.pi / 6
        r0, r1 = 6, 24 if i % 2 == 0 else 16
        s.d.line([(fx + 64 + math.cos(a) * r0, fy + EMBLEM_Y + 2 + math.sin(a) * r0),
                  (fx + 64 + math.cos(a) * r1, fy + EMBLEM_Y + 2 + math.sin(a) * r1)], fill=cyan, width=4)
    s.d.ellipse([fx + 56, fy + EMBLEM_Y - 6, fx + 72, fy + EMBLEM_Y + 10], fill=(230, 255, 255))
    s.d.rectangle([fx + 36, fy, fx + 92, fy + 5], fill=gold)
    s.torso_sides_stripe(cyan, 0, 128, 4)
    s.d.ellipse([bx + 30, by + 20, bx + 98, by + 88], fill=(30, 90, 100))
    s.d.arc([bx + 40, by + 30, bx + 88, by + 78], 40, 320, fill=gold, width=10)
    belt(s, gold, (80, 255, 255), UT_PX - 8, 8)
    s.limb_band(gold, HAND - 6, HAND)
    hands(s, (30, 32, 40))
    legs(p, black, HAND - 6)
    overlay(p, net_img(plate, 22))
    overlay(p, veins_img(cyan, 73, 26))
    p.torso(black, UT_PX - 4, 128, 1.0, 0.86)
    p.outer_stripe(cyan, 0, HAND - 6, 3)
    for slots in (RIGHT, LEFT):
        x, y, w, _ = slots["F"]
        p.d.ellipse([x + w // 2 - 7, y + LOWER - 6, x + w // 2 + 7, y + LOWER + 8], fill=cyan)
    shoes(p, (30, 32, 40), HAND - 6, gold)
    return s.im, p.im


def ines():
    """Lamplighter Ines (The Curfew Bell, 2026-11-23): a soot-brown canvas work coat with brass buttons and a lamp
    oil stain, a mustard scarf, a leather tool belt with a lighter pole hook and a little brass flame badge, a
    lantern stitched on the back, dark work trousers and boots."""
    s, p = T(), T()
    canvas, brass, mustard = (110, 82, 58), (215, 175, 85), (210, 160, 60)
    top(s, canvas)
    s.limb_band(shade(canvas, 0.7), HAND - 12, HAND - 2)
    fx, fy, _, _ = front()
    lapels(s, shade(canvas, 0.8), 50, 30, mustard)
    buttons(s, fx + 64, fy + 40, 4, 16, brass, 4)
    s.d.ellipse([fx + 20, fy + 84, fx + 40, fy + 98], fill=shade(canvas, 0.7))  # a lamp oil stain
    s.d.polygon([(fx + 96, fy + 22), (fx + 102, fy + 34), (fx + 96, fy + 40), (fx + 90, fy + 34)], fill=brass,
                outline=DARK)  # the brass flame badge
    bx, by, _, _ = back()
    s.d.rectangle([bx + 50, by + 30, bx + 78, by + 76], outline=brass, width=4)  # a stitched lantern
    s.d.polygon([(bx + 64, by + 40), (bx + 72, by + 56), (bx + 64, by + 66), (bx + 56, by + 56)], fill=(255, 200, 90))
    s.d.line([(bx + 46, by + 30), (bx + 82, by + 30)], fill=brass, width=4)
    s.d.arc([bx + 54, by + 16, bx + 74, by + 36], 180, 360, fill=brass, width=3)
    legs(p, (52, 46, 44), HAND - 20)
    belt(p, (80, 50, 28), brass)
    shoes(p, (50, 34, 22), HAND - 20, (30, 20, 14))
    return s.im, p.im


def bellman():
    """The Bellman (Abner Tolle, The Curfew Bell's finale, 2026-11-23): Old Town's clock keeper in a long night-black
    frock coat with bell-brass trim and a double row of brass buttons, a clock face on a chain across the chest, a
    maroon waistcoat, the tower's great key embroidered on the back over a bell, grey striped trousers and black
    buckled shoes."""
    s, p = T(), T()
    coat, brass, maroon = (34, 30, 38), (205, 165, 80), (110, 30, 40)
    top(s, coat)
    s.limb_band(brass, HAND - 10, HAND - 4)
    fx, fy, _, _ = front()
    s.d.rectangle([fx + 40, fy, fx + 88, fy + UT_PX], fill=maroon)
    lapels(s, shade(coat, 1.3), 64, 34, brass)
    buttons(s, fx + 50, fy + 44, 4, 16, brass, 4)
    buttons(s, fx + 78, fy + 44, 4, 16, brass, 4)
    s.d.line([(fx + 50, fy + 60), (fx + 64, fy + 74), (fx + 78, fy + 60)], fill=brass, width=2)  # the watch chain
    s.d.ellipse([fx + 54, fy + 70, fx + 74, fy + 90], fill=(240, 232, 210), outline=brass, width=3)  # the clock face
    s.d.line([(fx + 64, fy + 80), (fx + 64, fy + 73)], fill=DARK, width=2)
    s.d.line([(fx + 64, fy + 80), (fx + 70, fy + 82)], fill=DARK, width=2)
    bx, by, _, _ = back()
    s.d.polygon([(bx + 64, by + 18), (bx + 84, by + 56), (bx + 88, by + 70), (bx + 40, by + 70), (bx + 44, by + 56)],
                fill=brass, outline=DARK)  # a bell
    s.d.ellipse([bx + 58, by + 68, bx + 70, by + 80], fill=brass, outline=DARK)
    s.d.line([(bx + 64, by + 84), (bx + 64, by + 116)], fill=brass, width=5)  # the tower key below it
    s.d.ellipse([bx + 56, by + 80, bx + 72, by + 94], outline=brass, width=4)
    s.d.rectangle([bx + 64, by + 104, bx + 76, by + 110], fill=brass)
    legs(p, (90, 90, 96), HAND - 6)
    p.outer_stripe((60, 60, 66), 0, HAND - 6, 2)  # the trousers' pinstripe
    shoes(p, (18, 18, 20), HAND - 6, brass)
    return s.im, p.im


def marisol():
    """Crane operator Marisol (The Iron Tide, 2026-11-23): hi-vis orange work overalls over a navy tee, silver
    reflective bands round the chest and the legs, a radio clipped on the bib pocket, the Pier Nine co-op's anchor
    and the number 9 stencilled on the back, steel-toe boots."""
    s, p = T(), T()
    navy, orange, silver = (34, 48, 80), (245, 120, 30), (215, 220, 225)
    top(s, navy)
    fx, fy, _, _ = front()
    s.d.rectangle([fx + 28, fy + 40, fx + 100, fy + UT_PX], fill=orange)  # the overall bib
    s.d.rectangle([fx + 28, fy, fx + 40, fy + 40], fill=orange)  # the straps
    s.d.rectangle([fx + 88, fy, fx + 100, fy + 40], fill=orange)
    s.d.rectangle([fx, fy + 92, fx + 128, fy + 102], fill=silver)  # a reflective band
    pocket(s, fx + 50, fy + 48, 28, 22, shade(orange, 0.8))
    s.d.rectangle([fx + 56, fy + 36, fx + 66, fy + 54], fill=(30, 30, 34), outline=DARK)  # the radio
    s.d.line([(fx + 64, fy + 36), (fx + 64, fy + 24)], fill=(30, 30, 34), width=2)
    bx, by, _, _ = back()
    s.d.rectangle([bx + 28, by, bx + 100, by + UT_PX], fill=orange)
    s.d.rectangle([bx, by + 92, bx + 128, by + 102], fill=silver)
    s.d.line([(bx + 64, by + 20), (bx + 64, by + 66)], fill=navy, width=6)  # the co-op anchor
    s.d.line([(bx + 50, by + 30), (bx + 78, by + 30)], fill=navy, width=5)
    s.d.arc([bx + 42, by + 44, bx + 86, by + 76], 0, 180, fill=navy, width=6)
    s.d.text((bx + 58, by + 74), "9", fill=navy)
    legs(p, orange, HAND - 16)
    p.outer_stripe(silver, 0, HAND - 16, 5)  # reflective bands down the legs
    shoes(p, (60, 44, 30), HAND - 16, (30, 22, 16))
    return s.im, p.im


def harbourmaster():
    """The Harbourmaster (Orla Harrow, The Iron Tide's finale, 2026-11-23): the Docks' harbour chief in a navy
    double-breasted harbour coat with gold braid at the cuffs, gold buttons and a gull bell badge, an orange
    work sash for the loader suit, a gold anchor and rope on the back, navy trousers with a gold side stripe and
    black boots."""
    s, p = T(), T()
    navy, gold, orange = (26, 38, 66), (220, 180, 70), (230, 120, 40)
    top(s, navy)
    s.limb_band(gold, HAND - 12, HAND - 8)
    s.limb_band(gold, HAND - 6, HAND - 3)
    fx, fy, _, _ = front()
    lapels(s, shade(navy, 1.3), 56, 34, gold)
    buttons(s, fx + 48, fy + 46, 4, 16, gold, 4)
    buttons(s, fx + 80, fy + 46, 4, 16, gold, 4)
    s.d.polygon([(fx + 22, fy + 22), (fx + 32, fy + 22), (fx + 34, fy + 36), (fx + 20, fy + 36)], fill=gold,
                outline=DARK)  # the gull bell badge
    s.d.ellipse([fx + 24, fy + 34, fx + 30, fy + 40], fill=gold, outline=DARK)
    sash(s, orange, UT_PX - 14, 10)
    bx, by, _, _ = back()
    s.d.line([(bx + 64, by + 18), (bx + 64, by + 74)], fill=gold, width=7)  # the anchor
    s.d.line([(bx + 46, by + 30), (bx + 82, by + 30)], fill=gold, width=6)
    s.d.ellipse([bx + 57, by + 8, bx + 71, by + 22], outline=gold, width=4)
    s.d.arc([bx + 34, by + 46, bx + 94, by + 86], 0, 180, fill=gold, width=7)
    s.d.arc([bx + 20, by + 10, bx + 108, by + 96], 200, 340, fill=(200, 180, 140), width=3)  # the rope
    legs(p, navy, HAND - 6)
    p.outer_stripe(gold, 0, HAND - 6, 4)
    shoes(p, (18, 18, 22), HAND - 6, gold)
    return s.im, p.im


def des():
    """Night guard Des (The Glass Ghost, 2026-11-23): a navy security guard's shirt with mustard shoulder flashes, a
    gold shield badge, a radio on the chest, a black tie, the tower's sky-blue Z on the back, navy trousers with a
    mustard side stripe and black shoes."""
    s, p = T(), T()
    navy, mustard, sky = (30, 44, 90), (225, 185, 70), (110, 200, 250)
    top(s, navy)
    s.limb_band(mustard, 4, 12)  # the shoulder flashes
    fx, fy, _, _ = front()
    tie(s, (20, 20, 24), 58)
    badge(s, fx + 30, fy + 34, 9, (230, 190, 70))
    s.d.rectangle([fx + 88, fy + 26, fx + 100, fy + 46], fill=(30, 30, 34), outline=DARK)  # the radio
    s.d.line([(fx + 96, fy + 26), (fx + 96, fy + 14)], fill=(30, 30, 34), width=2)
    pocket(s, fx + 16, fy + 50, 26, 18, shade(navy, 0.8))
    pocket(s, fx + 86, fy + 50, 26, 18, shade(navy, 0.8))
    bx, by, _, _ = back()
    s.d.line([(bx + 40, by + 30), (bx + 88, by + 30)], fill=sky, width=8)  # the tower's Z
    s.d.line([(bx + 88, by + 30), (bx + 40, by + 84)], fill=sky, width=8)
    s.d.line([(bx + 40, by + 84), (bx + 88, by + 84)], fill=sky, width=8)
    legs(p, navy, HAND - 6)
    p.outer_stripe(mustard, 0, HAND - 6, 4)
    shoes(p, (18, 18, 20), HAND - 6)
    return s.im, p.im


def architect():
    """The Architect (Nadia Vale, The Glass Ghost's finale, 2026-11-23): a charcoal long coat over blueprint-blue
    panels ruled with white grid lines, a sky-blue circuit trim glowing down the front, a drafting compass on the
    back over the tower's outline, dark trousers with blueprint stripes and black work boots."""
    s, p = T(), T()
    coal, blue, line, sky = (40, 44, 52), (40, 90, 170), (210, 225, 245), (120, 210, 255)
    top(s, coal)
    fx, fy, _, _ = front()
    s.d.rectangle([fx + 40, fy, fx + 88, fy + UT_PX], fill=blue)  # the blueprint panel
    for g in range(fx + 40, fx + 89, 12):
        s.d.line([(g, fy), (g, fy + UT_PX)], fill=line, width=1)
    for g in range(fy, fy + UT_PX, 12):
        s.d.line([(fx + 40, g), (fx + 88, g)], fill=line, width=1)
    lapels(s, shade(coal, 1.3), 70, 30, sky)
    s.d.line([(fx + 40, fy), (fx + 40, fy + UT_PX)], fill=sky, width=3)  # the circuit trim
    s.d.line([(fx + 88, fy), (fx + 88, fy + UT_PX)], fill=sky, width=3)
    bx, by, _, _ = back()
    s.d.rectangle([bx + 46, by + 20, bx + 82, by + 96], outline=line, width=3)  # the tower's outline
    for g in range(by + 32, by + 96, 12):
        s.d.line([(bx + 46, g), (bx + 82, g)], fill=line, width=1)
    s.d.line([(bx + 64, by + 6), (bx + 44, by + 70)], fill=sky, width=5)  # a drafting compass
    s.d.line([(bx + 64, by + 6), (bx + 84, by + 70)], fill=sky, width=5)
    s.d.ellipse([bx + 58, by + 2, bx + 70, by + 14], fill=sky, outline=DARK)
    legs(p, (34, 36, 44), HAND - 6)
    p.outer_stripe(blue, 0, HAND - 6, 5)
    shoes(p, (18, 18, 20), HAND - 6, (60, 60, 66))
    return s.im, p.im


def milo():
    """Milo (The Perfect Street, 2026-11-23): an eleven-year-old in a green and orange striped tee with a pencil in
    the chest pocket and a notebook patch, a treehouse drawn on the back in marker, denim shorts over the knees,
    scuffed sneakers."""
    s, p = T(), T()
    green, orange, denim = (60, 150, 80), (240, 140, 50), (70, 100, 160)
    top(s, green)
    fx, fy, _, _ = front()
    for y in range(fy + 10, fy + UT_PX, 22):
        s.d.rectangle([fx, y, fx + 128, y + 9], fill=orange)  # the stripes
    bx, by, _, _ = back()
    for y in range(by + 10, by + UT_PX, 22):
        s.d.rectangle([bx, y, bx + 128, y + 9], fill=orange)
    pocket(s, fx + 80, fy + 26, 24, 22, shade(green, 0.8))
    s.d.line([(fx + 86, fy + 14), (fx + 86, fy + 34)], fill=(250, 200, 60), width=4)  # the pencil
    s.d.rectangle([fx + 20, fy + 60, fx + 44, fy + 84], fill=(240, 236, 220), outline=DARK)  # the notebook patch
    s.d.line([(fx + 24, fy + 68), (fx + 40, fy + 68)], fill=(90, 120, 200), width=2)
    s.d.line([(fx + 24, fy + 76), (fx + 40, fy + 76)], fill=(90, 120, 200), width=2)
    s.d.rectangle([bx + 44, by + 50, bx + 84, by + 80], outline=DARK, width=3)  # the treehouse in marker
    s.d.polygon([(bx + 40, by + 50), (bx + 64, by + 30), (bx + 88, by + 50)], outline=DARK)
    s.d.line([(bx + 64, by + 80), (bx + 64, by + 110)], fill=(110, 70, 40), width=6)
    legs(p, denim, HAND - 30)
    shoes(p, (220, 60, 50), HAND - 14, (240, 240, 240))
    return s.im, p.im


def primrose():
    """The President (Primrose Hale, The Perfect Street's finale, 2026-11-23): a lilac twinset cardigan with pearl
    buttons and a string of pearls, a green gardening apron with secateurs in the pocket and a rosette, a clipped
    hedge and the association's rule book embroidered on the back, cream slacks with green garden-glove patches
    and loafers."""
    s, p = T(), T()
    lilac, green, pearl = (180, 150, 215), (80, 140, 70), (245, 240, 225)
    top(s, lilac)
    fx, fy, _, _ = front()
    s.d.rectangle([fx + 24, fy + 46, fx + 104, fy + UT_PX], fill=green)  # the apron
    buttons(s, fx + 64, fy + 14, 2, 14, pearl, 4)
    for i in range(9):
        x = fx + 40 + i * 6
        y = fy + 12 + int(18 * (1 - ((i - 4) / 4.0) ** 2))
        s.d.ellipse([x - 3, y - 3, x + 3, y + 3], fill=pearl, outline=DARK)  # the pearls
    pocket(s, fx + 40, fy + 70, 48, 22, shade(green, 0.8))
    s.d.line([(fx + 50, fy + 62), (fx + 58, fy + 78)], fill=(170, 170, 180), width=3)  # the secateurs
    s.d.line([(fx + 58, fy + 62), (fx + 50, fy + 78)], fill=(170, 170, 180), width=3)
    badge(s, fx + 96, fy + 30, 8, (200, 60, 70))  # the rosette
    bx, by, _, _ = back()
    s.d.rectangle([bx + 34, by + 60, bx + 94, by + 96], fill=green, outline=DARK)  # a clipped hedge
    s.d.rectangle([bx + 48, by + 18, bx + 80, by + 52], fill=(120, 40, 60), outline=DARK)  # the rule book
    s.d.line([(bx + 64, by + 18), (bx + 64, by + 52)], fill=(230, 200, 90), width=2)
    legs(p, (235, 225, 200), HAND - 6)
    shoes(p, (110, 70, 50), HAND - 6, (60, 40, 30))
    return s.im, p.im


def bree():
    """Lifeguard Bree (The Low Tide, 2026-11-23): a red lifeguard top with a white cross on the chest and a whistle
    on a yellow lanyard, a white cross and wave on the back, red board shorts with a yellow side stripe, bare legs
    and sneakers."""
    s, p = T(), T()
    red, yellow, white = (230, 60, 55), (250, 210, 60), (245, 245, 240)
    top(s, red, sleeve=HAND - 30)
    fx, fy, _, _ = front()
    s.d.rectangle([fx + 24, fy + 30, fx + 46, fy + 38], fill=white)  # the white cross
    s.d.rectangle([fx + 31, fy + 23, fx + 39, fy + 45], fill=white)
    s.d.line([(fx + 44, fy), (fx + 64, fy + 56), (fx + 84, fy)], fill=yellow, width=4)  # the lanyard
    s.d.ellipse([fx + 58, fy + 54, fx + 72, fy + 64], fill=(200, 200, 210), outline=DARK)  # the whistle
    bx, by, _, _ = back()
    s.d.rectangle([bx + 44, by + 26, bx + 84, by + 42], fill=white)
    s.d.rectangle([bx + 56, by + 14, bx + 72, by + 54], fill=white)
    s.d.arc([bx + 30, by + 66, bx + 64, by + 96], 180, 360, fill=white, width=5)  # a wave
    s.d.arc([bx + 64, by + 66, bx + 98, by + 96], 0, 180, fill=white, width=5)
    legs(p, red, HAND - 44)
    p.outer_stripe(yellow, 0, HAND - 44, 5)
    shoes(p, (240, 240, 240), HAND - 14, (60, 130, 200))
    return s.im, p.im


def beachcomber():
    """The Beachcomber (Amos Penhallow, The Low Tide's finale, 2026-11-23): a sun-bleached mustard oilskin with
    toggle buttons and a string of shell necklaces, a teal neckerchief, a metal detector and a gold coin stitched
    on the back, rolled brown canvas trousers and rubber boots."""
    s, p = T(), T()
    oil, teal, shell = (205, 170, 85), (50, 140, 140), (245, 225, 205)
    top(s, oil)
    s.limb_band(shade(oil, 0.75), HAND - 14, HAND - 4)
    fx, fy, _, _ = front()
    s.d.polygon([(fx + 40, fy), (fx + 64, fy + 26), (fx + 88, fy)], fill=teal, outline=DARK)  # the neckerchief
    for i in range(4):
        s.d.rectangle([fx + 60, fy + 36 + i * 18, fx + 68, fy + 42 + i * 18], fill=(110, 80, 50))  # toggles
    for i in range(8):
        x = fx + 36 + i * 8
        y = fy + 30 + int(14 * (1 - ((i - 3.5) / 3.5) ** 2))
        s.d.ellipse([x - 3, y - 3, x + 3, y + 3], fill=shell, outline=DARK)  # the shells
    pocket(s, fx + 16, fy + 66, 30, 24, shade(oil, 0.8))
    pocket(s, fx + 82, fy + 66, 30, 24, shade(oil, 0.8))
    bx, by, _, _ = back()
    s.d.line([(bx + 40, by + 20), (bx + 76, by + 80)], fill=(70, 70, 80), width=5)  # the detector's shaft
    s.d.ellipse([bx + 66, by + 76, bx + 96, by + 92], outline=(70, 70, 80), width=5)  # its coil
    s.d.ellipse([bx + 36, by + 70, bx + 58, by + 92], fill=(240, 200, 60), outline=DARK)  # a gold coin
    legs(p, (120, 80, 50), HAND - 16)
    shoes(p, (40, 70, 60), HAND - 34)
    return s.im, p.im


def odessa():
    """Granny Odessa (The Blue Ribbon, 2026-11-23): a green cardigan over a cream blouse, a seed-packet pattern on
    the pockets, a brass seed-library key on a cord, a sheaf of wheat embroidered on the back, brown corduroy
    trousers and garden shoes."""
    s, p = T(), T()
    green, cream, brass = (70, 130, 70), (240, 230, 200), (210, 170, 80)
    top(s, green)
    fx, fy, _, _ = front()
    s.d.rectangle([fx + 46, fy, fx + 82, fy + UT_PX], fill=cream)  # the blouse
    buttons(s, fx + 64, fy + 20, 5, 18, (120, 90, 60), 3)
    for x in (fx + 12, fx + 92):
        s.d.rectangle([x, fy + 70, x + 24, fy + 96], fill=(230, 200, 120), outline=DARK)  # seed-packet pockets
        s.d.ellipse([x + 7, fy + 76, x + 17, fy + 86], fill=(200, 80, 60))
    s.d.line([(fx + 48, fy), (fx + 64, fy + 50), (fx + 80, fy)], fill=(90, 60, 40), width=2)  # the key's cord
    s.d.rectangle([fx + 61, fy + 48, fx + 67, fy + 62], fill=brass, outline=DARK)
    bx, by, _, _ = back()
    for dx in (-14, -5, 5, 14):
        s.d.line([(bx + 64, by + 96), (bx + 64 + dx, by + 30)], fill=(230, 190, 90), width=4)  # the wheat
        s.d.ellipse([bx + 58 + dx, by + 22, bx + 70 + dx, by + 40], fill=(230, 190, 90), outline=DARK)
    s.d.line([(bx + 52, by + 80), (bx + 76, by + 80)], fill=(200, 80, 60), width=4)
    legs(p, (120, 80, 50), HAND - 6)
    p.outer_stripe(shade((120, 80, 50), 0.8), 0, HAND - 6, 3)
    shoes(p, (60, 90, 60), HAND - 6)
    return s.im, p.im


def thrapp():
    """The Seed Baron (Cornelius Thrapp, The Blue Ribbon's finale, 2026-11-23): a mustard three-piece suit with a
    black waistcoat, a gold seed-packet pin and a blue prize ribbon on the lapel, black crow-feather trim at the
    cuffs, the Thrapp Seeds sunburst on the back, mustard trousers with a black pinstripe and black shoes."""
    s, p = T(), T()
    mustard, black, gold = (205, 165, 55), (30, 30, 36), (240, 200, 70)
    top(s, mustard)
    s.limb_band(black, HAND - 10, HAND - 2)  # crow-feather cuffs
    fx, fy, _, _ = front()
    s.d.rectangle([fx + 44, fy, fx + 84, fy + UT_PX], fill=black)  # the waistcoat
    lapels(s, shade(mustard, 0.8), 60, 30, gold)
    buttons(s, fx + 64, fy + 44, 4, 14, gold, 3)
    s.d.rectangle([fx + 20, fy + 28, fx + 32, fy + 42], fill=gold, outline=DARK)  # the seed-packet pin
    s.d.ellipse([fx + 92, fy + 22, fx + 108, fy + 38], fill=(50, 90, 200), outline=DARK)  # the blue ribbon
    s.d.polygon([(fx + 94, fy + 36), (fx + 98, fy + 52), (fx + 102, fy + 38)], fill=(50, 90, 200))
    s.d.polygon([(fx + 102, fy + 36), (fx + 106, fy + 52), (fx + 108, fy + 38)], fill=(50, 90, 200))
    bx, by, _, _ = back()
    s.d.ellipse([bx + 46, by + 36, bx + 82, by + 72], fill=gold, outline=DARK)  # the sunburst
    for a in range(0, 360, 30):
        x2 = bx + 64 + 30 * math.cos(math.radians(a))
        y2 = by + 54 + 30 * math.sin(math.radians(a))
        s.d.line([(bx + 64, by + 54), (x2, y2)], fill=gold, width=3)
    s.d.ellipse([bx + 54, by + 44, bx + 74, by + 64], fill=black)
    legs(p, mustard, HAND - 6)
    p.outer_stripe(black, 0, HAND - 6, 2)
    shoes(p, black, HAND - 6, gold)
    return s.im, p.im


def rico():
    """Rico the busker (The Last Train, 2026-11-23): a deep purple bowling shirt with gold piping, a gold saxophone
    embroidered on the chest pocket, music notes and a subway map line on the back, black jeans and sneakers."""
    s, p = T(), T()
    purple, gold = (70, 30, 110), (230, 190, 70)
    top(s, purple, sleeve=HAND - 24)
    s.limb_band(gold, HAND - 28, HAND - 24)
    fx, fy, _, _ = front()
    s.d.line([(fx + 64, fy + 10), (fx + 64, fy + UT_PX)], fill=gold, width=3)  # the placket
    buttons(s, fx + 70, fy + 30, 4, 18, (240, 240, 230), 3)
    pocket(s, fx + 18, fy + 30, 30, 26, shade(purple, 1.3))
    s.d.arc([fx + 20, fy + 34, fx + 44, fy + 56], 0, 180, fill=gold, width=4)  # the sax
    s.d.line([(fx + 42, fy + 46), (fx + 42, fy + 30)], fill=gold, width=4)
    bx, by, _, _ = back()
    s.d.line([(bx + 10, by + 80), (bx + 50, by + 60), (bx + 90, by + 70), (bx + 120, by + 40)], fill=gold, width=5)  # a subway line
    for x, y in ((bx + 10, by + 80), (bx + 50, by + 60), (bx + 90, by + 70), (bx + 120, by + 40)):
        s.d.ellipse([x - 5, y - 5, x + 5, y + 5], fill=(245, 245, 240), outline=DARK)
    for x, y in ((bx + 40, by + 20), (bx + 76, by + 28)):  # music notes
        s.d.ellipse([x, y + 10, x + 10, y + 18], fill=gold)
        s.d.line([(x + 9, y + 14), (x + 9, y - 4)], fill=gold, width=2)
    legs(p, (30, 30, 36), HAND - 6)
    shoes(p, (240, 240, 240), HAND - 6, (200, 60, 60))
    return s.im, p.im


def conductor():
    """The Conductor (Mabel Grint, The Last Train's finale, 2026-11-23): a crimson conductor's coat with a double row
    of brass buttons, gold cuff braid, a ticket punch on a chain and a gold winged-wheel badge (Brightharbor Transit's own
    mark), big on the back, black trousers with a crimson stripe and black shoes."""
    s, p = T(), T()
    crimson, gold = (150, 35, 50), (225, 185, 70)
    top(s, crimson)
    s.limb_band(gold, HAND - 12, HAND - 8)
    fx, fy, _, _ = front()
    lapels(s, shade(crimson, 0.75), 50, 30, gold)
    buttons(s, fx + 50, fy + 44, 4, 16, gold, 4)
    buttons(s, fx + 78, fy + 44, 4, 16, gold, 4)
    s.d.ellipse([fx + 96, fy + 22, fx + 110, fy + 36], outline=gold, width=3)  # the winged-wheel badge
    s.d.line([(fx + 103, fy + 22), (fx + 103, fy + 36)], fill=gold, width=2)
    s.d.polygon([(fx + 96, fy + 27), (fx + 86, fy + 22), (fx + 89, fy + 30)], fill=gold)
    s.d.polygon([(fx + 110, fy + 27), (fx + 120, fy + 22), (fx + 117, fy + 30)], fill=gold)
    s.d.line([(fx + 20, fy + 60), (fx + 30, fy + 90)], fill=(170, 170, 180), width=2)  # the punch's chain
    s.d.rectangle([fx + 24, fy + 88, fx + 38, fy + 100], fill=(150, 150, 160), outline=DARK)
    bx, by, _, _ = back()
    s.d.ellipse([bx + 44, by + 34, bx + 84, by + 74], outline=gold, width=6)  # the big winged wheel
    for a in range(0, 180, 45):
        dx, dy = 18 * math.cos(math.radians(a)), 18 * math.sin(math.radians(a))
        s.d.line([(bx + 64 - dx, by + 54 - dy), (bx + 64 + dx, by + 54 + dy)], fill=gold, width=3)
    s.d.polygon([(bx + 44, by + 50), (bx + 10, by + 30), (bx + 18, by + 46), (bx + 8, by + 50), (bx + 20, by + 62)], fill=gold)
    s.d.polygon([(bx + 84, by + 50), (bx + 118, by + 30), (bx + 110, by + 46), (bx + 120, by + 50), (bx + 108, by + 62)], fill=gold)
    legs(p, (24, 24, 28), HAND - 6)
    p.outer_stripe(crimson, 0, HAND - 6, 4)
    shoes(p, (18, 18, 20), HAND - 6, gold)
    return s.im, p.im


def hollis():
    """Hollis the blaster (The Rockfall, 2026-11-23): an orange hi-vis work vest with silver reflective bands over a
    sky-blue work shirt, a chest pocket full of pencils, a crossed pick and fuse coil on the back, denim jeans and
    brown work boots."""
    s, p = T(), T()
    orange, sky, silver = (240, 120, 30), (110, 160, 210), (215, 220, 225)
    top(s, sky, sleeve=HAND - 20)
    fx, fy, _, _ = front()
    s.d.rectangle([fx, fy, fx + 46, fy + UT_PX], fill=orange)  # the vest's two fronts
    s.d.rectangle([fx + 82, fy, fx + 128, fy + UT_PX], fill=orange)
    for y in (fy + 56, fy + 84):  # the reflective bands
        s.d.rectangle([fx, y, fx + 46, y + 8], fill=silver)
        s.d.rectangle([fx + 82, y, fx + 128, y + 8], fill=silver)
    buttons(s, fx + 64, fy + 20, 4, 22, (240, 240, 235), 3)
    pocket(s, fx + 88, fy + 18, 28, 24, shade(orange, 0.85))
    for i, c in enumerate(((240, 200, 60), (200, 60, 60), (60, 60, 60))):  # the pencils
        s.d.rectangle([fx + 92 + i * 7, fy + 10, fx + 96 + i * 7, fy + 22], fill=c)
    bx, by, _, _ = back()
    s.d.rectangle([bx, by, bx + 128, by + UT_PX], fill=orange)
    for y in (by + 56, by + 84):
        s.d.rectangle([bx, y, bx + 128, y + 8], fill=silver)
    s.d.line([(bx + 40, by + 12), (bx + 88, by + 50)], fill=(60, 50, 40), width=6)  # the crossed pick handles
    s.d.line([(bx + 88, by + 12), (bx + 40, by + 50)], fill=(60, 50, 40), width=6)
    s.d.arc([bx + 30, by + 4, bx + 58, by + 24], 180, 360, fill=silver, width=6)  # the pick heads
    s.d.arc([bx + 70, by + 4, bx + 98, by + 24], 180, 360, fill=silver, width=6)
    s.d.line([(bx + 10, by + 30), (bx + 18, by + 22), (bx + 26, by + 34), (bx + 32, by + 24)], fill=(250, 220, 80), width=3)  # the fuse coil
    legs(p, (60, 90, 140), HAND - 8)
    shoes(p, (110, 70, 40), HAND - 8, (60, 40, 25))
    return s.im, p.im


def surveyor():
    """The Surveyor (Vera Marlow, The Rockfall's finale, 2026-11-23): a khaki field coat with teal trim and four
    flap pockets, a measuring tape strap across the chest, a survey stake badge, a theodolite and contour lines on
    the back, charcoal trousers and brown field boots."""
    s, p = T(), T()
    khaki, teal = (175, 155, 105), (50, 130, 120)
    top(s, khaki)
    s.limb_band(teal, HAND - 12, HAND - 8)
    fx, fy, _, _ = front()
    s.d.line([(fx + 64, fy + 4), (fx + 64, fy + UT_PX)], fill=teal, width=3)
    for x, y in ((fx + 12, fy + 24), (fx + 84, fy + 24), (fx + 12, fy + 70), (fx + 84, fy + 70)):
        pocket(s, x, y, 30, 24, shade(khaki, 0.85))
        s.d.rectangle([x, y, x + 30, y + 6], fill=teal)
    s.d.line([(fx + 8, fy + 4), (fx + 112, fy + 96)], fill=(240, 200, 50), width=6)  # the measuring tape strap
    for i in range(0, 100, 12):
        s.d.line([(fx + 8 + i, fy + 4 + i * 0.88), (fx + 12 + i, fy + i * 0.88)], fill=DARK, width=1)
    bx, by, _, _ = back()
    for r in (18, 30, 42, 54):  # the contour lines
        s.d.ellipse([bx + 64 - r, by + 60 - r * 0.7, bx + 64 + r, by + 60 + r * 0.7], outline=teal, width=3)
    s.d.rectangle([bx + 56, by + 46, bx + 72, by + 60], fill=(60, 60, 66), outline=DARK)  # the theodolite
    s.d.ellipse([bx + 52, by + 48, bx + 60, by + 56], fill=(120, 230, 200))
    s.d.line([(bx + 64, by + 60), (bx + 52, by + 82)], fill=(60, 60, 66), width=3)
    s.d.line([(bx + 64, by + 60), (bx + 76, by + 82)], fill=(60, 60, 66), width=3)
    legs(p, (55, 55, 60), HAND - 6)
    p.outer_stripe(teal, 0, HAND - 6, 3)
    shoes(p, (110, 70, 40), HAND - 6, (60, 40, 25))
    return s.im, p.im


def juno():
    """Juno the diver (Fathom's Finds, 2026-11-23): a teal wetsuit with orange side panels and a zip up the front, a
    dive knife strap across the chest, an orange salvage float and a coiled line on the back, teal wetsuit legs and
    black dive boots."""
    s, p = T(), T()
    teal, orange = (30, 130, 140), (240, 120, 40)
    top(s, teal)
    s.limb_band(orange, HAND - 14, HAND - 8)
    side_stripes(s, orange, 0, UT_PX, wd=10)
    fx, fy, _, _ = front()
    s.d.line([(fx + 64, fy + 6), (fx + 64, fy + UT_PX)], fill=(30, 30, 34), width=3)  # the zip
    s.d.rectangle([fx + 58, fy + 4, fx + 70, fy + 14], fill=(200, 200, 205), outline=DARK)
    s.d.line([(fx + 110, fy + 6), (fx + 20, fy + 100)], fill=(30, 30, 34), width=7)  # the knife strap
    s.d.rectangle([fx + 28, fy + 70, fx + 40, fy + 98], fill=(60, 60, 66), outline=DARK)  # the knife
    bx, by, _, _ = back()
    s.d.rounded_rectangle([bx + 44, by + 10, bx + 84, by + 84], 16, fill=orange, outline=DARK, width=3)  # the float
    s.d.rectangle([bx + 44, by + 40, bx + 84, by + 50], fill=(245, 245, 240))
    for r in (10, 18):
        s.d.ellipse([bx + 104 - r, by + 60 - r, bx + 104 + r, by + 60 + r], outline=(230, 220, 190), width=3)  # the line
    legs(p, teal, HAND - 8)
    p.outer_stripe(orange, 0, HAND - 8, 6)
    shoes(p, (25, 25, 28), HAND - 8, orange)
    return s.im, p.im


def salvage_king():
    """The Salvage King (Dash Fathom, Fathom's Finds' finale, 2026-11-23): a navy dive jacket with gold piping and
    big gold shoulder stars like a showman's, a gold ship's-wheel crest on the chest, a spotlight star and waves on
    the back, navy trousers with a gold stripe and heavy gold-capped dive boots."""
    s, p = T(), T()
    navy, gold, cream = (30, 45, 95), (230, 185, 70), (240, 230, 205)
    top(s, navy)
    s.limb_band(gold, HAND - 12, HAND - 8)
    fx, fy, _, _ = front()
    lapels(s, shade(navy, 0.75), 50, 30, cream)
    s.d.line([(fx + 64, fy + 50), (fx + 64, fy + UT_PX)], fill=gold, width=3)
    cx, cy = fx + 96, fy + 34  # the ship's-wheel crest
    s.d.ellipse([cx - 12, cy - 12, cx + 12, cy + 12], outline=gold, width=4)
    for a in range(0, 360, 45):
        dx, dy = 17 * math.cos(math.radians(a)), 17 * math.sin(math.radians(a))
        s.d.line([(cx, cy), (cx + dx, cy + dy)], fill=gold, width=3)
    bx, by, _, _ = back()
    pts = []
    for i in range(10):  # the spotlight star
        r = 30 if i % 2 == 0 else 13
        a = math.radians(-90 + i * 36)
        pts.append((bx + 64 + r * math.cos(a), by + 40 + r * math.sin(a)))
    s.d.polygon(pts, fill=gold, outline=DARK)
    for y in (by + 80, by + 94):
        wave(s.d, bx + 64, y, cream, 1.4, 4)
    legs(p, navy, HAND - 6)
    p.outer_stripe(gold, 0, HAND - 6, 4)
    shoes(p, (40, 40, 46), HAND - 12, gold)
    return s.im, p.im


def priya():
    """Priya the runner (The Market Crash, 2026-11-23): an Exchange runner's green floor jacket with white trading
    badges and a lanyard pass, a big white runner's card on the back with a rising-chart line, charcoal
    trousers and white sneakers with green laces."""
    s, p = T(), T()
    green, white, char = (40, 150, 80), (245, 245, 240), (55, 58, 66)
    top(s, green)
    s.limb_band(white, HAND - 12, HAND - 8)
    fx, fy, _, _ = front()
    s.d.line([(fx + 64, fy + 4), (fx + 64, fy + UT_PX)], fill=shade(green, 0.7), width=3)  # the zip
    s.d.line([(fx + 44, fy + 2), (fx + 64, fy + 46), (fx + 84, fy + 2)], fill=(230, 190, 60), width=3)  # lanyard
    s.d.rectangle([fx + 54, fy + 46, fx + 74, fy + 72], fill=white, outline=DARK, width=2)  # the pass
    s.d.rectangle([fx + 58, fy + 50, fx + 70, fy + 58], fill=(120, 75, 45))
    s.d.rectangle([fx + 16, fy + 20, fx + 44, fy + 36], fill=white, outline=DARK, width=2)  # the floor badge
    for k in range(3):
        s.d.rectangle([fx + 20 + k * 8, fy + 24, fx + 24 + k * 8, fy + 32], fill=green)
    bx, by, _, _ = back()
    s.d.rectangle([bx + 28, by + 14, bx + 100, by + 70], fill=white, outline=DARK, width=3)
    s.d.line([(bx + 38, by + 62), (bx + 54, by + 50), (bx + 66, by + 56), (bx + 90, by + 34)], fill=green, width=4)
    s.d.polygon([(bx + 90, by + 30), (bx + 94, by + 40), (bx + 84, by + 38)], fill=green)
    legs(p, char, HAND - 8)
    shoes(p, white, HAND - 8, green)
    return s.im, p.im


def crasher():
    """The Crasher (Sloane Mercer, The Market Crash's finale, 2026-11-23): a black power suit with gold pinstripes,
    sharp gold-edged lapels over a white blouse, a gold coin brooch, a red falling stock chart and a gold coin rain on
    the back, black trousers with a gold stripe and gold-tipped black boots."""
    s, p = T(), T()
    black, gold, white, red = (26, 26, 32), (230, 190, 60), (245, 245, 240), (220, 60, 60)
    top(s, black)
    overlay(s, pinstripe_img(gold, 11), 0.55)
    s.limb_band(gold, HAND - 12, HAND - 8)
    fx, fy, _, _ = front()
    lapels(s, shade(black, 1.3), 56, 34, white)
    buttons(s, fx + 64, fy + 66, 3, 16, gold, 4)
    s.d.ellipse([fx + 92, fy + 20, fx + 108, fy + 36], fill=gold, outline=DARK, width=2)  # the gold coin brooch
    s.d.ellipse([fx + 97, fy + 25, fx + 103, fy + 31], outline=shade(gold, 0.7), width=2)
    bx, by, _, _ = back()
    pts = [(bx + 22, by + 20), (bx + 40, by + 30), (bx + 54, by + 24), (bx + 72, by + 52), (bx + 86, by + 46),
           (bx + 104, by + 82)]
    s.d.line(pts, fill=red, width=6)  # the falling chart
    s.d.polygon([(bx + 98, by + 84), (bx + 110, by + 88), (bx + 108, by + 74)], fill=red)
    for x, y in ((bx + 30, by + 60), (bx + 46, by + 78), (bx + 62, by + 92), (bx + 88, by + 22)):
        s.d.ellipse([x - 6, y - 6, x + 6, y + 6], fill=gold, outline=DARK)  # the coins
    legs(p, black, HAND - 6)
    p.outer_stripe(gold, 0, HAND - 6, 4)
    shoes(p, black, HAND - 12, gold)
    return s.im, p.im


def ludo():
    """Captain Ludo (The Grey Harbour, 2026-11-23): an old tug captain's orange cable-knit jumper with a navy chest
    band and a rope-and-anchor badge, a life ring and crossed oars on the back, navy work trousers and brown deck
    boots."""
    s, p = T(), T()
    orange, navy, cream = (235, 130, 50), (30, 45, 110), (240, 230, 205)
    top(s, orange)
    overlay(s, cable_img(shade(orange, 0.7)), 0.8)
    s.limb_band(navy, HAND - 14, HAND - 8)
    fx, fy, _, _ = front()
    s.d.rectangle([fx, fy + 30, fx + 127, fy + 46], fill=navy)
    cx, cy = fx + 92, fy + 70  # the anchor badge
    s.d.ellipse([cx - 14, cy - 14, cx + 14, cy + 14], fill=cream, outline=DARK, width=2)
    s.d.line([(cx, cy - 9), (cx, cy + 9)], fill=navy, width=3)
    s.d.line([(cx - 6, cy - 5), (cx + 6, cy - 5)], fill=navy, width=2)
    s.d.arc([cx - 9, cy - 2, cx + 9, cy + 12], 20, 160, fill=navy, width=3)
    bx, by, _, _ = back()
    for a in (-1, 1):  # the crossed oars
        s.d.line([(bx + 64 - a * 34, by + 12), (bx + 64 + a * 34, by + 88)], fill=(150, 100, 55), width=6)
    s.d.ellipse([bx + 36, by + 22, bx + 92, by + 78], outline=(235, 60, 50), width=12)  # the life ring
    for a in range(0, 360, 90):
        x, y = bx + 64 + 22 * math.cos(math.radians(a + 45)), by + 50 + 22 * math.sin(math.radians(a + 45))
        s.d.ellipse([x - 5, y - 5, x + 5, y + 5], fill=WHITE)
    legs(p, navy, HAND - 8)
    shoes(p, (110, 70, 40), HAND - 14)
    return s.im, p.im


def fogmaker():
    """The Fogmaker (Mortimer Haze, The Grey Harbour's finale, 2026-11-23): a long grey oilskin coat with gold
    buttons and a HAZE TOWING-style tug badge (a tug's silhouette, no words), two fog tanks with pipes and swirls of
    fog on the back, charcoal trousers and black boots."""
    s, p = T(), T()
    grey, char, gold, fog = (120, 125, 135), (55, 58, 66), (230, 185, 70), (215, 220, 228)
    top(s, grey)
    s.limb_band(char, HAND - 12, HAND - 8)
    fx, fy, _, _ = front()
    lapels(s, shade(grey, 0.8), 44, 30, char)
    buttons(s, fx + 52, fy + 52, 4, 16, gold, 4)
    buttons(s, fx + 76, fy + 52, 4, 16, gold, 4)
    s.d.rectangle([fx + 14, fy + 18, fx + 44, fy + 38], fill=char, outline=gold, width=2)  # the tug badge
    s.d.polygon([(fx + 18, fy + 32), (fx + 40, fy + 32), (fx + 36, fy + 36), (fx + 22, fy + 36)], fill=gold)
    s.d.rectangle([fx + 26, fy + 24, fx + 32, fy + 32], fill=gold)
    bx, by, _, _ = back()
    for x in (bx + 26, bx + 70):  # the fog tanks
        s.d.rounded_rectangle([x, by + 10, x + 32, by + 90], 12, fill=(150, 155, 165), outline=DARK, width=3)
        s.d.rectangle([x + 10, by + 4, x + 22, by + 12], fill=gold, outline=DARK)
    s.d.line([(bx + 42, by + 6), (bx + 64, by - 2), (bx + 86, by + 6)], fill=DARK, width=4)
    for x, y, r in ((bx + 16, by + 84, 10), (bx + 44, by + 90, 10), (bx + 84, by + 88, 10), (bx + 110, by + 80, 9)):
        s.d.ellipse([x - r, y - r, x + r, y + r], fill=fog)
    legs(p, char, HAND - 6)
    shoes(p, (25, 25, 28), HAND - 12, gold)
    return s.im, p.im


def fenn():
    """Fenn the baker (The Sweet Shop War, 2026-11-23): a white baker's jacket with two rows of brown buttons, a
    flour-dusted brown apron with a rolling-pin pocket, a wheat sheaf and a bun on the back, brown check trousers
    and brown shoes."""
    s, p = T(), T()
    white, brown, flour = (248, 246, 240), (130, 85, 50), (235, 225, 210)
    top(s, white)
    fx, fy, _, _ = front()
    buttons(s, fx + 46, fy + 14, 4, 18, brown, 4)
    buttons(s, fx + 82, fy + 14, 4, 18, brown, 4)
    s.d.rectangle([fx + 22, fy + 60, fx + 106, fy + UT_PX], fill=brown)  # the apron
    for k in range(12):
        x, y = fx + 26 + (k * 37) % 76, fy + 64 + (k * 23) % 40
        s.d.ellipse([x - 2, y - 2, x + 2, y + 2], fill=flour)
    s.d.rectangle([fx + 70, fy + 80, fx + 96, fy + 96], fill=shade(brown, 0.8), outline=DARK)
    s.d.rounded_rectangle([fx + 64, fy + 76, fx + 102, fy + 82], 3, fill=(210, 170, 110), outline=DARK)  # the pin
    bx, by, _, _ = back()
    for a in (-24, 0, 24):  # the wheat sheaf
        s.d.line([(bx + 64, by + 90), (bx + 64 + a, by + 24)], fill=(220, 170, 70), width=4)
        for k in range(4):
            y = by + 28 + k * 9
            x = bx + 64 + a * (90 - (y - by)) / 66
            s.d.ellipse([x - 5, y - 4, x + 5, y + 4], fill=(230, 185, 80), outline=shade((230, 185, 80), 0.7))
    s.d.ellipse([bx + 46, by + 70, bx + 82, by + 94], fill=(200, 130, 60), outline=DARK, width=2)  # the bun
    legs(p, brown, HAND - 8)
    overlay(p, plaid_img(brown, shade(brown, 0.7), shade(brown, 1.3)), 0.6)
    shoes(p, (90, 60, 35), HAND - 8)
    return s.im, p.im


def confectioner():
    """The Confectioner (Augusta Sweet, The Sweet Shop War's finale, 2026-11-23): a pink and white candy-striped
    coat with a white collar, a lollipop crest and big pink buttons, a giant whisk and a swirl lollipop on the back,
    white trousers with a pink stripe and pink boots."""
    s, p = T(), T()
    pink, white, hot = (240, 120, 180), (250, 245, 245), (255, 60, 140)
    top(s, pink)
    stripes = sheet(lambda d: [d.line([(x, 0), (x, H)], fill=white + (255,), width=6) for x in range(0, W, 18)])
    overlay(s, stripes, 0.85)
    fx, fy, _, _ = front()
    lapels(s, white, 40, 30, hot)
    buttons(s, fx + 64, fy + 50, 3, 18, hot, 6)
    cx, cy = fx + 98, fy + 30  # the lollipop crest
    s.d.line([(cx, cy + 6), (cx, cy + 24)], fill=white, width=3)
    s.d.ellipse([cx - 9, cy - 9, cx + 9, cy + 9], fill=hot, outline=DARK, width=2)
    s.d.arc([cx - 5, cy - 5, cx + 5, cy + 5], 0, 300, fill=white, width=2)
    bx, by, _, _ = back()
    s.d.line([(bx + 40, by + 96), (bx + 40, by + 44)], fill=(200, 200, 210), width=6)  # the whisk
    for w in (8, 14, 20):
        s.d.ellipse([bx + 40 - w, by + 8, bx + 40 + w, by + 50], outline=(210, 210, 220), width=3)
    s.d.line([(bx + 92, by + 96), (bx + 92, by + 56)], fill=white, width=5)  # the swirl lollipop
    s.d.ellipse([bx + 70, by + 14, bx + 114, by + 58], fill=hot, outline=DARK, width=3)
    for r in (16, 10, 4):
        s.d.arc([bx + 92 - r, by + 36 - r, bx + 92 + r, by + 36 + r], 30, 320, fill=white, width=3)
    legs(p, white, HAND - 6)
    p.outer_stripe(hot, 0, HAND - 6, 5)
    shoes(p, hot, HAND - 12)
    return s.im, p.im


def kofi():
    """Kofi the DJ (Off the Air, 2026-11-23): a purple bomber jacket with orange cuffs and a white zip, a pair of
    headphones slung round the neck, a lightning-bolt patch, a vinyl record and signal arcs on the back, dark
    jeans and yellow trainers."""
    s, p = T(), T()
    purple, orange, yellow = (110, 60, 170), (245, 140, 40), (250, 210, 60)
    top(s, purple)
    fx, fy, _, _ = front()
    s.d.line([(fx + 64, fy + 6), (fx + 64, fy + UT_PX - 4)], fill=WHITE, width=4)  # the zip
    s.d.rectangle([fx, fy + UT_PX - 12, fx + 128, fy + UT_PX], fill=orange)  # the hem band
    s.d.arc([fx + 30, fy - 30, fx + 98, fy + 34], 20, 160, fill=(40, 40, 45), width=6)  # the headphones' band
    for x in (fx + 34, fx + 94):
        s.d.ellipse([x - 10, fy + 14, x + 10, fy + 36], fill=(40, 40, 45), outline=DARK, width=2)
        s.d.ellipse([x - 5, fy + 19, x + 5, fy + 31], fill=orange)
    bolt = [(fx + 96, fy + 52), (fx + 86, fy + 72), (fx + 94, fy + 72), (fx + 84, fy + 94), (fx + 104, fy + 66),
            (fx + 96, fy + 66), (fx + 104, fy + 52)]
    s.d.polygon(bolt, fill=yellow, outline=DARK)  # the patch
    bx, by, _, _ = back()
    s.d.ellipse([bx + 30, by + 30, bx + 98, by + 98], fill=(25, 25, 30), outline=DARK, width=2)  # the record
    for r in (28, 22, 16):
        s.d.ellipse([bx + 64 - r, by + 64 - r, bx + 64 + r, by + 64 + r], outline=(55, 55, 60), width=1)
    s.d.ellipse([bx + 56, by + 56, bx + 72, by + 72], fill=orange)
    for r in (10, 17, 24):  # the signal arcs, out from the record's top
        s.d.arc([bx + 64 - r, by + 26 - r, bx + 64 + r, by + 26 + r], 215, 325, fill=yellow, width=3)
    legs(p, (45, 60, 95), HAND - 8)
    shoes(p, yellow, HAND - 10, WHITE)
    return s.im, p.im


def static_king():
    """The Static (Vaughn Hale, Off the Air's finale, 2026-11-23): a long coat of grey TV static with a black collar
    and black cuffs, a silver microphone crest, a broken antenna with jagged signal bolts on the back, black
    trousers with a white zig-zag down each leg and grey boots."""
    s, p = T(), T()
    grey, black, red = (140, 140, 145), (25, 25, 30), (230, 40, 50)
    top(s, grey)
    rng = random.Random(77)

    def noise(d):
        for _ in range(2600):
            x, y = rng.randrange(W), rng.randrange(H)
            v = rng.choice((40, 90, 200, 245))
            d.rectangle([x, y, x + 2, y + 1], fill=(v, v, v, 255))

    overlay(s, sheet(noise), 0.6)
    fx, fy, _, _ = front()
    lapels(s, black, 46, 32, red)
    cx, cy = fx + 96, fy + 34  # the microphone crest
    s.d.rounded_rectangle([cx - 7, cy - 14, cx + 7, cy + 6], 7, fill=(210, 210, 220), outline=DARK, width=2)
    s.d.arc([cx - 11, cy - 6, cx + 11, cy + 14], 0, 180, fill=(210, 210, 220), width=3)
    s.d.line([(cx, cy + 14), (cx, cy + 22)], fill=(210, 210, 220), width=3)
    bx, by, _, _ = back()
    s.d.line([(bx + 64, by + 100), (bx + 64, by + 30)], fill=(190, 190, 200), width=6)  # the antenna
    s.d.line([(bx + 64, by + 56), (bx + 40, by + 34)], fill=(190, 190, 200), width=4)
    s.d.line([(bx + 64, by + 46), (bx + 84, by + 22)], fill=(190, 190, 200), width=4)  # the bent arm
    for r in (10, 17, 24):  # broken signal rings round the antenna's tip, in red
        for a0 in (200, 290):
            s.d.arc([bx + 64 - r, by + 30 - r, bx + 64 + r, by + 30 + r], a0, a0 + 50, fill=red, width=3)
    legs(p, black, HAND - 6)
    for slots in (RIGHT, LEFT):  # a white zig-zag down each leg's front
        x, y, w, h = slots["F"]
        pts = [(x + w // 2 + (8 if k % 2 else -8), y + 4 + k * 12) for k in range((HAND - 14) // 12)]
        p.d.line(pts, fill=WHITE, width=3)
    shoes(p, (110, 110, 118), HAND - 12)
    return s.im, p.im


def bea():
    """Dr. Bea the vet (The Lost Pets, 2026-11-23): mint-green vet's scrubs with a white collar, a stethoscope
    round the neck, a paw print on the pocket, a big paw print and a bone on the back, mint trousers and white
    clogs."""
    s, p = T(), T()
    mint, white, teal = (150, 215, 190), (250, 250, 248), (40, 130, 120)
    top(s, mint)
    fx, fy, _, _ = front()
    s.d.polygon([(fx + 40, fy), (fx + 64, fy + 26), (fx + 88, fy)], fill=white, outline=shade(mint, 0.7))  # V neck
    s.d.arc([fx + 34, fy - 6, fx + 94, fy + 58], 10, 170, fill=(60, 60, 70), width=4)  # the stethoscope
    s.d.ellipse([fx + 58, fy + 52, fx + 70, fy + 64], fill=(190, 190, 200), outline=DARK, width=2)
    s.d.rectangle([fx + 80, fy + 60, fx + 108, fy + 86], fill=shade(mint, 0.9), outline=shade(mint, 0.65))  # pocket

    def paw(d, cx, cy, k, c):
        d.ellipse([cx - 8 * k, cy - 4 * k, cx + 8 * k, cy + 8 * k], fill=c)
        for ox, oy in ((-9, -9), (-3, -14), (3, -14), (9, -9)):
            d.ellipse([cx + ox * k - 3 * k, cy + oy * k - 3 * k, cx + ox * k + 3 * k, cy + oy * k + 3 * k], fill=c)

    paw(s.d, fx + 94, fy + 78, 0.8, teal)
    bx, by, _, _ = back()
    paw(s.d, bx + 64, by + 54, 2.4, teal)
    s.d.rounded_rectangle([bx + 40, by + 84, bx + 88, by + 92], 4, fill=white, outline=DARK)  # the bone
    for x in (bx + 40, bx + 88):
        for y in (by + 83, by + 93):
            s.d.ellipse([x - 6, y - 6, x + 6, y + 6], fill=white, outline=DARK)
    legs(p, mint, HAND - 8)
    shoes(p, white, HAND - 10)
    return s.im, p.im


def kennel_king():
    """The Kennel King (Gideon Pike, The Lost Pets' finale, 2026-11-23): a royal-purple show judge's coat with gold
    braid and a gold rosette, a red sash, a gold crown over a dog-bone crest on the back, cream jodhpurs with a
    purple stripe and black riding boots."""
    s, p = T(), T()
    purple, gold, red, cream = (90, 40, 130), (235, 190, 60), (200, 40, 50), (240, 230, 205)
    top(s, purple)
    fx, fy, _, _ = front()
    s.d.polygon([(fx + 10, fy), (fx + 30, fy), (fx + 118, fy + UT_PX - 20), (fx + 98, fy + UT_PX)], fill=red)  # sash
    buttons(s, fx + 40, fy + 40, 3, 20, gold, 4)
    cx, cy = fx + 92, fy + 30  # the rosette
    for a in range(0, 360, 30):
        r = math.radians(a)
        s.d.ellipse([cx + 9 * math.cos(r) - 5, cy + 9 * math.sin(r) - 5, cx + 9 * math.cos(r) + 5,
                     cy + 9 * math.sin(r) + 5], fill=gold, outline=shade(gold, 0.7))
    s.d.ellipse([cx - 6, cy - 6, cx + 6, cy + 6], fill=red, outline=DARK)
    s.d.polygon([(cx - 6, cy + 10), (cx - 12, cy + 30), (cx - 2, cy + 24)], fill=red)
    s.d.polygon([(cx + 6, cy + 10), (cx + 12, cy + 30), (cx + 2, cy + 24)], fill=red)
    bx, by, _, _ = back()
    s.d.polygon([(bx + 34, by + 50), (bx + 34, by + 20), (bx + 49, by + 36), (bx + 64, by + 14), (bx + 79, by + 36),
                 (bx + 94, by + 20), (bx + 94, by + 50)], fill=gold, outline=DARK)  # the crown
    s.d.rounded_rectangle([bx + 40, by + 70, bx + 88, by + 80], 5, fill=cream, outline=DARK)  # the bone crest
    for x in (bx + 40, bx + 88):
        for y in (by + 68, by + 82):
            s.d.ellipse([x - 6, y - 6, x + 6, y + 6], fill=cream, outline=DARK)
    s.limb_band(gold, HAND - 14, HAND - 8)  # gold braid at the cuffs
    legs(p, cream, HAND - 30)
    p.outer_stripe(purple, 0, HAND - 30, 5)
    shoes(p, (25, 22, 25), HAND - 30)
    return s.im, p.im


def mags():
    """Mags the fishmonger (The Gull King, 2026-11-23): a navy and white striped fisher's top, a yellow oilskin
    apron with a blue fish on its bib, a red neckerchief, a big fish and two crossed hooks on the back, navy
    trousers and yellow rubber boots."""
    s, p = T(), T()
    navy, white, yellow, red = (35, 50, 95), (245, 245, 240), (245, 200, 50), (210, 50, 45)
    top(s, white)
    s.hstripes(navy, 0, UT_PX, 14, 6, limbs_to=HAND - 4)
    fx, fy, _, _ = front()
    s.d.rectangle([fx + 28, fy + 22, fx + 100, fy + UT_PX], fill=yellow, outline=shade(yellow, 0.7))  # the apron
    s.d.line([(fx + 28, fy + 22), (fx + 18, fy)], fill=shade(yellow, 0.8), width=4)
    s.d.line([(fx + 100, fy + 22), (fx + 110, fy)], fill=shade(yellow, 0.8), width=4)
    s.d.polygon([(fx + 40, fy), (fx + 64, fy + 16), (fx + 88, fy)], fill=red)  # the neckerchief

    def fish(d, cx, cy, k, c):
        d.ellipse([cx - 16 * k, cy - 8 * k, cx + 12 * k, cy + 8 * k], fill=c, outline=DARK, width=2)
        d.polygon([(cx + 10 * k, cy), (cx + 22 * k, cy - 9 * k), (cx + 22 * k, cy + 9 * k)], fill=c, outline=DARK)
        d.ellipse([cx - 11 * k, cy - 3 * k, cx - 6 * k, cy + 2 * k], fill=WHITE, outline=DARK)

    fish(s.d, fx + 62, fy + 50, 1.0, (60, 130, 210))
    bx, by, _, _ = back()
    for sx in (-1, 1):  # two crossed hooks
        s.d.line([(bx + 64 - sx * 30, by + 14), (bx + 64 + sx * 26, by + 50)], fill=(170, 170, 180), width=4)
    fish(s.d, bx + 62, by + 74, 2.0, (60, 130, 210))
    legs(p, navy, HAND - 30)
    shoes(p, yellow, HAND - 30)
    return s.im, p.im


def gull_king():
    """The Gull King (Lionel Crump, The Gull King's finale, 2026-11-23): a long white feathered coat with grey
    feather tips, a yellow beak-shaped collar, a gold crown crest with a chip fork, a pair of grey gull wings on
    the back, grey trousers with white feather marks and orange webbed boots."""
    s, p = T(), T()
    white, grey, yellow, orange = (245, 245, 245), (150, 155, 165), (250, 200, 50), (245, 140, 40)
    top(s, white)
    fx, fy, _, _ = front()
    for k in range(5):  # rows of feather tips
        y = fy + 30 + k * 18
        for x in range(fx + 6, fx + 124, 16):
            s.d.arc([x - 8, y - 8, x + 8, y + 8], 0, 180, fill=grey, width=2)
    s.d.polygon([(fx + 40, fy), (fx + 64, fy + 26), (fx + 88, fy)], fill=yellow, outline=DARK)  # the beak collar
    s.d.line([(fx + 44, fy + 6), (fx + 84, fy + 6)], fill=orange, width=2)
    cx, cy = fx + 98, fy + 40  # the crown crest with a chip fork
    s.d.polygon([(cx - 10, cy + 6), (cx - 10, cy - 6), (cx - 5, cy), (cx, cy - 9), (cx + 5, cy), (cx + 10, cy - 6),
                 (cx + 10, cy + 6)], fill=(235, 190, 60), outline=DARK)
    s.d.line([(cx, cy + 8), (cx, cy + 24)], fill=(235, 190, 60), width=3)
    for ox in (-3, 0, 3):
        s.d.line([(cx + ox, cy + 8), (cx + ox, cy + 13)], fill=(235, 190, 60), width=1)
    bx, by, _, _ = back()
    for sx in (-1, 1):  # the gull wings, folded down the back with black tips
        pts = [(bx + 64 + sx * 4, by + 16), (bx + 64 + sx * 54, by + 10), (bx + 64 + sx * 58, by + 40),
               (bx + 64 + sx * 46, by + 76), (bx + 64 + sx * 30, by + 100), (bx + 64 + sx * 8, by + 84)]
        s.d.polygon(pts, fill=grey, outline=DARK)
        for k in range(3):  # feather lines
            y = by + 30 + k * 18
            s.d.line([(bx + 64 + sx * 12, y + 8), (bx + 64 + sx * 48, y)], fill=shade(grey, 0.75), width=2)
        s.d.polygon([(bx + 64 + sx * 46, by + 76), (bx + 64 + sx * 30, by + 100), (bx + 64 + sx * 24, by + 84)],
                    fill=(40, 40, 45))
    s.limb_band(grey, HAND - 20, HAND - 6)  # grey feather cuffs
    legs(p, grey, HAND - 14)
    for slots in (RIGHT, LEFT):
        x, y, w, h = slots["F"]
        for k in range(4):
            p.d.arc([x + 10, y + 10 + k * 22, x + w - 10, y + 26 + k * 22], 0, 180, fill=white, width=2)
    shoes(p, orange, HAND - 14)
    return s.im, p.im


def clem():
    """Farmer Clem (The Crop Circles, 2026-11-23): a red plaid work shirt under blue denim overalls with brass
    buttons and a bib pocket holding a pencil, a horseshoe and a cow-print patch on the back, denim trousers
    and brown work boots."""
    s, p = T(), T()
    red, denim, brass = (190, 50, 45), (60, 95, 150), (210, 170, 80)
    top(s, red)
    overlay(s, plaid_img(red, shade(red, 0.6), (240, 220, 200)), 0.55)
    fx, fy, _, _ = front()
    s.d.rectangle([fx + 30, fy + 34, fx + 98, fy + UT_PX], fill=denim, outline=shade(denim, 0.7))  # the bib
    for x in (fx + 36, fx + 92):
        s.d.line([(x, fy), (x, fy + 36)], fill=denim, width=8)  # the straps
        s.d.ellipse([x - 5, fy + 32, x + 5, fy + 42], fill=brass, outline=DARK)
    s.d.rectangle([fx + 50, fy + 50, fx + 78, fy + 74], fill=shade(denim, 0.85), outline=shade(denim, 0.6))
    s.d.line([(fx + 70, fy + 40), (fx + 72, fy + 56)], fill=(240, 200, 60), width=3)  # the pencil
    bx, by, _, _ = back()
    s.d.rectangle([bx + 30, by + 30, bx + 98, by + UT_PX], fill=denim, outline=shade(denim, 0.7))
    s.d.rounded_rectangle([bx + 40, by + 58, bx + 88, by + 96], 6, fill=WHITE, outline=DARK, width=2)  # cow patch
    for x, y, r in ((bx + 52, by + 68, 6), (bx + 72, by + 78, 8), (bx + 58, by + 88, 4)):
        s.d.ellipse([x - r, y - r, x + r, y + r], fill=(30, 30, 30))
    s.d.arc([bx + 48, by + 8, bx + 80, by + 44], 200, 340, fill=(160, 160, 170), width=6)  # the horseshoe
    legs(p, denim, HAND - 10)
    shoes(p, (110, 70, 40), HAND - 10)
    return s.im, p.im


def saucerman():
    """The Saucerman (Barnaby Glimmer, The Crop Circles' finale, 2026-11-23): a silver sequin showman's jacket with
    a green cartoon alien-head badge and a black shirt, a flying saucer with a green beam on the back, black
    trousers with a silver stripe and silver boots."""
    s, p = T(), T()
    silver, green, black = (190, 195, 210), (90, 230, 110), (25, 25, 30)
    top(s, silver)
    rng = random.Random(41)

    def sequins(d):
        for _ in range(900):
            x, y = rng.randrange(W), rng.randrange(H)
            v = rng.choice((235, 255, 150))
            d.ellipse([x, y, x + 2, y + 2], fill=(v, v, v + 0 if v < 250 else 255, 255))

    overlay(s, sheet(sequins), 0.5)
    fx, fy, _, _ = front()
    s.d.polygon([(fx + 44, fy), (fx + 64, fy + UT_PX), (fx + 84, fy)], fill=black)  # the shirt
    cx, cy = fx + 100, fy + 36  # the alien-head badge
    s.d.ellipse([cx - 10, cy - 12, cx + 10, cy + 10], fill=green, outline=DARK, width=2)
    s.d.ellipse([cx - 7, cy - 4, cx - 1, cy + 3], fill=DARK)
    s.d.ellipse([cx + 1, cy - 4, cx + 7, cy + 3], fill=DARK)
    bx, by, _, _ = back()
    s.d.polygon([(bx + 44, by + 52), (bx + 84, by + 52), (bx + 104, by + UT_PX - 4), (bx + 24, by + UT_PX - 4)],
                fill=(150, 255, 160, 255))  # the beam
    s.d.ellipse([bx + 18, by + 34, bx + 110, by + 58], fill=(170, 175, 190), outline=DARK, width=2)  # the saucer
    s.d.chord([bx + 44, by + 14, bx + 84, by + 50], 180, 360, fill=(140, 220, 255), outline=DARK, width=2)
    for x in (bx + 34, bx + 54, bx + 74, bx + 94):
        s.d.ellipse([x - 3, by + 43, x + 3, by + 49], fill=(255, 220, 80))
    legs(p, black, HAND - 12)
    p.outer_stripe(silver, 0, HAND - 12, 5)
    shoes(p, silver, HAND - 12)
    return s.im, p.im


def rory():
    """Rory the fossil student (The Big Dig, 2026-11-23): a khaki field shirt with two flap pockets and a red
    bandana, a brush and a trowel in the pocket, an ammonite and a dinosaur footprint on the back, brown cargo
    trousers with knee pockets and hiking boots."""
    s, p = T(), T()
    khaki, red, brown = (200, 180, 130), (200, 55, 50), (110, 80, 55)
    top(s, khaki, sleeve=HAND - 34)
    fx, fy, _, _ = front()
    s.d.polygon([(fx + 38, fy), (fx + 64, fy + 22), (fx + 90, fy)], fill=red, outline=DARK)  # the bandana
    for x in (fx + 22, fx + 80):
        s.d.rectangle([x, fy + 40, x + 26, fy + 66], fill=shade(khaki, 0.9), outline=shade(khaki, 0.6))
        s.d.rectangle([x, fy + 40, x + 26, fy + 48], fill=shade(khaki, 0.8), outline=shade(khaki, 0.6))
    s.d.line([(fx + 30, fy + 34), (fx + 30, fy + 50)], fill=(150, 110, 70), width=3)  # the brush
    s.d.rectangle([fx + 27, fy + 30, fx + 33, fy + 36], fill=(60, 50, 40))
    s.d.polygon([(fx + 88, fy + 30), (fx + 98, fy + 30), (fx + 93, fy + 46)], fill=(170, 170, 180), outline=DARK)
    bx, by, _, _ = back()
    cx, cy = bx + 44, by + 46  # the ammonite
    for r in (20, 14, 8, 3):
        s.d.arc([cx - r, cy - r, cx + r, cy + r], 0, 300, fill=brown, width=3)
    fx2, fy2 = bx + 86, by + 72  # the footprint
    s.d.ellipse([fx2 - 9, fy2 - 6, fx2 + 9, fy2 + 12], fill=brown)
    for ox, oy in ((-11, -12), (0, -18), (11, -12)):
        s.d.polygon([(fx2 + ox - 4, fy2 + oy + 8), (fx2 + ox, fy2 + oy - 6), (fx2 + ox + 4, fy2 + oy + 8)], fill=brown)
    legs(p, brown, HAND - 10)
    for slots in (RIGHT, LEFT):
        x, y, w, h = slots["F"]
        p.d.rectangle([x + 10, y + 50, x + w - 10, y + 76], fill=shade(brown, 0.85), outline=shade(brown, 0.6))
    shoes(p, (90, 60, 35), HAND - 10)
    return s.im, p.im


def fossil_queen():
    """The Fossil Queen (Cordelia Shale, The Big Dig's finale, 2026-11-23): a deep-green safari coat with gold
    buttons and a belt, an amber pendant, a gold ammonite and two crossed pickaxes on the back, tan riding
    trousers and black boots."""
    s, p = T(), T()
    green, gold, amber, tan = (40, 80, 55), (225, 185, 70), (240, 150, 40), (205, 175, 125)
    top(s, green)
    fx, fy, _, _ = front()
    lapels(s, shade(green, 0.75), 50, 30)
    buttons(s, fx + 54, fy + 56, 3, 16, gold, 4)
    buttons(s, fx + 74, fy + 56, 3, 16, gold, 4)
    s.d.rectangle([fx, fy + UT_PX - 24, fx + 128, fy + UT_PX - 14], fill=(60, 40, 25))  # the belt
    s.d.rectangle([fx + 56, fy + UT_PX - 26, fx + 72, fy + UT_PX - 12], fill=gold, outline=DARK)
    s.d.line([(fx + 46, fy), (fx + 64, fy + 36), (fx + 82, fy)], fill=gold, width=2)  # the pendant
    s.d.ellipse([fx + 57, fy + 34, fx + 71, fy + 50], fill=amber, outline=DARK, width=2)
    bx, by, _, _ = back()
    for sx in (-1, 1):  # crossed pickaxes
        s.d.line([(bx + 64 - sx * 34, by + 100), (bx + 64 + sx * 30, by + 20)], fill=(120, 85, 50), width=5)
        hx, hy = bx + 64 + sx * 30, by + 20
        s.d.arc([hx - 20, hy - 8, hx + 20, hy + 20], 200, 340, fill=(170, 170, 180), width=6)
    cx, cy = bx + 64, by + 62  # the gold ammonite
    s.d.ellipse([cx - 20, cy - 20, cx + 20, cy + 20], fill=green)
    for r in (18, 12, 7, 3):
        s.d.arc([cx - r, cy - r, cx + r, cy + r], 0, 300, fill=gold, width=3)
    legs(p, tan, HAND - 30)
    shoes(p, (25, 22, 25), HAND - 30)
    return s.im, p.im


def marlo():
    """Coralie the reef keeper (The Glow Reef, 2026-11-23): a sea-green wetsuit top with a coral-pink stripe across
    the chest, a dive torch clipped on, a seahorse and three coral sprigs on the back, sea-green legs with a pink
    side stripe and yellow fins-style boots."""
    s, p = T(), T()
    sea, pink, yellow = (40, 150, 120), (250, 120, 140), (250, 210, 60)
    top(s, sea)
    fx, fy, _, _ = front()
    s.d.rectangle([fx, fy + 34, fx + 128, fy + 46], fill=pink)  # the chest stripe
    s.d.rounded_rectangle([fx + 84, fy + 54, fx + 104, fy + 70], 4, fill=(60, 60, 66), outline=DARK)  # the torch
    s.d.ellipse([fx + 98, fy + 56, fx + 110, fy + 68], fill=(255, 250, 200), outline=DARK)
    s.d.line([(fx + 64, fy + 6), (fx + 64, fy + UT_PX)], fill=shade(sea, 0.6), width=3)  # the zip
    bx, by, _, _ = back()
    for x, h in ((bx + 26, 34), (bx + 102, 28), (bx + 90, 20)):  # coral sprigs
        s.d.line([(x, by + 100), (x, by + 100 - h)], fill=pink, width=5)
        s.d.line([(x, by + 100 - h // 2), (x - 8, by + 100 - h + 4)], fill=pink, width=4)
        s.d.line([(x, by + 100 - h // 2 - 4), (x + 8, by + 100 - h)], fill=pink, width=4)
    # the seahorse: a curled body, a snout and a fin
    s.d.ellipse([bx + 50, by + 18, bx + 74, by + 40], fill=yellow, outline=DARK, width=2)  # the head
    s.d.polygon([(bx + 72, by + 26), (bx + 88, by + 24), (bx + 88, by + 32), (bx + 72, by + 34)], fill=yellow,
                outline=DARK)  # the snout
    s.d.ellipse([bx + 52, by + 36, bx + 76, by + 72], fill=yellow, outline=DARK, width=2)  # the belly
    s.d.arc([bx + 46, by + 64, bx + 70, by + 92], 270, 180, fill=yellow, width=6)  # the curled tail
    s.d.ellipse([bx + 58, by + 24, bx + 63, by + 29], fill=DARK)
    legs(p, sea, HAND - 8)
    p.outer_stripe(pink, 0, HAND - 8, 5)
    shoes(p, yellow, HAND - 8)
    return s.im, p.im


def angler():
    """The Angler (Ignatius Gill, The Glow Reef's finale, 2026-11-23): a deep-navy long coat with a jagged white
    collar like a grin of teeth, a glowing cyan bulb crest, a fishing rod arching over the back to a glowing lure,
    navy trousers with a cyan stripe and black boots."""
    s, p = T(), T()
    navy, cyan, white = (20, 30, 60), (90, 240, 255), (240, 240, 235)
    top(s, navy)
    fx, fy, _, _ = front()
    teeth = [(fx + 30, fy)]
    for k in range(9):  # the jagged collar
        teeth.append((fx + 34 + k * 7, fy + (14 if k % 2 == 0 else 4)))
    teeth.append((fx + 98, fy))
    s.d.polygon(teeth, fill=white, outline=DARK)
    buttons(s, fx + 64, fy + 34, 4, 18, cyan, 4)
    cx, cy = fx + 98, fy + 44  # the bulb crest
    s.d.line([(cx - 10, cy + 18), (cx - 4, cy + 4), (cx, cy)], fill=(160, 160, 170), width=2)
    s.d.ellipse([cx - 7, cy - 7, cx + 7, cy + 7], fill=cyan, outline=DARK, width=2)
    bx, by, _, _ = back()
    s.d.arc([bx + 20, by + 10, bx + 120, by + 150], 180, 270, fill=(150, 110, 70), width=5)  # the rod
    s.d.line([(bx + 70, by + 10), (bx + 70, by + 54)], fill=(200, 200, 210), width=1)  # the line
    for r, a in ((16, 90), (11, 160), (7, 255)):  # the glowing lure
        glow = tuple(int(c * a / 255 + n * (255 - a) / 255) for c, n in zip(cyan, navy))  # cyan fading into navy
        s.d.ellipse([bx + 70 - r, by + 62 - r, bx + 70 + r, by + 62 + r], fill=glow)
    legs(p, navy, HAND - 8)
    p.outer_stripe(cyan, 0, HAND - 8, 4)
    shoes(p, (20, 20, 25), HAND - 8)
    return s.im, p.im


def odile():
    """Odile the gallery guide (The Forgeries, 2026-11-23): a burgundy blazer over a white shirt with a black bow,
    a gallery pass on a red lanyard and a paint-palette pin, a gilt picture frame round a little sunrise on the
    back, black trousers and loafers."""
    s, p = T(), T()
    burgundy, white, gold = (130, 30, 50), (245, 245, 240), (215, 175, 70)
    top(s, burgundy)
    fx, fy, _, _ = front()
    s.d.polygon([(fx + 42, fy), (fx + 64, fy + 60), (fx + 86, fy)], fill=white)  # the shirt
    s.d.polygon([(fx + 54, fy + 6), (fx + 64, fy + 12), (fx + 54, fy + 18)], fill=DARK)  # the bow
    s.d.polygon([(fx + 74, fy + 6), (fx + 64, fy + 12), (fx + 74, fy + 18)], fill=DARK)
    lapels(s, shade(burgundy, 0.8), 60, 22)
    s.d.line([(fx + 40, fy), (fx + 30, fy + 60)], fill=(210, 40, 40), width=3)  # the lanyard
    s.d.rectangle([fx + 20, fy + 60, fx + 40, fy + 84], fill=white, outline=DARK)  # the pass
    s.d.rectangle([fx + 24, fy + 64, fx + 36, fy + 72], fill=(120, 160, 210))
    cx, cy = fx + 98, fy + 40  # the palette pin
    s.d.ellipse([cx - 10, cy - 7, cx + 10, cy + 7], fill=(230, 200, 150), outline=DARK)
    for (ox, oy), c in zip(((-5, -2), (0, -4), (5, -2)), ((230, 60, 60), (60, 120, 230), (250, 210, 60))):
        s.d.ellipse([cx + ox - 2, cy + oy - 2, cx + ox + 2, cy + oy + 2], fill=c)
    bx, by, _, _ = back()
    s.d.rectangle([bx + 30, by + 22, bx + 98, by + 84], fill=gold, outline=DARK, width=2)  # the frame
    s.d.rectangle([bx + 38, by + 30, bx + 90, by + 76], fill=(150, 200, 240))
    s.d.rectangle([bx + 38, by + 60, bx + 90, by + 76], fill=(90, 160, 90))
    s.d.pieslice([bx + 52, by + 46, bx + 76, by + 72], 180, 360, fill=(250, 190, 60))
    legs(p, (25, 25, 30), HAND - 8)
    shoes(p, (60, 35, 25), HAND - 8)
    return s.im, p.im


def forger():
    """The Forger (Celeste Moreau, The Forgeries' finale, 2026-11-23): a paint-splattered white artist's smock over
    a black turtleneck, a gold brush crest, two identical framed paintings side by side on the back (the real one
    and her copy), black trousers with paint drips and red shoes."""
    s, p = T(), T()
    white, black, gold = (240, 238, 230), (25, 25, 30), (215, 175, 70)
    top(s, white)
    rng = random.Random(9)
    splats = ((230, 60, 60), (60, 120, 230), (250, 210, 60), (60, 170, 90), (180, 80, 200))

    def paint(d):
        for _ in range(70):
            x, y, r = rng.randrange(W), rng.randrange(H), rng.randrange(3, 8)
            c = rng.choice(splats)
            d.ellipse([x - r, y - r, x + r, y + r], fill=c + (255,))

    overlay(s, sheet(paint), 0.8)
    fx, fy, _, _ = front()
    s.d.rectangle([fx + 44, fy, fx + 84, fy + 14], fill=black)  # the turtleneck
    cx, cy = fx + 98, fy + 34  # the brush crest
    s.d.line([(cx - 8, cy + 14), (cx + 6, cy - 8)], fill=gold, width=4)
    s.d.polygon([(cx + 4, cy - 6), (cx + 12, cy - 14), (cx + 8, cy - 4)], fill=(230, 60, 60), outline=DARK)
    bx, by, _, _ = back()
    for x0 in (bx + 14, bx + 68):  # two identical paintings
        s.d.rectangle([x0, by + 30, x0 + 46, by + 84], fill=gold, outline=DARK, width=2)
        s.d.rectangle([x0 + 6, by + 36, x0 + 40, by + 78], fill=(60, 90, 160))
        s.d.ellipse([x0 + 14, by + 44, x0 + 32, by + 62], fill=(250, 210, 60))
        s.d.polygon([(x0 + 6, by + 78), (x0 + 20, by + 62), (x0 + 40, by + 78)], fill=(70, 140, 80))
    legs(p, black, HAND - 8)
    for slots in (RIGHT, LEFT):
        x, y, w, h = slots["F"]
        for k, c in enumerate(splats[:3]):
            xx = x + 8 + k * 16
            p.d.line([(xx, y), (xx, y + 20 + k * 10)], fill=c, width=4)
            p.d.ellipse([xx - 3, y + 18 + k * 10, xx + 3, y + 24 + k * 10], fill=c)
    shoes(p, (200, 40, 40), HAND - 8)
    return s.im, p.im


def hattie():
    """Hattie the postie (The Lost Letters, 2026-11-24): a royal-blue post uniform shirt with red piping, a brown
    mail bag strap across the chest, a white envelope badge, a big red post horn on the back, navy shorts-style
    trousers with a red stripe and white trainers."""
    s, p = T(), T()
    blue, red, white = (40, 80, 190), (210, 40, 40), (245, 245, 240)
    top(s, blue)
    fx, fy, _, _ = front()
    s.d.rectangle([fx + 56, fy, fx + 72, fy + 10], fill=red)  # the collar piping
    s.d.line([(fx + 6, fy + 4), (fx + 120, fy + 110)], fill=(120, 80, 40), width=10)  # the bag strap
    s.d.rectangle([fx + 84, fy + 26, fx + 112, fy + 46], fill=white, outline=DARK)  # the envelope badge
    s.d.line([(fx + 84, fy + 26), (fx + 98, fy + 38), (fx + 112, fy + 26)], fill=DARK, width=2)
    bx, by, _, _ = back()
    cx, cy = bx + 64, by + 54  # the post horn
    s.d.arc([cx - 30, cy - 22, cx + 30, cy + 22], 200, 340, fill=(250, 200, 60), width=8)
    s.d.ellipse([cx - 8, cy - 8, cx + 8, cy + 8], outline=(250, 200, 60), width=5)
    s.d.polygon([(cx + 26, cy - 10), (cx + 44, cy - 22), (cx + 44, cy + 6)], fill=(250, 200, 60), outline=DARK)
    legs(p, (25, 35, 80), HAND - 8)
    for slots in (RIGHT, LEFT):
        x, y, w, h = slots["L"]
        p.d.rectangle([x + w // 2 - 3, y, x + w // 2 + 3, y + h], fill=red)
    shoes(p, white, HAND - 8)
    return s.im, p.im


def postmaster():
    """The Postmaster (Edgar Pell, The Lost Letters' finale, 2026-11-24): a charcoal postmaster's coat with gold
    buttons, a gold stamp crest with a crown, a red bow tie, a whirlwind of envelopes on the back, charcoal
    trousers and polished black shoes."""
    s, p = T(), T()
    char, gold, red = (55, 55, 65), (215, 175, 70), (200, 40, 40)
    top(s, char)
    fx, fy, _, _ = front()
    s.d.polygon([(fx + 52, fy + 4), (fx + 64, fy + 10), (fx + 52, fy + 16)], fill=red)  # the bow tie
    s.d.polygon([(fx + 76, fy + 4), (fx + 64, fy + 10), (fx + 76, fy + 16)], fill=red)
    for k in range(4):
        s.d.ellipse([fx + 61, fy + 24 + k * 22, fx + 67, fy + 30 + k * 22], fill=gold)
    lapels(s, shade(char, 0.75), 60, 22)
    cx, cy = fx + 96, fy + 40  # the stamp crest
    s.d.rectangle([cx - 12, cy - 14, cx + 12, cy + 14], fill=gold, outline=DARK)
    s.d.polygon([(cx - 7, cy + 4), (cx - 7, cy - 6), (cx - 3, cy - 1), (cx, cy - 8), (cx + 3, cy - 1), (cx + 7, cy - 6), (cx + 7, cy + 4)], fill=red)
    bx, by, _, _ = back()
    rng = random.Random(14)
    for k in range(9):  # the envelope whirlwind
        a = k * 0.75
        r = 12 + k * 6
        ex = bx + 64 + int(r * math.cos(a))
        ey = by + 56 + int(r * math.sin(a))
        s.d.rectangle([ex - 9, ey - 6, ex + 9, ey + 6], fill=(245, 240, 225), outline=DARK)
        s.d.line([(ex - 9, ey - 6), (ex, ey + 1), (ex + 9, ey - 6)], fill=DARK)
        if rng.random() < 0.5:
            s.d.rectangle([ex + 4, ey - 4, ex + 8, ey], fill=red)
    legs(p, char, HAND - 8)
    shoes(p, (15, 15, 18), HAND - 8)
    return s.im, p.im


def dex():
    """Dex the firefighter (The Firebug, 2026-11-24): a tan turnout coat with yellow and silver reflective
    stripes round the chest and cuffs, red braces, an ENGINE 9 badge, a big 9 in a shield on the back, tan
    trousers with the same stripes and heavy black boots."""
    s, p = T(), T()
    tan, yellow, silver = (190, 160, 100), (250, 220, 40), (215, 220, 225)
    top(s, tan)
    fx, fy, _, _ = front()
    for slots in (TORSO,):
        for k in ("F", "B", "L", "R"):
            if k in slots:
                x, y, w, h = slots[k]
                s.d.rectangle([x, y + 70, x + w, y + 86], fill=yellow)
                s.d.rectangle([x, y + 75, x + w, y + 81], fill=silver)
    s.d.rectangle([fx + 30, fy, fx + 38, fy + 70], fill=(200, 40, 40))  # the braces
    s.d.rectangle([fx + 90, fy, fx + 98, fy + 70], fill=(200, 40, 40))
    s.d.ellipse([fx + 52, fy + 22, fx + 76, fy + 46], fill=(215, 175, 70), outline=DARK)  # the badge
    s.d.text((fx + 61, fy + 28), "9", fill=DARK)
    bx, by, _, _ = back()
    s.d.polygon([(bx + 44, by + 12), (bx + 84, by + 12), (bx + 84, by + 44), (bx + 64, by + 62), (bx + 44, by + 44)], fill=(200, 40, 40), outline=DARK)
    s.d.text((bx + 60, by + 26), "9", fill=WHITE)
    legs(p, tan, HAND - 8)
    for slots in (RIGHT, LEFT):
        for k in ("F", "B", "L", "R"):
            if k in slots:
                x, y, w, h = slots[k]
                p.d.rectangle([x, y + 50, x + w, y + 62], fill=yellow)
                p.d.rectangle([x, y + 54, x + w, y + 58], fill=silver)
    shoes(p, (20, 20, 22), HAND - 8)
    return s.im, p.im


def firebug():
    """The Firebug (Cyrus Pyle, The Firebug's finale, 2026-11-24): a slick orange salesman's suit over a black
    shirt, a flame-patterned tie, a FlameStop sprinkler badge, a sprinkler head spraying over little flames on
    the back, orange trousers and shiny black shoes."""
    s, p = T(), T()
    orange, black = (235, 120, 30), (25, 25, 30)
    top(s, orange)
    fx, fy, _, _ = front()
    s.d.polygon([(fx + 44, fy), (fx + 64, fy + 64), (fx + 84, fy)], fill=black)  # the shirt
    s.d.polygon([(fx + 60, fy + 4), (fx + 68, fy + 4), (fx + 70, fy + 50), (fx + 64, fy + 58), (fx + 58, fy + 50)], fill=(250, 210, 40), outline=DARK)
    for k in range(3):  # flames on the tie
        y = fy + 14 + k * 12
        s.d.polygon([(fx + 60, y + 8), (fx + 64, y), (fx + 68, y + 8)], fill=(220, 50, 30))
    lapels(s, shade(orange, 0.8), 60, 22)
    cx, cy = fx + 98, fy + 36  # the sprinkler badge
    s.d.ellipse([cx - 9, cy - 9, cx + 9, cy + 9], fill=(60, 140, 230), outline=DARK)
    s.d.rectangle([cx - 2, cy - 6, cx + 2, cy + 4], fill=WHITE)
    bx, by, _, _ = back()
    s.d.rectangle([bx + 58, by + 14, bx + 70, by + 30], fill=(170, 175, 185), outline=DARK)  # the sprinkler head
    s.d.ellipse([bx + 50, by + 28, bx + 78, by + 38], fill=(170, 175, 185), outline=DARK)
    for k in range(7):  # the spray
        ex = bx + 34 + k * 10
        s.d.line([(bx + 64, by + 38), (ex, by + 62)], fill=(110, 180, 255), width=2)
    for k in range(4):  # the little flames it puts out
        x = bx + 30 + k * 20
        s.d.polygon([(x, by + 84), (x + 6, by + 64), (x + 12, by + 84)], fill=(240, 90, 30), outline=DARK)
        s.d.polygon([(x + 3, by + 84), (x + 6, by + 72), (x + 9, by + 84)], fill=(250, 210, 40))
    legs(p, orange, HAND - 8)
    shoes(p, (15, 15, 18), HAND - 8)
    return s.im, p.im


def suki():
    """Suki the kite maker (The Kite Festival, 2026-11-24): a sky-blue hoodie with a pink diamond kite on the
    chest trailing a bow tail, a big rainbow kite on the back, a ball of string on the pocket, yellow leggings
    and pink trainers."""
    s, p = T(), T()
    sky, pink, yellow = (120, 190, 240), (250, 120, 180), (250, 215, 60)
    top(s, sky)
    fx, fy, _, _ = front()
    cx, cy = fx + 64, fy + 34  # the chest kite
    s.d.polygon([(cx, cy - 20), (cx + 16, cy), (cx, cy + 22), (cx - 16, cy)], fill=pink, outline=DARK)
    s.d.line([(cx, cy - 20), (cx, cy + 22)], fill=DARK)
    s.d.line([(cx - 16, cy), (cx + 16, cy)], fill=DARK)
    for k in range(4):  # the bow tail
        y = cy + 26 + k * 12
        x = cx + (4 if k % 2 else -4)
        s.d.polygon([(x - 5, y - 4), (x, y), (x - 5, y + 4)], fill=yellow)
        s.d.polygon([(x + 5, y - 4), (x, y), (x + 5, y + 4)], fill=yellow)
    s.d.ellipse([fx + 92, fy + 84, fx + 108, fy + 100], fill=WHITE, outline=DARK)  # the ball of string
    bx, by, _, _ = back()
    cx, cy = bx + 64, by + 50  # the rainbow kite
    bands = ((230, 60, 60), (250, 150, 40), yellow, (80, 190, 90), (70, 120, 230), (150, 80, 200))
    for k, c in enumerate(bands):
        r = 36 - k * 6
        s.d.polygon([(cx, cy - r), (cx + r * 0.8, cy), (cx, cy + r), (cx - r * 0.8, cy)], fill=c)
    s.d.line([(cx, cy + 36), (cx + 10, cy + 60)], fill=DARK, width=2)
    legs(p, yellow, HAND - 8)
    shoes(p, pink, HAND - 8)
    return s.im, p.im


def sky_baron():
    """The Sky Baron (Hugo Drayton, The Kite Festival's finale, 2026-11-24): a navy pilot's coat with gold
    buttons and gold aviator wings, a white silk scarf, a SkyDrop parcel badge, a big gold propeller on the back,
    navy trousers with gold stripes and brown flying boots."""
    s, p = T(), T()
    navy, gold = (30, 40, 80), (215, 175, 70)
    top(s, navy)
    fx, fy, _, _ = front()
    s.d.polygon([(fx + 46, fy), (fx + 64, fy + 26), (fx + 82, fy)], fill=WHITE)  # the scarf
    s.d.polygon([(fx + 60, fy + 20), (fx + 72, fy + 20), (fx + 70, fy + 52), (fx + 62, fy + 52)], fill=WHITE, outline=DARK)
    for k in range(4):
        s.d.ellipse([fx + 40, fy + 40 + k * 20, fx + 46, fy + 46 + k * 20], fill=gold)
        s.d.ellipse([fx + 82, fy + 40 + k * 20, fx + 88, fy + 46 + k * 20], fill=gold)
    cx, cy = fx + 100, fy + 30  # the wings
    s.d.polygon([(cx - 18, cy), (cx - 4, cy - 4), (cx, cy + 2), (cx + 4, cy - 4), (cx + 18, cy), (cx, cy + 8)], fill=gold, outline=DARK)
    s.d.rectangle([fx + 14, fy + 30, fx + 30, fy + 46], fill=(190, 140, 80), outline=DARK)  # the parcel badge
    s.d.line([(fx + 22, fy + 30), (fx + 22, fy + 46)], fill=DARK)
    bx, by, _, _ = back()
    cx, cy = bx + 64, by + 50  # the propeller
    s.d.ellipse([cx - 40, cy - 9, cx + 40, cy + 9], fill=gold, outline=DARK)
    s.d.ellipse([cx - 9, cy - 34, cx + 9, cy + 34], fill=gold, outline=DARK)
    s.d.ellipse([cx - 8, cy - 8, cx + 8, cy + 8], fill=(150, 150, 160), outline=DARK)
    legs(p, navy, HAND - 8)
    for slots in (RIGHT, LEFT):
        x, y, w, h = slots["L"]
        p.d.rectangle([x + w // 2 - 3, y, x + w // 2 + 3, y + h], fill=gold)
    shoes(p, (100, 60, 30), HAND - 8)
    return s.im, p.im


def tali():
    """Ranger Tali (The Bottle Maps, 2026-11-24): a khaki ranger shirt with a green turtle-shell badge, two button
    pockets and a green neckerchief, a big sea turtle swimming on the back, khaki shorts-length trousers rolled at
    the cuff and brown boots."""
    s, p = T(), T()
    khaki, green = (190, 175, 120), (60, 140, 90)
    top(s, khaki)
    fx, fy, _, _ = front()
    s.d.polygon([(fx + 44, fy), (fx + 64, fy + 22), (fx + 84, fy)], fill=green, outline=DARK)  # the neckerchief
    for x0 in (fx + 18, fx + 84):  # the pockets
        s.d.rectangle([x0, fy + 34, x0 + 26, fy + 58], fill=shade(khaki, 0.9), outline=DARK)
        s.d.ellipse([x0 + 11, fy + 37, x0 + 15, fy + 41], fill=DARK)
    cx, cy = fx + 31, fy + 74  # the shell badge
    s.d.ellipse([cx - 10, cy - 8, cx + 10, cy + 8], fill=green, outline=DARK)
    s.d.line([(cx - 10, cy), (cx + 10, cy)], fill=DARK)
    bx, by, _, _ = back()
    cx, cy = bx + 64, by + 54  # the sea turtle
    for ox, oy in ((-30, -16), (30, -16), (-24, 20), (24, 20)):
        s.d.ellipse([cx + ox - 9, cy + oy - 6, cx + ox + 9, cy + oy + 6], fill=(120, 190, 140), outline=DARK)
    s.d.ellipse([cx - 10, cy - 44, cx + 10, cy - 26], fill=(120, 190, 140), outline=DARK)
    s.d.ellipse([cx - 28, cy - 30, cx + 28, cy + 30], fill=(80, 150, 100), outline=DARK, width=2)
    for k in range(3):
        s.d.ellipse([cx - 8 + (k - 1) * 14, cy - 8, cx + 8 + (k - 1) * 14, cy + 8], outline=(50, 110, 70), width=2)
    legs(p, khaki, HAND - 8)
    shoes(p, (110, 70, 40), HAND - 8)
    return s.im, p.im


def goldtooth():
    """Captain Goldtooth (Fenwick Crabb, The Bottle Maps' finale, 2026-11-24): a red pirate captain's coat with
    gold braid and buttons, a white ruffled shirt, a skull-and-coins crest, a black sash, a treasure map with a red
    X on the back, black trousers and tall black boots with gold buckles."""
    s, p = T(), T()
    red, gold = (170, 30, 35), (215, 175, 70)
    top(s, red)
    fx, fy, _, _ = front()
    s.d.rectangle([fx + 48, fy, fx + 80, fy + 80], fill=(245, 242, 232))  # the shirt
    for k in range(5):  # the ruffles
        s.d.arc([fx + 54, fy + 4 + k * 12, fx + 74, fy + 16 + k * 12], 0, 180, fill=DARK)
    s.d.rectangle([fx, fy + 84, fx + 128, fy + 96], fill=(25, 25, 30))  # the sash
    for x0 in (fx + 44, fx + 82):  # the gold braid
        s.d.line([(x0, fy), (x0, fy + 126)], fill=gold, width=4)
    for k in range(4):
        s.d.ellipse([fx + 34, fy + 14 + k * 18, fx + 40, fy + 20 + k * 18], fill=gold)
        s.d.ellipse([fx + 88, fy + 14 + k * 18, fx + 94, fy + 20 + k * 18], fill=gold)
    cx, cy = fx + 20, fy + 40  # the crest
    s.d.ellipse([cx - 8, cy - 9, cx + 8, cy + 5], fill=(245, 242, 232), outline=DARK)
    s.d.ellipse([cx - 5, cy - 4, cx - 1, cy], fill=DARK)
    s.d.ellipse([cx + 1, cy - 4, cx + 5, cy], fill=DARK)
    for k in range(3):
        s.d.ellipse([cx - 9 + k * 6, cy + 7, cx - 3 + k * 6, cy + 13], fill=gold, outline=DARK)
    bx, by, _, _ = back()
    s.d.polygon([(bx + 22, by + 18), (bx + 106, by + 14), (bx + 102, by + 88), (bx + 26, by + 92)], fill=(230, 205, 150), outline=DARK)
    for k in range(5):  # the dotted route
        s.d.ellipse([bx + 36 + k * 11, by + 70 - k * 8, bx + 40 + k * 11, by + 74 - k * 8], fill=(120, 80, 40))
    s.d.line([(bx + 88, by + 30), (bx + 100, by + 42)], fill=(210, 30, 30), width=4)  # the X
    s.d.line([(bx + 100, by + 30), (bx + 88, by + 42)], fill=(210, 30, 30), width=4)
    s.d.ellipse([bx + 30, by + 24, bx + 46, by + 40], outline=(90, 70, 50), width=2)  # a compass rose
    legs(p, (25, 25, 30), HAND - 8)
    shoes(p, (15, 15, 18), HAND - 8)
    for slots in (RIGHT, LEFT):
        x, y, w, h = slots["F"]
        p.d.rectangle([x + w // 2 - 7, y + h - 22, x + w // 2 + 7, y + h - 14], fill=gold, outline=DARK)
    return s.im, p.im


def hank():
    """Hank the ride man (The County Fair, 2026-11-24): a red-and-white striped carnival waistcoat over a cream
    shirt, a roll of yellow ride tickets on the belt, a wrench in the breast pocket, a big Ferris wheel on the
    back, denim trousers and brown work boots."""
    s, p = T(), T()
    cream, red = (245, 235, 210), (210, 40, 45)
    top(s, cream)
    fx, fy, _, _ = front()
    for x0 in (fx, fx + 80):  # the waistcoat's two halves, striped
        for k in range(0, 48, 12):
            s.d.rectangle([x0 + k, fy, x0 + k + 6, fy + 102], fill=red)
        s.d.rectangle([x0, fy, x0 + 48, fy + 102], outline=DARK)
    s.d.rectangle([fx + 92, fy + 24, fx + 104, fy + 30], fill=(170, 175, 185), outline=DARK)  # the wrench
    s.d.rectangle([fx + 96, fy + 16, fx + 100, fy + 40], fill=(170, 175, 185), outline=DARK)
    s.d.rectangle([fx + 14, fy + 80, fx + 34, fy + 98], fill=(250, 215, 60), outline=DARK)  # the tickets
    bx, by, _, _ = back()
    cx, cy = bx + 64, by + 52  # the Ferris wheel
    s.d.ellipse([cx - 34, cy - 34, cx + 34, cy + 34], outline=(70, 120, 230), width=4)
    for k in range(8):
        a = k * math.pi / 4
        ex, ey = cx + 34 * math.cos(a), cy + 34 * math.sin(a)
        s.d.line([(cx, cy), (ex, ey)], fill=(70, 120, 230), width=2)
        s.d.rectangle([ex - 5, ey - 4, ex + 5, ey + 4], fill=(red, (250, 215, 60))[k % 2], outline=DARK)
    s.d.polygon([(cx - 20, cy + 64), (cx, cy), (cx + 20, cy + 64)], outline=(90, 90, 100))
    legs(p, (60, 90, 150), HAND - 8)
    shoes(p, (110, 70, 40), HAND - 8)
    return s.im, p.im


def oriel():
    """Madame Oriel (The County Fair's finale, 2026-11-24): a violet fortune teller's robe scattered with gold stars
    and moons, a gold sash, a crystal ball crest, a big eye in a gold crescent moon on the back, deep purple
    skirts and gold slippers."""
    s, p = T(), T()
    violet, gold = (100, 45, 140), (215, 175, 70)
    top(s, violet)
    rng = random.Random(21)

    def stars(d):
        for _ in range(26):
            x, y = rng.randrange(W), rng.randrange(H)
            d.polygon([(x, y - 5), (x + 2, y - 1), (x + 6, y), (x + 2, y + 1), (x, y + 5), (x - 2, y + 1), (x - 6, y), (x - 2, y - 1)], fill=gold + (255,))

    overlay(s, sheet(stars), 0.9)
    fx, fy, _, _ = front()
    s.d.polygon([(fx, fy + 20), (fx + 128, fy + 90), (fx + 128, fy + 104), (fx, fy + 34)], fill=gold)  # the sash
    cx, cy = fx + 64, fy + 30  # the crystal ball crest
    s.d.ellipse([cx - 12, cy - 12, cx + 12, cy + 12], fill=(180, 220, 255), outline=DARK, width=2)
    s.d.ellipse([cx - 7, cy - 8, cx - 1, cy - 2], fill=WHITE)
    s.d.rectangle([cx - 10, cy + 10, cx + 10, cy + 16], fill=gold, outline=DARK)
    bx, by, _, _ = back()
    cx, cy = bx + 64, by + 50  # a big eye inside a crescent moon
    s.d.ellipse([cx - 40, cy - 40, cx + 40, cy + 40], fill=gold, outline=DARK)
    s.d.ellipse([cx - 28, cy - 46, cx + 52, cy + 34], fill=violet)
    s.d.ellipse([cx - 22, cy - 6, cx + 22, cy + 18], fill=WHITE, outline=DARK, width=2)
    s.d.ellipse([cx - 9, cy - 3, cx + 9, cy + 15], fill=(140, 60, 200), outline=DARK)
    s.d.ellipse([cx - 4, cy + 2, cx + 4, cy + 10], fill=DARK)
    legs(p, (60, 25, 90), HAND - 8)
    shoes(p, gold, HAND - 8)
    return s.im, p.im


def wes():
    """Wes the new kid (The Hollow Ghost, 2026-11-24): a sky-blue tee with a torch beam crest, an orange
    question mark on the back, a moving-day box sticker, denim shorts over white socks and red sneakers."""
    s, p = T(), T()
    sky, orange = (110, 180, 240), (245, 140, 40)
    top(s, sky)
    fx, fy, _, _ = front()
    cx, cy = fx + 40, fy + 40  # the torch and its beam
    s.d.polygon([(cx + 10, cy - 6), (cx + 80, cy - 26), (cx + 80, cy + 26), (cx + 10, cy + 6)], fill=(255, 240, 150))
    s.d.rectangle([cx - 22, cy - 7, cx + 10, cy + 7], fill=(60, 60, 70), outline=DARK)
    s.d.rectangle([fx + 84, fy + 80, fx + 108, fy + 98], fill=(200, 160, 100), outline=DARK)  # the box sticker
    s.d.line([(fx + 84, fy + 86), (fx + 108, fy + 86)], fill=(150, 110, 60), width=2)
    bx, by, _, _ = back()
    cx, cy = bx + 64, by + 44  # the question mark
    s.d.arc([cx - 24, cy - 30, cx + 24, cy + 14], 180, 90, fill=orange, width=10)
    s.d.rectangle([cx - 5, cy + 12, cx + 5, cy + 30], fill=orange)
    s.d.ellipse([cx - 7, cy + 38, cx + 7, cy + 52], fill=orange)
    legs(p, (70, 100, 160), HAND - 30)
    p.limbs((245, 245, 245), HAND - 30, HAND - 8)  # the white socks
    shoes(p, (210, 40, 45), HAND - 8)
    return s.im, p.im


def hollow_ghost():
    """The Hollow Ghost (The Hollow Ghost's finale, 2026-11-24): Basil Grimsby's ragged grey ghost sheet over a
    black suit, its torn hem in tatters, glowing green eye holes on the chest, a ring of old keys on a chain
    across the back, black trousers and muddy boots."""
    s, p = T(), T()
    sheet_c, black, green = (200, 205, 210), (30, 30, 35), (120, 255, 150)
    top(s, sheet_c)
    rng = random.Random(52)

    def tatters(d):
        for _ in range(30):
            x, y = rng.randrange(W), rng.randrange(H)
            d.line([(x, y), (x + rng.randrange(-4, 5), y + rng.randrange(6, 14))], fill=(150, 155, 165, 255), width=2)

    overlay(s, sheet(tatters), 0.8)
    fx, fy, _, _ = front()
    for k in range(8):  # the torn hem shows the black suit under it
        x = fx + k * 16
        s.d.polygon([(x, fy + 128), (x + 8, fy + 96 + (k % 3) * 8), (x + 16, fy + 128)], fill=black)
    for ex in (fx + 40, fx + 88):  # the eye holes
        s.d.ellipse([ex - 12, fy + 22, ex + 12, fy + 48], fill=green, outline=DARK, width=2)
        s.d.ellipse([ex - 5, fy + 30, ex + 5, fy + 40], fill=(230, 255, 235))
    s.d.ellipse([fx + 54, fy + 60, fx + 74, fy + 84], fill=black)  # the wailing mouth
    bx, by, _, _ = back()
    s.d.line([(bx + 8, by + 20), (bx + 120, by + 90)], fill=(110, 110, 120), width=4)  # the chain
    for k in range(6):  # the old keys hanging off it
        x, y = bx + 18 + k * 18, by + 26 + k * 12
        s.d.ellipse([x - 6, y, x + 6, y + 12], outline=(200, 170, 70), width=3)
        s.d.rectangle([x - 2, y + 12, x + 2, y + 30], fill=(200, 170, 70))
        s.d.rectangle([x + 2, y + 24, x + 7, y + 28], fill=(200, 170, 70))
    legs(p, black, HAND - 8)
    shoes(p, (80, 60, 40), HAND - 8)
    return s.im, p.im


def ozzie():
    """Ozzie the rock hound (The Crystal Vein, 2026-11-24): an olive work shirt under an orange hi-vis vest, a
    rock hammer and a hand lens on the vest, a glowing teal crystal on the back, khaki trousers with knee pads
    and brown work boots."""
    s, p = T(), T()
    olive, orange = (110, 120, 70), (245, 140, 40)
    top(s, olive)
    fx, fy, _, _ = front()
    for x0 in (fx, fx + 84):  # the vest's two halves with their silver stripes
        s.d.rectangle([x0, fy, x0 + 44, fy + 110], fill=orange, outline=DARK)
        s.d.rectangle([x0, fy + 70, x0 + 44, fy + 78], fill=(220, 225, 230))
    s.d.rectangle([fx + 16, fy + 20, fx + 20, fy + 52], fill=(120, 80, 45), outline=DARK)  # the rock hammer
    s.d.rectangle([fx + 8, fy + 16, fx + 30, fy + 24], fill=(150, 155, 165), outline=DARK)
    s.d.ellipse([fx + 92, fy + 18, fx + 108, fy + 34], fill=(200, 230, 255), outline=DARK, width=3)  # the lens
    bx, by, _, _ = back()
    cx, cy = bx + 64, by + 52  # the glowing crystal
    s.d.ellipse([cx - 40, cy - 40, cx + 40, cy + 40], fill=(70, 150, 140))
    s.d.polygon([(cx, cy - 34), (cx + 16, cy - 8), (cx + 10, cy + 30), (cx - 10, cy + 30), (cx - 16, cy - 8)], fill=(120, 240, 225), outline=DARK)
    s.d.line([(cx, cy - 34), (cx, cy + 30)], fill=(200, 255, 250), width=2)
    legs(p, (180, 160, 110), HAND - 8)
    p.limbs((60, 60, 65), HAND - 70, HAND - 50)  # the knee pads
    shoes(p, (110, 70, 40), HAND - 8)
    return s.im, p.im


def facet():
    """Lady Facet (The Crystal Vein's finale, 2026-11-24): a teal gown cut like a gem, white facet lines over it,
    a silver collar of small stones, a jeweler's loupe on a chain, a big cut gem on the back, silver skirts
    and white heels."""
    s, p = T(), T()
    teal, silver = (40, 160, 170), (215, 220, 230)
    top(s, teal)

    def facets(d):
        for k in range(-H, W, 22):
            d.line([(k, 0), (k + H, H)], fill=(170, 240, 240, 255), width=1)
            d.line([(k + H, 0), (k, H)], fill=(170, 240, 240, 255), width=1)

    overlay(s, sheet(facets), 0.5)
    fx, fy, _, _ = front()
    for k in range(9):  # the collar of stones
        x = fx + 16 + k * 12
        s.d.polygon([(x, fy + 4), (x + 5, fy + 10), (x, fy + 16), (x - 5, fy + 10)], fill=silver, outline=DARK)
    s.d.line([(fx + 96, fy + 16), (fx + 100, fy + 50)], fill=silver, width=2)  # the loupe on its chain
    s.d.ellipse([fx + 92, fy + 48, fx + 110, fy + 66], fill=(30, 30, 35), outline=silver, width=3)
    bx, by, _, _ = back()
    cx, cy = bx + 64, by + 50  # the big cut gem
    s.d.polygon([(cx - 36, cy - 14), (cx - 20, cy - 34), (cx + 20, cy - 34), (cx + 36, cy - 14), (cx, cy + 40)], fill=(120, 240, 240), outline=DARK)
    s.d.line([(cx - 36, cy - 14), (cx + 36, cy - 14)], fill=DARK, width=2)
    for a, b in (((cx - 20, cy - 34), (cx - 10, cy - 14)), ((cx + 20, cy - 34), (cx + 10, cy - 14)), ((cx - 10, cy - 14), (cx, cy + 40)), ((cx + 10, cy - 14), (cx, cy + 40))):
        s.d.line([a, b], fill=DARK, width=2)
    legs(p, (190, 200, 210), HAND - 8)
    shoes(p, (245, 245, 245), HAND - 8)
    return s.im, p.im


def ana():
    """Doc Ana the whale watcher (The Whale Song, 2026-11-24): a sky-blue wetsuit top with white side panels, a
    headphone set and a sonar screen clipped on the chest, a white whale tail on the back, navy wetsuit legs and
    orange fins for shoes."""
    s, p = T(), T()
    sky, navy = (90, 160, 220), (30, 50, 90)
    top(s, sky)
    fx, fy, _, _ = front()
    s.d.rectangle([fx, fy, fx + 14, fy + 102], fill=WHITE)  # the side panels
    s.d.rectangle([fx + 114, fy, fx + 128, fy + 102], fill=WHITE)
    s.d.arc([fx + 36, fy - 10, fx + 92, fy + 30], 0, 180, fill=DARK, width=5)  # the headphones round the neck
    s.d.ellipse([fx + 30, fy + 10, fx + 44, fy + 26], fill=DARK)
    s.d.ellipse([fx + 84, fy + 10, fx + 98, fy + 26], fill=DARK)
    s.d.rectangle([fx + 44, fy + 48, fx + 84, fy + 78], fill=(20, 40, 30), outline=DARK, width=2)  # the sonar
    for r in (6, 12, 18):
        s.d.arc([fx + 64 - r, fy + 74 - r, fx + 64 + r, fy + 74 + r], 200, 340, fill=(90, 255, 140), width=1)
    bx, by, _, _ = back()
    cx, cy = bx + 64, by + 56  # the whale tail
    s.d.polygon([(cx, cy + 30), (cx - 6, cy), (cx - 40, cy - 20), (cx - 20, cy - 6), (cx, cy - 12), (cx + 20, cy - 6), (cx + 40, cy - 20), (cx + 6, cy)], fill=WHITE, outline=DARK)
    legs(p, navy, HAND - 8)
    shoes(p, (245, 140, 40), HAND - 8)
    return s.im, p.im


def barnacle():
    """The Barnacle Baron (The Whale Song's finale, 2026-11-24): a sea-green ringmaster's tailcoat crusted with
    barnacles, gold buttons and a gold anchor crest, a cream waistcoat, a big rope net over the back, cream
    trousers and black boots."""
    s, p = T(), T()
    green, gold = (40, 110, 90), (220, 180, 80)
    top(s, green)
    rng = random.Random(54)

    def crust(d):
        for _ in range(34):
            x, y = rng.randrange(W), rng.randrange(H)
            r = rng.randrange(3, 6)
            d.ellipse([x - r, y - r, x + r, y + r], fill=(215, 210, 190, 255), outline=(90, 90, 80, 255))
            d.ellipse([x - 1, y - 1, x + 1, y + 1], fill=(60, 60, 55, 255))

    overlay(s, sheet(crust), 0.9)
    fx, fy, _, _ = front()
    s.d.rectangle([fx + 40, fy, fx + 88, fy + 102], fill=(240, 230, 200), outline=DARK)  # the waistcoat
    for k in range(4):
        s.d.ellipse([fx + 58, fy + 16 + k * 22, fx + 70, fy + 28 + k * 22], fill=gold, outline=DARK)
    cx, cy = fx + 20, fy + 30  # the anchor crest
    s.d.rectangle([cx - 2, cy - 12, cx + 2, cy + 12], fill=gold)
    s.d.rectangle([cx - 8, cy - 8, cx + 8, cy - 5], fill=gold)
    s.d.arc([cx - 10, cy, cx + 10, cy + 16], 0, 180, fill=gold, width=3)
    bx, by, _, _ = back()
    x0, y0, x1, y1 = bx + 14, by + 12, bx + 114, by + 92  # the rope net, a diamond mesh inside a rope frame
    for k in range(-80, 101, 16):
        s.d.line([(max(x0, x0 + k), y0 + max(0, -k)), (min(x1, x0 + k + 80), y0 + min(80, x1 - x0 - k))], fill=(200, 170, 110), width=2)
        s.d.line([(max(x0, x0 + k), y1 - max(0, -k)), (min(x1, x0 + k + 80), y1 - min(80, x1 - x0 - k))], fill=(200, 170, 110), width=2)
    s.d.rectangle([x0, y0, x1, y1], outline=(170, 130, 70), width=4)
    legs(p, (230, 230, 220), HAND - 8)
    shoes(p, (25, 25, 30), HAND - 8)
    return s.im, p.im


def benji():
    """Benji the projectionist (The Lost Reel, 2026-11-24): a red cinema usher's jacket with gold piping and buttons,
    a STAFF name badge, a film strip down one side, a gold star and spotlight beams on the back, black trousers
    and white sneakers."""
    s, p = T(), T()
    red, gold = (190, 35, 45), (225, 185, 80)
    top(s, red)
    fx, fy, _, _ = front()
    s.d.line([(fx + 64, fy), (fx + 64, fy + 102)], fill=gold, width=3)  # the piping
    for k in range(4):
        s.d.ellipse([fx + 70, fy + 14 + k * 22, fx + 80, fy + 24 + k * 22], fill=gold, outline=DARK)
    s.d.rectangle([fx + 84, fy + 16, fx + 116, fy + 28], fill=WHITE, outline=DARK)  # the name badge
    s.d.rectangle([fx + 6, fy, fx + 26, fy + 100], fill=(30, 30, 35))  # the film strip
    for k in range(0, 90, 10):
        s.d.rectangle([fx + 8, fy + k + 2, fx + 11, fy + k + 6], fill=WHITE)
        s.d.rectangle([fx + 21, fy + k + 2, fx + 24, fy + k + 6], fill=WHITE)
    bx, by, _, _ = back()
    cx, cy = bx + 64, by + 54  # the star and its spotlight beams
    for a in (-0.5, 0.5):
        s.d.polygon([(cx, cy + 40), (cx + 70 * math.sin(a) - 10, cy - 40), (cx + 70 * math.sin(a) + 10, cy - 40)], fill=(240, 120, 110))
    pts = [(cx + (22 if k % 2 == 0 else 9) * math.sin(k * math.pi / 5), cy - (22 if k % 2 == 0 else 9) * math.cos(k * math.pi / 5)) for k in range(10)]
    s.d.polygon(pts, fill=gold, outline=DARK)
    legs(p, (25, 25, 30), HAND - 8)
    shoes(p, (245, 245, 245), HAND - 8)
    return s.im, p.im


def critic():
    """The Critic (The Lost Reel's finale, 2026-11-24): Sterling Crowe's black velvet dinner jacket with satin
    lapels, a red cravat, a press pass and a film reel crest, a giant red thumbs-down on the back, black
    trousers and shiny black shoes."""
    s, p = T(), T()
    black, red = (30, 25, 35), (200, 40, 50)
    top(s, black)
    fx, fy, _, _ = front()
    s.d.polygon([(fx + 40, fy), (fx + 64, fy + 60), (fx + 88, fy)], fill=(240, 235, 225))  # the shirt front
    s.d.polygon([(fx + 30, fy), (fx + 58, fy + 66), (fx + 50, fy + 66), (fx + 24, fy)], fill=(70, 60, 80))  # lapels
    s.d.polygon([(fx + 98, fy), (fx + 70, fy + 66), (fx + 78, fy + 66), (fx + 104, fy)], fill=(70, 60, 80))
    s.d.polygon([(fx + 54, fy + 4), (fx + 74, fy + 4), (fx + 68, fy + 30), (fx + 60, fy + 30)], fill=red, outline=DARK)  # the cravat
    s.d.rectangle([fx + 92, fy + 64, fx + 118, fy + 84], fill=WHITE, outline=DARK)  # the press pass
    s.d.rectangle([fx + 96, fy + 68, fx + 114, fy + 72], fill=red)
    cx, cy = fx + 22, fy + 80  # the film reel crest
    s.d.ellipse([cx - 12, cy - 12, cx + 12, cy + 12], fill=(170, 175, 185), outline=DARK)
    for k in range(5):
        a = k * 2 * math.pi / 5
        s.d.ellipse([cx + 7 * math.cos(a) - 3, cy + 7 * math.sin(a) - 3, cx + 7 * math.cos(a) + 3, cy + 7 * math.sin(a) + 3], fill=DARK)
    bx, by, _, _ = back()
    cx, cy = bx + 64, by + 46  # the thumbs-down
    s.d.rounded_rectangle([cx - 26, cy - 30, cx + 18, cy + 10], 8, fill=red, outline=DARK, width=2)
    s.d.rounded_rectangle([cx - 8, cy + 6, cx + 6, cy + 44], 6, fill=red, outline=DARK, width=2)
    for k in range(3):  # the curled fingers
        s.d.line([(cx - 14 + k * 11, cy - 30), (cx - 14 + k * 11, cy + 6)], fill=DARK, width=2)
    legs(p, black, HAND - 8)
    shoes(p, (10, 10, 12), HAND - 8)
    return s.im, p.im


def kai():
    """Kai the sand sculptor (The Sandcastle Contest, 2026-11-24): an orange-and-white striped tank over a sky
    tee, a little spade and a bucket on the front, a sandcastle with a flag on the back, denim shorts and
    sneakers."""
    s, p = T(), T()
    sky, orange = (110, 200, 245), (250, 150, 50)
    top(s, sky)
    fx, fy, _, _ = front()
    for k in range(0, 102, 14):  # the striped tank
        s.d.rectangle([fx + 16, fy + k, fx + 112, fy + k + 7], fill=orange)
    s.d.rectangle([fx + 16, fy, fx + 112, fy + 102], outline=DARK)
    s.d.polygon([(fx + 70, fy + 60), (fx + 96, fy + 60), (fx + 92, fy + 88), (fx + 74, fy + 88)], fill=(230, 60, 60), outline=DARK)  # bucket
    s.d.rectangle([fx + 36, fy + 40, fx + 40, fy + 70], fill=(120, 80, 45))  # the spade
    s.d.polygon([(fx + 30, fy + 70), (fx + 46, fy + 70), (fx + 38, fy + 86)], fill=(180, 185, 195), outline=DARK)
    bx, by, _, _ = back()
    sand = (230, 200, 130)
    s.d.rectangle([bx + 24, by + 60, bx + 104, by + 96], fill=sand, outline=DARK)  # the sandcastle
    for x in (bx + 24, bx + 54, bx + 84):
        s.d.rectangle([x, by + 40, x + 20, by + 60], fill=sand, outline=DARK)
        for t in range(3):
            s.d.rectangle([x + t * 8, by + 34, x + t * 8 + 4, by + 40], fill=sand, outline=DARK)
    s.d.rectangle([bx + 56, by + 76, bx + 72, by + 96], fill=(150, 110, 60))
    s.d.line([(bx + 64, by + 40), (bx + 64, by + 16)], fill=DARK, width=2)  # the flag
    s.d.polygon([(bx + 64, by + 16), (bx + 82, by + 22), (bx + 64, by + 28)], fill=(230, 60, 60))
    legs(p, (70, 110, 170), HAND - 30)
    p.limbs((190, 140, 100), HAND - 30, HAND - 8)
    shoes(p, (250, 150, 50), HAND - 8)
    return s.im, p.im


def gritt():
    """Sir Sandford Gritt (The Sandcastle Contest's finale, 2026-11-24): a sand-colored blazer with gold trim, a
    gold trophy crest and a row of blue champion's ribbons, a giant castle tower with a crown on the back,
    white trousers and tan deck shoes."""
    s, p = T(), T()
    sand, gold = (200, 170, 110), (230, 190, 70)
    top(s, sand)
    fx, fy, _, _ = front()
    s.d.polygon([(fx + 44, fy), (fx + 64, fy + 50), (fx + 84, fy)], fill=WHITE)  # the shirt front
    s.d.line([(fx + 44, fy), (fx + 64, fy + 50), (fx + 84, fy)], fill=gold, width=3)
    cx, cy = fx + 22, fy + 26  # the trophy crest
    s.d.rectangle([cx - 10, cy - 10, cx + 10, cy + 4], fill=gold, outline=DARK)
    s.d.rectangle([cx - 3, cy + 4, cx + 3, cy + 12], fill=gold)
    s.d.rectangle([cx - 8, cy + 12, cx + 8, cy + 16], fill=gold, outline=DARK)
    for k in range(4):  # the ribbons
        x = fx + 88 + k * 9
        s.d.ellipse([x - 4, fy + 20, x + 4, fy + 28], fill=(40, 110, 220), outline=DARK)
        s.d.polygon([(x - 3, fy + 28), (x + 3, fy + 28), (x + 4, fy + 42), (x, fy + 38), (x - 4, fy + 42)], fill=(40, 110, 220))
    bx, by, _, _ = back()
    s.d.rectangle([bx + 42, by + 36, bx + 86, by + 98], fill=(230, 205, 140), outline=DARK)  # the tower
    for t in range(4):
        s.d.rectangle([bx + 42 + t * 12, by + 28, bx + 50 + t * 12, by + 36], fill=(230, 205, 140), outline=DARK)
    s.d.polygon([(bx + 48, by + 22), (bx + 52, by + 8), (bx + 58, by + 16), (bx + 64, by + 4), (bx + 70, by + 16), (bx + 76, by + 8), (bx + 80, by + 22)], fill=gold, outline=DARK)
    s.d.rectangle([bx + 58, by + 74, bx + 70, by + 98], fill=(150, 110, 60))
    legs(p, (240, 240, 235), HAND - 8)
    shoes(p, (180, 140, 90), HAND - 8)
    return s.im, p.im


def abe():
    """Old Abe the beekeeper (The Honey Heist, 2026-11-25): a white beekeeper's jacket with olive patch pockets, a
    smoker can and a honey dipper on the front, a big honeycomb with a bee on the back, olive work trousers and
    tall boots."""
    s, p = T(), T()
    white, olive, honey = (240, 238, 228), (110, 120, 70), (240, 180, 40)
    top(s, white)
    fx, fy, _, _ = front()
    for x0 in (fx + 10, fx + 80):  # the patch pockets
        s.d.rectangle([x0, fy + 60, x0 + 38, fy + 92], fill=olive, outline=DARK)
    s.d.line([(fx + 64, fy), (fx + 64, fy + 102)], fill=(180, 178, 170), width=2)  # the zip
    s.d.rectangle([fx + 16, fy + 18, fx + 36, fy + 46], fill=(170, 175, 185), outline=DARK)  # the smoker
    s.d.polygon([(fx + 18, fy + 18), (fx + 26, fy + 8), (fx + 34, fy + 18)], fill=(130, 135, 145), outline=DARK)
    s.d.line([(fx + 98, fy + 14), (fx + 98, fy + 44)], fill=(150, 100, 50), width=3)  # the honey dipper
    for k in range(3):
        s.d.ellipse([fx + 92, fy + 40 + k * 5, fx + 104, fy + 46 + k * 5], fill=honey, outline=DARK)
    bx, by, _, _ = back()
    for r in range(3):  # the honeycomb
        for c in range(4 - r % 2):
            cx = bx + 30 + c * 22 + (11 if r % 2 else 0)
            cy = by + 30 + r * 19
            pts = [(cx + 11 * math.cos(a * math.pi / 3 + math.pi / 6), cy + 11 * math.sin(a * math.pi / 3 + math.pi / 6)) for a in range(6)]
            s.d.polygon(pts, fill=honey, outline=(150, 100, 20))
    bxx, byy = bx + 64, by + 92  # the bee
    s.d.ellipse([bxx - 12, byy - 7, bxx + 12, byy + 7], fill=honey, outline=DARK)
    for k in (-4, 4):
        s.d.line([(bxx + k, byy - 7), (bxx + k, byy + 7)], fill=DARK, width=3)
    s.d.ellipse([bxx - 8, byy - 16, bxx + 2, byy - 6], fill=(220, 240, 255), outline=DARK)
    legs(p, olive, HAND - 8)
    p.limbs((60, 50, 40), HAND - 40, HAND - 8)  # the tall boots
    shoes(p, (60, 50, 40), HAND - 8)
    return s.im, p.im


def buzz():
    """Baroness Buzz (The Honey Heist's finale, 2026-11-25): a yellow-and-black striped ball gown bodice, a white
    honeycomb collar, a gold crown crest with a BuzzCo B, clear bee wings over the back, black skirts and gold
    heels."""
    s, p = T(), T()
    yellow, black, gold = (245, 200, 50), (30, 30, 30), (215, 175, 70)
    top(s, yellow)
    fx, fy, _, _ = front()
    for k in range(18, 92, 20):  # the stripes
        s.d.rectangle([fx, fy + k, fx + 128, fy + k + 10], fill=black)
    for k in range(6):  # the honeycomb collar
        cx = fx + 24 + k * 16
        pts = [(cx + 7 * math.cos(a * math.pi / 3), fy + 8 + 7 * math.sin(a * math.pi / 3)) for a in range(6)]
        s.d.polygon(pts, fill=WHITE, outline=DARK)
    cx, cy = fx + 64, fy + 44  # the crown crest
    s.d.polygon([(cx - 14, cy + 8), (cx - 14, cy - 6), (cx - 7, cy + 1), (cx, cy - 10), (cx + 7, cy + 1), (cx + 14, cy - 6), (cx + 14, cy + 8)], fill=gold, outline=DARK)
    bx, by, _, _ = back()
    for k in range(18, 92, 20):
        s.d.rectangle([bx, by + k, bx + 128, by + k + 10], fill=black)
    for side in (-1, 1):  # the wings
        x = bx + 64 + side * 30
        s.d.ellipse([x - 26, by + 10, x + 26, by + 58], fill=(215, 235, 250), outline=DARK, width=2)
        s.d.ellipse([x - 20, by + 52, x + 20, by + 88], fill=(215, 235, 250), outline=DARK, width=2)
    legs(p, black, HAND - 8)
    shoes(p, gold, HAND - 8)
    return s.im, p.im


def theo():
    """Theo the inventor (The Science Fair, 2026-11-26): a blue club hoodie with a gold atom crest, a pencil and a
    screwdriver in the pocket, a rain cloud with a lightning bolt on the back, khaki trousers and sneakers."""
    s, p = T(), T()
    blue, gold = (50, 110, 210), (240, 190, 60)
    top(s, blue)
    fx, fy, _, _ = front()
    s.d.rectangle([fx + 34, fy + 66, fx + 94, fy + 96], fill=(40, 90, 180), outline=DARK)  # the pocket
    s.d.rectangle([fx + 44, fy + 56, fx + 48, fy + 74], fill=(250, 210, 60), outline=DARK)  # the pencil
    s.d.rectangle([fx + 78, fy + 58, fx + 82, fy + 74], fill=(230, 60, 60), outline=DARK)  # the screwdriver
    cx, cy = fx + 64, fy + 30  # the atom crest
    for a in (0, 60, 120):
        e = Image.new("RGBA", (40, 40), (0, 0, 0, 0))
        ImageDraw.Draw(e).ellipse([2, 13, 38, 27], outline=gold + (255,), width=2)
        e = e.rotate(a, resample=Image.BICUBIC)
        s.im.paste(e, (cx - 20, cy - 20), e)
    s.d.ellipse([cx - 4, cy - 4, cx + 4, cy + 4], fill=gold)
    bx, by, _, _ = back()
    cx, cy = bx + 64, by + 36  # the rain cloud and its bolt
    for ox, oy, r in ((-20, 4, 16), (0, -6, 20), (20, 4, 16)):
        s.d.ellipse([cx + ox - r, cy + oy - r, cx + ox + r, cy + oy + r], fill=(235, 240, 250))
    s.d.polygon([(cx + 2, cy + 18), (cx - 10, cy + 42), (cx, cy + 40), (cx - 6, cy + 62), (cx + 12, cy + 34), (cx + 2, cy + 36)], fill=gold, outline=DARK)
    legs(p, (190, 170, 120), HAND - 8)
    shoes(p, (240, 240, 240), HAND - 8)
    return s.im, p.im


def dazzle():
    """Doctor Dazzle (The Science Fair's finale, 2026-11-26): a sparkling purple lab coat over a white shirt, a
    gold bow tie and star badge, goggles on a strap, a giant glowing light bulb on the back, purple trousers and
    gold shoes."""
    s, p = T(), T()
    purple, gold = (110, 60, 170), (240, 200, 70)
    top(s, purple)
    rng = random.Random(58)

    def sparkle(d):
        for _ in range(40):
            x, y = rng.randrange(W), rng.randrange(H)
            d.line([(x - 3, y), (x + 3, y)], fill=(240, 220, 255, 255))
            d.line([(x, y - 3), (x, y + 3)], fill=(240, 220, 255, 255))

    overlay(s, sheet(sparkle), 0.9)
    fx, fy, _, _ = front()
    s.d.polygon([(fx + 44, fy), (fx + 64, fy + 60), (fx + 84, fy)], fill=WHITE)  # the shirt
    s.d.polygon([(fx + 52, fy + 4), (fx + 64, fy + 10), (fx + 76, fy + 4), (fx + 76, fy + 18), (fx + 64, fy + 12), (fx + 52, fy + 18)], fill=gold, outline=DARK)  # bow tie
    cx, cy = fx + 102, fy + 30  # the star badge
    pts = [(cx + (11 if k % 2 == 0 else 5) * math.sin(k * math.pi / 5), cy - (11 if k % 2 == 0 else 5) * math.cos(k * math.pi / 5)) for k in range(10)]
    s.d.polygon(pts, fill=gold, outline=DARK)
    for gx in (fx + 18, fx + 34):  # the goggles hanging at the hip
        s.d.ellipse([gx - 7, fy + 72, gx + 7, fy + 86], fill=(140, 220, 255), outline=DARK, width=2)
    bx, by, _, _ = back()
    cx, cy = bx + 64, by + 42  # the light bulb
    s.d.ellipse([cx - 40, cy - 40, cx + 40, cy + 40], fill=(255, 240, 170))
    s.d.ellipse([cx - 24, cy - 28, cx + 24, cy + 20], fill=(255, 230, 90), outline=DARK, width=2)
    s.d.rectangle([cx - 12, cy + 18, cx + 12, cy + 38], fill=(170, 175, 185), outline=DARK)
    for k in range(3):
        s.d.line([(cx - 12, cy + 23 + k * 6), (cx + 12, cy + 23 + k * 6)], fill=DARK)
    s.d.line([(cx - 8, cy + 6), (cx, cy - 8), (cx + 8, cy + 6)], fill=(200, 120, 30), width=2)
    legs(p, (80, 40, 130), HAND - 8)
    shoes(p, gold, HAND - 8)
    return s.im, p.im


def luna():
    """Luna the stargazer (The Stargazers, 2026-11-26): a navy hoodie scattered with little white stars, a gold
    crescent moon crest, a star chart rolled in the pocket, a ringed planet on the back, grey trousers and
    sneakers."""
    s, p = T(), T()
    navy, gold = (30, 45, 110), (240, 200, 70)
    top(s, navy)
    rng = random.Random(59)

    def stars(d):
        for _ in range(40):
            x, y = rng.randrange(W), rng.randrange(H)
            d.ellipse([x - 1, y - 1, x + 1, y + 1], fill=(240, 240, 255, 255))

    overlay(s, sheet(stars), 0.9)
    fx, fy, _, _ = front()
    cx, cy = fx + 64, fy + 34  # the crescent moon crest
    s.d.ellipse([cx - 18, cy - 18, cx + 18, cy + 18], fill=gold)
    s.d.ellipse([cx - 10, cy - 22, cx + 22, cy + 12], fill=navy)
    s.d.rectangle([fx + 84, fy + 62, fx + 112, fy + 70], fill=(240, 235, 210), outline=DARK)  # the star chart
    bx, by, _, _ = back()
    cx, cy = bx + 64, by + 50  # the ringed planet
    s.d.ellipse([cx - 24, cy - 24, cx + 24, cy + 24], fill=(240, 150, 80), outline=DARK, width=2)
    s.d.arc([cx - 46, cy - 12, cx + 46, cy + 12], 0, 180, fill=gold, width=4)
    s.d.arc([cx - 46, cy - 12, cx + 46, cy + 12], 200, 340, fill=gold, width=4)
    legs(p, (120, 125, 135), HAND - 8)
    shoes(p, (240, 240, 240), HAND - 8)
    return s.im, p.im


def meteor():
    """Mister Meteor (The Stargazers' finale, 2026-11-26): a navy showman's jacket spangled with gold stars, orange
    lapels, a rock crest on a gold chain, a flaming meteor across the back, navy trousers and orange boots."""
    s, p = T(), T()
    navy, gold, orange = (30, 40, 90), (240, 200, 70), (250, 140, 40)
    top(s, navy)
    rng = random.Random(159)

    def spangles(d):
        for _ in range(22):
            x, y = rng.randrange(W), rng.randrange(H)
            pts = [(x + (5 if k % 2 == 0 else 2) * math.sin(k * math.pi / 5), y - (5 if k % 2 == 0 else 2) * math.cos(k * math.pi / 5)) for k in range(10)]
            d.polygon(pts, fill=gold + (255,))

    overlay(s, sheet(spangles), 0.9)
    fx, fy, _, _ = front()
    s.d.polygon([(fx + 30, fy), (fx + 58, fy + 66), (fx + 50, fy + 66), (fx + 24, fy)], fill=orange)  # the lapels
    s.d.polygon([(fx + 98, fy), (fx + 70, fy + 66), (fx + 78, fy + 66), (fx + 104, fy)], fill=orange)
    for x, y in ((14, 20), (18, 78), (110, 24), (104, 84), (40, 92), (88, 90)):  # gold spangles on the front
        pts = [(fx + x + (5 if k % 2 == 0 else 2) * math.sin(k * math.pi / 5), fy + y - (5 if k % 2 == 0 else 2) * math.cos(k * math.pi / 5)) for k in range(10)]
        s.d.polygon(pts, fill=gold)
    s.d.arc([fx + 44, fy - 20, fx + 84, fy + 40], 20, 160, fill=gold, width=2)  # the chain
    s.d.polygon([(fx + 56, fy + 40), (fx + 66, fy + 34), (fx + 74, fy + 42), (fx + 70, fy + 52), (fx + 58, fy + 52)], fill=(120, 110, 100), outline=DARK)
    bx, by, _, _ = back()
    s.d.polygon([(bx + 20, by + 14), (bx + 70, by + 48), (bx + 60, by + 62)], fill=(255, 220, 80))  # the tail
    s.d.polygon([(bx + 30, by + 8), (bx + 76, by + 44), (bx + 70, by + 52)], fill=orange)
    s.d.ellipse([bx + 62, by + 40, bx + 100, by + 78], fill=(120, 110, 100), outline=DARK, width=2)  # the meteor
    for ox, oy in ((74, 52), (86, 62), (78, 68)):
        s.d.ellipse([bx + ox - 4, by + oy - 4, bx + ox + 4, by + oy + 4], fill=(90, 80, 75))
    legs(p, navy, HAND - 8)
    shoes(p, orange, HAND - 8)
    return s.im, p.im


def jojo():
    """Jojo the roadie (The Rock Concert, 2026-11-26): a black crew tee with an orange CREW band across the chest,
    a laminated pass on a lanyard, a roll of gaffer tape on the belt, a lightning-bolt amp on the back, grey
    cargo trousers and black boots."""
    s, p = T(), T()
    black, orange = (28, 28, 32), (250, 130, 50)
    top(s, black, sleeve=HAND - 30)
    fx, fy, _, _ = front()
    s.d.rectangle([fx + 14, fy + 26, fx + 114, fy + 40], fill=orange)  # the crew band
    for k in range(4):  # four bars where the word sits, read as print from afar
        s.d.rectangle([fx + 34 + k * 16, fy + 29, fx + 44 + k * 16, fy + 37], fill=black)
    s.d.line([(fx + 40, fy), (fx + 64, fy + 58), (fx + 88, fy)], fill=(240, 240, 240), width=2)  # the lanyard
    s.d.rectangle([fx + 54, fy + 58, fx + 74, fy + 80], fill=(240, 240, 240), outline=DARK)  # the pass
    s.d.rectangle([fx + 57, fy + 62, fx + 71, fy + 68], fill=orange)
    s.d.ellipse([fx + 92, fy + 74, fx + 110, fy + 92], fill=(170, 170, 175), outline=DARK, width=2)  # gaffer tape
    bx, by, _, _ = back()
    s.d.rectangle([bx + 34, by + 20, bx + 94, by + 84], fill=(60, 60, 66), outline=DARK, width=2)  # the amp
    s.d.ellipse([bx + 46, by + 36, bx + 82, by + 72], fill=(40, 40, 44), outline=(120, 120, 130), width=2)
    s.d.polygon([(bx + 68, by + 28), (bx + 54, by + 56), (bx + 64, by + 56), (bx + 58, by + 80), (bx + 76, by + 48), (bx + 66, by + 48)], fill=orange)
    legs(p, (110, 112, 115), HAND - 8)
    shoes(p, (30, 30, 34), HAND - 8)
    return s.im, p.im


def volume():
    """Maxx Volume (The Rock Concert's finale, 2026-11-26): a black leather tour jacket studded in silver with pink
    lightning bolts down the sleeves, a gold VIP pass, a stack of speakers across the back, black trousers and
    silver-toed boots."""
    s, p = T(), T()
    black, pink, silver = (24, 24, 28), (240, 90, 190), (200, 205, 215)
    top(s, black)
    rng = random.Random(160)

    def studs(d):
        for _ in range(90):
            x, y = rng.randrange(W), rng.randrange(H)
            d.ellipse([x - 2, y - 2, x + 2, y + 2], fill=silver + (255,))

    overlay(s, sheet(studs), 0.9)
    fx, fy, _, _ = front()
    s.d.polygon([(fx + 30, fy), (fx + 58, fy + 66), (fx + 50, fy + 66), (fx + 24, fy)], fill=(60, 60, 66))  # the lapels
    s.d.polygon([(fx + 98, fy), (fx + 70, fy + 66), (fx + 78, fy + 66), (fx + 104, fy)], fill=(60, 60, 66))
    s.d.polygon([(fx + 24, fy + 50), (fx + 12, fy + 72), (fx + 20, fy + 72), (fx + 14, fy + 94), (fx + 32, fy + 66), (fx + 24, fy + 66)], fill=pink)  # a bolt
    s.d.rectangle([fx + 84, fy + 62, fx + 106, fy + 86], fill=(240, 200, 70), outline=DARK)  # the VIP pass
    s.d.rectangle([fx + 88, fy + 68, fx + 102, fy + 74], fill=black)
    bx, by, _, _ = back()
    for row in range(2):  # the speaker stack
        for col in range(2):
            x0, y0 = bx + 22 + col * 44, by + 8 + row * 44
            s.d.rectangle([x0, y0, x0 + 40, y0 + 40], fill=(50, 50, 56), outline=DARK, width=2)
            s.d.ellipse([x0 + 6, y0 + 6, x0 + 34, y0 + 34], fill=(30, 30, 34), outline=pink, width=2)
            s.d.ellipse([x0 + 16, y0 + 16, x0 + 24, y0 + 24], fill=silver)
    legs(p, black, HAND - 8)
    shoes(p, silver, HAND - 8)
    return s.im, p.im


def isla():
    """Isla the kelp farmer (The Kelp Forest, 2026-11-26): a green wetsuit top with a cream chest panel, a kelp
    frond up one side, a sea otter badge, a diving knife sheath on the belt, a coil of rope and a kelp leaf on
    the back, teal wetsuit trousers and black fins-ready boots."""
    s, p = T(), T()
    green, teal, cream = (40, 130, 80), (40, 170, 150), (240, 230, 190)
    top(s, green)
    fx, fy, _, _ = front()
    s.d.rectangle([fx + 40, fy + 10, fx + 88, fy + 60], fill=cream)  # the chest panel
    s.d.line([(fx + 64, fy), (fx + 64, fy + 60)], fill=DARK, width=2)  # the zip
    for k in range(5):  # a kelp frond up the left side
        y = fy + 80 - k * 16
        s.d.line([(fx + 18, y + 18), (fx + 20, y)], fill=(90, 160, 60), width=3)
        s.d.ellipse([fx + 20, y, fx + 34, y + 10], fill=(110, 180, 70))
    s.d.ellipse([fx + 70, fy + 20, fx + 84, fy + 34], fill=(150, 110, 70), outline=DARK)  # the otter badge
    s.d.ellipse([fx + 73, fy + 22, fx + 77, fy + 26], fill=DARK)
    s.d.ellipse([fx + 78, fy + 22, fx + 82, fy + 26], fill=DARK)
    s.d.rectangle([fx + 94, fy + 70, fx + 102, fy + 96], fill=(30, 30, 34))  # the knife sheath
    bx, by, _, _ = back()
    s.d.ellipse([bx + 28, by + 14, bx + 62, by + 48], outline=(200, 170, 110), width=5)  # the rope coil
    s.d.ellipse([bx + 36, by + 22, bx + 54, by + 40], outline=(200, 170, 110), width=3)
    s.d.polygon([(bx + 84, by + 12), (bx + 104, by + 50), (bx + 86, by + 88), (bx + 70, by + 50)], fill=(110, 180, 70), outline=DARK)  # the kelp leaf
    s.d.line([(bx + 85, by + 16), (bx + 86, by + 86)], fill=(70, 130, 50), width=2)
    legs(p, teal, HAND - 8)
    shoes(p, (30, 30, 34), HAND - 8)
    return s.im, p.im


def dredge():
    """Admiral Dredge (The Kelp Forest's finale, 2026-11-26): a navy admiral's coat with gold braid on the cuffs
    and a double row of gold buttons, a fishing net slung across the chest, a gold anchor on the back, navy
    trousers with a gold stripe and black boots."""
    s, p = T(), T()
    navy, gold = (30, 40, 90), (235, 195, 80)
    top(s, navy)
    fx, fy, _, _ = front()
    for row in range(4):  # the double row of buttons
        for cx in (fx + 48, fx + 80):
            cy = fy + 20 + row * 20
            s.d.ellipse([cx - 4, cy - 4, cx + 4, cy + 4], fill=gold, outline=DARK)
    for k in range(8):  # the net across the chest, a diagonal mesh
        s.d.line([(fx + 4 + k * 12, fy + 4), (fx + 40 + k * 12, fy + 96)], fill=(200, 200, 180), width=1)
        s.d.line([(fx + 40 + k * 12, fy + 4), (fx + 4 + k * 12, fy + 96)], fill=(200, 200, 180), width=1)
    s.d.polygon([(fx + 20, fy), (fx + 30, fy), (fx + 44, fy + 30), (fx + 36, fy + 30)], fill=gold)  # the braid
    s.d.polygon([(fx + 108, fy), (fx + 98, fy), (fx + 84, fy + 30), (fx + 92, fy + 30)], fill=gold)
    bx, by, _, _ = back()
    cx = bx + 64  # the gold anchor
    s.d.ellipse([cx - 8, by + 10, cx + 8, by + 26], outline=gold, width=4)
    s.d.rectangle([cx - 3, by + 24, cx + 3, by + 80], fill=gold)
    s.d.rectangle([cx - 20, by + 34, cx + 20, by + 40], fill=gold)
    s.d.arc([cx - 30, by + 50, cx + 30, by + 90], 20, 160, fill=gold, width=5)
    legs(p, navy, HAND - 8)
    shoes(p, (24, 24, 28), HAND - 8)
    return s.im, p.im


def remy():
    """Remy of the seal rescue (The Seal Rescue, 2026-11-26): a sky-blue rescue tee under an orange life vest with
    white reflective bands, a seal-head badge, a whistle on a cord, a white seal on the back, khaki shorts-length
    trousers and orange boots."""
    s, p = T(), T()
    sky, orange = (110, 190, 240), (250, 140, 50)
    top(s, sky, sleeve=HAND - 30)
    fx, fy, _, _ = front()
    s.d.rectangle([fx + 6, fy + 4, fx + 50, fy + 96], fill=orange)  # the life vest's two halves
    s.d.rectangle([fx + 78, fy + 4, fx + 122, fy + 96], fill=orange)
    for y in (fy + 40, fy + 70):  # the reflective bands
        s.d.rectangle([fx + 6, y, fx + 50, y + 6], fill=(240, 240, 240))
        s.d.rectangle([fx + 78, y, fx + 122, y + 6], fill=(240, 240, 240))
    s.d.ellipse([fx + 88, fy + 12, fx + 112, fy + 34], fill=(150, 155, 165), outline=DARK)  # the seal badge
    s.d.ellipse([fx + 94, fy + 18, fx + 98, fy + 22], fill=DARK)
    s.d.ellipse([fx + 102, fy + 18, fx + 106, fy + 22], fill=DARK)
    s.d.line([(fx + 54, fy), (fx + 64, fy + 44), (fx + 74, fy)], fill=(40, 40, 44), width=2)  # the whistle cord
    s.d.rectangle([fx + 60, fy + 44, fx + 70, fy + 52], fill=(240, 200, 60), outline=DARK)
    bx, by, _, _ = back()
    s.d.ellipse([bx + 30, by + 34, bx + 98, by + 70], fill=(240, 240, 240), outline=DARK, width=2)  # the seal
    s.d.ellipse([bx + 80, by + 22, bx + 108, by + 50], fill=(240, 240, 240), outline=DARK, width=2)
    s.d.ellipse([bx + 94, by + 30, bx + 99, by + 35], fill=DARK)
    s.d.polygon([(bx + 60, by + 66), (bx + 52, by + 80), (bx + 70, by + 74)], fill=(240, 240, 240), outline=DARK)  # a flipper
    s.d.polygon([(bx + 32, by + 50), (bx + 18, by + 46), (bx + 22, by + 54), (bx + 18, by + 62)], fill=(240, 240, 240), outline=DARK)  # the tail flippers
    s.d.line([(bx + 102, by + 40), (bx + 116, by + 36)], fill=DARK, width=1)  # whiskers
    s.d.line([(bx + 102, by + 42), (bx + 116, by + 44)], fill=DARK, width=1)
    legs(p, (200, 175, 120), HAND - 8)
    shoes(p, orange, HAND - 8)
    return s.im, p.im


def undertow():
    """Duke Undertow (The Seal Rescue's finale, 2026-11-26): a white linen blazer open over a loud sky-blue wave
    shirt, gold sunglasses in the breast pocket, a gold wave crest across the back, white trousers and gold
    loafers."""
    s, p = T(), T()
    white, sky, gold = (238, 236, 226), (90, 180, 240), (235, 195, 80)
    top(s, white)
    fx, fy, _, _ = front()
    s.d.polygon([(fx + 34, fy), (fx + 94, fy), (fx + 74, fy + 100), (fx + 54, fy + 100)], fill=sky)  # the shirt
    for k in range(5):  # its waves
        y = fy + 12 + k * 18
        s.d.arc([fx + 46, y, fx + 66, y + 12], 180, 360, fill=(240, 240, 255), width=2)
        s.d.arc([fx + 62, y, fx + 82, y + 12], 180, 360, fill=(240, 240, 255), width=2)
    s.d.line([(fx + 34, fy), (fx + 54, fy + 100)], fill=DARK, width=2)  # the lapel edges
    s.d.line([(fx + 94, fy), (fx + 74, fy + 100)], fill=DARK, width=2)
    s.d.rectangle([fx + 92, fy + 22, fx + 114, fy + 30], fill=gold, outline=DARK)  # the sunglasses
    s.d.ellipse([fx + 92, fy + 22, fx + 102, fy + 32], fill=(40, 40, 44))
    s.d.ellipse([fx + 104, fy + 22, fx + 114, fy + 32], fill=(40, 40, 44))
    bx, by, _, _ = back()
    for k in range(3):  # the gold wave crest
        y = by + 24 + k * 18
        s.d.arc([bx + 20, y, bx + 64, y + 30], 180, 360, fill=gold, width=5)
        s.d.arc([bx + 64, y, bx + 108, y + 30], 180, 360, fill=gold, width=5)
    legs(p, white, HAND - 8)
    shoes(p, gold, HAND - 8)
    return s.im, p.im


def peggy():
    """Peggy of the corn maze (The Corn Maze, 2026-11-26): a mustard plaid flannel shirt over a cream tee, brown
    dungaree straps with brass buttons, an ear of corn in the bib pocket, a pumpkin on the back, brown
    dungarees and orange boots."""
    s, p = T(), T()
    mustard, brown = (220, 170, 50), (120, 80, 45)
    top(s, mustard)

    def plaid(d):
        for x in range(0, W, 24):
            d.rectangle([x, 0, x + 5, H], fill=(170, 110, 30, 255))
        for y in range(0, H, 24):
            d.rectangle([0, y, W, y + 5], fill=(170, 110, 30, 255))

    overlay(s, sheet(plaid), 0.6)
    fx, fy, _, _ = front()
    s.d.rectangle([fx + 26, fy, fx + 38, fy + 100], fill=brown)  # the straps
    s.d.rectangle([fx + 90, fy, fx + 102, fy + 100], fill=brown)
    s.d.rectangle([fx + 26, fy + 56, fx + 102, fy + 100], fill=brown)  # the bib
    for cx in (fx + 32, fx + 96):
        s.d.ellipse([cx - 4, fy + 58, cx + 4, fy + 66], fill=(230, 190, 80), outline=DARK)
    s.d.ellipse([fx + 56, fy + 50, fx + 70, fy + 78], fill=(250, 210, 70), outline=DARK)  # the corn ear
    s.d.polygon([(fx + 54, fy + 72), (fx + 63, fy + 60), (fx + 72, fy + 72), (fx + 63, fy + 84)], fill=(110, 170, 60))
    bx, by, _, _ = back()
    s.d.ellipse([bx + 34, by + 28, bx + 94, by + 80], fill=(245, 140, 40), outline=DARK, width=2)  # the pumpkin
    for ox in (50, 64, 78):
        s.d.arc([bx + ox - 10, by + 28, bx + ox + 10, by + 80], 100, 260, fill=(200, 100, 30), width=2)
    s.d.rectangle([bx + 61, by + 16, bx + 67, by + 30], fill=(90, 130, 50))
    legs(p, brown, HAND - 8)
    shoes(p, (240, 130, 50), HAND - 8)
    return s.im, p.im


def husk():
    """Baron Von Husk (The Corn Maze's finale, 2026-11-26): a long plum showman's coat with a fringe of corn husks
    at the hem, orange lapels, a pumpkin crest on a gold chain, a grinning jack-o'-lantern on the back, plum
    trousers and black boots."""
    s, p = T(), T()
    plum, orange, husky = (110, 40, 90), (245, 140, 40), (230, 200, 110)
    top(s, plum)
    fx, fy, _, _ = front()
    s.d.polygon([(fx + 30, fy), (fx + 58, fy + 66), (fx + 50, fy + 66), (fx + 24, fy)], fill=orange)  # the lapels
    s.d.polygon([(fx + 98, fy), (fx + 70, fy + 66), (fx + 78, fy + 66), (fx + 104, fy)], fill=orange)
    s.d.arc([fx + 44, fy - 20, fx + 84, fy + 40], 20, 160, fill=(235, 195, 80), width=2)  # the chain
    s.d.ellipse([fx + 56, fy + 36, fx + 72, fy + 50], fill=orange, outline=DARK)  # the pumpkin crest
    for x in range(fx + 4, fx + 124, 10):  # the husk fringe
        s.d.polygon([(x, fy + 84), (x + 8, fy + 84), (x + 4, fy + 100)], fill=husky)
    bx, by, _, _ = back()
    s.d.ellipse([bx + 30, by + 18, bx + 98, by + 78], fill=orange, outline=DARK, width=2)  # the jack-o'-lantern
    s.d.polygon([(bx + 44, by + 38), (bx + 54, by + 30), (bx + 58, by + 42)], fill=(30, 20, 20))
    s.d.polygon([(bx + 84, by + 38), (bx + 74, by + 30), (bx + 70, by + 42)], fill=(30, 20, 20))
    s.d.polygon([(bx + 44, by + 56), (bx + 84, by + 56), (bx + 76, by + 66), (bx + 64, by + 60), (bx + 52, by + 66)], fill=(30, 20, 20))
    s.d.rectangle([bx + 61, by + 10, bx + 67, by + 20], fill=(90, 130, 50))
    for x in range(bx + 4, bx + 124, 10):
        s.d.polygon([(x, by + 84), (x + 8, by + 84), (x + 4, by + 100)], fill=husky)
    legs(p, plum, HAND - 8)
    shoes(p, (24, 24, 28), HAND - 8)
    return s.im, p.im


def ramon():
    """Ramon the parade marshal (The Big Parade, 2026-11-26): a red marshal's jacket with gold epaulettes and a
    white sash across the chest, a gold whistle on a cord, a big gold star on the back, white trousers with a
    red stripe and black boots."""
    s, p = T(), T()
    red, gold, white = (210, 50, 50), (240, 200, 70), (240, 240, 240)
    top(s, red)
    fx, fy, _, _ = front()
    s.d.polygon([(fx + 4, fy), (fx + 22, fy), (fx + 124, fy + 84), (fx + 124, fy + 100), (fx + 106, fy + 100), (fx + 4, fy + 16)], fill=white)  # the sash
    s.d.rectangle([fx + 2, fy, fx + 22, fy + 8], fill=gold)  # the epaulettes
    s.d.rectangle([fx + 106, fy, fx + 126, fy + 8], fill=gold)
    for row in range(4):  # the buttons
        cy = fy + 26 + row * 18
        s.d.ellipse([fx + 30, cy - 4, fx + 38, cy + 4], fill=gold, outline=DARK)
    s.d.line([(fx + 84, fy), (fx + 90, fy + 40)], fill=(40, 40, 44), width=2)  # the whistle cord
    s.d.rectangle([fx + 84, fy + 40, fx + 98, fy + 48], fill=gold, outline=DARK)
    bx, by, _, _ = back()
    cx, cy = bx + 64, by + 50  # the gold star
    pts = [(cx + (30 if k % 2 == 0 else 13) * math.sin(k * math.pi / 5), cy - (30 if k % 2 == 0 else 13) * math.cos(k * math.pi / 5)) for k in range(10)]
    s.d.polygon(pts, fill=gold, outline=DARK)
    legs(p, white, HAND - 8)
    shoes(p, (24, 24, 28), HAND - 8)
    return s.im, p.im


def confetti():
    """Count Confetti (The Big Parade's finale, 2026-11-26): a sequinned violet tailcoat spattered with confetti
    dots, gold lapels, a gold party-popper crest, a giant pink gift bow across the back, violet trousers and gold
    shoes."""
    s, p = T(), T()
    violet, gold, pink = (120, 70, 200), (240, 200, 70), (240, 110, 190)
    top(s, violet)
    rng = random.Random(164)
    dots = [(255, 90, 90), (90, 200, 255), (255, 220, 80), (120, 230, 120), (255, 255, 255)]

    def bits(d):
        for _ in range(220):
            x, y = rng.randrange(W), rng.randrange(H)
            d.rectangle([x - 2, y - 2, x + 2, y + 2], fill=rng.choice(dots) + (255,))

    overlay(s, sheet(bits), 0.9)
    fx, fy, _, _ = front()
    s.d.polygon([(fx + 30, fy), (fx + 58, fy + 66), (fx + 50, fy + 66), (fx + 24, fy)], fill=gold)  # the lapels
    s.d.polygon([(fx + 98, fy), (fx + 70, fy + 66), (fx + 78, fy + 66), (fx + 104, fy)], fill=gold)
    s.d.polygon([(fx + 84, fy + 70), (fx + 104, fy + 58), (fx + 106, fy + 66), (fx + 88, fy + 78)], fill=gold, outline=DARK)  # the popper
    for ang in (0.4, 0.8, 1.2):
        s.d.line([(fx + 104, fy + 60), (fx + 104 + 14 * math.cos(ang), fy + 60 - 14 * math.sin(ang))], fill=pink, width=2)
    bx, by, _, _ = back()
    cx, cy = bx + 64, by + 44  # the gift bow
    s.d.polygon([(cx, cy), (cx - 40, cy - 24), (cx - 40, cy + 24)], fill=pink, outline=DARK)
    s.d.polygon([(cx, cy), (cx + 40, cy - 24), (cx + 40, cy + 24)], fill=pink, outline=DARK)
    s.d.ellipse([cx - 9, cy - 9, cx + 9, cy + 9], fill=(220, 80, 160), outline=DARK)
    s.d.polygon([(cx - 4, cy + 6), (cx - 18, cy + 46), (cx - 6, cy + 40)], fill=pink)
    s.d.polygon([(cx + 4, cy + 6), (cx + 18, cy + 46), (cx + 6, cy + 40)], fill=pink)
    legs(p, violet, HAND - 8)
    shoes(p, gold, HAND - 8)
    return s.im, p.im


def otto():
    """Otto the puppeteer (The Puppet Show, 2026-11-26): a moss-green knitted cardigan over a cream shirt with a
    brown bow tie, a carving knife and chisels in a leather apron pocket, wood shavings on the sleeves, a little
    red curtain stitched on the back, brown corduroy trousers and black shoes."""
    s, p = T(), T()
    green, cream, brown = (90, 140, 70), (240, 230, 200), (110, 70, 40)
    top(s, green)
    rng = random.Random(165)

    def knit(d):
        for y in range(0, H, 6):
            for x in range(0, W, 6):
                d.line([(x, y), (x + 3, y + 4), (x + 6, y)], fill=(70, 115, 55, 255), width=1)

    overlay(s, sheet(knit), 0.5)
    fx, fy, _, _ = front()
    s.d.polygon([(fx + 46, fy), (fx + 82, fy), (fx + 72, fy + 100), (fx + 56, fy + 100)], fill=cream)  # the shirt
    s.d.polygon([(fx + 52, fy + 4), (fx + 64, fy + 10), (fx + 52, fy + 16)], fill=brown, outline=DARK)  # the bow tie
    s.d.polygon([(fx + 76, fy + 4), (fx + 64, fy + 10), (fx + 76, fy + 16)], fill=brown, outline=DARK)
    s.d.ellipse([fx + 60, fy + 6, fx + 68, fy + 14], fill=(90, 55, 30), outline=DARK)
    s.d.rectangle([fx + 14, fy + 60, fx + 44, fy + 92], fill=(150, 100, 60), outline=DARK)  # the apron pocket
    for k, x in enumerate((fx + 20, fx + 28, fx + 36)):  # the chisels
        s.d.rectangle([x, fy + 46 + k * 2, x + 4, fy + 62], fill=(190, 190, 196), outline=DARK)
    def shavings(d):  # the wood shavings, on the cloth only
        for _ in range(40):
            x, y = rng.randrange(W), rng.randrange(H)
            d.arc([x - 4, y - 3, x + 4, y + 3], 0, 220, fill=(220, 180, 120, 255), width=2)

    overlay(s, sheet(shavings), 1.0)
    bx, by, _, _ = back()
    red = (190, 40, 50)
    s.d.rectangle([bx + 30, by + 20, bx + 98, by + 26], fill=(230, 190, 80), outline=DARK)  # the curtain rail
    s.d.polygon([(bx + 32, by + 26), (bx + 62, by + 26), (bx + 46, by + 84), (bx + 32, by + 84)], fill=red, outline=DARK)
    s.d.polygon([(bx + 66, by + 26), (bx + 96, by + 26), (bx + 96, by + 84), (bx + 82, by + 84)], fill=red, outline=DARK)
    legs(p, brown, HAND - 8)
    shoes(p, (24, 24, 28), HAND - 8)
    return s.im, p.im


def marionette():
    """Madame Marionette (The Puppet Show's finale, 2026-11-26): a plum velvet gown coat with gold cross-bar
    epaulettes (a puppet's control bar on each shoulder), silver strings running down the front, a row of gold
    buttons, a big gold control bar with strings on the back, plum trousers and gold shoes."""
    s, p = T(), T()
    plum, gold, silver = (110, 40, 90), (230, 190, 80), (210, 210, 220)
    top(s, plum)
    fx, fy, _, _ = front()
    for x0 in (fx + 2, fx + 104):  # the cross-bar epaulettes
        s.d.rectangle([x0, fy + 2, x0 + 22, fy + 8], fill=gold, outline=DARK)
        s.d.rectangle([x0 + 9, fy - 2, x0 + 13, fy + 14], fill=gold, outline=DARK)
    for x in (fx + 20, fx + 44, fx + 84, fx + 108):  # the strings
        s.d.line([(x, fy + 8), (x + (4 if x < fx + 64 else -4), fy + 100)], fill=silver, width=1)
    for row in range(5):  # the buttons
        cy = fy + 18 + row * 16
        s.d.ellipse([fx + 60, cy - 4, fx + 68, cy + 4], fill=gold, outline=DARK)
    bx, by, _, _ = back()
    cx, cy = bx + 64, by + 30  # the control bar
    s.d.rectangle([cx - 40, cy - 4, cx + 40, cy + 4], fill=gold, outline=DARK)
    s.d.rectangle([cx - 4, cy - 20, cx + 4, cy + 24], fill=gold, outline=DARK)
    for x in (cx - 36, cx - 12, cx + 12, cx + 36):
        s.d.line([(x, cy + 4), (x, by + 100)], fill=silver, width=1)
    legs(p, plum, HAND - 8)
    shoes(p, gold, HAND - 8)
    return s.im, p.im


def lani():
    """Lani the surf coach (The Surf Contest, 2026-11-26): a teal rash guard with white wave stripes down the sides,
    a gold whistle on a cord, the surf school's sun badge on the chest, a big white wave on the back, board shorts
    with a hibiscus print and bare-look tan sandals."""
    s, p = T(), T()
    teal, white, gold = (40, 170, 180), (240, 245, 245), (240, 200, 70)
    top(s, teal)

    def waves(d):  # white wave stripes over the whole rash guard
        for y in range(10, H, 26):
            for x in range(0, W, 16):
                d.arc([x, y, x + 16, y + 10], 180, 360, fill=white + (255,), width=2)

    overlay(s, sheet(waves), 0.35)
    fx, fy, _, _ = front()
    cx, cy = fx + 92, fy + 30  # the sun badge
    s.d.ellipse([cx - 12, cy - 12, cx + 12, cy + 12], fill=gold, outline=DARK)
    for k in range(8):
        a = k * math.pi / 4
        s.d.line([(cx + 14 * math.cos(a), cy + 14 * math.sin(a)), (cx + 20 * math.cos(a), cy + 20 * math.sin(a))], fill=gold, width=3)
    s.d.line([(fx + 40, fy), (fx + 52, fy + 46)], fill=(40, 40, 44), width=2)  # the whistle cord
    s.d.rectangle([fx + 48, fy + 46, fx + 62, fy + 54], fill=gold, outline=DARK)
    bx, by, _, _ = back()
    s.d.chord([bx + 14, by + 20, bx + 114, by + 100], 180, 360, fill=white, outline=DARK)  # the big wave
    s.d.ellipse([bx + 60, by + 46, bx + 100, by + 76], fill=teal, outline=DARK)
    legs(p, (230, 110, 70), HAND - 8)
    rng = random.Random(166)

    def flowers(d):  # the hibiscus print
        for _ in range(120):
            x, y = rng.randrange(W), rng.randrange(H)
            for k in range(5):
                a = k * 2 * math.pi / 5
                d.ellipse([x + 4 * math.cos(a) - 3, y + 4 * math.sin(a) - 3, x + 4 * math.cos(a) + 3, y + 4 * math.sin(a) + 3], fill=(255, 220, 230, 255))
            d.ellipse([x - 2, y - 2, x + 2, y + 2], fill=(240, 200, 70, 255))

    overlay(p, sheet(flowers), 1.0)
    shoes(p, (200, 160, 110), HAND - 8)
    return s.im, p.im


def wade():
    """Wipeout Wade (The Surf Contest's finale, 2026-11-26): a sun-faded orange wetsuit jacket covered in old contest
    patches, a cracked gold trophy crest on the chest, a snapped surfboard strapped across the back, teal wetsuit
    legs and black boots."""
    s, p = T(), T()
    orange, teal, gold = (230, 120, 40), (40, 160, 200), (240, 200, 70)
    top(s, orange)
    rng = random.Random(167)
    patches = [(240, 240, 240), (60, 120, 220), (220, 60, 60), (120, 200, 90), (250, 220, 80)]

    def badges(d):  # the old contest patches
        for _ in range(110):
            x, y = rng.randrange(W), rng.randrange(H)
            c = rng.choice(patches) + (255,)
            if rng.random() < 0.5:
                d.rectangle([x - 6, y - 4, x + 6, y + 4], fill=c, outline=(40, 40, 44, 255))
            else:
                d.ellipse([x - 5, y - 5, x + 5, y + 5], fill=c, outline=(40, 40, 44, 255))

    overlay(s, sheet(badges), 1.0)
    fx, fy, _, _ = front()
    cx, cy = fx + 64, fy + 44  # the cracked trophy crest
    s.d.polygon([(cx - 18, cy - 20), (cx + 18, cy - 20), (cx + 12, cy + 4), (cx - 12, cy + 4)], fill=gold, outline=DARK)
    s.d.rectangle([cx - 4, cy + 4, cx + 4, cy + 14], fill=gold, outline=DARK)
    s.d.rectangle([cx - 12, cy + 14, cx + 12, cy + 20], fill=gold, outline=DARK)
    s.d.line([(cx - 2, cy - 20), (cx + 4, cy - 10), (cx - 3, cy - 2), (cx + 2, cy + 4)], fill=DARK, width=2)
    bx, by, _, _ = back()
    board = (250, 240, 220)  # the snapped surfboard
    s.d.polygon([(bx + 16, by + 90), (bx + 56, by + 50), (bx + 66, by + 60), (bx + 26, by + 100)], fill=board, outline=DARK)
    s.d.polygon([(bx + 70, by + 46), (bx + 108, by + 10), (bx + 116, by + 20), (bx + 80, by + 56)], fill=board, outline=DARK)
    s.d.line([(bx + 30, by + 88), (bx + 100, by + 20)], fill=teal, width=3)
    s.d.rectangle([bx + 4, by + 40, bx + 124, by + 46], fill=(40, 40, 44))  # the strap
    legs(p, teal, HAND - 8)
    shoes(p, (24, 24, 28), HAND - 8)
    return s.im, p.im


def rocco():
    """Rocco the stall cook (The Night Market, 2026-11-26): a white cook's jacket with a double row of red
    buttons, an orange neckerchief, a grease-spotted striped apron with a ladle in the pocket, a string of paper
    lanterns stitched across the back, black checked cook's trousers and black clogs."""
    s, p = T(), T()
    white, red, orange = (240, 238, 232), (200, 50, 40), (240, 140, 50)
    top(s, white)
    rng = random.Random(168)
    fx, fy, _, _ = front()
    s.d.polygon([(fx + 44, fy), (fx + 84, fy), (fx + 64, fy + 18)], fill=orange, outline=DARK)  # the neckerchief
    for row in range(4):  # the double row of buttons
        for x in (fx + 50, fx + 74):
            cy = fy + 26 + row * 14
            s.d.ellipse([x - 4, cy - 4, x + 4, cy + 4], fill=red, outline=DARK)
    s.d.rectangle([fx + 20, fy + 64, fx + 108, fy + 100], fill=(90, 90, 100))  # the striped apron
    for x in range(fx + 20, fx + 108, 8):
        s.d.line([(x, fy + 64), (x, fy + 100)], fill=(240, 238, 232), width=2)
    for _ in range(12):  # grease spots
        x, y = fx + 22 + rng.randrange(84), fy + 66 + rng.randrange(32)
        s.d.ellipse([x - 2, y - 2, x + 2, y + 2], fill=(150, 120, 70))
    s.d.rectangle([fx + 84, fy + 70, fx + 104, fy + 86], fill=(70, 70, 80), outline=DARK)  # the pocket
    s.d.line([(fx + 94, fy + 50), (fx + 94, fy + 80)], fill=(190, 190, 196), width=3)  # the ladle
    s.d.ellipse([fx + 88, fy + 44, fx + 100, fy + 54], fill=(190, 190, 196), outline=DARK)
    bx, by, _, _ = back()
    s.d.arc([bx + 8, by + 10, bx + 120, by + 50], 20, 160, fill=(40, 40, 44), width=2)  # the lantern string
    for k, x in enumerate(range(bx + 20, bx + 116, 20)):
        y = by + 30 + int(10 * math.sin((x - bx) / 120 * math.pi))
        c = (red, orange, (250, 210, 70))[k % 3]
        s.d.ellipse([x - 7, y, x + 7, y + 18], fill=c, outline=DARK)
        s.d.rectangle([x - 4, y - 2, x + 4, y + 1], fill=(40, 40, 44))

    def checks(d):  # the black and white checked trousers
        for y in range(0, H, 8):
            for x in range(0, W, 8):
                if (x // 8 + y // 8) % 2 == 0:
                    d.rectangle([x, y, x + 7, y + 7], fill=(230, 230, 230, 255))

    legs(p, (30, 30, 34), HAND - 8)
    overlay(p, sheet(checks), 0.5)
    shoes(p, (24, 24, 28), HAND - 8)
    return s.im, p.im


def frank():
    """Franchise Frank (The Night Market's finale, 2026-11-26): a mustard-yellow suit jacket with red ketchup
    drips spilled from the collar, gold lapels, a red tie, a giant gold burger crest on the chest, a flashing red
    OPEN sign on the back, red trousers and gold shoes."""
    s, p = T(), T()
    mustard, red, gold = (230, 190, 50), (200, 40, 40), (240, 200, 70)
    top(s, mustard)
    fx, fy, _, _ = front()
    for x0, x1 in ((fx + 34, fx + 58), (fx + 94, fx + 70)):  # the lapels
        s.d.polygon([(x0, fy), (x1, fy), (x1, fy + 50)], fill=(205, 165, 40), outline=DARK)
    bx, by, _, _ = back()
    for ox, oy in ((fx, fy), (bx, by)):  # ketchup drips spilled from the collar, front and back
        for x in range(ox + 4, ox + 124, 10):
            n = 6 + ((x - ox) * 7) % 13
            s.d.rectangle([x, oy, x + 5, oy + n], fill=red)
            s.d.ellipse([x - 1, oy + n - 3, x + 6, oy + n + 4], fill=red)
    s.d.polygon([(fx + 58, fy + 4), (fx + 70, fy + 4), (fx + 68, fy + 40), (fx + 64, fy + 46), (fx + 60, fy + 40)], fill=red, outline=DARK)
    cx, cy = fx + 64, fy + 70  # the burger crest
    s.d.chord([cx - 22, cy - 22, cx + 22, cy + 6], 180, 360, fill=gold, outline=DARK)  # the bun top
    s.d.rectangle([cx - 22, cy - 8, cx + 22, cy - 2], fill=(110, 60, 30), outline=DARK)  # the patty
    s.d.rectangle([cx - 24, cy - 2, cx + 24, cy + 2], fill=(90, 190, 70))  # the lettuce
    s.d.rounded_rectangle([cx - 22, cy + 2, cx + 22, cy + 12], radius=4, fill=gold, outline=DARK)  # the bun base
    for k in range(5):
        s.d.ellipse([cx - 14 + k * 7, cy - 16, cx - 12 + k * 7, cy - 14], fill=(250, 240, 220))
    s.d.rounded_rectangle([bx + 18, by + 30, bx + 110, by + 70], radius=8, fill=(30, 20, 20), outline=red, width=3)
    for k, x in enumerate((bx + 30, bx + 52, bx + 74, bx + 94)):  # the OPEN sign's letters as neon strokes
        y0, y1 = by + 40, by + 60
        if k == 0:
            s.d.ellipse([x - 6, y0, x + 6, y1], outline=red, width=3)
        elif k == 1:
            s.d.line([(x - 5, y1), (x - 5, y0)], fill=red, width=3)
            s.d.arc([x - 5, y0, x + 7, y0 + 11], 270, 90, fill=red, width=3)
        elif k == 2:
            s.d.line([(x - 5, y0), (x - 5, y1)], fill=red, width=3)
            for y in (y0, (y0 + y1) // 2, y1):
                s.d.line([(x - 5, y), (x + 5, y)], fill=red, width=3)
        else:
            s.d.line([(x - 6, y1), (x - 6, y0), (x + 6, y1), (x + 6, y0)], fill=red, width=3)
    legs(p, red, HAND - 8)
    shoes(p, gold, HAND - 8)
    return s.im, p.im


def delphine():
    """Delphine the sub pilot (The Glass Sub, 2026-11-27): a teal pilot's jumpsuit with a white collar, a gold
    zip, a gold dolphin-wing pilot badge, a row of bubbles up one side, a big round porthole patch with a fish in
    it on the back, white cuffs, teal legs with white knee pads and white boots."""
    s, p = T(), T()
    teal, white, gold = (40, 160, 180), (240, 244, 246), (240, 200, 70)
    top(s, teal)
    s.limb_band(white, HAND - 8, HAND)  # the cuffs
    fx, fy, _, _ = front()
    s.d.polygon([(fx + 40, fy), (fx + 64, fy + 16), (fx + 88, fy), (fx + 80, fy), (fx + 64, fy + 8), (fx + 48, fy)], fill=white, outline=DARK)  # the collar
    s.d.line([(fx + 64, fy + 14), (fx + 64, fy + UT_PX)], fill=gold, width=3)  # the zip
    s.d.ellipse([fx + 30, fy + 30, fx + 44, fy + 40], fill=gold, outline=DARK)  # the pilot badge
    s.d.polygon([(fx + 30, fy + 35), (fx + 14, fy + 28), (fx + 18, fy + 36)], fill=gold, outline=DARK)
    s.d.polygon([(fx + 44, fy + 35), (fx + 58, fy + 28), (fx + 54, fy + 36)], fill=gold, outline=DARK)
    for k in range(5):  # the bubbles up the right side
        r = 3 + (k % 3) * 2
        x, y = fx + 92 + (k % 2) * 10, fy + 90 - k * 16
        s.d.ellipse([x - r, y - r, x + r, y + r], outline=white, width=2)
    bx, by, _, _ = back()
    cx, cy = bx + 64, by + 50
    s.d.ellipse([cx - 34, cy - 34, cx + 34, cy + 34], fill=gold, outline=DARK, width=2)  # the porthole rim
    s.d.ellipse([cx - 26, cy - 26, cx + 26, cy + 26], fill=(120, 210, 230), outline=DARK)
    s.d.ellipse([cx - 14, cy - 7, cx + 8, cy + 7], fill=(250, 150, 60), outline=DARK)  # the fish
    s.d.polygon([(cx + 6, cy), (cx + 18, cy - 8), (cx + 18, cy + 8)], fill=(250, 150, 60), outline=DARK)
    s.d.ellipse([cx - 9, cy - 3, cx - 5, cy + 1], fill=DARK)
    for a in range(0, 360, 45):  # the rim's bolts
        x, y = cx + 30 * math.cos(math.radians(a)), cy + 30 * math.sin(math.radians(a))
        s.d.ellipse([x - 2, y - 2, x + 2, y + 2], fill=(150, 120, 50))
    legs(p, teal, HAND - 8)
    for slots in (RIGHT, LEFT):  # the white knee pads
        x, y, w, _ = slots["F"]
        p.d.rounded_rectangle([x + 10, y + 46, x + w - 11, y + 66], 4, fill=white, outline=DARK)
    belt(p, white, gold)
    shoes(p, white, HAND - 8)
    return s.im, p.im


def bram():
    """Bilgewater Bram (The Glass Sub's finale, 2026-11-27): a rust-orange diving coverall with rows of brass
    rivets, a dented brass porthole on the chest with a gold coin glinting in it, a brown tool belt hung with
    wrenches, a rolled treasure map in a brass tube across the back, patched orange legs and heavy brown boots."""
    s, p = T(), T()
    rust, brass, brown = (200, 100, 40), (210, 170, 80), (110, 70, 40)
    top(s, rust)
    s.limb_band(brass, 2, 6)  # the shoulder seams
    for side in SIDES4:  # rows of brass rivets along the chest and the hem
        x0, y0, w, _ = TORSO[side]
        for y in (y0 + 8, y0 + UT_PX - 6):
            for x in range(x0 + 6, x0 + w - 2, 12):
                s.d.ellipse([x - 2, y - 2, x + 2, y + 2], fill=brass, outline=DARK)
    fx, fy, _, _ = front()
    cx, cy = fx + 64, fy + 46
    s.d.ellipse([cx - 26, cy - 26, cx + 26, cy + 26], fill=brass, outline=DARK, width=2)  # the porthole
    s.d.ellipse([cx - 19, cy - 19, cx + 19, cy + 19], fill=(60, 90, 100), outline=DARK)
    s.d.ellipse([cx - 6, cy - 2, cx + 8, cy + 12], fill=(250, 210, 70), outline=DARK)  # the coin
    s.d.line([(cx - 22, cy - 10), (cx - 14, cy - 6)], fill=(150, 110, 50), width=3)  # the dent
    bx, by, _, _ = back()
    s.d.line([(bx + 14, by + 14), (bx + 114, by + 96)], fill=brown, width=5)  # the tube's strap
    s.d.polygon([(bx + 26, by + 74), (bx + 92, by + 16), (bx + 104, by + 30), (bx + 38, by + 88)], fill=brass, outline=DARK)  # the tube
    s.d.polygon([(bx + 92, by + 16), (bx + 104, by + 30), (bx + 112, by + 22), (bx + 100, by + 8)], fill=(240, 225, 180), outline=DARK)  # the map's roll
    s.d.line([(bx + 104, by + 12), (bx + 108, by + 18)], fill=(200, 40, 40), width=2)  # its red X
    s.d.line([(bx + 108, by + 12), (bx + 104, by + 18)], fill=(200, 40, 40), width=2)
    legs(p, rust, HAND - 8)
    for k, slots in enumerate((RIGHT, LEFT)):  # mismatched knee patches
        x, y, w, _ = slots["F"]
        p.d.rectangle([x + 12, y + 44, x + w - 14, y + 68], fill=((150, 70, 30), (90, 110, 120))[k], outline=DARK)
    belt(p, brown, brass)
    fx, fy, _, _ = TORSO["F"]
    for x in (fx + 22, fx + 100):  # the wrenches on the belt
        p.d.line([(x, fy + UT_PX + 10), (x, fy + 124)], fill=(170, 170, 176), width=4)
        p.d.ellipse([x - 5, fy + 117, x + 5, fy + 127], outline=(170, 170, 176), width=3)
    shoes(p, brown, HAND - 8)
    return s.im, p.im


def hazel():
    """Hazel the shepherd (The Sheep Show, 2026-11-27): a moss-green knitted jumper with a cream sheep knitted on
    the front and a row of tiny hearts at the hem, a blue ribbon rosette pinned on, a brown shepherd's crook
    stitched up the back with a coil of rope, brown cord trousers with green patches and brown wellies."""
    s, p = T(), T()
    moss, cream, brown = (100, 150, 70), (245, 240, 225), (110, 75, 45)
    top(s, moss)
    s.limb_band(shade(moss, 0.8), HAND - 10, HAND)  # the ribbed cuffs

    def knit(d):  # the jumper's knit rows
        for y in range(0, H, 6):
            d.line([(0, y), (W, y)], fill=(255, 255, 255, 40), width=1)

    overlay(s, sheet(knit), 1.0)
    fx, fy, _, _ = front()
    cx, cy = fx + 64, fy + 52
    for dx, dy in ((-14, -6), (0, -10), (14, -6), (-16, 6), (0, 8), (16, 6), (-6, 0), (8, 0)):  # the sheep's fleece
        s.d.ellipse([cx + dx - 11, cy + dy - 9, cx + dx + 11, cy + dy + 9], fill=cream, outline=DARK)
    s.d.ellipse([cx + 20, cy - 12, cx + 36, cy + 2], fill=(40, 40, 44))  # the head
    s.d.ellipse([cx + 28, cy - 8, cx + 31, cy - 5], fill=WHITE)
    for x in (cx - 14, cx - 4, cx + 6, cx + 16):  # the legs
        s.d.line([(x, cy + 14), (x, cy + 24)], fill=(40, 40, 44), width=3)
    for x in range(fx + 10, fx + 120, 14):  # the row of hearts at the hem
        y = fy + UT_PX - 10
        s.d.polygon([(x, y), (x + 4, y - 4), (x + 8, y), (x + 4, y + 5)], fill=(220, 80, 90))
    s.d.ellipse([fx + 10, fy + 14, fx + 30, fy + 34], fill=(50, 90, 200), outline=DARK)  # the rosette
    s.d.ellipse([fx + 15, fy + 19, fx + 25, fy + 29], fill=(240, 200, 70))
    s.d.polygon([(fx + 14, fy + 32), (fx + 18, fy + 46), (fx + 21, fy + 34)], fill=(50, 90, 200))
    s.d.polygon([(fx + 26, fy + 32), (fx + 24, fy + 46), (fx + 20, fy + 34)], fill=(50, 90, 200))
    bx, by, _, _ = back()
    s.d.line([(bx + 40, by + 96), (bx + 40, by + 24)], fill=brown, width=6)  # the crook
    s.d.arc([bx + 40, by + 8, bx + 72, by + 40], 180, 360, fill=brown, width=6)
    s.d.line([(bx + 72, by + 24), (bx + 72, by + 32)], fill=brown, width=6)
    for k in range(4):  # the rope coil
        s.d.ellipse([bx + 70 + k * 2, by + 50 + k * 2, bx + 110 - k * 2, by + 90 - k * 2], outline=(200, 170, 110), width=3)
    legs(p, brown, HAND - 14)
    for slots in (RIGHT, LEFT):  # the cords' ribs and green knee patches
        for side in SIDES4:
            x, y, w, _ = slots[side]
            for xx in range(x + 3, x + w, 6):
                p.d.line([(xx, y), (xx, y + HAND - 14)], fill=shade(brown, 0.85), width=1)
        x, y, w, _ = slots["F"]
        p.d.rounded_rectangle([x + 14, y + 44, x + w - 15, y + 66], 5, fill=moss, outline=DARK)
    shoes(p, (60, 110, 60), HAND - 14)
    return s.im, p.im


def mohair():
    """Madame Mohair (The Sheep Show's finale, 2026-11-27): a towering hot-pink knitted gown with cable stitches,
    a white fur collar, a ball-of-yarn brooch with a needle through it, two giant knitting needles crossed on her
    back with a trailing strand of yarn, pink and white striped knitted tights and white boots."""
    s, p = T(), T()
    pink, white = (240, 110, 170), (250, 246, 240)
    top(s, pink)

    def cables(d):  # the cable stitches
        for x in range(8, W, 24):
            for y in range(0, H, 12):
                d.arc([x - 6, y, x + 6, y + 12], 300, 60, fill=(255, 190, 220, 200), width=2)
                d.arc([x - 6, y + 6, x + 6, y + 18], 120, 240, fill=(190, 70, 130, 200), width=2)

    overlay(s, sheet(cables), 1.0)
    fx, fy, _, _ = front()
    for dx in range(0, 128, 10):  # the fur collar
        s.d.ellipse([fx + dx - 4, fy - 4, fx + dx + 10, fy + 12], fill=white)
    cx, cy = fx + 92, fy + 40
    s.d.ellipse([cx - 13, cy - 13, cx + 13, cy + 13], fill=(250, 200, 80), outline=DARK)  # the yarn ball brooch
    for k in range(-2, 3):
        s.d.arc([cx - 13, cy - 13 + k * 4, cx + 13, cy + 13 + k * 4], 200, 340, fill=(200, 140, 40), width=2)
    s.d.line([(cx - 20, cy + 16), (cx + 18, cy - 18)], fill=(190, 190, 200), width=3)
    bx, by, _, _ = back()
    for a, b in (((bx + 16, by + 96), (bx + 108, by + 8)), ((bx + 16, by + 8), (bx + 108, by + 96))):  # the needles
        s.d.line([a, b], fill=(200, 200, 210), width=7)
        s.d.ellipse([b[0] - 7, b[1] - 7, b[0] + 7, b[1] + 7], fill=(250, 200, 80), outline=DARK)
    s.d.line([(bx + 64, by + 52), (bx + 50, by + 80), (bx + 70, by + 98)], fill=(250, 200, 80), width=3)  # the yarn
    legs(p, pink, HAND - 8)
    for slots in (RIGHT, LEFT):  # the striped tights
        for side in SIDES4:
            x, y, w, _ = slots[side]
            for yy in range(y + 4, y + HAND - 8, 12):
                p.d.rectangle([x, yy, x + w - 1, yy + 5], fill=white)
    shoes(p, white, HAND - 8)
    return s.im, p.im


def roxie():
    """Roxie the truck driver (The Monster Truck Rally, 2026-11-27): a red racing jacket with white shoulder
    stripes, a black flame licking up from the hem, a checkered-flag patch, a big monster truck wheel with a
    grinning face (Big Momma) on the back, black racing trousers with a red stripe and red boots."""
    s, p = T(), T()
    red, white, black = (210, 50, 40), (245, 245, 245), (34, 34, 38)
    top(s, red)
    s.limb_band(white, 6, 14)  # the shoulder stripes
    s.limb_band(black, HAND - 8, HAND)  # the cuffs
    fx, fy, _, _ = front()
    s.d.line([(fx + 64, fy + 6), (fx + 64, fy + UT_PX)], fill=black, width=3)  # the zip
    for x in range(fx, fx + 128, 16):  # the black flames up from the hem
        s.d.polygon([(x, fy + UT_PX), (x + 6, fy + UT_PX - 30), (x + 10, fy + UT_PX - 16), (x + 16, fy + UT_PX)], fill=black)
    for i in range(4):  # the checkered flag patch
        for j in range(3):
            c = white if (i + j) % 2 == 0 else black
            s.d.rectangle([fx + 84 + i * 6, fy + 18 + j * 6, fx + 89 + i * 6, fy + 23 + j * 6], fill=c)
    s.d.rectangle([fx + 84, fy + 18, fx + 107, fy + 35], outline=DARK)
    bx, by, _, _ = back()
    cx, cy = bx + 64, by + 50
    s.d.ellipse([cx - 36, cy - 36, cx + 36, cy + 36], fill=black, outline=DARK)  # the tyre
    for a in range(0, 360, 30):  # the treads
        x, y = cx + 33 * math.cos(math.radians(a)), cy + 33 * math.sin(math.radians(a))
        s.d.rectangle([x - 3, y - 3, x + 3, y + 3], fill=(70, 70, 74))
    s.d.ellipse([cx - 20, cy - 20, cx + 20, cy + 20], fill=(250, 200, 60), outline=DARK)  # the hub with a face
    s.d.ellipse([cx - 10, cy - 8, cx - 4, cy - 2], fill=black)
    s.d.ellipse([cx + 4, cy - 8, cx + 10, cy - 2], fill=black)
    s.d.arc([cx - 12, cy - 6, cx + 12, cy + 12], 20, 160, fill=black, width=3)
    legs(p, black, HAND - 8)
    p.outer_stripe(red, 0, HAND - 8)
    shoes(p, red, HAND - 8)
    return s.im, p.im


def lugnut():
    """Lugnut Lou (The Monster Truck Rally's finale, 2026-11-27): a black racing suit with yellow hazard stripes
    across the chest and sleeves, sponsor patches of his own grinning face, a giant gold lug nut medallion, a
    dented crash helmet painted on the back with LOU across it in yellow strokes, checkered racing trousers and
    yellow boots."""
    s, p = T(), T()
    black, yellow, white = (30, 30, 34), (250, 210, 40), (240, 240, 240)
    top(s, black)

    def hazard(d, x0, y0, w, h):
        for k in range(0, w - h, 14):
            d.polygon([(x0 + k, y0 + h), (x0 + k + 7, y0 + h), (x0 + k + 7 + h, y0), (x0 + k + h, y0)], fill=yellow)

    fx, fy, _, _ = front()
    hazard(s.d, fx, fy + 6, 128, 12)
    for slots in (RIGHT, LEFT):  # the hazard bands on the sleeves
        for side in SIDES4:
            x, y, w, _ = slots[side]
            s.d.rectangle([x, y + 40, x + w - 1, y + 50], fill=yellow)
            for k in range(0, w, 10):
                s.d.line([(x + k, y + 50), (x + k + 10, y + 40)], fill=black, width=3)
    for x, y in ((fx + 18, fy + 40), (fx + 94, fy + 76)):  # his own face as sponsor patches
        s.d.ellipse([x - 12, y - 12, x + 12, y + 12], fill=white, outline=DARK)
        s.d.ellipse([x - 6, y - 5, x - 2, y - 1], fill=black)
        s.d.ellipse([x + 2, y - 5, x + 6, y - 1], fill=black)
        s.d.arc([x - 7, y - 4, x + 7, y + 7], 20, 160, fill=black, width=2)
    cx, cy = fx + 64, fy + 56  # the lug nut medallion
    hexa = [(cx + 18 * math.cos(math.radians(a)), cy + 18 * math.sin(math.radians(a))) for a in range(0, 360, 60)]
    s.d.line([(fx + 40, fy + 20), (cx, cy - 18), (fx + 88, fy + 20)], fill=(220, 180, 60), width=3)
    s.d.polygon(hexa, fill=(240, 200, 70), outline=DARK)
    s.d.ellipse([cx - 7, cy - 7, cx + 7, cy + 7], fill=black)
    bx, by, _, _ = back()
    s.d.chord([bx + 20, by + 14, bx + 108, by + 100], 180, 360, fill=(200, 200, 206), outline=DARK)  # the helmet
    s.d.rectangle([bx + 20, by + 56, bx + 108, by + 70], fill=(200, 200, 206), outline=DARK)
    s.d.rectangle([bx + 40, by + 58, bx + 100, by + 68], fill=(60, 120, 160))  # the visor
    s.d.arc([bx + 70, by + 22, bx + 90, by + 40], 200, 340, fill=(120, 120, 126), width=3)  # a dent
    for k, x in enumerate((bx + 38, bx + 58, bx + 80)):  # LOU in yellow strokes
        if k == 0:
            s.d.line([(x, by + 76), (x, by + 96), (x + 12, by + 96)], fill=yellow, width=4)
        elif k == 1:
            s.d.ellipse([x, by + 76, x + 14, by + 96], outline=yellow, width=4)
        else:
            s.d.line([(x, by + 76), (x, by + 92)], fill=yellow, width=4)
            s.d.arc([x, by + 84, x + 14, by + 98], 0, 180, fill=yellow, width=4)
            s.d.line([(x + 14, by + 76), (x + 14, by + 92)], fill=yellow, width=4)

    def checks(d):
        for y in range(0, H, 8):
            for x in range(0, W, 8):
                if (x // 8 + y // 8) % 2 == 0:
                    d.rectangle([x, y, x + 7, y + 7], fill=(230, 230, 230, 255))

    legs(p, black, HAND - 8)
    overlay(p, sheet(checks), 0.55)
    shoes(p, yellow, HAND - 8)
    return s.im, p.im


def ingrid():
    """Ingrid the skate coach (The Ice Rink, 2026-11-27): an ice-blue zip fleece with white snowflakes, a
    whistle on a red lanyard, a COACH patch, a pair of crossed white skates on the back, white knitted cuffs,
    navy leggings with a white side stripe and white skate boots."""
    s, p = T(), T()
    ice, white, navy = (130, 190, 240), (248, 250, 252), (30, 40, 80)
    top(s, ice)
    s.limb_band(white, HAND - 10, HAND)  # the knitted cuffs
    fx, fy, _, _ = front()
    s.d.line([(fx + 64, fy + 4), (fx + 64, fy + UT_PX)], fill=white, width=3)  # the zip

    def flake(d, cx, cy, r, c):
        for a in range(0, 180, 60):
            dx, dy = r * math.cos(math.radians(a)), r * math.sin(math.radians(a))
            d.line([(cx - dx, cy - dy), (cx + dx, cy + dy)], fill=c, width=2)

    rng = random.Random(171)
    for _ in range(9):
        flake(s.d, fx + 8 + rng.randrange(112), fy + 50 + rng.randrange(46), 6 + rng.randrange(3), white)
    s.d.line([(fx + 40, fy), (fx + 52, fy + 40), (fx + 64, fy + 10)], fill=(210, 50, 50), width=3)  # the lanyard
    s.d.rounded_rectangle([fx + 46, fy + 38, fx + 60, fy + 46], 3, fill=(200, 200, 206), outline=DARK)  # the whistle
    s.d.rectangle([fx + 80, fy + 18, fx + 114, fy + 30], fill=navy, outline=white)  # the COACH patch
    s.d.line([(fx + 84, fy + 24), (fx + 110, fy + 24)], fill=white, width=2)
    bx, by, _, _ = back()
    for flip in (1, -1):  # the crossed skates
        cx = bx + 64
        pts = [(cx - 30 * flip, by + 20), (cx + 22 * flip, by + 76)]
        s.d.line(pts, fill=white, width=10)
        s.d.line([(cx - 36 * flip, by + 30), (cx + 16 * flip, by + 86)], fill=(170, 180, 190), width=3)  # the blade
        bx0 = cx - 30 * flip
        s.d.rounded_rectangle([bx0 - 10, by + 8, bx0 + 10, by + 34], 5, fill=white, outline=DARK)  # the boot
        for k in range(3):  # its laces
            s.d.line([(bx0 - 5, by + 14 + k * 6), (bx0 + 5, by + 14 + k * 6)], fill=(210, 50, 50), width=2)
    for _ in range(5):
        flake(s.d, bx + 10 + rng.randrange(108), by + 80 + rng.randrange(18), 4, white)
    legs(p, navy, HAND - 8)
    p.outer_stripe(white, 0, HAND - 8)
    shoes(p, white, HAND - 8)
    return s.im, p.im


def slush():
    """Slush Sullivan (The Ice Rink's finale, 2026-11-27): a flame-orange salesman's suit with a red tie, a
    sweat-stained collar, a row of thermometers clipped in the chest pocket, a big red SunDome sun badge with heat
    waves on the back, tan trousers and red shoes."""
    s, p = T(), T()
    orange, red, tan = (240, 120, 40), (200, 40, 40), (200, 170, 120)
    top(s, orange)
    fx, fy, _, _ = front()
    lapels(s, shade(orange, 0.8), 22, 30, (250, 240, 220))
    s.d.polygon([(fx + 58, fy + 4), (fx + 70, fy + 4), (fx + 68, fy + 40), (fx + 64, fy + 46), (fx + 60, fy + 40)], fill=red, outline=DARK)  # the tie
    for x in (fx + 50, fx + 78):  # the sweat stains at the collar
        s.d.ellipse([x - 8, fy + 2, x + 8, fy + 14], fill=shade(orange, 0.85))
    pocket(s, fx + 86, fy + 36, 26, 18, orange)
    for k in range(3):  # the thermometers
        x = fx + 90 + k * 8
        s.d.rectangle([x, fy + 22, x + 3, fy + 40], fill=WHITE, outline=DARK)
        s.d.ellipse([x - 2, fy + 38, x + 5, fy + 45], fill=red, outline=DARK)
        s.d.rectangle([x + 1, fy + 30 - k * 4, x + 2, fy + 40], fill=red)
    bx, by, _, _ = back()
    cx, cy = bx + 64, by + 50
    for a in range(0, 360, 30):  # the sun's rays
        x0, y0 = cx + 26 * math.cos(math.radians(a)), cy + 26 * math.sin(math.radians(a))
        x1, y1 = cx + 40 * math.cos(math.radians(a)), cy + 40 * math.sin(math.radians(a))
        s.d.line([(x0, y0), (x1, y1)], fill=(250, 200, 60), width=4)
    s.d.ellipse([cx - 24, cy - 24, cx + 24, cy + 24], fill=red, outline=DARK, width=2)
    s.d.chord([cx - 16, cy - 16, cx + 16, cy + 16], 180, 360, fill=(250, 200, 60))  # the dome
    s.d.line([(cx - 18, cy), (cx + 18, cy)], fill=(250, 200, 60), width=3)
    for k in range(3):  # the heat waves under it
        y = by + 92 + k * 0
        x = bx + 30 + k * 26
        s.d.arc([x, y - 6, x + 12, y + 6], 180, 360, fill=(250, 200, 60), width=2)
        s.d.arc([x + 12, y - 6, x + 24, y + 6], 0, 180, fill=(250, 200, 60), width=2)
    legs(p, tan, HAND - 12)
    belt(p, (90, 60, 40), GOLD)
    shoes(p, red, HAND - 12)
    return s.im, p.im


def kailani():
    """Kailani the pearl farmer (The Pearl Farm, 2026-11-27): a teal wetsuit top with a pink hibiscus print on
    one side, a white collar band, a mesh pearl-pouch on the hip, an open oyster with a pearl on the back, teal
    wetsuit legs with pink knee pads and white dive boots."""
    s, p = T(), T()
    teal, pink, white = (30, 150, 160), (240, 110, 150), (245, 245, 245)
    top(s, teal)
    s.limb_band(white, 0, 6)  # the collar band at the shoulders
    fx, fy, _, _ = front()
    s.d.rectangle([fx, fy, fx + 127, fy + 6], fill=white)
    s.d.line([(fx + 64, fy + 6), (fx + 64, fy + UT_PX)], fill=shade(teal, 0.7), width=3)  # the zip

    def flower(cx, cy, r):
        for a in range(0, 360, 72):
            x, y = cx + r * math.cos(math.radians(a)), cy + r * math.sin(math.radians(a))
            s.d.ellipse([x - r * 0.7, y - r * 0.7, x + r * 0.7, y + r * 0.7], fill=pink, outline=DARK)
        s.d.ellipse([cx - r * 0.4, cy - r * 0.4, cx + r * 0.4, cy + r * 0.4], fill=(250, 220, 80))

    for cx, cy, r in ((fx + 24, fy + 30, 9), (fx + 40, fy + 62, 7), (fx + 18, fy + 84, 6)):
        flower(cx, cy, r)
    s.d.rounded_rectangle([fx + 86, fy + 70, fx + 114, fy + 98], 6, fill=(200, 230, 230), outline=DARK)  # the pouch
    for x in range(fx + 90, fx + 112, 6):
        s.d.line([(x, fy + 72), (x, fy + 96)], fill=shade(teal, 0.8), width=1)
    for k in range(3):
        s.d.ellipse([fx + 92 + k * 7, fy + 82, fx + 98 + k * 7, fy + 88], fill=white, outline=DARK)
    bx, by, _, _ = back()
    cx, cy = bx + 64, by + 56
    s.d.chord([cx - 34, cy - 40, cx + 34, cy + 10], 180, 360, fill=(170, 150, 140), outline=DARK)  # the top shell
    s.d.chord([cx - 34, cy - 16, cx + 34, cy + 30], 0, 180, fill=(190, 170, 160), outline=DARK)  # the bottom shell
    s.d.ellipse([cx - 26, cy - 10, cx + 26, cy + 14], fill=(250, 210, 220))
    s.d.ellipse([cx - 10, cy - 8, cx + 10, cy + 12], fill=white, outline=DARK)  # the pearl
    s.d.ellipse([cx - 5, cy - 4, cx - 1, cy], fill=(255, 255, 255))
    legs(p, teal, HAND - 8)
    for slots in (RIGHT, LEFT):
        x, y, w, _ = slots["F"]
        p.d.rounded_rectangle([x + 12, y + 46, x + w - 13, y + 66], 5, fill=pink, outline=DARK)
    shoes(p, white, HAND - 8)
    return s.im, p.im


def percival():
    """Percival Pearl-Eye (The Pearl Farm's finale, 2026-11-27): a midnight-blue velvet diving tailcoat with a
    row of pearl buttons, a white cravat, a monocle-shaped brass porthole on the chest, three ropes of stolen
    pearls looped across the back and grey-striped silk trousers with shiny black boots."""
    s, p = T(), T()
    navy, white, brass = (30, 30, 80), (245, 242, 230), (210, 170, 80)
    top(s, navy)
    fx, fy, _, _ = front()
    lapels(s, shade(navy, 1.4), 22, 30, white)
    s.d.polygon([(fx + 56, fy + 4), (fx + 72, fy + 4), (fx + 68, fy + 22), (fx + 60, fy + 22)], fill=white, outline=DARK)  # the cravat
    for k in range(5):  # the pearl buttons
        y = fy + 34 + k * 13
        s.d.ellipse([fx + 60, y, fx + 68, y + 8], fill=white, outline=DARK)
    cx, cy = fx + 96, fy + 40
    s.d.ellipse([cx - 14, cy - 14, cx + 14, cy + 14], fill=brass, outline=DARK, width=2)  # the monocle porthole
    s.d.ellipse([cx - 9, cy - 9, cx + 9, cy + 9], fill=(120, 180, 200), outline=DARK)
    s.d.line([(cx - 4, cy + 14), (cx - 16, cy + 40)], fill=brass, width=2)  # its chain
    bx, by, _, _ = back()
    for k, (y0, sag) in enumerate(((by + 12, 30), (by + 30, 36), (by + 50, 40))):  # the ropes of pearls
        for i in range(13):
            t = i / 12
            x = bx + 10 + t * 108
            y = y0 + sag * 4 * t * (1 - t)
            s.d.ellipse([x - 4, y - 4, x + 4, y + 4], fill=white, outline=(150, 150, 160))
    s.d.polygon([(bx + 40, by + 100), (bx + 64, by + 84), (bx + 88, by + 100)], fill=shade(navy, 0.7))  # the tail split
    legs(p, (110, 110, 120), HAND - 8)
    for slots in (RIGHT, LEFT):  # the silk stripes
        for side in SIDES4:
            x, y, w, _ = slots[side]
            for xx in range(x + 4, x + w, 10):
                p.d.line([(xx, y), (xx, y + HAND - 8)], fill=(150, 150, 160), width=3)
    shoes(p, (20, 20, 24), HAND - 8)
    return s.im, p.im


def daisy():
    """Daisy the pony rescuer (The Pony Rescue, 2026-11-27): a red and white gingham shirt with rolled cuffs, a gold
    horseshoe patch on the chest pocket, a brown suede vest, a pony's head stitched on the back over the words of
    her rescue's sign drawn as a rosette, worn jeans with brown knee patches and brown riding boots."""
    s, p = T(), T()
    red, white, suede = (200, 50, 50), (245, 240, 235), (140, 95, 60)
    top(s, white)

    def gingham(d):
        for x in range(0, W, 12):
            d.rectangle([x, 0, x + 5, H], fill=(200, 50, 50, 150))
        for y in range(0, H, 12):
            d.rectangle([0, y, W, y + 5], fill=(200, 50, 50, 150))

    overlay(s, sheet(gingham), 1.0)
    s.limb_band(shade(red, 0.8), HAND - 18, HAND - 8)  # the rolled cuffs
    fx, fy, _, _ = front()
    s.d.rectangle([fx, fy, fx + 30, fy + UT_PX], fill=suede)  # the vest's two fronts
    s.d.rectangle([fx + 97, fy, fx + 127, fy + UT_PX], fill=suede)
    s.d.line([(fx + 30, fy), (fx + 30, fy + UT_PX)], fill=shade(suede, 0.6), width=2)
    s.d.line([(fx + 97, fy), (fx + 97, fy + UT_PX)], fill=shade(suede, 0.6), width=2)
    s.d.rectangle([fx + 40, fy + 26, fx + 62, fy + 48], fill=white, outline=DARK)  # the pocket
    s.d.arc([fx + 44, fy + 30, fx + 58, fy + 46], 140, 400, fill=(220, 170, 50), width=4)  # the gold horseshoe
    bx, by, _, _ = back()
    cx, cy = bx + 64, by + 56
    for k, r in enumerate((40, 32)):  # the rosette
        c = (220, 170, 50) if k == 0 else (60, 110, 200)
        pts = []
        for i in range(24):
            a = math.radians(i * 15)
            rr = r if i % 2 == 0 else r - 6
            pts.append((cx + rr * math.cos(a), cy + rr * math.sin(a)))
        s.d.polygon(pts, fill=c, outline=DARK)
    s.d.ellipse([cx - 22, cy - 22, cx + 22, cy + 22], fill=white, outline=DARK)
    s.d.polygon([(cx - 8, cy + 14), (cx - 10, cy - 4), (cx - 2, cy - 16), (cx + 12, cy - 12), (cx + 14, cy - 4),
                 (cx + 4, cy - 2), (cx + 4, cy + 14)], fill=(150, 100, 60), outline=DARK)  # the pony's head
    s.d.polygon([(cx - 2, cy - 16), (cx - 12, cy - 8), (cx - 10, cy + 6)], fill=(90, 55, 30))  # its mane
    s.d.ellipse([cx + 3, cy - 10, cx + 7, cy - 6], fill=DARK)
    s.d.polygon([(cx - 14, cy + 34), (cx - 6, cy + 20), (cx, cy + 34)], fill=(60, 110, 200), outline=DARK)  # the ribbons
    s.d.polygon([(cx + 14, cy + 34), (cx + 6, cy + 20), (cx, cy + 34)], fill=(60, 110, 200), outline=DARK)
    legs(p, (70, 100, 150), HAND - 8)
    for slots in (RIGHT, LEFT):
        x, y, w, _ = slots["F"]
        p.d.rounded_rectangle([x + 10, y + 44, x + w - 11, y + 66], 5, fill=(140, 95, 60), outline=DARK)  # knee patches
    shoes(p, (110, 70, 40), HAND - 30)
    return s.im, p.im


def bixby():
    """Bronco Bixby (The Pony Rescue's finale, 2026-11-27): a gaudy purple rodeo shirt with silver fringe across
    the chest, rhinestone stars, a white yoke, a coiled lasso on the back, a huge horseshoe belt
    buckle, black chaps with silver studs over blue jeans and brown boots."""
    s, p = T(), T()
    purple, silver, white = (110, 50, 150), (220, 220, 230), (240, 235, 245)
    top(s, purple)
    fx, fy, _, _ = front()
    s.d.polygon([(fx, fy), (fx + 127, fy), (fx + 127, fy + 18), (fx + 64, fy + 34), (fx, fy + 18)], fill=white,
                outline=DARK)  # the yoke
    for x in range(fx + 2, fx + 126, 6):  # the fringe under the yoke
        y0 = fy + 18 + (16 * (1 - abs(x - fx - 64) / 64))
        s.d.line([(x, y0), (x, y0 + 14)], fill=silver, width=2)
    s.limb_band(white, 0, 12)
    for cx, cy in ((fx + 24, fy + 62), (fx + 104, fy + 62), (fx + 40, fy + 92), (fx + 88, fy + 92)):
        pts = []
        for i in range(10):  # the rhinestone stars
            a = math.radians(-90 + i * 36)
            r = 9 if i % 2 == 0 else 4
            pts.append((cx + r * math.cos(a), cy + r * math.sin(a)))
        s.d.polygon(pts, fill=silver, outline=(150, 150, 170))
    for i in range(6):  # the pearl snaps
        s.d.ellipse([fx + 61, fy + 40 + i * 13, fx + 67, fy + 46 + i * 13], fill=white, outline=DARK)
    bx, by, _, _ = back()
    s.d.rectangle([bx, by, bx + 127, by + 18], fill=white)
    cx, cy = bx + 64, by + 64
    for r in (34, 27, 20):  # the coiled lasso
        s.d.ellipse([cx - r, cy - r * 0.8, cx + r, cy + r * 0.8], outline=(200, 170, 110), width=4)
    s.d.line([(cx + 20, cy + 16), (cx + 42, cy + 50)], fill=(200, 170, 110), width=4)
    legs(p, (60, 90, 150), HAND - 8)
    for slots in (RIGHT, LEFT):  # the black chaps over the jeans, with silver studs
        for side in ("F", "L", "R"):
            x, y, w, _ = slots[side]
            p.d.rectangle([x + 2, y, x + w - 3, y + HAND - 10], fill=(30, 30, 34))
            for yy in range(y + 8, y + HAND - 12, 16):
                p.d.ellipse([x + w // 2 - 3, yy, x + w // 2 + 3, yy + 6], fill=silver)
    belt(p, (60, 40, 30), GOLD, h=11)
    pfx, pfy, _, _ = TORSO["F"]
    p.d.rectangle([pfx + 50, pfy + UT_PX - 6, pfx + 78, pfy + UT_PX + 22], fill=(30, 30, 34))
    p.d.arc([pfx + 52, pfy + UT_PX - 4, pfx + 76, pfy + UT_PX + 20], 140, 400, fill=GOLD, width=5)  # the horseshoe buckle
    shoes(p, (120, 75, 40), HAND - 8)
    return s.im, p.im


def petra():
    """Petra the climbing coach (The Climbing Club, 2026-11-27): a green climbing tank top with an orange
    mountain-and-rope badge, chalk handprints on the front, a coiled orange rope slung over the back, grey
    climbing trousers with a red harness (waist belt and leg loops), an orange chalk bag on the hip and grey
    climbing shoes."""
    s, p = T(), T()
    green, orange, white = (60, 170, 110), (240, 140, 40), (245, 245, 240)
    top(s, green, sleeve=0)
    fx, fy, _, _ = front()
    cx, cy = fx + 64, fy + 40
    s.d.ellipse([cx - 20, cy - 20, cx + 20, cy + 20], fill=white, outline=DARK, width=2)  # the badge
    s.d.polygon([(cx - 14, cy + 10), (cx - 3, cy - 12), (cx + 4, cy - 2), (cx + 8, cy - 8), (cx + 15, cy + 10)],
                fill=orange, outline=DARK)
    s.d.arc([cx - 16, cy - 2, cx + 16, cy + 22], 200, 340, fill=(140, 90, 50), width=2)  # the rope
    for hx, hy in ((fx + 24, fy + 86), (fx + 98, fy + 92)):  # chalk handprints
        s.d.ellipse([hx - 7, hy - 6, hx + 7, hy + 8], fill=(235, 235, 230))
        for k in range(4):
            s.d.ellipse([hx - 8 + k * 5, hy - 14, hx - 4 + k * 5, hy - 5], fill=(235, 235, 230))
    bx, by, _, _ = back()
    cx, cy = bx + 64, by + 54
    for r in (34, 28, 22):  # the coiled rope
        s.d.ellipse([cx - r, cy - r * 0.8, cx + r, cy + r * 0.8], outline=orange, width=4)
    s.d.line([(bx + 10, by), (cx - 26, cy - 14)], fill=orange, width=4)  # slung over the shoulder
    legs(p, (120, 120, 128), HAND - 8)
    belt(p, (200, 40, 40), (180, 180, 190), h=10)  # the harness's waist belt
    for slots in (RIGHT, LEFT):  # the harness's leg loops
        for side in SIDES4:
            x, y, w, _ = slots[side]
            p.d.rectangle([x, y + 6, x + w - 1, y + 13], fill=(200, 40, 40))
    pfx, pfy, _, _ = TORSO["B"]
    p.d.rounded_rectangle([pfx + 50, pfy + UT_PX + 10, pfx + 78, pfy + UT_PX + 40], 6, fill=orange, outline=DARK)  # the chalk bag
    p.d.rectangle([pfx + 50, pfy + UT_PX + 10, pfx + 78, pfy + UT_PX + 16], fill=white)
    shoes(p, (90, 90, 96), HAND - 8)
    return s.im, p.im


def gorman():
    """Granite Gorman (The Climbing Club's finale, 2026-11-27): a glossy black tracksuit jacket with gold piping,
    his own gold mountain logo on the chest and a huge one on the back, a gold whistle and a stopwatch on
    lanyards, gold stripes down the sleeves and trousers and white trainers."""
    s, p = T(), T()
    black, gold, white = (25, 25, 30), (230, 190, 60), (245, 245, 245)
    top(s, black)
    for slots in (RIGHT, LEFT):  # the sleeve stripes
        for side in ("L", "R"):
            x, y, w, _ = slots[side]
            s.d.rectangle([x + w // 2 - 4, y, x + w // 2 + 4, y + HAND - 1], fill=gold)
    fx, fy, _, _ = front()
    s.d.line([(fx + 64, fy), (fx + 64, fy + UT_PX)], fill=gold, width=3)  # the zip
    s.d.polygon([(fx + 50, fy), (fx + 64, fy + 14), (fx + 78, fy)], fill=shade(black, 1.6))  # the collar
    s.d.polygon([(fx + 82, fy + 46), (fx + 96, fy + 24), (fx + 104, fy + 36), (fx + 110, fy + 28), (fx + 120, fy + 46)],
                fill=gold, outline=DARK)  # the logo
    s.d.line([(fx + 50, fy + 6), (fx + 40, fy + 60)], fill=white, width=2)  # the whistle's lanyard
    s.d.rounded_rectangle([fx + 32, fy + 58, fx + 46, fy + 66], 3, fill=gold, outline=DARK)
    s.d.line([(fx + 78, fy + 6), (fx + 74, fy + 72)], fill=white, width=2)  # the stopwatch's lanyard
    s.d.ellipse([fx + 66, fy + 70, fx + 82, fy + 86], fill=(200, 200, 210), outline=DARK, width=2)
    s.d.line([(fx + 74, fy + 78), (fx + 78, fy + 74)], fill=DARK, width=2)
    bx, by, _, _ = back()
    s.d.polygon([(bx + 14, by + 92), (bx + 50, by + 24), (bx + 68, by + 52), (bx + 84, by + 34), (bx + 114, by + 92)],
                fill=gold, outline=DARK, width=2)  # the big logo
    s.d.polygon([(bx + 42, by + 40), (bx + 50, by + 24), (bx + 58, by + 40)], fill=white)  # the snowcap
    legs(p, black, HAND - 8)
    for slots in (RIGHT, LEFT):
        for side in ("L", "R"):
            x, y, w, _ = slots[side]
            p.d.rectangle([x + w // 2 - 4, y, x + w // 2 + 4, y + HAND - 9], fill=gold)
    shoes(p, white, HAND - 8, sole=(200, 200, 205))
    return s.im, p.im


def lottie():
    """Lottie the carousel keeper (The Carousel, the park's first chain, 2026-11-27): a cream blouse under a
    red-and-white striped waistcoat with gold buttons, a gold carousel-horse badge, a ring of brass keys on the
    hip, a painted carousel horse on the back, navy trousers and red buckled shoes."""
    s, p = T(), T()
    cream, red, white, navy = (248, 238, 216), (210, 40, 50), (248, 244, 236), (40, 50, 100)
    top(s, cream)
    fx, fy, _, _ = front()
    for k in range(0, 128, 16):  # the striped waistcoat (front, sides and back), open at the neck
        for side in SIDES4:
            x, y, w, _ = TORSO[side]
            if k < w:
                s.d.rectangle([x + k, y + 14, x + min(k + 7, w - 1), y + UT_PX - 1], fill=red)
                s.d.rectangle([x + k + 8, y + 14, x + min(k + 15, w - 1), y + UT_PX - 1], fill=white)
    s.d.polygon([(fx + 44, fy + 14), (fx + 84, fy + 14), (fx + 64, fy + 46)], fill=cream)  # the neck's V
    buttons(s, fx + 64, fy + 56, 4, 14)
    cx, cy = fx + 96, fy + 34  # the badge: a gold horse on a pole
    s.d.ellipse([cx - 14, cy - 14, cx + 14, cy + 14], fill=GOLD, outline=DARK, width=2)
    s.d.line([(cx, cy - 12), (cx, cy + 12)], fill=DARK, width=2)
    s.d.polygon([(cx - 8, cy - 2), (cx + 6, cy - 6), (cx + 9, cy + 2), (cx - 6, cy + 5)], fill=white, outline=DARK)
    bx, by, _, _ = back()
    cx, cy = bx + 64, by + 56  # the painted horse on the back, on its striped pole
    s.d.rectangle([cx - 3, by + 16, cx + 3, by + 104], fill=GOLD, outline=DARK)
    s.d.ellipse([cx - 30, cy - 12, cx + 22, cy + 14], fill=white, outline=DARK, width=2)  # the body
    s.d.polygon([(cx + 14, cy - 8), (cx + 34, cy - 30), (cx + 42, cy - 22), (cx + 26, cy + 2)], fill=white, outline=DARK)  # neck
    s.d.polygon([(cx + 18, cy - 20), (cx + 30, cy - 36), (cx + 36, cy - 30)], fill=red)  # the mane
    s.d.line([(cx - 20, cy + 10), (cx - 30, cy + 34)], fill=DARK, width=4)  # legs
    s.d.line([(cx + 10, cy + 10), (cx + 18, cy + 34)], fill=DARK, width=4)
    s.d.rectangle([cx - 10, cy - 10, cx + 4, cy + 2], fill=red, outline=DARK)  # the saddle
    legs(p, navy, HAND - 8)
    belt(p, (90, 60, 40), GOLD, h=8)
    pfx, pfy, _, _ = TORSO["F"]
    for k in range(3):  # the key ring on the hip
        p.d.line([(pfx + 92 + k * 5, pfy + UT_PX + 12), (pfx + 90 + k * 6, pfy + UT_PX + 30)], fill=GOLD, width=3)
    p.d.ellipse([pfx + 86, pfy + UT_PX + 6, pfx + 104, pfy + UT_PX + 18], outline=GOLD, width=3)
    shoes(p, red, HAND - 8, sole=(90, 20, 30))
    return s.im, p.im


def sterling():
    """Silas Sterling (The Carousel's finale, 2026-11-27): the auctioneer's mustard-check three-piece suit, a
    brown waistcoat with a gold pocket-watch chain, a red bow tie, a LOT tag pinned on the lapel, a big gold gavel
    on the back, check trousers and spats over brown shoes."""
    s, p = T(), T()
    mustard, brown, red = (196, 150, 60), (100, 64, 36), (190, 30, 40)
    top(s, mustard)
    overlay(s, plaid_img(mustard, shade(mustard, 0.62), (240, 214, 150)), 0.7)
    fx, fy, _, _ = front()
    lapels(s, shade(mustard, 0.8), 40, 34, brown)
    s.d.polygon([(fx + 52, fy), (fx + 76, fy), (fx + 64, fy + 14)], fill=(245, 240, 228))  # the shirt collar
    tie(s, red, bow=True)
    buttons(s, fx + 64, fy + 48, 3, 14, c=GOLD, r=3)
    s.d.arc([fx + 66, fy + 52, fx + 104, fy + 84], 200, 340, fill=GOLD, width=2)  # the watch chain
    s.d.ellipse([fx + 98, fy + 66, fx + 112, fy + 80], fill=GOLD, outline=DARK, width=2)  # the watch
    tx, ty = fx + 30, fy + 22  # the LOT tag on its string
    s.d.line([(tx + 8, ty - 6), (tx + 10, ty)], fill=DARK, width=1)
    s.d.polygon([(tx, ty), (tx + 22, ty), (tx + 22, ty + 14), (tx, ty + 14)], fill=(245, 240, 228), outline=DARK)
    s.d.line([(tx + 4, ty + 7), (tx + 18, ty + 7)], fill=red, width=3)
    bx, by, _, _ = back()
    cx, cy = bx + 64, by + 54  # the gold gavel
    s.d.polygon([(cx - 6, cy - 4), (cx + 34, cy + 34), (cx + 26, cy + 42), (cx - 14, cy + 4)], fill=GOLD, outline=DARK, width=2)
    s.d.rounded_rectangle([cx - 34, cy - 30, cx + 6, cy - 2], 6, fill=GOLD, outline=DARK, width=2)
    s.d.line([(cx - 34, cy - 16), (cx + 6, cy - 16)], fill=shade(GOLD, 0.7), width=2)
    legs(p, mustard, HAND - 8)
    overlay(p, plaid_img(mustard, shade(mustard, 0.62), (240, 214, 150)), 0.7)
    shoes(p, brown, HAND - 8, sole=(50, 30, 20))
    for slots in (RIGHT, LEFT):  # the spats
        for side in SIDES4:
            x, y, w, _ = slots[side]
            p.d.rectangle([x, y + HAND - 14, x + w - 1, y + HAND - 7], fill=(236, 232, 222))
    return s.im, p.im


def wendell():
    """Wendell the park groundsman (The Wishing Fountain, the park's second chain, 2026-11-27): green work
    overalls over a yellow shirt with rolled sleeves, a round park badge with a leaf, a canvas coin pouch on the
    bib, a long-handled skimmer net across the back, and green rubber boots."""
    s, p = T(), T()
    yellow, green, canvas = (240, 200, 70), (70, 130, 70), (210, 190, 140)
    top(s, yellow, sleeve=HAND - 30)
    fx, fy, _, _ = front()
    for side in SIDES4:  # the overalls' bib and back panel
        x, y, w, _ = TORSO[side]
        if side in ("F", "B"):
            s.d.rectangle([x + 18, y + 26, x + w - 19, y + UT_PX - 1], fill=green)
    for k in (-1, 1):  # the straps
        s.d.rectangle([fx + 64 + k * 34 - 5, fy, fx + 64 + k * 34 + 5, fy + 28], fill=green)
        s.d.ellipse([fx + 64 + k * 34 - 5, fy + 22, fx + 64 + k * 34 + 5, fy + 32], fill=GOLD, outline=DARK)
    s.d.rounded_rectangle([fx + 46, fy + 48, fx + 82, fy + 76], 5, fill=canvas, outline=DARK, width=2)  # the coin pouch
    s.d.ellipse([fx + 58, fy + 56, fx + 70, fy + 68], fill=GOLD, outline=DARK)
    badge(s, fx + 30, fy + 40, 10, (245, 245, 235))
    s.d.polygon([(fx + 24, fy + 44), (fx + 30, fy + 32), (fx + 36, fy + 44)], fill=green)  # its leaf
    bx, by, _, _ = back()
    s.d.line([(bx + 22, by + 96), (bx + 90, by + 30)], fill=(150, 110, 70), width=6)  # the skimmer's handle
    s.d.ellipse([bx + 82, by + 6, bx + 114, by + 34], fill=(200, 204, 210), outline=(90, 90, 96), width=3)  # its net
    for k in range(4):
        s.d.line([(bx + 87 + k * 7, by + 10), (bx + 87 + k * 7, by + 30)], fill=(150, 150, 156), width=1)
    legs(p, green, HAND - 30)
    shoes(p, (50, 110, 60), HAND - 30, sole=(30, 60, 36))  # the rubber boots, to the knee
    return s.im, p.im


def mint():
    """Mortimer Mint (The Wishing Fountain's finale, 2026-11-27): the coin collector's bottle-green velvet frock
    coat with a row of gold coin buttons, a gold-coin sash, a jeweller's loupe on a chain, a coin-dotted
    waistcoat, a giant gold coin with a leaf stamped on the back, grey pinstripe trousers and black shoes."""
    s, p = T(), T()
    bottle, gold, grey = (30, 80, 60), (230, 190, 60), (110, 112, 120)
    top(s, bottle)
    fx, fy, _, _ = front()
    lapels(s, shade(bottle, 1.3), 30, 30, (120, 30, 40))
    for k in range(5):  # coin dots on the waistcoat
        for j in (-1, 1):
            cx, cy = fx + 64 + j * 6, fy + 8 + k * 6
            s.d.ellipse([cx - 2, cy - 2, cx + 2, cy + 2], fill=gold)
    for k in range(5):  # the coin buttons
        y = fy + 40 + k * 14
        s.d.ellipse([fx + 56, y, fx + 72, y + 12], fill=gold, outline=DARK, width=2)
        s.d.ellipse([fx + 60, y + 3, fx + 68, y + 9], outline=shade(gold, 0.7), width=1)
    s.d.line([(fx + 8, fy + 4), (fx + 120, fy + 100)], fill=shade(gold, 0.85), width=10)  # the sash
    for k in range(6):
        t = k / 5
        cx, cy = fx + 8 + t * 112, fy + 4 + t * 96
        s.d.ellipse([cx - 6, cy - 6, cx + 6, cy + 6], fill=gold, outline=DARK)
    s.d.line([(fx + 96, fy + 20), (fx + 104, fy + 46)], fill=gold, width=2)  # the loupe's chain
    s.d.ellipse([fx + 96, fy + 44, fx + 112, fy + 60], fill=(180, 220, 230), outline=DARK, width=3)
    bx, by, _, _ = back()
    cx, cy = bx + 64, by + 56  # the giant coin
    s.d.ellipse([cx - 40, cy - 40, cx + 40, cy + 40], fill=gold, outline=DARK, width=3)
    s.d.ellipse([cx - 32, cy - 32, cx + 32, cy + 32], outline=shade(gold, 0.7), width=3)
    s.d.polygon([(cx, cy - 20), (cx + 14, cy), (cx, cy + 22), (cx - 14, cy)], fill=shade(gold, 0.72))  # the leaf
    s.d.line([(cx, cy - 16), (cx, cy + 18)], fill=gold, width=2)
    legs(p, grey, HAND - 8)
    for slots in (RIGHT, LEFT):  # the pinstripes
        for side in SIDES4:
            x, y, w, _ = slots[side]
            for xx in range(x + 5, x + w, 9):
                p.d.line([(xx, y), (xx, y + HAND - 8)], fill=(150, 152, 160), width=1)
    shoes(p, (24, 24, 28), HAND - 8)
    return s.im, p.im


def olive():
    """Olive the bandleader (The Summer Concert, the park's third chain, 2026-11-27): a red bandleader's jacket with
    gold braid frogging across the chest, gold shoulder boards and cuffs, white trousers with a red stripe, black
    boots, and a gold lyre on the back."""
    s, p = T(), T()
    red, white = (200, 40, 50), (245, 242, 236)
    top(s, red)
    fx, fy, _, _ = front()
    for k in range(5):  # the frogging: gold braid bars with a button at each end
        y = fy + 22 + k * 14
        s.d.line([(fx + 34, y), (fx + 94, y)], fill=GOLD, width=3)
        for x in (fx + 34, fx + 94):
            s.d.ellipse([x - 4, y - 4, x + 4, y + 4], fill=GOLD, outline=DARK)
    s.d.line([(fx + 64, fy), (fx + 64, fy + UT_PX)], fill=shade(red, 0.7), width=2)  # the jacket's front edge
    for x in (fx + 2, fx + 98):  # the shoulder boards
        s.d.rectangle([x, fy, x + 28, fy + 8], fill=GOLD, outline=DARK)
    for slots in (RIGHT, LEFT):  # gold cuffs
        for side in SIDES4:
            x, y, w, _ = slots[side]
            s.d.rectangle([x, y + HAND - 12, x + w - 1, y + HAND - 4], fill=GOLD)
    bx, by, _, _ = back()
    cx, cy = bx + 64, by + 52  # the lyre
    s.d.arc([cx - 30, cy - 34, cx - 2, cy + 26], 100, 260, fill=GOLD, width=6)
    s.d.arc([cx + 2, cy - 34, cx + 30, cy + 26], 280, 80, fill=GOLD, width=6)
    s.d.rectangle([cx - 22, cy + 22, cx + 22, cy + 30], fill=GOLD, outline=DARK)
    s.d.rectangle([cx - 26, cy - 34, cx + 26, cy - 28], fill=GOLD, outline=DARK)
    for k in range(-2, 3):
        s.d.line([(cx + k * 6, cy - 28), (cx + k * 6, cy + 22)], fill=(250, 240, 200), width=1)
    legs(p, white, HAND - 30)
    for slots in (RIGHT, LEFT):  # the red stripe down each leg's outside
        x, y, w, _ = slots["L"] if slots is LEFT else slots["R"]
        p.d.rectangle([x + w // 2 - 4, y, x + w // 2 + 4, y + HAND - 30], fill=red)
    shoes(p, (24, 24, 28), HAND - 30)  # tall black boots
    return s.im, p.im


def prim():
    """Prudence Prim (The Summer Concert's finale, 2026-11-27): the Noise Warden's lilac skirt suit with covered
    buttons, a pearl necklace, a silver ear trumpet on a chain, a giant crossed-out music note on the back, a lilac
    knee skirt over pale stockings and lilac shoes."""
    s, p = T(), T()
    lilac, pale = (170, 140, 200), (236, 226, 214)
    top(s, lilac)
    fx, fy, _, _ = front()
    lapels(s, shade(lilac, 1.15), 34, 30, (245, 242, 236))
    for k in range(9):  # the pearls
        a = 3.14159 * (0.15 + 0.7 * k / 8)
        import math
        x, y = fx + 64 - math.cos(a) * 26, fy + 2 + math.sin(a) * 22
        s.d.ellipse([x - 3, y - 3, x + 3, y + 3], fill=(250, 248, 240), outline=(180, 176, 170))
    buttons(s, fx + 64, fy + 46, 3, 16, c=shade(lilac, 0.75), r=4)
    s.d.line([(fx + 96, fy + 30), (fx + 104, fy + 52)], fill=(200, 202, 210), width=2)  # the ear trumpet's chain
    s.d.polygon([(fx + 98, fy + 54), (fx + 118, fy + 46), (fx + 118, fy + 74)], fill=(200, 202, 210), outline=DARK)
    bx, by, _, _ = back()
    cx, cy = bx + 64, by + 52  # the crossed-out note
    s.d.ellipse([cx - 40, cy - 40, cx + 40, cy + 40], fill=(250, 248, 240), outline=(190, 40, 50), width=6)
    s.d.ellipse([cx - 16, cy + 6, cx + 2, cy + 20], fill=DARK)
    s.d.rectangle([cx - 1, cy - 26, cx + 3, cy + 14], fill=DARK)
    s.d.polygon([(cx + 3, cy - 26), (cx + 18, cy - 16), (cx + 18, cy - 10), (cx + 3, cy - 18)], fill=DARK)
    s.d.line([(cx - 28, cy - 28), (cx + 28, cy + 28)], fill=(190, 40, 50), width=7)
    legs(p, pale, HAND - 8)
    p.torso(lilac, UT_PX - 4, 128, 1.0, 0.86)
    for slots in (RIGHT, LEFT):  # the knee skirt over the legs' tops
        for side in SIDES4:
            x, y, w, _ = slots[side]
            p.d.rectangle([x, y, x + w - 1, y + 40], fill=shade(lilac, 0.95))
    shoes(p, lilac, HAND - 8)
    return s.im, p.im


def greta():
    """Greta the chess champ (The Chess Tables, the park's fourth chain, 2026-11-27): a blue cardigan over a white
    blouse, a gold chess-knight brooch, a small chessboard on the back, brown trousers and brown shoes."""
    s, p = T(), T()
    blue, white, brown = (60, 110, 170), (245, 242, 236), (110, 76, 50)
    top(s, blue)
    fx, fy, _, _ = front()
    vneck(s, white, depth=46, wd=26)
    buttons(s, fx + 64, fy + 56, 3, 14, c=white, r=3)
    cx, cy = fx + 32, fy + 34  # the knight brooch
    s.d.ellipse([cx - 10, cy - 10, cx + 10, cy + 10], fill=GOLD, outline=DARK, width=2)
    s.d.polygon([(cx - 4, cy + 6), (cx - 4, cy - 2), (cx + 2, cy - 7), (cx + 5, cy - 3), (cx + 1, cy - 1), (cx + 3, cy + 6)],
                fill=DARK)
    bx, by, _, _ = back()
    checker(s, bx + 32, by + 22, 64, 64, (245, 242, 236), (30, 30, 36), sq=8)  # the chessboard
    s.d.rectangle([bx + 31, by + 21, bx + 96, by + 86], outline=GOLD, width=2)
    legs(p, brown, HAND - 8)
    shoes(p, shade(brown, 0.7), HAND - 8)
    return s.im, p.im


def gambit():
    """Lionel Gambit (The Chess Tables' finale, 2026-11-27): the Grandmaster's black-and-white checked waistcoat over a
    white shirt with black sleeves, a black bow tie, a gold king on a chain, a giant chess knight on the back, black
    trousers with a white side stripe and black shoes."""
    s, p = T(), T()
    black, white = (30, 30, 36), (245, 242, 236)
    top(s, black)
    fx, fy, _, _ = front()
    checker(s, fx + 22, fy + 16, 84, UT_PX - 16, white, black, sq=10)  # the checked waistcoat
    s.d.polygon([(fx + 44, fy), (fx + 84, fy), (fx + 64, fy + 30)], fill=white)  # the shirt collar
    tie(s, black, bow=True)
    s.d.line([(fx + 80, fy + 34), (fx + 96, fy + 56)], fill=GOLD, width=2)  # the gold king's chain
    kx, ky = fx + 98, fy + 58
    s.d.rectangle([kx - 6, ky + 6, kx + 6, ky + 22], fill=GOLD, outline=DARK)
    s.d.ellipse([kx - 6, ky - 2, kx + 6, ky + 10], fill=GOLD, outline=DARK)
    s.d.line([(kx, ky - 8), (kx, ky)], fill=GOLD, width=2)
    s.d.line([(kx - 3, ky - 5), (kx + 3, ky - 5)], fill=GOLD, width=2)
    bx, by, _, _ = back()
    cx, cy = bx + 64, by + 54  # the knight
    s.d.polygon([(cx - 22, cy + 34), (cx - 22, cy + 6), (cx - 10, cy - 18), (cx + 4, cy - 34), (cx + 10, cy - 24),
                 (cx + 26, cy - 8), (cx + 22, cy + 2), (cx + 6, cy - 2), (cx + 14, cy + 34)], fill=white, outline=GOLD)
    s.d.ellipse([cx - 2, cy - 18, cx + 4, cy - 12], fill=black)
    s.d.rectangle([cx - 30, cy + 34, cx + 22, cy + 42], fill=white, outline=GOLD)
    legs(p, black, HAND - 8)
    for slots in (RIGHT, LEFT):  # the side stripe
        x, y, w, _ = slots["L"] if slots is LEFT else slots["R"]
        p.d.rectangle([x + w // 2 - 3, y, x + w // 2 + 3, y + HAND - 8], fill=white)
    shoes(p, (14, 14, 18), HAND - 8)
    return s.im, p.im


PEOPLE = {
    "Gus": gus, "Benny": benny, "Scoops": scoops, "Dot": dot, "Nell": nell, "Pearl": pearl, "Brick": brick,
    "Vanta": vanta, "Nora": nora, "Okafor": okafor, "Ruth": ruth, "Moth": moth, "Tess": tess, "Kiko": kiko,
    "Wren": wren, "Toby": toby, "Flint": flint, "Finn": finn, "Dace": dace, "Ambrose": ambrose, "Hoshi": hoshi,
    "HeadmasterHalo": halo, "Redline": redline, "MasqueARade": masque, "HarvestKing": harvest_king,
    "Bramblebeast": bramblebeast, "CaptainBrine": brine, "Pitboss": pitboss, "Tidewright": tidewright,
    "Vesper": vesper, "Catchpole": catchpole, "Scorch": scorch, "Censor": censor, "Holloway": holloway,
    "Voidhound": voidhound, "Morrow": morrow, "Clawback": clawback, "Gale": gale,
    # the one-side chains (2026-11-22): Night Shift's nurse and the Night Doctor, The Double Cross's driver and
    # Marshal Brass
    "Rosa": rosa, "Tilly": tilly, "NightDoctor": night_doctor, "MarshalBrass": marshal_brass,
    "Penny": penny, "Juniper": juniper, "Roxy": roxy, "Superfan": superfan, "Wrecker": wrecker,
    "Glitterbomb": glitterbomb,
    # The Curfew Bell (Old Town district chain, 2026-11-23): the lamplighter and the Bellman
    "Ines": ines, "Bellman": bellman,
    # The Iron Tide (Docks district chain, 2026-11-23): the crane operator and the Harbourmaster
    "Marisol": marisol, "Harbourmaster": harbourmaster,
    # The Glass Ghost (Uptown district chain, 2026-11-23): the night guard and the Architect
    "Des": des, "Architect": architect,
    # The Perfect Street (Suburbs district chain, 2026-11-23): Milo and the President
    "Milo": milo, "Primrose": primrose,
    # The Low Tide (Coast district chain, 2026-11-23): the lifeguard and the Beachcomber
    "Bree": bree, "Beachcomber": beachcomber,
    # The Blue Ribbon (Farmland district chain, 2026-11-23): Granny Odessa and the Seed Baron
    "Odessa": odessa, "Thrapp": thrapp,
    # The Last Train (Downtown district chain, 2026-11-23): Rico the busker and the Conductor
    "Rico": rico, "Conductor": conductor,
    # The Rockfall (Old Quarry district chain, 2026-11-23): the blaster and the Surveyor
    "Hollis": hollis, "Surveyor": surveyor,
    # Fathom's Finds (Underwater district chain, 2026-11-23): the salvage diver and the Salvage King
    "Juno": juno, "SalvageKing": salvage_king,
    # The Market Crash (Uptown district chain, 2026-11-23): the Exchange runner and the Crasher
    "Priya": priya, "Crasher": crasher,
    # The Grey Harbour (Docks district chain, 2026-11-23): the tug captain and the Fogmaker
    "Ludo": ludo, "Fogmaker": fogmaker,
    # The Sweet Shop War (Old Town district chain, 2026-11-23): the baker and the Confectioner
    "Fenn": fenn, "Confectioner": confectioner,
    # Off the Air (Radio Hill district chain, 2026-11-23): the DJ and the Static
    "Kofi": kofi, "Static": static_king,
    # The Lost Pets (Suburbs district chain, 2026-11-23): the vet and the Kennel King
    "Bea": bea, "KennelKing": kennel_king,
    # The Gull King (Coast district chain, 2026-11-23): the fishmonger and the Gull King
    "Mags": mags, "GullKing": gull_king,
    # The Crop Circles (Farmland district chain, 2026-11-23): the farmer and the Saucerman
    "Clem": clem, "Saucerman": saucerman,
    # The Big Dig (Old Quarry district chain, 2026-11-23): the fossil student and the Fossil Queen
    "Rory": rory, "FossilQueen": fossil_queen,
    # The Glow Reef (Underwater district chain, 2026-11-23): the reef keeper and the Angler
    "Coralie": marlo, "Angler": angler,
    # The Forgeries (Uptown district chain, 2026-11-23): the gallery guide and the Forger
    "Odile": odile, "Forger": forger,
    # The Lost Letters (Old Town district chain, 2026-11-24): the postie and the Postmaster
    "Hattie": hattie, "Postmaster": postmaster,
    # The Firebug (Downtown district chain, 2026-11-24): the firefighter and the Firebug
    "Dex": dex, "Firebug": firebug,
    # The Kite Festival (Radio Hill district chain, 2026-11-24): the kite maker and the Sky Baron
    "Suki": suki, "SkyBaron": sky_baron,
    # The Bottle Maps (Coast district chain, 2026-11-24): the turtle ranger and Captain Goldtooth
    "Tali": tali, "Goldtooth": goldtooth,
    # The County Fair (Farmland district chain, 2026-11-24): the ride man and Madame Oriel
    "Hank": hank, "Oriel": oriel,
    # The Hollow Ghost (Suburbs district chain, 2026-11-24): the new kid and the Hollow Ghost
    "Wes": wes, "HollowGhost": hollow_ghost,
    # The Crystal Vein (Old Quarry district chain, 2026-11-24): the rock hound and Lady Facet
    "Ozzie": ozzie, "Facet": facet,
    # The Whale Song (Underwater district chain, 2026-11-24): the whale watcher and the Barnacle Baron
    "Ana": ana, "Barnacle": barnacle,
    # The Lost Reel (Old Town district chain, 2026-11-24): the projectionist and the Critic
    "Benji": benji, "Critic": critic,
    # The Sandcastle Contest (Coast district chain, 2026-11-24): the sand sculptor and Sir Sandford Gritt
    "Kai": kai, "Gritt": gritt,
    # The Honey Heist (Farmland district chain, 2026-11-25): the beekeeper and Baroness Buzz
    "Abe": abe, "Buzz": buzz,
    # The Science Fair (Suburbs district chain, 2026-11-26): the kid inventor and Doctor Dazzle
    "Theo": theo, "Dazzle": dazzle,
    # The Stargazers (Radio Hill district chain, 2026-11-26): the stargazer and Mister Meteor
    "Luna": luna, "Meteor": meteor,
    # The Rock Concert (Old Quarry district chain, 2026-11-26): the roadie and Maxx Volume
    "Jojo": jojo, "Volume": volume,
    # The Kelp Forest (Underwater district chain, 2026-11-26): the kelp farmer and Admiral Dredge
    "Isla": isla, "Dredge": dredge,
    # The Seal Rescue (Coast district chain, 2026-11-26): the seal rescuer and Duke Undertow
    "Remy": remy, "Undertow": undertow,
    # The Corn Maze (Farmland district chain, 2026-11-26): the maze keeper and Baron Von Husk
    "Peggy": peggy, "Husk": husk,
    # The Big Parade (Downtown district chain, 2026-11-26): the parade marshal and Count Confetti
    "Ramon": ramon, "Confetti": confetti,
    # The Puppet Show (Old Town district chain, 2026-11-26): the puppeteer and Madame Marionette
    "Otto": otto, "Marionette": marionette,
    # The Surf Contest (Coast district chain, 2026-11-26): the surf coach and Wipeout Wade
    "Lani": lani, "Wade": wade,
    # The Night Market (Docks district chain, 2026-11-26): the stall cook and Franchise Frank
    "Rocco": rocco, "Frank": frank,
    # The Glass Sub (Underwater district chain, 2026-11-27): the sub pilot and Bilgewater Bram
    "Delphine": delphine, "Bram": bram,
    # The Sheep Show (Farmland district chain, 2026-11-27): the shepherd and Madame Mohair
    "Hazel": hazel, "Mohair": mohair,
    # The Monster Truck Rally (Old Quarry district chain, 2026-11-27): the truck driver and Lugnut Lou
    "Roxie": roxie, "Lugnut": lugnut,
    # The Ice Rink (Farmland district chain, 2026-11-27): the skate coach and Slush Sullivan
    "Ingrid": ingrid, "Slush": slush,
    # The Pearl Farm (Underwater district chain, 2026-11-27): the pearl farmer and Percival Pearl-Eye
    "Kailani": kailani, "Percival": percival,
    # The Pony Rescue (Farmland district chain, 2026-11-27): Daisy the pony rescuer and Bronco Bixby
    "Daisy": daisy, "Bixby": bixby,
    # The Climbing Club (Old Quarry district chain, 2026-11-27): Petra the climbing coach and Granite Gorman
    "Petra": petra, "Gorman": gorman,
    # The Carousel (the park's first chain, 2026-11-27): Lottie the carousel keeper and Silas Sterling
    "Lottie": lottie, "Sterling": sterling,
    "Wendell": wendell, "Mint": mint,
    "Olive": olive, "Prim": prim,
    "Greta": greta, "Gambit": gambit,
    # the famous fakes (finale villains too: Config.SideQuests.finale.enemies)
    "Radiant": radiant, "Bulwark": bulwark, "Skylance": skylance,
    # Act 3 (missions lane, 2026-11-23): the gatekeepers' Mk II suits and Crane's body of stolen powers
    "RadiantMk2": radiant_mk2, "BulwarkMk2": bulwark_mk2, "SkylanceMk2": skylance_mk2, "CraneStolen": crane_stolen,
}

# Their faces (faces.py numbers: brow thickness, arch, tilt; eye half width, half height, tilt, lid, lash; iris;
# mouth width, curve, lift, lip weight; extras), where the six shared faces do not fit
BASE = dict(stubble=False, scar=False, freckles=False, cheek=1.0)
FACES = {
    "Gus": dict(BASE, brow=(92, 40, 22), eye=(160, 58, 0, 24, 30), iris=(90, 100, 110), mouth=(420, -10, 0, 0.9),
                stubble=True, cheek=1.2, wrinkles=0.9),
    "Nell": dict(BASE, brow=(70, 50, 12), eye=(165, 60, 6, 16, 40), iris=(70, 120, 160), mouth=(400, 14, 30, 0.8),
                 scar=True, wrinkles=1.0),
    "Brick": dict(BASE, brow=(88, 24, 24), eye=(160, 56, 0, 20, 28), iris=(90, 70, 50), mouth=(440, -4, 20, 1.0),
                  stubble=True, scar=True, bump=True, wrinkles=0.5, cheek=1.4),
    "Ruth": dict(BASE, brow=(52, 90, 0), eye=(165, 66, 4, 10, 40), iris=(120, 90, 60), mouth=(420, 40, 10, 0.8),
                 wrinkles=1.0, glasses=(150, 110, 60)),
    "Moth": dict(BASE, brow=(48, 110, 4), eye=(170, 64, 14, 22, 70), iris=(120, 80, 140), mouth=(380, 20, 30, 0.9),
                 wrinkles=0.8, lashes=True, mole=True),
    "Ambrose": dict(BASE, brow=(70, 90, 0), eye=(165, 62, 10, 14, 40), iris=(80, 140, 200), mouth=(460, 50, 20, 0.9),
                    wrinkles=0.9),
    "Hoshi": dict(BASE, brow=(60, 30, -6), eye=(165, 40, 0, 30, 20), iris=(70, 60, 50), mouth=(380, 16, 0, 0.7),
                  wrinkles=1.0),
    "Wren": dict(BASE, brow=(48, 100, -4), eye=(175, 96, 4, 0, 30), iris=(120, 80, 50), mouth=(340, 40, 0, 1.0),
                 cheek=0.6),
    "Toby": dict(BASE, brow=(46, 110, -6), eye=(180, 100, 2, 0, 24), iris=(90, 140, 200), mouth=(300, -8, 0, 1.0),
                 freckles=True, cheek=0.5),
    "Finn": dict(BASE, brow=(50, 90, 0), eye=(175, 92, 4, 0, 30), iris=(80, 150, 120), mouth=(360, 60, 20, 1.0),
                 freckles=True, cheek=0.6),
    "Flint": dict(BASE, brow=(60, 60, 18), eye=(170, 80, 10, 6, 40), iris=(180, 120, 60), mouth=(380, 8, 30, 1.0),
                  freckles=True, plaster=True, cheek=0.8),
    "Kiko": dict(BASE, brow=(54, 80, 10), eye=(175, 90, 14, 0, 50), iris=(60, 50, 40), mouth=(340, 40, 0, 1.0),
                 cheek=0.6),
    "Vesper": dict(BASE, brow=(46, 110, 6), eye=(178, 82, 14, 4, 80), iris=(200, 150, 255), mouth=(400, 20, 20, 1.3),
                   lashes=True, mole=True, cheek=1.1),
    "Pitboss": dict(BASE, brow=(96, 20, 30), eye=(160, 56, 6, 24, 30), iris=(255, 140, 60), mouth=(500, 46, 60, 1.2),
                    stone=True, cheek=1.5),
    "Tidewright": dict(BASE, brow=(90, 20, 30), eye=(170, 60, 0, 0, 0), iris=(120, 255, 230), mouth=(400, 0, 0, 0.0),
                       machine=(200, 150, 80), glow=(120, 255, 230)),
    "Holloway": dict(BASE, brow=(56, 40, 22), eye=(170, 58, 10, 24, 46), iris=(150, 205, 230), mouth=(380, -10, 0, 0.6),
                     wrinkles=0.6, cheek=1.4),
    # the famous fakes: a famous face each (the city knows them from posters), so a fake never looks like a grunt
    # with the same shared face; each cracks to the metal under it once unmasked
    "Radiant": dict(BASE, brow=(58, 80, -2), eye=(172, 70, 6, 8, 40), iris=(225, 160, 40), mouth=(470, 56, 24, 1.0),
                    cheek=1.0),
    "Bulwark": dict(BASE, brow=(104, 18, 22), eye=(160, 50, 0, 26, 26), iris=(80, 140, 210), mouth=(450, -6, 10, 1.1),
                    stubble=True, cheek=1.5, bump=True),
    "Skylance": dict(BASE, brow=(48, 96, 16), eye=(176, 76, 16, 4, 76), iris=(40, 210, 235), mouth=(360, 22, 44, 1.1),
                     lashes=True, cheek=0.9),
}
# the on-body preview's skin, hair and face per person (their look's skin and hair; a stock face by its visage)
K = [None, (255, 224, 196), (241, 194, 160), (224, 172, 130), (198, 140, 100), (160, 105, 70), (120, 78, 52),
     (86, 56, 38), (60, 40, 28), (255, 236, 220), (250, 214, 186)]
STONE, METAL, GLOW = (150, 140, 130), (170, 175, 185), (255, 170, 60)
SILVER, BLACKH, CHOC, WHITEH = (190, 192, 200), (24, 24, 28), (80, 50, 30), (240, 240, 240)
PREVIEW = {
    "Gus": (K[4], SILVER, "Gus"), "Benny": (K[5], BLACKH, "Hero"), "Scoops": (K[5], CHOC, "Rookie"),
    "Dot": (K[3], CHOC, "Hero"), "Nell": (K[4], WHITEH, "Nell"), "Pearl": (K[6], BLACKH, "Hero"),
    "Brick": (K[6], SILVER, "Brick"), "Vanta": (K[5], SILVER, "Cold"), "Nora": (K[4], CHOC, "Hero"),
    "Okafor": (K[7], BLACKH, "Hero"), "Ruth": (K[2], WHITEH, "Ruth"), "Moth": (K[4], SILVER, "Moth"),
    "Tess": (K[5], BLACKH, "Rookie"), "Kiko": (K[10], BLACKH, "Kiko"), "Wren": ((160, 110, 80), (40, 28, 24), "Wren"),
    "Toby": (K[1], (230, 170, 70), "Toby"), "Flint": (K[3], (200, 90, 40), "Flint"), "Finn": (K[4], CHOC, "Finn"),
    "Dace": (K[5], BLACKH, "Hero"), "Ambrose": (K[3], WHITEH, "Ambrose"), "Hoshi": (K[2], SILVER, "Hoshi"),
    "HeadmasterHalo": (K[3], (200, 170, 90), "Stern"), "Redline": (K[5], (200, 40, 40), "Sharp"),
    "MasqueARade": (K[2], (90, 30, 120), "Sharp"), "HarvestKing": (K[4], SILVER, "Stern"),
    "Bramblebeast": (GLOW, (60, 140, 60), "Sharp"), "CaptainBrine": (K[3], WHITEH, "Scarred"),
    "Pitboss": (STONE, BLACKH, "Pitboss"), "Tidewright": (METAL, (160, 230, 210), "Tidewright"),
    "Vesper": (K[10], WHITEH, "Vesper"), "Catchpole": (K[4], CHOC, "Sharp"), "Scorch": (K[3], (230, 70, 30), "Scarred"),
    "Censor": (K[9], BLACKH, "Cold"), "Holloway": (K[2], SILVER, "Holloway"), "Voidhound": (METAL, (40, 44, 60), "Cold"),
    "Morrow": (K[9], BLACKH, "Sharp"), "Clawback": (K[4], CHOC, "Scarred"), "Gale": (K[3], (55, 58, 66), "Sharp"),
    "Radiant": (K[2], (235, 195, 80), "Radiant"), "Bulwark": (K[6], BLACKH, "Bulwark"),
    "Skylance": (K[3], (150, 90, 210), "Skylance"),
    "RadiantMk2": (K[2], (235, 195, 80), "Radiant"), "BulwarkMk2": (K[6], BLACKH, "Bulwark"),
    "SkylanceMk2": (K[3], (60, 90, 220), "Skylance"), "CraneStolen": (K[1], (110, 70, 40), "Sharp"),
    "Rosa": (K[5], BLACKH, "Hero"), "Tilly": (K[2], (200, 70, 40), "Sharp"),
    "NightDoctor": (K[2], BLACKH, "Cold"), "MarshalBrass": (K[4], CHOC, "Scarred"),
    "Penny": (K[2], (240, 210, 110), "Hero"), "Juniper": (K[3], (190, 60, 40), "Hero"),
    "Roxy": (K[6], BLACKH, "Sharp"), "Superfan": (K[3], (240, 210, 110), "Sharp"),
    "Wrecker": (K[3], BLACKH, "Scarred"), "Glitterbomb": (K[5], (200, 170, 240), "Sharp"),
    "Ines": (K[3], (90, 60, 40), "Hero"), "Bellman": (K[2], SILVER, "Stern"),
    "Marisol": (K[4], (40, 30, 25), "Hero"), "Harbourmaster": (K[5], SILVER, "Stern"),
    "Des": (K[6], BLACKH, "Hero"), "Architect": (K[2], BLACKH, "Cold"),
    "Milo": (K[2], (200, 120, 60), "Hero"), "Primrose": (K[1], SILVER, "Stern"),
    "Bree": (K[4], BLACKH, "Hero"), "Beachcomber": (K[3], SILVER, "Stern"),
    "Odessa": (K[7], SILVER, "Hero"), "Thrapp": (K[2], BLACKH, "Sharp"),
    "Rico": (K[6], BLACKH, "Hero"), "Conductor": (K[5], SILVER, "Stern"),
    "Hollis": (K[2], SILVER, "Stern"), "Surveyor": (K[3], (110, 70, 40), "Sharp"),
    "Juno": (K[6], BLACKH, "Hero"), "SalvageKing": (K[2], (120, 80, 45), "Sharp"),
    "Priya": (K[5], (120, 75, 45), "Hero"), "Crasher": (K[1], (250, 240, 200), "Sharp"),
    "Ludo": (K[2], SILVER, "Stern"), "Fogmaker": (K[1], BLACKH, "Sharp"),
    "Fenn": (K[1], (190, 100, 60), "Hero"), "Confectioner": (K[2], (190, 160, 230), "Sharp"),
    "Kofi": (K[6], BLACKH, "Hero"), "Static": (K[2], BLACKH, "Sharp"),
    "Bea": (K[3], (200, 120, 60), "Hero"), "KennelKing": (K[1], BLACKH, "Stern"),
    "Mags": (K[2], SILVER, "Hero"), "GullKing": (K[1], (250, 240, 200), "Sharp"),
    "Clem": (K[3], SILVER, "Hero"), "Saucerman": (K[1], (120, 90, 220), "Sharp"),
    "Rory": (K[5], (60, 40, 30), "Hero"), "FossilQueen": (K[1], (130, 30, 30), "Sharp"),
    "Coralie": (K[4], (50, 35, 25), "Hero"), "Angler": (K[2], BLACKH, "Sharp"),
    "Odile": (K[2], (60, 40, 30), "Hero"), "Forger": (K[1], BLACKH, "Sharp"),
    "Hattie": (K[3], (200, 90, 40), "Hero"), "Postmaster": (K[1], (110, 70, 40), "Sharp"),
    "Dex": (K[4], (30, 25, 25), "Hero"), "Firebug": (K[1], (30, 25, 25), "Sharp"),
    "Suki": (K[2], (25, 25, 28), "Hero"), "SkyBaron": (K[1], (25, 25, 28), "Sharp"),
    "Tali": (K[4], (25, 25, 28), "Hero"), "Goldtooth": (K[1], (25, 25, 28), "Sharp"),
    "Hank": (K[2], (120, 80, 50), "Hero"), "Oriel": (K[1], (25, 25, 28), "Sharp"),
    "Wes": (K[2], (230, 200, 120), "Hero"), "HollowGhost": (K[1], (40, 40, 45), "Sharp"),
    "Ozzie": (K[3], (110, 70, 40), "Hero"), "Facet": (K[2], (30, 30, 35), "Sharp"),
    "Ana": (K[3], (180, 150, 220), "Hero"), "Barnacle": (K[2], (110, 70, 40), "Sharp"),
    "Benji": (K[4], (40, 30, 25), "Hero"), "Critic": (K[1], (30, 30, 35), "Sharp"),
    "Kai": (K[2], (230, 200, 120), "Hero"), "Gritt": (K[3], (230, 200, 120), "Sharp"),
    "Abe": (K[3], (235, 235, 230), "Hero"), "Buzz": (K[2], (240, 230, 200), "Sharp"),
    "Theo": (K[4], (30, 30, 35), "Hero"), "Dazzle": (K[2], (235, 235, 240), "Sharp"),
    "Luna": (K[2], (235, 205, 110), "Hero"), "Meteor": (K[1], (110, 70, 40), "Sharp"),
    "Jojo": (K[3], (190, 40, 50), "Hero"), "Volume": (K[2], (120, 80, 220), "Sharp"),
    "Isla": (K[5], (30, 25, 25), "Hero"), "Dredge": (K[3], (30, 30, 34), "Sharp"),
    "Remy": (K[2], (120, 75, 45), "Hero"), "Undertow": (K[2], (30, 30, 34), "Sharp"),
    "Peggy": (K[2], (240, 210, 120), "Hero"), "Husk": (K[1], (30, 30, 34), "Sharp"),
    "Ramon": (K[4], (30, 25, 25), "Hero"), "Confetti": (K[1], (120, 80, 220), "Sharp"),
    "Otto": (K[2], (235, 235, 235), "Hero"), "Marionette": (K[2], (25, 20, 25), "Sharp"),
    "Lani": (K[4], (25, 20, 20), "Hero"), "Wade": (K[3], (240, 200, 80), "Sharp"),
    "Rocco": (K[3], (30, 25, 20), "Hero"), "Frank": (K[2], (110, 70, 40), "Sharp"),
    "Delphine": (K[3], (230, 225, 215), "Hero"), "Bram": (K[2], (110, 70, 40), "Stern"),
    "Hazel": (K[4], (30, 25, 20), "Hero"), "Mohair": (K[2], (240, 220, 170), "Sharp"),
    "Roxie": (K[2], (200, 60, 40), "Hero"), "Lugnut": (K[3], (30, 25, 20), "Stern"),
    "Ingrid": (K[1], (240, 220, 170), "Hero"), "Slush": (K[2], (110, 70, 40), "Sharp"),
    "Kailani": (K[4], (30, 25, 25), "Hero"), "Percival": (K[1], (120, 90, 200), "Sharp"),
    "Daisy": (K[2], (160, 60, 40), "Hero"), "Bixby": (K[3], (110, 70, 40), "Sharp"),
    "Petra": (K[3], (30, 25, 25), "Hero"), "Gorman": (K[1], (30, 25, 25), "Sharp"),
    "Lottie": (K[5], (24, 24, 28), "Hero"), "Sterling": (K[2], (60, 40, 28), "Sharp"),
    "Wendell": (K[2], (110, 70, 40), "Hero"), "Mint": (K[1], (240, 240, 245), "Sharp"),
    "Olive": (K[4], (250, 220, 120), "Hero"), "Prim": (K[1], (240, 230, 200), "Sharp"),
    "Greta": (K[3], (30, 30, 35), "Hero"), "Gambit": (K[3], (90, 60, 160), "Sharp"),
}
CRACKED = ("Vesper", "Radiant", "Bulwark", "Skylance")  # the famous fakes: their unmasked faces too
FAKES = ["Radiant", "Bulwark", "Skylance"]
ACT3 = ["RadiantMk2", "BulwarkMk2", "SkylanceMk2", "CraneStolen"]  # their own page (people 9)
# the on-body preview pages (art/blender/clothed.py people <page>): 8 a page, the famous fakes on a page of their
# own (people 6)
# the one-side chains' people (2026-11-22): people 7 and 8
ONE_SIDE = ["Rosa", "NightDoctor", "Tilly", "MarshalBrass", "Penny", "Superfan", "Juniper", "Wrecker", "Roxy",
            "Glitterbomb"]
DISTRICT2 = ["Ines", "Bellman"]  # the Old Town chain (2026-11-23): its own preview page
_rest = [n for n in PEOPLE if n not in FAKES and n not in ONE_SIDE and n not in ACT3 and n not in DISTRICT2]
DISTRICT3 = ["Marisol", "Harbourmaster", "Des", "Architect", "Milo", "Primrose"]  # 2026-11-23 district chains
DISTRICT4 = ["Bree", "Beachcomber", "Odessa", "Thrapp", "Rico", "Conductor"]  # the Coast's second chain (2026-11-23): page 12
DISTRICT5 = ["Hollis", "Surveyor", "Juno", "SalvageKing", "Priya", "Crasher", "Ludo", "Fogmaker", "Fenn", "Confectioner"]  # the Old Quarry's second chain (2026-11-23): page 13
DISTRICT6 = ["Kofi", "Static", "Bea", "KennelKing", "Mags", "GullKing", "Clem", "Saucerman", "Rory", "FossilQueen", "Coralie", "Angler", "Odile", "Forger", "Hattie", "Postmaster", "Dex", "Firebug", "Suki", "SkyBaron", "Tali", "Goldtooth", "Hank", "Oriel", "Wes", "HollowGhost", "Ozzie", "Facet", "Ana", "Barnacle", "Benji", "Critic", "Kai", "Gritt", "Abe", "Buzz", "Theo", "Dazzle", "Luna", "Meteor", "Jojo", "Volume", "Isla", "Dredge", "Remy", "Undertow", "Peggy", "Husk", "Ramon", "Confetti", "Otto", "Marionette", "Lani", "Wade", "Rocco", "Frank", "Delphine", "Bram", "Hazel", "Mohair", "Roxie", "Lugnut", "Ingrid", "Slush", "Kailani", "Percival", "Daisy", "Bixby", "Petra", "Gorman", "Lottie", "Sterling", "Wendell", "Mint", "Olive", "Prim", "Greta", "Gambit"]  # Radio Hill's second chain (2026-11-23): page 14
_rest = [n for n in _rest if n not in DISTRICT3 and n not in DISTRICT4 and n not in DISTRICT5 and n not in DISTRICT6]
PAGES = [_rest[i:i + 8] for i in range(0, len(_rest), 8)] + [FAKES] + [ONE_SIDE[:8], ONE_SIDE[8:]] + [ACT3] + [DISTRICT2] + [
    DISTRICT3] + [DISTRICT4] + [DISTRICT5] + [DISTRICT6]


def save(name, shirt, pants):
    both = Image.new("RGBA", (W * 2, H), CLEAR)
    both.paste(shirt, (0, 0))
    both.paste(pants, (W, 0))
    base = os.path.join(OUT, name)
    both.save(base + ".png")
    shirt.save(base + "_Shirt.png")
    pants.save(base + "_Pants.png")
    return both


if __name__ == "__main__":
    sheets = []
    for name, fn in PEOPLE.items():
        sh, pa = fn()
        sheets.append((name, save(name, sh, pa)))
    made = 0
    for name, f in FACES.items():
        faces.small(faces.face(f, False)).save(os.path.join(OUT, "Face_%s.png" % name))
        made += 1
        if name in CRACKED:
            faces.small(faces.face(f, False, True)).save(os.path.join(OUT, "Face_%s_Cracked.png" % name))
            made += 1
    # the template sheet: every outfit (shirt | pants), four a row
    tw, th = 780, 373
    cols = 4
    rows = (len(sheets) + cols - 1) // cols
    sheet_im = Image.new("RGB", (tw * cols, th * rows), (120, 120, 120))
    for i, (name, im) in enumerate(sheets):
        tile = Image.new("RGBA", im.size, (150, 150, 150, 255))
        tile.alpha_composite(im)
        sheet_im.paste(tile.convert("RGB").resize((tw - 6, th - 6)), ((i % cols) * tw + 3, (i // cols) * th + 3))
    sheet_im.save(os.path.join(ROOT, "preview", "people_templates.png"))
    # the faces sheet: each face on its person's skin
    SKIN = {"Gus": (200, 150, 110), "Nell": (198, 140, 100), "Brick": (120, 78, 52), "Ruth": (241, 194, 160),
            "Moth": (198, 140, 100), "Ambrose": (224, 172, 130), "Hoshi": (241, 194, 160), "Wren": (160, 110, 80),
            "Toby": (255, 224, 196), "Finn": (198, 140, 100), "Flint": (224, 172, 130), "Kiko": (241, 194, 160),
            "Vesper": (236, 196, 170), "Pitboss": (150, 140, 130), "Tidewright": (170, 120, 70),
            "Holloway": (241, 194, 160), "Radiant": (241, 194, 160), "Bulwark": (120, 78, 52),
            "Skylance": (224, 172, 130)}
    names = list(FACES) + [n + "_Cracked" for n in CRACKED]
    T_ = 300
    cols = 6
    fs = Image.new("RGB", (T_ * cols, T_ * ((len(names) + cols - 1) // cols)), (40, 42, 48))
    for i, n in enumerate(names):
        im = Image.open(os.path.join(OUT, "Face_%s.png" % n)).convert("RGBA")
        tile = Image.new("RGBA", im.size, SKIN[n.split("_")[0]] + (255,))
        tile.alpha_composite(im)
        fs.paste(tile.convert("RGB").resize((T_ - 8, T_ - 8)), ((i % cols) * T_ + 4, (i // cols) * T_ + 4))
    fs.save(os.path.join(ROOT, "preview", "people_faces.png"))
    # for art/blender/clothed.py people <page> (no PIL there): each page's people with skin, hair and face file
    import json
    rows = []
    for page in PAGES:
        rows.append([{"name": n, "skin": PREVIEW[n][0], "hair": PREVIEW[n][1],
                      "face": ("people/Face_" + n) if n in FACES else
                      ("people/Face_" + PREVIEW[n][2]) if PREVIEW[n][2] in FACES else ("faces/Face_" + PREVIEW[n][2])} for n in page])
    with open(os.path.join(OUT, "preview.json"), "w") as f:
        json.dump(rows, f, indent=1)
    print("wrote", len(sheets), "outfits and", made, "faces")
