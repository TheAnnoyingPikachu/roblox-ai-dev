"""The lions' own clips: weight, pride and a cat's spine. Lengths and blow times are the game's (idle loop 4.8 s,
attack 0.95 s with the blow at 0.44, power 1.6 s with the blow at 0.92, hit 0.4 s, fall 1.2 s, win 1.6 s).
Each one-shot is keyed in four beats: anticipation (eases out into a held wind-up), commit (eases in, so the blow
lands at full speed), impact (a short overshoot past the pose), follow-through (settles; the tail is on a spring)."""
import math, os, sys
sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
import rigpose as rp
from clipsets.quad import cyc, gait, span, TAU

SPRING = (2.2, 0.26)  # a long tail with a tuft: slow to follow, swings well past
LOOP = 4.8
JUMP = [1, 1, 1, 1]


# --- idles ----------------------------------------------------------------------------------------------------------
def idle_survey(t):  # the king's watch: head high, a slow look from side to side, the tail's tuft flicking
    look = cyc(t, 4.8)
    flick = max(0.0, cyc(t, 1.6)) ** 6
    return {"body": [0, 0.004 * cyc(t, 2.4), 3], "spine": [2 + 1.5 * cyc(t, 2.4)], "neck": [8, 16 * look],
            "head": [4 + 2 * cyc(t, 2.4, 0.2), 12 * cyc(t, 4.8, -0.08)], "tail": [4, 12 * cyc(t, 2.4), 6 + 30 * flick]}


def idle_prowl(t):  # low and coiled, its weight rolling from one shoulder to the other
    sh = cyc(t, 2.4)
    return {"body": [0.008, -0.012 + 0.004 * cyc(t, 1.2), -1, 2 * sh, 3 * sh, 0.012 * sh], "spine": [-3, 4 * cyc(t, 2.4, 0.15)],
            "neck": [-10, 8 * cyc(t, 4.8)], "head": [8, 6 * cyc(t, 4.8, 0.1)], "tail": [-8, 16 * cyc(t, 2.4, 0.3), 10]}


def idle_roar(t):  # stands easy; once a loop it throws its head back and roars, then shakes out its mane
    r = span(t, 1.5, 3.1)
    shake = span(t, 3.2, 4.0) * math.sin(TAU * t / 0.24)
    return {"body": [-0.012 * r, 0.004 * cyc(t, 2.4) + 0.008 * r, 8 * r], "spine": [1.5 * cyc(t, 2.4) + 6 * r],
            "neck": [3 + 17 * r, 4 * cyc(t, 4.8) + 6 * shake], "head": [2 + 30 * r, 6 * cyc(t, 4.8, 0.1) + 14 * shake, 12 * shake],
            "tail": [6 + 20 * r, 12 * cyc(t, 2.4), 8 + 10 * r]}


# --- walks and runs -------------------------------------------------------------------------------------------------
def walk_prowl(t):  # the game's pace: a cat's four-beat walk, low, the spine snaking and the head held level
    return gait(t, 0.85, {"hl": 0.0, "fl": 0.25, "hr": 0.5, "fr": 0.75}, 0.6, 0.095, 0.04,
                lambda c: {"body": [0, -0.012 + 0.004 * math.cos(2 * TAU * c + 0.5), -1, 2 * math.sin(TAU * c + 0.4),
                                    1.5 * math.sin(TAU * c + 0.4), 0.006 * math.sin(TAU * c + 0.4)],
                           "spine": [0, 5 * math.sin(TAU * c + 1.2)], "neck": [-5, -3 * math.sin(TAU * c + 0.4)],
                           "head": [3 + 1.5 * math.cos(2 * TAU * c + 1.5), -2 * math.sin(TAU * c + 0.4)],
                           "tail": [-4, 14 * math.sin(TAU * c - 0.6), 8]})


def run_gallop(t):  # a heavy rotary gallop: the spine folds and opens
    return gait(t, 0.62, {"hl": 0.0, "hr": 0.1, "fl": 0.45, "fr": 0.55}, 0.38, 0.12, 0.08,
                lambda c: {"body": [0, 0.026 + 0.018 * math.cos(TAU * c), 5 * math.sin(TAU * c)],
                           "spine": [9 * math.sin(TAU * c + 0.6)], "neck": [-5 * math.sin(TAU * c)],
                           "head": [4 * math.sin(TAU * c + 0.3)], "tail": [4, 8 * math.sin(TAU * c), 10 * math.sin(TAU * c + 1)]})


def run_lope(t):  # an easy three-beat lope, shoulders rolling
    return gait(t, 0.7, {"hl": 0.0, "hr": 0.28, "fl": 0.32, "fr": 0.6}, 0.45, 0.1, 0.06,
                lambda c: {"body": [0, 0.016 + 0.012 * math.cos(TAU * c + 0.4), 4 * math.sin(TAU * c)],
                           "spine": [5 * math.sin(TAU * c + 0.5), 2 * math.sin(TAU * c)], "neck": [-3 - 3 * math.sin(TAU * c)],
                           "head": [2 + 3 * math.sin(TAU * c + 0.3)], "tail": [2, 10 * math.sin(TAU * c), 8]})


# --- one-shots -----------------------------------------------------------------------------------------------------
FWD = {"fl": [0, 0.15, 0], "fr": [0, 0.15, 0], "hl": [0, 0.06, 0], "hr": [0, 0.06, 0]}  # all four after a leap forward
ATTACKS = {
    "attack_pounce": ("Pounce", "Sinks low and back, springs with all four paws off the ground, and slams both forepaws down.", 0.95, [
        (0.0, {}),
        (0.22, {"body": [-0.035, -0.055, -6], "spine": [-8], "neck": [-8], "head": [8], "tail": [-10, 0, 10]}, "out"),
        (0.36, {"body": [0.07, 0.07, 10], "spine": [8], "carry": JUMP, "fl": [0, 0.07, 0.04], "fr": [0, 0.07, 0.04],
                "hl": [0, -0.05, 0.03], "hr": [0, -0.05, 0.03], "head": [-4], "tail": [22, 0, -10]}, "out"),
        (0.44, {"body": [0.12, -0.035, -11], "spine": [-6], **FWD, "neck": [-10], "head": [-8], "tail": [32, 0, 10]}, "in"),
        (0.52, {"body": [0.115, -0.02, -7], **FWD, "neck": [-6], "head": [-2], "tail": [20, 10, 6]}, "out"),
        (0.72, {"body": [0.06, -0.008, -2], "fl": [0, 0.08, 0], "fr": [0, 0.08, 0], "hl": [0, 0.03, 0], "hr": [0, 0.03, 0], "tail": [10, 8, 4]}),
        (0.95, {})]),
    "attack_swipe": ("Claw swipe", "Rears a little and rakes its right forepaw across, its head and tail whipping after it.", 0.95, [
        (0.0, {}),
        (0.22, {"body": [-0.025, 0.02, 14, 8], "carry": [1, 0, 0, 0], "fl": [0, 0.02, 0.02], "fr": [-0.07, 0.08, 0.14],
                "neck": [4, 10], "head": [-4, 14], "tail": [42, -18]}, "out"),
        (0.44, {"body": [0.03, 0.005, 8, -12], "carry": [1, 0, 0, 0], "fl": [0, 0.03, 0.01], "fr": [0.11, 0.13, 0.04],
                "neck": [-4, -12], "head": [-8, -20], "tail": [42, 28]}, "in"),
        (0.52, {"body": [0.03, 0, 5, -15], "fl": [0, 0.03, 0], "fr": [0.12, 0.09, 0], "head": [-6, -24], "tail": [34, 34]}, "out"),
        (0.72, {"body": [0.012, 0, 2, -5], "fl": [0, 0.015, 0], "fr": [0.05, 0.04, 0], "head": [-3, -8], "tail": [12, 10]}),
        (0.95, {})]),
    "attack_bite": ("Lunge and shake", "Drops its head and lunges low, snaps its jaws up, and shakes what it caught.", 0.95, [
        (0.0, {}),
        (0.20, {"body": [-0.025, -0.02, -3], "neck": [-4], "head": [10], "tail": [-6]}, "out"),
        (0.42, {"body": [0.085, -0.03, -7], "spine": [-4], "neck": [-14], "head": [-6], "fl": [0, 0.06, 0], "tail": [36, 0, 10]}, "in"),
        (0.50, {"body": [0.08, -0.018, -3], "neck": [6], "head": [20], "fl": [0, 0.06, 0], "tail": [30, 10, 10]}, "out"),
        (0.60, {"body": [0.07, -0.016, -3], "neck": [2, 8], "head": [12, 12, 8], "fl": [0, 0.06, 0]}),
        (0.69, {"body": [0.06, -0.014, -2], "neck": [2, -8], "head": [12, -12, -8], "fl": [0, 0.05, 0]}),
        (0.95, {})]),
}

PAWS = {"fl": [0, 0.1, 0], "fr": [0, 0.1, 0]}
POWERS = {
    "power_roar": ("King's roar", "Draws a great breath with its chest up, then throws the roar forward with its whole body and holds it.", 1.6, [
        (0.0, {}),
        (0.25, {"body": [-0.02, -0.03, -4], "neck": [-8], "head": [6], "tail": [-8]}, "out"),
        (0.70, {"body": [-0.05, 0.012, 9], "spine": [6], "neck": [12], "head": [16], "tail": [24, 0, 10]}, "out"),
        (0.84, {"body": [-0.055, 0.014, 10], "spine": [7], "neck": [14], "head": [20], "tail": [26, 0, 10]}),
        (0.92, {"body": [0.05, -0.028, -6], "spine": [-4], "neck": [-4], "head": [10], "fl": [0, 0.04, 0], "fr": [0, 0.03, 0], "tail": [40, 0, -8]}, "in"),
        (1.00, {"body": [0.045, -0.02, -4], "neck": [-2], "head": [14], "fl": [0, 0.04, 0], "fr": [0, 0.03, 0], "tail": [30, 8]}, "out"),
        (1.25, {"body": [0.04, -0.018, -4], "neck": [-2, 5], "head": [13, 6, 4], "fl": [0, 0.04, 0], "fr": [0, 0.03, 0], "tail": [26, -8]}),
        (1.6, {})]),
    "power_leap": ("Pride's fall", "Coils, wriggling its haunches, leaps high with its forelegs raised and crashes both forepaws into the ground.", 1.6, [
        (0.0, {}),
        (0.30, {"body": [-0.03, -0.06, -6], "spine": [-10], "neck": [-10], "head": [8], "tail": [-12]}, "out"),
        (0.52, {"body": [-0.035, -0.065, -7, 0, 0, 0.008], "spine": [-10, 3], "neck": [-10], "head": [9], "tail": [-12, 16]}),
        (0.76, {"body": [0.04, 0.16, 22], "spine": [12], "carry": JUMP, "fl": [0, -0.02, 0.08], "fr": [0, -0.02, 0.08],
                "hl": [0, -0.04, 0.02], "hr": [0, -0.04, 0.02], "neck": [10], "head": [8], "tail": [25, 0, -10]}, "out"),
        (0.92, {"body": [0.09, -0.04, -14], "spine": [-10], "fl": [0, 0.11, 0], "fr": [0, 0.11, 0], "hl": [0, 0.05, 0], "hr": [0, 0.05, 0],
                "neck": [-14], "head": [-6], "tail": [36, 0, 12]}, "in"),
        (1.02, {"body": [0.085, -0.025, -9], "fl": [0, 0.11, 0], "fr": [0, 0.11, 0], "hl": [0, 0.05, 0], "hr": [0, 0.05, 0], "neck": [-8], "tail": [22]}, "out"),
        (1.30, {"body": [0.04, -0.01, -3], "fl": [0, 0.05, 0], "fr": [0, 0.05, 0], "hl": [0, 0.02, 0], "hr": [0, 0.02, 0]}),
        (1.6, {})]),
    "power_maul": ("Royal maul", "A left swipe, a right swipe, then it rears and brings both forepaws down together.", 1.6, [
        (0.0, {}),
        (0.18, {"body": [-0.02, 0.02, 12, -6], "carry": [0, 1, 0, 0], "fr": [0, 0.02, 0.02], "fl": [0.07, 0.08, 0.13], "head": [-4, -12]}, "out"),
        (0.34, {"body": [0.02, 0.008, 8, 10], "carry": [0, 1, 0, 0], "fl": [-0.1, 0.12, 0.04], "fr": [0, 0.03, 0.01], "head": [-8, 18], "tail": [10, -24]}, "in"),
        (0.46, {"body": [0, 0.02, 13, 8], "carry": [1, 0, 0, 0], "fl": [0, 0.03, 0.02], "fr": [-0.07, 0.08, 0.14], "head": [-4, 14]}, "out"),
        (0.62, {"body": [0.03, 0.008, 8, -11], "carry": [1, 0, 0, 0], "fl": [0, 0.03, 0.01], "fr": [0.11, 0.13, 0.04], "head": [-8, -20], "tail": [10, 26]}, "in"),
        (0.80, {"body": [0, 0.04, 22], "spine": [8], "carry": [1, 1, 0, 0], "fl": [0, 0, 0.07], "fr": [0, 0, 0.07], "neck": [10], "head": [12], "tail": [30]}, "out"),
        (0.92, {"body": [0.07, -0.035, -10], "spine": [-6], **PAWS, "neck": [-12], "head": [-6], "tail": [38, 0, 10]}, "in"),
        (1.02, {"body": [0.065, -0.02, -6], **PAWS, "neck": [-6], "tail": [22]}, "out"),
        (1.30, {"body": [0.03, -0.006, -2], "fl": [0, 0.05, 0], "fr": [0, 0.05, 0]}),
        (1.6, {})]),
    # the Sun Lion's own (Solar Flare: a sun rises behind its head from 0.2 s; the beam leaves its crown at 0.86)
    "power_flare": ("Solar flare", "Bows, then rises with its chest out as the sun comes up behind its mane; drives its crown forward and the beam goes.", 1.6, [
        (0.0, {}),
        (0.25, {"body": [-0.01, -0.02, -5], "neck": [-10], "head": [-10], "tail": [-6]}, "out"),
        (0.70, {"body": [-0.03, 0.014, 8], "spine": [5], "neck": [12], "head": [10], "tail": [24, 0, 14]}, "out"),
        (0.82, {"body": [-0.035, 0.016, 9], "spine": [6], "neck": [13], "head": [12], "tail": [26, 0, 14]}),
        (0.89, {"body": [0.04, -0.015, -4], "spine": [-3], "neck": [-8], "head": [-10], "fl": [0, 0.03, 0], "fr": [0, 0.03, 0], "tail": [38, 0, -6]}, "in"),
        (0.98, {"body": [0.032, -0.012, -3], "spine": [-2], "neck": [-6], "head": [-7], "fl": [0, 0.03, 0], "fr": [0, 0.03, 0], "tail": [24, 8]}, "out"),
        (1.20, {"body": [0.03, -0.012, -3], "spine": [-2], "neck": [-6], "head": [-8], "fl": [0, 0.03, 0], "fr": [0, 0.03, 0], "tail": [18, -6]}),
        (1.6, {})]),
    # the Shadow Lion's own (Shadow Claws: a pool of shadow spreads from its paws from 0.3 s; the claws rake up at 0.88)
    "power_claws": ("Shadow claws", "Sinks into a crouch over its forepaws, one drawn back, then rakes it up and through from the ground.", 1.6, [
        (0.0, {}),
        (0.30, {"body": [-0.02, -0.06, -5], "spine": [-9], "neck": [-8], "head": [10], "tail": [-10, 0, 10]}, "out"),
        (0.72, {"body": [-0.03, -0.065, -6, 8], "spine": [-9, 4], "fr": [-0.06, -0.02, 0, 1], "neck": [-8, 6], "head": [10, 10], "tail": [-12, -16, 10]}),
        (0.88, {"body": [0.03, 0.0, 6, -12], "spine": [4, -6], "carry": [1, 0, 0, 0], "fl": [0, 0.03, 0.01], "fr": [0.1, 0.14, 0.14], "neck": [4, -10], "head": [0, -16], "tail": [16, 26]}, "in"),
        (0.98, {"body": [0.03, 0.004, 7, -15], "spine": [4, -7], "carry": [1, 0, 0, 0], "fl": [0, 0.03, 0.01], "fr": [0.12, 0.1, 0.16], "head": [2, -20], "tail": [14, 32]}, "out"),
        (1.30, {"body": [0.01, 0, 2, -4], "fl": [0, 0.015, 0], "fr": [0.04, 0.04, 0], "head": [0, -6], "tail": [8, 8]}),
        (1.6, {})]),
}

HITS = {
    "hit_flinch": ("Flinch", "Jolts back from the blow, head snapping up and away, then braces.", 0.4, [
        (0.0, {}),
        (0.08, {"body": [-0.035, 0.008, 5, 7, -5], "neck": [7, 9], "head": [9, 11], "tail": [10, -20]}, "out"),
        (0.22, {"body": [-0.018, -0.008, -2, 3], "head": [-4, 4], "tail": [4, -8]}),
        (0.4, {})]),
    "hit_snarl": ("Snarl", "Rocked back onto its haunches, it snaps its head round at whatever struck it.", 0.4, [
        (0.0, {}),
        (0.08, {"body": [-0.04, -0.012, 4], "spine": [3], "neck": [6], "head": [10], "tail": [14]}, "out"),
        (0.20, {"body": [-0.012, -0.014, -4], "neck": [-8, -8], "head": [4, -12, -6], "tail": [6, 16]}, "in"),
        (0.4, {})]),
}

FALLS = {
    "fall_slump": ("Slump", "Its legs fold under it and it sinks onto its belly, its chin coming to rest on the ground.", 1.2, [
        (0.0, {}),
        (0.22, {"body": [0, -0.015, 4], "head": [8]}, "out"),
        (0.80, {"drop": [0.86], "body": [0, 0, -3], "spine": [-3], "neck": [-8], "head": [2], "tail": [-10, 10]}, "in"),
        (0.90, {"drop": [0.8], "body": [0, 0, -2], "neck": [-5], "head": [6]}, "out"),
        (1.2, {"drop": [0.88], "body": [0, 0, -3], "spine": [-3], "neck": [-9], "head": [4, 10, 10], "tail": [-12, 20]}, "in")]),
    "fall_roll": ("Topple", "Sways, then goes over onto its side, legs folding as it lands.", 1.2, [
        (0.0, {}),
        (0.28, {"body": [0, 0, 0, 0, -6], "head": [6, 0, -6]}, "out"),
        (0.85, {"root": [84, 0.1, 0, 0], "fl": [0, -0.02, 0.05], "fr": [0, -0.02, 0.06], "hl": [0, 0.02, 0.05], "hr": [0, 0.02, 0.06],
                "neck": [-6], "head": [-10], "tail": [-10, 20]}, "in"),
        (0.95, {"root": [80, 0.1, 0, 0], "fl": [0, -0.02, 0.06], "fr": [0, -0.02, 0.07], "hl": [0, 0.02, 0.06], "hr": [0, 0.02, 0.07],
                "neck": [-4], "head": [-6], "tail": [-6, 24]}, "out"),
        (1.2, {"root": [88, 0.1, 0, 0], "fl": [0, -0.03, 0.07], "fr": [0, -0.03, 0.08], "hl": [0, 0.03, 0.07], "hr": [0, 0.03, 0.08],
               "neck": [-8], "head": [-14], "tail": [-10, 25]}, "in")]),
}

REAR = {"carry": [1, 1, 0, 0], "spine": [8]}
WINS = {
    "win_roar": ("Victory roar", "Rears onto its hind legs with a forepaw raised and roars at the sky, then drops and stands proud.", 1.6, [
        (0.0, {}),
        (0.25, {"body": [-0.01, -0.03, -4], "neck": [-6], "head": [4], "tail": [-8]}, "out"),
        (0.55, {"body": [-0.03, 0.03, 24], **REAR, "fl": [0, 0.02, 0.07], "fr": [0, -0.02, 0.03], "neck": [12], "head": [20], "tail": [34, 0, 16]}, "out"),
        (0.95, {"body": [-0.03, 0.032, 26], **REAR, "fl": [0, 0.03, 0.08], "fr": [0, -0.02, 0.03], "neck": [16, 6], "head": [28, 6, 4], "tail": [36, 12, 16]}),
        (1.15, {"body": [0.02, -0.02, -5], "fl": [0, 0.04, 0], "fr": [0, 0.04, 0], "neck": [-6], "head": [-2], "tail": [18]}, "in"),
        (1.6, {"body": [0.01, 0.006, 5], "spine": [4], "fl": [0, 0.04, 0], "fr": [0, 0.04, 0], "neck": [10], "head": [8], "tail": [26, 0, 18]}, "over")]),
    "win_proud": ("Proud stance", "Draws itself up, chest out, and looks slowly across the field, tail curled high.", 1.6, [
        (0.0, {}),
        (0.35, {"body": [0, 0.008, 5], "spine": [4], "neck": [10, -10], "head": [8, -14], "tail": [24, -10, 16]}, "out"),
        (0.95, {"body": [0, 0.009, 6], "spine": [4], "neck": [11, 10], "head": [9, 16], "tail": [26, 12, 18]}),
        (1.25, {"body": [0, 0.004, 3], "spine": [2], "neck": [5], "head": [-2], "tail": [18, 0, 12]}, "in"),
        (1.6, {"body": [0, 0.008, 5], "spine": [4], "neck": [10], "head": [8], "tail": [26, 0, 18]}, "over")]),
    "win_stretch": ("Lazy stretch", "A long cat stretch, forepaws far forward and chest to the ground, then it stands as if nothing happened.", 1.6, [
        (0.0, {}),
        (0.50, {"body": [0.02, -0.02, -11], "spine": [-10], "fl": [0, 0.12, 0], "fr": [0, 0.12, 0], "neck": [8], "head": [12], "tail": [40, 0, 20]}, "out"),
        (0.95, {"body": [0.024, -0.024, -12], "spine": [-11], "fl": [0, 0.12, 0], "fr": [0, 0.12, 0], "neck": [10], "head": [14], "tail": [40, 15, 20]}),
        (1.6, {"body": [0.01, 0.008, 5], "spine": [4], "fl": [0, 0.05, 0], "fr": [0, 0.05, 0], "neck": [10], "head": [8], "tail": [25, 0, 20]}, "out")]),
}

CLIPS = {
    "idle_survey": ("King's watch", "idle", "Head high, a slow look from side to side, the tuft of its tail flicking.", LOOP, idle_survey, True),
    "idle_prowl": ("Coiled", "idle", "Low and ready, its weight rolling from one shoulder to the other.", LOOP, idle_prowl, True),
    "idle_roar": ("Roar and shake", "idle", "Stands easy; once a loop it throws its head back and roars, then shakes out its mane.", LOOP, idle_roar, True),
    "walk_prowl": ("Prowl", "run", "The game's pace: a cat's four-beat walk, low, the spine snaking and the head held level.", 0.85, walk_prowl, True),
    "run_gallop": ("Gallop", "run", "A heavy gallop: hind legs together, then the forelegs, the spine folding and opening.", 0.62, run_gallop, True),
    "run_lope": ("Lope", "run", "An easy three-beat lope with the shoulders rolling.", 0.7, run_lope, True),
}
for kind, table in (("attack", ATTACKS), ("power", POWERS), ("hit", HITS), ("fall", FALLS), ("win", WINS)):
    for k, (name, desc, secs, keys) in table.items():
        CLIPS[k] = (name, kind, desc, secs, rp.keyed(keys), False)


# --- staged power attacks (STATION-272): performed over the battle in the Sun Lion's power films' place, keyed to
# their books (PowerFlipbooks.STAGES; the battle moves the lion along the path, these key only its body) -------------
def _mix(a, b, w):
    out = {}
    for k in set(a) | set(b):
        va, vb = list(a.get(k, [])), list(b.get(k, []))
        m = max(len(va), len(vb))
        va += [0.0] * (m - len(va))
        vb += [0.0] * (m - len(vb))
        out[k] = [x + (y - x) * w for x, y in zip(va, vb)]
    return out


def _shake(pose, amount):  # a roar shakes the head
    if amount:
        head = (list(pose.get("head", [])) + [0.0, 0.0, 0.0])[:3]
        head[1] += amount
        head[2] += 0.5 * amount
        pose["head"] = head
    return pose


HOME = [  # a crouch, the hop back home and the landing, ending on its rest pose (times from the hop's start)
    (0.0, {"body": [0, -0.035, -3], "fl": [0, 0.04, 0], "fr": [0, 0.04, 0], "neck": [-3], "head": [-2], "tail": [14]}, "out"),
    (0.10, {"body": [0, 0.01, 6], "carry": JUMP, "fl": [0, 0.04, 0.06], "fr": [0, 0.04, 0.06], "hl": [0, -0.03, 0.05],
            "hr": [0, -0.03, 0.05], "neck": [4], "head": [4], "tail": [24]}, "in"),
    (0.38, {"body": [0, 0.01, 2], "carry": JUMP, "fl": [0, 0, 0.05], "fr": [0, 0, 0.05], "hl": [0, -0.01, 0.05],
            "hr": [0, -0.01, 0.05], "tail": [20]}),
    (0.48, {"body": [0, -0.03, -3], "neck": [-4], "head": [-2], "tail": [12]}, "in"),
]


def _home(t0, end):
    return [(t0 + t, *rest) for t, *rest in HOME] + [(end, {})]


SUNFALL = 6.0
SUNFALL_A = [  # a growl, head low; it rears and roars as the sun rises, and slams its forepaws down
    (0.0, {}),
    (0.30, {"body": [-0.02, -0.035, -5], "neck": [-10], "head": [8], "tail": [-8]}, "out"),
    (0.70, {"body": [-0.025, -0.04, -6], "neck": [-11], "head": [9], "tail": [-10]}),
    (1.08, {"body": [-0.04, 0.03, 26], **REAR, "fl": [0, 0.02, 0.08], "fr": [0, -0.01, 0.07], "neck": [14], "head": [22],
            "tail": [34, 0, 16]}, "out"),
    (1.18, {"body": [-0.04, 0.032, 27], **REAR, "fl": [0, 0.02, 0.085], "fr": [0, -0.01, 0.075], "neck": [15], "head": [25],
            "tail": [36, 0, 16]}),
    (1.30, {"body": [0.06, -0.035, -10], "spine": [-6], **PAWS, "neck": [-12], "head": [-6], "tail": [38, 0, 10]}, "in"),
    (1.45, {"body": [0.05, -0.025, -7], **PAWS, "neck": [-8], "head": [-4], "tail": [28]}, "out"),
]
SUNFALL_C = [  # the crouch, the leap with its forepaws high, the crash, the hold and the roar, then home
    (2.86, {"body": [0, -0.05, 4], "spine": [-6], "neck": [-10], "head": [6], "hl": [0, -0.03, 0], "hr": [0, -0.03, 0],
            "tail": [20]}),
    (2.98, {"body": [0.03, 0.02, 14], "spine": [10], "carry": JUMP, "fl": [0, 0.06, 0.09], "fr": [0, 0.05, 0.1],
            "hl": [0, -0.1, 0.03], "hr": [0, -0.09, 0.04], "neck": [6], "head": [4], "tail": [28, 0, -10]}, "in"),
    (3.20, {"body": [0.03, 0.01, -8], "spine": [4], "carry": JUMP, "fl": [0, 0.12, 0.06], "fr": [0, 0.12, 0.07],
            "hl": [0, -0.05, 0.08], "hr": [0, -0.04, 0.09], "neck": [-12], "head": [-8], "tail": [34, 0, 10]}),
    (3.417, {"body": [0.085, -0.03, -12], "spine": [-8], "fl": [0, 0.11, 0], "fr": [0, 0.11, 0], "hl": [0, 0.05, 0], "hr": [0, 0.05, 0], "neck": [-14], "head": [-6],
             "tail": [40, 0, 12]}, "in"),
    (3.62, {"body": [0.07, -0.02, -8], "spine": [-5], "fl": [0, 0.11, 0], "fr": [0, 0.11, 0], "hl": [0, 0.05, 0], "hr": [0, 0.05, 0], "neck": [-10], "head": [-5],
            "tail": [34, 0, 12]}),
    (4.10, {"body": [0.05, -0.015, -4], "fl": [0, 0.08, 0], "fr": [0, 0.08, 0], "hl": [0, 0.03, 0], "hr": [0, 0.03, 0],
            "neck": [-4], "head": [0], "tail": [20]}, "out"),
    (4.62, {"body": [-0.03, 0.02, 12], "spine": [5], "fl": [0, 0.07, 0], "fr": [0, 0.07, 0], "neck": [14], "head": [22],
            "tail": [30, 0, 14]}, "out"),
    (4.95, {"body": [0, 0.006, 4], "fl": [0, 0.05, 0], "fr": [0, 0.05, 0], "neck": [6], "head": [8], "tail": [20]}),
] + _home(5.06, SUNFALL)
_sunfall_a, _sunfall_c = rp.keyed(SUNFALL_A), rp.keyed(SUNFALL_C)


def sunfall_gallop(t):  # run_gallop, faster and longer-reaching: about 29 studs a second on the spot
    return gait(t, 0.4, {"hl": 0.0, "hr": 0.1, "fl": 0.45, "fr": 0.55}, 0.36, 0.13, 0.09,
                lambda c: {"body": [0.01, 0.022 + 0.016 * math.cos(TAU * c), -2 + 5 * math.sin(TAU * c)],
                           "spine": [10 * math.sin(TAU * c + 0.6)], "neck": [-8 - 4 * math.sin(TAU * c)],
                           "head": [2 + 4 * math.sin(TAU * c + 0.3)], "tail": [16, 8 * math.sin(TAU * c), 12]})


def power_sunfall(t):
    if t < 1.45:
        pose = _sunfall_a(t)
    elif t < 2.86:
        pose = _mix(_sunfall_a(1.45), sunfall_gallop(t - 1.45), rp.ease((t - 1.45) / 0.16))
        if t > 2.72:
            pose = _mix(pose, _sunfall_c(2.86), rp.ease((t - 2.72) / 0.14))
    else:
        pose = _sunfall_c(t)
    return _shake(pose, 6 * span(t, 0.95, 1.25, SUNFALL) * math.sin(TAU * 6 * t)
                  + 5 * span(t, 4.45, 4.9, SUNFALL) * math.sin(TAU * 5 * t))


POUNCE = 2.0
_pounce = rp.keyed([  # coils and wriggles, springs, raises its near paw in the air and rakes it down on the hit
    (0.0, {}),
    (0.20, {"body": [-0.04, -0.06, -6], "spine": [-9], "neck": [-8], "head": [8], "tail": [-10, 0, 10]}, "out"),
    (0.36, {"body": [-0.045, -0.065, -7, 0, 0, 0.008], "spine": [-10, 3], "neck": [-9], "head": [9], "tail": [-12, 14]}),
    (0.46, {"body": [0.04, 0.03, 14], "spine": [10], "carry": JUMP, "fl": [0, 0.02, 0.09], "fr": [0, 0.04, 0.11],
            "hl": [0, -0.1, 0.03], "hr": [0, -0.09, 0.03], "neck": [6], "head": [-2], "tail": [26, 0, -10]}, "in"),
    (0.68, {"body": [0.04, 0.01, -2], "spine": [6], "carry": JUMP, "fl": [0, 0.08, 0.06], "fr": [0, 0.06, 0.16],
            "hl": [0, -0.04, 0.07], "hr": [0, -0.04, 0.07], "neck": [-6], "head": [-8], "tail": [32, 0, 10]}),
    (19 / 24, {"body": [0.085, -0.03, -11], "spine": [-7], "fl": [0, 0.11, 0], "fr": [0, 0.12, 0], "hl": [0, 0.05, 0],
               "hr": [0, 0.05, 0], "neck": [-14], "head": [-6], "tail": [38, 0, 12]}, "in"),
    (0.95, {"body": [0.07, -0.02, -7], "spine": [-4], "fl": [0, 0.11, 0], "fr": [0, 0.115, 0], "hl": [0, 0.05, 0],
            "hr": [0, 0.05, 0], "neck": [-10], "head": [-4], "tail": [30, 8, 8]}),
    (1.12, {"body": [0.06, 0.0, 6], "spine": [3], "fl": [0, 0.1, 0], "fr": [0, 0.1, 0], "hl": [0, 0.04, 0], "hr": [0, 0.04, 0],
            "neck": [10], "head": [18], "tail": [28, 0, 12]}, "out"),
] + _home(1.26, POUNCE))


def power_pounce(t):
    return _shake(_pounce(t), 5 * span(t, 1.0, 1.3, POUNCE) * math.sin(TAU * 6 * t))


CLIPS["power_sunfall"] = ("Sunfall", "power", "Growls, rears and roars as the sun rises, slams its forepaws down, gallops, "
                          "leaps with its forepaws high and crashes down on the foes; roars, and hops back home.", SUNFALL,
                          power_sunfall, False)
CLIPS["power_pounce"] = ("Solar pounce", "power", "Coils and wriggles, springs onto a foe with its near paw raised and rakes "
                         "it down; roars, and hops back home.", POUNCE, power_pounce, False)


# --- the other lions' staged power attacks (STATION-279): the Sun Lion's gallop, leap and hop home, with their own
# openings, blows and finishes ---------------------------------------------------------------------------------------
def _charge(a, c, t):  # a ★★★: the keyed opening to 1.45 s, the gallop, the keyed finish from 2.86
    if t < 1.45:
        return a(t)
    if t >= 2.86:
        return c(t)
    pose = _mix(a(1.45), sunfall_gallop(t - 1.45), rp.ease((t - 1.45) / 0.16))
    return _mix(pose, c(2.86), rp.ease((t - 2.72) / 0.14)) if t > 2.72 else pose


def _roars(pose, t, length, *beats):  # its head shaking through each roar (start, end)
    return _shake(pose, sum(5.5 * span(t, a, b, length) for a, b in beats) * math.sin(TAU * 6 * t))


LEAP = SUNFALL_C[:4]  # the crouch, the leap with its forepaws high, and the crash on a ★★★'s hit
DOWN = {"fl": [0, 0.11, 0], "fr": [0, 0.11, 0], "hl": [0, 0.05, 0], "hr": [0, 0.05, 0]}  # its feet where the leap lands
LAST = (4.95, {"body": [0, 0.006, 4], "fl": [0, 0.05, 0], "fr": [0, 0.05, 0], "neck": [6], "head": [8], "tail": [20]})

# the Lion's
CLAWRUSH = 2.0
_clawrush = rp.keyed([  # sinks back, bounds in, its right forepaw drawn back in the last stride, and rakes it across
    (0.0, {}),
    (0.16, {"body": [-0.035, -0.05, -5], "spine": [-8], "neck": [-8], "head": [8], "tail": [-10, 0, 10]}, "out"),
    (0.30, {"body": [-0.04, -0.055, -6], "spine": [-9], "neck": [-9], "head": [9], "tail": [-12, 0, 10]}),
    (0.64, {"body": [0.04, 0.02, 12, 8], "spine": [5], "carry": [1, 0, 0, 0], "fl": [0, 0.07, 0.02], "fr": [-0.07, 0.12, 0.15],
            "hl": [0, 0.04, 0], "hr": [0, 0.04, 0], "neck": [4, 10], "head": [-4, 14], "tail": [14, -18, 6]}, "out"),
    (19 / 24, {"body": [0.085, 0.0, 6, -12], "spine": [-3], "carry": [1, 0, 0, 0], "fl": [0, 0.1, 0.01], "fr": [0.11, 0.2, 0.04],
               "hl": [0, 0.05, 0], "hr": [0, 0.05, 0], "neck": [-4, -12], "head": [-8, -20], "tail": [10, 28, 8]}, "in"),
    (0.90, {"body": [0.085, -0.008, 3, -15], "fl": [0, 0.1, 0], "fr": [0.12, 0.16, 0], "hl": [0, 0.05, 0], "hr": [0, 0.05, 0],
            "head": [-6, -24], "tail": [8, 34]}, "out"),
    (1.12, {"body": [0.06, 0.0, 5], "spine": [3], "fl": [0, 0.1, 0], "fr": [0, 0.1, 0], "hl": [0, 0.04, 0], "hr": [0, 0.04, 0],
            "neck": [10], "head": [16], "tail": [26, 0, 12]}, "out"),
] + _home(1.26, CLAWRUSH))


def power_clawrush(t):
    if t < 0.3 or t >= 0.64:
        return _roars(_clawrush(t), t, CLAWRUSH, (1.0, 1.3))
    pose = _mix(_clawrush(0.3), sunfall_gallop(t - 0.3), rp.ease((t - 0.3) / 0.07))
    return _mix(pose, _clawrush(0.64), rp.ease((t - 0.55) / 0.09)) if t > 0.55 else pose


MAUL = 6.0
MAUL_A = [  # head low, it rakes the ground with one forepaw, then the other, and sinks onto its haunches, wriggling
    (0.0, {}),
    (0.25, {"body": [0.01, -0.025, -5], "neck": [-10], "head": [8], "tail": [-6, 0, 8]}, "out"),
    (0.42, {"body": [0.012, -0.025, -5, -4], "fr": [0, 0.09, 0.05], "neck": [-10, -6], "head": [8, -8], "tail": [-6, 10, 8]}, "out"),
    (0.60, {"body": [0.0, -0.03, -6, 4], "fr": [0, -0.03, 0, 1], "neck": [-12, 4], "head": [10, 6], "tail": [-8, -12, 10]}, "in"),
    (0.78, {"body": [0.012, -0.025, -5, 4], "fr": [0, -0.03, 0], "fl": [0, 0.09, 0.05], "neck": [-10, 6], "head": [8, 8],
            "tail": [-6, -10, 8]}, "out"),
    (0.96, {"body": [0.0, -0.03, -6, -4], "fr": [0, -0.03, 0], "fl": [0, -0.03, 0, 1], "neck": [-12, -4], "head": [10, -6],
            "tail": [-8, 12, 10]}, "in"),
    (1.20, {"body": [-0.035, -0.06, -6, 0, 0, 0.008], "spine": [-10, 3], "fr": [0, -0.03, 0], "fl": [0, -0.03, 0],
            "neck": [-10], "head": [9], "tail": [-12, 16]}, "out"),
    (1.45, {"body": [-0.035, -0.06, -6, 0, 0, -0.008], "spine": [-10, -3], "fr": [0, -0.03, 0], "fl": [0, -0.03, 0],
            "neck": [-10], "head": [9], "tail": [-12, -16]}),
]
MAUL_C = LEAP + [  # the crash, then a left swipe and a right swipe through what is left, and the roar
    (3.56, {"body": [0.075, -0.022, -8], "spine": [-5], **DOWN, "neck": [-10], "head": [-5], "tail": [34, 0, 12]}),
    (3.70, {"body": [0.065, 0.0, 9, -6], "carry": [0, 1, 0, 0], "fr": [0, 0.12, 0.02], "fl": [0.07, 0.18, 0.13], "hl": [0, 0.05, 0],
            "hr": [0, 0.05, 0], "head": [-4, -12], "tail": [20, 12]}, "out"),
    (3.82, {"body": [0.1, -0.008, 6, 10], "carry": [0, 1, 0, 0], "fl": [-0.1, 0.22, 0.04], "fr": [0, 0.13, 0.01], "hl": [0, 0.05, 0],
            "hr": [0, 0.05, 0], "head": [-8, 18], "tail": [10, -24]}, "in"),
    (3.98, {"body": [0.08, 0.0, 10, 8], "carry": [1, 0, 0, 0], "fl": [0, 0.13, 0.02], "fr": [-0.07, 0.18, 0.14], "hl": [0, 0.05, 0],
            "hr": [0, 0.05, 0], "head": [-4, 14], "tail": [12, -10]}, "out"),
    (4.10, {"body": [0.11, -0.008, 6, -11], "carry": [1, 0, 0, 0], "fl": [0, 0.13, 0.01], "fr": [0.11, 0.23, 0.04], "hl": [0, 0.05, 0],
            "hr": [0, 0.05, 0], "head": [-8, -20], "tail": [10, 26]}, "in"),
    (4.28, {"body": [0.08, -0.012, -2, -5], **DOWN, "head": [-3, -8], "tail": [8, 12]}, "out"),
    (4.62, {"body": [0.02, 0.018, 12], "spine": [5], **DOWN, "neck": [14], "head": [22], "tail": [30, 0, 14]}, "out"),
    LAST,
] + _home(5.06, MAUL)
_maul_a, _maul_c = rp.keyed(MAUL_A), rp.keyed(MAUL_C)


def power_royalmaul(t):
    return _roars(_charge(_maul_a, _maul_c, t), t, MAUL, (4.45, 4.9))


# the Moon Lion's
MOONCLAW = 2.0
_moonclaw = rp.keyed([  # rears a little, its right forepaw high, and rakes a crescent of moonlight off its claws
    (0.0, {}),
    (0.22, {"body": [-0.025, 0.02, 14, 8], "carry": [1, 0, 0, 0], "fl": [0, 0.02, 0.02], "fr": [-0.07, 0.08, 0.14],
            "neck": [4, 10], "head": [-4, 14], "tail": [10, -18]}, "out"),
    (0.42, {"body": [-0.03, 0.024, 16, 10], "carry": [1, 0, 0, 0], "fl": [0, 0.02, 0.025], "fr": [-0.08, 0.07, 0.16],
            "neck": [5, 12], "head": [-4, 16], "tail": [12, -22]}),
    (0.52, {"body": [0.03, 0.005, 8, -12], "carry": [1, 0, 0, 0], "fl": [0, 0.03, 0.01], "fr": [0.11, 0.13, 0.04],
            "neck": [-4, -12], "head": [-8, -20], "tail": [10, 28]}, "in"),
    (0.62, {"body": [0.03, 0, 5, -15], "fl": [0, 0.03, 0], "fr": [0.12, 0.09, 0], "head": [-6, -24], "tail": [8, 34]}, "out"),
    (19 / 24, {"body": [0.028, 0, 4, -12], "fl": [0, 0.03, 0], "fr": [0.12, 0.09, 0], "head": [-4, -16], "tail": [8, 26]}),
    (1.10, {"body": [0.012, 0.006, 5, -3], "spine": [3], "fl": [0, 0.03, 0], "fr": [0.12, 0.09, 0], "neck": [8], "head": [8, -4],
            "tail": [22, 6, 14]}, "out"),
    (1.50, {"body": [0.006, 0.006, 5], "spine": [3], "fl": [0, 0.03, 0], "fr": [0.12, 0.09, 0], "neck": [9], "head": [8],
            "tail": [24, 0, 16]}),
    (2.0, {}),
])


def power_moonclaw(t):
    return _moonclaw(t)


ECLIPSE = 6.0
ECLIPSE_A = [  # bows low to the rising moon, forepaws far forward, then throws its head back and roars it dark
    (0.0, {}),
    (0.40, {"body": [0.02, -0.02, -11], "spine": [-10], "fl": [0, 0.12, 0], "fr": [0, 0.12, 0], "neck": [8], "head": [12],
            "tail": [40, 0, 20]}, "out"),
    (0.68, {"body": [0.024, -0.024, -12], "spine": [-11], "fl": [0, 0.12, 0], "fr": [0, 0.12, 0], "neck": [10], "head": [14],
            "tail": [40, 12, 20]}),
    (0.95, {"body": [0.0, 0.01, 8], "spine": [6], "fl": [0, 0.12, 0], "fr": [0, 0.12, 0], "neck": [18], "head": [30],
            "tail": [28, 0, 16]}, "out"),
    (1.28, {"body": [-0.004, 0.012, 9], "spine": [7], "fl": [0, 0.12, 0], "fr": [0, 0.12, 0], "neck": [20], "head": [33],
            "tail": [30, 0, 18]}),
    (1.45, {"body": [0.02, -0.03, -3], "fl": [0, 0.12, 0], "fr": [0, 0.12, 0], "neck": [-6], "head": [4], "tail": [16]}, "in"),
]
ECLIPSE_C = LEAP + [  # the crash; it stays low in the dark, then lifts its head to the moon as the light comes back
    (3.62, {"body": [0.07, -0.02, -8], "spine": [-5], **DOWN, "neck": [-10], "head": [-5], "tail": [34, 0, 12]}),
    (4.10, {"body": [0.06, -0.03, -6], **DOWN, "neck": [-12], "head": [4], "tail": [10, 0, 8]}),
    (4.48, {"body": [0.04, 0.012, 10], "spine": [6], **DOWN, "neck": [18], "head": [30], "tail": [30, 0, 16]}, "out"),
    (4.82, {"body": [0.04, 0.014, 11], "spine": [7], **DOWN, "neck": [20, 4], "head": [33, 4], "tail": [32, 8, 18]}),
    LAST,
] + _home(5.06, ECLIPSE)
_eclipse_a, _eclipse_c = rp.keyed(ECLIPSE_A), rp.keyed(ECLIPSE_C)


def power_eclipse(t):
    return _roars(_charge(_eclipse_a, _eclipse_c, t), t, ECLIPSE, (0.95, 1.4), (4.45, 4.9))


# the Shadow Lion's
NIGHTFANG = 2.0
BITE = {"fl": [0, 0.1, 0], "fr": [0, 0.09, 0], "hl": [0, 0.04, 0], "hr": [0, 0.04, 0]}
_nightfang = rp.keyed([  # sinks into its own shadow and goes with it; up out of it under the foe, jaws snapping, and shakes it
    (0.0, {}),
    (0.18, {"body": [-0.02, -0.042, -4], "spine": [-6], "neck": [-10], "head": [10], "tail": [-10, 0, 10]}, "out"),
    (0.34, {"body": [-0.025, -0.048, -4], "spine": [-6], "neck": [-11], "head": [11], "tail": [-12, 10, 10]}),
    (0.66, {"body": [0.05, -0.034, -5], "spine": [-3], **{k: v + [1] for k, v in BITE.items()}, "neck": [-14], "head": [-4],
            "tail": [20, 0, 10]}),  # (its paws slide: it is going with its shadow, not running)
    (19 / 24, {"body": [0.09, -0.02, -2], "spine": [3], **BITE, "neck": [6], "head": [20], "tail": [34, 0, 10]}, "in"),
    (0.90, {"body": [0.085, -0.016, -3], **BITE, "neck": [2, 8], "head": [12, 12, 8], "tail": [28, 10, 10]}),
    (1.00, {"body": [0.08, -0.014, -2], **BITE, "neck": [2, -8], "head": [12, -12, -8], "tail": [26, -10, 10]}),
    (1.10, {"body": [0.08, -0.014, -2], **BITE, "neck": [2, 6], "head": [12, 10, 6], "tail": [24, 8, 10]}),
    (1.20, {"body": [0.06, -0.006, 2], **BITE, "neck": [4], "head": [6], "tail": [20]}, "out"),
] + _home(1.26, NIGHTFANG))


def power_nightfang(t):
    return _nightfang(t)


PRIDE = 6.0
PRIDE_A = [  # low and coiled, it looks to one side, then the other, as its shadows rise; a short roar sends them
    (0.0, {}),
    (0.28, {"body": [0.008, -0.04, -4], "spine": [-3], "neck": [-10, 14], "head": [8, 18], "tail": [-8, -14, 10]}, "out"),
    (0.58, {"body": [0.008, -0.042, -4, 3], "spine": [-3, 3], "neck": [-10, 16], "head": [8, 22], "tail": [-8, -18, 10]}),
    (0.80, {"body": [0.008, -0.04, -4, -3], "spine": [-3, -3], "neck": [-10, -14], "head": [8, -20], "tail": [-8, 16, 10]}, "out"),
    (1.02, {"body": [0.008, -0.042, -4, -3], "spine": [-3, -3], "neck": [-10, -16], "head": [8, -22], "tail": [-8, 18, 10]}),
    (1.14, {"body": [-0.04, 0.0, 7], "spine": [5], "neck": [10], "head": [14], "tail": [22, 0, 10]}, "out"),
    (1.26, {"body": [0.04, -0.03, -6], "spine": [-4], "neck": [-4], "head": [10], "fl": [0, 0.04, 0], "fr": [0, 0.03, 0],
            "tail": [38, 0, -8]}, "in"),
    (1.45, {"body": [0.035, -0.03, -5], "neck": [-4], "head": [8], "fl": [0, 0.04, 0], "fr": [0, 0.03, 0], "tail": [26, 8]}, "out"),
]
PRIDE_C = LEAP[:3] + [  # the crash (not so deep: its skin); it stays over them, snarling one way and the other
    (LEAP[3][0], {**LEAP[3][1], "body": [0.085, -0.022, -9], "spine": [-5]}, "in"),
    (3.62, {"body": [0.07, -0.02, -8], "spine": [-5], **DOWN, "neck": [-10], "head": [-5], "tail": [34, 0, 12]}),
    (3.95, {"body": [0.065, -0.03, -6, 4], **DOWN, "neck": [-10, 10], "head": [6, 16], "tail": [10, -16, 8]}, "out"),
    (4.30, {"body": [0.065, -0.03, -6, -4], **DOWN, "neck": [-10, -10], "head": [6, -16], "tail": [10, 16, 8]}, "out"),
    (4.62, {"body": [0.02, 0.016, 10], "spine": [5], **DOWN, "neck": [14], "head": [22], "tail": [30, 0, 14]}, "out"),
    LAST,
] + _home(5.06, PRIDE)
_pride_a, _pride_c = rp.keyed(PRIDE_A), rp.keyed(PRIDE_C)


def power_shadowpride(t):
    return _roars(_charge(_pride_a, _pride_c, t), t, PRIDE, (1.2, 1.45), (4.45, 4.9))


CLIPS["power_clawrush"] = ("Claw rush", "power", "Sinks back, bounds in and rakes its right forepaw across a foe; snarls, "
                           "and hops back home.", CLAWRUSH, power_clawrush, False)
CLIPS["power_royalmaul"] = ("Royal maul", "power", "Rakes the ground with each forepaw, gallops, leaps and crashes down on "
                            "the foes; a left swipe, a right swipe, a roar, and hops back home.", MAUL, power_royalmaul, False)
CLIPS["power_moonclaw"] = ("Crescent claw", "power", "Rears a little with its right forepaw high and rakes a crescent of "
                           "moonlight off its claws; watches it land.", MOONCLAW, power_moonclaw, False)
CLIPS["power_eclipse"] = ("Lunar eclipse", "power", "Bows to the rising moon and roars it dark, gallops, leaps and crashes "
                          "down on the foes; lifts its head to the moon as the light comes back, and hops back home.", ECLIPSE,
                          power_eclipse, False)
CLIPS["power_nightfang"] = ("Night fang", "power", "Sinks into its own shadow and goes with it; comes up under a foe with its "
                            "jaws snapping, shakes it, and hops back home.", NIGHTFANG, power_nightfang, False)
CLIPS["power_shadowpride"] = ("Pride of shadows", "power", "Looks to each side as its shadows rise, roars, gallops, leaps and "
                              "crashes down on the foes; snarls over them as its shadows go through, and hops back home.",
                              PRIDE, power_shadowpride, False)
