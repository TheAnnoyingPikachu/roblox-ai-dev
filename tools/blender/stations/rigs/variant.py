"""A new animal from one already rigged: its skin closed (close_skin.py) and repainted, given new pieces and, if its
recipe asks, a longer tail, on the same skeleton. It keeps the base animal's approved clips (export_game.py bakes them for the new shape); only the clips that
show off what is new are keyed for it.

    blender -b <base>/rig/rig_full.blend -P variant.py -- <recipe> <out folder>

<recipe> is a module in variants/. Writes <out>/rig/rig_full.blend, which clips.py, preview.py and export_game.py take
like any other rig, and <out>/texture.png. A recipe gives:
    VOXEL, TRIS the closed skin's grain (model units) and its triangles
    TAIL        the tail's new joints from the rump out (one more than its bones), or None to keep it
    CUT_TAIL_Y  with TAIL: the old tail's skin behind this is removed
    paint(P, src) -> colours: the hide at points P (n, 3), from the base animal's colours there (n, 3); all 0..1
    build(kit)  the new pieces, with the Kit below
The model faces -Y, +Z is up, distances are the rig's own units (a rhino is 0.96 long)."""
import importlib
import math
import os
import random
import sys

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree
from mathutils.kdtree import KDTree

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from close_skin import Cells  # noqa: E402
SIZE = 2048
STRIP = 256  # the texture's lowest rows hold one small cell of colour for every new face
CELL = 8


def smooth(x):
    x = np.clip(x, 0.0, 1.0)
    return x * x * (3 - 2 * x)


def mix(a, b, k):
    return a + (np.asarray(b) - a) * np.asarray(k)[..., None]


class Kit:
    """New pieces, gathered into one mesh. Every piece is rigid on the skin under it (or on the bone named), so it
    moves with the animal and never stretches."""

    def __init__(self, body, rng):
        me = body.data
        self.rng = rng
        self.groups = [g.name for g in body.vertex_groups]
        self.skin = [{self.groups[g.group]: g.weight for g in v.groups if g.weight > 1e-4} for v in me.vertices]
        self.tree = BVHTree.FromPolygons([v.co.copy() for v in me.vertices], [p.vertices[:] for p in me.polygons])
        self.near = KDTree(len(me.vertices))
        for v in me.vertices:
            self.near.insert(v.co, v.index)
        self.near.balance()
        self.verts, self.faces, self.colours, self.weights = [], [], [], []

    def surface(self, origin, direction):
        """Where a ray from outside first meets the body, or None."""
        return self.tree.ray_cast(Vector(origin), Vector(direction).normalized())[0]

    def toward(self, centre, out):
        """The body's outside along `out` from a point inside it."""
        out = Vector(out).normalized()
        return self.surface(Vector(centre) + out, -out)

    def at(self, p, bone=None):
        return {bone: 1.0} if bone else dict(self.skin[self.near.find(p)[1]])

    def shade(self, colour, k=1.0):
        k *= self.rng.uniform(0.9, 1.08)
        return tuple(min(1.0, c / 255 * k) for c in colour)

    def add(self, verts, faces, colours, weights):
        base = len(self.verts)
        self.verts += [Vector(v) for v in verts]
        self.faces += [[base + i for i in f] for f in faces]
        self.colours += colours
        self.weights += weights if isinstance(weights, list) else [weights] * len(verts)

    def spike(self, base, direction, length, radius, root, tip, sides=5, bend=(0, 0, 0), bone=None):
        """A horn: a ring sunk into the hide, a ring part way along and a point, curving by `bend`."""
        base, d, bend = Vector(base), Vector(direction).normalized(), Vector(bend)
        a = d.orthogonal().normalized()
        b = d.cross(a)
        ring = lambda c, r: [c + (a * math.cos(i / sides * math.tau) + b * math.sin(i / sides * math.tau)) * r for i in range(sides)]
        verts = ring(base - d * radius * 0.5, radius * 1.15) + ring(base + d * length * 0.5 + bend * 0.3, radius * 0.6)
        verts.append(base + d * length + bend)
        faces, colours = [], []
        mid = tuple((r + t) / 2 for r, t in zip(root, tip))
        for i in range(sides):
            j = (i + 1) % sides
            faces.append([i, j, sides + j, sides + i])
            colours.append(self.shade(root))
            faces.append([sides + i, sides + j, 2 * sides])
            colours.append(self.shade(tip if i % 2 else mid))
        self.add(verts, faces, colours, self.at(base, bone))

    def plate(self, at, up, long, wide, high, rim, top, sides=6, bone=None):
        """A bony plate lying on the hide, with a keel along the animal."""
        at, n = Vector(at), Vector(up).normalized()
        a = Vector((0, 1, 0)) - n * n.y
        a = a.normalized() if a.length > 1e-3 else n.orthogonal().normalized()
        b = n.cross(a)
        ring = lambda k, h: [at + a * math.cos(i / sides * math.tau) * long * k + b * math.sin(i / sides * math.tau) * wide * k + n * h for i in range(sides)]
        verts = ring(1.0, -0.012) + ring(0.72, high * 0.55) + [at + a * long * 0.45 + n * high, at - a * long * 0.3 + n * high * 0.8]
        front, back = 2 * sides, 2 * sides + 1
        faces, colours = [], []
        for i in range(sides):
            j = (i + 1) % sides
            faces.append([i, j, sides + j, sides + i])
            colours.append(self.shade(rim))
            apex = front if math.cos((i + 0.5) / sides * math.tau) > 0 else back
            faces.append([sides + i, sides + j, apex])
            colours.append(self.shade(top, 1.08 if i % 2 else 0.94))
        for i in range(sides):  # close the keel between the two apexes
            j = (i + 1) % sides
            here = math.cos((i + 0.5) / sides * math.tau) > 0
            there = math.cos((j + 0.5) / sides * math.tau) > 0
            if here != there:
                faces.append([sides + j, back, front] if here else [sides + j, front, back])
                colours.append(self.shade(top))
        self.add(verts, faces, colours, self.at(at, bone))

    def blob(self, centre, radii, colour, bone, rough=0.07):
        """A faceted lump."""
        bm = bmesh.new()
        bmesh.ops.create_icosphere(bm, subdivisions=2, radius=1.0)
        verts = []
        for v in bm.verts:
            k = 1 + self.rng.uniform(-rough, rough)
            verts.append(Vector(centre) + Vector((v.co.x * radii[0], v.co.y * radii[1], v.co.z * radii[2])) * k)
        faces = [[v.index for v in f.verts] for f in bm.faces]
        bm.free()
        self.add(verts, faces, [self.shade(colour) for _ in faces], {bone: 1.0})

    def tail(self, joints, radii, colour, sides=12, rings=7):
        """A thick tail round the tail bones, its skin blending from bone to bone. colour(s, up): a face s bones along
        whose middle points up (1), sideways (0) or down (-1)."""
        joints = [Vector(j) for j in joints]
        n = len(joints) - 1
        verts, weights, faces, colours = [], [], [], []
        for step in range(n * rings + 1):
            s = step / rings
            i = min(int(s), n - 1)
            c = joints[i].lerp(joints[i + 1], s - i)
            along = (joints[i + 1] - joints[i]).normalized()
            across = along.cross(Vector((0, 0, 1))).normalized()
            up = across.cross(along)
            r = radii[i] + (radii[i + 1] - radii[i]) * (s - i)
            w = {f"tail{i + 1}": 1.0}
            j = round(s)  # the joint next to this ring: blend across it
            if 0 < j < n and abs(s - j) < 0.5:
                k = float(smooth((s - j + 0.5)))
                w = {f"tail{j}": 1 - k, f"tail{j + 1}": k}
            if s < 0.5:
                k = float(smooth(s / 0.5))
                w = {"hips": 1 - k, "tail1": k}
            for side in range(sides):
                a = side / sides * math.tau
                verts.append(c + across * math.cos(a) * r * 1.08 + up * math.sin(a) * r * 0.92)
                weights.append(w)
        for step in range(n * rings):
            for side in range(sides):
                a, b = step * sides + side, step * sides + (side + 1) % sides
                faces.append([a, b, b + sides, a + sides])
                colours.append(self.shade(colour((step + 0.5) / rings, math.sin((side + 0.5) / sides * math.tau))))
        faces.append([(n * rings) * sides + side for side in range(sides)])
        colours.append(self.shade(colour(n, 0)))
        self.add(verts, faces, colours, weights)


def longer_tail(arm, body, joints):
    """The tail's bones moved out to `joints` (more of them if there are more)."""
    bpy.context.view_layer.objects.active = arm
    bpy.ops.object.mode_set(mode="EDIT")
    bones = arm.data.edit_bones
    for i in range(len(joints) - 1):
        b = bones.get(f"tail{i + 1}") or bones.new(f"tail{i + 1}")
        b.head, b.tail = joints[i], joints[i + 1]
        if i:
            b.parent, b.use_connect = bones[f"tail{i}"], True
        b.use_deform = True
    bpy.ops.object.mode_set(mode="OBJECT")
    for i in range(len(joints) - 1):
        if f"tail{i + 1}" not in body.vertex_groups:
            body.vertex_groups.new(name=f"tail{i + 1}")


def samples(body, source, spacing, cut=None):
    """Points all over the base skin and its colours there. cut: the old tail's skin behind this y is left out."""
    me = body.data
    me.calc_loop_triangles()
    uvs = me.uv_layers.active.data
    names = [g.name for g in body.vertex_groups]
    tail = [bool(v.groups) and names[max(v.groups, key=lambda g: g.weight).group].startswith("tail") for v in me.vertices]
    h, w = source.shape[:2]
    points, colours = [], []
    for tri in me.loop_triangles:
        co = np.array([me.vertices[i].co[:] for i in tri.vertices])
        if cut is not None and co[:, 1].mean() > cut and all(tail[i] for i in tri.vertices):
            continue
        uv = np.array([uvs[i].uv[:] for i in tri.loops])
        n = int(max(np.linalg.norm(co - np.roll(co, 1, axis=0), axis=1)) / spacing) + 1
        a, b = np.meshgrid(np.arange(n + 1), np.arange(n + 1))
        keep = a + b <= n
        bary = np.stack([a[keep], b[keep], n - a[keep] - b[keep]], axis=1) / n
        points.append(bary @ co)
        at = bary @ uv
        colours.append(source[(at[:, 1] % 1 * h).astype(int) % h, (at[:, 0] % 1 * w).astype(int) % w])
    return np.concatenate(points), np.concatenate(colours)


def close(body, cells, tris):
    """The base's skin replaced by a closed faceted one, weighted to the bones like the skin nearest it, smart-UVed."""
    me = body.data
    groups = [g.name for g in body.vertex_groups]
    old = [[(groups[g.group], g.weight) for g in v.groups] for v in me.vertices]
    near = KDTree(len(me.vertices))
    for v in me.vertices:
        near.insert(v.co, v.index)
    near.balance()

    verts, quads = cells.faces()
    rough = bpy.data.meshes.new("rough")
    rough.from_pydata(verts.tolist(), [], quads.tolist())
    temp = bpy.data.objects.new("temp", rough)
    bpy.context.collection.objects.link(temp)
    remesh = temp.modifiers.new("remesh", "REMESH")
    remesh.mode, remesh.voxel_size = "VOXEL", cells.voxel
    soften = temp.modifiers.new("smooth", "SMOOTH")
    soften.factor, soften.iterations = 0.6, 5
    evaluated = lambda: bpy.data.meshes.new_from_object(temp.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    count = sum(len(p.vertices) - 2 for p in evaluated().polygons)
    temp.modifiers.new("decimate", "DECIMATE").ratio = min(1.0, tris / count)
    skin = evaluated()
    bpy.data.objects.remove(temp, do_unlink=True)
    for poly in skin.polygons:
        poly.use_smooth = False
    body.data = skin
    skin.name = "body"
    for name in groups:  # (a mesh holds its own groups)
        if name not in body.vertex_groups:
            body.vertex_groups.new(name=name)
    for i, v in enumerate(skin.vertices):
        for name, weight in old[near.find(v.co)[1]]:
            body.vertex_groups[name].add([i], weight, "REPLACE")

    bpy.ops.object.select_all(action="DESELECT")
    body.select_set(True)
    bpy.context.view_layer.objects.active = body
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.object.vertex_group_smooth(group_select_mode="ALL", factor=0.5, repeat=3)
    bpy.ops.uv.smart_project(angle_limit=math.radians(66), island_margin=0.002)
    bpy.ops.object.mode_set(mode="OBJECT")


def pixels(image):
    w, h = image.size
    a = np.empty(w * h * 4, dtype=np.float32)
    image.pixels.foreach_get(a)
    return a.reshape(h, w, 4)[..., :3]


def base_image(body):
    """The texture wired into the base colour (a generated model carries normal and roughness maps too)."""
    nodes = body.data.materials[0].node_tree.nodes
    bsdf = next(n for n in nodes if n.type == "BSDF_PRINCIPLED")
    return bsdf.inputs["Base Color"].links[0].from_node.image


def unwrap(body):
    """Every texel of the new texture's body area: which one it is and where it is on the animal."""
    me = body.data
    me.calc_loop_triangles()
    uvs = me.uv_layers.active.data
    low = STRIP / SIZE
    index, points = [], []
    for tri in me.loop_triangles:
        uv = np.array([uvs[i].uv[:] for i in tri.loops])
        co = np.array([me.vertices[i].co[:] for i in tri.vertices])
        px = uv[:, 0] * SIZE - 0.5
        py = (low + uv[:, 1] * (1 - low)) * SIZE - 0.5
        x0, x1 = max(int(px.min()) - 1, 0), min(int(px.max()) + 2, SIZE - 1)
        y0, y1 = max(int(py.min()) - 1, 0), min(int(py.max()) + 2, SIZE - 1)
        det = (py[1] - py[2]) * (px[0] - px[2]) + (px[2] - px[1]) * (py[0] - py[2])
        if abs(det) < 1e-9 or x1 < x0 or y1 < y0:
            continue
        gx, gy = np.meshgrid(np.arange(x0, x1 + 1), np.arange(y0, y1 + 1))
        a = ((py[1] - py[2]) * (gx - px[2]) + (px[2] - px[1]) * (gy - py[2])) / det
        b = ((py[2] - py[0]) * (gx - px[2]) + (px[0] - px[2]) * (gy - py[2])) / det
        bary = np.stack([a, b, 1 - a - b], axis=-1)
        inside = (bary >= -0.02).all(axis=-1)
        if not inside.any():
            continue
        bary = np.clip(bary[inside], 0, 1)
        bary /= bary.sum(axis=1, keepdims=True)
        index.append(gy[inside] * SIZE + gx[inside])
        points.append(bary @ co)
    for loop in uvs:  # the body's UVs move up out of the strip
        loop.uv.y = low + loop.uv.y * (1 - low)
    return np.concatenate(index), np.concatenate(points)


def grow(image, done, steps=12):
    """Colour bleeds past every island's edge, so smaller mip levels show no seams."""
    for _ in range(steps):
        for shift, axis in ((1, 0), (-1, 0), (1, 1), (-1, 1)):
            near = np.roll(done, shift, axis) & ~done
            image[near] = np.roll(image, shift, axis)[near]
            done |= near


def main():
    args = sys.argv[sys.argv.index("--") + 1:]
    recipe = importlib.import_module("variants." + args[0])
    out = os.path.abspath(args[1])
    body, arm = bpy.data.objects["body"], bpy.data.objects["rig"]
    for pb in arm.pose.bones:
        pb.matrix_basis = Matrix.Identity(4)
    source = pixels(base_image(body))
    cells = Cells(*samples(body, source, recipe.VOXEL * 0.5, recipe.CUT_TAIL_Y if recipe.TAIL else None), recipe.VOXEL)
    if recipe.TAIL:
        longer_tail(arm, body, [Vector(p) for p in recipe.TAIL])
    close(body, cells, recipe.TRIS)
    index, points = unwrap(body)
    image = np.zeros((SIZE, SIZE, 3), dtype=np.float32)
    done = np.zeros(SIZE * SIZE, dtype=bool)
    image.reshape(-1, 3)[index] = recipe.paint(points, cells.colour_at(points))
    done[index] = True
    grow(image, done.reshape(SIZE, SIZE))

    kit = Kit(body, random.Random(7))
    recipe.build(kit)
    mesh = bpy.data.meshes.new("pieces")
    mesh.from_pydata(kit.verts, [], kit.faces)
    bm = bmesh.new()
    bm.from_mesh(mesh)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()
    uv = mesh.uv_layers.new(name=body.data.uv_layers.active.name)
    columns = SIZE // CELL
    assert len(kit.faces) <= columns * (STRIP // CELL), f"{len(kit.faces)} new faces: the strip holds {columns * (STRIP // CELL)}"
    for k, (poly, colour) in enumerate(zip(mesh.polygons, kit.colours)):
        cx, cy = k % columns, k // columns
        image[cy * CELL:(cy + 1) * CELL, cx * CELL:(cx + 1) * CELL] = colour
        for i, loop in enumerate(poly.loop_indices):  # a patch, not one dot: coats.py paints a face by its patch
            turn = i / poly.loop_total * math.tau
            uv.data[loop].uv = ((cx + 0.5 + 0.45 * math.cos(turn)) * CELL / SIZE, (cy + 0.5 + 0.45 * math.sin(turn)) * CELL / SIZE)
    pieces = bpy.data.objects.new("pieces", mesh)
    bpy.context.collection.objects.link(pieces)
    for name in {n for w in kit.weights for n in w}:
        group = pieces.vertex_groups.new(name=name)
        for i, w in enumerate(kit.weights):
            if name in w:
                group.add([i], w[name], "REPLACE")

    texture = bpy.data.images.new("variant", SIZE, SIZE, alpha=True)
    rgba = np.ones((SIZE, SIZE, 4), dtype=np.float32)
    rgba[..., :3] = image
    texture.pixels.foreach_set(rgba.ravel())
    os.makedirs(os.path.join(out, "rig"), exist_ok=True)
    texture.filepath_raw = os.path.join(out, "texture.png")
    texture.file_format = "PNG"
    texture.save()
    texture.pack()
    mat = bpy.data.materials.new("variant")
    mat.use_nodes = True
    node = mat.node_tree.nodes.new("ShaderNodeTexImage")
    node.image = texture
    bsdf = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Roughness"].default_value = 0.8
    mat.node_tree.links.new(node.outputs["Color"], bsdf.inputs["Base Color"])
    body.data.materials.clear()
    body.data.materials.append(mat)
    mesh.materials.append(mat)
    for poly in body.data.polygons:
        poly.material_index = 0

    bpy.ops.object.select_all(action="DESELECT")
    pieces.select_set(True)
    body.select_set(True)
    bpy.context.view_layer.objects.active = body
    body["pieces_from"] = len(body.data.vertices)  # preview.py watches the pieces for any that come off
    bpy.ops.object.join()
    tris = sum(len(p.vertices) - 2 for p in body.data.polygons)
    assert tris <= 20000, f"{tris} triangles: Roblox takes 20,000"
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(out, "rig", "rig_full.blend"))
    ys = [v.co.y for v in body.data.vertices]
    print(f"VARIANT {args[0]}: {tris} triangles, {len(kit.faces)} new faces, length {max(ys) - min(ys):.3f}")


if __name__ == "__main__":  # (a recipe imports this module for its helpers)
    main()
