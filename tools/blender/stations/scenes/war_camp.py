"""The War Camp (decision 0145): a look for every level of the Armory, the War Banners and the War Drums, from a ruin at
level 0 to a showpiece at 5, after the sheets SHANNON loved on the Workboard's Map tab (`wc_*`, 2 December).

Built like the homestead's buildings and with their helpers (scenes/ranch_tiers.py): round its own middle on the
ground, 1 unit = 1 stud, its front to -Y. assets/homestead.py sets `T` to its ranch_tiers module and builds these as
`home_<id>_<level + 1>`.
"""

import math

T = None  # scenes/ranch_tiers.py, set by assets/homestead.py so both share one kit
FORGE, CRIMSON_ = (255, 140, 40), (150, 36, 44)
STEEL_ = (176, 184, 196)


def statue(name, at, yaw, length, rng, rgb=None, tris=1400):
    """A game animal cast in gold (or `rgb`): its model thinned and painted one colour."""
    T.H.GAME = False
    obs = T.H.model(name, at, yaw, length=length)
    T.H.GAME = True
    for ob in obs:
        T.thin(ob, tris, rng, rgb or T.GOLD)


def anvil(at, s, rng, rgb=None):
    x, y, z = at
    rgb = rgb or T.IRON
    T.box((1.3 * s, 1.0 * s, 0.8 * s), (x, y, z), rgb, rng, bevel=0.05)
    T.box((0.7 * s, 0.6 * s, 0.6 * s), (x, y, z + 0.8 * s), rgb, rng)
    T.box((2.4 * s, 1.0 * s, 0.6 * s), (x, y, z + 1.4 * s), rgb, rng, bevel=0.06)
    T.pipe([(x + 1.2 * s, y, z + 1.75 * s), (x + 2.1 * s, y, z + 1.85 * s)], [0.38 * s, 0.04], rgb, rng, n=6)


def helmet(at, s, rng, rgb=STEEL_):
    x, y, z = at
    T.turn([(0.9 * s, 0), (0.85 * s, 0.5 * s), (0.5 * s, 0.95 * s), (0, 1.05 * s)], at, rgb, rng, n=10)
    for sx in (-1, 1):
        T.pipe([(x + sx * 0.8 * s, y, z + 0.5 * s), (x + sx * 1.4 * s, y, z + 0.9 * s), (x + sx * 1.5 * s, y, z + 1.6 * s)], [0.22 * s, 0.15 * s, 0.03], (236, 226, 200), rng, n=5)


def stand(at, s, rng, rgb=STEEL_):
    """Armour for a big animal on a wooden stand: a chest plate, pauldrons, a horned helm."""
    x, y, z = at
    T.post(0.15 * s, 3.4 * s, (x, y, z), T.WOOD_DARK, rng, n=6)
    T.box((1.8 * s, 0.3 * s, 0.3 * s), (x, y, z + 0.6 * s), T.WOOD_DARK, rng)
    T.box((1.8 * s, 1.0 * s, 1.6 * s), (x, y, z + 1.2 * s), rgb, rng, bevel=0.1 * s)
    for sx in (-1, 1):
        T.lump((x + sx * 1.2 * s, y, z + 2.7 * s), (0.6 * s, 0.6 * s, 0.45 * s), rgb, rng)
    helmet((x, y, z + 3.0 * s), 0.6 * s, rng, rgb)


def round_shield(at, r, rng, rgb, yaw=0.0):
    """A round shield standing on edge, facing -Y turned `yaw`: a rim, a painted face, a boss."""
    T.post(r, 0.25, at, T.WOOD_DARK, rng, n=12, rot=(90, 0, yaw))
    T.post(r * 0.85, 0.3, at, rgb, rng, n=12, rot=(90, 0, yaw))
    T.lump((at[0], at[1] - 0.25, at[2]), r * 0.25, T.IRON, rng)


def glow_mouth(x, y, z, w, h, rng):
    """A forge's glowing mouth in a wall facing -Y."""
    T.box((w + 0.8, 0.5, h + 0.6), (x, y, z - 0.3), T.STONE_DARK, rng, kind=T.S.COOL)
    T.neon(T.k.box((w, 0.2, h), (x, y - 0.2, z + h / 2)), FORGE, 2.4)


# The Armory -------------------------------------------------------------------------------------------------------


def armory_0(rng):
    """Run down: a toppled rack of rusty poles, a dented horned helm on a stake, a cold ash heap."""
    for x, lean in ((-4, 0), (-1.4, 14), (1.4, -10), (4, 22)):
        T.box((0.4, 0.4, 5.0), (x, 0, 0), T.OLD_DARK, rng, tilt=(0, lean))
    T.box((9.6, 0.4, 0.4), (0, 0, 3.6), T.OLD_DARK, rng, tilt=(0, 8))
    T.box((5.0, 0.4, 0.4), (1.0, -1.6, 0.2), T.OLD, rng, yaw=30)
    T.post(0.14, 5.4, (-5.6, -0.6, 0), T.OLD_DARK, rng, n=5)
    helmet((-5.6, -0.6, 5.2), 0.8, rng, (150, 120, 96))
    T.lump((4.6, -1.6, 0.1), (2.2, 1.6, 0.7), (128, 124, 124), rng)  # the ash
    T.pipe([(-2.4, -1.8, 0.2), (-1.0, -2.4, 0.2), (0.2, -1.6, 0.25)], [0.12] * 3, (120, 76, 48), rng, n=4)  # a strap
    T.H.ring(0.5, 0.75, (2.4, -2.4, 0.05), 0.15, (130, 110, 90), rng, n=10)  # a horseshoe
    for x in (-7, 0, 7):
        T.H.grass_tuft((x, -2.6, 0), rng, 6, 1.0, (170, 150, 90))


def armory_1(rng):
    """Humble: a lean-to of poles and thatch over a rack of leather armour and wooden shields, a stump anvil."""
    for x in (-5, 5):
        T.H.limb([(x, 2, 0), (x, 2, 6.6)], 0.3, 0.26, rng, T.WOOD_DARK, n=6, steps=2)
        T.H.limb([(x, -2.4, 0), (x, -2.4, 5.0)], 0.3, 0.26, rng, T.WOOD_DARK, n=6, steps=2)
    T.thatch((-6.2, -3.4, 4.8), (6.2, -3.4, 4.8), (6.2, 3.0, 6.9), (-6.2, 3.0, 6.9), rng, rows=4, cols=8)
    T.box((9.6, 0.3, 0.3), (0, 1.8, 4.2), T.WOOD, rng)
    for x in (-3.0, 0.0, 3.0):
        T.box((1.8, 0.9, 1.4), (x, 1.6, 2.6), (140, 88, 54), rng, bevel=0.1)  # a leather saddle-plate
    round_shield((-3.4, -0.2, 1.5), 1.4, rng, (190, 160, 110))
    round_shield((-0.4, -0.4, 1.4), 1.3, rng, (120, 150, 190), 10)
    T.post(1.0, 1.2, (3.8, -1.2, 0), T.LOG, rng, n=9)
    anvil((3.8, -1.2, 1.2), 0.6, rng)


def armory_2(rng):
    """An open smithy: a plank roof on timber posts over a stone forge glowing orange, an anvil, a bellows, armour."""
    T.box((14, 10, 0.4), (0, 0, 0), T.STONE, rng, kind=T.S.COOL)
    for x in (-6, 6):
        for y in (-4, 4):
            T.box((0.8, 0.8, 7.0), (x, y, 0.4), T.WOOD_DARK, rng)
    T.gable(-6.4, 6.4, -4.4, 4.4, 7.4, 3.2, 1.0, rng, lambda a, b, c, d, rng: T.course(a, b, c, d, (170, 104, 60), rng, 4, 8, jitter=0.2))
    T.masonry((5.0, 4.0, 4.6), (-2.0, 2.0, 0.4), rng)
    glow_mouth(-2.0, -0.05, 1.2, 2.2, 1.8, rng)
    T.chimney(-2.0, 2.4, 5.0, 11.0, 1.8, rng)
    anvil((1.6, -2.2, 0.4), 0.8, rng)
    T.box((1.6, 2.4, 0.6), (-5.2, -1.0, 1.2), (130, 80, 50), rng, yaw=20)  # the bellows
    T.H.barrel((4.4, 2.6, 0.4), 0.8, 1.6, rng)
    for x in (7.6, 10.0):
        stand((x, -1.0, 0), 1.0, rng)


def armory_3(rng):
    """Proud: a timber armory with a stone chimney and a glowing forge window, shields on its walls, an anvil out front."""
    T.box((15, 12, 0.6), (0, 1, 0), T.STONE, rng, kind=T.S.COOL)
    T.box((12, 9, 6.4), (0, 2, 0.6), T.WOOD, rng)
    T.boards(-6, 6, 0.6, 7.0, -2.6, T.WOOD, rng)
    T.gable(-6.2, 6.2, -2.8, 6.8, 7.0, 4.6, 1.4, rng, lambda a, b, c, d, rng: T.course(a, b, c, d, (176, 122, 72), rng, 5, 8, jitter=0.3))
    T.wall([(-6.2, 7.0), (6.2, 7.0), (0, 11.6)], -2.9, 0.3, T.WOOD_DARK, rng)
    T.head((0, -3.2, 10.0), 0.8, rng, (236, 226, 200))
    T.door((-2.0, -2.9, 0.6), 2.8, 5.0, rng, (150, 86, 50))
    T.masonry((3.6, 3.6, 4.8), (5.6, 0.6, 0.6), rng)
    glow_mouth(5.6, -1.25, 1.6, 1.6, 1.6, rng)
    T.chimney(5.6, 1.6, 6.0, 13.6, 2.0, rng)
    for x, c in ((1.6, (196, 60, 50)), (3.4, (60, 120, 200))):
        round_shield((x, -2.9, 4.6), 0.8, rng, c)
    helmet((-4.6, -2.9, 4.2), 0.6, rng)
    anvil((1.2, -5.6, 0), 0.8, rng)
    T.H.barrel((-6.6, -3.2, 0), 0.8, 1.6, rng)


def armory_4(rng):
    """A stone armory under a red tiled roof, a glowing forge arch, racks of steel armour, a rhino's suit of plate."""
    T.box((22, 14, 0.8), (0, 1, 0), T.STONE, rng, kind=T.S.COOL, bevel=0.1)
    T.masonry((14, 10, 7.0), (-2, 2, 0.8), rng)
    T.gable(-9, 5, -3, 7, 7.8, 5.0, 1.4, rng, T.tiles(rows=6, cols=9))
    T.wall([(-9, 7.8), (5, 7.8), (-2, 12.8)], -3.2, 0.4, T.WALL, rng)
    glow_mouth(-2.0, -3.1, 0.8, 3.4, 4.2, rng)
    T.window((-7.0, -3.2, 3.6), 1.8, 2.2, rng)
    T.chimney(2.6, 4.0, 7.0, 15.0, 2.2, rng)
    for i in range(3):  # a rack of plates along the right
        T.box((0.3, 6.0, 0.3), (6.4 + i * 0.1, 1.0, 1.0 + i * 1.6), T.WOOD_DARK, rng)
        for j in range(3):
            T.box((1.0, 0.3, 1.2), (6.6, -1.0 + j * 2.0, 1.3 + i * 1.6), STEEL_, rng, bevel=0.05)
    # a rhino's suit of plate on its stand
    T.box((0.6, 4.0, 0.6), (8.6, -4.4, 0.8), T.WOOD_DARK, rng)
    for y in (-6, -3):
        T.box((0.5, 0.5, 2.4), (8.6, y, 0.8), T.WOOD_DARK, rng)
    T.lump((8.6, -4.4, 4.2), (2.0, 3.6, 1.6), STEEL_, rng)
    T.lump((8.6, -7.6, 4.6), (1.2, 1.2, 1.0), STEEL_, rng)
    T.S.shard((8.6, -8.4, 4.8), (8.6, -9.6, 6.6), 0.8, 0.7, (236, 226, 200), rng)
    anvil((-5.6, -5.4, 0.8), 0.9, rng)
    T.H.barrel((-9.4, -2.6, 0.8), 0.8, 1.6, rng)


def armory_5(rng):
    """A showpiece: a gold-trimmed armory hall, a golden anvil before it, molten metal glowing round its plinth, a golden
    elephant in armour, crimson banners and braziers."""
    T.box((24, 18, 1.0), (0, 0, 0), T.STONE, rng, kind=T.S.PALE, bevel=0.1)
    T.neon(T.k.box((23.0, 0.5, 0.15), (0, -8.6, 1.05)), FORGE, 2.6)  # the molten channel
    for sx in (-1, 1):
        T.neon(T.k.box((0.5, 17.0, 0.15), (sx * 11.6, 0, 1.05)), FORGE, 2.6)
    T.box((14, 10, 8.0), (0, 2, 1.0), (226, 214, 190), rng, kind=T.S.PALE)
    for x in (-7, -3.6, 3.6, 7):
        T.H.column((x, -3.4, 1.0), 8.0, 0.6, rng, (226, 214, 190), T.GOLD, n=10)
    T.box((16, 11.6, 1.0), (0, 2, 9.0), T.GOLD, rng, bevel=0.1)
    for i in range(7):  # the barrel roof, in gold-banded ribs
        a = math.radians(i * 30)
        T.box((16, 1.8, 0.6), (0, 2 - 5.2 * math.cos(a), 10.0 + 4.0 * math.sin(a)), T.GOLD if i % 2 else (200, 120, 60), rng, tilt=(90 - i * 30, 0))
    T.door((0, -3.2, 1.0), 3.6, 6.0, rng, (140, 70, 40))
    glow_mouth(0, -3.0, 1.2, 2.8, 4.6, rng)
    for x in (-5.4, 5.4):
        T.H.banner((x, -3.6, 8.2), 1.8, 5.6, T.CRIMSON, rng, emblem="sun")
    anvil((-3.6, -6.4, 1.0), 1.0, rng, T.GOLD)
    statue("creature_elephant_forge", (8.4, -5.6, 1.0), 20, 6.4, rng)
    for x in (-10.4, 10.4):
        T.H.brazier((x, -10.0, 0), rng, h=2.6, s=1.0)


# The War Banners --------------------------------------------------------------------------------------------------

PAW_RED, PAW_GOLD, PAW_GREEN, CLOTH = (196, 60, 50), (232, 180, 60), (70, 150, 70), (232, 214, 178)


def banners_0(rng):
    """Run down: one bent stick in the dirt with a torn, faded rag, a fallen pole, dry grass."""
    T.H.limb([(0, 0, 0), (0.3, 0, 3.0), (1.0, 0, 6.4)], 0.22, 0.16, rng, T.OLD_DARK, n=6, steps=3)
    T.box((2.6, 0.2, 0.2), (0.5, 0, 6.0), T.OLD_DARK, rng, tilt=(0, -10))
    T.wall([(-0.6, 5.9), (1.6, 6.2), (1.4, 3.4), (0.8, 4.2), (0.4, 2.8), (-0.2, 4.0), (-0.6, 3.4)], -0.2, 0.1, (150, 96, 80), rng)
    T.H.limb([(1.6, -0.4, 0.2), (3.6, -1.4, 0.5), (5.6, -2.0, 0.3)], 0.2, 0.16, rng, T.OLD_DARK, n=6, steps=3)
    for x in (-1.6, 1.2, 3.4, 5.2):
        T.H.grass_tuft((x, -0.6, 0), rng, 8, 1.3, (190, 160, 90))


def pole_banner(x, y, rng, rgb, h=7.0, w=2.2, base=True):
    if base:
        T.post(0.9, 1.2, (x, y, 0), T.STONE, rng, n=8, kind=T.S.COOL)
    T.post(0.16, h, (x, y, 1.2 if base else 0), T.WOOD_DARK, rng, n=6)
    T.lump((x, y, h + (1.2 if base else 0) + 0.1), 0.3, T.GOLD, rng)
    T.H.banner((x, y - 0.25, h + (1.2 if base else 0) - 0.5), w, w * 1.9, rgb, rng, emblem="paw")


def banners_1(rng):
    """Humble: one pole with a painted paw banner, a ring of stones at its foot."""
    for i in range(9):
        T.lump(T.polar(1.3, i * 40, 0.15), 0.4, T.STONE, rng)
    pole_banner(0, 0, rng, CLOTH, 6.0, 2.4, base=False)


def pennants(a, b, rng, n=6, sag=0.8):
    pts = [tuple(a[i] + (b[i] - a[i]) * t / n - (sag * math.sin(math.pi * t / n) if i == 2 else 0) for i in range(3)) for t in range(n + 1)]
    T.pipe(pts, [0.05] * len(pts), (150, 130, 100), rng, n=3)
    for t in range(1, n):
        p = pts[t]
        T.prism([(-0.4, 0), (0.4, 0), (0, -0.9)], (p[0], p[1], p[2]), 0.05, (PAW_RED, PAW_GOLD, PAW_GREEN)[t % 3], rng)


def banners_2(rng):
    """Three tall poles on stone drums, paw banners in red, gold and green joined by a string of pennants."""
    for x, c in ((-4.4, PAW_RED), (0, PAW_GOLD), (4.4, PAW_GREEN)):
        pole_banner(x, 0, rng, c)
    pennants((-4.4, -0.3, 7.6), (0, -0.3, 7.6), rng)
    pennants((0, -0.3, 7.6), (4.4, -0.3, 7.6), rng)


def banners_3(rng):
    """Proud: a timber banner tower with a lookout platform, big paw banners down two sides, pennants to the ground."""
    for x in (-2.4, 2.4):
        for y in (-2.4, 2.4):
            T.box((0.6, 0.6, 9.0), (x, y, 0), T.WOOD_DARK, rng)
    for z in (2.6, 5.6):
        for sy in (-1, 1):
            T.box((5.4, 0.3, 0.3), (0, sy * 2.4, z), T.WOOD, rng, tilt=(0, 28 * sy))
    T.box((6.4, 6.4, 0.5), (0, 0, 9.0), T.WOOD, rng)
    for x in (-3.0, 3.0):
        T.box((0.3, 6.4, 1.2), (x, 0, 9.5), T.WOOD_DARK, rng)
    T.thatch((-3.8, -3.8, 10.8), (3.8, -3.8, 10.8), (0, 0, 13.8), (0, 0, 13.8), rng, rows=3, cols=6)
    T.thatch((3.8, 3.8, 10.8), (-3.8, 3.8, 10.8), (0, 0, 13.8), (0, 0, 13.8), rng, rows=3, cols=6)
    for x in (-3.4, 3.4):
        T.H.banner((x, -2.8, 8.6), 2.2, 4.4, PAW_RED, rng, emblem="paw")
    T.H.banner((0, -3.0, 8.6), 2.4, 5.0, PAW_GOLD, rng, emblem="paw")
    for sx in (-1, 1):
        pennants((sx * 2.6, -2.6, 9.2), (sx * 7.4, -5.6, 0.2), rng, n=7, sag=0.4)


def banners_4(rng):
    """A stone banner gate: an arch between two towers hung with long crimson banners, war horns on top, braziers."""
    for sx in (-1, 1):
        T.masonry((5.6, 5.6, 12.0), (sx * 6.4, 0, 0), rng)
        for i in range(3):
            T.box((1.4, 5.8, 1.2), (sx * 6.4 - 2.0 + i * 2.0, 0, 12.0), T.WALL, rng, kind=T.S.PALE)
        T.H.banner((sx * 6.4, -3.0, 10.4), 2.4, 7.6, T.CRIMSON, rng, emblem="paw")
        T.pipe([(sx * 6.4, 0.8, 13.4), (sx * 6.0, -0.6, 14.8), (sx * 5.0, -1.0, 15.6)], [0.5, 0.35, 0.18], (236, 226, 200), rng, n=6)  # a war horn
        T.H.brazier((sx * 6.4, -4.8, 0), rng, h=2.0, s=1.0)
    T.masonry((7.4, 5.0, 3.2), (0, 0, 8.4), rng)
    T.H.banner((0, -2.8, 8.0), 2.0, 3.6, T.CRIMSON, rng, emblem="sun")


def banners_5(rng):
    """A showpiece: a golden banner monument on a stepped plinth, great silk banners from gold poles crowned with suns,
    golden animal statues and flaming braziers."""
    for i, (w, h) in enumerate(((20, 0.8), (16, 0.8), (12, 0.8))):
        T.box((w, w * 0.75, h), (0, 0, i * 0.8), T.STONE, rng, kind=T.S.PALE, bevel=0.08)
    for i in range(3):
        T.box((6.0, 1.4, 0.8 - 0.25 * i), (0, -7.6 + i * 1.2, 0), T.STONE, rng, kind=T.S.PALE)
    for x, h in ((-3.0, 13.0), (0, 16.0), (3.0, 13.0)):
        T.post(0.25, h, (x, 1.0, 2.4), T.GOLD, rng, n=8)
        T.H.sun((x, 1.0, 2.4 + h + 0.8), 1.2, rng, rays=12)
        T.H.banner((x, 0.7, 2.4 + h - 1.2), 2.6 if x else 3.2, 7.0 if x else 9.0, (240, 196, 90), rng, emblem="paw", trim=T.CRIMSON)
    statue("creature_lion_forge", (-5.0, -2.6, 2.4), -10, 4.6, rng)
    statue("creature_jackal_forge", (5.0, -2.6, 2.4), 10, 4.0, rng)
    for sx in (-1, 1):
        for y in (-6.0, 5.0):
            T.H.brazier((sx * 9.0, y, 0), rng, h=2.0, s=1.0)


# The War Drums ----------------------------------------------------------------------------------------------------

HIDE, LACE = (226, 200, 160), (176, 40, 40)


def drum(at, r, h, rng, body=(150, 60, 44), skin=HIDE, glow=None, gold=False):
    """A tall laced drum standing on its end: its body, its skin on top, red lacing round it."""
    x, y, z = at
    T.turn([(r * 0.8, 0), (r, h * 0.35), (r, h * 0.9), (r * 0.98, h)], at, body, rng, n=12)
    if glow:
        T.neon(T.k.cyl(r * 0.96, 0.12, (x, y, z + h + 0.06), n=14), glow, 2.2)
    else:
        T.post(r * 0.98, 0.15, (x, y, z + h), skin, rng, n=12)
    for i in range(6):
        a = math.radians(i * 60)
        T.pipe([(x + math.cos(a) * r * 1.01, y + math.sin(a) * r * 1.01, z + h), (x + math.cos(a + 0.5) * r * 0.86, y + math.sin(a + 0.5) * r * 0.86, z + 0.15)], [0.06] * 2, T.GOLD if gold else LACE, rng, n=3)


def big_drum(at, r, rng, face, ring=None, body=(150, 60, 44)):
    """A great drum on its side, its face to -Y and `r` deep each way from `at`: a body, a gold rim, a glowing skin.
    Returns the y of its face."""
    x, y, z = at
    T.post(r, r * 1.2, (x, y + r * 0.6, z), body, rng, n=16, rot=(90, 0, 0))  # a post turned so runs from y + 0.6r to y - 0.6r
    front = y - r * 0.6
    T.post(r * 1.06, 0.36, (x, front + 0.12, z), ring or T.GOLD, rng, n=16, rot=(90, 0, 0))
    T.neon(T.post(r * 0.9, 0.1, (x, front - 0.12, z), face, rng, n=16, rot=(90, 0, 0)), face, 1.6)
    return front


def drums_0(rng):
    """Run down: a split hollow log on its side with a torn hide flapping over its end, a broken drumstick, weeds."""
    T.post(1.4, 5.0, (0, 0, 1.3), T.LOG, rng, n=10, rot=(0, 90, 0))
    T.post(1.0, 5.2, (0, 0, 1.3), (70, 50, 40), rng, n=10, rot=(0, 90, 0))  # its hollow
    T.wall([(1.6, 3.4), (3.6, 1.6), (3.2, -0.2), (2.4, 0.8), (1.8, 0.0), (1.4, 1.8)], -1.5, 0.08, (190, 160, 120), rng)
    T.pipe([(-1.0, -2.4, 0.2), (0.6, -2.8, 0.25)], [0.14, 0.12], T.WOOD, rng, n=5)
    T.lump((0.7, -2.85, 0.25), 0.32, T.WOOD_DARK, rng)
    for x in (-3.0, 3.6, 0.4):
        T.H.grass_tuft((x, -1.6, 0), rng, 6, 1.0, (160, 150, 80))


def drums_1(rng):
    """Humble: one hide drum on a tree stump, painted with a paw, two knobbly drumsticks on its skin."""
    T.post(1.4, 1.4, (0, 0, 0), T.LOG, rng, n=10)
    drum((0, 0, 1.4), 1.1, 1.6, rng, (176, 128, 80))
    T.H.paw((0, -1.15, 2.2), 0.45, rng, (110, 70, 40), upright_=True)
    for sx in (-1, 1):
        T.pipe([(sx * 0.3, -0.6, 3.1), (sx * 1.4, 0.6, 3.2)], [0.1, 0.1], T.WOOD, rng, n=5)
        T.lump((sx * 1.45, 0.62, 3.2), 0.22, T.WOOD_DARK, rng)


def drums_2(rng):
    """Two tall painted drums of two sizes under a little thatched canopy on four posts, a bench."""
    for x in (-4, 4):
        for y in (-3, 3):
            T.box((0.5, 0.5, 6.4), (x, y, 0), T.WOOD_DARK, rng)
    T.thatch((-5, -4, 6.0), (5, -4, 6.0), (5, 0, 7.6), (-5, 0, 7.6), rng, rows=3, cols=8)
    T.thatch((5, 4, 6.0), (-5, 4, 6.0), (-5, 0, 7.6), (5, 0, 7.6), rng, rows=3, cols=8)
    drum((-1.2, 0.6, 0), 1.6, 4.2, rng)
    drum((2.0, 1.0, 0), 1.2, 3.2, rng, (176, 90, 60))
    T.box((3.2, 1.0, 1.2), (-0.6, -2.4, 0), T.WOOD, rng, bevel=0.06)


def drums_3(rng):
    """Proud: a round raised drum stage under a thatched roof, three big painted drums, horns on its posts."""
    T.slab(0, 6.0, 0, 360, 0, 1.0, T.WOOD, rng, step=20)
    for i in range(8):
        p = T.polar(5.4, i * 45 + 22.5)
        T.post(0.3, 6.6, (p.x, p.y, 1.0), T.WOOD_DARK, rng, n=6)
        if i in (2, 5):
            T.pipe([(p.x, p.y - 0.3, 5.4), (p.x * 1.1, p.y * 1.1 - 0.8, 4.6), (p.x * 1.1, p.y * 1.1 - 1.0, 3.4)], [0.35, 0.25, 0.1], (236, 226, 200), rng, n=5)
    T.turn([(7.0, 0), (5.0, 1.4), (1.0, 3.6), (0.2, 4.2)], (0, 0, 7.2), T.THATCH, rng, n=12)
    for x, r, h in ((-2.4, 1.3, 3.0), (0.4, 1.6, 3.6), (3.0, 1.2, 2.8)):
        drum((x, 0.8, 1.0), r, h, rng, (150, 60, 44) if x else (176, 110, 60))
    for i in range(3):
        T.box((3.0, 1.0, 0.4 + 0.3 * i), (0, -7.0 + i * 0.8, 0), T.WOOD, rng)


def drums_4(rng):
    """A stone drum tower with a great drum on top under a red tiled roof, smaller drums round its foot, banners."""
    T.masonry((7, 7, 9), (0, 0, 0), rng)
    T.box((8, 8, 0.6), (0, 0, 9.0), T.STONE_DARK, rng, kind=T.S.COOL)
    big_drum((0, -0.4, 12.0), 2.4, rng, (255, 170, 60))
    for x in (-3.6, 3.6):
        for y in (-1.6, 3.6):
            T.box((0.5, 0.5, 6.2), (x, y, 9.6), T.WOOD_DARK, rng)  # the posts its roof stands on
    T.gable(-4.2, 4.2, -2.0, 4.2, 15.8, 2.6, 0.8, rng, T.tiles(rows=3, cols=6))
    for x in (-2.4, 2.4):
        T.H.banner((x, -3.8, 7.6), 1.6, 4.6, T.CRIMSON, rng, emblem="paw")
    T.door((0, -3.6, 0), 2.4, 4.0, rng, (140, 80, 46))
    for x, r in ((-5.4, 0.9), (-6.6, 0.7), (5.4, 1.0), (6.8, 0.7)):
        drum((x, -2.0, 0), r, 1.8 * r + 0.6, rng)
    for x in (-4.6, 4.6):
        T.H.brazier((x, -5.4, 0), rng, h=1.8, s=0.9)


def drums_5(rng):
    """A showpiece: a colossal golden war drum on a stepped stone dais, its skin a glowing sunburst, giant golden
    drumsticks in tusk holders, a ring of gold-banded drums, braziers and crimson banners."""
    T.slab(0, 10.0, 0, 360, 0, 1.0, T.STONE, rng, step=12, kind=T.S.PALE)
    T.slab(0, 8.0, 0, 360, 1.0, 1.0, T.STONE, rng, step=12, kind=T.S.PALE)
    for i in range(3):
        T.box((5.0, 1.4, 0.7 + 0.7 * i), (0, -11.6 + i * 1.2, 0), T.STONE, rng, kind=T.S.PALE)
    T.box((5.0, 4.0, 2.4), (0, 1.0, 2.0), T.STONE_DARK, rng, kind=T.S.COOL)  # the cradle
    front = big_drum((0, 0, 9.4), 6.0, rng, (255, 200, 90), ring=T.GOLD, body=(196, 150, 60))
    T.H.sun((0, front - 0.3, 9.4), 3.6, rng, rays=16, glow=2.0, rgb=(255, 120, 30))
    for sx in (-1, 1):
        T.pipe([(sx * 2.6, -3.0, 2.0), (sx * 1.2, -1.8, 8.4)], [0.35, 0.35], T.GOLD, rng, n=7)
        T.lump((sx * 1.1, -1.7, 8.8), 0.9, T.GOLD, rng)
        T.pipe([(sx * 7.4, -1.0, 2.0), (sx * 8.6, -2.6, 6.0), (sx * 7.6, -3.0, 9.6)], [0.9, 0.7, 0.15], (236, 226, 200), rng, n=8)  # the tusk holders
        T.H.brazier((sx * 8.6, -8.0, 0), rng, h=2.0, s=1.0)
        T.H.banner((sx * 10.0, 2.0, 9.0), 1.8, 6.4, T.CRIMSON, rng, emblem="sun")
    for i in range(10):
        a = 200 + i * 14
        p = T.polar(8.8, a)
        if -6.0 < p.y < 2.0:
            drum((p.x, p.y, 1.0), 0.8, 1.6, rng, (150, 60, 44), gold=True)


MAKERS = {
    "armory": (armory_0, armory_1, armory_2, armory_3, armory_4, armory_5),
    "banners": (banners_0, banners_1, banners_2, banners_3, banners_4, banners_5),
    "drums": (drums_0, drums_1, drums_2, drums_3, drums_4, drums_5),
}
