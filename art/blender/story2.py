# story2.py: Acts 2 and 3's story props as Blender meshes (missions lane, 2026-11-23), a second set beside story.py's
# (its upload stays as it is). Each look in the kit style (chunky bevelled shapes, bright comic colours, one baked
# texture set a look via hbake.py, Neon pieces flat glowing colours, low poly for phones):
# * StorySparkCell: a Spark cell in Crane's fight (The Core), over MissionService's plain parts (a 2.6 glowing cube
#   between two 3.4 x 0.5 x 3.4 steel caps; Shared.StoryArtKit.BOXES.cell): bolted navy caps, four corner rods, the
#   cell's glass and the Spark crystal glowing inside, the Crane C on its band. Centred on its Root (StoryArtKit
#   LOOKS centred), so it breaks apart where its parts were.
# * StoryFreedSpark: a freed Spark's light (Fx.FinisherFx) and June's Spark in the hologram: a glowing core with a
#   four-point twinkle and a halo ring, all light.
# * StoryHoloRig: the Old Grounds' replay emitters under the two hologram figures (Fx.StoryFx): two battered
#   projector pads 12 studs apart with lens rings and a cable, and a pale light cone up from each.
# * StoryShieldDome: Crane's shield over the core in Lodestar's sacrifice: a geodesic shell of see-through force
#   panes with glowing struts.
# * StoryLightBeam: Lodestar's light pouring into the dome: a gold tube wound with a ribbon of light (the device
#   stretches it between him and the core).
# * StoryStar: Lodestar's gold star left on the floor where he stood (a bevelled gold star in a ring, a white star
#   glowing in its middle).
# * StoryMemorial: the HQ memorial after The Core (GuideClient): a granite plinth with a gold band and a plaque, his
#   star upright on top (glowing), flowers and a candle at its foot.
# * StoryParkStone: Confession's memorial stone at its map site (MissionService tags the stone's parts with it).
# Each look is built about its foot (the ground middle; front at -z); its fit row's offsets are from its frame's
# middle. Output: art/export/Story2.fbx (textures embedded), art/export/story2/<Look>_*.png,
# src/config/StoryArt2.luau; with --preview art/preview/story2.png (every look beside a hero for scale) and
# art/preview/story2_close.png (the cell, the star and the memorial close up).
# Run: $HOME/tools/bpyenv/bin/python art/blender/story2.py [--preview] [--fast]
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(__file__))
import kit  # noqa: E402
import bpy  # noqa: E402,F401

kit.reset()

import ruinkit as rk  # noqa: E402
from ruinkit import paint, lump, nut  # noqa: E402
from studs import mesh, LOOKS, B, C, S, T, TOR, turn, shift, rb, star, rings_mesh  # noqa: E402
from vkit import rbox  # noqa: E402

FAST = "--fast" in sys.argv
OUT = os.path.join(kit.ROOT, "export", "story2")
os.makedirs(OUT, exist_ok=True)

FRAMES, ORIGINS = {}, {}
NAVY = (34, 46, 98)
WHITE = (240, 242, 248)
STEEL = (146, 152, 164)
DSTEEL = (78, 82, 94)
INK = (34, 32, 40)
GOLD = (240, 190, 60)
SPARK = (170, 236, 255)
HOLO = (120, 200, 255)
GRANITE = (120, 118, 126)
YELLOW = (250, 204, 52)
RED = (214, 52, 48)
GLASS = (200, 240, 255)


def frame(look, size):
    FRAMES[look] = size
    ORIGINS[look] = (0.0, size[1] / 2, 0.0)


class Parts:
    def __init__(self):
        self.parts = []

    def __call__(self, ob, rgb, mat="SmoothPlastic", pat=None):
        self.parts.append(paint(ob, rgb, mat, pat))
        return ob


def crane_c(P, x, y, z, r, face=-1):
    P(rbox(r * 2.4, r * 2.4, 0.1, x, y, z, bev=0.03), NAVY)
    ring = TOR(r, r * 0.26, x, y, z + face * 0.07, axis="z", segs=16, csegs=4, arc=math.radians(290))
    turn(ring, "z", 35, pivot=(x, y, z))
    P(ring, WHITE)


# ================================================================ StorySparkCell
def spark_cell():
    look = "StorySparkCell"
    frame(look, (3.4, 3.7, 3.4))
    P = Parts()
    for y in (0.25, 3.45):
        P(rbox(3.4, 0.5, 3.4, 0, y, 0, bev=0.12), NAVY, "Metal", "plates")
        if y > 1:
            P(C(1.25, 0.12, 0, y + 0.3, 0, segs=16), DSTEEL, "Metal")
        for k in range(4):
            a = k * math.pi / 2 + math.pi / 4
            P(nut(math.cos(a) * 1.45, y + (0.27 if y > 1 else -0.27) * 0 + (0.26 if y > 1 else 0.0), math.sin(a) * 1.45, 0.13), STEEL, "Metal")
    for cx in (-1, 1):
        for cz in (-1, 1):
            P(C(0.16, 2.7, cx * 1.35, 1.85, cz * 1.35, segs=8), STEEL, "Metal")
    P(TOR(1.32, 0.1, 0, 1.85, 0, segs=20, csegs=4), YELLOW, "SmoothPlastic", "hazard")
    crane_c(P, 0, 3.45, -1.72, 0.17)
    glass = [C(1.15, 2.7, 0, 1.85, 0, segs=16)]
    core = []
    rnd = random.Random(4)
    core.append(C(0.62, 1.4, 0, 1.6, 0, segs=6, r2=0.62))
    core.append(C(0.62, 0.6, 0, 2.6, 0, segs=6, r2=0.0))
    core.append(C(0.62, 0.5, 0, 0.65, 0, segs=6, r2=0.0))
    turn(core[-1], "x", 180, pivot=(0, 0.65, 0))
    for k in range(3):
        sh = C(0.24, 0.9, 0, 0.45, 0, segs=5, r2=0.0)
        turn(sh, "z", 35)
        turn(sh, "up", k * 120 + rnd.uniform(0, 30))
        core.append(shift(sh, rb(0, 1.6, 0)))
    mesh(look, look + "Body", P.parts, NAVY)
    mesh(look, look + "Glass", glass, GLASS, "Glass", 0.6)
    mesh(look, look + "Core", core, SPARK, "Neon")


# ================================================================ StoryFreedSpark
def freed_spark():
    look = "StoryFreedSpark"
    frame(look, (2.0, 2.0, 2.0))
    parts = [S(0.42, 0, 1.0, 0, segs=12, rings=8)]
    for ax in ("up", "x", "z"):
        if ax == "up":
            continue
        for d in (-1, 1):
            ob = C(0.22, 0.58, 0, 0, 0, segs=4, r2=0.0, axis=ax)
            if d < 0:
                turn(ob, "up" if ax == "x" else "x", 180)
            parts.append(shift(ob, rb(d * 0.62 if ax == "x" else 0, 1.0, d * 0.62 if ax == "z" else 0)))
    for d in (-1, 1):
        ob = C(0.22, 0.58, 0, 0, 0, segs=4, r2=0.0)
        if d < 0:
            turn(ob, "x", 180)
        parts.append(shift(ob, rb(0, 1.0 + d * 0.62, 0)))
    ring = [TOR(0.78, 0.05, 0, 1.0, 0, axis="z", segs=24, csegs=3)]
    mesh(look, look + "Core", parts, (240, 252, 255), "Neon")
    mesh(look, look + "Halo", ring, SPARK, "Neon", 0.35)


# ================================================================ StoryHoloRig
def holo_rig():
    look = "StoryHoloRig"
    frame(look, (16.0, 8.0, 4.4))
    P = Parts()
    lens, cones = [], []
    for s in (-1, 1):
        x = s * 6
        P(C(2.0, 0.35, x, 0.175, 0, segs=20), DSTEEL, "Metal", "rust")
        P(C(1.7, 0.2, x, 0.45, 0, segs=20), (70, 76, 90), "Metal")
        P(TOR(1.85, 0.1, x, 0.38, 0, segs=20, csegs=4), YELLOW, "SmoothPlastic", "hazard")
        for k in range(6):
            a = k * math.pi / 3
            P(nut(x + math.cos(a) * 1.85, 0.36, math.sin(a) * 1.85, 0.12), STEEL, "Metal")
        P(rbox(0.8, 0.6, 0.8, x + s * 1.5, 0.3, 1.5, bev=0.1), (90, 96, 108), "Metal", "rust")
        lens.append(TOR(1.25, 0.12, x, 0.56, 0, segs=20, csegs=4))
        lens.append(C(0.5, 0.08, x, 0.56, 0, segs=12))
        cones.append(C(1.3, 7.4, x, 0.6 + 3.7, 0, segs=16, r2=2.0))
    P(T([(-4.1, 0.15, 1.4), (-2, 0.12, 1.9), (2, 0.12, 1.6), (4.1, 0.15, 1.4)], 0.12, segs=5), INK, "Rubber")
    mesh(look, look + "Body", P.parts, DSTEEL)
    mesh(look, look + "Lens", lens, HOLO, "Neon")
    mesh(look, look + "Cone", cones, HOLO, "Neon", 0.86)


# ================================================================ StoryShieldDome
def shield_dome():
    look = "StoryShieldDome"
    R = 15.0
    frame(look, (30.6, 30.6, 30.6))  # (its nodes stand a little round the 30 stud ball)
    ico = kit.ico("ico", r=R, subdiv=2, at=(0, 0, 0)) if hasattr(kit, "ico") else None
    if ico is None:
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=2, radius=R, location=(0, 0, 0))
        ico = bpy.context.active_object
    kit.apply_all(ico)
    verts = [v.co.copy() for v in ico.data.vertices]
    edges = [(e.vertices[0], e.vertices[1]) for e in ico.data.edges]
    shift(ico, rb(0, R + 0.3, 0))
    struts = []
    for a, b in edges:
        pa, pb = verts[a], verts[b]
        # Blender (x, y, z) to Roblox (x, z, -y), lifted to the dome's middle
        A = (pa.x, pa.z + R + 0.3, -pa.y)
        Bp = (pb.x, pb.z + R + 0.3, -pb.y)
        struts.append(T([A, Bp], 0.12, segs=4))
    nodes = [S(0.26, v.x, v.z + R + 0.3, -v.y, segs=6, rings=4) for v in verts]
    mesh(look, look + "Panes", [ico], (170, 230, 255), "ForceField", 0.0)
    mesh(look, look + "Struts", struts + nodes, (190, 240, 255), "Neon")


# ================================================================ StoryLightBeam
def light_beam():
    look = "StoryLightBeam"
    L = 10.0
    frame(look, (2.0, 2.0, L))
    parts = [C(0.55, L, 0, 1.0, 0, segs=12, axis="z")]
    pts = []
    for k in range(41):
        t = k / 40
        a = t * math.pi * 2 * 4
        pts.append((math.cos(a) * 0.85, 1.0 + math.sin(a) * 0.85, -L / 2 + t * L))
    parts.append(T(pts, 0.1, segs=4))
    mesh(look, look + "Light", parts, (255, 222, 110), "Neon")


# ================================================================ StoryStar
def gold_star():
    look = "StoryStar"
    frame(look, (2.6, 0.5, 2.6))
    P = Parts()
    P(TOR(1.18, 0.1, 0, 0.12, 0, segs=24, csegs=4), GOLD, "Foil")
    st = star(1.25, 0.55, 0.28, 0, 0.16, 0, axis="up")
    P(st, GOLD, "Foil")
    glow = [star(0.62, 0.28, 0.1, 0, 0.33, 0, axis="up")]
    mesh(look, look + "Body", P.parts, GOLD)
    mesh(look, look + "Glow", glow, (255, 246, 210), "Neon")


# ================================================================ StoryMemorial
def memorial():
    look = "StoryMemorial"
    frame(look, (3.4, 6.4, 3.4))
    P = Parts()
    P(rbox(3.2, 0.4, 3.2, 0, 0.2, 0, bev=0.08), (96, 94, 100), "Concrete", "slab")
    P(rbox(2.5, 3.2, 2.5, 0, 0.4 + 1.6, 0, bev=0.14), GRANITE, "Marble", "marble")
    P(rbox(2.7, 0.3, 2.7, 0, 3.75, 0, bev=0.08), (96, 94, 100), "Marble", "marble")
    P(rbox(2.56, 0.3, 2.56, 0, 3.0, 0, bev=0.04), GOLD, "Foil")
    P(rbox(1.5, 0.7, 0.1, 0, 2.0, -1.28, bev=0.03), (150, 110, 60), "Metal")
    P(star(0.2, 0.09, 0.06, 0, 2.12, -1.36), GOLD, "Foil")
    for k in range(2):
        P(B(1.1, 0.06, 0.04, 0, 1.86 - k * 0.16, -1.35), (230, 200, 130), "Metal")
    # the star's stand
    P(C(0.4, 0.5, 0, 4.15, 0, segs=12, r2=0.25), GOLD, "Foil")
    st = star(1.05, 0.46, 0.3, 0, 5.3, 0, axis="z")
    P(st, GOLD, "Foil")
    P(TOR(1.12, 0.08, 0, 5.3, 0, axis="z", segs=24, csegs=4), GOLD, "Foil")
    glow = [star(0.52, 0.23, 0.42, 0, 5.3, 0, axis="z")]
    # flowers and a candle at its foot
    rnd = random.Random(6)
    for k in range(9):
        x, z = rnd.uniform(-1.4, 1.4), rnd.uniform(-1.6, -1.3)
        P(T([(x, 0.4, z), (x * 0.96, 0.9, z)], 0.04, segs=4), (70, 140, 60), "SmoothPlastic")
        P(S(0.15, x * 0.96, 0.95, z, segs=6, rings=4), rnd.choice([RED, (250, 200, 60), WHITE]), "SmoothPlastic")
    P(C(0.14, 0.5, 1.2, 0.65, -1.45, segs=8), (250, 244, 228), "SmoothPlastic")
    flame = [C(0.08, 0.22, 1.2, 1.0, -1.45, segs=6, r2=0.0)]
    mesh(look, look + "Body", P.parts, GRANITE)
    mesh(look, look + "Glow", glow + flame, (255, 236, 160), "Neon")


# ================================================================ StoryParkStone
def park_stone():
    """Confession's old memorial stone on Brightwood Park's Great Lawn (the map site; its pocket fallback wears the
    pocket props' PkMemorialStone): a granite slab with a rounded top on a two-step base, the Vigil's star carved in,
    a bronze plaque, and a bed of red and gold flowers in front. Built about the stone's foot, front at -z."""
    look = "StoryParkStone"
    frame(look, (12.0, 8.0, 9.0))
    P = Parts()
    P(rbox(12.0, 0.6, 3.0, 0, 0.3, 0, bev=0.08), (138, 132, 124), "Concrete", "slab")
    P(rbox(10.8, 0.6, 2.6, 0, 0.9, 0, bev=0.08), GRANITE, "Marble", "marble")
    P(rbox(10.0, 4.9, 2.2, 0, 1.2 + 2.45, 0, bev=0.15), GRANITE, "Marble", "marble")
    P(rbox(11.0, 0.3, 2.4, 0, 6.25, 0, bev=0.06), (110, 108, 112), "Marble")
    P(rbox(7.0, 1.4, 1.8, 0, 7.1, 0, bev=0.2), GRANITE, "Marble", "marble")
    P(star(0.6, 0.26, 0.1, 0, 7.1, -0.92), GOLD, "Foil")
    P(rbox(6.4, 2.4, 0.15, 0, 3.6, -1.15, bev=0.04), (150, 104, 56), "Metal")
    for k in range(3):
        P(B(4.6, 0.14, 0.05, 0, 4.1 - k * 0.45, -1.24), (230, 200, 130), "Metal")
    P(rbox(8.0, 0.5, 2.0, 0, 0.25, -3.4, bev=0.06), (110, 76, 50), "Concrete")
    rnd = random.Random(3)
    for k in range(30):
        x, z = rnd.uniform(-3.7, 3.7), rnd.uniform(-4.2, -2.6)
        h = rnd.uniform(0.4, 1.0)
        P(T([(x, 0.45, z), (x, 0.45 + h, z)], 0.04, segs=4), (70, 140, 60), "SmoothPlastic")
        P(S(0.2, x, 0.5 + h, z, segs=6, rings=4), rnd.choice([RED, RED, (250, 200, 60), WHITE]), "SmoothPlastic")
    mesh(look, look + "Body", P.parts, GRANITE)


for build in (spark_cell, freed_spark, holo_rig, shield_dome, light_beam, gold_star, memorial, park_stone):
    build()
ALL = sorted(LOOKS)

MAPPED = rk.bake_all(ALL, OUT, lambda look, objs: {"StoryMemorial": 512, "StoryHoloRig": 512, "StoryParkStone": 512}.get(look, 256), fast=FAST)
FIT = os.path.normpath(os.path.join(kit.ROOT, "..", "src", "config", "StoryArt2.luau"))
tris, total, count = rk.write_fit(FIT, [
    "-- GENERATED by art/blender/story2.py: do not edit by hand.",
    "-- Acts 2 and 3's story props in Blender meshes (ReplicatedStorage.Art.Story2; Shared.StoryArtKit, Fx.StoryProps,",
    "-- Fx.StoryFx, Fx.FinisherFx, GuideClient): look -> its frame (studs x, up, z) and its meshes: each mesh's size and",
    "-- its centre from the frame's middle, its colour, material, transparency, maps (a baked texture set in its",
    "-- SurfaceAppearance) and triangles.",
], ALL, FRAMES, MAPPED, ORIGINS)
print("story2: %d looks, %d meshes, %d tris" % (len(ALL), count, total))
for look in ALL:
    print("  %-16s %5d tris" % (look, sum(tris[n] for n in LOOKS[look])))
rk.export_fbx(os.path.join(kit.ROOT, "export", "Story2.fbx"), ALL, MAPPED)

# ================================================================ previews
if "--preview" in sys.argv:
    import vpreview as vp  # noqa: E402

    PREV = os.path.join(kit.ROOT, "preview")
    vp._scene(FAST, (760, 420) if FAST else (1500, 820))
    for o in bpy.context.scene.objects:
        if o.type == "MESH":
            o.hide_render = True
    vp._ground(400, (92, 96, 104))
    rk.placed("StoryShieldDome", MAPPED, (-22, 0, 22), 0, vp._keep)
    rk.placed("StoryHoloRig", MAPPED, (6, 0, 4), 0, vp._keep)
    vp._hero(0, 0.5, 4, yaw=-90)
    vp._hero(12, 0.5, 4, yaw=90)
    rk.placed("StorySparkCell", MAPPED, (-6, 0, -6), -20, vp._keep)
    rk.placed("StoryFreedSpark", MAPPED, (-2, 3, -6), 0, vp._keep)
    rk.placed("StoryStar", MAPPED, (2, 0, -7), 15, vp._keep)
    rk.placed("StoryMemorial", MAPPED, (8, 0, -7), -10, vp._keep)
    rk.placed("StoryLightBeam", MAPPED, (-12, 1, -4), 60, vp._keep)
    rk.placed("StoryParkStone", MAPPED, (24, 0, -2), 0, vp._keep)
    vp._camera((-2, 18, -36), (-2, 4, 6), lens=30)
    out = os.path.join(PREV, "story2.png")
    kit.render(out)
    vp._clear()
    vp._ground(60, (90, 92, 98))
    rk.placed("StorySparkCell", MAPPED, (-4.5, 0, 0), -25, vp._keep)
    rk.placed("StoryStar", MAPPED, (-0.5, 0, -1), 10, vp._keep)
    rk.placed("StoryFreedSpark", MAPPED, (-0.5, 1.8, 0.5), 0, vp._keep)
    rk.placed("StoryMemorial", MAPPED, (3.6, 0, 0), -20, vp._keep)
    vp._camera((0, 5.5, -13), (0, 2.6, 0), lens=40)
    kit.render(os.path.join(PREV, "story2_close.png"))
    print("preview:", out)
