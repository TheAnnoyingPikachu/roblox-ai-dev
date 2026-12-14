"""The Fossil Dig's camp inside a giant half-buried skeleton (SHANNON picked "A: Inside the giant"): the red earth,
the ribcage with its spine and tail, and the camp's own things. The skull is a ForgeGUI model (dig_skull.py).

Built round the middle of the pit, the way in to -Y, +X to the right as you walk in; exported uncentred, so
Valley.luau stands them at the camp, with no half turn: in the camp's own numbers that is x = -X, z = Y. Not in the models: the
pit's squares and bones (HudDig), its plank frame, the sign, the board and the barrier (Valley.digCamp).
The pit is 30 x 25: nothing here stands over it lower than about 19 studs.
"""

import importlib.util
import math
import os
import random

import bpy
import kit as k
import stage as S
from mathutils import Matrix, Vector

_spec = importlib.util.spec_from_file_location("hub_kit", os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "scenes", "_hub_kit.py"))
H = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(H)

BONE, BONE_DARK = (232, 214, 178), (204, 182, 144)
EARTH, EARTH_DARK, ROCK = (176, 88, 54), (150, 70, 46), (158, 74, 48)
PLANK, WOOD, WOOD_DARK = (176, 112, 62), (150, 96, 56), (98, 62, 40)
CANVAS, CANVAS_DARK = (218, 190, 138), (190, 158, 110)
ROPE, IRON, GRASS = (214, 182, 128), (96, 96, 108), (214, 168, 76)


def V(x, y, z):
    return Vector((x, y, z))


def shade(rgb, rng):
    f = rng.uniform(0.86, 1.08)
    return tuple(min(255, round(c * f)) for c in rgb)


def smooth(points, steps):
    """A Catmull-Rom curve through `points`, `steps` pieces between each two."""
    p = [V(*q) for q in points]
    p = [p[0] * 2 - p[1]] + p + [p[-1] * 2 - p[-2]]
    out = []
    for i in range(1, len(p) - 2):
        a, b, c, d = p[i - 1], p[i], p[i + 1], p[i + 2]
        for j in range(steps):
            t = j / steps
            out.append((b * 2 + (c - a) * t + (a * 2 - b * 5 + c * 4 - d) * t * t + (b * 3 - a - c * 3 + d) * t * t * t) * 0.5)
    out.append(p[-2])
    return out


def bone(a, b, r, rng, rgb=BONE):
    """A loose bone lying from a to b: a shaft and two knobs at each end."""
    a, b = V(*a), V(*b)
    S.pipe([tuple(a), tuple(a.lerp(b, 0.5)), tuple(b)], [r, r * 0.8, r], rgb, rng, n=6, kind=S.PALE)
    side = (b - a).cross(V(0, 0, 1)).normalized() * r * 0.9
    for end in (a, b):
        for s in (-1, 1):
            S.lump(tuple(end + side * s), r * 1.35, rgb, rng, kind=S.PALE)


def ground(rng):
    """The red earth round the dig, its rocks, grass and loose bones, and the boardwalk round the pit."""
    n = 40
    edge = []
    for i in range(n):
        a = i / n * 2 * math.pi
        r = 38.5 + rng.uniform(-1.2, 1.2)
        r *= 1 - 0.17 * math.sqrt(max(0.0, -math.sin(a)))  # the road round the homestead passes in front, 34 studs out
        edge.append((math.cos(a) * r, math.sin(a) * r * 0.96))
    S.prism(edge, (0, 0, 0), 0.12, EARTH, rng, chance=0.08)
    # darker patches and low heaps of spoil, so the floor is not one sheet
    for x, y, r in ((-24, -15, 4.5), (26, -18, 5), (30, 20, 6), (-30, 18, 5), (8, 31, 7), (-10, -26, 4), (16, -25, 3.5)):
        patch = [(x + math.cos(i / 9 * 6.283) * r * rng.uniform(0.7, 1.1), y + math.sin(i / 9 * 6.283) * r * rng.uniform(0.6, 1.0)) for i in range(9)]
        S.prism(patch, (0, 0, 0), 0.16, EARTH_DARK, rng, chance=0.1)
    for x, y, s in ((-23, 20, 3.0), (-37, 8, 2.6), (-18, -25, 1.8), (21, -26, 2.0), (37, -9, 1.8), (36, 14, 2.8), (21, 31, 3.0), (-8, 33, 2.4), (-27, 29, 2.0)):
        S.rock((x, y, -0.3), rng, s, ROCK)
        S.rock((x + s * 1.3, y - s * 0.6, -0.2), rng, s * 0.45, EARTH_DARK)
    for _ in range(46):
        a, r = rng.uniform(0, 6.283), rng.uniform(22, 36)
        x, y = math.cos(a) * r, math.sin(a) * r * (0.94 if math.sin(a) > 0 else 0.8)
        for _ in range(5):
            q = V(x + rng.uniform(-0.5, 0.5), y + rng.uniform(-0.5, 0.5), 0.1)
            S.shard(tuple(q), tuple(q + V(rng.uniform(-0.4, 0.4), rng.uniform(-0.4, 0.4), rng.uniform(0.8, 1.7))), 0.22, 0.12, GRASS, rng)
    for a, b, r in (((-26, -20, 0.5), (-22, -22, 0.5), 0.5), ((24, -22, 0.4), (27, -20, 0.4), 0.4), ((-19, 27, 0.4), (-16, 29, 0.4), 0.38), ((33, -15, 0.45), (36, -18, 0.45), 0.42), ((13, -27, 0.35), (15, -25, 0.35), 0.32)):
        bone(a, b, r, rng)
    # the boardwalk: planks round the pit, flush with its floor
    for i in range(24):
        x = -19.5 + i * 1.7
        S.box((1.55, 4.0, 0.3), (x + 0.3, -15.6, 0.0), shade(PLANK, rng), rng, rng.uniform(-1.5, 1.5))
        S.box((1.55, 3.6, 0.3), (x + 0.3, 15.4, 0.0), shade(PLANK, rng), rng, rng.uniform(-1.5, 1.5))
    for i in range(16):
        y = -12.6 + i * 1.65
        for sx in (-1, 1):
            S.box((3.6, 1.5, 0.3), (sx * 18.2, y, 0.0), shade(PLANK, rng), rng, rng.uniform(-1.5, 1.5))


def vertebra(at, ahead, s, rng):
    """One block of backbone at `at`, the next one towards `ahead`: a drum, two wings and a fin on top."""
    at, ahead = V(*at), V(*ahead)
    d = (ahead - at).normalized()
    side = d.cross(V(0, 0, 1)).normalized()
    up = side.cross(d).normalized()
    S.pipe([tuple(at - d * s * 0.7), tuple(at), tuple(at + d * s * 0.7)], [s * 0.85, s * 1.05, s * 0.85], BONE, rng, n=7, kind=S.PALE)
    for k_ in (-1, 1):
        S.shard(tuple(at + side * k_ * s * 0.6), tuple(at + side * k_ * s * 2.1 - up * s * 0.3), s * 0.9, s * 0.55, BONE_DARK, rng, kind=S.PALE)
    S.shard(tuple(at + up * s * 0.6), tuple(at + up * s * 2.3 - d * s * 0.4), s * 1.15, s * 0.6, BONE, rng, kind=S.PALE, face=tuple(side))


def bones(rng):
    """The giant: ribs arching over the pit from just outside the fence, the spine on top, the tail trailing away."""
    W, HIGH = 22.0, 23.0
    for y, s in ((-2.0, 0.92), (4.5, 1.0), (11.0, 1.0), (17.5, 0.9), (23.0, 0.72)):
        for sx in (-1, 1):
            path, radii = [], []
            for i in range(13):
                t = i / 12
                a = t * math.pi / 2
                x = sx * W * s * math.sin(a) ** 0.8
                z = HIGH * s * math.cos(a) ** 0.6 + (1 - s) * HIGH * 0.9 * (1 - t) - 0.4 * t
                path.append((x, y + 1.6 * math.sin(math.pi * t), z))
                radii.append(1.35 - 0.2 * abs(t - 0.45) if t < 0.75 else 1.2 * (1 - t) / 0.25 * 0.75 + 0.45)
            S.pipe(path, radii, BONE, rng, n=7, kind=S.PALE)
    backbone([(-28.6, 1.0, 11.5), (-23, -7, 13.5), (-13, -11, 17.5), (-4, -7, 21.5), (0, -2, 23.5), (0, 4.5, 24.0), (0, 11, 24.0), (0, 17.5, 22.0), (1, 23, 18.5), (8, 29, 14), (20, 30, 8), (31, 22, 3.5), (35, 9, 1.5), (33, -3, 1.0), (28, -11, 0.7)], rng)


def backbone(points, rng):
    """One unbroken spine and tail through `points`: a cord, with a vertebra every width of one, smaller down the tail."""
    path = smooth(points, 10)
    lengths = [0.0]
    for a, b in zip(path, path[1:]):
        lengths.append(lengths[-1] + (b - a).length)
    total = lengths[-1]

    def size(d):
        t = d / total
        if t < 0.2:  # the neck, slimmer towards the head
            return 1.0 + 2.0 * t
        return 1.4 if t < 0.5 else 1.4 - 1.05 * (t - 0.5) / 0.5

    def at(d):
        for i in range(1, len(path)):
            if lengths[i] >= d:
                return path[i - 1].lerp(path[i], (d - lengths[i - 1]) / max(lengths[i] - lengths[i - 1], 1e-6))
        return path[-1]

    S.pipe([tuple(q) for q in path[::3]] + [tuple(path[-1])], [size(lengths[i]) * 0.55 for i in range(0, len(path), 3)] + [0.2], BONE_DARK, rng, n=6, kind=S.PALE)
    d = 0.0
    while d < total - 0.3:
        s = size(d)
        vertebra(tuple(at(d)), tuple(at(d + 0.5)), s, rng)
        d += s * 1.65


def rope_fence(rng):
    xs = [-20.4, -13.6, -6.8, 6.8, 13.6, 20.4]
    posts = [(x, 17.6) for x in [-20.4, -13.6, -6.8, 0.0, 6.8, 13.6, 20.4]] + [(20.4, y) for y in (8.8, 0.0, -8.8)] + [(x, -17.6) for x in reversed(xs)] + [(-20.4, y) for y in (-8.8, 0.0, 8.8)]
    for i, (x, y) in enumerate(posts):
        S.post(0.34, 2.8, (x, y, 0), WOOD_DARK, rng, n=7)
        S.post(0.46, 0.35, (x, y, 2.8), ROPE, rng, n=7)
        nx, ny = posts[(i + 1) % len(posts)]
        if not (y == -17.6 and ny == -17.6 and abs(x + nx) < 1):  # open on the way in
            H.rope((x, y, 2.45), (nx, ny, 2.45), 0.45, rng, r=0.12, rgb=ROPE)


def tent(at, rng):
    """A canvas ridge tent, its mouth to -X (towards the pit)."""
    x, y, z = at
    w, d, high = 9.0, 9.0, 7.6
    lean = math.degrees(math.atan2(high, w / 2))
    slope = math.hypot(high, w / 2)
    for sy in (-1, 1):
        S.box((d, slope, 0.3), (x, y + sy * w / 4, z + high / 2 - 0.15), CANVAS if sy < 0 else CANVAS_DARK, rng, 0.0, tilt=(-sy * lean, 0.0))
    def end(tri, x_, rgb):  # `tri` in (height, across), stood up across the tent's end
        ob = S.prism(tri, (0, 0, 0), 0.25, rgb, rng)
        ob.data.transform(Matrix.Translation((x_, y, z)) @ Matrix.Rotation(math.radians(-90.0), 4, "Y") @ ob.matrix_world)
        ob.matrix_world = Matrix.Identity(4)

    end([(0, -w / 2), (high, 0), (0, w / 2)], x + d / 2 - 0.2, CANVAS_DARK)
    for sy in (-1, 1):
        end([(0, sy * w / 2), (high, 0), (0, sy * w * 0.24)], x - d / 2 + 0.3, CANVAS)
    for sx in (-1, 1):
        S.post(0.28, high + 0.6, (x + sx * d / 2, y, z), WOOD_DARK, rng, n=6)
        for sy in (-1, 1):
            S.pipe([(x + sx * d / 2, y, z + high), (x + sx * (d / 2 + 1.0), y + sy * (w / 2 + 2.0), z + 0.2)], [0.09, 0.09], ROPE, rng, n=4)
    S.pipe([(x - d / 2 - 0.5, y, z + high + 0.1), (x + d / 2 + 0.5, y, z + high + 0.1)], [0.26, 0.26], WOOD, rng, n=6)


def table(at, rng):
    x, y, z = at
    S.box((6.0, 3.8, 0.4), (x, y, z + 2.2), WOOD, rng)
    for sx in (-1, 1):
        for sy in (-1, 1):
            S.post(0.22, 2.2, (x + sx * 2.5, y + sy * 1.5, z), WOOD_DARK, rng, n=5)
    S.box((3.8, 2.6, 0.08), (x - 0.4, y, z + 2.6), (240, 224, 180), rng, 8.0)
    for dx, dy, r in ((-1.2, 0.4, 0.5), (0.3, -0.5, 0.35), (0.6, 0.6, 0.28)):
        S.disc(r, (x - 0.4 + dx, y + dy, z + 2.68), 0.04, (96, 152, 178), rng, n=7)
    for i in (-1, 1):
        S.pipe([(x - 2.3 + i * 0.05, y - 1.3, z + 2.85), (x - 2.3 + i * 0.05, y + 1.3, z + 2.85)], [0.24, 0.24], (230, 210, 164), rng, n=8)
    bone((x + 1.7, y - 0.8, z + 2.85), (x + 2.3, y + 0.8, z + 2.85), 0.22, rng)


def rack(at, rng):
    """The tools, leaning on a rail that faces -Y: a shovel, a brush and a pickaxe."""
    x, y, z = at
    for sx in (-1, 1):
        S.post(0.32, 5.2, (x + sx * 3.8, y, z), WOOD_DARK, rng, n=6)
    S.box((8.4, 0.5, 0.5), (x, y, z + 4.5), WOOD, rng)
    for i, dx in enumerate((-2.4, 0.0, 2.4)):
        S.pipe([(x + dx, y - 1.0, z + 0.3), (x + dx, y - 0.2, z + 5.0)], [0.18, 0.18], PLANK, rng, n=6)
        if i == 0:
            S.box((1.3, 0.25, 1.5), (x + dx, y - 1.05, z + 0.0), IRON, rng, tilt=(-10.0, 0.0))
        elif i == 1:
            S.box((1.5, 0.5, 0.55), (x + dx, y - 0.2, z + 4.85), WOOD_DARK, rng)
            S.box((1.4, 0.45, 0.7), (x + dx, y - 0.15, z + 5.35), (238, 214, 150), rng)
        else:
            S.pipe([(x + dx - 1.5, y - 0.2, z + 4.5), (x + dx, y - 0.2, z + 5.2), (x + dx + 1.5, y - 0.2, z + 4.5)], [0.08, 0.32, 0.08], IRON, rng, n=6)


def sieve(at, yaw, rng):
    x, y, z = at
    p = H.frame(at, yaw)
    for dx, dy, w, d in ((0, -1.4, 4.2, 0.35), (0, 1.4, 4.2, 0.35), (-1.95, 0, 0.35, 3.1), (1.95, 0, 0.35, 3.1)):
        S.box((w, d, 0.6), tuple(p(dx, dy, 0.9)), WOOD, rng, yaw)
    for i in range(7):
        S.box((0.09, 2.7, 0.09), tuple(p(-1.65 + i * 0.55, 0, 1.05)), IRON, rng, yaw)
    for i in range(5):
        S.box((3.7, 0.09, 0.09), tuple(p(0, -1.05 + i * 0.52, 1.08)), IRON, rng, yaw)
    for dx in (-1.8, 1.8):
        for dy in (-1.2, 1.2):
            S.post(0.18, 0.9, tuple(p(dx, dy, 0.0)), WOOD_DARK, rng, n=5)


def camp(rng):
    rope_fence(rng)
    for x in (-21.6, 20.4):
        for y in (-19.6, 19.6):
            S.lantern((x, y, 0.0), rng, 5.0, metal=(52, 44, 58))
    before = set(bpy.data.objects)
    tent((28.0, 9.0, 0.0), rng)
    turn = Matrix.Translation((28.0, 9.0, 0.0)) @ Matrix.Rotation(math.radians(70.0), 4, "Z") @ Matrix.Translation((-28.0, -9.0, 0.0))
    for ob in set(bpy.data.objects) - before:
        ob.data.transform(turn @ ob.matrix_world)
        ob.matrix_world = Matrix.Identity(4)
    table((26.0, -8.0, 0.0), rng)
    rack((-20.0, 24.0, 0.0), rng)
    sieve((-25.0, 9.0, 0.0), 12.0, rng)
    sieve((-24.0, 15.0, 0.0), -8.0, rng)
    for at, size, yaw in (((21.0, 21.5, 0.0), 2.8, 10.0), ((24.0, 20.0, 0.0), 2.2, -14.0), ((26.0, 1.0, 0.0), 2.0, 24.0)):
        H.crate(at, size, rng, yaw)
    H.barrel((17.5, 22.5, 0.0), 1.3, 2.9, rng)
    # the plinth your skeleton goes up on (HudDig draws it on top, at 1.4)
    S.box((24.0, 8.0, 1.1), (0.0, 23.0, 0.0), (170, 118, 82), rng, bevel=0.15)
    S.box((23.0, 7.2, 0.3), (0.0, 23.0, 1.1), (206, 160, 112), rng)
    S.box((9.0, 0.35, 0.7), (0.0, 18.9, 0.25), (250, 196, 60), rng)


# name: (maker, how dark it is baked: pale things wash out in the game's sun, what it is)
MAKERS = {
    "dig_ground": (ground, 0.92, "The Fossil Dig's red earth, rocks, grass and boardwalk."),
    "dig_bones": (bones, 0.86, "The giant's ribs, spine and tail over the Fossil Dig."),
    "dig_camp": (camp, 0.92, "The Fossil Dig's fence, lamps, tent, table, tools, sieves, crates and plinth."),
}


def piece(name, maker, dark, note):
    asset = dict(name=name, budget=20000, joints={}, glow={}, finalize={"center": False, "ao_floor": 0.6, "ao_samples": 64, "margin": 48, "uv_hook": k.weigh_islands}, notes=note)

    def build():
        rng = random.Random(7)
        H.GAME = True
        H.fresh()
        maker(rng)
        groups = S.sort_pieces(rng, asset)
        for ob in groups["body"]:
            for corner in ob.data.color_attributes[S.F.ATTR].data:
                corner.color = [c * dark ** 2.2 for c in corner.color[:3]] + [1.0]
        return groups

    asset["build"] = build
    return asset


ASSETS = [piece(name, *spec) for name, spec in MAKERS.items()]
