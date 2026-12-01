"""Pieces shared by the hub's landmarks (scenes/hub_landmarks.py): bark, crowns of leaves, cloth, tents, props, and
the game's own painted animals and eggs (assets/stations/*.fbx). Built round the origin, the front to -Y.

With `GAME` set (assets/hub.py) a maker builds only what goes into the model: no players, animals or eggs (the game
stands those), lettering in its own colour with few faces, plain edges."""

import math
import os

import bpy
import stage as S

GAME = False
_neon, _words = S.neon, S.words
S.neon = lambda ob, rgb, strength=3.0: _neon(ob, rgb, min(0.45 + 0.13 * strength, 1.05))  # keeps its colour, no white-out


def _lettering(text, at, size, rgb, yaw=0.0, depth=0.14, glow=0.3):
    if not GAME:
        return _words(text, at, size, rgb, yaw, depth, glow)
    new = bpy.data.curves.new

    def coarse_curve(*a, **kw):
        c = new(*a, **kw)
        c.resolution_u = 2
        return c

    font = type("D", (), {"new": staticmethod(coarse_curve)})
    was, S.bpy = S.bpy, _Bpy(font)
    try:
        ob = _words(text, at, size, rgb, yaw, depth, glow)
    finally:
        S.bpy = was
    S.k.texel(ob, 4.0)  # a letter's strokes are narrower than a texel at the rest's density
    return S.paint(ob, rgb, __import__("random").Random(1), chance=0.0)


class _Bpy:
    """bpy with the curves made by `font`."""

    def __init__(self, font):
        self.context = bpy.context
        self.data = type("Data", (), {"curves": font, "objects": bpy.data.objects, "meshes": bpy.data.meshes})


S.words = _lettering
from mathutils import Matrix, Vector  # noqa: E402
from stage import F, box, flag, k, lump, moved, neon, pipe, polar, post, prism, slab, turn, words

ASSETS = os.path.join(k.ROOT, "assets", "stations")

BARK = (142, 104, 76)
BARK_DARK = (104, 74, 56)
LEAF = (96, 158, 66)
LEAF_LIGHT = (140, 186, 74)
SANDSTONE = (222, 190, 142)
SANDSTONE_DARK = (184, 146, 104)
IVORY = (238, 226, 198)
VIOLET = (112, 64, 255)
VIOLET_PALE = (176, 140, 255)
IRON = (62, 58, 70)
CANVAS = (240, 226, 196)
GOLD = (244, 184, 52)
GOLD_DARK = (190, 130, 36)
TERRACOTTA = (196, 98, 66)
TEAL = (44, 140, 140)
CRIMSON = (190, 48, 52)
BLUE = (58, 108, 190)
PURPLE = (112, 70, 168)
EMBER = (255, 140, 40)
PARTY = ((226, 74, 70), (250, 184, 56), (64, 150, 214), (86, 184, 110), (176, 106, 220))
EGG_IDS = ("meadow", "wild", "safari", "golden", "dusk", "oasis", "ivory", "legend", "mythic", "divine", "celestial", "crown")


def V(x, y, z=0.0):
    return Vector((x, y, z))


def coarse(ob, f):
    """A big piece's surface texture, `f` times as fine (below 1: larger stones, longer grain)."""
    rest = ob.data.attributes.get("rest")
    if rest:
        for d in rest.data:
            d.vector = d.vector * f
    return ob


def frame(at, yaw):
    """A function from a piece's own (x, y, z) to the scene, for a piece on `at` turned `yaw` degrees."""
    c, s = math.cos(math.radians(yaw)), math.sin(math.radians(yaw))
    return lambda x, y, z=0.0: Vector((at[0] + x * c - y * s, at[1] + x * s + y * c, at[2] + z))


def since(before):
    return [ob for ob in bpy.data.objects if ob.name not in before and ob.type == "MESH"]


def names():
    return {ob.name for ob in bpy.data.objects}


def placed(maker, rng, at=(0, 0, 0), yaw=0.0, scale=1.0, **kw):
    """Builds `maker` round the origin, then stands it on `at`."""
    before = names()
    maker(rng, **kw)
    m = Matrix.Translation(Vector(at)) @ Matrix.Rotation(math.radians(yaw), 4, "Z") @ Matrix.Scale(scale, 4)
    for ob in since(before):
        ob.data.transform(m)
        ob.data.update()


def ring(r0, r1, at, h, rgb, rng, n=48, glow=0.0, **look):
    """A flat band round the point `at` (a lathe would fill its middle)."""
    ob = slab(r0, r1, 0, 360, 0, h, rgb, rng, step=360 / n, **look)
    if glow:
        neon(ob, rgb, glow)
    ob.data.transform(Matrix.Translation(Vector(at)))
    return ob


def upright(before, at):
    """Stands what was built lying round the origin since `before` up on edge, its top side to -Y, round `at`."""
    m = Matrix.Translation(Vector(at)) @ Matrix.Rotation(math.radians(90), 4, "X")
    for ob in since(before):
        ob.data.transform(m)


# Living things ---------------------------------------------------------------------------------------------


def trunk(rings, rng, rgb=BARK, n=30, flutes=7, seed=0.0, grain=0.45):
    """A fluted trunk through `rings`: (x, y, z, radius, flute depth) from the foot up."""
    out = []
    for x, y, z, r, d in rings:
        ring = []
        for i in range(n):
            a = math.tau * i / n
            ripple = math.cos(a * flutes + seed + z * 0.05) + 0.5 * math.cos(a * (flutes * 2 - 3) + seed * 2 + 1.3)
            q = r * (1 + d * ripple)
            ring.append((x + q * math.cos(a), y + q * math.sin(a), z))
        out.append(ring)
    return coarse(F.loft("trunk", out, F.tone(rgb), rng, surface="fur", chance=0.28), grain)


def limb(points, r0, r1, rng, rgb=BARK, n=10, steps=10):
    """A branch or a root: a smooth curve through `points`, tapering."""
    n_pts = len(points)
    samples = k.spline([tuple(p) for p in points], [r0 + (r1 - r0) * i / (n_pts - 1) for i in range(n_pts)], steps)
    return coarse(S.paint(k.tube([tuple(p) for p, _ in samples], [r for _, r in samples], n=n), rgb, rng, surface="fur"), 0.5)


def puff(at, size, rgb, rng, rough=0.16, subdiv=2):
    """A clump of leaves or a cloud: rounder and finer than `lump`."""
    ob = k.ico(1.0, m=F.material(), subdiv=subdiv, name="puff")
    for v in ob.data.vertices:
        q = rng.uniform(1 - rough, 1 + rough)
        v.co = Vector(at) + Vector((v.co.x * size[0], v.co.y * size[1], v.co.z * size[2])) * q
    return F.colour(ob, F.tone(rgb), rng, 0.3)


def crown(at, rx, ry, rz, rgb, rng, n=16, leaf=None, tints=None):
    """A crown of leaves: a heap of clumps filling the upper part of an ellipsoid."""
    at = Vector(at)
    for i in range(n):
        a = i * 2.399963
        t = math.sqrt((i + 0.5) / n)
        p = at + Vector((rx * t * math.cos(a) * 0.8, ry * t * math.sin(a) * 0.8, rz * (math.sqrt(max(0.0, 1 - t * t)) - 0.35) + rng.uniform(-0.1, 0.1) * rz))
        s = leaf or max(1.0, (rx + ry) / 2 * 0.42)
        s *= rng.uniform(0.8, 1.15)
        tint = (tints[rng.randrange(len(tints))] if tints else rgb)
        f = rng.uniform(0.92, 1.08) * (0.9 + 0.18 * (p.z - at.z + rz) / (2 * rz))
        puff(p, (s, s, s * 0.72), tuple(min(255, c * f) for c in tint), rng)


def grass_tuft(at, rng, n=7, h=1.2, rgb=(112, 168, 66)):
    for _ in range(n):
        a = rng.uniform(0, math.tau)
        S.shard(at, (at[0] + math.cos(a) * h * 0.5, at[1] + math.sin(a) * h * 0.5, at[2] + h * rng.uniform(0.7, 1.2)), 0.22, 0.08, rgb, rng)


def boulder(at, size, rgb, rng, f=0.35):
    ob = k.ico(1.0, m=F.material(surface="rock"), subdiv=2, name="boulder")
    for v in ob.data.vertices:
        q = rng.uniform(0.86, 1.1)
        v.co = Vector(at) + Vector((v.co.x * size[0], v.co.y * size[1], v.co.z * size[2])) * q
    F.colour(ob, F.tone(rgb, S.PALE), rng, 0.3)
    return coarse(ob, f)


_kept = {}


def _import(name):
    """The mesh pieces of a game model as its FBX holds them: (mesh, its glow colour or None) each."""
    if name in _kept:
        return _kept[name]
    before = names()
    bpy.ops.import_scene.fbx(filepath=os.path.join(ASSETS, f"{name}.fbx"))
    png = os.path.join(ASSETS, f"{name}.png")
    out = []
    glow = k_manifest().get(name, {}).get("glow", {})
    new = [ob for ob in bpy.data.objects if ob.name not in before]
    bpy.context.view_layer.update()
    skin = k.mat(f"skin_{name}", (255, 255, 255), kind="flat", rough=0.7)
    bsdf = next(n for n in skin.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    if os.path.exists(png) and not any(n.type == "TEX_IMAGE" for n in skin.node_tree.nodes):
        tex = skin.node_tree.nodes.new("ShaderNodeTexImage")
        tex.image = bpy.data.images.load(png)
        skin.node_tree.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    for ob in new:
        if ob.type != "MESH":
            continue
        me = ob.data.copy()
        me.transform(ob.matrix_world)
        me.materials.clear()
        rgb = next((c for part, c in glow.items() if ob.name.startswith(part)), None)
        if "_glow" in ob.name:
            rgb = rgb or (255, 200, 90)
            me.materials.append(k.mat(f"skinglow_{name}_{rgb}", tuple(rgb), kind="flat", emit=2.0, rough=0.4))
        else:
            me.materials.append(skin)
        out.append(me)
    for ob in new:
        bpy.data.objects.remove(ob)
    _kept[name] = out
    return out


_manifest = {}


def k_manifest():
    if not _manifest:
        import json

        with open(os.path.join(S.HERE, "manifest.json"), encoding="utf-8") as f:
            _manifest.update(json.load(f))
    return _manifest


def fresh():
    """Forgets the imported models (k.reset has removed their meshes)."""
    _kept.clear()


def model(name, at, yaw=0.0, height=None, length=None, stone=None, rng=None, scale=None):
    """A game model standing on `at`, its front turned `yaw` from -Y; `height` or `length` studs (else as imported)."""
    if GAME:
        return []
    meshes = _import(name)
    pts = [v.co for me in meshes for v in me.vertices]
    lo = Vector([min(p[i] for p in pts) for i in range(3)])
    hi = Vector([max(p[i] for p in pts) for i in range(3)])
    f = scale or 1.0
    if height:
        f = height / (hi.z - lo.z)
    if length:
        f = length / max(hi.x - lo.x, hi.y - lo.y)
    m = Matrix.Translation(Vector(at)) @ Matrix.Rotation(math.radians(yaw), 4, "Z") @ Matrix.Scale(f, 4) @ Matrix.Translation(Vector((-(lo.x + hi.x) / 2, -(lo.y + hi.y) / 2, -lo.z)))
    out = []
    for me in meshes:
        ob = bpy.data.objects.new(name, me.copy())
        bpy.context.scene.collection.objects.link(ob)
        ob.data.transform(m)
        if stone:
            S.paint(ob, stone, rng, surface="rock", kind=S.PALE, chance=0.1)
        out.append(ob)
    return out


def egg(kind, at, h, yaw=0.0):
    return model(f"egg_{kind}", at, yaw, height=h)


def player(at, yaw=0.0, shirt=(70, 130, 210), legs=(52, 62, 84)):
    """A Roblox-sized player (5 studs), for scale."""
    if GAME:
        return
    import random

    rng = random.Random(1)
    p = frame(at, yaw)
    for sx in (-0.5, 0.5):
        box((0.95, 1, 2), p(sx, 0, 0), legs, rng, yaw, bevel=0.08, chance=0.0)
        box((0.95, 1, 2), p(sx * 3, 0, 2), (236, 190, 150), rng, yaw, bevel=0.08, chance=0.0)
        box((1.0, 1.04, 1.03), p(sx * 3, 0, 3), shirt, rng, yaw, bevel=0.08, chance=0.0)
    box((2, 1, 2), p(0, 0, 2), shirt, rng, yaw, bevel=0.08, chance=0.0)
    turn([(0.45, 0), (0.6, 0.15), (0.6, 0.95), (0.45, 1.1)], p(0, 0, 4.0), (236, 190, 150), rng, n=16)
    turn([(0.63, 0), (0.66, 0.35), (0.4, 0.6), (0.0, 0.66)], p(0, 0, 4.65), (88, 56, 36), rng, n=12)


# Cloth, wood, metal ------------------------------------------------------------------------------------------


def righted(ob, tones, rng, centre=None, chance=0.06):
    """A thin piece turned right side out and painted again (Blender turns some inside out). With `centre` it is a panel
    of a shell round that point and its first face is the outer one; without, a cloth: its first half faces down."""
    me = ob.data
    if centre is not None:
        if me.polygons[0].normal.dot(me.polygons[0].center - Vector(centre)) < 0:
            me.flip_normals()
    else:
        half = len(me.polygons) // 2
        wrong = [p.index for p in me.polygons if (p.normal.z > 0) != (p.index >= half)]
        if len(wrong) > len(me.polygons) * 0.75:
            me.flip_normals()
        elif wrong:
            import bmesh

            bm = bmesh.new()
            bm.from_mesh(me)
            bm.faces.ensure_lookup_table()
            bmesh.ops.reverse_faces(bm, faces=[bm.faces[i] for i in wrong])
            bm.to_mesh(me)
            bm.free()
    me.update()
    return F.colour(ob, tones, rng, chance)


def awning(a, b, c, d, colours, rng, n=9, sag=0.6, drop=0.8):
    """A striped cloth between four corners (a-b the back edge, d-c the front one), sagging, with a scalloped hem."""
    a, b, c, d = map(Vector, (a, b, c, d))
    for i in range(n):
        verts, steps = [], 5
        for j in range(steps + 1):
            t = j / steps
            for u in (i / n, (i + 1) / n):
                q = a.lerp(b, u).lerp(d.lerp(c, u), t)
                q.z -= sag * math.sin(math.pi * t) * (0.6 + 0.4 * math.sin(math.pi * u)) + 0.004 * (i % 2)  # (as bell_tent)
                verts.append(q)
        hem = [d.lerp(c, (i + x) / n) - Vector((0, 0, y)) for x, y in ((0.0, drop * 0.55), (0.25, drop * 0.92), (0.5, drop), (0.75, drop * 0.92), (1.0, drop * 0.55))]
        top, m = len(verts), len(verts) - 2
        faces = [(j * 2, j * 2 + 1, j * 2 + 3, j * 2 + 2) for j in range(steps)]
        verts += hem
        faces.append((m, m + 1, top + 4, top + 3, top + 2, top + 1, top))
        thick = [q + Vector((0, 0, 0.12)) for q in verts]
        N = len(verts)
        faces = faces + [tuple(x + N for x in f) for f in faces]
        tones = F.tone(colours[i % len(colours)])
        righted(F.mesh("cloth", verts + thick, faces, tones, rng), tones, rng)


def bell_tent(at, r, wall, peak, colours, rng, n=16, yaw=0.0, door=True, pole=GOLD):
    """A round tent: upright striped walls, a swept roof with a scalloped eave, a gilded pole top."""
    at = Vector(at)
    a0 = math.radians(yaw - 90)
    prof = [(1.14, wall - 0.1), (0.78, wall + (peak - wall) * 0.28), (0.46, wall + (peak - wall) * 0.56), (0.2, wall + (peak - wall) * 0.82), (0.05, peak)]
    for i in range(n):
        u0, u1 = a0 + (i + 0.0) / n * math.tau, a0 + (i + 1.0) / n * math.tau
        c = colours[i % len(colours)]

        def p(u, f, z):
            q = r * f + hair  # no two panels share a corner: the join would weld them and turn some inside out
            return at + Vector((math.cos(u) * q, math.sin(u) * q, z))

        hair = 0.004 * (i % 2)

        if not (door and i in (0, n - 1)):
            righted(F.mesh("wall", [p(u0, 1, 0), p(u1, 1, 0), p(u1, 1.0, wall), p(u0, 1.0, wall), p(u0, 0.96, 0), p(u1, 0.96, 0), p(u1, 0.96, wall), p(u0, 0.96, wall)], [(0, 1, 2, 3), (4, 7, 6, 5), (0, 4, 5, 1), (3, 2, 6, 7), (0, 3, 7, 4), (1, 5, 6, 2)], F.tone(c if i % 2 else CANVAS), rng, chance=0.06), F.tone(c if i % 2 else CANVAS), rng, at + V(0, 0, wall / 2))
        for j, ((f0, z0), (f1, z1)) in enumerate(zip(prof, prof[1:])):
            hair = 0.004 * (i % 2) + 0.008 * (j % 2)
            righted(F.mesh("roof", [p(u0, f0, z0), p(u1, f0, z0), p(u1, f1, z1), p(u0, f1, z1), p(u0, f0, z0 - 0.15), p(u1, f0, z0 - 0.15), p(u1, f1, z1 - 0.15), p(u0, f1, z1 - 0.15)], [(0, 1, 2, 3), (4, 7, 6, 5), (0, 4, 5, 1), (1, 5, 6, 2), (2, 6, 7, 3), (3, 7, 4, 0)], F.tone(c), rng, chance=0.06), F.tone(c), rng, at + V(0, 0, z0 - 2))
        um = (u0 + u1) / 2
        righted(F.mesh("scallop", [p(u0, 1.15, wall), p(u1, 1.15, wall), p(u1, 1.15, wall - 0.5), p(um, 1.15, wall - 1.15), p(u0, 1.15, wall - 0.5), p(u0, 1.11, wall), p(u1, 1.11, wall), p(u1, 1.11, wall - 0.5), p(um, 1.11, wall - 1.15), p(u0, 1.11, wall - 0.5)], [(0, 1, 2, 3, 4), (9, 8, 7, 6, 5), (0, 5, 6, 1), (1, 6, 7, 2), (2, 7, 8, 3), (3, 8, 9, 4), (4, 9, 5, 0)], F.tone(GOLD if i % 2 else c), rng, chance=0.05), F.tone(GOLD if i % 2 else c), rng, at + V(0, 0, wall - 0.5))
    post(0.18, 1.8, at + V(0, 0, peak - 0.2), S.WOOD_DARK, rng, n=6)
    turn([(0.0, 0), (0.42, 0.35), (0.42, 0.6), (0.0, 1.3)], at + V(0, 0, peak + 1.2), pole, rng, n=10)
    if door:
        for sx in (-1, 1):  # flaps tied back
            f = frame(at, yaw)
            q = f(sx * r * 0.36, -r * 0.94, 0)
            S.shard(q + V(0, 0, 0.1), q + V(0, 0, wall - 0.2), 1.3, 0.3, colours[0], rng, face=(0, -1, 0))


def rug(at, w, d, rng, yaw=0.0, base=CRIMSON, trim=GOLD, heart=TEAL):
    p = frame(at, yaw)
    box((w, d, 0.08), p(0, 0, 0.02), base, rng, yaw, chance=0.04)
    box((w * 0.84, d * 0.78, 0.04), p(0, 0, 0.09), trim, rng, yaw, chance=0.04)
    box((w * 0.78, d * 0.7, 0.04), p(0, 0, 0.12), heart, rng, yaw, chance=0.04)
    for i in (-1, 0, 1):
        prism([(-w * 0.1, 0), (0, -d * 0.24), (w * 0.1, 0), (0, d * 0.24)], p(i * w * 0.25, 0, 0.15), 0.04, (trim, base, trim)[i + 1], rng, yaw)
    for i in range(int(w / 0.4)):
        for sy in (-1, 1):
            box((0.1, 0.5, 0.05), p(-w / 2 + 0.2 + i * 0.4, sy * (d / 2 + 0.2), 0.02), CANVAS, rng, yaw)


def crate(at, s, rng, yaw=0.0, rgb=S.WOOD, fill=None):
    p = frame(at, yaw)
    box((s, s, s * 0.8), p(0, 0, 0), rgb, rng, yaw, bevel=0.04)
    for z in (0.0, 0.58):
        for sx, sy, w, d in ((0, -1, 1.06, 0.08), (0, 1, 1.06, 0.08), (-1, 0, 0.08, 1.06), (1, 0, 0.08, 1.06)):
            box((w * s, d * s, 0.2 * s), p(sx * s * 0.51, sy * s * 0.51, z * s + 0.02), S.WOOD_DARK, rng, yaw)
    if fill:
        for i in range(7):
            lump(p(rng.uniform(-0.33, 0.33) * s, rng.uniform(-0.33, 0.33) * s, s * 0.86), s * 0.2, fill, rng, kind=S.WARM)


def barrel(at, r, h, rng):
    turn([(r * 0.82, 0), (r, h * 0.35), (r, h * 0.65), (r * 0.82, h)], at, S.WOOD, rng, n=12)
    for z in (0.14, 0.5, 0.86):
        rr = r * (1.03 if z == 0.5 else 0.92)
        turn([(rr, 0), (rr + 0.04, 0.02), (rr + 0.04, h * 0.07), (rr, h * 0.08)], Vector(at) + V(0, 0, h * z - h * 0.04), IRON, rng, n=12)


def pot(at, s, rgb, rng, band=GOLD):
    turn([(0.45 * s, 0), (0.85 * s, 0.5 * s), (0.9 * s, 0.95 * s), (0.55 * s, 1.5 * s), (0.42 * s, 1.7 * s), (0.56 * s, 1.9 * s), (0.4 * s, 1.88 * s), (0.0, 1.5 * s)], at, rgb, rng, n=14)
    turn([(0.9 * s, 0), (0.95 * s, 0.05 * s), (0.95 * s, 0.14 * s), (0.88 * s, 0.2 * s)], Vector(at) + V(0, 0, 0.82 * s), band, rng, n=14)


def sack(at, s, rng, rgb=(206, 178, 128)):
    turn([(0.75 * s, 0), (0.95 * s, 0.35 * s), (0.85 * s, 0.9 * s), (0.3 * s, 1.25 * s), (0.5 * s, 1.5 * s), (0.0, 1.5 * s)], at, rgb, rng, n=9)


def parcel(at, w, h, rgb, rng, ribbon=S.WHITE, yaw=0.0):
    """A wrapped gift: a box, its lid, a cross of ribbon and a bow."""
    p = frame(at, yaw)
    box((w, w, h), p(0, 0, 0), rgb, rng, yaw, bevel=w * 0.03, chance=0.04)
    box((w * 1.1, w * 1.1, h * 0.2), p(0, 0, h * 0.86), rgb, rng, yaw, bevel=w * 0.03, chance=0.04)
    for a, b in ((w * 0.2, w * 1.13), (w * 1.13, w * 0.2)):
        box((a, b, h * 1.0), p(0, 0, 0.0), ribbon, rng, yaw, chance=0.04)
        box((a, b, h * 0.24), p(0, 0, h * 0.85), ribbon, rng, yaw, chance=0.04)
    for sx in (-1, 1):
        S.shard(p(0, 0, h * 1.05), p(sx * w * 0.42, 0, h * 1.05 + w * 0.3), w * 0.32, w * 0.2, ribbon, rng, face=(0, -1, 0))
    lump(p(0, 0, h * 1.1), w * 0.12, ribbon, rng, kind=S.PALE)


def rope(a, b, sag, rng, r=0.09, rgb=(176, 140, 92), n=10):
    a, b = Vector(a), Vector(b)
    return pipe([tuple(a.lerp(b, i / n) - V(0, 0, sag * math.sin(math.pi * i / n))) for i in range(n + 1)], [r] * (n + 1), rgb, rng, n=5)


def hung_lantern(at, rng, drop=1.2, rgb=(255, 196, 96), s=1.0):
    """A lantern hanging `drop` below `at`."""
    at = Vector(at)
    pipe([tuple(at), tuple(at - V(0, 0, drop))], [0.05, 0.05], IRON, rng, n=4)
    b = at - V(0, 0, drop + 1.3 * s)
    neon(k.lathe([(0.2 * s, 0), (0.48 * s, 0.35 * s), (0.48 * s, 0.75 * s), (0.2 * s, 1.1 * s)], b, n=10), rgb, 4.0)
    turn([(0.3 * s, 0), (0.22 * s, 0.1 * s), (0.22 * s, 0.14 * s), (0.0, 0.14 * s)], b - V(0, 0, 0.1 * s), GOLD, rng, n=8)
    turn([(0.36 * s, 0), (0.24 * s, 0.18 * s), (0.06 * s, 0.34 * s)], b + V(0, 0, 1.05 * s), GOLD, rng, n=8)


def lantern_string(a, b, sag, rng, n=5, rgb=(255, 196, 96), s=0.7):
    a, b = Vector(a), Vector(b)
    rope(a, b, sag, rng)
    for i in range(n):
        t = (i + 1) / (n + 1)
        hung_lantern(a.lerp(b, t) - V(0, 0, sag * math.sin(math.pi * t)), rng, 0.2, rgb, s)


def fire(at, s, rng, hot=(255, 214, 90), mid=EMBER, low=(255, 84, 30)):
    for i in range(9):
        a, r = i * 2.4, 0.5 * s * math.sqrt(i / 9)
        h = s * (2.6 - 1.4 * r / (0.5 * s)) * rng.uniform(0.85, 1.15)
        q = Vector(at) + V(math.cos(a) * r, math.sin(a) * r, 0)
        S.gem(q, q + V(rng.uniform(-0.2, 0.2) * s, rng.uniform(-0.2, 0.2) * s, h), 0.6 * s, (hot, mid, low)[min(2, i // 3)], 5.0, rng)


def brazier(at, rng, h=4.0, s=1.0, metal=IRON, **flame):
    turn([(0.9 * s, 0), (0.7 * s, 0.3), (0.28 * s, 0.6), (0.24 * s, h * 0.7), (0.4 * s, h * 0.8), (1.0 * s, h), (1.15 * s, h + 0.3 * s), (0.9 * s, h + 0.2 * s), (0, h)], at, metal, rng, n=12)
    for i in range(6):
        q = Vector(at) + polar(1.1 * s, i * 60, h + 0.1)
        S.shard(q, q + polar(0.3 * s, i * 60, 1.0 * s), 0.3 * s, 0.2 * s, GOLD, rng)
    fire(Vector(at) + V(0, 0, h), s, rng, **flame)


def column(at, h, r, rng, rgb=S.MARBLE, cap=GOLD, n=20):
    """A fluted column on a square foot, a gilded ring under its capital."""
    at = Vector(at)
    box((r * 2.9, r * 2.9, 0.5), at, rgb, rng, bevel=0.06, kind=S.PALE)
    turn([(r * 1.3, 0), (r * 1.35, 0.25), (r * 1.1, 0.5)], at + V(0, 0, 0.5), rgb, rng, n=n, kind=S.PALE)
    rings = []
    for z, q in ((1.0, 1.0), (h * 0.5, 0.97), (h - 1.6, 0.86)):
        rings.append([(at.x + r * q * (1 - 0.07 * (i % 2)) * math.cos(math.tau * i / (n * 2)), at.y + r * q * (1 - 0.07 * (i % 2)) * math.sin(math.tau * i / (n * 2)), at.z + z) for i in range(n * 2)])
    F.loft("column", rings, F.tone(rgb, S.PALE), rng, chance=0.05)
    turn([(r * 0.9, 0), (r * 1.06, 0.12), (r * 1.06, 0.3), (r * 0.9, 0.4)], at + V(0, 0, h - 1.75), cap, rng, n=n)
    turn([(r * 0.88, 0), (r * 1.3, 0.6), (r * 1.42, 0.8)], at + V(0, 0, h - 1.3), rgb, rng, n=n, kind=S.PALE)
    box((r * 3.0, r * 3.0, 0.5), at + V(0, 0, h - 0.5), rgb, rng, bevel=0.06, kind=S.PALE)


def steps(at, w, n, rng, yaw=0.0, rgb=SANDSTONE, rise=0.5, run=1.2):
    """Steps up towards local +Y, the top one's back on `at`."""
    p = frame(at, yaw)
    for i in range(n):
        box((w, run * (n - i), rise), p(0, -run * (n - i) / 2, rise * i), rgb, rng, yaw, bevel=0.05, kind=S.PALE, surface="rock")


def paving(r0, r1, z, h, rng, tints, n=None, a0=0.0, a1=360.0, gap=0.12, surface=None):
    """Rings of slabs laid like bricks from r0 to r1."""
    r, band = r0, 0
    while r < r1 - 0.1:
        w = min(2.4, r1 - r)
        m = n or max(6, round((a1 - a0) / 360 * math.tau * (r + w / 2) / 3.6))
        step = (a1 - a0) / m
        off = step / 2 * (band % 2) if a1 - a0 >= 360 else 0
        g = math.degrees(gap / (r + w / 2))
        for i in range(m):
            slab(r + gap / 2, r + w - gap / 2, a0 + off + i * step + g, a0 + off + (i + 1) * step - g, z, h * rng.uniform(0.85, 1.1), tints[rng.randrange(len(tints))], rng, kind=S.PALE, chance=0.15, step=8, surface=surface)
        r += w
        band += 1


def sun(at, r, rng, rays=16, glow=0.0, rgb=GOLD, face=True, upright_=True):
    """A sun emblem facing -Y (or lying, face up)."""
    before = names()
    for i in range(rays):
        a, long = i * 360 / rays, i % 2 == 0
        tip, half = r * (1.0 if long else 0.82), r * (0.13 if long else 0.09)
        prism([(r * 0.5, -half), (tip, 0), (r * 0.5, half)], (0, 0, 0), r * 0.1, rgb if long else TERRACOTTA, rng, yaw=a, chance=0.08)
    disc = k.lathe([(r * 0.55, 0), (r * 0.55, r * 0.12), (r * 0.46, r * 0.2), (0, r * 0.22)], (0, 0, 0), n=32)
    (neon(disc, rgb, glow) if glow else S.paint(disc, rgb, rng, chance=0.05))
    if face:
        turn([(r * 0.34, 0), (r * 0.38, r * 0.06), (r * 0.34, r * 0.1), (r * 0.3, 0.0)], (0, 0, r * 0.16), GOLD_DARK, rng, n=24)
        lump((0, 0, r * 0.24), (r * 0.16, r * 0.16, r * 0.07), (255, 226, 130), rng)
    if upright_:
        upright(before, at)
    else:
        for ob in since(before):
            ob.data.transform(Matrix.Translation(Vector(at)))


def crescent(at, r, rng, rgb=GOLD, thick=0.5):
    """A crescent moon standing upright on its back, horns up, facing -Y."""
    pts = [(r * math.cos(math.radians(a)), r * math.sin(math.radians(a))) for a in range(150, 391, 12)]
    inner = [(r * 0.8 * math.cos(math.radians(a)), r * 0.3 + r * 0.8 * math.sin(math.radians(a))) for a in range(378, 161, -12)]
    n = len(pts)
    before = names()
    for j in range(n - 1):  # a strip of quads between the two arcs
        t0, t1 = j / (n - 1), (j + 1) / (n - 1)
        a0, a1, b0, b1 = Vector(pts[j]), Vector(pts[j + 1]), _along(inner[::-1], t0), _along(inner[::-1], t1)
        prism([tuple(a0), tuple(a1), tuple(b1), tuple(b0)], (0, 0, -thick / 2), thick, rgb, rng, chance=0.06)
    upright(before, at)


def _along(pts, t):
    x = t * (len(pts) - 1)
    i = min(int(x), len(pts) - 2)
    return Vector(pts[i]).lerp(Vector(pts[i + 1]), x - i)


def paw(at, r, rng, rgb=GOLD, glow=0.0, h=0.12, yaw=0.0, upright_=False):
    """A paw print: lying flat, or facing -Y with `upright_`."""
    before = names()
    for x, y, rx, ry in ((0, -0.22, 0.46, 0.38), (-0.5, 0.2, 0.19, 0.25), (-0.18, 0.5, 0.19, 0.27), (0.2, 0.5, 0.19, 0.27), (0.52, 0.2, 0.19, 0.25)):
        ob = k.cyl(1.0, h, (0, 0, h / 2), n=18)
        ob.data.transform(Matrix.Translation(Vector((x * r, y * r, 0))) @ Matrix.Diagonal((rx * r, ry * r, 1, 1)))
        (neon(ob, rgb, glow) if glow else S.paint(ob, rgb, rng, chance=0.05))
    if upright_:
        upright(before, at)
    else:
        m = Matrix.Translation(Vector(at)) @ Matrix.Rotation(math.radians(yaw), 4, "Z")
        for ob in since(before):
            ob.data.transform(m)


def banner(at, w, h, rgb, rng, yaw=0.0, emblem="sun", trim=GOLD):
    """A long banner hanging from a bar whose middle is `at`, with a trim and an emblem on its front."""
    p = frame(at, yaw)
    pipe([tuple(p(-w * 0.6, 0)), tuple(p(w * 0.6, 0))], [0.14, 0.14], S.WOOD_DARK, rng, n=6)
    for sx in (-1, 1):
        lump(p(sx * w * 0.62, 0), 0.26, GOLD, rng)
    flag(p(0, 0, -0.05), w, h, trim, rng, yaw)
    flag(p(0, -0.06, -0.05), w * 0.86, h * 0.94, rgb, rng, yaw)
    before = names()
    if emblem == "sun":
        sun((0, 0, 0), w * 0.36, rng, rays=12)
    elif emblem == "moon":
        crescent((0, 0, 0), w * 0.26, rng, thick=0.1)
    elif emblem == "paw":
        paw((0, 0, 0), w * 0.36, rng, upright_=True)
    elif emblem == "trident":
        for x in (-0.22, 0, 0.22):
            box((w * 0.07, 0.1, w * 0.45), (x * w, 0, 0), GOLD, rng)
        box((w * 0.5, 0.1, w * 0.07), (0, 0, 0), GOLD, rng)
        box((w * 0.08, 0.1, w * 0.6), (0, 0, -w * 0.55), GOLD, rng)
    elif emblem:
        words(emblem, (0, 0, 0), w * 0.6, GOLD)
    m = Matrix.Translation(p(0, -0.16, -h * 0.4)) @ Matrix.Rotation(math.radians(yaw), 4, "Z")
    for ob in since(before):
        ob.data.transform(m)


def board(at, w, h, text, rng, yaw=0.0, size=None, rgb=S.WOOD, ink=GOLD):
    """A carved name board facing local -Y, its middle on `at`."""
    p = frame(at, yaw)
    box((w, 0.5, h), p(0, 0, -h / 2), S.WOOD_DARK, rng, yaw, bevel=0.1)
    for i in range(3):
        box((w - 0.4, 0.16, (h - 0.5) / 3 - 0.06), p(0, -0.26, -h / 2 + 0.25 + i * (h - 0.5) / 3), rgb, rng, yaw)
    words(text, p(0, -0.42, 0), size or min(h * 0.62, w / max(1, len(text)) * 1.35), ink, yaw=yaw, glow=0.15)
    for sx in (-1, 1):
        for sz in (-1, 1):
            lump(p(sx * (w / 2 - 0.12), -0.22, sz * (h / 2 - 0.12)), 0.2, GOLD, rng)


def tusk(base, tip, bulge, r, rng, rgb=IVORY, bands=()):
    """A great curved tusk from `base` to `tip`, bowed by the vector `bulge`, with gold bands at the fractions `bands`."""
    b, t, w = Vector(base), Vector(tip), Vector(bulge)
    pts, rad = [], []
    last, n = (8, 8) if r < 0.6 else (14, 14)
    for i in range(last + 1):
        u = i / last
        pts.append(tuple((1 - u) ** 2 * b + 2 * u * (1 - u) * ((b + t) / 2 + w) + u * u * t))
        rad.append(max(0.05, r * (1 - u ** 1.6)))
    coarse(S.paint(k.tube(pts, rad, n=n), rgb, rng, surface="horn", kind=S.PALE, chance=0.06), 0.25)
    for f in bands:
        i = round(f * (last - 1))
        a, c = Vector(pts[i]), Vector(pts[i + 1])
        c = a + (c - a).normalized() * r * 0.45
        S.paint(k.tube([tuple(a), tuple(c)], [rad[i] + 0.14, rad[i] + 0.1], n=n), GOLD, rng, chance=0.05)
    return pts


def water(outline, z, rng, deep=(38, 136, 176)):
    """A glossy sheet of water inside `outline` [(x, y), ...]."""
    ob = F.mesh("water", [(x, y, z) for x, y in outline] + [(x, y, z - 0.2) for x, y in outline], [tuple(range(len(outline))), tuple(range(len(outline), 2 * len(outline)))[::-1]] + [(i, i + len(outline), (i + 1) % len(outline) + len(outline), (i + 1) % len(outline)) for i in range(len(outline))], F.tone(deep, S.COOL), rng)
    m = k.mat("still_water", deep, kind="flat", rough=0.06)
    bsdf = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    if not any(n.type == "BUMP" for n in m.node_tree.nodes):
        noise, bump = m.node_tree.nodes.new("ShaderNodeTexNoise"), m.node_tree.nodes.new("ShaderNodeBump")
        noise.inputs["Scale"].default_value = 1.4
        co = m.node_tree.nodes.new("ShaderNodeNewGeometry")
        m.node_tree.links.new(co.outputs["Position"], noise.inputs["Vector"])
        bump.inputs["Strength"].default_value = 0.12
        m.node_tree.links.new(noise.outputs[0], bump.inputs["Height"])
        m.node_tree.links.new(bump.outputs["Normal"], bsdf.inputs["Normal"])
    ob.data.materials.clear()
    ob.data.materials.append(m)
    return ob


def glass(ob):
    """Clear glass (Glass in the game)."""
    m = bpy.data.materials.get("clear_glass")
    if not m:
        m = bpy.data.materials.new("clear_glass")
        try:
            m.use_nodes = True
        except Exception:
            pass
        nt = m.node_tree
        out = next(n for n in nt.nodes if n.type == "OUTPUT_MATERIAL")
        mix, clear, shine = nt.nodes.new("ShaderNodeMixShader"), nt.nodes.new("ShaderNodeBsdfTransparent"), nt.nodes.new("ShaderNodeBsdfGlossy")
        clear.inputs[0].default_value = (0.9, 0.97, 1.0, 1)
        shine.inputs["Roughness"].default_value = 0.08
        rim = nt.nodes.new("ShaderNodeLayerWeight")
        rim.inputs[0].default_value = 0.25
        nt.links.new(rim.outputs["Fresnel"], mix.inputs[0])
        nt.links.new(clear.outputs[0], mix.inputs[1])
        nt.links.new(shine.outputs[0], mix.inputs[2])
        nt.links.new(mix.outputs[0], out.inputs[0])
    ob.data.materials.clear()
    ob.data.materials.append(m)
    return ob
