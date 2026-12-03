"""The homestead's eight buildings as game models (decision 0144): the makers of scenes/ranch_tiers.py, a look for every
level of all eight (`home_<id>_<level + 1>`), from a ruin at level 0, of the War Camp's three (scenes/war_camp.py) and of
the Fishing Hole (scenes/fishing_hole.py).

A building is built round its own middle on the ground (z = 0), its front towards -Y, and exported uncentred, so the
game stands it on its place round the meadow, front to the middle (src/stations/Ranch.luau, `LOOKS`). It is one
painted `body` and a Neon piece for each colour that glows. Not in the models: the eggs, their nests and trays' eggs, the
glass, the smoke, the Titan and the windmill's sails, which the game stands itself.
"""

import importlib.util
import os
import random

import bpy
import stage as S

_spec = importlib.util.spec_from_file_location("scene_ranch_tiers", os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "scenes", "ranch_tiers.py"))
T = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(T)
_spec = importlib.util.spec_from_file_location("scene_war_camp", os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "scenes", "war_camp.py"))
W = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(W)
W.T = T  # the War Camp (decision 0145) is built with the homestead's own kit
_spec = importlib.util.spec_from_file_location("scene_fishing_hole", os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "scenes", "fishing_hole.py"))
FH = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(FH)
FH.T = T  # the Fishing Hole (decision 0158) too


def glow_of(rgb):
    """Colours that glow are rounded, so a piece has few Neon meshes."""
    return tuple(min(255, round(c / 32) * 32) for c in rgb)


def piece(name, maker):
    asset = dict(name=name, budget=20000, joints={}, glow={}, finalize={"center": False, "ao_floor": 0.6, "ao_samples": 64, "margin": 48, "uv_hook": S.k.weigh_islands}, notes=(maker.__doc__ or "").strip())

    def build():
        rng = random.Random(7)
        T.H.GAME = True
        T.H.fresh()
        maker(rng)
        for ob in bpy.data.objects:
            if ob.type == "MESH" and ob.data.materials and ob.data.materials[0].name.startswith("neon_"):
                inside = ob.data.materials[0].name[5:].rsplit("_", 1)[0]
                S.neon(ob, glow_of(tuple(float(c) for c in inside.strip("()").split(","))), 2.0)
        return S.sort_pieces(rng, asset)

    asset["build"] = build
    return asset


ASSETS = [piece(f"home_{key}_{i + 1}", m) for key, makers in (T.MAKERS | W.MAKERS | FH.MAKERS).items() for i, m in enumerate(makers)]
