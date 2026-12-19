# givers.py: the quest givers from a hero's eye on the street (gaps128, nate: "npcs in capeline kinda just
# floating. if thats meant to be then thats okay, but at least give them believable idle poses", "i mean quest
# givers"). Five side quest people in their own outfits and faces on a sidewalk beside the road, posed by the
# game's own Shared.NpcAnim.stand (art/anims/givers.luau), and the same street before the fix: the rig's bind
# pose (arms pinned, legs locked), the side quest givers half a stud off the plan height (sunk into a sidewalk,
# floating over a road) and a mission's talk person 1.5 studs in the air. Plus a sheet of the four stances over
# time.
# Run: lune run art/anims/givers.luau && $HOME/tools/bpyenv/bin/python art/blender/givers.py [--fast] [--out DIR]
#      -> givers_after.png, givers_before.png, givers_stances.png (default art/preview)
import json
import math
import os
import subprocess
import sys

FAST = "--fast" in sys.argv
DEX = "--dex" in sys.argv  # gaps129: Dex and four more givers, in plain colours (now) and drawn clothes (uploaded)
OUT = sys.argv[sys.argv.index("--out") + 1] if "--out" in sys.argv else None
sys.argv = [sys.argv[0], "clips"]  # clothed.py reads its own args at import
sys.path.insert(0, os.path.dirname(__file__))
import kit  # noqa: E402
import clothed  # noqa: E402
import bpy  # noqa: E402
from mathutils import Matrix, Vector  # noqa: E402

ROOT = kit.ROOT
OUT = OUT or os.path.join(ROOT, "preview")
DATA = json.load(open(os.path.join(ROOT, "anims", "givers.json")))
RIG = json.load(open(os.path.join(ROOT, "thumbs", "pieces.json")))["rig"]
PEOPLE = {r["name"]: r for page in json.load(open(os.path.join(ROOT, "export", "clothes", "people", "preview.json")))
          for r in page}
P = Matrix(((1, 0, 0), (0, 0, -1), (0, 1, 0)))  # Roblox (x right, y up, z back) to Blender
SAMPLES = 16 if FAST else 64


def matrices(joints):
    """Each part's world matrix for one pose, as NpcGestures writes it on Motor6D.Transform (art/blender/clips.py)."""
    g = RIG["ground"]
    W = {"HumanoidRootPart": Matrix.Identity(4)}
    for j in RIG["joints"]:
        a = joints.get(j["name"])
        R = Matrix.Identity(4)
        if a:
            x, y, z = (math.radians(v or 0) for v in (a + [0, 0, 0])[:3])
            Rr = Matrix.Rotation(x, 3, "X") @ Matrix.Rotation(y, 3, "Y") @ Matrix.Rotation(z, 3, "Z")
            R = (P @ Rr @ P.transposed()).to_4x4()
            if len(a) > 3 and a[3]:
                R = Matrix.Translation(Vector((0, 0, a[3]))) @ R
        px, py, pz = j["pivot"]
        pv = Vector((px, -pz, py + g))
        W[j["part1"]] = W[j["part0"]] @ Matrix.Translation(pv) @ R @ Matrix.Translation(-pv)
    return W


def lowest(obs):
    return min((ob.matrix_world @ Vector(c)).z for ob in obs for c in ob.bound_box)


TINT = {}  # gaps129: Config.ClothesTint by person name (art/clothes/tints.py)
for line in open(os.path.join(os.path.dirname(ROOT), "src", "config", "ClothesTint.luau"), encoding="utf-8"):
    if "-- " in line and "= {" in line:
        who = line.rsplit("-- ", 1)[1].strip()
        TINT[who] = {k: tuple(int(x) for x in v.split(",")) for k, v in
                     __import__("re").findall(r"(\w+) = \{ ([\d, ]+) \}", line)}


def plain_paint(name, skin):
    """the body in the outfit's own colours (NpcRig.plainOutfit): hands and head keep the skin"""
    t = TINT.get(name, {})
    out = {}
    for b in clothed.BLOCKS:
        short = b.replace("Left", "").replace("Right", "")
        out[b] = t.get(short, skin) if short not in ("Hand",) else skin
    return out


def person(name, joints, at, yaw, plant=True, plain=False):
    r = PEOPLE[name]
    if plain:
        obs = clothed.figure((0.0, 0.0, 0.0), 0, tuple(r["skin"]), tuple(r["hair"]), face=r["face"],
                             outfit=(None, None), paint=plain_paint(name, tuple(r["skin"])))
    else:
        obs = clothed.figure((0.0, 0.0, 0.0), 0, tuple(r["skin"]), tuple(r["hair"]), face=r["face"],
                             outfit="people/" + name)
    W = matrices(joints)
    Y = Matrix.Translation(Vector(at)) @ Matrix.Rotation(math.radians(yaw), 4, "Z")
    for ob in obs:
        part = ob.name.split(".")[0]
        ob.matrix_world = Y @ W.get(part, Matrix.Identity(4)) @ ob.matrix_world
    bpy.context.view_layer.update()
    if plant:
        # the game stands the rig on its soles at rest; a pose's bent knee may lift a foot a hair: report it
        low = lowest(obs) - at[2]
        print("%-6s lowest point %.3f studs from the ground it stands on" % (name, low))
    return obs


def street(sidewalk_top=0.0):
    """A Downtown sidewalk (0.8 thick, top 0.7 over the road, as CityLayout) with its kerb, the road, a shop wall."""
    walk = kit.box("Sidewalk", 40, 9, 0.8, at=(0, -1.5, sidewalk_top - 0.4))
    walk.data.materials.append(kit.material("Paving", (176, 172, 164), rough=0.85))
    kerb = kit.box("Kerb", 40, 0.6, 0.8, at=(0, 2.7, sidewalk_top - 0.4))
    kerb.data.materials.append(kit.material("Kerb", (150, 148, 144), rough=0.8))
    road = kit.box("Road", 60, 40, 0.2, at=(0, 23, sidewalk_top - 0.8))
    road.data.materials.append(kit.material("Asphalt", (58, 60, 66), rough=0.9))
    line = kit.box("Line", 60, 0.35, 0.02, at=(0, 14, sidewalk_top - 0.69))
    line.data.materials.append(kit.material("Line", (230, 210, 90), rough=0.6))
    wall = kit.box("Wall", 40, 1.0, 16, at=(0, -6.5, sidewalk_top + 8))
    wall.data.materials.append(kit.material("Brick", (150, 82, 64), rough=0.9))
    for i in range(-3, 4):
        win = kit.box("Win%d" % i, 3.2, 0.3, 4.4, at=(i * 5.6, -5.9, sidewalk_top + 6))
        win.data.materials.append(kit.material("Glass", (60, 90, 120), metal=0.3, rough=0.2))


def shot(path, labels):
    kit.camera((1.5, 24.0, 4.6), (0, 0, 2.4), lens=34)
    kit.render(path)
    spec = path + ".labels.json"
    json.dump(labels, open(spec, "w"))
    subprocess.run(["python3", "-I", os.path.join(ROOT, "anims", "label.py"), path, spec], check=True)
    os.remove(spec)
    print("wrote", path)


if DEX:
    names = ["Dex", "Gus", "Nora", "Tess", "Brick"]
    xs, yaws = [10.0, 5.0, 0.0, -5.0, -10.0], [14, -8, 22, -18, 6]
    labx = [0.17, 0.33, 0.5, 0.67, 0.83]
    for plain, file, note in ((True, "givers_dex_now.png", "plain colours until uploaded"),
                              (False, "givers_dex_uploaded.png", "its own Shirt and Pants")):
        kit.reset()
        kit.studio(res=(1920, 1080), samples=SAMPLES)
        street()
        for i, n in enumerate(names):
            person(n, DATA["street"][i]["joints"], (xs[i], 0.0, 0.0), yaws[i], plant=False, plain=plain)
        shot(os.path.join(OUT, file), [[1920 * labx[i], 1080 * 0.92, n]
                                       for i, n in enumerate(names)])
    sys.exit(0)

XS = [10.0, 5.0, 0.0, -5.0, -10.0]  # the camera looks back along -y: world +x is the image's left
YAWS = [14, -8, 22, -18, 6]
# where each name lands in the frame (for the labels): rough, the camera sits near the middle
LABX = [0.17, 0.33, 0.5, 0.67, 0.83]
RES = (1920, 1080)

# after: the living stand, soles on the paving (SiteKit.settle), each turned a little their own way
kit.reset()
kit.studio(res=RES, samples=SAMPLES)
street()
for i, s in enumerate(DATA["street"]):
    person(s["name"], s["joints"], (XS[i], 0.0, 0.0), YAWS[i])
shot(os.path.join(OUT, "givers_after.png"),
     [[RES[0] * LABX[i], RES[1] * 0.92, "%s: %s" % (s["name"], s["stance"])] for i, s in enumerate(DATA["street"])])

# before: the bind pose, the side quest plan height (sidewalk top 0.9 over the ground, givers at 0.5: 0.4 into the
# paving), one on the road (0.2: 0.3 in the air) and a mission talk person (a point 3 over the floor, 1.5 down)
kit.reset()
kit.studio(res=RES, samples=SAMPLES)
street()
before = [(10.0, -0.4, "sunk 0.4"), (5.0, -0.4, "sunk 0.4"), (0.0, -0.4, "sunk 0.4"), (-5.0, -0.4, "sunk 0.4"),
          (-10.0, 1.5, "1.5 in the air")]
for i, s in enumerate(DATA["street"]):
    x, z, _ = before[i]
    person(s["name"], {}, (x, 0.0, z), 0, plant=False)
shot(os.path.join(OUT, "givers_before.png"),
     [[RES[0] * LABX[i], RES[1] * 0.92, "%s: %s" % (s["name"], before[i][2])] for i, s in enumerate(DATA["street"])])

# the four stances over time (rows), street level, in Gus's outfit
kit.reset()
cols, dx, dz = 4, 4.6, 7.4
rows = len(DATA["sheet"]) // cols
res = (1600, int(1600 * (rows * dz + 1.0) / (cols * dx)))
kit.studio(res=res, samples=SAMPLES)
labels = []
for i, c in enumerate(DATA["sheet"]):
    col, row = i % cols, i // cols
    x = ((cols - 1) / 2 - col) * dx
    z = ((rows - 1) / 2 - row) * dz - 3.0
    person("Gus", c["joints"], (x, 0.0, z), 0, plant=False)
    disc = kit.cyl("g%d" % i, 1.9, 1.9, 0.1, at=(x, 0, z - 0.05), segs=24)
    disc.data.materials.append(kit.material("ground", (150, 148, 144), rough=0.8))
    ppu = res[0] / (cols * dx)
    labels.append([res[0] / 2 + (col - (cols - 1) / 2) * dx * ppu, res[1] / 2 - (z - 0.9) * ppu, c["label"]])
cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam"))
cam.data.type = "ORTHO"
cam.data.ortho_scale = cols * dx
cam.data.sensor_fit = "HORIZONTAL"
bpy.context.scene.collection.objects.link(cam)
cam.location = (0, 60, 0)
cam.rotation_euler = (math.radians(90), 0, math.radians(180))
bpy.context.scene.camera = cam
path = os.path.join(OUT, "givers_stances.png")
kit.render(path)
spec = path + ".labels.json"
json.dump(labels, open(spec, "w"))
subprocess.run(["python3", "-I", os.path.join(ROOT, "anims", "label.py"), path, spec], check=True)
os.remove(spec)
print("wrote", path)
