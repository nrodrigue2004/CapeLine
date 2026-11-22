# coldopen.py: the cold open as a pre-rendered film (EL 824, 2026-11-22: nate picked "Pre-rendered video" for the
# cold open). Every frame is the game's own film: the camera, the actors' paths and poses come from
# art/intro/film.luau (Shared.IntroFilm and Shared.HeroAnim on the test seed's real buildings), rendered at night:
# the city's towers with lit windows, a wet street with lamps and lane marks, Lodestar in his own look (the cast's
# person: clothes, cape, catalog face and hair, by nate's rule) posed per frame from the game's clips with a gold
# streak and light, the Crane Troopers in their uniforms with catalog hair and jets, and the moment's effects:
# energy bolts, the two smashes (concrete, glass, dust, flash, the holes left behind), the trooper's fireball, the
# landing's shock ring, crater and dust. Motion blur, Cycles, denoised. The sound words and the CAPELINE title are
# drawn after by art/intro/coldopen_post.py (screen spots written here to build/coldopen/words.json).
# Run: lune run art/intro/film.luau && $HOME/tools/bpyenv/bin/python art/blender/coldopen.py [--frames 24,130]
#      [--samples N] [--res 960x540] [--redo]   -> build/coldopen/frames/f_0000.png ...
import json
import math
import os
import random
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ART = os.path.dirname(HERE)
REPO = os.path.dirname(ART)
ARGV = list(sys.argv)


def arg(name, default=None):
    return ARGV[ARGV.index(name) + 1] if name in ARGV else default


sys.argv = [sys.argv[0], "portraits"]  # panels.py reads its args at import; its main() is guarded
sys.path.insert(0, HERE)
import panels as PN  # noqa: E402
import kit  # noqa: E402
import bpy  # noqa: E402
from mathutils import Matrix, Vector, Quaternion  # noqa: E402

C = PN.C
sys.argv = ARGV
ONLY = [int(x) for x in arg("--frames", "").split(",") if x.strip()] if "--frames" in ARGV else None
SAMPLES = int(arg("--samples", "16"))
RES = [int(x) for x in arg("--res", "960x540").split("x")]
REDO = "--redo" in ARGV
DATA = json.load(open(os.path.join(ART, "export", "intro", "film.json")))
OUT = os.path.join(REPO, "build", "coldopen")
FRAMES = os.path.join(OUT, "frames")
FPS = DATA["fps"]
GY = DATA["ground"]
RIG = json.load(open(os.path.join(ART, "thumbs", "pieces.json")))["rig"]
P3 = Matrix(((1, 0, 0), (0, 0, -1), (0, 1, 0)))  # Roblox (x right, y up, z back) to Blender
P4 = P3.to_4x4()
rnd = random.Random(824)


def rb(p):
    return Vector((p[0], -p[2], p[1]))


def rgb_lin(c):
    return tuple(C.lin(v) for v in c) if hasattr(C, "lin") else tuple((v / 255) ** 2.2 for v in c)


# ------------------------------------------------------------------ scene
kit.reset()
C._mats.clear()
s = bpy.context.scene
s.render.engine = "CYCLES"
s.cycles.device = "CPU"
s.cycles.samples = SAMPLES
s.cycles.use_denoising = True
s.cycles.max_bounces = 4
s.cycles.diffuse_bounces = 2
s.cycles.glossy_bounces = 2
s.cycles.transmission_bounces = 2
s.cycles.light_sampling_threshold = 0.02
s.render.resolution_x, s.render.resolution_y = RES
s.render.resolution_percentage = 100
s.render.fps = FPS
s.render.use_motion_blur = True
s.render.motion_blur_shutter = 0.45
s.render.use_persistent_data = True
s.render.film_transparent = False
try:
    s.view_settings.view_transform = "AgX"
    s.view_settings.look = "AgX - Punchy"
except TypeError:
    s.view_settings.view_transform = "Filmic"
s.view_settings.exposure = 0.2
s.frame_start = 0
s.frame_end = len(DATA["frames"]) - 1

M = {}


def mat(name, c, rough=0.6, emit=0.0, metal=0.0, alpha=1.0, ecol=None):
    if name in M:
        return M[name]
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    p = m.node_tree.nodes["Principled BSDF"]
    p.inputs["Base Color"].default_value = (*rgb_lin(c), 1)
    p.inputs["Roughness"].default_value = rough
    p.inputs["Metallic"].default_value = metal
    if emit:
        p.inputs["Emission Color"].default_value = (*rgb_lin(ecol or c), 1)
        p.inputs["Emission Strength"].default_value = emit
    if alpha < 1:
        p.inputs["Alpha"].default_value = alpha
    M[name] = m
    return m


def own_mat(base, c, rough=0.6, emit=0.0, alpha=1.0):
    """A material of its own (its strength and alpha are keyframed per object)."""
    return mat("%s_%d" % (base, len(M)), c, rough, emit, alpha=alpha)


def principled(m):
    return m.node_tree.nodes["Principled BSDF"]


def window_mat(name, wall, lit_share):
    """A tower face at night: floors of windows (a brick grid in each face's own plane, u = x + y and v = z in
    object space, so all four sides line up), some lit warm, the rest dark glass, the frames the wall colour."""
    if name in M:
        return M[name]
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    p = nt.nodes["Principled BSDF"]
    tc = nt.nodes.new("ShaderNodeTexCoord")
    sep = nt.nodes.new("ShaderNodeSeparateXYZ")
    add = nt.nodes.new("ShaderNodeMath")
    add.operation = "ADD"
    comb = nt.nodes.new("ShaderNodeCombineXYZ")
    nt.links.new(tc.outputs["Object"], sep.inputs[0])
    nt.links.new(sep.outputs["X"], add.inputs[0])
    nt.links.new(sep.outputs["Y"], add.inputs[1])
    nt.links.new(add.outputs[0], comb.inputs["X"])
    nt.links.new(sep.outputs["Z"], comb.inputs["Y"])
    br = nt.nodes.new("ShaderNodeTexBrick")
    br.offset = 0.0
    br.squash = 1.0
    br.inputs["Scale"].default_value = 0.075
    br.inputs["Mortar Size"].default_value = 0.09
    br.inputs["Mortar Smooth"].default_value = 0.0
    br.inputs["Brick Width"].default_value = 0.42
    br.inputs["Row Height"].default_value = 0.58
    br.inputs["Bias"].default_value = 0.0
    br.inputs["Color1"].default_value = (1, 1, 1, 1)
    br.inputs["Color2"].default_value = (0, 0, 0, 1)
    br.inputs["Mortar"].default_value = (0, 0, 0, 1)
    nt.links.new(comb.outputs[0], br.inputs["Vector"])
    ramp = nt.nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.interpolation = "CONSTANT"
    ramp.color_ramp.elements[1].position = 1 - lit_share
    nt.links.new(br.outputs["Color"], ramp.inputs["Fac"])
    glass = nt.nodes.new("ShaderNodeMix")
    glass.data_type = "RGBA"
    glass.inputs["A"].default_value = (0.02, 0.03, 0.05, 1)
    glass.inputs["B"].default_value = (*rgb_lin(wall), 1)
    nt.links.new(br.outputs["Fac"], glass.inputs["Factor"])
    nt.links.new(glass.outputs["Result"], p.inputs["Base Color"])
    rough = nt.nodes.new("ShaderNodeMath")
    rough.operation = "MULTIPLY_ADD"
    rough.inputs[1].default_value = 0.7
    rough.inputs[2].default_value = 0.12
    nt.links.new(br.outputs["Fac"], rough.inputs[0])
    nt.links.new(rough.outputs[0], p.inputs["Roughness"])
    # lit = the ramp's white, never on a frame
    lit = nt.nodes.new("ShaderNodeMath")
    lit.operation = "MULTIPLY"
    inv = nt.nodes.new("ShaderNodeMath")
    inv.operation = "SUBTRACT"
    inv.inputs[0].default_value = 1.0
    nt.links.new(br.outputs["Fac"], inv.inputs[1])
    nt.links.new(ramp.outputs["Color"], lit.inputs[0])
    nt.links.new(inv.outputs[0], lit.inputs[1])
    tint = nt.nodes.new("ShaderNodeMix")
    tint.data_type = "RGBA"
    tint.inputs["A"].default_value = (1.0, 0.5, 0.18, 1)
    tint.inputs["B"].default_value = (0.55, 0.7, 1.0, 1)
    noise = nt.nodes.new("ShaderNodeTexWhiteNoise")
    noise.noise_dimensions = "3D"
    nt.links.new(br.outputs["Color"], noise.inputs["Vector"])
    nt.links.new(noise.outputs["Value"], tint.inputs["Factor"])
    nt.links.new(tint.outputs["Result"], p.inputs["Emission Color"])
    st = nt.nodes.new("ShaderNodeMath")
    st.operation = "MULTIPLY"
    st.inputs[1].default_value = 1.4
    nt.links.new(lit.outputs[0], st.inputs[0])
    nt.links.new(st.outputs[0], p.inputs["Emission Strength"])
    M[name] = m
    return m


def box(name, size, at, material, yaw=0.0):
    """size and at in Roblox axes (x, up, back)."""
    ob = kit.box(name, size[0], size[2], size[1])
    ob.location = rb(at)
    ob.rotation_euler = (0, 0, yaw)
    ob.data.materials.append(material)
    return ob


# the night sky: a gradient from the city's glow at the horizon to deep blue, a few stars
world = bpy.data.worlds.new("Night")
world.use_nodes = True
wn = world.node_tree
bg = wn.nodes["Background"]
tc = wn.nodes.new("ShaderNodeTexCoord")
sep = wn.nodes.new("ShaderNodeSeparateXYZ")
wn.links.new(tc.outputs["Generated"], sep.inputs[0])
ramp = wn.nodes.new("ShaderNodeValToRGB")
ramp.color_ramp.elements[0].position = 0.0
ramp.color_ramp.elements[0].color = (0.10, 0.06, 0.12, 1)
ramp.color_ramp.elements[1].position = 0.45
ramp.color_ramp.elements[1].color = (0.006, 0.012, 0.04, 1)
wn.links.new(sep.outputs["Z"], ramp.inputs["Fac"])
vor = wn.nodes.new("ShaderNodeTexVoronoi")
vor.inputs["Scale"].default_value = 160
wn.links.new(tc.outputs["Generated"], vor.inputs["Vector"])
star = wn.nodes.new("ShaderNodeMath")
star.operation = "LESS_THAN"
star.inputs[1].default_value = 0.035
wn.links.new(vor.outputs["Distance"], star.inputs[0])
mix = wn.nodes.new("ShaderNodeMix")
mix.data_type = "RGBA"
mix.inputs["B"].default_value = (0.6, 0.65, 0.8, 1)
wn.links.new(star.outputs[0], mix.inputs["Factor"])
wn.links.new(ramp.outputs["Color"], mix.inputs["A"])
wn.links.new(mix.outputs["Result"], bg.inputs["Color"])
bg.inputs["Strength"].default_value = 1.0
s.world = world
moon = bpy.data.objects.new("Moon", bpy.data.lights.new("Moon", "SUN"))
moon.data.energy = 0.35
moon.data.color = (0.62, 0.72, 1.0)
moon.data.angle = math.radians(1.5)
moon.rotation_euler = (math.radians(50), 0, math.radians(210))
s.collection.objects.link(moon)

# the ground: wet asphalt (soft reflections of the windows), the buildings, their roofs
tower = DATA["tower"]
r = Vector(DATA["r"])
f = Vector(DATA["f"])
S = Vector(DATA["street"])
ground = box("Ground", (5000, 1, 5000), (tower[0], GY - 0.5, tower[1]), mat("asphalt", (34, 36, 42), 0.32))
WALLS = [(92, 88, 86), (70, 76, 88), (100, 84, 70), (60, 64, 76), (84, 78, 96)]
for i, (x, z, sx, sz, top, base, is_tower) in enumerate(DATA["buildings"]):
    h = top - base
    wall = WALLS[i % len(WALLS)]
    lit = 0.14 + (i * 37 % 5) * 0.04
    if is_tower:
        wall, lit = (118, 114, 110), 0.3
    box("B%d" % i, (sx, h, sz), (x, base + h / 2, z), window_mat("win%d_%d" % (i % len(WALLS), is_tower), wall, lit))
    box("Roof%d" % i, (sx + 0.8, 1.4, sz + 0.8), (x, top + 0.7, z), mat("roof", (52, 54, 62), 0.8))
    if sx * sz > 900 and (i % 3 == 0 or is_tower):
        # a red air-warning light on the taller roofs
        box("Beacon%d" % i, (0.8, 0.8, 0.8), (x, top + 2.0, z), mat("beacon", (255, 40, 40), 0.4, 25.0))

# the street: sidewalks, lane marks and lamps along it (the street runs along r in front of the tower's face)
C0 = Vector((tower[0], GY, tower[1]))
hf = (tower[2] if abs(f.x) > 0.5 else tower[3]) / 2
half = max(14.0, (C0 - S).dot(f) - hf - 1.0)
side_mat = mat("sidewalk", (88, 88, 92), 0.7)
curb = 9.0
for side in (-1, 1):
    mid = S + f * side * (half - curb / 2) + r * -150
    box("Walk%d" % side, (curb if abs(f.x) > 0.5 else 760, 0.6, 760 if abs(f.x) > 0.5 else curb),
        (mid.x, GY + 0.3, mid.z), side_mat)
for k in range(-36, 8):
    at = S + r * (k * 12)
    box("Lane", (0.6 if abs(r.z) > 0.5 else 5, 0.08, 5 if abs(r.z) > 0.5 else 0.6), (at.x, GY + 0.04, at.z),
        mat("lane", (230, 210, 120), 0.5, 0.4))
LAMP = mat("lamp", (255, 214, 150), 0.3, 30.0)
POLE = mat("pole", (40, 42, 48), 0.4, metal=0.7)
for k in range(-10, 3):
    for side in (-1, 1):
        at = S + f * side * (half - 1.5) + r * (k * 42 + (21 if side > 0 else 0))
        box("Pole", (0.5, 16, 0.5), (at.x, GY + 8, at.z), POLE)
        arm = at - f * side * 2.2
        box("Arm", (0.4 if abs(f.x) < 0.5 else 4.4, 0.4, 4.4 if abs(f.x) < 0.5 else 0.4),
            ((at.x + arm.x) / 2, GY + 16, (at.z + arm.z) / 2), POLE)
        box("Head", (1.6, 0.5, 1.6), (arm.x, GY + 15.7, arm.z), LAMP)
        L = bpy.data.objects.new("LampLight", bpy.data.lights.new("LampLight", "POINT"))
        L.data.energy = 9000
        L.data.color = (1.0, 0.78, 0.5)
        L.data.shadow_soft_size = 1.2
        L.location = rb((arm.x, GY + 15, arm.z))
        s.collection.objects.link(L)

# ------------------------------------------------------------------ the cast
REC = {}
_rest = {}
_orig_rig, _orig_apply = C.rig, C._apply


def _rest_rig(root, bends):
    out = {n: m.copy() for n, m in _orig_rig(root, {}).items()}
    _rest["M"] = out
    return out


def _rec_apply(ob, m):
    part = next((k for k, v in _rest["M"].items() if v is m), None)
    REC[ob.name] = part
    return _orig_apply(ob, m)


C.rig, C._apply = _rest_rig, _rec_apply


def build(key, row):
    """One cast member at rest in the body's own frame (feet at 0): [(object, part, rest matrix)]."""
    REC.clear()
    coll = C.collection("People")
    _, obs = PN.person(row, root=C.root_matrix((0, 0, C.CENTRE.z)), coll=coll)
    out = []
    for ob in obs:
        ob.rotation_mode = "QUATERNION"
        out.append((ob, REC.get(ob.name) or "UpperTorso", ob.matrix_world.copy()))
    return out


def jets(rest, eye=(120, 200, 255)):
    """The trooper's back jets and their flames (Config.NpcLooks SparkDrone: jets), on the UpperTorso."""
    coll = C.collection("People")
    for sx in (-0.42, 0.42):
        j = kit.cyl("Jet", 0.26, 0.3, 1.1, at=(sx, -0.75, 3.35), segs=14)
        j.data.materials.append(mat("jetcase", (60, 64, 74), 0.35, metal=0.8))
        fl = kit.cyl("Flame", 0.24, 0.02, 1.6, at=(sx, -0.75, 2.0), segs=12)
        fl.data.materials.append(mat("flame", (120, 200, 255), 0.2, 14.0))
        for o in (j, fl):
            C.put(o, coll)
            o.rotation_mode = "QUATERNION"
            rest.append((o, "UpperTorso", o.matrix_world.copy()))
    return rest


CAST = {}
CAST["hero"] = build("hero", PN.PEOPLE["lodestar"])
TROOP_FACES = [83017053, 20418518, 7074712]
TROOP_HAIR = [376548738, 376524487, 376548738]
TROOP_SKIN = [(224, 172, 130), (141, 95, 64), (240, 190, 150)]
for n in (1, 2, 3):
    row = {"key": "drone%d" % n, "clothes": "uniforms/SparkDrone_Grunt", "skin": TROOP_SKIN[n - 1],
           "face": {"image": TROOP_FACES[n - 1]}, "hair": {"asset": TROOP_HAIR[n - 1]}, "extras": []}
    if not os.path.isfile(PN.face_path(row)):
        row["face"] = PN.PEOPLE["lodestar"]["face"]
    CAST["drone%d" % n] = jets(build(row["key"], row))
C.rig, C._apply = _orig_rig, _orig_apply
C.outlines(["People"], 1.6)


def pose(joints):
    """Each part's matrix in the body's own frame, as HeroAnimator writes the Motor6D Transforms."""
    g = RIG["ground"]
    W = {"HumanoidRootPart": Matrix.Identity(4)}
    for j in RIG["joints"]:
        a = joints.get(j["name"])
        R = Matrix.Identity(4)
        if a:
            x, y, z = (math.radians(v) for v in a[:3])
            Rr = Matrix.Rotation(x, 3, "X") @ Matrix.Rotation(y, 3, "Y") @ Matrix.Rotation(z, 3, "Z")
            R = (P3 @ Rr @ P3.transposed()).to_4x4()
            if len(a) > 3 and a[3]:
                R = Matrix.Translation(Vector((0, 0, a[3]))) @ R
        px, py, pz = j["pivot"]
        pv = Vector((px, -pz, py + g))
        W[j["part1"]] = W[j["part0"]] @ Matrix.Translation(pv) @ R @ Matrix.Translation(-pv)
    return W


def place(p, yaw, clip):
    """The actor's feet frame in Blender (Fx.IntroFilm: CFrame.new(p) * Angles(0, yaw, 0), fliers pitched 78)."""
    cf = Matrix.Translation(Vector(p)) @ Matrix.Rotation(yaw, 4, "Y")
    if clip == "fly":
        cf = cf @ Matrix.Translation((0, 3, 0)) @ Matrix.Rotation(math.radians(-78), 4, "X") @ \
            Matrix.Translation((0, -3, 0))
    return P4 @ cf @ P4.transposed()


# ------------------------------------------------------------------ keyframing helpers
ANIM = []  # (object, fn(frame) -> matrix or None)
LAST_Q = {}


def key_obj(ob, i, m):
    if m is None:
        if not ob.hide_render or i == 0:
            ob.hide_render = True
            ob.keyframe_insert("hide_render", frame=i)
        return
    if ob.hide_render or i == 0:
        ob.hide_render = False
        ob.keyframe_insert("hide_render", frame=i)
    loc, q, sc = m.decompose()
    last = LAST_Q.get(ob.name)
    if last is not None and last.dot(q) < 0:
        q = -q
    LAST_Q[ob.name] = q
    ob.rotation_mode = "QUATERNION"
    ob.location, ob.rotation_quaternion, ob.scale = loc, q, sc
    ob.keyframe_insert("location", frame=i)
    ob.keyframe_insert("rotation_quaternion", frame=i)
    ob.keyframe_insert("scale", frame=i)


def key_val(sock, i, v):
    sock.default_value = v
    sock.keyframe_insert("default_value", frame=i)


def along(a, b, radius):
    """A matrix that stretches a unit cylinder (z from -0.5 to 0.5) from a to b (Blender points)."""
    d = b - a
    L = max(d.length, 1e-3)
    q = Vector((0, 0, 1)).rotation_difference(d / L)
    return Matrix.Translation((a + b) / 2) @ q.to_matrix().to_4x4() @ Matrix.Diagonal((radius, radius, L, 1))


def unit_cyl(name, m):
    ob = kit.cyl(name, 1.0, 1.0, 1.0, segs=12)
    ob.data.materials.append(m)
    return ob


def unit_sphere(name, m, segs=16):
    ob = kit.sphere(name, 1.0, segs=segs, rings=max(6, segs // 2))
    ob.data.materials.append(m)
    return ob


def point_light(name, c, size=1.0):
    L = bpy.data.objects.new(name, bpy.data.lights.new(name, "POINT"))
    L.data.color = c
    L.data.shadow_soft_size = size
    L.data.energy = 0
    s.collection.objects.link(L)
    return L


def frames_t():
    return [(fr["i"], fr["t"]) for fr in DATA["frames"]]


def actor_track(aid):
    """t -> (p, yaw, clip, joints) from the frames (None when it does not show)."""
    out = {}
    for fr in DATA["frames"]:
        for a in fr["actors"]:
            if a["id"] == aid:
                out[fr["i"]] = a
    return out


TRACKS = {aid: actor_track(aid) for aid in CAST}
EV = DATA["events"]
BOOM = next((e for e in EV if e["kind"] == "boom"), None)


def actor_pos(aid, i):
    a = TRACKS.get(aid, {}).get(i)
    return rb(a["p"]) if a else None


# ------------------------------------------------------------------ the cast's keys, the hero's streak and light
STREAK = unit_cyl("Streak", mat("streak", (255, 205, 80), 0.3, 18.0))
HALO = unit_cyl("Halo", mat("halo", (255, 190, 70), 0.3, 3.0, alpha=0.25))
C.put(STREAK, C.collection("Fx"))
C.put(HALO, C.collection("Fx"))
GOLD = point_light("HeroLight", (1.0, 0.8, 0.4), 1.5)

for i, t in frames_t():
    for aid, parts in CAST.items():
        a = TRACKS[aid].get(i)
        dead = aid == "drone3" and BOOM and t >= BOOM["t"]
        if not a or dead:
            for ob, _, _ in parts:
                key_obj(ob, i, None)
            continue
        base = place(a["p"], a["yaw"], a["clip"])
        W = pose(a["joints"])
        for ob, part, rest in parts:
            key_obj(ob, i, base @ W.get(part, Matrix.Identity(4)) @ rest)
    h = TRACKS["hero"].get(i)
    hp = TRACKS["hero"].get(i - 1)
    if h and hp and h["clip"] == "fly":
        a, b = rb(hp["p"]), rb(h["p"])
        v = (b - a) * FPS
        sp = v.length
        if sp > 15:
            d = v / sp
            chest = rb(h["p"]) + Vector((0, 0, 1.2)) + d * 1.5
            L = min(70.0, sp * 0.45)
            key_obj(STREAK, i, along(chest - d * L, chest - d * 1.0, 0.45))
            key_obj(HALO, i, along(chest - d * L * 0.7, chest, 1.6))
        else:
            key_obj(STREAK, i, None)
            key_obj(HALO, i, None)
    else:
        key_obj(STREAK, i, None)
        key_obj(HALO, i, None)
    if h:
        GOLD.location = rb(h["p"]) + Vector((0, 0, 3))
        GOLD.keyframe_insert("location", frame=i)
    GOLD.data.energy = 30000 if h else 0
    GOLD.data.keyframe_insert("energy", frame=i)
# the troopers' jets glow faintly on the street and walls
for n in (1, 2, 3):
    J = point_light("JetLight%d" % n, (0.5, 0.75, 1.0), 0.6)
    for i, t in frames_t():
        a = TRACKS["drone%d" % n].get(i)
        dead = n == 3 and BOOM and t >= BOOM["t"]
        if a and not dead:
            J.location = rb(a["p"]) + Vector((0, 0, 1.0))
            J.keyframe_insert("location", frame=i)
        J.data.energy = 4000 if a and not dead else 0
        J.data.keyframe_insert("energy", frame=i)


# ------------------------------------------------------------------ effects
FX = C.collection("Fx")


def anim(ob, fn, coll=FX):
    """fn(t) -> Blender matrix or None, keyed every frame."""
    C.put(ob, coll)
    ANIM.append((ob, fn))
    return ob


def flash(at, t0, peak, c, decay=0.35, size=2.0):
    L = point_light("Flash", c, size)
    L.location = at
    for i, t in frames_t():
        k = t - t0
        L.data.energy = peak * math.exp(-k / decay) if k >= 0 else 0
        L.data.keyframe_insert("energy", frame=i)
    return L


def shot(e):
    """A trooper's red energy bolt from its chest to the mark, then a spark where it lands."""
    src = actor_pos(e["actor"], int(round(e["t"] * FPS)))
    if src is None:
        return
    a = src + Vector((0, 0, 3.6))
    b = rb(e["q"])
    dur = max(0.12, (b - a).length / 260)
    m = mat("bolt", (255, 60, 50), 0.3, 40.0)
    bolt = unit_cyl("Bolt", m)
    glow = unit_cyl("BoltGlow", mat("boltglow", (255, 70, 60), 0.3, 4.0, alpha=0.3))

    def head(t):
        k = (t - e["t"]) / dur
        return None if k < 0 or k > 1 else a.lerp(b, k)

    def core(t):
        p = head(t)
        if p is None:
            return None
        d = (b - a).normalized()
        return along(p - d * 7, p, 0.28)

    def halo(t):
        p = head(t)
        if p is None:
            return None
        d = (b - a).normalized()
        return along(p - d * 5, p, 0.9)

    anim(bolt, core)
    anim(glow, halo)
    L = point_light("BoltLight", (1.0, 0.25, 0.2), 0.5)
    for i, t in frames_t():
        p = head(t)
        if p is not None:
            L.location = p
            L.keyframe_insert("location", frame=i)
        L.data.energy = 6000 if p is not None else 0
        L.data.keyframe_insert("energy", frame=i)
    spark = unit_sphere("Spark", own_mat("spark", (255, 150, 90), 0.3, 30.0), 10)
    t1 = e["t"] + dur

    def burst(t):
        k = (t - t1) / 0.22
        return None if k < 0 or k > 1 else Matrix.Translation(b) @ Matrix.Scale(0.4 + k * 2.6, 4)

    anim(spark, burst)
    for i, t in frames_t():
        k = (t - t1) / 0.22
        key_val(principled(spark.data.materials[0]).inputs["Emission Strength"], i, 30 * max(0, 1 - k) if k >= 0 else 0)
    flash(b, t1, 9000, (1.0, 0.45, 0.3), 0.12, 1.0)


def chunks(at, dirn, t0, n, mats, speed, spread, up, size, glass=False, life=2.6):
    """Ballistic pieces from `at` (Blender) out along dirn, falling under a film's gravity and resting on the
    ground."""
    g = 70.0
    floor = GY + 0.2
    perp1 = dirn.orthogonal().normalized()
    perp2 = dirn.cross(perp1).normalized()
    for j in range(n):
        sz = size * (0.5 + rnd.random())
        shape = (sz * (0.6 + rnd.random() * 0.8), sz * (0.15 if glass else 0.6 + rnd.random() * 0.6),
                 sz * (0.6 + rnd.random() * 0.8))
        ob = kit.box("Chunk", *shape)
        ob.data.materials.append(mats[j % len(mats)])
        v = dirn * speed * (0.5 + rnd.random()) + perp1 * spread * (rnd.random() * 2 - 1) + \
            perp2 * spread * (rnd.random() * 2 - 1) + Vector((0, 0, up * rnd.random()))
        w = Vector((rnd.random() - 0.5, rnd.random() - 0.5, rnd.random() - 0.5)) * 14
        p0 = at + perp1 * (rnd.random() - 0.5) * 6 + perp2 * (rnd.random() - 0.5) * 6

        def fn(t, v=v, w=w, p0=p0):
            k = t - t0
            if k < 0 or k > life:
                return None
            p = p0 + v * k + Vector((0, 0, -0.5 * g * k * k))
            spin = k
            if p.z < floor:
                # resting where it fell: find the landing time
                a, b_, c = -0.5 * g, v.z, p0.z - floor
                disc = b_ * b_ - 4 * a * c
                tl = (-b_ - math.sqrt(max(0, disc))) / (2 * a) if disc >= 0 else k
                tl = max(0.0, min(k, tl))
                p = p0 + v * tl + Vector((0, 0, -0.5 * g * tl * tl))
                p.z = floor
                spin = tl
            rot = Quaternion(w.normalized() if w.length else Vector((0, 0, 1)), w.length * spin)
            return Matrix.Translation(p) @ rot.to_matrix().to_4x4()

        anim(ob, fn)


def puffs(at, dirn, t0, n, c, r0, r1, life, rise=4.0, reach=10.0, alpha=0.55, flat=False):
    """Dust: soft spheres that swell, drift and fade."""
    for j in range(n):
        m = own_mat("dust", c, 1.0, 0.0, alpha)
        ob = unit_sphere("Dust", m, 14)
        ang = rnd.random() * math.tau
        off = Vector((math.cos(ang), math.sin(ang), 0 if flat else rnd.random() - 0.3))
        drift = (dirn * 0.6 + off).normalized() * reach * (0.5 + rnd.random())
        lag = rnd.random() * 0.25
        rr = r1 * (0.6 + rnd.random() * 0.6)

        def fn(t, drift=drift, lag=lag, rr=rr):
            k = (t - t0 - lag) / life
            if k < 0 or k > 1:
                return None
            e = 1 - (1 - k) ** 3
            p = at + drift * e + Vector((0, 0, rise * k))
            rad = r0 + (rr - r0) * e
            return Matrix.Translation(p) @ Matrix.Diagonal((rad, rad, rad * (0.55 if flat else 0.85), 1))

        anim(ob, fn)
        for i, t in frames_t():
            k = (t - t0 - lag) / life
            key_val(principled(m).inputs["Alpha"], i, alpha * (1 - k) ** 1.5 if 0 <= k <= 1 else 0)


def hole(at, normal, t0):
    """The dark breach left in the wall or roof, ragged with broken slabs round its rim."""
    dark = mat("hole", (10, 9, 8), 1.0)
    ember = mat("ember", (255, 120, 40), 0.6, 3.0)
    n = normal.normalized()
    u = n.orthogonal().normalized()
    v = n.cross(u).normalized()
    basis = Matrix((u, v, n)).transposed().to_4x4()
    core = kit.box("Hole", 9.5, 9.0, 3.2)
    core.data.materials.append(dark)
    m0 = Matrix.Translation(at - n * 1.0) @ basis
    anim(core, lambda t: m0 if t >= t0 else None)
    glow = kit.box("HoleGlow", 7.0, 6.0, 0.2)
    glow.data.materials.append(ember)
    mg = Matrix.Translation(at - n * 2.4) @ basis
    anim(glow, lambda t: mg if t >= t0 else None)
    for j in range(14):
        a = j / 14 * math.tau
        sz = 1.4 + rnd.random() * 1.6
        rim = kit.box("Rim", sz, sz * 0.8, 1.2 + rnd.random())
        rim.data.materials.append(mat("rubble", (140, 136, 128), 0.9))
        p = at + (u * math.cos(a) * 5.2 + v * math.sin(a) * 4.9) + n * 0.3
        mr = Matrix.Translation(p) @ basis @ Matrix.Rotation(a + rnd.random(), 4, "Z")
        anim(rim, lambda t, mr=mr: mr if t >= t0 else None)


CONCRETE = [mat("conc1", (150, 146, 138), 0.9), mat("conc2", (118, 114, 108), 0.9), mat("conc3", (176, 170, 160), 0.9)]
GLASS = [mat("glass", (170, 215, 255), 0.05, 1.2, alpha=0.6), mat("glass2", (210, 235, 255), 0.05, 2.0, alpha=0.5)]
METAL = [mat("scrap", (70, 74, 84), 0.4, metal=0.8), mat("scrap2", (40, 70, 140), 0.5, metal=0.4)]

for e in EV:
    k = e["kind"]
    if k == "shot":
        shot(e)
    elif k == "smash":
        at = rb(e["p"])
        d = rb(e["q"]).normalized() if e.get("q") else Vector((0, 0, 1))
        glass = e.get("text") == "glass"
        out = d if glass else -d  # the entry blows back toward the street; the roof bursts upward
        chunks(at, out, e["t"], 34, CONCRETE, 26, 18, 18, 1.6)
        if glass:
            chunks(at, out, e["t"], 26, GLASS, 34, 22, 10, 1.4, glass=True)
        chunks(at, d, e["t"] + 0.05, 14, CONCRETE, 30, 10, 6, 1.1)
        puffs(at, out, e["t"], 12, (150, 140, 130), 1.5, 9.0, 2.2, 5, 14)
        flash(at + out * 3, e["t"], 140000, (1.0, 0.75, 0.45), 0.18, 3.0)
        hole(at, -out if not glass else d, e["t"])
    elif k == "boom" and BOOM:
        i0 = int(round(e["t"] * FPS))
        p = actor_pos(e["actor"], i0) or actor_pos(e["actor"], i0 - 1)
        if p is None:
            continue
        p = p + Vector((0, 0, 3))
        for j, (c, r1, life) in enumerate((((255, 240, 180), 5.5, 0.5), ((255, 150, 50), 8.0, 0.8),
                                           ((230, 80, 30), 10.0, 1.0))):
            m = own_mat("fire", c, 0.5, 30.0, 0.9)
            ob = unit_sphere("Fire", m, 18)
            off = Vector(((j - 1) * 1.5, 0, j * 0.8))

            def fn(t, r1=r1, life=life, off=off):
                q = (t - e["t"]) / life
                if q < 0 or q > 1:
                    return None
                rr = 0.5 + (r1 - 0.5) * (1 - (1 - q) ** 3)
                return Matrix.Translation(p + off + Vector((0, 0, q * 3))) @ Matrix.Scale(rr, 4)

            anim(ob, fn)
            for i, t in frames_t():
                q = (t - e["t"]) / life
                key_val(principled(m).inputs["Emission Strength"], i, 40 * (1 - q) ** 2 if 0 <= q <= 1 else 0)
                key_val(principled(m).inputs["Alpha"], i, 0.95 * (1 - q) if 0 <= q <= 1 else 0)
        puffs(p, Vector((0, 0, 1)), e["t"] + 0.2, 8, (50, 50, 56), 2.0, 8.0, 2.0, 10, 8, 0.7)
        chunks(p, Vector((0, 0, 1)), e["t"], 16, METAL, 10, 26, 22, 0.9)
        flash(p, e["t"], 260000, (1.0, 0.55, 0.25), 0.3, 3.0)
    elif k == "land":
        at = rb(e["p"]) + Vector((0, 0, 0.15))
        ring_m = own_mat("ring", (255, 215, 110), 0.3, 6.0, 0.8)
        ring = kit.torus("Ring", 1.0, 0.03, segs=48, csegs=8)
        ring.data.materials.append(ring_m)

        def ring_fn(t, t0=e["t"]):
            q = (t - t0) / 0.7
            if q < 0 or q > 1:
                return None
            rr = 2 + 34 * (1 - (1 - q) ** 2)
            return Matrix.Translation(at + Vector((0, 0, 0.6))) @ Matrix.Diagonal((rr, rr, rr * 0.6, 1))

        anim(ring, ring_fn)
        for i, t in frames_t():
            q = (t - e["t"]) / 0.7
            key_val(principled(ring_m).inputs["Emission Strength"], i, 7 * (1 - q) ** 1.5 if 0 <= q <= 1 else 0)
            key_val(principled(ring_m).inputs["Alpha"], i, 0.9 * (1 - q) if 0 <= q <= 1 else 0)
        crater = kit.cyl("Crater", 7.5, 6.0, 0.3, segs=28)
        crater.data.materials.append(mat("crater", (22, 20, 20), 1.0))
        mc = Matrix.Translation(at + Vector((0, 0, 0.0)))
        anim(crater, lambda t, t0=e["t"]: mc if t >= t0 else None)
        cracks = mat("crack", (255, 150, 60), 0.6, 2.0)
        for j in range(9):
            a = j / 9 * math.tau + rnd.random() * 0.4
            L = 8 + rnd.random() * 9
            cr = kit.box("Crack", 0.35, L, 0.1)
            cr.data.materials.append(cracks)
            mm = Matrix.Translation(at + Vector((math.cos(a), math.sin(a), 0)) * (6 + L / 2) + Vector((0, 0, 0.1))) @ \
                Matrix.Rotation(a - math.pi / 2, 4, "Z")
            anim(cr, lambda t, mm=mm, t0=e["t"]: mm if t >= t0 else None)
        for j in range(12):
            a = j / 12 * math.tau
            sl = kit.box("Slab", 3 + rnd.random() * 2, 2 + rnd.random() * 2, 0.9)
            sl.data.materials.append(mat("slab", (46, 48, 54), 0.5))
            mm = Matrix.Translation(at + Vector((math.cos(a), math.sin(a), 0)) * 7.6 + Vector((0, 0, 0.5))) @ \
                Matrix.Rotation(a, 4, "Z") @ Matrix.Rotation(math.radians(-25), 4, "Y")
            anim(sl, lambda t, mm=mm, t0=e["t"]: mm if t >= t0 else None)
        chunks(at, Vector((0, 0, 1)), e["t"], 26, CONCRETE[:2] + [mat("slab", (46, 48, 54), 0.5)], 16, 22, 24, 1.0)
        puffs(at, Vector((0, 0, 0.2)), e["t"], 16, (120, 116, 112), 2.0, 9.0, 2.4, 2.5, 26, 0.6, flat=True)
        flash(at + Vector((0, 0, 4)), e["t"], 200000, (1.0, 0.82, 0.5), 0.3, 3.0)

for ob, fn in ANIM:
    ob.rotation_mode = "QUATERNION"
    for i, t in frames_t():
        key_obj(ob, i, fn(t))

# constant keys: hide_render switches must not blend
for ob in bpy.data.objects:
    ad = ob.animation_data
    if ad and ad.action:
        try:
            curves = ad.action.fcurves
        except AttributeError:
            curves = [c for layer in ad.action.layers for st in layer.strips for cb in st.channelbags
                      for c in cb.fcurves]
        for fc in curves:
            if fc.data_path == "hide_render":
                for kp in fc.keyframe_points:
                    kp.interpolation = "CONSTANT"

# ------------------------------------------------------------------ the camera
cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam"))
cam.data.sensor_fit = "VERTICAL"
cam.data.angle_y = math.radians(70)
cam.data.clip_start = 0.3
cam.data.clip_end = 5000
cam.rotation_mode = "QUATERNION"
s.collection.objects.link(cam)
s.camera = cam
lastq = None
for fr in DATA["frames"]:
    loc = rb(fr["cam"])
    d = rb(fr["look"]) - loc
    q = d.to_track_quat("-Z", "Y")
    if lastq is not None and lastq.dot(q) < 0:
        q = -q
    lastq = q
    cam.location, cam.rotation_quaternion = loc, q
    cam.keyframe_insert("location", frame=fr["i"])
    cam.keyframe_insert("rotation_quaternion", frame=fr["i"])

# ------------------------------------------------------------------ the words' screen spots (for the post pass)
from bpy_extras.object_utils import world_to_camera_view  # noqa: E402

spots = []
for fr in DATA["frames"]:
    s.frame_set(fr["i"])
    row = []
    for w in fr["words"]:
        if w.get("p"):
            at = rb(w["p"]) + Vector((0, 0, 2))
        else:
            a = TRACKS.get(w.get("actor") or "", {}).get(fr["i"])
            if not a:
                continue
            at = rb(a["p"]) + Vector((0, 0, 6))
        c = world_to_camera_view(s, cam, at)
        row.append({"text": w["text"], "age": w["age"], "x": c.x, "y": 1 - c.y, "front": c.z > 0})
    spots.append({"i": fr["i"], "t": fr["t"], "words": row, "title": fr.get("title"), "caption": fr.get("caption")})
os.makedirs(FRAMES, exist_ok=True)
json.dump({"fps": FPS, "frames": spots, "res": RES, "events": EV}, open(os.path.join(OUT, "words.json"), "w"))

# ------------------------------------------------------------------ render
todo = ONLY if ONLY is not None else [fr["i"] for fr in DATA["frames"]]
for i in todo:
    path = os.path.join(FRAMES, "f_%04d.png" % i)
    if os.path.exists(path) and not REDO:
        continue
    s.frame_set(i)
    s.render.filepath = path
    bpy.ops.render.render(write_still=True)
    print("coldopen: frame %d/%d" % (i, len(DATA["frames"]) - 1), flush=True)
print("coldopen: done")
