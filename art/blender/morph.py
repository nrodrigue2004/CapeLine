# morph.py: the Morph path's creature forms as Blender meshes (nate 2026-11-22: "the morph abilities look terrible.
# the animals dont look good." The part-built shells in Config.Morph were PLACEHOLDER ART). Original cartoon designs:
#   Prowler   (Prowler Shift)     a stocky striped big cat: big round head, fluffy cheeks, round ears, a curling tail
#   Skyhawk   (Wild Wings)        a round-bellied raptor with a hooked beak, a crest and broad fingered wings
#   Ramhorn   (Ramhorn Charge)    a humped, shaggy ram-bison with curled ivory horns and heavy hooves
#   Coilfin   (Wild Wings, water) a finned sea serpent in five overlapping segments with a crescent tail
#   Chimera   (Chimera Stampede)  the prowler's body with a shaggy mane, ram horns, small wings and the coilfin's tail
#   Arms      (Many Arms)         six tendril arms with knobbly fists, out of the hero's back
# How a creature is made: each mesh is a signed distance field of ellipsoids and tapered capsules blended with smooth
# unions (the round, squashy cartoon look), meshed with marching cubes (scikit-image) and decimated to a phone budget.
# Every piece that moves on its own (a leg, a wing, the tail, a serpent segment, an arm) is its own mesh with a joint
# point (pivot) that Fx.MorphFx swings it about; the shells are worn on the HumanoidRootPart (arms: the UpperTorso)
# exactly where Config.Morph's part shells sat, so the size a player sees in PvP is unchanged.
# Colour: one baked texture set a creature (art/export/morph/<Look>_{Color,Normal,Roughness,Metalness}.png, embedded
# in the FBX). The colour map is an overlay over the MeshPart's colour (SurfaceAppearance AlphaMode Overlay): the game
# paints the part the hero's Morph colour (CombatFx.colorOf: the path's teal or the hero's shop tint) and the map's
# alpha mixes in the stripes, the pale belly and muzzle, baked occlusion and the fixed colours (eyes, nose, claws,
# horns, beak, the path's pink accent), so every tint gets the same painted creature. For a target colour
# tint * k + c the map stores alpha = 1 - k and colour = c / alpha.
# Output: art/export/Morph.fbx, the maps, src/config/MorphArt.luau (generated), art/preview/morph.png (every look) and
# art/preview/morph_<Look>.png (three views and a mid-stride pose, in two tints).
# Run: ~/tools/bpyenv/bin/python art/blender/morph.py [--only Prowler] [--quick] [--no-preview]
#   (--quick: fewer bake samples and a small preview; needs scikit-image in the bpy env, see notes/Tools.md)
import math
import os
import shutil
import subprocess
import sys

sys.path.insert(0, os.path.dirname(__file__))
import kit  # noqa: E402
import bpy  # noqa: E402
import bmesh  # noqa: E402
import numpy as np  # noqa: E402
from mathutils import Vector  # noqa: E402
from skimage.measure import marching_cubes  # noqa: E402

OUT = os.path.join(kit.ROOT, "export", "morph")
os.makedirs(OUT, exist_ok=True)
ONLY = sys.argv[sys.argv.index("--only") + 1] if "--only" in sys.argv else None
QUICK = "--quick" in sys.argv
TEAL = (20, 190, 160)  # Config.Abilities.setColor.Morph: the preview's tint
ALT = (236, 120, 40)  # a shop tint, to show the overlay paints any colour
ACCENT = (255, 120, 200)  # Config.Fx.paths.Morph.accent

# ---------------------------------------------------------------- the paint regions: (k, c rgb 0..1, roughness)
# tinted regions keep k > 0 (the hero's colour shows); fixed ones have k = 0
REG = {
    "fur": (1.0, (0, 0, 0), 0.72),
    "dark": (0.48, (0, 0, 0), 0.75),
    "deep": (0.3, (0.02, 0.02, 0.03), 0.78),
    "belly": (0.32, (0.66, 0.66, 0.64), 0.75),
    "pale": (0.5, (0.47, 0.47, 0.45), 0.74),
    "eye": (0.0, (0.98, 0.98, 0.95), 0.12),
    "iris": (0.0, (1.0, 0.76, 0.18), 0.12),
    "pupil": (0.0, (0.06, 0.05, 0.08), 0.1),
    "glint": (0.0, (1.0, 1.0, 1.0), 0.05),
    "nose": (0.0, (0.2, 0.1, 0.14), 0.3),
    "inner": (0.0, tuple(c / 255 for c in ACCENT), 0.6),
    "accent": (0.0, tuple(c / 255 for c in ACCENT), 0.5),
    "horn": (0.0, (0.96, 0.89, 0.74), 0.45),
    "hornd": (0.0, (0.8, 0.7, 0.55), 0.5),
    "claw": (0.0, (0.97, 0.95, 0.88), 0.35),
    "beak": (0.0, (1.0, 0.78, 0.22), 0.35),
    "hoof": (0.0, (0.26, 0.21, 0.22), 0.5),
    "mouth": (0.0, (0.36, 0.07, 0.14), 0.4),
    "tooth": (0.0, (1.0, 1.0, 0.97), 0.25),
}
RNAMES = list(REG)
RID = {n: i for i, n in enumerate(RNAMES)}
SHADED = {n for n in RNAMES if n not in ("glint", "eye", "pupil", "iris")}


# ---------------------------------------------------------------- signed distance primitives (Roblox studs: x, up, z; -z is the front)
def rot_matrix(rot):
    if not rot:
        return None
    rx, ry, rz = (math.radians(a) for a in rot)
    X = np.array([[1, 0, 0], [0, math.cos(rx), -math.sin(rx)], [0, math.sin(rx), math.cos(rx)]])
    Y = np.array([[math.cos(ry), 0, math.sin(ry)], [0, 1, 0], [-math.sin(ry), 0, math.cos(ry)]])
    Z = np.array([[math.cos(rz), -math.sin(rz), 0], [math.sin(rz), math.cos(rz), 0], [0, 0, 1]])
    return X @ Y @ Z  # like CFrame.Angles


class Prim:
    def __init__(self, kind, region, k, decal, **kw):
        self.kind, self.region, self.k, self.decal = kind, region, k, decal
        self.__dict__.update(kw)

    def sdf(self, P):
        if self.kind == "ell":
            q = P - self.c
            if self.R is not None:
                q = q @ self.R  # into the ellipsoid's own axes
            r = self.r
            k0 = np.linalg.norm(q / r, axis=1)
            k1 = np.linalg.norm(q / (r * r), axis=1)
            return k0 * (k0 - 1) / np.maximum(k1, 1e-9)
        a, b = self.a, self.b
        ba = b - a
        t = np.clip(((P - a) @ ba) / max(ba @ ba, 1e-9), 0, 1)
        rr = self.ra + (self.rb - self.ra) * t
        return np.linalg.norm(P - (a + t[:, None] * ba), axis=1) - rr

    def box(self):
        if self.kind == "ell":
            m = float(max(self.r))
            return self.c - m, self.c + m
        lo = np.minimum(self.a, self.b) - max(self.ra, self.rb)
        hi = np.maximum(self.a, self.b) + max(self.ra, self.rb)
        return lo, hi


def ell(c, r, region="fur", k=0.25, rot=None, decal=False):
    return Prim("ell", region, k, decal, c=np.array(c, float), r=np.array(r, float), R=rot_matrix(rot))


def cap(a, b, ra, rb=None, region="fur", k=0.2, decal=False):
    return Prim("cap", region, k, decal, a=np.array(a, float), b=np.array(b, float), ra=ra, rb=ra if rb is None else rb)


def chain(points, radii, region="fur", k=0.2, ks=0.05):
    """Tapered capsules through points: the first blends in with k, the rest join tight (ks)."""
    out = []
    for i in range(len(points) - 1):
        out.append(cap(points[i], points[i + 1], radii[i], radii[i + 1], region, k if i == 0 else ks))
    return out


def bezier(p0, p1, p2, p3, n):
    pts = []
    for i in range(n):
        t = i / (n - 1)
        u = 1 - t
        pts.append(tuple(u ** 3 * a + 3 * u * u * t * b + 3 * u * t * t * c + t ** 3 * d for a, b, c, d in zip(p0, p1, p2, p3)))
    return pts


def mirror(prims):
    """The same primitives across x = 0 (the right side from the left)."""
    out = []
    for p in prims:
        q = Prim(p.kind, p.region, p.k, p.decal, **{k: v for k, v in p.__dict__.items() if k not in ("kind", "region", "k", "decal")})
        if p.kind == "ell":
            q.c = p.c * np.array([-1, 1, 1])
            if p.R is not None:
                S = np.diag([-1.0, 1, 1])
                q.R = S @ p.R @ S
        else:
            q.a = p.a * np.array([-1, 1, 1])
            q.b = p.b * np.array([-1, 1, 1])
        out.append(q)
    return out


def field(prims, P):
    d = None
    for p in prims:
        if p.decal:
            continue
        e = p.sdf(P)
        if d is None:
            d = e
        elif p.k <= 1e-4:
            d = np.minimum(d, e)
        else:
            h = np.clip(0.5 + 0.5 * (e - d) / p.k, 0, 1)
            d = e * (1 - h) + d * h - p.k * h * (1 - h)
    return d


# ---------------------------------------------------------------- meshes
LOOKS = {}  # look -> [piece dicts in order]


def rb(p):
    return (p[0], -p[2], p[1])


def piece(look, name, prims, tris, anim=None, pivot=None, h=0.045, pattern=None):
    geo = [p for p in prims if not p.decal]
    lo = np.min([p.box()[0] for p in geo], axis=0) - 0.3
    hi = np.max([p.box()[1] for p in geo], axis=0) + 0.3
    n = np.ceil((hi - lo) / h).astype(int) + 1
    while n.prod() > 4.5e6:
        h *= 1.15
        n = np.ceil((hi - lo) / h).astype(int) + 1
    xs, ys, zs = (lo[i] + np.arange(n[i]) * h for i in range(3))
    G = np.stack(np.meshgrid(xs, ys, zs, indexing="ij"), axis=-1).reshape(-1, 3)
    F = field(prims, G).reshape(n[0], n[1], n[2]).astype(np.float32)
    verts, faces, _, _ = marching_cubes(F, 0.0, spacing=(h, h, h))
    verts += lo
    bm = bmesh.new()
    bv = [bm.verts.new(rb(v)) for v in verts]
    for f in faces:
        try:
            bm.faces.new((bv[f[0]], bv[f[1]], bv[f[2]]))
        except ValueError:
            pass
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=h * 0.02)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    now = len(me.polygons)
    if now > tris:
        m = ob.modifiers.new("Decimate", "DECIMATE")
        m.ratio = tris / now
        m.use_collapse_triangulate = True
        kit.apply_all(ob)
    ob.data.polygons.foreach_set("use_smooth", [True] * len(ob.data.polygons))
    ob.data.update()
    LOOKS.setdefault(look, []).append({"name": name, "ob": ob, "prims": prims, "anim": anim, "pivot": pivot,
                                        "pattern": pattern})
    print("  %s: %d tris" % (name, kit.tris(ob)), flush=True)
    return ob


def smoothstep(e0, e1, x):
    t = np.clip((x - e0) / (e1 - e0), 0, 1)
    return t * t * (3 - 2 * t)


# ================================================================ the Prowler: a stocky striped cartoon big cat
def cat_head(scale=1.0, fierce=False, z0=0.0):
    """The big cat's head (Prowler, Chimera): a round head, cheeks, muzzle, nose, eyes, brows and round ears."""
    s = scale

    def P(x, y, z):
        return (x * s, y * s - (1 - s) * 0.4, (z - z0) * s + z0)
    out = [
        ell(P(0, -0.35, -1.75), np.array((0.78, 0.78, 0.72)) * s, k=0.45),  # neck
        ell(P(0, 0.05, -2.55), np.array((0.98, 0.84, 0.84)) * s, k=0.35),  # head
        ell(P(-0.62, -0.22, -2.82), np.array((0.52, 0.42, 0.46)) * s, "pale", k=0.22),  # cheeks
        ell(P(0.62, -0.22, -2.82), np.array((0.52, 0.42, 0.46)) * s, "pale", k=0.22),
        ell(P(0, -0.24, -3.22), np.array((0.5, 0.36, 0.42)) * s, "pale", k=0.18),  # muzzle
        ell(P(0, -0.52, -3.08), np.array((0.36, 0.2, 0.3)) * s, "pale", k=0.14),  # chin
        ell(P(0, -0.02, -3.6), np.array((0.21, 0.13, 0.12)) * s, "nose", k=0.05),
    ]
    for sx in (-1, 1):
        out += [
            ell(P(sx * 0.38, 0.3, -3.16), np.array((0.28, 0.34, 0.16)) * s, "eye", k=0.05, rot=(0, -sx * 12, 0)),
            ell(P(sx * 0.42, 0.62 if not fierce else 0.58, -3.1), np.array((0.3, 0.09, 0.16)) * s, "dark", k=0.08,
                rot=(0, 0, sx * (16 if fierce else 8))),
            cap(P(sx * 0.55, 0.55, -2.45), P(sx * 0.78, 1.22, -2.38), 0.34 * s, 0.12 * s, "fur", k=0.12),
        ]
        out += [
            ell(P(sx * 0.67, 0.92, -2.64), np.array((0.17, 0.26, 0.1)) * s, "inner", decal=True, rot=(-10, 0, -sx * 18)),
            ell(P(sx * 0.36, 0.27, -3.31), np.array((0.15, 0.22, 0.12)) * s, "pupil", decal=True),
            ell(P(sx * 0.3, 0.39, -3.33), np.array((0.06, 0.07, 0.07)) * s, "glint", decal=True),
            cap(P(0, -0.13, -3.66), P(sx * 0.16, -0.28, -3.56), 0.035 * s, 0.03 * s, "mouth", decal=True),
        ]
        if fierce:  # fangs over the lip
            out.append(cap(P(sx * 0.14, -0.3, -3.5), P(sx * 0.13, -0.52, -3.47), 0.06 * s, 0.015 * s, "tooth", k=0.02))
    return out


def cat_stripes(P, N, reg, back=-0.95, head_z=-2.15):
    fur = reg == RID["fur"]
    s = np.sin(P[:, 2] * 4.3 + 1.4 * np.sin(P[:, 1] * 2.4) + 0.4 * np.sin(P[:, 0] * 3))
    side = smoothstep(back - 0.4, back + 0.6, P[:, 1])  # stripes thin out down the flanks
    body = (P[:, 2] > head_z) & (s > 0.95 - 0.45 * side) & (P[:, 1] > back - 0.3)
    head = (P[:, 2] <= head_z) & (P[:, 1] > 0.5) & (np.cos(P[:, 0] * 11) > 0.55) & (np.abs(P[:, 0]) < 0.45) \
        & (N[:, 2] > -0.95)
    reg[fur & (body | head)] = RID["dark"]
    bib = (P[:, 2] < -1.3) & (P[:, 2] > -2.3) & (N[:, 2] < -0.35) & (P[:, 1] < -0.55) & (np.abs(P[:, 0]) < 0.5) \
        & (P[:, 1] > -1.5)
    belly = fur & ((N[:, 1] < -0.45) | bib)
    reg[belly] = RID["belly"]


def cat_leg(sx, front, scale=1.0, claws=True, bulk=1.0):
    x = sx * 0.68 * (1 if front else 1.03)
    b = bulk
    if front:
        z = -1.2
        pr = [
            ell((x, -1.05, z + 0.05), (0.43 * b, 0.66, 0.52 * b), k=0.2),
            cap((x, -1.3, z), (x, -2.55, z - 0.1), 0.36 * b, 0.27 * b, k=0.25),
            ell((x, -2.78, z - 0.22), (0.36 * b, 0.22, 0.45 * b), "pale", k=0.12),
        ]
        toe_z = z - 0.62
    else:
        z = 1.4
        pr = [
            ell((x, -0.95, z - 0.05), (0.5 * b, 0.76, 0.72 * b), k=0.2),
            cap((x, -1.4, z + 0.05), (x, -2.05, z + 0.45), 0.38 * b, 0.27 * b, k=0.25),
            cap((x, -2.05, z + 0.45), (x, -2.62, z + 0.2), 0.26 * b, 0.25 * b, k=0.1),
            ell((x, -2.8, z), (0.34 * b, 0.21, 0.43 * b), "pale", k=0.12),
        ]
        toe_z = z - 0.4
    if claws:
        for dx in (-0.17, 0, 0.17):
            pr.append(ell((x + dx * b, -2.86, toe_z - (0.04 if dx == 0 else 0)), (0.065, 0.07, 0.11), "claw", k=0.03))
    pivot = (x, -1.0, z)
    return pr, pivot


def prowler():
    L = "Prowler"
    body = [
        ell((0, -0.78, -0.95), (1.06, 0.95, 1.05), k=0.0),  # chest
        ell((0, -0.82, 0.3), (0.9, 0.8, 1.5), k=0.5),  # waist
        ell((0, -0.75, 1.45), (0.96, 0.86, 0.86), k=0.5),  # hips
    ] + cat_head()
    piece(L, "ProwlerBody", body, 3600, pattern=cat_stripes)
    for i, (sx, front) in enumerate(((-1, True), (1, True), (-1, False), (1, False))):
        pr, pv = cat_leg(sx, front)
        piece(L, "ProwlerLeg%d" % (i + 1), pr, 700, "leg%d" % (i + 1), pv, h=0.035, pattern=cat_stripes)
    pts = [(0, -0.55, 2.0), (0, -0.25, 2.75), (0, 0.25, 3.28), (0, 0.85, 3.52), (0, 1.38, 3.36), (0, 1.66, 3.0)]
    tail = chain(pts, [0.26, 0.22, 0.2, 0.19, 0.2, 0.22], k=0.0)
    tail.append(ell((0, 1.55, 3.12), (0.3, 0.34, 0.34), "dark", decal=True))
    piece(L, "ProwlerTail", tail, 700, "tail", (0, -0.55, 2.0), h=0.035, pattern=cat_stripes)


# ================================================================ the Skyhawk: a round-bellied raptor
def hawk_wing(sx, span=1.0, lift=0.0):
    """One wing out along -x (sx -1) or +x: a bone, a covert panel and fingered primaries."""
    s = span

    def P(x, y, z):
        return (sx * x * s, y + lift * x / 5, z)
    pr = chain([P(0.7, 0.3, -0.35), P(2.0, 0.56, -0.42), P(3.5, 0.5, -0.12), P(4.9, 0.32, 0.3)], [0.3, 0.24, 0.17, 0.1],
               k=0.0, ks=0.12)
    pr.append(ell(P(2.3, 0.4, 0.12), (1.75 * s, 0.13, 0.78), k=0.25))
    pr.append(ell(P(3.8, 0.36, 0.3), (1.2 * s, 0.1, 0.62), k=0.25))
    for i in range(6):  # the primaries, longer and more swept out to the tip
        x = 1.3 + i * 0.78
        ln = 0.7 + i * 0.07
        pr.append(ell(P(x + i * 0.05, 0.33 - i * 0.02, 0.85 + i * 0.06), (0.3 * s, 0.07, ln), k=0.12,
                      rot=(0, sx * (8 + i * 7), 0)))
    for i in range(3):  # the tip fingers
        pr.append(ell(P(5.0 + i * 0.12, 0.3, 0.2 + i * 0.32), (0.75 * s, 0.065, 0.2), k=0.1, rot=(0, sx * (-10 + i * 18), 0)))
    return pr, (sx * 0.75 * s, 0.3, -0.2)


def hawk_paint(P, N, reg):
    fur = reg == RID["fur"]
    ax = np.abs(P[:, 0])
    belly = fur & (ax < 1.2) & ((N[:, 1] < -0.15) | ((N[:, 2] < -0.45) & (P[:, 1] < 0.35))) & (P[:, 2] > -1.9)
    reg[belly] = RID["belly"]
    chev = belly & (np.sin(P[:, 2] * 7 + np.abs(P[:, 0]) * 5) > 0.82) & (P[:, 1] < -0.2)
    reg[chev] = RID["pale"]
    wing = fur & (ax > 1.2)
    reg[wing & (N[:, 1] < -0.3)] = RID["pale"]
    reg[wing & ((ax > 4.15) | (P[:, 2] > 1.25))] = RID["dark"]
    band = wing & (ax > 1.4) & (ax < 3.9) & (np.abs(P[:, 2] - 0.42) < 0.09) & (N[:, 1] > -0.3)
    reg[band] = RID["accent"]
    tailf = fur & (P[:, 2] > 1.5) & (ax < 1.2)
    reg[tailf & (P[:, 2] > 2.35)] = RID["dark"]
    reg[tailf & (np.abs(P[:, 2] - 2.15) < 0.08)] = RID["accent"]
    mask = fur & (P[:, 2] < -1.5) & (P[:, 1] > 0.55) & (P[:, 1] < 0.78) & (ax > 0.42)  # the dark eye stripe
    reg[mask] = RID["dark"]


def skyhawk():
    L = "Skyhawk"
    body = [
        ell((0, -0.15, 0.15), (0.95, 0.9, 1.45), k=0.0, rot=(-8, 0, 0)),
        ell((0, 0.0, -0.75), (0.86, 0.86, 0.82), k=0.45),
        ell((0, 0.6, -1.45), (0.74, 0.72, 0.74), k=0.4),  # head
        ell((0, 0.5, -1.75), (0.6, 0.55, 0.55), k=0.2),
        cap((0, 0.66, -2.02), (0, 0.44, -2.52), 0.27, 0.1, "beak", k=0.06),
        cap((0, 0.44, -2.52), (0, 0.18, -2.56), 0.1, 0.045, "beak", k=0.04),
        ell((0, 0.36, -2.12), (0.19, 0.1, 0.26), "beak", k=0.04),
        ell((-0.38, -0.95, 0.25), (0.2, 0.16, 0.32), "beak", k=0.08),  # tucked feet
        ell((0.38, -0.95, 0.25), (0.2, 0.16, 0.32), "beak", k=0.08),
    ]
    for sx in (-1, 1):
        body += [
            ell((sx * 0.31, 0.76, -2.0), (0.22, 0.25, 0.13), "eye", k=0.04, rot=(0, -sx * 18, 0)),
            ell((sx * 0.33, 1.0, -1.96), (0.3, 0.1, 0.2), "dark", k=0.07, rot=(0, -sx * 15, sx * 20)),
            cap((sx * 0.15, 1.12, -1.25), (sx * 0.32, 1.4, -0.72), 0.13, 0.03, "accent", k=0.08),
            ell((sx * 0.31, 0.75, -2.1), (0.15, 0.17, 0.08), "iris", decal=True),
            ell((sx * 0.3, 0.75, -2.13), (0.08, 0.11, 0.06), "pupil", decal=True),
            ell((sx * 0.25, 0.83, -2.13), (0.04, 0.05, 0.04), "glint", decal=True),
            ell((sx * 0.38, -1.02, -0.05), (0.06, 0.06, 0.1), "claw", decal=True),
        ]
    body.append(cap((0, 1.2, -1.35), (0, 1.5, -0.82), 0.14, 0.03, "accent", k=0.08))
    piece(L, "SkyhawkBody", body, 3000, pattern=hawk_paint)
    for sx, nm, an in ((-1, "SkyhawkWingL", "wingL"), (1, "SkyhawkWingR", "wingR")):
        pr, pv = hawk_wing(sx)
        piece(L, nm, pr, 1500, an, pv, h=0.035, pattern=hawk_paint)
    tail = []
    for dx, yaw in ((-0.36, 22), (0, 0), (0.36, -22)):
        tail.append(ell((dx, -0.12, 1.95), (0.32, 0.085, 0.92), k=0.15, rot=(6, yaw, 0)))
    tail.append(ell((0, -0.1, 1.3), (0.5, 0.26, 0.4), k=0.2))
    piece(L, "SkyhawkTail", tail, 700, "tail", (0, -0.1, 1.2), h=0.03, pattern=hawk_paint)


# ================================================================ the Ramhorn: a humped, shaggy ram-bison
def ram_horn(sx, scale=1.0, at=(0.55, 0.2, -2.3)):
    """A curled horn out of the head's side: up and back, out, down and forward round a shrinking circle."""
    s = scale
    ax, ay, az = at
    pts, radii = [], []
    n = 14
    for i in range(n):
        t = i / (n - 1)
        th = math.radians(100 + t * 290)  # round the side, in the (z, up) plane
        R = 0.62 * s * (1 - 0.42 * t)
        cy, cz = ay - 0.32 * s, az + 0.12 * s
        pts.append((sx * (ax + 0.55 * s * t + 0.18 * s * math.sin(t * math.pi)), cy + R * math.sin(th), cz - R * math.cos(th) * -1))
        radii.append((0.3 - 0.22 * t) * s)
    return chain(pts, radii, "horn", k=0.06, ks=0.06)


def ram_paint(P, N, reg):
    fur = reg == RID["fur"]
    reg[fur & (N[:, 1] < -0.5) & (P[:, 1] < -1.2)] = RID["pale"]
    horn = reg == RID["horn"]
    ridge = horn & (np.sin(np.linalg.norm(P - np.array([0, -0.1, -2.2]), axis=1) * 26) > 0.55)
    reg[ridge] = RID["hornd"]
    mane = reg == RID["dark"]
    tuft = mane & (np.sin(P[:, 0] * 9 + np.sin(P[:, 2] * 7) * 1.5) * np.sin(P[:, 2] * 8 + P[:, 1] * 3) > 0.55)
    reg[tuft] = RID["deep"]


def ramhorn():
    L = "Ramhorn"
    body = [
        ell((0, -0.62, 1.0), (1.22, 1.06, 1.55), k=0.0),  # rump
        ell((0, -0.78, -0.9), (1.25, 1.05, 1.15), k=0.5),  # chest
        ell((0, 0.02, -0.55), (1.45, 1.32, 1.35), "dark", k=0.5),  # the shaggy hump
        ell((0, -0.2, -1.45), (1.2, 1.05, 0.8), "dark", k=0.3),
        ell((0, -0.45, -2.35), (0.86, 0.8, 0.86), k=0.35),  # head
        ell((0, 0.08, -2.35), (0.76, 0.42, 0.62), "dark", k=0.2),  # forelock
        ell((0, -0.82, -3.0), (0.64, 0.5, 0.52), "pale", k=0.2),  # snout
        ell((0, -0.3, 2.5), (0.17, 0.42, 0.2), "dark", k=0.1, rot=(-25, 0, 0)),  # tail tuft
        ell((0, -1.32, -1.8), (0.42, 0.42, 0.3), "dark", k=0.25),  # beard
    ]
    for sx in (-1, 1):
        body += [
            ell((sx * 0.5, -0.28, -2.95), (0.17, 0.2, 0.11), "eye", k=0.04, rot=(0, -sx * 20, 0)),
            ell((sx * 0.46, -0.06, -2.96), (0.3, 0.12, 0.2), "dark", k=0.08, rot=(0, -sx * 20, -sx * 14)),
            ell((sx * 0.5, -0.3, -3.05), (0.09, 0.13, 0.07), "pupil", decal=True),
            ell((sx * 0.46, -0.23, -3.06), (0.035, 0.04, 0.04), "glint", decal=True),
            ell((sx * 0.23, -0.76, -3.5), (0.1, 0.075, 0.06), "nose", decal=True),
            ell((sx * 0.95, -0.2, -2.25), (0.25, 0.12, 0.16), "fur", k=0.1, rot=(0, 0, sx * 30)),  # floppy ears
        ]
        body += ram_horn(sx)
    body.append(cap((-0.3, -1.05, -3.42), (0.3, -1.05, -3.42), 0.035, 0.035, "mouth", decal=True))
    piece(L, "RamhornBody", body, 4200, pattern=ram_paint)
    for i, (sx, front) in enumerate(((-1, True), (1, True), (-1, False), (1, False))):
        x = sx * 0.78
        z = -1.0 if front else 1.55
        pr = [
            ell((x, -1.1, z), (0.52, 0.62, 0.56), "dark" if front else "fur", k=0.2),
            cap((x, -1.35, z), (x, -2.55, z - 0.05), 0.46, 0.36, k=0.25),
            ell((x, -2.48, z - 0.05), (0.48, 0.2, 0.48), "dark", k=0.12),  # the shaggy fetlock
            ell((x, -2.8, z - 0.12), (0.43, 0.22, 0.46), "hoof", k=0.05),
        ]
        piece(L, "RamhornLeg%d" % (i + 1), pr, 600, "leg%d" % (i + 1), (x, -1.05, z), h=0.04, pattern=ram_paint)


# ================================================================ the Coilfin: a finned sea serpent in five segments
def coil_paint(P, N, reg):
    fur = reg == RID["fur"]
    top = N[:, 1] > 0.25
    spots = fur & top & ((np.sin(P[:, 2] * 6.5) + np.sin(P[:, 0] * 9 + P[:, 2] * 2)) > 1.15)
    reg[spots] = RID["dark"]
    belly = fur & (N[:, 1] < -0.3)
    reg[belly] = RID["belly"]
    reg[belly & (np.sin(P[:, 2] * 10) > 0.55)] = RID["pale"]
    fin = reg == RID["accent"]
    reg[fin & (np.sin(P[:, 2] * 14 + P[:, 1] * 9) > 0.7)] = RID["inner"]


def coilfin():
    L = "Coilfin"
    head = [
        ell((0, -0.5, -2.75), (0.76, 0.62, 1.0), k=0.0),
        ell((0, -0.66, -3.55), (0.52, 0.4, 0.48), k=0.3),
        ell((0, -0.88, -3.3), (0.48, 0.2, 0.55), "pale", k=0.15),  # jaw
        ell((0, 0.16, -2.4), (0.07, 0.5, 0.6), "accent", k=0.08, rot=(25, 0, 0)),  # crest fin
    ]
    for sx in (-1, 1):
        head += [
            ell((sx * 0.43, -0.22, -3.15), (0.23, 0.26, 0.2), "eye", k=0.05),
            ell((sx * 0.45, 0.0, -3.12), (0.27, 0.09, 0.18), "dark", k=0.06, rot=(0, 0, sx * 14)),
            ell((sx * 0.78, -0.35, -2.35), (0.48, 0.06, 0.3), "accent", k=0.1, rot=(0, -sx * 35, sx * 25)),  # frills
            cap((sx * 0.3, -0.8, -3.92), (sx * 0.72, -1.0, -3.72), 0.06, 0.03, "accent", k=0.04),  # barbels
            ell((sx * 0.46, -0.24, -3.33), (0.12, 0.15, 0.08), "pupil", decal=True),
            ell((sx * 0.4, -0.15, -3.35), (0.045, 0.05, 0.04), "glint", decal=True),
            ell((sx * 0.18, -0.6, -4.02), (0.06, 0.05, 0.05), "nose", decal=True),
        ]
    head.append(cap((-0.42, -0.8, -3.75), (0.42, -0.8, -3.75), 0.03, 0.03, "mouth", decal=True))
    piece(L, "CoilfinHead", head, 2200, "seg1", None, h=0.035, pattern=coil_paint)
    segs = [((0, -0.6, -1.4), (0.68, 0.6, 0.88)), ((0, -0.7, -0.1), (0.62, 0.55, 0.88)),
            ((0, -0.78, 1.15), (0.52, 0.47, 0.82)), ((0, -0.85, 2.3), (0.42, 0.38, 0.78))]
    for i, (c, r) in enumerate(segs):
        pr = [ell(c, r, k=0.0), ell((0, c[1] + r[1] + 0.18, c[2] + 0.1), (0.06, 0.34 - i * 0.04, 0.5), "accent", k=0.08,
                                    rot=(30, 0, 0))]
        if i == 0:
            for sx in (-1, 1):
                pr.append(ell((sx * 0.78, -0.9, -1.2), (0.5, 0.05, 0.3), "accent", k=0.1, rot=(0, -sx * 40, -sx * 15)))
        if i == 3:
            pr += [ell((0, -0.38, 3.2), (0.06, 0.6, 0.26), "accent", k=0.1, rot=(-38, 0, 0)),
                   ell((0, -1.32, 3.2), (0.06, 0.6, 0.26), "accent", k=0.1, rot=(38, 0, 0)),
                   ell((0, -0.85, 2.95), (0.16, 0.24, 0.3), k=0.15)]
        piece(L, "CoilfinSeg%d" % (i + 2), pr, 900, "seg%d" % (i + 2), None, h=0.035, pattern=coil_paint)


# ================================================================ the Chimera: every form at once
def chimera_paint(P, N, reg):
    ram_paint(P, N, reg)  # the mane's tufts and the horns' ridges first, then the stripes on the fur
    wing = np.abs(P[:, 0]) > 1.25
    r = reg.copy()
    cat_stripes(P, N, reg)
    reg[wing] = r[wing]
    w = wing & (reg == RID["fur"])
    reg[w & (N[:, 1] < -0.3)] = RID["pale"]
    reg[w & (P[:, 2] > 0.45)] = RID["dark"]
    fin = reg == RID["accent"]
    reg[fin & (np.sin(P[:, 2] * 14 + P[:, 1] * 9) > 0.7)] = RID["inner"]


def chimera():
    L = "Chimera"
    body = [
        ell((0, -0.75, -0.95), (1.12, 1.0, 1.1), k=0.0),
        ell((0, -0.8, 0.3), (0.96, 0.84, 1.55), k=0.5),
        ell((0, -0.72, 1.5), (1.0, 0.9, 0.9), k=0.5),
    ]
    for i in range(9):  # the shaggy mane round the neck
        a = math.radians(-100 + i * 25)
        body.append(ell((math.sin(a) * 0.95, -0.25 + math.cos(a) * 0.75, -1.75 + abs(math.sin(a)) * 0.15),
                        (0.48, 0.48, 0.5), "dark", k=0.25))
    body += cat_head(scale=1.08, fierce=True)
    for sx in (-1, 1):
        body += ram_horn(sx, scale=0.7, at=(0.5, 1.05, -2.2))
    piece(L, "ChimeraBody", body, 4500, pattern=chimera_paint)
    for i, (sx, front) in enumerate(((-1, True), (1, True), (-1, False), (1, False))):
        pr, pv = cat_leg(sx, front, bulk=1.12)
        piece(L, "ChimeraLeg%d" % (i + 1), pr, 700, "leg%d" % (i + 1), pv, h=0.035, pattern=chimera_paint)
    for sx, nm, an in ((-1, "ChimeraWingL", "wingL"), (1, "ChimeraWingR", "wingR")):
        pr, _ = hawk_wing(sx, span=0.6, lift=0.6)
        for p in pr:  # up onto the shoulders
            if p.kind == "ell":
                p.c = p.c + np.array([0, 0.1, -0.6])
            else:
                p.a, p.b = p.a + np.array([0, 0.1, -0.6]), p.b + np.array([0, 0.1, -0.6])
        piece(L, nm, pr, 1100, an, (sx * 0.5, 0.4, -0.8), h=0.03, pattern=chimera_paint)
    pts = [(0, -0.55, 2.05), (0, -0.35, 2.9), (0, -0.48, 3.75), (0, -0.25, 4.5)]
    tail = chain(pts, [0.38, 0.3, 0.22, 0.16], k=0.0, ks=0.1)
    tail += [ell((0, 0.12, 4.62), (0.08, 0.58, 0.26), "accent", k=0.12, rot=(-40, 0, 0)),
             ell((0, -0.62, 4.62), (0.08, 0.58, 0.26), "accent", k=0.12, rot=(40, 0, 0)),
             ell((0, -0.25, 4.45), (0.2, 0.26, 0.3), k=0.12),
             ell((0, -0.05, 3.1), (0.06, 0.32, 0.55), "accent", k=0.08, rot=(25, 0, 0))]
    piece(L, "ChimeraTail", tail, 900, "tail", (0, -0.55, 2.05), h=0.035, pattern=chimera_paint)


# ================================================================ Many Arms: six tendril arms out of the back (from the UpperTorso's centre)
ARMS = [  # (attach on the back, fist) in the UpperTorso's space, where Config.Morph.armShell put them
    ((-0.42, 0.35, 0.45), (-1.8, 1.1, 0.1)), ((0.42, 0.35, 0.45), (1.8, 1.1, 0.1)),
    ((-0.42, -0.25, 0.45), (-1.8, -0.8, 0.1)), ((0.42, -0.25, 0.45), (1.8, -0.8, 0.1)),
    ((-0.25, 0.7, 0.45), (-1.2, 2.0, 0.4)), ((0.25, 0.7, 0.45), (1.2, 2.0, 0.4)),
]


def arm_paint(P, N, reg):
    fur = reg == RID["fur"]
    reg[fur & (np.sin(np.linalg.norm(P, axis=1) * 22) > 0.8)] = RID["dark"]


def arms():
    L = "Arms"
    for i, (a, f) in enumerate(ARMS):
        sx = -1 if a[0] < 0 else 1
        out = np.array(f) - np.array(a)
        p1 = (a[0] + sx * 0.3, a[1] + out[1] * 0.1, a[2] + 0.75)
        p2 = (f[0] - sx * 0.2, f[1] - out[1] * 0.15, f[2] + 0.75)
        pts = bezier(a, p1, p2, (f[0], f[1], f[2] + 0.2), 8)
        radii = [0.24 - 0.1 * t / 7 for t in range(8)]
        pr = chain(pts, radii, k=0.0, ks=0.06)
        pr.append(ell(f, (0.36, 0.34, 0.38), "accent", k=0.12))  # the fist
        for dx in (-0.16, 0, 0.16):  # knuckles to the front
            pr.append(ell((f[0] + dx, f[1] + 0.12, f[2] - 0.3), (0.12, 0.12, 0.12), "accent", k=0.06))
        pr.append(ell((f[0] - sx * 0.27, f[1] - 0.05, f[2] - 0.15), (0.12, 0.11, 0.17), "accent", k=0.07))  # thumb
        pr.append(ell((f[0], f[1], f[2] + 0.42), (0.28, 0.28, 0.16), "dark", k=0.1))  # the cuff
        piece(L, "Arm%d" % (i + 1), pr, 500, "arm%d" % (i + 1), None, h=0.03, pattern=arm_paint)


BUILD = {"Prowler": prowler, "Skyhawk": skyhawk, "Ramhorn": ramhorn, "Coilfin": coilfin, "Chimera": chimera,
         "Arms": arms}
FORM = {"Prowler": "prowler", "Skyhawk": "hawk", "Ramhorn": "ramhorn", "Coilfin": "coil", "Chimera": "chimera",
        "Arms": "arms"}
RES = {"Chimera": 1024}


def box_blur(a, r):
    out = np.zeros_like(a)
    n = 0
    for dy in range(-r, r + 1):
        for dx in range(-r, r + 1):
            out += np.roll(np.roll(a, dy, axis=0), dx, axis=1)
            n += 1
    return out / n


def majority(reg, count):
    """Each texel takes the region most of its 3 x 3 neighbours have (ties keep its own)."""
    votes = np.zeros(reg.shape + (count,), dtype=np.int16)
    for dy in (-1, 0, 1):
        for dx in (-1, 0, 1):
            sh = np.roll(np.roll(reg, dy, axis=0), dx, axis=1)
            votes += np.eye(count, dtype=np.int16)[sh]
    own = np.eye(count, dtype=np.int16)[reg]
    votes += own  # its own vote counts twice
    return np.argmax(votes, axis=2).astype(np.int32)


# ---------------------------------------------------------------- bake: position, normal, mesh id, occlusion -> painted maps
def bake_look(look):
    pcs = LOOKS[look]
    objs = [p["ob"] for p in pcs]
    res = RES.get(look, 512)
    for ob in bpy.context.scene.objects:  # nothing else shades this look
        if ob.type == "MESH" and ob not in objs:
            ob.location.x += 500
    bpy.ops.object.select_all(action="DESELECT")
    for i, o in enumerate(objs):
        o.select_set(True)
        o.pass_index = i + 1
        o.data.materials.clear()
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(66), island_margin=0.016, scale_to_bounds=False)
    bpy.ops.uv.pack_islands(margin=0.016, rotate=True)
    bpy.ops.object.mode_set(mode="OBJECT")
    lo = np.min([np.array(o.bound_box).min(axis=0) for o in objs], axis=0) - 0.1
    hi = np.max([np.array(o.bound_box).max(axis=0) for o in objs], axis=0) + 0.1
    span = hi - lo
    m = bpy.data.materials.new("bake_" + look)
    m.use_nodes = True
    nt = m.node_tree
    for o in objs:
        o.data.materials.append(m)
    target = nt.nodes.new("ShaderNodeTexImage")
    out = nt.nodes["Material Output"]
    bsdf_link = out.inputs["Surface"].links[0].from_socket
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.render.bake.margin = 8
    scene.render.bake.use_clear = True
    scene.render.bake.target = "IMAGE_TEXTURES"
    if scene.world is None:
        scene.world = bpy.data.worlds.new("W")

    def img(name):
        im = bpy.data.images.new(name, res, res, alpha=True, float_buffer=True)
        im.colorspace_settings.name = "Non-Color"
        return im

    def px(im):
        a = np.empty(res * res * 4, dtype=np.float32)
        im.pixels.foreach_get(a)
        return a.reshape(res, res, 4)

    def emit(build_fn):
        em = nt.nodes.new("ShaderNodeEmission")
        build_fn(em)
        nt.links.new(em.outputs["Emission"], out.inputs["Surface"])
        im = img("b")
        target.image = im
        nt.nodes.active = target
        scene.cycles.samples = 1
        bpy.ops.object.bake(type="EMIT")
        nt.nodes.remove(em)
        return px(im)

    def vmath(op, a, b):
        n = nt.nodes.new("ShaderNodeVectorMath")
        n.operation = op
        nt.links.new(a, n.inputs[0])
        if isinstance(b, tuple):
            n.inputs[1].default_value = b
        else:
            nt.links.new(b, n.inputs[1])
        return n.outputs["Vector"]

    geo = nt.nodes.new("ShaderNodeNewGeometry")
    info = nt.nodes.new("ShaderNodeObjectInfo")
    posv = emit(lambda em: nt.links.new(vmath("DIVIDE", vmath("SUBTRACT", geo.outputs["Position"], tuple(lo)), tuple(span)),
                                        em.inputs["Color"]))
    nrmv = emit(lambda em: nt.links.new(vmath("ADD", vmath("MULTIPLY", geo.outputs["Normal"], (0.5, 0.5, 0.5)), (0.5, 0.5, 0.5)),
                                        em.inputs["Color"]))

    def idfn(em):
        d = nt.nodes.new("ShaderNodeMath")
        d.operation = "DIVIDE"
        nt.links.new(info.outputs["Object Index"], d.inputs[0])
        d.inputs[1].default_value = 64.0
        nt.links.new(d.outputs[0], em.inputs["Color"])
    idv = emit(idfn)
    nt.links.new(bsdf_link, out.inputs["Surface"])
    aoi = img("ao")
    target.image = aoi
    nt.nodes.active = target
    scene.cycles.samples = 8 if QUICK else 40
    bpy.ops.object.bake(type="AO")
    ao = px(aoi)[..., 0]
    # positions back to Roblox studs (x, up, z) and normals likewise
    pb = posv[..., :3] * span + lo
    P = np.stack([pb[..., 0], pb[..., 2], -pb[..., 1]], axis=-1).reshape(-1, 3)
    nb = nrmv[..., :3] * 2 - 1
    N = np.stack([nb[..., 0], nb[..., 2], -nb[..., 1]], axis=-1).reshape(-1, 3)
    N /= np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-6)
    oid = np.rint(idv[..., 0] * 64).astype(int).reshape(-1)
    reg = np.full(res * res, RID["fur"], dtype=np.int32)
    for i, pc in enumerate(pcs):
        sel = np.nonzero(oid == i + 1)[0]
        if len(sel) == 0:
            continue
        Q, NQ = P[sel], N[sel]
        geo_p = [p for p in pc["prims"] if not p.decal]
        D = np.stack([p.sdf(Q) for p in geo_p], axis=1)
        r = np.array([RID[geo_p[j].region] for j in np.argmin(D, axis=1)], dtype=np.int32)
        if pc["pattern"]:
            pc["pattern"](Q, NQ, r)
        for p in pc["prims"]:
            if p.decal:
                r[p.sdf(Q) < 0] = RID[p.region]
        reg[sel] = r
    reg = majority(reg.reshape(res, res), len(RNAMES)).reshape(-1)  # no lone specks along the pattern edges
    K = np.array([REG[n][0] for n in RNAMES], dtype=np.float32)[reg]
    Cc = np.array([REG[n][1] for n in RNAMES], dtype=np.float32)[reg]
    rough = np.array([REG[n][2] for n in RNAMES], dtype=np.float32)[reg]
    shaded = np.isin(reg, [RID[n] for n in SHADED])
    occl = np.clip(box_blur(ao, 2).reshape(-1), 0, 1)  # the bake's noise smoothed out
    s = np.where(shaded, 0.58 + 0.42 * occl, 0.85 + 0.15 * occl)
    K, Cc = K * s, Cc * s[:, None]
    alpha = 1 - K
    col = np.where(alpha[:, None] > 1e-3, Cc / np.maximum(alpha[:, None], 1e-3), 0)
    col = np.clip(col, 0, 1)
    empty = oid == 0
    alpha[empty], col[empty] = 0, 0
    rgba = np.concatenate([col, alpha[:, None]], axis=1).reshape(res, res, 4)

    def save(name, arr, size, srgb):
        im = bpy.data.images.new(name, size, size, alpha=True)
        im.colorspace_settings.name = "sRGB" if srgb else "Non-Color"
        if arr.shape[0] != size:
            f = arr.shape[0] // size
            arr = arr.reshape(size, f, size, f, -1).mean(axis=(1, 3))
        if arr.ndim == 2 or arr.shape[-1] == 1:
            a = arr.reshape(size, size)
            arr = np.dstack([a, a, a, np.ones_like(a)])
        im.pixels.foreach_set(arr.astype(np.float32).reshape(-1))
        im.filepath_raw = os.path.join(OUT, name + ".png")
        im.file_format = "PNG"
        im.save()
        return im
    small = res // 2
    maps = {
        "Color": save(look + "_Color", rgba, res, True),
        "Normal": save(look + "_Normal", np.dstack([np.full((small, small), 0.5), np.full((small, small), 0.5),
                                                    np.ones((small, small)), np.ones((small, small))]), small, False),
        "Roughness": save(look + "_Roughness", rough.reshape(res, res), small, False),
        "Metalness": save(look + "_Metalness", np.zeros((small, small)), small, False),
    }
    for ob in bpy.context.scene.objects:
        if ob.type == "MESH" and ob not in objs:
            ob.location.x -= 500
    return maps


def game_material(look, maps, tint=None):
    """The exported material (the four maps), or with tint: the preview's, the colour map over the tint by its alpha."""
    m = bpy.data.materials.new(look + ("" if tint is None else "_preview_%d_%d_%d" % tint))
    m.use_nodes = True
    nt = m.node_tree
    p = nt.nodes["Principled BSDF"]

    def tex(im, data):
        n = nt.nodes.new("ShaderNodeTexImage")
        n.image = im
        if data:
            im.colorspace_settings.name = "Non-Color"
        return n
    tc = tex(maps["Color"], False)
    tr = tex(maps["Roughness"], True)
    nt.links.new(tr.outputs["Color"], p.inputs["Roughness"])
    nt.links.new(tex(maps["Metalness"], True).outputs["Color"], p.inputs["Metallic"])
    if tint is None:
        nt.links.new(tc.outputs["Color"], p.inputs["Base Color"])
        nt.links.new(tc.outputs["Alpha"], p.inputs["Alpha"])
        nm = nt.nodes.new("ShaderNodeNormalMap")
        nt.links.new(tex(maps["Normal"], True).outputs["Color"], nm.inputs["Color"])
        nt.links.new(nm.outputs["Normal"], p.inputs["Normal"])
    else:
        mix = nt.nodes.new("ShaderNodeMix")
        mix.data_type = "RGBA"
        ins = [i for i in mix.inputs if i.type == "RGBA"]
        res_ = [o for o in mix.outputs if o.type == "RGBA"][0]
        ins[0].default_value = (*(lin(c) for c in tint), 1)
        nt.links.new(tc.outputs["Alpha"], mix.inputs[0])
        nt.links.new(tc.outputs["Color"], ins[1])
        nt.links.new(res_, p.inputs["Base Color"])
    return m


def lin(c):
    c = c / 255
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


# ---------------------------------------------------------------- the fit table
def bounds(ob):
    vs = np.array([v.co[:] for v in ob.data.vertices])
    return vs.min(axis=0), vs.max(axis=0)


def write_config():
    rows, total = [], 0
    for look in [k for k in BUILD if k in LOOKS]:
        rows.append("\t%s = {" % FORM[look])
        for pc in LOOKS[look]:
            lo, hi = bounds(pc["ob"])
            c, size = (lo + hi) / 2, hi - lo
            t = kit.tris(pc["ob"])
            total += t
            extra = ""
            if pc["anim"]:
                extra += ', anim = "%s"' % pc["anim"]
            if pc["pivot"]:
                extra += ", pivot = { %.3f, %.3f, %.3f }" % tuple(pc["pivot"])
            rows.append("\t\t{ name = \"%s\", size = { %.3f, %.3f, %.3f }, offset = { %.3f, %.3f, %.3f }%s, tris = %d },"
                        % (pc["name"], size[0], size[2], size[1], c[0], c[2], -c[1], extra, t))
        rows.append("\t},")
    text = "\n".join([
        "-- GENERATED by art/blender/morph.py: do not edit by hand.",
        "-- The Morph path's creature forms in Blender meshes (ReplicatedStorage.Art.Morph, Fx.MorphFx): form -> its meshes in",
        "-- draw order: each one's size and centre from the anchor (a form's HumanoidRootPart, the arms' UpperTorso), in studs",
        "-- at body scale 1 (x, up, z; -z is the front), its motion (Config.Morph's anim names) and the joint it turns about,",
        "-- and triangles. Every mesh keeps its baked SurfaceAppearance (AlphaMode Overlay) over the hero's Morph colour.",
        "-- %d meshes, %d triangles." % (sum(len(LOOKS[k]) for k in LOOKS), total),
        "return {",
        '\tset = "Morph",',
        "\tforms = {",
    ] + ["\t" + r for r in rows] + ["\t},", "}", ""])
    path = os.path.normpath(os.path.join(kit.ROOT, "..", "src", "config", "MorphArt.luau"))
    with open(path, "w") as fh:
        fh.write(text)
    st = shutil.which("stylua") or os.path.expanduser("~/tools/stylua")
    if os.path.exists(st):
        subprocess.run([st, "--config-path", os.path.join(kit.ROOT, "..", "stylua.toml"), path], check=False)
    print("wrote", path, total, "tris")


def export(mats):
    out = []
    for look in LOOKS:
        for pc in LOOKS[look]:
            ob = pc["ob"]
            cp = ob.copy()
            cp.data = ob.data.copy()
            bpy.context.scene.collection.objects.link(cp)
            kit.centre(cp)
            cp.name = pc["name"]
            cp.data.name = pc["name"]
            cp.data.materials.clear()
            cp.data.materials.append(mats[look])
            out.append(cp)
    bpy.ops.object.select_all(action="DESELECT")
    for o in out:
        o.select_set(True)
    bpy.ops.export_scene.fbx(filepath=os.path.join(kit.ROOT, "export", "Morph.fbx"), use_selection=True,
                             apply_scale_options="FBX_SCALE_ALL", axis_forward="-Z", axis_up="Y", object_types={"MESH"},
                             use_mesh_modifiers=True, mesh_smooth_type="FACE", add_leaf_bones=False, bake_anim=False,
                             path_mode="COPY", embed_textures=True)
    for cp in out:
        bpy.data.objects.remove(cp, do_unlink=True)


# ---------------------------------------------------------------- previews
def place_copy(pc, mat, at, yaw, pose):
    """A copy of one piece in the world at `at` (Blender), turned by yaw, its joint swung by the pose."""
    from mathutils import Matrix
    ob = pc["ob"]
    cp = ob.copy()
    cp.data = ob.data.copy()
    bpy.context.scene.collection.objects.link(cp)
    cp.data.materials.clear()
    cp.data.materials.append(mat)
    M = Matrix.Translation(Vector(at)) @ Matrix.Rotation(math.radians(yaw), 4, "Z")
    a = pc["anim"] or ""
    if pose and a:
        pv = Vector(rb(pc["pivot"])) if pc["pivot"] else Vector((0, 0, 0))
        if a.startswith("leg"):
            n = int(a[3:])
            R = Matrix.Rotation(math.radians(28 * (1 if n in (1, 4) else -1)), 4, "X")
        elif a in ("wingL", "wingR"):
            R = Matrix.Rotation(math.radians(28 * (1 if a == "wingL" else -1)), 4, "Y")
        elif a == "tail":
            R = Matrix.Rotation(math.radians(18), 4, "Z")
        elif a.startswith("seg"):
            n = int(a[3:])
            cp.location = Vector((math.sin(-n * 0.9) * 0.35 * n * 0.5, 0, 0))
            R = Matrix.Identity(4)
        elif a.startswith("arm"):
            R = Matrix.Translation(Vector((0, 0.5, 0)))
        else:
            R = Matrix.Identity(4)
        M = M @ Matrix.Translation(pv) @ R @ Matrix.Translation(-pv)
    cp.matrix_world = M @ cp.matrix_world
    cp.hide_render = False
    return cp


def hide_all():
    for o in bpy.context.scene.objects:
        o.hide_render = True


def stand_in(at, yaw=0):
    """A grey hero-sized block man for scale (5 studs tall, root at 3)."""
    m = kit.material("standin", (150, 155, 168), rough=0.6)
    for (sx, sy, sz, x, y, z) in ((2, 1, 1.6, 0, 0, 3.8), (2, 1, 0.4, 0, 0, 2.8), (1.2, 1.2, 1.2, 0, 0, 5.2),
                                  (0.9, 0.9, 2.6, -0.5, 0, 1.3), (0.9, 0.9, 2.6, 0.5, 0, 1.3)):
        b = kit.box("si", sx, sy, sz, at=(x + at[0], y + at[1], z + at[2]))
        b.data.materials.append(m)


def preview_look(look, maps):
    pcs = LOOKS[look]
    hide_all()
    kit.studio(res=(1600, 900) if not QUICK else (1200, 675), samples=12 if QUICK else 40)
    mt = game_material(look, maps, TEAL)
    ma = game_material(look, maps, ALT)
    lift = 3.0 if look != "Arms" else 3.8
    gap = 9.0 if look not in ("Skyhawk", "Chimera") else 11.5
    if look == "Arms":
        gap = 5.5
    views = [(-1.5 * gap, 215, False, mt), (-0.5 * gap, 145, False, mt), (0.5 * gap, 90, True, mt), (1.5 * gap, 235, True, ma)]
    for x, yaw, pose, mat in views:
        for pc in pcs:
            place_copy(pc, mat, (x, 0, lift), yaw, pose)
    if look == "Arms":
        for x, yaw, _, _ in views:
            m = kit.material("standin", (150, 155, 168), rough=0.6)
            b = kit.box("torso", 2, 1, 1.6)
            b.location = (x, 0, lift)
            b.rotation_euler = (0, 0, math.radians(yaw))
            b.data.materials.append(m)
    floor = kit.box("floor", 80, 30, 0.2, at=(0, 4, -0.1))
    floor.data.materials.append(kit.material("floor", (60, 64, 72), rough=0.8))
    w = 2 * gap
    kit.camera((0, -(gap * 5.0), gap * 1.5), (0, 0, 2.0 if look != "Arms" else 3.8), lens=50)
    kit.render(os.path.join(kit.ROOT, "preview", "morph_%s.png" % look))


def preview_all(mats_by_look):
    hide_all()
    kit.studio(res=(1800, 800) if not QUICK else (900, 400), samples=12 if QUICK else 40)
    spots = {"Prowler": (-15, 0), "Skyhawk": (-4, 2), "Ramhorn": (7, 0), "Coilfin": (16, 0), "Chimera": (-6, 10),
             "Arms": (10, 9)}
    for look, (x, y) in spots.items():
        if look not in LOOKS:
            continue
        mat = game_material(look, mats_by_look[look], TEAL if look != "Chimera" else ALT)
        for pc in LOOKS[look]:
            place_copy(pc, mat, (x, y, 3.0 if look != "Arms" else 3.8), 215, look in ("Prowler", "Chimera"))
        if look == "Arms":
            stand_in((x, y, -0.0))
    stand_in((-22, 2, 0))
    floor = kit.box("floor", 120, 60, 0.2, at=(0, 8, -0.1))
    floor.data.materials.append(kit.material("floor", (60, 64, 72), rough=0.8))
    kit.camera((-2, -38, 17), (-1, 4, 2.5), lens=36)
    kit.render(os.path.join(kit.ROOT, "preview", "morph.png"))


if __name__ == "__main__":
    kit.reset()
    for look, fn in BUILD.items():
        if ONLY and look != ONLY:
            continue
        print(look, flush=True)
        fn()
    maps = {look: bake_look(look) for look in LOOKS}
    if not ONLY:
        write_config()
        export({look: game_material(look, maps[look]) for look in LOOKS})
    if "--no-preview" not in sys.argv:
        for look in LOOKS:
            preview_look(look, maps[look])
        if not ONLY:
            preview_all(maps)
