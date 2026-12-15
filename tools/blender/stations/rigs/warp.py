"""How far the face and the trunk bend out of shape in each clip.
blender -b <rig_full.blend> -P warp.py -- <this folder> <species.json> <clip set> <clip,clip,...>
For each region: the worst RMS distance from the best rigid fit of its rest shape (% of body length), and the
worst share of its edges more than 10 % off their rest length."""
import bpy, importlib, json, sys
import numpy as np

args = sys.argv[sys.argv.index("--") + 1:]
sys.path.insert(0, args[0])
import rigpose as rp

S = json.load(open(args[1]))
C = importlib.import_module(f"clipsets.{args[2]}")
rig = rp.Rig()
me = rig.body.data


def coords():
    ev = rig.body.evaluated_get(bpy.context.evaluated_depsgraph_get())
    m = ev.to_mesh()
    co = np.empty(len(m.vertices) * 3)
    m.vertices.foreach_get("co", co)
    ev.to_mesh_clear()
    return co.reshape(-1, 3)


rest = np.array([v.co[:] for v in me.vertices])
y, z = rest[:, 1], rest[:, 2]
length = float(np.ptp(y))
up = z > S["leg_from_z"]
regions = {
    "face": up & (y < S["head_from_y"] - 0.04),
    "mane": up & (y >= S["head_from_y"] - 0.04) & (y < S["head_from_y"] + 0.12),
    "trunk": up & (y >= S["head_from_y"] + 0.12) & (y < S["spine"][0][1]),
}
edges = rig.edges


def rigid_rms(a, b):
    a0, b0 = a - a.mean(0), b - b.mean(0)
    u, _, vt = np.linalg.svd(a0.T @ b0)
    d = np.sign(np.linalg.det(u @ vt))
    r = u @ np.diag([1, 1, d]) @ vt
    return float(np.sqrt((((a0 @ r) - b0) ** 2).sum(1).mean()))


rest_len = np.linalg.norm(rest[edges[:, 0]] - rest[edges[:, 1]], axis=1)
worst = {}
for key in args[3].split(","):
    name, kind, desc, secs, fn, loop = C.CLIPS[key]
    frames = rig.bake(fn, secs, loop, 60, getattr(C, "SPRING", (2.6, 0.32)), getattr(C, "LIMIT", 55.0))
    got = {k: [0.0, 0.0] for k in regions}
    for fr in frames[::4]:
        rig.show(fr)
        co = coords()
        ratio = np.linalg.norm(co[edges[:, 0]] - co[edges[:, 1]], axis=1) / np.maximum(rest_len, 1e-6)
        for k, mask in regions.items():
            rms = rigid_rms(rest[mask], co[mask]) / length * 100
            inside = mask[edges[:, 0]] & mask[edges[:, 1]] & (rest_len > 1e-4)
            off = float((np.abs(ratio[inside] - 1) > 0.10).mean() * 100) if inside.any() else 0.0
            got[k] = [max(got[k][0], rms), max(got[k][1], off)]
    worst[key] = got
    print("WARP", key, " ".join(f"{k}: bend {v[0]:.2f}% edges {v[1]:.0f}%" for k, v in got.items()))
print("WARPSUM", " ".join(
    f"{k}: bend {max(w[k][0] for w in worst.values()):.2f}% edges {max(w[k][1] for w in worst.values()):.0f}%"
    for k in regions), "verts", {k: int(m.sum()) for k, m in regions.items()})
