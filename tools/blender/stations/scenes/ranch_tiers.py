"""The ranch's buildings (decision 0144): a look for every level of the Ranch House, Barn, Hatchery, Egg Storage, Brooder
and Windmill, and (2 December) of the Trophy Lodge and the Titan's Den, after the painted sheets SHANNON marked on the
Workboard's Map tab (`rt_*`, `b_lodge`, `b_den`): from run down to worth showing off.

Each is built round its own middle on the ground (z = 0), 1 unit = 1 stud, its front to -Y. Not in the models: what the
game stands itself (the Hatchery's nests and eggs, the stored eggs, the turning sails, glass, smoke, the Titan). Where
those go and what is solid is in src/stations/Ranch.luau, in the same numbers: change the two together.
"""

import importlib.util
import math
import os

import bmesh
import bpy
import stage as S
from mathutils import Matrix, Vector

_spec = importlib.util.spec_from_file_location("hub_kit_t", os.path.join(os.path.dirname(os.path.abspath(__file__)), "_hub_kit.py"))
H = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(H)
from stage import F, box, bush, flag, flowers, k, lump, neon, pipe, polar, post, prism, slab, turn  # noqa: E402

V, frame, names, since, upright = H.V, H.frame, H.names, H.since, H.upright
GOLD, IRON, MARBLE = H.GOLD, H.IRON, S.MARBLE
OLD, OLD_DARK = (138, 112, 84), (104, 82, 62)  # weathered wood
WOOD, WOOD_DARK, LOG = (166, 112, 68), (110, 72, 46), (158, 104, 62)
THATCH, THATCH_OLD = (226, 182, 84), (182, 154, 100)
CANVAS, CANVAS_OLD = (226, 204, 160), (190, 170, 130)
RED, CREAM, TILE = (196, 54, 46), (240, 232, 216), (190, 72, 50)
CRIMSON = (126, 40, 50)
STONE, STONE_DARK = (168, 162, 154), (128, 122, 118)
WALL = (206, 190, 164)
BRICK, CLAY, COPPER = (170, 80, 58), (184, 118, 84), (200, 112, 74)
BRASS = (206, 158, 66)
HAY = (222, 184, 88)
LIT, HEAT, DOOR = (255, 208, 96), (255, 150, 60), (255, 132, 40)
TURF, SOIL = (118, 176, 64), (146, 112, 80)
STEEL = (168, 176, 186)


# Pieces ------------------------------------------------------------------------------------------------------------


def shade(rgb, rng, lo, hi):
    """A lighter or darker `rgb`: one factor for all of it, so its hue stays."""
    f = rng.uniform(lo, hi)
    return tuple(min(255, c * f) for c in rgb)


def course(a, b, c, d, rgb, rng, rows, cols, thick=0.35, lip=0.25, ragged=0.0, skip=None, jitter=0.1, surface=None, sag=0.0):
    """A roof's slope covered in rows of tiles, planks or straw: a to b is its eave (left to right, seen from outside),
    d to c its ridge. `skip(row, col)` leaves a hole, `ragged` lengthens pieces at random, `sag` bends it."""
    a, b, c, d = map(Vector, (a, b, c, d))
    out = (b - a).cross(d - a).normalized()
    if out.z < 0:
        out = -out

    def at(u, v):
        p = a.lerp(b, u).lerp(d.lerp(c, u), v)
        p.z -= sag * math.sin(math.pi * u) * (0.4 + 0.6 * v)
        return p

    for r in range(rows):
        shift = 0.5 / cols if r % 2 and rows > 1 else 0.0
        for q in range(cols + (1 if shift else 0)):
            if skip and skip(r, q):
                continue
            u0, u1 = max(0.0, q / cols - shift), min(1.0, (q + 1) / cols - shift)
            v0, v1 = r / rows - lip / rows - ragged * rng.random() / rows, (r + 1) / rows
            w = 0.004 * ((q + r) % 2)
            lift = thick * (1 + rng.uniform(-jitter, jitter))
            p = [at(u0, v0) + out * (lift + w), at(u1, v0) + out * (lift + w), at(u1, v1) + out * w, at(u0, v1) + out * w]
            low = [x - out * thick for x in p]
            tone = shade(rgb, rng, 0.9, 1.08)
            F.mesh("tile", p + low, [(0, 1, 2, 3), (7, 6, 5, 4), (0, 4, 5, 1), (1, 5, 6, 2), (2, 6, 7, 3), (3, 7, 4, 0)], F.tone(tone), rng, surface=surface, chance=0.06)


def thatch(a, b, c, d, rng, rgb=THATCH, rows=4, cols=9, **kw):
    kw.setdefault("ragged", 0.6)
    skip = kw.pop("skip", None)
    fine = 3  # strands: a hole is as wide as before
    course(a, b, c, d, rgb, rng, rows, cols * fine, thick=0.5, lip=0.5, jitter=0.5, surface="fur", skip=skip and (lambda r, q: skip(r, q // fine)), **kw)


def gable(x0, x1, y0, y1, z, rise, over, rng, cover, along="y", **kw):
    """Both slopes of a gabled roof over a box, its ridge along `along`."""
    if along == "y":
        m = (x0 + x1) / 2
        drop = rise * over / ((x1 - x0) / 2)
        cover((x0 - over, y1 + over, z - drop), (x0 - over, y0 - over, z - drop), (m, y0 - over, z + rise), (m, y1 + over, z + rise), rng=rng, **kw)
        cover((x1 + over, y0 - over, z - drop), (x1 + over, y1 + over, z - drop), (m, y1 + over, z + rise), (m, y0 - over, z + rise), rng=rng, **kw)
    else:
        m = (y0 + y1) / 2
        drop = rise * over / ((y1 - y0) / 2)
        cover((x0 - over, y0 - over, z - drop), (x1 + over, y0 - over, z - drop), (x1 + over, m, z + rise), (x0 - over, m, z + rise), rng=rng, **kw)
        cover((x1 + over, y1 + over, z - drop), (x0 - over, y1 + over, z - drop), (x0 - over, m, z + rise), (x1 + over, m, z + rise), rng=rng, **kw)


def tiles(rgb=TILE, rows=6, cols=9):
    return lambda a, b, c, d, rng: course(a, b, c, d, rgb, rng, rows, cols, thick=0.3)


def wall(outline, y, thick, rgb, rng, **look):
    """An upright panel facing -Y: outline [(x, z), ...], its face on `y`."""
    n = len(outline)
    verts = [(x, y, z) for x, z in outline] + [(x, y + thick, z) for x, z in outline]
    faces = [tuple(range(n)), tuple(range(n, 2 * n))[::-1]] + [(i, n + i, n + (i + 1) % n, (i + 1) % n) for i in range(n)]
    look.setdefault("chance", 0.06)
    return F.mesh("wall", verts, faces, F.tone(rgb), rng, **look)


def boards(x0, x1, z0, z1, y, rgb, rng, n=None, gap=0.08, thick=0.2):
    """Upright planks on a wall facing -Y."""
    n = n or max(2, round((x1 - x0) / 1.4))
    w = (x1 - x0) / n
    for i in range(n):
        box((w - gap, thick, z1 - z0), (x0 + (i + 0.5) * w, y, z0), shade(rgb, rng, 0.92, 1.06), rng, chance=0.05)


def side_boards(x, y0, y1, z0, z1, rgb, rng, n=None, thick=0.2):
    n = n or max(2, round((y1 - y0) / 1.6))
    w = (y1 - y0) / n
    for i in range(n):
        box((thick, w - 0.08, z1 - z0), (x, y0 + (i + 0.5) * w, z0), shade(rgb, rng, 0.92, 1.06), rng, chance=0.05)


def log_walls(w, d, z0, n, rng, r=0.75, x=0.0, y=0.0, rgb=LOG):
    """Log walls round a box, their ends crossed at the corners; `n` logs high."""
    for i in range(n):
        z = z0 + r + i * r * 1.84
        tone = shade(rgb, rng, 0.9, 1.08)
        for s in (-1, 1):
            pipe([(x - w / 2 - 0.9, y + s * d / 2, z), (x + w / 2 + 0.9, y + s * d / 2, z)], [r, r], tone, rng, n=8)
            pipe([(x + s * w / 2, y - d / 2 - 0.9, z + r * 0.45), (x + s * w / 2, y + d / 2 + 0.9, z + r * 0.45)], [r, r], tone, rng, n=8)
            for sy in (-1, 1):
                pipe([(x + s * w / 2, y + sy * (d / 2 + 0.88), z + r * 0.45), (x + s * w / 2, y + sy * (d / 2 + 0.96), z + r * 0.45)], [r * 0.72] * 2, (222, 176, 116), rng, n=8)


def masonry(size, at, rng, rgb=WALL, stones=10, dark=STONE):
    """A block of wall with some of its stones standing out on the front and sides."""
    w, d, h = size
    box(size, at, rgb, rng, kind=S.PALE, bevel=0.08)
    for i in range(stones):
        sw, sh = rng.uniform(1.0, 2.0), rng.uniform(0.6, 1.0)
        z = at[2] + rng.uniform(0.3, max(0.4, h - 1.2))
        side = i % 4
        if side < 2 or d < 3:
            box((sw, 0.24, sh), (at[0] + rng.uniform(-0.5, 0.5) * (w - sw), at[1] - d / 2 - 0.02, z), dark, rng, bevel=0.06, kind=S.PALE)
        else:
            box((0.24, sw, sh), (at[0] + (w / 2 + 0.02) * (1 if side == 2 else -1), at[1] + rng.uniform(-0.5, 0.5) * (d - sw), z), dark, rng, bevel=0.06, kind=S.PALE)


def quoins(x, y, z0, z1, rng, s=1.3, rgb=STONE):
    """Corner stones, long and short by turns."""
    z, i = z0, 0
    while z < z1 - 0.2:
        h = min(1.1, z1 - z)
        w, d = (s * 1.5, s) if i % 2 else (s, s * 1.5)
        box((w, d, h - 0.06), (x, y, z), shade(rgb, rng, 0.92, 1.06), rng, bevel=0.08, kind=S.PALE)
        z, i = z + h, i + 1


def window(at, w, h, rng, yaw=0.0, rgb=WOOD_DARK, lit=LIT, sill=None, arch=False):
    p = frame(at, yaw)
    neon(k.box((w, 0.14, h), tuple(p(0, 0, h / 2)), (0, 0, yaw)), lit, 2.0)
    for sx in (-1, 1):
        box((0.35, 0.4, h + 0.5), p(sx * (w / 2 + 0.12), 0, -0.25), rgb, rng, yaw)
    for z in (-0.35, h):
        box((w + 1.0, 0.5, 0.4), p(0, 0, z), sill if sill and z < 0 else rgb, rng, yaw)
    box((0.16, 0.26, h), p(0, -0.04, 0), rgb, rng, yaw)
    box((w, 0.26, 0.16), p(0, -0.04, h * 0.5), rgb, rng, yaw)
    if arch:
        before = names()
        pts = [(w / 2 * math.cos(math.radians(a)), w / 2 * math.sin(math.radians(a))) for a in range(0, 181, 20)]
        neon(prism(pts, (0, 0, 0), 0.14, lit, rng), lit, 2.0)
        for i in range(6):
            slab(w / 2, w / 2 + 0.4, i * 30, i * 30 + 30, -0.1, 0.4, rgb, rng)
        upright(before, (0, 0, 0))
        m = Matrix.Translation(p(0, -0.05, h)) @ Matrix.Rotation(math.radians(yaw), 4, "Z")
        for ob in since(before):
            ob.data.transform(m)


def door(at, w, h, rng, rgb=(206, 84, 32), yaw=0.0, frame_rgb=WOOD_DARK, lit=True):
    """A plank door in a frame; a lit pane so it is the brightest thing on its building."""
    p = frame(at, yaw)
    for i in range(4):
        box((w / 4 - 0.06, 0.3, h), p(-w / 2 + (i + 0.5) * w / 4, 0, 0), shade(rgb, rng, 0.94, 1.06), rng, yaw, chance=0.04)
    for sx in (-1, 1):
        box((0.6, 0.6, h + 0.3), p(sx * (w / 2 + 0.3), 0, 0), frame_rgb, rng, yaw)
    box((w + 2.0, 0.8, 0.7), p(0, 0, h), frame_rgb, rng, yaw, bevel=0.06)
    lump(p(w * 0.32, -0.28, h * 0.45), 0.2, GOLD, rng)
    if lit:
        neon(k.box((w * 0.42, 0.1, w * 0.36), tuple(p(0, -0.2, h * 0.74)), (0, 0, yaw)), LIT, 2.0)
        box((0.12, 0.16, w * 0.36), p(0, -0.24, h * 0.74 - w * 0.18), frame_rgb, rng, yaw)
        box((w * 0.42, 0.16, 0.12), p(0, -0.24, h * 0.74), frame_rgb, rng, yaw)


def chimney(x, y, z0, z1, s, rng, rgb=STONE, cap=STONE_DARK):
    box((s, s, z1 - z0), (x, y, z0), rgb, rng, kind=S.PALE, bevel=0.06)
    for i in range(8):
        box((s * 0.45, 0.2, 0.5), (x + rng.uniform(-0.25, 0.25) * s, y - s / 2, z0 + (i + 0.5) * (z1 - z0) / 8), tuple(c * 0.84 for c in rgb), rng, kind=S.PALE)
    box((s * 1.32, s * 1.32, 0.7), (x, y, z1 - 0.2), cap, rng, bevel=0.08, kind=S.PALE)


def lantern(at, rng, s=1.0):
    """A little lantern standing or fixed at `at`."""
    at = Vector(at)
    box((0.9 * s, 0.9 * s, 0.2 * s), at, IRON, rng)
    neon(k.box((0.62 * s, 0.62 * s, 0.9 * s), tuple(at + V(0, 0, 0.65 * s))), LIT, 3.0)
    post(0.62 * s, 0.4 * s, at + V(0, 0, 1.1 * s), IRON, rng, n=4, r2=0.1 * s, rot=(0, 0, 45))


def bale(at, rng, yaw=0.0, s=1.0):
    p = frame(at, yaw)
    box((3.0 * s, 1.7 * s, 1.5 * s), p(0, 0, 0), HAY, rng, yaw, surface="fur", bevel=0.12)
    for x in (-0.8, 0.8):
        box((0.2 * s, 1.76 * s, 1.56 * s), p(x * s, 0, -0.02), (160, 110, 60), rng, yaw)


def egg(at, h, rgb, rng, spots=None):
    ob = k.ico(1.0, subdiv=3, name="egg")
    for v in ob.data.vertices:
        z = v.co.z
        f = h * 0.36 * (1.0 - 0.16 * z)
        v.co = Vector(at) + V(v.co.x * f, v.co.y * f, (z + 1) * h / 2)
    S.paint(ob, rgb, rng, kind=S.PALE, chance=0.04)
    for i in range(5 if spots else 0):
        a, z = i * 2.4, 0.25 + 0.14 * i
        r = h * 0.36 * math.sin(math.pi * min(0.95, z + 0.08)) ** 0.6 * 0.98
        lump(Vector(at) + polar(r, math.degrees(a), z * h), (h * 0.06, h * 0.06, h * 0.07), spots, rng)


def logs(at, rng, n=3, l=3.0, yaw=0.0):
    for row in range(n):
        for i in range(n - row):
            p = frame(at, yaw)
            q = (i - (n - row - 1) / 2) * 0.9
            z = 0.45 + row * 0.75
            pipe([tuple(p(q, -l / 2, z)), tuple(p(q, l / 2, z))], [0.45, 0.45], (150, 100, 60), rng, n=7)
            pipe([tuple(p(q, -l / 2 - 0.02, z)), tuple(p(q, -l / 2 + 0.05, z))], [0.36, 0.36], (222, 176, 116), rng, n=7)


def flower_box(at, w, rng, yaw=0.0):
    p = frame(at, yaw)
    box((w, 0.9, 0.7), p(0, 0, 0), WOOD_DARK, rng, yaw, bevel=0.05)
    for i in range(int(w * 1.6)):
        x = -w / 2 + 0.4 + i * (w - 0.8) / max(1, int(w * 1.6) - 1)
        lump(p(x, rng.uniform(-0.2, 0.2), 0.85), 0.34, (86, 150, 66), rng, surface=None)
        if i % 2:
            lump(p(x, -0.25, 1.1), 0.2, ((255, 120, 170), (255, 220, 90), (180, 140, 255), (255, 255, 255))[i // 2 % 4], rng, surface=None)


def rail(a, b, z, rng, rgb=WOOD, h=1.8, n=5, r=0.16):
    """A rail with balusters from a to b, its foot at z."""
    a, b = V(a[0], a[1], z), V(b[0], b[1], z)
    for q in (0.12, 1.0):
        pipe([tuple(a + V(0, 0, h * q)), tuple(b + V(0, 0, h * q))], [r, r], rgb, rng, n=5)
    for i in range(n + 1):
        post(r * 0.85, h, a.lerp(b, i / n), rgb, rng, n=5)


def patch(at, s, rgb, rng, normal=(0, -1, 0)):
    """A square of cloth sewn on."""
    n = Vector(normal).normalized()
    side = n.cross(V(0, 0, 1)).normalized()
    up = side.cross(n).normalized()
    F.plate("patch", Vector(at), (side, up, n), [(-s, -s * 0.8), (s * 0.9, -s), (s, s * 0.9), (-s * 0.8, s)], 0.1, F.tone(rgb), rng)


def vane(at, rng, s=1.0):
    """A gold weathercock."""
    at = Vector(at)
    post(0.14 * s, 3.4 * s, at, GOLD, rng, n=6)
    pipe([tuple(at + V(-1.9 * s, 0, 2.2 * s)), tuple(at + V(1.6 * s, 0, 2.2 * s))], [0.12 * s] * 2, GOLD, rng, n=5)
    S.shard(at + V(1.4 * s, 0, 2.2 * s), at + V(2.6 * s, 0, 2.2 * s), 1.0 * s, 0.2 * s, GOLD, rng, at=0.1)
    wall([(x * s + at.x, z * s + at.z + 3.2 * s) for x, z in ((-1.6, 1.6), (-1.0, 0.5), (0.2, 0.0), (1.0, 0.6), (1.1, 1.7), (1.6, 1.9), (1.1, 2.3), (0.8, 2.6), (0.5, 2.2), (0.4, 1.3), (-0.6, 1.2), (-1.2, 2.2))], at.y - 0.1, 0.2, GOLD, rng)


def head(at, s, rng, rgb=(150, 92, 56), horns=(232, 222, 196)):
    """A carved bull's head on a board, facing -Y."""
    x, y, z = at
    turn([(0.0, 0), (1.5 * s, 0.05), (1.5 * s, 0.3), (0, 0.35)], (0, 0, 0), WOOD_DARK, rng, n=6).data.transform(Matrix.Translation((x, y, z)) @ Matrix.Rotation(math.radians(90), 4, "X"))
    F.loft("head", [F.yring(y - 0.2 * s, z + 0.1 * s, 0.75 * s, 0.75 * s, 0.7 * s, 0.25 * s, x), F.yring(y - 1.0 * s, z, 0.7 * s, 0.6 * s, 0.7 * s, 0.25 * s, x), F.yring(y - 1.7 * s, z - 0.35 * s, 0.48 * s, 0.42 * s, 0.45 * s, 0.16 * s, x)], F.tone(rgb), rng)
    for sx in (-1, 1):
        pipe([(x + sx * 0.6 * s, y - 0.5 * s, z + 0.6 * s), (x + sx * 1.5 * s, y - 0.6 * s, z + 0.8 * s), (x + sx * 1.8 * s, y - 0.8 * s, z + 1.6 * s)], [0.26 * s, 0.2 * s, 0.04], horns, rng, n=6)
        lump((x + sx * 0.5 * s, y - 1.1 * s, z + 0.3 * s), 0.13 * s, S.INK, rng)


def coins(at, r, n, rng):
    for i in range(n):
        q = Vector(at) + polar(r * math.sqrt(rng.random()), rng.uniform(0, 360), rng.uniform(0, 0.5))
        turn([(0.42, 0), (0.42, 0.14)], q, (255, 206, 70), rng, n=9)


def chest(at, s, rng, yaw=0.0, rgb=WOOD):
    """An open chest of coins."""
    p = frame(at, yaw)
    box((3.4 * s, 2.2 * s, 1.6 * s), p(0, 0, 0), rgb, rng, yaw, bevel=0.08)
    for x in (-1.5, 0, 1.5):
        box((0.35 * s, 2.3 * s, 1.66 * s), p(x * s, 0, 0), GOLD, rng, yaw)
    box((3.3 * s, 0.5 * s, 1.8 * s), p(0, 1.2 * s, 1.4 * s), rgb, rng, yaw, bevel=0.1)
    box((3.5 * s, 0.6 * s, 0.3 * s), p(0, 1.25 * s, 3.0 * s), GOLD, rng, yaw)
    neon(k.box((2.9 * s, 1.7 * s, 0.2), tuple(p(0, 0, 1.6 * s)), (0, 0, yaw)), (255, 200, 70), 2.0)
    for i in range(int(14 * s)):
        q = p(rng.uniform(-1.3, 1.3) * s, rng.uniform(-0.8, 0.8) * s, 1.6 * s)
        turn([(0.4, 0), (0.4, 0.16)], q + V(0, 0, rng.uniform(0, 0.4)), (255, 206, 70), rng, n=8)


def ribs(at, r, n, rng, rgb=GOLD, t=0.22, top=90, squash=1.0, a0=0.0, a1=360.0):
    """The ribs of a dome over `at`, and its foot ring (the game stands the glass)."""
    for i in range(n + (0 if a1 - a0 >= 360 else 1)):
        a = a0 + i * (a1 - a0) / n
        pipe([tuple(Vector(at) + polar(r * math.cos(math.radians(e)), a, r * squash * math.sin(math.radians(e)))) for e in range(0, top + 1, 15)], [t] * (top // 15 + 1), rgb, rng, n=5)
    ring = slab(r - t * 1.4, r + t * 1.4, a0, a1, 0, t * 2.4, rgb, rng, step=12)
    ring.data.transform(Matrix.Translation(Vector(at) - V(0, 0, t)))


def lean(objs, deg, axis="Y", at=(0, 0, 0)):
    m = Matrix.Translation(Vector(at)) @ Matrix.Rotation(math.radians(deg), 4, axis) @ Matrix.Translation(-Vector(at))
    for ob in objs:
        ob.data.transform(m)


# The Ranch House: levels 0 to 4 ---------------------------------------------------------------------------------------


def tent(rng, w, d, eave, peak, cloth, stripes, sag, torn):
    """A ridge tent on lashed poles: its front, a wooden door in a frame, its roof in strips."""
    old = OLD if torn else WOOD
    for sy in (-1, 1):
        y = sy * d / 2
        for sx in (-1, 1):
            H.limb([(sx * (w / 2 + 0.6), y, 0), (sx * w * 0.24, y, (eave + peak) / 2 + 0.4), (-sx * 0.9, y, peak + 1.5)], 0.36, 0.28, rng, old, n=7, steps=4)
            post(0.42, eave + 1.4, (sx * (w / 2 + 0.5), y, 0), old, rng, n=7)
            turn([(0.5, 0), (0.56, 0.2), (0.5, 0.5)], (sx * (w / 2 + 0.5), y, eave - 0.2), (206, 180, 128), rng, n=8)
            pipe([(sx * (w / 2 + 0.5), y, eave), (sx * (w / 2 + 3.2), y + sy * 2.0, 0.3)], [0.1, 0.1], (176, 140, 92), rng, n=5)
            post(0.3, 1.0, (sx * (w / 2 + 3.2), y + sy * 2.0, 0), old, rng, n=5, rot=(0, sx * 16, 0))
    pipe([(0, -d / 2 - 0.8, peak), (0, 0, peak - sag), (0, d / 2 + 0.8, peak)], [0.3] * 3, old, rng, n=7)
    for sx in (-1, 1):
        n = 9
        for i in range(n):
            y0, y1 = -d / 2 - 0.3 + i * (d + 0.6) / n, -d / 2 - 0.3 + (i + 1) * (d + 0.6) / n
            bend = lambda y: sag * math.cos(math.pi * y / (d + 1.2))
            if torn and (sx, i) in ((1, 3), (1, 4), (-1, 6)):
                f0, f1 = (0.0, 0.42) if i != 4 else (0.0, 0.24)
            else:
                f0, f1 = 0.0, 1.0
            e = rng.uniform(0.0, 1.1) if torn else 0.25 * (i % 2)
            rgb = cloth if not stripes or i % 2 else stripes
            rgb = shade(rgb, rng, 0.94, 1.04)

            def at(y, t):
                return V(sx * (0.1 + (w / 2 + 1.0 + e * 0.4) * t), y, peak - bend(y) - (peak - eave + e) * t - 0.5 * math.sin(math.pi * t))

            q = [at(y0, f0), at(y1, f0), at(y1, f1), at(y0, f1)]
            m = [at(y0, (f0 + f1) / 2), at(y1, (f0 + f1) / 2)]
            top = [q[0], q[1], m[1], q[2], q[3], m[0]]
            low = [p - V(0, 0, 0.14) for p in top]
            tones = F.tone(rgb)
            H.righted(F.mesh("cloth", top + low, [(6, 7, 8, 11), (11, 8, 9, 10), (0, 1, 2, 5), (5, 2, 3, 4)], tones, rng), tones, rng)
        side_boards(sx * (w / 2), -d / 2 + 0.3, d / 2 - 0.3, 0.1, eave - 0.1, cloth, rng, n=5, thick=0.18)
    for sy, y in ((-1, -d / 2), (1, d / 2)):
        wall([(-w / 2, 0.1), (w / 2, 0.1), (w / 2, eave), (0, peak - 0.3), (-w / 2, eave)], y - 0.08, 0.16, cloth, rng)


def house_0(rng):
    """Run down: a torn, sagging tent with a plank for a door."""
    tent(rng, 11, 10, 5.2, 9.4, CANVAS_OLD, None, 1.2, True)
    y = -5.2
    for sx in (-1, 1):
        box((0.6, 0.6, 5.0), (sx * 1.6 - 1.4, y, 0), OLD_DARK, rng)
    box((4.6, 0.8, 0.6), (-1.4, y, 5.0), OLD_DARK, rng, tilt=(0, 4))
    before = names()
    for i in range(3):
        box((0.75, 0.2, 4.3), (-2.2 + i * 0.85, y - 0.35, 0.2), OLD, rng)
    for z in (1.2, 3.4):
        box((2.6, 0.26, 0.4), (-1.4, y - 0.5, z), OLD_DARK, rng)
    lean(since(before), 9, "Y", (-1.4, y, 0.2))
    box((2.6, 0.1, 4.6), (-1.4, y - 0.05, 0.1), (56, 42, 34), rng, chance=0.0)
    patch((2.6, y - 0.1, 2.0), 0.8, (150, 130, 104), rng)
    patch((-4.2, y - 0.1, 3.4), 0.7, (164, 140, 108), rng)
    prism([(0, -0.5), (0.35, 0), (0, 0.7), (-0.35, 0)], (0, 0, 0), 0.12, (48, 38, 30), rng).data.transform(Matrix.Translation((0.3, y - 0.12, 7.0)) @ Matrix.Rotation(math.radians(90), 4, "X"))
    patch((3.2, 2.0, 7.8), 1.0, (160, 138, 110), rng, (0.7, 0, 0.7))
    pipe([(2.2, y - 0.4, 5.2), (2.2, y - 0.4, 4.6)], [0.06] * 2, IRON, rng, n=4)
    lantern((2.2, y - 0.4, 3.2), rng, 0.8)
    H.crate((7.4, -3.2, 0), 2.0, rng, 20, OLD)
    box((1.8, 0.2, 2.0), (8.8, -4.6, 0), OLD, rng, 30, tilt=(24, 0))


def house_1(rng):
    """Humble: the patched tent-cabin with a striped roof."""
    tent(rng, 12.5, 11.5, 6.0, 10.8, CANVAS, (190, 62, 56), 0.5, False)
    y = -5.95
    door((-0.4, y, 0.05), 3.4, 5.6, rng)
    patch((-4.4, y - 0.1, 4.6), 0.9, (170, 150, 120), rng)
    patch((4.2, y - 0.1, 1.6), 0.8, (190, 66, 56), rng)
    window((6.35, -1.0, 2.4), 2.2, 2.2, rng, yaw=90, rgb=WOOD)
    patch((6.4, 3.0, 2.4), 0.8, (206, 160, 100), rng, (1, 0, 0))
    lantern((3.2, y - 1.4, 0), rng, 1.3)
    H.barrel((-8.2, -3.4, 0), 1.0, 2.5, rng)


def house_2(rng):
    """A one-room log cabin under thatch, on a little deck."""
    for sx in (-8, -2.7, 2.7, 8):
        box((1.4, 1.4, 1.2), (sx, -8.4, 0), WOOD_DARK, rng)
    box((19.6, 18.2, 0.5), (0, -1.0, 1.1), WOOD_DARK, rng)
    for i in range(14):
        box((1.32, 5.0, 0.2), (-9.1 + i * 1.4, -7.6, 1.55), shade(WOOD, rng, 0.92, 1.06), rng)
    box((6.0, 1.4, 0.7), (1.6, -11.2, 0.1), WOOD, rng)
    log_walls(17, 13, 1.6, 6, rng, 0.75, y=1.4)
    box((16.6, 12.6, 8.0), (0, 1.4, 1.4), WOOD_DARK, rng)
    y = -5.8
    door((2.8, y - 0.2, 1.7), 3.8, 6.6, rng)
    window((-3.8, y - 0.2, 3.8), 3.6, 3.6, rng)
    wall([(-8.6, 9.6), (8.6, 9.6), (0, 16.6)], y + 0.3, 0.4, WOOD_DARK, rng)
    n = 11
    for i in range(n):
        x = -7.6 + i * 15.2 / (n - 1)
        box((1.36, 0.3, max(0.3, (8.4 - abs(x)) * 0.8)), (x, y + 0.2, 9.7), shade(WOOD, rng, 0.9, 1.05), rng)
    box((18.6, 0.8, 0.9), (0, y + 0.1, 9.2), WOOD, rng, bevel=0.06)
    wall([(-8.6, 9.6), (8.6, 9.6), (0, 16.6)], 8.0, 0.4, WOOD_DARK, rng)
    gable(-8.5, 8.5, -5.1, 7.9, 9.9, 7.2, 2.0, rng, thatch, rows=5, cols=9)
    pipe([(0, -8.0, 17.6), (0, 10.4, 17.6)], [0.8, 0.8], WOOD, rng, n=8)
    for sx in (-1, 1):
        pipe([(sx * 10.4, -7.4, 8.4), (0, -7.4, 17.2)], [0.36, 0.36], WOOD, rng, n=6)
    chimney(5.2, 4.0, 10, 19.4, 2.4, rng)
    logs((-9.8, 1.5, 1.6), rng, 3, 4)
    lantern((5.8, -8.6, 1.75), rng, 1.1)


def house_3(rng):
    """Proud: the two-storey farmhouse, stone below and logs above, with a long porch."""
    masonry((24, 16, 10.4), (0, 2, 0), rng, WALL, 34)
    for sx in (-1, 1):
        quoins(sx * 11.8, -5.8, 0, 10.2, rng)
        quoins(sx * 11.8, 9.8, 0, 10.2, rng)
    log_walls(22, 14.4, 10.4, 5, rng, 0.75, y=2)
    box((21.6, 14, 7.2), (0, 2, 10.2), WOOD_DARK, rng)
    masonry((9, 12, 10.4), (15.4, 3.6, 0), rng, WALL, 12)  # the side wing
    quoins(19.6, -2.2, 0, 10.2, rng)
    box((8.6, 11.6, 5), (15.4, 3.6, 10.4), WOOD, rng)
    gable(10.8, 20.0, -2.4, 9.6, 15.2, 4.6, 1.2, rng, tiles(rows=4, cols=7), along="x")
    gable(-11.2, 11.2, -5.4, 9.4, 17.6, 7.4, 1.4, rng, tiles(rows=6, cols=12), along="x")
    pipe([(-13, 2, 25.4), (13, 2, 25.4)], [0.55] * 2, WOOD_DARK, rng, n=7)
    wall([(-11.0, 17.4), (11.0, 17.4), (11.0, 17.6)], 2, 0.1, WOOD, rng)
    for sx in (-1, 1):  # the gable ends
        before = names()
        wall([(-7.2, 17.2), (7.2, 17.2), (0, 24.8)], 0, 0.5, WOOD, rng)
        for ob in since(before):
            ob.data.transform(Matrix.Translation((sx * 11.0, 2, 0)) @ Matrix.Rotation(math.radians(90), 4, "Z"))
    # the front gable over the door
    wall([(-5.6, 15.4), (5.6, 15.4), (0, 23.0)], -6.6, 0.5, WOOD_DARK, rng)
    boards(-4.6, 4.6, 15.6, 18.4, -6.75, WOOD, rng, n=7)
    gable(-5.6, 5.6, -6.2, 0.6, 15.8, 6.8, 1.0, rng, tiles(rows=5, cols=5))
    for sx in (-1, 1):
        pipe([(sx * 6.8, -7.4, 14.4), (0, -7.4, 23.4)], [0.4, 0.4], WOOD_DARK, rng, n=6)
    window((0, -6.4, 12.2), 3.0, 3.2, rng)
    flower_box((0, -6.9, 11.0), 4.4, rng)
    for x in (-8, 8):
        window((x, -5.9, 12.2), 2.4, 3.0, rng)
    # the porch
    for x in (-13, -6.5, 0, 6.5, 13):
        box((1.5, 1.5, 1.2), (x, -13.0, 0), STONE, rng, kind=S.PALE, bevel=0.08)
    box((28, 8, 0.6), (0, -9.6, 1.0), WOOD_DARK, rng)
    for i in range(19):
        box((1.4, 8.0, 0.2), (-13.3 + i * 1.48, -9.6, 1.6), shade(WOOD, rng, 0.92, 1.06), rng)
    for i in range(2):
        box((7, 1.4, 0.6 + 0.6 * i), (0, -15.2 + i * 1.2, 0), WOOD, rng)
    for x in (-13, -5, 5, 13):
        post(0.5, 7.6, (x, -13.0, 1.7), WOOD_DARK, rng, n=7)
        for s in (-1, 1):
            if abs(x + s * 1.6) < 14:
                pipe([(x, -13.0, 7.4), (x + s * 1.7, -13.0, 9.2)], [0.24] * 2, WOOD_DARK, rng, n=5)
    box((28, 0.7, 0.7), (0, -13.0, 9.2), WOOD_DARK, rng)
    course((-14.8, -14.6, 8.8), (14.8, -14.6, 8.8), (13.4, -5.8, 12.0), (-13.4, -5.8, 12.0), TILE, rng, 4, 13, thick=0.3)
    for sx in (-1, 1):
        rail((sx * 13, -13.0), (sx * 5, -13.0), 1.7, rng, n=5)
        rail((sx * 13.6, -13.0), (sx * 13.6, -6.4), 1.7, rng, n=4)
        flower_box((sx * 9, -13.7, 3.2), 5.0, rng)
        lantern((sx * 13, -14.0, 7.0), rng, 1.0)
        window((sx * 7.4, -6.2, 4.0), 3.0, 3.4, rng)
    door((0, -6.1, 1.8), 4.2, 6.8, rng, (236, 110, 36))
    chimney(-7.6, 3, 17, 28.6, 3.0, rng)
    window((19.95, 3.6, 4.0), 2.6, 3.2, rng, yaw=90)
    flower_box((20.4, 3.6, 2.6), 3.6, rng, 90)
    bush((-17, -6, 0), rng, 1.4)
    bush((19, -8, 0), rng, 1.3)


def swept(x0, x1, y0, y1, z, rise, rng, rgb=CRIMSON, trim=GOLD, rows=5, cols=8):
    """A front-facing gable with a swept, gold-edged roof."""
    m, hw = (x0 + x1) / 2, (x1 - x0) / 2
    prof = [(1.22, -0.06), (0.86, 0.12), (0.45, 0.5), (0.0, 1.0)]
    for sx in (-1, 1):
        for (f0, z0), (f1, z1) in zip(prof, prof[1:]):
            p, q = (m + sx * hw * f0, z + rise * z0), (m + sx * hw * f1, z + rise * z1)
            a, b = ((p[0], y1, p[1]), (p[0], y0, p[1])) if sx < 0 else ((p[0], y0, p[1]), (p[0], y1, p[1]))
            c, d = ((q[0], y0, q[1]), (q[0], y1, q[1])) if sx < 0 else ((q[0], y1, q[1]), (q[0], y0, q[1]))
            course(a, b, c, d, rgb, rng, max(1, rows // 3), cols, thick=0.3)
        for yy in (y0 - 0.2,):
            pts = [(m + sx * hw * f, yy, z + rise * q + 0.3) for f, q in prof]
            pipe(pts, [0.42, 0.5, 0.5, 0.6], trim, rng, n=6)
    box((1.6, 1.8, 1.6), (m, y0 + 0.2, z + rise - 0.2), trim, rng, bevel=0.2)
    pipe([(m, y0, z + rise + 0.4), (m, y1, z + rise + 0.4)], [0.4] * 2, trim, rng, n=6)


def house_4(rng):
    """A showpiece: the manor, its tower and two wings, gold trim, banners, a stair with braziers."""
    for sx in (-1, 1):
        x = sx * 13.5
        box((14, 18, 1.4), (x, 1.5, 0), STONE_DARK, rng, kind=S.PALE, bevel=0.15)
        masonry((13, 17, 10.4), (x, 1.5, 1.2), rng, WALL, 22)
        box((13.8, 17.8, 0.9), (x, 1.5, 11.4), WOOD_DARK, rng, bevel=0.08)
        box((12.6, 16.6, 8.0), (x, 1.5, 12.2), (214, 200, 176), rng, kind=S.PALE)
        for cx in (-1, 1):
            for cy in (-7.2, 10.0):
                box((1.3, 1.3, 19.0), (x + cx * 6.1, cy, 1.2), WOOD_DARK, rng, bevel=0.08)
            box((2.0, 2.0, 2.0), (x + cx * 6.1, -7.2, 0), STONE, rng, kind=S.PALE, bevel=0.15)
        wall([(x - 6.4, 20.0), (x + 6.4, 20.0), (x, 26.4)], -6.9, 0.5, CRIMSON, rng)
        box((0.8, 0.5, 6.0), (x, -7.1, 20.0), WOOD_DARK, rng)
        box((13.6, 0.9, 0.9), (x, -7.0, 19.6), WOOD_DARK, rng)
        swept(x - 6.8, x + 6.8, -8.4, 10.8, 20.2, 7.4, rng, rows=6, cols=9)
        window((x, -7.0, 14.4), 3.4, 3.6, rng)
        head((x, -7.2, 7.0), 1.1, rng, STONE)
        flag((x - sx * 4.2, -9.6, 11.6), 2.2, 7.0, GOLD, rng)
        flag((x - sx * 4.2, -9.75, 11.6), 1.8, 6.5, CRIMSON, rng)
        for z in (4.6, 14.4):
            for y in (-2.6, 5.6):
                window((sx * 20.05 if z < 10 else sx * 19.85, y, z), 1.9, 3.4, rng, yaw=sx * 90)
    masonry((15, 15, 10.4), (0, 2, 1.2), rng, WALL, 12)  # the middle
    box((15, 15, 8.4), (0, 2, 11.6), (214, 200, 176), rng, kind=S.PALE)
    course((-7.5, -5.6, 19.6), (7.5, -5.6, 19.6), (7.5, 2, 24.0), (-7.5, 2, 24.0), CRIMSON, rng, 4, 8)
    masonry((9.4, 9.4, 9.0), (0, 1, 19.0), rng, WALL, 14)  # the tower
    box((10.6, 10.6, 0.9), (0, 1, 27.8), WOOD_DARK, rng, bevel=0.08)
    box((9.0, 9.0, 6.4), (0, 1, 28.6), (214, 200, 176), rng, kind=S.PALE)
    for cx in (-1, 1):
        for cy in (-1, 1):
            box((1.1, 1.1, 6.8), (cx * 4.4, 1 + cy * 4.4, 28.6), WOOD_DARK, rng)
            quoins(cx * 4.5, 1 + cy * 4.5, 19.4, 27.8, rng, 1.1)
    for yaw in (0, 90, -90):
        q = frame((0, 1, 30.0), yaw)(0, -4.55)
        window(q, 1.8, 2.4, rng, yaw=yaw, arch=True)
    head((0, -3.9, 24.4), 1.3, rng, STONE)
    prof = [(7.0, 34.8), (5.2, 36.2), (3.6, 39.0), (2.8, 41.6)]
    for i in range(4):
        for (r0, z0), (r1, z1) in zip(prof, prof[1:]):
            f = frame((0, 1, 0), i * 90)
            course(f(-r0, -r0, z0), f(r0, -r0, z0), f(r1, -r1, z1), f(-r1, -r1, z1), CRIMSON, rng, 2, 6)
        f = frame((0, 1, 0), i * 90)
        pipe([tuple(f(-r, -r, z + 0.2)) for r, z in prof], [0.5, 0.45, 0.4, 0.4], GOLD, rng, n=6)
    box((6.6, 6.6, 0.9), (0, 1, 41.4), WOOD_DARK, rng)
    for cx in (-1, 0, 1):
        for cy in (-1, 0, 1):
            if cx or cy:
                post(0.45, 1.8, (cx * 2.8, 1 + cy * 2.8, 42.2), GOLD, rng, n=6)
    vane((0, 1, 42.0), rng, 1.3)
    # the balcony along the front and the stair
    box((38, 3.6, 0.8), (0, -8.6, 11.0), WOOD_DARK, rng, bevel=0.06)
    rail((-18.6, -10.1), (18.6, -10.1), 11.8, rng, GOLD, 2.2, 20, 0.22)
    for x in (-18.6, -7.4, 7.4, 18.6):
        box((0.9, 0.9, 3.0), (x, -10.1, 11.6), GOLD, rng, bevel=0.08)
    for x in (-18, -7.6, 7.6, 18):
        box((1.2, 1.2, 11.0), (x, -9.6, 0), WOOD_DARK, rng, bevel=0.08)
    door((0, -5.8, 12.0), 3.4, 5.4, rng, (170, 60, 44), lit=False)
    # the great golden door
    pts = [(2.9, 0)] + [(2.9 * math.cos(math.radians(a)), 5.4 + 2.9 * math.sin(math.radians(a))) for a in range(0, 181, 15)] + [(-2.9, 0)]
    wall([(x * 1.3, 2.4 + z * 1.06) for x, z in pts], -6.0, 0.4, STONE, rng, surface="rock")
    ob = wall([(x, 2.6 + z) for x, z in pts], -6.3, 0.3, (255, 190, 60), rng)
    neon(ob, (255, 176, 48), 1.6)
    box((0.2, 0.3, 8.2), (0, -6.45, 2.6), BRASS, rng)
    for sx in (-1, 1):
        for z in (4.4, 6.6, 8.6):
            before = names()
            slab(0.55, 0.8, 0, 300, 0, 0.16, BRASS, rng, step=30)
            upright(before, (sx * 1.3, -6.4, z))
    for i in range(5):
        box((9.4, 1.5 * (5 - i), 0.5), (0, -6.0 - 0.75 * (5 - i), 0.5 * i), STONE, rng, kind=S.PALE, bevel=0.06)
    for sx in (-1, 1):
        box((1.8, 8.4, 1.6), (sx * 5.6, -10.0, 0), STONE_DARK, rng, kind=S.PALE, bevel=0.1)
        pipe([(sx * 5.6, -13.8, 3.2), (sx * 5.6, -6.4, 4.6)], [0.35] * 2, GOLD, rng, n=6)
        box((2.4, 2.4, 2.6), (sx * 5.6, -14.4, 0), STONE, rng, kind=S.PALE, bevel=0.1)
        H.brazier((sx * 5.6, -14.4, 2.6), rng, h=0.8, s=0.9, metal=H.GOLD_DARK)
        bush((sx * 17.5, -10.6, 0), rng, 1.5)
        flowers((sx * 13.5, -11.4, 0), rng, 12, 1.8)


# The Barn: levels 0 to 5 ----------------------------------------------------------------------------------------------


def barn_0(rng):
    """Run down: a half-collapsed shelter with holes in its thatch."""
    prism([tuple(polar(9 + 1.2 * math.sin(i * 2.1), i * 30, 0).xy * Vector((1, 0.75))) for i in range(12)], (0, 0, 0), 0.25, SOIL, rng)
    for x, y, t in ((-6.6, -4.2, 5), (6.6, -4.2, -11), (-6.8, 4.2, 3), (0, 4.4, -3), (6.8, 4.2, 4)):
        before = names()
        H.limb([(x, y, 0), (x + 0.2, y, 3.4), (x, y, 7.2)], 0.6, 0.45, rng, OLD, n=7, steps=4)
        lean(since(before), t, "Y", (x, y, 0))
    pipe([(-8.4, 0, 10.2), (0, 0, 9.4), (8.6, 0, 10.0)], [0.35] * 3, OLD, rng, n=6)
    for s in (-1, 1):
        pipe([(-8.2, s * 4.6, 6.8), (8.2, s * 4.6, 6.6)], [0.3] * 2, OLD, rng, n=6)
        pipe([(-6.8, s * 4.4, 2.4), (6.8, s * 4.4, 2.0)], [0.25] * 2, OLD, rng, n=6) if s > 0 else None
        for x in (-6.8, 6.8):
            pipe([(x, s * 4.8, 6.6), (x, 0, 10.4)], [0.28] * 2, OLD, rng, n=6)
    thatch((-8.6, -5.8, 6.0), (8.6, -5.8, 5.6), (8.4, 0, 10.4), (-8.4, 0, 10.6), rng, THATCH_OLD, 4, 11, ragged=0.9, sag=0.7, skip=lambda r, c: (r, c) in ((1, 2), (1, 3), (2, 3), (0, 8), (1, 8), (2, 9)))
    thatch((8.6, 5.8, 6.0), (-8.6, 5.8, 6.2), (-8.4, 0, 10.6), (8.4, 0, 10.4), rng, THATCH_OLD, 4, 11, ragged=0.9, sag=0.7, skip=lambda r, c: (r, c) in ((1, 6), (2, 6), (0, 3)))
    pipe([(-3.4, -2.2, 3.4), (4.6, -5.4, 0.3)], [0.36] * 2, OLD, rng, n=6)
    H.puff((-3.4, 1.0, 0.4), (3.0, 2.0, 1.7), (176, 160, 84), rng, rough=0.25)
    turn([(0.9, 0), (1.3, 2.2), (1.15, 2.2), (0.8, 0.4)], (9.2, -3.4, 0), OLD, rng, n=10)
    H.ring(0.98, 1.14, (9.2, -3.4, 0.7), 0.25, (96, 104, 124), rng, n=10)


def barn_1(rng):
    """Humble: the open lean-to of poles and thatch, with hay."""
    for x in (-8.4, 0, 8.4):
        H.limb([(x, -4.8, 0), (x + 0.15, -4.8, 4), (x, -4.8, 8.2)], 0.75, 0.65, rng, WOOD, n=8, steps=4)
        for s in (-1, 1):
            if abs(x + s * 2) < 9:
                pipe([(x, -4.8, 5.8), (x + s * 1.9, -4.8, 8.0)], [0.3] * 2, WOOD, rng, n=6)
    box((18.4, 0.9, 0.9), (0, -4.8, 8.0), WOOD, rng, bevel=0.1)
    boards(-9, 9, 0.2, 10.6, 5.0, WOOD, rng, n=12, thick=0.4)
    for sx in (-1, 1):
        side_boards(sx * 8.9, -4.4, 5.0, 0.2, 8.6, WOOD, rng, n=7, thick=0.35)
        wall([(-4.6, 8.4), (5.0, 8.4), (1.0, 12.2)], 0, 0.3, WOOD, rng).data.transform(Matrix.Translation((sx * 8.9, 0, 0)) @ Matrix.Rotation(math.radians(90), 4, "Z"))
    thatch((-10.4, -7.0, 7.4), (10.4, -7.0, 7.4), (10.2, 1.0, 12.8), (-10.2, 1.0, 12.8), rng, rows=5, cols=11)
    thatch((10.4, 6.8, 8.4), (-10.4, 6.8, 8.4), (-10.2, 1.0, 12.8), (10.2, 1.0, 12.8), rng, rows=3, cols=11)
    pipe([(-10.8, 1.0, 13.1), (0, 1.0, 12.8), (10.8, 1.0, 13.1)], [0.6] * 3, WOOD, rng, n=7)
    for x, y, z, a in ((-5.8, 2.6, 0, 6), (-5.6, 2.6, 1.5, -4), (-6.2, 0.4, 0, 12), (3.0, 3.0, 0, -6), (6.2, 2.6, 0, 8), (4.6, 2.8, 1.5, 2)):
        bale((x, y, z), rng, a)
    box((17.6, 9.2, 0.12), (0, 0.4, 0), (190, 160, 96), rng)


def barn_shell(x0, x1, y0, y1, h, rise, rng, red=RED, trim=CREAM, roof_=(130, 78, 70), rows=7, plank=12, over=1.0, gold=None):
    """A gambrel barn: board walls, white corners, its roof in two slopes, the gables front and back."""
    m, hw = (x0 + x1) / 2, (x1 - x0) / 2
    kx, kz = hw * 0.62, rise * 0.62
    box((hw * 2 - 0.5, y1 - y0 - 0.5, h), (m, (y0 + y1) / 2, 0), tuple(c * 0.8 for c in red), rng)
    for x in (x0, x1):
        side_boards(x, y0 + 0.4, y1 - 0.4, 0, h, red, rng, thick=0.3)
    boards(x0 + 0.3, x1 - 0.3, 0, h, y0, red, rng, thick=0.3)
    boards(x0 + 0.3, x1 - 0.3, 0, h, y1, red, rng, thick=0.3)
    for y in (y0 + 0.1, y1 - 0.5):
        wall([(x0, h), (x1, h), (m + kx, h + kz), (m, h + rise), (m - kx, h + kz)], y, 0.4, red, rng)
    for i in range(1, round(hw * 2 / 1.4)):
        x = x0 + i * 1.4
        dx = abs(x - m)
        top = h + (kz + (rise - kz) * (1 - dx / kx) if dx < kx else kz * (hw - dx) / (hw - kx))
        box((0.12, 0.2, max(0.2, top - h - 0.3)), (x, y0 + 0.02, h), tuple(c * 0.8 for c in red), rng)
    edge = gold or trim
    for x in (x0, x1):
        for y in (y0, y1):
            box((1.1, 1.1, h), (x, y, 0), trim, rng, kind=S.PALE, bevel=0.06)
    box((hw * 2 + 0.6, 0.6, 0.9), (m, y0 - 0.1, h - 0.4), trim, rng, kind=S.PALE)
    out = [(hw + over, h - over * kz / (hw - kx)), (kx, h + kz), (0, h + rise)]
    for sx in (-1, 1):
        for (a, za), (b, zb) in zip(out, out[1:]):
            p, q = (m + sx * a, za), (m + sx * b, zb)
            if sx < 0:
                course((p[0], y1 + 1.2, p[1]), (p[0], y0 - 1.2, p[1]), (q[0], y0 - 1.2, q[1]), (q[0], y1 + 1.2, q[1]), roof_, rng, max(2, rows // 2), plank, thick=0.32, lip=0.15)
            else:
                course((p[0], y0 - 1.2, p[1]), (p[0], y1 + 1.2, p[1]), (q[0], y1 + 1.2, q[1]), (q[0], y0 - 1.2, q[1]), roof_, rng, max(2, rows // 2), plank, thick=0.32, lip=0.15)
        for y in (y0 - 1.2, y1 + 1.2):
            pipe([(m + sx * a, y, z + 0.1) for a, z in out], [0.5] * 3, edge, rng, n=6, kind=S.PALE)
    pipe([(m, y0 - 1.4, h + rise + 0.3), (m, y1 + 1.4, h + rise + 0.3)], [0.4] * 2, edge, rng, n=6, kind=S.PALE)


def barn_doors(x, y, w, h, rng, red=RED, trim=CREAM):
    box((w + 1.6, 0.4, h + 0.8), (x, y - 0.1, 0), trim, rng, kind=S.PALE)
    for s in (-1, 1):
        boards(x + min(0, s * w / 2) + 0.1, x + max(0, s * w / 2) - 0.1, 0.1, h, y - 0.35, red, rng, n=3)
        cx = x + s * w / 4
        for z in (0.1, h - 0.5):
            box((w / 2 - 0.1, 0.2, 0.5), (cx, y - 0.55, z), trim, rng, kind=S.PALE)
        for e in (-1, 1):
            box((0.4, 0.2, h), (cx + e * (w / 4 - 0.25), y - 0.55, 0.1), trim, rng, kind=S.PALE)
        for e in (-1, 1):
            pipe([(cx - e * (w / 4 - 0.3), y - 0.55, 0.4), (cx + e * (w / 4 - 0.3), y - 0.55, h - 0.4)], [0.2] * 2, trim, rng, n=4, kind=S.PALE)
        box((0.3, 0.3, 0.9), (x + s * 0.4, y - 0.7, h * 0.45), IRON, rng)


def loft_hatch(x, y, z, w, h, rng, trim=CREAM, hay=True):
    box((w, 0.3, h), (x, y - 0.12, z), (54, 34, 30), rng, chance=0.0)
    for s in (-1, 1):
        box((0.5, 0.5, h + 1.0), (x + s * (w / 2 + 0.2), y - 0.2, z - 0.5), trim, rng, kind=S.PALE)
    for zz in (z - 0.5, z + h):
        box((w + 1.4, 0.6, 0.5), (x, y - 0.2, zz), trim, rng, kind=S.PALE)
    if hay:
        H.puff((x, y - 0.2, z + h * 0.22), (w * 0.44, 0.5, h * 0.28), HAY, rng)


def barn_2(rng):
    """A small red shed-barn with a plank roof and one braced door."""
    barn_shell(-8, 8, -7, 8, 9.0, 7.6, rng, roof_=(146, 100, 66), rows=6, plank=9)
    box((7.2, 0.4, 7.0), (0, -7.4, 0), CREAM, rng, kind=S.PALE)
    boards(-3.0, 3.0, 0.1, 6.4, -7.7, WOOD, rng, n=5)
    for z in (0.2, 5.8):
        box((6.0, 0.2, 0.6), (0, -7.9, z), WOOD_DARK, rng)
    pipe([(-2.7, -7.9, 0.6), (2.7, -7.9, 6.0)], [0.26] * 2, WOOD_DARK, rng, n=4)
    loft_hatch(0, -7.2, 10.6, 2.6, 2.6, rng, hay=False)
    for x, y, z, a in ((-10.6, -2.6, 0, 80), (-10.6, 0.8, 0, 96), (-10.6, -0.9, 1.5, 88)):
        bale((x, y, z), rng, a)
    box((2.2, 5.2, 0.9), (-10.8, -6.8, 0.3), WOOD_DARK, rng, bevel=0.1)
    box((1.6, 4.6, 0.3), (-10.8, -6.8, 1.0), (90, 160, 210), rng, kind=S.PALE)


def barn_3(rng):
    """Proud: the classic big red barn with white trim."""
    barn_shell(-11, 11, -10, 11, 12.0, 10.0, rng, rows=8, plank=12)
    barn_doors(0, -10.3, 9.0, 8.4, rng)
    loft_hatch(0, -10.2, 14.4, 4.0, 4.0, rng)
    for y in (-3, 5):
        window((11.15, y, 5.2), 2.2, 2.6, rng, yaw=90, rgb=CREAM)
        window((-11.15, y, 5.2), 2.2, 2.6, rng, yaw=-90, rgb=CREAM)
    for x, y, z, a in ((13.4, -7.6, 0, 84), (13.6, -4.4, 0, 96), (13.4, -6.0, 1.5, 88)):
        bale((x, y, z), rng, a)
    H.barrel((-13.2, -8.4, 0), 1.2, 3.0, rng)


def silo(x, y, r, h, rng, cap=STEEL):
    post(r, h, (x, y, 0), STONE, rng, n=14, surface="rock", kind=S.PALE)
    for row in range(int(h / 2.0)):
        for i in range(7):
            q = Vector((x, y, 0)) + polar(r - 0.04, i * 51.4 + (row % 2) * 25.7, row * 2.0 + 0.5)
            box((0.24, 1.6, 0.9), q, shade(STONE, rng, 0.86, 1.0), rng, i * 51.4 + (row % 2) * 25.7, kind=S.PALE, bevel=0.06)
    turn([(r + 0.35, 0), (r + 0.35, 0.7), (r * 1.0, 1.1), (r * 0.82, 2.6), (r * 0.4, 3.6), (0, 3.9)], (x, y, h), cap, rng, n=14)


def barn_4(rng):
    """A bigger barn with stalls down its side, a silo and a paddock."""
    barn_shell(-9, 13, -9, 12, 13.0, 10.4, rng, rows=8, plank=12)
    barn_doors(2, -9.3, 9.0, 8.6, rng)
    loft_hatch(2, -9.2, 15.4, 4.2, 4.2, rng)
    for s in (-1, 1):
        lantern((2 + s * 6.6, -10.0, 7.2), rng, 1.3)
        masonry((3.0, 1.6, 3.0), (2 + s * 8.6, -9.6, 0), rng, STONE, 4, STONE_DARK)
    course((-18.4, 11.6, 6.4), (-18.4, -8.6, 6.4), (-9.0, -8.6, 10.6), (-9.0, 11.6, 10.6), (146, 84, 70), rng, 4, 11, thick=0.32, lip=0.15)
    for y in (-8.0, -3.2, 1.6, 6.4, 11.0):
        box((1.0, 1.0, 6.4), (-17.2, y, 0), WOOD, rng, bevel=0.08)
        box((1.5, 1.5, 1.4), (-17.2, y, 0), GOLD, rng, bevel=0.1)
        box((8.0, 0.3, 4.4), (-13.0, y, 0), WOOD_DARK, rng)
        pipe([(-17.2, y, 4.6), (-15.4, y, 7.0)], [0.26] * 2, WOOD, rng, n=5)
    for y in (-5.6, -0.8, 4.0, 8.7):
        for z in (0.6, 2.0, 3.2):
            box((0.3, 3.8, 0.5), (-17.2, y, z), WOOD, rng)
        pipe([(-17.35, y - 1.7, 0.8), (-17.35, y + 1.7, 3.4)], [0.16] * 2, WOOD, rng, n=4)
    box((8.6, 20, 0.12), (-13, 1.4, 0), (190, 160, 96), rng)
    silo(17.4, 6.4, 3.6, 21.0, rng)
    for a, b in (((-8, -10.6), (-8, -17)), ((-8, -17), (-1.6, -17)), ((5.6, -17), (12, -17)), ((12, -17), (12, -10.6))):
        S.fence(V(*a), V(*b), rng, h=2.6, gap=3.2, rgb=WOOD)
    for s in (-1, 1):
        x = 2 + s * 1.9
        box((3.4, 0.3, 0.4), (x, -17, 0.5), WOOD, rng)
        box((3.4, 0.3, 0.4), (x, -17, 2.1), WOOD, rng)
        pipe([(x - 1.6, -17.1, 0.7), (x + 1.6, -17.1, 2.3)], [0.14] * 2, WOOD, rng, n=4)
        pipe([(x + 1.6, -17.1, 0.7), (x - 1.6, -17.1, 2.3)], [0.14] * 2, WOOD, rng, n=4)


def barn_5(rng):
    """A showpiece: the great hall barn with a bell tower, side wings, carved heads and twin gold-capped silos."""
    MAROON = (128, 66, 64)
    barn_shell(-10, 10, -11, 13, 14.0, 11.0, rng, trim=WOOD, roof_=MAROON, rows=8, plank=12, gold=GOLD)
    for sx in (-1, 1):  # the wings
        x0, x1 = sx * 10, sx * 20
        box((10, 21, 8.0), ((x0 + x1) / 2, 1.5, 0), tuple(c * 0.85 for c in RED), rng)
        side_boards(sx * 20.1, -8.8, 11.8, 0, 8.0, RED, rng, thick=0.3)
        boards(min(x0, x1), max(x0, x1), 0, 9.6, -9.1, RED, rng, thick=0.3)
        box((10.6, 21.8, 1.6), ((x0 + x1) / 2 + sx * 0.2, 1.5, 0), STONE, rng, kind=S.PALE, bevel=0.1)
        a, b = (sx * 22.2, 7.0), (sx * 10.2, 14.0)
        if sx < 0:
            course((a[0], 13.4, a[1]), (a[0], -10.6, a[1]), (b[0], -10.6, b[1]), (b[0], 13.4, b[1]), MAROON, rng, 4, 12, thick=0.32, lip=0.15)
        else:
            course((a[0], -10.6, a[1]), (a[0], 13.4, a[1]), (b[0], 13.4, b[1]), (b[0], -10.6, b[1]), MAROON, rng, 4, 12, thick=0.32, lip=0.15)
        pipe([(a[0], -10.8, a[1] + 0.3), (sx * 15, -10.8, 10.8), (b[0], -10.8, b[1] + 0.5)], [0.5] * 3, GOLD, rng, n=6)
        for y in (-5.6, 0.2, 6.0):
            window((sx * 20.3, y, 2.6), 1.8, 2.6, rng, yaw=sx * 90, rgb=GOLD, arch=True)
        window((sx * 15, -9.35, 2.6), 1.8, 2.6, rng, rgb=GOLD, arch=True)
        for x, y in ((sx * 20.1, -9.1), (sx * 10.6, -11.0), (sx * 20.1, 12.0)):
            box((1.6, 1.6, 8.6), (x, y, 0), WOOD, rng, bevel=0.1)
            box((2.2, 2.2, 2.0), (x, y, 0), GOLD, rng, bevel=0.15)
        silo(sx * 17.4, 16.6, 3.4, 22.0, rng, GOLD)
        head((sx * 5.6, -11.2, 17.6), 1.4, rng)
        flag((sx * 4.8, -11.8, 13.4), 2.4, 6.4, GOLD, rng)
        flag((sx * 4.8, -11.95, 13.4), 2.0, 5.9, CRIMSON, rng)
        H.brazier((sx * 7.6, -15.0, 0), rng, h=2.0, s=1.0, metal=H.GOLD_DARK)
        for y in (-3.5, 4.5):  # dormers
            f = frame((sx * 9.6, y, 16.2), sx * 90)
            box((2.8, 3.4, 3.2), f(0, 0.6, 0), RED, rng, sx * 90)
            window(f(0, -1.2, 0.4), 1.3, 1.6, rng, yaw=sx * 90, rgb=GOLD)
            for e in (-1, 1):
                S.paint(k.box((2.6, 4.4, 0.35), tuple(f(e * 0.95, 0.3, 3.7)), (0, e * 38, sx * 90)), GOLD, rng, chance=0.05)
    # the open doorway, its posts and beam
    wall([(-4.6, 0.1), (4.6, 0.1), (4.6, 8.6), (3.0, 10.0), (-3.0, 10.0), (-4.6, 8.6)], -11.5, 0.3, (64, 38, 30), rng)
    for sx in (-1, 1):
        box((1.4, 1.2, 10.4), (sx * 5.2, -11.8, 0), WOOD, rng, bevel=0.08)
        pipe([(sx * 4.6, -11.9, 7.0), (sx * 2.2, -11.9, 9.8)], [0.4] * 2, WOOD, rng, n=6)
    box((21, 1.3, 1.3), (0, -11.8, 13.2), WOOD, rng, bevel=0.1)
    box((12, 1.2, 1.3), (0, -11.9, 10.2), WOOD, rng, bevel=0.1)
    window((0, -11.4, 16.0), 2.6, 3.4, rng, rgb=GOLD, arch=True)
    head((0, -12.6, 26.0), 1.6, rng, GOLD, GOLD)
    # the bell tower
    box((8, 8, 5.0), (0, 2, 22.6), RED, rng)
    for cx in (-1, 1):
        for cy in (-1, 1):
            box((1.0, 1.0, 12.4), (cx * 3.6, 2 + cy * 3.6, 22.6), WOOD, rng, bevel=0.06)
    for z in (27.4, 34.4):
        box((8.8, 8.8, 0.8), (0, 2, z), WOOD, rng, bevel=0.06)
    for yaw in (0, 90, 180, 270):
        f = frame((0, 2, 0), yaw)
        for e in (-1, 1):
            pipe([tuple(f(e * 3.4, -3.6, 31.4)), tuple(f(e * 1.4, -3.6, 34.0))], [0.28] * 2, WOOD, rng, n=5)
    turn([(1.7, 0), (1.5, 0.4), (1.0, 1.8), (0.7, 2.6), (0.0, 2.9)], (0, 2, 30.4), GOLD, rng, n=14)
    lump((0, 2, 30.2), 0.4, H.GOLD_DARK, rng)
    barn_top = [(5.6, 34.4), (3.0, 38.2), (0, 40.2)]
    for sx in (-1, 1):
        for (a, za), (b, zb) in zip(barn_top, barn_top[1:]):
            if sx < 0:
                course((-a, 7.4, za), (-a, -3.4, za), (-b, -3.4, zb), (-b, 7.4, zb), MAROON, rng, 2, 6, thick=0.3)
            else:
                course((a, -3.4, za), (a, 7.4, za), (b, 7.4, zb), (b, -3.4, zb), MAROON, rng, 2, 6, thick=0.3)
        pipe([(sx * a, -3.5, z + 0.2) for a, z in barn_top], [0.42] * 3, GOLD, rng, n=6)
    wall([(-4.6, 35.0), (4.6, 35.0), (2.8, 38.0), (0, 39.8), (-2.8, 38.0)], -2.4, 0.3, RED, rng)
    vane((0, 2, 40.2), rng, 1.3)


# The Hatchery: levels 0 to 5 (the game stands the nests and the eggs) ---------------------------------------------------


def hatchery_0(rng):
    """Run down: a torn rag on crooked sticks over bare dirt."""
    prism([tuple(polar(8.6 + 0.9 * math.sin(i * 1.9), i * 30, 0).xy * Vector((1.0, 0.56))) for i in range(12)], (0, 0, 0), 0.22, SOIL, rng)
    tips = []
    for x, y, h, t in ((-7.6, -3.4, 7.6, -5), (7.4, -3.8, 6.4, 6), (-6.8, 3.6, 8.4, -4), (7.0, 3.4, 9.0, 5)):
        H.limb([(x, y, 0), (x + 0.5 * math.sin(x), y + 0.2, h * 0.5), (x + t * 0.06, y, h + 0.9)], 0.36, 0.22, rng, OLD_DARK, n=6, steps=5)
        tips.append(V(x + t * 0.06, y, h))
    a, b, d, c = tips
    n, m = 8, 5
    for i in range(n):
        for j in range(m):
            if (i, j) in ((2, 1), (5, 0), (0, 4), (7, 4)):
                continue

            def at(u, v):
                p = a.lerp(b, u).lerp(d.lerp(c, u), v)
                p.z -= 1.5 * math.sin(math.pi * u) * math.sin(math.pi * v) + (0.9 * ((i * 7 + 3) % 3) if j == 0 and v == 0 else 0)
                return p

            top = [at(i / n, j / m), at((i + 1) / n, j / m), at((i + 1) / n, (j + 1) / m), at(i / n, (j + 1) / m)]
            top = [p + V(0, 0, 0.004 * ((i + j) % 2)) for p in top]
            tones = F.tone((CANVAS_OLD, (168, 104, 76), (190, 160, 120))[((i // 3) + (j // 2)) % 3])
            H.righted(F.mesh("cloth", top + [p - V(0, 0, 0.12) for p in top], [(4, 5, 6, 7), (0, 1, 2, 3)], tones, rng), tones, rng)
    for t in tips:
        turn([(0.36, 0), (0.44, 0.2), (0.36, 0.5)], t - V(0, 0, 0.2), (206, 180, 128), rng, n=7)
    for i in range(6):
        lump(polar(rng.uniform(6, 8.4), i * 60 + 20, 0.2) * 1, 0.35, STONE_DARK, rng)


def hatchery_1(rng):
    """Humble: a thatched shade on four posts."""
    for sx in (-1, 1):
        for sy in (-1, 1):
            H.limb([(sx * 6.0, sy * 5.0, 0), (sx * 6.3, sy * 5.0, 3.4), (sx * 5.8, sy * 5.0, 7.0)], 0.6, 0.5, rng, WOOD_DARK, n=7, steps=4)
        pipe([(sx * 5.9, -5.8, 7.0), (sx * 5.9, 5.8, 7.0)], [0.4] * 2, WOOD_DARK, rng, n=6)
    for sy in (-1, 1):
        pipe([(-6.6, sy * 5.0, 6.9), (6.6, sy * 5.0, 6.9)], [0.4] * 2, WOOD_DARK, rng, n=6)
        for sx in (-1, 1):
            pipe([(sx * 5.9, sy * 5.0, 7.0), (0, sy * 5.0, 11.6)], [0.35] * 2, WOOD_DARK, rng, n=6)
    gable(-6, 6, -5, 5, 7.0, 5.0, 1.8, rng, thatch, rows=4, cols=7)
    pipe([(0, -8.0, 13.0), (0, 0, 12.4), (0, 8.0, 13.0)], [0.75] * 3, WOOD_DARK, rng, n=7)
    prism([tuple(polar(8 + 0.5 * math.sin(i * 2.3), i * 30, 0).xy * Vector((1.0, 0.85))) for i in range(12)], (0, 0, 0), 0.4, (206, 170, 92), rng, surface="fur")


def hatchery_2(rng):
    """A wide thatched shelter: a plank floor, a back wall, a lantern."""
    for x in (-11, 0, 11):
        for y in (-4.6, 4.2):
            box((1.6, 1.6, 0.9), (x, y, 0), WOOD_DARK, rng)
    box((25, 11.4, 0.6), (0, 0, 0.6), WOOD_DARK, rng)
    for i in range(17):
        box((1.42, 11.4, 0.2), (-11.8 + i * 1.475, 0, 1.2), shade(WOOD, rng, 0.92, 1.06), rng)
    boards(-12, 12, 1.2, 10.4, 5.2, WOOD, rng, n=15, thick=0.35)
    box((24, 0.4, 0.6), (0, 4.8, 4.2), WOOD_DARK, rng)
    for x in (-11.6, 11.6):
        post(0.65, 8.0, (x, -4.8, 1.3), WOOD_DARK, rng, n=8)
        post(0.65, 10.0, (x, 4.6, 1.3), WOOD_DARK, rng, n=8)
        pipe([(x, -4.8, 6.6), (x - math.copysign(2.2, x), -4.8, 9.0)], [0.35] * 2, WOOD_DARK, rng, n=6)
        pipe([(x, -4.8, 9.2), (x, 4.8, 11.2)], [0.4] * 2, WOOD_DARK, rng, n=6)
    box((24.4, 0.9, 0.9), (0, -4.8, 8.8), WOOD_DARK, rng, bevel=0.08)
    thatch((-13.6, -7.4, 8.2), (13.6, -7.4, 8.2), (13.2, 2.4, 12.8), (-13.2, 2.4, 12.8), rng, rows=5, cols=13)
    thatch((13.6, 7.0, 10.0), (-13.6, 7.0, 10.0), (-13.2, 2.4, 12.8), (13.2, 2.4, 12.8), rng, rows=2, cols=13)
    pipe([(-14.2, 2.4, 13.4), (0, 2.4, 13.0), (14.2, 2.4, 13.4)], [0.7] * 3, WOOD_DARK, rng, n=7)
    H.hung_lantern((0, -1.0, 11.2), rng, 1.2, LIT, 1.2)


def nest_house(r, floor, rim, rng, stone=False):
    """A round barrel-built house, open above: staves, hoops, a door, windows; its floor `floor` up."""
    for i in range(26):
        a = i * 360 / 26
        p = frame(polar(r - 0.25, a, 0.1), a - 90)
        F.loft("stave", [[tuple(p(x, y, z)) for x, y in ((-w, -0.3 + o), (w, -0.3 + o), (w, 0.3 + o), (-w, 0.3 + o))] for z, w, o in ((0, r * 0.112, 0.35), (rim * 0.5, r * 0.124, -0.15), (rim, r * 0.118, 0.05))], F.tone(shade(WOOD, rng, 0.9, 1.08)), rng)
    H.ring(r - 1.0, r + 0.5, (0, 0, rim), 0.9, WOOD_DARK, rng, n=26)
    H.ring(r - 0.5, r + 0.28, (0, 0, rim * 0.16), 0.5, WOOD_DARK, rng, n=26)
    post(r - 0.6, 0.4, (0, 0, floor - 0.4), WOOD, rng, n=26)
    for i in range(-4, 5):
        box((0.1, 2 * math.sqrt(max(1, (r - 1) ** 2 - (i * r / 5) ** 2)), 0.06), (i * r / 5, 0, floor - 0.02), WOOD_DARK, rng)
    if stone:
        for i in range(22):
            a = i * 360 / 22
            if abs((a - 270 + 180) % 360 - 180) < 16:
                continue
            box((0.9, 2 * math.pi * r / 24, 1.0 + 0.7 * (i % 2)), polar(r + 0.35, a, 0), shade(STONE, rng, 0.9, 1.05), rng, a, kind=S.PALE, bevel=0.1)
    door((-1.2, -r - 0.5, 0), 3.0, min(4.0, rim - 0.5), rng, WOOD)
    q = frame((0, 0, 0), 32)
    window(q(0, -r - 0.2, 1.4), 1.6, 1.6, rng, yaw=32)


def hood(r, rim, rng, depth, rgb=WOOD, glassy=False):
    """Half a dome over the back of a nest house: boards (or only ribs, the game stands the glass), an arch in front."""
    if glassy:
        for a in range(0, 181, 30):
            pipe([tuple(polar((r - 0.3) * math.cos(math.radians(e)), a, rim + 0.6 + depth * math.sin(math.radians(e)))) for e in range(0, 91, 15)], [0.28] * 7, BRASS, rng, n=5)
        for e in (30, 58):
            q = (r - 0.3) * math.cos(math.radians(e))
            ring = slab(q - 0.2, q + 0.2, 0, 180, 0, 0.4, BRASS, rng, step=12)
            ring.data.transform(Matrix.Translation((0, 0, rim + 0.4 + depth * math.sin(math.radians(e)))))
    else:
        n, m = 12, 5
        for i in range(n):
            for j in range(m):
                def at(u, v, rr):
                    a, e = 180 * u, 90 * v
                    return polar(rr * math.cos(math.radians(e)), a, rim + 0.6 + (depth + rr - r) * math.sin(math.radians(e)))
                u0, u1, v0, v1 = i / n, (i + 1) / n, j / m, (j + 1) / m
                o = r - 0.3 + 0.004 * ((i + j) % 2)
                pts = [at(u0, v0, o), at(u1, v0, o), at(u1, v1, o), at(u0, v1, o)] + [at(u0, v0, o - 0.5), at(u1, v0, o - 0.5), at(u1, v1, o - 0.5), at(u0, v1, o - 0.5)]
                tones = F.tone(shade(rgb, rng, 0.9, 1.06))
                if j == m - 1:
                    pts[2] = pts[2] + polar(0.02, 180 * u1)
                    pts[6] = pts[6] + polar(0.02, 180 * u1)
                H.righted(F.mesh("hood", pts, [(0, 1, 2, 3), (7, 6, 5, 4), (0, 4, 5, 1), (1, 5, 6, 2), (2, 6, 7, 3), (3, 7, 4, 0)], tones, rng), tones, rng, (0, 0, rim))
    arch = [(r * math.cos(math.radians(a)), -0.2, rim + 0.5 + (depth + 0.2) * math.sin(math.radians(a))) for a in range(0, 181, 10)]
    pipe(arch, [0.65] * 19, BRASS if glassy else WOOD_DARK, rng, n=7)


def heat_lamp(at, rng, drop=1.6):
    at = Vector(at)
    pipe([tuple(at), tuple(at - V(0, 0, drop))], [0.1] * 2, IRON, rng, n=5)
    turn([(1.3, 0), (1.0, 0.5), (0.3, 0.9), (0.2, 1.1)], at - V(0, 0, drop + 1.0), (150, 100, 80), rng, n=12)
    neon(k.cyl(0.95, 0.2, tuple(at - V(0, 0, drop + 1.0)), n=12), HEAT, 3.0)


def hatchery_3(rng):
    """Proud: the round wooden nest house, half of it under a hood with a warm lamp."""
    nest_house(10.0, 4.0, 5.0, rng)
    hood(10.0, 5.2, rng, 8.6)
    H.hung_lantern((0, 1.6, 13.4), rng, 1.6, LIT, 1.4)


def hatchery_4(rng):
    """A larger nest hall on a stone footing, its hood of glass and brass, heat lamps."""
    nest_house(12.2, 4.2, 5.4, rng, stone=True)
    hood(12.2, 5.6, rng, 10.4, glassy=True)
    for x, y in ((-5.4, 2.6), (0, 5.6), (5.4, 2.6)):
        heat_lamp((x, y, 14.4), rng, 1.8)
        pipe([(x, y, 14.3), (x * 1.05, y + 1.6, 15.2)], [0.12] * 2, IRON, rng, n=5)
    for sx in (-1, 1):
        lantern((-1.2 + sx * 3.2, -12.9, 3.2), rng, 1.1)


def glasshouse(x, y, r, h, n, rng, rgb=GOLD, t=0.3):
    """The gold frame of a round glass house: posts, rings, arches between (the game stands the glass)."""
    for i in range(n):
        a = i * 360 / n + 180 / n
        post(t * 1.2, h, Vector((x, y, 0)) + polar(r, a), rgb, rng, n=6)
        b = a + 180 / n
        f = frame(Vector((x, y, 0)) + polar(r * math.cos(math.pi / n), b), b + 90)
        w = r * math.sin(math.pi / n)
        if math.sin(math.radians(b)) > -0.96 or n < 8:
            pipe([tuple(f(-w * 0.6, 0, 0.6))] + [tuple(f(w * 0.6 * -math.cos(math.radians(e)), 0, h * 0.5 + w * 0.6 * math.sin(math.radians(e)))) for e in range(0, 181, 30)] + [tuple(f(w * 0.6, 0, 0.6))], [t * 0.55] * 9, rgb, rng, n=5)
            box((t * 0.8, t * 0.8, h * 0.6), f(0, 0, 0.5), rgb, rng, b + 90)
            box((w * 1.2, t * 0.8, t * 0.8), f(0, 0, h * 0.42), rgb, rng, b + 90)
    for z, e in ((0, 0.5), (h - 0.2, 0.45)):
        H.ring(r - e, r + e, (x, y, z), 0.9, rgb, rng, n=n * 2)


def hatchery_5(rng):
    """A showpiece: the gold and glass dome with side domes, crystals and a golden egg on top."""
    post(11.4, 0.75, (0, 0, 0), STONE, rng, n=32, kind=S.PALE)
    for i in range(14):
        a = i * 360 / 14
        if abs((a - 270 + 180) % 360 - 180) > 20:
            box((1.0, 4.6, 1.5), polar(11.4, a, 0), shade(STONE, rng, 0.92, 1.05), rng, a, kind=S.PALE, bevel=0.12)
    glasshouse(0, 0, 11.0, 9.0, 12, rng)
    ribs((0, 0, 9.4), 11.0, 12, rng, t=0.34, top=75, squash=0.78)
    post(3.2, 0.9, (0, 0, 17.4), GOLD, rng, n=16)
    for i in range(8):
        post(0.26, 2.6, polar(2.9, i * 45, 18.2), GOLD, rng, n=5)
    ribs((0, 0, 20.8), 3.1, 8, rng, t=0.24, top=90)
    turn([(0.9, 0), (1.2, 0.3), (0.8, 0.9)], (0, 0, 23.6), GOLD, rng, n=12)
    egg((0, 0, 24.2), 4.6, (255, 196, 60), rng)
    for sx in (-1, 1):
        post(4.4, 0.75, (sx * 13.0, 1.6, 0), STONE, rng, n=20, kind=S.PALE)
        glasshouse(sx * 13.0, 1.6, 4.0, 7.0, 8, rng, t=0.24)
        ribs((sx * 13.0, 1.6, 7.2), 4.0, 8, rng, t=0.24, top=90, squash=0.85)
        lump((sx * 13.0, 1.6, 11.0), 0.5, GOLD, rng)
        for i, (dx, hh, c) in enumerate(((0, 5.0, (170, 220, 255)), (1.2, 3.4, (226, 180, 255)), (-1.1, 3.0, (150, 200, 255)), (0.3, 2.2, (255, 190, 235)))):
            b = V(sx * 9.6 + dx, -10.0 + 0.5 * i, 0)
            S.gem(b, b + V(dx * 0.7, -0.4, hh), 1.5 - 0.2 * i, c, 0.6, rng)
        box((2.0, 6.4, 1.8), (sx * 4.4, -13.6, 0), STONE_DARK, rng, kind=S.PALE, bevel=0.12)
        box((2.6, 2.6, 2.4), (sx * 4.4, -17.0, 0), STONE, rng, kind=S.PALE, bevel=0.12)
        egg((sx * 4.4, -17.0, 2.4), 2.6, (255, 196, 60), rng)
    for i in range(6):
        box((7.2, 1.1 * (6 - i) + 1.4, 0.245), (0, -10.4 - 0.55 * (6 - i), 0.125 * i), STONE, rng, kind=S.PALE)
    for i in range(12):
        a = i * 30 + 15
        S.gem(polar(11.5, a, 8.4), polar(11.5, a, 11.0), 1.1, ((90, 190, 255), (200, 120, 255))[i % 2], 0.8, rng)
    for x, y in ((-5, 2), (0, -4), (5, 2)):
        heat_lamp((x, y, 16.0), rng, 2.0)


# The Egg Storage: levels 0 to 5 (the game stands the stored eggs on its trays) -----------------------------------------
# A tray rack: `cols` eggs a row COL apart, row j (0 in front) ROW deeper and RISE higher, its top TOP + j * RISE up
# (Ranch.luau `RACK` says where each level's is: middle x, the front row's y).

COL, ROW, RISE, TOP = 1.9, 1.7, 0.9, 1.2
RACKS = ((-9.0, -5.2, 4, 2), (-10.0, -5.0, 4, 3), (-13.2, -4.0, 6, 3), (-14.4, -5.0, 6, 4), (-16.6, -5.0, 9, 4), (-16.4, -5.6, 8, 6))


def trays(level, rng, rgb=WOOD):
    x, y, cols, rows = RACKS[level]
    for j in range(rows):
        top = TOP + j * RISE
        box((cols * COL + 0.4, ROW - 0.02, top - 0.12), (x, y + j * ROW, 0), rgb, rng)
        box((cols * COL + 0.2, ROW - 0.3, 0.2), (x, y + j * ROW, top - 0.14), HAY, rng, surface="fur")


def mound(x, y, rx, ry, h, rng, rgb=TURF, tufts=10, cut=None):
    """A grassy hill: half an uneven dome. `cut` (front y, half width, height) flattens its front for a doorway."""
    ob = k.ico(1.0, m=F.material(), subdiv=4, name="mound")
    for v in ob.data.vertices:
        q = 1 + 0.05 * math.sin(v.co.x * 5 + 1) * math.cos(v.co.y * 4) + rng.uniform(-0.012, 0.012)
        z = max(-0.02, v.co.z)
        v.co = V(x + v.co.x * rx * q, y + v.co.y * ry * q, z * h * q)
        if cut and v.co.y < cut[0]:
            t = max(0.0, min(1.0, (cut[1] + 2.4 - abs(v.co.x - x)) / 2.4)) * max(0.0, min(1.0, (cut[2] + 1.6 - v.co.z) / 1.6))
            v.co.y += (cut[0] - v.co.y) * t
    F.colour(ob, F.tone(rgb), rng, 0.2)
    for i in range(tufts):
        a, e = rng.uniform(0, 360), rng.uniform(5, 75)
        p = V(x + rx * math.cos(math.radians(e)) * math.cos(math.radians(a)), y + ry * math.cos(math.radians(e)) * math.sin(math.radians(a)), h * math.sin(math.radians(e)) - 0.1)
        H.grass_tuft(tuple(p), rng, 4, 0.9, tuple(c * 1.1 for c in rgb))
    return ob


def stone_arch(x, y, w, h, rng, rgb=STONE, depth=2.0, carved=False, n=9):
    """A doorway of stones; its opening `w` wide and `h` tall."""
    r = w / 2
    for s in (-1, 1):
        z = 0.0
        i = 0
        while z < h - r - 0.1:
            hh = min(1.5, h - r - z)
            box((1.5 + 0.3 * (i % 2), depth, hh - 0.06), (x + s * (r + 0.8), y, z), shade(rgb, rng, 0.92, 1.06), rng, kind=S.PALE, bevel=0.12)
            z, i = z + hh, i + 1
    before = names()
    for i in range(n):
        slab(r, r + 1.7 + 0.2 * (i % 2), i * 180 / n + 1, (i + 1) * 180 / n - 1, -depth / 2, depth, shade(rgb, rng, 0.92, 1.06), rng, kind=S.PALE)
    upright(before, (x, y, h - r))
    if carved:
        for s in (-1, 1):
            box((2.6, depth + 0.5, 1.2), (x + s * (r + 0.9), y, 0), rgb, rng, kind=S.PALE, bevel=0.12)
            box((2.4, depth + 0.4, 0.9), (x + s * (r + 0.9), y, h - r), rgb, rng, kind=S.PALE, bevel=0.12)
            for z in (1.8, 3.6):
                before = names()
                slab(0.3, 0.55, 0, 300, 0, 0.2, tuple(c * 0.8 for c in rgb), rng, step=30)
                upright(before, (x + s * (r + 0.9), y - depth / 2, z))
        pipe([(x - r - 2.4, y, h + 0.2), (x - r * 0.6, y, h + 1.6), (x, y, h + 3.2), (x + r * 0.6, y, h + 1.6), (x + r + 2.4, y, h + 0.2)], [0.5, 0.7, 0.8, 0.7, 0.5], rgb, rng, n=6, kind=S.PALE)


def egg_crate(at, rng, rgb=WOOD, n=3):
    H.crate(at, 2.4, rng, 8, rgb)
    for i in range(n):
        egg(Vector(at) + V((i - (n - 1) / 2) * 0.7, 0.2 * (i % 2), 1.4), 1.5, (250, 236, 208), rng, (190, 130, 90))
    box((2.4, 0.2, 2.0), Vector(at) + V(2.4, -0.4, 0), rgb, rng, 40, tilt=(-20, 0))


def cellar_0(rng):
    """Run down: a dirt mound with a propped hole, a broken crate of straw."""
    mound(2, 3, 8.6, 7.4, 6.4, rng, (150, 118, 84), 12, cut=(-2.2, 3.0, 4.6))
    for i in range(7):
        a = 30 + i * 47
        H.puff((2 + 6.2 * math.cos(a), 3 + 5.0 * math.sin(a), 2.0 + (i % 3)), (2.0, 1.6, 0.6), (120, 138, 70), rng)
    wall([(-0.4, 0), (4.2, 0), (3.4, 3.8), (2, 4.4), (0.4, 3.8)], -3.1, 0.4, (44, 32, 26), rng)
    for s, t in ((-1, 9), (1, -7)):
        before = names()
        H.limb([(2 + s * 2.4, -4.2, 0), (2 + s * 2.6, -4.2, 2.4), (2 + s * 2.2, -4.2, 4.8)], 0.34, 0.28, rng, OLD, n=6, steps=4)
        lean(since(before), t, "Y", (2 + s * 2.4, -4.2, 0))
    box((7.0, 1.6, 0.4), (2, -4.2, 4.6), OLD, rng, tilt=(6, 10))
    box((5.0, 1.0, 0.35), (1.4, -4.8, 5.3), OLD_DARK, rng, tilt=(0, -12))
    trays(0, rng, OLD)
    for s in (-1, 1):
        box((0.3, 3.8, 1.9), (RACKS[0][0] + s * 4.1, RACKS[0][1] + 0.85, 0), OLD, rng, tilt=(0, s * 5))
    box((8.0, 0.3, 0.9), (RACKS[0][0], RACKS[0][1] - 1.0, 0), OLD_DARK, rng, tilt=(0, 3))
    for i in range(5):
        lump((rng.uniform(-4, 8), rng.uniform(-6.6, -4.6), 0.2), 0.4, STONE_DARK, rng)


def cellar_1(rng):
    """Humble: the grassy mound with a round door, a tray of eggs."""
    mound(2, 3, 9.4, 7.8, 7.6, rng, cut=(-2.6, 3.6, 6.0))
    before = names()
    for i in range(16):
        slab(2.7, 3.4, i * 22.5 + 0.6, i * 22.5 + 21.9, -0.3, 0.9, WOOD_DARK, rng)
    for i in range(6):
        x = -2.25 + i * 0.9
        hh = math.sqrt(max(0.3, 2.65 ** 2 - x * x))
        ob = k.box((0.84, hh * 2, 0.4), (x, 0, 0.2))
        S.paint(ob, shade((170, 96, 54), rng, 0.92, 1.06), rng, chance=0.05)
    turn([(0.4, 0), (0.45, 0.2), (0.2, 0.4)], (0, 0, 0.4), STEEL, rng, n=10)
    upright(before, (2, -3.2, 3.3))
    trays(1, rng)
    for s in (-1, 1):
        box((0.35, 5.6, 2.2), (RACKS[1][0] + s * 4.1, RACKS[1][1] + 1.7, 0), WOOD_DARK, rng)
    flowers((6.5, -4.8, 0), rng, 8, 1.4)


def glass_frame(x, y0, cols, rows, h, rng, rgb=WOOD, peak=3.2, foot=STONE):
    """A greenhouse's frame round a tray rack, open in front (the game stands its panes)."""
    w, d = cols * COL + 2.4, rows * ROW + 2.4
    f, b = y0 - 1.6, y0 - 1.6 + d
    for sx in (-1, 1):
        box((0.9, d + 0.6, 0.9), (x + sx * w / 2, (f + b) / 2, 0), foot, rng, kind=S.PALE, bevel=0.06)
        for i in range(4):
            post(0.26, h, (x + sx * w / 2, f + i * d / 3, 0.2), rgb, rng, n=6)
        box((0.45, d + 0.8, 0.45), (x + sx * w / 2, (f + b) / 2, h), rgb, rng)
        box((0.3, d, 0.3), (x + sx * w / 2, (f + b) / 2, h * 0.5), rgb, rng)
    box((w + 0.8, 0.9, 0.9), (x, b, 0), foot, rng, kind=S.PALE, bevel=0.06)
    n = max(2, round(w / 5))
    for y in (f, b):
        box((w + 0.8, 0.45, 0.45), (x, y, h), rgb, rng)
        for i in range(n + 1):
            if y == b or i in (0, n):
                post(0.26, h, (x - w / 2 + i * w / n, y, 0.2), rgb, rng, n=6)
            pipe([(x - w / 2 + i * w / n, y, h + 0.2), (x - w / 2 + i * w / n, (f + b) / 2, h + peak)], [0.24] * 2, rgb, rng, n=5)
    pipe([(x - w / 2 - 0.5, (f + b) / 2, h + peak), (x + w / 2 + 0.5, (f + b) / 2, h + peak)], [0.34] * 2, rgb, rng, n=6)
    return w, d, f, b


def cellar_2(rng):
    """A stone arch on a bigger mound, a cold frame of eggs beside it."""
    mound(3, 3.4, 9.4, 8.2, 9.0, rng, cut=(-3.2, 3.8, 7.0))
    stone_arch(3, -3.6, 4.0, 6.0, rng)
    wall([(1, 0), (5, 0), (5, 4.0), (4.2, 5.4), (3, 6.0), (1.8, 5.4), (1, 4.0)], -3.7, 0.4, (150, 88, 52), rng)
    for x in (2.0, 3.0, 4.0):
        box((0.1, 0.2, 5.2), (x, -3.8, 0), WOOD_DARK, rng)
    H.ring(0.25, 0.4, (0, 0, 0), 0.1, IRON, rng, n=10).data.transform(Matrix.Translation((4.2, -4.0, 2.8)) @ Matrix.Rotation(math.radians(90), 4, "X"))
    trays(2, rng)
    x, y, cols, rows = RACKS[2]
    w = cols * COL + 1.4
    for s in (-1, 1):
        box((0.5, 6.2, 2.4), (x + s * w / 2, y + 1.6, 0), WOOD, rng, bevel=0.05)
        pipe([(x + s * w / 2, y - 1.4, 3.6), (x + s * w / 2, y + 4.6, 6.0)], [0.26] * 2, WOOD_DARK, rng, n=5)
        post(0.26, 3.6, (x + s * w / 2, y - 1.4, 0), WOOD_DARK, rng, n=6)
        post(0.26, 6.0, (x + s * w / 2, y + 4.6, 0), WOOD_DARK, rng, n=6)
    for yy, z in ((-1.4, 3.6), (4.6, 6.0)):
        box((w + 0.6, 0.4, 0.4), (x, y + yy, z), WOOD_DARK, rng)
    pipe([(x, y - 1.4, 3.8), (x, y + 4.6, 6.2)], [0.2] * 2, WOOD_DARK, rng, n=5)
    box((w, 0.4, 2.6), (x, y + 4.5, 0), WOOD, rng)
    lantern((-3.4, -6.4, 0), rng, 1.3)
    flowers((9.5, -4.6, 0), rng, 8, 1.4)


def cellar_3(rng):
    """Proud: the burrow with a stone door frame, its greenhouse beside it."""
    mound(4, 3.6, 9.6, 8.4, 10.0, rng, cut=(-3.4, 4.2, 8.0))
    stone_arch(4, -3.8, 4.4, 7.0, rng)
    wall([(1.8, 0), (6.2, 0), (6.2, 4.8), (5.4, 6.4), (4, 7.0), (2.6, 6.4), (1.8, 4.8)], -3.9, 0.4, (64, 44, 34), rng)
    trays(3, rng)
    glass_frame(*RACKS[3][:2], 6, 4, 6.6, rng)
    egg_crate((10.4, -5.0, 0), rng)
    flowers((-2.6, -5.6, 0), rng, 8, 1.4)


def cellar_4(rng):
    """A flowering hill with a carved doorway, a round window, a chimney and a bigger greenhouse."""
    mound(5, 3.8, 9.8, 8.8, 12.4, rng, cut=(-3.8, 4.6, 9.0))
    stone_arch(5, -4.2, 4.6, 7.2, rng, carved=True)
    wall([(2.7, 0), (7.3, 0), (7.3, 5.0), (6.4, 6.6), (5, 7.2), (3.6, 6.6), (2.7, 5.0)], -4.3, 0.4, (64, 44, 34), rng)
    before = names()
    H.ring(1.2, 1.7, (0, 0, -0.4), 0.9, WOOD_DARK, rng, n=16)
    neon(k.cyl(1.2, 0.2, (0, 0, 0.1), n=16), LIT, 2.0)
    box((2.4, 0.16, 0.3), (0, 0, 0.1), WOOD_DARK, rng)
    box((0.16, 2.4, 0.3), (0, 0, 0.1), WOOD_DARK, rng)
    upright(before, (1.4, -3.4, 10.2))
    pipe([(9.6, 4.4, 9.6), (9.6, 4.4, 13.0)], [0.6] * 2, STEEL, rng, n=8)
    post(1.1, 1.3, (9.6, 4.4, 13.0), STEEL, rng, n=8, r2=0.0)
    for i in range(34):
        a, e = rng.uniform(170, 370), rng.uniform(12, 70)
        p = V(5 + 10.0 * math.cos(math.radians(e)) * math.cos(math.radians(a)), 3.8 + 9.0 * math.cos(math.radians(e)) * math.sin(math.radians(a)), 12.6 * math.sin(math.radians(e)))
        if p.y > -3.6 or abs(p.x - 5) > 5 or p.z > 9.5:
            lump(p, 0.3, ((255, 130, 180), (255, 190, 215), (255, 240, 190), (230, 140, 240))[i % 4], rng, surface=None)
    trays(4, rng)
    glass_frame(*RACKS[4][:2], 9, 4, 7.6, rng, peak=4.0)
    for x in (-5.6, 1.2):
        box((0.4, 0.4, 5.4), (x, -6.8, 0), WOOD_DARK, rng)
        box((1.4, 0.3, 0.3), (x + 0.5, -6.8, 5.2), WOOD_DARK, rng)
        lantern((x + 1.0, -6.8, 3.7), rng, 1.0)
    for i in range(11):
        H.ring(0, 0.8 + 0.3 * (i % 3), (5 + rng.uniform(-1.8, 1.8), -6.0 - i * 0.5, 0), 0.12, STONE, rng, n=7, kind=S.PALE)


def cellar_5(rng):
    """A showpiece: a garden hill with glass domes, a waterfall, gold doors and crystal lamps."""
    mound(5, -0.2, 7.4, 6.4, 10.0, rng, tufts=6, cut=(-5.4, 4.6, 8.6))
    stone_arch(5, -6.0, 5.0, 7.4, rng, carved=True)
    pts = [(2.5, 0)] + [(2.5 * math.cos(math.radians(a)), 4.9 + 2.5 * math.sin(math.radians(a))) for a in range(0, 181, 20)] + [(-2.5, 0)]
    wall([(5 + x, z) for x, z in pts], -5.9, 0.4, (140, 78, 46), rng)
    box((0.3, 0.4, 7.2), (5, -6.0, 0), GOLD, rng)
    for sx in (-1, 1):
        for z in (1.4, 4.2):
            box((1.9, 0.3, 0.4), (5 + sx * 1.2, -6.05, z), GOLD, rng)
        box((0.25, 0.3, 6.0), (5 + sx * 2.2, -5.95, 0), GOLD, rng)
        H.ring(0.3, 0.5, (0, 0, 0), 0.14, GOLD, rng, n=10).data.transform(Matrix.Translation((5 + sx * 0.7, -6.3, 2.9)) @ Matrix.Rotation(math.radians(90), 4, "X"))
    # the garden terraces behind it, and the glass dome on them
    for r, h in ((8.6, 6.0), (6.6, 10.4)):
        post(r, h, (6, 6.4, 0), STONE, rng, n=18, surface="rock", kind=S.PALE)
        H.ring(r - 1.2, r + 0.35, (6, 6.4, h), 0.7, STONE_DARK, rng, n=24, kind=S.PALE)
        for i in range(int(r * 4)):
            q = V(6, 6.4, h + 0.6) + polar(r - 0.5, i * 360 / int(r * 4))
            lump(q, 0.55, (90, 150, 64), rng, surface=None)
            if i % 2:
                lump(q + V(0, 0, 0.45), 0.3, ((255, 110, 160), (255, 215, 90), (170, 120, 255), (255, 255, 255))[i // 2 % 4], rng, surface=None)
    for i in range(8):
        post(0.3, 6.0, V(6, 6.4, 10.6) + polar(4.4, i * 45 + 22.5), GOLD, rng, n=6)
    for z in (10.8, 16.4):
        H.ring(4.0, 4.8, (6, 6.4, z), 0.6, GOLD, rng, n=24)
    ribs((6, 6.4, 17.0), 4.5, 8, rng, t=0.28)
    turn([(0.8, 0), (1.1, 0.3), (0.7, 0.8)], (6, 6.4, 21.4), GOLD, rng, n=12)
    egg((6, 6.4, 22.0), 3.6, (255, 196, 60), rng)
    for i, c in enumerate(((170, 70, 200), (70, 150, 90), (90, 110, 210), (200, 80, 160))):
        f = frame(V(6, 6.4, 16.4) + polar(4.9, 198 + i * 48), 198 + i * 48 + 90)
        flag(f(0, 0, 0), 1.7, 2.9, GOLD, rng, 198 + i * 48 + 90)
        flag(f(0, -0.1, 0), 1.4, 2.6, c, rng, 198 + i * 48 + 90)
    for a in (205, 270, 335):
        q = V(6, 6.4, 10.8) + polar(6.6, a)
        turn([(0.6, 0), (0.3, 0.4), (0.25, 1.6), (0.7, 2.0)], q, GOLD, rng, n=8)
        S.gem(q + V(0, 0, 1.9), q + V(0, 0, 4.6), 1.1, (130, 210, 255), 2.0, rng)
    # the waterfall down the right side
    for i, (r, z) in enumerate(((2.0, 9.4), (2.4, 5.4), (3.2, 0.0))):
        q = V(14.0 + i * 1.5, 1.8 - i * 1.7, z)
        post(r, 1.3 if z else 1.4, q, STONE, rng, n=12, kind=S.PALE, surface="rock")
        post(r - 0.5, 0.2, q + V(0, 0, 1.35), (70, 180, 225), rng, n=12, kind=S.PALE)
    for a, b in (((14.4, 0.6, 10.6), (15.2, -0.6, 6.8)), ((16.0, -1.2, 6.6), (16.8, -2.6, 1.6)), ((12.0, 3.6, 11.4), (13.6, 2.4, 10.8))):
        for j in (-0.6, 0, 0.6):
            m = V(*a).lerp(V(*b), 0.35) + V(0.5, -0.4, 0.5)
            pipe([tuple(V(*a) + V(j * 0.6, j * 0.6, 0)), tuple(m + V(j * 0.6, j * 0.6, 0)), tuple(V(*b) + V(j * 0.6, j * 0.6, 0))], [0.42] * 3, ((150, 220, 245), (190, 236, 250), (120, 200, 235))[int(j * 2) % 3], rng, n=5, kind=S.PALE)
    for i in range(7):
        H.puff((16.8 + rng.uniform(-1, 1), -2.8 + rng.uniform(-0.8, 0.8), 1.6), (0.5, 0.5, 0.3), (236, 248, 252), rng)
    trays(5, rng)
    x, y, cols, rows = RACKS[5]
    cy = y + (rows - 1) * ROW / 2
    post(10.2, 0.5, (x, cy, 0), STONE, rng, n=20, kind=S.PALE)
    for i in range(12):
        a = i * 30 + 15
        post(0.36, 8.0, V(x, cy, 0.4) + polar(9.8, a), GOLD, rng, n=6)
    for z, gap in ((0.4, True), (8.0, False)):
        ring = slab(9.3, 10.3, 290 if gap else 0, 610 if gap else 360, 0, 0.8, STONE if gap else GOLD, rng, step=12)
        ring.data.transform(Matrix.Translation((x, cy, z)))
    ribs((x, cy, 8.4), 9.8, 12, rng, t=0.32, squash=0.62)
    lump((x, cy, 14.6), 0.8, GOLD, rng)


# The Brooder: levels 0 to 5 -------------------------------------------------------------------------------------------


def clay_oven(x, y, r, h, rng, rgb=CLAY):
    turn([(r * 1.08, 0), (r * 1.1, h * 0.36), (r * 1.16, h * 0.4), (r * 1.16, h * 0.46), (r, h * 0.47), (r * 0.98, h * 0.62), (r * 0.82, h * 0.82), (r * 0.5, h * 0.95), (0, h)], (x, y, 0), rgb, rng, n=20)


def mouth(x, y, z, w, h, rng, rgb=CLAY, glow_=HEAT):
    pts = [(w / 2, 0)] + [(w / 2 * math.cos(math.radians(a)), h - w / 2 + w / 2 * math.sin(math.radians(a))) for a in range(0, 181, 20)] + [(-w / 2, 0)]
    wall([(x + px * 1.35, z + pz * 1.16) for px, pz in pts], y, 0.5, tuple(c * 0.86 for c in rgb), rng)
    ob = wall([(x + px, z + pz) for px, pz in pts], y - 0.12, 0.4, glow_, rng)
    neon(ob, glow_, 2.0)


def brooder_0(rng):
    """Run down: a dying campfire before the broken shell of an oven, one egg in a rag."""
    prism([tuple(polar(7.4 + 0.6 * math.sin(i * 2.2), i * 30, 0).xy * Vector((1, 0.7))) for i in range(12)], (0, 0, 0), 0.2, SOIL, rng)
    for i in range(10):
        H.boulder(tuple(V(-3.2, -0.8, 0.4) + polar(2.7, i * 36)), (0.95, 0.85, 0.75), (84, 78, 78), rng, f=0.9)
    post(2.3, 0.2, (-3.2, -0.8, 0.1), (46, 40, 40), rng, n=12)
    for i in range(5):
        pipe([tuple(V(-3.2, -0.8, 0.3) + polar(1.7, i * 72)), tuple(V(-3.2, -0.8, 1.3) + polar(0.2, i * 72 + 40))], [0.32, 0.24], (52, 42, 38), rng, n=6)
    for i in range(4):
        neon(k.ico(0.28, loc=tuple(V(-3.2, -0.8, 0.45) + polar(0.7, i * 90)), subdiv=1), (255, 92, 40), 2.0)
    r, h, n, m = 3.4, 5.4, 18, 7  # the shell: half an oven with a ragged edge
    for i in range(n):
        for j in range(m):
            a = -40 + i * 260 / n
            edge = 0.55 + 0.45 * math.sin(math.pi * (i + 0.5) / n) - 0.12 * (i % 3 == 1)
            if (j + 1) / m > edge + 0.12 * ((i * 5) % 3 - 1) * 0.5:
                continue

            def at(q, v, rr):
                return V(3.0, 1.4, 0) + polar(rr * math.cos(math.radians(78 * v)), q, (h + rr - r) * math.sin(math.radians(78 * v)))
            o = r + 0.004 * ((i + j) % 2)
            q0, q1, v0, v1 = a, a + 260 / n, j / m, (j + 1) / m
            pts = [at(q0, v0, o), at(q1, v0, o), at(q1, v1, o), at(q0, v1, o)] + [at(q0, v0, o - 0.5), at(q1, v0, o - 0.5), at(q1, v1, o - 0.5), at(q0, v1, o - 0.5)]
            tones = F.tone(shade(CLAY, rng, 0.86, 1.0))
            H.righted(F.mesh("shell", pts, [(0, 1, 2, 3), (7, 6, 5, 4), (0, 4, 5, 1), (1, 5, 6, 2), (2, 6, 7, 3), (3, 7, 4, 0)], tones, rng), tones, rng, (3.0, 1.4, 1))
    egg((2.2, -1.6, 0.3), 2.0, (250, 232, 206), rng, (214, 160, 120))
    H.puff((2.2, -1.7, 0.4), (1.7, 1.2, 0.5), (190, 176, 128), rng, rough=0.25)
    for i in range(4):
        lump((rng.uniform(0, 7), rng.uniform(-3.6, -1.8), 0.2), 0.4, CLAY, rng)


def brooder_1(rng):
    """Humble: the clay dome oven, one egg warming beside its fire."""
    clay_oven(0, 0, 4.2, 8.4, rng)
    mouth(-1.0, -4.5, 3.6, 2.4, 2.4, rng)
    mouth(-1.2, -4.9, 0.1, 2.8, 2.6, rng, glow_=(255, 170, 60))
    box((4.4, 3.4, 1.8), (5.6, -1.8, 0), tuple(c * 0.86 for c in CLAY), rng, bevel=0.1)
    box((4.6, 3.6, 0.4), (5.6, -1.8, 1.8), CLAY, rng, bevel=0.08)
    H.puff((6.0, -2.4, 2.1), (1.7, 1.2, 0.4), (214, 110, 50), rng, rough=0.2)
    egg((5.6, -1.8, 2.2), 2.9, (250, 226, 196), rng)
    pipe([(-6.0, -3.4, 0), (-4.4, -2.6, 5.0)], [0.2] * 2, WOOD_DARK, rng, n=5)
    for x, z in ((-2.4, 6.4), (1.8, 6.8), (3.2, 4.8)):
        lump((x, -math.sqrt(max(0.4, 14 - x * x)) * 0.9, z), (0.8, 0.3, 0.4), tuple(c * 1.06 for c in CLAY), rng, surface=None)


def brooder_2(rng):
    """A sturdier oven of stone and clay under a thatched shelter, a bed of eggs, firewood."""
    masonry((8.0, 6.4, 4.4), (-2.6, 0.2, 0), rng, CLAY, 4)
    for x in (-6.4, 1.2):
        quoins(x, -2.8, 0, 4.4, rng, 1.4)
    turn([(3.6, 0), (3.5, 1.6), (2.8, 3.4), (1.7, 4.6), (1.3, 5.2)], (-2.6, 0.2, 4.4), CLAY, rng, n=18)
    mouth(-2.6, -3.4, 4.5, 3.0, 3.0, rng)
    mouth(-2.6, -3.3, 0.1, 3.2, 2.8, rng, STONE, (72, 50, 42))
    box((2.4, 2.4, 6.6), (-2.6, 0.2, 9.0), BRICK, rng)
    box((3.2, 3.2, 1.0), (-2.6, 0.2, 14.8), BRICK, rng, bevel=0.08)
    logs((-2.6, -2.4, 0.2), rng, 2, 1.2)
    box((6.0, 4.6, 0.5), (5.0, 0.2, 3.2), WOOD, rng)
    for x in (2.6, 7.4):
        box((0.6, 0.6, 3.2), (x, -1.6, 0), WOOD_DARK, rng)
    H.puff((5.0, 0.2, 3.7), (3.0, 2.2, 0.5), HAY, rng, rough=0.2)
    for x, y in ((3.6, -0.6), (6.2, -0.6), (4.9, 0.9)):
        egg((x, y, 3.8), 2.4, (250, 226, 196), rng)
    logs((5.0, -1.0, 0), rng, 3, 3.0)
    for x, y, h in ((-8.4, -4.0, 9.0), (8.6, -4.0, 9.0), (-8.4, 4.4, 9.6), (8.6, 4.4, 9.6)):
        H.limb([(x, y, 0), (x + 0.15, y, 4.5), (x, y, h)], 0.5, 0.42, rng, WOOD_DARK, n=7, steps=4)
    thatch((-10.4, -6.0, 8.2), (10.4, -6.0, 8.2), (10.2, 0.6, 12.4), (-10.2, 0.6, 12.4), rng, rows=4, cols=11)
    thatch((10.4, 6.8, 8.8), (-10.4, 6.8, 8.8), (-10.2, 0.6, 12.4), (10.2, 0.6, 12.4), rng, rows=3, cols=11)
    pipe([(-10.8, 0.6, 12.8), (10.8, 0.6, 12.8)], [0.5] * 2, WOOD_DARK, rng, n=7)


def brick_wall(size, at, rng, n=26):
    w, d, h = size
    box(size, at, BRICK, rng)
    for i in range(n):
        z = at[2] + 0.3 + (i * 0.618 % 1) * (h - 0.9)
        tone = shade(BRICK, rng, 0.8, 1.16)
        if i % 3:
            box((1.2, 0.16, 0.5), (at[0] + (i * 0.377 % 1 - 0.5) * (w - 1.6), at[1] - d / 2, z), tone, rng)
        else:
            for s in (-1, 1):
                box((0.16, 1.2, 0.5), (at[0] + s * w / 2, at[1] + (i * 0.377 % 1 - 0.5) * (d - 1.6), z), tone, rng)


def kiln_gable(x, y0, y1, w, h, rise, rng, rgb=(196, 116, 80)):
    for y in (y0, y1 - 0.4):
        wall([(x - w / 2, h), (x + w / 2, h), (x, h + rise)], y, 0.4, rgb, rng)
    gable(x - w / 2, x + w / 2, y0, y1, h, rise, 1.3, rng, tiles((168, 62, 46), 5, 7))
    for s in (-1, 1):
        for y in (y0 - 1.4, y1 + 1.4):
            pipe([(x + s * (w / 2 + 1.5), y, h - rise * 1.3 / (w / 2) + 0.1), (x, y, h + rise + 0.5)], [0.5] * 2, WOOD_DARK, rng, n=6)
    pipe([(x, y0 - 1.6, h + rise + 0.4), (x, y1 + 1.6, h + rise + 0.4)], [0.55] * 2, WOOD_DARK, rng, n=6)


def basket(at, rng):
    turn([(0.8, 0), (1.1, 1.0), (1.0, 1.0), (0.7, 0.3)], at, (186, 134, 78), rng, n=10, surface="fur")
    for i in range(4):
        egg(Vector(at) + polar(0.45, i * 90, 0.6), 1.0, (250, 226, 196), rng)


def brooder_3(rng):
    """Proud: the brick kiln house with a chimney, warm windows and egg baskets."""
    box((12.8, 10.8, 1.2), (0, 0.4, 0), STONE, rng, kind=S.PALE, bevel=0.1)
    brick_wall((12, 10, 7.4), (0, 0.4, 0.8), rng)
    box((12.2, 10.2, 2.0), (0, 0.4, 7.0), (196, 116, 80), rng)
    kiln_gable(0, -4.8, 5.6, 12, 8.6, 6.4, rng)
    for cx in (-6, 6):
        box((0.9, 0.9, 8.6), (cx, -4.7, 0.8), WOOD_DARK, rng)
    door((-2.0, -4.9, 0.9), 2.8, 4.8, rng, (150, 70, 46))
    window((3.0, -4.9, 2.8), 2.4, 2.4, rng, lit=HEAT)
    window((0, -4.9, 9.8), 1.8, 2.2, rng, lit=HEAT)
    masonry((4.0, 4.4, 5.6), (-8.0, -0.6, 0), rng, BRICK, 5, (150, 70, 50))
    mouth(-8.0, -2.9, 1.4, 2.2, 2.4, rng, BRICK)
    turn([(1.9, 0), (1.5, 2.6), (1.2, 4.0)], (-7.4, 0, 5.4), BRICK, rng, n=4)
    chimney(-6.4, 0, 5.4, 17.6, 2.6, rng, BRICK)
    for p in ((4.8, -6.4, 0), (7.4, -5.6, 0), (6.2, -7.4, 0), (-5.0, -6.2, 0)):
        basket(p, rng)


def boiler(x, y, r, h, rng, z=0.0):
    """An upright copper boiler on a brick foot, its dome and flue, rivets on its bands."""
    post(r + 0.3, 1.6, (x, y, z), BRICK, rng, n=16)
    post(r, h, (x, y, z + 1.6), COPPER, rng, n=18)
    turn([(r, 0), (r * 0.94, r * 0.4), (r * 0.7, r * 0.75), (r * 0.36, r * 0.95), (0.9, r)], (x, y, z + 1.6 + h), COPPER, rng, n=18)
    for zz in (1.5, 1.6 + h * 0.5, 1.5 + h):
        H.ring(r - 0.1, r + 0.25, (x, y, z + zz), 0.5, BRASS, rng, n=18)
        for i in range(10):
            lump(V(x, y, z + zz + 0.25) + polar(r + 0.28, i * 36), 0.14, GOLD, rng)
    turn([(1.0, 0), (0.9, 2.6), (1.3, 2.8), (1.3, 3.4)], (x, y, z + 1.4 + h + r), COPPER, rng, n=12)


def brooder_4(rng):
    """A larger kiln house with two chimneys, a copper boiler built onto its side, a round window of eggs."""
    box((14.4, 12.4, 1.4), (3, 0, 0), STONE, rng, kind=S.PALE, bevel=0.1)
    brick_wall((13.4, 11.4, 7.0), (3, 0, 1.0), rng)
    box((13.6, 11.6, 5.4), (3, 0, 7.8), (196, 116, 80), rng)
    box((14.2, 12.2, 0.8), (3, 0, 7.6), WOOD_DARK, rng, bevel=0.06)
    kiln_gable(3, -5.8, 5.8, 13.4, 13.2, 7.4, rng)
    for cx in (-3.7, 9.7):
        box((1.0, 1.0, 12.4), (cx, -5.7, 1.0), WOOD_DARK, rng)
    before = names()
    H.ring(2.4, 3.2, (0, 0, -0.2), 0.9, COPPER, rng, n=20)
    neon(k.cyl(2.4, 0.2, (0, 0, 0.0), n=20), HEAT, 2.0)
    upright(before, (3, -5.9, 11.4))
    for x, z in ((1.8, 9.6), (3.2, 9.4), (4.4, 9.8), (2.4, 11.0), (3.8, 11.2)):
        egg((x, -6.3, z), 1.9, (255, 226, 170), rng)
    window((3, -5.95, 16.4), 1.6, 2.2, rng, lit=HEAT)
    door((0.6, -5.9, 1.2), 3.2, 5.0, rng, (150, 70, 46))
    window((6.4, -5.9, 3.0), 2.6, 2.6, rng, lit=HEAT)
    chimney(0, 2.4, 14, 24.6, 2.4, rng, BRICK)
    chimney(-2.6, -1.0, 12, 22.6, 2.4, rng, BRICK)
    boiler(-8.2, -0.6, 3.6, 8.0, rng)
    before = names()
    H.ring(0.9, 1.4, (0, 0, 0), 0.5, BRASS, rng, n=14)
    neon(k.cyl(0.9, 0.2, (0, 0, 0.15), n=14), HEAT, 2.0)
    upright(before, (-8.4, -4.1, 6.4))
    for pts in (((-4.6, -4.6, 9.6), (-4.6, -6.4, 9.6), (-4.6, -6.4, 2.4), (-6.4, -5.0, 1.0)), ((-6.0, -3.6, 10.6), (-5.0, -5.2, 12.2), (-3.2, -5.4, 11.4)), ((-11.6, 0, 8.4), (-12.6, 0, 8.4), (-12.6, 0, 0.6))):
        pipe(pts, [0.45] * len(pts), BRASS, rng, n=7)
    H.ring(0.0, 0.9, (0, 0, 0), 0.2, CREAM, rng, n=14).data.transform(Matrix.Translation((-10.4, -3.0, 8.6)) @ Matrix.Rotation(math.radians(90), 4, "X"))
    box((0.1, 0.1, 0.6), (-10.4, -3.3, 8.5), S.INK, rng)


def brooder_5(rng):
    """A showpiece: twin copper domes over a glass front of glowing eggs."""
    for x, r in ((-4.6, 7.0), (4.6, 7.4)):
        post(r + 0.5, 1.2, (x, 0.6, 0), STONE, rng, n=20, kind=S.PALE)
        post(r, 3.0, (x, 0.6, 1.0), BRICK, rng, n=20)
        H.ring(r - 0.4, r + 0.5, (x, 0.6, 3.8), 0.9, BRASS, rng, n=24)
        H.ring(r - 0.6, r + 0.6, (x, 0.6, 12.4), 1.1, COPPER, rng, n=24)
        for i in range(12):
            q = V(x, 0.6, 4.4) + polar(r - 0.2, i * 30 + 15)
            if abs(q.x) > 1.5 or q.y < -4:
                post(0.5, 8.2, q, COPPER, rng, n=6)
        R = r * 0.8
        turn([(R + 0.3, 0), (R + 0.3, 1.4), (R, 1.6), (R * 0.96, R * 0.5), (R * 0.76, R * 0.85), (R * 0.42, R * 1.08), (1.0, R * 1.14)], (x, 0.6, 13.4), COPPER, rng, n=22)
        for zz in (0.2, 1.8):
            H.ring(R, R + 0.5, (x, 0.6, 13.4 + zz), 0.8, BRASS, rng, n=22)
        for i in range(14):
            lump(V(x, 0.6, 15.6) + polar(R + 0.5, i * 360 / 14), 0.2, GOLD, rng)
        turn([(1.3, 0), (1.5, 0.4), (1.1, 0.8), (0.9, 3.6), (1.5, 4.0), (1.5, 4.8), (1.1, 5.0)], (x, 0.6, 13.2 + R * 1.14), GOLD, rng, n=12)
    box((17, 10, 0.4), (0, 1, 4.2), WOOD_DARK, rng)
    box((15.0, 0.4, 7.6), (0, 4.6, 4.4), (92, 46, 34), rng)
    for z in (4.6, 8.2):  # the shelves of eggs
        box((15.6, 3.6, 0.4), (0, -1.0, z), COPPER, rng)
        for i in range(8):
            q = (-6.3 + i * 1.8, -1.4, z + 0.4)
            egg(q, 2.2, (255, 214, 130), rng)
            neon(since_one(), (255, 206, 120), 1.2)
        neon(k.box((15.0, 0.3, 0.4), (0, 1.0, z + 3.2)), HEAT, 2.0)
    for i in range(7):
        box((5.2, 0.9, 0.32), (0, -12.4 + i * 0.9, 0.5 + i * 0.6), WOOD_DARK, rng)
    for sx in (-1, 1):
        pipe([(sx * 2.8, -12.8, 0.4), (sx * 2.8, -6.6, 4.4)], [0.35] * 2, BRASS, rng, n=6)
        pipe([(sx * 2.8, -12.8, 3.0), (sx * 2.8, -6.6, 7.0)], [0.28] * 2, BRASS, rng, n=6)
        for i in range(5):
            post(0.2, 2.6, (sx * 2.8, -12.8 + i * 1.55, 0.4 + i * 1.0), BRASS, rng, n=5)
        pipe([(sx * 11.6, -4.0, 13.0), (sx * 14.4, -4.0, 13.0)], [0.2] * 2, BRASS, rng, n=5)
        lump((sx * 14.5, -4.0, 13.0), 0.35, GOLD, rng)
        flag((sx * 13.2, -4.0, 12.8), 2.0, 5.0, GOLD, rng)
        flag((sx * 13.2, -4.12, 12.8), 1.7, 4.6, CRIMSON, rng)


def since_one():
    """The egg made last."""
    return max((ob for ob in bpy.data.objects if ob.name.startswith("egg")), key=lambda o: o.name)


# The Windmill: levels 0 to 5 (the game stands the turning sails) --------------------------------------------------------


def mill_body(w0, w1, z0, z1, rng, rgb, gap=0.0):
    """A boarded, tapering mill: boards on all four sides."""
    n = max(4, round((z1 - z0) / 1.3))
    for i in range(n):
        t0, t1 = i / n, (i + 1) / n
        a, z = w0 + (w1 - w0) * (t0 + t1) / 2, z0 + (z1 - z0) * t0
        for yaw in (0, 90, 180, 270):
            if gap and rng.random() < gap:
                continue
            f = frame((0, 0, 0), yaw)
            box((a + 0.1, 0.35, (z1 - z0) / n - 0.1), f(0, -a / 2, z), shade(rgb, rng, 0.86, 1.08), rng, yaw, tilt=(0, rng.uniform(-2.5, 2.5) if gap else 0), chance=0.06)
    for sx in (-1, 1):
        for sy in (-1, 1):
            pipe([(sx * w0 / 2, sy * w0 / 2, z0), (sx * w1 / 2, sy * w1 / 2, z1)], [0.5] * 2, tuple(c * 0.86 for c in rgb), rng, n=4)
    if not gap:
        F.loft("core", [F.zring(0, 0, z0, w0 / 2 - 0.2, w0 / 2 - 0.2, 0.1), F.zring(0, 0, z1, w1 / 2 - 0.2, w1 / 2 - 0.2, 0.1)], F.tone(tuple(c * 0.6 for c in rgb)), rng)


def mill_0(rng):
    """Run down: a leaning wreck, a sail on the ground, a cracked millstone."""
    before = names()
    for sx in (-1, 1):
        for sy in (-1, 1):
            H.limb([(sx * 3.6, sy * 3.6, 0), (sx * 3.4, sy * 3.4, 3), (sx * 3.3, sy * 3.3, 6.2)], 0.55, 0.5, rng, OLD_DARK, n=5, steps=3)
    boards(-3.4, -1.4, 0.2, 5.6, -3.5, OLD_DARK, rng, n=2)
    boards(1.6, 3.4, 0.4, 5.2, -3.5, OLD_DARK, rng, n=2)
    side_boards(3.5, -3.2, 3.0, 0.3, 5.4, OLD_DARK, rng, n=4)
    side_boards(-3.5, -1.0, 3.0, 0.3, 5.0, OLD_DARK, rng, n=2)
    box((8.2, 8.2, 0.6), (0, 0, 5.8), OLD_DARK, rng)
    mill_body(7.2, 6.0, 6.4, 12.4, rng, OLD, gap=0.24)
    F.loft("core", [F.zring(0, 0, 6.4, 2.6, 2.6, 0.1), F.zring(0, 0, 12.2, 2.2, 2.2, 0.1)], F.tone((58, 46, 38)), rng)
    gable(-3.0, 3.0, -3.2, 3.2, 12.2, 3.4, 1.0, rng, lambda a, b, c, d, rng: course(a, b, c, d, OLD_DARK, rng, 3, 6, skip=lambda r, q: (r * 3 + q * 5) % 7 == 0, jitter=0.4, ragged=0.4))
    wall([(-3.0, 12.0), (3.0, 12.0), (0, 15.2)], -3.3, 0.3, OLD, rng)
    H.ring(0.0, 1.1, (0, 0, 0), 1.0, OLD_DARK, rng, n=8).data.transform(Matrix.Translation((0, -3.6, 11.4)) @ Matrix.Rotation(math.radians(90), 4, "X"))
    for a, l, rag in ((38, 9.0, True), (142, 8.0, True), (222, 7.4, True), (322, 4.6, False)):
        d = V(math.cos(math.radians(a)), 0, math.sin(math.radians(a)))
        pipe([tuple(V(0, -4.4, 11.4)), tuple(V(0, -4.4, 11.4) + d * l)], [0.3, 0.2], OLD_DARK, rng, n=5)
        if rag:
            for j in range(3):
                q = V(0, -4.5, 11.4) + d * (l * (0.5 + 0.18 * j))
                S.shard(q, q - V(0.3 * j, 0, 2.6 - 0.5 * j), 1.3, 0.14, CANVAS_OLD, rng, at=0.15)
    lean(since(before), 6, "Y")
    pipe([(-9.4, -5.4, 0.4), (-2.6, -7.4, 0.5)], [0.28] * 2, OLD_DARK, rng, n=5)
    prism([(-8.8, -5.2), (-3.2, -6.8), (-3.6, -5.2), (-5.4, -4.8), (-6.2, -5.2), (-8.4, -4.0)], (0, 0, 0.2), 0.16, CANVAS_OLD, rng)
    before = names()
    H.ring(0.5, 2.2, (0, 0, 0), 0.9, STONE, rng, n=14, surface="rock")
    upright(before, (0, 0, 0))
    for ob in since(before):
        ob.data.transform(Matrix.Translation((5.6, -3.4, 2.1)) @ Matrix.Rotation(math.radians(24), 4, "Z") @ Matrix.Rotation(math.radians(-14), 4, "X"))


def mill_1(rng):
    """Humble: the rickety post mill."""
    for sx in (-1, 1):
        for sy in (-1, 1):
            box((1.0, 1.0, 6.6), (sx * 3.4, sy * 3.4, 0), WOOD_DARK, rng, tilt=(sy * 2, -sx * 2))
        pipe([(sx * 3.4, -3.4, 1.2), (sx * 3.4, 3.4, 5.6)], [0.3] * 2, WOOD_DARK, rng, n=5)
    boards(-3.2, -1.3, 0.2, 6.0, -3.6, OLD, rng, n=2)
    boards(1.3, 3.2, 0.2, 6.0, -3.6, OLD, rng, n=2)
    box((3.6, 0.4, 0.7), (0, -3.8, 4.6), WOOD_DARK, rng, tilt=(0, 3))
    pipe([(-1.2, -3.6, 0.4), (1.2, -3.6, 4.4)], [0.2] * 2, WOOD_DARK, rng, n=5)
    box((8.6, 8.6, 0.7), (0, 0, 6.2), WOOD_DARK, rng)
    mill_body(7.4, 6.4, 6.8, 14.0, rng, OLD)
    wall([(-3.3, 13.8), (3.3, 13.8), (0, 17.4)], -3.4, 0.4, OLD, rng)
    wall([(-3.3, 13.8), (3.3, 13.8), (0, 17.4)], 3.0, 0.4, OLD, rng)
    gable(-3.2, 3.2, -3.4, 3.4, 13.8, 3.8, 1.2, rng, lambda a, b, c, d, rng: course(a, b, c, d, WOOD_DARK, rng, 3, 6, jitter=0.3, ragged=0.3))
    box((2.4, 0.3, 2.6), (0, -3.75, 8.2), (60, 44, 36), rng, chance=0.0)
    box((3.2, 0.5, 0.4), (0, -3.9, 7.8), WOOD_DARK, rng)


def mill_2(rng):
    """Repaired: a boarded mill on a stone base, a coin box beside it."""
    masonry((9.4, 9.4, 6.4), (0, 0, 0), rng, STONE, 12, STONE_DARK)
    for sx in (-1, 1):
        for sy in (-1, 1):
            quoins(sx * 4.5, sy * 4.5, 0, 6.2, rng, 1.4)
    box((10.4, 10.4, 0.8), (0, 0, 6.2), STONE, rng, kind=S.PALE, bevel=0.08)
    door((-0.4, -4.8, 0), 3.0, 4.8, rng, WOOD)
    mill_body(8.4, 7.2, 7.0, 18.4, rng, WOOD)
    boards(-2.6, 2.6, 9.6, 13.6, -4.3, WOOD, rng, n=5)
    for z in (9.2, 13.6):
        box((6.0, 0.4, 0.5), (0, -4.4, z), WOOD_DARK, rng)
    for y in (-3.8, 3.4):
        wall([(-3.7, 18.2), (3.7, 18.2), (0, 22.4)], y, 0.4, WOOD, rng)
    gable(-3.6, 3.6, -3.8, 3.8, 18.2, 4.4, 1.3, rng, lambda a, b, c, d, rng: course(a, b, c, d, WOOD_DARK, rng, 4, 7))
    box((2.8, 2.4, 2.0), (6.8, -3.4, 0), WOOD, rng, bevel=0.08)
    box((3.0, 2.6, 0.5), (6.8, -3.4, 2.0), WOOD_DARK, rng, bevel=0.08)


def tower(r0, r1, h, rng):
    turn([(r0 + 0.4, 0), (r0 + 0.3, 1.2), (r0, 1.4)] + [(r0 + (r1 - r0) * t, 1.4 + (h - 1.4) * t) for t in (0.25, 0.5, 0.75, 1.0)], (0, 0, 0), (214, 204, 186), rng, n=22, kind=S.PALE)
    for i in range(26):
        z = 1.4 + (i * 0.618 % 1) * (h - 3)
        r = r0 + (r1 - r0) * z / h
        a = i * 137.5
        box((0.3, 1.7, 0.8), polar(r - 0.02, a, z), shade((188, 172, 148), rng, 0.8, 0.96), rng, a, kind=S.PALE, bevel=0.06)


def gallery(r0, r, z, rng, lamps=False):
    H.ring(r0 - 0.4, r, (0, 0, z), 0.5, WOOD, rng, n=28)
    for i in range(14):
        a = i * 360 / 14
        post(0.22, 2.0, polar(r - 0.4, a, z + 0.4), WOOD_DARK, rng, n=5)
        pipe([tuple(polar(r - 0.5, a, z)), tuple(polar(r0 + 0.1, a, z - 2.2))], [0.24] * 2, WOOD_DARK, rng, n=5)
    H.ring(r - 0.65, r - 0.15, (0, 0, z + 2.3), 0.35, WOOD, rng, n=28)
    for a in (205, 270, 335) if lamps else ():
        lantern(polar(r - 0.4, a, z + 2.6), rng, 1.0)


def mill_door(y, rng, w=3.0, h=5.0, z=0.0):
    stone_arch(0, y, w, h, rng, depth=0.9)
    pts = [(w / 2, 0)] + [(w / 2 * math.cos(math.radians(a)), h - w / 2 + w / 2 * math.sin(math.radians(a))) for a in range(0, 181, 30)] + [(-w / 2, 0)]
    wall([(x, zz + z) for x, zz in pts], y - 0.1, 0.4, WOOD, rng)


def mill_3(rng):
    """Proud: the stone tower mill with a thatched cap and a balcony."""
    tower(6.6, 4.6, 19.0, rng)
    mill_door(-6.8, rng)
    gallery(5.6, 8.6, 8.2, rng)
    q = -5.55
    wall([(-1.3, 8.6), (1.3, 8.6), (1.3, 11.4), (0.7, 12.3), (-0.7, 12.3), (-1.3, 11.4)], q - 0.3, 0.5, WOOD, rng)
    post(5.0, 2.6, (0, 0, 19.0), WOOD_DARK, rng, n=14)
    H.ring(4.4, 5.4, (0, 0, 18.8), 0.5, WOOD, rng, n=20)
    for i in range(12):
        a = i * 30
        f = frame((0, 0, 0), a + 90)
        w0, w1 = 6.2 * math.tan(math.pi / 12), 0.35
        thatch(f(-w0, -6.2, 21.0), f(w0, -6.2, 21.0), f(w1, -1.0, 26.2), f(-w1, -1.0, 26.2), rng, rows=3, cols=2)
    H.puff((0, 0, 26.2), (1.4, 1.4, 0.8), THATCH, rng)


def mill_4(rng):
    """A taller stone mill with a tiled cap, a lit balcony and a chest of coins."""
    tower(7.0, 4.8, 22.4, rng)
    mill_door(-7.2, rng)
    gallery(6.0, 9.2, 9.0, rng, True)
    wall([(-1.3, 9.4), (1.3, 9.4), (1.3, 12.2), (0.7, 13.1), (-0.7, 13.1), (-1.3, 12.2)], -6.3, 0.5, WOOD, rng)
    post(5.2, 3.2, (0, 0, 22.4), WOOD_DARK, rng, n=14)
    H.ring(4.6, 5.6, (0, 0, 22.2), 0.5, WOOD, rng, n=20)
    window((0, -5.2, 22.9), 1.2, 1.6, rng)
    for i in range(12):
        f = frame((0, 0, 0), i * 30 + 90)
        prof = [(6.2, 25.0), (4.2, 27.8), (2.0, 30.0), (0.4, 31.0)]
        for (r0, z0), (r1, z1) in zip(prof, prof[1:]):
            w0, w1 = r0 * math.tan(math.pi / 12), r1 * math.tan(math.pi / 12)
            course(f(-w0, -r0, z0), f(w0, -r0, z0), f(w1, -r1, z1), f(-w1, -r1, z1), TILE, rng, 2, 2, thick=0.28)
    flag((5.4, -7.4, 9.0), 2.2, 6.0, GOLD, rng, 36)
    flag((5.45, -7.55, 9.0), 1.9, 5.5, (220, 110, 50), rng, 36)
    flag((-5.4, -7.4, 9.0), 1.6, 5.0, (80, 140, 190), rng, -36)
    chest((6.4, -9.6, 0), 1.0, rng, 14)
    coins((6.0, -11.6, 0), 2.0, 9, rng)


def mill_5(rng):
    """A showpiece: the great windmill with a copper dome, banners, stone lions and a chute that pours coins."""
    tower(7.8, 5.6, 25.0, rng)
    for i in range(8):
        a = i * 45 + 22.5
        pipe([tuple(polar(8.1, a, 0)), tuple(polar(5.8, a, 25.0))], [0.55] * 2, WOOD_DARK, rng, n=5)
    for z, r in ((0.2, 8.4), (10.4, 7.4), (24.6, 6.2)):
        H.ring(r - 0.9, r + 0.1, (0, 0, z), 0.9, WOOD_DARK, rng, n=24)
    mill_door(-8.1, rng, 3.4, 5.6)
    for a0, a1 in ((150, 250), (290, 390)):
        ring = slab(6.4, 10.0, a0, a1, 0, 0.5, WOOD, rng, step=10)
        ring.data.transform(Matrix.Translation((0, 0, 10.8)))
        for i in range(7):
            a = a0 + i * (a1 - a0) / 6
            post(0.24, 2.0, polar(9.6, a, 11.2), WOOD_DARK, rng, n=5)
            pipe([tuple(polar(9.4, a, 10.8)), tuple(polar(6.9, a, 8.4))], [0.26] * 2, WOOD_DARK, rng, n=5)
        ring = slab(9.4, 9.9, a0, a1, 0, 0.35, WOOD, rng, step=10)
        ring.data.transform(Matrix.Translation((0, 0, 13.1)))
        for a in (a0, a1):
            lantern(polar(9.6, a, 13.4), rng, 1.2)
    for a in (208, 332):
        f = frame((0, 0, 0), a + 90)
        window(f(0, -6.75, 15.6), 1.4, 2.4, rng, yaw=a + 90, arch=True)
    for i, (a, c) in enumerate(((196, (220, 110, 50)), (232, (220, 110, 50)), (308, (220, 110, 50)), (344, (80, 140, 190)))):
        f = frame((0, 0, 0), a + 90)
        flag(f(0, -6.9, 24.4), 2.3, 11.0, GOLD, rng, a + 90)
        flag(f(0, -7.1, 24.4), 1.9, 10.4, c, rng, a + 90)
    post(6.4, 4.0, (0, 0, 25.4), (170, 92, 62), rng, n=20)
    H.ring(5.8, 6.9, (0, 0, 25.0), 0.8, BRASS, rng, n=24)
    turn([(6.6, 0), (6.6, 0.8), (6.2, 2.4), (5.2, 4.6), (3.6, 6.4), (1.6, 7.6), (0.7, 7.9)], (0, 0, 29.2), COPPER, rng, n=24)
    for i in range(8):
        pipe([tuple(polar(r + 0.1, i * 45, 29.2 + z)) for r, z in ((6.6, 0.8), (6.2, 2.4), (5.2, 4.6), (3.6, 6.4), (1.6, 7.6))], [0.28] * 5, BRASS, rng, n=5)
    turn([(1.1, 0), (0.7, 0.6), (0.9, 1.2), (0.3, 1.8), (0.0, 5.4)], (0, 0, 36.8), COPPER, rng, n=10)
    before = names()  # the chute
    turn([(2.0, 0), (2.4, 0.4), (2.1, 0.9), (1.8, 4.6), (1.0, 5.2)], (0, 0, 0), GOLD, rng, n=18)
    neon(k.cyl(1.8, 0.2, (0, 0, 0.25), n=16), (255, 196, 70), 1.4)
    for ob in since(before):
        ob.data.transform(Matrix.Translation((-4.2, -10.4, 7.4)) @ Matrix.Rotation(math.radians(-128), 4, "X"))
    for i in range(26):
        t = i / 25
        q = V(-4.2 + rng.uniform(-0.8, 0.8), -10.6 - 1.2 * t + rng.uniform(-0.4, 0.4), 6.8 - 4.2 * t)
        turn([(0.42, 0), (0.42, 0.16)], q, (255, 206, 70), rng, n=8)
    chest((-4.2, -12.2, 0), 1.35, rng, 0)
    coins((-4.2, -14.6, 0), 3.0, 16, rng)
    box((3.6, 3.0, 1.8), (9.6, -6.6, 0), WOOD, rng, bevel=0.1)
    turn([(1.7, 0), (1.7, 3.4)], (0, 0, 0), GOLD, rng, n=12).data.transform(Matrix.Translation((7.9, -6.6, 2.2)) @ Matrix.Rotation(math.radians(90), 4, "Y") @ Matrix.Scale(0.8, 4, (0, 1, 0)))
    for sx in (-1, 1):
        box((3.0, 3.6, 2.6), (sx * 4.4 if sx > 0 else -8.8, -9.6, 0), STONE, rng, kind=S.PALE, bevel=0.12)
        H.GAME = False
        obs = H.model("creature_lion_forge", (sx * 4.4 if sx > 0 else -8.8, -9.4, 2.6), 0, length=4.6, stone=(206, 198, 186), rng=rng)
        H.GAME = True
        for ob in obs:
            thin(ob, 900, rng)


def thin(ob, n, rng, rgb=(206, 198, 186)):
    """A carved copy of an animal, thinned to about `n` triangles."""
    mod = ob.modifiers.new("thin", "DECIMATE")
    mod.ratio = min(1.0, n / k._tris(ob))
    k._select([ob])
    bpy.ops.object.modifier_apply(modifier=mod.name)
    S.paint(ob, rgb, rng, kind=S.PALE, chance=0.1)


# The Trophy Lodge: levels 1, 3 and 5 -----------------------------------------------------------------------------------------


def cup(at, s, rng, rgb=GOLD):
    turn([(0.7 * s, 0), (0.6 * s, 0.25 * s), (0.2 * s, 0.6 * s), (0.2 * s, 1.0 * s), (0.75 * s, 1.5 * s), (0.95 * s, 2.5 * s), (0.82 * s, 2.5 * s), (0.5 * s, 1.5 * s)], at, rgb, rng, n=12)
    for sx in (-1, 1):
        pipe([tuple(Vector(at) + V(sx * 0.85 * s, 0, 2.2 * s)), tuple(Vector(at) + V(sx * 1.35 * s, 0, 2.0 * s)), tuple(Vector(at) + V(sx * 1.2 * s, 0, 1.4 * s)), tuple(Vector(at) + V(sx * 0.6 * s, 0, 1.3 * s))], [0.12 * s] * 4, rgb, rng, n=5)


SILVER, BRONZE = (206, 214, 224), (196, 130, 80)


def shield(at, s, rng, rgb=SILVER, rim=(150, 110, 70)):
    x, y, z = at
    pts = [(-1, 1), (1, 1), (1, 0.1), (0.7, -0.7), (0, -1.3), (-0.7, -0.7), (-1, 0.1)]
    wall([(x + a * s * 1.15, z + b * s * 1.12) for a, b in pts], y, 0.25, rim, rng)
    wall([(x + a * s * 0.9, z + b * s * 0.9) for a, b in pts], y - 0.12, 0.25, rgb, rng)


def lodge_1(rng):
    """Humble: the open shelf stand with a few cups and medals under thatch."""
    for x in (-5, 5):
        for y in (-2, 2):
            H.limb([(x, y, 0), (x + 0.1, y, 5), (x, y, 10)], 0.5, 0.42, rng, WOOD_DARK, n=7, steps=3)
    boards(-5, 5, 0.2, 9.6, 2.0, WOOD, rng, n=7)
    for sx in (-1, 1):
        side_boards(sx * 5.0, -1.8, 2.0, 0.2, 3.0, WOOD, rng, n=3)
    boards(-5, 5, 0.2, 2.8, -2.1, WOOD, rng, n=7)
    for z, y, d in ((2.8, 0, 4.4), (5.6, 0.8, 2.4)):
        box((10.0, d, 0.35), (0, y, z), WOOD_DARK, rng)
    for i, (x, z, s, c) in enumerate(((-3.2, 3.15, 1.0, GOLD), (0.2, 3.15, 0.8, SILVER), (3.2, 3.15, 0.9, BRONZE), (-1.6, 5.95, 0.7, BRONZE), (1.8, 5.95, 0.8, GOLD))):
        cup((x, -0.6 if z < 4 else 0.4, z), s, rng, c)
    for x, c in ((-4.2, GOLD), (-3.2, SILVER), (3.6, GOLD), (4.4, BRONZE)):
        box((0.3, 0.1, 1.2), (x, -2.1, 7.2), (70, 110, 190), rng)
        H.ring(0, 0.42, (0, 0, 0), 0.14, c, rng, n=10).data.transform(Matrix.Translation((x, -2.1, 6.8)) @ Matrix.Rotation(math.radians(90), 4, "X"))
    box((10.8, 0.6, 0.6), (0, -2.1, 8.6), WOOD_DARK, rng)
    thatch((-6.6, -4.4, 8.6), (6.6, -4.4, 8.6), (6.4, 0, 12.0), (-6.4, 0, 12.0), rng, rows=4, cols=8)
    thatch((6.6, 4.4, 8.6), (-6.6, 4.4, 8.6), (-6.4, 0, 12.0), (6.4, 0, 12.0), rng, rows=3, cols=8)
    pipe([(-7.0, 0, 12.4), (7.0, 0, 12.4)], [0.5] * 2, WOOD_DARK, rng, n=7)


def lodge_2(rng):
    """Proud: the log cabin lodge, its porch lined with trophies, shields and banners."""
    for x in (-11, -3.7, 3.7, 11):
        box((1.4, 1.4, 1.2), (x, -9.4, 0), WOOD_DARK, rng)
    box((26, 20, 0.6), (0, -0.6, 1.0), WOOD_DARK, rng)
    for i in range(18):
        box((1.4, 7.4, 0.2), (-12.2 + i * 1.44, -7.0, 1.6), shade(WOOD, rng, 0.92, 1.06), rng)
    log_walls(22, 12, 1.6, 6, rng, 0.72, y=3)
    box((21.6, 11.6, 8.4), (0, 3, 1.4), WOOD_DARK, rng)
    wall([(-11.4, 9.6), (11.4, 9.6), (0, 18.2)], -3.4, 0.5, WOOD_DARK, rng)
    for i in range(6):
        hw = 11.2 * (1 - (i + 0.5) / 6.2)
        pipe([(-hw, -3.7, 10.2 + i * 1.3), (hw, -3.7, 10.2 + i * 1.3)], [0.66] * 2, shade(LOG, rng, 0.9, 1.08), rng, n=7)
    wall([(-11.4, 9.6), (11.4, 9.6), (0, 18.2)], 9.0, 0.5, WOOD_DARK, rng)
    gable(-11, 11, -5.4, 9.4, 9.8, 8.6, 1.6, rng, lambda a, b, c, d, rng: course(a, b, c, d, (176, 122, 72), rng, 6, 10, jitter=0.3))
    pipe([(0, -7.4, 18.9), (0, 11.4, 18.9)], [0.6] * 2, WOOD_DARK, rng, n=7)
    chimney(6.4, 5, 10, 20.4, 2.4, rng)
    door((0, -3.5, 1.7), 3.6, 6.0, rng, (170, 96, 54))
    for x in (-6.6, 6.6):
        window((x, -3.6, 3.6), 2.8, 2.8, rng, lit=(150, 200, 255))
    box((1.8, 0.4, 2.4), (0, -4.2, 15.0), (60, 40, 32), rng, chance=0.0)
    shield((0, -4.6, 12.6), 1.3, rng)
    box((19, 1.2, 0.4), (0, -4.8, 10.0), WOOD_DARK, rng)
    for i, x in enumerate((-8.4, -6.4, -4.4, -2.6, 2.6, 4.4, 6.4, 8.4)):
        cup((x, -4.9, 10.4), 0.72, rng, (SILVER, GOLD, SILVER, GOLD)[i % 4])
    for x, c in ((-8.8, CREAM), (-4.6, (150, 170, 120)), (4.6, CREAM), (8.8, (150, 170, 120))):
        flag((x, -4.4, 9.6), 1.5, 2.8, c, rng)
    for sx in (-1, 1):
        rail((sx * 12.4, -10.4), (sx * 3.6, -10.4), 1.7, rng, WOOD_DARK, 2.0, 6, 0.3)
        rail((sx * 12.6, -10.4), (sx * 12.6, -3.4), 1.7, rng, WOOD_DARK, 2.0, 5, 0.3)
        for j, x in enumerate((5.4, 8.2, 11.0)):
            cup((sx * x, -9.2, 1.8), 1.1 - 0.1 * j, rng, (GOLD, SILVER, GOLD)[j])
        shield((sx * 4.8, -10.8, 2.6), 0.8, rng, (170, 180, 190))
        shield((sx * 9.6, -10.8, 2.6), 0.8, rng, (170, 180, 190))
    for i in range(2):
        box((6.4, 1.4, 0.6 + 0.6 * i), (0, -13.0 + i * 1.3, 0), WOOD, rng)


def lodge_3(rng):
    """A showpiece: the pillared stone hall with a giant golden cup on its roof."""
    for i, (w, d, h) in enumerate(((36, 24, 0.5), (34, 22, 0.5), (32, 20, 0.5))):
        box((w, d, h), (0, 0, i * 0.5), (206, 200, 186), rng, kind=S.PALE, bevel=0.06)
    box((24, 12, 11.0), (0, 2, 1.5), (190, 182, 166), rng, kind=S.PALE)
    box((4.6, 0.4, 7.4), (0, -4.2, 1.5), (92, 52, 40), rng)
    for x in (-14, -8.4, -2.8, 2.8, 8.4, 14):
        H.column((x, -8.2, 1.5), 11.4, 0.95, rng, MARBLE, MARBLE, n=10)
        H.column((x, 8.2, 1.5), 11.4, 0.95, rng, MARBLE, MARBLE, n=8) if abs(x) > 10 else None
    for x in (-14, 14):
        for y in (-2.8, 2.8):
            H.column((x, y, 1.5), 11.4, 0.95, rng, MARBLE, MARBLE, n=10)
    for w, d, h, z in ((31.4, 19.4, 1.0, 12.9), (30.6, 18.6, 2.0, 13.8), (33, 21, 0.8, 15.8), (26, 15, 1.2, 16.6), (18, 11, 1.2, 17.8), (10, 8, 1.2, 19.0)):
        box((w, d, h), (0, 0, z), MARBLE if z != 13.8 else (222, 214, 198), rng, kind=S.PALE, bevel=0.06)
    for i in range(15):
        x = -14 + i * 2
        if abs(x) > 3:
            H.ring(0.35, 0.7, (0, 0, 0), 0.2, (200, 190, 172), rng, n=10).data.transform(Matrix.Translation((x, -9.35, 14.8)) @ Matrix.Rotation(math.radians(90), 4, "X"))
    for i in range(22):  # the laurel
        a = -60 + i * 300 / 21 + 270 - 90 - 60
        q = V(2.5 * math.cos(math.radians(a)), -9.8, 14.8 + 2.5 * math.sin(math.radians(a)))
        S.shard(q, q + V(0.9 * math.cos(math.radians(a + 50)), -0.2, 0.9 * math.sin(math.radians(a + 50))), 0.6, 0.2, (86, 150, 70), rng)
    cup((0, -9.9, 13.4), 1.1, rng, SILVER)
    cup((0, 0, 20.0), 3.9, rng)
    for x in (-13.6, -4.8, 4.8, 13.6):
        box((2.2, 2.2, 1.6), (x, -13.2, 0), STONE, rng, kind=S.PALE, bevel=0.1)
        H.brazier((x, -13.2, 1.6), rng, h=0.9, s=0.9)
    for x in (-5.6, 5.6):
        cup((x, -5.4, 1.5), 1.5, rng, (GOLD, SILVER)[x > 0])


# The Titan's Den: levels 1, 3 and 5, the front of the hall in its hill (its mouth 35 wide, 21.5 tall; ValleyMap.DEN) ----------

HALF, TALL, DEEP = 17.5, 21.5, 32.0


def den_inside(rng, t):
    box((HALF * 2 - 1, DEEP - 1, 0.3), (0, DEEP / 2, 0.0), (140, 132, 126), rng, surface="rock", kind=S.COOL)
    post(9 + t, 0.4, (0, DEEP * 0.55, 0.3), HAY, rng, n=14, surface="fur")
    for i in range(14):
        H.puff(V(0, DEEP * 0.55, 0.5) + polar(8.6 + t, i * 360 / 14), (1.7, 1.2, 0.5), HAY, rng, rough=0.25)
    for x in (-HALF * 0.55, 0, HALF * 0.55):
        box((1.2, 1.0, 0.3), (x, DEEP - 1.1, 9.0), S.INK, rng)
        neon(k.cyl(0.7, 1.6, (x, DEEP - 1.5, 9.4), n=6), LIT)


def bone(a, b, r, rng):
    pipe([tuple(a), tuple(b)], [r, r], (236, 226, 200), rng, n=6)
    for q, o in ((Vector(a), Vector(a) - Vector(b)), (Vector(b), Vector(b) - Vector(a))):
        side = o.normalized().cross(V(0, 0.3, 1)).normalized()
        for s in (-1, 1):
            lump(q + side * s * r * 0.9, r * 1.35, (236, 226, 200), rng, surface=None)


def crags(n, rng, inner, rgb=(112, 108, 112), tall=1.0):
    """Boulders heaped round the mouth, from one foot over the top to the other."""
    for i in range(n):
        t = i / (n - 1)
        a = math.radians(180 * t)
        x, z = -math.cos(a) * (inner + 4.4), math.sin(a) * (TALL * 0.92 * tall) + 1.0
        s = rng.uniform(3.4, 5.0)
        H.boulder((x, 1.4 + rng.uniform(-1.2, 0.6), z), (s, s * 0.75, s * 1.0), shade(rgb, rng, 0.88, 1.1), rng, f=0.22)


def den_1(rng):
    """Humble: the rough dark cave mouth, bones and a bed of straw."""
    den_inside(rng, 0)
    crags(13, rng, HALF - 2.6)
    for x, s in ((-21.5, 4.4), (21.5, 4.6), (-18, 3.0), (18.5, 3.2)):
        H.boulder((x, -2.0, s * 0.5), (s, s * 0.8, s * 0.9), (104, 100, 106), rng, f=0.24)
    for a, b in (((-9, -5, 0.6), (-5.6, -6.4, 0.6)), ((-7.6, -7.4, 0.5), (-7.2, -4.0, 1.4)), ((8, -5.6, 0.5), (11.2, -4.6, 0.5)), ((9, -7, 0.5), (10.4, -4.0, 2.2)), ((-12, -3.0, 0.5), (-11.6, -3.4, 3.4))):
        bone(a, b, 0.42, rng)
    bone((-3, -0.6, 22.6), (0.6, -1.6, 23.4), 0.4, rng)
    bone((12, -2.4, 15), (14, -2.8, 12.6), 0.4, rng)
    H.puff((12.6, -7.0, 1.0), (1.3, 1.1, 1.0), (236, 226, 200), rng, rough=0.08)  # a skull
    for sx in (-1, 1):
        lump((12.6 + sx * 0.45, -8.0, 1.1), 0.28, S.INK, rng)
    box((1.2, 0.8, 0.6), (12.6, -7.8, 0), (226, 214, 186), rng)


def den_2(rng):
    """Proud: the carved stone gateway, torches, claw marks and a red banner."""
    den_inside(rng, 1)
    crags(11, rng, HALF + 1.4, tall=1.12)
    g = (146, 148, 156)
    for sx in (-1, 1):
        for i in range(5):
            box((6.0 - 0.3 * (i % 2), 5.0, 4.3), (sx * (HALF - 0.4), -0.6, i * 4.2), shade(g, rng, 0.92, 1.05), rng, kind=S.COOL, bevel=0.25, surface="rock")
        box((8.0, 6.0, 2.4), (sx * (HALF - 0.4), -0.6, 0), tuple(c * 0.9 for c in g), rng, kind=S.COOL, bevel=0.25, surface="rock")
        for j in range(3):
            pipe([(sx * (HALF - 1.8 + j * 1.2), -3.3, 12.0 + j * 0.4), (sx * (HALF - 2.6 + j * 1.2), -3.35, 7.4 + j * 0.4)], [0.08, 0.2], (64, 60, 66), rng, n=4)
        pipe([(sx * (HALF - 4.6), -3.2, 11.0), (sx * (HALF - 4.9), -5.0, 14.4)], [0.5, 0.6], WOOD_DARK, rng, n=6)
        H.ring(0.5, 0.95, (sx * (HALF - 4.85), -4.9, 13.8), 0.6, IRON, rng, n=10)
        H.fire((sx * (HALF - 4.9), -5.1, 14.4), 1.5, rng)
    box((HALF * 2 + 9, 6.0, 5.0), (0, -0.8, TALL - 1.4), g, rng, kind=S.COOL, bevel=0.3, surface="rock")
    box((HALF * 2 + 12, 7.0, 1.4), (0, -0.8, TALL + 3.4), tuple(c * 1.08 for c in g), rng, kind=S.COOL, bevel=0.2)
    for sx in (-1, 1):
        before = names()
        for r in (1.4, 0.7):
            slab(r - 0.3, r, 20, 330, 0, 0.35, (110, 112, 122), rng, step=30)
        upright(before, (sx * (HALF - 2), -3.8, TALL + 1.1))
    pipe([(-5.2, -4.2, TALL + 2.6), (5.2, -4.2, TALL + 2.6)], [0.3] * 2, WOOD_DARK, rng, n=6)
    wall([(-4.6, TALL + 2.4), (4.6, TALL + 2.4), (4.4, TALL - 5.4), (3.0, TALL - 4.2), (1.8, TALL - 6.4), (0.2, TALL - 4.8), (-1.6, TALL - 6.8), (-3.0, TALL - 4.6), (-4.5, TALL - 5.8)], -4.3, 0.2, (196, 56, 44), rng)
    H.paw((0, -4.4, TALL - 1.6), 1.9, rng, (232, 190, 90), upright_=True)


def den_3(rng):
    """A showpiece: the colossal carved lion's head, its open mouth the way in, braziers, chains and gems."""
    den_inside(rng, 2)
    g = (158, 154, 150)
    # the Lion's own head, carved large: its face above the lip is the gate's top, its mane the sides; below the lip is
    # the way in. Flattened against the hill
    H.GAME = False
    lip, big, deep = 5.05, 8.0, 2.6
    obs = H.model("creature_lion_forge", (0, 0, 0), 0, scale=1.0)
    H.GAME = True
    for ob in obs:
        bm = bmesh.new()
        bm.from_mesh(ob.data)
        for where, normal in (((0, -2.4, 0), (0, 1, 0)), ((0, 0, 2.85), (0, 0, -1))):  # no body, no legs
            geom = bm.verts[:] + bm.edges[:] + bm.faces[:]
            bmesh.ops.bisect_plane(bm, geom=geom, plane_co=where, plane_no=normal, clear_outer=True)
        for where, normal in (((0, 0, lip), (0, 0, 1)), ((1.5, 0, 0), (1, 0, 0)), ((-1.5, 0, 0), (1, 0, 0))):
            bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=where, plane_no=normal)
        gone = [f for f in bm.faces if f.calc_center_median().z < lip and abs(f.calc_center_median().x) < 1.5]
        bmesh.ops.delete(bm, geom=gone, context="FACES")
        for v in bm.verts:
            v.co = V(v.co.x * big, (v.co.y + 2.4) * deep + 2.2, (v.co.z - lip) * big + 17.0)
        bm.to_mesh(ob.data)
        bm.free()
        thin(ob, 6500, rng, g)
    box((25, 5.0, 2.0), (0, -4.6, 16.2), tuple(x * 0.62 for x in g), rng, kind=S.PALE, bevel=0.3)  # the roof of its mouth
    for sx in (-1, 1):
        neon(k.ico(1.0, loc=(sx * 6.7, -5.2, 25.4), scale=(1.5, 0.9, 0.75), subdiv=2), (255, 190, 70), 1.6)
        S.shard((sx * 8.2, -5.6, 17.4), (sx * 7.4, -5.8, 9.6), 2.6, 2.2, (240, 234, 214), rng, at=0.12)
        S.shard((sx * 4.0, -6.8, 17.0), (sx * 3.8, -6.8, 13.0), 1.7, 1.5, (240, 234, 214), rng, at=0.12)
        S.shard((sx * 10.4, -5.4, 0.8), (sx * 10.0, -5.0, 5.6), 2.0, 1.8, (240, 234, 214), rng, at=0.1)
    for i, (w, y) in enumerate(((24, -4.4), (27, -6.4), (30, -8.4))):
        box((w, 3.4, 1.0 - 0.3 * i), (0, y, 0), tuple(x * 1.04 for x in g), rng, kind=S.PALE, bevel=0.1)
    for sx in (-1, 1):
        x = sx * 23.4
        for i in range(4):
            box((6.4 - 0.4 * i, 6.4 - 0.4 * i, 4.4), (x, -5.0, i * 4.3), shade(g, rng, 0.9, 1.04), rng, kind=S.COOL, bevel=0.25, surface="rock")
        box((7.4, 7.4, 1.4), (x, -5.0, 17.0), tuple(c * 1.06 for c in g), rng, kind=S.PALE, bevel=0.2)
        H.brazier((x, -5.0, 18.4), rng, h=1.2, s=2.0)
        H.brazier((sx * 15.6, -9.6, 0), rng, h=3.2, s=1.4)
        for q, hh, w in (((0, -3.3, 10.4), 5.4, 1.9), ((-1.5, -3.2, 9.4), 3.4, 1.2), ((1.5, -3.2, 9.4), 3.4, 1.2)):
            S.gem((x + q[0], -5.0 + q[1], q[2]), (x + q[0] * 1.4, -5.2 + q[1], q[2] + hh), w, (80, 190, 255), 1.4, rng)
        a, b = V(x - sx * 3.0, -8.0, 14.6), V(x + sx * 3.0, -8.2, 5.0)
        for (p, q) in ((a, b), (V(x - sx * 3.2, -8.2, 4.0), V(sx * 16.0, -8.6, 2.6))):
            for i in range(9):
                c = p.lerp(q, i / 8) - V(0, 0, 1.4 * math.sin(math.pi * i / 8))
                turn([(0.3, 0), (0.55, 0.24), (0.55, 0.6), (0.3, 0.84)], c, (96, 98, 108), rng, n=6)


# Levels 0, 2 and 4 of the Lodge and the Den, from their sheets (Workboard `rt_lodge`, `rt_den`, 2 December) -----------


def web(at, r, a0, a1, rng, n=5):
    """A cobweb across a corner, facing -Y: spokes out of `at` from angle a0 to a1, and two threads across them."""
    x, y, z = at
    ends = [(x + r * math.cos(math.radians(a0 + (a1 - a0) * i / (n - 1))), y, z + r * math.sin(math.radians(a0 + (a1 - a0) * i / (n - 1)))) for i in range(n)]
    for e in ends:
        pipe([tuple(at), e], [0.05, 0.05], (236, 236, 240), rng, n=3)
    for f in (0.45, 0.8):
        pts = [(x + (e[0] - x) * f, y, z + (e[2] - z) * f) for e in ends]
        pipe(pts, [0.04] * len(pts), (236, 236, 240), rng, n=3)


def stained(at, w, h, rng):
    """A stained-glass window facing -Y: lit panes of colour in a dark frame, its foot at `at`."""
    x, y, z = at
    box((w + 0.6, 0.3, h + 0.6), (x, y + 0.15, z - 0.3), WOOD_DARK, rng)
    colours = ((210, 60, 60), (70, 120, 230), (245, 200, 80), (80, 180, 110))
    for i in range(2):
        for j in range(3):
            neon(k.box((w / 2 - 0.2, 0.12, h / 3 - 0.2), (x - w / 4 + i * w / 2, y - 0.05, z + (j + 0.5) * h / 3)), colours[(i + j) % 4], 1.2)


def lodge_0(rng):
    """Run down: a crooked plank on two old barrels, one dented cup and a frayed ribbon, a torn awning on a broken pole."""
    for x in (-4.2, 4.0):
        H.barrel((x, 0, 0), 1.2, 2.8, rng)
    box((11.6, 1.6, 0.36), (0, -0.2, 2.8), OLD, rng, tilt=(0, -3))
    box((3.0, 1.0, 0.3), (5.6, 0.3, 2.95), OLD_DARK, rng, yaw=12, tilt=(0, 8))  # a split end
    turn([(0.5, 0), (0.55, 0.9), (0.6, 1.2), (0.5, 1.2)], (-2.0, -0.2, 3.1), STEEL, rng, n=10)
    lump((-2.1, -0.7, 3.5), (0.3, 0.12, 0.25), (150, 150, 156), rng)  # the dent
    pipe([(-1.0, -0.9, 3.2), (-0.8, -1.0, 2.4), (-1.2, -1.0, 1.6)], [0.18, 0.16, 0.08], (196, 40, 44), rng, n=4)
    H.limb([(-6.2, 1.2, 0), (-6.0, 1.1, 5), (-5.6, 1.2, 9.4)], 0.32, 0.24, rng, OLD_DARK, n=6, steps=3)
    H.limb([(6.0, 1.2, 0), (6.2, 1.2, 3.6), (6.4, 1.2, 5.8)], 0.32, 0.26, rng, OLD_DARK, n=6, steps=3)  # snapped
    H.limb([(6.6, 0.6, 0.2), (8.4, -0.6, 0.6), (10.2, -1.8, 0.4)], 0.24, 0.2, rng, OLD_DARK, n=6, steps=3)  # its top
    pipe([(-5.7, 1.2, 9.0), (0.0, 1.2, 8.0), (6.3, 1.2, 5.6)], [0.07] * 3, (150, 130, 100), rng, n=4)
    wall([(-5.6, 8.9), (-2.0, 8.2), (0.4, 7.8), (2.2, 7.4), (1.6, 6.0), (0.6, 6.8), (-0.6, 5.4), (-1.8, 6.6), (-3.4, 5.8), (-4.6, 7.0), (-5.6, 6.6)], 1.1, 0.12, CANVAS_OLD, rng)
    web((-6.0, 1.0, 9.0), 2.4, -90, 0, rng)
    web((-4.2, -1.1, 0.2), 1.6, 0, 90, rng)
    web((4.0, -1.1, 2.7), 1.4, 180, 270, rng)
    for x in (-8.0, 2.6, 8.4):
        H.grass_tuft((x, -1.6, 0), rng, 6, 1.0, (170, 150, 90))


def lodge_hut(rng):
    """Level 2: a small log hut with a plank roof, a carved shield over its door, horns on the gable, cups by the step."""
    box((15.0, 12.4, 0.8), (0, 0.6, 0), STONE, rng, kind=S.COOL, bevel=0.1)
    log_walls(13, 9, 0.8, 5, rng, 0.7, y=1.0)
    box((12.6, 8.6, 7.0), (0, 1.0, 0.6), WOOD_DARK, rng)
    y = -4.3  # in front of the front logs
    door((0, y, 0.8), 3.0, 5.4, rng, (170, 96, 54))
    for x in (-4.4, 4.4):
        window((x, y, 3.0), 2.2, 2.2, rng)
    for wy in (-3.3, 5.4):
        wall([(-7.0, 7.6), (7.0, 7.6), (0, 12.6)], wy, 0.4, WOOD_DARK, rng)
    gable(-6.9, 6.9, -3.6, 5.6, 7.8, 5.0, 1.6, rng, lambda a, b, c, d, rng: course(a, b, c, d, (176, 122, 72), rng, 5, 8, jitter=0.3))
    pipe([(0, -5.6, 13.2), (0, 7.6, 13.2)], [0.45] * 2, WOOD_DARK, rng, n=7)
    for sx in (-1, 1):
        pipe([(sx * 0.4, -5.6, 12.6), (sx * 2.0, -6.4, 14.6)], [0.3, 0.2], WOOD, rng, n=5)  # the crossed gable ends
    shield((0, y - 0.3, 8.8), 1.1, rng)
    head((0, -5.4, 11.2), 0.9, rng, (236, 226, 200))
    for i in range(2):
        box((5.0, 1.2, 0.5 + 0.5 * i), (0, -5.4 + i * 1.0, 0), WOOD, rng)
    for sx in (-1, 1):
        box((3.6, 1.6, 0.3), (sx * 4.4, -4.8, 1.6), WOOD, rng)
        for sx2 in (-1, 1):
            box((0.3, 1.2, 1.6), (sx * 4.4 + sx2 * 1.6, -4.8, 0), WOOD_DARK, rng)
        for j, x in enumerate((3.4, 4.5, 5.6)):
            cup((sx * x, -4.8, 1.9), 0.55, rng, (BRONZE, SILVER, BRONZE)[j])


def lodge_hall(rng):
    """Level 4: a great timber and stone hall, its porch on carved pillars, stained glass, a dragon's tooth on a plinth,
    gold cups and crimson banners."""
    box((28, 21, 1.2), (0, 0, 0), STONE, rng, kind=S.COOL, bevel=0.15)
    masonry((24, 14, 5.0), (0, 2.4, 1.2), rng)
    box((23.6, 13.6, 6.0), (0, 2.4, 6.2), WALL, rng, kind=S.PALE)
    for x in range(-11, 12, 2):  # the timber frame above the stone
        box((0.5, 0.3, 6.0), (x, -4.65, 6.2), WOOD_DARK, rng)
    box((24.4, 0.5, 0.6), (0, -4.7, 6.0), WOOD_DARK, rng)
    gable(-12, 12, -4.6, 9.4, 12.2, 7.0, 1.6, rng, tiles(rows=7, cols=11))
    wall([(-12, 12.2), (12, 12.2), (0, 19.2)], -4.9, 0.4, WOOD_DARK, rng)
    for x in (-5.4, 5.4):
        for y in (-9.6, -5.4):
            post(0.9, 9.6, (x, y, 1.2), WOOD, rng, n=8)
            for z in (0.6, 4.2, 8.4):
                post(1.08, 0.5, (x, y, 1.2 + z), WOOD_DARK, rng, n=8)
    gable(-6.4, 6.4, -10.6, -4.6, 10.8, 4.4, 1.0, rng, tiles(rows=4, cols=6))
    wall([(-6.4, 10.8), (6.4, 10.8), (0, 15.2)], -10.7, 0.3, WOOD_DARK, rng)
    shield((0, -11.0, 12.4), 1.0, rng, GOLD)
    door((0, -4.9, 1.2), 4.0, 6.6, rng, (150, 80, 46))
    for x in (-8.6, 8.6):
        stained((x, -4.9, 3.2), 3.0, 5.6, rng)
    stained((0, -5.1, 13.2), 2.6, 3.4, rng)
    box((22, 1.0, 0.4), (0, -5.3, 10.6), WOOD_DARK, rng)
    for i, x in enumerate((-10, -8.2, -6.4, 6.4, 8.2, 10)):
        cup((x, -5.3, 11.0), 0.7, rng, (GOLD, SILVER)[i % 2])
    for x in (-3.0, 3.0):
        H.banner((x, -10.0, 9.8), 1.8, 5.4, CRIMSON, rng, emblem="paw")
    box((2.6, 2.6, 1.6), (9.8, -9.4, 1.2), STONE, rng, kind=S.PALE, bevel=0.15)  # the dragon's tooth
    S.shard((9.8, -9.4, 2.8), (10.4, -9.2, 7.4), 1.6, 1.4, (240, 232, 210), rng)
    for i in range(3):
        box((8.0 - i * 0.6, 1.4, 0.4 + 0.4 * i), (0, -13.4 + i * 1.2, 0), STONE, rng, kind=S.COOL)


def lodge_5(rng):
    """A showpiece: the pillared stone hall with a giant golden cup on its roof and long crimson banners."""
    lodge_3(rng)
    for x in (-5.6, 5.6):
        H.banner((x, -9.4, 12.6), 2.2, 7.0, CRIMSON, rng, emblem="sun")


def den_0(rng):
    """Run down: the cave mouth half buried in fallen boulders, dead weeds, cobwebs and one old bone."""
    box((HALF * 2 - 1, 4.0, TALL - 2), (0, 1.6, 0), (52, 48, 54), rng, kind=S.COOL)  # the dark behind the rubble
    crags(13, rng, HALF - 2.6, (98, 94, 98))
    for x, z, s in ((-10, 0, 6.4), (-3, 0, 7.0), (5, 0, 6.6), (11.6, 0, 5.8), (-7, 5.4, 5.2), (1.4, 6.6, 5.6), (8.4, 5.0, 4.8), (-2.4, 11.0, 4.4), (4.4, 11.4, 3.6)):
        H.boulder((x, -1.6 + rng.uniform(-0.6, 0.6), z + s * 0.4), (s, s * 0.8, s * 0.85), shade((112, 106, 108), rng, 0.85, 1.08), rng, f=0.24)
    for x, s in ((-16, 3.2), (15, 3.6), (-12.4, 2.4), (13.0, 2.0), (0, 1.8)):
        H.boulder((x, -6.0 + rng.uniform(-1, 1), s * 0.3), (s, s * 0.8, s * 0.6), (118, 112, 112), rng, f=0.28)
    web((-7.0, -4.4, 14.0), 3.0, -60, 40, rng)
    web((9.0, -4.0, 12.0), 2.4, 150, 240, rng)
    bone((6.2, -7.4, 0.4), (8.8, -8.0, 0.5), 0.36, rng)
    for x in (-13, -6, 3, 9, 15):
        H.grass_tuft((x, -7.0, 0), rng, 6, 1.4, (150, 128, 84))


def den_logs(rng):
    """Level 2: the cleared cave behind a gate frame of thick logs, one torch, a hide curtain drawn aside."""
    den_inside(rng, 0.5)
    crags(13, rng, HALF - 1.0)
    w, h = HALF - 3.0, TALL - 3.6
    for sx in (-1, 1):
        H.limb([(sx * w, -1.6, 0), (sx * (w - 0.2), -1.6, h * 0.5), (sx * w, -1.6, h + 0.8)], 1.1, 0.95, rng, LOG, n=8, steps=3)
    H.limb([(-w - 2.4, -1.8, h + 0.4), (0, -1.9, h + 0.9), (w + 2.4, -1.8, h + 0.4)], 1.2, 1.1, rng, LOG, n=8, steps=3)
    pipe([(-w + 1, -2.4, h - 0.6), (w - 1, -2.4, h - 0.6)], [0.16] * 2, IRON, rng, n=5)  # the curtain's rod
    wall([(-w + 1.0, h - 0.8), (-w + 5.6, h - 0.8), (-w + 4.0, h * 0.55), (-w + 4.6, 0.2), (-w + 1.0, 0.2)], -2.3, 0.25, (150, 104, 70), rng)
    pipe([(-w + 4.2, -2.6, h * 0.5), (-w + 1.0, -2.6, h * 0.55)], [0.1] * 2, (196, 160, 110), rng, n=4)  # its tie
    x = w + 1.6
    pipe([(x, -2.4, 9.0), (x + 0.3, -3.6, 12.0)], [0.3, 0.36], WOOD_DARK, rng, n=6)
    H.ring(0.36, 0.7, (x + 0.3, -3.6, 11.6), 0.5, IRON, rng, n=10)
    H.fire((x + 0.3, -3.7, 12.0), 1.2, rng)
    bone((-11, -5.0, 0.4), (-8.4, -5.6, 0.4), 0.36, rng)


def den_tusks(rng):
    """Level 4: a bigger carved gate between two great tusks, stone steps, braziers, chains, glowing runes and a crown of
    sharp rocks."""
    den_inside(rng, 1.5)
    crags(11, rng, HALF + 3.0, tall=1.18)
    g, rune = (150, 154, 164), (90, 200, 255)
    for sx in (-1, 1):
        for i in range(5):
            box((7.0 - 0.3 * (i % 2), 6.0, 4.4), (sx * (HALF + 0.2), -1.0, i * 4.4), shade(g, rng, 0.92, 1.05), rng, kind=S.COOL, bevel=0.25, surface="rock")
        for j in range(3):
            neon(k.box((1.6, 0.2, 1.6), (sx * (HALF + 0.2), -4.1, 5.0 + j * 4.6)), rune, 1.6)
        pipe([(sx * (HALF + 3.6), -4.0, 1.0), (sx * (HALF + 8.0), -7.4, 6.0), (sx * (HALF + 8.4), -8.6, 13.0), (sx * (HALF + 5.6), -8.0, 18.0)], [1.9, 1.6, 1.0, 0.2], (240, 232, 210), rng, n=10)
        box((3.2, 3.2, 1.4), (sx * 15.0, -8.6, 0), STONE, rng, kind=S.COOL, bevel=0.15)
        H.brazier((sx * 15.0, -8.6, 1.4), rng, h=2.6, s=1.2)
        H.brazier((sx * (HALF + 0.2), -1.0, 22.0), rng, h=1.0, s=1.4)
        a, b = V(sx * (HALF - 2.6), -4.6, 18.6), V(sx * 4.0, -4.6, TALL + 1.0)
        for i in range(8):  # chains to the keystone
            c = a.lerp(b, i / 7) - V(0, 0, 1.2 * math.sin(math.pi * i / 7))
            turn([(0.25, 0), (0.45, 0.2), (0.45, 0.5), (0.25, 0.7)], c, (96, 98, 108), rng, n=6)
    box((HALF * 2 + 11, 7.0, 5.0), (0, -1.0, TALL - 1.0), g, rng, kind=S.COOL, bevel=0.3, surface="rock")
    neon(k.box((7.0, 0.2, 1.6), (0, -4.6, TALL + 1.4)), rune, 1.6)
    for i in range(9):  # the crown of sharp rocks
        x = -HALF - 2 + i * (HALF * 2 + 4) / 8
        top = rng.uniform(5.0, 9.0) * (1.2 - abs(x) / (HALF * 2.4))
        S.shard((x, -0.8, TALL + 3.8), (x * 1.05, -1.0, TALL + 3.8 + top), 3.0, 2.4, shade(g, rng, 0.85, 1.05), rng, kind=S.COOL)
    for i, (w, y) in enumerate(((22, -5.2), (24, -7.0), (26, -8.8))):
        box((w, 2.0, 1.0 - 0.3 * i), (0, y, 0), shade(g, rng, 0.95, 1.05), rng, kind=S.COOL, bevel=0.1)


# name: the makers, one a look
MAKERS = {
    "house": (house_0, house_1, house_2, house_3, house_4),
    "barn": (barn_0, barn_1, barn_2, barn_3, barn_4, barn_5),
    "hatchery": (hatchery_0, hatchery_1, hatchery_2, hatchery_3, hatchery_4, hatchery_5),
    "cellar": (cellar_0, cellar_1, cellar_2, cellar_3, cellar_4, cellar_5),
    "brooder": (brooder_0, brooder_1, brooder_2, brooder_3, brooder_4, brooder_5),
    "windmill": (mill_0, mill_1, mill_2, mill_3, mill_4, mill_5),
    "lodge": (lodge_0, lodge_1, lodge_hut, lodge_2, lodge_hall, lodge_5),
    "den": (den_0, den_1, den_logs, den_2, den_tusks, den_3),
}

SCENES = []  # nothing for stage.py: assets/homestead.py builds these
