"""The rhinos' own clips: heavy, head-first, horn-led. Lengths and contact times are the game's (idle loop 4.8 s,
attack 0.95 s with the blow at 0.44, power 1.6 s with the blow at 0.92, hit 0.4 s, fall 1.2 s).
Each one-shot is keyed in four beats: anticipation (eases out into a held wind-up), commit (eases in, so the blow
lands at full speed), impact (a short overshoot past the pose), follow-through (settles; the tail is on a spring)."""
import math, os, sys
sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
import rigpose as rp
from clipsets.quad import cyc, gait, span, TAU

SPRING = (3.0, 0.3)  # a short, stiff tail: quick to swing, quick to settle
LOOP = 4.8


# --- idles ----------------------------------------------------------------------------------------------------------
def idle_paw(t):
    w = span(t, 1.2, 3.6)
    ph = TAU * (t % LOOP - 1.2) / 1.2  # two scrapes
    return {"body": [0.006 * w, 0.003 * cyc(t, 2.4), -2.5 * w], "spine": [1.2 * cyc(t, 2.4)],
            "neck": [-9 * w, 3 * cyc(t, 4.8)], "head": [-10 * w + 3 * w * math.sin(ph), 4 * cyc(t, 4.8, 0.2)],
            "fr": [0, 0.04 * math.sin(ph) * w, 0.028 * max(0.0, math.cos(ph)) * w],
            "tail": [10 * w, 14 * cyc(t, 1.2) * w, 0]}


def idle_whet(t):
    w = span(t, 0.6, 4.0)
    sw = math.sin(TAU * (t % LOOP - 0.6) / 1.1333)  # three sweeps
    return {"body": [0.004 * w, 0.003 * cyc(t, 2.4) - 0.006 * w, -3 * w], "spine": [1.2 * cyc(t, 2.4), 3 * sw * w],
            "neck": [-13 * w, 9 * sw * w], "head": [-12 * w, 16 * sw * w, 5 * sw * w], "tail": [4, 10 * cyc(t, 2.4), 0]}


def idle_guard(t):
    look, snort = cyc(t, 4.8), span(t, 3.0, 3.7)
    return {"body": [0, 0.003 * cyc(t, 2.4), snort, 0, 1.2 * look, 0.006 * look], "spine": [1.5 * cyc(t, 2.4)],
            "neck": [2 + 4 * snort, 12 * look], "head": [2 + 8 * snort, 10 * cyc(t, 4.8, -0.06)],
            "tail": [6, 16 * cyc(t, 1.6), 4]}


# --- runs -----------------------------------------------------------------------------------------------------------
def run_charge(t):  # a gallop with the head down and the horn out in front, tail up stiff
    return gait(t, 0.56, {"hl": 0.0, "hr": 0.12, "fl": 0.5, "fr": 0.62}, 0.4, 0.075, 0.055,
                lambda c: {"body": [0, 0.012 + 0.012 * math.cos(TAU * c), -3 + 3.5 * math.sin(TAU * c)],
                           "spine": [4 * math.sin(TAU * c + 0.6)], "neck": [-9 - 3 * math.sin(TAU * c)],
                           "head": [-9 + 3 * math.sin(TAU * c + 0.4)], "tail": [28, 6 * math.sin(TAU * c), -6]})


def run_trot(t):  # a rhino's working pace: diagonal pairs, the back level, the head nodding
    return gait(t, 0.5, {"hl": 0.0, "fr": 0.02, "hr": 0.5, "fl": 0.52}, 0.46, 0.06, 0.04,
                lambda c: {"body": [0, 0.01 * abs(math.cos(TAU * c)), 0, 0, 2 * math.sin(TAU * c)],
                           "neck": [-3 + 1.5 * math.cos(2 * TAU * c)], "head": [-2 + 2 * math.cos(2 * TAU * c + 0.5), -2 * math.sin(TAU * c)],
                           "tail": [14, 10 * math.sin(TAU * c), 4]})


def walk_heavy(t):  # the game's pace (about 0.4 of its length a second): four beats, back left, front left, back right,
    # front right, each foot down for 62 % of the stride; it rolls onto the planted side, dips at each footfall, its
    # head nods against the dip and its tail swishes
    return gait(t, 0.75, {"hl": 0.0, "fl": 0.25, "hr": 0.5, "fr": 0.75}, 0.62, 0.09, 0.042,
                lambda c: {"body": [0, -0.003 + 0.005 * math.cos(2 * TAU * c + 0.5), 0.8 * math.sin(2 * TAU * c), 1.5 * math.sin(TAU * c + 0.4),
                                    2.2 * math.sin(TAU * c + 0.4), 0.005 * math.sin(TAU * c + 0.4)],
                           "spine": [0, 2.5 * math.sin(TAU * c + 1.2)], "neck": [-4 + 2 * math.cos(2 * TAU * c + 0.9), -1.5 * math.sin(TAU * c + 0.4)],
                           "head": [-2 + 2.5 * math.cos(2 * TAU * c + 1.5), -2 * math.sin(TAU * c + 0.4)],
                           "tail": [6, 12 * math.sin(TAU * c), 4]})


def run_canter(t):  # a rolling three-beat canter: the whole body rocks like a boat
    return gait(t, 0.66, {"hl": 0.0, "hr": 0.3, "fl": 0.33, "fr": 0.62}, 0.45, 0.07, 0.05,
                lambda c: {"body": [0, 0.014 + 0.012 * math.cos(TAU * c + 0.4), 4.5 * math.sin(TAU * c)],
                           "spine": [3 * math.sin(TAU * c + 0.5)], "neck": [-4 - 4 * math.sin(TAU * c)],
                           "head": [-3 + 3 * math.sin(TAU * c + 0.5)], "tail": [18, 8 * math.sin(TAU * c), 0]})


# --- attacks (the blow at 0.44) ------------------------------------------------------------------------------------------
ATTACKS = {
    "attack_gore": ("Horn gore", "Rocks back with its head low, then drives forward and rips its horn up through the target.", 0.95, [
        (0.0, {}),
        (0.18, {"body": [-0.035, -0.012, -4], "neck": [-13], "head": [-15], "tail": [18], "fr": [0, -0.02, 0]}, "out"),
        (0.30, {"body": [-0.04, -0.014, -5], "neck": [-15], "head": [-17], "tail": [22], "fr": [0, -0.02, 0]}),
        (0.44, {"body": [0.06, 0.004, 6], "spine": [4], "neck": [15], "head": [24], "fl": [0, 0.05, 0], "fr": [0, 0.04, 0], "tail": [30, 0, -8]}, "in"),
        (0.52, {"body": [0.065, 0.006, 7], "spine": [5], "neck": [18], "head": [31], "fl": [0, 0.05, 0], "fr": [0, 0.04, 0], "tail": [34, 0, -10]}, "out"),
        (0.72, {"body": [0.03, 0, 1], "neck": [4], "head": [5], "fl": [0, 0.025, 0], "fr": [0, 0.02, 0], "tail": [10]}),
        (0.95, {})]),
    "attack_toss": ("Horn toss", "Scoops its horn under the target and heaves its head and forefeet up, flinging it skyward.", 0.95, [
        (0.0, {}),
        (0.16, {"body": [0, -0.022, -7], "neck": [-17], "head": [-20], "tail": [14]}, "out"),
        (0.30, {"body": [0.02, -0.026, -8], "neck": [-19], "head": [-24], "tail": [18]}),
        (0.44, {"body": [0.03, 0.018, 13], "spine": [6], "carry": [1, 1, 0, 0], "fl": [0, 0.01, 0.03], "fr": [0, 0.02, 0.045], "neck": [18], "head": [30], "tail": [32, 0, -10]}, "in"),
        (0.53, {"body": [0.03, 0.022, 15], "spine": [7], "carry": [1, 1, 0, 0], "fl": [0, 0.01, 0.035], "fr": [0, 0.02, 0.05], "neck": [20], "head": [37], "tail": [36, 0, -12]}, "out"),
        (0.70, {"body": [0.03, -0.012, -3], "fl": [0, 0.03, 0], "fr": [0, 0.03, 0], "neck": [-4], "head": [2], "tail": [12]}, "in"),
        (0.95, {})]),
    "attack_slam": ("Shoulder slam", "Sidesteps to load its weight, then throws its armoured shoulder into the target.", 0.95, [
        (0.0, {}),
        (0.18, {"body": [-0.01, -0.01, 0, 9, -4, -0.03], "head": [0, 10], "tail": [10, -20]}, "out"),
        (0.30, {"body": [-0.012, -0.012, 0, 11, -5, -0.035], "head": [0, 12], "tail": [10, -24]}),
        (0.44, {"body": [0.04, 0, 0, -15, 9, 0.065], "spine": [0, -6], "head": [-5, -12, 6], "fl": [0.05, 0.03, 0], "hl": [0.03, 0.01, 0], "tail": [14, 30]}, "in"),
        (0.52, {"body": [0.042, 0.002, 0, -17, 10, 0.07], "spine": [0, -7], "head": [-6, -15, 8], "fl": [0.05, 0.03, 0], "hl": [0.03, 0.01, 0], "tail": [14, 36]}, "out"),
        (0.95, {})]),
}

# --- power moves (the blow at 0.92) --------------------------------------------------------------------------------------
POWERS = {
    "power_quake": ("Crystal quake", "Coils, rears up onto its hind legs and crashes both forefeet into the ground.", 1.6, [
        (0.0, {}),
        (0.28, {"body": [-0.02, -0.03, -4], "neck": [-8], "head": [-8], "tail": [-6]}, "out"),
        (0.60, {"body": [-0.035, 0.02, 25], "spine": [8], "carry": [1, 1, 0, 0], "fl": [0, 0, 0.045], "fr": [0, -0.015, 0.03], "neck": [9], "head": [12], "tail": [30]}, "out"),
        (0.80, {"body": [-0.035, 0.024, 28], "spine": [9], "carry": [1, 1, 0, 0], "fl": [0, -0.01, 0.04], "fr": [0, 0.005, 0.05], "neck": [11], "head": [17], "tail": [34, 8]}),
        (0.92, {"body": [0.03, -0.032, -8], "spine": [-5], "fl": [0, 0.05, 0], "fr": [0, 0.05, 0], "neck": [-11], "head": [-9], "tail": [42, 0, 10]}, "in"),
        (1.02, {"body": [0.03, -0.016, -3], "spine": [-2], "fl": [0, 0.05, 0], "fr": [0, 0.05, 0], "neck": [-4], "head": [-2], "tail": [24]}, "out"),
        (1.30, {"body": [0.015, -0.004, 0], "fl": [0, 0.025, 0], "fr": [0, 0.025, 0], "head": [3]}),
        (1.6, {})]),
    "power_charge": ("Avalanche charge", "Paws the ground twice, coils back, then explodes forward and sweeps its horn across.", 1.6, [
        (0.0, {}),
        (0.16, {"body": [-0.01, -0.008, -3], "neck": [-10], "head": [-12], "fr": [0, 0.03, 0.03]}, "out"),
        (0.28, {"body": [-0.015, -0.01, -4], "neck": [-12], "head": [-14], "fr": [0, -0.035, 0, 1]}, "in"),
        (0.40, {"body": [-0.02, -0.01, -4], "neck": [-12], "head": [-13], "fr": [0, 0.03, 0.03]}, "out"),
        (0.52, {"body": [-0.03, -0.014, -5], "neck": [-14], "head": [-16], "fr": [0, -0.035, 0, 1], "tail": [20]}, "in"),
        (0.68, {"body": [-0.05, -0.02, -6], "neck": [-16], "head": [-18, -14], "fr": [0, -0.02, 0], "tail": [28]}, "out"),
        (0.92, {"body": [0.11, 0, 4], "spine": [4, 6], "neck": [14, 8], "head": [24, 14], "fl": [0, 0.1, 0], "fr": [0, 0.085, 0], "hl": [0, 0.075, 0], "hr": [0, 0.09, 0], "tail": [36, 0, -10]}, "in"),
        (1.02, {"body": [0.115, 0.004, 5], "spine": [5, 9], "neck": [17, 12], "head": [31, 22], "fl": [0, 0.1, 0], "fr": [0, 0.085, 0], "hl": [0, 0.075, 0], "hr": [0, 0.09, 0], "tail": [40]}, "out"),
        (1.30, {"body": [0.06, 0, 1], "head": [6, 6], "fl": [0, 0.05, 0], "fr": [0, 0.04, 0], "hl": [0, 0.04, 0], "hr": [0, 0.045, 0]}),
        (1.6, {})]),
    "power_stomp": ("Earthshaker", "Stamps its left forefoot, then its right, then rears and brings both down together.", 1.6, [
        (0.0, {}),
        (0.20, {"body": [0, 0.004, 2, 0, 4, -0.01], "fl": [0, 0.01, 0.06], "head": [4, -6]}, "out"),
        (0.32, {"body": [0, -0.012, -2, 0, -2, 0.004], "fl": [0, 0.02, 0], "head": [-6, -4]}, "in"),
        (0.50, {"body": [0, 0.004, 2, 0, -4, 0.01], "fl": [0, 0.02, 0], "fr": [0, 0.01, 0.06], "head": [4, 6]}, "out"),
        (0.62, {"body": [0, -0.012, -2, 0, 2, -0.004], "fl": [0, 0.02, 0], "fr": [0, 0.02, 0], "head": [-6, 4]}, "in"),
        (0.80, {"body": [-0.03, 0.02, 22], "spine": [7], "carry": [1, 1, 0, 0], "fl": [0, 0, 0.04], "fr": [0, 0, 0.04], "neck": [8], "head": [14], "tail": [30]}, "out"),
        (0.92, {"body": [0.02, -0.034, -9], "spine": [-5], "fl": [0, 0.045, 0], "fr": [0, 0.045, 0], "neck": [-12], "head": [-10], "tail": [40, 0, 10]}, "in"),
        (1.03, {"body": [0.02, -0.016, -3], "fl": [0, 0.045, 0], "fr": [0, 0.045, 0], "head": [-2], "tail": [20]}, "out"),
        (1.6, {})]),
    # the Rhino's own (its spell, Horn Lance: light gathers on its lowered horn from 0.2 s, the beam leaves it at 0.86,
    # lands at 0.92 and holds to 1.2)
    "power_lance": ("Horn lance", "Lowers its head and holds it there while the light gathers on its horn; then a short hard thrust, and it braces behind the beam.", 1.6, [
        (0.0, {}),
        (0.22, {"body": [-0.01, -0.012, -3], "neck": [-10], "head": [-14], "tail": [8]}, "out"),
        (0.80, {"body": [-0.035, -0.018, -5], "spine": [-3], "neck": [-14], "head": [-20], "tail": [20, 6]}, "out"),
        (0.89, {"body": [0.045, -0.02, -4], "spine": [-2], "neck": [-8], "head": [-13], "tail": [38, 0, 8]}, "in"),
        (0.97, {"body": [0.034, -0.016, -3], "spine": [-2], "neck": [-7], "head": [-10], "tail": [22]}, "out"),
        (1.20, {"body": [0.03, -0.014, -3], "spine": [-2], "neck": [-7], "head": [-11], "tail": [14]}),
        (1.42, {"body": [0.01, -0.004, 0], "head": [-3], "tail": [6]}),
        (1.6, {})]),
    # the Lava Rhino's own (its spell, Magma Eruption: lava cracks race from under its chest at 0.82 s and the ground
    # erupts under the target at 0.92): its slam lands early, where the cracks start
    "power_magma": ("Magma slam", "Rears, hangs, and drives both forefeet into the ground; it stays down, braced, while the earth splits ahead of it.", 1.6, [
        (0.0, {}),
        (0.24, {"body": [-0.02, -0.03, -4], "neck": [-8], "head": [-8], "tail": [-6]}, "out"),
        (0.52, {"body": [-0.035, 0.02, 25], "spine": [8], "carry": [1, 1, 0, 0], "fl": [0, 0, 0.045], "fr": [0, -0.015, 0.03], "neck": [9], "head": [12], "tail": [30]}, "out"),
        (0.70, {"body": [-0.035, 0.024, 28], "spine": [9], "carry": [1, 1, 0, 0], "fl": [0, -0.01, 0.04], "fr": [0, 0.005, 0.05], "neck": [11], "head": [17], "tail": [34, 8]}),
        (0.82, {"body": [0.03, -0.034, -9], "spine": [-5], "fl": [0, 0.05, 0], "fr": [0, 0.05, 0], "neck": [-12], "head": [-10], "tail": [42, 0, 10]}, "in"),
        (0.92, {"body": [0.03, -0.022, -5], "spine": [-3], "fl": [0, 0.05, 0], "fr": [0, 0.05, 0], "neck": [-8], "head": [-6], "tail": [26]}, "out"),
        (1.25, {"body": [0.028, -0.02, -5], "spine": [-3], "fl": [0, 0.05, 0], "fr": [0, 0.05, 0], "neck": [-8], "head": [-5], "tail": [14]}),
        (1.6, {})]),
    # the Crystal Rhino's own (its spell, Prism Beam: lights circle into the horn from 0.2 s, the beam leaves it at 0.86,
    # lands at 0.92 and holds to 1.2)
    "power_prism": ("Prism beam", "Dips, then lifts its horn high as the light gathers; drives it level at the target and holds, braced, while the beam burns.", 1.6, [
        (0.0, {}),
        (0.20, {"body": [-0.008, -0.01, -2], "neck": [-6], "head": [-8]}, "out"),
        (0.55, {"body": [-0.028, 0.004, 5], "spine": [3], "neck": [12], "head": [20], "tail": [18]}, "out"),
        (0.80, {"body": [-0.04, 0.006, 7], "spine": [4], "neck": [15], "head": [26, 0, 4], "tail": [26, 6]}),
        (0.89, {"body": [0.045, -0.022, -5], "spine": [-3], "neck": [-10], "head": [-22], "tail": [40, 0, 8]}, "in"),
        (0.97, {"body": [0.034, -0.016, -3], "spine": [-2], "neck": [-8], "head": [-17], "tail": [22]}, "out"),
        (1.20, {"body": [0.03, -0.014, -3], "spine": [-2], "neck": [-8], "head": [-19], "tail": [14]}),
        (1.42, {"body": [0.01, -0.004, 0], "head": [-4], "tail": [6]}),
        (1.6, {})]),
}

HITS = {
    "hit_brace": ("Brace", "Too heavy to throw: it takes the blow with a grunt, its head jolting aside, and plants itself.", 0.4, [
        (0.0, {}),
        (0.07, {"body": [-0.02, -0.008, 2, 3, -3], "neck": [4, 6], "head": [7, 9, 5], "tail": [8, -18]}, "out"),
        (0.20, {"body": [-0.008, -0.004, -1, -1, 1], "head": [-3, -5, -3], "tail": [4, 10]}),
        (0.4, {})]),
    "hit_stagger": ("Stagger", "Knocked off line, it lurches a step sideways with its legs braced wide.", 0.4, [
        (0.0, {}),
        (0.08, {"body": [-0.012, -0.012, 0, -7, 9, 0.035], "neck": [0, -10], "head": [2, -9, 7], "fl": [0.03, 0, 0], "tail": [0, 22]}, "out"),
        (0.24, {"body": [-0.006, -0.008, 0, -3, 4, 0.02], "fl": [0.035, 0, 0], "hl": [0.02, 0, 0], "head": [0, 6, -4]}),
        (0.4, {})]),
}

FALLS = {
    "fall_crash": ("Crash", "Its forelegs buckle first and its chin hits the ground, then its hindquarters thump down.", 1.2, [
        (0.0, {}),
        (0.20, {"body": [0, 0.004, 3], "head": [8]}, "out"),
        (0.55, {"body": [0.01, -0.075, -13], "spine": [-4], "neck": [2], "head": [8], "tail": [10]}, "in"),
        (0.63, {"body": [0.01, -0.068, -11], "neck": [4], "head": [12]}, "out"),
        (0.95, {"body": [0.01, -0.105, -5, 0, 6], "spine": [-3], "neck": [5], "head": [9, 6, 8], "tail": [-10, 14]}, "in"),
        (1.2, {"body": [0.01, -0.108, -5, 0, 7], "spine": [-3], "neck": [6], "head": [11, 8, 10], "tail": [-12, 16]}, "out")]),
    "fall_topple": ("Topple", "Sways, then goes over onto its side like a felled tree, bouncing once.", 1.2, [
        (0.0, {}),
        (0.25, {"body": [0, 0, 0, 0, -5], "head": [5, 0, -6]}, "out"),
        (0.85, {"root": [88, 0.17, 0, 0], "fl": [0, -0.02, 0.04], "fr": [0, -0.02, 0.05], "hl": [0, 0.02, 0.04], "hr": [0, 0.02, 0.05], "neck": [-6], "head": [-10], "tail": [-10, 20]}, "in"),
        (0.95, {"root": [83, 0.17, 0, 0], "fl": [0, -0.02, 0.05], "fr": [0, -0.02, 0.06], "hl": [0, 0.02, 0.05], "hr": [0, 0.02, 0.06], "neck": [-4], "head": [-6], "tail": [-6, 24]}, "out"),
        (1.2, {"root": [88, 0.17, 0, 0], "fl": [0, -0.03, 0.06], "fr": [0, -0.03, 0.07], "hl": [0, 0.03, 0.06], "hr": [0, 0.03, 0.07], "neck": [-8], "head": [-14], "tail": [-10, 25]}, "in")]),
}

WINS = {
    "win_salute": ("Horn salute", "Dips its head, then rears and tosses its horn at the sky twice.", 1.6, [
        (0.0, {}),
        (0.28, {"body": [-0.01, -0.02, -4], "neck": [-8], "head": [-10]}, "out"),
        (0.52, {"body": [-0.02, 0.015, 16], "spine": [6], "carry": [1, 1, 0, 0], "fl": [0, 0, 0.03], "fr": [0, 0.01, 0.04], "neck": [14], "head": [28], "tail": [30]}, "in"),
        (0.74, {"body": [-0.02, 0.012, 13], "spine": [5], "carry": [1, 1, 0, 0], "fl": [0, 0.005, 0.03], "fr": [0, 0.005, 0.035], "neck": [6], "head": [10], "tail": [26]}),
        (0.94, {"body": [-0.02, 0.016, 17], "spine": [6], "carry": [1, 1, 0, 0], "fl": [0, 0.01, 0.04], "fr": [0, 0, 0.03], "neck": [15], "head": [31], "tail": [32]}, "in"),
        (1.2, {"body": [0, -0.014, -3], "fl": [0, 0.02, 0], "fr": [0, 0.02, 0], "head": [-2], "tail": [12]}, "in"),
        (1.6, {"body": [0, 0.004, 3], "spine": [3], "neck": [8], "head": [8], "fl": [0, 0.02, 0], "fr": [0, 0.02, 0], "tail": [20, 0, 10]}, "out")]),
    "win_stomp": ("Victory stomp", "Stamps each forefoot in turn with its head swinging, then stands tall and snorts.", 1.6, [
        (0.0, {}),
        (0.18, {"body": [0, 0.004, 2, 0, 4, -0.01], "fl": [0, 0.01, 0.055], "head": [6, -10]}, "out"),
        (0.30, {"body": [0, -0.01, -2, 0, -2, 0.004], "fl": [0, 0.015, 0], "head": [-5, -6]}, "in"),
        (0.50, {"body": [0, 0.004, 2, 0, -4, 0.01], "fl": [0, 0.015, 0], "fr": [0, 0.01, 0.055], "head": [6, 10]}, "out"),
        (0.62, {"body": [0, -0.01, -2, 0, 2, -0.004], "fl": [0, 0.015, 0], "fr": [0, 0.015, 0], "head": [-5, 6]}, "in"),
        (0.82, {"body": [0, 0.004, 2, 0, 4, -0.01], "fl": [0, 0.01, 0.055], "fr": [0, 0.015, 0], "head": [6, -8]}, "out"),
        (0.94, {"body": [0, -0.01, -2, 0, -2, 0.004], "fl": [0, 0.015, 0], "fr": [0, 0.015, 0], "head": [-5, -4]}, "in"),
        (1.6, {"body": [0, 0.005, 4], "spine": [3], "neck": [9], "head": [10], "fl": [0, 0.015, 0], "fr": [0, 0.015, 0], "tail": [24, 0, 10]}, "out")]),
    "win_proud": ("Proud snort", "Draws itself up, chest out and horn high, and looks slowly over its beaten foes.", 1.6, [
        (0.0, {}),
        (0.35, {"body": [0, 0.005, 4], "spine": [4], "neck": [10, -10], "head": [10, -14], "tail": [22, -10, 8]}, "out"),
        (0.95, {"body": [0, 0.006, 5], "spine": [4], "neck": [11, 10], "head": [11, 16], "tail": [24, 12, 8]}),
        (1.25, {"body": [0, 0.002, 2], "spine": [2], "neck": [4], "head": [-4], "tail": [16]}, "in"),
        (1.6, {"body": [0, 0.005, 4], "spine": [3], "neck": [9], "head": [9], "tail": [22, 0, 10]}, "over")]),
}

CLIPS = {
    "idle_paw": ("Snort and paw", "idle", "Head low, it scrapes a forefoot back through the dirt twice, tail flicking.", LOOP, idle_paw, True),
    "idle_whet": ("Horn whet", "idle", "Lowers its head and grinds its horn from side to side on the ground, then lifts it.", LOOP, idle_whet, True),
    "idle_guard": ("Sentinel", "idle", "Stands heavy and square, breathing slow, turning its head across the field; snorts once.", LOOP, idle_guard, True),
    "walk_heavy": ("Heavy walk", "run", "The game's pace: four slow beats, rolling onto each planted foot, the head nodding.", 0.75, walk_heavy, True),
    "run_charge": ("Charge", "run", "A gallop with the head down and the horn out in front, tail held stiff.", 0.56, run_charge, True),
    "run_trot": ("Heavy trot", "run", "Diagonal pairs, the back level, the head nodding with each beat.", 0.5, run_trot, True),
    "run_canter": ("Rolling canter", "run", "A three-beat canter: the whole body rocks like a boat.", 0.66, run_canter, True),
}
for kind, table in (("attack", ATTACKS), ("power", POWERS), ("hit", HITS), ("fall", FALLS), ("win", WINS)):
    for k, (name, desc, secs, keys) in table.items():
        CLIPS[k] = (name, kind, desc, secs, rp.keyed(keys), False)


# --- the Lava Rhino's Caldera Crash, a staged power attack (STATION-271) ---------------------------------------------
# HudRumble plays it over the battle in place of the ★★★ flipbook, at the film's beats: 6 s, the crash at 3.417 s
# (frame 82 of 144 at 24 a second), so the server's timing (PowerFlipbooks.timing) holds. The clip stays on its spot:
# the game moves the animal (the charge from 1.45 s, the leap from 2.9 s, the hop home from 5.06 s), so the clip only
# winds up, gallops, tucks, crashes and braces. Its spell (Spells/Rhino.luau, creature_rhino_lava_forge@caldera) is
# the fire round it.
CALDERA = 6.0
CALDERA_A = [  # head low, a scrape, the rear with a bellow, both forefeet stamped down
    (0.0, {}),
    (0.30, {"body": [-0.01, -0.012, -3], "neck": [-10], "head": [-13], "tail": [10]}, "out"),
    (0.42, {"body": [-0.012, -0.012, -3], "neck": [-11], "head": [-14], "fr": [0, 0.035, 0.035], "tail": [12]}, "out"),
    (0.54, {"body": [-0.015, -0.014, -4], "neck": [-12], "head": [-15], "fr": [0, -0.04, 0, 1], "tail": [16]}, "in"),
    (0.80, {"body": [-0.02, -0.02, -5], "neck": [-12], "head": [-14], "tail": [14]}, "out"),
    (1.08, {"body": [-0.035, 0.024, 28], "spine": [9], "carry": [1, 1, 0, 0], "fl": [0, -0.01, 0.04], "fr": [0, 0.005, 0.05],
            "neck": [11], "head": [17], "tail": [34, 8]}, "out"),
    (1.20, {"body": [-0.035, 0.026, 29], "spine": [9], "carry": [1, 1, 0, 0], "fl": [0, -0.01, 0.045], "fr": [0, 0.005, 0.05],
            "neck": [13], "head": [20], "tail": [36, 8]}),
    (1.30, {"body": [0.028, -0.026, -7], "spine": [-4], "fl": [0, 0.045, 0], "fr": [0, 0.045, 0], "neck": [-12], "head": [-10],
            "tail": [42, 0, 10]}, "in"),
    (1.45, {"body": [0.02, -0.018, -6], "spine": [-3], "fl": [0, 0.04, 0], "fr": [0, 0.04, 0], "neck": [-11], "head": [-12],
            "tail": [30]}, "out"),
]
CALDERA_C = [  # the crouch, the leap, the crash, the brace, the roar and the hop home
    (2.86, {"body": [0, -0.035, 4], "spine": [-3], "neck": [-12], "head": [-14], "hl": [0, -0.03, 0], "hr": [0, -0.03, 0],
            "tail": [24]}),
    (2.98, {"body": [0.02, 0.01, 10], "spine": [6], "carry": [1, 1, 1, 1], "fl": [0, 0.07, 0.07], "fr": [0, 0.06, 0.08],
            "hl": [0, -0.08, 0.03], "hr": [0, -0.07, 0.04], "neck": [-6], "head": [-10], "tail": [30]}, "in"),
    (3.20, {"body": [0.02, 0.01, -6], "spine": [2], "carry": [1, 1, 1, 1], "fl": [0, 0.085, 0.07], "fr": [0, 0.085, 0.08],
            "hl": [0, -0.04, 0.08], "hr": [0, -0.03, 0.09], "neck": [-14], "head": [-16], "tail": [36]}),
    (3.417, {"body": [0.03, -0.03, -9], "spine": [-5], "fl": [0, 0.05, 0], "fr": [0, 0.05, 0], "neck": [-11], "head": [-10],
             "tail": [46, 0, 10]}, "in"),
    (3.62, {"body": [0.03, -0.031, -9], "spine": [-5], "fl": [0, 0.05, 0], "fr": [0, 0.05, 0], "neck": [-11], "head": [-11],
            "tail": [40, 0, 10]}),
    (4.10, {"body": [0.02, -0.02, -4], "spine": [-2], "fl": [0, 0.05, 0], "fr": [0, 0.05, 0], "neck": [-6], "head": [-4],
            "tail": [20]}, "out"),
    (4.62, {"body": [0, 0.012, 9], "spine": [4], "fl": [0, 0.05, 0], "fr": [0, 0.05, 0], "neck": [14], "head": [24],
            "tail": [30, 0, 8]}, "out"),
    (4.95, {"body": [0, 0.004, 3], "spine": [1], "fl": [0, 0.03, 0], "fr": [0, 0.03, 0], "neck": [4], "head": [5], "tail": [16]}),
    (5.06, {"body": [-0.01, -0.025, -2], "fl": [0, 0.03, 0], "fr": [0, 0.03, 0], "neck": [-3], "head": [-4], "tail": [14]}, "out"),
    (5.16, {"body": [-0.01, 0.01, 6], "carry": [1, 1, 1, 1], "fl": [0, 0.04, 0.05], "fr": [0, 0.04, 0.05], "hl": [0, -0.03, 0.04],
            "hr": [0, -0.03, 0.04], "neck": [4], "head": [6], "tail": [26]}, "in"),
    (5.44, {"body": [-0.01, 0.01, 2], "carry": [1, 1, 1, 1], "fl": [0, 0.0, 0.04], "fr": [0, 0.0, 0.04], "hl": [0, -0.01, 0.04],
            "hr": [0, -0.01, 0.04], "neck": [2], "head": [2], "tail": [22]}),
    (5.54, {"body": [0, -0.022, -3], "neck": [-4], "head": [-4], "tail": [12]}, "in"),
    (CALDERA, {}),
]
_caldera_a, _caldera_c = rp.keyed(CALDERA_A), rp.keyed(CALDERA_C)


def caldera_gallop(t):  # run_charge, longer and faster: head down, horn out, about 22 studs a second on the spot
    return gait(t, 0.42, {"hl": 0.0, "hr": 0.1, "fl": 0.5, "fr": 0.6}, 0.4, 0.085, 0.06,
                lambda c: {"body": [0.01, 0.012 + 0.012 * math.cos(TAU * c), -3 + 3 * math.sin(TAU * c)],
                           "spine": [3.5 * math.sin(TAU * c + 0.6)], "neck": [-12 - 3 * math.sin(TAU * c)],
                           "head": [-12 + 3 * math.sin(TAU * c + 0.4)], "tail": [30, 6 * math.sin(TAU * c), -6]})


def _mix(a, b, w):
    out = {}
    for k in set(a) | set(b):
        va, vb = list(a.get(k, [])), list(b.get(k, []))
        m = max(len(va), len(vb))
        va += [0.0] * (m - len(va))
        vb += [0.0] * (m - len(vb))
        out[k] = [x + (y - x) * w for x, y in zip(va, vb)]
    return out


def _charged(a, c, t, lead=2.72, until=2.86):  # a ★★★ in three parts: its opening `a` to 1.45, this gallop, and its
    # finish `c` from `until` (blended in from `lead`)
    if t < 1.45:
        return a(t)
    if t >= until:
        return c(t)
    pose = _mix(a(1.45), caldera_gallop(t - 1.45), rp.ease((t - 1.45) / 0.16))
    return _mix(pose, c(until), rp.ease((t - lead) / 0.14)) if t > lead else pose


def _bellow(pose, shake):  # its head shaking with a bellow
    if shake:
        head = (list(pose.get("head", [])) + [0.0, 0.0, 0.0])[:3]
        head[1] += shake
        head[2] += 0.5 * shake
        pose["head"] = head
    return pose


def power_caldera(t):  # (the bellow as it rears, and the roar after)
    return _bellow(_charged(_caldera_a, _caldera_c, t),
                   6 * span(t, 0.95, 1.25, CALDERA) * math.sin(TAU * 6 * t) + 5 * span(t, 4.45, 4.9, CALDERA) * math.sin(TAU * 5 * t))


CLIPS["power_caldera"] = ("Caldera crash", "power", "Bellows and rears in a ring of fire, stamps, charges head-down, leaps "
                          "and crashes both forefeet into the foes; braces, roars, and hops back home.", CALDERA,
                          power_caldera, False)


def _home(t0, end):  # Caldera Crash's crouch, hop back home and landing, from `t0`, then its rest pose at `end`
    return [
        (t0, {"body": [-0.01, -0.025, -2], "fl": [0, 0.03, 0], "fr": [0, 0.03, 0], "neck": [-3], "head": [-4], "tail": [14]}, "out"),
        (t0 + 0.10, {"body": [-0.01, 0.01, 6], "carry": [1, 1, 1, 1], "fl": [0, 0.04, 0.05], "fr": [0, 0.04, 0.05],
                     "hl": [0, -0.03, 0.04], "hr": [0, -0.03, 0.04], "neck": [4], "head": [6], "tail": [26]}, "in"),
        (t0 + 0.38, {"body": [-0.01, 0.01, 2], "carry": [1, 1, 1, 1], "fl": [0, 0.0, 0.04], "fr": [0, 0.0, 0.04],
                     "hl": [0, -0.01, 0.04], "hr": [0, -0.01, 0.04], "neck": [2], "head": [2], "tail": [22]}),
        (t0 + 0.48, {"body": [0, -0.022, -3], "neck": [-4], "head": [-4], "tail": [12]}, "in"),
        (end, {}),
    ]


CINDER = 2.0
_cinder = rp.keyed([  # (STATION-272) rocks back with its head low; the charge is cinder_dash; hooks its horn up on the hit
    (0.0, {}),
    (0.18, {"body": [-0.035, -0.012, -4], "neck": [-13], "head": [-15], "tail": [18], "fr": [0, -0.02, 0]}, "out"),
    (0.30, {"body": [-0.04, -0.014, -5], "neck": [-15], "head": [-17], "tail": [22], "fr": [0, -0.02, 0]}),
    (0.70, {"body": [0.04, -0.01, -4], "neck": [-14], "head": [-16], "fl": [0, 0.04, 0], "tail": [30]}),
    (19 / 24, {"body": [0.07, 0.006, 7], "spine": [5], "neck": [16], "head": [28], "fl": [0, 0.05, 0], "fr": [0, 0.04, 0],
               "tail": [34, 0, -10]}, "in"),
    (0.90, {"body": [0.065, 0.006, 7], "spine": [5], "neck": [18], "head": [31], "fl": [0, 0.05, 0], "fr": [0, 0.04, 0],
            "tail": [36, 0, -10]}, "out"),
    (1.15, {"body": [0.03, -0.01, -2], "neck": [-4], "head": [-6], "fl": [0, 0.03, 0], "fr": [0, 0.03, 0], "tail": [16]}),
] + _home(1.26, CINDER))


def cinder_dash(t):  # caldera_gallop, shorter and quicker: a burst of a charge
    return gait(t, 0.3, {"hl": 0.0, "hr": 0.1, "fl": 0.5, "fr": 0.6}, 0.4, 0.11, 0.07,
                lambda c: {"body": [0.015, 0.012 + 0.012 * math.cos(TAU * c), -4 + 3 * math.sin(TAU * c)],
                           "spine": [3.5 * math.sin(TAU * c + 0.6)], "neck": [-14 - 3 * math.sin(TAU * c)],
                           "head": [-15 + 3 * math.sin(TAU * c + 0.4)], "tail": [32, 6 * math.sin(TAU * c), -6]})


def _burst(keyed, t):  # a ★ that charges in: the keyed clip, with cinder_dash between its keys at 0.3 and 0.7
    if t < 0.3 or t >= 0.7:
        return keyed(t)
    pose = _mix(keyed(0.3), cinder_dash(t - 0.3), rp.ease((t - 0.3) / 0.08))
    return _mix(pose, keyed(0.7), rp.ease((t - 0.62) / 0.08)) if t > 0.62 else pose


def power_cinder(t):
    return _burst(_cinder, t)


CLIPS["power_cinder"] = ("Cinder gore", "power", "Rocks back with its head low, bursts into a charge, hooks its horn up "
                         "through the foe; braces, and hops back home.", CINDER, power_cinder, False)


# --- the Crystal Rhino's staged power attacks (STATION-277) ----------------------------------------------------------
SPIRES = 2.0
CLIPS["power_spires"] = ("Crystal spires", "power", "Rears and drives both forefeet into the ground, and throws its horn up "
                         "as the spires break out under the foe; braces, and settles. It stays on its spot.", SPIRES, rp.keyed([
    (0.0, {}),
    (0.16, {"body": [-0.02, -0.03, -4], "neck": [-8], "head": [-8], "tail": [-6]}, "out"),
    (0.40, {"body": [-0.035, 0.022, 26], "spine": [8], "carry": [1, 1, 0, 0], "fl": [0, 0, 0.045], "fr": [0, -0.015, 0.03],
            "neck": [10], "head": [14], "tail": [32]}, "out"),
    (0.50, {"body": [-0.035, 0.024, 28], "spine": [9], "carry": [1, 1, 0, 0], "fl": [0, -0.01, 0.04], "fr": [0, 0.005, 0.05],
            "neck": [11], "head": [17], "tail": [34, 8]}),
    (0.60, {"body": [0.03, -0.026, -7], "spine": [-4], "fl": [0, 0.05, 0], "fr": [0, 0.05, 0], "neck": [-12], "head": [-10],
            "tail": [42, 0, 10]}, "in"),
    (0.70, {"body": [0.03, -0.02, -5], "spine": [-3], "fl": [0, 0.05, 0], "fr": [0, 0.05, 0], "neck": [-10], "head": [-12],
            "tail": [26]}, "out"),
    (19 / 24, {"body": [0.035, -0.012, 3], "spine": [3], "fl": [0, 0.05, 0], "fr": [0, 0.05, 0], "neck": [14], "head": [26],
               "tail": [32, 0, -8]}, "in"),
    (0.90, {"body": [0.035, -0.01, 4], "spine": [4], "fl": [0, 0.05, 0], "fr": [0, 0.05, 0], "neck": [17], "head": [31],
            "tail": [34, 0, -10]}, "out"),
    (1.30, {"body": [0.03, -0.014, -3], "spine": [-2], "fl": [0, 0.05, 0], "fr": [0, 0.05, 0], "neck": [-6], "head": [-6], "tail": [14]}),
    (1.70, {"body": [0.012, -0.004, 0], "fl": [0, 0.025, 0], "fr": [0, 0.025, 0], "head": [2], "tail": [6]}),
    (SPIRES, {})]), False)

SHATTER = 6.0
SHATTER_A = [  # grinds its horn on the ground from side to side as the crystal grows on it, scrapes a forefoot, coils back
    (0.0, {}),
    (0.28, {"body": [0.004, -0.008, -3], "spine": [0, 3], "neck": [-13, 9], "head": [-12, 16, 5], "tail": [6, 10]}, "out"),
    (0.58, {"body": [0.004, -0.008, -3], "spine": [0, -3], "neck": [-13, -9], "head": [-12, -16, -5], "tail": [6, -10]}),
    (0.88, {"body": [0.004, -0.008, -3], "spine": [0, 3], "neck": [-13, 9], "head": [-12, 16, 5], "tail": [6, 10]}),
    (1.04, {"body": [-0.01, -0.012, -3], "neck": [-11], "head": [-14], "fr": [0, 0.035, 0.035], "tail": [12]}, "out"),
    (1.16, {"body": [-0.015, -0.014, -4], "neck": [-12], "head": [-15], "fr": [0, -0.04, 0], "tail": [16]}, "in"),
    (1.32, {"body": [-0.04, -0.016, -5], "neck": [-15], "head": [-17], "fr": [0, -0.02, 0], "tail": [24]}, "out"),
    (1.45, {"body": [-0.045, -0.018, -6], "neck": [-16], "head": [-18], "fr": [0, -0.02, 0], "tail": [28]}),
]
SHATTER_C = [  # (it does not leap) hooks its horn up through them on the hit and holds it high; lowers it, salutes; home
    (3.24, {"body": [0.03, -0.014, -6], "neck": [-16], "head": [-18], "fl": [0, 0.04, 0], "fr": [0, 0.03, 0], "tail": [30]}),
    (82 / 24, {"body": [0.07, 0.006, 7], "spine": [5], "neck": [16], "head": [28], "fl": [0, 0.05, 0], "fr": [0, 0.04, 0],
               "tail": [34, 0, -10]}, "in"),
    (3.54, {"body": [0.068, 0.008, 8], "spine": [5], "neck": [18], "head": [32], "fl": [0, 0.05, 0], "fr": [0, 0.04, 0],
            "tail": [36, 0, -10]}, "out"),
    (4.05, {"body": [0.06, 0.004, 6], "spine": [4], "neck": [15], "head": [26], "fl": [0, 0.05, 0], "fr": [0, 0.04, 0], "tail": [24]}),
    (4.30, {"body": [0.03, -0.018, -4], "fl": [0, 0.04, 0], "fr": [0, 0.04, 0], "neck": [-8], "head": [-10], "tail": [12]}, "out"),
    (4.62, {"body": [0.0, 0.014, 15], "spine": [6], "carry": [1, 1, 0, 0], "fl": [0, 0.03, 0.03], "fr": [0, 0.04, 0.04],
            "neck": [14], "head": [28], "tail": [30, 0, 8]}, "out"),
    (4.95, {"body": [0, 0.004, 3], "spine": [1], "fl": [0, 0.03, 0], "fr": [0, 0.03, 0], "neck": [4], "head": [5], "tail": [16]}, "in"),
] + _home(5.06, SHATTER)
_shatter_a, _shatter_c = rp.keyed(SHATTER_A), rp.keyed(SHATTER_C)


def power_shatterhorn(t):  # (one long charge, the whole way; the bellow as it salutes)
    return _bellow(_charged(_shatter_a, _shatter_c, t, 3.10, 3.24), 5 * span(t, 4.45, 4.9, SHATTER) * math.sin(TAU * 5 * t))


CLIPS["power_shatterhorn"] = ("Shatterhorn", "power", "Grinds its horn on the ground as the crystal grows on it, scrapes a "
                              "forefoot, charges the whole way head-down and hooks its horn up through the foes; holds it "
                              "high, salutes, and hops back home.", SHATTER, power_shatterhorn, False)


# --- the Rhino's and the Earth Rhino's (STATION-279) ------------------------------------------------------------------
# the Rhino's ★: rocks back with its head low, charges (the battle carries it from 0.3 s), turns and throws its shoulder
# into the foe on the hit (attack_slam's); braces, and hops home
_shouldercharge = rp.keyed([
    (0.0, {}),
    (0.18, {"body": [-0.035, -0.012, -4], "neck": [-13], "head": [-15], "tail": [18], "fr": [0, -0.02, 0]}, "out"),
    (0.30, {"body": [-0.04, -0.014, -5], "neck": [-15], "head": [-17], "tail": [22], "fr": [0, -0.02, 0]}),
    (0.70, {"body": [0.02, -0.012, -2, 11, -5, -0.035], "neck": [-8], "head": [-6, 12], "fl": [0, 0.03, 0], "tail": [14, -24]}),
    (19 / 24, {"body": [0.06, 0, 0, -15, 9, 0.065], "spine": [0, -6], "head": [-5, -12, 6], "fl": [0.05, 0.05, 0], "fr": [0, 0.03, 0],
               "hl": [0.03, 0.02, 0], "tail": [14, 30]}, "in"),
    (0.90, {"body": [0.062, 0.002, 0, -17, 10, 0.07], "spine": [0, -7], "head": [-6, -15, 8], "fl": [0.05, 0.05, 0],
            "fr": [0, 0.03, 0], "hl": [0.03, 0.02, 0], "tail": [14, 36]}, "out"),
    (1.15, {"body": [0.03, -0.01, -2], "neck": [-4], "head": [-6], "fl": [0, 0.03, 0], "fr": [0, 0.03, 0], "tail": [16]}),
] + _home(1.26, 2.0))


def power_shouldercharge(t):
    return _burst(_shouldercharge, t)


STAMPEDE_A = [  # stamps its left forefoot, then its right (power_stomp's), throws its head up and bellows the herd in; coils
    (0.0, {}),
    (0.22, {"body": [0, 0.004, 2, 0, 4, -0.01], "fl": [0, 0.01, 0.06], "head": [4, -6]}, "out"),
    (0.34, {"body": [0, -0.012, -2, 0, -2, 0.004], "fl": [0, 0.02, 0], "head": [-6, -4]}, "in"),
    (0.54, {"body": [0, 0.004, 2, 0, -4, 0.01], "fl": [0, 0.02, 0], "fr": [0, 0.01, 0.06], "head": [4, 6]}, "out"),
    (0.66, {"body": [0, -0.012, -2, 0, 2, -0.004], "fl": [0, 0.02, 0], "fr": [0, 0.02, 0], "head": [-6, 4]}, "in"),
    (0.92, {"body": [-0.01, 0.01, 8], "spine": [4], "fl": [0, 0.02, 0], "fr": [0, 0.02, 0], "neck": [14], "head": [24],
            "tail": [30, 0, 8]}, "out"),
    (1.20, {"body": [-0.012, 0.012, 9], "spine": [4], "fl": [0, 0.02, 0], "fr": [0, 0.02, 0], "neck": [15], "head": [27],
            "tail": [32, 6, 8]}),
    SHATTER_A[-2], SHATTER_A[-1],  # (the coil back)
]
_stampede_a = rp.keyed(STAMPEDE_A)


def power_stampede(t):  # (Shatterhorn's charge the whole way, its horn hooked up through them, its salute and its hop home)
    return _bellow(_charged(_stampede_a, _shatter_c, t, 3.10, 3.24),
                   6 * span(t, 0.85, 1.25, 6.0) * math.sin(TAU * 6 * t) + 5 * span(t, 4.45, 4.9, 6.0) * math.sin(TAU * 5 * t))


# the Earth Rhino's ★: its head goes right down; it charges with its horn in the ground and heaves it up under the foe
# on the hit, forefeet off the ground (attack_toss's); comes down, and hops home
_upheaval = rp.keyed([
    (0.0, {}),
    (0.18, {"body": [-0.035, -0.022, -7], "neck": [-17], "head": [-20], "tail": [14]}, "out"),
    (0.30, {"body": [-0.04, -0.026, -8], "neck": [-19], "head": [-24], "tail": [18]}),
    (0.70, {"body": [0.03, -0.026, -8], "neck": [-19], "head": [-24], "fl": [0, 0.03, 0], "tail": [24]}),
    (19 / 24, {"body": [0.05, 0.018, 13], "spine": [6], "carry": [1, 1, 0, 0], "fl": [0, 0.03, 0.03], "fr": [0, 0.04, 0.045],
               "neck": [18], "head": [30], "tail": [32, 0, -10]}, "in"),
    (0.90, {"body": [0.05, 0.022, 15], "spine": [7], "carry": [1, 1, 0, 0], "fl": [0, 0.03, 0.035], "fr": [0, 0.04, 0.05],
            "neck": [20], "head": [37], "tail": [36, 0, -12]}, "out"),
    (1.10, {"body": [0.04, -0.012, -3], "fl": [0, 0.04, 0], "fr": [0, 0.04, 0], "neck": [-4], "head": [2], "tail": [12]}, "in"),
] + _home(1.26, 2.0))


def power_upheaval(t):
    return _burst(_upheaval, t)


SPLIT_A = [  # puts its horn to the ground and heaves it up, twice: the rocks come up with it; then its head goes down to charge
    (0.0, {}),
    (0.22, {"body": [0, -0.022, -7], "neck": [-17], "head": [-20], "tail": [14]}, "out"),
    (0.46, {"body": [0.01, 0.014, 11], "spine": [5], "carry": [1, 1, 0, 0], "fl": [0, 0.01, 0.03], "fr": [0, 0.02, 0.04],
            "neck": [16], "head": [28], "tail": [30, 0, -8]}, "in"),
    (0.66, {"body": [0, -0.022, -7], "fl": [0, 0.02, 0], "fr": [0, 0.02, 0], "neck": [-17], "head": [-20], "tail": [14]}, "in"),
    (0.90, {"body": [0.01, 0.018, 14], "spine": [6], "carry": [1, 1, 0, 0], "fl": [0, 0.02, 0.035], "fr": [0, 0.03, 0.05],
            "neck": [19], "head": [34], "tail": [34, 0, -10]}, "in"),
    (1.12, {"body": [0.012, 0.02, 15], "spine": [7], "carry": [1, 1, 0, 0], "fl": [0, 0.02, 0.04], "fr": [0, 0.03, 0.05],
            "neck": [20], "head": [36], "tail": [36, 0, -10]}),
    (1.30, {"body": [0.02, -0.024, -6], "spine": [-4], "fl": [0, 0.04, 0], "fr": [0, 0.04, 0], "neck": [-12], "head": [-10],
            "tail": [40, 0, 10]}, "in"),
    CALDERA_A[-1],  # (settled, its head down)
]
_split_a = rp.keyed(SPLIT_A)


def power_earthsplitter(t):  # (Caldera Crash's charge, leap, crash, brace, roar and hop home)
    return _bellow(_charged(_split_a, _caldera_c, t), 5 * span(t, 4.45, 4.9, 6.0) * math.sin(TAU * 5 * t))


CLIPS["power_shouldercharge"] = ("Shoulder charge", "power", "Rocks back with its head low, bursts into a charge, turns and "
                                 "throws its shoulder into the foe; braces, and hops back home.", 2.0, power_shouldercharge, False)
CLIPS["power_stampede"] = ("Stampede", "power", "Stamps each forefoot and bellows, coils back, charges the whole way head-down "
                           "and hooks its horn up through the foes; holds it high, salutes, and hops back home.", 6.0,
                           power_stampede, False)
CLIPS["power_upheaval"] = ("Upheaval", "power", "Puts its head right down, charges with its horn in the ground and heaves it up "
                           "under the foe, forefeet off the ground; comes down, and hops back home.", 2.0, power_upheaval, False)
CLIPS["power_earthsplitter"] = ("Earthsplitter", "power", "Heaves its horn up out of the ground twice, charges head-down, leaps "
                                "and crashes both forefeet into the foes; braces, roars, and hops back home.", 6.0,
                                power_earthsplitter, False)
