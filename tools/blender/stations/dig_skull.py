"""The giant's skull beside the Fossil Dig (dig.py is the rest): a ForgeGUI model, stood at its place in the camp
and written out as the game's other still pieces are, with its own texture.

blender -b --factory-startup -P tools/blender/stations/dig_skull.py -- <forge.glb>

Writes build/blender/stations/dig_skull.fbx/.png and its manifest entry.
"""

import importlib.util
import json
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.dont_write_bytecode = True
sys.path.insert(0, HERE)

import bpy  # noqa: E402
import kit as k  # noqa: E402
import numpy as np  # noqa: E402
from mathutils import Matrix, Vector  # noqa: E402

NAME = "dig_skull"
LONG = 20.0  # studs, its longest side across the ground
# in the camp's build numbers: beside the pit, on the left as you walk in; the road passes 34 studs out
AT = (-27.6, -5.1)
SUNK = 0.9  # studs its jaw lies in the earth
# the way the GLB's snout points once imported (degrees from +X), and the way it must point: at the way in
MODEL_NOSE = -90.0
NOSE = -90.0
TRIS = 12000
SHADE = 0.86  # pale things wash out in the game's sun


def load(path):
    """The GLB as one mesh with its own material."""
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=path)
    new = [o for o in bpy.data.objects if o not in before]
    meshes = [o for o in new if o.type == "MESH"]
    for o in meshes:
        world = o.matrix_world.copy()
        o.parent = None
        o.data.transform(world)
        o.matrix_world = Matrix.Identity(4)
    for o in new:
        if o.type != "MESH":
            bpy.data.objects.remove(o)
    k._select(meshes)
    if len(meshes) > 1:
        bpy.ops.object.join()
    ob = meshes[0]
    ob.name = ob.data.name = f"{NAME}_body"
    return ob


def stand(ob):
    """Sizes it, turns it and sets it at its place. Returns the triangles."""
    tris = k._tris(ob)
    if tris > TRIS:
        mod = ob.modifiers.new("thin", "DECIMATE")
        mod.ratio = TRIS / tris
        k._select([ob])
        bpy.ops.object.modifier_apply(modifier=mod.name)
    ob.data.transform(Matrix.Rotation(math.radians(NOSE - MODEL_NOSE), 4, "Z"))
    xs = [v.co.x for v in ob.data.vertices]
    ys = [v.co.y for v in ob.data.vertices]
    zs = [v.co.z for v in ob.data.vertices]
    # the longest side as it was made, before the turn widens its box
    turned = Matrix.Rotation(math.radians(MODEL_NOSE - NOSE), 4, "Z")
    made = [turned @ v.co for v in ob.data.vertices]
    long = max(max(p.x for p in made) - min(p.x for p in made), max(p.y for p in made) - min(p.y for p in made))
    ob.data.transform(Matrix.Translation(Vector((-(min(xs) + max(xs)) / 2, -(min(ys) + max(ys)) / 2, -min(zs)))))
    ob.data.transform(Matrix.Scale(LONG / long, 4))
    ob.data.transform(Matrix.Translation(Vector((AT[0], AT[1], -SUNK))))
    return k._tris(ob)


def texture(ob):
    for slot in ob.material_slots:
        for node in slot.material.node_tree.nodes:
            if node.type == "BSDF_PRINCIPLED":
                link = node.inputs["Base Color"].links
                if link and link[0].from_node.type == "TEX_IMAGE":
                    return link[0].from_node.image
    raise ValueError("the GLB has no base colour texture")


def main():
    k.reset()
    ob = load(sys.argv[sys.argv.index("--") + 1])
    tris = stand(ob)
    os.makedirs(k.OUT, exist_ok=True)

    image = texture(ob).copy()
    if image.size[0] > 1024:
        image.scale(1024, 1024)
    w, h = image.size
    px = np.empty(w * h * 4, dtype=np.float32)
    image.pixels.foreach_get(px)
    px = px.reshape(-1, 4)
    px[:, :3] *= SHADE
    px[:, 3] = 1
    out = bpy.data.images.new("skull", w, h, alpha=False)
    out.pixels.foreach_set(px.ravel())
    png = os.path.join(k.OUT, f"{NAME}.png")
    out.filepath_raw, out.file_format = png, "PNG"
    out.save()

    # stood on zero like every uncentred piece; `lift` says how far above the place's ground that is
    lo, hi = k._ground_dims([ob])
    lift = lo.z
    ob.data.transform(Matrix.Translation(Vector((0, 0, -lift))))
    lo, hi = k._ground_dims([ob])
    mid, dims = (lo + hi) / 2, hi - lo
    fbx = os.path.join(k.OUT, f"{NAME}.fbx")
    k._select([ob])
    bpy.ops.export_scene.fbx(
        filepath=fbx,
        use_selection=True,
        object_types={"MESH"},
        axis_forward="-Z",
        axis_up="Y",
        apply_unit_scale=True,
        apply_scale_options="FBX_SCALE_NONE",
        mesh_smooth_type="FACE",
        path_mode="STRIP",
        embed_textures=False,
        add_leaf_bones=False,
        bake_anim=False,
    )

    path = os.path.join(HERE, "manifest.json")
    with open(path, encoding="utf-8") as f:
        manifest = json.load(f)
    rel = lambda p: os.path.relpath(p, k.ROOT).replace("\\", "/")
    manifest[NAME] = {
        "fbx": rel(fbx),
        "png": rel(png),
        "preview": rel(os.path.join(k.PREVIEWS, f"{NAME}.png")),
        "size_studs": [round(dims.x, 2), round(dims.z, 2), round(dims.y, 2)],
        "tris": tris,
        "parts": {f"{NAME}_body": tris},
        "tris_budget": 20000,
        "script": "tools/blender/stations/dig_skull.py",
        "notes": "The giant's skull beside the Fossil Dig (a ForgeGUI model).",
        "glow": {},
        "centres": {f"{NAME}_body": [round(mid.x, 3), round(mid.z, 3), round(-mid.y, 3)]},
        "joints": {},
        "lift": round(lift, 3),
    }
    with open(path, "w", encoding="utf-8", newline="\n") as f:
        json.dump(manifest, f, indent=2)
        f.write("\n")
    print(f"[stations] {NAME}: {tris} tris, size {manifest[NAME]['size_studs']}")


if __name__ == "__main__":
    main()
