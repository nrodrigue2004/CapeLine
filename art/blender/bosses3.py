# bosses3.py: the third world boss set (Everything Left 250, 2026-11-22): Doctor Drizzle, the spec's Update 1 boss.
# The spec names him only, so the look is Claude's DRAFT until nate OKs it (Config.Boss draft, Decisions.md).
# Built by bosses.py with --set 3 (the same helpers, roles, bake, fit table and previews as the other sets):
#   python art/blender/bosses.py --set 3 [--preview] [--quick]
# writes art/export/Bosses3.fbx (meshes named "<Boss>_<Piece>"), art/export/bosses/<Boss>_*.png,
# src/config/BossArt3.luau (merged into Config.BossArt at boot, set = "Bosses3") and the previews
# art/preview/boss_<Boss>.png and art/preview/bosses3.png. Imported as ReplicatedStorage.Art.Bosses3.
# * DoctorDrizzle: a cartoon mad weather scientist riding a giant rain-cloud machine. A puffy cumulus hull (soft
#   white-grey puffs, a dark rain-grey belly with little glowing rain lamps), a brass rain tank hanging under it with
#   a glowing water-gauge window and a sprinkler rose (the tank, a weak point), two brass pump engines on its flanks
#   with propellers behind and spray nozzles in front, and on top an open brass cockpit tub with a rail and a control
#   panel where the Doctor himself works two levers: a round cartoon face, big brass goggles with glowing lenses, a
#   wild white hairdo and moustache, a white lab coat and a red bow tie. A storm barometer on the cockpit's back (the
#   other weak point, gold) and a huge red-and-white striped umbrella on a brass pole over him (it tips back when it
#   folds: the Brolly segment). His lightning rods (the objectives) stand on the lawn round him: a striped base, a
#   brass mast with copper coils, a glass charge bulb (the red lamp) and a spike on top.
# Cartoon only: plain water, hail and sparks; it never bleeds. Original design.
# Same budget as the other sets: 16,000 triangles a boss, 10,000 a mesh.
import math

from mathutils import Vector

K = None  # bosses.py's helpers (its module), bound by bosses.py once they exist: bind(sys.modules[__name__])


def bind(module):
    global K
    K = module


def tag(o, seg):
    """Put a sub-shape on a rig segment by name."""
    if isinstance(o, (list, tuple)):
        for x in o:
            tag(x, seg)
    else:
        o["seg"] = seg
    return o


CLOUD = (226, 232, 242)
RAIN = (112, 122, 146)
BRASS = (214, 162, 70)
RED = (226, 58, 58)
WHITE = (250, 250, 246)
SKIN = (246, 202, 164)
SKY = (110, 200, 255)


def drizzle():
    k = K
    b = k.Boss("DoctorDrizzle", {
        "Paint": (CLOUD, 0.75, 0.0),     # the cloud's puffs
        "Paint2": (RED, 0.45, 0.0),      # umbrella stripes, bow tie, lever knobs
        "Metal": (BRASS, 0.3, 1.0),      # the brass machinery
        "Dark": (RAIN, 0.7, 0.05),       # the rain-grey belly, straps, the panel
        "Hazard": (SKIN, 0.6, 0.0),      # the Doctor's face and hands
        "Accent": (WHITE, 0.5, 0.0),     # lab coat, hair, white stripes, rod bands
    }, [SKY, (255, 206, 70), (255, 84, 84)], ("Rod", "RodBulb"))
    b.look = "Doctor Drizzle: a mad weather scientist riding a giant rain-cloud machine"
    b.theme = SKY
    b.debris = CLOUD
    H = "Hull"

    def puff(region, r, at, scale=(1, 1, 1), seed=0):
        """A soft cartoon cloud puff (a ball nudged a little by a seed so the outline is lumpy)."""
        o = k.ball(region, r, at, scale, 16, 9)
        for i, vtx in enumerate(o.data.vertices):
            j = (i * 29 + seed * 13) % 7
            vtx.co = Vector(at) + (vtx.co - Vector(at)) * (0.96 + j * 0.012)
        return o

    # ---- the cloud (Body): top puffs, a ring of side puffs, the dark rain belly
    tops = [((0, 0, 24), 15, 0), ((-13, 3, 22), 12, 1), ((13, -2, 23), 12.5, 2), ((-22, -1, 16), 10, 3),
            ((22, 1, 16), 10, 4), ((0, 13, 17), 11.5, 5), ((0, -13, 18), 11.5, 6), ((-11, 11, 13), 9.5, 7),
            ((11, 11, 13), 9.5, 8), ((-11, -11, 13), 9.5, 9), ((11, -11, 13), 9.5, 10), ((-6, 1, 31), 8, 11),
            ((8, -3, 30), 7.5, 12)]
    for at, r, sd in tops:
        b.add(H, tag(puff("Paint", r, at, (1, 1, 0.9), sd), "Body"))
    b.add(H, tag(puff("Dark", 18, (0, 0, 7), (1.55, 1.15, 0.42), 13), "Body"))
    for s in (-1, 1):
        b.add(H, tag(puff("Dark", 9, (s * 17, 0, 8), (1, 1.2, 0.6), 14 + s), "Body"))
    # the rain lamps under the belly (phase glow) and a brass hatch ring the tank hangs from
    for a in range(6):
        r = math.radians(a * 60 + 15)
        b.add("Glow", tag(k.ball("Lamp", 1.1, (math.cos(r) * 15, math.sin(r) * 11, 2.2), segs=8, rings=5), "Body"))
    b.add(H, tag(k.ring("Metal", 5.4, 1.1, (0, 0, 2.6), "Z", 16, 5), "Body"))
    # Plates3: brass storm fins on the cloud's back (off at 33%)
    for s in (-1, 1):
        fin = k.bx("Metal", -0.5, 0.5, -24, -14, 18, 28, 0.2, 1, taper=(1, 0.3))
        k.turn(fin, s * 24, "Y", (0, -19, 18))
        k.move(fin, (s * 7, 0, 0))
        b.add("Plates3", tag(fin, "Body"))

    # ---- the rain tank (Tank): a brass drum under the belly, copper bands, a glowing water gauge, a sprinkler rose
    T = "Tank"
    b.add(H, tag(k.cy("Metal", 1.4, 1.4, 4, (0, 0, 1.8), "Z", 10), T))
    b.add(H, tag(k.cy("Metal", 6.4, 6.4, 8, (0, 0, -3), "Z", 20), T))
    b.add(H, tag(k.ball("Metal", 6.4, (0, 0, -7), (1, 1, 0.35), 20, 6), T))
    b.add("Plates2", tag([k.ring("Paint2", 6.6, 0.6, (0, 0, z), "Z", 20, 4) for z in (-5.6, -0.4)], T))
    b.add(H, tag(k.cy("Dark", 2.4, 2.4, 1.2, (0, 6.1, -3), "Y", 14), T))
    b.lamp("tank", (0, 6.4, -3), 2.2, (1, 0.4, 1.4))
    tag(b.subs["Weak"][-1], T)
    b.add(H, tag(k.cy("Metal", 3.2, 1.4, 2.4, (0, 0, -9.6), "Z", 14), T))
    for a in range(8):
        r = math.radians(a * 45)
        b.add(H, tag(k.spike("Metal", (math.cos(r) * 2.2, math.sin(r) * 2.2, -10.4),
                             (math.cos(r) * 3.6, math.sin(r) * 3.6, -12), 0.5, 5), T))

    # ---- the pumps (PumpL/R) and their propellers (PropL/R): brass barrels on the flanks, spray nozzles in front
    for s in (-1, 1):
        side = k.side(s)
        P_, R_ = "Pump" + side, "Prop" + side
        x = s * 29
        b.add(H, tag(k.cy("Metal", 4.8, 4.8, 13, (x, 1.5, 12), "Y", 16), P_))
        b.add(H, tag(k.ball("Metal", 4.8, (x, 8, 12), (1, 0.6, 1), 16, 6), P_))
        b.add(H, tag(k.cy("Dark", 2.0, 1.4, 5, (x, 10.6, 12), "Y", 10), P_))
        b.add("Glow", tag(k.ring("Lamp", 1.6, 0.45, (x, 13.1, 12), "Y", 10, 4), P_))
        b.add(H, tag(k.ring("Accent", 4.9, 0.7, (x, -4, 12), "Y", 16, 4), P_))
        b.add(H, tag(k.beam("Metal", (x - s * 3.6, 1.5, 12), (s * 19, 1.5, 14), 2.6, 2.6, 0.4, 1), P_))
        cow = k.ball("Metal", 5.6, (x, 1.5, 12), (1.06, 1.25, 1.06), 16, 8)
        k.kit.cut(cow, (-s, 0, 0), keep_positive=False)
        k.move(cow, (s * 0.6, 0, 0))
        b.add("Plates2", tag(cow, P_))
        # the propeller: a hub and three fat cartoon blades behind the barrel (it spins about the pump's axis)
        b.add(H, tag(k.cy("Dark", 1.6, 1.6, 1.6, (x, -6.4, 12), "Y", 10), R_))
        for j in range(3):
            bl = k.bx("Accent", -0.9, 0.9, -0.3, 0.3, 1.2, 6.6, 0.25, 1, taper=(1.8, 1))
            k.turn(bl, 14, "Z")
            k.turn(bl, j * 120, "Y")
            k.move(bl, (x, -6.6, 12))
            b.add(H, tag(bl, R_))

    # ---- the cockpit (Cockpit): an open brass tub with a rail and a control panel, the Doctor inside
    C = "Cockpit"
    b.add(H, tag(k.cy("Metal", 7.6, 8.8, 6.4, (0, 2, 36), "Z", 20), C))
    b.add(H, tag(k.ring("Metal", 8.9, 0.7, (0, 2, 39.4), "Z", 20, 4), C))
    b.add(H, tag(k.ring("Paint2", 8.4, 0.55, (0, 2, 34.4), "Z", 20, 4), C))
    panel = k.bx("Dark", -5, 5, 8.2, 10.4, 37, 41.4, 0.4, 1)
    k.turn(panel, -24, "X", (0, 9.3, 37))
    b.add(H, tag(panel, C))
    for x in (-3, 0, 3):
        b.add("Glow", tag(k.ball("Lamp", 0.7, (x, 10.4, 40.2), segs=8, rings=5), C))
    # Plates3: the brass windshield frame round the front of the tub (off at 33%)
    ws = k.ring("Metal", 8.2, 0.6, (0, 0, 0), "Y", 16, 4)
    k.kit.cut(ws, (0, 0, -1), keep_positive=False)
    k.move(ws, (0, 9.6, 39.6))
    b.add("Plates3", tag(ws, C))
    # the Doctor: lab coat torso, head, goggles, hair, moustache, bow tie, arms on his two levers (drawn at a small
    # size, then grown x1.5 about his seat so he reads from the ground)
    before = {n: len(v) for n, v in b.subs.items()}
    b.add(H, tag(k.loft("Accent", [(35, 4.6, 3.6, 0, 3), (39, 4.8, 3.8, 0, 3), (42, 4.2, 3.2, 0, 3),
                                    (43.2, 2.4, 2.0, 0, 3)], segs=16, power=2.2), C))
    for s in (-1, 1):
        lap = k.bx("Accent", min(0, s * 2.4), max(0, s * 2.4), 6.4, 7.0, 38.6, 42.4, 0.2, 1)
        k.turn(lap, s * 14, "Y", (0, 6.7, 42.4))
        b.add(H, tag(lap, C))
        b.add(H, tag(k.spike("Paint2", (0, 7.0, 42.2), (s * 1.6, 7.3, 42.4), 0.8, 6), C))
    b.add(H, tag(k.ball("Paint2", 0.6, (0, 7.2, 42.2), segs=8, rings=5), C))
    b.add(H, tag(k.ball("Hazard", 3.6, (0, 3.6, 46.2), (1, 1, 1.05), 18, 10), C))
    b.add(H, tag(k.ball("Hazard", 0.9, (0, 7.2, 45.6), segs=10, rings=6), C))
    for s in (-1, 1):
        b.add(H, tag(k.ring("Metal", 1.35, 0.45, (s * 1.55, 6.7, 46.9), "Y", 12, 4), C))
        b.add("Glow", tag(k.ball("Lamp", 1.1, (s * 1.55, 6.8, 46.9), (1, 0.4, 1), 10, 6), C))
        b.add(H, tag(k.beam("Dark", (s * 2.9, 6.2, 46.9), (s * 3.7, 3.0, 47.2), 0.5, 0.5, 0.1, 1), C))
        # the wild white hair and the moustache
        b.add(H, tag(k.ball("Accent", 1.9, (s * 3.6, 3.4, 47.6), (1, 1, 0.9), 10, 6), C))
        b.add(H, tag(k.ball("Accent", 1.4, (s * 3.9, 1.4, 49.0), (1, 1, 1.1), 10, 6), C))
        b.add(H, tag(k.ball("Accent", 1.1, (s * 1.1, 7.2, 44.5), (1.3, 0.7, 0.6), 10, 6), C))
        # the arms (lab coat sleeves) down to the levers, hands on the knobs
        sh = (s * 4.2, 3.6, 41.4)
        hand = (s * 4.4, 8.4, 39.4)
        b.add(H, tag(k.beam("Accent", sh, hand, 1.6, 1.6, 0.4, 1), C))
        b.add(H, tag(k.ball("Hazard", 0.9, hand, segs=10, rings=6), C))
        b.add(H, tag(k.beam("Metal", (s * 4.4, 8.6, 36.6), hand, 0.5, 0.5, 0.1, 1), C))
        b.add(H, tag(k.ball("Paint2", 0.8, (hand[0], hand[1] + 0.4, hand[2] + 0.6), segs=10, rings=6), C))
    b.add(H, tag(k.ball("Accent", 2.4, (0, 2.6, 49.6), (1.3, 1.1, 0.8), 12, 7), C))
    seat = Vector((0, 3, 35))
    for n, v in b.subs.items():
        for o in v[before.get(n, 0):]:
            k.kit.apply_all(o)
            for vtx in o.data.vertices:
                vtx.co = seat + (vtx.co - seat) * 1.5
    # the storm barometer on the cockpit's back: a brass dial with the gold weak point in its face
    b.add(H, tag(k.cy("Metal", 4.4, 4.4, 1.6, (0, -7.6, 41), "Y", 20), C))
    b.add(H, tag(k.ring("Paint2", 4.5, 0.4, (0, -8.4, 41), "Y", 20, 4), C))
    b.lamp("gauge", (0, -8.5, 41), 3.0, (1, 0.35, 1))
    tag(b.subs["Weak"][-1], C)

    # ---- the umbrella (Brolly): a brass pole from the cockpit's back, a striped canopy over the Doctor, a spike
    U = "Brolly"
    pole_top = (0, -1, 67)
    b.add(H, tag(k.tube("Metal", [(0, -6.2, 39), (0, -4.6, 54), pole_top], [0.55, 0.5, 0.45], 8), U))
    b.add(H, tag(k.ring("Metal", 1.0, 0.4, (0, -6.2, 38.6), "Y", 10, 4), U))

    def dome(region, grow=0.0):
        return k.loft(region, [(54.6 + grow, 25 + grow, 25 + grow, 0, 0), (57 + grow, 21 + grow, 21 + grow, 0, 0),
                               (59.6 + grow, 13.5 + grow, 13.5 + grow, 0, 0), (61.2 + grow, 5 + grow, 5 + grow, 0, 0),
                               (61.6 + grow, 1 + grow, 1 + grow, 0, 0)], segs=32, power=2.0)

    red = dome("Paint2")
    k.move(red, (0, -1, 5))
    b.add(H, tag(red, U))
    for j in range(4):
        w = dome("Accent", 0.12)
        a0 = math.radians(j * 90 + 22.5)
        a1 = a0 + math.radians(45)
        k.kit.cut(w, (-math.sin(a0), math.cos(a0), 0), keep_positive=True)
        k.kit.cut(w, (math.sin(a1), -math.cos(a1), 0), keep_positive=True)
        k.move(w, (0, -1, 5))
        b.add(H, tag(w, U))
    # the canopy's scalloped rim tips (brass) and the spike on top
    for j in range(8):
        a = math.radians(j * 45 + 22.5)
        b.add(H, tag(k.ball("Metal", 0.7, (math.cos(a) * 25.1, -1 + math.sin(a) * 25.1, 59.4), segs=8, rings=5), U))
    b.add(H, tag(k.spike("Metal", (0, -1, 66.4), (0, -1, 71), 0.9, 8), U))

    # ---- the lightning rod (one; the game stands one at each point round the lawn; its foot at the origin): a striped
    # concrete base, a brass mast with copper coils, a glass charge bulb (its lamp, inside its hit sphere 8 up), a spike
    rod = [k.cy("Dark", 3.6, 3.2, 1.6, (0, 0, 0.8), "Z", 14), k.ring("Accent", 3.3, 0.5, (0, 0, 1.6), "Z", 14, 4),
           k.cy("Metal", 0.7, 0.55, 18, (0, 0, 10.4), "Z", 8), k.spike("Metal", (0, 0, 19.2), (0, 0, 22.4), 0.6, 6)]
    for z in (3.4, 4.6, 5.8, 11.4, 12.6):
        rod.append(k.ring("Paint2", 1.3, 0.35, (0, 0, z), "Z", 10, 4))
    for j in range(3):
        f = k.bx("Metal", 0.6, 3.0, -0.2, 0.2, 16.4, 17.6, 0.1, 1, taper=(0.4, 1))
        k.turn(f, j * 120, "Z")
        rod.append(f)
    b.add("Rod", rod)
    b.add("RodBulb", k.ball("Lamp", 2.2, (0, 0, 8)))
    b.objective_lamp = Vector((0, 0, 8))

    # its look in motion: rain falling from its belly, puffs drifting off its top (Fx.WorldFx "rain")
    b.fx = {"kind": "rain", "every": 0.05, "at": [(0, -2, 0), (-16, 2, -6), (16, 2, 6), (0, 2, -14), (0, 2, 14)],
            "reach": 18}
    # the part-built look until the meshes are imported (PLACEHOLDER ART)
    P = k.P
    b.parts = [
        P("body", "Ball", (32, 32, 32), (0, 20, 0), color=CLOUD),
        P("body", "Ball", (22, 22, 22), (-17, 15, 0), color=CLOUD),
        P("body", "Ball", (22, 22, 22), (17, 15, 0), color=CLOUD),
        P("body", "Cylinder", (8, 40, 40), (0, 6, 0), rot=(0, 0, 90), color=RAIN),
        P("body", "Cylinder", (9, 13, 13), (0, -3, 0), rot=(0, 0, 90), color=BRASS, mat="Metal"),
        P("body", "Cylinder", (7, 17, 17), (0, 36, -2), rot=(0, 0, 90), color=BRASS, mat="Metal"),
        P("body", "Ball", (10, 10, 10), (0, 52, -3.9), color=SKIN),
        P("body", "Cylinder", (2, 50, 50), (0, 63, 1), rot=(0, 0, 90), color=RED),
        P("weak", "Ball", (5, 5, 5), (0, -3, -6)),
        P("weak", "Ball", (6, 6, 6), (0, 41, 8.4)),
        P("glow", "Block", (7, 2, 1), (0, 53.9, -8.7)),
    ]
    for s in (-1, 1):
        b.parts.append(P("body", "Cylinder", (13, 9.6, 9.6), (s * 29, 12, -1.5), rot=(0, 90, 0), color=BRASS,
                         mat="Metal"))
    b.objective_parts = [
        P("objective", "Cylinder", (1.6, 7, 7), (0, 0.8, 0), rot=(0, 0, 90), color=RAIN),
        P("objective", "Cylinder", (20, 1.4, 1.4), (0, 11, 0), rot=(0, 0, 90), color=BRASS, mat="Metal"),
        P("objectiveGlow", "Ball", (4.4, 4.4, 4.4), (0, 8, 0)),
    ]
    return b


# ================================================================ the rig (segments the game poses: Shared.BossPose)
def drizzle_seg(name, c):
    # the meshes are tagged where they are made; this places the part-built look's rows by height
    x, y, z = c
    ax = abs(x)
    if z >= 50:
        return "Brolly"
    if z >= 33 and ax < 11:
        return "Cockpit"
    if z < 1.5 and ax < 9:
        return "Tank"
    if ax >= 24 and 5 < z < 19:
        return ("Prop" if y < -5.5 else "Pump") + K.side(x)
    return "Body"


DRIZZLE_RIG = [("Body", "Root", (0, 0, 16)), ("Tank", "Body", (0, 0, 2.6)), ("PumpL", "Body", (-24, 1.5, 12)),
               ("PumpR", "Body", (24, 1.5, 12)), ("PropL", "PumpL", (-29, -6.4, 12)),
               ("PropR", "PumpR", (29, -6.4, 12)), ("Cockpit", "Body", (0, 2, 33)), ("Brolly", "Cockpit", (0, -6.2, 39))]

BUILDERS = {"DoctorDrizzle": drizzle}
RIGS = {"DoctorDrizzle": (drizzle_seg, DRIZZLE_RIG)}
# where the objectives sit on the body (Config.Boss objectives `at`); None: round the arena
ANCHORS = {"DoctorDrizzle": None}
VIEW = {"DoctorDrizzle": (52, 220, 50, 30)}  # boss spacing, camera distance, camera height, look-at height
LINEUP = {"DoctorDrizzle": 0}
