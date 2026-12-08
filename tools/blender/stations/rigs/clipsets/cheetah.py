"""The cheetahs' own clips: light, quick, all spine and tail. Lengths and blow times are the game's (idle loop 4.8 s,
attack 0.95 s with the blow at 0.44, power 1.6 s with the blow at 0.92, hit 0.4 s, fall 1.2 s, win 1.6 s).
Its wind-ups are short and its recoveries long: it is already moving when a heavier animal would still be coiling."""
import math, os, sys
sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
import rigpose as rp
from clipsets.quad import cyc, gait, mix, shake, span, TAU

SPRING = (2.4, 0.22)  # a long rudder of a tail: it lashes and takes a while to settle
LOOP = 4.8
JUMP = [1, 1, 1, 1]


# --- idles ----------------------------------------------------------------------------------------------------------
def idle_scan(t):  # the lookout: upright and alert, the head snapping from one point to the next, the tail swishing
    look = math.copysign(abs(cyc(t, 4.8)) ** 0.35, cyc(t, 4.8))  # (it holds a look, then snaps to the next)
    return {"body": [0, 0.004 * cyc(t, 1.6), 2], "spine": [2 + 1.5 * cyc(t, 1.6)], "neck": [6, 20 * look],
            "head": [3, 14 * look], "tail": [2, 20 * cyc(t, 1.6), 6 + 8 * cyc(t, 0.8)]}


def idle_blocks(t):  # a sprinter in the blocks: low over its forepaws, haunches twitching, ready to go
    tw = span(t, 2.0, 2.6) + span(t, 3.4, 3.9)
    return {"body": [0.012, -0.045 + 0.003 * cyc(t, 1.2) - 0.006 * tw, -7 - 2 * tw, 0, 0, 0.006 * cyc(t, 2.4)],
            "spine": [-6 - 2 * tw, 3 * cyc(t, 2.4)], "neck": [-8, 5 * cyc(t, 4.8)], "head": [12, 4 * cyc(t, 4.8, 0.1)],
            "tail": [-6, 12 * cyc(t, 1.2) + 20 * tw * cyc(t, 0.3), 14]}


def idle_restless(t):  # cannot stand still: shifts its weight, paws once at the ground, lashes its tail
    paw = span(t, 2.6, 3.6)
    ph = TAU * (t % LOOP - 2.6) / 0.5
    sh = cyc(t, 2.4)
    return {"body": [0, 0.003 * cyc(t, 1.2), 1, 3 * sh, 2 * sh, 0.01 * sh], "spine": [1, 4 * cyc(t, 2.4, 0.2)],
            "neck": [2, -8 * sh], "head": [2 - 6 * paw, -6 * cyc(t, 2.4, 0.1)],
            "fl": [0, 0.035 * math.sin(ph) * paw, 0.03 * max(0.0, math.cos(ph)) * paw],
            "tail": [8, 26 * cyc(t, 1.2), 10 * cyc(t, 0.6)]}


# --- walks and runs -------------------------------------------------------------------------------------------------
def walk_stalk(t):  # the game's pace: a slinking four-beat walk, shoulder blades rolling, the head dead level
    # (a cheetah's legs are long and thin: a stride that sinks its hips folds them like a deckchair, so it steps short and
    # walks tall, its legs near straight)
    return gait(t, 0.78, {"hl": 0.0, "fl": 0.25, "hr": 0.5, "fr": 0.75}, 0.62, 0.062, 0.028,
                lambda c: {"body": [0, -0.004 + 0.003 * math.cos(2 * TAU * c + 0.5), -2, 2.5 * math.sin(TAU * c + 0.4),
                                    1.2 * math.sin(TAU * c + 0.4), 0.005 * math.sin(TAU * c + 0.4)],
                           "spine": [-1, 7 * math.sin(TAU * c + 1.2)], "neck": [-7, -4 * math.sin(TAU * c + 0.4)],
                           "head": [6 + math.cos(2 * TAU * c + 1.5), -3 * math.sin(TAU * c + 0.4)],
                           "tail": [-6, 16 * math.sin(TAU * c - 0.7), 10]})


def run_sprint(t):  # the sprint: hind legs together, forelegs together, the spine folding like a spring
    return gait(t, 0.5, {"hl": 0.0, "hr": 0.03, "fl": 0.5, "fr": 0.53}, 0.3, 0.14, 0.1,
                lambda c: {"body": [0, 0.04 + 0.03 * math.cos(TAU * c), 9 * math.sin(TAU * c)],
                           "spine": [14 * math.sin(TAU * c + 0.4)], "neck": [-9 * math.sin(TAU * c)],
                           "head": [8 * math.sin(TAU * c + 0.2)], "tail": [-4, 6 * math.sin(TAU * c), 16 * math.sin(TAU * c + 1.2)]})


def run_gallop(t):  # a loose rotary gallop
    return gait(t, 0.56, {"hl": 0.0, "hr": 0.1, "fl": 0.45, "fr": 0.55}, 0.36, 0.13, 0.09,
                lambda c: {"body": [0, 0.03 + 0.02 * math.cos(TAU * c), 6 * math.sin(TAU * c)],
                           "spine": [10 * math.sin(TAU * c + 0.6)], "neck": [-6 * math.sin(TAU * c)],
                           "head": [5 * math.sin(TAU * c + 0.3)], "tail": [4, 8 * math.sin(TAU * c), 10 * math.sin(TAU * c + 1)]})


# --- one-shots -----------------------------------------------------------------------------------------------------
ATTACKS = {
    "attack_dash": ("Dash strike", "A blink of a crouch, then it is already there: a flat dash, both forepaws raking down.", 0.95, [
        (0.0, {}),
        (0.16, {"body": [-0.03, -0.045, -5], "spine": [-9], "neck": [-6], "head": [10], "tail": [-8, 0, 12]}, "out"),
        (0.36, {"body": [0.12, 0.02, 4], "spine": [9], "carry": JUMP, "fl": [0, 0.09, 0.05], "fr": [0, 0.1, 0.06],
                "hl": [0, -0.06, 0.02], "hr": [0, -0.06, 0.02], "head": [-4], "tail": [10, 0, -14]}, "out"),
        (0.44, {"body": [0.17, -0.03, -9], "spine": [-7], "fl": [0, 0.2, 0], "fr": [0, 0.2, 0], "hl": [0, 0.1, 0], "hr": [0, 0.1, 0],
                "neck": [-10], "head": [-6], "tail": [34, 0, 12]}, "in"),
        (0.52, {"body": [0.165, -0.016, -5], "fl": [0, 0.2, 0], "fr": [0, 0.2, 0], "hl": [0, 0.1, 0], "hr": [0, 0.1, 0], "head": [0], "tail": [18, 14, 6]}, "out"),
        (0.78, {"body": [0.07, -0.006, -1], "fl": [0, 0.09, 0], "fr": [0, 0.09, 0], "hl": [0, 0.04, 0], "hr": [0, 0.04, 0], "tail": [8, -10, 4]}),
        (0.95, {})]),
    # (a cheetah's thin legs: the paw swipes of the sweep and the wind blades reach two thirds as far as first keyed, so the
    # shoulder is not dragged out of the body)
    "attack_sweep": ("Leg sweep", "Drops flat and whips a forepaw across at ankle height, its tail lashing the other way.", 0.95, [
        (0.0, {}),
        (0.18, {"body": [-0.01, -0.03, -6, 10], "spine": [-6, 6], "fr": [-0.05, 0.04, 0.04], "neck": [-6, 10], "head": [8, 12], "tail": [-4, -24]}, "out"),
        (0.44, {"body": [0.04, -0.035, -8, -14], "spine": [-6, -8], "fr": [0.08, 0.08, 0.012], "neck": [-8, -12], "head": [6, -22], "tail": [-4, 34]}, "in"),
        (0.52, {"body": [0.04, -0.03, -7, -17], "spine": [-5, -9], "fr": [0.085, 0.06, 0], "neck": [-8, -14], "head": [6, -26], "tail": [-2, 40]}, "out"),
        (0.76, {"body": [0.015, -0.012, -3, -6], "fr": [0.03, 0.03, 0], "head": [4, -8], "tail": [2, 12]}),
        (0.95, {})]),
    "attack_bite": ("Throat lunge", "Low, then up and in from underneath, jaws snapping shut at the top.", 0.95, [
        (0.0, {}),
        (0.18, {"body": [-0.02, -0.04, -5], "spine": [-5], "neck": [-10], "head": [6], "tail": [-6]}, "out"),
        (0.42, {"body": [0.1, -0.012, 6], "spine": [5], "neck": [8], "head": [18], "fl": [0, 0.08, 0], "fr": [0, 0.07, 0], "tail": [30, 0, 12]}, "in"),
        (0.50, {"body": [0.095, -0.004, 4], "neck": [2], "head": [4], "fl": [0, 0.08, 0], "fr": [0, 0.07, 0], "tail": [20, 12, 8]}, "out"),
        (0.76, {"body": [0.04, -0.004, 0], "fl": [0, 0.04, 0], "fr": [0, 0.035, 0], "head": [4]}),
        (0.95, {})]),
}

LAND = {"fl": [0, 0.12, 0], "fr": [0, 0.12, 0], "hl": [0, 0.06, 0], "hr": [0, 0.06, 0]}
TUCK = {"carry": JUMP, "fl": [0, 0, 0.07], "fr": [0, 0, 0.07], "hl": [0, 0, 0.06], "hr": [0, 0, 0.06]}
POWERS = {
    "power_blitz": ("Blitz", "Feints left, feints right, then goes through the middle faster than either.", 1.6, [
        (0.0, {}),
        (0.16, {"body": [-0.02, -0.04, -4], "spine": [-7], "head": [8], "tail": [-8]}, "out"),
        (0.36, {"body": [0.03, -0.03, -3, -12, -8, 0.07], "spine": [-4, -8], "fl": [0.07, 0.04, 0], "fr": [0.06, 0.03, 0], "head": [6, 14], "tail": [6, 30]}, "in"),
        (0.58, {"body": [0.04, -0.03, -3, 12, 8, -0.07], "spine": [-4, 8], "fl": [-0.06, 0.05, 0], "fr": [-0.07, 0.04, 0], "hl": [-0.03, 0.02, 0], "head": [6, -14], "tail": [6, -30]}, "in"),
        (0.74, {"body": [-0.02, -0.05, -6], "spine": [-10], "fl": [0, 0.03, 0], "fr": [0, 0.03, 0], "head": [10], "tail": [-10, 0, 14]}, "out"),
        (0.92, {"body": [0.19, -0.03, -8], "spine": [-6], "fl": [0, 0.22, 0], "fr": [0, 0.22, 0], "hl": [0, 0.12, 0], "hr": [0, 0.12, 0], "neck": [-10], "head": [-4], "tail": [36, 0, 12]}, "in"),
        (1.02, {"body": [0.185, -0.016, -4], "fl": [0, 0.22, 0], "fr": [0, 0.22, 0], "hl": [0, 0.12, 0], "hr": [0, 0.12, 0], "tail": [18, 16, 6]}, "out"),
        (1.34, {"body": [0.07, -0.006, -1], "fl": [0, 0.09, 0], "fr": [0, 0.09, 0], "hl": [0, 0.05, 0], "hr": [0, 0.05, 0], "tail": [8, -10]}),
        (1.6, {})]),
    "power_whirl": ("Whirl", "Springs up and spins a full turn in the air, its tail a whip, and lands with both forepaws.", 1.6, [
        (0.0, {}),
        (0.26, {"body": [0, -0.05, -3], "spine": [-7, 6], "head": [6, 10], "tail": [-8, -24]}, "out"),
        (0.46, {"root": [0, 0, 0, 0.14, 60], **TUCK, "tail": [10, 30, 20]}, "out"),
        (0.80, {"root": [0, 0, 0, 0.16, 300], **TUCK, "tail": [10, 34, 20]}, "linear"),
        (0.92, {"root": [0, 0, 0, 0, 360], "body": [0.05, -0.04, -9], "spine": [-7], "fl": [0, 0.09, 0], "fr": [0, 0.09, 0], "neck": [-10], "head": [-4], "tail": [34, 0, 12]}, "in"),
        (1.02, {"root": [0, 0, 0, 0, 360], "body": [0.045, -0.02, -5], "fl": [0, 0.09, 0], "fr": [0, 0.09, 0], "tail": [18, 14]}, "out"),
        (1.6, {"root": [0, 0, 0, 0, 360]})]),
    "power_pounce": ("Sky pounce", "Coils, goes up twice its own height, hangs, and comes down forepaws first.", 1.6, [
        (0.0, {}),
        (0.30, {"body": [-0.03, -0.06, -6], "spine": [-11], "neck": [-10], "head": [10], "tail": [-12]}, "out"),
        (0.62, {"body": [0.03, 0.2, 24], "spine": [12], "carry": JUMP, "fl": [0, -0.02, 0.08], "fr": [0, -0.02, 0.08],
                "hl": [0, -0.04, 0.02], "hr": [0, -0.04, 0.02], "neck": [10], "head": [6], "tail": [20, 0, -12]}, "out"),
        (0.78, {"body": [0.06, 0.2, 6], "spine": [0], "carry": JUMP, "fl": [0, 0.04, 0.05], "fr": [0, 0.04, 0.05],
                "hl": [0, -0.02, 0.04], "hr": [0, -0.02, 0.04], "neck": [-4], "head": [-6], "tail": [30, 0, 4]}),
        (0.92, {"body": [0.1, -0.04, -14], "spine": [-10], **LAND, "neck": [-14], "head": [-6], "tail": [38, 0, 12]}, "in"),
        (1.02, {"body": [0.095, -0.024, -9], **LAND, "neck": [-8], "tail": [22, 10]}, "out"),
        (1.34, {"body": [0.04, -0.008, -2], "fl": [0, 0.05, 0], "fr": [0, 0.05, 0], "hl": [0, 0.02, 0], "hr": [0, 0.02, 0]}),
        (1.6, {})]),
    # the Cheetah's own (its spell, Wind Blades: a crescent from the right paw at 0.5 s, the left at 0.7, a big one from
    # both at 0.86 that lands at 0.92)
    "power_blades": ("Wind blades", "A right swipe, a left swipe, then it rears and brings both forepaws down and through.", 1.6, [
        (0.0, {}),
        (0.30, {"body": [-0.02, 0.015, 10, 8], "carry": [1, 0, 0, 0], "fl": [0, 0.02, 0.02], "fr": [-0.045, 0.055, 0.1], "head": [-4, 12], "tail": [10, -18]}, "out"),
        (0.50, {"body": [0.02, 0.006, 7, -10], "carry": [1, 0, 0, 0], "fl": [0, 0.03, 0.01], "fr": [0.06, 0.085, 0.04], "head": [-6, -16], "tail": [10, 24]}, "in"),
        (0.58, {"body": [0, 0.015, 10, -8], "carry": [0, 1, 0, 0], "fr": [0, 0.03, 0.02], "fl": [0.045, 0.055, 0.1], "head": [-4, -12], "tail": [8, 10]}, "out"),
        (0.70, {"body": [0.02, 0.006, 7, 10], "carry": [0, 1, 0, 0], "fl": [-0.06, 0.085, 0.04], "fr": [0, 0.03, 0.01], "head": [-6, 16], "tail": [10, -24]}, "in"),
        (0.80, {"body": [-0.01, 0.035, 20], "spine": [8], "carry": [1, 1, 0, 0], "fl": [0.04, 0.02, 0.09], "fr": [-0.04, 0.02, 0.09], "neck": [8], "head": [8], "tail": [26]}, "out"),
        (0.89, {"body": [0.06, -0.03, -10], "spine": [-7], "fl": [-0.02, 0.12, 0], "fr": [0.02, 0.12, 0], "neck": [-10], "head": [-4], "tail": [36, 0, 10]}, "in"),
        (1.00, {"body": [0.055, -0.018, -6], "fl": [-0.02, 0.12, 0], "fr": [0.02, 0.12, 0], "neck": [-6], "tail": [20, 12]}, "out"),
        (1.32, {"body": [0.02, -0.004, -1], "fl": [0, 0.05, 0], "fr": [0, 0.05, 0]}),
        (1.6, {})]),
    # the Lightning Cheetah's own (Chain Lightning: lightning crackles at its tail's tip from 0.25 s; the bolt leaps at 0.9)
    "power_tailbolt": ("Tail bolt", "Drops its chest and arches its tail up over its back, the tip shaking; then cracks it forward like a whip.", 1.6, [
        (0.0, {}),
        (0.25, {"body": [0.01, -0.03, -8], "spine": [-6], "neck": [6], "head": [8], "tail": [56, 0, -20]}, "out"),
        (0.45, {"body": [0.01, -0.032, -8], "spine": [-6], "neck": [6], "head": [9], "tail": [62, 10, -24]}),
        (0.62, {"body": [0.012, -0.034, -9], "spine": [-7], "neck": [6], "head": [10], "tail": [64, -10, -26]}),
        (0.80, {"body": [0.0, -0.036, -9], "spine": [-7], "neck": [6], "head": [10], "tail": [58, 6, -30]}),
        (0.90, {"body": [0.04, -0.03, -10], "spine": [-4], "neck": [-4], "head": [0], "fl": [0, 0.03, 0], "fr": [0, 0.03, 0], "tail": [118, 0, -6]}, "in"),
        (1.00, {"body": [0.035, -0.024, -8], "spine": [-3], "fl": [0, 0.03, 0], "fr": [0, 0.03, 0], "tail": [86, 0, -14]}, "out"),
        (1.30, {"body": [0.012, -0.006, -2], "fl": [0, 0.01, 0], "fr": [0, 0.01, 0], "tail": [30, 8]}),
        (1.6, {})]),
    # the Thunder Cheetah's own (Thunderhead: a cloud boils up over its back from 0.15 s, drifts to the target from 0.5,
    # and the bolts fall from 0.86)
    "power_storm": ("Thunderhead", "Crouches as the cloud gathers, rises with its head thrown back to send it over, and drops its chest as the storm comes down.", 1.6, [
        (0.0, {}),
        (0.20, {"body": [0, -0.03, -3], "spine": [-5], "neck": [-4], "head": [10], "tail": [-8]}, "out"),
        (0.50, {"body": [-0.008, 0.012, 4], "spine": [4], "neck": [10], "head": [24], "tail": [30, 0, 20]}, "out"),
        (0.82, {"body": [0.006, 0.014, 3], "spine": [3], "neck": [7], "head": [16], "tail": [34, 10, 20]}),
        (0.92, {"body": [0.02, -0.03, -7], "spine": [-4], "neck": [-8], "head": [-2], "tail": [40, 0, 10]}, "in"),
        (1.02, {"body": [0.018, -0.018, -4], "neck": [-5], "head": [2], "tail": [22, 10]}, "out"),
        (1.32, {"body": [0.006, -0.004, -1], "head": [2]}),
        (1.6, {})]),
}

HITS = {
    "hit_skid": ("Skid", "Knocked back a pace, it digs its claws in and holds its ground.", 0.4, [
        (0.0, {}),
        (0.08, {"body": [-0.05, -0.012, 5], "spine": [4], "neck": [6], "head": [8], "fl": [0, -0.02, 0], "fr": [0, -0.025, 0], "tail": [16]}, "out"),
        (0.22, {"body": [-0.03, -0.022, -4], "spine": [-4], "fl": [0, -0.02, 0], "fr": [0, -0.025, 0], "head": [-2], "tail": [4, 10]}, "in"),
        (0.4, {})]),
    "hit_twist": ("Twist away", "Whips its whole body sideways from the blow and snaps back.", 0.4, [
        (0.0, {}),
        (0.08, {"body": [-0.02, 0.006, 2, -10, 10, 0.04], "spine": [0, -10], "neck": [0, -12], "head": [4, -10, 8], "tail": [6, 30]}, "out"),
        (0.22, {"body": [-0.008, -0.008, -1, 3, -3, 0.012], "spine": [0, 4], "head": [0, 6], "tail": [4, -16]}),
        (0.4, {})]),
}

FALLS = {
    "fall_tumble": ("Tumble", "Its legs go from under it mid-stride and it tumbles onto its side.", 1.2, [
        (0.0, {}),
        (0.20, {"body": [0.02, -0.02, -6, 0, -8], "spine": [-4], "head": [6, 0, -8]}, "out"),
        (0.75, {"root": [86, 0.08, 0, 0], "body": [0.03, 0, 0], "fl": [0, -0.02, 0.05], "fr": [0, -0.02, 0.06], "hl": [0, 0.02, 0.05], "hr": [0, 0.02, 0.06],
                "spine": [-6], "neck": [-6], "head": [-10], "tail": [-10, 24]}, "in"),
        (0.86, {"root": [80, 0.08, 0, 0], "body": [0.03, 0, 0], "fl": [0, -0.02, 0.06], "fr": [0, -0.02, 0.07], "hl": [0, 0.02, 0.06], "hr": [0, 0.02, 0.07],
                "neck": [-4], "head": [-6], "tail": [-6, 30]}, "out"),
        (1.2, {"root": [88, 0.08, 0, 0], "body": [0.03, 0, 0], "fl": [0, -0.03, 0.07], "fr": [0, -0.03, 0.08], "hl": [0, 0.03, 0.07], "hr": [0, 0.03, 0.08],
               "spine": [-4], "neck": [-8], "head": [-14], "tail": [-10, 26]}, "in")]),
    "fall_slump": ("Slump", "Its legs fold under it and it sinks onto its belly, its chin coming to rest on the ground.", 1.2, [
        (0.0, {}),
        (0.22, {"body": [0, -0.015, 4], "head": [8]}, "out"),
        (0.80, {"drop": [0.86], "body": [0, 0, -3], "spine": [-3], "neck": [-8], "head": [2], "tail": [-10, 10]}, "in"),
        (0.90, {"drop": [0.8], "body": [0, 0, -2], "neck": [-5], "head": [6]}, "out"),
        (1.2, {"drop": [0.88], "body": [0, 0, -3], "spine": [-3], "neck": [-9], "head": [4, 10, 10], "tail": [-12, 20]}, "in")]),
}

WINS = {
    "win_spin": ("Victory spin", "Hops and turns a full circle on the spot, landing with its chest up and its tail high.", 1.6, [
        (0.0, {}),
        (0.2, {"body": [0, -0.04, -2], "tail": [-8]}, "out"),
        (0.42, {"root": [0, 0, 0, 0.1, 90], "carry": JUMP, "fl": [0, 0, 0.04], "fr": [0, 0, 0.04], "hl": [0, 0, 0.03], "hr": [0, 0, 0.03], "tail": [20, 24, 10]}, "out"),
        (0.72, {"root": [0, 0, 0, 0.1, 290], "carry": JUMP, "fl": [0, 0, 0.04], "fr": [0, 0, 0.04], "hl": [0, 0, 0.03], "hr": [0, 0, 0.03], "tail": [20, 24, 10]}, "linear"),
        (0.9, {"root": [0, 0, 0, 0, 360], "body": [0, -0.03, 0]}, "in"),
        (1.6, {"root": [0, 0, 0, 0, 360], "body": [0, 0.008, 7], "spine": [5], "neck": [10], "head": [8], "tail": [30, 0, 25]}, "over")]),
    "win_prance": ("Prance", "Bounces twice on its forepaws, head tossing, too pleased with itself to keep still.", 1.6, [
        (0.0, {}),
        (0.16, {"body": [0, -0.02, -3], "head": [-4]}, "out"),
        (0.36, {"body": [0, 0.03, 12], "spine": [6], "carry": [1, 1, 0, 0], "fl": [0, 0.01, 0.05], "fr": [0, 0.02, 0.06], "neck": [8], "head": [12, 8], "tail": [28, 14, 12]}, "out"),
        (0.52, {"body": [0, -0.018, -4], "fl": [0, 0.01, 0], "fr": [0, 0.02, 0], "head": [-4], "tail": [10]}, "in"),
        (0.74, {"body": [0, 0.034, 13], "spine": [6], "carry": [1, 1, 0, 0], "fl": [0, 0.02, 0.06], "fr": [0, 0.01, 0.05], "neck": [8], "head": [12, -8], "tail": [28, -14, 12]}, "out"),
        (0.92, {"body": [0, -0.018, -4], "fl": [0, 0.02, 0], "fr": [0, 0.01, 0], "head": [-4], "tail": [10]}, "in"),
        (1.6, {"body": [0, 0.008, 6], "spine": [4], "fl": [0, 0.02, 0], "fr": [0, 0.01, 0], "neck": [10], "head": [8], "tail": [28, 0, 22]}, "over")]),
    "win_stretch": ("Lazy stretch", "A long cat stretch, forepaws far forward and chest to the ground, then it stands as if nothing happened.", 1.6, [
        (0.0, {}),
        (0.50, {"body": [0.02, -0.02, -11], "spine": [-10], "fl": [0, 0.12, 0], "fr": [0, 0.12, 0], "neck": [8], "head": [12], "tail": [40, 0, 20]}, "out"),
        (0.95, {"body": [0.024, -0.024, -12], "spine": [-11], "fl": [0, 0.12, 0], "fr": [0, 0.12, 0], "neck": [10], "head": [14], "tail": [40, 15, 20]}),
        (1.6, {"body": [0.01, 0.008, 5], "spine": [4], "fl": [0, 0.05, 0], "fr": [0, 0.05, 0], "neck": [10], "head": [8], "tail": [25, 0, 20]}, "out")]),
}

CLIPS = {
    "idle_scan": ("Lookout", "idle", "Upright and alert, its head snapping from one point to the next, its tail swishing.", LOOP, idle_scan, True),
    "idle_blocks": ("In the blocks", "idle", "Low over its forepaws like a sprinter, haunches twitching, ready to go.", LOOP, idle_blocks, True),
    "idle_restless": ("Restless", "idle", "Cannot stand still: shifts its weight, paws once at the ground, lashes its tail.", LOOP, idle_restless, True),
    "walk_stalk": ("Stalk", "run", "The game's pace: a slinking four-beat walk, shoulders rolling, the head dead level.", 0.78, walk_stalk, True),
    "run_sprint": ("Sprint", "run", "Hind legs together, forelegs together, the spine folding like a spring.", 0.5, run_sprint, True),
    "run_gallop": ("Gallop", "run", "A loose rotary gallop.", 0.56, run_gallop, True),
}
for kind, table in (("attack", ATTACKS), ("power", POWERS), ("hit", HITS), ("fall", FALLS), ("win", WINS)):
    for k, (name, desc, secs, keys) in table.items():
        CLIPS[k] = (name, kind, desc, secs, rp.keyed(keys), False)


# --- staged power attacks (STATION-277): performed over the battle on the Thunder Cheetah's power cards, keyed to their
# books (PowerFlipbooks.STAGES; the battle moves the cheetah along the path, these key only its body) ----------------
def _home(t0, end):  # a crouch, the hop back home and the landing from `t0`, then its rest pose at `end`
    return [
        (t0, {"body": [0, -0.04, -3], "spine": [-5], "fl": [0, 0.04, 0], "fr": [0, 0.04, 0], "neck": [-3], "head": [2], "tail": [10]}, "out"),
        (t0 + 0.10, {"body": [0, 0.012, 7], "spine": [5], "carry": JUMP, "fl": [0, 0.04, 0.05], "fr": [0, 0.04, 0.05],
                     "hl": [0, -0.03, 0.04], "hr": [0, -0.03, 0.04], "neck": [4], "head": [4], "tail": [20, 0, -8]}, "in"),
        (t0 + 0.38, {"body": [0, 0.012, 2], "carry": JUMP, "fl": [0, 0, 0.04], "fr": [0, 0, 0.04], "hl": [0, -0.01, 0.04],
                     "hr": [0, -0.01, 0.04], "tail": [16]}),
        (t0 + 0.48, {"body": [0, -0.035, -4], "spine": [-5], "neck": [-4], "head": [4], "tail": [8]}, "in"),
        (end, {}),
    ]


RAKE = 2.0
_rake = rp.keyed([  # a blink of a crouch; the dash is rake_dash; it comes up off it and rakes both forepaws down on the hit
    (0.0, {}),
    (0.14, {"body": [-0.03, -0.04, -5], "spine": [-8], "neck": [-6], "head": [10], "tail": [-10, 0, 12]}, "out"),
    (0.30, {"body": [-0.035, -0.045, -6], "spine": [-9], "neck": [-6], "head": [11], "tail": [-10, 14, 12]}),
    (0.66, {"body": [0.04, 0.03, 12], "spine": [8], "carry": [1, 1, 0, 0], "fl": [0, 0.05, 0.09], "fr": [0, 0.06, 0.1],
            "neck": [6], "head": [4], "tail": [20, 0, -10]}),
    (19 / 24, {"body": [0.09, -0.03, -9], "spine": [-7], **LAND, "neck": [-10], "head": [-6], "tail": [34, 0, 12]}, "in"),
    (0.90, {"body": [0.085, -0.016, -5], **LAND, "head": [0], "tail": [18, 14, 6]}, "out"),
    (1.14, {"body": [0.04, 0.0, 6], "spine": [4], "fl": [0, 0.06, 0], "fr": [0, 0.06, 0], "hl": [0, 0.03, 0], "hr": [0, 0.03, 0],
            "neck": [8], "head": [10], "tail": [26, -10, 14]}, "out"),
] + _home(1.26, RAKE))


def rake_dash(t):  # run_sprint at twice the pace: a burst, low and flat
    return gait(t, 0.24, {"hl": 0.0, "hr": 0.03, "fl": 0.5, "fr": 0.53}, 0.3, 0.12, 0.085,
                lambda c: {"body": [0.01, 0.03 + 0.02 * math.cos(TAU * c), -3 + 7 * math.sin(TAU * c)],
                           "spine": [12 * math.sin(TAU * c + 0.4)], "neck": [-6 - 7 * math.sin(TAU * c)],
                           "head": [4 + 6 * math.sin(TAU * c + 0.2)], "tail": [-4, 6 * math.sin(TAU * c), 14 * math.sin(TAU * c + 1.2)]})


def power_rake(t):
    if t < 0.3 or t >= 0.66:
        return _rake(t)
    pose = mix(_rake(0.3), rake_dash(t - 0.3), rp.ease((t - 0.3) / 0.06))
    return mix(pose, _rake(0.66), rp.ease((t - 0.58) / 0.08)) if t > 0.58 else pose


STORM = 6.0
STORM_A = [  # drops into the blocks as the cloud gathers, throws its head back and yowls as the lightning takes it, coils
    (0.0, {}),
    (0.30, {"body": [0.012, -0.045, -7], "spine": [-6], "neck": [-8], "head": [12], "tail": [-6, 0, 14]}, "out"),
    (0.70, {"body": [0.012, -0.05, -8], "spine": [-7, 3], "neck": [-8], "head": [13], "tail": [-6, 16, 14]}),
    (0.95, {"body": [-0.02, 0.012, 10], "spine": [6], "neck": [12], "head": [24], "tail": [30, 0, 14]}, "out"),
    (1.25, {"body": [-0.022, 0.014, 11], "spine": [7], "neck": [13], "head": [26], "tail": [32, 10, 14]}),
    (1.36, {"body": [-0.01, -0.042, -6], "spine": [-8], "neck": [-8], "head": [10], "tail": [-10, 0, 12]}, "in"),
    (1.45, {"body": [0.0, -0.045, -7], "spine": [-9], "neck": [-8], "head": [11], "tail": [-10, 0, 12]}),
]
STORM_C = [  # the crouch, the leap, down forepaws first; it holds low while the bolts fall, rises arched and yowls; home
    (2.86, {"body": [0, -0.05, 2], "spine": [-8], "neck": [-8], "head": [8], "hl": [0, -0.03, 0], "hr": [0, -0.03, 0], "tail": [14]}),
    (2.98, {"body": [0.03, 0.04, 16], "spine": [11], "carry": JUMP, "fl": [0, 0.04, 0.08], "fr": [0, 0.04, 0.08],
            "hl": [0, -0.08, 0.03], "hr": [0, -0.08, 0.03], "neck": [8], "head": [6], "tail": [20, 0, -12]}, "in"),
    (3.20, {"body": [0.04, 0.03, -6], "spine": [2], "carry": JUMP, "fl": [0, 0.1, 0.05], "fr": [0, 0.1, 0.05],
            "hl": [0, -0.04, 0.06], "hr": [0, -0.04, 0.06], "neck": [-8], "head": [-10], "tail": [30, 0, 6]}),
    (82 / 24, {"body": [0.09, -0.03, -10], "spine": [-7], **LAND, "neck": [-14], "head": [-6], "tail": [38, 0, 12]}, "in"),
    (3.56, {"body": [0.085, -0.024, -8], "spine": [-5], **LAND, "neck": [-10], "head": [-2], "tail": [26, 12, 10]}, "out"),
    (4.10, {"body": [0.08, -0.022, -7], "spine": [-5], **LAND, "neck": [-9], "head": [0], "tail": [22, -12, 10]}),
    (4.55, {"body": [0.03, 0.01, 9], "spine": [6], "fl": [0, 0.08, 0], "fr": [0, 0.08, 0], "hl": [0, 0.05, 0], "hr": [0, 0.05, 0],
            "neck": [12], "head": [24], "tail": [30, 0, 14]}, "out"),
    (4.95, {"body": [0.02, 0, 4], "spine": [3], "fl": [0, 0.06, 0], "fr": [0, 0.06, 0], "hl": [0, 0.03, 0], "hr": [0, 0.03, 0],
            "neck": [8], "head": [10], "tail": [22, 0, 12]}),
] + _home(5.06, STORM)
_storm_a, _storm_c = rp.keyed(STORM_A), rp.keyed(STORM_C)


def storm_sprint(t):  # run_sprint, quicker: hind legs together, forelegs together, the spine folding like a spring
    return gait(t, 0.32, {"hl": 0.0, "hr": 0.03, "fl": 0.5, "fr": 0.53}, 0.3, 0.14, 0.1,
                lambda c: {"body": [0.01, 0.03 + 0.025 * math.cos(TAU * c), -2 + 8 * math.sin(TAU * c)],
                           "spine": [13 * math.sin(TAU * c + 0.4)], "neck": [-4 - 8 * math.sin(TAU * c)],
                           "head": [3 + 7 * math.sin(TAU * c + 0.2)], "tail": [-4, 6 * math.sin(TAU * c), 16 * math.sin(TAU * c + 1.2)]})


def power_stormbreak(t):
    if t < 1.45:
        pose = _storm_a(t)
    elif t < 2.86:
        pose = mix(_storm_a(1.45), storm_sprint(t - 1.45), rp.ease((t - 1.45) / 0.12))
        if t > 2.72:
            pose = mix(pose, _storm_c(2.86), rp.ease((t - 2.72) / 0.14))
    else:
        pose = _storm_c(t)
    return shake(pose, 5 * (span(t, 0.9, 1.3, STORM) + span(t, 4.4, 4.9, STORM)) * math.sin(TAU * 6 * t))  # the yowls


CLIPS["power_rake"] = ("Thunder rake", "power", "A blink of a crouch, a flat burst of a dash, and it comes up off it and "
                       "rakes both forepaws down through the foe; stands over it, and hops back home.", RAKE, power_rake, False)
CLIPS["power_stormbreak"] = ("Stormbreak", "power", "Drops into the blocks as the storm gathers, yowls as the lightning takes "
                             "it, sprints, leaps and comes down forepaws first; holds low while the bolts fall, yowls, and "
                             "hops back home.", STORM, power_stormbreak, False)


# --- the other cheetahs' staged power attacks (STATION-279), keyed to the same books ---------------------------------
def _rush(a, c, t, root=None):  # a ★★★ on CRASH's path: the keyed opening to 1.45 s, the sprint, the keyed finish from 2.86
    if t < 1.45:
        return a(t)
    if t >= 2.86:
        return c(t)
    run = storm_sprint(t - 1.45)
    if root:
        run["root"] = root
    pose = mix(a(1.45), run, rp.ease((t - 1.45) / 0.12))
    return mix(pose, c(2.86), rp.ease((t - 2.72) / 0.14)) if t > 2.72 else pose


def _turned(keys, root):  # the same keys on a body that has already spun round (a turn kept is a turn not unwound)
    return [(k[0], {**k[1], "root": root}, *k[2:]) for k in keys]


CROUCH, LEAP, DIVE = STORM_C[0], STORM_C[1], STORM_C[2]  # CRASH's leap, as seen in Studio on the Thunder Cheetah
STAND = {"fl": [0, 0.06, 0], "fr": [0, 0.06, 0], "hl": [0, 0.03, 0], "hr": [0, 0.03, 0]}

# the Cheetah's
SKYPOUNCE = 2.0
power_skypounce = rp.keyed([  # coils; the battle throws it on an arc: up stretched, tucked, and down forepaws first
    (0.0, {}),
    (0.26, {"body": [-0.03, -0.042, -5], "spine": [-9], "neck": [-10], "head": [10], "tail": [-12]}, "out"),
    (0.40, {"body": [-0.033, -0.045, -5.5], "spine": [-9.5], "neck": [-10], "head": [11], "tail": [-12, 10]}),
    (0.52, {**LEAP[1], "body": [0.03, 0.03, 20]}, "out"),
    (0.68, {**DIVE[1], "body": [0.04, 0.02, -8]}),
    (19 / 24, {"body": [0.09, -0.03, -11], "spine": [-8], **LAND, "neck": [-14], "head": [-6], "tail": [38, 0, 12]}, "in"),
    (0.90, {"body": [0.085, -0.02, -7], **LAND, "neck": [-8], "tail": [22, 10]}, "out"),
    (1.14, {"body": [0.04, 0.0, 5], "spine": [4], **STAND, "neck": [8], "head": [10], "tail": [26, -10, 14]}, "out"),
] + _home(1.26, SKYPOUNCE))

GALE = 6.0
GALE_A = [  # a long bow of a stretch, haunches up; then down into the blocks, its haunches swaying as the wind gathers
    (0.0, {}),
    (0.40, {"body": [-0.02, -0.018, -9], "spine": [-8], "neck": [8], "head": [12], "tail": [40, 0, 20]}, "out"),
    (0.70, {"body": [-0.024, -0.02, -10], "spine": [-9], "neck": [10], "head": [14], "tail": [40, 15, 20]}),
    (0.95, {"body": [0.012, -0.036, -6], "spine": [-6], "neck": [-8], "head": [12], "tail": [-6, 0, 14]}, "out"),
    (1.12, {"body": [0.012, -0.04, -7, 0, 0, 0.012], "spine": [-7, 4], "neck": [-8], "head": [13], "tail": [-6, 18, 14]}),
    (1.28, {"body": [0.012, -0.04, -7, 0, 0, -0.012], "spine": [-7, -4], "neck": [-8], "head": [13], "tail": [-6, -18, 14]}),
    (1.45, {"body": [0.0, -0.04, -7], "spine": [-9], "neck": [-8], "head": [11], "tail": [-10, 0, 12]}),
]
GALE_C = [  # the leap; down with its forepaws crossed; low while the wind turns; one prance; home
    (2.86, {**CROUCH[1], "body": [0, -0.04, 2]}), LEAP, DIVE,  # (its legs are the shortest: it crouches less)
    (82 / 24, {"body": [0.09, -0.03, -10], "spine": [-7], "fl": [-0.025, 0.12, 0], "fr": [0.025, 0.12, 0],
               "hl": [0, 0.06, 0], "hr": [0, 0.06, 0], "neck": [-14], "head": [-6], "tail": [38, 0, 12]}, "in"),
    (3.56, {"body": [0.085, -0.024, -8], "spine": [-5], **LAND, "neck": [-10], "head": [-2], "tail": [26, 12, 10]}, "out"),
    (4.05, {"body": [0.08, -0.022, -7], "spine": [-5], **LAND, "neck": [-9], "head": [0], "tail": [22, -12, 10]}),
    (4.28, {"body": [0.07, -0.016, -3], **LAND, "head": [-4], "tail": [10]}, "out"),
    (4.48, {"body": [0.07, 0.03, 12], "spine": [6], "carry": [1, 1, 0, 0], "fl": [0, 0.13, 0.05], "fr": [0, 0.14, 0.06],
            "hl": [0, 0.06, 0], "hr": [0, 0.06, 0], "neck": [8], "head": [12, 8], "tail": [28, 14, 12]}, "out"),
    (4.66, {"body": [0.07, -0.018, -4], **LAND, "head": [-4], "tail": [10]}, "in"),
    (4.95, {"body": [0.02, 0, 4], "spine": [3], **STAND, "neck": [8], "head": [10], "tail": [22, 0, 12]}),
] + _home(5.06, GALE)
_gale_a, _gale_c = rp.keyed(GALE_A), rp.keyed(GALE_C)


def power_galerush(t):
    return _rush(_gale_a, _gale_c, t)


# the Lightning Cheetah's
ZIGZAG = 2.0
_zigzag = rp.keyed([  # a blink of a crouch; the dash is a zigzag; low under its guard, then up and in, jaws snapping
    (0.0, {}),
    (0.14, {"body": [-0.03, -0.04, -5], "spine": [-8], "neck": [-6], "head": [10], "tail": [-10, 0, 12]}, "out"),
    (0.30, {"body": [-0.035, -0.045, -6], "spine": [-9], "neck": [-6], "head": [11], "tail": [-10, 14, 12]}),
    (0.68, {"body": [0.04, -0.04, -6], "spine": [-5], "fl": [0, 0.08, 0], "fr": [0, 0.07, 0], "neck": [-10], "head": [6], "tail": [10]}),
    (19 / 24, {"body": [0.1, -0.012, 6], "spine": [5], "fl": [0, 0.12, 0], "fr": [0, 0.11, 0], "hl": [0, 0.06, 0],
               "hr": [0, 0.06, 0], "neck": [8], "head": [18], "tail": [30, 0, 12]}, "in"),
    (0.90, {"body": [0.095, -0.004, 4], "fl": [0, 0.12, 0], "fr": [0, 0.11, 0], "hl": [0, 0.06, 0], "hr": [0, 0.06, 0],
            "neck": [2], "head": [4], "tail": [20, 12, 8]}, "out"),
    (1.14, {"body": [0.04, 0.0, 6], "spine": [4], **STAND, "neck": [8], "head": [10], "tail": [26, -10, 14]}, "out"),
] + _home(1.26, ZIGZAG))


def _lean(pose, s):  # a running pose thrown into a feint to one side (s from -1 to 1: power_blitz's feints)
    b = (list(pose.get("body", [])) + [0.0] * 6)[:6]
    b[3] -= 12 * s
    b[4] -= 8 * s
    b[5] += 0.07 * s
    sp = (list(pose.get("spine", [])) + [0.0, 0.0])[:2]
    sp[1] -= 8 * s
    return {**pose, "body": b, "spine": sp}


def power_zigzag(t):
    if t < 0.3 or t >= 0.68:
        return _zigzag(t)
    s = math.sin(TAU * (t - 0.3) / 0.25)  # left, right, and through the middle
    pose = mix(_zigzag(0.3), _lean(rake_dash(t - 0.3), s), rp.ease((t - 0.3) / 0.06))
    return mix(pose, _zigzag(0.68), rp.ease((t - 0.60) / 0.08)) if t > 0.60 else pose


LIGHT = 6.0
LIGHT_A = [  # its tail arched over its back, the tip shaking; it cracks it down on itself and is charged; into the blocks
    (0.0, {}),
    (0.25, {"body": [0.01, -0.03, -8], "spine": [-6], "neck": [6], "head": [8], "tail": [56, 0, -20]}, "out"),
    (0.50, {"body": [0.01, -0.032, -8], "spine": [-6], "neck": [6], "head": [9], "tail": [62, 10, -24]}),
    (0.72, {"body": [0.012, -0.034, -9], "spine": [-7], "neck": [6], "head": [10], "tail": [64, -10, -26]}),
    (0.92, {"body": [0.0, -0.036, -9], "spine": [-7], "neck": [6], "head": [10], "tail": [58, 6, -30]}),
    (1.02, {"body": [0.0, -0.02, -2], "spine": [-2], "neck": [8], "head": [14], "tail": [110, 0, -6]}, "in"),
    (1.22, {"body": [0.0, -0.01, 2], "spine": [2], "neck": [8], "head": [12], "tail": [70, 0, -14]}, "out"),
    (1.36, {"body": [-0.01, -0.042, -6], "spine": [-8], "neck": [-8], "head": [10], "tail": [-10, 0, 12]}, "in"),
    (1.45, {"body": [0.0, -0.045, -7], "spine": [-9], "neck": [-8], "head": [11], "tail": [-10, 0, 12]}),
]
LIGHT_C = [  # the leap, its tail arching; it lands and cracks its tail forward over its head; holds; shakes the static off
    CROUCH, LEAP,
    (3.20, {**DIVE[1], "tail": [64, 0, -26]}),
    (82 / 24, {"body": [0.09, -0.03, -10], "spine": [-6], **LAND, "neck": [-8], "head": [-2], "tail": [118, 0, -6]}, "in"),
    (3.56, {"body": [0.085, -0.024, -8], "spine": [-4], **LAND, "neck": [-6], "head": [2], "tail": [86, 0, -14]}, "out"),
    (4.10, {"body": [0.08, -0.022, -7], "spine": [-4], **LAND, "neck": [-5], "head": [4], "tail": [70, 10, -18]}),
    (4.45, {"body": [0.04, 0.0, 3], "spine": [2], "fl": [0, 0.08, 0], "fr": [0, 0.08, 0], "hl": [0, 0.05, 0], "hr": [0, 0.05, 0],
            "neck": [6], "head": [8], "tail": [30, 0, 10]}, "out"),
    (4.95, {"body": [0.02, 0, 4], "spine": [3], **STAND, "neck": [8], "head": [10], "tail": [22, 0, 12]}),
] + _home(5.06, LIGHT)
_light_a, _light_c = rp.keyed(LIGHT_A), rp.keyed(LIGHT_C)


def power_lightspeed(t):
    pose = _rush(_light_a, _light_c, t)
    if 1.6 < t < 2.7:  # the sprint is a bolt's path: it jinks from side to side
        pose = _lean(pose, 0.6 * math.sin(TAU * (t - 1.6) / 0.44))
    return shake(pose, 5 * span(t, 4.4, 4.9, LIGHT) * math.sin(TAU * 6 * t))  # shaking the static off


# the Hurricane Cheetah's
TWISTER = 2.0
_twister = rp.keyed([  # stands tall, its tail straight up stirring the air; winds it back and cracks it forward like a whip
    (0.0, {}),
    (0.20, {"body": [-0.01, 0.008, 5], "spine": [4], "neck": [8], "head": [14], "tail": [70, 0, 10]}, "out"),
    (0.44, {"body": [-0.015, 0.01, 6], "spine": [5], "neck": [9], "head": [16], "tail": [78, 0, 14]}),
    (0.52, {"body": [-0.02, -0.02, 2], "spine": [-3], "neck": [2], "head": [8], "tail": [50, 0, -24]}, "out"),
    (0.60, {"body": [0.04, -0.03, -10], "spine": [-4], "neck": [-4], "head": [0], "fl": [0, 0.03, 0], "fr": [0, 0.03, 0],
            "tail": [118, 0, -6]}, "in"),  # (the twister takes until the book's hit, 19/24 s, to get there)
    (0.90, {"body": [0.035, -0.024, -8], "spine": [-3], "fl": [0, 0.03, 0], "fr": [0, 0.03, 0], "tail": [86, 0, -14]}, "out"),
    (1.25, {"body": [0.012, -0.006, -2], "fl": [0, 0.01, 0], "fr": [0, 0.01, 0], "tail": [30, 8]}),
    (1.60, {"body": [0, 0.006, 4], "spine": [3], "neck": [8], "head": [8], "tail": [26, -10, 16]}, "out"),
    (2.0, {}),
])


def power_twister(t):
    pose = _twister(t)
    w = span(t, 0.16, 0.5, TWISTER)
    if w > 0:  # the tail goes round and round
        tail = (list(pose.get("tail", [])) + [0.0] * 3)[:3]
        pose["tail"] = [tail[0] + 8 * w * math.cos(TAU * 5 * t), tail[1] + 28 * w * math.sin(TAU * 5 * t), tail[2]]
    return pose


LANDFALL = 6.0
TURN1, TURN2 = [0, 0, 0, 0, 360], [0, 0, 0, 0, 720]
LANDFALL_A = [  # its whirl, to raise the wind; stands in the eye of it, head up; into the blocks
    (0.0, {}),
    (0.24, {"body": [0, -0.05, -3], "spine": [-7, 6], "head": [6, 10], "tail": [-8, -24]}, "out"),
    (0.42, {"root": [0, 0, 0, 0.14, 60], **TUCK, "tail": [10, 30, 20]}, "out"),
    (0.76, {"root": [0, 0, 0, 0.16, 300], **TUCK, "tail": [10, 34, 20]}, "linear"),
    (0.90, {"root": TURN1, "body": [0, -0.04, -6], "spine": [-6], "neck": [-6], "head": [4], "tail": [30, 0, 12]}, "in"),
] + _turned([
    (1.15, {"body": [0, 0.008, 5], "spine": [4], "neck": [10], "head": [14], "tail": [34, 12, 20]}, "out"),
    (1.36, {"body": [-0.01, -0.042, -6], "spine": [-8], "neck": [-8], "head": [10], "tail": [-10, 0, 12]}, "in"),
    (1.45, {"body": [0.0, -0.045, -7], "spine": [-9], "neck": [-8], "head": [11], "tail": [-10, 0, 12]}),
], TURN1)
LANDFALL_C = _turned([CROUCH], TURN1) + [  # the leap is a second whirl; lands; stands in the wind, tail high; home
    (2.98, {"root": [0, 0, 0, 0, 385], **TUCK, "body": [0.02, 0.03, 8], "tail": [10, 30, 20]}, "in"),
    (3.30, {"root": [0, 0, 0, 0, 690], **TUCK, "body": [0.03, 0.03, 0], "tail": [10, 34, 20]}, "linear"),
] + _turned([
    (82 / 24, {"body": [0.09, -0.03, -10], "spine": [-7], **LAND, "neck": [-14], "head": [-6], "tail": [38, 0, 12]}, "in"),
    (3.56, {"body": [0.085, -0.024, -8], "spine": [-5], **LAND, "neck": [-10], "head": [-2], "tail": [26, 14, 10]}, "out"),
    (4.10, {"body": [0.08, -0.022, -7], "spine": [-5], **LAND, "neck": [-9], "head": [0], "tail": [24, -16, 10]}),
    (4.55, {"body": [0.03, 0.008, 7], "spine": [5], "fl": [0, 0.08, 0], "fr": [0, 0.08, 0], "hl": [0, 0.05, 0], "hr": [0, 0.05, 0],
            "neck": [10], "head": [8], "tail": [30, 0, 25]}, "out"),
    (4.95, {"body": [0.02, 0, 4], "spine": [3], **STAND, "neck": [8], "head": [10], "tail": [22, 0, 12]}),
] + _home(5.06, LANDFALL), TURN2)
_landfall_a, _landfall_c = rp.keyed(LANDFALL_A), rp.keyed(LANDFALL_C)


def power_landfall(t):
    return _rush(_landfall_a, _landfall_c, t, TURN1)


CLIPS["power_skypounce"] = ("Sky pounce", "power", "Coils, goes up on a high arc, and comes down on the foe forepaws first; "
                            "stands over it, and hops back home.", SKYPOUNCE, power_skypounce, False)
CLIPS["power_galerush"] = ("Gale rush", "power", "A long bow of a stretch, down into the blocks, a sprint and a leap; lands "
                           "with its forepaws crossed, holds low in the wind, prances once, and hops back home.", GALE,
                           power_galerush, False)
CLIPS["power_zigzag"] = ("Zigzag bolt", "power", "A blink of a crouch and a dash that jinks left and right; low under the "
                         "foe's guard, then up and in with its jaws; hops back home.", ZIGZAG, power_zigzag, False)
CLIPS["power_lightspeed"] = ("Lightspeed", "power", "Arches its tail over its back and cracks it down on itself; sprints "
                             "jinking like a bolt, leaps, and cracks its tail forward as it lands; shakes the static off, and "
                             "hops back home.", LIGHT, power_lightspeed, False)
CLIPS["power_twister"] = ("Twister tail", "power", "Stands tall with its tail straight up, stirring the air round and round; "
                          "winds it back and cracks it forward like a whip, and watches the twister go.", TWISTER,
                          power_twister, False)
CLIPS["power_landfall"] = ("Landfall", "power", "Its whirl raises the wind; it stands in the eye of it, sprints, and leaps in "
                           "a second whirl; lands, stands in the wind with its tail high, and hops back home.", LANDFALL,
                           power_landfall, False)
