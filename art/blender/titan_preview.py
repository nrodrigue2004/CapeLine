# titan_preview.py: before and after pictures of the giant robot as the game draws it (2026-12-25): the uploaded Rustjaw
# meshes in their old paint, and the shipped look over them (Config.TitanLook: darkened, hunched, dressed with parts), standing,
# crawling with its core open, and beside a hero and a street.
# Run: lune run art/blender/titan_rows.luau > /tmp/titan_rows.json   (the rows and poses as JSON)
#      python art/blender/titan_preview.py /tmp/titan_rows.json <out folder>
# Draw only: reads bosses.py's builder with --quick (flat palette colours), writes PNGs, exports nothing.
import json
import math
import os
import runpy
import sys

ROWS, OUT = sys.argv[1], sys.argv[2]
os.makedirs(OUT, exist_ok=True)
data = json.load(open(ROWS))
here = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, here)
extra = sys.argv[3:]
sys.argv = ["bosses.py", "--only", "RustjawPrime", "--quick"] + extra
ns = runpy.run_path(os.path.join(here, "bosses.py"))
import bpy  # noqa: E402
import kit  # noqa: E402
from mathutils import Matrix, Vector  # noqa: E402

bb = ns["BOSSES"]["RustjawPrime"]
lin = ns["lin"]
T = Matrix(((1, 0, 0), (0, 0, -1), (0, 1, 0)))  # Roblox (x, up, z) to Blender (x, front, up)
T4 = T.to_4x4()
SHOWN = []


def keep(o):
    SHOWN.append(o)
    return o


def clear():
    for o in SHOWN:
        bpy.data.objects.remove(o, do_unlink=True)
    SHOWN.clear()


def emit(rgb, strength):
    m = bpy.data.materials.new("emit")
    m.use_nodes = True
    nt = m.node_tree
    for n in list(nt.nodes):
        if n.type == "BSDF_PRINCIPLED":
            nt.nodes.remove(n)
    em = nt.nodes.new("ShaderNodeEmission")
    em.inputs["Color"].default_value = (lin(rgb[0]), lin(rgb[1]), lin(rgb[2]), 1)
    em.inputs["Strength"].default_value = strength
    nt.links.new(em.outputs["Emission"], nt.nodes["Material Output"].inputs["Surface"])
    return m


def rust_mat(rgb, metal=0.5, rough=0.85):
    """Roblox's CorrodedMetal, near enough: the colour broken up by noise, rough"""
    m = kit.material("r%d_%d_%d" % tuple(rgb), tuple(rgb), metal=metal, rough=rough)
    nt = m.node_tree
    p = nt.nodes["Principled BSDF"]
    tc = nt.nodes.new("ShaderNodeTexCoord")
    nz = nt.nodes.new("ShaderNodeTexNoise")
    nz.inputs["Scale"].default_value = 0.35
    nz.inputs["Detail"].default_value = 8
    mix = nt.nodes.new("ShaderNodeMixRGB")
    c = [lin(v) for v in rgb]
    mix.inputs[1].default_value = (c[0] * 0.45, c[1] * 0.42, c[2] * 0.42, 1)
    mix.inputs[2].default_value = (min(1, c[0] * 1.6), c[1] * 1.3, c[2] * 1.15, 1)
    nt.links.new(tc.outputs["Object"], nz.inputs["Vector"])
    nt.links.new(nz.outputs["Fac"], mix.inputs[0])
    nt.links.new(mix.outputs[0], p.inputs["Base Color"])
    return m


def rot(r):
    rx, ry, rz = (math.radians(a) for a in r)
    return Matrix.Rotation(rx, 3, "X") @ Matrix.Rotation(ry, 3, "Y") @ Matrix.Rotation(rz, 3, "Z")


def seg_frames(pose):
    """Each rig segment's transform in Roblox axes for a pose { seg: [rx, ry, rz, px, py, pz] }"""
    out = {"Root": Matrix.Identity(4)}
    r = pose.get("Root")
    if r:
        out["Root"] = Matrix.Translation(Vector(r[3:6])) @ rot(r[:3]).to_4x4()
    for s in data["rig"]:
        v = pose.get(s["name"])
        m = Matrix.Identity(4)
        if v:
            p = Vector(s["pivot"])
            m = Matrix.Translation(p + Vector(v[3:6])) @ rot(v[:3]).to_4x4() @ Matrix.Translation(-p)
        out[s["name"]] = out[s["parent"]] @ m
    return out


def place(at, yaw, scale, phase, look, pose, gone=()):
    base = Matrix.Translation(Vector(at)) @ Matrix.Rotation(math.radians(yaw), 4, "Z") @ Matrix.Scale(scale, 4)
    fr = seg_frames(pose)
    glows = look["glow"] if look else bb.glow
    lit = {"glow": emit(glows[phase - 1], 5 if look else 5), "weak": emit((255, 190, 70) if look else (255, 214, 90), 4),
           "objectiveGlow": emit((255, 70, 60), 5)}
    tint = look["tint"] if look else None
    tinted = {}

    def dark(m):
        if m.name not in tinted:
            n = m.copy()
            p = n.node_tree.nodes["Principled BSDF"]
            c = p.inputs["Base Color"].default_value
            p.inputs["Base Color"].default_value = tuple(c[k] * lin(tint[k]) for k in range(3)) + (1,)
            p.inputs["Roughness"].default_value = 0.75
            tinted[m.name] = n
        return tinted[m.name]

    hidden = set()
    if look:
        for part in gone:
            hidden.update(look.get("gone", {}).get(part, []))
    hidden.update(n for n, part in getattr(bb, "part_of", {}).items() if part in gone)
    objs = data["objectives"]
    for name, ob in bb.pieces.items():
        role = bb.roles[name]
        if (role == "shed2" and phase >= 2) or (role == "shed3" and phase >= 3) or name in hidden:
            continue
        spots = [Matrix.Identity(4)]
        seg = bb.segs.get(name, "Body")
        if role in ("objective", "objectiveGlow"):
            seg = "Body"
            spots = [Matrix.Translation(Vector(o["at"])) for o in objs if o["id"].startswith("launcher") and o["id"] not in gone]
        for s in spots:
            cp = ob.copy()
            cp.data = ob.data.copy()
            bpy.context.scene.collection.objects.link(cp)
            cp.hide_render = False
            cp.matrix_world = base @ T4 @ fr[seg] @ s @ T4.inverted()
            if role in lit:
                cp.data.materials.clear()
                cp.data.materials.append(lit[role])
            elif tint:
                for i, m in enumerate(cp.data.materials):
                    cp.data.materials[i] = dark(m)
            keep(cp)
    for r in (look["parts"] if look else []):
        if r.get("part") in gone:
            continue
        sx, sy, sz = r["size"]
        if r["shape"] == "Ball":
            ob = kit.sphere("p", sx / 2, segs=20, rings=12)
        elif r["shape"] == "Cylinder":
            ob = kit.cyl("p", sy / 2, sy / 2, sx, segs=24, axis="X")
        elif r["shape"] == "Wedge":
            me = bpy.data.meshes.new("w")
            x, y, z = sx / 2, sy / 2, sz / 2  # Roblox's wedge: full height at the back (+z), none at the front
            v = [(-x, -y, -z), (x, -y, -z), (-x, -y, z), (x, -y, z), (-x, y, z), (x, y, z)]
            me.from_pydata(v, [], [(0, 1, 3, 2), (2, 3, 5, 4), (0, 4, 5, 1), (0, 2, 4), (1, 5, 3)])
            ob = bpy.data.objects.new("w", me)
            bpy.context.scene.collection.objects.link(ob)
        else:
            ob = kit.box("p", sx, sy, sz)
        # built in Roblox's local axes: put each vertex where the game would
        ob.matrix_world = base @ T4 @ fr[r["seg"]] @ Matrix.Translation(Vector(r["at"])) @ rot(r["rot"]).to_4x4()
        ob.data.materials.clear()
        ob.data.materials.append(lit["glow"] if r.get("role") == "glow" else rust_mat(r["color"]))
        keep(ob)
    return base


def hero(at):
    m, sk = kit.material("hero", (60, 120, 220), rough=0.5), kit.material("skin", (240, 190, 150), rough=0.5)
    for size, c, mat in (((2, 1, 2.0), (0, 0, 3.0), m), ((1.2, 1.2, 1.2), (0, 0, 4.6), sk), ((0.95, 1, 2.0), (-0.5, 0, 1.0), m),
                         ((0.95, 1, 2.0), (0.5, 0, 1.0), m), ((1, 1, 2), (-1.5, 0, 3.0), sk), ((1, 1, 2), (1.5, 0, 3.0), sk)):
        o = keep(kit.box("hero", *size, at=tuple(Vector(at) + Vector(c))))
        o.data.materials.append(mat)


def street():
    f = keep(kit.cyl("floor", 900, 900, 0.4, at=(0, 0, -0.2), segs=64))
    f.data.materials.append(kit.material("floor", (52, 54, 58), rough=0.9))
    for k, (x, y, w, d, h) in enumerate(((-150, -70, 60, 60, 150), (-150, 10, 60, 60, 90), (150, -80, 60, 70, 180), (150, 10, 60, 60, 70),
                                         (-80, -190, 70, 60, 220), (70, -200, 70, 60, 130))):
        b = keep(kit.box("b", w, d, h, at=(x, y, h / 2)))
        b.data.materials.append(kit.material("b%d" % (k % 3), ((92, 88, 86), (104, 90, 78), (74, 80, 90))[k % 3], rough=0.9))


for o in bb.pieces.values():
    o.hide_render = True
kit.studio(res=(1500, 1000), samples=40)
NEW = "4" in extra  # python titan_preview.py <rows> <out> --set 4: the redesigned meshes as they are, no dressing
look = None if NEW else data["look"]
NAME = "robot_new" if NEW else "robot"
G = data["grow"]


def shot(name, setup, cam, target, lens=32):
    setup()
    keep(kit.camera(cam, target, lens))
    kit.render(os.path.join(OUT, name + ".png"))
    clear()


def scene(phase, pose, lk, scale, yaw=-28, gone=()):
    def go():
        street()
        place((0, 0, 0), yaw, scale, phase, lk, pose, gone)
        hero((22, 62, 0))
    return go


ONLYS = os.environ.get("SHOTS", "before,after,after_back,torn,crawl").split(",")
if "before" in ONLYS:
    shot(NAME + "_before", scene(1, {}, None, 1), (30, 270, 60), (0, 0, 78), 30)
if "after" in ONLYS:
    shot(NAME + "_after", scene(1, data["poses"]["hunch"], look, G), (30, 270, 60), (0, 0, 78), 30)
if "after_back" in ONLYS:
    shot(NAME + "_after_back", scene(2, data["poses"]["hunch"], look, G, 150), (30, 270, 60), (0, 0, 78), 30)
if "torn" in ONLYS:
    shot(NAME + "_torn", scene(2, data["poses"]["beam"], look, G, -20, ("chestPlate", "launcherL")), (30, 270, 60), (0, 0, 78), 30)
if "crawl" in ONLYS:
    shot(NAME + "_crawl", scene(3, data["poses"]["crawl"], look, G, -35, ("chestPlate", "armCannon", "launcherL")), (30, 230, 46), (0, 0, 34), 30)
