"""Concepts for everything in the hub (decision 0139): one maker a thing, a second version where there is a real
choice. Built round the origin, the front to -Y, 1 unit = 1 stud, at the size the game's placeholder has.
Rendered by tools/blender/stations/hub_cards.py."""

import importlib.util
import math
import os
import random

import bmesh
import bpy
import stage as S
from mathutils import Matrix, Vector

_spec = importlib.util.spec_from_file_location("hub_kit", os.path.join(os.path.dirname(os.path.abspath(__file__)), "_hub_kit.py"))
H = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(H)
from stage import F, box, bunting, flag, flowers, k, lump, neon, pipe, polar, post, prism, slab, turn, words  # noqa: E402

V, frame, placed, names, since, upright = H.V, H.frame, H.placed, H.names, H.since, H.upright
GOLD, MARBLE, IRON = H.GOLD, S.MARBLE, H.IRON


# The Wave Portal (ring radius 14, the standing portal 17 behind it) ---------------------------------------------


def swirl(at, r, rng, arms=6):
    """The portal's surface, upright, facing -Y: violet rings with paler arms winding in."""
    before = names()
    for i, (f, rgb, e) in enumerate(((1.0, (58, 26, 150), 1.2), (0.82, (84, 40, 206), 1.7), (0.62, H.VIOLET, 2.2), (0.4, (150, 100, 255), 3.0), (0.18, (214, 190, 255), 5.0))):
        neon(k.cyl(r * f, 0.12, (0, 0, 0.06 + i * 0.1), n=40), rgb, e)
    for arm in range(arms):
        pts, rad = [], []
        for i in range(16):
            t = i / 15
            q = polar(r * (0.97 - 0.8 * t), arm * 360 / arms + t * 210, 0.5)
            pts.append(tuple(q))
            rad.append(0.05 + 0.42 * math.sin(math.pi * t) * (1 - 0.4 * t))
        neon(k.tube(pts, rad, n=6), (178, 136, 255), 3.0)
    upright(before, at)


def dais(rng, rgb=(118, 110, 130), dark=(84, 78, 98)):
    """The ring players stand in: three rounds of steps, a band of violet runes, a paw in the middle."""
    for r, z, h in ((18.5, 0.0, 0.45), (16.6, 0.45, 0.45)):
        H.paving(r - 4, r, z, h, rng, (rgb, dark, (132, 124, 144)), surface="rock")
        post(r - 3.6, h, (0, 0, z), dark, rng, n=48)
    post(14.6, 0.35, (0, 0, 0.9), dark, rng, n=56)
    H.paving(3.4, 11.7, 1.28, 0.12, rng, (rgb, (134, 126, 148), (106, 98, 120)))
    neon(k.cyl(14.0, 0.1, (0, 0, 1.26), n=64), H.VIOLET, 1.8)
    slab(12.0, 13.4, 0, 359.9, 1.28, 0.1, (70, 64, 84), rng, step=5)
    for i in range(24):  # runes: little strokes of light round the ring
        p = frame(polar(12.7, i * 15, 1.38), i * 15 - 90)
        for x, y, w, d in ((-0.35, 0, 0.14, 0.9), (0.35, 0, 0.14, 0.9), (0, (-0.35, 0.0, 0.35)[i % 3], 0.7, 0.14)):
            q = p(x, y, 0)
            neon(k.box((w, d, 0.08), tuple(q + V(0, 0, 0.04)), (0, 0, i * 15 - 90)), H.VIOLET_PALE, 3.0)
    post(3.4, 0.14, (0, 0, 1.2), (70, 64, 84), rng, n=32)
    H.paw((0, -0.1, 1.34), 2.8, rng, H.VIOLET_PALE, glow=3.0, h=0.1)


def crystals(at, rng, s=1.0, n=7, rgb=(150, 90, 255)):
    at = Vector(at)
    for i in range(n):
        a = i * 2.4
        lean = 0.15 + 0.55 * i / n
        h = s * (5.2 - 3.6 * i / n) * rng.uniform(0.85, 1.1)
        b = at + V(math.cos(a) * s * 0.5 * i / n, math.sin(a) * s * 0.5 * i / n, -0.2)
        S.gem(b, b + V(math.cos(a) * h * lean, math.sin(a) * h * lean, h), s * (1.3 - 0.6 * i / n), rgb if i % 2 else (112, 64, 230), 1.1, rng)


def portal_a(rng):
    """Tusk Gate."""
    dais(rng)
    z0, y = 13.2, 17.5
    for sx in (-1, 1):  # two great tusks rise out of rock sockets and nearly meet
        H.boulder((sx * 11.5, y + 0.6, 1.0), (4.4, 3.8, 3.0), (104, 96, 118), rng)
        H.boulder((sx * 14.6, y + 1.6, 0.4), (3.0, 2.8, 2.0), (92, 84, 106), rng)
        turn([(3.0, 0), (3.2, 0.5), (3.0, 1.6), (2.7, 2.0)], (sx * 11.2, y, 2.6), IRON, rng, n=16)
        for i in range(8):
            lump(Vector((sx * 11.2, y, 3.6)) + polar(3.1, i * 45), 0.32, GOLD, rng)
        H.tusk((sx * 11.2, y, 2.8), (sx * 1.4, y - 2.0, 31.0), (sx * 11.5, 0, 4.0), 2.5, rng, bands=(0.12, 0.34, 0.56))
        crystals((sx * 15.6, y - 2.4, 0), rng, 1.5)
        crystals((sx * 8.2, y - 2.6, 1.0), rng, 0.7, n=5)
        H.brazier((sx * 12.8, 5.6, 0.8), rng, h=5.2, s=1.2, hot=(230, 200, 255), mid=(150, 90, 255), low=(96, 40, 220))
        post(0.42, 18, (sx * 20.5, y - 3, 0), S.WOOD_DARK, rng, n=8)
        for dx in (-0.8, 0, 0.8):
            S.shard((sx * 20.5 + dx, y - 3, 17.6), (sx * 20.5 + dx, y - 3, 20.6 + (0.8 if dx == 0 else 0)), 0.5, 0.2, GOLD, rng)
        H.banner((sx * 20.5, y - 3.5, 16.6), 4.2, 10.5, (84, 44, 150), rng, emblem="trident")
    swirl((0, y + 0.4, z0), 9.4, rng)
    for i in range(26):  # the frame of rough stones behind the glow
        a = i * 360 / 26
        H.boulder((math.cos(math.radians(a)) * 10.3, y + 1.0, z0 + math.sin(math.radians(a)) * 10.3), (1.5, 1.5, 1.3), (96, 88, 110), rng, f=0.8)
    for i in range(9):  # stones the portal has lifted
        a = 20 + i * 17.5
        q = V(math.cos(math.radians(a)) * 14.2, y + rng.uniform(-2, 2), z0 + 2 + math.sin(math.radians(a)) * 14.5)
        S.shard(q - V(0, 0, 0.9), q + V(0.2, 0, 0.9), 0.9, 0.8, (110, 102, 124), rng)
    H.model("foe_knight_forge", (21, 9, 0), -30, height=8)
    H.player((-3.4, -3, 1.36), 170)
    H.player((2.6, -1, 1.36), 190, shirt=(90, 176, 90))


def portal_b(rng):
    """Moon Gate."""
    dais(rng, (186, 178, 190), (140, 132, 150))
    z0, y = 13.8, 17.5
    before = names()  # a ring of carved blocks, a glowing rune on every second
    for i in range(20):
        slab(9.6, 12.8, i * 18 + 0.5, i * 18 + 17.5, -1.4, 2.8, (206, 198, 206) if i % 2 else (176, 166, 186), rng, kind=S.PALE, surface="rock", chance=0.1, step=3)
        slab(9.3, 10.0, i * 18, i * 18 + 18, -1.7, 3.4, GOLD, rng, step=3, chance=0.05)
        q = frame(polar(11.4, i * 18 + 9, 1.42), i * 18 + 9)
        if i % 2:
            neon(k.box((1.0, 0.2, 0.1), tuple(q(0, -0.5)), (0, 0, i * 18 + 9)), H.VIOLET_PALE, 3.0)
            neon(k.box((1.0, 0.2, 0.1), tuple(q(0, 0.5)), (0, 0, i * 18 + 9)), H.VIOLET_PALE, 3.0)
            neon(k.box((0.2, 1.2, 0.1), tuple(q(0, 0)), (0, 0, i * 18 + 9)), H.VIOLET_PALE, 3.0)
        else:
            lump(q(0, 0), (0.5, 0.5, 0.25), GOLD, rng)
    upright(before, (0, y, z0))
    swirl((0, y + 0.2, z0), 9.4, rng, arms=8)
    H.crescent((0, y, z0 + 17.2), 4.6, rng, thick=1.0)
    S.gem((0, y, z0 + 16.4), (0, y, z0 + 20.6), 2.0, (196, 160, 255), 2.2, rng)
    for sx in (-1, 1):
        box((6.0, 6.0, 1.2), (sx * 11.0, y, 0.9), (150, 142, 160), rng, bevel=0.1, surface="rock", kind=S.PALE)
        box((5.0, 5.0, 2.0), (sx * 11.0, y, 2.1), (190, 182, 194), rng, bevel=0.1, surface="rock", kind=S.PALE)
        turn([(4.6, 0), (4.6, 0.6), (4.0, 1.0), (3.6, 4.0), (4.2, 4.5), (4.4, 5.2)], (sx * 18.5, 11, 0), (170, 162, 180), rng, n=8, surface="rock", kind=S.PALE)
        for a in range(0, 360, 45):
            neon(k.box((0.5, 0.12, 1.2), tuple(V(sx * 18.5, 11, 2.5) + polar(3.72, a + 22.5)), (0, 0, a + 112.5)), H.VIOLET_PALE, 2.2)
        H.model("creature_lion_forge", (sx * 18.5, 11, 5.2), -sx * 14, length=12.5, stone=(206, 198, 206), rng=rng)
        H.column((sx * 24, y + 2, 0), 22, 1.4, rng, (196, 188, 200))
        H.crescent((sx * 24, y + 2, 25.4), 1.9, rng, thick=0.5)
        H.banner((sx * 24, y + 0.2, 18.4), 3.6, 10.0, (54, 44, 130), rng, emblem="moon")
        crystals((sx * 13.6, y - 3.2, 0.9), rng, 0.8, n=6, rgb=(190, 150, 255))
        S.pipe([(sx * 24, y + 1, 19), (sx * 18, y, 17.6), (sx * 11.6, y, 19)], [0.2] * 3, IRON, rng)
    H.player((-3.4, -3, 1.36), 170)
    H.player((2.6, -1, 1.36), 190, shirt=(90, 176, 90))


# The Great Watering Hole (the pond is 25 by 19; here the whole round to the ring path at 22) -------------------


def shore(rx, ry, rng, n=48, wob=0.06, at=(0.0, 0.0)):
    ph = rng.uniform(0, 6)
    return [(at[0] + rx * (1 + wob * math.sin(3 * a + ph) + wob * 0.6 * math.sin(5 * a)) * math.cos(a), at[1] + ry * (1 + wob * math.sin(3 * a + ph) + wob * 0.6 * math.sin(5 * a)) * math.sin(a)) for a in (math.tau * i / n for i in range(n))]


def lily(at, r, rng, bloom=True):
    slab(0.0, r, 20, 340, 0, 0.07, (78, 156, 84), rng, centre=(at[0], at[1]), step=24)
    if bloom:
        for ring, (n, f, h) in enumerate(((7, 0.62, 0.5), (5, 0.36, 0.75))):
            for i in range(n):
                b = Vector(at) + V(0, 0, 0.1)
                S.shard(b, b + polar(r * f, i * 360 / n + ring * 20, h * r), r * 0.36, r * 0.14, (255, 158, 196) if ring else (255, 196, 214), rng)
        lump(Vector(at) + V(0, 0, 0.35 * r), 0.2 * r, (255, 222, 90), rng)


def lily_at(x, y, z, r, rng, bloom=True):
    before = names()
    lily((0, 0, 0), r, rng, bloom)
    for ob in since(before):
        ob.data.transform(Matrix.Translation((x, y, z)) @ Matrix.Rotation(rng.uniform(0, 6), 4, "Z"))


def reeds(x, y, rng, n=8, z=0.2):
    for _ in range(n):
        a, r = rng.uniform(0, 6.28), rng.uniform(0, 0.9)
        h = rng.uniform(2.2, 4.0)
        b = V(x + r * math.cos(a), y + r * math.sin(a), z)
        t = b + V(rng.uniform(-0.3, 0.3), rng.uniform(-0.3, 0.3), h)
        pipe([tuple(b), tuple(t)], [0.08, 0.05], (98, 150, 72), rng, n=4)
        pipe([tuple(t - V(0, 0, 0.1)), tuple(t + V(0, 0, 0.8))], [0.17, 0.15], (124, 84, 50), rng, n=6)
    H.grass_tuft((x, y, z), rng, 8, 1.8)


def ring_path(rng):
    H.paving(22, 30, 0.02, 0.2, rng, ((218, 198, 160), (204, 182, 144), (226, 208, 174)))
    for i in range(64):
        a = i * 360 / 64
        slab(21.4, 22, a + 0.3, a + 5.3, 0, 0.36, (170, 150, 120), rng, surface="rock", kind=S.PALE)
        slab(30, 30.6, a + 0.3, a + 5.3, 0, 0.36, (170, 150, 120), rng, surface="rock", kind=S.PALE)


def acacia(at, rng, s=1.0, leaf=(118, 164, 62)):
    x, y, z = at
    H.trunk([(x, y, z - 0.3, 1.5 * s, 0.22), (x + 0.2 * s, y, z + 0.8 * s, 0.9 * s, 0.12), (x + 0.6 * s, y - 0.2 * s, z + 4 * s, 0.62 * s, 0.06), (x + 0.9 * s, y - 0.3 * s, z + 5 * s, 0.5 * s, 0.04)], rng, H.BARK_DARK, n=16, flutes=5)
    top = V(x + 0.9 * s, y - 0.3 * s, z + 4.8 * s)
    for a, r, h, w in ((20, 5.0, 4.6, 4.2), (110, 4.2, 5.4, 3.8), (200, 5.4, 4.9, 4.4), (290, 4.4, 4.4, 3.6), (60, 1.0, 5.9, 4.4)):
        e = top + polar(r * s, a, h * s)
        H.limb([top, top + polar(r * 0.5 * s, a, h * 0.55 * s), e], 0.42 * s, 0.14 * s, rng, H.BARK_DARK, n=7)
        for j in range(7):
            q = e + polar(w * 0.6 * s * math.sqrt(j / 7), j * 137.5, rng.uniform(-0.1, 0.35) * s)
            H.puff(q, (1.75 * s, 1.75 * s, 0.62 * s), tuple(c * rng.uniform(0.9, 1.15) for c in leaf), rng)


def hole_a(rng):
    """Cascade."""
    if not H.GAME:
        ring_path(rng)
    sand = shore(15.6, 12.6, rng, at=(0, 2))
    prism(sand, (0, 0, 0), 0.22, (232, 210, 160), rng, kind=S.PALE)
    pond = shore(13.2, 10.2, rng, at=(0, 2))
    H.water(pond, 0.42, rng)
    for i in range(26):
        x, y = pond[(i * 48 // 26) % 48]
        if y < -6.4 and abs(x) < 5 or y > 9 and abs(x) < 7:
            continue
        s = rng.uniform(0.7, 1.5)
        H.boulder((x * 1.06, 2 + (y - 2) * 1.06, 0.2), (s, s * 0.9, s * 0.7), (186, 168, 140), rng, f=0.8)
    # the fall: a heap of rocks on the north bank, water over the lip
    for x, y, z, a, b, c in ((0, 14.5, 1.2, 6.4, 3.6, 4.6), (-5.6, 14.6, 0.6, 3.8, 3.2, 3.4), (5.8, 14.2, 0.8, 4.0, 3.2, 3.8), (-2.6, 15.0, 5.0, 3.2, 2.6, 2.8), (3.0, 15.2, 5.4, 3.0, 2.6, 2.6), (0, 16.2, 7.0, 3.6, 2.4, 2.4), (-8.4, 12.6, 0.2, 2.0, 1.8, 1.8), (8.8, 12.2, 0.2, 2.2, 1.8, 1.6)):
        H.boulder((x, y, z), (a, b, c), (190, 164, 128), rng, f=0.3)
    fall = [(0.0, 14.6, 8.4), (0, 12.9, 8.1), (0, 11.6, 6.6), (0, 10.9, 3.6), (0, 10.5, 0.4)]
    for i in range(7):
        x = -2.2 + i * 0.74
        pipe([(x * (0.7 + 0.1 * j), y, z + 0.1 * math.sin(i * 2)) for j, (_, y, z) in enumerate(fall)], [0.34, 0.4, 0.4, 0.38, 0.46], ((176, 226, 246), (120, 196, 232), (206, 240, 252))[i % 3], rng, n=6, kind=S.PALE)
    for i in range(16):
        q = V(rng.uniform(-3.2, 3.2), 10.1 + rng.uniform(-0.9, 0.5), 0.45)
        H.puff(q, (0.5, 0.5, 0.36), (236, 248, 252), rng)
    for x, y in ((-6.4, 14.0), (4.4, 16.0), (0.4, 17.0), (-3.6, 16.0), (7.4, 13.4)):
        S.bush((x, y, 3.0 + (2.6 if abs(x) < 5 else 0)), rng, 1.0, (104, 160, 70))
    # the rock of the month's rainbow animal, on the south bank
    for z, r, h in ((0, 5.0, 1.1), (1.1, 4.2, 1.2), (2.3, 3.6, 1.1)):
        post(r, h, (0, -12.5, z), (206, 182, 146), rng, n=14, r2=r - 0.3, surface="rock", kind=S.PALE)
    turn([(3.7, 0), (3.8, 0.12), (3.8, 0.4), (3.4, 0.5)], (0, -12.5, 3.2), GOLD, rng, n=28)
    for i, rgb in enumerate(((255, 90, 90), (255, 170, 60), (255, 230, 90), (110, 220, 120), (90, 170, 255), (190, 120, 255))):
        slab(3.78, 4.0, 192 + i * 26, 192 + i * 26 + 24, 2.5, 0.5, rgb, rng, centre=(0, -12.5), chance=0.02)
    H.board((0, -17.6, 1.0), 8.4, 1.5, "RAINBOW OF THE MONTH", rng, size=0.56)
    rainbow_animal(rng, (0, -12.5, 3.7), 11)
    for x, y, r, b in ((-5, -2, 1.1, 1), (-6.6, -0.6, 0.8, 0), (6.4, -1.6, 1.2, 1), (8, 0.6, 0.8, 0), (4.4, 6, 0.9, 1), (8.6, 5, 1.0, 1)):
        lily_at(x, y, 0.44, r, rng, bool(b))
    for x, y in ((-12.4, -0.6), (12.6, 4.4), (9.6, -4.6), (-9.4, 9.6)):
        reeds(x, y, rng)
    if not H.GAME:
        placed(gift_a, rng, (-6.4, 3.4, 0.0), 0, 0.56, mini=True)
    for x, y in ((-10.9, 2.6), (-13.4, 2.8)):
        post(1.15, 0.5, (x, y, 0.25), (196, 176, 146), rng, n=9, surface="rock", kind=S.PALE)
    acacia((-16.4, 13.6, 0), rng, 1.35)
    for x, y in ((14, -12), (-14, -10), (17, 9), (15.6, 12.6)):
        S.bush((x, y, 0.1), rng, 1.3)
        flowers((x + 1.6, y - 1, 0.05), rng, 9, 1.6)
    H.model("creature_elephant_forge", (19.6, 2.4, 0.1), -90, scale=0.72)
    H.model("creature_flamingo_forge", (6.4, 2.6, 0.1), -60)
    H.model("creature_tortoise_forge", (9.6, -11.6, 0.1), 200, scale=0.8)
    H.player((4.4, -24, 0.2), 170)
    H.player((-19.4, -3.4, 0.1), 110, shirt=(230, 120, 60))


def rainbow_animal(rng, at, length, name="creature_lion"):
    """The month's rainbow animal: the game's own rainbow coat."""
    if H.GAME:
        return
    out = H.model(f"{name}_forge", at, 0, length=length)
    png = os.path.join(H.ASSETS, f"{name}_forge_rainbow.png")
    m = k.mat("rainbow_coat", (255, 255, 255), kind="flat", rough=0.5)
    if not any(n.type == "TEX_IMAGE" for n in m.node_tree.nodes):
        tex = m.node_tree.nodes.new("ShaderNodeTexImage")
        tex.image = bpy.data.images.load(png)
        bsdf = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
        m.node_tree.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    for ob in out:
        ob.data.materials.clear()
        ob.data.materials.append(m)


def hole_b(rng):
    """Sun Basin."""
    ring_path(rng)
    for i, (r, z) in enumerate(((19.2, 0.0), (17.4, 0.45), (15.6, 0.9))):  # stepped terraces to sit on
        H.paving(r - 1.8, r, z * 0.0, 0.45 + z, rng, ((224, 194, 148), (210, 178, 132), (232, 206, 164)), surface="rock")
    turn([(13.9, 0), (13.9, 1.7), (14.5, 1.8), (14.5, 2.0), (13.2, 2.0), (13.2, 0.2)], (0, 0, 0), H.SANDSTONE, rng, n=64, kind=S.PALE)
    for i in range(36):  # a band of mosaic round the lip
        slab(13.3, 14.4, i * 10 + 0.4, i * 10 + 9.6, 2.0, 0.07, (H.TEAL, GOLD, H.CRIMSON, MARBLE)[i % 4], rng, chance=0.05)
    H.water([(13.2 * math.cos(math.tau * i / 48), 13.2 * math.sin(math.tau * i / 48)) for i in range(48)], 1.55, rng, (40, 148, 190))
    turn([(5.4, 0), (5.0, 1.4), (4.2, 2.0), (3.4, 4.6), (4.2, 5.4), (4.8, 5.8), (4.8, 6.3)], (0, 0, 0.2), H.SANDSTONE, rng, n=16, kind=S.PALE, surface="rock")
    turn([(4.85, 0), (4.95, 0.1), (4.95, 0.35), (4.8, 0.4)], (0, 0, 6.0), GOLD, rng, n=32)
    for i in range(8):
        H.paw(tuple(polar(3.78, i * 45 - 90 + 22.5, 3.6)), 0.01, rng)
        q = polar(3.95, i * 45, 3.9)
        lump(q, (0.5, 0.5, 0.5), GOLD, rng)
    rainbow_animal(rng, (0, 0, 6.5), 11.5)
    for i in range(4):  # four stone elephants on the rim pour into the basin
        a = i * 90 + 45
        q = polar(14.8, a, 1.9)
        box((3.4, 3.4, 0.9), q, H.SANDSTONE_DARK, rng, a, bevel=0.08, surface="rock", kind=S.PALE)
        H.model("creature_elephant_forge", q + V(0, 0, 0.9), a - 90, length=5.6, stone=(230, 204, 162), rng=rng)
        pts = [tuple(polar(12.2, a, 4.4)), tuple(polar(11.0, a, 4.6)), tuple(polar(9.8, a, 3.6)), tuple(polar(9.0, a, 1.6))]
        pipe(pts, [0.26, 0.3, 0.34, 0.4], (170, 222, 244), rng, n=7, kind=S.PALE)
        for j in range(5):
            H.puff(polar(9.0, a, 1.6) + V(rng.uniform(-0.6, 0.6), rng.uniform(-0.6, 0.6), 0), (0.4, 0.4, 0.26), (236, 248, 252), rng)
    for i in range(10):
        lily_at(*polar(rng.uniform(7.2, 11.4), i * 36 + 6).xy, 1.58, rng.uniform(0.6, 1.0), rng, i % 2 == 0)
    H.board((0, -16.6, 1.6), 8.4, 1.4, "RAINBOW OF THE MONTH", rng, size=0.56)
    for a in (20, 70, 110, 160, 200, 340):
        q = polar(20.4, a)
        acacia(tuple(q), rng, 0.85) if a in (70, 160) else S.bush(q, rng, 1.2)
        flowers(q + V(1.4, -0.6, 0.05), rng, 8, 1.4)
    for a in (238, 302):
        H.brazier(tuple(polar(20.6, a)), rng, h=3.6, metal=H.GOLD_DARK)
    H.model("creature_flamingo_forge", tuple(polar(8.8, 236, 0.9)), -60)
    H.model("creature_giraffe_forge", (22.5, 13, 0.1), -60)
    H.player((-20.4, -13.6, 0.2), 130)
    H.player((20, -15, 0.2), 130, shirt=(230, 120, 60))


# The Gift Tree (an islet 13 across in the pond) ----------------------------------------------------------------


def islet(rng, r=7.0):
    prism(shore(r + 1.6, r + 1.4, rng, 36), (0, 0, -0.1), 0.35, (232, 210, 160), rng, kind=S.PALE)
    prism(shore(r, r - 0.2, rng, 36), (0, 0, 0.2), 0.7, (112, 172, 76), rng)
    for i in range(16):
        q = polar(r + 0.3, i * 22.5 + rng.uniform(-5, 5), 0.1)
        s = rng.uniform(0.6, 1.1)
        H.boulder(tuple(q), (s, s, s * 0.8), (180, 162, 136), rng, f=0.8)


def gift_a(rng, mini=False):
    """Parcel Blossom."""
    islet(rng)
    if not mini:
        H.water(shore(22, 18, rng), 0.05, rng)
        for x, y, r in ((-12, -8, 1.2), (11, -9, 1.3), (13, -5, 0.9), (-14, -4, 1.0), (9, 9, 1.1)):
            lily_at(x, y, 0.08, r, rng)
        for x in (-9.6, -12.4, -15.4, -18.4):
            post(1.4, 0.6, (x, 0.6 * math.sin(x), 0), (196, 176, 146), rng, n=9, surface="rock", kind=S.PALE)
        reeds(8, -7.5, rng, z=0)
        reeds(-8, 8, rng, z=0)
    H.trunk([(0, 0, 0.5, 3.4, 0.28), (0.1, 0, 1.6, 2.0, 0.18), (-0.4, 0, 4.0, 1.45, 0.1), (0.4, 0.2, 6.6, 1.25, 0.08), (0.1, 0, 8.8, 1.3, 0.1)], rng, (150, 110, 92), n=24, flutes=5)
    tips = []
    for i, (a, r, h) in enumerate(((10, 5.6, 3.4), (75, 4.8, 4.4), (140, 5.6, 3.6), (205, 5.4, 3.2), (265, 5.0, 4.0), (325, 5.4, 3.6))):
        b = V(0.1, 0, 8.2)
        e = b + polar(r, a, h)
        H.limb([b, b + polar(r * 0.45, a + 10, h * 0.35), e], 0.8, 0.25, rng, (150, 110, 92))
        tips.append(e)
    PINK = ((255, 168, 196), (255, 190, 210), (246, 142, 180), (255, 206, 220))
    for e in tips:
        H.crown(e + V(0, 0, 0.6), 3.4, 3.4, 1.8, None, rng, n=10, leaf=1.5, tints=PINK)
    H.crown((0, 0, 13.4), 4.6, 4.6, 2.4, None, rng, n=14, leaf=1.8, tints=PINK)
    for i in range(10):  # parcels on ribbons, every one its own colours
        a, r = i * 36 + 8, (5.4, 3.8, 6.6)[i % 3]
        z = 6.4 - (i % 4) * 0.9
        s = (1.3, 1.0, 1.15)[i % 3]
        q = polar(r, a)
        pipe([(q.x, q.y, 11), (q.x, q.y, z + s)], [0.06, 0.06], (S.WHITE, GOLD)[i % 2], rng, n=4)
        H.parcel((q.x, q.y, z), s, s, H.PARTY[i % 5], rng, (S.WHITE, GOLD, (255, 236, 160))[i % 3], a)
    for i in range(5):
        q = polar(4.6, i * 72 + 30, 10.2)
        H.hung_lantern(q, rng, 1.8, (255, 190, 120), 0.8)
    for i, (a, r, s) in enumerate(((250, 4.4, 1.7), (285, 4.6, 1.3), (228, 5.2, 1.1), (308, 5.0, 1.0))):
        q = polar(r, a, 0.85)
        H.parcel(q, s, s * 0.9, H.PARTY[(i + 2) % 5], rng, (GOLD, S.WHITE)[i % 2], a + 10)
    for i in range(40):
        q = polar(rng.uniform(2.5, 7.2), rng.uniform(0, 360), 0.92)
        S.shard(q, q + V(0.3, 0.1, 0.04), 0.2, 0.05, (255, 190, 210), rng, face=(0, 0, 1))
    flowers((4.6, 3, 0.9), rng, 10, 1.6)
    if not mini:
        H.player((-5.6, -2.4, 0.9), 110)
        H.model("creature_flamingo_forge", (13, -2, -0.6), 40)


def star(at, r, rng, rgb=(255, 218, 110), glow=3.0):
    before = names()
    pts = [tuple(polar(r if i % 2 == 0 else r * 0.45, 90 + i * 36).xy) for i in range(10)]
    ob = prism(pts, (0, 0, -r * 0.14), r * 0.28, rgb, rng)
    if glow:
        neon(ob, rgb, glow)
    upright(before, at)


def gift_b(rng):
    """Star Acacia."""
    islet(rng, 7.4)
    H.water(shore(22, 18, rng), 0.05, rng)
    for x, y, r in ((-12, -8, 1.2), (11, -9, 1.3), (13, -5, 0.9), (-14, -4, 1.0)):
        lily_at(x, y, 0.08, r, rng)
    for x in (-9.8, -12.6, -15.6, -18.4):
        post(1.4, 0.6, (x, 0.6 * math.sin(x), 0), (196, 176, 146), rng, n=9, surface="rock", kind=S.PALE)
    acacia((0.5, 1.6, 0.8), rng, 1.75, leaf=(128, 178, 70))
    for i in range(14):
        a, r = i * 25.7, (4.2, 6.4, 8.2)[i % 3]
        q = polar(r, a) + V(1.6, 1.2, 0)
        z = 10.6 - (i % 5) * 0.9
        pipe([(q.x, q.y, 16.4), (q.x, q.y, z + 0.6)], [0.05, 0.05], GOLD, rng, n=4)
        star((q.x, q.y, z), 0.8, rng, ((255, 218, 110), (255, 240, 190), (255, 170, 90))[i % 3])
    star((2.0, 1.0, 21.0), 2.4, rng, (255, 210, 90), 3.0)
    # one great parcel under the tree, its lid pushed up by light and smaller gifts
    H.parcel((-0.6, -3.6, 0.9), 0.01, 0.01, GOLD, rng)
    p = frame((-0.6, -3.4, 0.85), 8)
    box((5, 5, 3.6), p(0, 0, 0), (196, 48, 58), rng, 8, bevel=0.12, chance=0.03)
    for w, d in ((1.0, 5.14), (5.14, 1.0)):
        box((w, d, 3.64), p(0, 0, 0), GOLD, rng, 8, chance=0.03)
    neon(k.box((4.6, 4.6, 0.1), tuple(p(0, 0, 3.62)), (0, 0, 8)), (255, 214, 120), 3.0)
    for i, (x, y, s, c) in enumerate(((-1.2, -0.8, 1.6, 2), (1.0, 0.4, 1.8, 3), (0.5, -1.3, 1.2, 4), (-0.9, 1.1, 1.3, 1))):
        H.parcel(p(x, y, 3.2 + 0.3 * i), s, s, H.PARTY[c], rng, (S.WHITE, GOLD)[i % 2], 20 * i)
    q = p(0.4, 2.0, 5.6)
    box((5.5, 5.5, 0.9), q, (210, 58, 66), rng, 8, tilt=(38, 6), bevel=0.1, chance=0.03)
    for sx in (-1, 1):
        S.shard(q + V(0, 0.6, 1.0), q + V(sx * 2.2, 0.2, 2.8), 1.4, 0.8, GOLD, rng)
    for i, (a, r, s) in enumerate(((215, 5.6, 1.4), (320, 5.6, 1.6), (338, 4.6, 1.1), (200, 4.6, 1.0))):
        H.parcel(polar(r, a, 0.85), s, s * 0.85, H.PARTY[(i + 1) % 5], rng, (GOLD, S.WHITE)[i % 2], a)
    flowers((4.6, 3, 0.9), rng, 10, 1.6)
    H.player((-5.2, -3.6, 0.9), 120)
    H.model("creature_meerkat_forge", (4.8, -0.6, 0.9), -20)


# The Daily Wheel (13 across) -----------------------------------------------------------------------------------


SLICES = ((226, 74, 70), (250, 184, 56), (64, 150, 214), (86, 184, 110), (176, 106, 220), (240, 120, 60), (44, 160, 160), (236, 104, 160))


def wheel_face(r, rng, y=0.0):
    """The wheel's face lying round the origin: eight slices, a prize on each, pegs and a hub."""
    for i, rgb in enumerate(SLICES):
        slab(1.2, r, i * 45 + 0.6, i * 45 + 44.4, 0, 0.5, rgb, rng, chance=0.04, step=5)
        slab(r * 0.9, r, i * 45 + 0.6, i * 45 + 44.4, 0.5, 0.12, S.WHITE, rng, chance=0.02, step=5)
        q = polar(r * 0.62, i * 45 + 22.5, 0.5)
        if i % 4 == 0:  # coins
            for j in range(3):
                turn([(0.75, 0), (0.75, 0.2)], q + V(-0.4 + 0.45 * j, 0.25 * j, 0.05 * j), GOLD, rng, n=18)
        elif i % 4 == 1:  # a gem
            S.gem(q + V(0, -1, 0.35), q + V(0, 1, 0.35), 1.3, (120, 230, 255), 0.8, rng)
        elif i % 4 == 2:  # an egg
            e = k.ico(1.0, scale=(0.75, 1.0, 0.45), subdiv=3)
            e.data.transform(Matrix.Translation(q + V(0, 0, 0.3)))
            S.paint(e, (255, 240, 214), rng, surface="shell", chance=0.05)
        else:  # a parcel
            H.parcel(q, 1.2, 0.5, S.WHITE, rng, H.CRIMSON, 0)
    H.ring(r, r + 0.7, (0, 0, -0.1), 0.85, S.WOOD, rng)
    H.ring(r + 0.7, r + 1.0, (0, 0, -0.1), 0.95, GOLD, rng, chance=0.05)
    for i in range(24):
        neon(k.ico(0.24, loc=tuple(polar(r + 0.36, i * 15, 0.8)), subdiv=2), (255, 236, 170), 3.0)
    for i in range(8):
        post(0.16, 0.7, polar(r - 0.4, i * 45, 0.55), GOLD, rng, n=8)
    turn([(1.7, 0), (1.7, 0.5), (1.2, 0.8), (0.9, 0.8), (0.7, 1.1), (0, 1.3)], (0, 0, 0.4), GOLD, rng, n=24)


# The Gifts window's wheel (HudGifts `WHEEL`), its prize on each slice: StationRewards.WHEEL in order, the first straight
# up, clockwise seen from the front.
UI_SLICES = ((246, 234, 204), (250, 196, 44), (166, 214, 92), (112, 194, 236), (36, 142, 222), (172, 134, 224), (240, 166, 206), (250, 168, 40))
RAINBOW = ((232, 60, 60), (250, 150, 40), (250, 220, 60), (90, 200, 90), (60, 140, 230), (150, 90, 210))


def flat_egg(at, h, rgb, rng, bands=None):
    """An egg lying on the face, its top to +Y; `bands` paints it in stripes across."""
    for i, tone in enumerate(bands or (rgb,)):
        e = k.ico(1.0, scale=(0.72 * h / 2, h / 2, 0.42 * h / 2), subdiv=3)
        if bands:
            bm = bmesh.new()
            bm.from_mesh(e.data)
            lo, hi = -h / 2 + i * h / len(bands), -h / 2 + (i + 1) * h / len(bands)
            for y, n in ((lo, (0, -1, 0)), (hi, (0, 1, 0))):
                bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=(0, y, 0), plane_no=n, clear_outer=True)
            bm.to_mesh(e.data)
            bm.free()
        e.data.transform(Matrix.Translation(Vector(at)))
        S.paint(e, tone, rng, kind=S.PALE, chance=0.03)


def bolt(at, s, rgb, rng):
    prism([(x * s + at[0], y * s + at[1]) for x, y in ((0.2, 1.0), (-0.5, -0.05), (-0.02, -0.05), (-0.25, -1.0), (0.5, 0.15), (0.02, 0.15))], (0, 0, at[2]), 0.22, rgb, rng)


def star(at, s, rgb, rng):
    pts = [((s if i % 2 == 0 else s * 0.45) * math.cos(math.radians(90 + i * 36)), (s if i % 2 == 0 else s * 0.45) * math.sin(math.radians(90 + i * 36))) for i in range(10)]
    prism([(x + at[0], y + at[1]) for x, y in pts], (0, 0, at[2]), 0.3, rgb, rng)


def coin_stack(at, n, rng):
    for j in range(n):
        turn([(0.6, 0), (0.6, 0.2)], Vector(at) + V(0.06 * (j % 2), 0.0, j * 0.22), GOLD, rng, n=16)


def prize(k_, rng):
    """Slice k_'s prize, its top to +Y, round the origin, on the face (z = 0.5)."""
    z = 0.5
    if k_ in (1, 2):  # wave pays: stacks of coins
        stacks = ((-0.5, -0.2, 3), (0.5, 0.2, 4)) if k_ == 1 else ((-0.7, -0.5, 3), (0.7, -0.4, 4), (0.0, 0.45, 5))
        for x, y, n in stacks:
            coin_stack((x, y, z), n, rng)
    elif k_ == 3:  # a Meadow Egg
        flat_egg((0, 0, z + 0.3), 2.4, (150, 206, 100), rng)
        for x, y in ((-0.4, 0.4), (0.35, -0.1), (-0.2, -0.6), (0.45, 0.65)):
            lump((x, y, z + 0.78), (0.2, 0.2, 0.1), (70, 140, 60), rng)
    elif k_ == 4:  # hatching x2: a cracked egg and a bolt
        flat_egg((0, 0, z + 0.3), 2.4, (250, 236, 206), rng)
        bolt((0.05, 0.0, z + 0.65), 0.75, GOLD, rng)
    elif k_ == 5:  # training x2: a dumbbell and a bolt
        post(0.16, 2.6, (-1.3, 0, z + 0.45), IRON, rng, n=8, rot=(0, 90, 0))
        for x in (-1.0, 0.75):
            post(0.62, 0.42, (x, 0, z + 0.45), (54, 56, 64), rng, n=12, rot=(0, 90, 0))
        bolt((0.0, 0.2, z + 0.9), 0.65, (226, 52, 60), rng)
    elif k_ == 6:  # samples: green gems
        for x, y, h in ((-0.55, -0.4, 1.5), (0.15, 0.1, 1.9), (0.7, -0.5, 1.3)):
            S.gem(V(x, y - h / 2, z + 0.35), V(x, y + h / 2, z + 0.35), 0.8, (110, 214, 90), 0.6, rng)
    elif k_ == 7:  # your best egg: a speckled egg with a star
        flat_egg((0, -0.15, z + 0.3), 2.3, (250, 214, 228), rng)
        for x, y in ((-0.4, 0.1), (0.35, -0.5), (0.2, 0.35)):
            lump((x, y - 0.15, z + 0.75), (0.17, 0.17, 0.08), (226, 110, 160), rng)
        star((0.55, 0.85, z + 0.62), 0.55, GOLD, rng)
    else:  # the rainbow mythic
        flat_egg((0, 0, z + 0.3), 2.5, None, rng, bands=RAINBOW)


def wheel_ui(r, rng):
    """The Gifts window's wheel lying round the origin, its front +Z: eight slices, a prize on each, a gold rim with
    studs and a gold hub; a board behind."""
    slab(0, r + 1.0, 0, 360, -0.45, 0.45, S.WOOD_DARK, rng, step=6)
    for i, rgb in enumerate(UI_SLICES):
        mid = 90 - i * 45  # the first straight up, clockwise
        slab(1.2, r, mid - 22.2, mid + 22.2, 0, 0.5, rgb, rng, chance=0.02, step=5)
        before = names()
        prize(i + 1, rng)
        m = Matrix.Translation(polar(r * 0.6, mid)) @ Matrix.Rotation(math.radians(mid - 90), 4, "Z")
        for ob in since(before):
            ob.data.transform(m)
        a = math.radians(mid + 22.5)  # a gold spoke between slices
        box((0.22, r - 1.2, 0.16), (math.cos(a) * (r + 1.2) / 2, math.sin(a) * (r + 1.2) / 2, 0.5), GOLD, rng, mid + 22.5 - 90)
    H.ring(r - 0.05, r + 1.0, (0, 0, -0.1), 0.95, GOLD, rng, chance=0.05)
    for i in range(16):
        lump(polar(r + 0.48, i * 22.5 + 11.25, 0.85), (0.3, 0.3, 0.16), (255, 236, 150), rng)
    turn([(1.5, 0), (1.5, 0.6), (1.1, 0.95), (0.8, 0.95), (0.55, 1.25), (0, 1.4)], (0, 0, 0.4), GOLD, rng, n=24)


def wheel_disc(rng):
    """The Daily Wheel's turning wheel, its middle on the origin: the game stands it on the Sun Wheel and turns it."""
    before = names()
    wheel_ui(6.2, rng)
    upright(before, (0, 0, 0))


def wheel_a(rng):
    """Sun Wheel."""
    post(8.6, 0.4, (0, 0, 0), (206, 186, 150), rng, n=32, surface="rock", kind=S.PALE)
    H.paving(2, 8.0, 0.36, 0.14, rng, ((218, 198, 160), (204, 182, 144)))
    z = 11.2
    before = names()
    for i in range(16):  # the sun's rays behind the wheel
        long = i % 2 == 0
        prism([(6.6, -1.2 if long else -0.8), (10.2 if long else 8.6, 0), (6.6, 1.2 if long else 0.8)], (0, 0, -0.9), 0.5, GOLD if long else H.TERRACOTTA, rng, yaw=i * 22.5, chance=0.05)
    if not H.GAME:  # in the game its wheel is the model hub_wheel_disc, which turns
        wheel_ui(6.2, rng)
    upright(before, (0, 0, z))
    for sx in (-1, 1):  # two tusks carry it
        H.boulder((sx * 5.6, 1.4, 0.6), (1.9, 1.7, 1.3), (170, 150, 122), rng, f=0.6)
        H.tusk((sx * 5.4, 1.4, 0.8), (sx * 1.0, 1.2, 14.4), (sx * 5.0, 0, -1.0), 1.1, rng, bands=(0.14, 0.4))
        H.brazier((sx * 8.8, -2, 0.0), rng, h=3.0, s=0.8, metal=H.GOLD_DARK)
    pipe([(0, 2.0, z), (0, -0.4, z)], [0.8, 0.8], IRON, rng, n=10)
    # the pointer, in front of the wheel at its top, as the Gifts window's
    before = names()
    prism([(0, -1.5), (0.85, 0.15), (0.7, 0.85), (0, 1.15), (-0.7, 0.85), (-0.85, 0.15)], (0, 0, 0), 0.55, (220, 44, 56), rng)
    H.ring(0.0, 0.5, (0, 0, 0.5), 0.15, GOLD, rng, n=12)
    upright(before, (0, -2.0, z + 6.9))
    H.sun((0, -0.5, z + 8.2), 1.7, rng, rays=12)
    H.board((0, -4.2, 1.9), 8.6, 1.9, "DAILY WHEEL", rng, size=1.0)
    for sx in (-3.6, 3.6):
        post(0.22, 1.4, (sx, -4.1, 0.3), S.WOOD_DARK, rng, n=6)
    H.player((-8.6, -4.6, 0.1), 140)


def wheel_b(rng):
    """Water Wheel."""
    H.water(shore(13, 6.5, rng, at=(0, 5)), 0.12, rng)
    prism(shore(13, 4.6, rng, at=(0, -5)), (0, 0, 0), 0.4, (206, 186, 150), rng, kind=S.PALE)
    z = 9.4
    before = names()
    wheel_face(5.8, rng)
    upright(before, (0, -1.4, z))
    before = names()  # the paddle wheel behind it, turned by the stream
    for zz in (-0.2, -3.0):
        H.ring(7.4, 8.3, (0, 0, zz), 0.4, S.WOOD_DARK, rng, n=32)
        for i in range(8):
            box((7.6, 0.5, 0.35), tuple(polar(4.0, i * 45, zz)), S.WOOD, rng, i * 45)
    for i in range(16):
        box((2.4, 0.22, 3.2), tuple(polar(7.9, i * 22.5, -3.1)), S.WOOD if i % 2 else (134, 90, 56), rng, i * 22.5)
    upright(before, (0, -0.6, z))
    pipe([(0, 4.0, z), (0, -2.2, z)], [0.6, 0.6], IRON, rng, n=10)
    for y in (-0.5, 3.8):
        for sx in (-1, 1):
            pipe([(sx * 5.2, y + 0.2, 0), (0, y + 0.2, z + 0.4)], [0.5, 0.42], S.WOOD_DARK, rng, n=8)
    # a wooden flume brings the water in over the top
    for x0, x1 in ((6.4, 14.5),):
        box((x1 - x0, 2.6, 0.25), ((x0 + x1) / 2, 2.2, 17.4), S.WOOD, rng)
        for y in (0.9, 3.5):
            box((x1 - x0, 0.2, 1.2), ((x0 + x1) / 2, y, 17.4), S.WOOD_DARK, rng)
        box((x1 - x0, 2.4, 0.2), ((x0 + x1) / 2, 2.2, 18.0), (110, 196, 232), rng, kind=S.PALE)
        for x in (8.6, 13.4):
            for y in (0.8, 3.6):
                pipe([(x + 0.5, y, 0), (x, y, 17.4)], [0.36, 0.3], S.WOOD_DARK, rng, n=7)
    for i in range(6):
        y = 1.2 + i * 0.4
        pipe([(6.4, y, 18.0), (5.4, y, 17.8), (4.9, y, 16.4), (5.4, y, 13.6)], [0.2, 0.28, 0.28, 0.2], ((176, 226, 246), (206, 240, 252))[i % 2], rng, n=6, kind=S.PALE)
        pipe([(7.6, y, 8), (8.4, y, 4), (8.2, y, 0.3)], [0.12, 0.2, 0.26], ((176, 226, 246), (206, 240, 252))[i % 2], rng, n=6, kind=S.PALE)
    for i in range(16):
        H.puff((8 + rng.uniform(-1.4, 1.4), 2.4 + rng.uniform(-1.6, 1.6), 0.2), (0.5, 0.5, 0.3), (236, 248, 252), rng)
    neon(k.cyl(0.6, 1.8, (0, -2.6, z + 5.7), n=4, r2=0.0, rot=(180, 0, 0)), (255, 60, 70), 1.4)
    H.board((0, -2.4, z + 7.9), 9.2, 1.9, "DAILY WHEEL", rng, size=1.05)
    for sx in (-4, 4):
        pipe([(sx, -0.6, z + 8.2), (sx * 0.7, -0.6, 12)], [0.18, 0.18], S.WOOD_DARK, rng, n=6)
    for x, y in ((-10.5, 1.6), (11.4, 1.0)):
        reeds(x, y, rng, z=0.1)
    for x in (-8, 8.6):
        H.boulder((x, -1.2, 0.3), (1.4, 1.1, 0.9), (186, 168, 140), rng, f=0.7)
    H.player((-8.6, -5.0, 0.4), 140)
    H.model("creature_meerkat_forge", (6.4, -5.6, 0.4), -20)


# The Market Tree (the placeholder: a trunk 18 across, 30 tall, the caravan round its roots at 36) ---------------


def baobab(rng, hollow=False):
    before = names()
    H.trunk([(0, 0, -0.5, 15.5, 0.26), (0, 0, 1.6, 12.0, 0.2), (0, 0, 5, 9.6, 0.13), (0, 0, 11, 9.4, 0.08), (0, 0, 18, 9.0, 0.07), (0, 0, 24, 7.4, 0.08), (0, 0, 29, 5.6, 0.12), (0, 0, 31, 4.2, 0.14)], rng, (168, 128, 98), n=56, flutes=9, grain=0.28)
    if hollow:  # the foot is cut back where the doorway is
        for v in since(before)[0].data.vertices:
            a, r = math.degrees(math.atan2(v.co.y, v.co.x)), v.co.xy.length
            if v.co.z < 9 and abs((a - 270 + 180) % 360 - 180) < 32 and r > 10.4:
                v.co.x, v.co.y = v.co.x * 10.4 / r, v.co.y * 10.4 / r
    for i in range(11):  # roots that run out over the ground
        a = i * 360 / 11 + 9
        if hollow and abs((a - 270 + 180) % 360 - 180) < 30:
            continue
        r = rng.uniform(19, 24)
        H.limb([polar(8.5, a, 4.6), polar(12.5, a + 4, 2.1), polar(17, a - 4, 0.8), polar(r, a + 5, -0.4)], 2.1, 0.5, rng, (158, 118, 90))
    tips = []
    for i in range(9):
        a = i * 40 + 6
        r, h = (19, 24, 21)[i % 3], (39, 44, 35)[i % 3]
        b = polar(3.4, a, 27)
        e = polar(r, a, h)
        H.limb([b, polar(r * 0.42, a + 6, 33), polar(r * 0.74, a - 4, h - 4.5), e], 2.5, 0.6, rng, (158, 118, 90), n=12)
        tips.append(e)
        for s in (-1, 1):
            e2 = polar(r * 0.94, a + s * 17, h + 1.6)
            H.limb([polar(r * 0.6, a, h - 6.5), polar(r * 0.8, a + s * 9, h - 2.5), e2], 0.9, 0.3, rng, (158, 118, 90), n=8)
            tips.append(e2)
    GREEN = ((104, 164, 66), (124, 182, 74), (90, 148, 62), (140, 192, 84))
    for e in tips:
        H.crown(e + V(0, 0, 0.8), 6.2, 6.2, 2.9, None, rng, n=9, leaf=2.5, tints=GREEN)
    H.crown((0, 0, 43), 12, 12, 5, None, rng, n=20, leaf=3.4, tints=GREEN)
    return tips


def stall(rng, at, yaw, colours, goods, name=None):
    """A market stall: a counter of goods under a striped awning."""
    p = frame(at, yaw)
    for sx in (-3.4, 3.4):
        post(0.2, 6.4, p(sx, 1.8, 0), S.WOOD_DARK, rng, n=6)
        post(0.18, 5.2, p(sx, -1.8, 0), S.WOOD_DARK, rng, n=6)
    H.awning(p(-3.9, 2.2, 6.6), p(3.9, 2.2, 6.6), p(3.9, -2.8, 5.0), p(-3.9, -2.8, 5.0), colours, rng, n=8)
    box((6.8, 1.5, 2.6), p(0, -1.0, 0), S.WOOD, rng, yaw, bevel=0.05)
    box((7.2, 1.9, 0.25), p(0, -1.0, 2.6), S.WOOD_DARK, rng, yaw)
    for i in range(5):
        x = -2.8 + i * 1.4
        g = goods[i % len(goods)]
        if g == "pot":
            H.pot(p(x, -1.0, 2.85), 0.45, H.PARTY[i % 5], rng)
        elif g == "egg":
            H.egg(H.EGG_IDS[(i * 5 + int(yaw)) % 12], p(x, -1.0, 2.85), 1.2, yaw)
        elif g == "gem":
            for j in range(3):
                q = p(x + (j - 1) * 0.3, -1.0 + 0.2 * (j % 2), 2.85)
                S.gem(q, q + V((j - 1) * 0.25, 0, 0.9 - 0.2 * abs(j - 1)), 0.4, ((120, 230, 255), (255, 120, 200), (180, 140, 255))[i % 3], 0.8, rng)
        else:
            H.crate(p(x, -1.0, 2.85), 0.95, rng, yaw, fill=((232, 90, 70), (250, 190, 70), (130, 190, 80))[i % 3])
    if name:
        H.board(p(0, -2.9, 5.6), len(name) * 0.62 + 1.4, 1.2, name, rng, yaw, size=0.75)


def market_a(rng):
    """Old Baobab."""
    tips = baobab(rng, hollow=True)
    # the hollow: a doorway between two roots, warm light in it, where the Trading Post is
    before = names()
    for i in range(13):
        a = i * 15
        q = V(math.cos(math.radians(a)) * 4.4, 0, 3.4 + math.sin(math.radians(a)) * 5.4)
        H.boulder(tuple(q + V(0, -11.9, 0)), (1.05, 1.5, 1.05), (148, 108, 80), rng, f=0.8)
    for sx in (-4.5, 4.5):
        H.limb([(sx, -11.8, 3.8), (sx * 1.04, -12.0, 1.8), (sx * 1.2, -12.6, -0.3)], 1.1, 1.5, rng, (148, 108, 80))
    pts = [(4.0, 0)] + [(4.0 * math.cos(math.radians(a)), 3.4 + 5.0 * math.sin(math.radians(a))) for a in range(0, 181, 15)] + [(-4.0, 0)]
    b2 = names()
    ob = prism([(x, z) for x, z in pts], (0, 0, 0), 0.3, (66, 38, 24), rng)
    upright(b2, (0, -10.9, 0))
    b2 = names()
    prism([(x * 0.72, 0.6 + z * 0.74) for x, z in pts], (0, 0, 0), 0.2, (255, 190, 100), rng)
    for ob in since(b2):
        neon(ob, (255, 178, 84), 1.3)
    upright(b2, (0, -11.1, 0))
    box((6.4, 1.6, 2.6), (0, -12.6, 0.2), S.WOOD, rng, bevel=0.06)
    box((6.9, 2.0, 0.28), (0, -12.6, 2.8), S.WOOD_DARK, rng)
    for x in (-2.4, -0.8, 1.0, 2.4):
        H.egg(H.EGG_IDS[int(x * 5) % 12], (x, -12.6, 3.08), 1.3)
    H.board((0, -13.6, 10.6), 12.5, 2.3, "MARKET TREE", rng, size=1.25)
    for sx in (-5, 5):
        H.hung_lantern((sx, -13.4, 9.6), rng, 0.8, s=1.1)
    # shelf-mushrooms, knots and little lit windows up the trunk
    for a, z, r in ((250, 15.5, 9.1), (292, 19, 8.8), (228, 21, 8.3), (318, 13, 9.3), (205, 12, 9.3)):
        q = polar(r, a, z)
        m = Matrix.Translation(q) @ Matrix.Rotation(math.radians(a + 90), 4, "Z")
        b2 = names()
        box((2.3, 0.6, 2.9), (0, 0.15, -1.4), S.WOOD_DARK, rng, bevel=0.2)
        for sx in (-1, 1):
            box((0.9, 0.5, 2.6), (sx * 1.6, 0.1, -1.3), ((190, 70, 60), (70, 120, 170))[int(z) % 2], rng, bevel=0.05)
        neon(k.box((1.6, 0.3, 2.1), (0, -0.08, 0.05)), (255, 196, 104), 2.4)
        box((0.16, 0.5, 2.1), (0, -0.1, -1.0), S.WOOD_DARK, rng)
        box((1.7, 0.5, 0.16), (0, -0.1, 0.0), S.WOOD_DARK, rng)
        box((2.8, 0.9, 0.3), (0, -0.3, -1.6), S.WOOD, rng)
        flowers((0, -0.4, -1.3), rng, 6, 0.8)
        for ob in since(b2):
            ob.data.transform(m)
    for i, e in enumerate(tips):
        if i % 3 == 0:
            H.hung_lantern(e - V(0, 0, 1.5), rng, 3.5 + (i % 4) * 1.6, ((255, 196, 96), (255, 150, 90), (255, 226, 150))[i % 3], 1.3)
    poles = []
    for i, a in enumerate((196, 232, 308, 344)):
        stall(rng, polar(23.5, a), a + 90, ((H.CRIMSON, H.CANVAS), (GOLD, H.CANVAS), (H.BLUE, H.CANVAS), (H.TEAL, H.CANVAS))[i], (("pot", "crate"), ("egg", "gem"), ("crate", "pot"), ("gem", "egg"))[i])
        q = polar(31, a)
        post(0.28, 9, q, S.WOOD_DARK, rng, n=7)
        poles.append(q + V(0, 0, 8.8))
        H.lantern_string(polar(9.5, a, 18), q + V(0, 0, 8.8), 2.6, rng, 6)
    for a, b in (poles[:2], poles[2:]):
        bunting(a, b, 2.2, rng, H.PARTY, n=13, size=1.1)
    H.rug((0, -18.5, 0), 8, 5, rng)
    H.barrel((-7.6, -15.6, 0), 1.0, 2.6, rng)
    H.sack((-9.4, -15.0, 0), 1.0, rng)
    H.pot((7.8, -15.8, 0), 1.1, H.TEAL, rng)
    H.crate((9.8, -14.6, 0), 2.0, rng, 20, fill=(232, 90, 70))
    H.player((-5.6, -17.6, 0.1), 150)
    H.player((5.4, -19.4, 0), 200, shirt=(230, 120, 60))
    H.model("creature_giraffe_forge", (23, 4, 0), 40)
    H.model("creature_meerkat_forge", (-8.6, -20, 0), 40)


def market_b(rng):
    """Treehouse Bazaar."""
    tips = baobab(rng)
    # a stair of planks winds up the trunk to three decks with shops on them
    n = 46
    for i in range(n):
        a, z = 262 + i * 11, 0.5 + i * 0.47
        r = 11.4 if i > 6 else 12.8 - i * 0.2
        p = frame(polar(r, a, z), a)
        box((3.6, 2.2, 0.28), p(0, 0, 0), S.WOOD if i % 2 else (134, 90, 56), rng, a)
        if i % 3 == 0:
            post(0.13, 2.6, p(1.6, 0, 0.2), S.WOOD_DARK, rng, n=5)
            if i + 3 < n:
                q = polar(r if i > 3 else r - 0.2, a + 33, z + 1.41)
                q = frame(q, a + 33)(1.6, 0, 2.7)
                H.rope(p(1.6, 0, 2.7), q, 0.25, rng, n=5)
        pipe([tuple(polar(8.8, a, z - 1.6)), tuple(polar(r + 1.0, a, z))], [0.2, 0.16], S.WOOD_DARK, rng, n=5)
    for k_, (a0, z, col, goods) in enumerate(((230, 10.6, (H.CRIMSON, H.CANVAS), ("egg", "gem")), (326, 16.4, (H.BLUE, H.CANVAS), ("pot", "crate")), (268, 22.0, (GOLD, H.CANVAS), ("gem", "egg")))):
        slab(7.0, 17.0, a0 - 30, a0 + 30, z - 0.5, 0.5, S.WOOD, rng, step=4)
        for j in range(16):
            slab(9.0, 17.2, a0 - 30 + j * 3.75 + 0.2, a0 - 30 + (j + 1) * 3.75 - 0.2, z, 0.14, (S.WOOD, (134, 90, 56), (164, 114, 70))[j % 3], rng, step=4)
        for j in range(7):
            a = a0 - 29 + j * 58 / 6
            post(0.17, 2.4, polar(16.6, a, z), S.WOOD_DARK, rng, n=5)
            if j < 6:
                for h in (1.1, 2.2):
                    H.rope(polar(16.6, a, z + h), polar(16.6, a + 58 / 6, z + h), 0.15, rng, n=4)
        for j in (-22, 0, 22):
            pipe([tuple(polar(8.4, a0 + j, z - 6)), tuple(polar(15.6, a0 + j, z - 0.4))], [0.55, 0.4], S.WOOD_DARK, rng, n=7)
        stall(rng, polar(12.6, a0, z + 0.1), a0 + 90, col, goods)
        for j in (-27, 27):
            q = polar(16.4, a0 + j, z + 2.4)
            post(0.16, 4.0, q - V(0, 0, 0.2), S.WOOD_DARK, rng, n=5)
            H.hung_lantern(q + V(0, 0, 3.7), rng, 0.3, s=0.9)
    H.rope(polar(16.4, 258, 12.8), polar(16.4, 296, 18.6), 1.0, rng)
    for i, e in enumerate(tips):
        if i % 3 == 0:
            H.hung_lantern(e - V(0, 0, 1.5), rng, 3.0 + (i % 3) * 1.6, ((255, 196, 96), (255, 150, 90))[i % 2], 1.3)
    # the Trading Post at the foot of the stair
    placed(trading_a, rng, (-12, -23, 0), -14, 1.0, yard=False)
    H.board((14.4, -18.6, 6.4), 11, 2.2, "MARKET TREE", rng, size=1.2)
    for x in (10, 18.8):
        post(0.3, 5.6, (x, -18.4, 0), S.WOOD_DARK, rng, n=7)
    H.crate((-2.6, -18.5, 0), 2.0, rng, 20, fill=(232, 90, 70))
    H.barrel((-0.2, -18, 0), 1.0, 2.6, rng)
    H.player((4, -24, 0), 190)
    H.player(tuple(polar(14.6, 254, 10.8)), 170, shirt=(230, 120, 60))
    H.model("creature_giraffe_forge", (22, 6, 0), 30)


# The caravan (tents and wagons round the tree's roots) --------------------------------------------------------


def wagon(at, yaw, rng, colour, trim=GOLD):
    """A painted caravan wagon on four spoked wheels under a canvas hoop."""
    p = frame(at, yaw)
    box((4.6, 9.4, 0.4), p(0, 0, 2.6), S.WOOD_DARK, rng, yaw)
    for sx in (-1, 1):
        box((0.25, 9.4, 2.2), p(sx * 2.3, 0, 3.0), colour, rng, yaw, bevel=0.05)
        for j in range(5):
            prism([(-0.5, 0), (0, -0.7), (0.5, 0), (0, 0.7)], (0, 0, 0), 0.08, trim, rng).data.transform(Matrix.Translation(p(sx * 2.44, -3.6 + j * 1.8, 4.1)) @ Matrix.Rotation(math.radians(yaw), 4, "Z") @ Matrix.Rotation(math.radians(90 * sx), 4, "Y"))
        box((0.4, 9.8, 0.25), p(sx * 2.36, 0, 5.1), trim, rng, yaw)
    for i in range(8):  # the hoop of canvas
        y0, y1 = -4.6 + i * 1.15, -4.6 + (i + 1) * 1.15
        verts = []
        for y in (y0, y1):
            for j in range(9):
                a = math.pi * j / 8
                f = 1 + 0.03 * math.sin(i * 3.1 + y)
                verts.append(p(2.75 * f * math.cos(a), y, 5.2 + 3.9 * f * math.sin(a)))
        faces = [(j, j + 1, j + 10, j + 9) for j in range(8)]
        low = [v - V(0, 0, 0.14) for v in verts]
        tones = F.tone(H.CANVAS if i % 2 else colour)
        ob = F.mesh("hoop", verts + low, faces + [tuple(x + 18 for x in f[::-1]) for f in faces], tones, rng)
        H.righted(ob, tones, rng, p(0, (y0 + y1) / 2, 6.5))
    for sx in (-1, 1):
        for y in (-3.2, 3.2):
            b2 = names()
            H.ring(1.5, 1.9, (0, 0, -0.17), 0.34, S.WOOD_DARK, rng, n=20)
            for j in range(4):
                box((3.3, 0.22, 0.2), (0, 0, -0.1), trim, rng, j * 45)
            turn([(0.45, -0.3), (0.45, 0.3), (0, 0.4)], (0, 0, 0), trim, rng, n=10)
            m = Matrix.Translation(p(sx * 2.75, y, 1.9)) @ Matrix.Rotation(math.radians(yaw), 4, "Z") @ Matrix.Rotation(math.radians(90 * sx), 4, "Y")
            for ob in since(b2):
                ob.data.transform(m)
    for sx in (-0.9, 0.9):
        pipe([tuple(p(sx, -4.6, 2.7)), tuple(p(sx * 0.8, -9, 1.2))], [0.16, 0.12], S.WOOD, rng, n=6)
    H.hung_lantern(p(0, -5.0, 8.6), rng, 0.6, s=0.8)


def trader_rug(rng, at, yaw):
    """The trader's rug: cushions, pots, a chest of gems and eggs laid out."""
    p = frame(at, yaw)
    H.rug(at, 10, 7, rng, yaw)
    for i, (x, y, c) in enumerate(((-3.6, 2.2, H.CRIMSON), (-2.0, 2.6, H.PURPLE), (3.4, 2.2, H.TEAL))):
        turn([(0.7, 0), (1.0, 0.25), (0.9, 0.55), (0, 0.7)], p(x, y, 0.15), c, rng, n=14)
    box((2.4, 1.5, 1.2), p(0, 1.4, 0.15), S.WOOD, rng, yaw, bevel=0.05)
    for sx in (-0.9, 0, 0.9):
        box((0.2, 1.56, 1.24), p(sx, 1.4, 0.15), GOLD, rng, yaw)
    box((2.4, 1.5, 0.3), p(0, 2.0, 1.6), S.WOOD, rng, yaw, tilt=(-50, 0))
    for i in range(12):
        q = p(rng.uniform(-0.9, 0.9), 1.3 + rng.uniform(-0.4, 0.4), 1.35)
        lump(q, 0.22, GOLD, rng) if i % 2 else S.gem(q, q + V(0.1, 0, 0.5), 0.3, ((120, 230, 255), (255, 120, 200), (170, 255, 170))[i % 3], 0.8, rng)
    for i, e in enumerate(("oasis", "dusk", "ivory")):
        H.egg(e, p(-3 + i * 1.7, -1.6, 0.15), 1.5, yaw)
    H.pot(p(3.6, -1.4, 0.15), 0.8, H.BLUE, rng)
    H.pot(p(2.4, -2.2, 0.15), 0.5, H.TERRACOTTA, rng)


def caravan_a(rng):
    """Painted Wagons."""
    H.bell_tent((-13, 6, 0), 6.0, 5.4, 12.5, (H.CRIMSON, (222, 90, 70)), rng, yaw=20)
    H.bell_tent((12.6, 7, 0), 5.4, 5.0, 11.4, (H.BLUE, (86, 140, 210)), rng, yaw=-20)
    H.bell_tent((0, 13, 0), 5.0, 5.0, 10.8, (GOLD, (250, 206, 100)), rng)
    wagon((-14.6, -5.6, 0), 38, rng, H.TEAL)
    wagon((14.4, -5.2, 0), -36, rng, H.PURPLE)
    trader_rug(rng, (0, 0.4, 0), 0)
    H.awning((-5, 5.4, 8.6), (5, 5.4, 8.6), (5.4, -2.6, 7.0), (-5.4, -2.6, 7.0), ((176, 60, 100), GOLD, H.PURPLE), rng, n=9, sag=1.0)
    for x, y, h in ((-5, 5.4, 8.6), (5, 5.4, 8.6), (5.4, -2.6, 7.0), (-5.4, -2.6, 7.0)):
        post(0.2, h + 0.3, (x, y, 0), S.WOOD_DARK, rng, n=6)
        lump((x, y, h + 0.5), 0.3, GOLD, rng)
    for x in (-3, 0, 3):
        H.hung_lantern((x, -2.4, 6.9), rng, 0.5, ((255, 150, 90), (255, 200, 110), (190, 150, 255))[(x + 3) // 3], 0.8)
    H.board((0, -2.9, 8.3), 13.4, 1.8, "CARAVAN" if H.GAME else "WEEKLY TRADER", rng, size=1.05)  # no trader in the game yet
    bunting((-13, 6, 12.6), (0, 13, 11), 2, rng, H.PARTY, n=14, size=1.0)
    bunting((0, 13, 11), (12.6, 7, 11.6), 2, rng, H.PARTY, n=14, size=1.0)
    for x, y in ((-5.4, -8.6), (5.0, -8.8)):
        H.crate((x, y, 0), 1.8, rng, 15, fill=(232, 90, 70) if x < 0 else (250, 190, 70))
        H.sack((x + 1.9, y + 0.8, 0), 0.9, rng)
    H.model("creature_meerkat_sahara_forge" if os.path.exists(os.path.join(H.ASSETS, "creature_meerkat_sahara_forge.fbx")) else "creature_meerkat_star_forge", (0, 3.6, 0.2), 0, height=6)
    H.player((-6.6, -4.6, 0), 140)
    H.player((6.8, -5.4, 0), 215, shirt=(230, 120, 60))


def caravan_b(rng):
    """Elephant Caravan."""
    # a war elephant at rest carries the shop: a howdah with a tiled canopy
    H.model("creature_elephant_war_forge", (-4, 6.5, 0), 62)
    H.bell_tent((15.5, 8, 0), 6.0, 5.4, 12.5, ((90, 60, 150), (124, 84, 184)), rng, yaw=-24)
    H.bell_tent((-21, 9, 0), 5.2, 5.0, 11.2, (H.TEAL, (70, 170, 160)), rng, yaw=24)
    p = frame((-5.4, 7.2, 12.2), 62)
    box((6.0, 7.0, 0.5), p(0, 0, 0), S.WOOD, rng, 62)
    for sx in (-2.7, 2.7):
        for sy in (-3.2, 3.2):
            post(0.2, 4.8, p(sx, sy, 0.4), GOLD, rng, n=6)
        box((0.25, 6.8, 1.2), p(sx * 1.05, 0, 0.4), H.CRIMSON, rng, 62)
    S.roof(7.4, 8.4, 3.0, p(0, 0, 5.0), H.CRIMSON, rng, 62)
    S.roof(7.8, 8.8, 0.7, p(0, 0, 4.7), GOLD, rng, 62)
    turn([(0.0, 0), (0.5, 0.4), (0.5, 0.8), (0, 1.6)], p(0, 0, 7.8), GOLD, rng, n=10)
    for sx in (-1, 1):  # saddle cloths down its sides
        for i in range(5):
            S.flag(p(sx * 4.6, -2.8 + i * 1.4, 0.6), 1.35, 6.0, (H.CRIMSON, GOLD, H.TEAL, GOLD, H.CRIMSON)[i], rng, 62 + 90)
    for x, y in ((-3.6, 3.6), (3.6, -3.6)):
        H.hung_lantern(p(x * 0.8, y, 4.9), rng, 0.4, s=0.8)
    # the folding market at its feet
    H.awning((5.0, 4.0, 8.0), (14.0, -0.6, 8.0), (11.6, -6.6, 6.2), (2.0, -2.2, 6.2), (H.CRIMSON, H.CANVAS, GOLD), rng, n=9, sag=0.9)
    for x, y, h in ((5.0, 4.0, 8.0), (14.0, -0.6, 8.0), (11.6, -6.6, 6.2), (2.0, -2.2, 6.2)):
        post(0.2, h + 0.3, (x, y, 0), S.WOOD_DARK, rng, n=6)
        lump((x, y, h + 0.5), 0.3, GOLD, rng)
    trader_rug(rng, (8.0, -2.2, 0), -26)
    H.board((6.8, -5.2, 7.4), 11.6, 1.7, "WEEKLY TRADER", rng, -25, size=0.95)
    for x, y, s in ((-12, -4, 2.2), (-9.4, -5.4, 1.8), (-11.2, -6.6, 1.5)):
        H.crate((x, y, 0), s, rng, x * 7, fill=((232, 90, 70), (250, 190, 70), (130, 190, 80))[int(s * 10) % 3])
    H.sack((-7.8, -4.4, 0), 1.0, rng)
    H.barrel((-13.6, -6.2, 0), 1.0, 2.5, rng)
    H.model("creature_meerkat_star_forge", (9.6, 0.8, 0.2), -26, height=6)
    H.player((0.6, -5.4, 0), 140)
    H.player((13.4, -8.6, 0), 215, shirt=(230, 120, 60))


# The Trading Post ----------------------------------------------------------------------------------------------


def scales(at, rng, s=1.0):
    """A great golden balance, an egg on each pan."""
    at = Vector(at)
    turn([(1.0 * s, 0), (0.9 * s, 0.25 * s), (0.34 * s, 0.6 * s), (0.26 * s, 3.4 * s), (0.4 * s, 3.8 * s), (0.2 * s, 4.1 * s)], at, GOLD, rng, n=14)
    b = at + V(0, 0, 4.1 * s)
    pipe([tuple(b + V(-2.7 * s, 0, 0.45 * s)), tuple(b), tuple(b + V(2.7 * s, 0, -0.45 * s))], [0.14 * s, 0.24 * s, 0.14 * s], GOLD, rng, n=8)
    H.sun(tuple(b + V(0, -0.3 * s, 0.1 * s)), 0.9 * s, rng, rays=12)
    for sx, dz, e in ((-1, 0.45, "meadow"), (1, -0.45, "golden")):
        t = b + V(sx * 2.7 * s, 0, dz * s)
        pan = t - V(0, 0, 2.3 * s)
        for a in (0, 120, 240):
            pipe([tuple(t), tuple(pan + polar(1.1 * s, a))], [0.04 * s, 0.04 * s], H.GOLD_DARK, rng, n=4)
        turn([(0.4 * s, -0.3 * s), (0.9 * s, -0.15 * s), (1.2 * s, 0.1 * s), (1.05 * s, 0.06 * s), (0, -0.12 * s)], pan, GOLD, rng, n=18)
        H.egg(e, pan - V(0, 0, 0.1 * s), 1.6 * s)


def trading_a(rng, yard=True):
    """The Balance."""
    post(8.4, 0.35, (0, 0, 0), (206, 186, 150), rng, n=28, surface="rock", kind=S.PALE)
    for y, yaw in ((-1.6, 0), (3.2, 180)):  # a counter on each side: two players face each other
        box((8.4, 1.4, 2.6), (0, y, 0.35), S.WOOD, rng, bevel=0.06)
        for i in range(5):
            box((1.3, 1.5, 1.7), (-3.3 + i * 1.65, y, 0.75), (H.TEAL, GOLD)[i % 2], rng, bevel=0.05, chance=0.06)
        box((9.0, 2.0, 0.28), (0, y, 2.95), S.WOOD_DARK, rng)
    scales((0, 0.8, 0.35), rng, 1.35)
    for sx in (-1, 1):
        for y, h in ((-2.4, 8.4), (4.0, 8.4)):
            post(0.28, h, (sx * 5.2, y, 0.3), S.WOOD_DARK, rng, n=8)
            lump((sx * 5.2, y, h + 0.6), 0.4, GOLD, rng)
        H.hung_lantern((sx * 5.0, -3.2, 8.0), rng, 0.5, s=0.9)
        for i, e in enumerate((("wild", "safari"), ("dusk", "oasis"))[sx > 0]):
            H.egg(e, (sx * (2.4 + i * 1.3), -1.6, 3.23), 1.3)
    for y0, y1 in ((0.8, -4.4), (0.8, 6.0)):
        a, b, c, d = (-5.9, y0, 10.4), (5.9, y0, 10.4), (6.1, y1, 7.8), (-6.1, y1, 7.8)
        if y1 > y0:
            a, b, c, d = b, a, d, c
        H.awning(a, b, c, d, ((255, 181, 46), H.CANVAS), rng, n=11, sag=0.5)
    pipe([(-6.2, 0.8, 10.5), (6.2, 0.8, 10.5)], [0.2, 0.2], S.WOOD_DARK, rng, n=6)
    H.board((0, -4.7, 8.3), 12.4, 1.9, "TRADING POST", rng, size=1.1)
    for sx in (-2.2, 2.2):
        turn([(0.75, 0), (0.6, 0.2), (0.4, 1.4), (0.8, 1.6), (0.8, 1.85)], (sx, -4.2, 0.35), S.WOOD, rng, n=12)
        turn([(0.8, 0), (0.85, 0.16), (0.7, 0.34), (0, 0.4)], (sx, -4.2, 2.2), H.CRIMSON, rng, n=14)
    if yard:
        H.crate((-7.4, -1.4, 0.3), 2.0, rng, 14, fill=(250, 190, 70))
        H.barrel((7.2, -1.0, 0.3), 0.95, 2.5, rng)
        H.pot((7.6, -3.4, 0.2), 0.8, H.TEAL, rng)
        H.player((-6.6, -5.2, 0.1), 140)
        H.player((1.0, 5.6, 0.35), 10, shirt=(230, 120, 60))
        H.model("creature_jackal_forge", (10.4, -4.4, 0), -24)


def trading_b(rng):
    """The Two Doors."""
    post(9.6, 0.35, (0, 0, 0), (206, 186, 150), rng, n=28, surface="rock", kind=S.PALE)
    # two seats, yours and theirs, either side of a round table with a ring of light that lights when both agree
    turn([(1.0, 0), (0.8, 0.3), (0.7, 1.8), (2.6, 2.4), (3.0, 2.6), (3.0, 2.9), (2.6, 2.95), (0, 2.95)], (0, -1, 0.35), S.WOOD, rng, n=28)
    H.ring(2.1, 2.5, (0, -1, 3.28), 0.12, (120, 240, 140), rng, glow=2.4)
    for sx, e, c, seat in ((-1, "mythic", H.BLUE, (64, 110, 190)), (1, "legend", H.CRIMSON, (190, 60, 60))):
        H.egg(e, (sx * 1.2, -1, 3.3), 1.6)
        q = frame((sx * 5.2, -1, 0.35), -90 * sx)  # a carved throne facing the table
        yaw = -90 * sx
        box((2.6, 2.4, 1.4), q(0, 0, 0), S.WOOD, rng, yaw, bevel=0.1)
        box((2.3, 2.1, 0.4), q(0, 0, 1.4), seat, rng, yaw, bevel=0.15)
        box((2.8, 0.5, 5.2), q(0, 1.2, 0), S.WOOD_DARK, rng, yaw, bevel=0.1)
        box((2.1, 0.2, 3.0), q(0, 0.95, 1.8), seat, rng, yaw, bevel=0.08)
        lump(q(0, 1.2, 5.6), 0.7, GOLD, rng)
        H.banner(V(sx * 7.0, 3.8, 10.6), 3.6, 7.4, c, rng, emblem="paw")
        H.tusk((sx * 7.6, 3.6, 0.3), (sx * 1.0, 3.2, 15.6), (sx * 4.2, 0, 0.5), 0.95, rng, bands=(0.12, 0.45))
        turn([(1.3, 0), (1.2, 1.0), (1.0, 1.2)], (sx * 7.6, 3.6, 0.3), IRON, rng, n=12)
        H.brazier((sx * 8.2, -4.6, 0.2), rng, h=2.8, s=0.7, metal=H.GOLD_DARK)
    H.board((0, 2.6, 8.6), 12.4, 2.0, "TRADING POST", rng, size=1.15)
    for sx in (-4.6, 4.6):
        H.rope((sx, 2.8, 9.5), (sx * 0.7, 3.2, 13.0), 0.1, rng)
    H.sun((0, 2.8, 12.6), 2.1, rng, rays=16)
    scales((0, 3.4, 0.35), rng, 0.95)
    H.player((-11.4, -2.6, 0), 110)
    H.player((6.4, -5.4, 0), 200, shirt=(230, 120, 60))


# The Egg Sanctuary (a round 54 across, the twelve eggs at 17) ---------------------------------------------------


LOCKED = 5  # the eggs from this one on stand under glass in the pictures


def egg_stand(at, rng, rgb=MARBLE, trim=GOLD, h=3.0):
    at = Vector(at)
    turn([(1.9, 0), (1.9, 0.35), (1.4, 0.6), (1.1, h - 0.9), (1.5, h - 0.4), (1.75, h - 0.2), (1.75, h)], at, rgb, rng, n=20, kind=S.PALE)
    turn([(1.78, 0), (1.86, 0.08), (1.86, 0.2), (1.78, 0.26)], at + V(0, 0, h - 0.24), trim, rng, n=24)


def dome(at, r, h, rng):
    """A glass dome with a gold foot and knob, over an egg that is still locked."""
    if H.GAME:
        return  # glass parts in World.luau
    prof = [(r, 0), (r, h * 0.45)] + [(r * math.cos(math.radians(a)), h * 0.45 + h * 0.5 * math.sin(math.radians(a))) for a in (20, 40, 60, 78)] + [(0, h * 0.95)]
    H.glass(k.lathe(prof, tuple(at), n=24))
    turn([(r + 0.02, 0), (r + 0.14, 0.04), (r + 0.14, 0.24), (r + 0.02, 0.28)], at, GOLD, rng, n=24)
    lump(Vector(at) + V(0, 0, h * 0.95 + 0.14), 0.24, GOLD, rng)


def sanctuary_a(rng):
    """Sun Temple."""
    for r, z in ((28, 0.0), (26.6, 0.5), (25.2, 1.0)):
        post(r - 0.05, 0.5, (0, 0, z), (212, 204, 190), rng, n=72, kind=S.PALE)
        H.paving(r - 2.2, r, z, 0.52, rng, ((232, 226, 214), (220, 212, 198)))
    H.paving(13, 23, 1.48, 0.14, rng, ((240, 234, 222), (226, 218, 202), (246, 242, 232)))
    H.paving(5.6, 11.6, 1.48, 0.14, rng, ((244, 214, 140), (236, 200, 120)))
    for i in range(48):
        slab(11.7, 12.9, i * 7.5 + 0.3, i * 7.5 + 7.2, 1.5, 0.16, (H.TEAL, GOLD, MARBLE)[i % 3], rng, chance=0.05)
    for i in range(12):
        a = -90 + 30 + i * 300 / 11  # a gap at the front where the avenue comes in
        q = polar(17.5, a, 1.6)
        egg_stand(q, rng)
        e = H.EGG_IDS[i]
        H.egg(e, q + V(0, 0, 3.0), 3.6, a + 90)
        if i >= LOCKED:
            dome(q + V(0, 0, 3.0), 1.62, 5.0, rng)
        p = frame(q, a + 90 + 0)
        box((1.5, 0.12, 0.6), polar(15.75, a, 2.0), GOLD, rng, a + 90)
    for i in range(14):  # the colonnade and its ring of stone
        a = -90 + 24 + i * 312 / 13
        H.column(tuple(polar(23.6, a, 1.5)), 15, 1.15, rng)
    for i in range(26):
        a = -90 + 24 + i * 12
        slab(22.2, 25.0, a + 0.1, a + 11.9, 16.5, 1.5, (236, 230, 216), rng, kind=S.PALE, step=3, chance=0.06)
        slab(22.0, 25.3, a, a + 12, 18.0, 0.5, GOLD, rng, step=3, chance=0.05)
        if i % 2 == 0:
            q = polar(21.95, a + 6, 17.2)
            b2 = names()
            H.sun((0, 0, 0), 0.8, rng, rays=10)
            for ob in since(b2):
                ob.data.transform(Matrix.Translation(q) @ Matrix.Rotation(math.radians(a + 6 + 90 + 180), 4, "Z") @ Matrix.Rotation(math.pi, 4, "Z"))
    for a in (-90 + 24, -90 - 24):
        H.model("creature_lion_forge", polar(24, a, 18.4), 0, length=6.4, stone=(238, 222, 180), rng=rng)
    # the flame on a lotus of gold
    turn([(4.6, 0), (4.4, 0.5), (3.0, 0.8), (1.6, 2.4), (2.2, 3.2), (2.6, 3.4)], (0, 0, 1.6), MARBLE, rng, n=28, kind=S.PALE)
    for ring, (n, r, h) in enumerate(((10, 3.8, 1.6), (8, 2.8, 2.6))):
        for i in range(n):
            b = polar(1.2, i * 360 / n + ring * 20, 4.6)
            S.shard(b, polar(r, i * 360 / n + ring * 20, 4.8 + h), 1.8, 0.6, GOLD if ring else (255, 210, 110), rng, face=(0, 0, 1))
    H.fire((0, 0, 5.4), 2.0, rng)
    for sx in (-1, 1):
        H.banner(tuple(polar(26.4, -90 + sx * 24, 14.5)), 3.4, 8.4, H.TEAL, rng, sx * 24, emblem="sun")
        H.brazier((sx * 8.6, -28, 0), rng, h=4.0, metal=H.GOLD_DARK)
        flowers((sx * 13, -27, 0.05), rng, 14, 2.2)
    H.board((0, -24.4, 15.2), 18.5, 2.8, "EGG SANCTUARY", rng, size=1.6, rgb=(52, 112, 116))
    for sx in (-1, 1):
        pipe([tuple(polar(23.6, -90 + sx * 24, 17.4)), (sx * 8.6, -23.9, 16.2)], [0.16, 0.16], GOLD, rng)
    H.player((-2.4, -12.6, 1.6), 180)
    H.player((3.4, -30, 0), 175, shirt=(230, 120, 60))


def shell_half(at, r, h, rng, rgb, a0, a1, teeth=12, tilt=None):
    """Part of a giant broken eggshell, from angle a0 to a1, with a ragged top."""
    n, rows = teeth * 2, 12
    out_, in_ = [], []
    for j in range(rows + 1):
        t = j / rows
        for i in range(n + 1):
            a = a0 + (a1 - a0) * i / n
            zz = t
            edge = math.sin(math.pi * i / n)
            if j == rows:
                zz = t + (0.06 if i % 2 else -0.07) * (1 + 0.6 * rng.random())
            zz *= 0.55 + 0.45 * max(0.0, edge) ** 0.7
            ph = math.pi * (0.36 + 0.5 * zz)
            rr = r * max(0.0, math.sin(ph)) ** 0.85
            z = h * zz
            out_.append(polar(rr, a, z) + Vector(at))
            in_.append(polar(rr - 0.5, a, z) + Vector(at))
    w = n + 1
    N = len(out_)
    faces = []
    for j in range(rows):
        for i in range(n):
            q = j * w + i
            faces.append((q, q + 1, q + w + 1, q + w))
            faces.append((N + q, N + q + w, N + q + w + 1, N + q + 1))
    for i in range(n):
        q = rows * w + i
        faces.append((q, q + 1, N + q + 1, N + q))
    for j in range(rows):
        for q in (j * w, j * w + n):
            faces.append((q, q + w, N + q + w, N + q))
    ob = F.mesh("shell", out_ + in_, faces, F.tone(rgb, S.PALE), rng, surface="shell", chance=0.06)
    H.coarse(ob, 0.22)


def sanctuary_b(rng):
    """The Great Nest."""
    for r, z in ((28, 0.0), (26.2, 0.5)):
        post(r, 0.5, (0, 0, z), (206, 182, 146), rng, n=60, kind=S.PALE, surface="rock")
    H.paving(4, 20, 0.95, 0.16, rng, ((232, 206, 160), (220, 190, 142), (240, 218, 178)))
    # the nest: boughs woven round, open to the front
    for i in range(150):
        a = -90 + 26 + rng.uniform(0, 308)
        span = rng.uniform(16, 34)
        if a + span > 270 - 24:
            span = 270 - 24 - a
        if span < 6:
            continue
        r, z = rng.uniform(20.6, 24.6), 0.8 + rng.random() ** 1.2 * 5.2
        r += (z - 1) * 0.35
        pts = [polar(r + math.sin(j * 1.3 + i) * 0.6, a + span * j / 5, z + math.sin(j * 1.9 + i * 2) * 0.7) for j in range(6)]
        w = rng.uniform(0.35, 0.75)
        pipe([tuple(q) for q in pts], [w * 0.5, w, w, w, w, w * 0.35], ((150, 108, 70), (176, 134, 90), (122, 86, 58), (194, 156, 104))[i % 4], rng, n=6, surface="fur")
    for i in range(36):
        a = -90 + 28 + rng.uniform(0, 304)
        q = polar(25.4, a, rng.uniform(1.5, 5.5))
        S.shard(q, q + polar(rng.uniform(2, 3.6), a + rng.uniform(-30, 30), rng.uniform(0, 2)), 0.9, 0.2, ((118, 170, 70), (150, 190, 84), (94, 148, 64))[i % 3], rng, face=(0, 0, 1))
    shell_half((0, 1.5, 0.8), 22.4, 25, rng, (250, 236, 208), 8, 172, 13)
    for i in range(9):  # gold flecks climbing the shell
        a, z = 24 + i * 16.5, 8 + (i * 7) % 11
        lump(polar(22.2 * math.sin(math.pi * (0.36 + 0.5 * (z - 0.8) / 25)) ** 0.85 - 0.4, a, z) + V(0, 1.5, 0), (0.7, 0.7, 0.9), GOLD, rng)
    for x, y, s, t in ((-12, -21, 3.4, 30), (12.4, -20.6, 2.8, -25), (16.6, -18.8, 1.8, 20)):
        shell_half((x, y, 0.9), s, s * 1.0, rng, (250, 236, 208), 0, 359, 7)
    for i in range(12):
        a = -90 + 34 + i * 292 / 11
        q = polar(15.6, a, 1.1)
        for j in range(5):  # a stand of driftwood fingers holding a little nest
            H.limb([q + polar(1.6, j * 72), q + polar(0.6, j * 72 + 20, 1.6), q + polar(1.5, j * 72 + 40, 3.1)], 0.32, 0.14, rng, (150, 108, 70), n=6, steps=5)
        for j in range(3):
            turn([(1.1, 0), (1.5, 0.16), (1.5, 0.4), (1.1, 0.5)], q + V(0, 0, 2.5 + j * 0.16), ((176, 134, 90), (150, 108, 70), (194, 156, 104))[j], rng, n=12)
        H.egg(H.EGG_IDS[i], q + V(0, 0, 2.8), 3.5, a + 90)
        if i >= LOCKED:
            dome(q + V(0, 0, 2.9), 1.75, 5.0, rng)
    # a lamp of amber where the flame was
    turn([(3.4, 0), (3.6, 0.5), (2.6, 0.9), (1.6, 1.6)], (0, 0, 1.1), (206, 182, 146), rng, n=16, surface="rock", kind=S.PALE)
    for j in range(7):
        H.limb([polar(2.2, j * 51, 1.4), polar(2.0, j * 51 + 14, 3.2), polar(0.9, j * 51 + 30, 5.6)], 0.4, 0.14, rng, (150, 108, 70), n=6, steps=6)
    neon(k.ico(1.0, loc=(0, 0, 4.6), scale=(1.5, 1.5, 2.0), subdiv=3), (255, 178, 64), 2.6)
    for sx in (-1, 1):
        H.tusk((sx * 11.4, -24.6, 0.8), (sx * 2.4, -26.4, 14.0), (sx * 4.4, 0, 1.0), 1.2, rng, bands=(0.1, 0.4))
        H.hung_lantern((sx * 8.4, -25.8, 11.4), rng, 1.0, s=1.2)
        flowers((sx * 14.6, -25, 0.05), rng, 14, 2.0)
    H.board((0, -26.2, 11.6), 16.6, 2.5, "EGG SANCTUARY", rng, size=1.4)
    for sx in (-5.6, 5.6):
        H.rope((sx, -26.1, 12.8), (sx * 0.6, -26.2, 14.2), 0.2, rng)
    H.player((-2.4, -11.6, 1.1), 180)
    H.player((3.6, -30, 0), 175, shirt=(230, 120, 60))


# The Hall of Fame (the avenue, 32 long and 12 wide; four pedestals) --------------------------------------------


BEST = (("creature_lion_sun_forge", "1"), ("creature_rhino_crystal_forge", "2"), ("creature_flamingo_phoenix_forge", "3"), ("creature_jackal_sphinx_forge", "4"))


def fame_a(rng):
    """Avenue of Champions."""
    box((13, 40, 0.3), (0, 0, 0), (206, 196, 176), rng, kind=S.PALE)
    for i in range(16):
        for j in range(4):
            box((2.9, 2.4, 0.14), (-4.5 + j * 3.0, -18.75 + i * 2.5, 0.3), ((232, 224, 206), (220, 210, 190), (240, 234, 220))[(i * 3 + j) % 3], rng, chance=0.1, kind=S.PALE)
    box((1.6, 40, 0.1), (0, 0, 0.42), GOLD, rng, chance=0.04)
    for n, (name, place) in enumerate(BEST):
        sx, y = (-1, 1)[n % 2], (-8.5, 7.5)[n // 2]
        x = sx * 10.4
        big = 1.18 if n == 0 else 1.0
        for r, z, h in ((4.6, 0, 0.6), (4.0, 0.6, 0.5), (3.5, 1.1, 2.0 * big + 0.4)):
            post(r, h, (x, y, z), MARBLE, rng, n=8, kind=S.PALE, rot=(0, 0, 22.5))
        top = 1.5 + 2.0 * big
        turn([(3.6, 0), (3.95, 0.2), (3.95, 0.55), (3.5, 0.7)], (x, y, top), GOLD, rng, n=32)
        H.model(name, (x, y, top + 0.7), -sx * 72, length=8.6 * big)
        p = frame((x - sx * 3.5, y, 0), -sx * 90)
        box((2.6, 0.2, 1.5), p(0, 0, 1.4), GOLD, rng, -sx * 90, bevel=0.08)
        words(place, p(0, -0.2, 2.2), 1.5, (110, 66, 20), yaw=-sx * 90, glow=0.1)
        post(0.34, 13.5, (x + sx * 4.0, y, 0), GOLD, rng, n=10)
        lump((x + sx * 4.0, y, 13.8), 0.6, GOLD, rng)
        H.banner(V(x + sx * 3.4, y - 0.4, 12.8), 4.6, 8.8, (H.CRIMSON, H.BLUE, H.PURPLE, H.TEAL)[n], rng, -sx * 38, emblem="sun")
    for y in (-19.5, 19.0):  # an arch of laurel at either end
        for sx in (-1, 1):
            H.column((sx * 8.4, y, 0), 13, 1.0, rng)
        for i in range(27):
            a = i * 180 / 26
            q = V(8.2 * math.cos(math.radians(a)), y, 13 + 4.6 * math.sin(math.radians(a)))
            t = V(-math.sin(math.radians(a)), 0, math.cos(math.radians(a))) * (1 if a < 90 else -1)
            for s in (-1, 1):
                S.shard(q, q + t * 1.5 + V(math.cos(math.radians(a)), s * 0.4, math.sin(math.radians(a))) * s * 0.9, 0.62, 0.2, GOLD if i % 2 else (255, 214, 110), rng)
        pipe([(8.2 * math.cos(math.radians(a)), y, 13 + 4.6 * math.sin(math.radians(a))) for a in range(0, 181, 12)], [0.28] * 16, H.GOLD_DARK, rng, n=7)
        if y < 0:
            H.board((0, y - 0.4, 13.4), 14.2, 2.4, "HALL OF FAME", rng, size=1.4, rgb=(150, 60, 56))
            H.sun((0, y - 0.5, 18.4), 2.0, rng)
    for y in (-14.5, -0.5, 14):
        for sx in (-1, 1):
            turn([(0.9, 0), (1.3, 1.0), (1.2, 1.3)], (sx * 7.7, y, 0.2), H.TERRACOTTA, rng, n=12)
            S.bush((sx * 7.7, y, 1.1), rng, 0.9, (86, 150, 72))
            flowers((sx * 7.7, y, 1.5), rng, 7, 0.8)
    H.player((-1.4, -13, 0.5), 175)
    H.player((1.8, -2, 0.5), 160, shirt=(230, 120, 60))


def fame_b(rng):
    """The Victors' Stand."""
    for r, z in ((21, 0.0), (19.4, 0.45)):
        before = names()
        slab(0.1, r, 0, 180, z, 0.45, (222, 212, 192), rng, step=5, kind=S.PALE)
    box((42, 12, 0.45), (0, -6, 0), (214, 204, 184), rng, kind=S.PALE)
    for i in range(14):
        for j in range(4):
            box((2.8, 2.7, 0.12), (-19.5 + i * 3, -10.4 + j * 2.9, 0.45), ((232, 224, 206), (220, 210, 190), (240, 234, 220))[(i * 5 + j) % 3], rng, chance=0.1, kind=S.PALE)
    # the wall: a half round of carved stone, a great sun in its middle
    for i in range(18):
        a = 6 + i * 168 / 18
        h = 9 + 8 * math.sin(math.radians(a)) ** 2
        slab(19.4, 21.6, a + 0.2, a + 168 / 18 - 0.2, 0.4, h, (214, 184, 140) if i % 2 else (204, 172, 128), rng, kind=S.PALE, surface="rock", step=3)
        slab(19.0, 22.0, a, a + 168 / 18, h + 0.4, 0.7, GOLD, rng, step=3, chance=0.04)
    H.sun((0, 18.6, 13.4), 7.6, rng, rays=24)
    for n, (x, y, h, l) in enumerate(((0, 7.5, 6.2, 13), (-10, 5.2, 4.6, 10.5), (10, 5.2, 3.6, 9.5), (0, -3.2, 1.8, 9))):
        if n == 3:
            x, y = 17.2, -2.6
        w = 4.9 if n == 0 else 4.1
        post(w + 0.5, 0.5, (x, y, 0.5), (206, 196, 176), rng, n=12, kind=S.PALE)
        post(w, h - 0.5, (x, y, 1.0), MARBLE, rng, n=12, kind=S.PALE)
        col = ((255, 196, 60), (206, 214, 226), (206, 138, 84), (150, 170, 120))[n]
        turn([(w, 0), (w + 0.3, 0.15), (w + 0.3, 0.6), (w - 0.2, 0.75)], (x, y, h + 0.3), col, rng, n=36)
        H.model(BEST[n][0], (x, y, h + 1.0), (0, 24, -46, -30)[n], length=l)
        box((3.0, 0.4, 2.2), (x, y - w - 0.05, 1.0 + (h - 1) * 0.35), col, rng, bevel=0.1)
        words(BEST[n][1], (x, y - w - 0.36, 2.1 + (h - 1) * 0.35), 2.0, (90, 54, 20), glow=0.1)
    for sx in (-1, 1):
        H.banner(tuple(polar(18.6, 90 + sx * 38, 13.6)), 4.0, 9.6, H.CRIMSON, rng, sx * 38, emblem="paw")
        H.banner(tuple(polar(18.6, 90 + sx * 62, 10.6)), 3.6, 7.6, H.BLUE, rng, sx * 62, emblem="moon")
        H.brazier((sx * 20.4, -9.6, 0.4), rng, h=4.6, s=1.1, metal=H.GOLD_DARK)
        H.model("creature_lion_forge", (sx * 18.4, 2.5 if sx < 0 else 5.6, 0.9), -sx * 20, length=6.5, stone=(232, 206, 162), rng=rng)
    H.board((-13, -12.4, 1.8), 13.5, 2.2, "HALL OF FAME", rng, size=1.3, rgb=(150, 60, 56))
    for sx in (-18.4, -7.6):
        post(0.28, 1.2, (sx, -12.3, 0), S.WOOD_DARK, rng, n=6)
    H.player((-5.4, -6, 0.55), 180)
    H.player((4.6, -8, 0.55), 170, shirt=(230, 120, 60))


# The smaller pieces ---------------------------------------------------------------------------------------------


def gifts(rng):
    """Daily Gifts: the stall is an open present."""
    post(8.6, 0.35, (0, 0, 0), (206, 186, 150), rng, n=28, surface="rock", kind=S.PALE)
    RED_, CREAM = (206, 56, 64), (255, 240, 214)
    box((10.4, 0.5, 6.6), (0, 3.2, 0.35), RED_, rng, bevel=0.08, chance=0.03)
    for sx in (-1, 1):
        box((0.5, 6.2, 6.6), (sx * 5.0, 0.2, 0.35), RED_, rng, bevel=0.08, chance=0.03)
        box((0.56, 1.5, 6.64), (sx * 5.0, 0.2, 0.35), GOLD, rng, chance=0.03)
        for y in (-2.6, 3.0):
            box((0.7, 0.7, 6.9), (sx * 5.0, y, 0.35), (176, 40, 52), rng, bevel=0.06)
    box((10.0, 1.6, 2.7), (0, -2.3, 0.35), RED_, rng, bevel=0.08, chance=0.03)
    box((1.6, 1.7, 2.72), (0, -2.3, 0.35), GOLD, rng, chance=0.03)
    box((10.8, 2.2, 0.34), (0, -2.3, 3.05), CREAM, rng, bevel=0.06, chance=0.03)
    # the lid, lifted: a canopy with its ribbon and a bow on top
    box((12.4, 9.0, 1.5), (0, -0.2, 7.5), (222, 70, 76), rng, tilt=(5, 0), bevel=0.15, chance=0.03)
    box((1.9, 9.14, 1.56), (0, -0.2, 7.48), GOLD, rng, tilt=(5, 0), chance=0.03)
    box((12.54, 1.9, 1.56), (0, -0.2, 7.48), GOLD, rng, tilt=(5, 0), chance=0.03)
    for sx in (-1, 1):
        pts = [(0, 0, 9.0), (sx * 1.6, 0, 11.4), (sx * 3.8, 0, 11.8), (sx * 4.0, 0, 10.2), (sx * 1.8, 0, 9.4), (0, 0, 9.0)]
        sm = k.spline(pts, [0.5, 0.62, 0.7, 0.66, 0.6, 0.5], 14)
        S.paint(k.tube([tuple(q) for q, _ in sm], [r for _, r in sm], n=8), GOLD, rng, chance=0.05)
        S.shard((0, -0.3, 9.4), (sx * 3.0, -2.6, 8.9), 1.3, 0.25, GOLD, rng, face=(0, 0, 1))
    lump((0, 0, 9.4), (0.95, 0.95, 0.8), (255, 214, 110), rng)
    for i in range(5):
        H.parcel((-4.0 + i * 2.0, -2.3, 3.4), (1.1, 0.9, 1.3, 0.9, 1.1)[i], (1.0, 1.3, 0.9, 1.2, 1.0)[i], H.PARTY[i], rng, (S.WHITE, GOLD)[i % 2], i * 9)
    for i in range(7):  # the week on the back wall, a window a day
        x = -3.9 + i * 1.3
        neon(box((1.14, 0.2, 1.5), (x, 2.9, 4.3), CREAM, rng, bevel=0.05), (255, 226, 176) if i < 6 else (255, 206, 90), 0.0)
        words("1234567"[i], (x, 2.72, 5.1), 0.8, (190, 60, 60) if i != 6 else (190, 130, 20), glow=0.2)
    H.board((0, -5.0, 8.1), 10.4, 1.7, "DAILY GIFTS", rng, size=1.05, rgb=(64, 130, 90), ink=S.WHITE)
    for sx in (-1, 1):
        H.hung_lantern((sx * 5.8, -4.6, 7.5), rng, 0.4, s=0.8)
        H.parcel((sx * 6.8, -1.6, 0.3), 2.2, 2.0, H.PARTY[2 if sx < 0 else 4], rng, GOLD, sx * 16)
        H.parcel((sx * 6.6, -3.8, 0.3), 1.2, 1.1, H.PARTY[1 if sx < 0 else 3], rng, S.WHITE, sx * 30)
    H.model("creature_meerkat_forge", (3.3, 0.6, 0.35), -14, height=5.0)
    H.player((-9.0, -5.4, 0.1), 130)


def notice(rng):
    """The notice board: thatch, carved posts, papers pinned round the sheet the game writes on."""
    for sx in (-1, 1):
        H.trunk([(sx * 4.4, 0, 0, 0.9, 0.16), (sx * 4.4, 0, 0.8, 0.5, 0.1), (sx * 4.4, 0, 9.0, 0.42, 0.06)], rng, H.BARK_DARK, n=12, flutes=4)
        H.boulder((sx * 4.9, -0.4, 0.2), (1.0, 0.8, 0.6), (186, 168, 140), rng, f=0.8)
        flowers((sx * 5.6, -0.8, 0), rng, 9, 0.9)
        H.hung_lantern((sx * 5.6, -0.7, 8.4), rng, 0.5, s=0.8)
        pipe([(sx * 4.4, 0, 8.5), (sx * 5.7, -0.7, 8.5)], [0.14, 0.1], S.WOOD_DARK, rng, n=5)
    box((8.6, 0.4, 5.4), (0, 0, 2.2), S.WOOD, rng, bevel=0.06)
    for z in (1.9, 7.5):
        box((9.2, 0.6, 0.45), (0, 0, z), S.WOOD_DARK, rng, bevel=0.06)
    box((7.4, 0.1, 4.2), (0, -0.26, 2.8), (246, 234, 206), rng, chance=0.03, kind=S.PALE)
    if not H.GAME:
      words("RAINBOW OF THE MONTH", (0, -0.34, 6.4), 0.46, (190, 60, 80), depth=0.04)
      words("The Rainbow Lion!", (0, -0.34, 5.75), 0.5, (70, 48, 30), depth=0.04)
      words("DAILY WHEEL: one free spin a day", (0, -0.34, 4.7), 0.34, (70, 48, 30), depth=0.04)
      words("WAVES: every 10th wave is a boss", (0, -0.34, 4.1), 0.34, (70, 48, 30), depth=0.04)
    for x in () if H.GAME else (-2.7, 2.7):
        H.paw((x, -0.3, 3.4), 0.5, rng, (226, 140, 70), h=0.05, upright_=True)
    box((7.4, 0.1, 4.2), (0, 0.26, 2.8), (246, 234, 206), rng, chance=0.03, kind=S.PALE)  # a sheet on its back too: players arrive there
    for i in range(46 if H.GAME else 92):  # thatch: long straws in two overlapping rows a side
        for side in (-1, 1):
            for row, (y0, z0, y1, z1) in enumerate(((0.0, 10.5, 1.1, 9.4), (0.7, 9.8, 2.1, 8.3))):
                x = -5.4 + i * (0.24 if H.GAME else 0.12) + rng.uniform(-0.1, 0.1)
                S.shard((x, side * y0, z0), (x + rng.uniform(-0.15, 0.15), side * y1 * rng.uniform(0.92, 1.1), z1 - rng.uniform(0, 0.25)), 0.34, 0.2, ((214, 178, 104), (196, 156, 86), (228, 196, 124))[rng.randrange(3)], rng, at=0.7)
    for side in (-1, 1):  # the thatch's bed
        H.F.mesh("bed", [(-5.4, 0, 10.4), (5.4, 0, 10.4), (5.5, side * 1.9, 8.5), (-5.5, side * 1.9, 8.5), (-5.4, 0, 10.1), (5.4, 0, 10.1), (5.5, side * 1.9, 8.25), (-5.5, side * 1.9, 8.25)], [(0, 1, 2, 3), (7, 6, 5, 4), (0, 4, 5, 1), (1, 5, 6, 2), (2, 6, 7, 3), (3, 7, 4, 0)], F.tone((196, 156, 86)), rng)
    pipe([(-5.6, 0, 10.5), (5.6, 0, 10.5)], [0.34, 0.34], (176, 134, 80), rng, n=7)
    box((6.8, 0.3, 1.1), (0, -2.1, 7.7), S.WOOD_DARK, rng, bevel=0.08)
    words("NOTICE BOARD", (0, -2.34, 8.25), 0.72, GOLD, glow=0.15)
    H.player((6.6, -4.0, 0), 130)


def top100(rng):
    """The top-100 board: a slab of stone between two tusks under a crown."""
    for r, z in ((9.6, 0.0), (8.6, 0.4)):
        post(r, 0.4, (0, 0, z), (206, 186, 150), rng, n=32, surface="rock", kind=S.PALE)
    box((15.4, 1.3, 10.4), (0, 0, 0.8), (198, 170, 132), rng, bevel=0.25, surface="rock", kind=S.PALE)
    for x, w, z, h in ((0, 14.6, 1.1, 0.35), (0, 14.6, 10.5, 0.35)):
        box((w, 1.5, h), (x, 0, z), GOLD, rng, chance=0.04)
    for sx in (-7.15, 7.15):
        box((0.35, 1.5, 9.7), (sx, 0, 1.1), GOLD, rng, chance=0.04)
    box((13.6, 0.2, 7.2), (0, -0.66, 1.7), (64, 44, 56), rng, chance=0.03)
    words("BEST WAVES", (0, -0.84, 9.7), 1.15, (255, 214, 110), glow=0.6)
    for c in range(0 if H.GAME else 4):
        for i in range(10):
            z = 8.2 - i * 0.66
            lit = c == 0 and i < 3
            rgb = ((255, 204, 70), (214, 222, 234), (222, 150, 96))[i] if lit else (226, 210, 190)
            words(str(c * 25 + i + 1), (-6.2 + c * 3.4, -0.8, z), 0.42, rgb, depth=0.05, glow=0.4)
            box((1.5 + (i * 7 + c * 3) % 5 * 0.16, 0.05, 0.2), (-4.7 + c * 3.4, -0.78, z - 0.1), rgb, rng, chance=0.02)
    for sx in (-1, 1):
        H.tusk((sx * 8.6, 0.2, 0.6), (sx * 4.6, -0.2, 15.2), (sx * 3.0, 0, 1.2), 0.95, rng, bands=(0.1, 0.4, 0.62))
        turn([(1.4, 0), (1.3, 0.8), (1.05, 1.1)], (sx * 8.6, 0.2, 0.4), IRON, rng, n=12)
        H.brazier((sx * 8.8, -4.0, 0.2), rng, h=2.6, s=0.7, metal=H.GOLD_DARK)
    H.ring(1.7, 2.1, (0, 0, 11.2), 1.1, GOLD, rng, n=24, chance=0.05)
    for i in range(8):
        q = polar(1.9, i * 45, 12.2)
        S.shard(q, q + polar(0.5, i * 45, 2.4), 1.0, 0.3, GOLD, rng, face=tuple(polar(1, i * 45)))
        neon(k.ico(0.26, loc=tuple(polar(2.15, i * 45 + 22.5, 11.85)), subdiv=2), ((255, 80, 100), (90, 200, 255))[i % 2], 1.6)
    H.player((-11.6, -4.4, 0.0), 140)
    H.player((6.4, -7.4, 0.1), 200, shirt=(230, 120, 60))


def camp(rng):
    """The campfire where players arrive."""
    H.paving(0.8, 10.6, 0.0, 0.16, rng, ((222, 196, 150), (208, 180, 134), (232, 208, 166)))
    for i in range(14):
        q = polar(3.0, i * 360 / 14, 0.3)
        H.boulder(tuple(q), (0.85, 0.75, 0.7), (150, 140, 130), rng, f=0.8)
    post(2.5, 0.14, (0, 0, 0.14), (62, 50, 48), rng, n=16)
    for i in range(7):
        a = i * 51.4
        pipe([tuple(polar(2.0, a, 0.3)), tuple(polar(0.2, a + 20, 3.6))], [0.38, 0.26], ((112, 78, 50), (90, 60, 42))[i % 2], rng, n=7)
    H.fire((0, 0, 0.5), 1.9, rng)
    for i in range(0 if H.GAME else 12):
        q = polar(rng.uniform(0.3, 1.8), i * 30, rng.uniform(5, 9))
        neon(k.ico(0.1, loc=tuple(q), subdiv=1), (255, 190, 80), 5.0)
    for i in range(4):  # split logs carved with a paw, a cushion on each end
        a = i * 90 + 45
        p = frame(polar(7.4, a, 0.1), a - 90)
        pipe([tuple(p(-2.8, 0, 0.8)), tuple(p(2.8, 0, 0.8))], [0.85, 0.85], S.WOOD, rng, n=10)
        box((5.2, 1.3, 0.2), p(0, 0, 1.4), (190, 144, 92), rng, a - 90)
        for sx in (-1.5, 1.5):
            turn([(0.7, 0), (0.85, 0.12), (0.7, 0.3), (0, 0.36)], p(sx, 0, 1.6), H.PARTY[(i + (sx > 0)) % 5], rng, n=14)
        for sx in (-1.8, 1.8):
            post(0.6, 0.5, p(sx, 0, 0), S.WOOD_DARK, rng, n=7)
    for i, a in enumerate((0, 90, 180)):  # totems of the animals at the edge of the light
        q = polar(11.0, a)
        for j, rgb in enumerate((H.TERRACOTTA, H.TEAL, GOLD)):
            turn([(0.9, 0), (1.05, 0.2), (1.05, 1.7), (0.9, 1.9)], q + V(0, 0, j * 1.9), rgb, rng, n=12)
            f = frame(q + V(0, 0, j * 1.9 + 1.1), a + 90)
            for sx in (-0.4, 0.4):
                lump(f(sx, 1.0, 0.25), 0.2, S.INK, rng)
            S.shard(f(0, 0.95, 0.1), f(0, 1.5, -0.3), 0.5, 0.4, IVORY_, rng)
        H.brazier(tuple(q + V(0, 0, 5.7)), rng, h=0.6, s=0.7, metal=H.GOLD_DARK)
    H.model("creature_meerkat_forge", (5.6, 1.8, 0.2), -70)
    H.model("creature_meerkat_star_forge", (0.4, 7.6, 0.2), 0)
    H.model("creature_jackal_forge", (-8.4, 1.4, 0.1), 60)
    H.player((-9.4, -6.8, 0.1), 150)


IVORY_ = H.IVORY


def teleporter(rng):
    """The teleporter: a disc of sunstone with a paw of light, four tusks round it."""
    for r, z, rgb in ((9.2, 0.0, (170, 150, 122)), (8.2, 0.35, (206, 182, 146))):
        post(r, 0.4, (0, 0, z), rgb, rng, n=48, surface="rock", kind=S.PALE)
    H.paving(5.9, 7.9, 0.72, 0.12, rng, ((222, 192, 146), (208, 176, 130)), n=24)
    H.ring(5.2, 5.8, (0, 0, 0.74), 0.2, (255, 190, 70), rng, n=56, glow=3.0)
    post(5.1, 0.16, (0, 0, 0.72), (92, 62, 48), rng, n=48)
    for i in range(16):
        long = i % 2 == 0
        prism([(3.7, -0.35), (5.0 if long else 4.5, 0), (3.7, 0.35)], (0, 0, 0.86), 0.06, GOLD if long else H.TERRACOTTA, rng, yaw=i * 22.5)
    H.paw((0, -0.2, 0.88), 3.3, rng, (255, 200, 90), glow=3.2, h=0.1)
    for i in range(4):
        a = i * 90 + 45
        H.boulder(tuple(polar(8.3, a, 0.5)), (1.1, 1.1, 0.8), (186, 168, 140), rng, f=0.8)
        H.tusk(polar(8.2, a, 0.5), polar(4.8, a, 8.6), polar(2.6, a, 0.6), 0.75, rng, bands=(0.12, 0.45))
        S.gem(polar(4.5, a, 8.3), polar(4.1, a, 9.8), 0.8, (255, 206, 110), 2.4, rng)
    for i in range(0 if H.GAME else 14):  # motes of light rising out of it (particles in the game)
        q = polar(rng.uniform(0.5, 5), i * 26, rng.uniform(1.6, 8))
        neon(k.ico(0.12, loc=tuple(q), subdiv=1), (255, 222, 140), 5.0)
    for r, z in ((4.4, 3.2), (3.4, 5.4), (2.2, 7.2)):
        H.ring(r, r + 0.13, (0, 0, z), 0.13, (255, 196, 90), rng, glow=3.0)
    if not H.GAME:
        H.board((0, -10.6, 1.5), 8.6, 1.7, "MY RANCH", rng, size=1.0)
        for sx in (-3.4, 3.4):
            post(0.2, 1.0, (sx, -10.5, 0), S.WOOD_DARK, rng, n=6)
    H.player((0, 0.2, 0.96), 170)
    H.player((6.4, -11.6, 0), 140, shirt=(230, 120, 60))


def lamp(rng, x=0.0, y=0.0):
    """A lamp post with a tusk for its arm."""
    turn([(0.95, 0), (0.95, 0.4), (0.6, 0.7), (0.5, 1.1)], (x, y, 0), H.SANDSTONE, rng, n=10, kind=S.PALE, surface="rock")
    post(0.24, 6.6, (x, y, 1.0), S.WOOD_DARK, rng, n=8)
    turn([(0.3, 0), (0.42, 0.12), (0.42, 0.4), (0.3, 0.5)], (x, y, 4.6), GOLD, rng, n=10)
    H.tusk((x, y, 7.4), (x + 2.2, y, 8.4), (0.2, 0, 1.5), 0.32, rng, bands=(0.05,))
    H.hung_lantern((x + 2.0, y, 8.6), rng, 0.5, s=1.1)


def signpost(rng):
    """A finger post to the landmarks: read by someone coming in from the south (its front)."""
    post(0.3, 9.0, (0, 0.5, 0), S.WOOD_DARK, rng, n=7)
    H.sun((0, 0.3, 9.4), 0.9, rng, rays=12)
    for i, (name, rgb, d) in enumerate((("WAVE PORTAL", (96, 50, 176), 1), ("MARKET TREE", (150, 96, 50), -1), ("EGG SANCTUARY", (44, 120, 124), 1), ("HALL OF FAME", (190, 130, 30), 1))):
        z = 7.2 - i * 1.5
        prism([(-3.1, -0.58), (2.6, -0.58), (3.4, 0), (2.6, 0.58), (-3.1, 0.58)], (0, 0, 0), 0.3, rgb, rng).data.transform(Matrix.Translation((d * 0.5, 0.2, z)) @ Matrix.Scale(d, 4, (1, 0, 0)) @ Matrix.Rotation(math.radians(90), 4, "X"))
        words(name, (d * 0.4, -0.16, z), 0.62, S.WHITE, glow=0.3)


def bench(rng):
    """A bench with lion-paw feet; it faces -Y."""
    for i in range(3):
        box((6.0, 0.55, 0.18), (0, -0.8 + i * 0.65, 1.7), S.WOOD, rng, bevel=0.04)
    for i in range(2):
        box((6.0, 0.18, 0.6), (0, 1.0, 2.4 + i * 0.8), S.WOOD, rng, bevel=0.04)
    for sx in (-2.6, 2.6):
        box((0.36, 2.2, 0.3), (sx, -0.1, 1.4), IRON, rng)
        box((0.36, 0.3, 3.8), (sx, 1.1, 0), IRON, rng)
        pipe([(sx, -0.9, 1.6), (sx, -1.2, 0.8), (sx, -1.1, 0.2)], [0.24, 0.2, 0.3], GOLD, rng, n=8)
        for dx in (-0.2, 0, 0.2):
            lump((sx + dx, -1.34, 0.16), 0.16, GOLD, rng)


def planter(rng):
    """A pot of flowers."""
    turn([(1.1, 0), (1.6, 1.2), (1.75, 1.5), (1.5, 1.6)], (0, 0, 0), H.TERRACOTTA, rng, n=16)
    for i in range(16):
        prism([(-0.14, 0), (0, 0.3), (0.14, 0)], (0, 0, 0), 0.05, GOLD, rng).data.transform(Matrix.Translation(polar(1.42, i * 22.5, 0.55)) @ Matrix.Rotation(math.radians(i * 22.5 + 90), 4, "Z") @ Matrix.Rotation(math.radians(90), 4, "X"))
    S.bush((0, 0, 1.5), rng, 1.3, (86, 150, 72))
    flowers((0, 0, 2.2), rng, 14, 1.4)


def paving_tile(rng):
    """Twelve studs of road, 15 wide, along Y."""
    for j in range(5):
        for i in range(6):
            w, off = 2.5, 1.25 if j % 2 else 0.0
            x0, x1 = max(-7.5, -7.5 + i * w - off), min(7.5, -7.5 + (i + 1) * w - off)
            if j % 2 and i == 5:
                x1 = 7.5
            box((x1 - x0 - 0.16, 2.24, 0.2), ((x0 + x1) / 2, -4.8 + j * 2.4, 0), ((222, 196, 150), (208, 180, 134), (232, 208, 166))[(i * 2 + j) % 3], rng, rng.uniform(-1, 1), chance=0.1, kind=S.PALE)
    for sx in (-1, 1):
        for j in range(4):
            box((0.7, 2.8, 0.34), (sx * 7.95, -4.5 + j * 3, 0), (170, 150, 120), rng, rng.uniform(-2, 2), surface="rock", kind=S.PALE)


def ground(rng):
    """The plaza's lawn, the ring path, four roads in from the edge, a kerb round it."""
    S.disc(48.4, (0, 0, -0.5), 0.5, (94, 160, 58), rng, n=64, chance=0.3)
    ring_path(rng)
    for road in (0, 90, 180, 270):
        p = frame((0, 0, 0), road - 90)
        for j in range(7):
            for i in range(5):
                box((2.9, 2.5, 0.2), p(-6 + i * 3, 31.9 + j * 2.65, 0.02), ((222, 196, 150), (208, 180, 134), (232, 208, 166))[(i * 2 + j) % 3], rng, road - 90, chance=0.1, kind=S.PALE)
    for i in range(64):
        a = i * 360 / 64
        if min(abs((a + 2.8 - road + 180) % 360 - 180) for road in (0, 90, 180, 270)) > 10:
            slab(47.4, 48.4, a + 0.2, a + 5.4, 0, 0.4, (170, 150, 120), rng, surface="rock", kind=S.PALE)


LAMPS = [a for a in range(0, 360, 15) if min(abs((a - t + 180) % 360 - 180) for t in (0, 90, 180, 270, 143, 117, 216, 245, 318)) > 9]  # round the ring path, off the roads and the stops


def lights(rng):
    """Lamps round the ring path, strings of flags between neighbours."""
    for a in LAMPS:
        placed(lamp, rng, polar(31.8, a), a + 180)
    for a, b in zip(LAMPS, LAMPS[1:]):
        if b - a <= 30 and not a < 318 < b:  # no flags before the Top 100 board
            bunting(polar(31.8, a, 7.4), polar(31.8, b, 7.4), 1.2, rng, H.PARTY, n=9, size=0.9)


def stone_lion(rng):
    """The seated guard of the gates: the game's lion carved from stone, 10 studs long."""
    H.GAME = False
    H.model("creature_lion_forge", (0, 0, 0), 0, length=10, stone=(214, 204, 196), rng=rng)
    H.GAME = True


def furniture(rng):
    """Lamp, signpost, bench, planter, path, flags."""
    for i in range(3):
        placed(paving_tile, rng, (-12 + i * 12, -6, 0), 90, 1.0)
    for x in (-15.5, -5.5, 4.5, 14.5):
        lamp(rng, x, 0)
    for x in (-5.5, 4.5):
        bunting((x, 0, 7.6), (x + 10, 0, 7.6), 1.3, rng, H.PARTY, n=11, size=0.95)
    placed(signpost, rng, (-10.5, 1.0, 0))
    placed(bench, rng, (-0.5, 1.8, 0))
    placed(planter, rng, (9.4, 1.4, 0))
    H.player((6.4, -3.6, 0), 160)


# What is rendered: name, title, the makers' shots as (eye, target, lens); the first is the wide one.
SHOTS = {
    "portal_a": (portal_a, "Wave Portal", "Tusk Gate", [((-20, -50, 15), (0, 8, 13), 34), ((4, -22, 5.5), (0, 16, 13.5), 24)]),
    "portal_b": (portal_b, "Wave Portal", "Moon Gate", [((-20, -52, 15), (0, 8, 14), 34), ((4, -22, 5.5), (0, 16, 14), 24)]),
    "hole_a": (hole_a, "Watering Hole", "Cascade", [((-9, -51, 27), (0, 0, 3), 36), ((7, -27, 8), (-1.5, 6, 5), 28)]),
    "hole_b": (hole_b, "Watering Hole", "Sun Basin", [((-13, -51, 25), (0, 0, 4), 36), ((10, -26, 8), (-1, 3, 5.6), 26)]),
    "gift_a": (gift_a, "Gift Tree", "Parcel Blossom", [((-13, -33, 12), (0, 0, 7.9), 36), ((-5, -13, 5), (1, 0, 7), 28)]),
    "gift_b": (gift_b, "Gift Tree", "Star Acacia", [((-16, -40, 13), (1.4, 0, 11.6), 34), ((-7, -15, 5.5), (0.5, -1, 6), 28)]),
    "wheel_a": (wheel_a, "Daily Wheel", "Sun Wheel", [((-12, -39, 10), (0, 0, 10.4), 36), ((4, -19, 7), (0, 0, 11), 28)]),
    "wheel_b": (wheel_b, "Daily Wheel", "Water Wheel", [((-11, -40, 11), (2, 0, 9.8), 36), ((14, -22, 9), (2.5, 0, 10), 28)]),
    "market_a": (market_a, "Market Tree", "Old Baobab", [((-30, -92, 19), (0, 0, 24.5), 31), ((4, -40, 7), (0, -8, 8.6), 28)]),
    "market_b": (market_b, "Market Tree", "Treehouse Bazaar", [((-12, -94, 20), (0, 0, 24.5), 31), ((2, -48, 11), (0.5, -8, 13.5), 28)]),
    "caravan_a": (caravan_a, "Caravan", "Painted Wagons", [((-7, -44, 16), (0, 2, 5.4), 32), ((3, -18, 6), (0, 2, 4.6), 28)]),
    "caravan_b": (caravan_b, "Caravan", "Elephant Caravan", [((8, -46, 16), (0, 3, 8), 32), ((12, -20, 7), (5, 2, 5.5), 28)]),
    "trading_a": (trading_a, "Trading Post", "The Balance", [((-10, -27, 11), (0, 0, 5.2), 34), ((3.5, -14, 6.4), (0, 0, 5), 28)]),
    "trading_b": (trading_b, "Trading Post", "Two Seats", [((-9, -32, 12), (0, 0, 6.8), 34), ((3, -14, 6), (0, 0, 5), 28)]),
    "sanctuary_a": (sanctuary_a, "Egg Sanctuary", "Sun Temple", [((-15, -70, 34), (0, -2, 7), 32), ((3, -20, 7), (-1, 4, 6), 24)]),
    "sanctuary_b": (sanctuary_b, "Egg Sanctuary", "Great Nest", [((-15, -72, 30), (0, 0, 9), 32), ((3, -20, 7), (-1, 4, 7), 24)]),
    "fame_a": (fame_a, "Hall of Fame", "Avenue of Champions", [((-15, -56, 23), (0, -1, 6.4), 34), ((1, -30, 6), (0, 0, 7.4), 28)]),
    "fame_b": (fame_b, "Hall of Fame", "Victors' Stand", [((-8, -54, 18), (0, 3, 8), 34), ((4, -24, 6), (0, 6, 8), 28)]),
    "gifts": (gifts, "Daily Gifts", "The Open Present", [((-11, -26, 9), (0, 0, 5.2), 34), ((2.5, -13, 5), (0, 0, 5), 28)]),
    "notice": (notice, "Notice Board", "Thatched Board", [((-8, -22, 7), (0, 0, 5), 36), ((1.5, -11, 5.4), (0, 0, 5.4), 32)]),
    "top100": (top100, "Top 100", "Tusk Slab", [((-11, -28, 9), (0, 0, 7), 34), ((2, -15, 6), (0, 0, 7), 30)]),
    "camp": (camp, "Campfire", "Where players arrive", [((-13, -27, 13), (0, 0, 2.6), 36), ((2, -15, 5), (0, 2, 3), 28)]),
    "teleporter": (teleporter, "Teleporter", "Sunstone Disc", [((-13, -26, 13), (0, -1, 2.8), 36), ((3, -13, 9), (0, 0, 1.6), 30)]),
    "furniture": (furniture, "Paths and lamps", "Street set", [((-7, -32, 10), (-0.5, 0, 4), 34), ((-14, -12, 5.6), (-8, 1, 5), 30)]),
}

SCENES = []  # nothing for stage.py: hub_cards.py renders these
