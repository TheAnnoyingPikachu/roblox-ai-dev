"""The hub as game models (decision 0141): the makers of scenes/hub_landmarks.py that SHANNON picked.

Each is built round its own origin (its front to -Y) and exported uncentred, so World.luau stands it at its place. A
maker with more faces than one model should carry is cut into models `<name>_1`, `<name>_2` ... that stand at the same
spot. A piece is one painted `body` and a Neon piece for each colour that glows. Not in the models: the animals, the
eggs, the glass over them and what the game writes on the boards.
"""

import importlib.util
import os
import random

import bpy
import kit as k
import stage as S

_spec = importlib.util.spec_from_file_location("hub_landmarks", os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "scenes", "hub_landmarks.py"))
L = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(L)

NOTES = {
    "hub_ground": "The plaza's lawn, the ring path, the four roads in, the kerb.",
    "hub_pond": "The watering hole: the waterfall, lilies, reeds, the acacia, the rock of the month's rainbow animal.",
    "hub_gift": "The Gift Tree: a blossom on an islet, parcels on ribbons.",
    "hub_wheel": "The Daily Wheel: a sun between two tusks, the pointer on top; its wheel is hub_wheel_disc.",
    "hub_wheel_disc": "The Daily Wheel's wheel, as the Gifts window draws it: the game turns it.",
    "hub_gifts": "Daily Gifts: a stall in an open present.",
    "hub_tree": "The Market Tree: the old baobab, its stalls and lanterns.",
    "hub_caravan": "The caravan: tents, two painted wagons, the trader's rug.",
    "hub_trading": "The Trading Post: two seats at a round table.",
    "hub_temple": "The Egg Sanctuary: the Sun Temple.",
    "hub_fame": "The Hall of Fame: the Victors' Stand.",
    "hub_portal": "The Wave Portal: the Moon Gate.",
    "hub_best": "The top-100 board: a slab between two tusks.",
    "hub_board": "The notice board: thatched.",
    "hub_camp": "The campfire and its totems.",
    "hub_teleporter": "The sunstone disc of a teleporter.",
    "hub_lights": "Lamps round the ring path with strings of flags.",
    "hub_lamp": "A lamp with a tusk for its arm.",
    "hub_sign": "The finger post to the landmarks.",
    "hub_bench": "A bench with lion-paw feet.",
    "hub_planter": "A pot of flowers.",
    "hub_paving": "Twelve studs of road.",
    "hub_lion": "A stone lion.",
}
# name: the maker, its keywords, into how many models it is cut
MAKERS = {
    "hub_ground": (L.ground, {}, 1),
    "hub_pond": (L.hole_a, {}, 2),
    "hub_gift": (L.gift_a, {"mini": True}, 2),
    "hub_wheel": (L.wheel_a, {}, 1),
    "hub_wheel_disc": (L.wheel_disc, {}, 1),
    "hub_gifts": (L.gifts, {}, 1),
    "hub_tree": (L.market_a, {}, 5),
    "hub_caravan": (L.caravan_a, {}, 2),
    "hub_trading": (L.trading_b, {}, 1),
    "hub_temple": (L.sanctuary_a, {}, 4),
    "hub_fame": (L.fame_b, {}, 1),
    "hub_portal": (L.portal_b, {}, 2),
    "hub_best": (L.top100, {}, 1),
    "hub_board": (L.notice, {}, 1),
    "hub_camp": (L.camp, {}, 1),
    "hub_teleporter": (L.teleporter, {}, 1),
    "hub_lights": (L.lights, {}, 1),
    "hub_lamp": (L.lamp, {}, 1),
    "hub_sign": (L.signpost, {}, 1),
    "hub_bench": (L.bench, {}, 1),
    "hub_planter": (L.planter, {}, 1),
    "hub_paving": (L.paving_tile, {}, 1),
    "hub_lion": (L.stone_lion, {}, 1),
}

# pale stone is blown out by the game's sun: these are baked darker than their concept (1 is as painted)
SHADE = {"hub_ground": 0.86, "hub_temple": 0.8, "hub_fame": 0.86, "hub_lion": 0.84}


def glow_of(rgb):
    """Colours that glow are rounded, so a piece has few Neon meshes."""
    return tuple(min(255, round(c / 32) * 32) for c in rgb)


def piece(name, maker, kw, part, parts):
    asset = dict(name=name if parts == 1 else f"{name}_{part + 1}", budget=20000, joints={}, glow={}, finalize={"center": False, "ao_floor": 0.6, "ao_samples": 64, "margin": 48, "uv_hook": k.weigh_islands}, notes=NOTES[name])

    def build():
        rng = random.Random(7)
        L.H.GAME = True
        L.H.fresh()
        maker(rng, **kw)
        if name == "hub_lion":
            for ob in [o for o in bpy.data.objects if o.type == "MESH"]:
                mod = ob.modifiers.new("thin", "DECIMATE")
                mod.ratio = min(1.0, 5000 / k._tris(ob))
                k._select([ob])
                bpy.ops.object.modifier_apply(modifier=mod.name)
                S.paint(ob, (214, 204, 196), rng, kind=S.PALE, chance=0.1)
        obs = [o for o in bpy.data.objects if o.type == "MESH"]
        obs.sort(key=lambda o: (sum(v.co.z for v in o.data.vertices) / len(o.data.vertices), o.name))
        total, seen = sum(k._tris(o) for o in obs), 0
        for ob in obs:  # this model's share, from the ground up
            at = min(parts - 1, int(seen / total * parts))
            seen += k._tris(ob)
            if at != part:
                bpy.data.objects.remove(ob)
        for ob in bpy.data.objects:
            if ob.type == "MESH" and ob.data.materials and ob.data.materials[0].name.startswith("neon_"):
                inside = ob.data.materials[0].name[5:].rsplit("_", 1)[0]
                S.neon(ob, glow_of(tuple(float(c) for c in inside.strip("()").split(","))), 2.0)
        groups = S.sort_pieces(rng, asset)
        for ob in groups["body"] if name in SHADE else ():
            for corner in ob.data.color_attributes[S.F.ATTR].data:
                corner.color = [c * SHADE[name] ** 2.2 for c in corner.color[:3]] + [1.0]
        return groups

    asset["build"] = build
    return asset


ASSETS = [piece(name, maker, kw, i, n) for name, (maker, kw, n) in MAKERS.items() for i in range(n)]
