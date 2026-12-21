"""The Stegosaurus Tortoise's clips: the tortoise's, with a walk that steps shorter, as its column legs fold less well."""
import math
import rigpose as rp
from clipsets.quad import gait, TAU
from clipsets.tortoise import CLIPS as TORTOISE, SPRING

CLIPS = dict(TORTOISE)
STEP, LIFT = 0.032, 0.012  # (the tortoise's 0.045 and 0.022: its column legs kinked at the knee)


def walk_plod(t):  # the game's pace: one leg at a time, three always down; the shell rocks from side to side over them
    return gait(t, 1.0, {"hl": 0.0, "fl": 0.25, "hr": 0.5, "fr": 0.75}, 0.72, STEP, LIFT,
                lambda c: {"body": [0, 0.003 * math.cos(2 * TAU * c + 0.5), 0.8 * math.sin(2 * TAU * c), 2.5 * math.sin(TAU * c + 0.4),
                                    3.5 * math.sin(TAU * c + 0.4), 0.008 * math.sin(TAU * c + 0.4)],
                           "neck": [2 * math.cos(2 * TAU * c + 0.9), -4 * math.sin(TAU * c + 0.4)],
                           "head": [3 * math.cos(2 * TAU * c + 1.5), -5 * math.sin(TAU * c + 0.4)], "pull": [0.006 * math.cos(2 * TAU * c)],
                           "tail": [0, 10 * math.sin(TAU * c), 0]})


CLIPS["walk_plod"] = ("Plod", "run", "The game's pace: one leg at a time, the shell rocking from side to side.", 1.0, walk_plod, True)
