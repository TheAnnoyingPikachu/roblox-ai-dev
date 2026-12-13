"""Paints the coats of the Animal Stations creatures (decisions 0058, 0181): a texture of its own per coat for the
models already uploaded. The position of every texel is baked through the model's own UVs, so a pattern runs across
an animal without a seam at its UV islands; how light a texel is comes from the painted texture, so the face and the
markings still read.

blender --background --factory-startup --python tools/blender/stations/coats.py -- [--card] [--coats=a,b] [asset ...]

Run after export_assets.py. Reads assets/stations/<asset>.fbx and .png (the files the upload sends) and writes
assets/stations/<asset>_<coat>.jpg (what the upload sends; a PNG is six times larger). With no names, paints every
creature in the manifest. --card also renders a presentation card of each (build/blender/stations/beauty/).

Rainbow: liquid colour flowing from nose to tail, with a pearl sheen. Ember: cooled lava, cracked and glowing.
Frost: glacier ice, frost ferns and settled snow. Storm: thundercloud split by lightning. Obsidian: black volcanic
glass with violet fractures. Verdant: overlapping leaves, vines and flowers. Gilded: polished gold, filigree and
gems. Spectral: rising spirit smoke. Galaxy: deep space, nebulae, stars and constellations. Prismatic: cut crystal.
"""

import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.dont_write_bytecode = True
sys.path.insert(0, HERE)

import bpy  # noqa: E402
import kit  # noqa: E402
import numpy as np  # noqa: E402

FILES = os.path.join(kit.ROOT, "assets", "stations")
CARD_GLOW = ((255, 70, 90), (70, 220, 255), (255, 210, 60), (170, 90, 255), (90, 255, 130))  # a card's Neon pieces


def pixels(img):
    w, h = img.size
    a = np.empty(w * h * 4, dtype=np.float32)
    img.pixels.foreach_get(a)
    return a.reshape(h, w, 4)[..., :3]


def hsv(h, s, v):
    """Arrays of hue, saturation and value (0 to 1) to RGB."""
    i = np.floor(h * 6).astype(int) % 6
    f = h * 6 - np.floor(h * 6)
    p, q, t = v * (1 - s), v * (1 - s * f), v * (1 - s * (1 - f))
    return np.stack(
        [np.choose(i, [v, q, p, p, t, v]), np.choose(i, [t, v, v, q, p, p]), np.choose(i, [p, p, t, v, v, q])],
        axis=-1,
    )


def bake(name):
    """Imports the exported model and bakes where each texel is. Returns (positions, which texels the model uses,
    the painted texture's lightness stretched to 0..1, its painted meshes, its Neon meshes)."""
    kit.reset()
    bpy.ops.import_scene.fbx(filepath=os.path.join(FILES, f"{name}.fbx"))
    meshes = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    kit._select(meshes)
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    painted = [o for o in meshes if not o.name.endswith("_glow")]
    source = bpy.data.images.load(os.path.join(FILES, f"{name}.png"), check_existing=False)
    size = source.size[0]

    where = bpy.data.images.new("where", size, size, alpha=False, float_buffer=True)
    where.colorspace_settings.name = "Non-Color"
    target = bpy.data.materials.new("target")
    target.use_nodes = True
    node = target.node_tree.nodes.new("ShaderNodeTexImage")
    node.image = where
    target.node_tree.nodes.active = node
    for ob in painted:
        ob.data.materials.clear()
        ob.data.materials.append(target)
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 1
    kit._select(painted)
    bpy.ops.object.bake(type="POSITION", use_clear=True, margin=16)

    at = pixels(where)
    on = np.abs(at).sum(axis=-1) > 1e-6  # texels the model uses (and the margin round them)
    if not on.any():
        raise ValueError(f"{name}: the position bake is empty")
    rgb = pixels(source)
    lum = rgb @ np.array([0.3, 0.59, 0.11], dtype=np.float32)
    dark, light = np.percentile(lum[on], (4, 96))
    t = np.clip((lum - dark) / max(light - dark, 1e-3), 0, 1)
    return at, on, t, painted, [o for o in meshes if o.name.endswith("_glow")]


def bake(name):
    """Imports the exported model and bakes where each texel is. Returns (positions, which texels the model uses,
    the painted texture's lightness stretched to 0..1, its painted meshes, its Neon meshes)."""
    kit.reset()
    bpy.ops.import_scene.fbx(filepath=os.path.join(FILES, f"{name}.fbx"))
    meshes = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    kit._select(meshes)
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    painted = [o for o in meshes if not o.name.endswith("_glow")]
    source = bpy.data.images.load(os.path.join(FILES, f"{name}.png"), check_existing=False)
    size = source.size[0]

    where = bpy.data.images.new("where", size, size, alpha=False, float_buffer=True)
    where.colorspace_settings.name = "Non-Color"
    target = bpy.data.materials.new("target")
    target.use_nodes = True
    node = target.node_tree.nodes.new("ShaderNodeTexImage")
    node.image = where
    target.node_tree.nodes.active = node
    for ob in painted:
        ob.data.materials.clear()
        ob.data.materials.append(target)
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 1
    kit._select(painted)
    bpy.ops.object.bake(type="POSITION", use_clear=True, margin=16)

    at = pixels(where)
    on = np.abs(at).sum(axis=-1) > 1e-6  # texels the model uses (and the margin round them)
    if not on.any():
        raise ValueError(f"{name}: the position bake is empty")
    rgb = pixels(source)
    lum = rgb @ np.array([0.3, 0.59, 0.11], dtype=np.float32)
    dark, light = np.percentile(lum[on], (4, 96))
    t = np.clip((lum - dark) / max(light - dark, 1e-3), 0, 1)
    return at, on, t, painted, [o for o in meshes if o.name.endswith("_glow")]


def save(name, out, on, style):
    """Writes `out` (size x size x 3) as assets/stations/<name>_<style>.jpg and returns the image."""
    out = np.where(on[..., None], out, 0.5)
    size = out.shape[0]
    img = bpy.data.images.new(f"{name}_{style}", size, size, alpha=False)
    img.pixels.foreach_set(np.concatenate([out, np.ones((size, size, 1))], axis=-1).astype(np.float32).ravel())
    img.file_format = "JPEG"
    img.save(filepath=os.path.join(FILES, f"{name}_{style}.jpg"), quality=82)
    return img


def cells(i, j, k, seed):
    """A number from 0 to 1 for each lattice point, the same every run."""
    h = i.astype(np.uint32) * np.uint32(374761393) + j.astype(np.uint32) * np.uint32(668265263)
    h += k.astype(np.uint32) * np.uint32(2246822519) + np.uint32(seed * 3266489917 % 4294967296)
    h = (h ^ (h >> np.uint32(13))) * np.uint32(1274126177)
    return ((h ^ (h >> np.uint32(16))) & np.uint32(0xFFFFFF)).astype(np.float32) / float(0x1000000)


def noise(p, seed):
    i = np.floor(p).astype(np.int64)
    f = (p - i).astype(np.float32)
    f = f * f * (3 - 2 * f)
    out = 0.0
    for dx in (0, 1):
        for dy in (0, 1):
            for dz in (0, 1):
                w = (f[..., 0] if dx else 1 - f[..., 0]) * (f[..., 1] if dy else 1 - f[..., 1])
                w = w * (f[..., 2] if dz else 1 - f[..., 2])
                out = out + w * cells(i[..., 0] + dx, i[..., 1] + dy, i[..., 2] + dz, seed)
    return out


def clouds(p, scale, seed):
    """Layered noise, 0 to 1, round about 0.5."""
    total, weight = 0.0, 0.0
    for o in range(4):
        amp = 0.55**o
        total = total + amp * noise(p * scale * 2**o, seed + o)
        weight += amp
    return total / weight


def smooth(x, lo, hi):
    t = np.clip((x - lo) / (hi - lo), 0, 1)
    return t * t * (3 - 2 * t)


def paint(colour):
    return np.array(colour, dtype=np.float32) / 255


def over(base, colour, amount):
    return base + (paint(colour) - base) * np.clip(amount, 0, 1)[..., None]


def blur(a, on, r):
    """The mean of `a` over the model's own texels within `r` texels."""

    def box(x):
        for axis in (0, 1):
            pad = [(r + 1, r) if d == axis else (0, 0) for d in range(2)]
            c = np.cumsum(np.pad(x, pad, mode="edge"), axis=axis, dtype=np.float64)
            x = (np.take(c, range(2 * r + 1, c.shape[axis]), axis=axis) - np.take(c, range(0, x.shape[axis]), axis=axis)) / (
                2 * r + 1
            )
        return x

    m = on.astype(np.float64)
    return (box(a * m) / np.maximum(box(m), 1e-6)).astype(np.float32)


def stars(p, density, share, radius, seed, points=False):
    """Stars scattered through space: in `share` of the cells, `density` cells a model length. 0 to 1."""
    q = p * density
    i = np.floor(q).astype(np.int64)
    at = [radius + (1 - 2 * radius) * cells(i[..., 0], i[..., 1], i[..., 2], seed + n) for n in (1, 2, 3)]
    d = (q - i) - np.stack(at, axis=-1)
    size = 0.55 + 0.45 * cells(i[..., 0], i[..., 1], i[..., 2], seed + 4)
    there = cells(i[..., 0], i[..., 1], i[..., 2], seed) < share
    dist = np.sqrt((d * d).sum(axis=-1))
    glow = np.clip(1 - dist / (radius * size), 0, 1) ** 1.5
    if points:  # four long points, along two of the axes of space
        for a, b in ((1, 2), (2, 1), (0, 2)):
            thin = np.exp(-((d[..., b] ** 2 + d[..., (3 - a - b)] ** 2) / (radius * 0.09) ** 2))
            glow = np.maximum(glow, thin * np.clip(1 - np.abs(d[..., a]) / (radius * 2.4 * size), 0, 1))
    return np.where(there, glow, 0).astype(np.float32)


def height(p, on):
    """0 at the feet to 1 at the top."""
    return p[..., 2] / max(float(p[..., 2][on].max()), 1e-6)


def warp(p, scale, amount, seed):
    return p + amount * (np.stack([clouds(p, scale, seed + n) for n in (0, 1, 2)], axis=-1) - 0.5)


def ramp(x, stops):
    """`x` (0 to 1) through colour stops [(at, (r, g, b)), ...]."""
    at = [s[0] for s in stops]
    return np.stack([np.interp(x, at, [s[1][c] / 255 for s in stops]) for c in range(3)], axis=-1).astype(np.float32)


def line(x, at, width):
    """1 where `x` crosses `at`, fading out `width` away."""
    return 1 - smooth(np.abs(x - at), 0.0, width)


def worley(p, density, seed):
    """Rounded cells: each texel's cell, the way from that cell's centre, and how far it is from the edge."""
    q = p * density
    i = np.floor(q).astype(np.int64)
    first = np.full(p.shape[:2], 9.0, dtype=np.float32)
    second = first.copy()
    who = np.zeros(p.shape, dtype=np.int64)
    way = np.zeros(p.shape, dtype=np.float32)
    for dx in (-1, 0, 1):
        for dy in (-1, 0, 1):
            for dz in (-1, 0, 1):
                c = i + np.array([dx, dy, dz])
                at = c + np.stack([cells(c[..., 0], c[..., 1], c[..., 2], seed + n) for n in (1, 2, 3)], axis=-1)
                d = (q - at).astype(np.float32)
                dist = np.sqrt((d * d).sum(axis=-1))
                nearer = dist < first
                second = np.where(nearer, first, np.minimum(second, dist))
                first = np.where(nearer, dist, first)
                who = np.where(nearer[..., None], c, who)
                way = np.where(nearer[..., None], d, way)
    return who, way, second - first


def of(who, seed):
    return cells(who[..., 0], who[..., 1], who[..., 2], seed)


def glow(out, amount, colour, strength=1.0):
    return out + (np.clip(amount, 0, 1) * strength)[..., None] * paint(colour)


def markings(on, t):
    """The animal's own painted markings and edges, to light up."""
    return np.clip((t - blur(t, on, 9)) * 3.2 - 0.12, 0, 1)


def keep_dark(out, t):
    """Eyes and nostrils stay dark under any coat."""
    return np.clip(out * (0.3 + 0.7 * smooth(t, 0.0, 0.09))[..., None], 0, 1)


def rainbow(p, on, t):
    q = warp(p, 2.6, 0.45, 431)
    hue = (1.25 * (q[..., 1] * 1.1 + (1 - q[..., 2]) * 0.75) + 0.13 * np.sin(clouds(q, 3.0, 433) * 19)) % 1.0
    out = hsv(hue, 0.95 - 0.22 * t, 0.42 + 0.6 * t**0.75).astype(np.float32)
    swirl = np.abs(np.sin(clouds(warp(p, 4.0, 0.3, 435), 3.5, 437) * 31))
    out = over(out, (255, 255, 255), (1 - smooth(swirl, 0.04, 0.3)) * 0.42 * smooth(t, 0.15, 0.7))
    out = over(out, (255, 255, 255), smooth(t, 0.8, 1.0) * 0.3)
    out = glow(out, stars(p, 13, 0.18, 0.22, 439, points=True), (255, 255, 255), 1.3)
    return keep_dark(out, t)


def ember(p, on, t):
    who, _, edge = worley(warp(p, 4.0, 0.12, 301), 6.5, 303)
    out = ramp(t * 0.8 + 0.2 * clouds(p, 14.0, 305), [(0, (14, 7, 7)), (0.55, (54, 28, 23)), (1, (128, 76, 52))])
    out = out * (0.75 + 0.5 * of(who, 307))[..., None]
    hot = np.clip(smooth(clouds(p, 2.5, 309), 0.35, 0.68) * 0.75 + (1 - smooth(height(p, on), 0.05, 0.5)) * 0.75, 0, 1)
    out = over(out, (196, 36, 6), (1 - smooth(edge, 0.03, 0.36)) * (0.35 + 0.65 * hot))
    out = over(out, (255, 122, 12), 1 - smooth(edge, 0.02, 0.09 + 0.09 * hot))
    out = over(out, (255, 236, 130), (1 - smooth(edge, 0.0, 0.055)) * (0.35 + 0.65 * hot))
    out = over(out, (255, 112, 24), smooth(t, 0.72, 1.0) * 0.4)
    out = glow(out, stars(p, 55, 0.08, 0.3, 311), (255, 180, 60))
    return keep_dark(out, t)


def frost(p, on, t):
    out = ramp(t, [(0, (14, 34, 86)), (0.35, (44, 108, 186)), (0.7, (142, 204, 243)), (1, (234, 250, 255))])
    who, _, edge = facets(p, 7.0, 323)
    out = out * (0.84 + 0.3 * of(who, 325))[..., None]
    out = over(out, (225, 248, 255), (1 - smooth(edge, 0.004, 0.028)) * 0.5)
    fern = line(clouds(warp(p, 5.0, 0.1, 321), 11.0, 327), 0.5, 0.03)
    out = over(out, (245, 253, 255), fern * smooth(clouds(p, 3.0, 329), 0.4, 0.65) * 0.8)
    up = height(p, on)
    out = over(out, (16, 52, 132), (1 - smooth(up, 0.0, 0.32)) * 0.5)
    out = over(out, (250, 253, 255), smooth(up, 0.66, 0.9) * smooth(clouds(p, 9.0, 331), 0.42, 0.64) * 0.8)
    out = over(out, (150, 235, 255), stars(p, 14, 0.22, 0.3, 333) * 0.6)
    out = glow(out, stars(p, 14, 0.22, 0.3, 333, points=True), (255, 255, 255), 1.4)
    return keep_dark(out, t)


def storm(p, on, t):
    out = ramp(
        t * 0.75 + 0.25 * clouds(p, 5.0, 341), [(0, (8, 10, 26)), (0.5, (38, 48, 84)), (1, (122, 140, 184))]
    )
    out = over(out, (80, 92, 134), smooth(clouds(warp(p, 3.0, 0.3, 343), 4.0, 345), 0.48, 0.72) * 0.55)
    jag = warp(p, 24.0, 0.055, 355)
    for seed, scale, width in ((347, 3.0, 0.011), (349, 5.5, 0.007)):
        d = np.abs(clouds(warp(jag, 6.0, 0.16, seed + 8), scale, seed) - 0.5)
        here = smooth(clouds(p, 2.2, seed + 4), 0.4, 0.6)
        out = over(out, (34, 130, 255), (1 - smooth(d, 0.0, width * 6)) * here * 0.8)
        out = over(out, (200, 244, 255), (1 - smooth(d, width * 0.5, width * 1.7)) * here)
        out = over(out, (255, 252, 170), (1 - smooth(d, 0.0, width * 0.7)) * here)
    out = over(out, (120, 196, 255), smooth(t, 0.76, 1.0) * 0.3)
    out = glow(out, stars(p, 40, 0.08, 0.3, 351), (255, 250, 180))
    return keep_dark(out, t)


def obsidian(p, on, t):
    out = ramp(t, [(0, (2, 1, 4)), (0.6, (9, 6, 16)), (1, (34, 24, 50))])
    who, _, _ = facets(p, 5.0, 375)
    tone = of(who, 377)
    out = out * (0.6 + 0.9 * tone)[..., None]
    out = over(out, (58, 34, 104), smooth(tone, 0.82, 0.95) * 0.7)  # a few faces catch the violet
    q = warp(p, 3.0, 0.35, 361)
    out = over(out, (62, 36, 118), smooth(np.sin(clouds(q, 2.4, 363) * 44), 0.93, 1.0) * 0.5)
    shine = (p @ np.array([0.3, 0.62, 0.72], dtype=np.float32) + 0.25 * (clouds(q, 4.0, 365) - 0.5)) * 2.8
    streak = np.exp(-(((shine % 1.0) - 0.5) / 0.028) ** 2)
    out = over(out, (226, 214, 255), streak * smooth(clouds(p, 5.0, 367), 0.45, 0.62) * 0.75)
    _, _, edge = worley(warp(p, 7.0, 0.08, 369), 4.0, 371)
    here = smooth(clouds(p, 2.5, 373), 0.46, 0.64)
    out = over(out, (96, 16, 164), (1 - smooth(edge, 0.0, 0.12)) * here * 0.55)
    out = over(out, (222, 118, 255), (1 - smooth(edge, 0.006, 0.032)) * here)
    out = over(out, (120, 76, 204), markings(on, t) * 0.55)
    out = glow(out, stars(p, 12, 0.15, 0.24, 379, points=True), (235, 220, 255), 1.2)
    return keep_dark(out, t)


def verdant(p, on, t):
    who, way, edge = worley(warp(p, 4.0, 0.12, 381), 10.0, 383)
    out = ramp(of(who, 385), [(0, (20, 78, 28)), (0.45, (48, 126, 38)), (0.75, (110, 174, 42)), (1, (194, 212, 62))])
    axis = np.stack([of(who, s) - 0.5 for s in (387, 389, 391)], axis=-1)
    axis = axis / np.maximum(np.sqrt((axis * axis).sum(axis=-1, keepdims=True)), 1e-3)
    along = (way * axis).sum(axis=-1)
    across = np.sqrt(np.clip((way * way).sum(axis=-1) - along**2, 0, None))
    out = over(out, (196, 236, 128), (1 - smooth(across, 0.02, 0.09)) * 0.65)
    out = over(out, (170, 220, 110), smooth(np.sin(along * 22 + across * 26), 0.8, 1.0) * 0.35)
    out = over(out, (8, 36, 14), (1 - smooth(edge, 0.02, 0.13)) * 0.8)
    out = out * (0.48 + 0.78 * t)[..., None]
    vine = clouds(warp(p, 5.0, 0.2, 393), 3.0, 395)
    out = over(out, (86, 52, 26), line(vine, 0.5, 0.022))
    out = over(out, (176, 134, 70), line(vine, 0.5, 0.007))
    for seed, petal in ((397, (255, 140, 196)), (399, (255, 252, 244))):
        f = stars(p, 11, 0.16, 0.34, seed)
        out = over(out, petal, smooth(f, 0.08, 0.2))
        out = over(out, (255, 198, 30), smooth(f, 0.5, 0.62))
    return keep_dark(out, t)


def gilded(p, on, t):
    q = warp(p, 2.5, 0.25, 401)
    band = 0.5 + 0.5 * np.sin((q @ np.array([0.35, 0.6, 0.72], dtype=np.float32)) * 15)
    out = ramp(
        np.clip(t * 0.45 + band**2 * 0.55, 0, 1),
        [(0, (44, 20, 2)), (0.3, (108, 60, 6)), (0.6, (182, 122, 14)), (0.82, (232, 176, 40)), (1, (255, 232, 140))],
    )
    d = np.abs(np.sin(clouds(warp(p, 6.0, 0.18, 403), 5.5, 405) * 28))
    here = smooth(clouds(p, 3.0, 407), 0.4, 0.58)
    out = over(out, (255, 244, 180), smooth(d, 0.14, 0.26) * (1 - smooth(d, 0.3, 0.5)) * here * 0.6)
    out = over(out, (86, 44, 2), (1 - smooth(d, 0.07, 0.2)) * here * 0.8)
    for seed, gem in ((409, (214, 16, 52)), (411, (26, 88, 236)), (413, (16, 172, 110))):
        g = stars(p, 8, 0.11, 0.32, seed)
        out = over(out, (255, 240, 160), smooth(g, 0.02, 0.1))
        out = over(out, gem, smooth(g, 0.16, 0.22))
        out = over(out, (255, 255, 255), smooth(g, 0.62, 0.74) * 0.9)
    out = glow(out, stars(p, 13, 0.2, 0.22, 415, points=True), (255, 248, 214), 1.4)
    return keep_dark(out, t)


def spectral(p, on, t):
    rising = warp(p, 3.0, 0.35, 421) * np.array([1.0, 1.0, 0.35], dtype=np.float32)
    out = ramp(
        np.clip(t * 0.45 + (clouds(rising, 6.0, 423) - 0.5) * 1.7 + 0.1, 0, 1),
        [(0, (3, 12, 28)), (0.35, (8, 52, 68)), (0.65, (30, 132, 128)), (1, (170, 248, 228))],
    )
    out = over(out, (170, 255, 232), line(clouds(rising, 4.5, 425), 0.5, 0.038) * 0.8)
    out = over(out, (8, 22, 62), (1 - smooth(height(p, on), 0.0, 0.46)) * 0.72)
    out = over(out, (148, 255, 224), markings(on, t) * 0.9)
    out = glow(out, stars(p, 40, 0.1, 0.36, 427), (180, 255, 232))
    out = glow(out, stars(p, 11, 0.16, 0.26, 429, points=True), (220, 255, 244), 1.3)
    return keep_dark(out, t)


def galaxy(p, on, t):
    deep = clouds(p, 3.0, 5)
    out = over(np.broadcast_to(paint((9, 5, 32)), p.shape).copy(), (38, 18, 98), smooth(deep, 0.35, 0.7))
    warp = np.stack([clouds(p, 2.5, s) for s in (41, 43, 47)], axis=-1) - 0.5
    q = p + 0.45 * warp
    out = over(out, (196, 44, 176), smooth(clouds(q, 2.6, 11), 0.5, 0.72) * 0.9)
    out = over(out, (24, 178, 214), smooth(clouds(q, 3.4, 23), 0.54, 0.74) * 0.85)
    out = over(out, (255, 150, 110), smooth(clouds(q, 5.0, 31), 0.63, 0.78) * 0.8)
    out = over(out, (4, 2, 14), smooth(clouds(q, 7.0, 53), 0.56, 0.72) * 0.55)  # dust lanes
    # the band: a plane slanted through the body, pale and crowded with stars
    centre = p[on].mean(axis=0)
    d = np.abs((p - centre + 0.18 * warp) @ np.array([0.2, -0.55, 0.81], dtype=np.float32))
    band = np.exp(-((d / 0.085) ** 2)) * (0.6 + 0.8 * clouds(p, 9.0, 61))
    out = over(out, (150, 135, 235), band * 0.55)
    out = over(out, (255, 225, 250), np.exp(-((d / 0.03) ** 2)) * smooth(clouds(q, 8.0, 67), 0.45, 0.75) * 0.6)
    out = out * (0.5 + 0.8 * t)[..., None]  # the animal's own shading, so its form and face still read
    # its markings, lit like constellations
    lit = np.clip((t - blur(t, on, 9)) * 3.2 - 0.12, 0, 1)
    out = over(out, (130, 235, 255), lit * 0.85)
    light = stars(p, 105, 0.17, 0.36, 101) + stars(p, 55, 0.05 + 0.3, 0.26, 103) * band
    light = light + stars(p, 40, 0.1, 0.3, 107)
    out = out + (np.clip(light, 0, 1)[..., None]) * paint((235, 240, 255)) * 1.15
    # the bright ones: a coloured halo and four long points
    for seed, halo in ((111, (90, 190, 255)), (131, (255, 120, 215))):
        big = stars(p, 9, 0.3, 0.36, seed, points=True) ** 1.6
        out = over(out, halo, stars(p, 9, 0.3, 0.36, seed) * 0.75)
        out = out + big[..., None] * paint((255, 248, 232)) * 1.8
    return np.clip(out, 0, 1)


def facets(p, density, seed):
    """Cut crystal: space split into tetrahedra, so a surface is cut into sharp triangular facets. For each texel
    its facet's lattice point, the way from the facet's middle to the texel, and how near the facet's edge it is."""
    turn = np.array([[0.74, -0.51, 0.44], [0.59, 0.8, -0.07], [-0.32, 0.31, 0.9]], dtype=np.float32)
    q = (p @ turn.T) * density + 0.45 * (np.stack([clouds(p, 5.0, seed + n) for n in (5, 6, 7)], axis=-1) - 0.5)
    i = np.floor(q).astype(np.int64)
    f = (q - i).astype(np.float32)
    order = np.argsort(-f, axis=-1)
    a, b, c = np.moveaxis(np.take_along_axis(f, order, axis=-1), -1, 0)
    who = np.stack([i[..., 0] * 3 + order[..., 0], i[..., 1] * 3 + order[..., 1], i[..., 2]], axis=-1)
    way = np.stack([a - 0.75, b - 0.5, c - 0.25], axis=-1)
    edge = np.minimum.reduce([c, 1 - a, (a - b) * 0.707, (b - c) * 0.707])
    return who, way, edge


def prismatic(p, on, t):
    who, way, edge = facets(p, 7.5, 201)
    one = lambda seed: cells(who[..., 0], who[..., 1], who[..., 2], seed)
    # an oil-slick flow from nose to tail and foot to back, broken up facet by facet
    hue = (0.52 + 1.5 * p[..., 1] + 1.7 * p[..., 2] + 0.3 * clouds(p, 3.0, 209) + 0.16 * one(211)) % 1.0
    tilt = np.stack([one(s) - 0.5 for s in (221, 223, 227)], axis=-1)
    tilt = tilt / np.maximum(np.sqrt((tilt * tilt).sum(axis=-1, keepdims=True)), 1e-3)
    glint = np.clip(0.5 + 1.6 * (way * tilt).sum(axis=-1), 0, 1)  # one side of a facet catches the light
    kind = one(231)
    sat = np.where(kind < 0.1, 0.16, np.where(kind < 0.32, 0.6, 0.92))  # a few white facets, the rest jewels
    out = hsv(hue, sat * (1 - 0.35 * glint), 0.48 + 0.36 * glint + 0.12 * one(233)).astype(np.float32)
    out = over(out, (255, 255, 255), smooth(glint, 0.74, 1.0) * (one(235) > 0.6) * 0.8)
    out = out * (0.45 + 0.6 * smooth(t, 0.0, 0.8))[..., None]  # the animal's own shading
    out = over(out, (44, 22, 112), (1 - smooth(t, 0.06, 0.4)) * 0.55)  # its darks are deep violet glass
    out = over(out, (235, 250, 255), (1 - smooth(edge, 0.006, 0.028)) * (0.14 + 0.36 * smooth(t, 0.15, 0.6)))
    out = out * (0.4 + 0.6 * smooth(t, 0.0, 0.08))[..., None]  # eyes and nostrils stay dark
    for seed, halo in ((241, (170, 240, 255)), (251, (255, 190, 245))):
        out = over(out, halo, stars(p, 11, 0.2, 0.24, seed) * 0.8)
        out = out + stars(p, 11, 0.2, 0.24, seed, points=True)[..., None] * 1.5
    return np.clip(out, 0, 1)


def card(name, img, painted, neon, style="rainbow"):
    m = bpy.data.materials.new("coat")
    m.use_nodes = True
    nt = m.node_tree
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = img
    shader = next(x for x in nt.nodes if x.type == "BSDF_PRINCIPLED")
    nt.links.new(tex.outputs["Color"], shader.inputs["Base Color"])
    shader.inputs["Roughness"].default_value = 0.6
    for ob in painted:
        ob.data.materials.clear()
        ob.data.materials.append(m)
    groups = {ob.name[len(name) + 1 :]: [ob] for ob in painted + neon}
    glow = {part: CARD_GLOW[i % len(CARD_GLOW)] for i, part in enumerate(p for p in groups if p.endswith("_glow"))}
    lo, hi = kit._ground_dims(painted + neon)
    kit.beauty(f"{name}_{style}", groups, lo, hi, glow)


COATS = {
    "rainbow": rainbow,
    "ember": ember,
    "frost": frost,
    "storm": storm,
    "obsidian": obsidian,
    "verdant": verdant,
    "gilded": gilded,
    "spectral": spectral,
    "galaxy": galaxy,
    "prismatic": prismatic,
}


def main():
    args = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
    wanted = [a for a in args if not a.startswith("--")]
    styles = list(COATS)
    for a in args:
        if a.startswith("--coats="):
            styles = a[len("--coats=") :].split(",")
    with open(os.path.join(HERE, "manifest.json"), encoding="utf-8") as f:
        names = [n for n in json.load(f) if n.startswith("creature_")]
    for name in wanted:
        if name not in names:
            raise SystemExit(f"unknown creature {name}")
    for name in wanted or names:
        at, on, t, painted, neon = bake(name)
        lo, hi = at[on].min(axis=0), at[on].max(axis=0)
        p = (at - lo) / max(float((hi - lo).max()), 1e-6)  # one scale for all three axes; the nose at y 0
        for style in styles:
            img = save(name, COATS[style](p, on, t), on, style)
            if "--card" in args:
                card(name, img, painted, neon, style)
        print(f"[coats] {name}", flush=True)


if __name__ == "__main__":
    main()
