"""The giraffes' own clips: tall, slow to start and hard to stop; everything it means it says with its neck. Lengths and
blow times are the game's (idle loop 4.8 s, attack 0.95 s with the blow at 0.44, power 1.6 s with the blow at 0.92, hit
0.4 s, fall 1.2 s, win 1.6 s). Its neck stands up: "neck": [pitch, turn, swing] leans it back (+) or forward and down
(-), turns the head about, and swings the whole neck out to one side like a mast."""
import math, os, sys
sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
import rigpose as rp
from clipsets.quad import cyc, gait, mix, span, TAU

SPRING = (2.4, 0.3)  # a long thin tail with a tuft: it swings well past and takes its time
LOOP = 4.8


# --- idles ----------------------------------------------------------------------------------------------------------
def idle_browse(t):  # stands tall; once a loop it reaches up and forward for a leaf, pulls it down and chews
    r = span(t, 0.8, 2.6)
    chew = span(t, 2.4, 4.4) * math.sin(TAU * t / 0.42)
    return {"body": [0, 0.003 * cyc(t, 2.4)], "spine": [1.2 * cyc(t, 2.4)], "neck": [-2 + 9 * r, 6 * cyc(t, 4.8), 2 * cyc(t, 4.8, 0.2)],
            "head": [3 + 16 * r + 2 * chew, 8 * cyc(t, 4.8, 0.1), 4 * chew], "tail": [0, 16 * cyc(t, 1.6), 4]}


def idle_sway(t):  # its weight goes from one side to the other and the neck sways over it like a mast in a swell
    s = cyc(t, 4.8)
    return {"body": [0, 0.003 * cyc(t, 2.4), 0, 0, 1.6 * s, 0.006 * s], "spine": [0, 0, 1.5 * s], "neck": [2 * cyc(t, 2.4), 0, 7 * cyc(t, 4.8, -0.08)],
            "head": [2, 5 * cyc(t, 2.4, 0.2), -6 * cyc(t, 4.8, -0.14)], "tail": [0, 20 * cyc(t, 1.2), 6]}


def idle_lookout(t):  # the watchtower: head as high as it goes, turning slowly to one horizon and then the other
    look = math.copysign(abs(cyc(t, 4.8)) ** 0.6, cyc(t, 4.8))
    return {"body": [0, 0.003 * cyc(t, 2.4), 1], "spine": [1 + cyc(t, 2.4)], "neck": [6 + cyc(t, 2.4), 22 * look],
            "head": [-4 + 2 * cyc(t, 1.6), 26 * look, 3 * look], "tail": [-4, 10 * cyc(t, 2.4) + 20 * span(t, 3.0, 3.6), 4]}


# --- the walk -------------------------------------------------------------------------------------------------------
def walk_pace(t):  # the game's pace: a giraffe paces, both legs of a side together, and its neck rocks back and forth
    # to balance each stride
    return gait(t, 1.0, {"hl": 0.0, "fl": 0.1, "hr": 0.5, "fr": 0.6}, 0.6, 0.13, 0.05,
                lambda c: {"body": [0, -0.004 + 0.005 * math.cos(2 * TAU * c + 0.5), 0.8 * math.sin(2 * TAU * c), 1.0 * math.sin(TAU * c + 0.4),
                                    2.4 * math.sin(TAU * c + 0.3), 0.008 * math.sin(TAU * c + 0.3)],
                           "spine": [0, 2 * math.sin(TAU * c + 1.2), 1.5 * math.sin(TAU * c + 0.3)],
                           "neck": [-3 + 5 * math.cos(2 * TAU * c + 0.8), 0, -3 * math.sin(TAU * c + 0.3)],
                           "head": [3 - 4 * math.cos(2 * TAU * c + 1.2), -2 * math.sin(TAU * c + 0.4)],
                           "tail": [0, 18 * math.sin(TAU * c - 0.6), 4]})


def run_gallop(t):  # a rocking gallop: the forelegs reach together and the neck pumps like a lever
    return gait(t, 0.7, {"hl": 0.0, "hr": 0.08, "fl": 0.45, "fr": 0.53}, 0.4, 0.17, 0.09,
                lambda c: {"body": [0, 0.02 + 0.02 * math.cos(TAU * c), 5 * math.sin(TAU * c)],
                           "spine": [6 * math.sin(TAU * c + 0.5)], "neck": [-6 - 12 * math.sin(TAU * c + 0.3)],
                           "head": [8 * math.sin(TAU * c + 0.6)], "tail": [10, 10 * math.sin(TAU * c), 8]})


# --- attacks (the blow at 0.44) -------------------------------------------------------------------------------------
ATTACKS = {
    "attack_kick": ("Sky kick", "Rocks back onto its hind legs, a foreleg cocked high, and chops the hoof down and through.", 0.95, [
        (0.0, {}),
        (0.14, {"body": [-0.01, -0.012, -2], "neck": [-4], "head": [-4], "tail": [-8]}, "out"),
        (0.32, {"body": [-0.03, 0.03, 15], "spine": [5], "carry": [1, 1, 0, 0], "fl": [0, 0.0, 0.05], "fr": [0, 0.07, 0.17],
                "neck": [12], "head": [-10], "tail": [18]}, "out"),
        (0.44, {"body": [0.03, -0.012, -4], "spine": [-3], "fl": [0, 0.04, 0], "fr": [0, 0.16, 0.0], "neck": [-10], "head": [8], "tail": [30, 0, 8]}, "in"),
        (0.54, {"body": [0.028, -0.006, -2], "fl": [0, 0.04, 0], "fr": [0, 0.15, 0], "neck": [-6], "head": [4], "tail": [14]}, "out"),
        (0.78, {"body": [0.012, 0, 0], "fl": [0, 0.02, 0], "fr": [0, 0.06, 0], "neck": [-2]}),
        (0.95, {})]),
    "attack_neck": ("Neck hammer", "Swings its neck far out to one side and brings its head across like a sledgehammer.", 0.95, [
        (0.0, {}),
        (0.30, {"body": [-0.008, 0, 0, -5, -3, -0.012], "spine": [0, -5, -4], "neck": [8, -10, -34], "head": [-6, -16, -14], "tail": [0, -24]}, "out"),
        (0.44, {"body": [0.02, -0.004, -2, 6, 3, 0.012], "spine": [-2, 6, 4], "neck": [-16, 8, 30], "head": [6, 14, 16], "tail": [8, 30]}, "in"),
        (0.54, {"body": [0.018, -0.002, -1, 4, 2, 0.008], "spine": [-1, 4, 3], "neck": [-12, 6, 22], "head": [4, 10, 10], "tail": [4, 16]}, "out"),
        (0.78, {"body": [0.008, 0, 0, 1], "neck": [-4, 2, 8], "head": [2, 4, 4]}),
        (0.95, {})]),
    "attack_slam": ("Head slam", "Rears its neck back as far as it goes, then drives its horns down from the sky.", 0.95, [
        (0.0, {}),
        (0.30, {"body": [-0.012, 0.006, 4], "spine": [3], "neck": [26], "head": [-18], "tail": [-10]}, "out"),
        (0.44, {"body": [0.03, -0.016, -6], "spine": [-4], "fl": [0, 0.05, 0], "fr": [0, 0.03, 0], "neck": [-44], "head": [-26], "tail": [34, 0, 8]}, "in"),
        (0.54, {"body": [0.028, -0.01, -4], "spine": [-3], "fl": [0, 0.05, 0], "fr": [0, 0.03, 0], "neck": [-34], "head": [-16], "tail": [16]}, "out"),
        (0.78, {"body": [0.012, -0.002, -1], "fl": [0, 0.02, 0], "fr": [0, 0.012, 0], "neck": [-10], "head": [-4]}),
        (0.95, {})]),
}

# --- power attacks (the blow at 0.92) -------------------------------------------------------------------------------
UP = {"carry": [1, 1, 0, 0], "fl": [0, 0, 0.05], "fr": [0, 0.01, 0.06]}
DOWN = {"fl": [0, 0.05, 0], "fr": [0, 0.05, 0]}
POWERS = {
    # the Giraffe's own (Sky Lance: it points its head at the sky from 0.3 s; a spear of light forms high over the target
    # from 0.4 and plunges from 0.86 to 0.92)
    "power_lance": ("Sky lance", "Lifts its head straight at the sky and holds it there while the lance forms, then nods it down and the lance falls.", 1.6, [
        (0.0, {}),
        (0.18, {"body": [-0.006, -0.008, -2], "neck": [-8], "head": [-6], "tail": [-6]}, "out"),
        (0.44, {"body": [-0.012, 0.008, 4], "spine": [3], "neck": [20], "head": [44], "tail": [14]}, "out"),
        (0.84, {"body": [-0.014, 0.01, 5], "spine": [3], "neck": [22, 3], "head": [48, 4], "tail": [16, 8]}),
        (0.92, {"body": [0.016, -0.01, -4], "spine": [-3], "neck": [-22], "head": [-14], "tail": [32, 0, 8]}, "in"),
        (1.02, {"body": [0.014, -0.006, -3], "spine": [-2], "neck": [-16], "head": [-8], "tail": [16]}, "out"),
        (1.32, {"body": [0.006, 0, 0], "neck": [-5], "head": [-2]}),
        (1.6, {})]),
    # the Acacia Giraffe's own (Thorn Grove: it stamps at 0.45 s; roots burrow to the target until 0.9, where thorny
    # branches erupt all round it)
    "power_grove": ("Thorn grove", "Rears and stamps both forefeet into the ground, leans over them while the roots run, then throws its head up as the thorns break out.", 1.6, [
        (0.0, {}),
        (0.16, {"body": [-0.008, -0.01, -2], "neck": [-4], "head": [-4], "tail": [-6]}, "out"),
        (0.36, {"body": [-0.028, 0.026, 13], "spine": [5], **UP, "neck": [10], "head": [-6], "tail": [16]}, "out"),
        (0.45, {"body": [0.022, -0.016, -5], "spine": [-3], **DOWN, "neck": [-16], "head": [-10], "tail": [30, 0, 8]}, "in"),
        (0.56, {"body": [0.02, -0.01, -4], "spine": [-2], **DOWN, "neck": [-12, 0, 4], "head": [-6], "tail": [14]}, "out"),
        (0.84, {"body": [0.02, -0.012, -4], "spine": [-2], **DOWN, "neck": [-14, 0, -4], "head": [-8], "tail": [10, 8]}),
        (0.92, {"body": [0.012, 0.006, 3], "spine": [2], **DOWN, "neck": [16], "head": [22], "tail": [26]}, "in"),
        (1.04, {"body": [0.012, 0.004, 2], **DOWN, "neck": [12], "head": [16], "tail": [14]}, "out"),
        (1.34, {"body": [0.008, 0, 0], "fl": [0, 0.025, 0], "fr": [0, 0.025, 0], "neck": [3], "head": [4]}),
        (1.6, {})]),
    # the Diamond Giraffe's own (Diamond Prison: its horns flash from 0.25 s and throw a diamond over the target from
    # 0.62; the pillars slam down round it from 0.82 to 0.92)
    "power_prison": ("Diamond prison", "Lowers its horns at the target while they flash, flicks them up to throw the diamond, and nods the pillars down.", 1.6, [
        (0.0, {}),
        (0.26, {"body": [0.006, -0.008, -3], "spine": [-2], "neck": [-26], "head": [-30], "tail": [-8]}, "out"),
        (0.60, {"body": [0.008, -0.01, -4], "spine": [-2], "neck": [-30, 0, 3], "head": [-34, 0, 3], "tail": [-10, 8]}),
        (0.72, {"body": [-0.01, 0.008, 4], "spine": [3], "neck": [16], "head": [26], "tail": [24]}, "in"),
        (0.84, {"body": [-0.012, 0.01, 5], "spine": [3], "neck": [20], "head": [30], "tail": [20, 6]}, "out"),
        (0.92, {"body": [0.014, -0.01, -4], "spine": [-3], "neck": [-20], "head": [-16], "tail": [32, 0, 8]}, "in"),
        (1.02, {"body": [0.012, -0.006, -3], "spine": [-2], "neck": [-14], "head": [-10], "tail": [16]}, "out"),
        (1.32, {"body": [0.006, 0, 0], "neck": [-4], "head": [-3]}),
        (1.6, {})]),
    "power_stampede": ("Tower fall", "Rears to its full height on its hind legs, hangs there, and comes down with both hooves and its head together.", 1.6, [
        (0.0, {}),
        (0.30, {"body": [-0.01, -0.016, -3], "neck": [-8], "head": [-6], "tail": [-6]}, "out"),
        (0.64, {"body": [-0.04, 0.04, 20], "spine": [7], **UP, "neck": [14], "head": [-8], "tail": [24]}, "out"),
        (0.82, {"body": [-0.042, 0.044, 22], "spine": [8], **UP, "neck": [16], "head": [-4], "tail": [28, 8]}),
        (0.92, {"body": [0.03, -0.022, -7], "spine": [-5], **DOWN, "neck": [-30], "head": [-18], "tail": [40, 0, 10]}, "in"),
        (1.02, {"body": [0.028, -0.012, -4], "spine": [-3], **DOWN, "neck": [-20], "head": [-10], "tail": [20]}, "out"),
        (1.32, {"body": [0.012, -0.002, -1], "fl": [0, 0.025, 0], "fr": [0, 0.025, 0], "neck": [-6], "head": [-3]}),
        (1.6, {})]),
}

# --- hits (0.4 s) ---------------------------------------------------------------------------------------------------
HITS = {
    "hit_whip": ("Neck whip", "The blow throws its neck back like a struck sapling; it springs upright again.", 0.4, [
        (0.0, {}),
        (0.10, {"body": [-0.016, 0.004, 3], "spine": [3], "neck": [22], "head": [-16], "tail": [20]}, "out"),
        (0.24, {"body": [-0.012, 0, 1], "neck": [-8], "head": [6], "tail": [-8]}),
        (0.4, {})]),
    "hit_stagger": ("Stagger", "Knocked a step sideways, its neck swinging out the other way to keep its feet under it.", 0.4, [
        (0.0, {}),
        (0.12, {"body": [-0.008, -0.004, 0, 3, 5, 0.022], "spine": [0, 3, 4], "fl": [0.018, 0, 0], "hl": [0.014, 0, 0], "neck": [4, 0, -20], "head": [-4, 0, -10], "tail": [6, -26]}, "out"),
        (0.26, {"body": [-0.006, -0.002, 0, 2, 2, 0.02], "fl": [0.018, 0, 0], "hl": [0.014, 0, 0], "neck": [0, 0, 8], "head": [0, 0, 4], "tail": [0, 14]}),
        (0.4, {"body": [0, 0, 0, 0, 0, 0.02], "fl": [0.018, 0, 0], "hl": [0.014, 0, 0], "fr": [0.02, 0, 0], "hr": [0.02, 0, 0]})]),
}

# --- falls (1.2 s) --------------------------------------------------------------------------------------------------
FALLS = {
    "fall_fold": ("Fold", "Its long legs buckle and it sinks onto its belly; the neck comes down last, laid out along the ground.", 1.2, [
        (0.0, {}),
        (0.20, {"body": [0, -0.012, 3], "neck": [8], "head": [-6]}, "out"),
        (0.70, {"drop": [0.9], "body": [0, 0, -3], "spine": [-3], "neck": [4], "head": [4], "tail": [-10, 10]}, "in"),
        (0.80, {"drop": [0.86], "body": [0, 0, -2], "neck": [-10], "head": [8]}, "out"),
        (1.08, {"drop": [0.92], "body": [0, 0, -4], "spine": [-4], "neck": [-62, 0, 8], "head": [26, 0, 10], "tail": [-12, 20]}, "in"),
        (1.2, {"drop": [0.92], "body": [0, 0, -4], "spine": [-4], "neck": [-58, 0, 8], "head": [24, 0, 12], "tail": [-12, 22]}, "out")]),
    "fall_topple": ("Timber", "Sways like a tree cut through, then goes over onto its side all in one piece.", 1.2, [
        (0.0, {}),
        (0.30, {"body": [0, 0, 0, 0, -5], "neck": [4, 0, -8], "head": [4, 0, -6]}, "out"),
        (0.86, {"root": [88, 0.1, 0, 0], "fl": [0, -0.02, 0.04], "fr": [0, -0.02, 0.06], "hl": [0, 0.02, 0.04], "hr": [0, 0.02, 0.06],
                "neck": [-10, 0, 6], "head": [-8], "tail": [-10, 20]}, "in"),
        (0.96, {"root": [84, 0.1, 0, 0], "fl": [0, -0.02, 0.05], "fr": [0, -0.02, 0.07], "hl": [0, 0.02, 0.05], "hr": [0, 0.02, 0.07],
                "neck": [-6, 0, -4], "head": [-4], "tail": [-6, 24]}, "out"),
        (1.2, {"root": [88, 0.1, 0, 0], "fl": [0, -0.03, 0.06], "fr": [0, -0.03, 0.08], "hl": [0, 0.03, 0.06], "hr": [0, 0.03, 0.08],
               "neck": [-12, 0, 4], "head": [-10], "tail": [-10, 25]}, "in")]),
}

# --- wins (1.6 s; played once, then the idle) -----------------------------------------------------------------------
WINS = {
    "win_tall": ("Stand tall", "Draws itself up to its full height, head to the sky, and shakes its ears out.", 1.6, [
        (0.0, {}),
        (0.40, {"body": [0, 0.01, 4], "spine": [3], "neck": [14], "head": [20], "tail": [16]}, "out"),
        (0.62, {"body": [0, 0.01, 4], "spine": [3], "neck": [14, 8], "head": [20, 12, 14], "tail": [16, 20]}),
        (0.80, {"body": [0, 0.01, 4], "spine": [3], "neck": [14, -8], "head": [20, -12, -14], "tail": [16, -20]}),
        (0.98, {"body": [0, 0.01, 4], "spine": [3], "neck": [14, 6], "head": [20, 8, 10], "tail": [16, 14]}),
        (1.30, {"body": [0, 0.004, 2], "neck": [6], "head": [8], "tail": [6]}),
        (1.6, {})]),
    "win_stomp": ("Hoof drum", "Stamps one forefoot, then the other, its neck bobbing with each, and tosses its head.", 1.6, [
        (0.0, {}),
        (0.22, {"body": [0, 0.006, 2, 0, 3], "fl": [0, 0.01, 0.08], "neck": [6, 0, 5], "head": [4], "tail": [10, 14]}, "out"),
        (0.36, {"body": [0, -0.006, -1, 0, -1], "fl": [0, 0.01, 0], "neck": [-8, 0, -2], "head": [-4], "tail": [20, -6]}, "in"),
        (0.62, {"body": [0, 0.006, 2, 0, -3], "fr": [0, 0.01, 0.08], "neck": [6, 0, -5], "head": [4], "tail": [10, -14]}, "out"),
        (0.76, {"body": [0, -0.006, -1, 0, 1], "fr": [0, 0.01, 0], "neck": [-8, 0, 2], "head": [-4], "tail": [20, 6]}, "in"),
        (1.06, {"body": [0, 0.008, 3], "neck": [12], "head": [24, 10, 8], "tail": [18, 16]}, "out"),
        (1.34, {"body": [0, 0.002, 1], "neck": [4], "head": [6]}),
        (1.6, {})]),
    "win_sweep": ("Victory sweep", "Swings its neck in one great slow arc from one side, over the top, to the other.", 1.6, [
        (0.0, {}),
        (0.34, {"body": [0, 0, 0, -3, -3, -0.01], "spine": [0, -3, -3], "neck": [-6, -6, -30], "head": [0, -10, -12], "tail": [0, -20]}, "out"),
        (0.72, {"body": [0, 0.008, 3], "spine": [2], "neck": [16], "head": [18], "tail": [16]}),
        (1.10, {"body": [0, 0, 0, 3, 3, 0.01], "spine": [0, 3, 3], "neck": [-6, 6, 30], "head": [0, 10, 12], "tail": [0, 20]}),
        (1.38, {"body": [0, 0, 0, 1], "neck": [0, 2, 8], "head": [2, 3, 3]}),
        (1.6, {})]),
}

CLIPS = {
    "idle_browse": ("Browse", "idle", "Stands tall; once a loop it reaches up for a leaf, pulls it down and chews.", LOOP, idle_browse, True),
    "idle_sway": ("Mast", "idle", "Its weight goes from side to side and its neck sways over it like a mast in a swell.", LOOP, idle_sway, True),
    "idle_lookout": ("Watchtower", "idle", "Head as high as it goes, turning slowly to one horizon and then the other.", LOOP, idle_lookout, True),
    "walk_pace": ("Pace", "run", "The game's pace: both legs of a side together, the neck rocking to balance each stride.", 1.0, walk_pace, True),
    "run_gallop": ("Gallop", "run", "A rocking gallop, the neck pumping like a lever.", 0.7, run_gallop, True),
}
for kind, table in (("attack", ATTACKS), ("power", POWERS), ("hit", HITS), ("fall", FALLS), ("win", WINS)):
    for k, (name, desc, secs, keys) in table.items():
        CLIPS[k] = (name, kind, desc, secs, rp.keyed(keys), False)


# --- staged power attacks (STATION-277): performed over the battle on the Diamond Giraffe's power cards, keyed to their
# books (PowerFlipbooks.STAGES; the battle moves the giraffe along the path, these key only its body) ----------------
LASH = 2.0
CLIPS["power_lash"] = ("Diamond lash", "power", "Swings its neck far out to one side and whips its head across, flinging the "
                       "shards off its horns; the neck swings on past, and it stands tall. It stays on its spot.", LASH, rp.keyed([
    (0.0, {}),
    (0.16, {"body": [0.004, -0.004, 0, 2, 1, 0.006], "neck": [-4, 4, 10], "head": [2, 6, 4], "tail": [0, 10]}, "out"),
    (0.46, {"body": [-0.01, 0, 0, -6, -3, -0.014], "spine": [0, -6, -4], "neck": [10, -12, -38], "head": [-8, -18, -16],
            "tail": [0, -26]}, "out"),
    (0.56, {"body": [-0.011, 0, 0, -6.5, -3, -0.015], "spine": [0, -6, -4], "neck": [11, -13, -40], "head": [-8, -19, -17],
            "tail": [0, -28]}),
    (0.70, {"body": [0.022, -0.004, -2, 7, 3, 0.014], "spine": [-2, 7, 4], "neck": [-18, 9, 32], "head": [8, 16, 18],
            "tail": [8, 32]}, "in"),
    (19 / 24, {"body": [0.02, -0.003, -2, 6, 3, 0.012], "spine": [-2, 6, 4], "neck": [-15, 8, 27], "head": [6, 13, 14],
               "tail": [6, 22]}, "out"),
    (1.10, {"body": [0.008, 0, 0, 1], "neck": [-4, 2, 8], "head": [2, 4, 4], "tail": [0, 6]}),
    (1.45, {"body": [0, 0.008, 3], "spine": [2], "neck": [12], "head": [14], "tail": [14]}, "out"),
    (1.75, {"body": [0, 0.004, 2], "neck": [6], "head": [6], "tail": [6]}),
    (LASH, {})]), False)


def _home(t0, end):  # sinks a little, a low hop back home with its legs gathered and the landing from `t0`, then rest
    return [
        (t0, {"body": [0, -0.014, -2], "fl": [0, 0.03, 0], "fr": [0, 0.03, 0], "neck": [-6], "head": [-2], "tail": [8]}, "out"),
        (t0 + 0.10, {"body": [0, 0.006, 4], "carry": [1, 1, 1, 1], "fl": [0, 0.02, 0.04], "fr": [0, 0.02, 0.04],
                     "hl": [0, -0.02, 0.03], "hr": [0, -0.02, 0.03], "neck": [8], "head": [4], "tail": [18]}, "in"),
        (t0 + 0.38, {"body": [0, 0.006, 1], "carry": [1, 1, 1, 1], "fl": [0, 0, 0.03], "fr": [0, 0, 0.03], "hl": [0, -0.01, 0.03],
                     "hr": [0, -0.01, 0.03], "neck": [2], "tail": [14]}),
        (t0 + 0.48, {"body": [0, -0.012, -2], "neck": [-8], "head": [-2], "tail": [6]}, "in"),
        (end, {}),
    ]


CUT = 6.0
CUT_A = [  # lifts its head straight at the sky and holds it there while the diamond forms; lowers its neck to run
    (0.0, {}),
    (0.22, {"body": [-0.006, -0.008, -2], "neck": [-8], "head": [-6], "tail": [-6]}, "out"),
    (0.55, {"body": [-0.012, 0.008, 4], "spine": [3], "neck": [20], "head": [44], "tail": [14]}, "out"),
    (1.15, {"body": [-0.014, 0.01, 5], "spine": [3], "neck": [22, 3], "head": [48, 4], "tail": [16, 8]}),
    (1.36, {"body": [0.0, -0.006, -2], "spine": [-2], "neck": [-8], "head": [4], "tail": [6]}, "in"),
    (1.45, {"body": [0.0, -0.008, -2], "spine": [-2], "neck": [-10], "head": [5], "tail": [6]}),
]
CUT_C = [  # (it does not leap) pulls up, rears to its full height and hangs, comes down hooves and horns together;
    # holds its head down on them, stands tall and shakes its ears out; home
    (2.70, {"body": [-0.01, -0.012, 3], "spine": [2], "fl": [0, 0.04, 0], "fr": [0, 0.05, 0], "neck": [6], "head": [-4], "tail": [10]}),
    (3.02, {"body": [-0.04, 0.04, 18], "spine": [7], **UP, "neck": [18], "head": [-10], "tail": [24]}, "out"),
    (3.26, {"body": [-0.042, 0.044, 20], "spine": [8], **UP, "neck": [26], "head": [-16], "tail": [28, 8]}),
    (82 / 24, {"body": [0.03, -0.022, -7], "spine": [-5], **DOWN, "neck": [-44], "head": [-24], "tail": [40, 0, 10]}, "in"),
    (3.54, {"body": [0.028, -0.014, -5], "spine": [-4], **DOWN, "neck": [-36], "head": [-16], "tail": [22]}, "out"),
    (4.15, {"body": [0.026, -0.012, -4], "spine": [-3], **DOWN, "neck": [-32], "head": [-14], "tail": [14, 8]}),
    (4.50, {"body": [0.012, 0.01, 4], "spine": [3], "fl": [0, 0.03, 0], "fr": [0, 0.03, 0], "neck": [14], "head": [20], "tail": [16]}, "out"),
    (4.66, {"body": [0.012, 0.01, 4], "spine": [3], "fl": [0, 0.03, 0], "fr": [0, 0.03, 0], "neck": [14, 8], "head": [20, 12, 14],
            "tail": [16, 20]}),
    (4.82, {"body": [0.012, 0.01, 4], "spine": [3], "fl": [0, 0.03, 0], "fr": [0, 0.03, 0], "neck": [14, -8], "head": [20, -12, -14],
            "tail": [16, -20]}),
    (4.98, {"body": [0.008, 0.004, 2], "fl": [0, 0.03, 0], "fr": [0, 0.03, 0], "neck": [6], "head": [8], "tail": [6]}),
] + _home(5.06, CUT)
_cut_a, _cut_c = rp.keyed(CUT_A), rp.keyed(CUT_C)


def cut_gallop(t):  # run_gallop, a little quicker: the forelegs reach together and the neck pumps like a lever
    return gait(t, 0.62, {"hl": 0.0, "hr": 0.08, "fl": 0.45, "fr": 0.53}, 0.4, 0.14, 0.08,
                lambda c: {"body": [0, 0.02 + 0.02 * math.cos(TAU * c), 4 * math.sin(TAU * c)],
                           "spine": [6 * math.sin(TAU * c + 0.5)], "neck": [-8 - 12 * math.sin(TAU * c + 0.3)],
                           "head": [8 * math.sin(TAU * c + 0.6)], "tail": [10, 10 * math.sin(TAU * c), 8]})


def power_cut(t):
    if t < 1.45:
        return _cut_a(t)
    if t >= 2.70:
        return _cut_c(t)
    pose = mix(_cut_a(1.45), cut_gallop(t - 1.45), rp.ease((t - 1.45) / 0.18))
    return mix(pose, _cut_c(2.70), rp.ease((t - 2.54) / 0.16)) if t > 2.54 else pose


CLIPS["power_cut"] = ("Brilliant cut", "power", "Lifts its head at the sky while the great diamond forms, gallops up to the "
                      "foes, rears to its full height and comes down on them hooves and horns together; holds, stands "
                      "tall, and hops back home.", CUT, power_cut, False)
