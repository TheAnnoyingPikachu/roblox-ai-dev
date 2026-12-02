"""A large area for each of the six training activities of a ranch (concepts, decisions 0059 and 0061):
the Speed Track, the Strength Gym, the Swim Pool, the Magic Library, the Healing Spring and the Guard
Yard. Each stands in a clearing of its own in the mountains round the ranch, reached by a pass, and
grows with the Training Grounds upgrade: six looks, level 0 (a new ranch) to level 5.

An area is written as a yard 64 by 48 units behind a gateway on its south side (-Y) and then grown K
times, so its kit is the size of the animals that use it (an elephant is 24 studs long): 160 by 120
studs, with room for the six animals that can train at once. `lv` says from which upgrade level what
follows stands; `cast` stands an animal in the area at its real size.
"""

import math

import bpy
import stage as S
from mathutils import Matrix, Vector
from stage import actor, bench, box, bunting, disc, fence, flag, flowers, gem, lantern, lump, moved, neon, pine, pipe, polar, post, prism, rock, roof, shard, slab, spin, tree, turn, words

SPEED, STRENGTH, STAMINA = (60, 150, 255), (235, 70, 70), (170, 90, 245)
MANA, HEALTH, DEFENCE = (60, 215, 225), (70, 205, 120), (255, 165, 50)
HAY = (228, 196, 110)
RED = (224, 64, 60)
IRON = (86, 88, 100)
W, D = 64, 48  # a yard, as it is written
K = 2.5  # and how many times it is grown
OPEN = False  # with no floor or fence of its own: it stands on land that is shaped for it (scenes/ranch_valley.py)
KIT = True  # with the kit that moves: the game leaves it out of an area's models and stands it itself, to move it

_now = {"first": 0, "last": S.TOP}
_cast = []


def _tag():
    for ob in bpy.data.objects:
        if ob.type == "MESH" and "first" not in ob:
            ob["first"], ob["last"] = _now["first"], _now["last"]


def lv(first, last=S.TOP):
    """What is built from here on stands from upgrade level `first` to level `last`."""
    _tag()
    _now.update(first=first, last=last)


def cast(name, at, yaw=0.0, first=0, last=S.TOP):
    """An animal in the area: standing at `at` (in the yard's units) from level `first` to `last`."""
    _cast.append((name, at, yaw, first, last))


def area(maker, rng, at=(0.0, 0.0), yaw=0.0, animals=True):
    """Builds one area: `maker(rng)` as it is written, grown K times, its animals at their real size (or
    none: the game stands its own), then all of it turned `yaw` degrees and moved to `at`. Returns its pieces."""
    old = {ob.name for ob in bpy.data.objects}
    for ob in bpy.data.objects:  # what stands already is not part of it: it stands at every level
        if ob.type == "MESH" and "first" not in ob:
            ob["first"], ob["last"] = 0, S.TOP
    _cast.clear()
    lv(0)
    maker(rng)
    _tag()
    new = [ob for ob in bpy.data.objects if ob.type == "MESH" and ob.name not in old]
    for ob in new:
        ob.data.transform(Matrix.Scale(K, 4))
    for name, pos, turned, first, last in _cast if animals else ():
        for ob in actor(name, Vector(pos) * K, turned):
            ob["first"], ob["last"] = first, last
            new.append(ob)
    place = Matrix.Translation((at[0], at[1], 0)) @ Matrix.Rotation(math.radians(yaw), 4, "Z")
    for ob in new:
        ob.data.transform(place)
    _now.update(first=0, last=S.TOP)
    return new


def yard(rng, name, colour, ground, kind=S.PALE, bare=(146, 170, 96)):
    """What every area shares, and when it comes: a worn patch and a name board on a new ranch (level 0),
    the floor and a fence (1), the gateway with its sign (2), a pennant at each corner (3)."""
    hw, hd = W / 2, D / 2
    z = 0.25
    lv(0, 0)
    for i, (x, y, r) in enumerate(((-9.0, 1.0, 15.0), (8.0, 2.0, 14.0), (0.0, -5.0, 16.0))):
        disc(r, (x, y, 0), z - 0.01 * i, bare, rng, n=11, chance=0.3)
    # no name board here: the ranch's signs by the homestead name every area (SHANNON, 2026-11-19)
    lv(1)
    if not OPEN:
        box((W + 3, D + 3, 0.25), (0, 0, 0), ground, rng, kind=kind, chance=0.12)
        for a, b in (((-hw, -hd), (-8, -hd)), ((8, -hd), (hw, -hd)), ((hw, -hd), (hw, hd)), ((hw, hd), (-hw, hd)), ((-hw, hd), (-hw, -hd))):
            fence((*a, z), (*b, z), rng, gap=4.0)
    lv(3)
    for sx in (-1, 1) if not OPEN else ():
        for sy in (-1, 1):
            post(0.28, 8.5, (sx * hw, sy * hd, z), S.WOOD_DARK, rng, n=6)
            flag((sx * hw + 1.0, sy * hd, 8.6), 2.0, 3.0, colour, rng)
            lump((sx * hw, sy * hd, 8.95), 0.36, S.GOLD, rng)
    lv(2)
    for sx in (-1, 1):  # the gateway
        box((1.5, 1.5, 0.8), (sx * 7.5, -hd, z), S.STONE_DARK, rng, surface="rock", kind=S.COOL)
        box((1.1, 1.1, 8.6), (sx * 7.5, -hd, z + 0.8), S.WOOD_DARK, rng)
        spin(lantern((sx * 9.6, -hd - 0.4, z), rng, h=5.0), (sx * 9.6, -hd - 0.4), 90 - 90 * sx)
        flag((sx * 7.5, -hd - 0.62, 7.6), 1.3, 3.6, colour, rng)
    box((17.5, 1.2, 1.0), (0, -hd, 9.4), S.WOOD_DARK, rng)  # the lintel; its name board is gone (the ranch's signs name it)
    roof(17.0, 2.4, 1.3, (0, -hd, 10.4), S.WOOD_DARK, rng, ridge=17.0)
    lv(0)


def clearing(rng, r=132.0, gap=(-118.0, 46.0), at=(0.0, 0.0), yaw=0.0):
    """The clearing an area stands in (in studs, round the origin): a ring of mountains `r` out, open over
    `gap` (its middle and half its width, in degrees: where the pass comes in, and where a card's camera
    looks from), woods at their feet and the path in from the south. Then turned and moved like `area`."""
    old = {ob.name for ob in bpy.data.objects}
    hw, hd = W * K / 2, D * K / 2
    for i in range(26):
        a = i * 360 / 26 + rng.uniform(-3, 3)
        if abs((a - gap[0] + 180) % 360 - 180) < gap[1]:
            continue
        foot, tall = rng.uniform(40, 58), rng.uniform(70, 125)
        post(foot, tall, polar(r + foot * 0.72, a), (118, 122, 148), rng, n=7, r2=foot * 0.12, rot=(0, 0, rng.uniform(0, 50)), kind=S.COOL, chance=0.3)
        if tall > 98:
            post(foot * 0.36, tall * 0.28, polar(r + foot * 0.72, a, tall * 0.74), S.WHITE, rng, n=7, r2=foot * 0.1, rot=(0, 0, rng.uniform(0, 50)), kind=S.PALE)
    box((16.0, r, 0.12), (0, -hd - r / 2, 0.02), (206, 190, 160), rng, kind=S.PALE)  # the path in from the pass
    for _ in range(90):
        a, d = rng.uniform(0, 360), rng.uniform(64, r + 4)
        p = polar(d, a)
        if abs(p.x) < hw + 7 and abs(p.y) < hd + 7 or abs(p.x) < 13 and p.y < 0 or abs((a - gap[0] + 180) % 360 - 180) < gap[1] - 12:
            continue  # in the yard, on the path, or in the way of the view
        roll = rng.random()
        if roll < 0.4:
            tree(p, rng, rng.uniform(1.6, 2.6))
        elif roll < 0.62:
            pine(p, rng, rng.uniform(1.8, 2.8))
        elif roll < 0.8:
            rock(p, rng, rng.uniform(1.4, 3.2))
        else:
            flowers(p, rng, n=9, spread=2.6)
    place = Matrix.Translation((at[0], at[1], 0)) @ Matrix.Rotation(math.radians(yaw), 4, "Z")
    for ob in bpy.data.objects:
        if ob.type == "MESH" and ob.name not in old:
            ob.data.transform(place)


def brazier(at, rng, flame=(255, 150, 50)):
    x, y, z = at
    post(0.16, 2.2, at, IRON, rng, n=5)
    turn([(0.25, 0.0), (0.75, 0.5), (0.85, 0.75)], (x, y, z + 2.2), IRON, rng, n=8)
    for dx, dy, h in ((0, 0, 1.3), (0.25, 0.1, 0.9), (-0.22, -0.12, 1.0)):
        neon(S.k.cyl(0.36, h, (x + dx, y + dy, z + 2.9 + h / 2), n=5, r2=0.0), flame, 2.2)


def cone(at, rng):
    post(0.5, 0.12, at, (240, 130, 40), rng, n=8)
    post(0.36, 1.1, (at[0], at[1], at[2] + 0.12), (240, 130, 40), rng, n=8, r2=0.06)
    post(0.27, 0.22, (at[0], at[1], at[2] + 0.45), S.WHITE, rng, n=8, r2=0.2)


def barrel(at, rng, rgb=S.WOOD):
    turn([(0.7, 0.0), (0.9, 0.7), (0.7, 1.5)], at, rgb, rng, n=10)
    for z in (0.3, 1.2):
        turn([(0.84, 0.0), (0.88, 0.1), (0.84, 0.2)], (at[0], at[1], at[2] + z), IRON, rng, n=10)


DRY = (190, 160, 92)
ROPE = (196, 160, 104)
CRIMSON = (186, 46, 52)
SANDSTONE = (222, 178, 128)


def weeds(at, rng, n=6, h=1.4, rgb=DRY):
    """A tuft of tall grass blades."""
    for _ in range(n):
        base = Vector(at) + polar(rng.uniform(0, 0.4), rng.uniform(0, 360))
        shard(base, base + polar(rng.uniform(0.2, 0.7), rng.uniform(0, 360), rng.uniform(0.6, 1.0) * h), 0.24, 0.05, rgb, rng)


def rope(a, b, sag, rng, r=0.08, rgb=ROPE):
    a, b = Vector(a), Vector(b)
    pipe([a.lerp(b, i / 6) - Vector((0, 0, sag * math.sin(math.pi * i / 6))) for i in range(7)], r, rgb, rng, n=4)


def stake(at, h, rng, rgb=S.WOOD_DARK, r=0.32, lean=(0.0, 0.0)):
    """A pointed stake from `at`, leaning (dx, dy) at its top."""
    base = Vector(at)
    top = base + Vector((lean[0], lean[1], h))
    pipe([base, base.lerp(top, 0.82), top], [r, r, 0.03], rgb, rng, n=6)


def chequer(at, w, h, rng, yaw=0.0, n=4):
    """A chequered flag on a pole, its pole's foot at `at`."""
    c, s = math.cos(math.radians(yaw)), math.sin(math.radians(yaw))
    post(0.08, h + 0.4, at, S.INK, rng, n=4)
    for i in range(n):
        for j in range(n - 1):
            d = 0.12 + (i + 0.5) * w / n
            box((w / n, 0.06, h * 0.4 / (n - 1)), (at[0] + d * c, at[1] + d * s, at[2] + h - (j + 1) * h * 0.4 / (n - 1)), S.INK if (i + j) % 2 else S.WHITE, rng, yaw=yaw)


def banner(at, h, w, drop, rgb, rng, trim=S.GOLD, yaw=0.0):
    """A long banner hanging from a crossbar on a tall pole, its finial gold."""
    x, y, z = at
    post(0.16, h, at, S.WOOD_DARK, rng, n=5)
    lump((x, y, z + h + 0.2), 0.3, trim, rng)
    c, s = math.cos(math.radians(yaw)), math.sin(math.radians(yaw))
    box((w + 0.6, 0.16, 0.16), (x + 0.2 * s, y - 0.2 * c, z + h - 0.4), trim, rng, yaw=yaw)
    flag((x + 0.25 * s, y - 0.25 * c, z + h - 0.5), w, drop, rgb, rng, yaw=yaw)
    box((w * 0.5, 0.1, w * 0.5), (x + 0.32 * s, y - 0.32 * c, z + h - 0.5 - drop * 0.42), trim, rng, yaw=yaw)


def awning(a, b, depth, rng, colours=(RED, S.WHITE), n=10, drop=1.6, yaw=0.0):
    """A striped awning from a to b (along x after `yaw`), sloping down towards local -Y."""
    a, b = Vector(a), Vector(b)
    fx, fy = math.sin(math.radians(yaw)) * depth / 2, -math.cos(math.radians(yaw)) * depth / 2  # to its front edge
    for i in range(n):
        p = a.lerp(b, (i + 0.5) / n)
        box(((b - a).length / n, depth, 0.16), (p.x, p.y, p.z), colours[i % len(colours)], rng, yaw=yaw, tilt=(14, 0))
        box(((b - a).length / n, 0.12, drop * 0.5), (p.x + fx, p.y + fy, p.z - depth * 0.24 - drop * 0.4), colours[i % len(colours)], rng, yaw=yaw)


def palm(at, rng, s=1.0):
    x, y, z = at
    lean = rng.uniform(0, math.tau)
    pts = [(x + math.cos(lean) * 0.25 * i * i * 0.12 * s, y + math.sin(lean) * 0.25 * i * i * 0.12 * s, z + i * 1.25 * s) for i in range(7)]
    pipe(pts, [0.5 * s - 0.03 * i for i in range(7)], (150, 116, 78), rng, n=6)
    top = Vector(pts[-1])
    for i in range(8):
        a = i * 45 + rng.uniform(-10, 10)
        shard(top, top + polar(3.9 * s, a, -1.1 * s), 1.3 * s, 0.2, (70, 160, 80), rng, face=(0, 0, 1), at=0.35)
    for i in range(3):
        lump(top + polar(0.5, i * 120, -0.5), 0.34, (120, 80, 50), rng)


# Speed ----------------------------------------------------------------------------------------------------


def oval(r, gap):
    """Points round the track's oval `r` from its middle line (the bends' middles at x = -13 and 13), about `gap` apart."""
    bend = math.pi * r
    length = 52.0 + 2 * bend
    pts = []
    for i in range(max(8, round(length / gap))):
        s = i * length / max(8, round(length / gap))
        if s < 26:
            pts.append(Vector((-13 + s, -r, 0)))
        elif s < 26 + bend:
            pts.append(Vector((13, 0, 0)) + polar(r, -90 + (s - 26) / bend * 180))
        elif s < 52 + bend:
            pts.append(Vector((13 - (s - 26 - bend), r, 0)))
        else:
            pts.append(Vector((-13, 0, 0)) + polar(r, 90 + (s - 52 - bend) / bend * 180))
    return pts


def rail(r, rng, z, h=1.8, post_rgb=S.WHITE, rail_rgb=S.WHITE, gap=3.2, tip=None, kind=S.PALE):
    """A rail round the oval: posts and two bars, the posts tipped with `tip` if given."""
    pts = oval(r, gap)
    for i, p in enumerate(pts):
        box((0.36, 0.36, h), (p.x, p.y, z), post_rgb, rng, kind=kind)
        if tip:
            lump((p.x, p.y, z + h + 0.12), 0.3, tip, rng)
        q = pts[(i + 1) % len(pts)]
        mid, yaw = (p + q) / 2, math.degrees(math.atan2(q.y - p.y, q.x - p.x))
        for f in (0.45, 0.85):
            box(((q - p).length + 0.1, 0.16, 0.24), (mid.x, mid.y, z + h * f), rail_rgb, rng, yaw=yaw, kind=kind)


def hurdle(x, rng, rgb):
    """A painted hurdle across the four lanes of the far straight."""
    for i in range(4):
        y = 5.0 + i * 2.4 + 1.2
        for sx in (-0.9, 0.9):
            post(0.09, 1.5, (x, y + sx, 0.43), S.WHITE, rng, n=5)
        box((0.14, 2.0, 0.3), (x, y, 1.75), rgb if i % 2 else S.WHITE, rng)


def speed(rng):
    """The Speed Track (decision 0146): an overgrown dirt loop on a new ranch, a dirt ring with a rope rail, a
    red oval with a white rail, then a grandstand, a stone kerb and a finish arch, and at level 5 a stadium."""
    yard(rng, "SPEED TRACK", SPEED, (118, 176, 84))
    track, lane = (204, 112, 84), 2.4
    cx, half, out = 13.0, 13.0, 5.0 + 4 * 2.4  # the middle of each bend, half a straight, the outer edge

    def lanes(rgb, chance):
        for side in (-1, 1):  # two bends and two straights: four lanes
            for i in range(4):
                r0 = 5.0 + i * lane
                slab(r0, r0 + lane - 0.14, -90 if side > 0 else 90, 90 if side > 0 else 270, 0.25, 0.18, rgb, rng, centre=(side * cx, 0), step=10, chance=chance)
                box((2 * half, lane - 0.14, 0.18), (0, side * (r0 + lane / 2 - 0.07), 0.25), rgb, rng, chance=chance)

    lv(0, 0)  # a ruin: a loop half lost in weeds, its fence fallen, a broken hurdle, the start post toppled
    for side in (-1, 1):
        slab(5.0, out, -90 if side > 0 else 90, 90 if side > 0 else 270, 0.25, 0.1, S.DIRT, rng, centre=(side * cx, 0), step=10, chance=0.3)
        box((2 * half, 4 * lane, 0.1), (0, side * (5.0 + 2 * lane), 0.25), S.DIRT, rng, chance=0.3)
    for i, p in enumerate(oval(out + 1.0, 3.4)):
        if i % 3 == 0:
            continue
        stake((p.x, p.y, 0.25), rng.uniform(0.9, 2.2), rng, r=0.2, lean=(rng.uniform(-0.6, 0.6), rng.uniform(-0.6, 0.6)))
        if i % 5 == 1:
            box((2.8, 0.16, 0.24), (p.x, p.y, 0.3), S.WOOD, rng, yaw=rng.uniform(0, 180))
    for r in (4.2, 7.0, 11.0, out + 1.6):
        for p in oval(r, 3.8):
            if rng.random() < 0.55:
                weeds((p.x + rng.uniform(-0.8, 0.8), p.y + rng.uniform(-0.8, 0.8), 0.3), rng, n=rng.randrange(6, 10), h=2.4)
    post(0.12, 1.5, (2.0, 8.0, 0.35), S.WOOD_DARK, rng, n=5)  # the broken hurdle: one post, the other down, the bar fallen
    box((0.24, 1.6, 0.24), (2.3, 10.6, 0.35), S.WOOD_DARK, rng, yaw=70)
    box((0.2, 3.6, 0.26), (1.4, 9.4, 0.4), S.WHITE, rng, tilt=(0, 14), kind=S.PALE)
    pipe([(-4.0, -16.2, 0.3), (-1.2, -14.8, 1.9)], [0.16, 0.12], S.WOOD_DARK, rng, n=5)  # the start post, toppled, its rag torn
    flag((-0.5, -14.8, 1.95), 1.4, 1.0, RED, rng)
    flag((-0.2, -14.75, 1.9), 0.5, 1.4, RED, rng)
    for i in range(6):
        rock((-4.0, -(5.4 + i * 1.8), 0.3), rng, 0.4)
    lv(1, 1)  # a dirt ring, a rope rail on wooden stakes, one straw hurdle, a little start flag
    lanes((184, 146, 102), 0.25)
    pts = oval(out + 0.7, 4.0)
    for i, p in enumerate(pts):
        stake((p.x, p.y, 0.25), 2.4, rng, r=0.2)
        q = pts[(i + 1) % len(pts)]
        rope((p.x, p.y, 2.0), (q.x, q.y, 2.0), 0.35, rng)
    for y in (4.6, 15.0):  # the straw hurdle
        stake((0, y, 0.43), 2.2, rng, r=0.16)
    box((1.0, 10.8, 0.9), (0, 9.8, 1.1), HAY, rng)
    for y in (6.0, 9.8, 13.6):
        turn([(0.6, 0.0), (0.62, 0.15), (0.6, 0.3)], (0, y, 1.4), ROPE, rng, n=8)
    post(0.1, 3.2, (-4.0, -15.6, 0.25), S.WOOD_DARK, rng, n=5)
    flag((-3.2, -15.6, 3.4), 1.6, 1.1, RED, rng, point=False)
    box((2.6, 1.4, 1.3), (6.0, 16.9, 0.25), HAY, rng, yaw=8)
    lv(2)  # the red oval, its start line and chequered finish
    lanes(track, 0.1)
    box((0.5, 4 * lane, 0.04), (-4.0, -(5.0 + 2 * lane), 0.43), S.WHITE, rng)
    for i in range(8):
        for j in range(2):
            box((0.5, 1.2, 0.04), (4.0 + j * 0.5, -(5.0 + 0.6 + i * 1.2), 0.43), S.INK if (i + j) % 2 else S.WHITE, rng)
    for x in (-8.0, 8.0):  # two hurdles; a third at level 3
        hurdle(x, rng, SPEED)
    lv(3)
    hurdle(0.0, rng, RED)
    lv(2, 3)  # a white rail inside and out, a start gate with pennants, hay bales
    rail(4.3, rng, 0.43, h=1.6, gap=3.4)
    rail(out + 0.7, rng, 0.43, h=1.8)
    for p, yaw in (((-7.0, -17.4), 0), ((-9.6, -17.0), 12), ((-8.3, -16.8), 80), ((9.0, -17.4), -6), ((28.0, 3.0), 90), ((-28.0, -3.0), 90)):
        box((2.6, 1.3, 1.2), (*p, 0.25), HAY, rng, yaw=yaw)
    box((2.4, 1.2, 1.1), (-8.3, -17.0, 1.45), HAY, rng, yaw=10)
    lv(2, 2)
    for y in (-4.0, -16.0):
        box((0.7, 0.7, 7.4), (-4.0, y, 0.25), S.WOOD, rng)
    box((0.6, 13.0, 0.7), (-4.0, -10.0, 7.0), S.WOOD_DARK, rng)
    bunting((-4.0, -4.0, 7.0), (-4.0, -16.0, 7.0), 0.9, rng, (RED, SPEED, S.WHITE), n=7, size=1.0)
    lv(3, 3)  # a timber start gate with chequered flags, a small wooden grandstand under bunting
    for y in (-3.6, -16.4):
        box((1.2, 1.2, 8.6), (-4.0, y, 0.25), S.WOOD_DARK, rng)
        d = 1 if y < -10 else -1  # a brace in towards the beam
        pipe([(-4.0, y, 6.0), (-4.0, y + d * 2.0, 8.8)], 0.22, S.WOOD, rng, n=5)
        chequer((-4.0, y, 9.9), 2.2, 2.4, rng, yaw=90 if y > -10 else -90)
    box((1.0, 14.6, 1.2), (-4.0, -10.0, 8.8), S.WOOD_DARK, rng)
    box((0.3, 6.0, 1.8), (-4.0, -10.0, 7.0), S.WOOD, rng)
    for i in range(4):
        bunting((-15.0 + i * 5.5, 16.0, 6.4), (-9.5 + i * 5.5, 16.0, 6.4), 0.7, rng, (RED, (255, 210, 60), SPEED, HEALTH), n=6, size=0.8)
    for x in (-15.0, 7.0):
        post(0.14, 6.6, (x, 16.0, 0.25), S.WOOD_DARK, rng, n=5)
    lv(3)  # the stand's first three rows (solid: Areas.luau)
    for i in range(3):
        box((22.0, 2.2, 1.1 + i * 1.1), (-4.0, 17.0 + i * 2.2, 0.25), S.WOOD if i % 2 else (176, 124, 78), rng)
    lv(4)  # a fourth row, a stone kerb in place of the rail
    box((22.0, 2.2, 4.4), (-4.0, 23.6, 0.25), S.WOOD, rng)
    for side in (-1, 1):
        for r0, r1 in ((4.0, 4.9), (out + 0.1, out + 1.1)):
            slab(r0, r1, -90 if side > 0 else 90, 90 if side > 0 else 270, 0.25, 0.55, S.STONE, rng, centre=(side * cx, 0), step=12, surface="rock", kind=S.COOL)
            box((2 * half, r1 - r0, 0.55), (0, side * (r0 + r1) / 2, 0.25), S.STONE, rng, surface="rock", kind=S.COOL)
    lv(4, 4)  # its roof, a finish arch with chequered bunting, the lap counter's tower, lanterns
    for sx in (-14.5, -4.0, 6.5):
        box((0.5, 0.5, 9.5), (sx, 24.2, 0.25), S.WOOD_DARK, rng)
    for i in range(11):
        box((2.0, 9.6, 0.25), (-14.0 + i * 2.0, 20.4, 9.4), S.WOOD if i % 2 else (176, 124, 78), rng, tilt=(10, 0))
    for y in (-3.8, -16.2):
        box((1.3, 1.3, 8.0), (4.25, y, 0.25), SPEED, rng)
        box((1.6, 1.6, 0.6), (4.25, y, 8.25), S.WHITE, rng, kind=S.PALE)
    box((0.7, 14.0, 1.4), (4.25, -10.0, 7.2), RED, rng)
    box((0.7, 7.0, 1.2), (4.25, -10.0, 8.6), RED, rng)
    box((0.3, 6.0, 1.6), (3.9, -10.0, 7.9), S.WHITE, rng, kind=S.PALE)
    bunting((4.25, -3.8, 7.0), (4.25, -16.2, 7.0), 1.0, rng, (S.INK, S.WHITE), n=9, size=0.9)
    tx, ty = 21.5, 18.5
    for sx in (-1.6, 1.6):
        for sy in (-1.6, 1.6):
            box((0.5, 0.5, 9.0), (tx + sx, ty + sy, 0.25), S.WOOD_DARK, rng)
    box((5.0, 5.0, 3.4), (tx, ty, 9.25), S.WOOD, rng)
    roof(6.4, 6.4, 2.2, (tx, ty, 12.65), S.WOOD_DARK, rng)
    box((3.4, 0.2, 2.0), (tx, ty - 2.55, 10.0), S.INK, rng)  # its board: two numbers
    for dx in (-0.8, 0.8):
        box((1.0, 0.1, 1.4), (tx + dx, ty - 2.68, 10.3), S.WHITE, rng, kind=S.PALE)
    for k in range(5):
        box((0.2, 1.2, 0.14), (tx + 1.85, ty, 0.6 + k * 1.8), S.WOOD, rng)
    for x, y in ((-26.0, -17.0), (26.0, -17.0), (-27.0, 14.0), (28.0, 10.0)):
        lantern((x, y, 0.25), rng, h=5.0)
    for p, yaw in (((-20.0, 16.2), 0), ((14.0, 16.8), 20), ((15.6, 17.4), 70)):
        box((2.6, 1.3, 1.2), (*p, 0.25), HAY, rng, yaw=yaw)
    lv(5)  # the stadium: gold-tipped rails, a golden finish arch, stands under striped awnings, banners, a podium, braziers
    rail(4.45, rng, 0.8, h=1.3, post_rgb=S.GOLD, rail_rgb=S.WHITE, gap=3.6, tip=S.GOLD, kind=S.WARM)
    rail(out + 0.6, rng, 0.8, h=1.5, post_rgb=S.GOLD, rail_rgb=S.WHITE, gap=3.4, tip=S.GOLD, kind=S.WARM)
    for sx in (-14.5, -4.0, 6.5):
        box((0.5, 0.5, 10.0), (sx, 25.0, 0.25), S.GOLD, rng)
    awning((-15.0, 20.4, 10.0), (7.0, 20.4, 10.0), 9.6, rng, n=11)
    for sx in (-1, 1):  # stands either side of the gateway, facing the home straight
        for i in range(3):
            box((17.0, 2.0, 1.0 + i * 1.0), (sx * 20.0, -17.6 - i * 2.0, 0.25), S.STONE if i % 2 else (176, 170, 160), rng, surface="rock", kind=S.COOL)
        for x in (sx * 12.0, sx * 28.0):
            box((0.4, 0.4, 7.6), (x, -22.6, 0.25), S.GOLD, rng)
        awning((sx * 20.0 - 8.5, -19.6, 7.6), (sx * 20.0 + 8.5, -19.6, 7.6), 6.6, rng, n=8, yaw=180)
    for y in (-3.6, -16.4):  # the golden finish arch
        box((1.6, 1.6, 9.0), (4.25, y, 0.25), S.GOLD, rng)
        lump((4.25, y, 9.6), 0.8, S.GOLD, rng)
    box((1.0, 15.0, 1.6), (4.25, -10.0, 8.0), S.GOLD, rng)
    box((1.0, 8.0, 1.4), (4.25, -10.0, 9.6), S.GOLD, rng)
    box((0.4, 7.0, 1.8), (3.7, -10.0, 8.6), CRIMSON, rng)
    for y in (-7.0, -13.0):
        chequer((4.25, y, 11.0), 2.0, 2.2, rng, yaw=90 if y > -10 else -90)
    bunting((4.25, -3.6, 7.6), (4.25, -16.4, 7.6), 1.0, rng, (S.INK, S.WHITE), n=9, size=0.9)
    for x, y in ((-29.0, -12.0), (29.0, -12.0), (-29.0, 12.0), (29.0, 12.0), (-8.0, -20.5), (8.0, -20.5)):
        banner((x, y, 0.25), 9.0, 1.6, 5.2, CRIMSON, rng)
    for i, (dx, h) in enumerate(((0.0, 2.2), (-2.6, 1.5), (2.6, 1.0))):  # the winners' podium
        box((2.6, 2.6, h), (dx, 0.0, 0.25), S.WHITE, rng, kind=S.PALE)
        box((2.7, 2.7, 0.2), (dx, 0.0, 0.25 + h), S.GOLD, rng)
        box((1.0, 0.1, 0.9), (dx, -1.33, 0.25 + h * 0.3), (S.GOLD, (200, 204, 214), (196, 120, 70))[i], rng)
    for p in ((-31.0, -21.0), (31.0, -21.0), (-31.0, 20.0), (31.0, 20.0)):
        brazier((*p, 0.25), rng)
    # the runners
    cast("creature_cheetah", (-8.0, -6.2, 0.43), 90)  # a lane each down the home straight
    cast("creature_cheetah_lightning", (-13.0, -8.6, 0.43), 90)
    cast("creature_lion", (-19.0, -11.0, 0.43), 90)
    cast("creature_rhino", (-10.0, -13.4, 0.43), 90)
    cast("creature_flamingo", (13.0, 6.2, 0.43), -90)  # and two on the far one
    cast("creature_jackal", (3.5, 8.6, 0.43), -90)


# Strength -------------------------------------------------------------------------------------------------


def weight(at, r, rng, band, axis=0.0):
    """A stone weight disc standing on its rim, its axle along `axis` degrees."""
    c = Vector(at) + Vector((0, 0, r))
    post(r, 0.7, c - polar(0.35, axis), (150, 146, 142), rng, n=12, rot=(0, 90, axis), surface="rock", kind=S.COOL)
    post(r * 0.62, 0.76, c - polar(0.38, axis), band, rng, n=12, rot=(0, 90, axis))
    post(r * 0.2, 0.84, c - polar(0.42, axis), IRON, rng, n=8, rot=(0, 90, axis))


def barbell(rng, x=-17.0, y=12.0, z=5.75):
    """The gym's barbell on its stands: a bar and four stone discs. It moves: the animal under it lifts it."""
    pipe([(x - 8.5, y, z), (x + 8.5, y, z)], 0.28, (190, 194, 204), rng, n=8)
    for sx, r in ((-7.6, 2.6), (-6.6, 2.1), (6.6, 2.1), (7.6, 2.6)):
        post(r, 0.8, (x + sx - 0.4, y, z), (150, 146, 142), rng, n=12, rot=(0, 90, 0), surface="rock", kind=S.COOL)
        post(r * 0.6, 0.86, (x + sx - 0.43, y, z), STRENGTH, rng, n=12, rot=(0, 90, 0))


def wall(a, b, h, t, rgb, rng, block=3.6, cap=None, kind=S.WARM):
    """A wall of blocks from a to b, `h` tall and `t` thick, capped in `cap` if given."""
    a, b = Vector(a), Vector(b)
    n = max(1, round((b - a).length / block))
    yaw = math.degrees(math.atan2(b.y - a.y, b.x - a.x))
    for i in range(n):
        p = a.lerp(b, (i + 0.5) / n)
        box(((b - a).length / n - 0.12, t, h * rng.uniform(0.94, 1.0)), p, rgb, rng, yaw=yaw, kind=kind)
        if cap:
            box(((b - a).length / n + 0.02, t + 0.3, 0.4), (p.x, p.y, p.z + h), cap, rng, yaw=yaw)


def ring_wall(rng, h, rgb, cap=None, pillars=None, t=1.4, block=3.6):
    """The gym's wall round its yard, open at the gateway; `pillars` (a height) stand at its corners and along it."""
    x, y0, y1 = 30.5, -22.0, 22.5
    for a, b in (((-x, y0), (-9.0, y0)), ((9.0, y0), (x, y0)), ((x, y0), (x, y1)), ((x, y1), (-x, y1)), ((-x, y1), (-x, y0))):
        wall((*a, 0.25), (*b, 0.25), h, t, rgb, rng, block=block, cap=cap)
    if pillars:
        for p in ((-x, y0), (-9.0, y0), (9.0, y0), (x, y0), (x, y1), (-x, y1), (-x, 0.0), (x, 0.0), (-10.0, y1), (10.0, y1)):
            box((t + 1.2, t + 1.2, pillars), (*p, 0.25), rgb, rng)
            box((t + 1.6, t + 1.6, 0.5), (p[0], p[1], 0.25 + pillars), cap or rgb, rng)


def roped(at, r, rng, rgb=(168, 160, 150), frayed=False):
    """A boulder with a rope round it, its end trailing."""
    x, y, z = at
    lump((x, y, z + r * 0.9), (r, r, r * 0.92), rgb, rng, surface="rock", kind=S.COOL)
    turn([(r * 1.0, 0.0), (r * 1.04, 0.12), (r * 1.0, 0.24)], (x, y, z + r * 0.8), ROPE, rng, n=10)
    end = 2.6 if not frayed else 1.4
    pipe([(x + r, y, z + r * 0.9), (x + r + 0.8, y - 0.6, z + 0.2), (x + r + end, y - 1.6, z + 0.1)], 0.1, ROPE, rng, n=4)
    if frayed:
        for a in (-30, 0, 30):
            shard(Vector((x + r + end, y - 1.6, z + 0.1)), Vector((x + r + end, y - 1.6, z + 0.1)) + polar(0.6, a - 40), 0.1, 0.04, ROPE, rng)


def log_bar(at, rng, length=7.0, r=1.0, rgb=(156, 108, 66), yaw=0.0):
    """A log barbell: a pole with a round of log at each end."""
    c, s = math.cos(math.radians(yaw)), math.sin(math.radians(yaw))
    x, y, z = at
    pipe([(x - c * length / 2, y - s * length / 2, z), (x + c * length / 2, y + s * length / 2, z)], 0.18, S.WOOD, rng, n=6)
    for d in (-1, 1):
        q = (x + d * c * (length / 2 - 0.5), y + d * s * (length / 2 - 0.5), z)
        post(r, 0.8, (q[0] - c * 0.4, q[1] - s * 0.4, q[2]), rgb, rng, n=10, rot=(0, 90, yaw))
        post(r * 0.7, 0.84, (q[0] - c * 0.42, q[1] - s * 0.42, q[2]), (222, 190, 140), rng, n=10, rot=(0, 90, yaw))


def strength(rng):
    """The Strength Gym (decision 0146): cracked sandstone on a new ranch, a sandy yard with a log barbell, a
    walled yard of racks and sacks, a walled yard with a pulley tower, and at level 5 a round arena of carved
    sandstone with golden weights, a golden boulder on chains and statues."""
    yard(rng, "STRENGTH GYM", STRENGTH, (214, 188, 140), bare=(204, 182, 134))
    lv(0, 0)  # a ruin: cracked sandstone flags with weeds, a rotten log, a split sack
    for ix in range(-6, 6):
        for iy in range(-4, 4):
            if rng.random() < 0.3:
                continue
            box((4.6, 4.6, 0.12), (ix * 4.8 + 2.4 + rng.uniform(-0.4, 0.4), iy * 4.8 + 2.4 + rng.uniform(-0.4, 0.4), 0.2), SANDSTONE if (ix + iy) % 2 else (206, 160, 112), rng, yaw=rng.uniform(-6, 6), chance=0.3)
            if rng.random() < 0.4:
                weeds((ix * 4.8 + rng.uniform(0, 4.8), iy * 4.8 + rng.uniform(0, 4.8), 0.3), rng, n=5, h=1.0, rgb=(110, 170, 80))
    pipe([(-22.0, 6.0, 1.0), (-14.0, 9.0, 1.0)], [1.2, 1.0], (120, 96, 70), rng, n=8)  # the rotten log
    for a in (0, 120, 240):
        lump(Vector((-14.0, 9.0, 1.0)) + polar(0.5, a), (0.3, 0.3, 0.3), (88, 70, 54), rng)
    lump((14.0, -8.0, 0.9), (1.5, 1.1, 0.8), (206, 178, 128), rng)  # the split sack, its sand spilt
    disc(1.6, (15.8, -9.0, 0.25), 0.1, (226, 200, 150), rng, n=10)
    roped((10.0, 15.0, 0.25), 1.4, rng, frayed=True)
    lv(0, 1)  # two stones to lift
    lump((6.0, 14.0, 1.1), (1.0, 1.0, 0.9), (168, 160, 150), rng, surface="rock", kind=S.COOL)
    lump((10.0, 15.0, 1.5), (1.4, 1.4, 1.3), (168, 160, 150), rng, surface="rock", kind=S.COOL)
    lv(0)  # the boulder (a model of its own: it is shoved)
    lump((-8.0, -13.0, 2.95), (2.9, 2.9, 2.75), (140, 134, 128), rng, surface="rock", kind=S.COOL)
    lv(1)  # a sandy yard
    box((61.0, 44.5, 0.05), (0, 0.25, 0.2), (230, 202, 150), rng, chance=0.15)
    lv(1, 1)  # a log barbell on two stumps, a boulder on a rope
    for x in (-21.0, -13.0):
        post(1.2, 2.6, (x, 12.0, 0.25), (132, 96, 64), rng, n=9)
        disc(1.0, (x, 12.0, 2.85), 0.04, (222, 190, 140), rng, n=9)
    log_bar((-17.0, 12.0, 3.8), rng, length=11.0, r=1.6)
    post(1.3, 1.8, (-24.0, -6.0, 0.25), (132, 96, 64), rng, n=9)
    turn([(1.42, 0.0), (1.46, 0.1), (1.42, 0.2)], (10.0, 15.0, 1.4), ROPE, rng, n=10)
    pipe([(11.4, 15.0, 1.4), (12.6, 13.6, 0.3), (14.6, 12.4, 0.3)], 0.1, ROPE, rng, n=4)
    for _ in range(8):
        rock((rng.uniform(-28, 28), rng.uniform(-20, 20), 0.2), rng, 0.3)
    lv(2)  # the lifting deck and the barbell's stands (the deck is solid: Areas.luau)
    box((22.0, 13.0, 0.6), (-17.0, 12.0, 0.25), S.WOOD, rng)
    for i in range(11):
        box((1.9, 12.6, 0.1), (-27.0 + i * 2.0, 12.0, 0.85), (166, 116, 72) if i % 2 else (176, 126, 80), rng)
    for sx in (-21.0, -13.0):
        box((0.7, 0.7, 4.2), (sx, 12.0, 0.95), IRON, rng)
        box((1.5, 0.9, 0.4), (sx, 12.0, 5.15), IRON, rng)
    if KIT:
        barbell(rng)
    lv(2, 3)  # a low wall of sandstone blocks, a rack of log barbells, a punching sack on a frame, a stone sledge
    ring_wall(rng, 2.2, SANDSTONE, block=3.4)
    for sx in (2.0, 12.0):
        box((0.8, 1.2, 6.2), (sx, 19.5, 0.25), S.WOOD_DARK, rng)
    for i, z in enumerate((1.6, 3.4, 5.2)):
        box((10.8, 0.4, 0.3), (7.0, 19.5, z - 0.6), S.WOOD, rng)
        log_bar((7.0, 19.0, z), rng, length=9.0, r=0.8 + 0.1 * i)
    fx, fy = 24.0, 8.0
    for dy in (-2.2, 2.2):
        pipe([(fx - 1.5, fy + dy, 0.25), (fx, fy + dy, 9.0)], 0.3, S.WOOD_DARK, rng, n=6)
    box((0.6, 5.6, 0.6), (fx, fy, 8.8), S.WOOD_DARK, rng)
    pipe([(fx, fy, 8.8), (fx, fy, 7.2)], 0.08, IRON, rng, n=4)
    turn([(0.9, 0.0), (1.2, 0.4), (1.25, 2.4), (1.1, 4.2), (0.3, 4.6)], (fx, fy, 2.6), (196, 160, 110), rng, n=10)
    for zz in (3.4, 5.6):
        turn([(1.26, 0.0), (1.3, 0.15), (1.26, 0.3)], (fx, fy, zz), (150, 104, 64), rng, n=10)
    sx, sy = 19.0, -10.0  # the stone sledge
    prism([(-2.6, -1.6), (2.0, -1.6), (2.8, -0.8), (2.8, 0.8), (2.0, 1.6), (-2.6, 1.6)], (sx, sy, 0.25), 1.2, (160, 160, 168), rng, kind=S.COOL)
    box((3.4, 2.2, 0.4), (sx - 0.2, sy, 1.45), (190, 190, 196), rng, kind=S.COOL)
    pipe([(sx + 2.8, sy - 0.8, 0.9), (sx + 5.0, sy - 2.0, 0.3), (sx + 6.0, sy - 0.4, 0.3), (sx + 2.8, sy + 0.8, 0.9)], 0.12, ROPE, rng, n=4)
    lv(3, 3)  # boulders on ropes along the wall
    for x, r in ((-26.0, 1.2), (-22.0, 1.6), (-17.5, 1.9)):
        roped((x, -16.0, 0.25), r, rng)
    lv(4, 4)  # a walled yard: taller walls with pillars, iron weights on racks, a pulley tower with its boulder, banners
    ring_wall(rng, 4.6, SANDSTONE, pillars=6.4, cap=(204, 160, 112))
    for i, r in enumerate((1.0, 1.3, 1.6, 1.9)):
        weight((2.0 + i * 3.6, 19.6, 0.25), r, rng, IRON, axis=90)
    box((14.0, 1.2, 0.5), (7.4, 19.6, 0.25), S.WOOD_DARK, rng)
    px, py = 22.0, 10.0
    for dx in (-1.6, 1.6):
        box((1.0, 1.0, 16.0), (px + dx, py + 2.0, 0.25), S.WOOD_DARK, rng)
    box((5.0, 1.2, 1.0), (px, py + 2.0, 16.0), S.WOOD_DARK, rng)
    box((1.0, 7.0, 1.0), (px, py - 1.0, 15.0), S.WOOD_DARK, rng)
    for k in range(3):
        box((0.7, 0.6, 0.6), (px, py + 2.0, 0.25 + k * 5.2 + 4.0), IRON, rng)
    post(0.8, 0.5, (px - 0.25, py - 3.6, 14.6), IRON, rng, n=10, rot=(0, 90, 0))
    pipe([(px, py - 4.2, 14.6), (px, py - 4.2, 9.6)], 0.12, ROPE, rng, n=4)
    pipe([(px, py - 3.0, 14.6), (px, py + 1.3, 1.0)], 0.12, ROPE, rng, n=4)
    lump((px, py - 4.2, 7.0), (2.6, 2.6, 2.5), (168, 160, 150), rng, surface="rock", kind=S.COOL)
    turn([(2.6, 0.0), (2.66, 0.15), (2.6, 0.3)], (px, py - 4.2, 6.6), ROPE, rng, n=10)
    for x in (-20.0, 20.0):
        banner((x, 21.6, 0.25), 8.0, 2.2, 4.2, (236, 224, 196), rng, trim=STRENGTH)
    lv(4)  # chalk bowls
    for x, y in ((-3.0, 15.0), (-1.0, 16.4), (14.0, -15.0)):
        turn([(0.9, 0.0), (1.4, 0.5), (1.5, 0.9)], (x, y, 0.25), (150, 104, 64), rng, n=10)
        disc(1.25, (x, y, 0.95), 0.12, S.WHITE, rng, n=10, kind=S.PALE)
    lv(5, 5)  # the arena: carved walls capped in gold, a round floor, golden weights, the golden boulder on chains,
    # statues of a rhino and an elephant, banners and braziers
    ring_wall(rng, 4.8, SANDSTONE, pillars=7.0, cap=S.GOLD)
    for i in range(9):  # a carved frieze along the back wall
        box((2.4, 0.3, 1.2), (-24.0 + i * 6.0, 21.6, 2.4), (204, 160, 112), rng)
        box((1.0, 0.34, 0.5), (-24.0 + i * 6.0, 21.6, 2.75), S.GOLD, rng)
    cx_, cy_ = 12.0, -1.0
    for band, (r0, r1, n) in enumerate(((0.0, 5.0, 8), (5.2, 10.4, 16))):
        for i in range(n):
            slab(r0, r1, i * 360 / n + 0.5, (i + 1) * 360 / n - 0.5, 0.25, 0.08, SANDSTONE if (i + band) % 2 else (234, 204, 160), rng, centre=(cx_, cy_), step=7.5)
    slab(10.6, 11.6, 0, 360, 0.25, 0.5, (204, 160, 112), rng, centre=(cx_, cy_), step=10)
    slab(10.5, 11.7, 0, 360, 0.75, 0.12, S.GOLD, rng, centre=(cx_, cy_), step=10)
    for a in (30, 150, 270):  # a tripod of carved posts, the golden boulder hung from it on chains
        foot = Vector((cx_, cy_, 0.25)) + polar(8.6, a)
        pipe([tuple(foot), (cx_, cy_, 17.0)], 0.5, (204, 160, 112), rng, n=6)
        for t in range(7):
            p = Vector((cx_, cy_, 16.6)).lerp(Vector((cx_, cy_, 9.0)) + polar(1.8, a), t / 6)
            post(0.22, 0.7, (p.x, p.y, p.z - 0.35), S.GOLD, rng, n=5)
    lump((cx_, cy_, 17.3), 0.9, S.GOLD, rng)
    lump((cx_, cy_, 7.6), (3.0, 3.0, 2.8), S.GOLD, rng)
    for i, (x, r) in enumerate(((0.0, 1.2), (3.2, 1.5), (6.6, 1.8), (10.4, 2.1))):  # golden weights on a rack
        weight((x, 19.6, 0.25), r, rng, S.GOLD, axis=90)
    for x, name, fit in ((-6.0, "creature_rhino", 9.0), (24.0, "creature_elephant", 9.0)):
        box((6.0, 6.0, 2.0), (x, -16.0, 0.25), SANDSTONE, rng)
        box((6.4, 6.4, 0.3), (x, -16.0, 2.25), S.GOLD, rng)
        actor(name, (x, -16.0, 2.55), 200, statue=S.GOLD, rng=rng, fit=fit, surface=None, kind=S.WARM)
    for x in (-24.0, -14.0, 14.0, 24.0):
        banner((x, 21.6, 0.25), 9.4, 2.4, 5.2, (236, 224, 196), rng, trim=S.GOLD)
    for p in ((-30.0, -21.5), (30.0, -21.5), (-9.0, -21.0), (9.0, -21.0)):
        brazier((*p, 0.25), rng)
    # the lifters
    cast("creature_rhino", (-14.0, -13.0, 0.35), 90)  # shoulder to the boulder
    cast("creature_jackal", (6.0, 11.4, 0.25), 180)  # at the stones
    cast("creature_elephant", (-17.0, 12.0, 0.95), 0, first=2)  # under the bar


# Stamina --------------------------------------------------------------------------------------------------


def parasol(at, r, h, rgb, rng):
    """A striped sunshade: eight gores, its rim at `at`."""
    top = Vector(at) + Vector((0, 0, h))
    for q in range(8):
        a, b = Vector(at) + polar(r, q * 45), Vector(at) + polar(r, q * 45 + 45)
        down = Vector((0, 0, -0.12))
        S.F.mesh("gore", [top, a, b, top + down, a + down, b + down], [(0, 1, 2), (3, 5, 4), (0, 3, 4, 1), (1, 4, 5, 2), (2, 5, 3, 0)], S.F.tone(rgb if q % 2 else S.WHITE), rng)


def lounger(at, rng, rgb, yaw=0.0):
    """A deck chair, its back to local +Y."""
    x, y, z = at
    spin([box((1.5, 4.2, 0.3), (x, y, z + 0.5), S.WOOD, rng), box((1.5, 1.6, 0.3), (x, y + 2.2, z + 0.9), S.WOOD, rng, tilt=(-40, 0)), box((1.3, 3.0, 0.1), (x, y - 0.4, z + 0.8), rgb, rng)] + [box((0.25, 0.25, 0.5), (x + dx, y + dy, z), S.WOOD_DARK, rng) for dx in (-0.6, 0.6) for dy in (-1.8, 1.8)], (x, y), yaw)


def cabana(at, rng, stripe=(60, 170, 170)):
    """A little pavilion: four posts, a striped peaked roof with gold trim, curtains tied back."""
    x, y, z = at
    for dx in (-2.0, 2.0):
        for dy in (-2.0, 2.0):
            post(0.18, 4.4, (x + dx, y + dy, z), S.WOOD_DARK, rng, n=5)
            box((0.7, 0.2, 3.4), (x + dx * 0.86, y + dy, z + 0.6), stripe if dx > 0 else S.WHITE, rng)
    box((4.8, 4.8, 0.3), (x, y, z + 4.4), S.GOLD, rng)
    parasol((x, y, z + 4.7), 3.4, 2.3, stripe, rng)  # its roof, striped
    lump((x, y, z + 7.1), 0.3, S.GOLD, rng)
    box((2.6, 3.8, 0.5), (x, y, z), S.WHITE, rng, kind=S.PALE)


def stamina(rng):
    """The Swim Pool (decision 0146): a muddy puddle on a new ranch, a clear pond among rocks with a jetty, a
    stone-edged pool, a turquoise lagoon with a diving rock, a tiled pool with a slide down a waterfall, and
    at level 5 a terraced lagoon with a golden diving tower, two waterfall slides, fountains and cabanas."""
    yard(rng, "SWIM POOL", STAMINA, (232, 222, 200))
    z0, deck = 0.25, 1.5  # the pool is cut into a raised deck
    x0, x1, y0, y1 = -24.0, 16.0, -8.0, 10.0
    top = z0 + deck
    turquoise = (64, 206, 214)

    def ground(rgb, kind=S.PALE, surface=None):  # the deck round the water, plain (solid: Areas.luau)
        for size, at in (((59.4, 7.2, deck), (-1.1, -11.8)), ((59.4, 5.2, deck), (-1.1, 12.8)), ((6.6, 18.4, deck), (-27.5, 1.0)), ((12.4, 18.4, deck), (22.4, 1.0))):
            box(size, (*at, z0), rgb, rng, kind=kind, surface=surface, chance=0.12)

    lv(0, 0)  # a ruin: a muddy puddle choked with reeds, a sunken plank, a leaky bucket, a flat float
    disc(15.0, (-2.0, 1.0, 0.18), 0.06, (128, 96, 62), rng, n=16, chance=0.3)
    for i, (x, y, r) in enumerate(((-9.0, 1.0, 8.0), (-1.0, 2.5, 7.0), (5.5, 0.0, 6.0))):
        disc(r, (x, y, 0.2), 0.12 - 0.01 * i, (132, 112, 70), rng, n=12, surface="gem", kind=S.WARM, emit=0.05, chance=0.06)
    for x, y in ((-15.0, 5.0), (-12.0, -5.0), (2.0, 8.0), (9.0, -4.0), (-4.0, -6.5), (12.0, 4.0), (-17.0, -1.0)):
        for _ in range(6):
            p = (x + rng.uniform(-1.2, 1.2), y + rng.uniform(-1.2, 1.2))
            h = rng.uniform(2.0, 3.4)
            pipe([(p[0], p[1], 0.2), (p[0] + rng.uniform(-0.3, 0.3), p[1] + rng.uniform(-0.3, 0.3), 0.2 + h)], [0.08, 0.04], (110, 160, 70), rng, n=4)
            if rng.random() < 0.5:
                post(0.16, 0.7, (p[0], p[1], 0.2 + h * 0.7), (120, 80, 50), rng, n=5)
        weeds((x, y, 0.2), rng, n=6, h=1.8, rgb=(104, 160, 72))
    box((7.0, 1.4, 0.24), (-12.0, 7.0, 0.1), (118, 90, 62), rng, yaw=12, tilt=(0, 10))  # the sunken plank, broken
    box((2.4, 1.3, 0.24), (-7.2, 8.4, 0.2), (118, 90, 62), rng, yaw=40)
    bx, by = 10.0, -8.0  # the leaky bucket, rusted, a puddle round it
    turn([(0.9, 0.0), (1.1, 1.6), (1.15, 1.7), (1.0, 1.72)], (bx, by, 0.2), (150, 140, 130), rng, n=10, kind=S.COOL)
    pipe([(bx - 1.1, by, 1.6), (bx, by, 2.5), (bx + 1.1, by, 1.6)], 0.06, IRON, rng, n=4)
    disc(1.8, (bx + 1.2, by - 0.6, 0.2), 0.03, (132, 112, 70), rng, n=10)
    slab(0.8, 1.8, 0, 360, 0.2, 0.22, (240, 130, 40), rng, centre=(-13.0, -9.0), step=40)  # the flat float
    lv(1, 1)  # a small clear pond among rocks, a short plank jetty, one rope of floats
    for i, (x, y, r) in enumerate(((-9.0, 1.0, 8.0), (-1.0, 2.5, 7.0), (5.5, 0.0, 6.0))):
        disc(r, (x, y, 0.2), 0.12 - 0.01 * i, S.WATER, rng, n=12, surface="gem", kind=S.COOL, emit=0.25, chance=0.06)
    for a in range(0, 360, 18):
        rock(Vector((-2.0, 1.0, 0.25)) + Vector((14.0 * math.cos(math.radians(a)), 8.6 * math.sin(math.radians(a)), 0)), rng, rng.uniform(0.9, 1.5), rgb=(156, 156, 164))
    for i in range(5):  # the jetty, out over the water from the north bank
        box((3.2, 1.0, 0.24), (-3.0, 10.4 - i * 1.1, 0.7), S.WOOD if i % 2 else (176, 126, 80), rng)
    for dx in (-1.4, 1.4):
        for y in (10.0, 6.4):
            post(0.18, 0.9, (-3.0 + dx, y, 0.0), S.WOOD_DARK, rng, n=5)
    rope((-15.0, -4.2, 0.35), (9.0, -3.6, 0.35), 0.05, rng)
    for i in range(9):
        lump((-12.4 + i * 2.6, -4.0 + i * 0.07, 0.38), (0.36, 0.36, 0.3), S.WHITE, rng)
    for p in ((-15.0, -4.2), (9.0, -3.6)):
        stake((*p, 0.25), 1.4, rng, r=0.16)
    lv(2)  # the pool: the water, its ladders, steps up from the gate (solid: Areas.luau)
    box((x1 - x0, y1 - y0, 1.15), ((x0 + x1) / 2, (y0 + y1) / 2, z0), turquoise, rng, surface="gem", kind=S.COOL, emit=0.25, chance=0.05)
    for x, y in ((x1 - 1.0, y0), (x0 + 6.0, y1)):
        for dx in (-0.45, 0.45):
            s = 1 if y > 0 else -1
            pipe([(x + dx, y - 0.6 * s, z0 + 0.3), (x + dx, y - 0.6 * s, top + 1.3), (x + dx, y + 0.8 * s, top + 1.3), (x + dx, y + 0.8 * s, top)], 0.09, (220, 224, 232), rng, n=5)
    for i in range(4):
        box((12.0, 1.0, deck * (4 - i) / 4), (0, -15.9 - i * 1.0, z0), (214, 204, 184), rng, kind=S.PALE)
    lv(2, 3)  # two lanes of floats either side of the middle lane
    for y in (-2.6, 4.6):
        for i in range(34):
            lump((x0 + 0.9 + i * 1.16, y, z0 + 1.2), (0.42, 0.3, 0.3), SPEED if i % 2 else S.WHITE, rng)
    lv(2, 2)  # stone edged, a wooden diving board, a little deck
    ground((176, 178, 184), kind=S.COOL, surface="rock")
    for y in (y0 - 0.5, y1 + 0.5):
        wall((x0 - 1.0, y, top), (x1 + 1.0, y, top), 0.35, 1.0, (200, 200, 206), rng, block=2.2, kind=S.COOL)
    for x in (x0 - 0.5, x1 + 0.5):
        wall((x, y0, top), (x, y1, top), 0.35, 1.0, (200, 200, 206), rng, block=2.2, kind=S.COOL)
    box((1.6, 1.2, 1.0), (x1 + 2.6, 1.0, top), S.WOOD_DARK, rng)
    box((6.0, 1.4, 0.24), (x1 + 0.4, 1.0, top + 1.0), S.WOOD, rng)
    dx_, dy_ = 23.0, 11.5
    box((7.0, 5.0, 0.4), (dx_, dy_, top), S.WOOD, rng)
    for x in (dx_ - 3.3, dx_ + 3.3):
        for y in (dy_ - 2.3, dy_ + 2.3):
            box((0.3, 0.3, 1.6), (x, y, top + 0.4), S.WOOD_DARK, rng)
    for a, b in (((dx_ - 3.3, dy_ + 2.3), (dx_ + 3.3, dy_ + 2.3)), ((dx_ + 3.3, dy_ - 2.3), (dx_ + 3.3, dy_ + 2.3))):
        mid = ((a[0] + b[0]) / 2, (a[1] + b[1]) / 2)
        box((abs(b[0] - a[0]) + 0.3, abs(b[1] - a[1]) + 0.3, 0.24), (*mid, top + 1.8), S.WOOD, rng)
    lv(3, 3)  # a turquoise lagoon: sandy edges, a tall diving rock, a wooden deck, palms and palm-thatch umbrellas
    ground((236, 214, 166), kind=S.WARM)
    for p in ((x0 - 1.0, y0 - 1.0), (x0 - 1.0, y1 + 1.0), (x1 + 1.0, y0 - 1.0), (x1 + 1.0, y1 + 1.0)):
        disc(2.4, (*p, top - 0.05), 0.12, (236, 214, 166), rng, n=10)
    for i, (dx, dy, s) in enumerate(((0, 0, 2.6), (1.4, 1.2, 2.2), (-0.8, -1.4, 2.0), (0.4, 0.2, 1.8))):
        lump((21.0 + dx, 1.0 + dy, top + 1.6 + i * 2.2), (s, s, s * 0.9), (150, 146, 140), rng, surface="rock", kind=S.COOL)
    box((3.0, 2.0, 0.4), (19.6, 1.0, top + 9.2), (150, 146, 140), rng, surface="rock", kind=S.COOL)
    for i in range(6):
        box((1.0, 5.0, 0.24), (-22.0 + i * 1.1, -12.6, top), S.WOOD if i % 2 else (176, 126, 80), rng)
    for x, y in ((-30.0, 20.0), (30.0, 20.5), (-30.5, -20.0), (29.5, -20.0), (-22.0, 21.5), (16.0, 21.5)):
        palm((x, y, z0), rng, rng.uniform(0.9, 1.15))
    for x, y in ((-18.0, 13.0), (8.0, -12.0), (-27.0, -12.0)):
        post(0.14, 4.6, (x, y, top), S.WOOD_DARK, rng, n=5)
        parasol((x, y, top + 4.3), 3.0, 1.2, (200, 160, 90), rng)
    lv(4, 4)  # a tiled pool: a slide down a small waterfall, a lifeguard tower, deck chairs, lanterns
    for ix in range(-14, 13):
        for iy in range(-7, 8):
            cx, cy = ix * 2.2 + 1.1, iy * 2.2 + 1.1
            if x0 - 0.2 < cx < x1 + 0.2 and y0 - 0.2 < cy < y1 + 0.2 or abs(cy) > 15.6 or cx > 28 or cx < -30:
                continue
            box((2.1, 2.1, deck), (cx, cy, z0), (232, 230, 222) if (ix + iy) % 2 else (180, 214, 232), rng, kind=S.PALE, chance=0.1)
    for y in (y0 - 0.2, y1 + 0.2):
        box((x1 - x0 + 0.8, 0.4, deck + 0.08), ((x0 + x1) / 2, y, z0), S.WHITE, rng, kind=S.PALE)
    for a in (x0 - 0.2, x1 + 0.2):
        box((0.4, y1 - y0 + 0.8, deck + 0.08), (a, (y0 + y1) / 2, z0), S.WHITE, rng, kind=S.PALE)
    wx, wy = 8.0, 14.0  # the waterfall: a heap of rocks, a slide down its side, falling water
    for i, (dx, dy, s) in enumerate(((0, 0, 3.4), (3.2, 0.6, 2.8), (-3.0, 0.8, 2.6), (1.0, 1.2, 2.4), (-1.0, 0.2, 2.0))):
        lump((wx + dx, wy + dy, top + 1.6 + (i // 3) * 2.8), (s, s * 0.8, s * 0.9), (150, 146, 140), rng, surface="rock", kind=S.COOL)
    box((2.0, 4.6, 0.3), (wx, wy - 3.6, top + 0.2), (130, 200, 236), rng, surface="gem", kind=S.COOL, emit=0.3, tilt=(-50, 0))
    for side in (-1, 1):
        lump((wx + side * 4.6, wy - 0.4, top + 4.2), (0.9, 0.9, 0.7), (90, 170, 80), rng)
    pts = [(wx - 6.0, wy + 1.0, top + 6.2), (wx - 7.6, wy - 2.0, top + 4.0), (wx - 7.2, wy - 5.0, top + 1.6), (wx - 6.4, wy - 6.6, top - 0.2)]
    pipe(pts, 0.9, (90, 160, 230), rng, n=8)
    pipe([(p[0], p[1], p[2] + 0.5) for p in pts], 0.5, (150, 210, 240), rng, n=6)
    lx, ly = -12.0, -13.0  # the lifeguard's tower
    for dx in (-1.2, 1.2):
        for dy in (-1.0, 1.0):
            pipe([(lx + dx * 1.3, ly + dy * 1.3, top), (lx + dx, ly + dy, top + 6.0)], 0.2, S.WOOD, rng, n=5)
    box((3.0, 2.8, 0.3), (lx, ly, top + 6.0), S.WOOD, rng)
    for dx in (-1.3, 1.3):
        box((0.2, 2.6, 1.2), (lx + dx, ly, top + 6.3), S.WOOD_DARK, rng)
    roof(3.8, 3.6, 1.4, (lx, ly, top + 8.6), RED, rng)
    for dx in (-1.3, 1.3):
        for dy in (-1.2, 1.2):
            post(0.1, 2.3, (lx + dx, ly + dy, top + 6.3), S.WOOD_DARK, rng, n=4)
    for k in range(6):
        box((1.4, 0.2, 0.14), (lx, ly - 1.8 - k * 0.3, top + 0.8 + k * 0.9), S.WOOD, rng)
    for i, x in enumerate((20.0, 23.0, 26.0)):
        lounger((x, -12.0, top), rng, (SPEED, RED, (255, 190, 60))[i])
    for x, y in ((-29.5, -15.0), (-29.5, 14.0), (27.5, -15.0), (27.5, 14.5), (-6.0, -15.0), (6.0, -15.0)):
        lantern((x, y, top), rng, h=4.6)
    lv(5, 5)  # a terraced lagoon: mosaic tiles, a golden diving tower, two waterfall slides, fountains, striped cabanas
    blues = ((40, 120, 200), (70, 176, 220), S.GOLD, (230, 236, 240))
    for ix in range(-14, 13):
        for iy in range(-7, 8):
            cx, cy = ix * 2.2 + 1.1, iy * 2.2 + 1.1
            if x0 - 0.2 < cx < x1 + 0.2 and y0 - 0.2 < cy < y1 + 0.2 or abs(cy) > 15.6 or cx > 28 or cx < -30:
                continue
            ring_ = max(abs(ix + 2), abs(iy)) % 4
            box((2.1, 2.1, deck), (cx, cy, z0), blues[ring_] if ring_ < 3 else (232, 226, 214), rng, kind=S.PALE, chance=0.1)
    for y in (y0 - 0.2, y1 + 0.2):
        box((x1 - x0 + 0.8, 0.5, deck + 0.14), ((x0 + x1) / 2, y, z0), S.GOLD, rng)
    for a in (x0 - 0.2, x1 + 0.2):
        box((0.5, y1 - y0 + 0.8, deck + 0.14), (a, (y0 + y1) / 2, z0), S.GOLD, rng)
    box((44.0, 6.4, 4.0), (-4.0, 18.6, z0), (214, 200, 176), rng, surface="rock", kind=S.PALE)  # the terrace behind
    box((44.6, 7.0, 0.4), (-4.0, 18.6, z0 + 4.0), (238, 230, 214), rng, kind=S.PALE)
    for i in range(10):  # its mosaic face
        box((3.8, 0.2, 1.6), (-24.0 + i * 4.44, 15.32, top + 0.6), (40, 120, 200) if i % 2 else S.GOLD, rng)
    for x in (-14.0, 6.0):  # two slides from it, a fall of water beside each
        pts = [(x, 18.6, z0 + 4.4), (x + 2.6, 16.4, top + 2.6), (x + 1.0, 12.2, top + 0.8), (x - 1.0, 9.4, top - 0.1)]
        pipe(pts, 1.0, S.GOLD, rng, n=8)
        pipe([(p[0], p[1], p[2] + 0.55) for p in pts], 0.6, (140, 210, 240), rng, n=6)
        box((2.4, 0.4, 3.6), (x - 3.4, 15.3, top + 0.4), (130, 210, 240), rng, surface="gem", kind=S.COOL, emit=0.35)
    tx, ty = 21.5, 1.0  # the golden diving tower
    for sx in (-1.3, 1.3):
        for sy in (-1.3, 1.3):
            box((0.45, 0.45, 12.4), (tx + sx, ty + sy, top), S.GOLD, rng)
    for i, (h, reach) in enumerate(((3.6, 4.6), (7.6, 5.4), (11.6, 6.2))):
        box((3.4, 3.4, 0.35), (tx, ty, top + h), S.WHITE, rng, kind=S.PALE)
        box((reach, 1.5, 0.22), (tx - 1.7 - reach / 2, ty, top + h + 0.35), S.GOLD if i % 2 == 0 else (40, 120, 200), rng)
        for k in range(8):
            box((0.2, 1.4, 0.14), (tx + 1.85, ty, top + h - 3.6 + k * 0.5), S.GOLD, rng)
    for x, y in ((-26.5, -12.0), (24.5, -12.0)):  # fountains
        turn([(2.4, 0.0), (2.6, 0.4), (2.2, 0.8), (0.5, 1.0), (0.4, 2.6), (1.4, 3.0), (1.5, 3.3)], (x, y, top), (238, 230, 214), rng, n=12, kind=S.PALE)
        slab(2.3, 2.6, 0, 360, top + 0.8, 0.12, S.GOLD, rng, centre=(x, y), step=30)
        neon(S.k.cyl(2.1, 0.1, (x, y, top + 0.7), n=12), (140, 220, 245), 1.2)
        neon(S.k.cyl(0.2, 1.6, (x, y, top + 4.0), n=6, r2=0.05), (140, 220, 245), 1.6)
    for x, y in ((-27.5, 12.0), (-27.5, 4.0), (24.0, 12.5), (26.5, -4.0)):
        cabana((x, y, top), rng)
    # the swimmers
    cast("creature_tortoise", (-8.0, 1.0, 0.1), 90, last=1)  # in the pond
    cast("creature_rhino", (-10.0, -6.2, z0 + 0.3), 90, first=2)  # a lane each
    cast("creature_tortoise_gemshell", (7.0, 4.6, z0 + 0.3), -90, first=2)


# Mana -----------------------------------------------------------------------------------------------------


def shelf(rng, at, yaw, tall=9.0):
    """A bookcase facing local -Y, its shelves full of books."""
    c, s = math.cos(math.radians(yaw)), math.sin(math.radians(yaw))

    def p(x, y, z):
        return (at[0] + x * c - y * s, at[1] + x * s + y * c, at[2] + z)

    box((6.4, 1.6, tall), p(0, 0.2, 0), S.WOOD_DARK, rng, yaw)
    box((7.0, 2.0, 0.5), p(0, 0.2, tall), S.WOOD, rng, yaw)
    spines = ((170, 60, 70), (60, 110, 180), (70, 150, 100), (220, 180, 80), (130, 80, 170), (220, 220, 210), (200, 110, 60))
    for row in range(int((tall - 0.8) // 1.9)):
        zz = 0.5 + row * 1.9
        box((6.0, 1.4, 0.16), p(0, -0.1, zz), S.WOOD, rng, yaw)
        x = -2.85
        while x < 2.7:
            w, h = rng.uniform(0.22, 0.5), rng.uniform(1.0, 1.55)
            lean = rng.uniform(-9, 9) if rng.random() < 0.15 else 0
            box((w, 1.0, h), p(x + w / 2, -0.55, zz + 0.16), spines[rng.randrange(len(spines))], rng, yaw, tilt=(0, lean))
            x += w + 0.04


def crystal(rng):
    """The library's great crystal over the open book: five shards in a gold band. It moves: it turns."""
    for i, (h, w, off) in enumerate(((7.0, 2.2, (0, 0)), (4.0, 1.3, (1.6, 0.6)), (3.4, 1.1, (-1.5, -0.5)), (2.8, 0.9, (0.3, -1.6)), (2.6, 0.9, (-0.6, 1.5)))):
        base = Vector((off[0], 2 + off[1], 8.0 + i * 0.25))
        gem(base, base + Vector((off[0] * 0.25, off[1] * 0.25, h)), w, (MANA, (150, 120, 255))[i % 2], rng=rng)
        gem(base, base - Vector((off[0] * 0.1, off[1] * 0.1, h * 0.45)), w, (MANA, (150, 120, 255))[i % 2], rng=rng)
    slab(1.25, 1.5, 0, 360, 8.3, 0.34, S.GOLD, rng, centre=(0, 2), step=45)  # the band that holds them


def tower(rng, h, rgb, r=22.2, a0=-30.0, a1=210.0, courses=None, kind=S.COOL):
    """The library's round wall about its middle (0, 2), open to the gateway: courses of slate blocks."""
    rows = courses or max(1, round(h / 2.4))
    for row in range(rows):
        n = round((a1 - a0) / 11)
        off = (a1 - a0) / n / 2 * (row % 2)
        for i in range(n):
            b0, b1 = a0 + i * (a1 - a0) / n + off + 0.6, a0 + (i + 1) * (a1 - a0) / n + off - 0.6
            slab(r, r + 1.4, b0, min(b1, a1), 0.55 + row * h / rows, h / rows - 0.08, rgb if (i + row) % 3 else (rgb[0] + 12, rgb[1] + 12, rgb[2] + 16), rng, centre=(0, 2), step=4, kind=kind, chance=0.15)


def dome(rng, z, rgb, ribs, r=23.0, rise=16.0):
    """A ribbed dome over the tower: ribs from the top of its wall to a crown over its middle, panels between
    those over its back (the front stays open, so the middle can be seen)."""
    def at(f, a):
        return Vector((0, 2, z)) + polar(r * math.cos(f), a, rise * math.sin(f))

    for k in range(6):
        f0, f1 = k * math.pi / 12, (k + 1) * math.pi / 12
        slab(max(0.5, r * math.cos(f1) - 0.8), r * math.cos(f0) + 0.4, 40, 140, z + rise * math.sin(f0), rise * (math.sin(f1) - math.sin(f0)) + 0.2, rgb, rng, centre=(0, 2), step=8, kind=S.COOL)
    for a in range(-30, 211, 30):
        pipe([at(k * math.pi / 14, a) for k in range(8)], 0.45, ribs, rng, n=5)
    post(2.2, 1.2, (0, 2, z + rise - 0.6), ribs, rng, n=10)
    post(0.6, 4.0, (0, 2, z + rise + 0.6), ribs, rng, n=6, r2=0.0)


def mana(rng):
    """The Magic Library (decision 0146): a tumbled ring of mossy stones on a new ranch, a circle of standing
    stones, a low round wall of shelves, an open-topped tower, a taller domed tower with a spiral stair, and
    at level 5 a golden-domed spire with rings of books and a giant crystal over it."""
    yard(rng, "MAGIC LIBRARY", MANA, (72, 74, 104), kind=S.COOL)
    slate, pale, purple = (82, 84, 118), (112, 116, 156), (170, 110, 255)
    spines = ((170, 60, 70), (60, 110, 180), (220, 180, 80), (130, 80, 170))
    lv(0, 0)  # a ruin: a tumbled ring of mossy slate, a rotten lectern, a tattered book, a dull cracked crystal
    for i in range(22):
        if i % 7 == 3:
            continue
        p = Vector((0, 2, 0.25)) + polar(13.0 + rng.uniform(-0.8, 0.8), i * 360 / 22 + rng.uniform(-4, 4))
        for k in range(1 if i % 3 else 2):
            lump((p.x, p.y, p.z + 0.7 + k * 1.2), (1.5, 1.1, 0.75), (104, 108, 126), rng, surface="rock", kind=S.COOL)
        if i % 2:
            lump((p.x + 0.3, p.y, p.z + 1.3 + (i % 3 == 0) * 1.2), (0.9, 0.7, 0.3), (96, 150, 70), rng)
    post(0.3, 2.6, (0, 2.0, 0.25), (110, 84, 60), rng, n=6, rot=(0, 6, 0))
    box((2.4, 1.7, 0.2), (0.1, 2.0, 2.85), (120, 92, 64), rng, tilt=(-18, 4))
    box((1.8, 1.3, 0.12), (0.1, 1.9, 3.08), (226, 212, 180), rng, tilt=(-18, 4), kind=S.PALE)
    box((1.4, 1.0, 0.24), (-3.0, -1.5, 0.25), (130, 60, 70), rng, yaw=30)
    for h, w, lean in ((2.2, 0.8, (5.0, 6.0)), (1.4, 0.6, (5.8, 6.6))):
        shard(Vector((lean[0], lean[1], 0.25)), Vector((lean[0] + 0.3, lean[1] + 0.2, 0.25 + h)), w, w, (120, 118, 132), rng, kind=S.COOL)
    lv(1)  # the floor: rings of slate (solid: Areas.luau), the great book on its stand
    for band, (r0, r1, n) in enumerate(((0.0, 4.6, 8), (4.8, 10.4, 16), (10.6, 16.6, 24))):
        for i in range(n):
            slab(r0, r1, i * 360 / n + 0.3, (i + 1) * 360 / n - 0.3, 0.25, 0.3, slate if (i + band) % 2 else pale, rng, centre=(0, 2), step=7.5, kind=S.COOL, chance=0.3)
    turn([(3.0, 0.0), (3.3, 0.5), (2.2, 0.9), (1.6, 2.6), (2.4, 3.2)], (0, 2, 0.55), (150, 152, 190), rng, n=10, kind=S.COOL)
    for side in (-1, 1):
        box((2.6, 3.4, 0.4), (side * 1.32, 2.0, 3.9), S.WHITE, rng, kind=S.PALE, tilt=(0, side * 12))
        box((2.8, 3.6, 0.2), (side * 1.36, 2.0, 3.72), (130, 60, 90), rng, tilt=(0, side * 12))
    for x, y, yaw, rgb in ((-15.0, -17.0, 8, (90, 60, 140)),):  # a rug and cushions, where a small animal reads
        box((8.6, 5.6, 0.06), (x, y, 0.25), rgb, rng, yaw=yaw, chance=0.08)
        box((7.6, 4.6, 0.07), (x, y, 0.25), S.GOLD, rng, yaw=yaw, chance=0.08)
        box((7.2, 4.2, 0.08), (x, y, 0.25), rgb, rng, yaw=yaw, chance=0.08)
    for i in range(4):
        lump((-18.4 + i * 1.6, -17.0 + (0.8 if i % 2 else -0.6), 0.6), (0.75, 0.75, 0.32), ((200, 80, 110), MANA, S.GOLD, (150, 120, 255))[i], rng)
    for x, y in ((5.0, -3.0), (-6.0, 7.0)):  # a few books stacked on the floor
        for k in range(3):
            box((1.6 - k * 0.15, 1.1, 0.3), (x, y, 0.55 + k * 0.3), spines[(k + int(x)) % 4], rng, yaw=k * 17)
    lv(1, 1)  # a circle of standing slate stones, a faint crystal on a little plinth
    for i in range(8):
        a = 22.5 + i * 45
        if a == 247.5:
            continue
        p = Vector((0, 2, 0.25)) + polar(18.5, a)
        box((2.6, 1.6, rng.uniform(6.5, 8.5)), p, (112, 114, 140), rng, yaw=a + 90, bevel=0.3, surface="rock", kind=S.COOL)
    lv(1, 2)
    box((1.8, 1.8, 2.2), (5.5, 5.0, 0.55), (150, 152, 190), rng, kind=S.COOL)
    box((2.2, 2.2, 0.3), (5.5, 5.0, 2.75), (120, 122, 160), rng, kind=S.COOL)
    gem((5.5, 5.0, 3.1), (5.5, 5.0, 6.0), 1.1, purple, 1.4, rng)
    gem((5.5, 5.0, 3.1), (5.5, 5.0, 2.3), 1.1, purple, 1.4, rng)
    lv(2, 2)  # a low round wall of slate, low curved shelves set in it
    tower(rng, 5.0, slate, courses=2)
    for i in range(7):
        if i == 3:
            continue
        a = 30 + i * 20
        shelf(rng, Vector((0, 2, 0.55)) + polar(21.0, a), a - 90, tall=4.6)
    lv(2)  # candles about the floor
    for a in (200, 230, 310, 340, 60, 120):
        c = Vector((0, 2, 0.55)) + polar(15.2, a)
        for k, (dx, dy, h) in enumerate(((0, 0, 1.4), (0.5, 0.3, 0.9), (-0.4, 0.4, 1.1))):
            post(0.14, h, (c.x + dx, c.y + dy, c.z), (240, 232, 210), rng, n=6, kind=S.PALE)
            neon(S.k.ico(0.14, (c.x + dx, c.y + dy, c.z + h + 0.2), subdiv=1), (255, 200, 90), 3.0)
    lv(3, 3)  # an open-topped tower round the shelves
    tower(rng, 13.0, slate)
    lv(3)  # tall curved shelves, glowing runes on the floor and a star of gold inlay
    for i in range(7):
        if i == 3:  # the middle bay is the window's
            continue
        a = 30 + i * 20
        shelf(rng, Vector((0, 2, 0.55)) + polar(21.0, a), a - 90, tall=9.5 if i % 2 else 11.0)
    for i in range(24):
        a = i * 15
        neon(prism([(-0.2, -0.75), (0.2, -0.75), (0.2, 0.75), (-0.2, 0.75)], Vector((0, 2, 0.56)) + polar(10.5, a), 0.05, MANA, rng, yaw=a), MANA, 2.2)
    for i in range(8):
        prism([(4.9, -0.5), (10.0, 0), (4.9, 0.5)], (0, 2, 0.55), 0.04, S.GOLD, rng, yaw=i * 45, chance=0.1)
    if KIT:
        crystal(rng)
    lv(3, 4)  # open books adrift
    for i in range(9):
        a, r, zz = i * 40 + 12, 6.2 + (i % 3) * 1.1, 5.0 + (i * 1.7) % 5.5
        p = Vector((0, 2, zz)) + polar(r, a)
        for side in (-1, 1):
            box((1.0, 1.3, 0.12), p + polar(0.5 * side, a * 2.3), S.WHITE, rng, yaw=a * 2.3, tilt=(0, side * 14), kind=S.PALE)
        box((2.1, 1.4, 0.1), p - Vector((0, 0, 0.1)), spines[i % 4], rng, yaw=a * 2.3)
    lv(4, 4)  # a taller tower under a dome, a spiral stair up its side
    tower(rng, 18.0, (76, 78, 110))
    dome(rng, 18.55, (70, 72, 104), (112, 116, 156))
    for k in range(26):  # the stair, outside the wall on the east
        a = -36 + k * 4.6
        p = Vector((0, 2, 0)) + polar(25.6, a)
        box((3.0, 1.3, 0.4), (p.x, p.y, 0.25 + k * 0.72), (150, 152, 190), rng, yaw=a, kind=S.COOL)
        box((0.6, 0.6, 0.25 + k * 0.72), (p.x + 1.2 * math.cos(math.radians(a)), p.y + 1.2 * math.sin(math.radians(a)), 0.25), (112, 116, 156), rng, kind=S.COOL)
    lv(4)  # stained glass behind, candles floating in a ring
    wx, wy = 0.0, 22.8
    for i, (x, h) in enumerate(((-2.1, 9.0), (0.0, 11.5), (2.1, 9.0))):
        for j in range(4):
            neon(S.k.box((1.8, 0.3, h / 4 - 0.12), (wx + x, wy, 2.55 + (j + 0.5) * h / 4)), ((255, 120, 170), (120, 150, 255), MANA, (190, 130, 255), (255, 210, 110))[(i + j) % 5], 1.5)
        box((0.3, 0.6, h + 0.6), (wx + x + 1.05, wy, 2.3), (60, 60, 90), rng, kind=S.COOL)
    box((0.3, 0.6, 9.6), (wx - 3.15, wy, 2.3), (60, 60, 90), rng, kind=S.COOL)
    box((7.4, 1.2, 2.0), (wx, wy, 0.55), (150, 152, 190), rng, kind=S.COOL)
    for i in range(12):
        p = Vector((0, 2, 11.0 + (i % 3) * 1.2)) + polar(14.0, i * 30 + 8)
        post(0.2, 1.0, tuple(p), (240, 232, 210), rng, n=6, kind=S.PALE)
        neon(S.k.ico(0.2, (p.x, p.y, p.z + 1.25), subdiv=1), (255, 200, 90), 3.0)
    lv(5, 5)  # the spire: gold dome and bands, runes on its walls, star-map windows, rings of books, a giant crystal over it
    tower(rng, 18.0, (70, 72, 104))
    for z in (0.55, 9.0, 18.4):
        slab(23.5, 24.0, -30, 210, z, 0.6, S.GOLD, rng, centre=(0, 2), step=6)
    dome(rng, 19.0, S.GOLD, S.GOLD)
    for i in range(16):  # runes round the wall
        a = -24 + i * 14.5
        p = Vector((0, 2, 0)) + polar(23.65, a)
        neon(S.k.box((0.7, 0.12, 1.2), (p.x, p.y, 4.6 + (i % 2) * 7.6), (0, 0, a + 90)), MANA, 2.0)
    for a in (40, 70, 110, 140):  # star-map windows
        p = Vector((0, 2, 0)) + polar(22.0, a)
        neon(S.k.box((3.0, 0.2, 5.0), (p.x, p.y, 13.5), (0, 0, a + 90)), (50, 60, 150), 1.2)
        for _ in range(5):
            q = p + polar(-0.2, a) + Vector((rng.uniform(-1.2, 1.2) * math.sin(math.radians(a)), -rng.uniform(-1.2, 1.2) * math.cos(math.radians(a)), rng.uniform(11.4, 15.6)))
            neon(S.k.ico(0.12, tuple(q), subdiv=1), (255, 250, 220), 3.0)
    for ring, (r, zz, n) in enumerate(((8.0, 12.0, 14), (11.0, 15.5, 18))):  # rings of books about the crystal
        for i in range(n):
            a = i * 360 / n + ring * 9
            p = Vector((0, 2, zz + math.sin(math.radians(a * 2)) * 0.8)) + polar(r, a)
            box((1.5, 1.1, 0.34), p, spines[(i + ring) % 4], rng, yaw=a + 90, tilt=(18, -14))
    for i in range(3):  # rings of light
        neon(S.k.ring(3.4 + i * 0.9, 9.0 + i * 1.5, 0.09, None, n=28, sides=5, centre=(0, 2)), (150, 120, 255), 2.0)
    gem((0, 2.0, 44.0), (0, 2.0, 52.0), 3.6, purple, 2.0, rng)  # the giant crystal, hovering over the dome
    gem((0, 2.0, 44.0), (0, 2.0, 40.4), 3.6, purple, 2.0, rng)
    for a in range(0, 360, 72):
        b = Vector((0, 2.0, 43.0)) + polar(4.4, a)
        gem(b, b + Vector((0, 0, 2.6)), 1.0, purple, 2.0, rng)
    # the readers
    cast("creature_meerkat_storm", (-3.4, -3.0, 0.55), -25)
    cast("creature_lion", (-15.0, -15.5, 0.33), 20, first=1)  # on the cushions


# Health ---------------------------------------------------------------------------------------------------

AQUA = (96, 214, 206)
PINK = (255, 170, 200)


def pool(rng, at, r, depth=0.5):
    """A rock pool: a ring of boulders round warm water."""
    x, y, z = at
    disc(r, (x, y, z), depth, AQUA, rng, n=14, surface="gem", kind=S.COOL, emit=0.3, chance=0.06)
    n = max(8, int(r * 2.2))
    for i in range(n):
        a = i * 360 / n + rng.uniform(-6, 6)
        s = rng.uniform(0.9, 1.5)
        lump(Vector((x, y, z + 0.3)) + polar(r + 0.4, a), (s, s * 0.9, s * 0.75), (150, 142, 132), rng, surface="rock", kind=S.COOL)


def steam(rng, at, n=4):
    for i in range(n):
        p = Vector(at) + Vector((rng.uniform(-1.4, 1.4), rng.uniform(-1.4, 1.4), 1.4 + i * 1.3))
        ob = lump(p, (0.9 - i * 0.12, 0.9 - i * 0.12, 0.6 - i * 0.06), S.WHITE, rng, kind=S.PALE)
        ob.data.materials.clear()
        ob.data.materials.append(S.k.mat("steam", (255, 255, 255), kind="flat", emit=0.5, rough=1.0))


def stone_lantern(at, rng):
    x, y, z = at
    post(0.7, 0.4, at, (150, 142, 132), rng, n=6, surface="rock", kind=S.COOL)
    post(0.3, 1.9, (x, y, z + 0.4), (168, 160, 150), rng, n=6, kind=S.COOL)
    post(0.8, 0.3, (x, y, z + 2.3), (150, 142, 132), rng, n=6, kind=S.COOL)
    neon(S.k.box((0.8, 0.8, 0.8), (x, y, z + 3.0)), (255, 220, 150), 2.0)
    post(1.2, 0.8, (x, y, z + 3.4), (120, 114, 108), rng, n=6, r2=0.15, kind=S.COOL)


def bamboo(at, rng, n=7):
    for _ in range(n):
        x, y = at[0] + rng.uniform(-1.6, 1.6), at[1] + rng.uniform(-1.6, 1.6)
        h = rng.uniform(7.0, 11.0)
        for k in range(int(h // 1.6)):
            post(0.16, 1.5, (x, y, at[2] + k * 1.6), (120, 180, 90), rng, n=5)
            post(0.2, 0.1, (x, y, at[2] + k * 1.6 + 1.5), (90, 150, 70), rng, n=5)
        for k in range(4):
            a = rng.uniform(0, 360)
            top = Vector((x, y, at[2] + h - k * 1.2))
            shard(top, top + polar(1.7, a, 0.3), 0.5, 0.08, (104, 176, 84), rng, face=(0, 0, 1))


def soak(rng, at, r, band):
    """A bath: warm water inside a marble rim with a band of tiles round it."""
    x, y, z = at
    slab(r, r + 0.9, 0, 360, z, 0.75, S.MARBLE, rng, centre=(x, y), step=30, kind=S.PALE)
    slab(r + 0.9, r + 1.25, 0, 360, z, 0.5, band, rng, centre=(x, y), step=30)
    disc(r, (x, y, z), 0.5, AQUA, rng, n=12, surface="gem", kind=S.COOL, emit=0.3, chance=0.06)


def hanging(at, rng, rgb=(255, 214, 130), s=1.0):
    """A paper lantern hanging from `at`."""
    x, y, z = at
    pipe([(x, y, z), (x, y, z - 0.6 * s)], 0.04, S.INK, rng, n=4)
    neon(S.k.cyl(0.45 * s, 1.0 * s, (x, y, z - 1.1 * s), n=8), rgb, 1.8)
    post(0.3 * s, 0.14, (x, y, z - 0.68 * s), CRIMSON, rng, n=8)


def health(rng):
    """The Healing Spring (decision 0146): a dry cracked basin on a new ranch, a warm pool among smooth rocks,
    stone-rimmed glowing pools round the source on a terrace, a little shrine, a bathhouse, and at level 5 a
    gold-roofed pagoda over cascading pools, crystal lotus fountains and glowing lanterns."""
    yard(rng, "HEALING SPRING", HEALTH, (150, 196, 120), bare=(128, 176, 96))
    cx, cy, z = 0.0, 1.0, 0.45
    grey, smooth = (176, 176, 182), (226, 226, 222)
    lv(0, 0)  # a ruin: a dry cracked basin, a trickle of murky water, dead lilies, a cracked boulder, dry grass
    disc(5.6, (cx, cy, 0.2), 0.1, (150, 118, 84), rng, n=14, chance=0.3)
    for i in range(14):
        if i in (4, 10):
            continue
        slab(5.6, 6.8, i * 360 / 14 + 2, (i + 1) * 360 / 14 - 2, 0.2, rng.uniform(0.5, 0.9), grey, rng, centre=(cx, cy), step=12, surface="rock", kind=S.COOL)
    for i in range(7):  # cracks in the mud
        a = i * 51 + rng.uniform(-10, 10)
        box((rng.uniform(2.2, 4.4), 0.14, 0.03), tuple(Vector((cx, cy, 0.3)) + polar(1.8, a)), (96, 74, 52), rng, yaw=a)
    disc(1.6, (cx + 1.6, cy - 1.2, 0.29), 0.04, (112, 112, 72), rng, n=10, surface="gem", kind=S.WARM, emit=0.05)
    pipe([(cx + 1.6, cy - 1.2, 0.33), (cx + 3.4, cy - 3.0, 0.33), (cx + 5.0, cy - 3.8, 0.33)], [0.4, 0.25, 0.12], (112, 112, 72), rng, n=4)
    for x, y in ((-2.0, 2.4), (-3.2, -0.4), (1.0, 3.6)):  # dead lilies, drooping
        pipe([(x, y, 0.3), (x + 0.2, y, 1.6), (x + 0.7, y + 0.2, 2.1), (x + 1.0, y + 0.3, 1.6)], [0.07, 0.06, 0.05, 0.04], (130, 96, 60), rng, n=4)
        lump((x + 1.0, y + 0.3, 1.5), (0.3, 0.3, 0.4), (150, 100, 60), rng)
    for dx in (-0.5, 0.5):  # the boulder, split
        lump((cx + 4.6 + dx, cy + 4.0 + dx * 0.4, 1.4), (1.2, 1.6, 1.4), (170, 168, 172), rng, surface="rock", kind=S.COOL)
    for a in range(0, 360, 40):
        weeds(Vector((cx, cy, 0.25)) + polar(rng.uniform(7.4, 9.0), a), rng, n=6, h=1.6)
    lv(1, 1)  # a small warm pool among smooth rocks, lily pads
    bx, by = cx - 6.8, cy - 11.78
    disc(4.0, (bx, by, z), 0.5, AQUA, rng, n=14, surface="gem", kind=S.COOL, emit=0.3, chance=0.06)
    for i in range(11):
        a = i * 360 / 11 + rng.uniform(-6, 6)
        s = rng.uniform(1.1, 1.6)
        lump(Vector((bx, by, z + 0.4)) + polar(4.6, a), (s, s * 0.9, s * 0.7), smooth if i % 3 else grey, rng, surface="rock", kind=S.PALE)
    for dx, dy in ((-1.6, 0.8), (1.2, 1.6), (0.4, -1.8), (-0.4, 2.2)):
        disc(0.6, (bx + dx, by + dy, z + 0.5), 0.05, (100, 180, 90), rng, n=8)
    lv(2)  # the terrace, the source in its basin among rocks
    disc(22.6, (cx, cy, 0.25), 0.2, (236, 230, 214), rng, n=28, kind=S.PALE, chance=0.25)
    soak(rng, (cx, cy, z), 4.8, grey)
    for i in range(7):
        lump(Vector((cx, cy, z + 0.9)) + polar(1.5 if i else 0.0, i * 51), (1.5, 1.4, 1.5 if i else 2.3), (150, 142, 132), rng, surface="rock", kind=S.COOL)
    for i, a in enumerate((240, 300, 0, 180, 60, 120)):  # the baths: two at level 2, two more at each of the next levels
        lv(2 + i // 2)
        p = Vector((cx, cy, z)) + polar(13.6, a)
        soak(rng, p, 4.0, grey)
        neon(S.k.box((2.4, 0.5, 0.1), tuple(Vector((cx, cy, z + 0.05)) + polar(7.25, a)), (0, 0, a)), (150, 240, 226), 1.6)  # its channel from the source
        for side in (-1, 1):
            box((1.6, 1.0, 0.4), p + polar(5.6, a + 180 + side * 24), S.MARBLE, rng, yaw=a + side * 24, kind=S.PALE)
    lv(2, 3)  # a bench, a lantern on a post
    for sx in (-1.6, 1.6):
        box((0.5, 1.2, 1.0), (sx, -13.8, 0.45), S.GOLD, rng)
    box((4.4, 1.6, 0.3), (0, -13.8, 1.45), S.WOOD, rng)
    post(0.22, 6.4, (12.0, -15.0, 0.45), S.WOOD_DARK, rng, n=6)
    box((2.0, 0.24, 0.24), (12.8, -15.0, 6.6), S.WOOD_DARK, rng)
    hanging((13.6, -15.0, 6.6), rng)
    lv(3, 3)  # a small wooden shrine with bells and lanterns on a heap of rocks behind the pools
    sx_, sy_ = 0.0, 21.0
    for i, (dx, dy, s) in enumerate(((0, 0, 3.0), (-2.4, 0.6, 2.0), (2.4, 0.4, 2.2))):
        lump((sx_ + dx, sy_ + dy, 1.2), (s, s * 0.8, s * 0.6), (150, 142, 132), rng, surface="rock", kind=S.COOL)
    box((4.6, 3.6, 0.4), (sx_, sy_, 2.6), S.WOOD, rng)
    for dx in (-1.9, 1.9):
        for dy in (-1.4, 1.4):
            box((0.4, 0.4, 3.6), (sx_ + dx, sy_ + dy, 3.0), S.WOOD_DARK, rng)
    roof(6.0, 5.0, 1.8, (sx_, sy_, 6.6), (150, 80, 60), rng, ridge=3.0)
    turn([(0.2, 0.0), (0.7, 0.3), (0.8, 1.2), (0.3, 1.5)], (sx_, sy_ - 1.0, 4.6), S.GOLD, rng, n=10)
    pipe([(sx_, sy_ - 1.0, 6.1), (sx_, sy_ - 1.0, 6.6)], 0.05, S.INK, rng, n=4)
    for dx in (-2.6, 2.6):
        hanging((sx_ + dx, sy_ - 2.2, 6.6), rng, s=0.7)
    for x in (-5.0, 5.0):
        post(0.2, 5.0, (x, 18.0, 0.45), S.WOOD_DARK, rng, n=5)
    rope((-5.0, 18.0, 5.2), (5.0, 18.0, 5.2), 0.8, rng)
    lv(4, 4)  # a timber bathhouse pavilion
    hx, hy = 0.0, 22.0
    box((9.4, 7.4, 1.0), (hx, hy, 0.25), S.WOOD_DARK, rng)
    for dx in (-4.2, -1.4, 1.4, 4.2):
        for dy in (-3.2, 3.2):
            box((0.5, 0.5, 6.0), (hx + dx, hy + dy, 1.25), S.WOOD, rng)
    for dy in (-3.2, 3.2):
        box((9.0, 0.3, 0.3), (hx, hy + dy, 2.6), S.WOOD, rng)
    box((11.0, 9.0, 0.5), (hx, hy, 7.25), S.WOOD_DARK, rng)
    roof(11.6, 9.4, 3.4, (hx, hy, 7.75), (196, 76, 60), rng, ridge=6.0)
    for dx in (-4.4, 0.0, 4.4):
        hanging((hx + dx, hy - 4.2, 7.2), rng, s=0.8)
    lv(4)  # glowing lilies on the pools, white stones up the way in, stone lanterns
    for a in (240, 300, 0, 180, 60, 120):
        p = Vector((cx, cy, z + 0.55)) + polar(13.6, a)
        for k in range(2):
            q = p + polar(2.0, a + 70 + k * 140)
            disc(0.7, tuple(q), 0.05, (100, 180, 90), rng, n=8)
            neon(S.k.ico(0.4, (q.x, q.y, q.z + 0.3), subdiv=1), (255, 236, 250), 2.0)
    for i in range(16):
        lump((rng.uniform(-3.5, 3.5), -23.0 + i * 0.4, 0.3), (0.5, 0.4, 0.2), S.WHITE, rng, kind=S.PALE)
    for a in (20, 160, 222, 318):
        stone_lantern(Vector((cx, cy, z)) + polar(20.2, a), rng)
    lv(5, 5)  # the sanctuary: a gold-roofed pagoda with golden bells, pools spilling down to the baths, crystal lotus fountains
    px, py = 0.0, 22.0
    box((9.0, 9.0, 1.4), (px, py, 0.25), (226, 220, 206), rng, kind=S.PALE)
    for k, (w, h) in enumerate(((7.0, 4.2), (5.6, 3.4), (4.2, 3.0))):
        zb = 1.65 + sum((4.2, 3.4, 3.0)[:k]) + k * 1.4
        box((w, w, h), (px, py, zb), (180, 50, 50), rng)
        for dx in (-w / 2, w / 2):
            for dy in (-w / 2, w / 2):
                box((0.5, 0.5, h), (px + dx, py + dy, zb), S.GOLD, rng)
                pipe([(px + dx * 1.5, py + dy * 1.5, zb + h + 0.3), (px + dx * 1.5, py + dy * 1.5, zb + h - 0.5)], 0.04, S.INK, rng, n=4)
                turn([(0.1, 0.0), (0.35, 0.2), (0.4, 0.7)], (px + dx * 1.5, py + dy * 1.5, zb + h - 1.2), S.GOLD, rng, n=8)
        roof(w + 3.6, w + 3.6, 1.4, (px, py, zb + h), S.GOLD, rng)
    box((2.0, 0.2, 2.8), (px, py - 3.55, 1.65), (90, 40, 40), rng)
    post(0.3, 4.0, (px, py, 15.9), S.GOLD, rng, n=6, r2=0.05)
    for k in range(4):
        lump((px, py, 16.4 + k * 0.8), 0.4 - k * 0.05, S.GOLD, rng)
    for sx in (-1, 1):  # pools higher up the slope, spilling into the baths
        ux, uy = sx * 18.0, 13.0
        for dx, dy, s in ((0, 0, 2.6), (sx * 1.8, 1.4, 2.0), (-sx * 1.6, 1.6, 1.8)):
            lump((ux + dx, uy + dy, 1.6), (s, s, s * 0.8), (150, 142, 132), rng, surface="rock", kind=S.COOL)
        disc(2.4, (ux, uy, 2.7), 0.3, AQUA, rng, n=12, surface="gem", kind=S.COOL, emit=0.3)
        slab(2.4, 3.0, 0, 360, 2.6, 0.5, S.MARBLE, rng, centre=(ux, uy), step=30, kind=S.PALE)
        d = Vector((sx * 13.6 - ux, 1.0 - uy, 0)).normalized()
        a = math.degrees(math.atan2(d.y, d.x))
        neon(S.k.box((5.0, 1.6, 0.2), (ux + d.x * 4.6, uy + d.y * 4.6, 1.9), (0, 22, a)), (150, 240, 226), 1.6)
    for sx in (-1, 1):  # crystal lotus fountains
        fx, fy = sx * 17.0, -13.0
        turn([(2.0, 0.0), (2.2, 0.4), (1.8, 0.8), (0.5, 1.0), (0.4, 2.2), (1.6, 2.5), (1.7, 2.8)], (fx, fy, 0.45), S.MARBLE, rng, n=12, kind=S.PALE)
        slab(1.6, 1.8, 0, 360, 3.1, 0.14, S.GOLD, rng, centre=(fx, fy), step=30)
        for k in range(8):
            b = Vector((fx, fy, 3.3)) + polar(0.5, k * 45)
            gem(b, b + polar(1.4, k * 45, 1.0), 0.6, HEALTH, 2.4, rng)
        gem((fx, fy, 3.3), (fx, fy, 5.4), 0.7, HEALTH, 2.4, rng)
    for x0_ in (-23.0, 11.0):  # glowing lanterns strung either side of the pagoda
        a, b = Vector((x0_, 17.0, 7.0)), Vector((x0_ + 12.0, 17.0, 7.0))
        for q in (a, b):
            post(0.2, 7.2, (q.x, q.y, 0.25), S.GOLD, rng, n=5)
        rope(a, b, 1.0, rng, r=0.05, rgb=S.INK)
        for t in (0.25, 0.5, 0.75):
            p = a.lerp(b, t) - Vector((0, 0, 1.0 * math.sin(math.pi * t)))
            hanging(tuple(p), rng, s=0.6)
    # the bathers
    cast("creature_tortoise", (cx, cy - 3.0, 0.3), 20, last=0)
    cast("creature_tortoise_gemshell", (cx - 6.8, cy - 11.8, z + 0.1), 30, first=1)
    cast("creature_flamingo", (cx + 6.8, cy - 11.8, z + 0.1), -30, first=2)


# Defence --------------------------------------------------------------------------------------------------

WALL = (178, 178, 192)
LOG = (156, 108, 66)


def shield(at, yaw, rng, rgb, tall=3.2, wide=2.3):
    """A shield standing on `at`, its face towards local -Y."""
    ob = prism([(-wide / 2, 0), (-wide / 2, tall * 0.55), (0, tall), (wide / 2, tall * 0.55), (wide / 2, 0), (0, -tall * 0.2)], (0, 0, 0), 0.3, rgb, rng)
    ob.data.transform(Matrix.Translation(Vector(at) + Vector((0, 0, tall * 0.2))) @ Matrix.Rotation(math.radians(yaw), 4, "Z") @ Matrix.Rotation(math.radians(90), 4, "X"))
    S.paint(ob, rgb, rng, chance=0.12)
    c, s = math.cos(math.radians(yaw)), math.sin(math.radians(yaw))
    lump((at[0] + 0.2 * s, at[1] - 0.2 * c, at[2] + tall * 0.62), (0.4, 0.4, 0.4), S.GOLD, rng)
    return ob


def dummy(at, yaw, rng, rgb):
    """A straw man on a post behind a shield, facing local -Y."""
    x, y, z = at
    c, s = math.cos(math.radians(yaw)), math.sin(math.radians(yaw))
    post(0.3, 5.2, at, S.WOOD_DARK, rng, n=6)
    box((4.0, 0.36, 0.36), (x, y, z + 3.6), S.WOOD_DARK, rng, yaw=yaw)
    lump((x, y, z + 3.2), (1.0, 0.75, 1.3), HAY, rng)
    lump((x, y, z + 5.5), 0.75, HAY, rng)
    post(0.85, 0.5, (x, y, z + 5.9), IRON, rng, n=8, r2=0.5, kind=S.COOL)
    shield((x + 0.9 * s - 0.3 * c, y - 0.9 * c - 0.3 * s, z + 1.6), yaw, rng, rgb)
    post(1.1, 0.3, at, HAY, rng, n=8)


def pad(rng, x, y, r=3.0):
    """Where an animal braces: a ring in the yard's colour on the floor."""
    slab(r - 0.5, r, 0, 360, 0.37, 0.08, DEFENCE, rng, centre=(x, y), step=30)
    disc(r - 0.5, (x, y, 0.37), 0.05, (240, 232, 210), rng, n=12, kind=S.PALE)


def ram_log(rng, x=0.0, y=8.0):
    """A ram's log with its padded head and iron bands. It moves: it swings at the animal on the pad."""
    post(1.0, 8.4, (x, y + 4.0, 3.6), LOG, rng, n=8, rot=(90, 0, 0))
    post(1.3, 1.5, (x, y - 4.3, 3.6), HAY, rng, n=8, rot=(90, 0, 0))
    for dy in (-3.9, 2.6):
        post(1.08, 0.4, (x, y + dy, 3.6), IRON, rng, n=8, rot=(90, 0, 0), kind=S.COOL)


def ram(rng, x, y):
    """A ram: a log slung from a frame, its padded head towards the pad to its south, where an animal
    braces against it."""
    for sx in (-3.4, 3.4):
        for sy in (-1, 1):
            pipe([(x + sx, y + sy * 4.0, 0.25), (x + sx, y + sy * 0.3, 9.2)], 0.36, (150, 104, 64), rng, n=6)
        lump((x + sx, y, 9.3), 0.6, S.GOLD, rng)
    box((7.8, 0.8, 0.8), (x, y, 8.6), S.WOOD_DARK, rng)
    if KIT:
        ram_log(rng, x, y)
        for dy in (-2.4, 2.4):  # the ropes it hangs by (the game draws its own, which follow the log)
            pipe([(x, y + dy * 0.2, 8.6), (x, y + dy, 4.6)], 0.09, IRON, rng, n=4)
    pad(rng, x, y - 9.0)


def thrower(rng, x, y, yaw):
    """A ball thrower on wheels, its barrel along `yaw` degrees, padded balls piled beside it."""
    c, s = math.cos(math.radians(yaw)), math.sin(math.radians(yaw))
    box((4.6, 2.6, 0.7), (x, y, 1.0), S.WOOD_DARK, rng, yaw=yaw)
    for side in (-1, 1):
        post(1.25, 0.5, (x - s * (1.6 * side + 0.25), y + c * (1.6 * side + 0.25), 1.5), S.WOOD, rng, n=10, rot=(90, 0, yaw))
    post(0.95, 5.4, (x - c * 1.8, y - s * 1.8, 2.3), IRON, rng, n=8, rot=(0, 68, yaw), kind=S.COOL)
    post(1.12, 0.6, (x - c * 1.8, y - s * 1.8, 2.3), DEFENCE, rng, n=8, rot=(0, 68, yaw))
    for i in range(6):
        along, row = (i % 3 - 1) * 1.25, i // 3
        lump((x - s * 3.4 + c * (along + row * 0.6), y + c * 3.4 + s * (along + row * 0.6), 0.85 + row * 0.95), 0.62, DEFENCE if i % 2 else S.WHITE, rng)


def keep(rng, x, y):
    """A round stone tower with a crenellated top."""
    post(4.2, 11.0, (x, y, 0.25), WALL, rng, n=10, surface="rock", kind=S.COOL)
    post(4.8, 0.8, (x, y, 11.25), (206, 206, 216), rng, n=10, kind=S.COOL)
    for i in range(10):
        box((1.5, 0.8, 1.3), Vector((x, y, 12.05)) + polar(4.3, i * 36), (206, 206, 216), rng, yaw=i * 36 + 90, kind=S.COOL)
    for zz in (4.0, 8.0):
        box((0.7, 0.3, 1.8), (x, y - 4.1, zz), (60, 56, 70), rng, kind=S.COOL)  # arrow slits


PEN = ((-7.0, -21.0), (-29.0, -21.0), (-29.0, 19.0), (29.0, 19.0), (29.0, -21.0), (7.0, -21.0))  # the pen's sides, open at the gate


def palisade(rng, h, gap=1.1, foot=0.25, rgb=LOG):
    """Sharpened stakes shoulder to shoulder round the pen."""
    for a, b in zip(PEN, PEN[1:]):
        a, b = Vector((*a, foot)), Vector((*b, foot))
        n = max(1, round((b - a).length / gap))
        for i in range(n + (b == Vector((*PEN[-1], foot)))):
            p = a.lerp(b, i / n)
            stake(p, h * rng.uniform(0.92, 1.06), rng, rgb=rgb, r=0.55)


def stone_walls(rng, h, t=2.0, rgb=WALL, cap=(206, 206, 216), merlons=True):
    for a, b in zip(PEN, PEN[1:]):
        wall((*a, 0.25), (*b, 0.25), h, t, rgb, rng, block=4.0, cap=cap, kind=S.COOL)
        if merlons:
            a, b = Vector(a), Vector(b)
            n = max(1, round((b - a).length / 3.2))
            yaw = math.degrees(math.atan2(b.y - a.y, b.x - a.x))
            for i in range(n):
                p = a.lerp(b, (i + 0.5) / n)
                box((1.6, t + 0.3, 1.3), (p.x, p.y, 0.25 + h + 0.4), cap, rng, yaw=yaw, kind=S.COOL)


def watchtower(rng, x, y, h, roof_rgb=CRIMSON):
    """A timber watchtower: four legs, a railed platform, a peaked roof."""
    for dx in (-2.0, 2.0):
        for dy in (-2.0, 2.0):
            pipe([(x + dx * 1.2, y + dy * 1.2, 0.25), (x + dx, y + dy, h + 3.4)], 0.32, S.WOOD_DARK, rng, n=6)
    box((5.4, 5.4, 0.5), (x, y, h), S.WOOD, rng)
    for dy in (-2.6, 2.6):
        box((5.4, 0.3, 1.4), (x, y + dy, h + 0.5), S.WOOD, rng)
    for dx in (-2.6, 2.6):
        box((0.3, 5.4, 1.4), (x + dx, y, h + 0.5), S.WOOD, rng)
    roof(6.6, 6.6, 2.4, (x, y, h + 3.4), roof_rgb, rng)
    lump((x, y, h + 6.0), 0.4, S.GOLD, rng)
    for k in range(int(h / 0.9)):
        box((1.6, 0.2, 0.16), (x - 3.0, y, 0.6 + k * 0.9), S.WOOD, rng)
    for dy in (-0.75, 0.75):
        box((0.2, 0.2, h + 0.4), (x - 3.0, y + dy, 0.25), S.WOOD_DARK, rng)


def defence(rng):
    """The Guard Yard (decision 0146): a broken ring of rotten stakes on a new ranch, a yard of sharpened stakes,
    a palisade pen, a palisade fort with a watchtower, a stone-footed fort with towers, and at level 5 a stone
    citadel with golden shields, crimson banners, a gold-crested gate and armoured statues."""
    yard(rng, "GUARD YARD", DEFENCE, (222, 204, 166), bare=(206, 186, 140))
    paint_ = ((210, 70, 60), SPEED, (255, 200, 60), HEALTH, DEFENCE)
    lv(0, 0)  # a ruin: a broken ring of crooked rotten stakes, a toppled straw man, a cracked shield
    for i in range(40):
        if i % 5 in (1, 3) and rng.random() < 0.7:
            continue
        p = Vector((0, -2, 0.25)) + Vector((24.0 * math.cos(i * math.tau / 40), 19.0 * math.sin(i * math.tau / 40), 0))
        if abs(p.x) < 6 and p.y < -10:
            continue
        stake(p, rng.uniform(1.6, 4.4), rng, rgb=(120, 96, 72), r=0.42, lean=(rng.uniform(-1.4, 1.4), rng.uniform(-1.4, 1.4)))
    for x, y, yaw in ((-16.0, 9.0, 20), (18.0, -8.0, 70), (-20.0, -10.0, 140)):  # fallen stakes
        box((4.0, 0.6, 0.5), (x, y, 0.25), (120, 96, 72), rng, yaw=yaw)
    dx_, dy_ = 12.0, 2.0  # the straw man, fallen, his stuffing out
    pipe([(dx_ - 3.0, dy_, 0.5), (dx_ + 2.6, dy_ + 0.4, 0.5)], 0.3, S.WOOD_DARK, rng, n=6)
    lump((dx_, dy_, 1.0), (1.3, 0.8, 0.75), HAY, rng)
    lump((dx_ + 2.0, dy_ + 0.3, 0.9), 0.7, HAY, rng)
    for _ in range(7):
        lump((dx_ + rng.uniform(-2.5, 2.5), dy_ + rng.uniform(-2.0, 2.0), 0.35), (0.5, 0.3, 0.15), (236, 214, 140), rng)
    for a0, a1, rgb in ((10, 170, (180, 120, 70)), (190, 330, (180, 120, 70))):  # the shield, split in two
        slab(0.4, 2.0, a0, a1, 0.25, 0.25, rgb, rng, centre=(-9.0, -6.0), step=20)
    lump((-9.0, -6.0, 0.55), (0.4, 0.4, 0.2), IRON, rng, kind=S.COOL)
    lv(0)  # two straw men to stand up to (a model of its own: they sway)
    for x in (-3.5, 3.5):
        dummy((x, -12.5, 0.25), 0, rng, DEFENCE if x > 0 else (210, 70, 60))
    lv(1, 4)  # a court of beaten earth (solid: Areas.luau)
    box((52.0, 37.0, 0.12), (0, -2.0, 0.25), (196, 164, 118), rng, chance=0.2)
    lv(1)
    ram(rng, 0.0, 8.0)
    lv(1, 1)  # a small yard of sharpened stakes
    for i in range(44):
        p = Vector((0, -1.5, 0.25)) + Vector((26.0 * math.cos(i * math.tau / 44), 20.5 * math.sin(i * math.tau / 44), 0))
        if abs(p.x) < 6 and p.y < -10:
            continue
        stake(p, 4.4, rng, rgb=LOG, r=0.45)
    lv(2)  # a second ram
    ram(rng, -17.0, 8.0)
    lv(2, 2)  # a palisade pen, a short lookout platform
    palisade(rng, 5.0)
    for dx in (-1.8, 1.8):
        for dy in (-1.8, 1.8):
            box((0.6, 0.6, 5.6), (24.0 + dx, 13.0 + dy, 0.25), S.WOOD_DARK, rng)
    box((4.6, 4.6, 0.4), (24.0, 13.0, 4.0), S.WOOD, rng)
    for dy in (-2.2, 2.2):
        box((4.6, 0.25, 1.2), (24.0, 13.0 + dy, 4.4), S.WOOD, rng)
    for k in range(5):
        box((1.4, 0.2, 0.16), (21.4, 13.0, 0.6 + k * 0.8), S.WOOD, rng)
    lv(2, 3)  # a rack of painted shields
    box((1.0, 12.4, 0.7), (-27.0, 7.0, 0.25), S.WOOD_DARK, rng)
    for i in range(5):
        shield((-26.3, 2.2 + i * 2.4, 0.9), 90, rng, paint_[i], tall=2.8, wide=1.8)
    lv(3)  # the ball throwers and the shields to stand behind
    for side in (-1, 1):
        thrower(rng, side * 27.0, -13.0, 90 + 90 * side)
        pad(rng, side * 14.0, -13.0)
        shield((side * 17.4, -13.0, 0.37), 90 * side, rng, DEFENCE, tall=4.6, wide=3.2)
    lv(3, 3)  # a palisade fort with a watchtower, a wall of painted shields, banners
    palisade(rng, 7.5)
    watchtower(rng, 24.0, 13.0, 9.0)
    for i in range(9):
        shield((-12.0 + i * 3.0, 17.6, 2.0), 0, rng, paint_[i % 5], tall=2.6, wide=2.2)
    for x in (-15.6, 15.6):
        banner((x, 17.0, 0.25), 8.0, 2.0, 4.6, CRIMSON, rng)
    lv(4)  # a third ram, the towers at the back, iron-banded gates standing open, braziers
    ram(rng, 17.0, 8.0)
    for sx in (-23.5, 23.5):
        keep(rng, sx, 19.0)
    for sx in (-1, 1):
        box((5.6, 0.7, 7.0), (sx * 7.2, -18.0, 0.25), (110, 76, 52), rng, yaw=90)
        for z in (1.6, 5.0):
            box((5.7, 0.8, 0.5), (sx * 7.2, -18.0, z), IRON, rng, yaw=90, kind=S.COOL)
        lump((sx * 6.8, -16.4, 3.6), 0.4, IRON, rng, kind=S.COOL)
    for p in ((-10.0, -23.5), (10.0, -23.5), (-6.5, 15.5), (6.5, 15.5)):
        brazier((*p, 0.25), rng)
    lv(4, 4)  # a stone-footed fort: the palisade on a stone footing, stone towers at the gate, red roofs
    stone_walls(rng, 2.2, merlons=False)
    palisade(rng, 5.6, foot=2.45)
    for sx in (-23.5, 23.5):
        roof(10.0, 10.0, 4.4, (sx, 19.0, 12.85), CRIMSON, rng)
        lump((sx, 19.0, 17.5), 0.5, S.GOLD, rng)
    for sx in (-1, 1):
        box((4.0, 4.0, 9.4), (sx * 9.0, -21.0, 0.25), WALL, rng, surface="rock", kind=S.COOL)
        for dx in (-1.4, 0.0, 1.4):
            box((0.9, 4.2, 1.0), (sx * 9.0 + dx, -21.0, 9.65), (206, 206, 216), rng, kind=S.COOL)
    lv(5, 5)  # the citadel: stone walls with golden shields, tall towers flying crimson banners, a gold-crested gate, statues
    stone_walls(rng, 7.5)
    for a, b in zip(PEN, PEN[1:]):
        a, b = Vector(a), Vector(b)
        n = max(1, round((b - a).length / 9.0))
        yaw = math.degrees(math.atan2(b.y - a.y, b.x - a.x))
        for i in range(n):
            p = a.lerp(b, (i + 0.5) / n)
            c, s = math.cos(math.radians(yaw)), math.sin(math.radians(yaw))
            shield((p.x + s * 1.2, p.y - c * 1.2, 2.6), yaw, rng, S.GOLD, tall=3.0, wide=2.4)  # on the inner face
    for sx in (-23.5, 23.5):
        post(4.4, 5.0, (sx, 19.0, 13.35), WALL, rng, n=10, surface="rock", kind=S.COOL)
        for i in range(10):
            box((1.5, 0.8, 1.3), Vector((sx, 19.0, 18.35)) + polar(4.3, i * 36), (206, 206, 216), rng, yaw=i * 36 + 90, kind=S.COOL)
        post(0.14, 5.0, (sx, 19.0, 18.35), S.WOOD_DARK, rng, n=5)
        flag((sx + 1.1, 19.0, 23.2), 2.2, 3.0, CRIMSON, rng)
        for a in (200, 340):
            q = Vector((sx, 19.0, 0)) + polar(4.35, a)
            flag((q.x, q.y, 17.0), 2.4, 7.0, CRIMSON, rng, yaw=a + 90)
    for sx in (-1, 1):  # the gatehouse, its crest
        box((5.0, 5.0, 11.0), (sx * 9.5, -21.0, 0.25), WALL, rng, surface="rock", kind=S.COOL)
        for dx in (-1.7, 0.0, 1.7):
            box((1.0, 5.2, 1.2), (sx * 9.5 + dx, -21.0, 11.25), (206, 206, 216), rng, kind=S.COOL)
        flag((sx * 9.5, -23.6, 10.0), 2.6, 6.4, CRIMSON, rng)
    box((14.0, 3.0, 2.6), (0, -21.0, 9.0), WALL, rng, surface="rock", kind=S.COOL)
    shield((0, -22.7, 9.4), 0, rng, S.GOLD, tall=5.0, wide=4.2)
    for sx in (-1, 1):
        shard(Vector((sx * 1.6, -22.9, 12.4)), Vector((sx * 4.2, -22.9, 14.6)), 1.4, 0.3, S.GOLD, rng)
    for sx in (-1, 1):  # armoured stone statues by the gate
        box((3.4, 3.4, 2.0), (sx * 13.0, -18.6, 0.25), WALL, rng, surface="rock", kind=S.COOL)
        actor("creature_lion", (sx * 13.0, -18.6, 2.25), 0, statue=(196, 196, 206), rng=rng, fit=5.0)
        post(0.9, 0.5, (sx * 13.0, -19.6, 5.4), (176, 176, 190), rng, n=8, r2=0.5, kind=S.COOL)
    for ix in range(10):  # flagstones over the court
        for iy in range(7):
            box((4.9, 4.9, 0.12), (-22.5 + ix * 5.0, -17.0 + iy * 5.0, 0.25), (238, 226, 198) if (ix + iy) % 2 else (226, 212, 180), rng, kind=S.PALE, chance=0.15)
    # the guards
    cast("creature_cheetah", (-3.5, -18.3, 0.25), 180)  # sparring with a straw man
    cast("creature_rhino", (0.0, -0.6, 0.37), 180, first=1)  # braced against the first ram
    cast("creature_lion", (-13.6, -13.0, 0.37), -90, first=3)  # behind a shield, facing a thrower


# The ranch and its six clearings ---------------------------------------------------------------------------

AREAS = (("SPEED TRACK", SPEED, "speed"), ("STRENGTH GYM", STRENGTH, "strength"), ("SWIM POOL", STAMINA, "stamina"), ("MAGIC LIBRARY", MANA, "mana"), ("HEALING SPRING", HEALTH, "health"), ("GUARD YARD", DEFENCE, "defence"))
OUT = 400.0  # a ranch's middle to the middle of a clearing
RING = 132.0  # a clearing's middle to the feet of its mountains
VALLEY = 134.0  # and to the feet of the mountains round the ranch (World.luau's RING)


def mountain(rng, at, foot, tall):
    post(foot, tall, at, (118, 122, 148), rng, n=7, r2=foot * 0.12, rot=(0, 0, rng.uniform(0, 50)), kind=S.COOL, chance=0.3)
    if tall > 98:
        post(foot * 0.36, tall * 0.28, (at[0], at[1], tall * 0.74), S.WHITE, rng, n=7, r2=foot * 0.1, rot=(0, 0, rng.uniform(0, 50)), kind=S.PALE)


def ranch_map(rng):
    """One ranch and its six training areas: each in a clearing of its own beyond the ranch's mountains, at
    the end of a pass that leaves the ranch through a gateway in its stat's colour. The pass to the hub
    leaves to the south; the six others fan out round the rest of the ring."""
    makers = (speed, strength, stamina, mana, health, defence)
    ways = [-90 + (i + 1) * 360 / 7 for i in range(6)]
    # the ranch: its fenced plot (150 studs square) with the house, the barn and the hatchery sketched in
    box((150, 150, 0.3), (0, 0, 0), (120, 176, 84), rng, chance=0.15)
    for a, b in (((-75, -75), (-9, -75)), ((9, -75), (75, -75)), ((75, -75), (75, 75)), ((75, 75), (-75, 75)), ((-75, 75), (-75, -75))):
        fence((*a, 0.3), (*b, 0.3), rng, h=4.2, gap=6.0)
    box((30, 22, 13), (-34, 34, 0.3), (232, 214, 180), rng, kind=S.PALE)  # the house
    roof(34, 26, 9, (-34, 34, 13.3), (176, 70, 60), rng, ridge=14)
    box((30, 20, 13), (36, 36, 0.3), (196, 64, 54), rng)  # the barn
    roof(33, 23, 9, (36, 36, 13.3), (84, 72, 76), rng, ridge=20)
    disc(13, (0, -22, 0.3), 0.6, (226, 214, 190), rng, n=16, kind=S.PALE)  # the hatchery
    for i in range(5):
        actor("egg_meadow" if i % 2 else "egg_wild", Vector((0, -22, 0.9)) + polar(8.0, i * 72), 0, scale=1.6)
    box((14, 60, 0.36), (0, -52, 0), (206, 190, 160), rng, kind=S.PALE)
    actor("creature_lion", (-12, -2, 0.3), 30)
    actor("creature_elephant", (26, -6, 0.3), -60)
    actor("creature_flamingo", (-30, -30, 0.3), 100)
    # the mountains round the ranch, open to the hub's pass (south) and to each area's pass
    for i in range(34):
        a = i * 360 / 34 + rng.uniform(-2, 2)
        foot = rng.uniform(34, 50)
        if min(abs((a - w + 180) % 360 - 180) for w in ways + [-90]) * math.radians(1) * (VALLEY + foot * 0.75) < foot + 12:
            continue  # it would stand in a pass
        mountain(rng, polar(VALLEY + foot * 0.75, a), foot, rng.uniform(60, 105))
    box((18, 240, 0.12), (0, -75 - 120, 0.02), (206, 190, 160), rng, kind=S.PALE)  # the road down to the hub
    words("TO THE HUB", (0, -330, 30), 18, S.WHITE, glow=0.6)
    for (name, colour, _), maker, way in zip(AREAS, makers, ways):
        c = polar(OUT, way)
        area(maker, rng, at=(c.x, c.y), yaw=way - 90)
        clearing(rng, r=RING, gap=(-90.0, 27.0), at=(c.x, c.y), yaw=way - 90)
        # the pass: a path from the plot's fence, through a gateway in the stat's colour, between the mountains
        length = OUT - D * K / 2 - 60  # from near the fence to the area's own gateway
        box((length, 14, 0.1), polar(60 + length / 2, way), (206, 190, 160), rng, yaw=way, kind=S.PALE)
        g = polar(VALLEY - 14, way)
        for side in (-1, 1):
            p = g + polar(11.0, way + 90 * side)
            box((4.0, 4.0, 22.0), p, S.STONE, rng, yaw=way, surface="rock", kind=S.PALE)
            neon(S.k.cyl(1.4, 2.6, (p.x, p.y, 23.6), n=6), colour, 2.4)
            flag(p + polar(2.1, way + 180, 19.0), 3.0, 9.0, colour, rng, yaw=way + 90)
        box((30.0, 3.0, 2.6), g + Vector((0, 0, 22.0)), S.WOOD_DARK, rng, yaw=way + 90)
        box((22.0, 1.0, 6.0), g + Vector((0, 0, 14.5)), colour, rng, yaw=way + 90, chance=0.08)
        for side in (-1, 1):  # the walls of the pass
            for k in range(5):
                foot = rng.uniform(30, 40)
                mountain(rng, polar(VALLEY + 22 + k * 28, way) + polar(26 + foot * 0.8, way + 90 * side), foot, rng.uniform(55, 90))
        label = polar(OUT, way, 150.0)
        words(name, label, 20, colour, glow=1.2)  # read from the south, where the card looks from


# The cards -------------------------------------------------------------------------------------------------

HERO = ((-150, -175, 150), (0, 8, 5), 34)


def site(maker):
    """An area alone in its clearing, its pass to the south."""

    def build(rng):
        area(maker, rng)
        clearing(rng, r=RING, gap=(-118.0, 46.0))

    return build


def shots(close):
    """The finished area, the same view at upgrade levels 0 to 4, and one close look."""
    return [(*HERO, S.TOP)] + [(*HERO[:2], 44, level) for level in range(S.TOP)] + [(*close, S.TOP)]


SCENES = [
    dict(name="train_speed", build=site(speed), shots=shots(((-74, -52, 15), (12, -22, 9), 28))),
    dict(name="train_strength", build=site(strength), shots=shots(((-88, -22, 16), (-42, 30, 13), 28))),
    dict(name="train_stamina", build=site(stamina), shots=shots(((-92, -34, 20), (-18, 4, 6), 28))),
    dict(name="train_mana", build=site(mana), shots=shots(((-12, -60, 13), (0, 10, 22), 24))),
    dict(name="train_health", build=site(health), shots=shots(((-10, -58, 12), (0, 6, 15), 24))),
    dict(name="train_defence", build=site(defence), shots=shots(((-44, -56, 13), (0, 18, 10), 26))),
    dict(
        name="ranch_map",
        build=ranch_map,
        shots=[
            ((-190, -830, 1080), (0, 40, 0), 30),  # the ranch and its six clearings from the south
            ((0, -1, 2300), (0, 0, 0), 50),  # the plan
            ((70, -60, 58), (-124, 100, 10), 28),  # from the ranch: the gateways of two of the passes
            ((-141, 32, 15), (-390, 89, 16), 30),  # in a pass, looking into its clearing
        ],
    ),
]
