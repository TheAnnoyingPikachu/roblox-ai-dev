"""The tortoises' own clips: slow, immovable, and a shell that never bends (no clip here turns the spine). Lengths and
blow times are the game's (idle loop 4.8 s, attack 0.95 s with the blow at 0.44, power 1.6 s with the blow at 0.92,
hit 0.4 s, fall 1.2 s, win 1.6 s). "pull": [d] draws its head and neck back into the shell (negative reaches out);
tucked legs are lifted with the body ("carry") while "drop" sets the shell on the ground."""
import math, os, sys
sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
import rigpose as rp
from clipsets.quad import cyc, gait, mix, span, TAU

SPRING = (3.2, 0.4)  # a stub of a tail
LOOP = 4.8
JUMP = [1, 1, 1, 1]
IN = 0.16  # the head fully inside the shell
TUCK = {"carry": JUMP, "fl": [0, 0.02, 0.05], "fr": [0, 0.02, 0.05], "hl": [0, -0.02, 0.05], "hr": [0, -0.02, 0.05]}  # legs drawn in


# --- idles ----------------------------------------------------------------------------------------------------------
def idle_plod(t):  # just standing: the shell rises and sinks with each slow breath, the head sways
    return {"body": [0, 0.004 * cyc(t, 2.4), 0.6 * cyc(t, 2.4), 0, 0.8 * cyc(t, 4.8)], "neck": [2 * cyc(t, 2.4, 0.2), 8 * cyc(t, 4.8)],
            "head": [3 * cyc(t, 2.4, 0.3), 10 * cyc(t, 4.8, 0.05)], "pull": [0.004 * cyc(t, 2.4)], "tail": [0, 10 * cyc(t, 1.6), 0]}


def idle_peer(t):  # stretches its neck right out and peers one way, then the other, then settles back
    s = span(t, 0.6, 4.2)
    return {"body": [0.004 * s, 0.004 * cyc(t, 2.4) + 0.004 * s, 3 * s], "neck": [8 * s, 16 * s * cyc(t, 2.2)],
            "head": [8 * s, 20 * s * cyc(t, 2.2, 0.05), 6 * s * cyc(t, 2.2)], "pull": [-0.03 * s], "tail": [0, 8 * cyc(t, 1.6), 0]}


def idle_hide(t):  # something startles it: the head shoots in, the shell settles; after a while one eye comes back out
    h = min(1.0, span(t, 1.0, 4.0) * 3.0)  # in fast, out slowly
    return {"drop": [0.5 * h], "body": [0, 0.004 * cyc(t, 2.4) * (1 - h), 0], "neck": [0, 6 * cyc(t, 4.8) * (1 - h)],
            "head": [0, 8 * cyc(t, 4.8, 0.05) * (1 - h)], "pull": [IN * h], "tail": [0, 8 * cyc(t, 1.6) * (1 - h), 0]}


# --- walks ---------------------------------------------------------------------------------------------------------
def walk_plod(t):  # the game's pace: one leg at a time, three always down; the shell rocks from side to side over them
    return gait(t, 1.0, {"hl": 0.0, "fl": 0.25, "hr": 0.5, "fr": 0.75}, 0.72, 0.045, 0.022,
                lambda c: {"body": [0, 0.003 * math.cos(2 * TAU * c + 0.5), 0.8 * math.sin(2 * TAU * c), 2.5 * math.sin(TAU * c + 0.4),
                                    3.5 * math.sin(TAU * c + 0.4), 0.008 * math.sin(TAU * c + 0.4)],
                           "neck": [2 * math.cos(2 * TAU * c + 0.9), -4 * math.sin(TAU * c + 0.4)],
                           "head": [3 * math.cos(2 * TAU * c + 1.5), -5 * math.sin(TAU * c + 0.4)], "pull": [0.006 * math.cos(2 * TAU * c)],
                           "tail": [0, 10 * math.sin(TAU * c), 0]})


def run_trundle(t):  # in a hurry: diagonal pairs, the shell bouncing, neck stretched out ahead
    return gait(t, 0.56, {"hl": 0.0, "fr": 0.04, "hr": 0.5, "fl": 0.54}, 0.56, 0.05, 0.03,
                lambda c: {"body": [0, 0.008 * abs(math.cos(TAU * c)), -2, 0, 3 * math.sin(TAU * c)],
                           "neck": [4 + 2 * math.cos(2 * TAU * c)], "head": [4 + 3 * math.cos(2 * TAU * c + 0.5), -3 * math.sin(TAU * c)],
                           "pull": [-0.02], "tail": [10, 8 * math.sin(TAU * c), 0]})


def run_slide(t):  # tucks everything in and skates along on its belly plate, spinning slowly
    c = (t / 0.8) % 1
    return {"drop": [0.92], **TUCK, "body": [0, 0.004 * abs(math.sin(TAU * c * 2)), 0, 0, 3 * math.sin(TAU * c)], "root": [0, 0, 0, 0, 360 * c], "pull": [IN]}


# --- one-shots -----------------------------------------------------------------------------------------------------
ATTACKS = {
    "attack_snap": ("Snap", "Draws its head half in, then shoots its neck out to full reach and bites.", 0.95, [
        (0.0, {}),
        (0.26, {"body": [-0.012, -0.004, 2], "neck": [4], "head": [6], "pull": [0.06], "tail": [-6]}, "out"),
        (0.44, {"body": [0.03, -0.004, -3], "neck": [-4], "head": [-8], "pull": [-0.045], "fl": [0, 0.02, 0], "fr": [0, 0.02, 0], "tail": [14]}, "in"),
        (0.50, {"body": [0.028, -0.002, -2], "neck": [2], "head": [10], "pull": [-0.04], "fl": [0, 0.02, 0], "fr": [0, 0.02, 0], "tail": [10]}, "out"),
        (0.74, {"body": [0.01, 0, 0], "head": [3], "pull": [0.01], "fl": [0, 0.01, 0], "fr": [0, 0.01, 0]}),
        (0.95, {})]),
    "attack_ram": ("Shell ram", "Tucks its head in and drives the rim of its shell forward like a battering ram.", 0.95, [
        (0.0, {}),
        (0.26, {"body": [-0.03, -0.008, 3], "pull": [0.05], "hl": [0, -0.01, 0], "hr": [0, -0.01, 0], "tail": [-6]}, "out"),
        (0.44, {"body": [0.08, -0.004, -6], "pull": [IN], "fl": [0, 0.07, 0], "fr": [0, 0.07, 0], "hl": [0, 0.04, 0], "hr": [0, 0.04, 0], "tail": [16]}, "in"),
        (0.52, {"body": [0.074, 0, -3], "pull": [IN], "fl": [0, 0.07, 0], "fr": [0, 0.07, 0], "hl": [0, 0.04, 0], "hr": [0, 0.04, 0], "tail": [10]}, "out"),
        (0.78, {"body": [0.03, 0, 0], "pull": [0.02], "fl": [0, 0.03, 0], "fr": [0, 0.03, 0], "hl": [0, 0.015, 0], "hr": [0, 0.015, 0]}),
        (0.95, {})]),
    "attack_stamp": ("Stamp", "Heaves its front end up and drops both forefeet together.", 0.95, [
        (0.0, {}),
        (0.28, {"body": [-0.01, 0.014, 12], "carry": [1, 1, 0, 0], "fl": [0, 0.01, 0.035], "fr": [0, 0.01, 0.045], "neck": [4], "head": [8], "pull": [-0.01], "tail": [-8]}, "out"),
        (0.44, {"body": [0.02, -0.012, -5], "fl": [0, 0.03, 0], "fr": [0, 0.03, 0], "neck": [-6], "head": [-8], "pull": [0.02], "tail": [16]}, "in"),
        (0.52, {"body": [0.018, -0.004, -2], "fl": [0, 0.03, 0], "fr": [0, 0.03, 0], "head": [-2], "pull": [0.01], "tail": [8]}, "out"),
        (0.76, {"body": [0.008, 0, 0], "fl": [0, 0.015, 0], "fr": [0, 0.015, 0]}),
        (0.95, {})]),
}

POWERS = {
    "power_quake": ("Shell quake", "Rises on straightened legs, hangs, then lets its whole weight fall flat on its belly plate.", 1.6, [
        (0.0, {}),
        (0.30, {"drop": [0.3], "body": [0, 0, 0], "pull": [0.03], "tail": [-6]}, "out"),
        (0.66, {"body": [0, 0.03, 4], "neck": [6], "head": [8], "pull": [-0.02], "tail": [10]}, "out"),
        (0.82, {"body": [0, 0.034, 5], "neck": [7], "head": [10], "pull": [-0.02], "tail": [12]}),
        (0.92, {"drop": [1.0], "body": [0, 0, -1], "pull": [IN], "fl": [0.02, 0.02, 0, 1], "fr": [-0.02, 0.02, 0, 1], "hl": [0.02, -0.02, 0, 1], "hr": [-0.02, -0.02, 0, 1], "tail": [20]}, "in"),
        (1.02, {"drop": [0.85], "body": [0, 0, 0], "pull": [IN], "fl": [0.02, 0.02, 0, 1], "fr": [-0.02, 0.02, 0, 1], "hl": [0.02, -0.02, 0, 1], "hr": [-0.02, -0.02, 0, 1], "tail": [10]}, "out"),
        (1.32, {"drop": [0.3], "pull": [0.03], "fl": [0.01, 0.01, 0, 1], "fr": [-0.01, 0.01, 0, 1], "hl": [0.01, -0.01, 0, 1], "hr": [-0.01, -0.01, 0, 1]}),
        (1.6, {})]),
    "power_spin": ("Spinning shell", "Pulls everything in, drops, and spins on its belly plate like a top before it stops dead.", 1.6, [
        (0.0, {}),
        (0.26, {"drop": [0.9], "pull": [IN], **TUCK}, "out"),
        (0.40, {"drop": [0.92], "pull": [IN], **TUCK, "root": [0, 0, 0, 0, 40]}, "in"),
        (0.92, {"drop": [0.92], "pull": [IN], **TUCK, "root": [0, 0, 0, 0.012, 1040], "body": [0, 0, 0, 0, 5]}, "linear"),
        (1.10, {"drop": [0.92], "pull": [IN], **TUCK, "root": [0, 0, 0, 0, 1080]}, "out"),
        (1.36, {"drop": [0.3], "pull": [0.03], "root": [0, 0, 0, 0, 1080]}),
        (1.6, {"root": [0, 0, 0, 0, 1080]})]),
    "power_bulwark": ("Bulwark", "Braces, lowers its shell like a shield, and shoves forward a whole body length.", 1.6, [
        (0.0, {}),
        (0.28, {"body": [-0.03, -0.01, 4], "pull": [0.04], "hl": [0, -0.015, 0], "hr": [0, -0.015, 0], "tail": [-8]}, "out"),
        (0.70, {"body": [-0.05, -0.016, 6], "pull": [IN], "hl": [0, -0.02, 0], "hr": [0, -0.02, 0], "tail": [-10]}, "out"),
        (0.92, {"body": [0.13, -0.008, -7], "pull": [IN], "fl": [0, 0.12, 0], "fr": [0, 0.11, 0], "hl": [0, 0.08, 0], "hr": [0, 0.09, 0], "tail": [20]}, "in"),
        (1.02, {"body": [0.124, -0.002, -3], "pull": [IN], "fl": [0, 0.12, 0], "fr": [0, 0.11, 0], "hl": [0, 0.08, 0], "hr": [0, 0.09, 0], "tail": [12]}, "out"),
        (1.34, {"body": [0.06, 0, 0], "pull": [0.02], "fl": [0, 0.06, 0], "fr": [0, 0.055, 0], "hl": [0, 0.04, 0], "hr": [0, 0.045, 0]}),
        (1.6, {})]),
    # the Tortoise's own (Shell Nova: it pulls into its shell over a rune circle from 0.2 s, glowing brighter, and
    # bursts at 0.92)
    "power_nova": ("Shell nova", "Draws everything in and sits glowing on its plate, trembling; then throws legs, head and tail out all at once as the shell goes off.", 1.6, [
        (0.0, {}),
        (0.22, {"drop": [0.9], "pull": [IN], **TUCK}, "out"),
        (0.50, {"drop": [0.94], "pull": [IN], **TUCK, "body": [0, 0, 0, 0, 2]}),
        (0.66, {"drop": [0.94], "pull": [IN], **TUCK, "body": [0, 0, 0, 0, -2]}),
        (0.80, {"drop": [0.96], "pull": [IN], **TUCK, "body": [0, 0, 0, 0, 2]}),
        (0.92, {"body": [0, 0.03, 4], "pull": [-0.04], "neck": [8], "head": [12], "tail": [30]}, "in"),
        (1.02, {"body": [0, 0.012, 2], "pull": [-0.03], "neck": [6], "head": [8], "tail": [16]}, "out"),
        (1.30, {"body": [0, 0.002, 0], "pull": [-0.01], "head": [3]}),
        (1.6, {})]),
    # the Island Tortoise's own (Island Surge: it rears and stamps; the wave rises before it from 0.45 s and rolls out
    # from 0.82)
    "power_surge": ("Island surge", "Heaves its front end up as the water gathers, holds, and stamps both forefeet to send the wave out.", 1.6, [
        (0.0, {}),
        (0.26, {"body": [-0.006, -0.006, -2], "pull": [0.03], "tail": [-6]}, "out"),
        (0.50, {"body": [-0.012, 0.016, 13], "carry": [1, 1, 0, 0], "fl": [0, 0.01, 0.04], "fr": [0, 0.01, 0.05], "neck": [4], "head": [8], "pull": [-0.02], "tail": [-10]}, "out"),
        (0.72, {"body": [-0.014, 0.018, 14], "carry": [1, 1, 0, 0], "fl": [0, 0.012, 0.045], "fr": [0, 0.008, 0.04], "neck": [5], "head": [10], "pull": [-0.02], "tail": [-10, 6]}),
        (0.82, {"body": [0.022, -0.012, -5], "fl": [0, 0.035, 0], "fr": [0, 0.035, 0], "neck": [-6], "head": [-8], "pull": [0.02], "tail": [16]}, "in"),
        (0.92, {"body": [0.02, -0.004, -2], "fl": [0, 0.035, 0], "fr": [0, 0.035, 0], "head": [-2], "pull": [0.0], "tail": [8]}, "out"),
        (1.25, {"body": [0.018, -0.004, -2], "fl": [0, 0.035, 0], "fr": [0, 0.035, 0], "head": [2], "pull": [-0.01]}),
        (1.6, {})]),
}

HITS = {
    "hit_tuck": ("Tuck", "Its head snaps into the shell and it sits down on its plate until the blow has passed.", 0.4, [
        (0.0, {}),
        (0.07, {"drop": [0.55], "body": [-0.01, 0, 2], "pull": [IN], "tail": [14]}, "out"),
        (0.24, {"drop": [0.4], "pull": [0.07]}),
        (0.4, {})]),
    "hit_rock": ("Rock", "The blow rocks its shell up on two legs; it thumps back down.", 0.4, [
        (0.0, {}),
        (0.09, {"body": [-0.008, 0.008, 0, 0, 10, 0.01], "head": [0, 0, -8], "pull": [0.04], "tail": [0, 16]}, "out"),
        (0.22, {"body": [-0.004, -0.004, 0, 0, -3], "pull": [0.02], "tail": [0, -8]}, "in"),
        (0.4, {})]),
}

FALLS = {
    "fall_flip": ("On its back", "Tips up and over onto its back, rocks on the dome of its shell, and lies there with its legs in the air.", 1.2, [
        (0.0, {}),
        (0.26, {"body": [0, 0.004, 0, 0, -8], "head": [4, 0, -8], "pull": [0.02]}, "out"),
        (0.80, {"root": [172, 0.15, 0.23, 0], "carry": JUMP, "fl": [0, 0.01, 0.01], "fr": [0, 0.01, 0.02], "hl": [0, -0.01, 0.01], "hr": [0, -0.01, 0.02], "pull": [0.03], "tail": [0, 14]}, "in"),
        (0.92, {"root": [188, 0.15, 0.23, 0], "carry": JUMP, "fl": [0, 0.02, 0.02], "fr": [0, 0, 0.01], "hl": [0, 0, 0.02], "hr": [0, -0.02, 0.01], "pull": [0.02], "tail": [0, -10]}, "out"),
        (1.06, {"root": [176, 0.15, 0.23, 0], "carry": JUMP, "fl": [0, 0, 0.01], "fr": [0, 0.02, 0.02], "hl": [0, -0.02, 0.01], "hr": [0, 0, 0.02], "pull": [0.03], "tail": [0, 8]}),
        (1.2, {"root": [180, 0.15, 0.23, 0], "carry": JUMP, "fl": [0, 0.01, 0.01], "fr": [0, 0.01, 0.01], "hl": [0, -0.01, 0.01], "hr": [0, -0.01, 0.01], "pull": [0.04]}, "out")]),
    "fall_shut": ("Shut up shop", "Legs, tail and head go in one after another and the shell drops to the ground: nobody home.", 1.2, [
        (0.0, {}),
        (0.22, {"body": [0, 0.004, 2], "head": [8], "pull": [-0.01]}, "out"),
        (0.50, {"drop": [0.5], "carry": [0, 0, 1, 1], "hl": [0, -0.02, 0.04], "hr": [0, -0.02, 0.04], "body": [0, 0, 5], "pull": [0.02], "tail": [-20]}, "in"),
        (0.78, {"drop": [1.0], **TUCK, "body": [0, 0, 0], "pull": [0.04], "tail": [-30]}, "in"),
        (0.86, {"drop": [0.9], **TUCK, "pull": [0.05], "tail": [-30]}, "out"),
        (1.2, {"drop": [1.0], **TUCK, "pull": [IN], "tail": [-30]}, "in")]),
}

WINS = {
    "win_proud": ("Head high", "Stretches its neck up as far as it will go and looks down its nose at the field.", 1.6, [
        (0.0, {}),
        (0.5, {"body": [0, 0.012, 6], "neck": [14, -8], "head": [12, -12], "pull": [-0.04], "tail": [10]}, "out"),
        (1.1, {"body": [0, 0.014, 7], "neck": [15, 8], "head": [13, 14], "pull": [-0.04], "tail": [10, 8]}),
        (1.6, {"body": [0, 0.01, 5], "neck": [12], "head": [10], "pull": [-0.03], "tail": [8]}, "out")]),
    "win_stomp": ("Stomp", "Stamps its forefeet one after the other, the shell rocking, then nods.", 1.6, [
        (0.0, {}),
        (0.20, {"body": [0, 0.006, 3, 0, 6, -0.008], "fl": [0, 0.005, 0.04], "head": [4, -8]}, "out"),
        (0.32, {"body": [0, -0.006, -2, 0, -2, 0.004], "fl": [0, 0.01, 0], "head": [-4, -4]}, "in"),
        (0.54, {"body": [0, 0.006, 3, 0, -6, 0.008], "fl": [0, 0.01, 0], "fr": [0, 0.005, 0.04], "head": [4, 8]}, "out"),
        (0.66, {"body": [0, -0.006, -2, 0, 2, -0.004], "fl": [0, 0.01, 0], "fr": [0, 0.01, 0], "head": [-4, 4]}, "in"),
        (1.10, {"body": [0, 0.008, 4], "fl": [0, 0.01, 0], "fr": [0, 0.01, 0], "neck": [10], "head": [10], "pull": [-0.03]}, "out"),
        (1.34, {"body": [0, 0.004, 1], "fl": [0, 0.01, 0], "fr": [0, 0.01, 0], "neck": [-4], "head": [-8], "pull": [-0.02]}, "in"),
        (1.6, {"body": [0, 0.008, 4], "fl": [0, 0.01, 0], "fr": [0, 0.01, 0], "neck": [8], "head": [8], "pull": [-0.03]}, "out")]),
    "win_twirl": ("Victory twirl", "Tucks in and spins once on its shell, then pops its head out with a look of great satisfaction.", 1.6, [
        (0.0, {}),
        (0.24, {"drop": [0.9], "pull": [IN], **TUCK}, "out"),
        (0.36, {"drop": [0.92], "pull": [IN], **TUCK, "root": [0, 0, 0, 0, 20]}, "in"),
        (0.96, {"drop": [0.92], "pull": [IN], **TUCK, "root": [0, 0, 0, 0, 345]}, "out"),
        (1.20, {"drop": [0.3], "pull": [0.03], "root": [0, 0, 0, 0, 360]}),
        (1.6, {"root": [0, 0, 0, 0, 360], "body": [0, 0.01, 5], "neck": [10], "head": [10], "pull": [-0.03]}, "over")]),
}

CLIPS = {
    "idle_plod": ("Standing", "idle", "The shell rises and sinks with each slow breath; the head sways.", LOOP, idle_plod, True),
    "idle_peer": ("Peer", "idle", "Stretches its neck right out and peers one way, then the other.", LOOP, idle_peer, True),
    "idle_hide": ("Startle", "idle", "Its head shoots in and the shell settles; after a while it comes back out.", LOOP, idle_hide, True),
    "walk_plod": ("Plod", "run", "The game's pace: one leg at a time, the shell rocking from side to side.", 1.0, walk_plod, True),
    "run_trundle": ("Trundle", "run", "In a hurry: diagonal pairs, the shell bouncing, neck stretched out ahead.", 0.56, run_trundle, True),
    "run_slide": ("Shell slide", "run", "Tucks everything in and skates along on its belly plate, spinning slowly.", 0.8, run_slide, True),
}
for kind, table in (("attack", ATTACKS), ("power", POWERS), ("hit", HITS), ("fall", FALLS), ("win", WINS)):
    for k, (name, desc, secs, keys) in table.items():
        CLIPS[k] = (name, kind, desc, secs, rp.keyed(keys), False)


# --- staged power attacks (STATION-276): performed over the battle on the Island Tortoise's power cards, keyed to
# their books (PowerFlipbooks.STAGES; the battle moves the tortoise along the path, these key only its body). It goes
# home as a tortoise would: shut in its shell, spinning on its plate (whole turns, so it ends facing the foes) --------
# everything in, down on its belly plate, its legs drawn up further than TUCK's: those hang a leg's length under the
# plate, which the ground hides but the crest of a wave does not (drawn right up, a thigh nears the half turn the
# export's packing cannot hold)
SHELL = {"drop": [0.92], "pull": [IN], "carry": JUMP,
         "fl": [0, 0.02, 0.12], "fr": [0, 0.02, 0.12], "hl": [0, -0.02, 0.12], "hr": [0, -0.02, 0.12]}


def _spin(turns):
    return {"root": [0, 0, 0, 0, 360 * turns]}


RAM = 2.0
_ram = rp.keyed([  # braces with its head in; the dash is ram_dash; drives the rim of its shell in; looks; spins home
    (0.0, {}),
    (0.18, {"body": [-0.03, -0.01, 4], "pull": [0.05], "hl": [0, -0.015, 0], "hr": [0, -0.015, 0], "tail": [-8]}, "out"),
    (0.30, {"body": [-0.04, -0.014, 5], "pull": [IN], "hl": [0, -0.02, 0], "hr": [0, -0.02, 0], "tail": [-10]}),
    (0.70, {"body": [0.03, -0.006, -4], "pull": [IN], "fl": [0, 0.04, 0], "fr": [0, 0.03, 0], "tail": [14]}),
    (19 / 24, {"body": [0.11, -0.008, -8], "pull": [IN], "fl": [0, 0.1, 0], "fr": [0, 0.09, 0], "hl": [0, 0.07, 0],
               "hr": [0, 0.08, 0], "tail": [20]}, "in"),
    (0.90, {"body": [0.10, -0.002, -4], "pull": [IN], "fl": [0, 0.1, 0], "fr": [0, 0.09, 0], "hl": [0, 0.07, 0],
            "hr": [0, 0.08, 0], "tail": [12]}, "out"),
    (1.10, {"body": [0.07, 0.006, 3], "pull": [-0.03], "fl": [0, 0.08, 0], "fr": [0, 0.07, 0], "hl": [0, 0.05, 0],
            "hr": [0, 0.06, 0], "neck": [8], "head": [10], "tail": [6]}, "out"),
    (1.24, SHELL, "in"),
    (1.32, {**SHELL, **_spin(0.1)}, "in"),
    (1.72, {**SHELL, **_spin(1.9)}, "linear"),
    (1.80, {**SHELL, **_spin(2)}, "out"),
    (1.92, {"drop": [0.3], "pull": [0.03], **_spin(2)}),
    (RAM, _spin(2)),
])


def ram_dash(t):  # run_trundle, quicker, the head in and the rim of the shell down: a burst of a charge
    return gait(t, 0.3, {"hl": 0.0, "fr": 0.04, "hr": 0.5, "fl": 0.54}, 0.56, 0.06, 0.03,
                lambda c: {"body": [0.01, 0.008 * abs(math.cos(TAU * c)), -4, 0, 3 * math.sin(TAU * c)],
                           "pull": [IN], "tail": [12, 8 * math.sin(TAU * c), 0]})


def power_ram(t):
    if t < 0.3 or t >= 0.7:
        return _ram(t)
    pose = mix(_ram(0.3), ram_dash(t - 0.3), rp.ease((t - 0.3) / 0.08))
    return mix(pose, _ram(0.7), rp.ease((t - 0.62) / 0.08)) if t > 0.62 else pose


BREAKER = 6.0
REAR = {"carry": [1, 1, 0, 0], "neck": [5], "head": [10], "pull": [-0.02]}  # power_surge's: its front end heaved up
BREAKER_A = [  # sinks as the water gathers, heaves its front end up, stamps both forefeet: the wave rises behind it
    (0.0, {}),
    (0.40, {"body": [-0.006, -0.008, -2], "pull": [0.04], "tail": [-6]}, "out"),
    (0.95, {**REAR, "body": [-0.012, 0.016, 13], "fl": [0, 0.01, 0.04], "fr": [0, 0.01, 0.05], "tail": [-10]}, "out"),
    (1.18, {**REAR, "body": [-0.014, 0.018, 14], "fl": [0, 0.012, 0.045], "fr": [0, 0.008, 0.04], "tail": [-10, 6]}),
    (1.30, {"body": [0.022, -0.012, -5], "fl": [0, 0.035, 0], "fr": [0, 0.035, 0], "neck": [-6], "head": [-8], "pull": [0.02],
            "tail": [16]}, "in"),
    (1.45, {"body": [0.02, -0.004, -2], "fl": [0, 0.035, 0], "fr": [0, 0.035, 0], "head": [-2], "tail": [8]}, "out"),
]
BREAKER_C = [  # thrown off the crest still shut and spinning, it comes down on the foes like a boulder; looks about; spins home
    (2.90, {**SHELL, **_spin(2)}),
    (82 / 24, {**SHELL, "drop": [1.0], **_spin(3)}, "linear"),
    (3.52, {**SHELL, "drop": [0.85], **_spin(3)}, "out"),
    (3.70, {**SHELL, "drop": [0.97], **_spin(3)}, "in"),
    (4.20, {"drop": [0.3], "pull": [0.03], **_spin(3)}),
    (4.60, {"body": [0, 0.012, 6], "neck": [14, -8], "head": [12, -12], "pull": [-0.04], "tail": [10], **_spin(3)}, "out"),
    (4.92, {"body": [0, 0.014, 7], "neck": [15, 8], "head": [13, 14], "pull": [-0.04], "tail": [10, 8], **_spin(3)}),
    (5.04, {**SHELL, **_spin(3)}, "in"),
    (5.10, {**SHELL, **_spin(3.1)}, "in"),
    (5.50, {**SHELL, **_spin(4.9)}, "linear"),
    (5.58, {**SHELL, **_spin(5)}, "out"),
    (5.74, {"drop": [0.3], "pull": [0.03], **_spin(5)}),
    (BREAKER, _spin(5)),
]
_breaker_a, _breaker_c = rp.keyed(BREAKER_A), rp.keyed(BREAKER_C)


def breaker_ride(t):  # shut in its shell on the crest of its wave, turning twice on the way and rocking with the water
    return {**SHELL, **_spin(2 * t / 1.45), "body": [0, 0.004 * math.sin(TAU * t / 0.4), 0, 0, 4 * math.sin(TAU * t / 0.7)]}


def power_breaker(t):
    if t < 1.45:
        return _breaker_a(t)
    if t < 2.9:
        return mix(_breaker_a(1.45), breaker_ride(t - 1.45), rp.ease((t - 1.45) / 0.2))
    return _breaker_c(t)


CLIPS["power_ram"] = ("Reef ram", "power", "Braces with its head in, bursts into a charge and drives the rim of its shell "
                      "into the foe; puts its head out for a look, shuts up and spins back home on its plate.", RAM,
                      power_ram, False)
CLIPS["power_breaker"] = ("Tidal breaker", "power", "Heaves its front end up and stamps as the wave rises, shuts itself in "
                          "its shell and rides the crest, is thrown off it and comes down on the foes like a boulder; looks "
                          "about, and spins back home.", BREAKER, power_breaker, False)


# --- the Woodland Tortoise's (STATION-278) --------------------------------------------------------------------------
VOLLEY = 2.0
power_volley = rp.keyed([  # sinks and shakes its shell from side to side, then bucks: the acorns fly off its trees; looks
    (0.0, {}),
    (0.20, {"drop": [0.3], "body": [-0.008, 0, 0], "pull": [0.06], "tail": [-6]}, "out"),
    (0.30, {"drop": [0.34], "body": [-0.008, 0, 0, 0, 6], "pull": [0.08], "tail": [-6, 8]}),
    (0.40, {"drop": [0.34], "body": [-0.008, 0, 0, 0, -6], "pull": [0.08], "tail": [-6, -8]}),
    (0.50, {"drop": [0.36], "body": [-0.01, 0, 2, 0, 5], "pull": [0.09], "tail": [-8, 8]}),
    (0.60, {"body": [0.012, 0.02, -9], "carry": [0, 0, 1, 1], "hl": [0, -0.01, 0.03], "hr": [0, -0.01, 0.03], "neck": [-4],
            "head": [6], "pull": [-0.03], "tail": [18]}, "in"),
    (0.70, {"body": [0.014, 0.022, -10], "carry": [0, 0, 1, 1], "hl": [0, -0.01, 0.035], "hr": [0, -0.01, 0.035],
            "neck": [-4], "head": [8], "pull": [-0.03], "tail": [20]}),
    (19 / 24, {"drop": [0.2], "body": [0.008, 0, 1], "pull": [-0.02], "head": [4], "tail": [8]}, "in"),
    (0.95, {"body": [0.004, 0.004, 2], "pull": [-0.03], "neck": [4], "head": [6], "tail": [4]}, "out"),
    (1.30, {"body": [0, 0.01, 5], "neck": [12, -6], "head": [10, -10], "pull": [-0.04], "tail": [8]}, "out"),
    (1.62, {"body": [0, 0.01, 5], "neck": [12, 6], "head": [10, 10], "pull": [-0.04], "tail": [8, 6]}),
    (VOLLEY, {})])

OAK = 6.0
# shut in its shell on the ground, which hides its legs: TUCK's, as SHELL's fold changes 29 % of this one's skin
SHUT = {"drop": [0.92], "pull": [IN], **TUCK}
OAK_A = [  # puts its nose to the earth and plants the seed, lifts its head as it takes, and sets off
    (0.0, {}),
    (0.45, {"body": [0.012, -0.012, -6], "neck": [-12], "head": [-14], "pull": [-0.05], "tail": [8]}, "out"),
    (0.85, {"body": [0.014, -0.014, -7], "neck": [-14], "head": [-16], "pull": [-0.055], "tail": [10]}),
    (1.15, {"body": [0, 0.008, 4], "neck": [10], "head": [10], "pull": [-0.03], "tail": [-4]}, "out"),
    (1.45, {"body": [0.006, 0, -2], "neck": [-2], "head": [2], "pull": [-0.02]}),
]
OAK_C = [  # pulls up, heaves its front end up and hangs, stamps: the oak comes up; looks up at it; shuts up and spins home
    (2.75, {"body": [0, 0, -2], "pull": [-0.02]}),
    (3.05, {**REAR, "body": [-0.012, 0.018, 14], "fl": [0, 0.01, 0.045], "fr": [0, 0.01, 0.05], "tail": [-10]}, "out"),
    (3.28, {**REAR, "body": [-0.014, 0.02, 15], "fl": [0, 0.012, 0.05], "fr": [0, 0.008, 0.045], "tail": [-10, 6]}),
    (82 / 24, {"body": [0.022, -0.014, -6], "fl": [0, 0.035, 0], "fr": [0, 0.035, 0], "neck": [-6], "head": [-8],
               "pull": [0.02], "tail": [16]}, "in"),
    (3.56, {"body": [0.02, -0.006, -3], "fl": [0, 0.035, 0], "fr": [0, 0.035, 0], "head": [-2], "tail": [8]}, "out"),
    (4.10, {"body": [0.01, 0.01, 6], "fl": [0, 0.035, 0], "fr": [0, 0.035, 0], "neck": [16], "head": [16], "pull": [-0.05],
            "tail": [6]}, "out"),
    (4.80, {"body": [0.01, 0.012, 7], "fl": [0, 0.035, 0], "fr": [0, 0.035, 0], "neck": [18, 5], "head": [18, 8],
            "pull": [-0.05], "tail": [6, 6]}),
    (5.04, SHUT, "in"),
    (5.10, {**SHUT, **_spin(0.1)}, "in"),
    (5.50, {**SHUT, **_spin(1.9)}, "linear"),
    (5.58, {**SHUT, **_spin(2)}, "out"),
    (5.74, {"drop": [0.3], "pull": [0.03], **_spin(2)}),
    (OAK, _spin(2)),
]
_oak_a, _oak_c = rp.keyed(OAK_A), rp.keyed(OAK_C)


def power_oak(t):  # (the march between is run_trundle)
    if t < 1.45:
        return _oak_a(t)
    if t < 2.75:
        pose = mix(_oak_a(1.45), run_trundle(t - 1.45), rp.ease((t - 1.45) / 0.2))
        return mix(pose, _oak_c(2.75), rp.ease((t - 2.6) / 0.15)) if t > 2.6 else pose
    return _oak_c(t)


CLIPS["power_volley"] = ("Acorn volley", "power", "Sinks and shakes its shell from side to side, then bucks and the acorns "
                         "fly off its trees; puts its head out and looks.", VOLLEY, power_volley, False)
CLIPS["power_oak"] = ("Great oak", "power", "Puts its nose to the earth and plants a seed, marches on the foes, heaves its "
                      "front end up and stamps as the oak comes up under them; looks up at it, shuts up and spins back "
                      "home.", OAK, power_oak, False)


# --- the Tortoise's and the Mesa Tortoise's (STATION-279) -------------------------------------------------------------
# (both keep their legs TUCKed, as SHUT does: SHELL's fold changes a third of their skin)
def _onward(keys, turns):  # the Island Tortoise's `keys` with the legs TUCKed, `turns` whole turns further round
    return [(k[0], {**k[1], **(TUCK if "carry" in k[1] else {}), **_spin(k[1]["root"][4] / 360 + turns)}, *k[2:]) for k in keys]


SPINDASH = 2.0
power_spindash = rp.keyed([  # shuts up and spins on its plate; skates in spinning (the battle carries it from 0.3 s) and strikes
    # with the rim of its shell; is thrown up off it, comes down still turning, and skates home
    (0.0, {}),
    (0.20, SHUT, "out"),
    (0.30, {**SHUT, **_spin(0.15)}, "in"),
    (19 / 24, {**SHUT, **_spin(2.5)}, "linear"),
    (0.92, {**SHUT, "drop": [0.5], "body": [-0.01, 0.02, 0, 0, 10], **_spin(3.1)}, "out"),
    (1.06, {**SHUT, **_spin(3.7)}, "in"),
    (1.20, {**SHUT, **_spin(4)}, "out"),
    (1.32, {**SHUT, **_spin(4.1)}, "in"),
    (1.72, {**SHUT, **_spin(5.9)}, "linear"),
    (1.80, {**SHUT, **_spin(6)}, "out"),
    (1.92, {"drop": [0.3], "pull": [0.03], **_spin(6)}),
    (SPINDASH, _spin(6)),
])

CANNONBALL = 6.0
power_cannonball = rp.keyed([  # looks up at where it will fall, shuts up, and spins on its plate faster and faster as its runes
    # wind it up; is shot off at 2.3 s and comes down on the foes still spinning (the battle carries it); the Island
    # Tortoise's landing, look about and spin home
    (0.0, {}),
    (0.35, {"body": [0, 0.012, 6], "neck": [14], "head": [12], "pull": [-0.04], "tail": [10]}, "out"),
    (0.62, {"body": [0, 0.013, 7], "neck": [15, 6], "head": [13, 8], "pull": [-0.04], "tail": [10, 6]}),
    (0.86, SHUT, "in"),
    (0.95, {**SHUT, **_spin(0.05)}, "in"),
    (2.30, {**SHUT, **_spin(5)}, "in"),
] + _onward(BREAKER_C[1:], 6))  # (it lands on its ninth turn)

BOULDER = 2.0
power_boulder = rp.keyed([  # heaves its front end up and stamps: the boulder comes up before it; draws back and rams it off down
    # the field (attack_ram's); puts its head out and watches it go. It stays on its spot
    (0.0, {}),
    (0.12, {**REAR, "body": [-0.01, 0.014, 12], "fl": [0, 0.01, 0.035], "fr": [0, 0.01, 0.045], "tail": [-8]}, "out"),
    (0.22, {"body": [0.012, -0.012, -5], "fl": [0, 0.02, 0], "fr": [0, 0.02, 0], "neck": [-6], "head": [-8], "pull": [0.02],
            "tail": [16]}, "in"),
    (0.38, {"body": [-0.035, -0.008, 3], "pull": [0.05], "fl": [0, 0.01, 0], "fr": [0, 0.01, 0], "hl": [0, -0.01, 0],
            "hr": [0, -0.01, 0], "tail": [-6]}, "out"),
    (0.50, {"body": [0.08, -0.004, -6], "pull": [IN], "fl": [0, 0.07, 0], "fr": [0, 0.07, 0], "hl": [0, 0.04, 0], "hr": [0, 0.04, 0],
            "tail": [16]}, "in"),
    (0.58, {"body": [0.074, 0, -3], "pull": [IN], "fl": [0, 0.07, 0], "fr": [0, 0.07, 0], "hl": [0, 0.04, 0], "hr": [0, 0.04, 0],
            "tail": [10]}, "out"),
    (0.95, {"body": [0.06, 0.006, 3], "pull": [-0.03], "fl": [0, 0.07, 0], "fr": [0, 0.07, 0], "hl": [0, 0.04, 0], "hr": [0, 0.04, 0],
            "neck": [8], "head": [10], "tail": [6]}, "out"),
    (1.40, {"body": [0.05, 0.008, 4], "pull": [-0.04], "fl": [0, 0.06, 0], "fr": [0, 0.06, 0], "hl": [0, 0.035, 0],
            "hr": [0, 0.035, 0], "neck": [10, 4], "head": [12, 6], "tail": [6, 6]}),
    (1.72, {"body": [0.02, 0, 0], "fl": [0, 0.03, 0], "fr": [0, 0.03, 0], "hl": [0, 0.015, 0], "hr": [0, 0.015, 0]}),
    (BOULDER, {})])

LANDSLIDE = 6.0
power_landslide = rp.keyed(BREAKER_A + [  # the Island Tortoise's rear and stamp: its butte comes up under it and it rides it
    # up, looking down on them from the top; shuts up and slides down on them, turning (the battle carries it), and its
    # landing, look about and spin home
    (2.10, {"body": [0.01, 0.012, 6], "fl": [0, 0.035, 0], "fr": [0, 0.035, 0], "neck": [14, -6], "head": [12, -10], "pull": [-0.04],
            "tail": [10]}, "out"),
    (2.40, {"body": [0.01, 0.013, 6], "fl": [0, 0.035, 0], "fr": [0, 0.035, 0], "neck": [14, 4], "head": [14, 6], "pull": [-0.04],
            "tail": [10, 6]}),
    (2.56, SHUT, "in"),
    (2.62, {**SHUT, **_spin(0.1)}, "in"),
] + _onward(BREAKER_C[1:], 0))

CLIPS["power_spindash"] = ("Spin dash", "power", "Shuts up and spins on its plate, skates into the foe spinning and strikes "
                           "with the rim of its shell; is thrown up off it, and skates back home.", SPINDASH, power_spindash, False)
CLIPS["power_cannonball"] = ("Jade cannonball", "power", "Looks up, shuts itself in and spins faster and faster until it is "
                             "shot into the sky; comes down on the foes still spinning; looks about, and spins back home.",
                             CANNONBALL, power_cannonball, False)
CLIPS["power_boulder"] = ("Boulder roll", "power", "Heaves its front end up and stamps a boulder out of the ground, draws back "
                          "and rams it off down the field; puts its head out and watches it go.", BOULDER, power_boulder, False)
CLIPS["power_landslide"] = ("Landslide", "power", "Rears and stamps; rides its butte up and looks down on the foes, shuts "
                            "itself in and slides down on them, turning; looks about, and spins back home.", LANDSLIDE,
                            power_landslide, False)
