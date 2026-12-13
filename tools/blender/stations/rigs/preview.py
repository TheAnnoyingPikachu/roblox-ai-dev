"""Pictures of a rigged animal as the game draws it (its colour texture only), to show and to pick from.

    blender -b <creature>/rig/rig_full.blend -P preview.py -- <out folder> [<clip set> <name>=<clip> ...]

Writes stills/{front,side,back,top,card}.png and, for each clip named, clips/<name>/f_##.png (three-quarter view), then
preview.json: each clip's frame rate, its worst stretch, how far anything went under the floor, and for a variant
how far its loosest new piece came away ("loose", model units, and where it sits at rest, "loose_at"). Look at
a piece over 0.03 loose (the sound Ankylo stays under 0.015; one plate tied to a foot reads 0.08, its tail club pulled
off 0.15). "PREVIEW rest" also counts the pieces that float, cutting into nothing: want none.
loops.py turns the frames into moving pictures."""
import importlib
import json
import math
import os
import sys

import bpy
import numpy as np
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import pieces  # noqa: E402
import rigpose as rp  # noqa: E402

args = sys.argv[sys.argv.index("--") + 1:]
out = os.path.abspath(args[0])
BAKE = 60
rig = rp.Rig()
scene = bpy.context.scene
for m in rig.body.data.materials:  # the game has the colour map alone
    bsdf = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    for name in ("Normal", "Metallic", "Roughness"):
        for link in list(bsdf.inputs[name].links):
            m.node_tree.links.remove(link)
    bsdf.inputs["Metallic"].default_value = 0.0
    bsdf.inputs["Roughness"].default_value = 0.8

cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
scene.collection.objects.link(cam)
scene.camera = cam
cam.data.type = "ORTHO"
world = bpy.data.worlds.new("w")
scene.world = world
world.use_nodes = True
background = world.node_tree.nodes["Background"]
background.inputs[0].default_value = (0.63, 0.68, 0.78, 1)
background.inputs[1].default_value = 0.65
for direction, energy in (((-0.6, -0.7, 0.8), 2.8), ((0.9, -0.2, 0.35), 1.1), ((0.2, 0.8, 0.5), 1.6)):
    sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
    scene.collection.objects.link(sun)
    sun.data.energy = energy
    sun.rotation_euler = Vector(direction).normalized().to_track_quat("Z", "Y").to_euler()
bpy.ops.mesh.primitive_plane_add(size=400, location=(0, 0, rig.floor))
floor = bpy.data.materials.new("floor")
floor.use_nodes = True
floor.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.46, 0.38, 0.27, 1)
bpy.context.object.data.materials.append(floor)
scene.render.engine = "BLENDER_EEVEE"
scene.view_settings.view_transform = "Standard"


def points():
    ev = rig.body.evaluated_get(bpy.context.evaluated_depsgraph_get())
    me = ev.to_mesh()
    co = np.empty(len(me.vertices) * 3)
    me.vertices.foreach_get("co", co)
    ev.to_mesh_clear()
    return co.reshape(-1, 3)


def frame(view, clouds, size, pad=1.07):
    """An orthographic camera looking along -view that holds every point of every cloud."""
    view = Vector(view).normalized()
    right = Vector((0, 0, 1)).cross(view)
    right = right.normalized() if right.length > 1e-4 else Vector((1, 0, 0))
    up = view.cross(right).normalized()
    co = np.concatenate(clouds)
    xs, ys = co @ np.array(right), co @ np.array(up)
    w, h = xs.max() - xs.min(), ys.max() - ys.min()
    aspect = size[0] / size[1]
    cam.data.ortho_scale = max(w, h * aspect) * pad if aspect >= 1 else max(h, w / aspect) * pad
    cam.location = right * float(xs.max() + xs.min()) / 2 + up * float(ys.max() + ys.min()) / 2 + view * 20
    cam.rotation_euler = view.to_track_quat("Z", "Y").to_euler()
    scene.render.resolution_x, scene.render.resolution_y = size


def shot(path):
    scene.render.filepath = path
    bpy.ops.render.render(write_still=True)


rest = points()
me = rig.body.data
start = rig.body.get("pieces_from")  # variant.py marks where its new pieces begin
held = []
if start is not None:
    parts = pieces.lumps([e.vertices for e in me.edges], start, len(me.vertices))
    off = pieces.floating(rest, [list(p.vertices) for p in me.polygons], parts)
    print("PREVIEW rest:", len(parts), "pieces,", len(off), "floating", off[:3])
    held = pieces.anchors(rest, start, parts)
for name, view, size in (("front", (-0.68, -0.68, 0.27), (960, 720)), ("side", (-1, 0, 0.04), (960, 720)),
                         ("back", (-0.62, 0.7, 0.36), (960, 720)), ("top", (0, -0.02, 1), (960, 720)),
                         ("card", (-0.74, -0.6, 0.3), (740, 630))):
    frame(view, [rest], size)
    shot(os.path.join(out, "stills", f"{name}.png"))

info = {}
if len(args) > 2:
    S = importlib.import_module("clipsets." + args[1])
    baked = {}
    for pick in args[2:]:
        name, key = pick.split("=")
        title, kind, desc, secs, fn, loop = S.CLIPS[key]
        baked[name] = (key, title, desc, secs, loop, rig.bake(fn, secs, loop, BAKE, getattr(S, "SPRING", (2.6, 0.32)), getattr(S, "LIMIT", 55.0)))
    for name, (key, title, desc, secs, loop, frames) in baked.items():
        fps = 12 if name == "idle" else 24
        count = round(secs * fps) + (0 if loop else 1)
        chosen = [frames[min(round(i * BAKE / fps), len(frames) - 1)] for i in range(count)]
        clouds, worst, under, loose, where = [], 0.0, 0.0, 0.0, None
        for f in chosen:
            rig.show(f)
            co = points()
            clouds.append(co[::7])
            far, lump = pieces.loosest(co, held)
            if far > loose:
                loose, where = far, rest[lump].mean(0)
            worst = max(worst, rig.stretch()[0])
            under = max(under, rig.floor - float(co[:, 2].min()))
        frame((-0.72, -0.62, 0.3), clouds, (800, 450))
        for i, f in enumerate(chosen):
            rig.show(f)
            shot(os.path.join(out, "clips", name, f"f_{i:02d}.png"))
        info[name] = {"title": title, "desc": desc, "seconds": secs, "loop": loop, "frames": count, "fps": fps,
                      "stretch": round(worst, 2), "under_floor": round(under, 3),
                      "loose": round(float(loose), 3), "loose_at": None if where is None else [round(float(v), 2) for v in where]}
        print("PREVIEW", name, key, count, "stretch", round(worst, 2), "under floor", round(under, 3), "loose", info[name]["loose"], info[name]["loose_at"])
os.makedirs(out, exist_ok=True)
json.dump(info, open(os.path.join(out, "preview.json"), "w"), indent=1)
print("DONE")
