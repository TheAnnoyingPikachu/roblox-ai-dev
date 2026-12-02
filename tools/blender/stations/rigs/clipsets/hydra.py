"""The Eclipse Hydra's moves (the Breach's boss, STATION-224): three heads on three necks (rigpose.py `lneck`/`lhead`,
`rneck`/`rhead`: its own left is +X), a heavy body on four short legs, a long tail. The heads move out of step, so it
never looks like one head drawn three times. Lengths are the game's: idle 4.8 s, attack 0.95 s (blow at 0.44), power
1.6 s (blow at 0.92), hit 0.4 s, fall 1.2 s."""
import math, os, sys
sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
import rigpose as rp
from clipsets.quad import cyc, gait

LIMIT = 30.0  # follow-through: a long tail swinging no more than this a frame (degrees)
REST = {}
OUT = 14  # how far the side necks lean out (yaw, degrees) when they rear back: the heads spread, not clash


def idle_sway(t):  # 4.8 s: breathing, each head swaying and looking round in its own time
    a, b, c = cyc(t, 4.8), cyc(t, 4.8, 0.33), cyc(t, 4.8, 0.66)
    return {"body": [0, 0.004 * cyc(t, 2.4)], "spine": [1.5 * cyc(t, 2.4)],
            "neck": [4 * a, 8 * cyc(t, 4.8, 0.1)], "head": [4 * cyc(t, 2.4, 0.2), 10 * a],
            "lneck": [5 * b, 6 + 8 * cyc(t, 4.8, 0.45)], "lhead": [3 * cyc(t, 2.4, 0.5), 10 * b],
            "rneck": [5 * c, -6 + 8 * cyc(t, 4.8, 0.8)], "rhead": [3 * cyc(t, 2.4, 0.8), 10 * c],
            "tail": [4, 14 * cyc(t, 4.8, 0.3), 6 + 4 * cyc(t, 2.4)]}


def walk_heavy(t):  # 1.3 s a stride: one foot at a time, the body rolling, the heads bobbing out of step
    def body(c):
        w = math.tau * c
        return {"body": [0, 0.004 * math.cos(2 * w), 0, 2 * math.sin(w), 1.2 * math.sin(w)],
                "neck": [3 * math.cos(2 * w)], "head": [-2 * math.cos(2 * w), -3 * math.sin(w)],
                "lneck": [3 * math.cos(2 * w + 1.0), 4], "lhead": [-2 * math.cos(2 * w + 1.0)],
                "rneck": [3 * math.cos(2 * w + 2.0), -4], "rhead": [-2 * math.cos(2 * w + 2.0)],
                "tail": [2, 10 * math.sin(w - 0.5), 4]}
    return gait(t, 1.3, {"hl": 0.0, "fl": 0.25, "hr": 0.5, "fr": 0.75}, 0.7, 0.07, 0.04, body)


def heads(n, h, spread=0.0, ln=None, lh=None, rn=None, rh=None):
    """All three at once: neck pitch `n`, head pitch `h`, the side necks leaning out by `spread`; any side's own."""
    return {"neck": [n], "head": [h], "lneck": ln or [n, spread], "lhead": lh or [h], "rneck": rn or [n, -spread], "rhead": rh or [h]}


ATTACKS = {
    "attack_triple": ("Triple bite", "Rears all three heads back, the side heads snap down first and the middle one lands the bite.", 0.95, [
        (0.0, REST),
        (0.25, {"body": [-0.02, 0, -2], "tail": [-4]} | heads(18, 14, 10), "out"),
        (0.38, {"body": [0.01, -0.005, -2], "tail": [6]} | heads(10, 6, 6, ln=[-16, -6], lh=[-10], rn=[-16, 6], rh=[-10]), "in"),
        (0.44, {"body": [0.04, -0.015, -4], "fl": [0, 0.03, 0], "tail": [20, 0, 8]} | heads(-22, -12, 0, ln=[-14, -8], lh=[-6], rn=[-14, 8], rh=[-6]), "in"),
        (0.6, {"body": [0.02, -0.01, -2], "fl": [0, 0.03, 0], "tail": [12, 0, 6]} | heads(-8, 4, 0, ln=[-4, 0], rn=[-4, 0]), "out"),
        (0.95, REST)]),
}
POWERS = {
    "power_breath": ("Eclipse breath", "Rears up and draws all three heads back, then thrusts them forward together and breathes on the ground ahead.", 1.6, [
        (0.0, REST),
        (0.35, {"body": [-0.03, 0.005, 3], "spine": [2], "tail": [10, 0, 6]} | heads(24, 20, OUT), "out"),
        (0.7, {"body": [-0.045, 0.008, 4], "spine": [3], "tail": [14, 0, 8]} | heads(30, 28, OUT + 4), "out"),
        (0.92, {"body": [0.04, -0.01, -3], "spine": [-2], "fl": [0, 0.03, 0], "fr": [0, 0.03, 0], "tail": [24, 0, 10]} | heads(-10, -14, 4), "in"),
        (1.2, {"body": [0.035, -0.008, -2], "spine": [-2], "fl": [0, 0.03, 0], "fr": [0, 0.03, 0], "tail": [18, 0, 8]} | heads(-8, -10, 4)),
        (1.6, REST)]),
}
HITS = {
    "hit_flinch": ("Flinch", "The heads jerk up and back from the blow, the body rocks back, then braces.", 0.4, [
        (0.0, REST),
        (0.1, {"body": [-0.03, 0.004, 3], "tail": [8, -15]} | heads(10, 12, 10, lh=[12, 8], rh=[12, -8]), "out"),
        (0.4, REST)]),
}
FALLS = {
    "fall_collapse": ("Collapse", "Sways, its legs give way and it sinks onto its belly, the necks sagging; the heads stay up off the ground.", 1.2, [
        (0.0, REST),
        (0.3, {"body": [0, 0, 4], "tail": [4]} | heads(10, 8, 6)),
        (0.8, {"drop": [0.35], "body": [0, 0, -1], "spine": [-1], "tail": [-10, 10]} | heads(-18, 10, 14)),
        (1.2, {"drop": [0.45], "body": [0, 0, -2], "spine": [-1], "tail": [-12, 20]} | heads(-22, 14, 18, lh=[14, 10], rh=[14, -10]))]),
}
WINS = {
    "win_roar": ("Three-head roar", "Raises all three heads high, spread wide, and roars at the sky, shaking them.", 1.6, [
        (0.0, REST),
        (0.4, {"body": [-0.03, 0.006, 4], "spine": [2], "tail": [20, 0, 10]} | heads(20, 30, 20, lh=[30, 10], rh=[30, -10]), "out"),
        (0.75, {"body": [-0.03, 0.006, 4], "spine": [2], "tail": [22, 12, 10]} | heads(22, 34, 20, lh=[34, 18], rh=[34, -4])),
        (1.1, {"body": [-0.03, 0.006, 4], "spine": [2], "tail": [22, -12, 10]} | heads(22, 34, 20, lh=[34, 4], rh=[34, -18])),
        (1.6, REST)]),
}

CLIPS = {
    "idle_sway": ("Three-head sway", "idle", "Breathing slowly, each head swaying and looking round in its own time.", 4.8, idle_sway, True),
    "walk_heavy": ("Heavy walk", "walk", "One foot at a time, the body rolling, the heads bobbing out of step.", 1.3, walk_heavy, True),
}
for kind, table in (("attack", ATTACKS), ("power", POWERS), ("hit", HITS), ("fall", FALLS), ("win", WINS)):
    for k, (name, desc, secs, keys) in table.items():
        CLIPS[k] = (name, kind, desc, secs, rp.keyed(keys), False)
