# cosplay.py: the creator's look-alike pieces (2026-11-21, nate approved the audit's list: "heads, tails, tendrils
# and extra arms", "horns, ears and antennae, glowing parts and extra eyes, and body-part swaps", the floating weapon
# halo). Pieces that let a player build a look LIKE a favourite hero or monster from shapes of their own: whole-head
# masks (lens masks, cowls with ears, wings, fins or horns, a mane, quills, an imp, a charger, an ooze, a carapace,
# an alien dome, bark, a blazing skull, a glass bowl, a stitched sack, prongs, a winged helm), headwear (horns, ears,
# antennae, extra eyes, brow spikes, a straw sun hat, a blindfold, a bamboo muzzle), the new Tail slot (devil,
# lizard, fox, monkey, stinger, dragon, cat, mech), back pieces (tendrils, mech arms, second arms, spider legs, a
# halo of floating blades or spears, a beetle shell), arm swaps (robot, stone, crystal, bone claws, a metal arm,
# glowing veins, energy arms) and chest pieces (a power core, a collar gem). Bright, chunky comic shapes that read
# on a phone; every shape is our own (no famous character's exact design, logo or name).
# Kit names start cp_ (one fit table for every tab: LookKit falls back to it when a tab's own fit has no row).
# Output: art/export/Cosplay.fbx (imported as ReplicatedStorage.Art.Cosplay), src/config/CosplayArt.luau (LookKit's
# fit; heads carry hair = false when they cover the hair) and previews art/preview/cosplay_<group>.png.
# Run: python art/blender/cosplay.py [--quick] [--only kit,kit]   (with the `bpy` module, Blender 5.0, under nice)
import math
import os
import sys

sys.path.insert(0, os.path.dirname(__file__))
import kit  # noqa: E402
import wear  # noqa: E402
from wear import Piece, PI, rbox, ball, rod, joined, outline, strip, cone  # noqa: E402
import heads  # noqa: E402  (wrap, dome, band, flat_shape, eyes_hole: the head shells)
import bpy  # noqa: E402, F401
from mathutils import Vector  # noqa: E402

QUICK = "--quick" in sys.argv
ONLY = None
if "--only" in sys.argv:
    ONLY = sys.argv[sys.argv.index("--only") + 1].split(",")
BUDGET = 3200  # triangles a kit
HZ = 4.61  # the head's centre
BY = -0.5  # the torso's back
WZ = 2.2  # the lower torso's centre (the tail's root)

wrap, dome, band, flat_shape = heads.wrap, heads.dome, heads.band, heads.flat_shape
EYE_X, EYE_Z = heads.EYE_X, heads.EYE_Z

kit.reset()

# group -> {kit: fn}; each group is one tab's pieces (and one preview sheet)
GROUPS = {"heads": {}, "hats": {}, "tails": {}, "backs": {}, "arms": {}, "necks": {}}
COVERS_HAIR = set()


def style(group, name, hair=True):
    def reg(fn):
        GROUPS[group]["cp_" + name] = fn
        if not hair:
            COVERS_HAIR.add("cp_" + name)
        return fn
    return reg


def P(ob, at, role, glow=False, mat=None, alpha=0.0):
    wear.bake(ob)
    return Piece(ob, at, role, glow, mat, alpha)


def Hd(ob, role, glow=False, mat=None, alpha=0.0):
    return P(ob, "head", role, glow, mat, alpha)


def To(ob, role, glow=False, mat=None, alpha=0.0):
    return P(ob, "torso", role, glow, mat, alpha)


def Wa(ob, role, glow=False, mat=None, alpha=0.0):
    return P(ob, "waist", role, glow, mat, alpha)


def bez(pts, n):
    """n points along the Bezier curve through control points pts (any count)."""
    out = []
    for k in range(n):
        t = k / (n - 1)
        q = [Vector(p) for p in pts]
        while len(q) > 1:
            q = [q[i].lerp(q[i + 1], t) for i in range(len(q) - 1)]
        out.append(tuple(q[0]))
    return out


def taper(n, r0, r1, power=1.0):
    return [r0 + (r1 - r0) * (k / (n - 1)) ** power for k in range(n)]


def horn(sx, base, ctrl, tip, r0, n=10, segs=10):
    """A curved horn from base through ctrl to tip on side sx (-1 left, 1 right: x is mirrored)."""
    m = lambda p: (sx * p[0], p[1], p[2])  # noqa: E731
    return rod("h", bez([m(base), m(ctrl), m(tip)], n), taper(n, r0, 0.012, 1.2), segs=segs)


def pair_ob(fn):
    """fn(sx) for both sides, joined."""
    return [fn(-1), fn(1)]


def shell(name, hole=None, top=5.42, r=0.7, z0=4.0, thick=0.05, bulge=None):
    """A whole-head shell (a cowl or helmet) a little outside the head."""
    return wrap(name, -PI, PI, [(z0, r - 0.01)] + dome(z0 + 0.12, 4.95, r, top=top), hole=hole, thick=thick,
                bulge=bulge)


def eye_open(a, z):
    """The eyes' openings over the catalog face (every face's eyes show through)."""
    return heads.eyes_hole()(a, z)


def lower_open(zmax=4.5, amax=0.95):
    """An open lower face (mouth and chin), as on a cowl."""
    return lambda a, z: abs(a) < amax and z < zmax


def either(*fs):
    return lambda a, z: any(f(a, z) for f in fs)


def lens(name, sx, w=0.24, h=0.17, tilt=0.35, y=0.73, z=EYE_Z, sharp=1.0, depth=0.04):
    """A flat lens over one eye: an almond pointing out and up (sharp: how pointed its outer end is)."""
    pts = []
    for k in range(16):
        a = 2 * PI * k / 16
        u = math.cos(a) * w
        v = math.sin(a) * h * (1 - 0.45 * sharp * max(0.0, math.cos(a)) ** 2)
        if v < 0:
            v *= 0.75
        c, s = math.cos(tilt), math.sin(tilt)
        pts.append((u * c - v * s, u * s + v * c))
    ob = flat_shape(name, pts, depth, (0, 0, 0), axis="Y")
    # stand it on the face, out over each eye, curved round the head a little
    for v in ob.data.vertices:
        x = sx * (v.co.x + w * 0.7) + sx * 0.06
        v.co.x = x
        v.co.z = v.co.z + z
        v.co.y = v.co.y + y - 0.25 * x * x
    if sx > 0:
        ob.data.flip_normals()
    return ob


# ================================================================ whole-head masks (the Masks tab)
@style("heads", "lens", hair=False)
def m_lens():
    # a smooth full cowl with two big white lenses outlined in black (no openings: the lenses are the eyes)
    sh = shell("Shell", top=5.36, r=0.68)
    ls = [lens("l", s, w=0.22, h=0.17, tilt=0.4, y=0.72, z=4.85, sharp=1.2) for s in (-1, 1)]
    rims = [lens("r", s, w=0.27, h=0.215, tilt=0.4, y=0.705, z=4.85, sharp=1.2, depth=0.03) for s in (-1, 1)]
    return [Hd(sh, "p"), Hd(joined("Lens", ls), "white", mat="Glass"), Hd(joined("Rim", rims), "dark")]


@style("heads", "bugeye", hair=False)
def m_bugeye():
    # big bulging compound eyes, a ribbed shell, a grille mouth and two short feelers
    sh = shell("Shell", top=5.4, r=0.69)
    eyes = [ball("e", 0.26, (s * 0.3, 0.6, 4.86), scale=(1, 0.75, 1.15), segs=16, rings=10) for s in (-1, 1)]
    ribs = [wrap("rb", 2.2, 2 * PI - 2.2, band(z, z + 0.05, 0.715), thick=0.03) for z in (4.95, 5.08, 5.2)]
    grille = [kit.box("g", 0.04, 0.06, 0.2, at=(-0.15 + k * 0.075, 0.69, 4.34)) for k in range(5)]
    feel = pair_ob(lambda s: horn(s, (0.18, 0.45, 5.2), (0.3, 0.75, 5.75), (0.55, 0.9, 5.9), 0.04, n=8, segs=6))
    return [Hd(sh, "p"), Hd(joined("Eyes", eyes), "a", True, alpha=0.1),
            Hd(joined("Ribs", ribs + grille), "s", mat="Metal"), Hd(joined("Feelers", feel), "dark")]


@style("heads", "lenshood", hair=False)
def m_lenshood():
    # a loose cloth hood over a wrapped face, one wide lens slit across the eyes and a loose neck drape
    hood = wrap("Hood", -PI, PI, [(4.02, 0.74)] + dome(4.15, 4.95, 0.76, top=5.5), hole=lambda a, z: abs(a) < 0.8
                and 4.3 < z < 5.08, thick=0.05, bulge=lambda a, z: 0.04 * math.sin(3 * a) * (z > 4.5))
    wrapf = wrap("Wrap", -1.2, 1.2, [(4.05, 0.66), (4.3, 0.665), (4.55, 0.67), (4.76, 0.67)], thick=0.04)
    slit = wrap("Slit", -0.95, 0.95, band(4.78, 4.95, 0.68), bulge=lambda a, z: 0.02 * math.cos(a), thick=0.03)
    drape = wrap("Drape", -PI, PI, [(3.78, 0.86), (3.92, 0.8), (4.05, 0.74)], thick=0.04)
    return [Hd(hood, "p", mat="Fabric"), Hd(joined("Face", [wrapf, drape]), "s", mat="Fabric"),
            Hd(slit, "a", True)]


@style("heads", "fincowl", hair=False)
def m_fincowl():
    # a cowl with a tall fin over the crown, swept cheek fins and the eyes open
    sh = shell("Shell", hole=eye_open, top=5.38)
    fin = flat_shape("Fin", [(0.55, -0.02), (0.3, 0.38), (-0.2, 0.7), (-0.85, 0.78), (-0.6, 0.4), (-0.25, 0.1)],
                     0.09, (0, 0, 5.2), axis="X")
    cheeks = [flat_shape("c", [(0.2, 0.1), (-0.5, 0.25), (-0.25, -0.05), (0.15, -0.2)], 0.05,
                         (s * 0.72, 0.0, 4.5), axis="X") for s in (-1, 1)]
    return [Hd(sh, "p"), Hd(fin, "s"), Hd(joined("Cheeks", cheeks), "s")]


@style("heads", "catcowl", hair=False)
def m_catcowl():
    # a cowl with tall pointed ears, the mouth and chin open, a dark eye band
    sh = shell("Shell", hole=either(eye_open, lower_open(4.5)), top=5.36)
    ears = [flat_shape("e", [(0.2, 0.0), (0.02, 0.62), (-0.18, 0.0)], 0.1, (s * 0.38, -0.05, 5.17), axis="X")
            for s in (-1, 1)]
    for e, s in zip(ears, (-1, 1)):
        wear.turn(e, (0, s * 0.18, PI / 2), (s * 0.38, -0.05, 5.17))
    band_ = wrap("Band", -1.1, 1.1, band(4.74, 4.98, 0.715), hole=eye_open, thick=0.02)
    return [Hd(sh, "p"), Hd(joined("Ears", ears), "p"), Hd(band_, "dark")]


@style("heads", "wingcowl", hair=False)
def m_wingcowl():
    # a cowl with small swept wings at the temples and a brow crest
    sh = shell("Shell", hole=either(eye_open, lower_open(4.45)), top=5.36)
    wings = []
    for s in (-1, 1):
        for k in range(3):
            f = outline("f", [(0, 0), (-0.55 + k * 0.1, 0.16 + 0.12 * k), (-0.62 + k * 0.12, 0.3 + 0.1 * k),
                              (-0.05, 0.12)], 0.05, at=(s * 0.74, -0.05, 4.82 + k * 0.08), axis="X")
            wear.turn(f, (0.3 + 0.15 * k, 0, 0), (s * 0.74, -0.05, 4.82))
            wings.append(f)
    crest = wrap("Crest", -0.5, 0.5, [(4.98, 0.74), (5.06, 0.75)], thick=0.05)
    return [Hd(sh, "p"), Hd(joined("Wings", wings), "s"), Hd(crest, "a", True)]


@style("heads", "horncowl", hair=False)
def m_horncowl():
    # a cowl with two short horns curving up from the brow and a pointed brow
    sh = shell("Shell", hole=either(eye_open, lower_open(4.45)), top=5.36)
    hs = pair_ob(lambda s: horn(s, (0.32, 0.45, 5.05), (0.45, 0.5, 5.5), (0.62, 0.25, 5.8), 0.11))
    brow = wrap("Brow", -0.95, 0.95, [(4.98, 0.73), (5.06, 0.74)], thick=0.05)
    for v in brow.data.vertices:
        if v.co.y > 0:
            v.co.z -= 0.08 * max(0.0, 1 - abs(v.co.x) / 0.3)
    return [Hd(sh, "p"), Hd(joined("Horns", hs), "dark"), Hd(brow, "s")]


@style("heads", "mane", hair=False)
def m_mane():
    # a big lion's mane round the face (flame-like tufts in rings), two round ears and a dark nose
    tufts = []
    for ring_i, (r, z, n) in enumerate(((0.72, 4.3, 12), (0.78, 4.65, 14), (0.74, 5.0, 12), (0.55, 5.25, 9))):
        for k in range(n):
            a = 2 * PI * (k + 0.5 * (ring_i % 2)) / n
            if ring_i < 3 and abs(math.atan2(math.sin(a), math.cos(a))) < 0.75:
                continue  # the face stays open
            d = Vector((math.sin(a), math.cos(a), 0.25 + 0.3 * (ring_i == 3)))
            base = Vector((math.sin(a) * r * 0.85, math.cos(a) * r * 0.85, z))
            tufts.append(cone("t", 0.22, 0.01, 0.55 + 0.08 * (k % 3), tuple(base), segs=7, axis=tuple(d)))
    ears = [ball("e", 0.15, (s * 0.5, 0.05, 5.22), scale=(1, 0.5, 1), segs=10, rings=6) for s in (-1, 1)]
    nose = ball("Nose", 0.09, (0, 0.62, 4.58), scale=(1.3, 0.7, 0.8), segs=10, rings=6)
    return [Hd(joined("Mane", tufts, 40), "hair", mat="Fabric"), Hd(joined("Ears", ears), "s"), Hd(nose, "dark")]


@style("heads", "quills", hair=False)
def m_quills():
    # a spiny head: rows of long quills swept back over the crown and the back of the head
    qs = []
    for row in range(5):
        n = 7 - (row == 0)
        for k in range(n):
            u = (k / (n - 1) - 0.5) * 2
            a = u * (1.4 - 0.1 * row)
            base = Vector((math.sin(a) * 0.55, -0.1 - 0.12 * row + math.cos(a) * 0.12, 5.12 - 0.17 * row))
            d = Vector((math.sin(a) * 0.5, -1.0, 0.55 - 0.18 * row)).normalized()
            qs.append(cone("q", 0.11, 0.0, 0.75 + 0.1 * (row % 2), tuple(base), segs=6, axis=tuple(d)))
    cap = wrap("Cap", -PI, PI, [(4.2, 0.62)] + dome(4.3, 4.95, 0.63, top=5.3), hole=lambda a, z: abs(a) < 1.2 and
               z < 5.0, thick=0.03)
    return [Hd(joined("Quills", qs, 30), "p"), Hd(cap, "s")]


@style("heads", "imp", hair=False)
def m_imp():
    # an imp's head: a smooth skull cap, swept pointed ears, two little horns and a widow's peak
    cap = wrap("Cap", -PI, PI, [(4.25, 0.625)] + dome(4.35, 4.95, 0.635, top=5.3), hole=lambda a, z: abs(a) < 1.0
               and z < 5.02, thick=0.03)
    for v in cap.data.vertices:
        if v.co.y > 0.3 and v.co.z > 4.9:
            v.co.z -= 0.12 * max(0.0, 1 - abs(v.co.x) / 0.22)  # the peak
    ears = [flat_shape("e", [(0.18, 0.12), (-0.2, 0.25), (-0.72, 0.42), (-0.25, -0.05), (0.15, -0.18)], 0.05,
                       (s * 0.62, 0.0, 4.72), axis="X") for s in (-1, 1)]
    for e, s in zip(ears, (-1, 1)):
        for v in e.data.vertices:
            v.co.x += s * 0.35 * max(0.0, -v.co.y) * 0.8
    hs = pair_ob(lambda s: horn(s, (0.22, 0.25, 5.15), (0.28, 0.2, 5.4), (0.4, -0.05, 5.55), 0.07, n=8))
    return [Hd(cap, "p"), Hd(joined("Ears", ears), "skin"), Hd(joined("Horns", hs), "dark")]


@style("heads", "charger", hair=False)
def m_charger():
    # a charging bull's helm: a heavy open-faced helm, two big horns sweeping out and forward, a nose guard
    sh = shell("Shell", hole=lambda a, z: abs(a) < 0.85 and z < 4.98, top=5.36, r=0.71)
    hs = pair_ob(lambda s: horn(s, (0.6, 0.05, 5.0), (1.25, 0.1, 5.05), (1.2, 0.65, 5.55), 0.17, n=12, segs=12))
    guard = flat_shape("Guard", [(-0.08, 0.1), (0.08, 0.1), (0.05, -0.42), (-0.05, -0.42)], 0.05, (0, 0.73, 4.92),
                       axis="Y")
    ring_ = kit.torus("NoseRing", 0.1, 0.018, at=(0, 0.72, 4.33), segs=16, csegs=6, axis="Y")
    return [Hd(sh, "p", mat="Metal"), Hd(joined("Horns", hs), "white"),
            Hd(joined("Trim", [guard, ring_]), "gold", mat="Metal")]


@style("heads", "ooze", hair=False)
def m_ooze():
    # a glossy living-ooze head: a lumpy shell, big jagged white eyes, a wide grin full of teeth, drips at the neck
    sh = shell("Shell", top=5.38, r=0.69, bulge=lambda a, z: 0.025 * math.sin(5 * a + 3 * z))
    eyes = []
    for s in (-1, 1):
        pts = [(0.02, 0.06), (0.16, 0.12), (0.3, 0.2), (0.34, 0.06), (0.28, -0.06), (0.22, -0.02), (0.12, -0.1),
               (0.04, -0.04)]
        e = flat_shape("e", pts, 0.03, (0, 0, 0), axis="Y")
        for v in e.data.vertices:
            x = s * (v.co.x + 0.04)
            v.co.x, v.co.z, v.co.y = x, v.co.z + 4.86, v.co.y + 0.72 - 0.3 * x * x
        if s > 0:
            e.data.flip_normals()
        eyes.append(e)
    teeth = []
    for k in range(11):
        x = -0.4 + k * 0.08
        y = 0.71 - 0.4 * x * x
        teeth.append(cone("t", 0.035, 0.0, 0.1, (x, y, 4.42), segs=4, axis=(0, 0, -1)))
        teeth.append(cone("b", 0.03, 0.0, 0.08, (x + 0.04, y, 4.26), segs=4, axis=(0, 0, 1)))
    grin = flat_shape("Grin", [(-0.44, 0.06), (0.44, 0.06), (0.36, -0.12), (0, -0.2), (-0.36, -0.12)], 0.02,
                      (0, 0.0, 4.36), axis="Y")
    for v in grin.data.vertices:
        v.co.y += 0.705 - 0.4 * v.co.x * v.co.x
    drips = [rod("d", [(math.sin(a) * 0.7, math.cos(a) * 0.7, 4.05), (math.sin(a) * 0.74, math.cos(a) * 0.74,
                                                                         3.9 - 0.08 * (k % 2))], [0.07, 0.05], segs=6)
             for k, a in enumerate([i * 2 * PI / 9 for i in range(9)])]
    return [Hd(joined("Shell", [sh] + drips), "dark"), Hd(joined("Eyes", eyes + teeth), "white"),
            Hd(grin, "glowRed")]


@style("heads", "carapace", hair=False)
def m_carapace():
    # an insect carapace: overlapping plates over the crown into a swept crest, mandibles at the cheeks
    def rad(z):  # just outside the under shell (dome 4.95 to 5.32, radius 0.68)
        return 0.74 * math.cos(math.asin(min(0.97, max(0.0, z - 4.95) / 0.42)))
    plates = []
    for k in range(5):
        z0 = 4.3 + k * 0.2
        plates.append(wrap("p", 0.9, 2 * PI - 0.9, [(z0, rad(z0) + 0.02), (z0 + 0.26, rad(z0 + 0.26) - 0.01)],
                           thick=0.04))
    under = shell("Under", hole=either(eye_open, lower_open(4.48)), top=5.32, r=0.68)
    crest = flat_shape("Crest", [(0.45, 0.0), (0.15, 0.45), (-0.45, 0.85), (-1.0, 0.7), (-0.55, 0.2)], 0.1,
                       (0, -0.1, 5.2), axis="X")
    mand = pair_ob(lambda s: horn(s, (0.55, 0.45, 4.35), (0.6, 0.85, 4.2), (0.2, 0.95, 4.15), 0.07, n=8))
    return [Hd(under, "s"), Hd(joined("Plates", plates + [crest]), "p", mat="Foil"),
            Hd(joined("Mandibles", mand), "dark")]


@style("heads", "dome", hair=False)
def m_dome():
    # an alien's tall bulging cranium over the head, ridged, with two nub antennae at the temples
    cr = kit.loft("Cranium", [(4.75, 0.64, 0.62, 0, -0.02), (5.1, 0.72, 0.72, 0, -0.1), (5.45, 0.74, 0.78, 0,
                                                                                         -0.22),
                              (5.78, 0.62, 0.7, 0, -0.32), (6.0, 0.4, 0.48, 0, -0.38), (6.1, 0.12, 0.16, 0, -0.4)],
                  segs=24, power=2.0, cap=(True, True))
    kit.shade_auto(cr, 60)
    ridges = [rod("r", bez([(s * 0.15, 0.45, 5.0), (s * 0.3, 0.2, 5.95), (s * 0.1, -0.5, 6.0)], 8), 0.035,
                  segs=6) for s in (-1, 0.001, 1)]
    nubs = [ball("n", 0.08, (s * 0.66, 0.15, 5.0), segs=8, rings=5) for s in (-1, 1)]
    return [Hd(cr, "p"), Hd(joined("Ridges", ridges), "s"), Hd(joined("Nubs", nubs), "a", True)]


@style("heads", "bark", hair=False)
def m_bark():
    # a head of living bark: ridged wood over the crown, a beard of roots, twigs with leaf clumps on top
    sh = shell("Shell", hole=either(eye_open, lambda a, z: abs(a) < 0.55 and 4.25 < z < 4.75), top=5.35,
               bulge=lambda a, z: 0.035 * abs(math.sin(9 * a)))
    roots = [rod("r", bez([(x, 0.66, 4.3), (x * 1.2, 0.75, 4.05), (x * 1.4, 0.68, 3.85)], 6), [0.06, 0.05, 0.04,
                                                                                               0.03, 0.02, 0.01],
                 segs=6) for x in (-0.3, -0.12, 0.08, 0.26)]
    twigs, leaves = [], []
    for k, (x, y) in enumerate(((-0.25, 0.1), (0.2, -0.1), (0.0, -0.35))):
        tip = (x * 2.2, y * 1.6, 5.85 + 0.1 * k)
        twigs.append(rod("t", bez([(x, y, 5.3), (x * 1.5, y, 5.6), tip], 6), taper(6, 0.06, 0.02), segs=6))
        for j, (dx, dy, dz, r) in enumerate(((0, 0, 0, 0.22), (0.15, 0.08, -0.06, 0.16), (-0.13, -0.05, 0.05, 0.15),
                                             (0.02, 0.14, 0.1, 0.13))):
            leaves.append(ball("l", r, (tip[0] + dx, tip[1] + dy, tip[2] + dz), scale=(1.2, 1, 0.8), segs=10, rings=6))
    return [Hd(joined("Bark", [sh] + roots + twigs), "p", mat="Wood"),
            Hd(joined("Leaves", leaves, 60), "s", mat="Fabric")]


@style("heads", "blaze", hair=False)
def m_blaze():
    # a blazing skull: a bone-white skull over the head, dark sockets, a jaw of square teeth, flames off the crown
    sk = shell("Skull", top=5.36, r=0.68, bulge=lambda a, z: -0.05 * (z < 4.4) * abs(math.sin(a)))
    sockets = [ball("s", 0.16, (x, 0.62, 4.82), scale=(1, 0.5, 1.15), segs=12, rings=6) for x in (-0.24, 0.24)]
    nose = cone("n", 0.07, 0.0, 0.14, (0, 0.68, 4.58), segs=3, axis=(0, 0, 1))
    teeth = [kit.box("t", 0.07, 0.04, 0.12, at=(-0.24 + k * 0.08, 0.69, 4.3)) for k in range(7)]
    flames = []
    for k in range(9):
        a = (k / 8 - 0.5) * 2.6
        base = (math.sin(a) * 0.45, -0.1 + math.cos(a) * 0.3, 5.15)
        flames.append(cone("f", 0.17, 0.0, 0.6 + 0.25 * ((k * 7) % 3), base, segs=6,
                           axis=(math.sin(a) * 0.3, -0.5, 1)))
    return [Hd(sk, "white"), Hd(joined("Sockets", sockets + [nose] + teeth), "dark"),
            Hd(joined("Flames", flames, 30), "a", True, alpha=0.15)]


@style("heads", "glass")
def m_glass():
    # a round glass bowl over the head on a metal collar, with a little antenna (the hair shows inside)
    bowl = kit.sphere("Bowl", 0.92, at=(0, 0, 4.72), segs=28, rings=16)
    wear.solid(bowl, 0.02, 0.0)
    for v in bowl.data.vertices:
        v.co.z = max(v.co.z, 4.0)
    kit.shade_auto(bowl, 80)
    collar = kit.torus("Collar", 0.84, 0.09, at=(0, 0, 4.0), segs=28, csegs=8)
    ant = rod("Ant", [(0.45, -0.2, 5.4), (0.55, -0.25, 5.95)], [0.025, 0.02], segs=6)
    tip = ball("Tip", 0.07, (0.55, -0.25, 6.0), segs=8, rings=5)
    return [Hd(bowl, "ice", mat="Glass", alpha=0.7), Hd(joined("Collar", [collar, ant]), "s", mat="Metal"),
            Hd(tip, "a", True)]


@style("heads", "sack", hair=False)
def m_sack():
    # a stitched cloth sack over the head: lumpy, ragged eye holes, a crooked stitched mouth, tied at the neck
    sh = shell("Sack", hole=eye_open, top=5.46, r=0.72, bulge=lambda a, z: 0.04 * math.sin(4 * a + 6 * z))
    for v in sh.data.vertices:
        if v.co.z > 5.2:
            v.co.x += 0.18 * (v.co.z - 5.2)  # the top flops to one side
    stitches = []
    for k in range(7):
        x = -0.27 + k * 0.09
        stitches.append(kit.box("s", 0.02, 0.03, 0.14, at=(x, 0.73 - 0.3 * x * x, 4.38 + 0.04 * x)))
    seam = rod("Seam", [(-0.3, 0.73, 4.37), (0.3, 0.72, 4.39)], 0.015, segs=4)
    rope = kit.torus("Rope", 0.7, 0.05, at=(0, 0, 4.08), segs=24, csegs=6)
    ends = [rod("e", [(0.6, 0.4, 4.08), (0.7, 0.55, 3.8)], [0.04, 0.03], segs=5),
            rod("e", [(0.55, 0.45, 4.08), (0.5, 0.62, 3.85)], [0.04, 0.03], segs=5)]
    return [Hd(sh, "s", mat="Fabric"), Hd(joined("Stitch", stitches + [seam]), "dark"),
            Hd(joined("Rope", [rope] + ends), "p", mat="Fabric")]


@style("heads", "prong", hair=False)
def m_prong():
    # a smooth cosmic helm with the face open and tall prongs rising from its sides, a gem at the brow
    sh = shell("Shell", hole=lambda a, z: abs(a) < 0.9 and z < 4.98, top=5.36)
    prongs = []
    for s in (-1, 1):
        for k, (z, h) in enumerate(((4.6, 0.85), (4.85, 1.1), (5.05, 0.75))):
            prongs.append(cone("p", 0.09, 0.0, h, (s * 0.7, -0.12 - 0.12 * k, z), segs=6,
                               axis=(s * 0.35, -0.1 * k, 1)))
    gem = ball("Gem", 0.08, (0, 0.74, 5.03), scale=(1, 0.5, 1.4), segs=10, rings=6)
    return [Hd(sh, "p", mat="Metal"), Hd(joined("Prongs", prongs), "gold", mat="Metal"), Hd(gem, "a", True)]


@style("heads", "winghelm", hair=False)
def m_winghelm():
    # an open-faced helm with a feathered wing sweeping up and back at each side, a nose guard and a crest line
    sh = shell("Shell", hole=lambda a, z: abs(a) < 0.88 and z < 4.96, top=5.34)
    wings = []
    for s in (-1, 1):
        for k in range(4):
            length = 0.9 - 0.15 * k
            ang = 0.95 - 0.28 * k
            base = (s * 0.7, -0.05 - 0.05 * k, 4.85)
            tip = (s * (0.75 + 0.3 * math.cos(ang)), -0.05 - 0.05 * k - length * 0.6, 4.85 + length * math.sin(ang))
            wings.append(strip("f", bez([base, ((base[0] + tip[0]) / 2 + s * 0.08, (base[1] + tip[1]) / 2,
                                                 (base[2] + tip[2]) / 2), tip], 6),
                               [0.16, 0.2, 0.2, 0.17, 0.12, 0.03], up=(1, 0, 0), thick=0.035))
    guard = flat_shape("Guard", [(-0.07, 0.05), (0.07, 0.05), (0.04, -0.4), (-0.04, -0.4)], 0.05, (0, 0.73, 4.92),
                       axis="Y")
    return [Hd(sh, "p", mat="Metal"), Hd(joined("Wings", wings), "white"), Hd(guard, "gold", mat="Metal")]


# ================================================================ headwear (the Headwear tab)
@style("hats", "demonhorns")
def h_demonhorns():
    hs = pair_ob(lambda s: horn(s, (0.35, 0.1, 5.1), (0.85, 0.1, 5.35), (0.75, 0.3, 6.0), 0.15, n=12, segs=12))
    rings = [kit.torus("r", 0.13, 0.03, at=(s * 0.48, 0.1, 5.2), segs=14, csegs=5, axis="X") for s in (-1, 1)]
    return [Hd(joined("Horns", hs), "dark"), Hd(joined("Rings", rings), "gold", mat="Metal")]


@style("hats", "devilhorns")
def h_devilhorns():
    hs = pair_ob(lambda s: horn(s, (0.28, 0.25, 5.14), (0.36, 0.3, 5.38), (0.3, 0.42, 5.55), 0.08, n=8))
    return [Hd(joined("Horns", hs), "glowRed")]


@style("hats", "longhorns")
def h_longhorns():
    hs = pair_ob(lambda s: horn(s, (0.3, 0.05, 5.15), (0.6, -0.6, 5.7), (0.55, -1.25, 5.45), 0.12, n=14))
    bands = [kit.torus("b", 0.1, 0.025, at=(s * 0.36, -0.02, 5.25), segs=12, csegs=5, axis="Z") for s in (-1, 1)]
    return [Hd(joined("Horns", hs), "white"), Hd(joined("Bands", bands), "dark")]


@style("hats", "elfears")
def h_elfears():
    ears = []
    for s in (-1, 1):
        e = flat_shape("e", [(0.12, 0.15), (-0.15, 0.22), (-0.8, 0.45), (-0.2, -0.05), (0.1, -0.18)], 0.06,
                       (s * 0.62, 0.02, 4.68), axis="X")
        for v in e.data.vertices:
            v.co.x += s * 0.55 * max(0.0, -v.co.y)
        ears.append(e)
    return [Hd(joined("Ears", ears), "skin")]


def top_ears(name, w, h, inner, tilt=0.15, x=0.35, z=5.12, y=0.0, round_=0.0):
    outs, ins = [], []
    for s in (-1, 1):
        pts = [(w, 0.0), (w * 0.3 * round_, h * (1 - 0.1 * round_)), (0.0, h), (-w * 0.3 * round_, h * 0.9),
               (-w, 0.0)]
        o = flat_shape("o", pts, 0.1, (0, 0, 0), axis="Y")
        i = flat_shape("i", [(u * inner, v * inner) for u, v in pts], 0.04, (0, 0, 0), axis="Y")
        for ob, dy in ((o, 0.0), (i, 0.06)):
            for v in ob.data.vertices:
                v.co.y += dy
            wear.turn(ob, (0, s * tilt, 0), (0, 0, 0))
            for v in ob.data.vertices:
                v.co.x += s * x
                v.co.y += y
                v.co.z += z
        outs.append(o)
        ins.append(i)
    return outs, ins


@style("hats", "wolfears")
def h_wolfears():
    o, i = top_ears("w", 0.2, 0.5, 0.6, tilt=0.25)
    return [Hd(joined("Ears", o), "hair", mat="Fabric"), Hd(joined("Inner", i), "dark")]


@style("hats", "foxears")
def h_foxears():
    o, i = top_ears("f", 0.25, 0.6, 0.6, tilt=0.35, x=0.38)
    return [Hd(joined("Ears", o), "p", mat="Fabric"), Hd(joined("Inner", i), "white", mat="Fabric")]


@style("hats", "bunnyears")
def h_bunnyears():
    o, i = top_ears("b", 0.13, 1.05, 0.65, tilt=0.12, x=0.22, round_=1.0)
    # one ear flops over at the top
    for v in o[1].data.vertices:
        if v.co.z > 5.8:
            v.co.x += 0.6 * (v.co.z - 5.8)
            v.co.z -= 0.4 * (v.co.z - 5.8)
    for v in i[1].data.vertices:
        if v.co.z > 5.8:
            v.co.x += 0.6 * (v.co.z - 5.8)
            v.co.z -= 0.4 * (v.co.z - 5.8)
    band_ = wrap("Band", -PI, PI, [(5.02, 0.62), (5.08, 0.58)], thick=0.04)
    return [Hd(joined("Ears", o), "white", mat="Fabric"), Hd(joined("Inner", i), "a", mat="Fabric"),
            Hd(band_, "dark")]


@style("hats", "antennae")
def h_antennae():
    st = pair_ob(lambda s: rod("a", bez([(s * 0.18, 0.2, 5.18), (s * 0.3, 0.35, 5.7), (s * 0.55, 0.3, 6.05)], 8),
                                    0.025, segs=6))
    tips = [ball("t", 0.08, (s * 0.55, 0.3, 6.07), segs=10, rings=6) for s in (-1, 1)]
    band_ = wrap("Band", -PI, PI, [(5.0, 0.62), (5.07, 0.58)], thick=0.04)
    return [Hd(joined("Stalks", st + [band_]), "dark"), Hd(joined("Tips", tips), "a", True)]


@style("hats", "featherantennae")
def h_featherantennae():
    stalks, fronds = [], []
    for s in (-1, 1):
        path = bez([(s * 0.15, 0.35, 5.15), (s * 0.25, 0.6, 5.65), (s * 0.6, 0.45, 5.95)], 10)
        stalks.append(rod("s", path, 0.02, segs=5))
        for k in range(2, 10):
            p = Vector(path[k])
            d = (Vector(path[min(k + 1, 9)]) - Vector(path[k - 1])).normalized()
            side = d.cross(Vector((0, 1, 0))).normalized()
            ln = 0.18 * math.sin(PI * (k - 1) / 9) + 0.04
            for sd in (-1, 1):
                fronds.append(rod("f", [tuple(p), tuple(p + side * sd * ln + d * 0.04)], [0.012, 0.004], segs=4))
    return [Hd(joined("Stalks", stalks), "dark"), Hd(joined("Fronds", fronds), "s")]


def almond(name, w, h, at, depth=0.03):
    pts = [(math.cos(2 * PI * k / 14) * w, math.sin(2 * PI * k / 14) * h * (1 - 0.3 * math.cos(2 * PI * k / 14) ** 2))
           for k in range(14)]
    return flat_shape(name, pts, depth, at, axis="Y")


@style("hats", "thirdeye")
def h_thirdeye():
    # a glowing third eye on the forehead in a gold setting
    lid = almond("Lid", 0.2, 0.12, (0, 0.62, 5.07), depth=0.04)
    eye = almond("Eye", 0.155, 0.085, (0, 0.645, 5.07), depth=0.03)
    pupil = ball("Pupil", 0.05, (0, 0.665, 5.07), scale=(0.6, 0.5, 1.3), segs=8, rings=5)
    return [Hd(lid, "gold", mat="Metal"), Hd(eye, "a", True), Hd(pupil, "dark")]


@style("hats", "eyerow")
def h_eyerow():
    # a row of small glowing eyes on a band across the forehead and temples
    band_ = wrap("Band", -1.3, 1.3, band(4.98, 5.14, 0.635), thick=0.03)
    eyes, pupils = [], []
    for k in range(5):
        a = (k - 2) * 0.42
        x, y = heads.sp(a, 0.66)
        e = ball("e", 0.06, (x, y, 5.06), scale=(1.3, 0.5, 0.8), segs=10, rings=6)
        eyes.append(e)
        x2, y2 = heads.sp(a, 0.685)
        pupils.append(ball("p", 0.022, (x2, y2, 5.06), scale=(0.6, 0.5, 1.3), segs=6, rings=4))
    return [Hd(band_, "dark"), Hd(joined("Eyes", eyes), "a", True), Hd(joined("Pupils", pupils), "dark")]


@style("hats", "browspikes")
def h_browspikes():
    sp = []
    for k in range(7):
        a = (k - 3) * 0.32
        x, y = heads.sp(a, 0.6)
        sp.append(cone("s", 0.06, 0.0, 0.22, (x, y, 5.04), segs=5, axis=(x * 0.4, y * 0.5, 1)))
    for k in range(5):
        y = 0.35 - k * 0.22
        sp.append(cone("c", 0.08, 0.0, 0.3 - 0.03 * k, (0, y, 5.2 - 0.06 * k * k * 0.3), segs=5, axis=(0, -0.3, 1)))
    return [Hd(joined("Spikes", sp), "white")]


@style("hats", "sunhat")
def h_sunhat():
    # a wide straw sun hat with a red band
    brim = kit.cyl("Brim", 1.25, 1.25, 0.04, at=(0, 0, 5.02), segs=32)
    for v in brim.data.vertices:
        r = math.hypot(v.co.x, v.co.y)
        v.co.z -= 0.08 * max(0.0, r - 0.7)
    crown = kit.loft("Crown", [(5.0, 0.66, 0.66, 0, 0), (5.25, 0.64, 0.64, 0, 0), (5.42, 0.56, 0.56, 0, 0),
                               (5.5, 0.4, 0.4, 0, 0)], segs=28, power=2.0, cap=(False, True))
    kit.shade_auto(crown, 50)
    band_ = kit.cyl("Band", 0.665, 0.655, 0.12, at=(0, 0, 5.1), segs=28)
    return [Hd(joined("Straw", [brim, crown]), "gold", mat="Fabric"), Hd(band_, "glowRed", mat="Fabric")]


@style("hats", "blindfold")
def h_blindfold():
    # a cloth band over the eyes, knotted at the back with two tails
    b = wrap("Band", -PI, PI, band(4.74, 4.98, 0.625), thick=0.03)
    knot = ball("Knot", 0.08, (0, -0.64, 4.86), scale=(1.2, 0.7, 1), segs=8, rings=5)
    tails = [strip("t", [(s * 0.04, -0.66, 4.85), (s * 0.12, -0.72, 4.6), (s * 0.18, -0.74, 4.35)], 0.14,
                   up=(1, 0, 0), thick=0.02) for s in (-1, 1)]
    return [Hd(joined("Cloth", [b, knot] + tails), "dark", mat="Fabric")]


@style("hats", "muzzle")
def h_muzzle():
    # a short bamboo piece held across the mouth by a cord round the back of the head
    cane = kit.cyl("Cane", 0.07, 0.07, 0.78, at=(0, 0.66, 4.35), segs=12, axis="X")
    nodes = [kit.torus("n", 0.072, 0.015, at=(x, 0.66, 4.35), segs=12, csegs=4, axis="X") for x in (-0.2, 0.2)]
    cord = wrap("Cord", 0.62, 2 * PI - 0.62, band(4.34, 4.37, 0.62), thick=0.015)
    return [Hd(joined("Cane", [cane] + nodes), "s", mat="Wood"), Hd(cord, "glowRed", mat="Fabric")]


# ================================================================ tails (the new Tail slot, on the lower torso)
ROOT = (0.0, BY + 0.02, WZ - 0.05)


def tail_rod(name, ctrl, r0, r1, n=16, segs=10, power=1.0):
    return rod(name, bez([ROOT] + ctrl, n), taper(n, r0, r1, power), segs=segs)


@style("tails", "devil")
def t_devil():
    path = bez([ROOT, (0, -1.0, 1.5), (0.25, -1.6, 2.6), (0.15, -1.75, 3.2)], 16)
    t = rod("Tail", path, taper(16, 0.11, 0.05), segs=8)
    tip = Vector(path[-1])
    spade = outline("Spade", [(0, 0.38), (0.2, 0.1), (0.14, -0.04), (0, 0.02), (-0.14, -0.04), (-0.2, 0.1)], 0.05,
                    at=tuple(tip), axis="X")
    wear.turn(spade, (0, 0, PI / 2), tuple(tip))
    return [Wa(t, "p"), Wa(spade, "p")]


@style("tails", "lizard")
def t_lizard():
    path = bez([ROOT, (0, -1.0, 1.2), (0.3, -2.0, 0.3), (0.7, -2.6, 0.2)], 18)
    t = rod("Tail", path, taper(18, 0.32, 0.02, 0.9), segs=12)
    ridge = [cone("r", 0.05, 0.0, 0.12, tuple(Vector(path[k]) + Vector((0, 0, taper(18, 0.32, 0.02, 0.9)[k] - 0.02))),
                  segs=4, axis=(0, 0, 1)) for k in range(1, 16, 2)]
    return [Wa(t, "p"), Wa(joined("Ridge", ridge), "s")]


@style("tails", "fox")
def t_fox():
    path = bez([ROOT, (0, -0.8, 1.6), (0.5, -1.6, 2.3), (0.9, -1.6, 3.2)], 16)
    radii = [0.12 + 0.38 * math.sin(PI * min(1.0, k / 15 * 1.15)) ** 0.8 for k in range(16)]
    radii[-1] = 0.05
    body = rod("Tail", path[:12], radii[:12], segs=14)
    tip = rod("Tip", path[11:], radii[11:], segs=14)
    return [Wa(body, "p", mat="Fabric"), Wa(tip, "white", mat="Fabric")]


@style("tails", "monkey")
def t_monkey():
    pts = [ROOT, (0, -0.9, 1.1), (0, -1.4, 1.6), (0, -1.6, 2.4)]
    path = bez(pts, 12)
    # a curl at the end
    c = Vector(path[-1]) + Vector((0, 0.25, 0))
    for k in range(1, 11):
        a = PI + k * 0.55
        path.append(tuple(c + Vector((0, 0.25 * math.cos(a) * (1 - k * 0.05), 0.25 * math.sin(a) * (1 - k * 0.05)))))
    t = rod("Tail", path, taper(len(path), 0.1, 0.05), segs=8)
    return [Wa(t, "hair", mat="Fabric")]


@style("tails", "stinger")
def t_stinger():
    path = bez([ROOT, (0, -1.3, 0.9), (0, -1.6, 3.5), (0, -0.5, 4.0)], 9)
    segs_, joints = [], []
    for k in range(8):
        a, b = Vector(path[k]), Vector(path[k + 1])
        r = 0.2 - 0.012 * k
        segs_.append(rod("s", [tuple(a.lerp(b, 0.08)), tuple(a.lerp(b, 0.5)), tuple(a.lerp(b, 0.92))],
                         [r * 0.8, r, r * 0.8], segs=10))
        joints.append(ball("j", r * 0.7, tuple(b), segs=8, rings=5))
    tip = Vector(path[-1])
    bulb = ball("Bulb", 0.16, tuple(tip), scale=(1, 1.3, 1), segs=10, rings=6)
    sting = cone("Sting", 0.08, 0.0, 0.42, tuple(tip + Vector((0, 0.12, -0.02))), segs=8, axis=(0, 1, -0.9))
    return [Wa(joined("Plates", segs_), "p", mat="Foil"), Wa(joined("Joints", joints + [bulb]), "dark"),
            Wa(sting, "a", True)]


@style("tails", "dragon")
def t_dragon():
    path = bez([ROOT, (0, -1.2, 1.0), (-0.5, -2.2, 0.6), (-0.9, -2.8, 0.9)], 18)
    rad = taper(18, 0.34, 0.03, 0.85)
    t = rod("Tail", path, rad, segs=12)
    spikes = []
    for k in range(1, 17, 2):
        p = Vector(path[k]) + Vector((0, 0, rad[k] * 0.85))
        spikes.append(cone("s", 0.09 * (1 - k / 20), 0.0, 0.3 * (1 - k / 22), tuple(p), segs=4, axis=(0, -0.5, 1)))
    tip = Vector(path[-1])
    blade = outline("Blade", [(0, 0.3), (0.16, 0), (0, -0.12), (-0.16, 0)], 0.05, at=tuple(tip), axis="Z")
    return [Wa(t, "p"), Wa(joined("Spikes", spikes + [blade]), "s")]


@style("tails", "cat")
def t_cat():
    path = bez([ROOT, (0, -0.9, 0.7), (0.0, -1.0, 2.2), (0.4, -1.3, 2.9), (0.5, -1.1, 3.3)], 16)
    t = rod("Tail", path, taper(16, 0.11, 0.08), segs=8)
    tip = ball("Tip", 0.09, path[-1], segs=8, rings=5)
    return [Wa(joined("Tail", [t, tip]), "p", mat="Fabric")]


@style("tails", "mech")
def t_mech():
    path = bez([ROOT, (0, -1.0, 0.9), (0.2, -1.9, 1.6), (0.3, -2.3, 2.6)], 9)
    plates, joints = [], []
    for k in range(8):
        a, b = Vector(path[k]), Vector(path[k + 1])
        r = 0.17 - 0.011 * k
        plates.append(kit.tube_along("p", [a.lerp(b, 0.1), a.lerp(b, 0.9)], [r, r * 0.92], segs=6))
        joints.append(kit.tube_along("j", [b - (b - a).normalized() * 0.05, b + (b - a).normalized() * 0.05],
                                     [r * 0.7, r * 0.7], segs=10))
    tip = Vector(path[-1])
    d = (tip - Vector(path[-2])).normalized()
    blade = cone("Blade", 0.12, 0.0, 0.5, tuple(tip), segs=4, axis=tuple(d))
    return [Wa(joined("Plates", plates, 30), "s", mat="Metal"), Wa(joined("Joints", joints), "a", True),
            Wa(blade, "white", mat="Metal")]


# ================================================================ back pieces (the Back bling tab)
def tendril(sx, sz, reach, wave, r0, spikes=False):
    base = Vector((sx * 0.4, BY - 0.02, sz))
    ctrl = [base, base + Vector((sx * 0.4, -0.7, 0.3)), base + Vector((sx * reach * 0.6, -1.0, wave)),
            base + Vector((sx * reach, -0.6, wave * 1.8))]
    path = bez(ctrl, 16)
    rad = taper(16, r0, 0.015, 0.9)
    parts = [rod("t", path, rad, segs=10)]
    tips = []
    if spikes:
        for k in range(3, 14, 3):
            p = Vector(path[k])
            tips.append(cone("s", rad[k] * 0.5, 0.0, rad[k] * 2.2, tuple(p), segs=4, axis=(0, 0.2, 1)))
        tip = Vector(path[-1])
        d = (tip - Vector(path[-3])).normalized()
        tips.append(cone("b", 0.1, 0.0, 0.45, tuple(tip), segs=4, axis=tuple(d)))
    return parts, tips


@style("backs", "tendrils")
def b_tendrils():
    body = []
    for sx, sz, reach, wave in ((-1, 3.7, 1.6, 0.9), (1, 3.7, 1.6, 0.9), (-1, 3.1, 2.0, -0.2), (1, 3.1, 2.0, -0.2),
                                (-1, 2.6, 1.4, -0.9), (1, 2.6, 1.4, -0.9)):
        p, _ = tendril(sx, sz, reach, wave, 0.15)
        body += p
    hub = ball("Hub", 0.4, (0, BY - 0.05, 3.15), scale=(1.3, 0.4, 1.6), segs=12, rings=8)
    return [To(joined("Tendrils", body, 60), "dark"), To(hub, "p")]


@style("backs", "spiketendrils")
def b_spiketendrils():
    body, tips = [], []
    for sx, sz, reach, wave in ((-1, 3.6, 1.8, 1.0), (1, 3.6, 1.8, 1.0), (-1, 2.8, 1.9, -0.6), (1, 2.8, 1.9, -0.6)):
        p, t = tendril(sx, sz, reach, wave, 0.17, spikes=True)
        body += p
        tips += t
    return [To(joined("Tendrils", body, 60), "p"), To(joined("Spikes", tips), "white")]


def jointed(base, knee, end, r, claw=True):
    """A mechanical arm: a shoulder ball, two struts with an elbow ball, and a three-finger claw."""
    base, knee, end = Vector(base), Vector(knee), Vector(end)
    struts = [kit.tube_along("s", [base, knee], [r, r * 0.85], segs=8),
              kit.tube_along("s", [knee, end], [r * 0.8, r * 0.65], segs=8)]
    joints = [ball("j", r * 1.35, tuple(base), segs=10, rings=6), ball("j", r * 1.2, tuple(knee), segs=10, rings=6)]
    claws = []
    if claw:
        d = (end - knee).normalized()
        side = d.cross(Vector((0, 0, 1)))
        side = side.normalized() if side.length > 1e-3 else Vector((1, 0, 0))
        up = side.cross(d).normalized()
        for k in range(3):
            a = 2 * PI * k / 3
            o = side * math.cos(a) + up * math.sin(a)
            claws.append(rod("c", [tuple(end), tuple(end + d * 0.2 + o * 0.16), tuple(end + d * 0.38 + o * 0.05)],
                             [r * 0.5, r * 0.4, 0.01], segs=5))
        joints.append(ball("w", r, tuple(end), segs=8, rings=5))
    return struts, joints, claws


@style("backs", "mecharms")
def b_mecharms():
    s_all, j_all, c_all = [], [], []
    for sx in (-1, 1):
        for up, (kz, ez) in ((1, (4.6, 5.0)), (-1, (2.5, 2.0))):
            base = (sx * 0.45, BY - 0.15, 3.2 + 0.35 * up)
            knee = (sx * 1.1, BY - 0.9, kz)
            end = (sx * 1.9, BY - 0.3, ez)
            s, j, c = jointed(base, knee, end, 0.1)
            s_all += s
            j_all += j
            c_all += c
    pack = rbox("Pack", 1.0, 0.3, 1.0, at=(0, BY - 0.14, 3.2), bev=0.08)
    return [To(joined("Struts", s_all), "s", mat="Metal"), To(joined("Joints", j_all + [pack]), "dark",
                                                                mat="Metal"),
            To(joined("Claws", c_all), "a", True)]


@style("backs", "secondarms")
def b_secondarms():
    # a second pair of blocky arms from the shoulder blades, reaching out and forward (sleeve, skin, glove)
    sleeves, hands = [], []
    for sx in (-1, 1):
        sh = Vector((sx * 0.6, BY - 0.25, 3.3))
        el = sh + Vector((sx * 0.75, -0.25, -0.35))
        wr = el + Vector((sx * 0.35, 0.45, -0.45))
        sleeves.append(kit.tube_along("u", [sh, el], [0.3, 0.27], segs=4))
        sleeves.append(kit.tube_along("l", [el, wr], [0.27, 0.24], segs=4))
        sleeves.append(ball("e", 0.27, tuple(el), segs=8, rings=5))
        hands.append(rbox("h", 0.4, 0.4, 0.34, at=tuple(wr + (wr - el).normalized() * 0.15), bev=0.06))
    return [To(joined("Sleeves", sleeves, 30), "p"), To(joined("Hands", hands), "s")]


@style("backs", "spiderlegs")
def b_spiderlegs():
    legs, tips = [], []
    for sx in (-1, 1):
        for k, z in enumerate((3.7, 3.3, 2.9)):
            base = Vector((sx * 0.35, BY - 0.1, z))
            knee = Vector((sx * (1.2 + 0.2 * k), BY - 0.8 + 0.25 * k, z + 1.1 - 0.35 * k))
            foot = Vector((sx * (2.0 + 0.15 * k), BY - 0.4 + 0.3 * k, z - 0.5 - 0.2 * k))
            legs.append(rod("u", [tuple(base), tuple(knee)], [0.07, 0.055], segs=6))
            legs.append(rod("l", [tuple(knee), tuple(foot)], [0.05, 0.02], segs=6))
            tips.append(ball("k", 0.075, tuple(knee), segs=8, rings=5))
    pod = ball("Pod", 0.35, (0, BY - 0.15, 3.3), scale=(1.1, 0.5, 1.4), segs=12, rings=8)
    return [To(joined("Legs", legs), "dark", mat="Metal"), To(joined("Knees", tips + [pod]), "a", True)]


def halo_ring(make, n, r, cz, y):
    out = []
    for k in range(n):
        a = 2 * PI * k / n
        c = Vector((math.cos(a) * r, y, cz + math.sin(a) * r))
        out.append(make(c, a))
    return out


@style("backs", "bladehalo")
def b_bladehalo():
    # a ring of floating blades behind the shoulders, points outward (the floating weapon halo)
    blades, grips = [], []

    def blade(c, a):
        d = Vector((math.cos(a), 0, math.sin(a)))
        side = Vector((-math.sin(a), 0, math.cos(a)))
        p0 = c - d * 0.2
        pts3 = [p0 + side * 0.08, p0 + d * 0.75 + side * 0.06, p0 + d * 0.95, p0 + d * 0.75 - side * 0.06,
                p0 - side * 0.08]
        bl = outline("b", [(v.x, v.z) for v in pts3], 0.035, at=(0, c.y, 0), axis="Y")
        g = kit.tube_along("g", [p0 - d * 0.3, p0], [0.04, 0.04], segs=6)
        gd = kit.tube_along("x", [p0 - side * 0.15, p0 + side * 0.15], [0.035, 0.035], segs=6)
        grips.append(joined("gg", [g, gd]))
        return bl
    blades = halo_ring(blade, 8, 0.75, 3.75, BY - 0.6)
    hoop = kit.torus("Hoop", 0.55, 0.03, at=(0, BY - 0.6, 3.75), segs=32, csegs=6, axis="Y")
    return [To(joined("Blades", blades, 30), "white", mat="Metal"), To(joined("Grips", grips), "s"),
            To(hoop, "a", True, alpha=0.2)]


@style("backs", "spearhalo")
def b_spearhalo():
    spears, heads_ = [], []

    def spear(c, a):
        d = Vector((math.cos(a), 0, math.sin(a)))
        s0 = c - d * 0.5
        shaft = kit.tube_along("s", [s0, c + d * 0.55], [0.03, 0.03], segs=6)
        tip = c + d * 0.55
        heads_.append(cone("h", 0.09, 0.0, 0.32, tuple(tip), segs=4, axis=tuple(d)))
        return shaft
    spears = halo_ring(spear, 6, 0.85, 3.8, BY - 0.55)
    core = ball("Core", 0.16, (0, BY - 0.55, 3.8), segs=12, rings=8)
    return [To(joined("Shafts", spears), "s", mat="Wood"), To(joined("Heads", heads_), "gold", mat="Metal"),
            To(core, "a", True)]


@style("backs", "shell")
def b_shell():
    # a beetle's shell: two glossy domed wing cases over the back, split down the middle, ridged
    cases, ridges = [], []
    for sx in (-1, 1):
        c = kit.loft("c", [(2.2, 0.15, 0.05, sx * 0.5, BY - 0.1), (2.6, 0.48, 0.25, sx * 0.5, BY - 0.2),
                           (3.3, 0.55, 0.34, sx * 0.52, BY - 0.25), (3.9, 0.46, 0.28, sx * 0.48, BY - 0.2),
                           (4.15, 0.25, 0.12, sx * 0.4, BY - 0.12)], segs=18, power=2.0)
        kit.shade_auto(c, 60)
        cases.append(c)
        ridges.append(rod("r", [(sx * 0.5, BY - 0.48, 2.5), (sx * 0.53, BY - 0.6, 3.3), (sx * 0.48, BY - 0.5, 3.95)],
                          0.03, segs=5))
    return [To(joined("Cases", cases), "p", mat="Foil"), To(joined("Ridges", ridges), "dark")]


# ================================================================ arm swaps (the Arms tab)
# the left arm: upper x -2..-1, z 3.15..4.0; lower z 2.3..3.15; hand z 2.0..2.3 (centre x -1.5)
AX = -1.5


def L(ob, at, role, glow=False, mat=None, alpha=0.0):
    """A left piece and its mirrored right."""
    wear.bake(ob)
    return wear.pair(ob, at, role, glow, mat, alpha)


def keep_side(pieces, side):
    """Only one side's pieces (the other side's meshes are removed from the scene)."""
    out = []
    for p in pieces:
        if p.at.startswith(side):
            out.append(p)
        else:
            bpy.data.objects.remove(p.ob, do_unlink=True)
    return out


def right_only(pieces):
    return keep_side(pieces, "r")


def left_only(pieces):
    return keep_side(pieces, "l")


def robot_arm(name):
    up = joined(name + "Up", [rbox("u", 1.12, 1.12, 0.78, at=(AX, 0, 3.6), bev=0.12),
                              kit.cyl("s", 0.6, 0.6, 0.18, at=(AX, 0, 3.95), segs=16)])
    lo = joined(name + "Lo", [rbox("l", 1.08, 1.08, 0.7, at=(AX, 0, 2.75), bev=0.1),
                              rbox("v", 0.5, 0.06, 0.4, at=(AX, 0.56, 2.75), bev=0.02)])
    hand = rbox(name + "Hand", 1.06, 1.06, 0.36, at=(AX, 0, 2.15), bev=0.06)
    glow = joined(name + "Glow", [kit.torus("e", 0.56, 0.05, at=(AX, 0, 3.16), segs=20, csegs=5),
                                  kit.box("k", 0.6, 0.04, 0.05, at=(AX, 0.55, 2.2))])
    return (L(up, "luarm", "s", mat="Metal") + L(lo, "llarm", "s", mat="Metal") + L(hand, "lhand", "dark",
                                                                                      mat="Metal")
            + L(glow, "llarm", "a", True))


@style("arms", "robotarm")
def a_robotarm():
    return right_only(robot_arm("Robot"))


@style("arms", "robotarms")
def a_robotarms():
    return robot_arm("Robot")


def rocks(n, x0, x1, z0, z1, r, seed):
    out = []
    for k in range(n):
        f = (k * 0.618 + seed) % 1.0
        g = (k * 0.381 + seed * 2) % 1.0
        a = 2 * PI * f
        p = (x0 + (x1 - x0) * 0.5 + math.cos(a) * 0.48, math.sin(a) * 0.48, z0 + (z1 - z0) * g)
        b = kit.sphere("r", r * (0.8 + 0.4 * g), at=p, scale=(1.1, 1.1, 0.8), segs=6, rings=4)
        kit.shade_auto(b, 20)
        out.append(b)
    return out


@style("arms", "stonefist")
def a_stonefist():
    fist = kit.sphere("Fist", 0.72, at=(AX, 0, 2.15), scale=(1, 1, 0.85), segs=8, rings=6)
    kit.shade_auto(fist, 20)
    knuck = [kit.sphere("k", 0.18, at=(AX - 0.3 + 0.2 * k, 0.55, 2.0), segs=6, rings=4) for k in range(4)]
    fore = rocks(10, -2.0, -1.0, 2.35, 3.1, 0.3, 0.1) + [rbox("c", 1.1, 1.1, 0.8, at=(AX, 0, 2.72), bev=0.15)]
    return right_only(L(joined("Fist", [fist] + knuck, 20), "lhand", "s", mat="Wood")
                      + L(joined("Rocks", fore, 20), "llarm", "s", mat="Wood"))


@style("arms", "stonearms")
def a_stonearms():
    up = rocks(10, -2.0, -1.0, 3.2, 3.95, 0.3, 0.3) + [rbox("c", 1.1, 1.1, 0.82, at=(AX, 0, 3.58), bev=0.15)]
    lo = rocks(10, -2.0, -1.0, 2.35, 3.1, 0.3, 0.7) + [rbox("c", 1.1, 1.1, 0.8, at=(AX, 0, 2.72), bev=0.15)]
    cracks = [kit.box("c", 0.04, 0.04, 0.5, at=(AX + 0.2 * k - 0.2, 0.52, 2.75 + 0.3 * (k % 2))) for k in range(3)]
    return (L(joined("Up", up, 20), "luarm", "s", mat="Wood") + L(joined("Lo", lo, 20), "llarm", "s", mat="Wood")
            + L(joined("Cracks", cracks), "llarm", "a", True))


@style("arms", "crystalarm")
def a_crystalarm():
    shards = []
    for k, (z, a, h) in enumerate(((3.85, 0.5, 0.6), (3.5, 2.2, 0.75), (3.3, 4.0, 0.5), (2.95, 1.0, 0.8),
                                   (2.65, 3.0, 0.65), (2.45, 5.0, 0.55), (3.7, 5.5, 0.45))):
        d = (math.cos(a), math.sin(a), 0.5)
        base = (AX + math.cos(a) * 0.45, math.sin(a) * 0.45, z)
        shards.append(cone("s", 0.16, 0.0, h, base, segs=5, axis=d))
    sheath = rbox("Sheath", 1.06, 1.06, 1.6, at=(AX, 0, 3.1), bev=0.1)
    pieces = L(joined("Shards", shards, 20), "llarm", "ice", True, alpha=0.2) + L(sheath, "llarm", "a", mat="Glass",
                                                                                   alpha=0.5)
    return right_only(pieces)


@style("arms", "boneclaws")
def a_boneclaws():
    claws = []
    for k in range(3):
        x = AX - 0.28 + 0.28 * k
        claws.append(rod("c", bez([(x, 0.35, 2.15), (x, 0.55, 1.6), (x, 0.85, 1.15)], 6),
                         [0.05, 0.045, 0.04, 0.03, 0.02, 0.004], segs=6))
    guard = rbox("Guard", 1.04, 1.04, 0.2, at=(AX, 0, 2.2), bev=0.04)
    return L(joined("Claws", claws), "lhand", "white", mat="Metal") + L(guard, "lhand", "dark")


@style("arms", "metalarm")
def a_metalarm():
    plates = []
    for k in range(4):
        plates.append(rbox("u", 1.06, 1.06, 0.19, at=(AX, 0, 3.27 + k * 0.21), bev=0.04))
    for k in range(4):
        plates.append(rbox("l", 1.04, 1.04, 0.19, at=(AX, 0, 2.42 + k * 0.21), bev=0.04))
    hand = rbox("Hand", 1.04, 1.04, 0.34, at=(AX, 0, 2.15), bev=0.05)
    pieces = (L(joined("Up", plates[:4]), "luarm", "white", mat="Metal") +
              L(joined("Lo", plates[4:]), "llarm", "white", mat="Metal") + L(hand, "lhand", "dark", mat="Metal"))
    return left_only(pieces)


def surface_line(name, pts, r=0.022):
    return rod(name, pts, r, segs=5)


@style("arms", "veins")
def a_veins():
    up, lo = [], []
    for k in range(3):
        x = AX - 0.3 + 0.3 * k
        up.append(surface_line("u", [(x, 0.505, 3.95), (x + 0.1, 0.505, 3.6), (x - 0.05, 0.505, 3.2)]))
        lo.append(surface_line("l", [(x - 0.05, 0.505, 3.15), (x + 0.12, 0.505, 2.75), (x, 0.505, 2.35)]))
        up.append(surface_line("b", [(-1.0 - 0.005, -0.3 + 0.3 * k, 3.9), (-1.005, -0.2 + 0.3 * k, 3.3)]))
        lo.append(surface_line("c", [(-2.0 + 0.005, -0.3 + 0.3 * k, 3.1), (-1.995, -0.2 + 0.3 * k, 2.4)]))
    return L(joined("Up", up), "luarm", "a", True) + L(joined("Lo", lo), "llarm", "a", True)


@style("arms", "energyarms")
def a_energyarms():
    up = rbox("Up", 1.2, 1.2, 0.86, at=(AX, 0, 3.58), bev=0.2, segs=3)
    lo = rbox("Lo", 1.2, 1.2, 1.2, at=(AX, 0, 2.6), bev=0.2, segs=3)
    rings = [kit.torus("r", 0.66, 0.035, at=(AX, 0, z), segs=20, csegs=5) for z in (3.2, 2.7, 2.25)]
    return (L(up, "luarm", "a", True, alpha=0.55) + L(lo, "llarm", "a", True, alpha=0.55)
            + L(joined("Rings", rings), "llarm", "white", True))


# ================================================================ chest pieces (the Neck tab)
FY = 0.5  # the torso's front


@style("necks", "core")
def n_core():
    # a six-sided glowing power core in the middle of the chest, in a ringed metal housing
    pts = [(math.cos(PI / 6 + k * PI / 3) * 0.32, math.sin(PI / 6 + k * PI / 3) * 0.32) for k in range(6)]
    house = outline("House", pts, 0.08, at=(0, FY + 0.04, 3.45), axis="Y", bev=0.02)
    core = ball("Core", 0.19, (0, FY + 0.07, 3.45), scale=(1, 0.45, 1), segs=14, rings=8)
    bolts = [ball("b", 0.03, (math.cos(k * PI / 3) * 0.27, FY + 0.09, 3.45 + math.sin(k * PI / 3) * 0.27), segs=6,
                  rings=4) for k in range(6)]
    return [To(joined("House", [house] + bolts), "s", mat="Metal"), To(core, "a", True)]


@style("necks", "collargem")
def n_collargem():
    collar = kit.torus("Collar", 0.55, 0.06, at=(0, 0.0, 4.0), segs=28, csegs=6)
    for v in collar.data.vertices:
        v.co.x *= 1.25
        if v.co.y > 0.2:
            v.co.z -= 0.12 * (v.co.y / 0.6)
    gem = ball("Gem", 0.12, (0, 0.62, 3.84), scale=(1, 0.5, 1.3), segs=12, rings=6)
    setting = kit.torus("Setting", 0.12, 0.025, at=(0, 0.6, 3.84), segs=16, csegs=4, axis="Y")
    return [To(joined("Collar", [collar, setting]), "gold", mat="Metal"), To(gem, "a", True)]


# ---------------------------------------------------------------- build, export, preview
HEADER = ["cosplay.py",
          "The creator's look-alike pieces as meshes (ReplicatedStorage.Art.Cosplay, art/models/Cosplay.rbxm).",
          "Keyed by kit (every kit starts cp_, unique across the Masks, Headwear, Tail, Back bling, Arms and Neck",
          "tabs: LookKit reads this when a tab's own fit has no row): each piece's mesh name, the body part it is",
          "welded to (at), its colour role, glow (Neon), material and transparency, and its box against that body",
          "part's centre in Roblox axes (x right, y up, z back), in studs on the standard blocky rig. A head kit",
          "with hair = false covers the hair."]

# per group: (preview cell, focus z, body parts shown, first view's yaw (the picture tiles' too), second view's)
# (tails and back pieces: the first view is from behind three-quarter, the side that matters)
VIEWS = {"heads": (2.9, 4.85, {"Head"}, 150, 25), "hats": (2.9, 4.95, {"Head"}, 150, 25),
         "tails": (5.2, 2.6, None, 35, 110), "backs": (5.6, 3.2, None, 30, 150),
         "arms": (4.6, 3.0, None, 150, 30), "necks": (3.4, 3.9, None, 160, 30)}


def preview(group, built):
    cell, focus, parts, yf, yb = VIEWS[group]

    def dress(name, at, yaw, pal):
        if parts:
            wear.body(at, yaw, parts=parts, show_hair=name not in COVERS_HAIR and group != "hats")
        else:
            wear.body(at, yaw, suit=(150, 156, 170))
        wear.place(built[name], at, yaw, pal)
    out = os.path.join(kit.ROOT, "preview", "cosplay_%s.png" % group if ONLY is None else
                       "cosplay_%s_test.png" % group)
    wear.grid_preview(built, out, dress, cols=5, cell=cell, px=300, focus=focus, yaw_front=yf, yaw_back=yb)


if __name__ == "__main__":
    rows, built_all = {}, {}
    for group, styles in GROUPS.items():
        styles = {k: v for k, v in styles.items() if ONLY is None or k in ONLY}
        if not styles:
            continue
        built = {name: wear.name_all("Cosplay_" + name, fn()) for name, fn in styles.items()}
        r, built = wear.fit_rows({k: (lambda v=v: v) for k, v in built.items()}, BUDGET)
        for name in r:
            if group == "heads":
                r[name]["flags"] = {"hair": name not in COVERS_HAIR}
        rows.update(r)
        built_all[group] = built
    if not QUICK and ONLY is None:
        objs = [p.ob for b in built_all.values() for ps in b.values() for p in ps]
        kit.export_fbx(objs, os.path.join(kit.ROOT, "export", "Cosplay.fbx"))
        wear.write_fit("CosplayArt", HEADER, rows)
    if "--no-preview" not in sys.argv:
        for built in built_all.values():
            wear.hide_sources(built)  # every group's own copies stay out of the other groups' sheets
        for group, built in built_all.items():
            preview(group, built)
