"""Paints the Galaxy and Prismatic coats of the Animal Stations creatures (decision 0181): textures of their own
for the models already uploaded, from the same baked texel positions as the rainbow coat (rainbow.py), so the
stars and the crystal facets run across a model without a seam at its UV islands.

blender --background --factory-startup --python tools/blender/stations/coats.py -- [--card] [asset ...]

Writes assets/stations/<asset>_galaxy.jpg and <asset>_prismatic.jpg (what the upload sends). --card also renders
a presentation card of each (build/blender/stations/beauty/<asset>_<coat>.png).

Galaxy: deep space with magenta and teal nebulae, a bright band of stars across the body, stars in three sizes
(the largest with four points), and the animal's own markings lit like constellations.
Prismatic: cut crystal, sharp triangular facets in jewel colours that flow along the body, edged in white, each
facet catching the light from its own side, with glints.
"""

import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.dont_write_bytecode = True
sys.path.insert(0, HERE)

import numpy as np  # noqa: E402
import rainbow  # noqa: E402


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
    out = rainbow.hsv(hue, sat * (1 - 0.35 * glint), 0.48 + 0.36 * glint + 0.12 * one(233)).astype(np.float32)
    out = over(out, (255, 255, 255), smooth(glint, 0.74, 1.0) * (one(235) > 0.6) * 0.8)
    out = out * (0.45 + 0.6 * smooth(t, 0.0, 0.8))[..., None]  # the animal's own shading
    out = over(out, (44, 22, 112), (1 - smooth(t, 0.06, 0.4)) * 0.55)  # its darks are deep violet glass
    out = over(out, (235, 250, 255), (1 - smooth(edge, 0.006, 0.028)) * (0.14 + 0.36 * smooth(t, 0.15, 0.6)))
    out = out * (0.4 + 0.6 * smooth(t, 0.0, 0.08))[..., None]  # eyes and nostrils stay dark
    for seed, halo in ((241, (170, 240, 255)), (251, (255, 190, 245))):
        out = over(out, halo, stars(p, 11, 0.2, 0.24, seed) * 0.8)
        out = out + stars(p, 11, 0.2, 0.24, seed, points=True)[..., None] * 1.5
    return np.clip(out, 0, 1)


COATS = {"galaxy": galaxy, "prismatic": prismatic}


def main():
    args = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
    wanted = [a for a in args if not a.startswith("--")]
    with open(os.path.join(HERE, "manifest.json"), encoding="utf-8") as f:
        names = [n for n in json.load(f) if n.startswith("creature_")]
    for name in wanted:
        if name not in names:
            raise SystemExit(f"unknown creature {name}")
    for name in wanted or names:
        at, on, t, painted, neon = rainbow.bake(name)
        lo, hi = at[on].min(axis=0), at[on].max(axis=0)
        p = (at - lo) / max(float((hi - lo).max()), 1e-6)  # one scale for all three axes; the nose at y 0
        for style, make in COATS.items():
            img = rainbow.save(name, make(p, on, t), on, style)
            img.file_format = "JPEG"  # a sixth of the PNG's size in the repo
            img.save(filepath=os.path.join(rainbow.FILES, f"{name}_{style}.jpg"), quality=92)
            if "--card" in args:
                rainbow.card(name, img, painted, neon, style)
        print(f"[coats] {name}", flush=True)


if __name__ == "__main__":
    main()
