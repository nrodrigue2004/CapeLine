# skybox.py: Capeline's own skybox, day and night (EL 842, nate 2026-11-23: "Maybe a better skybox could help with
# better bloom" and "the game still needs to be more cinematic... maybe the graphics/world"; "make sure the game is
# still optimized"). The sky of the prologue film (Blender's physical sky) with soft comic clouds, rendered as a
# cube from a world shader alone (no geometry): six 90-degree views, each rendered plain and with clouds; art/sky/faces.py
# keeps the clouds only away from each side face's edges, so the sky is the same whichever way Roblox orders, turns
# or mirrors its faces (the plain sky depends only on height, so every face is symmetric) and no seam can show.
# * No sun disc and no sun glow baked in: Roblox draws its own sun and moon as the day turns (WorldClient), so the
#   baked sky is lit evenly from above and the clouds have soft, sun-agnostic shading.
# * Night: a deep navy gradient with a faint warm city glow on the horizon and dim clouds; Roblox's own stars draw over
#   it (Sky.StarCount). WorldClient swaps the two at dusk and dawn (Config.World.sky).
# * Cost in game: six 1024 textures a set, nothing per frame (a Sky has no effect on the frame rate).
# Run: $HOME/tools/bpyenv/bin/python art/blender/skybox.py [--res 1024] [--samples 8]
#      -> art/sky/raw/<day|night>_<plain|clouds>_<face>.png (then python3 art/sky/faces.py)
import math
import os
import sys

import bpy

HERE = os.path.dirname(os.path.abspath(__file__))
ART = os.path.dirname(HERE)
OUT = os.path.join(ART, "sky")
ARGV = list(sys.argv)


def arg(name, default):
    return ARGV[ARGV.index(name) + 1] if name in ARGV else default


RES = int(arg("--res", "1024"))
SAMPLES = int(arg("--samples", "8"))

bpy.ops.wm.read_factory_settings(use_empty=True)
s = bpy.context.scene
s.render.engine = "CYCLES"
s.cycles.device = "CPU"
s.cycles.samples = SAMPLES
s.cycles.use_denoising = False
s.render.resolution_x, s.render.resolution_y = RES, RES
s.render.resolution_percentage = 100
s.view_settings.view_transform = "Standard"
s.view_settings.look = "None"
s.render.image_settings.file_format = "PNG"
s.render.image_settings.color_depth = "8"

cam = bpy.data.objects.new("Face", bpy.data.cameras.new("Face"))
cam.data.type = "PERSP"
cam.data.sensor_fit = "HORIZONTAL"
cam.data.angle = math.radians(90)
cam.location = (0, 0, 0)
s.collection.objects.link(cam)
s.camera = cam
# Blender is z up: the four sides look along the horizon, up and down along z (the names are Blender's own)
FACES = {
    "px": (math.radians(90), 0, math.radians(-90)),
    "nx": (math.radians(90), 0, math.radians(90)),
    "py": (math.radians(90), 0, 0),
    "ny": (math.radians(90), 0, math.radians(180)),
    # (2026-11-23 fix: a Blender camera at rest looks DOWN -z, so (0, 0, 0) is the floor view; the first build had
    # these swapped and the sky's top face showed the pale floor colour as a big flat square overhead)
    "up": (math.radians(180), 0, 0),
    "dn": (0, 0, 0),
}


def world(kind, clouds=True):
    w = bpy.data.worlds.new("Sky_" + kind)
    w.use_nodes = True
    nt = w.node_tree
    N, Lk = nt.nodes, nt.links
    for n in list(N):
        N.remove(n)
    out = N.new("ShaderNodeOutputWorld")
    bg = N.new("ShaderNodeBackground")
    Lk.new(bg.outputs["Background"], out.inputs["Surface"])
    coord = N.new("ShaderNodeTexCoord")
    sep = N.new("ShaderNodeSeparateXYZ")
    Lk.new(coord.outputs["Generated"], sep.inputs["Vector"])
    # up: the view direction's height (Generated on a world is the view direction)
    up = sep.outputs["Z"]

    def math_node(op, a, b=None, clamp=False):
        m = N.new("ShaderNodeMath")
        m.operation = op
        m.use_clamp = clamp
        for i, v in enumerate((a, b)):
            if v is None:
                continue
            if isinstance(v, (int, float)):
                m.inputs[i].default_value = v
            else:
                Lk.new(v, m.inputs[i])
        return m.outputs[0]

    def mix(fac, a, b):
        m = N.new("ShaderNodeMix")
        m.data_type = "RGBA"
        Lk.new(fac, m.inputs["Factor"])
        for sock, v in (("A", a), ("B", b)):
            if isinstance(v, tuple):
                m.inputs[sock].default_value = (*v, 1.0)
            else:
                Lk.new(v, m.inputs[sock])
        return m.outputs["Result"]

    # the sky's gradient: horizon to zenith (a smooth curve, brighter low)
    h = math_node("MAXIMUM", up, 0.0)
    g = math_node("POWER", h, 0.55)
    if kind == "day":
        horizon, zenith, below = (0.80, 0.88, 0.95), (0.16, 0.38, 0.85), (0.70, 0.76, 0.82)
    elif kind == "cloudy":  # rain, storms, snow, fog: a low grey lid of cloud (Config.Sky.cloudyFor)
        horizon, zenith, below = (0.62, 0.65, 0.70), (0.36, 0.40, 0.47), (0.50, 0.52, 0.56)
    else:
        horizon, zenith, below = (0.10, 0.10, 0.20), (0.008, 0.012, 0.04), (0.02, 0.02, 0.035)
    sky = mix(g, horizon, zenith)
    if kind == "night":
        # the city's warm glow low on the horizon
        glow = math_node("SUBTRACT", 1.0, math_node("MULTIPLY", h, 7.0), clamp=True)
        sky = mix(math_node("MULTIPLY", glow, 0.35), sky, (0.45, 0.25, 0.16))
    # below the horizon (the far haze the Atmosphere covers in game)
    dn = math_node("GREATER_THAN", up, -0.001)
    sky = mix(dn, below, sky)
    # clouds: two noise layers on the view direction projected onto a flat cloud deck (x / z, y / z)
    vec = coord.outputs["Generated"]
    proj = N.new("ShaderNodeVectorMath")
    proj.operation = "DIVIDE"
    Lk.new(vec, proj.inputs[0])
    comb = N.new("ShaderNodeCombineXYZ")
    zz = math_node("ADD", math_node("MAXIMUM", up, 0.0), 0.08)
    Lk.new(zz, comb.inputs["X"])
    Lk.new(zz, comb.inputs["Y"])
    comb.inputs["Z"].default_value = 1.0
    Lk.new(comb.outputs[0], proj.inputs[1])
    big = N.new("ShaderNodeTexNoise")
    big.inputs["Scale"].default_value = 0.85
    big.inputs["Detail"].default_value = 6.0
    big.inputs["Roughness"].default_value = 0.55
    Lk.new(proj.outputs[0], big.inputs["Vector"])
    fine = N.new("ShaderNodeTexNoise")
    fine.inputs["Scale"].default_value = 5.0
    fine.inputs["Detail"].default_value = 3.0
    Lk.new(proj.outputs[0], fine.inputs["Vector"])
    n = math_node("ADD", math_node("MULTIPLY", big.outputs["Fac"], 0.8), math_node("MULTIPLY", fine.outputs["Fac"], 0.2))
    # comic clouds: a soft but firm edge (a narrow smoothstep), thinning toward the zenith and gone below the deck
    ramp = N.new("ShaderNodeMapRange")
    ramp.interpolation_type = "SMOOTHSTEP"
    ramp.inputs["From Min"].default_value = 0.42 if kind == "cloudy" else 0.5
    ramp.inputs["From Max"].default_value = 0.52 if kind == "cloudy" else 0.57
    Lk.new(n, ramp.inputs["Value"])
    band = N.new("ShaderNodeMapRange")
    band.interpolation_type = "SMOOTHSTEP"
    band.inputs["From Min"].default_value = 0.0
    band.inputs["From Max"].default_value = 0.08
    Lk.new(up, band.inputs["Value"])
    top = N.new("ShaderNodeMapRange")
    top.interpolation_type = "SMOOTHSTEP"
    top.inputs["From Min"].default_value = 0.95
    top.inputs["From Max"].default_value = 0.6
    Lk.new(up, top.inputs["Value"])
    cover = math_node("MULTIPLY", math_node("MULTIPLY", ramp.outputs["Result"], band.outputs["Result"]),
                      top.outputs["Result"])
    # shading: lighter tops, a cooler belly (the denser noise is the cloud's core)
    core = N.new("ShaderNodeMapRange")
    core.inputs["From Min"].default_value = 0.56
    core.inputs["From Max"].default_value = 0.75
    Lk.new(n, core.inputs["Value"])
    if kind == "day":
        lit, shade = (1.0, 0.99, 0.96), (0.70, 0.76, 0.88)
        amount = 0.92
    elif kind == "cloudy":
        lit, shade = (0.70, 0.72, 0.76), (0.40, 0.42, 0.48)
        amount = 0.95
    else:
        lit, shade = (0.16, 0.16, 0.24), (0.06, 0.06, 0.11)
        amount = 0.75
    cloud = mix(core.outputs["Result"], lit, shade)
    col = mix(math_node("MULTIPLY", cover, amount if clouds else 0.0), sky, cloud)
    Lk.new(col, bg.inputs["Color"])
    bg.inputs["Strength"].default_value = 1.0
    return w


RAW = os.path.join(OUT, "raw")
os.makedirs(RAW, exist_ok=True)
for kind in ("day", "night", "cloudy"):
    for clouds in (False, True):
        s.world = world(kind, clouds)
        for face, rot in FACES.items():
            if clouds and face in ("up", "dn"):
                continue  # the top and the bottom stay plain (no clouds that high, none below)
            cam.rotation_euler = rot
            s.render.filepath = os.path.join(RAW, "%s_%s_%s.png" % (kind, "clouds" if clouds else "plain", face))
            bpy.ops.render.render(write_still=True)
    print("skybox: %s done" % kind, flush=True)
