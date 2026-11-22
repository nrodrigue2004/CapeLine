# anime.py: the creator's anime pack (2026-11-22, Everything Left 745, nate: "We should add more anime
# customization"). Original pieces in an anime action style, built with cosplay.py's helpers: masks (a ninja cloth
# mask, a full ninja hood, a horned demon half mask, a festival fox mask), headwear (a knotted headband with long
# tails, a headband with a blank metal plate, a wide conical straw hat, a fox mask worn on the side of the head),
# back pieces (a sheathed sword across the back, crossed twin swords, a huge cleaver blade, a big scroll), arm
# pieces (bandage wraps, armoured bracers) and neck pieces (a long trailing scarf, a tall upturned collar). Every
# shape is generic to the genre: no show's symbol, crest, exact design or name.
# Kit names start an_ (LookKit reads AnimeArt for them, as it reads CosplayArt for cp_).
# Output: art/export/Anime.fbx (imported as ReplicatedStorage.Art.Anime), src/config/AnimeArt.luau and previews
# art/preview/anime_<group>.png. THUMBS=1 renders the picture tiles into art/thumbs/cells (anime_<kit>.png).
# Run: python art/blender/anime.py [--quick] [--only kit,kit] [--no-preview]   (with the `bpy` module, under nice)
import math
import os
import sys

sys.path.insert(0, os.path.dirname(__file__))
import cosplay as cp  # noqa: E402  (its helpers; its own pieces are not built: __main__ only)
import kit  # noqa: E402
import wear  # noqa: E402
from wear import PI, rbox, ball, rod, joined, outline, strip, cone  # noqa: E402
from mathutils import Vector  # noqa: E402

QUICK = "--quick" in sys.argv
ONLY = None
if "--only" in sys.argv:
    ONLY = sys.argv[sys.argv.index("--only") + 1].split(",")
BUDGET = 3200

wrap, band, dome = cp.wrap, cp.band, cp.dome
Hd, To, L, bez, taper, horn = cp.Hd, cp.To, cp.L, cp.bez, cp.taper, cp.horn
AX, BY, FY = cp.AX, cp.BY, cp.FY

GROUPS = {"heads": {}, "hats": {}, "backs": {}, "arms": {}, "necks": {}}
COVERS_HAIR = set()


def style(group, name, hair=True):
    def reg(fn):
        GROUPS[group]["an_" + name] = fn
        if not hair:
            COVERS_HAIR.add("an_" + name)
        return fn
    return reg


# the catalog faces' eyes (heads.py: x +-0.07 to +-0.16, z 4.78 to 4.94): angles on a 0.66 shell, a little room
def eye_hole(a, z):
    return 0.05 < abs(a) < 0.34 and 4.74 < z < 4.99


def tails(y0, z0, length, spread, width, n=2, sway=0.12):
    """Cloth tails hanging from a knot at the back of the head (y0 behind, z0 the knot's height)."""
    out = []
    for k in range(n):
        s = (k - (n - 1) / 2) * 2
        pts = [(s * 0.04, y0, z0), (s * spread * 0.5, y0 - 0.1, z0 - length * 0.45),
               (s * spread + sway, y0 - 0.16, z0 - length)]
        out.append(strip("t", pts, width, up=(1, 0, 0), thick=0.02))
    return out


# ================================================================ masks (the Masks tab)
@style("heads", "clothmask")
def m_clothmask():
    # a ninja's cloth mask over the nose, mouth and chin, knotted at the back with two short tails
    m = wrap("Mask", -PI, PI, [(4.04, 0.62), (4.2, 0.64), (4.45, 0.655), (4.66, 0.655)], thick=0.035,
             bulge=lambda a, z: 0.05 * max(0.0, math.cos(a)) * max(0.0, 1 - abs(z - 4.5) / 0.25))
    knot = ball("Knot", 0.08, (0, -0.68, 4.55), scale=(1.3, 0.7, 1), segs=8, rings=5)
    return [Hd(joined("Cloth", [m, knot] + tails(-0.7, 4.55, 0.45, 0.12, 0.12)), "dark", mat="Fabric")]


@style("heads", "ninjahood", hair=False)
def m_ninjahood():
    # a full ninja hood: the head and neck wrapped, open only in a slit over the eyes
    rows = cp.dome(4.02, 5.05, 0.67, top=5.48)
    hood = wrap("Hood", -PI, PI, rows, thick=0.04,
                hole=lambda a, z: abs(a) < 0.5 and 4.72 < z < 5.0)
    knot = ball("Knot", 0.09, (0, -0.72, 4.9), scale=(1.3, 0.7, 1), segs=8, rings=5)
    return [Hd(joined("Hood", [hood, knot] + tails(-0.74, 4.9, 0.55, 0.14, 0.13)), "dark", mat="Fabric")]


@style("heads", "onimask")
def m_onimask():
    # a horned demon half mask over the upper face: brow ridge, eye holes over the catalog eyes, two horns
    plate = wrap("Plate", -1.15, 1.15, [(4.58, 0.665), (4.75, 0.675), (4.95, 0.68), (5.12, 0.67), (5.22, 0.64)],
                 thick=0.05, hole=eye_hole,
                 bulge=lambda a, z: 0.04 * max(0.0, 1 - abs(z - 5.0) / 0.08) * max(0.0, math.cos(a)))
    hl = horn(-1, (-0.3, 0.42, 5.12), (-0.4, 0.5, 5.45), (-0.3, 0.58, 5.7), 0.09)
    hr = horn(1, (0.3, 0.42, 5.12), (0.4, 0.5, 5.45), (0.3, 0.58, 5.7), 0.09)
    strap = wrap("Strap", 1.15, 2 * PI - 1.15, band(4.86, 4.94, 0.63), thick=0.015)
    fangs = [cone("f", 0.04, 0.0, 0.12, (s * 0.2, 0.69, 4.6), segs=5, axis=(0, 0.2, -1)) for s in (-1, 1)]
    return [Hd(joined("Plate", [plate] + fangs), "glowRed"),
            Hd(joined("Horns", [hl, hr]), "white"), Hd(strap, "dark", mat="Fabric")]


def fox_face(name, at, axis):
    """A fox festival mask's face as an outline (white), with its snout pushed forward along -axis... built flat."""
    pts = [(0, 0.42), (0.18, 0.5), (0.3, 0.3), (0.36, 0.05), (0.2, -0.2), (0.08, -0.4), (0, -0.44), (-0.08, -0.4),
           (-0.2, -0.2), (-0.36, 0.05), (-0.3, 0.3), (-0.18, 0.5)]
    return outline(name, pts, 0.06, at=at, axis=axis, bev=0.015)


@style("heads", "foxmask")
def m_foxmask():
    # a festival fox mask on the face: a white face with a snout, pointed ears and red markings
    face = wrap("Face", -1.05, 1.05, [(4.12, 0.64), (4.3, 0.67), (4.6, 0.68), (4.9, 0.68), (5.12, 0.67),
                                      (5.22, 0.62)], thick=0.045, hole=eye_hole,
                bulge=lambda a, z: 0.22 * max(0.0, math.cos(a * 2.2)) * max(0.0, 1 - abs(z - 4.45) / 0.3))
    ears = [cone("e", 0.15, 0.0, 0.34, (s * 0.34, 0.5, 5.15), segs=4, axis=(s * 0.25, 0.25, 1)) for s in (-1, 1)]
    marks = [rod("m", [(s * 0.1, 0.71, 5.12), (s * 0.24, 0.7, 5.0), (s * 0.34, 0.66, 4.9)], 0.022, segs=5)
             for s in (-1, 1)]
    marks += [rod("w", [(s * 0.18, 0.78, 4.42), (s * 0.4, 0.66, 4.45)], 0.016, segs=5) for s in (-1, 1)]
    nose = ball("Nose", 0.05, (0, 0.92, 4.46), segs=8, rings=5)
    strap = wrap("Strap", 1.05, 2 * PI - 1.05, band(4.82, 4.9, 0.63), thick=0.015)
    return [Hd(joined("Face", [face] + ears), "white"),
            Hd(joined("Marks", marks + [nose]), "glowRed"), Hd(strap, "glowRed", mat="Fabric")]


# ================================================================ headwear (the Headwear tab)
@style("hats", "headband")
def h_headband():
    # a cloth headband round the forehead, knotted at the back with two long tails that hang to the shoulders
    b = wrap("Band", -PI, PI, band(5.0, 5.13, 0.625), thick=0.03)
    knot = ball("Knot", 0.085, (0, -0.65, 5.06), scale=(1.3, 0.7, 1), segs=8, rings=5)
    return [Hd(joined("Cloth", [b, knot] + tails(-0.67, 5.06, 0.95, 0.2, 0.14, sway=0.2)), "p", mat="Fabric")]


@style("hats", "plateband")
def h_plateband():
    # a cloth headband with a plain riveted metal plate on the forehead (no symbol on it)
    b = wrap("Band", -PI, PI, band(4.99, 5.17, 0.625), thick=0.03)
    plate = rbox("Plate", 0.56, 0.05, 0.2, at=(0, 0.64, 5.08), bev=0.02)
    rivets = [ball("r", 0.022, (x, 0.67, z), segs=6, rings=4) for x in (-0.23, 0.23) for z in (5.02, 5.14)]
    knot = ball("Knot", 0.08, (0, -0.65, 5.08), scale=(1.3, 0.7, 1), segs=8, rings=5)
    return [Hd(joined("Cloth", [b, knot] + tails(-0.67, 5.08, 0.6, 0.12, 0.12)), "s", mat="Fabric"),
            Hd(joined("Plate", [plate] + rivets), "white", mat="Metal")]


@style("hats", "kasa")
def h_kasa():
    # a wide conical straw hat with a cord under the chin
    hat = kit.cyl("Hat", 1.25, 0.06, 0.5, at=(0, 0, 5.36), segs=32)
    rim = kit.torus("Rim", 1.22, 0.03, at=(0, 0, 5.12), segs=32, csegs=4)
    ring = kit.cyl("Ring", 0.6, 0.6, 0.1, at=(0, 0, 5.12), segs=24)
    cord = [rod("c", [(s * 0.6, 0.05, 5.1), (s * 0.5, 0.25, 4.4), (0, 0.5, 4.06)], 0.015, segs=5) for s in (-1, 1)]
    return [Hd(joined("Straw", [hat, rim, ring]), "gold", mat="Fabric"), Hd(joined("Cord", cord), "dark",
                                                                             mat="Fabric")]


@style("hats", "sidemask")
def h_sidemask():
    # a fox festival mask pushed up on the side of the head, held by a cord
    face = fox_face("Face", (-0.6, 0.12, 5.0), "X")
    wear.turn(face, (0, -0.35, 0.25), (-0.6, 0.12, 5.0))
    snout = cone("Snout", 0.12, 0.03, 0.22, (-0.66, 0.12, 4.92), segs=8, axis=(-1, 0.1, -0.15))
    ears = [cone("e", 0.08, 0.0, 0.2, (-0.6, 0.12 + s * 0.18, 5.42), segs=4, axis=(-0.2, s * 0.25, 1)) for s in (-1, 1)]
    marks = [rod("m", [(-0.69, 0.12 + s * 0.06, 5.18), (-0.7, 0.12 + s * 0.16, 5.06)], 0.018, segs=5)
             for s in (-1, 1)]
    cord = wrap("Cord", -PI, PI, band(5.1, 5.14, 0.62), thick=0.012)
    return [Hd(joined("Mask", [face, snout] + ears), "white"),
            Hd(joined("Marks", marks), "glowRed"), Hd(cord, "glowRed", mat="Fabric")]


# ================================================================ back pieces (the Back bling tab, on the torso)
BZ = BY - 0.14  # just behind the back


def along(ob, d, at):
    """Turn a mesh built round the origin along +z so its z runs along direction d, then move it to at."""
    from mathutils import Matrix
    R = Vector((0, 0, 1)).rotation_difference(Vector(d).normalized()).to_matrix().to_4x4()
    ob.data.transform(Matrix.Translation(Vector(at)) @ R)
    return ob


def sword_on_back(name, a, b, hilt_len=0.6, r=0.075):
    """A sheathed sword from a (the scabbard's tip, low) to b (the guard, by the shoulder), the hilt beyond b."""
    a, b = Vector(a), Vector(b)
    d = (b - a).normalized()
    sheath = rod(name + "Sheath", [tuple(a), tuple(a + (b - a) * 0.5), tuple(b)], [r * 0.8, r, r], segs=8)
    tip = ball("t", r * 0.85, tuple(a), segs=8, rings=5)
    guard = along(kit.torus(name + "Guard", r * 1.9, r * 0.45, segs=14, csegs=4), d, tuple(b))
    end = b + d * hilt_len
    hilt = rod("h", [tuple(b + d * 0.04), tuple(end)], r * 0.72, segs=8)
    wraps = [along(kit.torus("w", r * 0.74, r * 0.18, segs=10, csegs=3), d, tuple(b + d * (0.12 + 0.11 * k)))
             for k in range(4)]
    pommel = ball("p", r * 0.9, tuple(end), segs=8, rings=5)
    return sheath, tip, guard, hilt, wraps, pommel


def sword_pieces(name, a, b):
    sheath, tip, guard, hilt, wraps, pommel = sword_on_back(name, a, b)
    return [To(joined(name + "Sheath", [sheath, tip]), "dark"),
            To(guard, "gold", mat="Metal"), To(joined(name + "Hilt", [hilt, pommel]), "s", mat="Fabric"),
            To(joined(name + "Wrap", wraps), "white", mat="Fabric")]


@style("backs", "katana")
def b_katana():
    # a long sheathed sword across the back, hilt over the right shoulder, on a strap
    strap = strip("Strap", [(-0.95, BY - 0.04, 2.45), (0, BY - 0.04, 3.3), (0.95, BY - 0.04, 4.15)], 0.16,
                  up=(0, 1, 0), thick=0.03)
    return sword_pieces("Katana", (-0.85, BZ, 2.05), (0.62, BZ, 4.35)) + [To(strap, "p", mat="Leather")]


@style("backs", "twinswords")
def b_twinswords():
    # two short sheathed swords crossed on the back, hilts over both shoulders
    a = sword_pieces("SwordA", (-0.6, BZ, 2.35), (0.5, BZ, 4.05))
    b = sword_pieces("SwordB", (0.6, BZ - 0.12, 2.35), (-0.5, BZ - 0.12, 4.05))
    belt = rbox("Belt", 0.5, 0.08, 0.5, at=(0, BY - 0.1, 3.2), bev=0.04)
    return a + b + [To(belt, "p", mat="Leather")]


@style("backs", "greatsword")
def b_greatsword():
    # a huge, plain cleaver blade on the back, edge out, its hilt over the right shoulder
    blade = rbox("Blade", 0.95, 0.1, 3.5, at=(0, BY - 0.22, 3.1), bev=0.03)
    for v in blade.data.vertices:
        if v.co.z < 1.6 and v.co.x > 0:  # the tip's slant
            v.co.z += 0.5 * (v.co.x / 0.475)
    edge = rbox("Edge", 0.08, 0.06, 3.3, at=(0.5, BY - 0.22, 3.15), bev=0.01)
    guard = rbox("Guard", 1.25, 0.18, 0.16, at=(0, BY - 0.22, 4.92), bev=0.03)
    hilt = kit.cyl("Hilt", 0.08, 0.08, 0.75, at=(0, BY - 0.22, 5.36), segs=10)
    pommel = ball("Pommel", 0.11, (0, BY - 0.22, 5.76), segs=10, rings=6)
    strap = strip("Strap", [(-0.95, BY - 0.04, 2.6), (0, BY - 0.06, 3.4), (0.95, BY - 0.04, 4.2)], 0.18,
                  up=(0, 1, 0), thick=0.03)
    return [To(blade, "white", mat="Metal"), To(edge, "a", True), To(guard, "dark", mat="Metal"),
            To(joined("Hilt", [hilt, pommel]), "s", mat="Fabric"), To(strap, "p", mat="Leather")]


@style("backs", "scroll")
def b_scroll():
    # a big rolled scroll slung across the lower back on a rope
    roll = kit.cyl("Roll", 0.24, 0.24, 1.7, at=(0, BY - 0.3, 2.75), segs=18, axis="X")
    caps = [kit.cyl("c", 0.27, 0.27, 0.1, at=(s * 0.9, BY - 0.3, 2.75), segs=18, axis="X") for s in (-1, 1)]
    knobs = [ball("k", 0.11, (s * 1.0, BY - 0.3, 2.75), segs=10, rings=6) for s in (-1, 1)]
    tie = kit.torus("Tie", 0.255, 0.03, at=(0, BY - 0.3, 2.75), segs=18, csegs=4, axis="X")
    rope = rod("Rope", [(-0.8, BY - 0.2, 2.8), (-0.3, BY - 0.04, 3.6), (0.4, BY - 0.04, 4.1)], 0.03, segs=5)
    return [To(roll, "white", mat="Fabric"), To(joined("Caps", caps + knobs), "s", mat="Wood"),
            To(joined("Tie", [tie, rope]), "glowRed", mat="Fabric")]


# ================================================================ arm pieces (the Arms tab)
@style("arms", "wraps")
def a_wraps():
    # bandage wraps round both forearms and the hands' backs, each turn a little tilted
    turns = []
    for k in range(7):
        b = rbox("w", 1.07, 1.07, 0.13, at=(AX, 0, 2.38 + k * 0.11), bev=0.03)
        wear.turn(b, (0.06 * (1 if k % 2 else -1), 0.05, 0), (AX, 0, 2.38 + k * 0.11))
        turns.append(b)
    hand = [rbox("h", 1.06, 1.06, 0.1, at=(AX, 0, 2.08 + k * 0.12), bev=0.03) for k in range(2)]
    end = strip("End", [(AX + 0.3, 0.54, 3.0), (AX + 0.36, 0.62, 2.85), (AX + 0.4, 0.66, 2.7)], 0.09,
                up=(1, 0, 0), thick=0.015)
    return L(joined("Wraps", turns + [end]), "llarm", "white", mat="Fabric") + L(joined("Hand", hand), "lhand",
                                                                                  "white", mat="Fabric")


@style("arms", "bracers")
def a_bracers():
    # armoured forearm guards: a shell with three raised ridges and a glowing seam
    shell = rbox("Shell", 1.12, 1.12, 0.66, at=(AX, 0, 2.7), bev=0.1)
    ridges = [rbox("r", 0.14, 0.12, 0.62, at=(AX - 0.3 + 0.3 * k, 0.6, 2.72), bev=0.03) for k in range(3)]
    cuff = rbox("Cuff", 1.16, 1.16, 0.1, at=(AX, 0, 3.05), bev=0.03)
    seam = kit.box("Seam", 1.14, 1.14, 0.03, at=(AX, 0, 2.42))
    return (L(joined("Shell", [shell] + ridges), "llarm", "s", mat="Metal") + L(cuff, "llarm", "dark", mat="Metal")
            + L(seam, "llarm", "a", True))


# ================================================================ neck pieces (the Neck tab, on the torso)
@style("necks", "longscarf")
def n_longscarf():
    # a long scarf wound round the neck, two tails trailing down the back
    wind = kit.torus("Wind", 0.6, 0.14, at=(0, 0, 4.06), segs=24, csegs=8)
    for v in wind.data.vertices:
        v.co.x *= 1.15
    knot = ball("Knot", 0.16, (0.25, 0.55, 3.95), scale=(1, 0.7, 1.1), segs=10, rings=6)
    t1 = strip("T1", [(0.15, BY - 0.08, 4.0), (0.3, BY - 0.3, 3.4), (0.55, BY - 0.55, 2.7), (0.8, BY - 0.75, 2.2)],
               [0.36, 0.34, 0.3, 0.26], up=(1, 0, 0.25), thick=0.03)
    t2 = strip("T2", [(-0.1, BY - 0.06, 3.95), (-0.15, BY - 0.25, 3.45), (-0.05, BY - 0.42, 2.95)],
               [0.3, 0.28, 0.24], up=(1, 0, 0.2), thick=0.03)
    return [To(joined("Scarf", [wind, knot, t1, t2]), "p", mat="Fabric")]


@style("necks", "highcollar")
def n_highcollar():
    # a tall stiff collar turned up round the back and sides of the head, open at the front
    collar = wrap("Collar", 1.25, 2 * PI - 1.25, [(3.98, 0.64), (4.3, 0.7), (4.6, 0.77), (4.78, 0.8)], thick=0.06)
    trim = wrap("Trim", 1.25, 2 * PI - 1.25, [(4.74, 0.81), (4.8, 0.815)], thick=0.03)
    return [To(collar, "p", mat="Fabric"), To(trim, "gold", mat="Fabric")]


# ---------------------------------------------------------------- build, export, preview
HEADER = ["anime.py",
          "The creator's anime pack as meshes (ReplicatedStorage.Art.Anime, art/models/Anime.rbxm).",
          "Keyed by kit (every kit starts an_, unique across the Masks, Headwear, Back bling, Arms and Neck tabs:",
          "LookKit reads this when a tab's own fit has no row): each piece's mesh name, the body part it is welded",
          "to (at), its colour role, glow (Neon), material and transparency, and its box against that body part's",
          "centre in Roblox axes (x right, y up, z back), in studs on the standard blocky rig. A head kit with",
          "hair = false covers the hair."]


def preview(group, built):
    cell, focus, parts, yf, yb = cp.VIEWS[group]

    def dress(name, at, yaw, pal):
        if parts:
            wear.body(at, yaw, parts=parts, show_hair=name not in COVERS_HAIR and group != "hats")
        else:
            wear.body(at, yaw, suit=(150, 156, 170))
        wear.place(built[name], at, yaw, pal)
    out = os.path.join(kit.ROOT, "preview", "anime_%s.png" % group if ONLY is None else "anime_%s_test.png" % group)
    wear.grid_preview(built, out, dress, cols=4, cell=cell, px=300, focus=focus, yaw_front=yf, yaw_back=yb)


if __name__ == "__main__":
    rows, built_all = {}, {}
    for group, styles in GROUPS.items():
        styles = {k: v for k, v in styles.items() if ONLY is None or k in ONLY}
        if not styles:
            continue
        built = {name: wear.name_all("Anime_" + name, fn()) for name, fn in styles.items()}
        r, built = wear.fit_rows({k: (lambda v=v: v) for k, v in built.items()}, BUDGET)
        for name in r:
            if group == "heads":
                r[name]["flags"] = {"hair": name not in COVERS_HAIR}
        rows.update(r)
        built_all[group] = built
    if not QUICK and ONLY is None:
        objs = [p.ob for b in built_all.values() for ps in b.values() for p in ps]
        kit.export_fbx(objs, os.path.join(kit.ROOT, "export", "Anime.fbx"))
        wear.write_fit("AnimeArt", HEADER, rows)
    if "--no-preview" not in sys.argv:
        for built in built_all.values():
            wear.hide_sources(built)
        for group, built in built_all.items():
            preview(group, built)
