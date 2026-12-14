"""The Dino Lion's clips (variants/lion_dino.py): the lion's, and two that show off its claws, mane and tail."""
import rigpose as rp
from clipsets.lion import CLIPS as LION, FWD, JUMP

SPRING = (3.2, 0.42)  # a thick tail: stiffer than the lion's thin one
CLIPS = dict(LION)

CLIPS["attack_talon"] = ("Claw slash", "attack", "Crouches, springs with a forepaw raised high and rakes its great claws "
                         "down through the foe.", 0.95, rp.keyed([
    (0.0, {}),
    (0.22, {"body": [-0.035, -0.05, -5], "neck": [-10], "head": [12], "tail": [14, -18]}, "out"),
    (0.36, {"body": [0.05, 0.085, 18, -8], "carry": JUMP, "fl": [0, 0.05, 0.04], "fr": [-0.03, 0.1, 0.23],
            "hl": [0, -0.04, 0.03], "hr": [0, -0.04, 0.03], "neck": [6], "head": [-2, 12], "tail": [22, 14]}, "out"),
    (0.44, {"body": [0.12, -0.03, -12, 8], **FWD, "neck": [-10, -8], "head": [-8, -16], "tail": [30, -20]}, "in"),
    (0.54, {"body": [0.115, -0.035, -9, 10], **FWD, "head": [-4, -22], "tail": [20, -26]}, "out"),
    (0.74, {"body": [0.05, -0.008, -2, 3], "fl": [0, 0.07, 0], "fr": [0, 0.07, 0], "hl": [0, 0.03, 0], "hr": [0, 0.03, 0], "tail": [8, -8]}),
    (0.95, {})]), False)

REAR = {"body": [-0.03, 0.045, 24], "carry": [1, 1, 0, 0], "fl": [-0.03, 0.05, 0.17], "fr": [0.03, 0.05, 0.17], "neck": [14]}
CLIPS["power_screech"] = ("Dino roar", "power", "Rears with its tail fan up and roars, mane shaking, then drops "
                          "forward and slams both sets of claws into the foe.", 1.6, rp.keyed([
    (0.0, {}),
    (0.20, {"body": [-0.04, -0.045, -6], "neck": [-12], "head": [14], "tail": [-4]}, "out"),
    (0.42, dict(REAR, head=[28], tail=[30]), "out"),
    (0.52, dict(REAR, head=[34, 14, 10], tail=[32, 12])),
    (0.60, dict(REAR, head=[34, -14, -10], tail=[32, -12])),
    (0.68, dict(REAR, head=[34, 14, 10], tail=[32, 12])),
    (0.76, dict(REAR, head=[30, -8, -6], tail=[34, -8])),
    (0.92, {"body": [0.13, -0.045, -13], "spine": [-8], **FWD, "neck": [-12], "head": [-10], "tail": [30]}, "in"),
    (1.02, {"body": [0.125, -0.055, -10], "spine": [-6], **FWD, "neck": [-8], "head": [-4], "tail": [20]}, "out"),
    (1.30, {"body": [0.06, -0.012, -3], "fl": [0, 0.08, 0], "fr": [0, 0.08, 0], "hl": [0, 0.03, 0], "hr": [0, 0.03, 0], "tail": [10]}),
    (1.60, {})]), False)
