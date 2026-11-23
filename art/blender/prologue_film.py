# prologue_film.py: the Ceremony prologue as a pre-rendered film (EL 831, Lane B 2026-11-23; nate picked "Pre-rendered
# video" for the prologue after "its extremely poor quality... The animations are shit. sometimes the camera just
# goes inside the characters"). Everything the in-engine prologue got wrong is authored and checked here instead:
# * The set is the game's own: the test seed's city round the route with the kit's fronts and street props
#   (art/blender/block.py on art/export/city/Prologue.json from art/intro/prologue.luau), the plaza in front of
#   Crane's Hero Hall, the stage, the crowd, the street run, the spark point and the rooftop row, in daylight.
# * The people are the game's looks on the blocky R15 body (art/blender/panels.py: clothes, creator pieces, Roblox
#   catalog faces and hair by nate's rule), moved by real motion capture over the whole body (art/anims/fullbody.py:
#   CMU captures, free for commercial use, notes/Tools.md), feet on the ground, never a hand-keyed limb.
# * The player is a hooded face in the crowd until the suit (the player's own look is the game's, after the film).
# * Every camera is authored, and checked frame by frame: it never sits inside a person, a building or the stage
#   (clear(): pushed out, and the frames it moved are printed).
# * The film's timeline (SEGS) is the video's: the shared opening, each side's Spark (hero: the shield over the kid
#   under the falling sign; villain: the smash that sends the shover flying), then the leap, the rooftop chase and
#   the suit's flash. The taps (SHIELD or SMASH, JUMP, SUIT UP) wait on frames named in TAPS, and every line of
#   dialogue is cued to a frame (LINES), written to art/export/intro/prologue_cues.json for the game
#   (Config.Story.opening.video, Fx.PrologueVideo) so the words can never drift from the picture.
# Run: lune run art/intro/prologue.luau && $HOME/tools/bpyenv/bin/python art/blender/prologue_film.py
#      [--frames a-b] [--still t,t,...] [--samples N] [--res WxH] [--every N] [--redo] [--dry] [--list i,j,...]
#      -> build/prologue/frames/f_0000.png ... (--still: build/prologue/still_<t>.png)
import json
import math
import os
import random
import runpy
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ART = os.path.dirname(HERE)
REPO = os.path.dirname(ART)
ARGV = list(sys.argv)


def arg(name, default=None):
    return ARGV[ARGV.index(name) + 1] if name in ARGV else default


sys.argv = [sys.argv[0], "portraits"]  # panels.py reads its args at import; its main() is guarded
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.join(ART, "anims"))
import panels as PN  # noqa: E402
import kit  # noqa: E402
import bpy  # noqa: E402
import numpy as np  # noqa: E402
import fullbody as FB  # noqa: E402
from mathutils import Matrix, Vector, Quaternion  # noqa: E402

C = PN.C
FPS = 24
SAMPLES = int(arg("--samples", "16"))
RES = [int(x) for x in arg("--res", "1280x720").split("x")]
STILLS = [float(x) for x in arg("--still", "").split(",") if x.strip()] if "--still" in ARGV else None
FRAMES = [int(x) for x in arg("--frames", "").split("-")] if "--frames" in ARGV else None
EVERY = int(arg("--every", "1"))
REDO = "--redo" in ARGV
DRY = "--dry" in ARGV  # pose every frame without rendering: writes build/prologue/unblocked.json (frames unblock moved)
LIST = [int(x) for x in arg("--list", "").split(",") if x.strip()] if "--list" in ARGV else None
OUT = os.path.join(REPO, "build", "prologue")
rnd = random.Random(831)

# ------------------------------------------------------------------ the city (block.py builds the area's boxes and props)
# block.py builds the street props through street.py, which writes the game's Street.fbx and StreetArt: keep those
KEEP = [os.path.join(ART, "export", "Street.fbx"), os.path.join(REPO, "src", "config", "StreetArt.luau")]
KEPT = {f: open(f, "rb").read() for f in KEEP if os.path.exists(f)}
sys.argv = [os.path.join(HERE, "block.py"), "Prologue"]
CITY = runpy.run_path(os.path.join(HERE, "block.py"))
sys.argv = ARGV
for f, b in KEPT.items():
    with open(f, "wb") as fh:
        fh.write(b)
C._mats.clear()
DATA = CITY["DATA"]
GY = DATA["ground"]
R = DATA["route"]
scene = bpy.context.scene
sun = CITY["sun"]

P3 = Matrix(((1, 0, 0), (0, 0, -1), (0, 1, 0)))  # Roblox (x right, y up, z back) to Blender
P4 = P3.to_4x4()
P4N = np.array(P4)


def rb(p):
    return Vector((p[0], -p[2], p[1]))


def lin(c):
    return tuple(CITY["lin"](v) for v in c)


M = {}


def mat(name, c, rough=0.6, emit=0.0, metal=0.0, alpha=1.0, ecol=None, own=False):
    key = name if not own else "%s_%d" % (name, len(M))
    if key in M:
        return M[key]
    m = bpy.data.materials.new(key)
    m.use_nodes = True
    p = m.node_tree.nodes["Principled BSDF"]
    p.inputs["Base Color"].default_value = (*lin(c), 1)
    p.inputs["Roughness"].default_value = rough
    p.inputs["Metallic"].default_value = metal
    if emit:
        p.inputs["Emission Color"].default_value = (*lin(ecol or c), 1)
        p.inputs["Emission Strength"].default_value = emit
    if alpha < 1 or own:
        p.inputs["Alpha"].default_value = alpha
    M[key] = m
    return m


def bsdf(m):
    return m.node_tree.nodes["Principled BSDF"]


def box(name, size, at, material, yaw=0.0, coll=None):
    """size and at in Roblox axes (x, up, z)."""
    ob = kit.box(name, size[0], size[2], size[1])
    ob.location = rb(at)
    ob.rotation_euler = (0, 0, yaw)
    ob.data.materials.append(material)
    if coll:
        C.put(ob, coll)
    return ob


# ------------------------------------------------------------------ the stage (Config.Story.opening.plaza)
PL = DATA["plaza"]
ST = PL["stage"]
stage = R["stage"]
face = R["face"]  # from the Hall toward the crowd (+x here)
SETC = C.collection("Set")
deck_top = stage[1]
deck_h = ST["height"]
navy = mat("deck", (58, 70, 108), 0.45)
gold = mat("trim", (226, 182, 72), 0.3, metal=0.85)
white = mat("whitepanel", (236, 238, 242), 0.35)
crane_blue = mat("craneblue", (30, 90, 200), 0.3, 1.2, ecol=(60, 140, 255))
box("Deck", (ST["depth"], deck_h, ST["width"]), (stage[0], deck_top - deck_h / 2, stage[2]), navy, coll=SETC)
box("DeckTrim", (ST["depth"] + 0.4, 0.5, ST["width"] + 0.4), (stage[0], deck_top - 0.25, stage[2]), gold, coll=SETC)
box("DeckSkirt", (0.3, deck_h - 0.6, ST["width"]), (stage[0] + ST["depth"] / 2 + 0.1, deck_top - deck_h / 2 - 0.3,
                                                    stage[2]), crane_blue, coll=SETC)
for k in range(4):  # steps down to the crowd at both ends
    for side in (-1, 1):
        box("Step", (2.0, deck_h * (4 - k) / 4, 5), (stage[0] + ST["depth"] / 2 + 1 + k * 2,
                                                     deck_top - deck_h + deck_h * (4 - k) / 8,
                                                     stage[2] + side * (ST["width"] / 2 - 4)), navy, coll=SETC)
# the podium in front of Crane, with Crane Industries' blue lit badge
podium_at = (R["crane"][0] + 2.6, deck_top, R["crane"][2])
box("Podium", (1.8, 3.6, 3.0), (podium_at[0], deck_top + 1.8, podium_at[2]), white, coll=SETC)
box("PodiumBadge", (0.1, 1.2, 1.2), (podium_at[0] + 0.92, deck_top + 2.6, podium_at[2]), crane_blue, coll=SETC)
box("Mic", (0.12, 0.9, 0.12), (podium_at[0] - 0.4, deck_top + 4.0, podium_at[2]), mat("mic", (40, 40, 46), 0.3,
                                                                                      metal=0.6), coll=SETC)
# two tall screens either side of the stage showing the Crane blue, and speaker stacks
for side in (-1, 1):
    z = stage[2] + side * (ST["width"] / 2 + 3)
    box("ScreenPole", (0.6, 18, 0.6), (stage[0], GY + 9, z), mat("pole", (40, 42, 48), 0.4, metal=0.7), coll=SETC)
    box("Screen", (0.5, 7, 11), (stage[0] + 0.5, GY + 15, z), mat("screen", (40, 110, 230), 0.25, 2.5), coll=SETC)
    box("Speaker", (3, 6, 3), (stage[0] + ST["depth"] / 2 + 2, GY + 3, z), mat("speaker", (24, 24, 28), 0.7),
        coll=SETC)
# the stage's front lights (the sun is behind the Hall at the ceremony's hour)
for side in (-1, 1):
    Lf = bpy.data.objects.new("StageLight", bpy.data.lights.new("StageLight", "AREA"))
    Lf.data.energy, Lf.data.size, Lf.data.color = 9000, 6, (1.0, 0.95, 0.88)
    Lf.location = rb((stage[0] + 26, GY + 16, stage[2] + side * 14))
    Lf.rotation_euler = (rb((stage[0], deck_top + 4, stage[2])) - Lf.location).to_track_quat("-Z", "Y").to_euler()
    bpy.context.scene.collection.objects.link(Lf)
# the crowd barriers
for k in range(-6, 7):
    box("Barrier", (0.4, 2.4, 3.6), (stage[0] + ST["depth"] / 2 + 6, GY + 1.2, stage[2] + k * 4), mat(
        "barrier", (190, 196, 206), 0.35, metal=0.6), coll=SETC)
# the Hall's banner (art/export/prologue/HallBanner.png, the game's uploaded picture)
half = DATA["beacon"]["width"] / 2
ban_path = os.path.join(ART, "export", "prologue", "HallBanner.png")
if os.path.exists(ban_path):
    bm = bpy.data.materials.new("Banner")
    bm.use_nodes = True
    tex = bm.node_tree.nodes.new("ShaderNodeTexImage")
    tex.image = bpy.data.images.load(ban_path)
    bp = bsdf(bm)
    bm.node_tree.links.new(tex.outputs["Color"], bp.inputs["Base Color"])
    bm.node_tree.links.new(tex.outputs["Color"], bp.inputs["Emission Color"])
    bp.inputs["Emission Strength"].default_value = 0.35
    bp.inputs["Roughness"].default_value = 0.6
    bpy.ops.mesh.primitive_plane_add(size=1)
    ban = bpy.context.active_object
    ban.name = "HallBanner"
    ban.data.materials.append(bm)
    hx = R["hall"][0] + face[0] * (half + 0.3)
    ban.location = rb((hx, GY + 30, R["hall"][2]))
    ban.rotation_euler = (math.radians(90), 0, math.radians(90))
    ban.scale = (30, 40, 1)
    C.put(ban, SETC)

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


_face_path = PN.face_path


def _face(row):
    return row["faceFile"] if row.get("faceFile") else _face_path(row)


PN.face_path = _face
PEOPLE = C.collection("People")


def build(key, row):
    """One cast member at rest in the body's own frame (feet at 0): [(object, part, rest matrix)]."""
    C.rig, C._apply = _rest_rig, _rec_apply
    REC.clear()
    _, obs = PN.person(row, root=C.root_matrix((0, 0, C.CENTRE.z)), coll=PEOPLE)
    C.rig, C._apply = _orig_rig, _orig_apply
    out = []
    for ob in obs:
        ob.rotation_mode = "QUATERNION"
        out.append((ob, REC.get(ob.name) or "UpperTorso", ob.matrix_world.copy()))
    return out


def jets(rest):
    """A Crane Trooper's back jets and flames on the UpperTorso (Config.NpcLooks SparkDrone)."""
    for sx in (-0.42, 0.42):
        j = kit.cyl("Jet", 0.26, 0.3, 1.1, at=(sx, -0.75, 3.35), segs=14)
        j.data.materials.append(mat("jetcase", (60, 64, 74), 0.35, metal=0.8))
        fl = kit.cyl("Flame", 0.24, 0.02, 1.6, at=(sx, -0.75, 2.0), segs=12)
        fl.data.materials.append(mat("flame", (120, 200, 255), 0.2, 14.0))
        for o in (j, fl):
            C.put(o, PEOPLE)
            o.rotation_mode = "QUATERNION"
            rest.append((o, "UpperTorso", o.matrix_world.copy()))
    return rest


PP = PN.PEOPLE
FACES = sorted(int(f[:-4]) for f in os.listdir(os.path.join(REPO, "build", "catalog", "faces")) if f.endswith(".png")
               and f[:-4].isdigit())
HAIRS = [int(float(k)) for k in PN.HAIR_INDEX.keys()][:40]
SHIRTS = ["Tee", "Hoodie", "Polo", "Flannel", "DenimJacket", "Sweater", "GraphicTee", "Bomber", "ZipJacket", "LongSleeve",
          "ButtonShirt", "TrackTop", "Raglan", "PufferVest"]
PANTS = ["Jeans", "Chinos", "Cargo", "Joggers", "Slacks", "Shorts", "Skirt", "TrackPants", "Sweatpants"]
SKINS = [(255, 220, 190), (241, 194, 160), (224, 172, 130), (198, 140, 100), (160, 110, 76), (124, 84, 60), (92, 62, 44)]
TINTS = [(200, 60, 60), (60, 110, 200), (60, 160, 90), (230, 190, 60), (140, 80, 180), (240, 240, 240), (40, 40, 46),
         (230, 120, 50), (90, 200, 210), (210, 120, 160), (120, 90, 60), (150, 150, 160)]


def citizen(k):
    r = random.Random(9100 + k)
    return {"key": "c%d" % k, "outfit": {"shirt": r.choice(SHIRTS), "shirtTint": r.choice(TINTS),
                                         "pants": r.choice(PANTS), "pantsTint": r.choice(TINTS[6:] + TINTS[:2])},
            "skin": r.choice(SKINS), "face": {"image": r.choice(FACES)}, "hair": {"asset": r.choice(HAIRS)},
            "extras": [], "shape": "messy"}


CAST = {}
ROWS = {}
ROWS["you"] = {"key": "you", "outfit": {"shirt": "Hoodie", "shirtTint": (58, 64, 84), "pants": "Joggers",
                                        "pantsTint": (36, 36, 42)}, "skin": (198, 150, 112),
               "face": {"image": 20418518 if 20418518 in FACES else FACES[0]}, "extras": [], "shape": "hood"}
ROWS["crane"] = PP["crane"]
ROWS["radiant"] = PP["radiant"]
ROWS["bulwark"] = PP["bulwark"]
sky = json.loads(json.dumps(PP["radiant"]))
sky.update({"key": "skylance", "people": "Skylance", "extras": [], "shape": "slick",
            "faceFile": os.path.join(ART, "export", "clothes", "people", "Face_Skylance.png"),
            "hair": {"asset": PP["radiant"]["hair"]["asset"]}, "rgb": [[60, 150, 230], [240, 240, 250], [120, 220, 255]]})
sky["look"]["pieces"] = {k: v for k, v in sky["look"]["pieces"].items() if k not in ("hat", "trail")}
sky["tints"] = {"back": [[60, 150, 230], [240, 240, 250]]}
ROWS["skylance"] = sky
ROWS["kid"] = {"key": "kid", "outfit": {"shirt": "GraphicTee", "shirtTint": (240, 200, 60), "pants": "Shorts",
                                        "pantsTint": (60, 90, 160)}, "skin": (224, 172, 130),
               "face": {"image": FACES[min(3, len(FACES) - 1)]}, "hair": {"asset": HAIRS[2]}, "extras": [],
               "shape": "messy"}
ROWS["shover"] = {"key": "shover", "outfit": {"shirt": "LeatherJacket", "shirtTint": (60, 40, 30), "pants": "Jeans",
                                              "pantsTint": (40, 50, 80)}, "skin": (198, 140, 100),
                  "face": {"image": FACES[min(5, len(FACES) - 1)]}, "hair": {"asset": HAIRS[5]}, "extras": [],
                  "shape": "messy"}
TROOP_FACES = [83017053, 20418518, 7074712]
TROOP_HAIR = [376548738, 376524487, 376548738]
for n in (1, 2):
    ROWS["trooper%d" % n] = {"key": "trooper%d" % n, "clothes": "uniforms/SparkDrone_Grunt",
                             "skin": SKINS[n + 1], "face": {"image": TROOP_FACES[n - 1]},
                             "hair": {"asset": TROOP_HAIR[n - 1]}, "extras": []}
CROWD_N = len(R["crowd"])
for k in range(CROWD_N):
    if abs(R["crowd"][k][0] - R["start"][0]) < 3 and abs(R["crowd"][k][2] - R["start"][2]) < 3:
        continue  # the player's own spot
    ROWS["c%d" % k] = citizen(k)
for key, row in ROWS.items():
    if not os.path.isfile(PN.face_path(row)):
        row["face"] = PP["crane"]["face"]
    parts = build(key, row)
    CAST[key] = jets(parts) if key.startswith("trooper") else parts
C.outlines(["People"], 1.4)
print("prologue_film: %d people" % len(CAST))


# ------------------------------------------------------------------ motion: segments of captured clips per actor
CLIPS = {}


def clip(cap, t0=0.0, t1=None, mirror=False):
    key = (cap, t0, t1, mirror)
    if key not in CLIPS:
        CLIPS[key] = FB.Clip(cap, t0, t1, mirror)
    return CLIPS[key]


def ry(deg):
    a = math.radians(deg)
    c, s = math.cos(a), math.sin(a)
    m = np.eye(4)
    m[0, 0], m[0, 2], m[2, 0], m[2, 2] = c, s, -s, c
    return m


def tr(p):
    m = np.eye(4)
    m[:3, 3] = p
    return m


def yaw_to(d):
    """The yaw (degrees) that turns the body's forward (-z) along the Roblox direction d."""
    return math.degrees(math.atan2(-d[0], -d[2]))


def facing(a, b):
    return yaw_to((b[0] - a[0], 0, b[2] - a[2]))


class Seg:
    """One stretch of an actor's motion, [t0, t1) in film seconds. fn(t) -> (place 4x4, {part: 4x4})."""

    def __init__(self, t0, t1, fn, blend=0.25):
        self.t0, self.t1, self.fn, self.blend = t0, t1, fn, blend


def play(c, at, yaw, ct0=0.0, rate=1.0, in_place=False, loop=None, scale=1.0):
    """Clip c from its time ct0, placed at `at` turned `yaw`; loop: wrap the clip time over this many seconds."""
    place = tr(at) @ ry(yaw) @ np.diag([scale, scale, scale, 1.0])

    def fn(t, t0):
        ct = ct0 + (t - t0) * rate
        if loop:
            ct = ct0 + ((t - t0) * rate) % loop
        return place, c.sample(ct, in_place=in_place)
    return fn


def path_len(pts):
    return sum(math.dist(pts[i], pts[i + 1]) for i in range(len(pts) - 1))


def path_at(pts, d):
    for i in range(len(pts) - 1):
        L = math.dist(pts[i], pts[i + 1])
        if d <= L or i == len(pts) - 2:
            k = 0 if L < 1e-6 else max(0.0, min(1.0, d / L))
            a, b = np.array(pts[i]), np.array(pts[i + 1])
            return a + (b - a) * k, b - a
        d -= L
    return np.array(pts[-1]), np.array(pts[-1]) - np.array(pts[-2])


def run_along(c, pts, speed, ct0=0.0, cycle=None, scale=1.0, ease_in=0.0):
    """A cycle (c in place from ct0, wrapping every `cycle` s) moved along pts at `speed` studs/s, its rate matched
    to the capture's own pace so the feet keep their steps. ease_in: seconds to come up to speed."""
    own = max(0.5, c.speed())
    rate = speed / own / scale

    def fn(t, t0):
        k = t - t0
        d = speed * (k - ease_in / 2) if k > ease_in else speed * k * k / (2 * ease_in) if ease_in else speed * k
        p, dirn = path_at(pts, d)
        ct = ct0 + (k * rate) % (cycle or c.dur - ct0)
        return tr(p) @ ry(yaw_to(dirn)) @ np.diag([scale, scale, scale, 1.0]), c.sample(ct, in_place=True)
    return fn


def arc(c, a, b, height, ct0, ct1, scale=1.0):
    """A leap: the feet along a parabola from a to b (height over the higher end) while the clip's window ct0..ct1
    plays stretched over the segment; the body faces along the jump."""
    yaw = facing(a, b)
    top = max(a[1], b[1]) + height

    def fn(t, t0, t1):
        k = max(0.0, min(1.0, (t - t0) / max(1e-6, t1 - t0)))
        # a parabola through a (k=0), b (k=1) peaking at `top`
        y0, y1 = a[1], b[1]
        # y(k) = y0 + (y1 - y0) k + h4 k (1 - k), h4 picked so the peak reaches top
        h4 = 4 * max(0.5, top - (y0 + y1) / 2)
        y = y0 + (y1 - y0) * k + h4 * k * (1 - k)
        p = np.array([a[0] + (b[0] - a[0]) * k, y, a[2] + (b[2] - a[2]) * k])
        W = c.sample(ct0 + (ct1 - ct0) * k, in_place=True, ground=False)
        lt = W["LowerTorso"] @ np.array([0.0, FB.HIP_Y, 0.0, 1.0])
        lift = FB.HIP_Y + 0.2 - lt[1]
        for q in W:
            W[q][1, 3] += lift
        return tr(p) @ ry(yaw) @ np.diag([scale, scale, scale, 1.0]), W
    fn.arc = True
    return fn


def held(c, ct, at, yaw, scale=1.0, move=None):
    """One pose of clip c, held; move(t) -> (at, yaw) moves it (a flier)."""
    W = c.sample(ct, in_place=True)

    def fn(t, t0):
        p, y = move(t) if move else (at, yaw)
        return tr(p) @ ry(y) @ np.diag([scale, scale, scale, 1.0]), W
    return fn


TRACKS = {k: [] for k in CAST}


def seg(actor, t0, t1, fn, blend=0.25):
    TRACKS[actor].append(Seg(t0, t1, fn, blend))


def _q(m):
    return Quaternion(Matrix(m[:3, :3].tolist()).to_quaternion())


def _eval(s, t):
    if getattr(s.fn, "arc", False):
        return s.fn(t, s.t0, s.t1)
    return s.fn(min(max(t, s.t0), s.t1), s.t0)


POSES = {}


def pose_world(actor, t):
    """{part: 4x4 Roblox world} at film time t, or None while the actor is off the film (kept per frame)."""
    key = (actor, round(t, 4))
    if key not in POSES:
        if len(POSES) > 20000:
            POSES.clear()
        POSES[key] = _pose_world(actor, t)
    return POSES[key]


def _pose_world(actor, t):
    segs = TRACKS[actor]
    cur = None
    for i, s in enumerate(segs):
        if s.t0 <= t < s.t1:
            cur = i
    if cur is None:
        return None
    s = segs[cur]
    place, W = _eval(s, t)
    out = {k: place @ v for k, v in W.items()}
    if cur > 0 and s.blend > 0 and t < s.t0 + s.blend and segs[cur - 1].t1 >= s.t0 - 0.05:
        pp, pW = _eval(segs[cur - 1], t)
        prev = {k: pp @ v for k, v in pW.items()}
        w = (t - s.t0) / s.blend
        w = w * w * (3 - 2 * w)
        for k in out:
            if k not in prev:
                continue
            a, b = prev[k], out[k]
            q = _q(a).slerp(_q(b), w)
            m = np.eye(4)
            m[:3, :3] = np.array(q.to_matrix())
            sa = np.linalg.norm(a[:3, 0])
            m[:3, :3] *= sa
            m[:3, 3] = a[:3, 3] * (1 - w) + b[:3, 3] * w
            out[k] = m
    return out


def chest(actor, t):
    W = pose_world(actor, t)
    return None if W is None else W["UpperTorso"] @ np.array([0.0, FB.PIVOT["Head"][1] - 0.6, 0.0, 1.0])


def feet(actor, t):
    W = pose_world(actor, t)
    return None if W is None else W["HumanoidRootPart"][:3, 3]


# ------------------------------------------------------------------ the film's timeline (video seconds)
# A: the shared opening; BH: the hero's Spark; BV: the villain's Spark; C: the leap, the chase and the suit
SEGS = {"A": (0.0, 27.5), "BH": (27.5, 34.0), "BV": (34.0, 40.5), "C": (40.5, 67.5)}
END = SEGS["C"][1]
# the taps: the video holds on this frame until the press (Fx.PrologueVideo), then plays on
TAPS = [
    {"t": 29.2, "seg": "BH", "kind": "shield", "word": "SHIELD!"},
    {"t": 35.6, "seg": "BV", "kind": "smash", "word": "SMASH!"},
    {"t": 47.0, "seg": "C", "kind": "jump", "word": "JUMP!"},
    {"t": 64.0, "seg": "C", "kind": "suit", "word": "SUIT UP!", "hold": True},
]
CHOICE = {"BH": 33.9, "BV": 40.4}  # the Ceremony's choice card over this frame (Config.Story.opening.pick)
LINES = [
    {"t": 0.5, "who": "crane", "text": "Brightharbor! Thank you all for coming out today."},
    {"t": 4.0, "who": "crane", "text": "Ten years ago, the Spark nearly tore this city apart."},
    {"t": 7.5, "who": "crane", "text": "Today we honour the heroes who keep you safe. Radiant!"},
    {"t": 10.5, "who": "crane", "text": "Bulwark! And Skylance! Guardians of Brightharbor!"},
    {"t": 13.4, "who": "crane", "text": "And with our new scanners, no rogue Spark will hurt you again."},
    {"t": 16.0, "who": "crane", "text": "Scanners on, everyone. Big smiles!"},
    {"t": 20.6, "who": "crane", "text": "Well, well. It seems we have a guest. Officers?"},
    {"t": 23.5, "who": "crane", "text": "Please remain calm! Crane Industries has this under control!"},
    {"t": 30.0, "who": "crane", "seg": "BH", "text": "Officers! Get that rogue away from the child!"},
    {"t": 37.2, "who": "crane", "seg": "BV", "text": "You see? A rogue Spark, attacking citizens! This is why we scan!"},
    {"t": 41.0, "who": "patch", "text": "Hey! You, the one glowing like a firework! Can you hear me?"},
    {"t": 44.4, "who": "patch", "text": "I'm Patch. I hacked your phone. Jump to that roof, now!"},
    {"t": 50.0, "who": "patch", "hero": "You shielded that kid. Cool. Now Skylance is on your tail!",
     "villain": "You sent that guy flying. Noted. Now Skylance is on your tail!"},
    {"t": 54.4, "who": "patch", "text": "Keep jumping! His spears never miss twice!"},
    {"t": 57.8, "who": "patch", "hero": "Roof to roof, over the street! Don't look down!",
     "villain": "Roof to roof! Don't let the Silver Streak catch you!"},
    {"t": 61.2, "who": "patch", "hero": "Almost clear! I'm finding you a way off these roofs!",
     "villain": "Almost clear! I'm finding you somewhere to vanish!"},
    {"t": 64.6, "who": "patch", "text": "Whoa. Is your Spark making you a suit? That is SO cool."},
]

S = R["start"]
P = R["spark"]
K = R["kid"]
STG = R["stage"]
HALL_FACE_X = R["hall"][0] + face[0] * half
ROOFS = R["roofs"]
RH = R["roofHalf"]
toward_stage = yaw_to((-face[0], 0, -face[2]))
toward_crowd = yaw_to((face[0], 0, face[2]))

# the captures (art/anims/fullbody.py; CMU subjects in notes/Tools.md)
IDLE = clip("137_28", 1.0, 30.0)  # "Normal Wait": weight shifts, looks about
IDLE2 = clip("82_08", 0.5, 8.0)  # "stand still"
TALK = clip("18_08", 9.9, 21.9)  # explaining with hand gestures
CHEER = clip("79_69", 1.6, 4.0)  # "very happy": fists pumped, both arms up
SCARED = clip("79_73", 0.5, None)  # "scared"
HERO_POSE = clip("54_16", 0.5, None)  # "superhero"
FLEX = clip("79_94", 2.0, 4.4)  # flexing
RUN = clip("127_06", 0.55, 1.4)  # a running cycle
RUN2 = clip("16_35", 0.4, None)  # run/jog
LEAP = clip("49_04", 1.1, 2.0)  # run, leap (the take off and the flight)
FJUMP = clip("16_05", 1.0, 2.3)  # forward jump (crouch, flight, landing)
DUCK = clip("77_09", 1.8, 3.4)  # duck from a flying object: the arms come up
PUNCH = clip("02_05", 0.0, None)  # punch/strike
THROW = clip("15_12", 0.0, None)  # (a long take: wash windows... throw ball)

# the crowd: idle with their own phases, a cheer for the heroes, then the scare and a step back
spots = {k: R["crowd"][int(k[1:])] for k in CAST if k.startswith("c") and k[1:].isdigit()}
for k, at in spots.items():
    r = random.Random(hash(k) % 1000)
    yaw = toward_stage + r.uniform(-14, 14)
    ph = r.uniform(0, 20)
    idle = IDLE if r.random() < 0.6 else IDLE2
    seg(k, 0.0, 9.2 + r.uniform(0, 0.6), play(idle, at, yaw, ph % (idle.dur - 1), 1.0, True, loop=idle.dur - ph % 3 - 1))
    seg(k, TRACKS[k][-1].t1, 13.2, play(CHEER, at, yaw, r.uniform(0, 0.8), 1.0, True), 0.4)
    seg(k, 13.2, 20.9 + r.uniform(0, 0.5), play(idle, at, yaw, r.uniform(0, 5), 1.0, True), 0.5)
    # spotted: they turn toward the rogue and back away, scared
    away = (at[0] - S[0], 0, at[2] - S[2])
    n = math.hypot(away[0], away[2]) or 1
    back = [at[0] + away[0] / n * 6, at[1], at[2] + away[2] / n * 6]
    seg(k, TRACKS[k][-1].t1, END, play(SCARED, back, facing(back, S), r.uniform(0, 0.5), 1.0, True), 0.6)

# Crane at the podium: talks, turns to present each hero, then "Officers?"
CR = R["crane"]
seg("crane", 0.0, 20.4, play(TALK, CR, toward_crowd, 0.0, 1.0, True, loop=TALK.dur - 0.2))
seg("crane", 20.4, END, play(TALK, CR, toward_crowd, 4.0, 0.8, True, loop=6.0), 0.5)
# the three fakes: standing proud, each one's pose as Crane names them (Radiant 9, Bulwark 10.8, Skylance 11.8)
FK = R["fakes"]
for key, at, cue in (("radiant", FK[0], 8.8), ("bulwark", FK[1], 10.6), ("skylance", FK[2], 11.6)):
    seg(key, 0.0, cue, play(IDLE2, at, toward_crowd, 1.0 + cue, 1.0, True, loop=5.0))
    seg(key, cue, cue + 2.4, play(FLEX if key == "bulwark" else HERO_POSE, at, toward_crowd, 0.0, 1.0, True), 0.35)
    seg(key, cue + 2.4, 22.0 if key == "skylance" else END,
        play(IDLE2, at, toward_crowd, 2.0, 1.0, True, loop=5.0), 0.45)
# the player: still among the crowd (hands in pockets), spotted, then the run
seg("you", 0.0, 19.8, play(IDLE2, S, toward_stage, 3.0, 0.9, True, loop=4.5))
seg("you", 19.8, 22.6, play(SCARED, S, toward_stage, 0.3, 1.0, True), 0.3)
run_pts = [S, [S[0] + 6, S[1], S[2] - 9], [P[0] - 8, P[1], P[2] + 4], [P[0] - 2.5, P[1], P[2]]]
RUN_T = 22.6
run_len = path_len(run_pts)
run_end = RUN_T + run_len / 20.0
seg("you", RUN_T, run_end, run_along(RUN, run_pts, 20.0, ease_in=0.4), 0.2)
seg("you", run_end, SEGS["A"][1], play(IDLE2, run_pts[-1], facing(run_pts[-1], K), 0.0, 1.0, True), 0.35)
# the troopers jet off the stage after "Officers?" and land behind the rogue at the spark point
T1, T2 = [STG[0] - 3, STG[1], STG[2] - (ST["width"] / 2 - 3)], [STG[0] - 3, STG[1], STG[2] + (ST["width"] / 2 - 3)]
for key, at, side in (("trooper1", T1, -1), ("trooper2", T2, 1)):
    seg(key, 0.0, 22.2, play(IDLE2, at, toward_crowd, 2.0 + side, 1.0, True, loop=5.0))
    land = [P[0] - 14, P[1], P[2] + 6 * side + 4]

    def fly(t, at=at, land=land):
        k = max(0.0, min(1.0, (t - 22.2) / 4.6))
        e = k * k * (3 - 2 * k)
        p = np.array(at) + (np.array(land) - np.array(at)) * e
        p[1] += 14 * math.sin(math.pi * k)
        return p, facing(at, land)
    seg(key, 22.2, 26.8, held(HERO_POSE, 0.8, at, 0, move=fly), 0.3)
    for t0, t1 in ((26.8, SEGS["A"][1]), (SEGS["BH"][0], SEGS["BH"][1]), (SEGS["BV"][0], SEGS["BV"][1])):
        seg(key, t0, t1, play(IDLE2, land, facing(land, P), 1.0, 1.0, True, loop=4.0), 0.3)
# BH: the sign falls on the kid, the rogue dives in and the shield takes it
B0, B1 = SEGS["BH"]
kid_at = K
seg("kid", 0.0, B0 + 1.1, play(IDLE, kid_at, facing(kid_at, P), 2.0, 1.0, True, loop=8.0))
seg("kid", B0 + 1.1, B1, play(SCARED, kid_at, facing(kid_at, P), 0.0, 1.0, True), 0.25)
hero_b = [P[0] - 2.5, P[1], P[2]]
cover = [K[0] - 1.6, K[1], K[2] - 0.6]
seg("you", B0, B0 + 0.9, play(IDLE2, hero_b, facing(hero_b, K), 0.5, 1.0, True))
seg("you", B0 + 0.9, B0 + 1.6, run_along(RUN, [hero_b, cover], 9.0), 0.15)
seg("you", B0 + 1.6, B1, play(DUCK, cover, facing(cover, [K[0], K[1] + 0, K[2] - 6]), 0.0, 0.9, True), 0.15)
# BV: the shover blocks the way, the rogue smashes him across the street
V0, V1 = SEGS["BV"]
shove_at = [P[0] + 3.2, P[1], P[2]]
seg("you", V0, V0 + 1.2, play(IDLE2, hero_b, facing(hero_b, shove_at), 0.5, 1.0, True))
seg("you", V0 + 1.2, V1, play(PUNCH, hero_b, facing(hero_b, shove_at), 0.4, 0.85, True), 0.2)
seg("shover", V0, V0 + 1.7, play(TALK, shove_at, facing(shove_at, hero_b), 2.0, 1.2, True))
fly_to = [shove_at[0] + 44, P[1], shove_at[2] + 6]


def tumble(t):
    k = max(0.0, min(1.0, (t - (V0 + 1.7)) / 1.8))
    p = np.array(shove_at) + (np.array(fly_to) - np.array(shove_at)) * k
    p[1] += 16 * 4 * k * (1 - k)
    return p, facing(shove_at, hero_b) + 540 * k


seg("shover", V0 + 1.7, V0 + 3.5, held(SCARED, 1.0, shove_at, 0, move=tumble), 0.1)
seg("shover", V0 + 3.5, V1, play(SCARED, fly_to, facing(fly_to, hero_b), 0.0, 0.6, True), 0.3)
# C: off to the wall of the first roof, the leap, the rooftop chase and the corner
C0 = SEGS["C"][0]
wall = [ROOFS[0][0], P[1], ROOFS[0][2] - RH[0][1] - 2.2]
seg("you", C0, C0 + 0.4, play(IDLE2, hero_b, facing(hero_b, wall), 0.3, 1.0, True))
to_wall = [hero_b, [hero_b[0] - 2, P[1], hero_b[2] + 3], wall]
wall_t = C0 + 0.4 + path_len(to_wall) / 18.0
seg("you", C0 + 0.4, wall_t, run_along(RUN, to_wall, 18.0, ease_in=0.3), 0.2)
JUMP_T = TAPS[2]["t"]
seg("you", wall_t, JUMP_T, play(FJUMP, wall, facing(wall, ROOFS[0]), 0.0, 0.6, True), 0.3)  # crouches, looks up
roof1 = [ROOFS[0][0], ROOFS[0][1], ROOFS[0][2] - 4]
seg("you", JUMP_T + 0.1, JUMP_T + 2.0, arc(LEAP, wall, roof1, 6, 0.35, 0.8), 0.1)
seg("you", JUMP_T + 2.0, JUMP_T + 2.6, play(FJUMP, roof1, 90 + 0, 0.95, 1.0, True), 0.08)
# the chase: run each roof to its east edge, hop the gap, the big leap over the street
RUN_SPEED = 21.0
legs = []
x = roof1[0]
t = JUMP_T + 2.6
z = ROOFS[0][2]
for i in range(len(ROOFS)):
    edge = ROOFS[i][0] + RH[i][0] - 1.2
    top = ROOFS[i][1]
    start = [x, top, z]
    stop = [edge, top, z] if i < len(ROOFS) - 1 else [ROOFS[i][0] + 2, top, z]
    dur = abs(stop[0] - start[0]) / RUN_SPEED
    legs.append(("run", t, t + dur, start, stop))
    t += dur
    if i < len(ROOFS) - 1:
        nxt = [ROOFS[i + 1][0] - RH[i + 1][0] + 2.5, ROOFS[i + 1][1], z]
        big = (nxt[0] - stop[0]) > 30
        dur = 2.0 if big else 1.0
        legs.append(("hop", t, t + dur, stop, nxt, big))
        t += dur
        x = nxt[0]
CHASE_END = t
for leg in legs:
    if leg[0] == "run":
        _, a, b, p0, p1 = leg
        seg("you", a, b, run_along(RUN, [p0, p1], RUN_SPEED), 0.12)
    else:
        _, a, b, p0, p1, big = leg
        seg("you", a, b, arc(LEAP, p0, p1, 14 if big else 5, 0.3, 0.85), 0.08)
corner = [ROOFS[-1][0] + 2, ROOFS[-1][1], z]
sky_land = [ROOFS[-1][0] + RH[-1][0] - 3, ROOFS[-1][1], z]
seg("you", CHASE_END, END, play(SCARED, corner, facing(corner, sky_land), 0.2, 0.8, True), 0.3)


def sky_fly(t):
    # behind the runner, up and to the side, closing in; then past and down onto the last roof
    h = feet("you", min(t, CHASE_END - 0.01))
    if h is None:
        h = np.array(corner)
    if t < CHASE_END - 1.0:
        p = h + np.array([-24.0, 11.0, 9.0])
        return p, yaw_to((1, 0, 0))
    k = max(0.0, min(1.0, (t - (CHASE_END - 1.0)) / 2.0))
    a = h + np.array([-24.0, 11.0, 9.0])
    p = a + (np.array(sky_land) - a) * (k * k * (3 - 2 * k))
    p[1] += 8 * math.sin(math.pi * k)
    return p, yaw_to((-1, 0, 0)) if k > 0.6 else yaw_to((1, 0, 0))


seg("skylance", C0 + 5.5, CHASE_END + 1.0, held(HERO_POSE, 0.9, corner, 0, move=sky_fly))
seg("skylance", CHASE_END + 1.0, END, play(IDLE2, sky_land, facing(sky_land, corner), 1.0, 1.0, True, loop=4.0), 0.3)
print("prologue_film: chase ends %.1f s, film %.1f s" % (CHASE_END, END))


# ------------------------------------------------------------------ effects (each one's state set per frame by its fn)
FX = []  # (object, fn(t) -> 4x4 Blender matrix or None while hidden)
FXL = []  # (light, fn(t) -> (Blender location, energy) or None)
FXC = C.collection("Fx")


def fxmat(name, c, emit, alpha=1.0):
    return mat(name, c, 0.3, emit, alpha=alpha, own=alpha < 1)


def bl(p):
    return Vector(rb(p))


def placed(p, rot=None, scale=(1, 1, 1)):
    m = Matrix.Translation(bl(p))
    if rot is not None:
        m = m @ rot
    return m @ Matrix.Diagonal((*scale, 1.0))


def light(name, color, kind="POINT", radius=1.0):
    L = bpy.data.objects.new(name, bpy.data.lights.new(name, kind))
    L.data.color = color
    L.data.shadow_soft_size = radius
    scene.collection.objects.link(L)
    return L


def ramp(t, a, b):
    return max(0.0, min(1.0, (t - a) / max(1e-6, b - a)))


def ease(k):
    return k * k * (3 - 2 * k)


# the scanners' sweep: a pale blue cone from the scanner rig over the crowd, then the red lock on the rogue
SC = R["scanner"]
beam = kit.cyl("ScanBeam", 0.4, 7.0, 1.0, segs=32)
beam.data.materials.append(fxmat("scanbeam", (120, 200, 255), 3.0, 0.22))
C.put(beam, FXC)
lock = kit.torus("ScanLock", 2.2, 0.12, segs=40)
lock.data.materials.append(fxmat("scanlock", (255, 50, 40), 12.0))
C.put(lock, FXC)


def beam_fn(t):
    if not (16.4 <= t < 20.4):
        return None
    if t < 19.6:  # sweeps across the crowd
        k = (t - 16.4) / 3.2
        tgt = [S[0] + 10 - 14 * k, GY, S[2] + 18 * math.sin(k * math.pi * 2.0)]
    else:  # snaps onto the rogue
        tgt = [S[0], GY, S[2]]
    w = 1.0 - 0.65 * ramp(t, 19.5, 19.8)
    a, b = bl(SC), bl(tgt)
    d = b - a
    rot = d.to_track_quat("-Z", "Y").to_matrix().to_4x4()
    return Matrix.Translation((a + b) / 2) @ rot @ Matrix.Diagonal((w, w, d.length, 1))


FX.append((beam, beam_fn))
FX.append((lock, lambda t: placed([S[0], GY + 0.15, S[2]], scale=(1 + 0.25 * math.sin(t * 18),) * 3)
           if 19.6 <= t < 22.6 else None))
FXL.append((light("LockGlow", (1.0, 0.15, 0.1)), lambda t: (bl([S[0], GY + 4, S[2]]), 1800 * ramp(t, 19.6, 19.9))
            if 19.6 <= t < 22.6 else None))
# the rogue's Spark: a warm glow on the chest from the scan on, brightest at each power
spark_l = light("SparkGlow", (1.0, 0.7, 0.3), radius=0.6)


def spark_fn(t):
    if t < 19.8:
        return None
    c = chest("you", t)
    if c is None:
        return None
    e = 250 + 200 * math.sin(t * 9)
    for tap in TAPS:
        e += 4000 * max(0.0, 1 - abs(t - tap["t"] - 0.2) / 0.5)
    return bl(c[:3]), e


FXL.append((spark_l, spark_fn))
# BH: the sign tears off the wall over the kid, falls, and stops on the shield dome
sign = box("FallingSign", (7.0, 3.0, 0.5), (0, 0, 0), mat("signface", (230, 70, 60), 0.4, 0.6))
C.put(sign, FXC)
sign_top = [K[0], K[1] + 13.0, R["spark"][2] - 9.0]
dome_c = [cover[0] + 0.8, K[1], cover[2] + 0.3]
DOME_R = 4.6
sign_rest = [dome_c[0], dome_c[1] + DOME_R + 0.2, dome_c[2]]


def sign_fn(t):
    B0_, B1_ = SEGS["BH"]
    if not (B0_ <= t < B1_):
        return None
    if t < 27.7:
        p, tilt = sign_top, 0
    else:
        k = ease(ramp(t, 27.7, 29.3))
        p = [sign_top[i] + (sign_rest[i] - sign_top[i]) * k for i in range(3)]
        tilt = 70 * k
    if t >= 29.3:  # it bounces once on the dome, then rests tilted
        p = list(sign_rest)
        p[1] += 1.2 * max(0.0, math.sin(min(1.0, (t - 29.3) / 0.45) * math.pi))
        tilt = 62
    return placed(p, Matrix.Rotation(math.radians(tilt), 4, "X") @ Matrix.Rotation(math.radians(18), 4, "Z"))


FX.append((sign, sign_fn))
dome = kit.sphere("Dome", 1.0, segs=48, rings=24)
dome.data.materials.append(fxmat("dome", (120, 220, 255), 4.0, 0.28))
C.put(dome, FXC)


def dome_fn(t):
    if not (29.25 <= t < SEGS["BH"][1]):
        return None
    k = ease(ramp(t, 29.25, 29.45))
    r = DOME_R * (k + 0.03 * math.sin(t * 22) * (1 - ramp(t, 29.5, 30.5)))
    return placed(dome_c, scale=(r, r, r))


FX.append((dome, dome_fn))
FXL.append((light("DomeGlow", (0.5, 0.85, 1.0), radius=3), lambda t: (bl([dome_c[0], dome_c[1] + 3, dome_c[2]]),
                                                                     6000 * (1 - 0.7 * ramp(t, 29.4, 30.6))) if 29.25 <= t < SEGS["BH"][1] else None))
# BV: the smash's ring of force and the shover's flight
ring = kit.torus("SmashRing", 1.0, 0.18, segs=48)
ring.data.materials.append(fxmat("smash", (255, 140, 60), 10.0))
C.put(ring, FXC)
smash_at = [hero_b[0] + 1.6, P[1] + 3.2, hero_b[2]]


def ring_fn(t):
    if not (35.6 <= t < 36.4):
        return None
    k = ramp(t, 35.6, 36.4)
    r = 0.5 + 9 * ease(k)
    sh = max(0.02, 1 - k)
    return placed(smash_at, Matrix.Rotation(math.radians(90), 4, "Y"), (r, r, r * sh))


FX.append((ring, ring_fn))
FXL.append((light("SmashFlash", (1.0, 0.6, 0.3), radius=2), lambda t: (bl(smash_at), 30000 * (1 - ramp(t, 35.6, 36.0)))
            if 35.6 <= t < 36.0 else None))
# C: Skylance's spears (thin bright lances from his hand that stick in the roof just behind the runner)
SPEARS = [51.0, 54.9, 58.6, 60.4]
for n, st in enumerate(SPEARS):
    sp = kit.cyl("Spear%d" % n, 0.12, 0.12, 5.0, segs=10)
    sp.data.materials.append(fxmat("spear", (170, 230, 255), 16.0))
    C.put(sp, FXC)

    def spear_fn(t, st=st):
        if not (st <= t < st + 2.2):
            return None
        src = pose_world("skylance", st)
        if src is None:
            return None
        a = np.array(src["RightHand"][:3, 3]) if "RightHand" in src else np.array(src["UpperTorso"][:3, 3])
        hit = feet("you", st + 0.35)
        if hit is None:
            return None
        b = np.array(hit) + np.array([-2.5, 0.4, 0.8])
        k = ramp(t, st, st + 0.35)
        p = a + (b - a) * k
        d = bl(b) - bl(a)
        rot = d.to_track_quat("-Z", "Y").to_matrix().to_4x4()
        return Matrix.Translation(bl(p)) @ rot
    FX.append((sp, spear_fn))
# the suit: two rings of energy climb the body, then the white flash
for n in range(2):
    sw = kit.torus("Suit%d" % n, 1.6, 0.1, segs=40)
    sw.data.materials.append(fxmat("suit", (255, 210, 120), 14.0))
    C.put(sw, FXC)

    def suit_fn(t, n=n):
        if not (64.2 <= t < 67.0):
            return None
        f = feet("you", t)
        if f is None:
            return None
        k = ((t - 64.2) * 0.9 + n * 0.5) % 1.0
        y = f[1] + 0.2 + 5.2 * k
        r = 1.0 + 0.6 * math.sin(k * math.pi) + 0.8 * ramp(t, 66.0, 67.0)
        return placed([f[0], y, f[2]], Matrix.Rotation(t * 6 + n, 4, "Z"), (r, r, r))
    FX.append((sw, suit_fn))
FXL.append((light("SuitGlow", (1.0, 0.85, 0.55), radius=1.5),
            lambda t: (bl(chest("you", t)[:3]), 800 + 30000 * ramp(t, 64.2, 66.8)) if 64.2 <= t < END and
            chest("you", t) is not None else None))


def exposure(t):
    """The white flash that ends the film (the game cuts on it to the in-engine suit snap)."""
    base = -0.55
    return base + 7.0 * ease(ramp(t, 66.0, 67.0))


# ------------------------------------------------------------------ the camera: authored shots, then clear()
BLD = DATA["buildings"]


def look_cam(pos, look, fov=55):
    return np.array(pos, float), np.array(look, float), fov


def follow(actor, t, off, look_up=2.6, lag=0.25):
    """A camera that rides with an actor: their feet smoothed over a short window, plus an offset."""
    pts = [feet(actor, t + d) for d in (-lag, -lag / 2, 0.0, lag / 2)]
    pts = [p for p in pts if p is not None]
    f = np.mean(pts, axis=0) if pts else np.array(S)
    return f + np.array(off), f + np.array([0.0, look_up, 0.0])


def sight_clear(p, look):
    """No building box on the line from p to the look (sampled; the effects and people are unblock's job)."""
    p, L = np.array(p, float), np.array(look, float)
    for k in range(1, 18):
        q = p + (L - p) * (k / 18.0) * 0.92
        if in_building(q):
            return False
    return True


def pick(cands, look):
    """The first camera spot outside every building with a clear line to the look (else the first outside one)."""
    outside = [np.array(c, float) for c in cands if not in_building(c)]
    for c in outside:
        if sight_clear(c, look):
            return c
    return outside[0] if outside else np.array(cands[0], float)


def lead(actor, t, ahead, side, up):
    """A camera a little ahead of a runner and to one side, turned back on them (the way they run)."""
    a, b = feet(actor, t - 0.2), feet(actor, t + 0.2)
    if a is None or b is None:
        return follow(actor, t, [0.0, up, ahead])
    d = np.array(b) - np.array(a)
    d[1] = 0
    n = np.linalg.norm(d)
    d = d / n if n > 1e-4 else -FW
    sd = np.array([-d[2], 0.0, d[0]])
    f, look = follow(actor, t, [0.0, 0.0, 0.0], 2.6)
    cands = [f + d * ahead + sd * s_ + np.array([0, up, 0]) for s_ in (side, -side, side * 0.4, -side * 0.4, 0.0)]
    cands += [f - d * ahead * 0.6 + sd * s_ + np.array([0, up + 2.0, 0]) for s_ in (side * 0.6, -side * 0.6)]
    return pick(cands, look), look


def in_building(p):
    for b in DATA["buildings"]:
        if abs(p[0] - b["x"]) < b["sx"] / 2 + 1.2 and abs(p[2] - b["z"]) < b["sz"] / 2 + 1.2 and b["base"] - 1 < p[1] < b["top"] + 1.2:
            return True
    return False


def head(actor, t, up=0.0):
    c = chest(actor, t)
    return np.array(c[:3]) + np.array([0.0, 1.3 + up, 0.0])


FW = np.array([face[0], 0.0, face[2]])  # toward the crowd
SIDE = np.array([-face[2], 0.0, face[0]])
STG3 = np.array(STG, float)
CR3 = np.array(CR, float)
S3 = np.array(S, float)


def shot_at(t):
    """The authored camera at film time t: (position, look target, vertical fov)."""
    if t < 4.0:  # the plaza: wide over the crowd toward the stage, a slow push in
        k = t / 4.0
        return look_cam(STG3 + FW * (46 - 10 * k) + np.array([0, 15 - 3 * k, 0]), STG3 + np.array([0, 4, 0]), 52)
    if t < 7.5:  # Crane at the podium, from the crowd's side
        return look_cam(CR3 + FW * 9.0 + SIDE * 5.5 + np.array([0, 5.2, 0]), head("crane", t), 40)
    if t < 12.8:  # along the line of the three, as each is named
        k = ease(ramp(t, 8.4, 12.2))
        tgt = np.array(FK[0]) + (np.array(FK[2]) - np.array(FK[0])) * k + np.array([0, 4.6, 0])
        return look_cam(STG3 + FW * 15 + np.array([0, 7.5, 0]) + SIDE * (k - 0.5) * 10, tgt, 44)
    if t < 16.0:  # over Crane's shoulder to the crowd
        return look_cam(CR3 - FW * 3.5 + SIDE * 2.2 + np.array([0, 6.4, 0]), S3 + np.array([0, 2, 0]), 50)
    if t < 19.6:  # the scanner wakes: low in the crowd, looking up at the rig
        return look_cam(S3 + FW * 16 + SIDE * 9.0 + np.array([0, 7.5, 0]), (np.array(SC) + S3) / 2, 60)
    if t < 21.0:  # spotted: on the rogue, close
        return look_cam(head("you", t) - FW * 4.5 + SIDE * 3.0 + np.array([0, 0.8, 0]), head("you", t), 36)
    if t < 22.6:  # "Officers?" (the other side of the podium from the first Crane shot, above the front row)
        return look_cam(CR3 + FW * 9.0 - SIDE * 5.5 + np.array([0, 5.2, 0]), head("crane", t), 40)
    if t < SEGS["A"][1]:  # the run: chasing from behind and above, down the street they just ran (always clear)
        return look_cam(*lead("you", t, -10.0, 2.5, 6.0), 58)
    b0, b1 = SEGS["BH"]
    if t < b1:
        if t < 29.2:  # the kid, and the sign coming loose above
            return look_cam(np.array(K) + np.array([9.0, 3.0, 9.0]), np.array(K) + np.array([0, 5.5 * ramp(t, 27.5, 28.4), 0]) + np.array([0, 2, -2]), 55)
        if t < 31.0:  # the dome takes it: low and wide
            return look_cam(np.array(dome_c) + np.array([10.0, 1.2, 8.0]), np.array(dome_c) + np.array([0, 3.5, 0]), 60)
        return look_cam(np.array(dome_c) + np.array([7.0, 2.6, 4.0]), head("you", t, -0.4), 44)
    v0, v1 = SEGS["BV"]
    if t < v1:
        if t < 35.6:  # over the rogue's shoulder at the man in the way (whichever shoulder sees him)
            hs = head("shover", t)
            hy = head("you", t)
            mid = (hs + hy) / 2
            d = hs - hy
            d[1] = 0
            d = d / max(np.linalg.norm(d), 1e-4)
            sd = np.array([-d[2], 0.0, d[0]])
            # side on to the two of them, a little behind the rogue and above: both in frame, nothing between
            cands = [mid - d * 2.0 + sd * k + np.array([0, 3.5, 0]) for k in (9.0, -9.0, 6.0, -6.0)]
            return look_cam(pick(cands, mid), mid + np.array([0, -0.5, 0]), 50)
        if t < 38.0:  # the flight across the street: from the street's middle, side on to the flight, on whichever
            # side has room (the first cut sat against a tower's glass)
            f = feet("shover", t)
            a0, a1 = np.array(shove_at, float), np.array(fly_to, float)
            mid = (a0 + a1) / 2
            d = a1 - a0
            d[1] = 0
            d = d / max(np.linalg.norm(d), 1e-4)
            sd = np.array([-d[2], 0.0, d[0]])
            cam_at = None
            for dist in (18.0, -18.0, 12.0, -12.0, 8.0, -8.0):
                c = mid + sd * dist + np.array([0, 5.0, 0])
                if not in_building(c):
                    cam_at = c
                    break
            if cam_at is None:
                cam_at = mid + np.array([0, 14.0, 0])
            return look_cam(cam_at, (f if f is not None else a1) + np.array([0, 2, 0]), 62)
        return look_cam(head("you", t) + np.array([4.5, -1.6, 4.0]), head("you", t), 46)
    if t < JUMP_T - 2.6:  # Patch calls: ride to the wall
        return look_cam(*lead("you", t, 9.0, 5.0, 2.6), 56)
    if t < JUMP_T:  # the wall, from below, as the rogue looks up at the roof
        # (final check 2026-11-23: looking at the roof left the rogue out of frame) the rogue low in frame, the
        # wall rising above them: aim a little over their head, close enough to read them
        w = np.array(wall, float)
        lk = w + np.array([0.0, 7.0, 0.0])
        return look_cam(pick([w + np.array(o) for o in ([-11.0, 2.2, -8.0], [11.0, 2.2, -8.0], [-11.0, 2.2, 8.0], [11.0, 2.2, 8.0], [0.0, 2.2, -13.0], [0.0, 2.2, 13.0], [-13.0, 2.5, 0.0], [13.0, 2.5, 0.0])], w + np.array([0.0, 2.5, 0.0])), lk, 64)
    if t < JUMP_T + 2.6:  # the leap: behind and below, up with them
        return look_cam(*follow("you", t, [-9.0, 1.5, 6.0], 1.5, 0.15), 66)
    if t < CHASE_END:  # the chase: side on from over the street, wide enough for Skylance behind
        # (final check 2026-11-23: the follow cameras met walls and lost the runner) the first offset outside the
        # buildings with a clear line to the runner, the authored one first
        offs = [[-4.0, 5.0, -22.0], [-11.0, 4.0, -7.0], [4.0, 5.0, -18.0], [-8.0, 6.0, 8.0], [0.0, 9.0, -12.0]]
        up, fov = 3.0, 52
        if int((t - JUMP_T) / 4.0) % 2 == 1:
            offs, up, fov = offs[1:2] + offs[:1] + offs[2:], 3.5, 60
        _, lk = follow("you", t, [0.0, 0.0, 0.0], up)
        f = lk - np.array([0.0, up, 0.0])
        return look_cam(pick([f + np.array(o) for o in offs], lk), lk, fov)
    if t < 64.0:  # cornered: low on the roof, the runner, and Skylance landing behind the camera's line
        return look_cam(np.array(corner) + np.array([5.0, 1.2, -6.0]), np.array(sky_land) + np.array([0, 3.0, 0]), 56)
    k = ease(ramp(t, 64.0, 67.5))  # the suit: an orbit in close
    a = math.radians(-60 + 120 * k)
    c = np.array(corner, float)
    return look_cam(c + np.array([9.5 * math.sin(a), 3.4 + k, -9.5 * math.cos(a)]), c + np.array([0, 3.4, 0]), 50)


MOVED = []


def clear(t, pos, look):
    """Never inside a building, the stage or a person: walk the camera toward its target until it is clear."""
    def blocked(p):
        for b in BLD:
            if abs(p[0] - b["x"]) < b["sx"] / 2 + 1.2 and abs(p[2] - b["z"]) < b["sz"] / 2 + 1.2 and b["base"] - 1 < p[1] < b["top"] + 1.2:
                return "building %s" % b.get("id")
        if abs(p[0] - STG[0]) < ST["depth"] / 2 + 0.6 and abs(p[2] - STG[2]) < ST["width"] / 2 + 0.6 and p[1] < STG[1] + 0.6:
            return "stage"
        if p[1] < GY + 0.8:
            return "ground"
        for k in CAST:
            f = feet(k, t)
            if f is not None and math.hypot(p[0] - f[0], p[2] - f[2]) < 1.8 and f[1] - 0.5 < p[1] < f[1] + 6.2:
                return "person %s" % k
        return None
    why = blocked(pos)
    if why is None:
        p = np.array(pos, float)
        L = np.array(look, float)
        for _ in range(12):  # a head right in front of the lens: rise a little over it
            hit = False
            for k in CAST:
                f = feet(k, t)
                if f is None:
                    continue
                for up in (3.0, 4.6):  # the chest and the head
                    h = np.array(f) + np.array([0, up, 0])
                    d = L - p
                    q = max(0.0, min(1.0, np.dot(h - p, d) / max(1e-6, np.dot(d, d))))
                    if q * np.linalg.norm(d) < 9 and np.linalg.norm(p + d * q - h) < 1.7 and np.linalg.norm(h - L) > 2.5:
                        hit = True
                if hit:
                    break
            if not hit:
                break
            p[1] += 0.6
        if p[1] != pos[1]:
            MOVED.append((round(t, 2), "over a head"))
        return p
    p = np.array(pos, float)
    d = np.array(look, float) - p
    for _ in range(60):
        p = p + d * 0.04
        if blocked(p) is None:
            break
    if blocked(p) is not None:  # nowhere clear on the line: lift up instead
        p = np.array(pos, float)
        while blocked(p) is not None and p[1] < 400:
            p[1] += 1.0
    MOVED.append((round(t, 2), why))
    return p


FX_NAMES = set()
OWNER = {}


def unblock(t, pos, look):
    """Anything solid right in front of the lens (a tree trunk, a lamp post, a stranger's back): the scene's own
    ray from the camera to its target; a hit within 8 studs and before 80% of the way moves the camera on past it."""
    if not OWNER:
        for key, parts in CAST.items():
            for ob, _part, _rest in parts:
                OWNER[ob.name] = key
        for ob, _fn in FX:
            FX_NAMES.add(ob.name)
    bpy.context.view_layer.update()
    dg = bpy.context.evaluated_depsgraph_get()
    p = np.array(pos, float)
    L = np.array(look, float)
    for _ in range(5):
        d = L - p
        D = float(np.linalg.norm(d))
        if D < 4.0:
            break
        u = d / D
        ok, loc, _n, _i, ob, _m = scene.ray_cast(dg, bl(p), bl(L) - bl(p), distance=D)
        if not ok:
            break
        if ob is not None and ob.name in FX_NAMES:
            break  # the effects are the shot (the dome, the falling sign, the beam): never step past them
        who = OWNER.get(ob.name) if ob is not None else None
        if who is not None:
            f = feet(who, t)
            if f is not None and math.hypot(L[0] - f[0], L[2] - f[2]) < 3.0:
                break  # the one the shot is on (an arm swinging toward the lens)
        hd = (Vector(loc) - bl(p)).length
        if hd > 8.0 or hd > D * 0.8:
            break
        step = min(hd + 1.2, D - 3.5)
        if step <= 0:
            break
        q = p + u * step
        if in_building(q):
            break  # a wall: stepping past it would put the lens inside (the shot's own pick keeps walls out)
        p = q
        MOVED.append((round(t, 2), "past %s" % (ob.name if ob else "?")))
    return p


cam = bpy.data.objects.new("FilmCam", bpy.data.cameras.new("FilmCam"))
cam.data.sensor_fit = "VERTICAL"
cam.data.clip_start = 0.2
cam.data.clip_end = 20000
cam.rotation_mode = "QUATERNION"
scene.collection.objects.link(cam)
scene.camera = cam


# ------------------------------------------------------------------ one frame: people, effects, lights, camera
P4T = P4N.T
ALL_FX = [o for o, _ in FX]


def set_frame(t):
    for key, parts in CAST.items():
        W = pose_world(key, t)
        for ob, part, rest in parts:
            if W is None or part not in W:
                ob.hide_render = W is None
                if W is None:
                    continue
                m = W.get("UpperTorso")
            else:
                m = W[part]
            ob.hide_render = False
            ob.matrix_world = Matrix((P4N @ m @ P4T @ np.array(rest)).tolist())
    for ob, fn in FX:
        m = fn(t)
        ob.hide_render = m is None
        if m is not None:
            ob.matrix_world = m
    for L, fn in FXL:
        v = fn(t)
        L.hide_render = v is None
        if v is not None:
            L.location, L.data.energy = v
    pos, look, fov = shot_at(t)
    pos = clear(t, pos, look)
    pos = unblock(t, pos, look)
    cam.location = bl(pos)
    cam.rotation_quaternion = (bl(look) - bl(pos)).to_track_quat("-Z", "Y")
    cam.data.angle_y = math.radians(fov)
    scene.view_settings.exposure = exposure(t)
    return pos, look


# ------------------------------------------------------------------ the cues for the game (art/export/intro/prologue_cues.json)
os.makedirs(os.path.join(ART, "export", "intro"), exist_ok=True)
CUES = {"fps": FPS, "length": END, "segs": SEGS, "taps": TAPS, "choice": CHOICE, "lines": LINES,
        "flash": [66.0, 67.0], "chaseEnd": round(CHASE_END, 2), "res": RES}
with open(os.path.join(ART, "export", "intro", "prologue_cues.json"), "w") as fh:
    json.dump(CUES, fh, indent=1)

# ------------------------------------------------------------------ render
scene.cycles.samples = SAMPLES
scene.render.resolution_x, scene.render.resolution_y = RES
scene.render.resolution_percentage = 100
scene.render.fps = FPS
os.makedirs(os.path.join(OUT, "frames"), exist_ok=True)
if STILLS is not None:
    todo = [(t, os.path.join(OUT, "still_%05.2f.png" % t)) for t in STILLS]
else:
    n = int(round(END * FPS))
    a, b = FRAMES if FRAMES else (0, n - 1)
    todo = [(i / FPS, os.path.join(OUT, "frames", "f_%04d.png" % i)) for i in range(a, b + 1, EVERY)]
    if LIST is not None:
        todo = [(i / FPS, os.path.join(OUT, "frames", "f_%04d.png" % i)) for i in LIST]
import time  # noqa: E402

if DRY:  # which frames the occluder check moves (the ones an earlier render may show blocked)
    moved = []
    for t, path in todo:
        before = len([m for m in MOVED if m[1].startswith("past")])
        set_frame(t)
        if len([m for m in MOVED if m[1].startswith("past")]) > before:
            moved.append(int(round(t * FPS)))
    with open(os.path.join(OUT, "unblocked.json"), "w") as fh:
        json.dump(moved, fh)
    print("prologue_film: dry run, unblock moved %d frames: %s" % (len(moved), moved[:80]))
    todo = []

for t, path in todo:
    if os.path.exists(path) and not REDO:
        continue
    c0 = time.time()
    set_frame(t)
    c1 = time.time()
    scene.render.filepath = path
    bpy.ops.render.render(write_still=True)
    print("prologue_film: t %.2f -> %s (pose %.1f s, render %.1f s)" % (t, os.path.basename(path), c1 - c0,
                                                                         time.time() - c1), flush=True)
if MOVED:
    print("prologue_film: camera moved clear at %d frames: %s" % (len(MOVED), MOVED[:40]))
print("prologue_film: done")
