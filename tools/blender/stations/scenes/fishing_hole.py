"""The Fishing Hole (decision 0158): a look for every level, from a few rotten planks at 0 to a gold-trimmed pier at 5.

Built like the homestead's buildings and with their helpers (scenes/ranch_tiers.py): 1 unit = 1 stud, its front (-Y)
to the homestead. It stands on the bank of the oasis pond (ValleyMap.FISH): the bank is level at z = 0 to y = SHORE, the
pond's face is WATER below it beyond, and the jetty runs out over the water along +Y. assets/homestead.py sets `T` to
its ranch_tiers module and builds these as `home_fishing_<level + 1>`. Where the player stands to fish (`TIP`) and what
is solid are in src/stations/Ranch.luau (`LOOKS.fishing`): change the two together.
"""

import math

T = None  # scenes/ranch_tiers.py, set by assets/homestead.py so both share one kit
WATER = -2.0  # the pond's face, below the bank
SHORE = 8.0  # where the bank ends and the water starts
BED = -16.0  # how deep the piles go
DECK = 0.6  # the deck's top above the bank
TIP = (13.0, 19.0, 23.0, 27.0, 30.0, 32.0)  # where the player stands to fish, by look (Ranch.luau: FISH_TIP)
REED, CATTAIL = (110, 150, 70), (120, 82, 50)
TIN, ROPE, NET = (150, 156, 160), (196, 170, 120), (206, 190, 150)
SKY, TEAL = (70, 120, 170), (60, 150, 150)


def deck(y0, y1, w, rng, rgb=None, gaps=(), rough=0.0, piles=4.0, pile_rgb=None, caps=None, x=0.0):
    """Planks across from y0 to y1, `w` wide, their top at DECK, on two stringers and a pair of piles every `piles`."""
    rgb = rgb or T.WOOD
    n = max(2, round((y1 - y0) / 0.95))
    step = (y1 - y0) / n
    for i in range(n):
        if i in gaps:
            continue
        y = y0 + (i + 0.5) * step
        size = (w + rng.uniform(-0.6, 0.6) * rough, step - 0.12, 0.28)
        T.box(size, (x + rng.uniform(-0.3, 0.3) * rough, y, DECK - 0.28), T.shade(rgb, rng, 0.86, 1.08), rng, yaw=rng.uniform(-5, 5) * rough, tilt=(rng.uniform(-4, 4) * rough, 0), chance=0.05)
    for sx in (-1, 1):
        T.box((0.5, y1 - y0, 0.5), (x + sx * (w / 2 - 0.6), (y0 + y1) / 2, DECK - 0.8), T.WOOD_DARK, rng)
    m = max(1, round((y1 - y0) / piles))
    for j in range(m + 1):
        y = y0 + j * (y1 - y0) / m
        foot = BED if y > SHORE - 1 else -1.0
        for sx in (-1, 1):
            px = x + sx * (w / 2 - 0.3) + rng.uniform(-0.4, 0.4) * rough
            T.post(0.32, DECK - 0.1 - foot, (px, y, foot), pile_rgb or T.WOOD_DARK, rng, n=6, rot=(rng.uniform(-5, 5) * rough, rng.uniform(-5, 5) * rough, 0))
            if caps:
                T.post(0.46, 0.34, (px, y, DECK - 0.05), caps, rng, n=8)


def rod(at, yaw, pitch, rng, length=7.0, rgb=(120, 80, 48), line=True):
    """A rod from its butt at `at`, pointing `yaw` degrees from +Y (out over the water) and `pitch` up."""
    a, p = math.radians(yaw), math.radians(pitch)
    d = T.V(math.sin(a) * math.cos(p), math.cos(a) * math.cos(p), math.sin(p))
    at = T.V(*at)
    tip = at + d * length
    T.pipe([tuple(at), tuple(at + d * length * 0.5), tuple(tip)], [0.14, 0.09, 0.04], rgb, rng, n=5)
    T.lump(tuple(at + d * 1.0 + T.V(0, 0, -0.15)), (0.3, 0.3, 0.3), T.IRON, rng)  # the reel
    if line:
        T.pipe([tuple(tip), tuple(tip + T.V(0, 0.4, -2.6))], [0.03, 0.03], (236, 236, 236), rng, n=3)


def bucket(at, rng, rgb=TIN, tipped=0.0):
    before = T.names()
    T.turn([(0.48, 0), (0.6, 0.5), (0.7, 1.1), (0.76, 1.2)], (0, 0, 0), rgb, rng, n=10)
    T.pipe([(-0.7, 0, 1.1), (0, 0, 1.9), (0.7, 0, 1.1)], [0.05] * 3, T.IRON, rng, n=4)
    T.lean(T.since(before), tipped, "Y", (0, 0, 0))
    for ob in T.since(before):
        ob.data.transform(T.Matrix.Translation(T.V(*at)))


def stool(at, rng, rgb=None):
    rgb = rgb or T.WOOD
    x, y, z = at
    for sx, sy in ((-1, -1), (1, -1), (-1, 1), (1, 1)):
        T.post(0.1, 1.4, (x + sx * 0.45, y + sy * 0.45, z), T.WOOD_DARK, rng, n=5)
    T.post(0.78, 0.25, (x, y, z + 1.4), rgb, rng, n=10)


def reeds(at, rng, n=7, spread=1.8):
    """Reeds and cattails standing in the shallows round `at`."""
    for _ in range(n):
        x, y = at[0] + rng.uniform(-spread, spread), at[1] + rng.uniform(-spread, spread)
        h = rng.uniform(2.6, 4.6)
        T.post(0.07, h, (x, y, WATER - 0.6), T.shade(REED, rng, 0.85, 1.1), rng, n=4, r2=0.03, rot=(rng.uniform(-9, 9), rng.uniform(-9, 9), 0))
        if rng.random() < 0.6:
            T.post(0.17, 0.85, (x, y, WATER - 0.6 + h * 0.78), CATTAIL, rng, n=6)


def net(a, b, drop, rng, rgb=NET, n=6):
    """A fishing net hung by its top edge from a to b, sagging `drop`."""
    a, b = T.V(*a), T.V(*b)

    def sag(t):
        return 0.6 + 0.4 * math.sin(math.pi * t)

    for i in range(n + 1):
        t = i / n
        top = a.lerp(b, t)
        T.pipe([tuple(top), tuple(top + T.V(0, 0, -drop * sag(t)))], [0.05, 0.05], rgb, rng, n=3)
    for j in range(4):
        z = -drop * j / 4
        pts = [tuple(a.lerp(b, i / n) + T.V(0, 0, z * sag(i / n))) for i in range(n + 1)]
        T.pipe(pts, [0.05] * len(pts), rgb, rng, n=3)
    for i in range(3):  # floats along its top
        T.lump(tuple(a.lerp(b, (i + 0.5) / 3) + T.V(0, -0.1, -0.2)), (0.28, 0.28, 0.2), (220, 120, 60), rng)


def fish(at, s, rgb, rng, glow=None):
    """A fish standing on edge, facing -Y: an oval body, a forked tail, a fin and an eye. `glow` lights its eye."""
    before = T.names()
    body = [(1.6 * s * math.cos(math.radians(a)), 0.72 * s * math.sin(math.radians(a))) for a in range(0, 360, 24)]
    T.prism(body, (0, 0, 0), 0.34 * s, rgb, rng)
    for sy in (-1, 1):
        T.prism([(1.25 * s, 0), (2.6 * s, sy * 0.95 * s), (2.25 * s, 0)][:: -sy], (0, 0, 0.02 * s), 0.26 * s, rgb, rng)
    T.prism([(-0.4 * s, 0.6 * s), (0.5 * s, 1.15 * s), (0.7 * s, 0.55 * s)], (0, 0, 0.04 * s), 0.22 * s, rgb, rng)
    eye = T.k.box((0.3 * s, 0.3 * s, 0.12 * s), (-1.0 * s, 0.18 * s, 0.38 * s))
    if glow:
        T.neon(eye, glow, 2.2)
    else:
        T.S.paint(eye, (30, 26, 24), rng)
    T.upright(before, at)


def boat(at, yaw, rng, length=8.0, rgb=SKY, trim=(240, 232, 216), oars=True):
    """A rowing boat afloat on the pond, its bow along `yaw` from +Y."""
    p = T.frame(at, yaw)
    w = length * 0.36
    hull = [(0, length / 2), (-w * 0.42, length * 0.3), (-w / 2, 0), (-w * 0.45, -length * 0.35), (-w * 0.3, -length / 2), (w * 0.3, -length / 2), (w * 0.45, -length * 0.35), (w / 2, 0), (w * 0.42, length * 0.3)]
    T.prism([(x * 0.8, y * 0.86) for x, y in hull], tuple(p(0, 0, -0.7)), 0.7, T.shade(rgb, rng, 0.7, 0.8), rng, yaw=yaw)
    T.prism(hull, tuple(p(0, 0, 0)), 0.9, rgb, rng, yaw=yaw)
    T.prism([(x * 1.03, y * 1.02) for x, y in hull], tuple(p(0, 0, 0.82)), 0.16, trim, rng, yaw=yaw)
    T.prism([(x * 0.84, y * 0.9) for x, y in hull], tuple(p(0, 0, 0.9)), 0.06, T.WOOD_DARK, rng, yaw=yaw)  # its floor
    for y in (-length * 0.2, length * 0.12):
        T.box((w * 0.86, 0.8, 0.2), tuple(p(0, y, 0.95)), T.WOOD, rng, yaw)
    if oars:
        for sx in (-1, 1):
            T.pipe([tuple(p(sx * w * 0.3, 0, 1.2)), tuple(p(sx * w * 1.2, -length * 0.15, 0.2))], [0.09, 0.09], T.WOOD, rng, n=5)
            T.box((0.6, 1.4, 0.12), tuple(p(sx * w * 1.25, -length * 0.17, 0.1)), T.WOOD, rng, yaw)


def post_lantern(at, rng, h=4.6, s=1.0, rgb=None):
    """A post with an arm and a lantern hanging from it, out over the water (+Y)."""
    x, y, z = at
    T.post(0.2, h, (x, y, z), rgb or T.WOOD_DARK, rng, n=6)
    T.box((0.24, 1.6, 0.24), (x, y + 0.7, z + h - 0.3), rgb or T.WOOD_DARK, rng)
    T.lantern((x, y + 1.3, z + h - 2.0), rng, s)


def hut(x, y, w, d, h, rng, rgb=None, roof=None, door_=True, window_=True, rise=2.6):
    """A plank hut on the bank, its door to -Y, a gabled roof (`roof`: a cover from ranch_tiers, tiles by default)."""
    rgb = rgb or T.WOOD
    y0, y1, x0, x1 = y - d / 2, y + d / 2, x - w / 2, x + w / 2
    T.box((w + 0.6, d + 0.6, 0.4), (x, y, 0), T.STONE_DARK, rng, kind=T.S.PALE)
    for yy in (y0, y1):
        T.boards(x0, x1, 0.4, h, yy, rgb, rng)
    for xx in (x0, x1):
        T.side_boards(xx, y0, y1, 0.4, h, rgb, rng)
    for yy in (y0, y1 - 0.2):  # the gable ends
        T.wall([(x0, h), (x1, h), (x, h + rise)], yy, 0.2, rgb, rng)
    T.gable(x0, x1, y0, y1, h, rise, 0.8, rng, roof or T.tiles(), along="y")
    if door_:
        T.door((x, y0 - 0.15, 0.4), 2.4, 3.8, rng)
    if window_:
        T.window((x1 + 0.15, y, 1.9), 1.8, 1.6, rng, yaw=90)


def pavilion(y0, y1, w, h, rng, roof, rgb=None, rails=True):
    """A roof on posts over the end of the jetty, open to the water."""
    rgb = rgb or T.WOOD_DARK
    for sx in (-1, 1):
        for yy in (y0 + 0.4, (y0 + y1) / 2, y1 - 0.4):
            T.post(0.3, h, (sx * (w / 2 - 0.4), yy, DECK), rgb, rng, n=6)
        if rails:
            T.rail((sx * (w / 2 - 0.4), y0 + 0.4), (sx * (w / 2 - 0.4), y1 - 0.4), DECK, rng, rgb=rgb, h=2.0, n=6)
    T.rail((-(w / 2 - 0.4), y1 - 0.4), (w / 2 - 0.4, y1 - 0.4), DECK, rng, rgb=rgb, h=2.0, n=6)
    T.gable(-w / 2, w / 2, y0, y1, DECK + h, 2.4, 0.7, rng, roof, along="x")


def pennants(a, b, rng, n=8, colours=((196, 54, 46), (240, 200, 80), (70, 120, 170), (240, 232, 216))):
    a, b = T.V(*a), T.V(*b)
    pts = [a.lerp(b, i / n) + T.V(0, 0, -0.7 * math.sin(math.pi * i / n)) for i in range(n + 1)]
    T.pipe([tuple(q) for q in pts], [0.04] * len(pts), ROPE, rng, n=3)
    for i in range(n):
        q = pts[i].lerp(pts[i + 1], 0.5)
        T.flag(tuple(q), 0.7, 1.1, colours[i % len(colours)], rng, yaw=90)


def festoon(a, b, rng, n=10, glow=(255, 208, 96)):
    """A string of little lights sagging from a to b."""
    a, b = T.V(*a), T.V(*b)
    pts = [a.lerp(b, i / n) + T.V(0, 0, -0.9 * math.sin(math.pi * i / n)) for i in range(n + 1)]
    T.pipe([tuple(q) for q in pts], [0.04] * len(pts), T.IRON, rng, n=3)
    for q in pts[1:-1]:
        T.neon(T.k.box((0.36, 0.36, 0.42), tuple(q + T.V(0, 0, -0.3))), glow, 2.6)


def tufts(rng, rgb=(170, 150, 90), spots=((-5, -3), (4, -4), (-7, 4), (6, 5))):
    for x, y in spots:
        T.H.grass_tuft((x, y, 0), rng, 6, 1.1, rgb)


# The looks ---------------------------------------------------------------------------------------------------------


def fish_0(rng):
    """Run down: a few warped planks on crooked posts poking out from the bank, gaps between them, a rusty bucket on its
    side, a snapped rod and reeds round the posts."""
    deck(3.0, 14.5, 3.4, rng, T.OLD, gaps=(3, 7, 8), rough=1.0, piles=3.8, pile_rgb=T.OLD_DARK)
    T.box((2.8, 0.8, 0.24), (1.2, 16.0, WATER - 0.1), T.OLD, rng, yaw=38, tilt=(0, 6))  # a plank adrift
    bucket((1.0, 12.6, DECK + 0.4), rng, (138, 120, 104), tipped=78)
    T.pipe([(-1.0, 9.4, DECK + 0.1), (-0.6, 11.6, DECK + 0.12)], [0.12, 0.09], T.OLD_DARK, rng, n=5)  # the snapped rod
    T.pipe([(-0.6, 11.6, DECK + 0.12), (0.4, 12.4, DECK + 0.6)], [0.07, 0.04], T.OLD_DARK, rng, n=4)
    T.box((1.6, 1.6, 1.3), (-3.6, 11.2, WATER - 0.9), T.OLD_DARK, rng, yaw=24, tilt=(14, 8))  # a crate half sunk
    for at in ((3.4, 10.4), (-3.2, 13.6), (2.8, 15.2)):
        reeds(at, rng, 6, 1.4)
    T.post(0.14, 3.6, (-3.0, -1.4, 0), T.OLD_DARK, rng, n=5, rot=(0, 12, 0))  # a leaning post with an empty board
    T.box((2.2, 0.2, 1.2), (-2.6, -1.4, 2.4), T.OLD, rng, tilt=(0, 12))
    tufts(rng)


def fish_1(rng):
    """Humble: a narrow plank jetty on straight posts, a stool, a tin bucket and a worm tin at its end, a rod rack with
    one rod on the bank, a lantern post."""
    deck(2.0, 20.5, 3.8, rng, T.WOOD, piles=4.0)
    stool((1.0, 18.6, DECK), rng)
    bucket((-1.1, 19.4, DECK), rng)
    T.turn([(0.34, 0), (0.36, 0.4)], (0.4, 20.0, DECK), (196, 170, 90), rng, n=8)  # the worm tin
    post_lantern((1.6, 20.2, DECK), rng)
    for sx in (-1, 1):
        T.post(0.14, 3.2, (-4.6 + sx * 1.2, -0.4, 0), T.WOOD_DARK, rng, n=5)
    T.box((3.0, 0.24, 0.24), (-4.6, -0.4, 2.6), T.WOOD_DARK, rng)
    rod((-5.2, -1.0, 0.1), 0, 76, rng, length=6.0, line=False)
    for at in ((3.4, 10.0), (-3.4, 12.2)):
        reeds(at, rng, 7)
    tufts(rng, (140, 176, 80))


def fish_2(rng):
    """A longer jetty with a rail along one side and rods set in it, a lean-to bait stall on the bank with crates and a
    barrel, a net hung to dry and a wooden fish on a post."""
    deck(2.0, 24.5, 4.4, rng, T.WOOD, piles=4.0)
    T.rail((-1.9, 8.0), (-1.9, 24.3), DECK, rng, h=2.2, n=8)
    for y, yaw in ((15.0, -30), (21.0, -20)):
        rod((-1.9, y, DECK + 0.3), yaw, 34, rng, length=6.5)
    stool((1.0, 22.6, DECK), rng)
    bucket((-0.6, 23.4, DECK), rng)
    post_lantern((1.9, 24.2, DECK), rng)
    # the bait stall: a lean-to beside the jetty's foot, open to the path
    x0, x1, y0, y1 = 5.2, 11.8, -3.6, 1.6
    T.boards(x0, x1, 0, 4.6, y1, T.WOOD, rng)
    for xx in (x0, x1):
        T.side_boards(xx, y0 + 1.6, y1, 0, 4.0, T.WOOD, rng)
        T.post(0.2, 3.6, (xx, y0, 0), T.WOOD_DARK, rng, n=6)
    T.thatch((x0 - 0.6, y0 - 1.0, 3.4), (x1 + 0.6, y0 - 1.0, 3.4), (x1 + 0.6, y1 + 0.4, 5.0), (x0 - 0.6, y1 + 0.4, 5.0), rng, rows=3, cols=6)
    T.box((x1 - x0 - 0.6, 1.2, 1.4), ((x0 + x1) / 2, y0 + 0.4, 0), T.WOOD_DARK, rng, bevel=0.05)  # the counter
    for i in range(3):
        T.turn([(0.42, 0), (0.46, 0.5)], ((x0 + 1.2) + i * 1.9, y0 + 0.4, 1.4), (150, 112, 80), rng, n=8)  # bait pots
    T.H.crate((x1 + 1.6, y0 + 0.4, 0), 1.5, rng)
    T.H.crate((x1 + 1.5, y0 + 1.0, 1.2), 1.2, rng, yaw=20)
    T.H.barrel((x1 + 1.4, y1 - 0.6, 0), 0.8, 1.9, rng)
    for xx in (-9.6, -5.6):
        T.post(0.16, 4.0, (xx, 0.4, 0), T.WOOD_DARK, rng, n=6)
    net((-9.6, 0.4, 3.8), (-5.6, 0.4, 3.8), 2.6, rng)
    T.post(0.18, 4.4, (-3.6, -3.4, 0), T.WOOD_DARK, rng, n=6)
    fish((-3.6, -3.8, 4.9), 0.9, (196, 150, 96), rng)
    for at in ((3.6, 10.4), (-4.0, 13.0), (3.8, 17.4)):
        reeds(at, rng, 6)
    tufts(rng, (140, 176, 80), ((-6, -4), (3, -5), (-8, 3)))


def fish_3(rng):
    """Proud: a T-ended dock with rails, a little tiled roof over its end, a rowing boat tied up beside it, lanterns, and
    a bait hut with a red roof and a wooden fish over its door."""
    deck(2.0, 25.0, 4.6, rng, T.WOOD, piles=4.0)
    deck(24.0, 29.0, 10.0, rng, T.WOOD, piles=5.0)
    for sx in (-1, 1):
        T.rail((sx * 2.0, 8.0), (sx * 2.0, 24.0), DECK, rng, h=2.2, n=7)
    for sx in (-1, 1):
        for yy in (24.4, 28.6):
            T.post(0.26, 5.2, (sx * 4.6, yy, DECK), T.WOOD_DARK, rng, n=6)
    T.gable(-5.0, 5.0, 24.0, 29.0, DECK + 5.2, 2.0, 0.6, rng, T.tiles(T.TILE, 4, 6), along="x")
    T.rail((-4.6, 28.8), (4.6, 28.8), DECK, rng, h=2.0, n=6)
    stool((-2.4, 27.6, DECK), rng)
    bucket((2.6, 27.8, DECK), rng)
    for sx in (-1, 1):
        T.lantern((sx * 4.6, 24.0, DECK + 3.0), rng)
    boat((5.2, 16.0, WATER - 0.4), 6, rng)
    T.pipe([(2.4, 15.0, DECK - 0.1), (3.6, 14.6, 0.2), (4.6, 13.6, WATER + 0.6)], [0.07] * 3, ROPE, rng, n=4)
    hut(10.0, -1.0, 6.4, 5.6, 4.2, rng)
    fish((10.0, -4.2, 6.0), 1.0, (210, 160, 100), rng)
    T.H.barrel((13.8, -3.0, 0), 0.8, 1.9, rng)
    T.H.crate((6.4, -4.2, 0), 1.5, rng, yaw=-12)
    for xx in (-9.8, -5.8):
        T.post(0.16, 4.0, (xx, 0.6, 0), T.WOOD_DARK, rng, n=6)
    net((-9.8, 0.6, 3.8), (-5.8, 0.6, 3.8), 2.6, rng)
    post_lantern((-2.6, 3.0, 0), rng)
    for at in ((-4.2, 12.0), (-4.0, 19.0)):
        reeds(at, rng, 7)
    T.flowers((-4.6, -3.6, 0), rng, 7, 1.4)


def fish_4(rng):
    """A wide dock on stone-capped piles with a pavilion at its end, a timber boathouse on the bank with a fish
    weathervane, pennants along the jetty, racks of nets drying and a boat tied up."""
    deck(1.0, 26.5, 5.4, rng, T.WOOD, piles=4.0, caps=T.STONE)
    deck(25.5, 33.5, 12.0, rng, T.WOOD, piles=4.0, caps=T.STONE)
    for sx in (-1, 1):
        T.rail((sx * 2.4, 8.0), (sx * 2.4, 25.6), DECK, rng, h=2.2, n=8)
    pavilion(25.5, 33.5, 12.0, 5.6, rng, T.tiles(T.TILE, 5, 7))
    pennants((-2.4, 8.0, DECK + 3.4), (-2.4, 25.4, DECK + 3.4), rng)
    pennants((2.4, 8.0, DECK + 3.4), (2.4, 25.4, DECK + 3.4), rng)
    for sx in (-1, 1):
        T.post(0.18, 3.6, (sx * 2.4, 8.0, DECK), T.WOOD_DARK, rng, n=6)
    for sx, sy in ((-1, 31.0), (1, 31.6)):
        stool((sx * 3.2, sy, DECK), rng)
    rod((-4.4, 32.8, DECK + 1.2), -10, 30, rng)
    rod((4.4, 32.8, DECK + 1.2), 12, 30, rng)
    boat((-6.6, 18.0, WATER - 0.4), -8, rng, rgb=TEAL)
    # the boathouse on the bank, beside the jetty's foot
    x, y, w, d, h = -11.0, -1.0, 8.0, 7.6, 5.4
    hut(x, y, w, d, h, rng, rgb=(150, 98, 60), roof=T.tiles((70, 100, 130), 5, 8), rise=3.2)
    T.post(0.12, 2.6, (x, y, h + 3.2), T.IRON, rng, n=5)
    fish((x, y, h + 5.6), 0.8, T.COPPER, rng)
    for i in range(2):
        xx = 6.4 + i * 4.6
        for sx in (-1, 1):
            T.post(0.16, 4.2, (xx + sx * 1.8, -2.0, 0), T.WOOD_DARK, rng, n=6)
        net((xx - 1.8, -2.0, 4.0), (xx + 1.8, -2.0, 4.0), 2.8, rng)
    T.H.barrel((14.0, -3.4, 0), 0.8, 1.9, rng)
    T.H.crate((14.4, -0.6, 0), 1.5, rng, yaw=14)
    for sx in (-1, 1):
        post_lantern((sx * 3.4, 2.2, 0), rng)
    reeds((4.6, 12.0), rng, 7)
    T.flowers((-6.0, -5.6, 0), rng, 8, 1.5)


def fish_5(rng):
    """A showpiece: a grand pier on gold-capped piles from a stone landing, a gold-trimmed crimson pavilion with a golden
    fish on its roof, festoon lights the length of it, a painted boathouse with a golden weathervane, a golden fish
    leaping on a plinth, a painted boat and flower boxes."""
    gold, cream = T.GOLD, T.CREAM
    T.masonry((9.0, 6.0, 0.9), (0, 0.4, -0.3), rng, T.STONE, 6, T.STONE_DARK)  # the landing
    for sx in (-1, 1):
        T.box((1.2, 1.2, 1.6), (sx * 4.0, -2.2, 0), T.STONE, rng, kind=T.S.PALE, bevel=0.1)
        T.lantern((sx * 4.0, -2.2, 1.6), rng, 1.2)
    deck(3.0, 28.5, 6.0, rng, (180, 124, 76), piles=4.0, caps=gold)
    deck(27.5, 35.5, 13.0, rng, (180, 124, 76), piles=4.0, caps=gold)
    for sx in (-1, 1):
        T.rail((sx * 2.7, 3.4), (sx * 2.7, 27.6), DECK, rng, rgb=cream, h=2.3, n=9)
    for sx in (-1, 1):
        for yy in (27.9, 31.5, 35.1):
            T.post(0.34, 6.4, (sx * 6.0, yy, DECK), cream, rng, n=8)
            T.post(0.44, 0.4, (sx * 6.0, yy, DECK + 6.4), gold, rng, n=8)
        T.rail((sx * 6.0, 27.9), (sx * 6.0, 35.1), DECK, rng, rgb=cream, h=2.2, n=6)
    T.rail((-6.0, 35.2), (6.0, 35.2), DECK, rng, rgb=cream, h=2.2, n=8)
    T.swept(-7.2, 7.2, 27.4, 35.6, DECK + 6.6, 4.0, rng, T.CRIMSON, gold, rows=5, cols=8)
    fish((0, 30.6, DECK + 11.6), 1.3, gold, rng, glow=(255, 224, 120))
    for sx in (-1, 1):
        festoon((sx * 2.7, 3.6, DECK + 3.6), (sx * 2.7, 27.4, DECK + 3.6), rng, n=12)
        for yy in (3.6, 15.5, 27.4):
            T.post(0.14, 3.6, (sx * 2.7, yy, DECK), gold, rng, n=6)
    festoon((-6.0, 31.5, DECK + 5.6), (6.0, 31.5, DECK + 5.6), rng, n=8)
    for sx in (-1, 1):
        stool((sx * 3.4, 33.6, DECK), rng, cream)
        rod((sx * 5.0, 34.8, DECK + 1.2), sx * 14, 30, rng, rgb=(150, 60, 50))
    boat((7.8, 18.0, WATER - 0.4), 8, rng, length=9.0, rgb=(196, 54, 46), trim=gold)
    # the boathouse, painted, with a golden vane
    x, y, w, d, h = -12.0, -1.4, 9.0, 8.4, 6.0
    hut(x, y, w, d, h, rng, rgb=(232, 214, 180), roof=T.tiles(T.CRIMSON, 5, 8), rise=3.4)
    T.box((w + 0.8, 0.3, 0.5), (x, y - d / 2 - 0.3, h), gold, rng)
    T.post(0.14, 3.0, (x, y, h + 3.4), gold, rng, n=6)
    fish((x, y, h + 6.2), 0.9, gold, rng)
    for i, xx in enumerate((x - 3.0, x + 3.0)):
        T.box((2.4, 0.9, 0.8), (xx, y - d / 2 - 0.6, 0.6), T.WOOD_DARK, rng)
        T.flowers((xx, y - d / 2 - 0.6, 1.4), rng, 6, 0.9)
    # the golden fish leaping from its plinth, at the landing's side
    T.turn([(1.7, 0), (1.5, 0.5), (1.3, 0.6), (1.3, 1.8), (1.6, 2.0), (1.6, 2.3)], (9.0, -2.4, 0), T.MARBLE, rng, n=12)
    before = T.names()
    fish((0, 0, 0), 1.4, gold, rng, glow=(255, 224, 120))
    T.lean(T.since(before), -38, "Y", (0, 0, 0))
    for ob in T.since(before):
        ob.data.transform(T.Matrix.Translation(T.V(9.0, -2.4, 4.4)))
    T.coins((9.0, -2.4, 2.3), 1.1, 9, rng)
    for at in ((-4.8, 12.0), (5.6, 11.4)):
        reeds(at, rng, 6)
    T.flowers((4.6, -4.6, 0), rng, 8, 1.5)
    T.flowers((-5.0, -4.4, 0), rng, 8, 1.5)


# name: the makers, one a look
MAKERS = {"fishing": (fish_0, fish_1, fish_2, fish_3, fish_4, fish_5)}
