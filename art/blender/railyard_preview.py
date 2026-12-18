# railyard_preview.py: run by railyard.py --preview (in its namespace: LOOKS, INFO, kit, the studs helpers). Renders
# the rail yard as the game builds lane 1's (art/export/railyard/layout.json, from `lune run art/railyard/layout.luau`):
# every box it keeps in its kit texture and tint, the looks over the boxes they hide (the tram carriages from
# art/export/Vehicles.fbx with their baked maps, the street props from art/export/Street.fbx), the dressing, the
# lamps' lights and the signs' lettering, two heroes for scale. Shots from where a player stands: the tunnel mouth,
# the duel at ground level, the footbridge, the far end looking back, high over the yard, and every look side by side.
FAST = "--fast" in sys.argv
OUTDIR = sys.argv[sys.argv.index("--out") + 1] if "--out" in sys.argv else None
ONLY = sys.argv[sys.argv.index("--only") + 1] if "--only" in sys.argv else None
with open(os.path.join(kit.ROOT, "export", "railyard", "layout.json")) as f:
    LAY = json.load(f)
for look in LOOKS.values():
    for ob in look.values():
        ob.hide_render = True
sc = bpy.context.scene
sc.render.engine = "CYCLES"
sc.cycles.device = "CPU"
sc.cycles.samples = 10 if FAST else 64
sc.cycles.use_denoising = True
sc.cycles.max_bounces = 4
sc.render.resolution_x, sc.render.resolution_y = (640, 360) if FAST else (1280, 720)
sc.view_settings.view_transform = "AgX"
try:
    sc.view_settings.look = "AgX - Base Contrast"
except Exception:
    pass
world = bpy.data.worlds.new("Sky")
world.use_nodes = True
nt = world.node_tree
bg = nt.nodes["Background"]
try:
    sky = nt.nodes.new("ShaderNodeTexSky")
    sky.sun_elevation = math.radians(48)
    sky.sun_rotation = math.radians(200)
    nt.links.new(sky.outputs["Color"], bg.inputs["Color"])
    bg.inputs["Strength"].default_value = 0.22
except Exception:
    bg.inputs["Color"].default_value = (0.5, 0.68, 0.95, 1)
    bg.inputs["Strength"].default_value = 0.8
sc.world = world
sun = bpy.data.objects.new("Sun", bpy.data.lights.new("Sun", "SUN"))
sun.data.energy = 3.2
sun.data.angle = math.radians(4)
sun.data.color = (1.0, 0.95, 0.86)
# (Roblox -z down the yard is Blender +y): a high afternoon sun from over the west wall, so both the floor and the
# east wall's faces catch it
sun.rotation_euler = (math.radians(34), math.radians(-28), math.radians(20))
sc.collection.objects.link(sun)


def lin(c):
    c = c / 255
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


ROUGH = {"Wood": 0.75, "WoodPlanks": 0.75, "Fabric": 0.9, "Glass": 0.05, "Slate": 0.85, "Pavement": 0.9,
         "Pebble": 0.95, "Brick": 0.85, "Concrete": 0.9, "Limestone": 0.8, "Metal": 0.4, "CorrodedMetal": 0.75,
         "DiamondPlate": 0.4, "SmoothPlastic": 0.45}
METAL = {"Metal": 0.75, "DiamondPlate": 0.8, "CorrodedMetal": 0.35}
MATS = {}


def _tex_coords(m):
    n = m.node_tree.nodes
    tc = n.new("ShaderNodeTexCoord")
    return tc.outputs["Object"]


# Roblox's own material textures, shown with the closest kit texture (the game draws the real ones)
LIKE = {"Brick": "Brickwork", "Concrete": "Concrete", "Limestone": "Ashlar", "WoodPlanks": "Planks",
        "DiamondPlate": "SteelPlate"}


def mat(rgb, kind="SmoothPlastic", alpha=0.0, glow=0.0):
    if kind in LIKE and not alpha and not glow:
        return kitmat(LIKE[kind], rgb, 1.15)  # (a mesh's own colour, not a kit tint: kept near as it is)
    key = (tuple(int(c) for c in rgb), kind, round(alpha, 2), glow)
    if key in MATS:
        return MATS[key]
    m = bpy.data.materials.new("m%d" % len(MATS))
    m.use_nodes = True
    n, ln = m.node_tree.nodes, m.node_tree.links
    p = n["Principled BSDF"]
    col = (lin(rgb[0]), lin(rgb[1]), lin(rgb[2]), 1)
    p.inputs["Base Color"].default_value = col
    p.inputs["Roughness"].default_value = ROUGH.get(kind, 0.5)
    p.inputs["Metallic"].default_value = METAL.get(kind, 0.0)
    # a hint of each Roblox material's own texture (the game draws the real ones): bricks, grain, grit
    tc = n.new("ShaderNodeTexCoord")
    if kind == "Brick":
        bt = n.new("ShaderNodeTexBrick")
        bt.inputs["Scale"].default_value = 0.6
        bt.inputs["Mortar Size"].default_value = 0.03
        bt.inputs["Color1"].default_value = col
        bt.inputs["Color2"].default_value = (col[0] * 0.82, col[1] * 0.8, col[2] * 0.8, 1)
        bt.inputs["Mortar"].default_value = (0.5, 0.48, 0.45, 1)
        ln.new(tc.outputs["Object"], bt.inputs["Vector"])
        ln.new(bt.outputs["Color"], p.inputs["Base Color"])
    elif kind == "Pebble":
        # gravel: Voronoi cells of stones a few tenths of a stud across, light and dark (Roblox's Pebble in the game)
        vo = n.new("ShaderNodeTexVoronoi")
        vo.inputs["Scale"].default_value = 3.2
        ln.new(tc.outputs["Object"], vo.inputs["Vector"])
        mix = n.new("ShaderNodeMix")
        mix.data_type = "RGBA"
        mix.inputs["A"].default_value = (col[0] * 0.55, col[1] * 0.55, col[2] * 0.55, 1)
        mix.inputs["B"].default_value = (min(1, col[0] * 1.35), min(1, col[1] * 1.35), min(1, col[2] * 1.3), 1)
        ln.new(vo.outputs["Color"], mix.inputs["Factor"])
        ln.new(mix.outputs["Result"], p.inputs["Base Color"])
        bump = n.new("ShaderNodeBump")
        bump.inputs["Strength"].default_value = 0.6
        ln.new(vo.outputs["Distance"], bump.inputs["Height"])
        ln.new(bump.outputs["Normal"], p.inputs["Normal"])
    elif kind in ("Concrete", "Limestone", "CorrodedMetal", "Slate", "Wood", "WoodPlanks"):
        nz = n.new("ShaderNodeTexNoise")
        nz.inputs["Scale"].default_value = {"Pebble": 9.0, "Wood": 3.0, "WoodPlanks": 3.0}.get(kind, 1.6)
        nz.inputs["Detail"].default_value = 6.0
        mix = n.new("ShaderNodeMix")
        mix.data_type = "RGBA"
        mix.inputs["A"].default_value = (col[0] * 0.72, col[1] * 0.72, col[2] * 0.72, 1)
        mix.inputs["B"].default_value = (min(1, col[0] * 1.12), min(1, col[1] * 1.12), min(1, col[2] * 1.12), 1)
        ln.new(tc.outputs["Object"], nz.inputs["Vector"])
        ln.new(nz.outputs["Fac"], mix.inputs["Factor"])
        ln.new(mix.outputs["Result"], p.inputs["Base Color"])
        bump = n.new("ShaderNodeBump")
        bump.inputs["Strength"].default_value = 0.25
        ln.new(nz.outputs["Fac"], bump.inputs["Height"])
        ln.new(bump.outputs["Normal"], p.inputs["Normal"])
    if kind == "Neon" or glow:
        p.inputs["Emission Color"].default_value = col
        p.inputs["Emission Strength"].default_value = glow or 4.0
    if alpha > 0:
        p.inputs["Alpha"].default_value = max(0.05, 1 - alpha)
    MATS[key] = m
    return m


KITMATS = {}


def kitmat(name, rgb, gain=1.6):
    """A kit texture (art/export/city/<name>_*.png) box-projected at its tile size, tinted (the game's variants
    multiply the part's colour)."""
    key = (name, tuple(rgb), gain)
    if key in KITMATS:
        return KITMATS[key]
    path = os.path.join(kit.ROOT, "export", "city", name + "_Color.png")
    if not os.path.exists(path):
        return mat(rgb, "Concrete")
    m = bpy.data.materials.new("k_" + name)
    m.use_nodes = True
    n, ln = m.node_tree.nodes, m.node_tree.links
    p = n["Principled BSDF"]
    tc = n.new("ShaderNodeTexCoord")
    mp = n.new("ShaderNodeMapping")
    s = 1.0 / float(LAY["tiles"].get(name, 8))
    mp.inputs["Scale"].default_value = (s, s, s)
    ln.new(tc.outputs["Object"], mp.inputs["Vector"])
    im = n.new("ShaderNodeTexImage")
    im.image = bpy.data.images.load(path, check_existing=True)
    im.projection = "BOX"
    im.projection_blend = 0.2
    ln.new(mp.outputs["Vector"], im.inputs["Vector"])
    mul = n.new("ShaderNodeMix")
    mul.data_type = "RGBA"
    mul.blend_type = "MULTIPLY"
    mul.inputs["Factor"].default_value = 1.0
    mul.inputs["B"].default_value = (lin(rgb[0]) * gain, lin(rgb[1]) * gain, lin(rgb[2]) * gain, 1)
    ln.new(im.outputs["Color"], mul.inputs["A"])
    ln.new(mul.outputs["Result"], p.inputs["Base Color"])
    rpath = os.path.join(kit.ROOT, "export", "city", name + "_Roughness.png")
    if os.path.exists(rpath):
        ri = n.new("ShaderNodeTexImage")
        ri.image = bpy.data.images.load(rpath, check_existing=True)
        ri.image.colorspace_settings.name = "Non-Color"
        ri.projection = "BOX"
        ln.new(mp.outputs["Vector"], ri.inputs["Vector"])
        ln.new(ri.outputs["Color"], p.inputs["Roughness"])
    npath = os.path.join(kit.ROOT, "export", "city", name + "_Normal.png")
    if os.path.exists(npath):
        ni = n.new("ShaderNodeTexImage")
        ni.image = bpy.data.images.load(npath, check_existing=True)
        ni.image.colorspace_settings.name = "Non-Color"
        ni.projection = "BOX"
        nm = n.new("ShaderNodeNormalMap")
        ln.new(mp.outputs["Vector"], ni.inputs["Vector"])
        ln.new(ni.outputs["Color"], nm.inputs["Color"])
        ln.new(nm.outputs["Normal"], p.inputs["Normal"])
    KITMATS[key] = m
    return m


SHOWN = []


def keep(o):
    o.hide_render = False
    SHOWN.append(o)
    return o


def world_obj(ob, at, ry):
    """Place an object built about a foot point at a Roblox position, turned ry degrees about up."""
    ob.matrix_world = Matrix.Translation(Vector(rb(*at))) @ Matrix.Rotation(math.radians(ry or 0), 4, "Z")


def place_look(pl):
    look = pl["look"]
    tint = pl.get("tint") or {}
    if look in LOOKS:
        for name, ob in LOOKS[look].items():
            rgb, kind, alpha = INFO[name]
            cp = keep(copy(ob))
            world_obj(cp, pl["at"], pl.get("ry"))
            cp.data.materials.clear()
            cp.data.materials.append(mat(tint.get(name, rgb), kind, alpha))
    elif look in EXTERN:
        for name, (ob, fit) in EXTERN[look].items():
            cp = keep(copy(ob))
            off = fit["offset"]
            world_obj(cp, pl["at"], pl.get("ry"))
            cp.matrix_world = cp.matrix_world @ Matrix.Translation(Vector(rb(*off)))
            cp.data.materials.clear()
            cp.data.materials.append(tram_mat(tint.get(name, fit["color"]), fit))


# ---------------------------------------------------------------- the tram carriages (Config.VehicleArt Tram) and
# the street props, from their exported FBX files: each mesh centred, sized as its fit table says
EXTERN = {}
PROPS = {}


def import_fbx(path, names):
    before = set(bpy.data.objects)
    bpy.ops.import_scene.fbx(filepath=path)
    got = {}
    for ob in set(bpy.data.objects) - before:
        base = ob.name.split(".")[0]
        if ob.type != "MESH" or base not in names:
            bpy.data.objects.remove(ob, do_unlink=True)
            continue
        ob.data.transform(ob.matrix_world)
        ob.matrix_world = Matrix.Identity(4)
        vs = [v.co for v in ob.data.vertices]
        lo = Vector((min(v.x for v in vs), min(v.y for v in vs), min(v.z for v in vs)))
        hi = Vector((max(v.x for v in vs), max(v.y for v in vs), max(v.z for v in vs)))
        ob.data.transform(Matrix.Translation(-(lo + hi) / 2))
        ob.hide_render = True
        got[base] = ob
    return got


def fit_to(ob, size):
    """Scale an imported mesh to its fit size (x, up, z in studs: Blender x, z, y), turning it a quarter if the
    import came in with x and depth swapped."""
    vs = [v.co for v in ob.data.vertices]
    d = Vector((max(v.x for v in vs) - min(v.x for v in vs), max(v.y for v in vs) - min(v.y for v in vs),
                max(v.z for v in vs) - min(v.z for v in vs)))
    want = (size[0], size[2], size[1])
    if abs(d.x - want[0]) > abs(d.y - want[0]) + 0.5 and abs(d.y - want[1]) > abs(d.x - want[1]) + 0.5:
        ob.data.transform(Matrix.Rotation(math.pi / 2, 4, "Z"))
        d = Vector((d.y, d.x, d.z))
    ob.data.transform(Matrix.Diagonal((want[0] / max(d.x, 1e-3), want[1] / max(d.y, 1e-3), want[2] / max(d.z, 1e-3), 1)))


TRAMMAP = os.path.join(kit.ROOT, "export", "vehicles", "Tram_Color.png")


def tram_mat(rgb, fit):
    if not fit.get("maps") or not os.path.exists(TRAMMAP):
        return mat(rgb, fit.get("mat") or "SmoothPlastic", fit.get("alpha") or 0)
    key = ("tram", tuple(rgb))
    if key in MATS:
        return MATS[key]
    m = bpy.data.materials.new("tram")
    m.use_nodes = True
    n, ln = m.node_tree.nodes, m.node_tree.links
    p = n["Principled BSDF"]
    im = n.new("ShaderNodeTexImage")
    im.image = bpy.data.images.load(TRAMMAP, check_existing=True)
    mix = n.new("ShaderNodeMix")
    mix.data_type = "RGBA"
    mix.inputs["A"].default_value = (lin(rgb[0]), lin(rgb[1]), lin(rgb[2]), 1)
    ln.new(im.outputs["Alpha"], mix.inputs["Factor"])
    ln.new(im.outputs["Color"], mix.inputs["B"])
    ln.new(mix.outputs["Result"], p.inputs["Base Color"])
    p.inputs["Roughness"].default_value = 0.4
    MATS[key] = m
    return m


def lua_table(path, look):
    """The fit rows of one look from a generated config (size, offset, color, mat, alpha, maps) by a small parse."""
    import re
    text = open(path).read()
    i = text.index("\t%s = {" % look)
    j = text.index("\n\t},", i)
    out = {}
    for mm in re.finditer(r"(\w+) = \{\s*size = \{ ([^}]*) \},\s*offset = \{ ([^}]*) \},\s*color = \{ ([^}]*) \},\s*mat = \"(\w+)\"([^}]*)\}",
                          text[i:j]):
        name = mm.group(1)
        rest = mm.group(6)
        out[name] = {
            "size": [float(v) for v in mm.group(2).split(",")],
            "offset": [float(v) for v in mm.group(3).split(",")],
            "color": [int(v) for v in mm.group(4).split(",")],
            "mat": mm.group(5),
            "alpha": float(re.search(r"alpha = ([\d.]+)", rest).group(1)) if "alpha" in rest else 0,
            "maps": "maps = true" in rest,
        }
    return out


TRAMFIT = lua_table(os.path.join(kit.ROOT, "..", "src", "config", "VehicleArt.luau"), "Tram")
got = import_fbx(os.path.join(kit.ROOT, "export", "Vehicles.fbx"), set(TRAMFIT))
EXTERN["Tram"] = {}
for name, f_ in TRAMFIT.items():
    if name in got:
        fit_to(got[name], f_["size"])
        EXTERN["Tram"][name] = (got[name], f_)
streetfit = {}
for pr in LAY["props"]:
    for piece in pr["pieces"]:
        streetfit[piece] = None
SA = open(os.path.join(kit.ROOT, "..", "src", "config", "StreetArt.luau")).read()
import re as _re
for piece in list(streetfit):
    mm = _re.search(r"\b%s = \{ size = \{ ([^}]*) \}, offset = \{ ([^}]*) \}" % piece, SA)
    if mm:
        streetfit[piece] = ([float(v) for v in mm.group(1).split(",")], [float(v) for v in mm.group(2).split(",")])
gotp = import_fbx(os.path.join(kit.ROOT, "export", "Street.fbx"), set(streetfit))
for piece, ob in gotp.items():
    if streetfit.get(piece):
        fit_to(ob, streetfit[piece][0])
        PROPS[piece] = (ob, streetfit[piece][1])


def draw_prop(pr):
    for piece, v in pr["pieces"].items():
        if piece not in PROPS:
            continue
        ob, off = PROPS[piece]
        cp = keep(copy(ob))
        world_obj(cp, pr["at"], pr.get("ry"))
        cp.matrix_world = cp.matrix_world @ Matrix.Translation(Vector(rb(*off)))
        cp.data.materials.clear()
        cp.data.materials.append(mat(v["color"], v["mat"]))


def sign_text(text, at, size, ry, color):
    cu = bpy.data.curves.new("sign", "FONT")
    cu.body = text
    cu.align_x = "CENTER"
    cu.align_y = "CENTER"
    try:
        cu.font = bpy.data.fonts.load("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", check_existing=True)
    except Exception:
        pass
    cu.size = min(size[1] * 0.62, size[0] * 0.92 / (0.68 * max(1, len(text))))
    cu.extrude = 0.02
    ob = keep(bpy.data.objects.new("sign", cu))
    sc.collection.objects.link(ob)
    # the face is the board's -z side (PocketDress: ry 0 faces -z); Blender text faces +z before the turn
    M = Matrix.Translation(Vector(rb(*at))) @ Matrix.Rotation(math.radians(ry or 0), 4, "Z")
    # (turned to face Roblox -z, the board's face, reading left to right from in front of it)
    ob.matrix_world = (M @ Matrix.Translation(Vector(rb(0, 0, -size[2] / 2 - 0.05)))
                       @ Matrix.Rotation(math.radians(180), 4, "Z") @ Matrix.Rotation(math.radians(90), 4, "X"))
    ob.data.materials.append(mat(color, "SmoothPlastic", glow=0.6))


def draw_box(b):
    sx, sy, sz = b["size"]
    x, y, z = b["at"]
    if b.get("shape") == "ball":
        ob = kit.sphere("bx", r=max(sx, sy, sz) / 2, at=(0, 0, 0), segs=12, rings=8)
    elif b.get("shape") == "cylinder":
        ob = kit.cyl("bx", sx / 2, sx / 2, sy, at=(0, 0, 0), segs=20)
    else:
        ob = kit.box("bx", sx, sz, sy, at=(0, 0, 0))
    keep(ob)
    world_obj(ob, b["at"], b.get("ry"))
    if b.get("glow"):
        ob.data.materials.append(mat(b["color"], "Neon", glow=6.0))
    elif b.get("kit"):
        # (CityBuilder: a kit the city's tinted table leaves out shows its texture as drawn, on white)
        rgb = b["color"] if b["kit"] in LAY.get("tinted", {}) else (180, 180, 180)
        ob.data.materials.append(kitmat(b["kit"], rgb))
    else:
        ob.data.materials.append(mat(b["color"], b.get("mat") or "SmoothPlastic"))
    if b.get("sign"):
        sign_text(b["sign"], b["at"], b["size"], b.get("ry"), b.get("ink") or (255, 246, 220))


def hero(x, y, z, yaw=0, suit=(60, 120, 220), cape=None):
    """A blocky 5-stud hero for scale (and a cape for the villain)."""
    parts = (((2, 2, 1), (0, 3.0, 0), suit), ((1.2, 1.2, 1.2), (0, 4.6, 0), SKIN),
             ((0.95, 2, 1), (-0.5, 1.0, 0), (40, 50, 90)), ((0.95, 2, 1), (0.5, 1.0, 0), (40, 50, 90)),
             ((1, 2, 1), (-1.5, 3.0, 0), suit), ((1, 2, 1), (1.5, 3.0, 0), suit))
    for (s_, c, rgb) in parts:
        o = kit.box("hero", s_[0], s_[2], s_[1], at=rb(*c))
        move(o, x, y, z, yaw)
        keep(o).data.materials.append(mat(rgb))
    if cape:
        o = kit.box("cape", 2.2, 0.2, 3.4, at=rb(0, 2.5, 0.7))
        move(o, x, y, z, yaw)
        keep(o).data.materials.append(mat(cape, "Fabric"))


def build_yard():
    drawn = set(pl["i"] for pl in LAY["art"] if pl["look"] in LOOKS or pl["look"] in EXTERN)
    for b in LAY["boxes"]:
        if b.get("tag") == "ceiling" and b.get("mat") == "Glass":
            continue
        if b.get("art") in drawn:
            continue
        if b.get("tier", 1) > 3:
            continue
        draw_box(b)
    for pl in LAY["art"]:
        place_look(pl)
    for pr in LAY["props"]:
        draw_prop(pr)
    for li in LAY["lights"]:
        L_ = bpy.data.lights.new("lamp", "POINT")
        c = li["color"] or (255, 230, 180)
        L_.color = (c[0] / 255, c[1] / 255, c[2] / 255)
        L_.energy = 900 if li["range"] > 30 else 300
        L_.shadow_soft_size = 0.6
        o = keep(bpy.data.objects.new("lamp", L_))
        sc.collection.objects.link(o)
        o.location = Vector(rb(*li["at"]))
    Y = LAY["yard"]
    # the hero coming out of the tunnel and Skylance (the villain: a white and gold flyer with a cape) facing off
    hero(0, 0, -36, yaw=0)
    hero(4, 0, -58, yaw=180, suit=(236, 232, 222), cape=(220, 170, 50))
    hero(-8, Y["bridge"], -Y["depth"] / 2 - 2, yaw=90, suit=(210, 70, 60))


build_yard()
W_, D_ = LAY["yard"]["width"], LAY["yard"]["depth"]
# name: camera from, to (Roblox studs from the tunnel's end on the floor), lens
SHOTS = [
    ("mouth", (2, 6, 14), (0, 8, -60), 24),
    ("duel", (-7, 7, -24), (3, 5, -62), 30),
    ("wide", (24, 56, -4), (-4, 0, -80), 22),
    ("bridge", (-6, 31.5, -71), (10, 4, -30), 22),
    ("far", (-6, 9, -128), (2, 12, -10), 24),
    ("cover", (10, 5, -104), (-16, 4, -58), 24),
    ("end", (-4, 8, -44), (2, 10, -140), 24),
]
CAPTIONS = {
    "mouth": "Out of the tunnel: the yard opens up", "duel": "The duel at ground level (camera height)",
    "wide": "The whole yard from over the portal", "bridge": "From the footbridge: the second level",
    "far": "The far end looking back at the portal", "cover": "Cover: carriages, wagons, cabinets",
    "end": "The far end: buffers, cabin, the old sealed portal", "gallery": "Every rail yard piece",
}
made = []
for (shot, frm, to, lens) in SHOTS:
    if ONLY and ONLY not in shot:
        continue
    cam = keep(kit.camera(rb(*frm), rb(*to), lens=lens))
    cam.data.clip_end = 3000
    out = os.path.join(kit.ROOT, "preview", "railyard_%s.png" % shot)
    kit.render(out)
    made.append((shot, out))
    bpy.data.objects.remove(cam, do_unlink=True)
    SHOWN.remove(cam)

# ---------------------------------------------------------------- every look side by side
if not ONLY or "gallery" in ONLY:
    for o in SHOWN:
        bpy.data.objects.remove(o, do_unlink=True)
    SHOWN.clear()
    order = ["RyTrack", "RyBuffer", "RyWagon", "RyFlatcar", "RySignal", "RyCabin", "RyCabinet", "RyPortal",
             "RyPortalSealed"]
    x = -60.0
    for look in order:
        vs = [v.co for ob in LOOKS[look].values() for v in ob.data.vertices]
        w = max(v.x for v in vs) - min(v.x for v in vs)
        place_look({"look": look, "at": [x + w / 2, 0, 0], "ry": 30})
        x += w + 4
    place_look({"look": "RyGantry", "at": [0, 0, 34], "ry": 0})
    place_look({"look": "RyFootbridge", "at": [0, 12, 50], "ry": 0})
    g = keep(kit.box("ground", 400, 400, 0.4, at=(0, 0, -0.2)))
    g.data.materials.append(mat((96, 98, 104), "Concrete"))
    hero(-50, 0, -8)
    cam = keep(kit.camera(rb(-4, 30, -62), rb(-4, 4, 16), lens=24))
    cam.data.clip_end = 3000
    out = os.path.join(kit.ROOT, "preview", "railyard_gallery.png")
    kit.render(out)
    made.append(("gallery", out))

if not ONLY:
    args = json.dumps([[CAPTIONS[s_], p_] for (s_, p_) in made])
    sheet = os.path.join(kit.ROOT, "preview", "railyard.png")
    code = (
        "import json,sys\n"
        "from PIL import Image, ImageDraw, ImageFont\n"
        "shots=json.loads(sys.argv[1]); out=sys.argv[2]\n"
        "ims=[Image.open(p).convert('RGB') for _,p in shots]\n"
        "w,h=ims[0].size; w,h=w//2,h//2; ims=[i.resize((w,h)) for i in ims]; cols=2; rows=(len(ims)+cols-1)//cols; bar=40\n"
        "sheet=Image.new('RGB',(cols*w,rows*(h+bar)),(24,26,32)); d=ImageDraw.Draw(sheet)\n"
        "try:\n f=ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf',20)\n"
        "except Exception:\n f=ImageFont.load_default()\n"
        "for i,(im,(cap,_)) in enumerate(zip(ims,shots)):\n"
        " x=(i%cols)*w; y=(i//cols)*(h+bar); sheet.paste(im,(x,y+bar)); d.text((x+12,y+8),cap,fill=(255,236,150),font=f)\n"
        "sheet.save(out)\n"
    )
    subprocess.run(["python3", "-c", code, args, sheet], check=True)
    print("preview:", sheet)
if OUTDIR:
    os.makedirs(OUTDIR, exist_ok=True)
    for (_, p_) in made:
        shutil.copy(p_, OUTDIR)
    if not ONLY:
        shutil.copy(os.path.join(kit.ROOT, "preview", "railyard.png"), OUTDIR)
