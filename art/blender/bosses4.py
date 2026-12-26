# bosses4.py: the giant robot redesigned (nate 2026-12-25: "Not a fan of ... the really big boss fight like the robot.
# The design and attacks are poop"): Rustjaw Prime as a dark, rusted, hunched junk titan with a molten core.
# Built by bosses.py with --set 4 (the same helpers, roles, bake, fit table and previews as the other sets):
#   python art/blender/bosses.py --set 4 [--preview] [--quick]
# writes art/export/Bosses4.fbx (meshes named "RustjawPrime_<Piece>"), art/export/bosses/RustjawPrime4_*.png,
# src/config/BossArt4.luau and art/preview/boss_RustjawPrime4.png. It imports as ReplicatedStorage.Art.Bosses4; the game
# uses it only once every mesh of it is there (Fx.WorldFx), until then the shipped meshes wear Config.TitanLook.
# * Same rig, pivots, weak lamps and target spheres as bosses.py's Rustjaw (Shared.BossPose, Config.Boss): only the look
#   changes. It is drawn standing straight; the game always holds it in its `hunch`.
# * The look: a furnace that walks. Boiler-iron legs on clawed feet, thighs strapped with torn plate; a furnace belly
#   with fire behind its bars; a ribcage of bent girders round the core; a riveted boiler for a hunchback with three
#   smoke stacks out of it; a low skull with a heavy brow, sunk burning eyes and a bear-trap jaw; one wrecking-ball fist
#   with spikes, and a boiler-pipe cannon where the other hand was. Cracks glow in its iron.
# * Pieces that come off in the fight (BossArt4 `part`): ChestPlate (and its glow), ArmCannon (and its glow); under the
#   cannon a torn stump stays. Plates2 and Plates3 fall at 66% and 33% as on every boss.
# Machine only, never gory: rust, soot, sparks and fire. Original design. Budget: 16,000 triangles.
import math
import random

import bmesh
import bpy
from mathutils import Vector

K = None


def bind(module):
    global K
    K = module


RUST = (76, 42, 28)
BURNT = (46, 34, 30)
IRON = (72, 69, 70)
SOOT = (26, 24, 27)
BRASS = (98, 71, 34)
OLD = (44, 57, 54)
HOT = (255, 128, 40)


def tag(o, seg):
    if isinstance(o, (list, tuple)):
        for x in o:
            tag(x, seg)
    else:
        o["seg"] = seg
    return o


def torn(region, pts_w, z0, z1, depth, at, teeth=5, bite=0.35, seed=1, taper=1.0):
    """A torn sheet of iron facing +y: pts_w wide, from z0 to z1, its bottom edge ripped into teeth, bent a little."""
    k = K
    r = random.Random(seed)
    h, w = z1 - z0, pts_w / 2
    outline = [(-w * taper, z1), (w * taper, z1)]
    n = teeth * 2
    for i in range(n + 1):
        x = w - 2 * w * i / n
        dz = (r.uniform(0.0, 0.35) if i % 2 == 0 else r.uniform(0.6, 1.0)) * h * bite
        outline.append((x, z0 + dz))
    me = bpy.data.meshes.new("torn")
    cnt = len(outline)
    vs = [(x, depth / 2 + 0.03 * x * x / max(w, 1), z) for x, z in outline]
    vs += [(x, -depth / 2 + 0.03 * x * x / max(w, 1), z) for x, z in outline]
    faces = [tuple(range(cnt - 1, -1, -1)), tuple(range(cnt, 2 * cnt))]
    for i in range(cnt):
        j = (i + 1) % cnt
        faces.append((i, j, cnt + j, cnt + i))
    me.from_pydata(vs, [], faces)
    bm = bmesh.new()
    bm.from_mesh(me)
    bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 4])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)  # (inside out, a sheet baked pitch black)
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new("torn", me)
    bpy.context.scene.collection.objects.link(ob)
    k.move(ob, at)
    return k.piece(region, ob)


def strap(region, pts, w=1.6, t=0.7):
    """A bent iron strap along points."""
    return [K.beam(region, pts[i], pts[i + 1], w, t, 0.15, 1) for i in range(len(pts) - 1)]


def crack(pts, r=0.42):
    """A glowing crack in the iron."""
    return K.tube("Lamp", pts, [r * 0.4] + [r] * (len(pts) - 2) + [r * 0.3], 5)


def titan():
    k = K
    b = k.Boss("RustjawPrime", {
        "Paint": (RUST, 0.85, 0.35),
        "Paint2": (BURNT, 0.9, 0.3),
        "Metal": (IRON, 0.55, 0.9),
        "Dark": (SOOT, 0.8, 0.2),
        "Hazard": (BRASS, 0.7, 0.4),
        "Accent": (OLD, 0.8, 0.2),
    }, [HOT, (255, 88, 26), (255, 52, 22)], ("Cannon", "CannonGlow"))
    b.look = "the Junkyard Titan: a rusted, hunched giant with a furnace for a heart"
    b.theme = (255, 110, 40)
    b.debris = (84, 56, 42)
    b.extra = {"ChestPlate": "Body", "ChestPlateGlow": "Body", "ArmCannon": "ForeR", "ArmCannonGlow": "ForeR"}
    b.part_of = {"ChestPlate": "chestPlate", "ChestPlateGlow": "chestPlate", "ArmCannon": "armCannon",
                 "ArmCannonGlow": "armCannon"}
    b.roles.update({"ChestPlate": "hull", "ChestPlateGlow": "glow", "ArmCannon": "hull", "ArmCannonGlow": "glow"})
    H = "Hull"

    # ---- the legs
    for s in (-1, 1):
        x, L = s * 14, k.side(s)
        S, T = "Shin" + L, "Thigh" + L
        # the foot: a cast iron hoof on a tread, three claws in front, a spur behind
        b.add(H, tag(k.loft("Paint2", [(0.4, 10.5, 13, x, 1), (5, 10, 12, x, 1), (9.5, 7.4, 8.6, x, -0.5)], segs=16, power=3.4), S))
        for j in (-1, 0, 1):
            c = x + j * 6.4
            b.add(H, tag(k.tube("Metal", [(c, 10, 5.4), (c + j * 0.8, 16.5, 4.6), (c + j * 1.2, 20.5, 0.6)], [2.9, 2.3, 0.25], 7), S))
        b.add(H, tag(k.spike("Metal", (x, -10, 5), (x, -16.5, 1.2), 2.4, 6), S))
        b.add(H, tag(k.ring("Dark", 10.4, 1.1, (x, 1, 1.4), "Z", 18, 4), S))
        # the shin: a boiler drum with hoops, a split seam glowing through, a piston behind
        b.add(H, tag(k.loft("Paint", [(8.5, 5.6, 6.0, x, 0), (12, 7.6, 7.8, x, 0), (22, 8.6, 8.2, x, 0), (27.5, 6.2, 6.0, x, 0)], segs=16, power=2.6), S))
        for z, r in ((12.4, 8.2), (22.4, 9.0)):
            b.add(H, tag(k.ring("Dark", r, 0.9, (x, 0, z), "Z", 16, 4), S))
        b.add("Glow", tag(crack([(x + s * 6.4, 5.6, 13.6), (x + s * 7.4, 5.0, 16.5), (x + s * 6.6, 5.8, 19), (x + s * 7.2, 5.0, 21.4)]), S))
        b.add(H, tag(k.cy("Metal", 1.5, 1.5, 15, (x + s * 2, -9.4, 18), "Z", 8), S))
        b.add(H, tag(k.cy("Dark", 2.4, 2.4, 6, (x + s * 2, -9.4, 11), "Z", 8), S))
        # the knee: a great gear on a dark axle, the weak lamp burning in its hub
        g = k.gear((x, 1.5, 30), 6.4, 6.5, "Y", 9, "Metal")
        b.add(H, tag(g, S))
        b.add(H, tag(k.cy("Dark", 5.0, 5.0, 15, (x, 0, 30), "X", 14), S))
        b.add(H, tag(k.ring("Hazard", 4.0, 0.8, (x, 6.4, 30), "Y", 14, 4), S))
        b.lamp("knee" + L, (x, 8.0, 30), 3.2)
        tag(b.subs["Weak"][-1], S)
        # Plates2: torn shin guards (off at 66%)
        p = torn("Paint2", 14, 9.5, 26, 1.6, (x, 8.8, 0), 4, 0.35, 3 + s)
        b.add("Plates2", tag(p, S))
        b.add("Plates2", tag(k.rivets("Metal", [(x - 5, 9.9, 24), (x + 5, 9.9, 24)], 0.7), S))
        # the thigh: slabs strapped round a dark column
        b.add(H, tag(k.loft("Dark", [(32, 5.4, 5.6, x, 0), (40, 7.0, 7.2, x * 0.98, 0), (48, 6.4, 6.6, x * 0.95, 0)], segs=14, power=2.4), T))
        slab = torn("Paint", 13, 34, 48.5, 1.8, (x, 7.4, 0), 3, 0.3, 8 + s)
        k.turn(slab, s * 6, "Y", (x, 7, 42))
        b.add(H, tag(slab, T))
        side_ = torn("Accent", 12, 33, 48, 1.8, (0, 0, 0), 3, 0.35, 12 + s)
        k.turn(side_, -90 * s, "Z")
        k.move(side_, (x + s * 7.6, 0, 0))
        b.add(H, tag(side_, T))
        b.add(H, tag(k.ring("Metal", 7.4, 0.8, (x * 0.98, 0, 39.4), "Z", 14, 4), T))
        b.add(H, tag(k.ball("Dark", 6.6, (x * 0.95, 0, 48), segs=12, rings=7), T))

    # ---- the pelvis and the furnace belly
    B = "Body"
    b.add(H, tag(k.bx("Metal", -17, 17, -9, 9, 44.5, 53, 1.6, 2), B))
    b.add(H, tag(k.cy("Dark", 3.0, 3.0, 40, (0, 0, 48), "X", 10), B))
    for i, (cx, ln) in enumerate(((-9, 8), (-3, 11), (4, 9), (10, 12))):  # chains off its belt
        b.add(H, tag(k.tube("Dark", [(cx, 9.4, 46), (cx + 0.5, 10, 46 - ln * 0.5), (cx - 0.3, 9.6, 46 - ln)], [0.8, 0.8, 1.1], 5), B))
    b.add(H, tag(k.loft("Paint2", [(51, 19, 11, 0, 0), (56, 21, 13, 0, 0), (62, 22.5, 13.5, 0, 0)], segs=20, power=3.0), B))
    b.add("Glow", tag(k.bx("Lamp", -13, 13, 12.2, 13.9, 53.4, 60.6, 0.2), B))
    for i in range(6):
        bx_ = -11.5 + i * 4.6
        bar = k.bx("Dark", bx_ - 1.0, bx_ + 1.0, 13.2, 15.4, 52, 62, 0.3)
        k.turn(bar, (-3, 4, -2, 5, -4, 2)[i], "Y", (bx_, 14, 57))
        b.add(H, tag(bar, B))
    b.add(H, tag(k.bx("Metal", -16, 16, 12, 16, 50.6, 53.2, 0.6, 2), B))
    # ---- the chest: an iron barrel wider at the shoulders, the core's hole ringed with bent girders
    b.add(H, tag(k.loft("Paint", [(61, 22.5, 13.5, 0, 0), (70, 25, 14, 0, 0), (82, 28, 14.5, 0, -1), (90, 24, 12, 0, -3), (93, 14, 8, 0, -3)], segs=22, power=3.0), B))
    b.add(H, tag(k.cy("Dark", 9.4, 9.4, 4, (0, 14.4, 72), "Y", 18), B))
    b.add(H, tag(k.ring("Metal", 8.2, 1.5, (0, 16.2, 72), "Y", 18, 5), B))
    b.lamp("core", (0, 18.6, 72), 5.0, (1, 0.62, 1))
    tag(b.subs["Weak"][-1], B)
    for s in (-1, 1):
        for i, z in enumerate((66, 72, 78)):
            b.add(H, tag(strap("Dark", [(s * 26, 6, z + 5), (s * 20, 15.5, z + 2), (s * 11.5, 17.4, z)], 2.4, 1.6), B))
        b.add("Glow", tag(crack([(s * 15, 14.8, 63.5), (s * 18, 14.4, 66.5), (s * 16.6, 14.8, 69.4), (s * 20.5, 13.8, 73)], 0.55), B))
        b.add("Glow", tag(crack([(s * 13, 14.6, 84), (s * 17, 14.2, 81), (s * 22, 12.6, 82.4)], 0.5), B))
        # Plates3: torn pectoral plates (off at 33%)
        p = torn("Accent" if s < 0 else "Paint2", 15, 76, 90, 1.8, (0, 0, 0), 4, 0.4, 20 + s)
        k.turn(p, s * -10, "Z")
        k.turn(p, s * 5, "Y", (0, 0, 83))
        k.move(p, (s * 18, 16.4, 0))
        b.add("Plates3", tag(p, B))
        b.add("Plates3", tag(k.rivets("Metal", [(s * 13, 18.2, 88), (s * 23, 16.8, 88)], 0.8), B))
    # Plates2: a torn apron over the furnace
    b.add("Plates2", tag(torn("Paint", 11, 49, 62.5, 1.4, (-8.5, 17, 0), 3, 0.5, 31), B))
    # ---- the hunchback: a riveted boiler across its shoulders, hoops, a glowing seam, three stacks, pipes round it
    b.add(H, tag(k.cy("Paint2", 14.5, 14.5, 38, (0, -17, 88), "X", 20), B))
    for s in (-1, 1):
        b.add(H, tag(k.cy("Dark", 12, 9.5, 4, (s * 20.6, -17, 88), "X", 18), B))
        b.add(H, tag(k.ring("Metal", 14.8, 1.1, (s * 10.5, -17, 88), "X", 20, 4), B))
        b.add(H, tag(k.tube("Dark", [(s * 17, -27, 80), (s * 24, -20, 72), (s * 23, -8, 66)], [1.8, 1.8, 1.8], 7), B))
        b.add(H, tag(k.tube("Hazard", [(s * 6, -31, 84), (s * 9, -30, 70), (s * 14, -13, 60)], [1.4, 1.4, 1.4], 7), B))
    b.add("Glow", tag(k.ring("Lamp", 14.6, 0.55, (0, -17, 88), "X", 20, 4), B))
    b.add(H, tag(k.rivets("Metal", [(-15 + 5 * i, -31.3, 91) for i in range(7)], 0.8), B))
    for (sx, top, r, lean) in ((-12, 128, 4.4, -4), (3, 137, 5.4, 1.5), (15, 119, 3.8, 5)):
        base, tip = Vector((sx, -20, 97)), Vector((sx + lean, -34, top))
        b.add(H, tag(k.tube("Paint2" if sx == 3 else "Dark", [base, base.lerp(tip, 0.5), tip], [r, r * 0.95, r], 12), B))
        b.add(H, tag(k.tube("Metal", [tip - (tip - base).normalized() * 3.4, tip], [r * 1.16, r * 1.16], 12), B))
        b.add("Glow", tag(k.tube("Lamp", [tip - (tip - base).normalized() * 0.2, tip + (tip - base).normalized() * 0.5], [r * 0.86, r * 0.86], 12), B))
        b.add(H, tag(strap("Metal", [base.lerp(tip, 0.3) + Vector((0, r, 0)), Vector((sx * 0.7, -6, 100))], 1.2, 0.8), B))
    # ---- the shoulders: a dark joint under layers of torn plate
    for s in (-1, 1):
        L = k.side(s)
        b.add(H, tag(k.ball("Dark", 8, (s * 27, 0, 82), segs=14, rings=8), "Arm" + L))
        for i, (w, dz, dy, reg) in enumerate(((26, 5.5, 0, "Paint"), (22, 3.2, 5, "Paint2"), (20, 3.0, -7, "Accent"))):
            p = torn(reg, w, -13, 3, 1.8, (0, 0, 0), 4, 0.45, 40 + i * 3 + s)
            k.turn(p, -76 + i * 6, "X")
            k.turn(p, -90 * s, "Z")
            k.turn(p, s * (-24 - i * 7), "Y")
            k.move(p, (s * (24 + i * 1.4), dy, 90.5 + dz * 0.4))
            b.add(H, tag(p, B))
        # an iron cap over the joint, a hoop round its rim, two spikes out of it
        cap = k.ball("Paint2", 12.5, (0, 0, 0), (1.05, 1.15, 0.85), 16, 9)
        k.kit.cut(cap, (0, 0, 1), keep_positive=True)
        rim = k.ring("Metal", 12.6, 1.2, (0, 0, 0.4), "Z", 18, 4)
        for o in (cap, rim):
            k.turn(o, s * 26, "Y")
            k.move(o, (s * 30, 0, 82.5))
            b.add(H, tag(o, B))
        b.add(H, tag(k.spike("Metal", (s * 36, 1, 89), (s * 46, 2, 98), 2.8, 6), B))
        b.add(H, tag(k.spike("Metal", (s * 36, -8, 86), (s * 45, -12, 92), 2.2, 6), B))
    # ---- the head: a low skull between the shoulders, a heavy brow, sunk eyes; the bear-trap jaw
    Hd, J = "Head", "Jaw"
    b.add(H, tag(k.cy("Dark", 8.5, 9.5, 7, (0, -1, 92), "Z", 14), B))
    b.add(H, tag(k.loft("Paint2", [(94, 11, 10, 0, 1), (100, 13, 11.5, 0, 1), (106, 12.4, 10.5, 0, 0), (110, 8, 7.4, 0, -1)], segs=18, power=2.8), Hd))
    # a brow of two iron slabs in an angry V, a nose plate between the eyes
    for s in (-1, 1):
        b.add(H, tag(k.beam("Dark", (s * 1.0, 11.6, 101.4), (s * 13.6, 10.4, 106.6), 4.2, 7.2, 0.7, 1, 0.85), Hd))
    b.add(H, tag(k.bx("Dark", -2.6, 2.6, 8, 15, 97.4, 103.2, 0.6, 1, taper=(1.5, 1)), Hd))
    for s in (-1, 1):
        b.add(H, tag(k.ring("Metal", 3.3, 0.9, (s * 6.2, 12.2, 99.4), "Y", 14, 4), Hd))
        b.add("Glow", tag(k.ball("Lamp", 2.7, (s * 6.2, 12.2, 99.4), (1, 0.5, 0.8), 12, 7), Hd))
        b.add(H, tag(k.tube("Metal", [(s * 12, 0, 103), (s * 18, 1.5, 107), (s * 19.4, 4, 114)] if s < 0 else
                            [(s * 12, 0, 103), (s * 17, 1.5, 106), (s * 18.2, 2.5, 108.5)],
                            [2.6, 2.1, 0.2] if s < 0 else [2.6, 2.3, 1.7], 7), Hd))  # one horn whole, one snapped
        b.add("Glow", tag(crack([(s * 3, 11.6, 108.4), (s * 5.5, 9.6, 110), (s * 5, 6, 111.4)], 0.4), Hd))
    b.add(H, tag(k.beam("Metal", (0, 9, 109), (0, -8, 112.5), 2.2, 4.6, 0.5, 1, 0.6), Hd))
    b.add(H, tag(k.loft_y("Metal", [(-3, 13.4, 3.4, 0, 88), (8, 15.4, 4.0, 0, 88), (16, 14.4, 4.2, 0, 88), (20.4, 9.6, 3.2, 0, 88.6)], segs=16, power=3.4), J))
    b.add(H, tag(k.ring("Dark", 13.2, 0.9, (0, 5, 91.6), "Z", 18, 4), J))
    for i in range(9):
        a = math.radians(-72 + i * 18)
        px, py = math.sin(a) * 14.0, 5 + math.cos(a) * 14.4
        long_ = 8.6 if i in (1, 7) else 5.6
        b.add(H, tag(k.spike("Metal", (px, py, 90.6), (px * 0.97, py - 0.6, 90.6 + long_), 1.9, 4), J))
    for s in (-1, 1):
        b.add(H, tag(k.cy("Dark", 3.0, 3.0, 2.4, (s * 14.6, 1, 90), "X", 12), J))
    b.add("Glow", tag(k.bx("Lamp", -7, 7, 4, 9, 91.4, 92.2, 0), J))  # the fire in its throat

    # ---- the left arm: piston and girder, the wrecking fist
    A, F = "ArmL", "ForeL"
    b.add(H, tag(k.beam("Paint2", (-28.5, 0, 80), (-32, -1, 60), 10, 11, 1.4, 2, 0.85), A))
    b.add(H, tag(torn("Paint", 13, 62, 79, 1.6, (-31, 6.8, 0), 4, 0.4, 61), A))
    b.add(H, tag(k.beam("Metal", (-25.4, -6.6, 76), (-29, -7, 57), 2.0, 2.0, 0.3, 1), A))
    b.add(H, tag(k.gear((-32, -1, 58), 5.6, 9, "X", 9, "Metal"), F))
    b.add(H, tag(k.loft("Paint", [(39, 7.4, 7.8, -33, 0.5), (47, 8.4, 8.6, -33, 0), (55, 6.0, 6.4, -32.4, -1)], segs=16, power=3.0), F))
    b.add(H, tag(k.ring("Dark", 8.8, 1.0, (-33, 0, 47), "Z", 16, 4), F))
    b.add("Glow", tag(crack([(-36, 7.4, 42), (-34, 8.2, 44.6), (-36.4, 7.6, 48), (-34.6, 7.4, 51)], 0.5), F))
    b.add("Plates3", tag(torn("Accent", 13, 42, 57, 1.8, (-33, 9.4, 0), 4, 0.4, 66), F))
    fist = k.loft("Dark", [(23, 8, 8.6, -33, 1), (27, 10.4, 10.6, -33, 1), (35, 10.8, 10.8, -33, 1), (40.5, 7.6, 8, -33, 1)], segs=16, power=3.2)
    b.add(H, tag(fist, F))
    b.add(H, tag(k.ring("Metal", 11.4, 1.4, (-33, 1, 31.4), "Z", 18, 5), F))
    for i in range(4):
        b.add(H, tag(k.spike("Metal", (-39 + i * 4, 10.4, 29.5), (-40 + i * 4.6, 17.4, 27.6), 2.0, 5), F))
    for z in (27.5, 35.5):
        b.add(H, tag(k.spike("Metal", (-42.6, 1, z), (-50, 1, z - 1.5), 2.3, 5), F))
    # ---- the right arm: girders to a stump; over it the boiler-pipe cannon
    A, F = "ArmR", "ForeR"
    for dx in (-3.4, 3.4):
        b.add(H, tag(k.beam("Paint2", (29 + dx, 0, 80), (33 + dx, -2, 61), 2.6, 5.4, 0.5, 1), A))
    for i in range(4):
        f0, f1 = i / 4, (i + 1) / 4
        p0, p1 = Vector((29, 0, 80)), Vector((33, -2, 61))
        b.add(H, tag(k.beam("Metal", p0.lerp(p1, f0) + Vector((-3.2, 0, 0)), p0.lerp(p1, f1) + Vector((3.2, 0, 0)), 1.2, 1.6, 0.0, 1), A))
    b.add(H, tag(torn("Paint", 13, 63, 79, 1.6, (31, 6.4, 0), 4, 0.4, 71), A))
    b.add(H, tag(k.cy("Dark", 4.8, 4.8, 11, (33, -2, 60), "X", 14), F))
    b.add(H, tag(k.tube("Dark", [(33, -2, 60), (33.6, -1, 54), (34, 0, 50)], [3.6, 3.2, 2.6], 8), F))
    for i, (dx, dy, dz) in enumerate(((-2, 1, 45), (1.6, 2, 46.4), (0, -2, 44.4), (2.6, -1.4, 47))):  # torn wires in the stump
        b.add(H, tag(k.tube("Hazard", [(34 + dx * 0.6, dy * 0.6, 51), (34 + dx, dy * 1.4, dz)], [0.7, 0.4], 5), F))
    GUN, GL = "ArmCannon", "ArmCannonGlow"
    b.add(GUN, k.cy("Paint", 9.4, 9.4, 13, (34, 1, 52), "Z", 18))
    b.add(GUN, k.cy("Dark", 7.0, 7.0, 24, (34, 2, 35), "Z", 18))
    b.add(GUN, [k.ring("Metal", 9.6, 1.0, (34, 1, z), "Z", 18, 4) for z in (47, 57)])
    b.add(GUN, k.tube("Metal", [(34, 2, 26.5), (34, 2, 22), (34, 2, 19)], [7.6, 9.2, 9.6], 18))
    b.add(GUN, k.cy("Dark", 6.4, 6.4, 9, (45.4, 1, 50), "X", 14))
    b.add(GUN, [k.tube("Hazard", [(34 + dx, 9.6, 55), (34 + dx * 1.2, 10.4, 46), (34 + dx, 8.8, 36)], [1.1, 1.1, 1.1], 6) for dx in (-3.4, 3.4)])
    b.add(GUN, k.rivets("Metal", [(34 + 8.6 * math.sin(a), 1 + 8.9 * math.cos(a), 52) for a in (-0.9, -0.3, 0.3, 0.9)], 0.8))
    b.add(GL, k.ring("Lamp", 7.2, 0.8, (34, 2, 33), "Z", 18, 4))
    b.add(GL, k.ring("Lamp", 7.2, 0.8, (34, 2, 40), "Z", 18, 4))
    b.add(GL, k.cy("Lamp", 6.6, 6.6, 0.8, (34, 2, 19.6), "Z", 18))

    # ---- the chest plate over the core: two torn sheets riveted to a cross of girders, light through its slits
    CP, CG = "ChestPlate", "ChestPlateGlow"
    b.add(CP, torn("Paint", 25, 60, 83, 2.2, (0, 22, 0), 5, 0.22, 81))
    q = torn("Paint2", 16, 62, 81, 1.8, (3, 24, 0), 4, 0.3, 84)
    k.turn(q, -7, "Y", (0, 24, 72))
    b.add(CP, q)
    for a, c in (((-13.5, 23.6, 79.5), (13.5, 23.6, 77.5)), ((-13.5, 23.6, 64.5), (13.5, 23.6, 66.5)), ((-9, 24, 83), (-8, 24, 61)), ((10, 24, 83), (9, 24, 61))):
        b.add(CP, k.beam("Dark", a, c, 3.0, 2.2, 0.4, 1))
    b.add(CP, k.rivets("Metal", [(-9, 25.6, 79), (10, 25.6, 78), (-8.4, 25.6, 65), (9.2, 25.6, 66.2)], 1.1))
    for z in (69.8, 74.2):
        b.add(CG, k.bx("Lamp", -6, 6.4, 25.0, 25.8, z - 0.7, z + 0.7, 0))

    # ---- the shoulder launcher (one; the game stands one on each shoulder): four stove pipes in a riveted box on a gear
    c = list(k.gear((0, 0, -2.6), 5.2, 3.4, "Z", 9, "Metal"))
    c.append(k.bx("Paint2", -5.6, 5.6, -5, 5.4, -1.0, 6.0, 0.8, 2, taper=(0.94, 0.9)))
    for j in (-1, 1):
        for up in (0, 1):
            bar = k.cy("Dark", 2.0, 2.2, 15, (0, 0, 7.5), "Z", 10)
            rim = k.ring("Metal", 2.3, 0.55, (0, 0, 14.6), "Z", 10, 4)
            for o in (bar, rim):
                k.turn(o, -68, "X")
                k.move(o, (j * 2.7, 2.2 - up * 0.6, 0.8 + up * 4.4))
                c.append(o)
    c.append(torn("Paint", 12, -2, 6.4, 1.0, (0, -5.4, 0), 3, 0.3, 91))
    b.add("Cannon", c)
    b.add("CannonGlow", k.ball("Lamp", 2.4, (0, -2.4, 5.4)))
    b.objective_lamp = Vector((0, -2.4, 5.4))
    b.fx = {"kind": "sparks", "every": 0.5, "at": [(-18, 66, -15), (18, 66, -15), (-15, 82, -15), (15, 82, -15),
                                                   (34, 46, 0), (-12, 128, 34), (8, 137, 34)]}
    return b


def titan_seg(name, c):
    return "Body"  # every sub-shape names its own segment


BUILDERS = {"RustjawPrime": titan}
RIGS = {}  # (bound below: the first set's rig, so its poses, pivots and hit spheres hold)
ANCHORS = {"RustjawPrime": [(-26, 92, 0), (26, 92, 0)]}
VIEW = {"RustjawPrime": (75, 330, 95, 62)}
LINEUP = {"RustjawPrime": 0}
