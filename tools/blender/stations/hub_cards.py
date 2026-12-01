"""Renders the hub's concepts (scenes/hub_landmarks.py) with Cycles.

blender --background --factory-startup --python tools/blender/stations/hub_cards.py -- [--draft] [name ...]

Writes build/blender/stations/hub/<name>_<shot>.png. The name "overview" is the whole hub (decision 0139's layout).
"""

import importlib.util
import math
import os
import random
import sys
import time
import traceback

HERE = os.path.dirname(os.path.abspath(__file__))
sys.dont_write_bytecode = True
sys.path.insert(0, HERE)

import bpy  # noqa: E402
import kit as k  # noqa: E402
from mathutils import Vector  # noqa: E402

_spec = importlib.util.spec_from_file_location("hub_landmarks", os.path.join(HERE, "scenes", "hub_landmarks.py"))
L = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(L)
H, S = L.H, L.S
OUT = os.path.join(k.OUT, "hub")
V = H.V


def light(scene):
    """A late-morning savanna: a warm low sun, a blue sky that fills the shade."""
    scene.render.engine = "CYCLES"
    prefs = bpy.context.preferences.addons["cycles"].preferences
    try:
        prefs.compute_device_type = "HIP"
        prefs.get_devices()
        for d in prefs.devices:
            d.use = d.type == "HIP" and "RX" in d.name
        scene.cycles.device = "GPU"
    except TypeError:
        print("[hub] no GPU: rendering on the processor")
    scene.cycles.use_denoising = True
    scene.cycles.max_bounces = 6
    scene.cycles.transparent_max_bounces = 16
    scene.render.film_transparent = False
    scene.render.image_settings.file_format = "PNG"
    scene.view_settings.view_transform = "Standard"
    scene.view_settings.look = "None"
    world = scene.world or bpy.data.worlds.new("hub")
    scene.world = world
    try:
        world.use_nodes = True
    except Exception:
        pass
    nt = world.node_tree
    sky = next(n for n in nt.nodes if n.type == "BACKGROUND")
    out = next(n for n in nt.nodes if n.type == "OUTPUT_WORLD")
    sep, ramp = nt.nodes.new("ShaderNodeSeparateXYZ"), nt.nodes.new("ShaderNodeValToRGB")
    nt.links.new(nt.nodes.new("ShaderNodeTexCoord").outputs["Generated"], sep.inputs[0])
    nt.links.new(sep.outputs["Z"], ramp.inputs["Fac"])
    ramp.color_ramp.elements[0].color, ramp.color_ramp.elements[1].color = k.lin((250, 226, 190)), k.lin((82, 156, 226))
    ramp.color_ramp.elements[0].position, ramp.color_ramp.elements[1].position = 0.0, 0.5
    nt.links.new(ramp.outputs[0], sky.inputs["Color"])
    fill, path, mix = nt.nodes.new("ShaderNodeBackground"), nt.nodes.new("ShaderNodeLightPath"), nt.nodes.new("ShaderNodeMixShader")
    fill.inputs[0].default_value, fill.inputs[1].default_value = k.lin((190, 214, 250)), 0.62
    nt.links.new(path.outputs["Is Camera Ray"], mix.inputs[0])
    nt.links.new(fill.outputs[0], mix.inputs[1])
    nt.links.new(sky.outputs[0], mix.inputs[2])
    nt.links.new(mix.outputs[0], out.inputs[0])
    for energy, source, rgb, soft in ((3.1, (-0.9, -0.75, 1.05), (255, 226, 178), 2.0), (0.5, (0.9, 0.5, 0.5), (255, 206, 160), 20.0)):
        data = bpy.data.lights.new("sun", "SUN")
        data.color, data.energy, data.angle = k.lin(rgb)[:3], energy, math.radians(soft)
        ob = bpy.data.objects.new("sun", data)
        ob.rotation_euler = (-Vector(source)).to_track_quat("-Z", "Y").to_euler()
        scene.collection.objects.link(ob)


def land(rng, clear, far=True):
    """Grass, the game's own trees and bushes further out than `clear`, mountains behind."""
    k.cyl(3000, 0.02, (0, 0, -0.03), m=k.mat("hub_grass", (124, 176, 78), kind="noise", var=0.1, scale=0.5, rough=1.0), n=64)
    for i in range(230):
        a, r = rng.uniform(-20, 200), clear + 14 + 130 * rng.random() ** 1.3
        q = S.polar(r, a)
        if q.y < clear * 0.4:
            continue  # nothing between the camera and the thing
        name = ("scenery_tree_1", "scenery_tree_2", "scenery_tree_3", "scenery_bush_1", "scenery_bush_1", "scenery_pine_1")[rng.randrange(6)]
        H.model(name, q, rng.uniform(0, 360), scale=rng.uniform(0.7, 1.25))
    for i in range(70):
        q = S.polar(clear * rng.uniform(0.95, 1.5), rng.uniform(0, 360))
        (H.grass_tuft(q, rng, 6, 1.0) if i % 2 else S.flowers(q, rng, 4, 1.4))
    if far:
        for i in range(30):
            q = S.polar(rng.uniform(420, 560), i * 12)
            h = rng.uniform(110, 220)
            S.post(rng.uniform(120, 170), h, (q.x, q.y, -6), (150, 142, 158), rng, n=9, r2=14, kind=S.PALE)
            S.post(30, h * 0.2, (q.x, q.y, h * 0.86 - 6), (236, 240, 246), rng, n=9, r2=6, kind=S.PALE)


def shoot(name, shots, draft):
    scene = bpy.context.scene
    scene.cycles.samples = 24 if draft else 160
    os.makedirs(OUT, exist_ok=True)
    for i, (eye, target, lens) in enumerate(shots):
        data = bpy.data.cameras.new("cam")
        data.lens, data.clip_end = lens, 4000
        cam = bpy.data.objects.new("cam", data)
        scene.collection.objects.link(cam)
        cam.location = eye
        cam.rotation_euler = (Vector(target) - Vector(eye)).to_track_quat("-Z", "Y").to_euler()
        scene.camera = cam
        w, h = (1600, 1000) if i == 0 else (1200, 750)
        f = 0.5 if draft else 1
        scene.render.resolution_x, scene.render.resolution_y = int(w * f), int(h * f)
        scene.render.filepath = os.path.join(OUT, f"{name}_{i}.png")
        bpy.ops.render.render(write_still=True)


def overview(rng):
    """The whole hub: decision 0139's places, x east, y north, in the world's studs."""
    P = L.placed
    P(L.portal_a, rng, (0, 194, 0))
    P(L.hole_a, rng)
    P(L.market_a, rng, (-100, 0, 0), 90)
    P(L.caravan_a, rng, (-128, 20, 0), 60, 0.8)
    P(L.sanctuary_a, rng, (108, 0, 0), -90)
    P(L.fame_a, rng, (58, 0, 0), -90, 0.9)
    for maker, r, a in ((L.gifts, 38, 135), (L.wheel_a, 38, 112), (L.camp, 41, 216), (L.notice, 38, 245), (L.top100, 41, 318)):
        P(maker, rng, S.polar(r, a), a - 90)
    P(L.teleporter, rng, (0, -110, 0))
    for a, b in (((-72, 0), (-31, 0)), ((31, 0), (40, 0)), ((0, -100), (0, -31)), ((0, 31), (0, 176))):
        d = (V(*b) - V(*a))
        S.box((d.length, 11, 0.14), tuple((V(*a) + V(*b)) / 2), (222, 196, 150), rng, math.degrees(math.atan2(d.y, d.x)), kind=S.PALE)
    for i in range(26):
        a = 90 + 32 + i * 296 / 25
        if 176 < a % 360 < 300:
            continue  # their shadows would fall over the hub, and the camera is there
        q = S.polar(210 + rng.uniform(0, 20), a)
        h = rng.uniform(80, 130)
        S.post(rng.uniform(54, 70), h, (q.x, q.y, -4), (150, 142, 158), rng, n=9, r2=10, kind=S.PALE)
        S.post(16, h * 0.2, (q.x, q.y, h * 0.86 - 4), (236, 240, 246), rng, n=9, r2=4, kind=S.PALE)
    for i in range(300):
        q = S.polar(146 * rng.uniform(0.18, 1) ** 0.5, rng.uniform(0, 360))
        if abs(q.x) < 15 or q.length < 60 or abs(q.y) < 36 and abs(q.x) > 30 or (q - V(-110, 8)).length < 46:
            continue
        H.model(("scenery_tree_1", "scenery_tree_2", "scenery_bush_1", "scenery_bush_1")[rng.randrange(4)], q, rng.uniform(0, 360), scale=rng.uniform(0.7, 1.1))


def main():
    args = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
    draft = "--draft" in args
    wanted = [a for a in args if not a.startswith("--")]
    failed = []
    for name in list(L.SHOTS) + ["overview"]:
        if wanted and name not in wanted:
            continue
        t = time.time()
        try:
            k.reset()
            H.fresh()
            rng = random.Random(7)
            if name == "overview":
                overview(rng)
                shots = [((-14, -226, 130), (2, 30, 0), 31), ((0, -84, 13), (0, 40, 13), 24)]
                k.cyl(3000, 0.02, (0, 0, -0.03), m=k.mat("hub_grass", (124, 176, 78), kind="noise", var=0.1, scale=0.5, rough=1.0), n=64)
            else:
                maker, _, _, shots = L.SHOTS[name]
                maker(rng)
                tris = sum(k._tris(o) for o in bpy.data.objects if o.type == "MESH" and not o.name.startswith(("creature_", "foe_", "egg_")))
                span = max((abs(c) for o in bpy.data.objects if o.type == "MESH" for c in o.data.vertices[0].co[:2]), default=20)
                land(rng, max(16, min(40, span)))
                print(f"[hub] {name}: {tris} tris", flush=True)
            light(bpy.context.scene)
            shoot(name, shots, draft)
        except Exception:
            traceback.print_exc()
            failed.append(name)
            continue
        print(f"[hub] {name}: {time.time() - t:.0f}s", flush=True)
    if failed:
        print(f"[hub] FAILED: {', '.join(failed)}")
        sys.exit(1)


main()
