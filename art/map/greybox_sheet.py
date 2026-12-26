"""greybox_sheet.py <old_top> <new_top> <old_air> <new_air> <out_top> <out_air>: the two maps side by side, named."""
import sys
from PIL import Image, ImageDraw, ImageFont
ot, nt, oa, na, o1, o2 = sys.argv[1:7]
F = lambda s: ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", s)
def label(d, x, y, t, s=17, anchor="mm"):
    d.text((x, y), t, font=F(s), fill="white", stroke_width=3, stroke_fill=(20, 22, 28), anchor=anchor)
a, b = Image.open(ot).convert("RGB"), Image.open(nt).convert("RGB")
W = Image.new("RGB", (a.width + b.width + 12, a.height), (20, 22, 28))
W.paste(a, (0, 0)); W.paste(b, (a.width + 12, 0))
d = ImageDraw.Draw(W)
label(d, 24, 34, "TODAY", 34, "lm"); label(d, a.width + 36, 34, "3x", 34, "lm")
k = a.width / 8800
def at(x, z): return a.width / 2 + x * k, a.height / 2 + z * k
OLD = {"Downtown": (-460, 60), "Uptown": (-520, -1330), "Old Town": (400, -400), "Docks": (400, 420)}
NEW = {"Midtown": (-1750, -1250), "Old Quarter": (700, -1000), "Harbor": (1700, 600), "Ironworks": (-1400, 1600),
       "Crestline": (2700, -2050), "Boardwalk": (0, 3480), "The Bay": (3300, 1100)}
for n, p in OLD.items():
    x, y = at(*p); label(d, x, y, n, 15); label(d, x + a.width + 12, y, n, 13)
for n, p in NEW.items():
    x, y = at(*p); label(d, x + a.width + 12, y, n, 20)
W.save(o1, quality=90)
a, b = Image.open(oa).convert("RGB"), Image.open(na).convert("RGB")
W = Image.new("RGB", (a.width, a.height * 2 + 12), (20, 22, 28))
W.paste(a, (0, 0)); W.paste(b, (0, a.height + 12))
d = ImageDraw.Draw(W); label(d, 30, 44, "TODAY", 44, "lm"); label(d, 30, a.height + 56, "3x", 44, "lm")
W.save(o2, quality=90)
