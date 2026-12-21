"""Closes the holes of a rigged model without changing how it looks: a closed skin a little smaller than the animal is
put inside it, so a gap shows hide and not sky. The outer faces, their UVs and the texture stay as they are, so the
coats painted for that texture still fit; only the model has to be uploaded again.

    blender -b <creature>/rig/rig_full.blend -P backing.py -- <out folder>

Writes <out>/rig/rig_full.blend for export_game.py."""
import os
import sys

import bpy
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree
from mathutils.geometry import barycentric_transform
from mathutils.kdtree import KDTree

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from close_skin import Cells, shrunk  # noqa: E402
from variant import base_image, pixels, samples  # noqa: E402

VOXEL = 0.0065  # the closed skin's grain, model units (a rhino is 0.96 long)
INSET = 0.007  # how far inside the hide it sits, on top of one cell (which drops horn tips and the like, so
# nothing turns inside out and pokes through)
TRIS = 5000

out = os.path.abspath(sys.argv[sys.argv.index("--") + 1])
body, arm = bpy.data.objects["body"], bpy.data.objects["rig"]
for pb in arm.pose.bones:
    pb.matrix_basis = Matrix.Identity(4)
me = body.data
me.calc_loop_triangles()
uvs = me.uv_layers.active.data
corners = [[me.vertices[i].co.copy() for i in t.vertices] for t in me.loop_triangles]
spots = [[uvs[i].uv.to_3d() for i in t.loops] for t in me.loop_triangles]
hide = BVHTree.FromPolygons([v.co.copy() for v in me.vertices], [t.vertices[:] for t in me.loop_triangles], all_triangles=True)

cells = Cells(*samples(body, pixels(base_image(body)), VOXEL * 0.5), VOXEL)
cells.solid = shrunk(cells.solid)
verts, quads = cells.faces()
rough = bpy.data.meshes.new("rough")
rough.from_pydata(verts.tolist(), [], quads.tolist())
inner = bpy.data.objects.new("inner", rough)
bpy.context.collection.objects.link(inner)
remesh = inner.modifiers.new("remesh", "REMESH")
remesh.mode, remesh.voxel_size = "VOXEL", VOXEL
soften = inner.modifiers.new("smooth", "SMOOTH")
soften.factor, soften.iterations = 0.6, 5
shrink = inner.modifiers.new("inset", "DISPLACE")
shrink.strength, shrink.mid_level, shrink.direction = -INSET, 0.0, "NORMAL"
evaluated = lambda: bpy.data.meshes.new_from_object(inner.evaluated_get(bpy.context.evaluated_depsgraph_get()))
count = sum(len(p.vertices) - 2 for p in evaluated().polygons)
inner.modifiers.new("decimate", "DECIMATE").ratio = min(1.0, TRIS / count)
skin = evaluated()
inner.modifiers.clear()
inner.data = skin
for poly in skin.polygons:
    poly.use_smooth = False

# each inner face takes one spot of the texture: the spot on the hide nearest its middle
uv = skin.uv_layers.get(me.uv_layers.active.name) or skin.uv_layers.new(name=me.uv_layers.active.name)
px = 0.5 / 1024
for poly in skin.polygons:
    hit, _, i, _ = hide.find_nearest(poly.center)
    at = barycentric_transform(hit, *corners[i], *spots[i])
    for k, loop in enumerate(poly.loop_indices):
        du, dv = ((0, 0), (px, 0), (0, px))[k % 3]
        uv.data[loop].uv = (at.x + du, at.y + dv)

# and moves with the hide nearest it
near = KDTree(len(me.vertices))
for v in me.vertices:
    near.insert(v.co, v.index)
near.balance()
names = [g.name for g in body.vertex_groups]
groups = {n: inner.vertex_groups.new(name=n) for n in names}
for v in skin.vertices:
    for g in me.vertices[near.find(v.co)[1]].groups:
        groups[names[g.group]].add([v.index], g.weight, "REPLACE")

skin.materials.clear()
skin.materials.append(me.materials[0])
bpy.ops.object.select_all(action="DESELECT")
inner.select_set(True)
body.select_set(True)
bpy.context.view_layer.objects.active = body
bpy.ops.object.join()
tris = sum(len(p.vertices) - 2 for p in body.data.polygons)
assert tris <= 20000, f"{tris} triangles: Roblox takes 20,000"
os.makedirs(os.path.join(out, "rig"), exist_ok=True)
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(out, "rig", "rig_full.blend"))
print(f"BACKING: {tris} triangles")
