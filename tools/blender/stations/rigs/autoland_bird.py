"""Measures a standing bird's landmarks (a flamingo: two thin legs under a body that lies level, wings folded on its
sides, a neck rising from its chest, a tail behind) and writes its species.json for quadrig.py.
blender -b --factory-startup -P autoland_bird.py -- <raw.glb> <species.json> [clip set]
The rig is the upright one (autoland_up.py): the "hind legs" are its legs, planted by IK, their middle joint bending
backwards; the "front legs" are its wings, one skin with the body, riding with the chest; the spine runs forward and up
from over the legs to the foot of the neck, then up the neck in three bones to the head.
  legs    each leg's column just above its foot; its top is the belly above it
  neck    the middle slab of the model (|x| < 0.07) drawn on a grid of y and z; from the crown down, the rearmost run of
          each row that touches the row above is the head, then the neck (a beak is ahead of it), until it widens into
          the back
  head    above where the neck's run narrows; and what is ahead of the whole neck (a beak that hangs low)
  tail    everything behind the legs, ordered by distance from its root and cut into four bones"""
import bpy, json, sys
import numpy as np

args = sys.argv[sys.argv.index("--") + 1:]
src, out = args[0], args[1]
clipset = args[2] if len(args) > 2 else "flamingo"
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src)
rng, parts = np.random.default_rng(1), []
for o in bpy.data.objects:
    if o.type != "MESH":
        continue
    me = o.data
    me.calc_loop_triangles()
    V = np.array([o.matrix_world @ v.co for v in me.vertices])
    T = np.array([t.vertices[:] for t in me.loop_triangles])
    a, b, c = V[T[:, 0]], V[T[:, 1]], V[T[:, 2]]
    area = 0.5 * np.linalg.norm(np.cross(b - a, c - a), axis=1)
    k = rng.choice(len(T), size=300000, p=area / area.sum())
    u, v = rng.random(len(k)), rng.random(len(k))
    over = u + v > 1
    u[over], v[over] = 1 - u[over], 1 - v[over]
    parts += [V, a[k] + u[:, None] * (b[k] - a[k]) + v[:, None] * (c[k] - a[k])]
P = np.concatenate(parts)
lo, hi = P.min(0), P.max(0)
floor, H = float(lo[2]), float(hi[2] - lo[2])
r3 = lambda p: [round(float(x), 3) for x in p]

# --- legs -------------------------------------------------------------------------------------------------------------
mass = P[(P[:, 2] > floor + 0.35 * H) & (P[:, 2] < floor + 0.6 * H)]
under = np.abs(P[:, 1] - float(np.median(mass[:, 1]))) < 0.13  # (under the body: a long tail may trail on the ground behind)
floor = float(P[under][:, 2].min())  # (the ground is where its feet are: a trailing tail may hang lower)
low = P[under & (P[:, 2] < floor + 0.04 * H)]
col = P[under & (P[:, 2] > floor + 0.1 * H) & (P[:, 2] < floor + 0.18 * H)]
legs, tops = {}, {}
for n, s in (("hl", 1), ("hr", -1)):
    foot = low[s * low[:, 0] > 0.02]
    c = col[s * col[:, 0] > 0.02]
    c = c if len(c) > 20 else foot
    tops[n] = (float(np.median(c[:, 0])), float(np.median(c[:, 1])), float(np.percentile(foot[:, 1], 2)))
leg_y = (tops["hl"][1] + tops["hr"][1]) / 2


def leg_top(x, y):
    """Up a leg's column: where its cross-section stops being a thin leg."""
    near = P[np.hypot(P[:, 0] - x, P[:, 1] - y) < 0.08]
    thin, wide = None, 0
    for z in np.arange(floor + 0.12 * H, floor + 0.6 * H, 0.01):
        s = near[(near[:, 2] >= z) & (near[:, 2] < z + 0.01)]
        if len(s) < 5:
            continue
        r = float(np.percentile(np.hypot(s[:, 0] - x, s[:, 1] - y), 90))
        thin = r if thin is None else min(thin, r)
        wide = wide + 1 if r > max(2 * thin, thin + 0.02) else 0
        if wide >= 8:  # (and stays wide: a band round its ankle is passed over)
            return float(z) - 0.07
    return floor + 0.35 * H


belly = min(leg_top(*tops[n][:2]) for n in tops)
hip_z = belly + 0.03
leg = hip_z - floor
for n, (x, y, toe) in tops.items():
    legs[n] = {"top": r3((0.9 * x, y, hip_z)), "knee": r3((x, y + 0.03, floor + 0.5 * leg)), "ankle": r3((x, y, floor + 0.05 * H)),
               "toe": r3((x, toe, floor + 0.004))}
legs["h"] = legs["hl"]

# --- head and neck: the middle slab on a grid ---------------------------------------------------------------------------
C = 0.01
slab = P[np.abs(P[:, 0]) < 0.07]
ny, nz = int((hi[1] - lo[1]) / C) + 2, int(H / C) + 2
G = np.zeros((nz, ny), bool)
G[np.clip((slab[:, 2] - floor) / C, 0, None).astype(int), ((slab[:, 1] - lo[1]) / C).astype(int)] = True


def runs(row):
    """The filled runs of a row, [first cell, last cell], closing gaps of up to two cells."""
    out = []
    for i in np.nonzero(row)[0]:
        if out and i - out[-1][1] <= 3:
            out[-1][1] = int(i)
        else:
            out.append([int(i), int(i)])
    return out


ahead = int((leg_y - 0.03 - lo[1]) / C)  # (the crown is ahead of the legs: a tail's fan may stand higher behind them)
top = max(z for z in range(nz) if G[z, :ahead].any())
prev = [r for r in runs(G[top]) if r[0] < ahead][0]
rows = [(top, prev)]


def half(z, run):
    """How far a run's skin reaches sideways from the middle without a gap: a neck's is narrow, the back's is wide."""
    s = P[(np.abs(P[:, 2] - floor - C * (z + 0.5)) < C) & (P[:, 1] >= lo[1] + C * run[0]) & (P[:, 1] <= lo[1] + C * (run[1] + 1))]
    xs = np.sort(np.abs(s[:, 0]))
    gap = np.nonzero(np.diff(xs) > 0.025)[0]
    return float(xs[gap[0]] if len(gap) else xs[-1]) if len(xs) else 0.0


for z in range(top - 1, int((belly - floor) / C), -1):
    touch = [r for r in runs(G[z]) if r[0] <= prev[1] + 1 and r[1] >= prev[0] - 1]
    if not touch:
        print("AUTOLAND walk ends at", round(floor + C * z, 3), prev, runs(G[z]))
        break
    below = runs(G[z - 1])  # (a loose flame or crest tip touches the head but leads nowhere: it is passed over)
    on = [r for r in touch if any(q[0] <= r[1] + 1 and q[1] >= r[0] - 1 for q in below)]
    on = on or touch
    big = max(r[1] - r[0] for r in on)
    prev = [r for r in on if r[1] - r[0] >= 0.3 * big][-1]  # (the rearmost of any size: a beak is ahead of the neck)
    rows.append((z, prev))
width = np.array([r[1] - r[0] + 1 for _, r in rows], float)
i_head = int(np.argmax(width[: max(3, len(width) // 3)]))  # the head: the widest run of the upper third
thin, slim, i_base = width[i_head], 9.0, len(rows) - 1
for i in range(i_head + 1, len(rows)):  # down the neck until it widens into the back
    h = half(*rows[i])
    if i > i_head + 3 and (width[i] > 2.6 * thin or h > max(2 * slim, 0.1)):
        i_base = i - 1
        break
    thin, slim = min(thin, max(width[i], 3.0)), min(slim, max(h, 0.02))
i_neck = i_head + int(np.argmax(width[i_head:i_base + 1] < 1.5 * thin))  # where the head has narrowed into the neck
if i_base - i_neck < 3:  # (hardly any neck to find: a third of the way down from the crown)
    i_neck = min(i_neck, len(rows) // 3)
    i_base = max(i_base, min(len(rows) - 1, i_neck + 3))
pt = lambda i: (0.0, lo[1] + C * (rows[i][1][0] + rows[i][1][1] + 1) / 2, floor + C * (rows[i][0] + 0.5))
neck = [pt(round(i_base + (i_neck - i_base) * k / 3)) for k in range(4)]
head_z = neck[3][2]
headpts = P[(P[:, 2] > head_z) & (np.abs(P[:, 0]) < 0.07) & (P[:, 1] < lo[1] + C * (max(r[1] for _, r in rows[:i_neck + 1]) + 2))]
crown = (0.0, float(np.median(headpts[:, 1])), float(hi[2]) if hi[2] - floor - C * top < 0.03 else floor + C * (top + 1))
head_back = lo[1] + C * (max(r[1] for _, r in rows[:i_neck + 1]) + 2)
beak_y = lo[1] + C * min(r[0] for _, r in rows[i_neck:i_base + 1]) - 0.02

# --- body, wings, tail ----------------------------------------------------------------------------------------------------
hips = (0.0, leg_y, hip_z + 0.02)
base = neck[0]
spine = [hips] + [tuple(np.array(hips) + (np.array(base) - np.array(hips)) * k / 3) for k in (1, 2)] + neck + [crown]
body_z = (hip_z + base[2]) / 2
# the wings: folded, one skin with the body. Their bones are laid where rigpose.py holds an upright animal's hands
# (TUCK), so no pose moves them: a short chain under each shoulder
side = P[(np.abs(P[:, 2] - body_z) < 0.04) & (np.abs(P[:, 1] - leg_y) < 0.08)]
sx, L = 0.7 * float(np.abs(side[:, 0]).max()), 0.14
sh = np.array([sx, (leg_y + base[1]) / 2, body_z + 0.03])
hand = np.array([0.65 * sx, sh[1] - 0.42 * L, sh[2] - 0.72 * L])
d = float(np.linalg.norm(hand - sh))
elbow = (sh + hand) / 2 + np.array([0, np.sqrt(max((L / 2) ** 2 - (d / 2) ** 2, 1e-6)), 0])
legs["f"] = {"top": r3(sh), "knee": r3(elbow), "ankle": r3(hand), "toe": r3(hand + [0, -0.03, -0.01])}
tail_y = leg_y + 0.09
root = np.array([0.0, tail_y - 0.03, body_z])
behind = P[P[:, 1] > tail_y]
dist = np.linalg.norm(behind - root, axis=1)
cuts = np.quantile(dist, [0.25, 0.5, 0.75])
tail = [tuple(root)] + [tuple(behind[(dist > q - 0.03) & (dist < q + 0.03)].mean(0)) for q in cuts] + [tuple(behind[dist > np.quantile(dist, 0.97)].mean(0))]
tail = [(0.0, p[1], p[2]) for p in tail]

S = {"name": "", "clips": clipset, "upright": True, "bird": True, "arms_fused": True, "knee_back": True, "floor": round(floor, 3),
     "rate": 0.83, "step": round(0.25 * leg, 3), "lift": round(0.2 * leg, 3), "duty": 0.62,
     "spine": [r3(p) for p in spine], "tail": [r3(p) for p in tail], "trunk": [], "extras": [], "legs": legs,
     "head_from_z": round(head_z, 3), "head_from_y": -99, "head_back_y": round(head_back, 3),
     "beak": [round(beak_y, 3), round(base[2] + 0.02, 3)],  # (quadrig.py: ahead of this y and above this z is the head's too)
     "leg_from_z": round(hip_z + 0.01, 3), "leg_band": 0.04, "back_z": 99, "smooth": [0.8, 100]}
json.dump(S, open(out, "w"), indent=1)
print("AUTOLAND bird: legs", tops, "belly", round(belly, 3), "hips", round(hip_z, 3))
print("AUTOLAND neck rows", len(rows), "head", i_head, "neck", i_neck, "base", i_base, "thin", thin, "head from", round(head_z, 3), "back", round(head_back, 3), "beak", S["beak"])
print("AUTOLAND spine", S["spine"], "tail", S["tail"])
