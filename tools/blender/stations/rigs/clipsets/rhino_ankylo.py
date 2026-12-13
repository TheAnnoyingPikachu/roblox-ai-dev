"""The Ankylo Rhino's clips (variants/rhino_ankylo.py): the rhino's, two of its tail club, and a fall that drops the
club. It turns its back on the foe to hit: "root"'s fifth number is the turn, kept to a whole circle so the clip ends facing the way it began."""
import rigpose as rp
from clipsets.rhino import CLIPS as RHINO, FALLS

SPRING = (3.5, 0.42)  # a long heavy tail: stiffer than the rhino's, or its club drags on the ground
ALL = [1, 1, 1, 1]


def turned(yaw, up=0.0, **pose):
    return dict(pose, root=[0, 0, 0, up, yaw])


def leap(yaw, up, **pose):
    """In the air mid-turn, every foot tucked up and carried round."""
    feet = {f: [0, 0, 0.03] for f in rp.FEET}
    return turned(yaw, up, carry=ALL, **feet, **pose)


CLIPS = dict(RHINO)

_name, _desc, _secs, _keys = FALLS["fall_topple"]  # on its side, the rhino's tail sway would hold the club in the air
CLIPS["fall_topple"] = (_name, "fall", _desc, _secs, rp.keyed(
    [(k[0], dict(k[1], tail=[0, -15 if k[0] > 1 else -8]) if "root" in k[1] else k[1], *k[2:]) for k in _keys]), False)

CLIPS["attack_club"] = ("Club swat", "attack", "Cocks its tail, hops half round and lashes the bone club across the foe; "
                        "hops back to face it.", 0.95, rp.keyed([
    (0.0, {}),
    (0.18, turned(-20, body=[0, -0.018, -3], head=[-6, 14], tail=[18, -28]), "out"),
    (0.28, turned(-24, body=[0, -0.022, -4], head=[-7, 16], tail=[20, -34])),
    (0.36, leap(70, 0.055, body=[0, 0, 2, 0, 7], head=[0, 8], tail=[20, -36]), "in"),
    (0.44, turned(180, body=[0, -0.02, 0, 0, -5], head=[-4, -10], tail=[2, 18]), "linear"),
    (0.54, turned(196, body=[0, -0.022, 0, 0, -6], head=[-4, -14], tail=[0, 42]), "out"),
    (0.66, turned(184, body=[0, -0.01], tail=[6, 8])),
    (0.80, leap(278, 0.045, body=[0, 0, 2, 0, 5], tail=[16, -12])),
    (0.90, turned(360, body=[0, -0.016, -2], tail=[8, 8]), "out"),
    (0.95, turned(360)),
]), False)

CLIPS["power_clubquake"] = ("Club quake", "power", "Lifts its club high, leaps half round in the air and brings it down "
                            "on the foe like a hammer; shakes itself, and hops back.", 1.6, rp.keyed([
    (0.0, {}),
    (0.20, turned(-12, body=[0, -0.022, -3], head=[-8, 8], tail=[16, -16]), "out"),
    (0.52, turned(-32, body=[0, -0.034, -6, 0, -4], head=[-12, 20], neck=[-6, 10], tail=[40, -34]), "out"),
    (0.72, leap(70, 0.11, body=[0, 0, -12, 0, 6], head=[6, 12], tail=[52, -26]), "out"),
    (0.84, leap(150, 0.085, body=[0, 0, -8], tail=[46, -4]), "linear"),
    (0.92, turned(180, body=[0, -0.03, 5], head=[-8, -8], tail=[-7, 12]), "in"),
    (1.00, turned(188, body=[0, -0.036, 4], head=[-9, -12], tail=[-8, 18]), "out"),
    (1.18, turned(184, body=[0, -0.012, 1], tail=[2, 4])),
    (1.36, leap(285, 0.06, body=[0, 0, 2, 0, 5], tail=[20, -16])),
    (1.50, turned(360, body=[0, -0.022, -2], tail=[8, 10]), "out"),
    (1.60, turned(360)),
]), False)
