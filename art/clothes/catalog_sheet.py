# catalog_sheet.py: the player-eye check for art/clothes/catalog_people.json: each person front and back in their
# catalog Shirt and Pants on the classic blocky body. The template PNGs are read from $CATALOG_IMG (default
# /tmp/cat/img, <template id>.png, fetched through the asset delivery API; catalog art is not kept in the repo).
# Run: python3 -I art/clothes/catalog_sheet.py out.png [Name ...]
import os
import json, sys
from PIL import Image, ImageDraw, ImageFont
picks = json.load(open('art/clothes/catalog_people.json'))
IMG = os.environ.get('CATALOG_IMG', '/tmp/cat/img')
TOR = {"Front": (231, 74), "Back": (427, 74)}
R = {"Front": (217, 355), "Back": (85, 355)}
L = {"Front": (308, 355), "Back": (440, 355)}
SKIN = (205, 160, 125, 255)
def crop(im, x, y, w=64, h=128): return im.crop((x, y, x + w, y + h))
def fig(sh, pa, side):
    c = Image.new("RGBA", (256 + 8, 128 * 2 + 72), (0, 0, 0, 0))
    d = ImageDraw.Draw(c)
    # head
    d.rectangle((100, 4, 164, 66), fill=SKIN)
    if side == "Front":
        d.ellipse((115, 25, 123, 35), fill=(30, 30, 30)); d.ellipse((141, 25, 149, 35), fill=(30, 30, 30)); d.arc((118, 35, 146, 55), 20, 160, fill=(30, 30, 30), width=3)
    ty = 70
    body = Image.new("RGBA", c.size, (0, 0, 0, 0))
    bd = ImageDraw.Draw(body)
    for box in ((68, ty, 196, ty + 128), (4, ty, 66, ty + 128), (198, ty, 260, ty + 128), (68, ty + 128, 130, ty + 256), (134, ty + 128, 196, ty + 256)):
        bd.rectangle(box, fill=SKIN)
    c.alpha_composite(body)
    x, y = TOR[side]
    c.alpha_composite(crop(pa, x, y, 128, 128), (68, ty))  # pants torso (lower part shows)
    up = crop(sh, x, y, 128, 102); c.alpha_composite(up, (68, ty))
    # arms: viewer's left = character right (front); back view swaps
    ra, la = crop(sh, *R[side]), crop(sh, *L[side])
    rl, ll = crop(pa, *R[side]), crop(pa, *L[side])
    if side == "Front":
        c.alpha_composite(ra, (3, ty)); c.alpha_composite(la, (197, ty)); c.alpha_composite(rl, (68, ty + 128)); c.alpha_composite(ll, (132, ty + 128))
    else:
        c.alpha_composite(la, (3, ty)); c.alpha_composite(ra, (197, ty)); c.alpha_composite(ll, (68, ty + 128)); c.alpha_composite(rl, (132, ty + 128))
    return c
names = sys.argv[2:] or list(picks)
cols = 6; cw, ch = 540, 380
rows = (len(names) + cols - 1) // cols
S = Image.new("RGB", (cols * cw, rows * ch), (58, 66, 80))
dr = ImageDraw.Draw(S)
try: f = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", 22)
except Exception: f = ImageFont.load_default()
for i, n in enumerate(names):
    p = picks[n]
    sh = Image.open(f"{IMG}/{p['shirt']['template']}.png").convert("RGBA").resize((585, 559))
    pa = Image.open(f"{IMG}/{p['pants']['template']}.png").convert("RGBA").resize((585, 559))
    ox, oy = (i % cols) * cw, (i // cols) * ch
    S.paste(fig(sh, pa, "Front"), (ox + 4, oy + 40), fig(sh, pa, "Front"))
    S.paste(fig(sh, pa, "Back"), (ox + 272, oy + 40), fig(sh, pa, "Back"))
    dr.text((ox + 8, oy + 6), n, fill=(255, 255, 255), font=f)
S.save(sys.argv[1])
