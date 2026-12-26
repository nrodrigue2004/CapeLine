"""greybox.py: draws a world's grey boxes (from greybox.luau) with Cycles.
  ~/tools/bpyenv/bin/python art/map/greybox.py <world.json> <out.png> top|air|street [px] [samples] [cx cz tx tz height]
"top" is straight down at a fixed scale (so two maps compare), "air" a wide view from the south."""
import sys, json, math
import numpy as np
import bpy

src, out, view = sys.argv[1:4]
px = int(sys.argv[4]) if len(sys.argv) > 4 else 1400
samples = int(sys.argv[5]) if len(sys.argv) > 5 else 24
cam = [float(v) for v in sys.argv[6:]]
W = json.load(open(src))
HALF = W["half"]
COL = {1: (.62, .63, .66), 2: (.10, .10, .115), 3: (.40, .40, .41), 4: (.17, .27, .12), 5: (.62, .53, .36),
       6: (.05, .17, .27), 7: (.45, .42, .40), 8: (.42, .36, .15), 9: (.09, .19, .07)}
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
B = np.array([b for b in W["boxes"]], dtype=np.float64)
C = np.array([[-1, -1, -1], [1, -1, -1], [1, 1, -1], [-1, 1, -1], [-1, -1, 1], [1, -1, 1], [1, 1, 1], [-1, 1, 1]]) / 2
F = np.array([[0, 3, 2, 1], [4, 5, 6, 7], [0, 1, 5, 4], [1, 2, 6, 5], [2, 3, 7, 6], [3, 0, 4, 7]])
for k, col in COL.items():
    sel = B[B[:, 0] == k]
    if not len(sel):
        continue
    n = len(sel)
    size = sel[:, [4, 6, 5]]
    v = C[None] * size[:, None, :]
    a = -np.radians(sel[:, 8])
    x = v[..., 0] * np.cos(a)[:, None] - v[..., 1] * np.sin(a)[:, None]
    y = v[..., 0] * np.sin(a)[:, None] + v[..., 1] * np.cos(a)[:, None]
    v = np.stack([x + sel[:, 1:2], -(y + sel[:, 3:4]), v[..., 2] + sel[:, 2:3]], -1).reshape(-1, 3)
    f = (F[None, :, ::-1] + 8 * np.arange(n)[:, None, None]).reshape(-1, 4)
    me = bpy.data.meshes.new(str(k))
    me.vertices.add(len(v)); me.vertices.foreach_set("co", v.ravel())
    me.loops.add(f.size); me.loops.foreach_set("vertex_index", f.ravel())
    me.polygons.add(len(f)); me.polygons.foreach_set("loop_start", np.arange(0, f.size, 4))
    me.update()
    m = bpy.data.materials.new(str(k)); m.use_nodes = True
    p = m.node_tree.nodes["Principled BSDF"]
    p.inputs["Base Color"].default_value = (*col, 1); p.inputs["Roughness"].default_value = .25 if k == 6 else .85
    me.materials.append(m)
    sc.collection.objects.link(bpy.data.objects.new(str(k), me))
# the open sea under everything
bpy.ops.mesh.primitive_plane_add(size=60000, location=(0, 0, -9))
m = bpy.data.materials.new("sea"); m.use_nodes = True
m.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (.05, .17, .27, 1)
bpy.context.object.data.materials.append(m)
sun = bpy.data.lights.new("sun", "SUN"); sun.energy = 3.6; sun.angle = .02
so = bpy.data.objects.new("sun", sun); so.rotation_euler = (math.radians(48), 0, math.radians(-38)); sc.collection.objects.link(so)
w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True
w.node_tree.nodes["Background"].inputs[0].default_value = (.55, .68, .85, 1); w.node_tree.nodes["Background"].inputs[1].default_value = .75
cd = bpy.data.cameras.new("c"); co = bpy.data.objects.new("c", cd); sc.collection.objects.link(co); sc.camera = co
cd.clip_end = 60000
from mathutils import Vector
if view == "top":
    cd.type = "ORTHO"; cd.ortho_scale = 8800; co.location = (0, 0, 6000)
    rx, ry = px, px
else:
    cx, cz, tx, tz, h = cam if cam else (0, 6400, 0, 300, 3300)
    co.location = (cx, -cz, h)
    co.rotation_euler = (Vector((tx, -tz, 60)) - co.location).to_track_quat("-Z", "Y").to_euler()
    cd.lens = 30
    rx, ry = px, px * 9 // 16
sc.render.engine = "CYCLES"; sc.cycles.samples = samples; sc.cycles.use_denoising = True
sc.cycles.max_bounces = 2
sc.render.resolution_x, sc.render.resolution_y = rx, ry
sc.view_settings.view_transform = "AgX"; sc.view_settings.exposure = .3
sc.render.filepath = out
bpy.ops.render.render(write_still=True)
