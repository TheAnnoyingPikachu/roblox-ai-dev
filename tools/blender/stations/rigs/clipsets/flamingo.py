"""The flamingos' own clips: a bird on two long legs that bend backwards, all neck. It acts with its neck and head: a
peck is a whip of the neck, a look is a slow periscope turn. Lengths and blow times are the game's (idle loop 4.8 s,
attack 0.95 s with the blow at 0.44, power 1.6 s with the blow at 0.92, hit 0.4 s, fall 1.2 s, win 1.6 s). It stands
on "hl" and "hr" ([side, forward, up] from where each foot stands); its wings are folded and ride with the body. A
positive pitch lifts (the chest, the neck, the beak); a negative one reaches forward and down."""
import math, os, sys
sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
import rigpose as rp
from clipsets.quad import cyc, gait, mix, span, TAU

SPRING = (3.2, 0.5)  # tail feathers: a stiff fan, it only bobs after a move
LIMIT = 10.0  # (degrees a tail bone may lag: most of a bird is feathers, and they must not fold)
LOOP = 4.8
JUMP = [1, 1, 1, 1]


def U(**pose):
    return pose


# --- idles ----------------------------------------------------------------------------------------------------------
def idle_oneleg(t):  # the flamingo's own: draws one foot up under its body and stands on the other, neck swaying
    up = span(t, 0.5, 4.4)
    return {"body": [0, 0.004 * cyc(t, 2.4), 1.5 * up, 0, -2.5 * up, -0.012 * up], "spine": [1.5 * cyc(t, 2.4)],
            "neck": [3 * cyc(t, 2.4, 0.1), 10 * cyc(t, 4.8), 3 * cyc(t, 4.8, 0.2) * up], "head": [-3 * cyc(t, 2.4, 0.2), 12 * cyc(t, 4.8, 0.08)],
            "hl": [0.01 * up, 0.03 * up, 0.16 * up], "tail": [3 * up, 8 * cyc(t, 2.4), 0]}


def idle_preen(t):  # curls its neck round and back to preen a wing, twice, then shakes its tail
    p = span(t, 0.6, 3.4)
    nib = math.sin(TAU * t / 0.3) * p
    shake = span(t, 3.6, 4.5) * math.sin(TAU * t / 0.16)
    return {"body": [0, 0.004 * cyc(t, 2.4), 2 * p, 6 * p, 3 * p], "spine": [2 * p, 10 * p],
            "neck": [-14 * p + 2 * nib, 80 * p, 6 * p], "head": [-22 * p + 5 * nib, 46 * p, 10 * p],
            "tail": [4 * p, 16 * shake + 6 * cyc(t, 2.4), 0]}


def idle_scan(t):  # head as high as it goes, a slow turn to one side and the other, with a quick bob between
    look = cyc(t, 4.8)
    bob = span(t, 2.1, 2.7)
    return {"body": [0, 0.004 * cyc(t, 2.4) + 0.006, 3], "spine": [3 + 1.5 * cyc(t, 2.4)],
            "neck": [8 - 26 * bob, 22 * look], "head": [-4 + 16 * bob, 24 * look], "tail": [2, 8 * cyc(t, 2.4), 0]}


# --- walks and runs -------------------------------------------------------------------------------------------------
def walk_stalk(t):  # the game's pace: long deliberate steps, each foot lifted high, the head pumping back and forth
    return gait(t, 0.62, {"hl": 0.0, "hr": 0.5}, 0.6, 0.07, 0.06,
                lambda c: {"body": [0, 0.006 * math.cos(2 * TAU * c), -2, 3 * math.sin(TAU * c), 2 * math.sin(TAU * c), 0.006 * math.sin(TAU * c)],
                           "spine": [0, -3 * math.sin(TAU * c)], "neck": [-8 * math.cos(2 * TAU * c), -2 * math.sin(TAU * c)],
                           "head": [7 * math.cos(2 * TAU * c), 0], "tail": [0, 8 * math.sin(TAU * c + 0.8), 0]})


def run_sprint(t):  # flat out: the body level, the neck stretched forward, long strides
    return gait(t, 0.4, {"hl": 0.0, "hr": 0.5}, 0.45, 0.1, 0.07,
                lambda c: {"body": [0.01, 0.012 * math.cos(2 * TAU * c) - 0.01, -8, 4 * math.sin(TAU * c), 3 * math.sin(TAU * c)],
                           "spine": [-3, -4 * math.sin(TAU * c)], "neck": [-34 - 5 * math.cos(2 * TAU * c)], "head": [26],
                           "tail": [10, 8 * math.sin(TAU * c + 0.8), 0]})


def run_prance(t):  # a showy trot: knees high, chest out, the neck an upright S
    return gait(t, 0.5, {"hl": 0.0, "hr": 0.5}, 0.5, 0.06, 0.1,
                lambda c: {"body": [0, 0.014 * abs(math.sin(TAU * c)), 5, 2 * math.sin(TAU * c), 2 * math.sin(TAU * c)],
                           "spine": [4], "neck": [10 + 4 * math.cos(2 * TAU * c)], "head": [-10 - 4 * math.cos(2 * TAU * c)],
                           "tail": [8, 10 * math.sin(TAU * c + 0.8), 0]})


# --- one-shots -----------------------------------------------------------------------------------------------------
ATTACKS = {
    "attack_peck": ("Peck", "Coils its neck back, then whips its beak forward and down like a pickaxe.", 0.95, [
        (0.0, U()),
        (0.24, U(body=[-0.015, 0.006, 6], spine=[4], neck=[24], head=[-14], hr=[0, -0.02, 0], tail=[-6]), "out"),
        (0.44, U(body=[0.04, -0.012, -12], spine=[-6], neck=[-58], head=[-16], hl=[0, 0.04, 0], tail=[16]), "in"),
        (0.52, U(body=[0.038, -0.008, -10], spine=[-5], neck=[-50], head=[-10], hl=[0, 0.04, 0], tail=[10]), "out"),
        (0.76, U(body=[0.012, 0, -3], neck=[-12], head=[2], hl=[0, 0.02, 0])),
        (0.95, U())]),
    "attack_kick": ("Front kick", "Leans back on one leg and snaps the other foot straight out.", 0.95, [
        (0.0, U()),
        (0.24, U(body=[-0.02, 0.004, 10, 0, 3, 0.012], spine=[4], neck=[-10], head=[6], hr=[0, -0.02, 0.14], tail=[-10]), "out"),
        (0.44, U(body=[0.0, 0.006, 16, 0, 4, 0.014], spine=[6], neck=[-22], head=[10], hr=[0, 0.22, 0.14], tail=[-14]), "in"),
        (0.52, U(body=[0.0, 0.006, 14, 0, 4, 0.014], spine=[5], neck=[-18], head=[8], hr=[0, 0.19, 0.13], tail=[-10]), "out"),
        (0.76, U(body=[-0.005, 0.002, 4, 0, 1, 0.006], neck=[-4], hr=[0, 0.03, 0.05])),
        (0.95, U())]),
    "attack_sweep": ("Neck sweep", "Swings its whole neck out to one side and scythes it across, beak first.", 0.95, [
        (0.0, U()),
        (0.24, U(body=[-0.01, 0.002, 2, 14], spine=[2, 12], neck=[-10, 44, 8], head=[0, 20], tail=[0, -14]), "out"),
        (0.44, U(body=[0.03, -0.01, -8, -16], spine=[-4, -14], neck=[-34, -50, -8], head=[-6, -22], hl=[0, 0.03, 0], tail=[6, 22]), "in"),
        (0.52, U(body=[0.03, -0.008, -7, -18], spine=[-4, -15], neck=[-30, -56, -8], head=[-4, -24], hl=[0, 0.03, 0], tail=[6, 26]), "out"),
        (0.76, U(body=[0.01, 0, -2, -6], spine=[-1, -5], neck=[-8, -16], head=[0, -6], hl=[0, 0.015, 0])),
        (0.95, U())]),
}

POWERS = {
    "power_call": ("Skyward call", "Sinks, gathers, then throws its head straight up and calls; the call shakes its whole body.", 1.6, [
        (0.0, U()),
        (0.3, U(drop=[0.3], body=[0, 0, -8], spine=[-5], neck=[-30], head=[14], tail=[-8]), "out"),
        (0.7, U(drop=[0.34], body=[0, 0, -10], spine=[-6], neck=[-36], head=[18], tail=[-10])),
        (0.92, U(body=[0, 0.02, 10], spine=[6], neck=[26], head=[34], hl=[0.01, 0, 0], hr=[-0.01, 0, 0], tail=[22]), "in"),
        (1.02, U(body=[0, 0.018, 11], spine=[6, 3], neck=[28, 4], head=[38, 4], hl=[0.01, 0, 0], hr=[-0.01, 0, 0], tail=[16, 8]), "out"),
        (1.28, U(body=[0, 0.016, 9], spine=[5, -3], neck=[24, -4], head=[34, -4], hl=[0.01, 0, 0], hr=[-0.01, 0, 0], tail=[14, -8])),
        (1.6, U())]),
    "power_stomp": ("Storm stomp", "Lifts one foot high, holds it, and drives it into the ground with its whole weight.", 1.6, [
        (0.0, U()),
        (0.3, U(body=[-0.01, 0.006, 6, 0, -4, -0.014], spine=[3], neck=[10], head=[-8], hl=[0, 0.03, 0.16], tail=[-6]), "out"),
        (0.72, U(body=[-0.014, 0.012, 9, 0, -5, -0.016], spine=[5], neck=[16], head=[-12], hl=[0, 0.05, 0.22], tail=[-10])),
        (0.92, U(drop=[0.22], body=[0.03, 0, -10], spine=[-6], neck=[-26], head=[10], hl=[0, 0.07, 0], tail=[24]), "in"),
        (1.02, U(drop=[0.16], body=[0.028, 0, -8], spine=[-5], neck=[-20], head=[8], hl=[0, 0.07, 0], tail=[14]), "out"),
        (1.34, U(body=[0.012, 0, -2], neck=[-6], hl=[0, 0.03, 0])),
        (1.6, U())]),
    "power_whirl": ("Whirl", "Winds its neck round behind it, then unwinds in a full sweep with a hop.", 1.6, [
        (0.0, U()),
        (0.34, U(drop=[0.18], body=[-0.01, 0, 0, 22], spine=[0, 16], neck=[-8, 70, 8], head=[-6, 34], tail=[0, -20]), "out"),
        (0.7, U(drop=[0.24], body=[-0.012, 0, -2, 26], spine=[-2, 18], neck=[-10, 78, 8], head=[-8, 38], tail=[0, -24])),
        (0.92, U(carry=JUMP, body=[0.02, 0.05, -4, -24], spine=[-2, -18], neck=[-30, -64, -8], head=[-4, -30], hl=[0, 0, 0.03], hr=[0, 0, 0.03], tail=[10, 30]), "in"),
        (1.04, U(drop=[0.12], body=[0.02, 0, -4, -28], spine=[-2, -20], neck=[-26, -70, -8], head=[-4, -32], tail=[6, 34]), "out"),
        (1.34, U(body=[0.008, 0, -1, -8], spine=[0, -6], neck=[-6, -18], head=[0, -8])),
        (1.6, U())]),
}

HITS = {
    "hit_recoil": ("Recoil", "Its neck snaps back into a tight S and it hops half a step away.", 0.4, [
        (0.0, U()),
        (0.08, U(body=[-0.03, 0.006, 8], spine=[5], neck=[30], head=[-26], hl=[0, -0.03, 0], tail=[-10]), "out"),
        (0.22, U(body=[-0.014, 0, 3], neck=[10], head=[-8], hl=[0, -0.015, 0], hr=[0, -0.015, 0])),
        (0.4, U())]),
    "hit_duck": ("Duck", "Drops low on its legs and tucks its head down against its chest.", 0.4, [
        (0.0, U()),
        (0.08, U(drop=[0.3], body=[-0.01, 0, -6], spine=[-4], neck=[-40, 10], head=[-30, 6], tail=[12]), "out"),
        (0.22, U(drop=[0.16], body=[-0.005, 0, -3], neck=[-18, 4], head=[-12])),
        (0.4, U())]),
}

FALLS = {
    "fall_fold": ("Fold", "Its legs fold under it; it sits down hard and its neck sinks to the ground in front of it.", 1.2, [
        (0.0, U()),
        (0.2, U(body=[0, 0.006, 5], neck=[12], head=[-8]), "out"),
        (0.55, U(drop=[0.95], body=[-0.01, 0, 4], spine=[2], neck=[10], head=[-6], tail=[-6]), "in"),
        (0.66, U(drop=[0.9], body=[-0.01, 0, 6], spine=[3], neck=[16], head=[-10]), "out"),
        (1.0, U(drop=[0.97], body=[0.0, 0, -8], spine=[-6], neck=[-84, 10], head=[-10, 0, 10], tail=[6, 10]), "in"),
        (1.2, U(drop=[0.98], body=[0.0, 0, -10], spine=[-7], neck=[-92, 12], head=[-8, 0, 14], tail=[6, 12]), "out")]),
    "fall_topple": ("Topple", "Stiffens, sways on its long legs, and goes over sideways with its neck trailing.", 1.2, [
        (0.0, U()),
        (0.28, U(body=[0, 0.004, 4, 0, -6], spine=[3], neck=[10, 0, -8], head=[-6, 0, -8]), "out"),
        (0.84, U(root=[84, 0.12, 0, 0], neck=[-20, 0, 14], head=[-6, 0, 0], hl=[0, 0.02, 0.03], hr=[0, 0.04, 0.05], tail=[0, 14]), "in"),
        (0.94, U(root=[79, 0.12, 0, 0], neck=[-14, 0, 6], head=[-2, 0, 6], hl=[0, 0.02, 0.04], hr=[0, 0.04, 0.06], tail=[0, 18]), "out"),
        (1.2, U(root=[86, 0.12, 0, 0], neck=[-24, 0, 16], head=[-8, 0, 0], hl=[0, 0.02, 0.03], hr=[0, 0.04, 0.05], tail=[0, 16]), "in")]),
}

WINS = {
    "win_strut": ("Strut", "Chest out, neck high, it marches on the spot with its knees up and tosses its head.", 1.6, [
        (0.0, U()),
        (0.2, U(body=[0, 0.008, 6, 0, -3, -0.01], spine=[4], neck=[10], head=[-8], hl=[0, 0.02, 0.12], tail=[10]), "out"),
        (0.5, U(body=[0, 0.008, 6, 0, 3, 0.01], spine=[4], neck=[12], head=[-10], hr=[0, 0.02, 0.12], tail=[10, 10])),
        (0.8, U(body=[0, 0.008, 6, 0, -3, -0.01], spine=[4], neck=[10], head=[-8], hl=[0, 0.02, 0.12], tail=[10, -10])),
        (1.1, U(body=[0, 0.008, 6, 0, 3, 0.01], spine=[4], neck=[12], head=[-10], hr=[0, 0.02, 0.12], tail=[10, 10])),
        (1.6, U(body=[0, 0.01, 5], spine=[4], neck=[16], head=[10], tail=[8]), "over")]),
    "win_bow": ("Bow and rise", "Sweeps its head down to its feet in a deep bow, then rises to its full height.", 1.6, [
        (0.0, U()),
        (0.5, U(drop=[0.2], body=[0.01, 0, -12], spine=[-6], neck=[-80], head=[20], tail=[18]), "out"),
        (0.8, U(drop=[0.22], body=[0.01, 0, -13], spine=[-6], neck=[-84], head=[24], tail=[20])),
        (1.25, U(body=[0, 0.016, 7], spine=[5], neck=[20], head=[8], tail=[4]), "over"),
        (1.6, U(body=[0, 0.012, 5], spine=[4], neck=[16], head=[4, 10], tail=[6]))]),
}

CLIPS = {
    "idle_oneleg": ("One leg", "idle", "Draws one foot up under its body and stands on the other, neck swaying.", LOOP, idle_oneleg, True),
    "idle_preen": ("Preen", "idle", "Curls its neck round to preen a wing, then shakes its tail.", LOOP, idle_preen, True),
    "idle_scan": ("Periscope", "idle", "Head high, a slow turn to each side with a quick bob between.", LOOP, idle_scan, True),
    "walk_stalk": ("Stalk", "run", "The game's pace: long deliberate steps, feet lifted high, the head pumping.", 0.62, walk_stalk, True),
    "run_sprint": ("Sprint", "run", "Flat out: the neck stretched forward, long strides.", 0.4, run_sprint, True),
    "run_prance": ("Prance", "run", "A showy trot: knees high, chest out.", 0.5, run_prance, True),
}
for kind, table in (("attack", ATTACKS), ("power", POWERS), ("hit", HITS), ("fall", FALLS), ("win", WINS)):
    for k, (name, desc, secs, keys) in table.items():
        CLIPS[k] = (name, kind, desc, secs, rp.keyed(keys), False)


# --- staged power attacks (STATION-272): performed over the battle in the Phoenix Flamingo's power films' place, keyed
# to their books (PowerFlipbooks.STAGES; the battle moves the bird along the path, these key only its body; its fire
# wings are its spell's) ------------------------------------------------------------------------------------------------
CRY = U(body=[0, 0.02, 10], spine=[6], neck=[26], head=[34], tail=[22])  # head thrown up, beak to the sky (power_call's)


def _cry(pose, t, a, b, loop):  # the cry shakes its head
    u = span(t, a, b, loop)
    if u:
        head = (list(pose.get("head", [])) + [0.0, 0.0, 0.0])[:3]
        head[0] += 3 * u * math.sin(TAU * 6 * t)
        pose["head"] = head
    return pose


QUILLS = 2.0
_quills = rp.keyed([  # coils its neck back, hops as it throws it forward (the quills fly), lands, then cries
    (0.0, U()),
    (0.38, U(drop=[0.15], body=[-0.015, 0, 8], spine=[4], neck=[24], head=[-14], hr=[0, -0.02, 0], tail=[-10]), "out"),
    (0.50, U(drop=[0.2], body=[-0.02, 0, 10], spine=[5], neck=[27], head=[-15], hr=[0, -0.02, 0], tail=[-12])),
    (0.58, U(carry=JUMP, body=[0.02, 0.04, -10], spine=[-6], neck=[-48], head=[-14], hl=[0, 0, 0.03], hr=[0, 0, 0.03],
             tail=[16]), "in"),
    (0.70, U(carry=JUMP, body=[0.02, 0.05, -8], spine=[-5], neck=[-44], head=[-10], hl=[0, 0, 0.04], hr=[0, 0, 0.04],
             tail=[14])),
    (0.82, U(drop=[0.12], body=[0.02, 0, -6], spine=[-4], neck=[-30], head=[-6], tail=[10]), "in"),
    (1.0, U(body=[0.01, 0, -2], neck=[-8], head=[0], tail=[4]), "out"),
    (1.25, CRY, "out"),
    (1.6, U(body=[0, 0.016, 9], spine=[5], neck=[24], head=[32], tail=[14])),
    (QUILLS, U())])


def power_quills(t):
    return _cry(_quills(t), t, 1.05, 1.75, QUILLS)


REBIRTH = 6.0
# flying: level, the neck out in front, the legs trailing (further back, the thigh's turn nears a half turn, which the
# game's turns cannot hold exactly: export_game.py's check stops it)
FLY = U(carry=JUMP, body=[0, 0.02, -22], spine=[-4], neck=[-36], head=[22], hl=[0, -0.1, 0.16], hr=[0, -0.1, 0.16],
        tail=[-6])
_rebirth = rp.keyed([
    (0.0, U()),
    (0.40, U(drop=[0.1], body=[0, 0, -4], neck=[-10], head=[6], tail=[-4]), "out"),  # it gathers
    (0.80, U(body=[-0.01, 0.02, 12], spine=[6], neck=[28], head=[36], tail=[22]), "out"),  # and cries, leaning back
    (1.05, U(body=[-0.01, 0.018, 11], spine=[6], neck=[26], head=[34], tail=[20])),
    (1.20, U(drop=[0.25], body=[0, 0, -6], spine=[-3], neck=[-12], head=[8], tail=[-6]), "in"),  # bursts into flame
    (1.40, U(drop=[0.28], body=[0, 0, -8], spine=[-4], neck=[-16], head=[10], tail=[-8])),
    (1.60, FLY, "in"),  # springs up and flies
    (2.75, U(carry=JUMP, body=[0, 0.02, -20], spine=[-3], neck=[-34], head=[20], hl=[0, -0.1, 0.16], hr=[0, -0.1, 0.16],
             tail=[-4])),
    (3.15, U(carry=JUMP, body=[0.02, 0.02, -40], spine=[-6], neck=[-30], head=[0], hl=[0, -0.06, 0.1], hr=[0, -0.06, 0.1],
             tail=[10])),  # and dives, head first
    (82 / 24, U(drop=[0.25], body=[0.03, 0, -12], spine=[-6], neck=[-30], head=[8], hl=[0, 0.07, 0], tail=[24]), "in"),
    (3.62, U(drop=[0.18], body=[0.028, 0, -9], spine=[-5], neck=[-22], head=[6], hl=[0, 0.07, 0], tail=[14])),
    (4.20, U(body=[0.01, 0, -1], neck=[-2], head=[0], hl=[0, 0.03, 0], tail=[6]), "out"),
    (4.70, CRY, "out"),  # cries with its wings of fire spread
    (4.92, U(body=[0, 0.016, 9], spine=[5], neck=[24], head=[32], tail=[16])),
    (5.00, U(drop=[0.14], body=[0, 0, 2], neck=[6], head=[6], tail=[6]), "out"),  # and hops home
    (5.10, U(carry=JUMP, body=[0, 0.04, 4], neck=[4], head=[2], hl=[0, 0, 0.05], hr=[0, 0, 0.05], tail=[12]), "in"),
    (5.48, U(carry=JUMP, body=[0, 0.04, 2], hl=[0, 0, 0.05], hr=[0, 0, 0.05], tail=[10])),
    (5.60, U(drop=[0.12], body=[0, 0, -3], neck=[-4], head=[-2], tail=[8]), "in"),
    (REBIRTH, U())])


def power_rebirth(t):
    return _cry(_cry(_rebirth(t), t, 0.5, 1.2, REBIRTH), t, 4.45, 4.95, REBIRTH)


CLIPS["power_quills"] = ("Flame quills", "power", "Coils its neck back, hops as it throws it forward and the quills fly, "
                         "lands, and cries to the sky.", QUILLS, power_quills, False)
CLIPS["power_rebirth"] = ("Rebirth", "power", "Cries, crouches as it bursts into flame, flies up with its legs trailing, "
                          "dives head first onto the foes; cries with its wings of fire, and hops back home.", REBIRTH,
                          power_rebirth, False)


# --- the Frost Phoenix Flamingo's (STATION-278) ---------------------------------------------------------------------
def _turn(n):
    return [0, 0, 0, 0, 360 * n]


CRESCENT = 2.0
power_crescent = rp.keyed([  # winds itself up on one leg, spins once round on it and stops dead with the kick (attack_kick's)
    (0.0, U()),
    (0.22, U(drop=[0.14], body=[-0.01, 0, 2, 18], spine=[0, 8], neck=[-6, 24], head=[0, 14], hr=[0, -0.03, 0.06],
             tail=[0, -12]), "out"),
    (0.36, U(drop=[0.16], body=[-0.012, 0, 2, 22], spine=[0, 10], neck=[-6, 28], head=[0, 16], hr=[0, -0.04, 0.10],
             tail=[0, -14])),
    (0.46, U(body=[0, 0.01, 6, -10], spine=[2, -6], neck=[4, -16], head=[0, -10], hr=[0.06, 0.02, 0.16], tail=[0, 16],
             root=_turn(1 / 6)), "in"),
    (0.64, U(body=[0, 0.012, 8, -6], spine=[3, -4], neck=[6, -10], head=[0, -6], hr=[0.08, 0.06, 0.18], tail=[0, 12],
             root=_turn(11 / 12)), "linear"),
    (0.70, U(body=[0, 0.006, 14, 0, 4, 0.014], spine=[6], neck=[-20], head=[10], hr=[0, 0.22, 0.15], tail=[-14],
             root=_turn(1)), "out"),
    (19 / 24, U(body=[0, 0.006, 15, 0, 4, 0.014], spine=[6], neck=[-22], head=[10], hr=[0, 0.21, 0.14], tail=[-12],
                root=_turn(1))),
    (1.05, U(body=[0, 0.006, 12, 0, 3, 0.012], spine=[5], neck=[-16], head=[8], hr=[0, 0.16, 0.12], tail=[-8],
             root=_turn(1))),
    (1.35, U(body=[-0.004, 0.002, 4, 0, 1, 0.006], neck=[-4], hr=[0, 0.03, 0.05], root=_turn(1)), "out"),
    (1.62, U(body=[0, 0.014, 7], spine=[5], neck=[20], head=[8], tail=[4], root=_turn(1)), "over"),
    (CRESCENT, U(root=_turn(1)))])

ZERO = 6.0
# flying, its legs trailing less far than FLY's: this one's thighs are at their half turn there
GLIDE = {**FLY, "hl": [0, -0.06, 0.1], "hr": [0, -0.06, 0.1]}
# pulled up short in the air, its feet thrown forward, beating back
BRAKE = U(carry=JUMP, body=[-0.01, 0.02, 22], spine=[6], neck=[14], head=[-16], hl=[0, 0.1, 0.06], hr=[0, 0.08, 0.08],
          tail=[-24])
power_zero = rp.keyed([
    (0.0, U()),
    (0.35, U(drop=[0.18], body=[0.005, 0, -10], spine=[-5, 6], neck=[-60, 20], head=[16, 8], tail=[14]), "out"),  # sweeps
    (0.72, U(drop=[0.2], body=[0.005, 0, -11], spine=[-5, -6], neck=[-62, -20], head=[18, -8], tail=[16])),  # its beak low
    (1.05, U(body=[0, 0.016, 8], spine=[5], neck=[22], head=[10], tail=[4]), "out"),  # and rises: its wings of ice open
    (1.22, U(drop=[0.25], body=[0, 0, -6], spine=[-3], neck=[-12], head=[8], tail=[-6]), "in"),
    (1.40, U(drop=[0.28], body=[0, 0, -8], spine=[-4], neck=[-16], head=[10], tail=[-8])),
    (1.60, GLIDE, "in"),  # springs up and flies at them, low
    (2.70, {**GLIDE, "body": [0, 0.02, -20], "spine": [-3], "neck": [-34], "head": [20], "tail": [-4]}),
    (2.95, BRAKE, "out"),  # pulls up short before them
    (3.10, U(carry=JUMP, body=[-0.012, 0.03, 26], spine=[7], neck=[16], head=[-18], hl=[0, 0.1, 0.07], hr=[0, 0.08, 0.09],
             tail=[-28])),
    (3.24, BRAKE),
    (82 / 24, U(drop=[0.25], body=[0.03, 0, -12], spine=[-6], neck=[-34], head=[14], hl=[0, 0.07, 0], tail=[24]), "in"),
    (3.62, U(drop=[0.18], body=[0.028, 0, -9], spine=[-5], neck=[-26], head=[10], hl=[0, 0.07, 0], tail=[14])),
    (4.02, U(drop=[0.14], body=[0.02, 0, -6], spine=[-3], neck=[-18], head=[8], hl=[0, 0.05, 0], tail=[10])),  # holds the cold
    (4.20, U(body=[0, 0.016, 8], spine=[5], neck=[22], head=[20], hl=[0, 0.03, 0], tail=[10]), "out"),  # the ice breaks
    (4.62, U(drop=[0.2], body=[0.01, 0, -12], spine=[-6], neck=[-80], head=[20], tail=[18]), "out"),  # its bow (win_bow's)
    (4.82, U(drop=[0.22], body=[0.01, 0, -13], spine=[-6], neck=[-84], head=[24], tail=[20])),
    (5.00, U(drop=[0.14], body=[0, 0, 2], neck=[6], head=[6], tail=[6]), "out"),  # and hops home (as the phoenix does)
    (5.10, U(carry=JUMP, body=[0, 0.04, 4], neck=[4], head=[2], hl=[0, 0, 0.05], hr=[0, 0, 0.05], tail=[12]), "in"),
    (5.48, U(carry=JUMP, body=[0, 0.04, 2], hl=[0, 0, 0.05], hr=[0, 0, 0.05], tail=[10])),
    (5.60, U(drop=[0.12], body=[0, 0, -3], neck=[-4], head=[-2], tail=[8]), "in"),
    (ZERO, U())])

CLIPS["power_crescent"] = ("Frost crescent", "power", "Winds itself up on one leg, spins once round on it and stops dead "
                           "with a kick: the crescent flies off its foot; holds, and rises tall.", CRESCENT, power_crescent,
                           False)
CLIPS["power_zero"] = ("Absolute zero", "power", "Sweeps its beak low over the ground and rises, springs up and flies at the "
                       "foes, pulls up short beating back, and lands throwing its neck forward as the cold goes out; holds "
                       "it, bows, and hops back home.", ZERO, power_zero, False)


# --- the other flamingos' staged power attacks (STATION-279) --------------------------------------------------------
def _hop(t0, dur, end):  # the hop back home: a crouch, off the ground from t0 for `dur`, the landing, and its rest pose
    return [(t0 - 0.1, U(drop=[0.14], body=[0, 0, 2], neck=[6], head=[6], tail=[6]), "out"),
            (t0, U(carry=JUMP, body=[0, 0.04, 4], neck=[4], head=[2], hl=[0, 0, 0.05], hr=[0, 0, 0.05], tail=[12]), "in"),
            (t0 + dur - 0.1, U(carry=JUMP, body=[0, 0.04, 2], hl=[0, 0, 0.05], hr=[0, 0, 0.05], tail=[10])),
            (t0 + dur + 0.02, U(drop=[0.12], body=[0, 0, -3], neck=[-4], head=[-2], tail=[8]), "in"),
            (end, U())]


def _dash(keyed, run, t, t0, t1):  # a ★ that runs in: the keyed clip, with `run` between its keys at t0 and t1
    if t < t0 or t >= t1:
        return keyed(t)
    pose = mix(keyed(t0), run(t - t0), rp.ease((t - t0) / 0.07))
    return mix(pose, keyed(t1), rp.ease((t - t1 + 0.09) / 0.09)) if t > t1 - 0.09 else pose


SPRING_UP = [  # the crouch and the spring into the air of a ★★★ that flies (the phoenix's)
    (1.22, U(drop=[0.25], body=[0, 0, -6], spine=[-3], neck=[-12], head=[8], tail=[-6]), "in"),
    (1.40, U(drop=[0.28], body=[0, 0, -8], spine=[-4], neck=[-16], head=[10], tail=[-8])),
    (1.60, GLIDE, "in"),
]
STOOP = U(carry=JUMP, body=[0.02, 0.02, -30], spine=[-5], neck=[-34], head=[0], hl=[0, -0.03, 0.07], hr=[0, -0.03, 0.07],
          tail=[10])  # diving, head first (not so steep as the phoenix, nor its legs so far back: these birds' thighs)
ALIGHT = [  # flaring, its feet brought under it, and landing on a ★★★'s hit with its neck thrown forward
    (3.30, U(carry=JUMP, body=[0.02, 0.02, -10], spine=[-3], neck=[-28], head=[6], hl=[0, 0.04, 0.05], hr=[0, 0.02, 0.06],
             tail=[16])),
    (82 / 24, U(drop=[0.18], body=[0.03, 0, -12], spine=[-6], neck=[-30], head=[8], hl=[0, 0.07, 0], tail=[24]), "in"),
    (3.62, U(drop=[0.14], body=[0.028, 0, -9], spine=[-5], neck=[-22], head=[6], hl=[0, 0.07, 0], tail=[14])),
]

# the Flamingo's
STILTKICK = 2.0
_stiltkick = rp.keyed([  # gathers, sprints in, leans back on one leg and snaps the other foot out (attack_kick's)
    (0.0, U()),
    (0.16, U(drop=[0.14], body=[-0.012, 0, 4], neck=[14], head=[-8], tail=[-8]), "out"),
    (0.30, U(drop=[0.16], body=[-0.014, 0, 5], neck=[16], head=[-9], tail=[-10])),
    (0.66, U(body=[-0.02, 0.004, 10, 0, 3, 0.012], spine=[4], neck=[-10], head=[6], hr=[0, -0.02, 0.14], tail=[-10]), "out"),
    (19 / 24, U(body=[0.0, 0.006, 16, 0, 4, 0.014], spine=[6], neck=[-22], head=[10], hr=[0, 0.22, 0.14], tail=[-14]), "in"),
    (0.90, U(body=[0.0, 0.006, 14, 0, 4, 0.014], spine=[5], neck=[-18], head=[8], hr=[0, 0.19, 0.13], tail=[-10]), "out"),
    (1.12, U(body=[-0.005, 0.002, 4, 0, 1, 0.006], neck=[-4], hr=[0, 0.03, 0.05])),
] + _hop(1.32, 0.4, STILTKICK))


def power_stiltkick(t):
    return _dash(_stiltkick, run_sprint, t, 0.3, 0.66)


FLOCK = 6.0
_flock = rp.keyed([  # sinks, throws its head up and calls the flock; springs up and flies with them, dives; bows
    (0.0, U()),
    (0.35, U(drop=[0.3], body=[0, 0, -8], spine=[-5], neck=[-30], head=[14], tail=[-8]), "out"),
    (0.60, CRY, "in"),
    (1.10, U(body=[0, 0.018, 11], spine=[6, 3], neck=[28, 4], head=[38, 4], tail=[16, 8])),
] + SPRING_UP + [
    (2.80, {**GLIDE, "body": [0, 0.02, -20], "spine": [-3], "neck": [-34], "head": [20], "tail": [-4]}),
    (3.12, STOOP),
] + ALIGHT[:1] + [(k[0], {**k[1], "drop": [0.1], "hl": [0, 0.04, 0]}, *k[2:]) for k in ALIGHT[1:]] + [  # (lighter: its thin legs)
    (4.10, U(body=[0.01, 0, -1], neck=[-2], head=[0], hl=[0, 0.04, 0], tail=[6]), "out"),
    (4.50, U(drop=[0.2], body=[0.01, 0, -12], spine=[-6], neck=[-80], head=[20], tail=[18]), "out"),  # its bow (win_bow's)
    (4.78, U(drop=[0.22], body=[0.01, 0, -13], spine=[-6], neck=[-84], head=[24], tail=[20])),
] + _hop(5.0, 0.6, FLOCK))


def power_flamboyance(t):
    return _cry(_flock(t), t, 0.55, 1.2, FLOCK)


# the King Flamingo's
CROWN = 2.0
_crown = rp.keyed([  # draws itself up, prances in, coils its neck back and brings its beak down like a pickaxe (attack_peck's)
    (0.0, U()),
    (0.16, U(body=[0, 0.01, 6], spine=[4], neck=[14], head=[-10], tail=[10]), "out"),
    (0.30, U(body=[0, 0.012, 7], spine=[4], neck=[16], head=[-12], tail=[12])),
    (0.66, U(body=[-0.015, 0.006, 6], spine=[4], neck=[24], head=[-14], hr=[0, -0.02, 0], tail=[-6]), "out"),
    (19 / 24, U(body=[0.04, -0.012, -12], spine=[-6], neck=[-58], head=[-16], hl=[0, 0.04, 0], hr=[0, -0.02, 0], tail=[16]), "in"),
    (0.90, U(body=[0.038, -0.008, -10], spine=[-5], neck=[-50], head=[-10], hl=[0, 0.04, 0], hr=[0, -0.02, 0], tail=[10]), "out"),
    (1.14, U(body=[0, 0.012, 6], spine=[4], neck=[16], head=[8], hl=[0, 0.04, 0], hr=[0, -0.02, 0], tail=[10]), "out"),
] + _hop(1.32, 0.4, CROWN))


def power_crownstrike(t):
    return _dash(_crown, run_prance, t, 0.3, 0.66)


CORONATION = 6.0
STOMP = U(carry=JUMP, body=[-0.014, 0.012, 9, 0, -5, -0.016], spine=[5], neck=[16], head=[-12], hl=[0, 0.05, 0.22],
          hr=[0, -0.04, 0.05], tail=[-10])  # in the air, one foot drawn up for the stomp (power_stomp's)
_coronation_a = rp.keyed([  # a deep bow, and it rises to its full height as its fan opens
    (0.0, U()),
    (0.40, U(drop=[0.2], body=[0.01, 0, -12], spine=[-6], neck=[-80], head=[20], tail=[18]), "out"),
    (0.70, U(drop=[0.22], body=[0.01, 0, -13], spine=[-6], neck=[-84], head=[24], tail=[20])),
    (1.05, U(body=[0, 0.016, 7], spine=[5], neck=[20], head=[8], tail=[4]), "over"),
    (1.32, U(body=[0, 0.014, 6], spine=[4], neck=[18], head=[6, 10], tail=[6])),
    (1.45, U(drop=[0.12], body=[0, 0, -2], neck=[4], head=[0], tail=[8]), "in"),
])
_coronation_c = rp.keyed([  # the leap with one foot drawn up, the stomp, and its strut over them (win_strut's)
    (2.86, U(drop=[0.2], body=[0, 0, -4], neck=[-8], head=[6], tail=[-6])),
    (3.02, STOMP, "in"),
    (3.26, {**STOMP, "body": [-0.01, 0.012, 6, 0, -5, -0.016], "hl": [0, 0.07, 0.2]}),
    (82 / 24, U(drop=[0.22], body=[0.03, 0, -10], spine=[-6], neck=[-26], head=[10], hl=[0, 0.07, 0], tail=[24]), "in"),
    (3.60, U(drop=[0.16], body=[0.028, 0, -8], spine=[-5], neck=[-20], head=[8], hl=[0, 0.07, 0], tail=[14]), "out"),
    (3.95, U(body=[0.012, 0.006, 5], spine=[4], neck=[10], head=[-6], hl=[0, 0.07, 0], tail=[10]), "out"),
    (4.15, U(body=[0.012, 0.008, 6, 0, 3, 0.01], spine=[4], neck=[12], head=[-10], hl=[0, 0.07, 0], hr=[0, 0.02, 0.12], tail=[10, 10])),
    (4.40, U(body=[0.012, 0.008, 6, 0, -3, -0.01], spine=[4], neck=[10], head=[-8], hl=[0, 0.07, 0.12], hr=[0, 0.02, 0], tail=[10, -10])),
    (4.65, U(body=[0.012, 0.008, 6, 0, 3, 0.01], spine=[4], neck=[12], head=[-10], hl=[0, 0.07, 0], hr=[0, 0.02, 0.12], tail=[10, 10])),
    (4.88, U(body=[0.01, 0.01, 5], spine=[4], neck=[16], head=[10], hl=[0, 0.07, 0], hr=[0, 0.02, 0], tail=[8])),
] + _hop(5.06, 0.48, CORONATION))


def power_coronation(t):
    if t < 1.45:
        return _coronation_a(t)
    if t >= 2.86:
        return _coronation_c(t)
    pose = mix(_coronation_a(1.45), run_sprint(t - 1.45), rp.ease((t - 1.45) / 0.14))
    return mix(pose, _coronation_c(2.86), rp.ease((t - 2.72) / 0.14)) if t > 2.72 else pose


# the Thunderbird Flamingo's
CALL = 2.0
PLANT = {"hl": [0.01, 0, 0], "hr": [-0.01, 0, 0]}
_call = rp.keyed([  # sinks and gathers, then throws its head straight up and calls the bolt down (power_call's)
    (0.0, U()),
    (0.22, U(drop=[0.3], body=[0, 0, -8], spine=[-5], neck=[-30], head=[14], tail=[-8]), "out"),
    (0.46, U(drop=[0.34], body=[0, 0, -10], spine=[-6], neck=[-36], head=[18], tail=[-10])),
    (0.62, U(body=[0, 0.02, 10], spine=[6], neck=[26], head=[34], **PLANT, tail=[22]), "in"),
    (19 / 24, U(body=[0, 0.018, 11], spine=[6, 3], neck=[28, 4], head=[38, 4], **PLANT, tail=[16, 8]), "out"),
    (1.15, U(body=[0, 0.016, 9], spine=[5, -3], neck=[24, -4], head=[34, -4], **PLANT, tail=[14, -8])),
    (1.45, U(body=[0, 0.01, 4], neck=[10], head=[6], **PLANT, tail=[8]), "out"),
    (CALL, U())])


def power_thundercall(t):
    return _cry(_call(t), t, 0.6, 1.2, CALL)


SKY = 6.0
_sky = rp.keyed([  # stomps one foot, then the other, as the storm gathers; springs up into it, and comes down with the bolt
    (0.0, U()),
    (0.22, U(body=[-0.01, 0.006, 6, 0, -4, -0.014], spine=[3], neck=[10], head=[-8], hl=[0, 0.03, 0.16], tail=[-6]), "out"),
    (0.42, U(drop=[0.16], body=[0.01, 0, -6], spine=[-4], neck=[-16], head=[8], hl=[0, 0.03, 0], tail=[16]), "in"),
    (0.66, U(body=[-0.01, 0.006, 6, 0, 4, 0.014], spine=[3], neck=[10], head=[-8], hl=[0, 0.03, 0], hr=[0, 0.03, 0.16], tail=[-6]), "out"),
    (0.86, U(drop=[0.16], body=[0.01, 0, -6], spine=[-4], neck=[-16], head=[8], hl=[0, 0.03, 0], hr=[0, 0.03, 0], tail=[16]), "in"),
    (1.08, U(body=[0, 0.012, 6], spine=[4], neck=[16], head=[20], hl=[0, 0.03, 0], hr=[0, 0.03, 0], tail=[10]), "out"),
] + SPRING_UP + [
    (2.10, {**GLIDE, "body": [0, 0.02, 4], "spine": [2], "neck": [-14], "head": [10], "tail": [-12]}),  # climbing
    (2.80, {**GLIDE, "body": [0, 0.02, -6], "spine": [0], "neck": [-22], "head": [16], "tail": [-8]}),
    (3.10, STOOP),
] + ALIGHT + [
    (4.20, U(body=[0.01, 0, -1], neck=[-2], head=[0], hl=[0, 0.03, 0], tail=[6]), "out"),
    (4.70, CRY, "out"),
    (4.88, U(body=[0, 0.016, 9], spine=[5], neck=[24], head=[32], tail=[16])),
] + _hop(5.0, 0.6, SKY))


def power_skybreaker(t):
    return _cry(_sky(t), t, 4.45, 4.95, SKY)


CLIPS["power_stiltkick"] = ("Stilt kick", "power", "Gathers, sprints in, leans back on one leg and snaps the other foot out; "
                            "hops back home.", STILTKICK, power_stiltkick, False)
CLIPS["power_flamboyance"] = ("Flamboyance", "power", "Throws its head up and calls the flock, springs up and flies with them, "
                              "dives head first onto the foes; bows, and hops back home.", FLOCK, power_flamboyance, False)
CLIPS["power_crownstrike"] = ("Crown strike", "power", "Draws itself up, prances in, coils its neck back and brings its beak "
                              "down like a pickaxe; rises tall, and hops back home.", CROWN, power_crownstrike, False)
CLIPS["power_coronation"] = ("Coronation", "power", "Bows deep and rises to its full height, runs, leaps with one foot drawn up "
                             "and stomps down on the foes; struts over them, and hops back home.", CORONATION, power_coronation,
                             False)
CLIPS["power_thundercall"] = ("Thunder call", "power", "Sinks and gathers, then throws its head straight up and calls; holds the "
                              "call as the bolt lands.", CALL, power_thundercall, False)
CLIPS["power_skybreaker"] = ("Skybreaker", "power", "Stomps one foot, then the other, springs up into the storm and dives head "
                             "first onto the foes with the bolt; cries, and hops back home.", SKY, power_skybreaker, False)
