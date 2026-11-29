"""Measures a four-legged model's landmarks and writes its species.json (what quadrig.py places the rig from), so no
creature is measured by hand. blender -b --factory-startup -P autoland.py -- <raw.glb> <species.json> [clip set]
Expects the model as ForgeGUI makes it from a neutral-stance concept: standing, head at -Y (checked), +X its left.
How each landmark is found (model units, about 0.96 long):
  feet      the four clusters of the lowest vertices; left and right are averaged into one mirrored pair
  legs      each foot's column of vertices followed upwards slice by slice; the joint line is midway up the body
            between the belly (the lowest midline point between the legs) and the rump's top
  spine     from just behind the hind legs' tops to just ahead of the front legs', a little above the leg tops
  head      everything ahead of 40 % of the way from the front legs to the nose
  tail      the narrow run behind the hind legs, cut into bones along its own length (hanging or held out)
A model made facing +Y is turned round first. Prints the numbers; exits 2 if four feet are not found."""
import bpy, json, math, os, shutil, subprocess, sys
import numpy as np
from mathutils import Matrix

args = sys.argv[sys.argv.index("--") + 1:]
src, out = args[0], args[1]
clipset = args[2] if len(args) > 2 else "quad"
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src)
def surface(n=150000):
    """Points all over the model's surface (and its vertices): a big-faceted model has too few vertices to slice."""
    rng, out = np.random.default_rng(1), []
    for o in bpy.data.objects:
        if o.type != "MESH":
            continue
        me = o.data
        me.calc_loop_triangles()
        V = np.array([o.matrix_world @ v.co for v in me.vertices])
        T = np.array([t.vertices[:] for t in me.loop_triangles])
        a, b, c = V[T[:, 0]], V[T[:, 1]], V[T[:, 2]]
        area = 0.5 * np.linalg.norm(np.cross(b - a, c - a), axis=1)
        k = rng.choice(len(T), size=n, p=area / area.sum())
        u, v = rng.random(n), rng.random(n)
        over = u + v > 1
        u[over], v[over] = 1 - u[over], 1 - v[over]
        out += [V, a[k] + u[:, None] * (b[k] - a[k]) + v[:, None] * (c[k] - a[k])]
    return np.concatenate(out)


P = surface()
lo, hi = P.min(0), P.max(0)
floor, height, length = float(lo[2]), float(hi[2] - lo[2]), float(hi[1] - lo[1])
r3 = lambda v: [round(float(x), 3) for x in v]


def kmeans(p, k):
    best = None
    rng = np.random.default_rng(0)
    for _ in range(10):
        c = p[rng.choice(len(p), k, replace=False)]
        for _ in range(40):
            lab = np.argmin(((p[:, None] - c[None]) ** 2).sum(-1), 1)
            c = np.array([p[lab == j].mean(0) if (lab == j).any() else c[j] for j in range(k)])
        sse = ((p - c[lab]) ** 2).sum()
        if best is None or sse < best[0]:
            best = (sse, c)
    return best[1]


# --- feet -------------------------------------------------------------------------------------------------------------
low = P[P[:, 2] < floor + 0.06 * height][:, :2]
feet = kmeans(low, 4)
feet = feet[np.argsort(feet[:, 1])]  # front (low y) first
front, hind = feet[:2], feet[2:]
if abs(front[0, 0] - front[1, 0]) < 0.04 or abs(hind[0, 0] - hind[1, 0]) < 0.04:
    print("AUTOLAND FAIL: four feet not found", r3(feet.ravel())); sys.exit(2)
# a model made a little askew is turned straight first: the line from between its hind feet to between its forefeet is
# its length
mid_f, mid_h = front.mean(0), hind.mean(0)
askew = math.degrees(math.atan2(mid_f[0] - mid_h[0], mid_h[1] - mid_f[1]))
print("AUTOLAND askew by", round(askew, 1), "degrees")
if abs(askew) > 2 and not os.environ.get("AUTOLAND_STRAIGHT"):
    if not os.path.exists(src[:-4] + "_asmade.glb"):
        shutil.copyfile(src, src[:-4] + "_asmade.glb")
    for o in bpy.data.objects:
        if o.parent is None:
            o.matrix_world = Matrix.Rotation(math.radians(-askew), 4, "Z") @ o.matrix_world
    bpy.ops.export_scene.gltf(filepath=src, export_format="GLB")
    print("AUTOLAND turned the model straight")
    os.environ["AUTOLAND_STRAIGHT"] = "1"
    sys.exit(subprocess.call([bpy.app.binary_path, "-b", "--factory-startup", "-P", os.path.abspath(__file__), "--", *args]))
# the head end is the one with more of the animal beyond its feet (a head, neck and mane or horn ahead of the forelegs;
# behind the hind legs only a rump and a thin tail): it must be at -Y. Measured as volume, slice by slice: an end's
# width alone is fooled by a wide rump, and its length alone by a long tail.
def beyond(a, b):
    total = 0.0
    for y in np.arange(a, b, 0.02 * length):
        e = P[(P[:, 1] >= y) & (P[:, 1] < y + 0.02 * length)]
        if len(e):
            total += float((e[:, 2].max() - e[:, 2].min()) * 2 * np.abs(e[:, 0]).max())
    return total
ahead, behind = beyond(lo[1], front[:, 1].mean()), beyond(hind[:, 1].mean(), hi[1])
print("AUTOLAND ends", round(ahead, 3), "ahead of the forelegs,", round(behind, 3), "behind the hind legs")
if behind > 1.6 * ahead:
    # (not turned round by itself: every model so far has come facing -Y, and a crest or a club tail fools this)
    print("AUTOLAND WARNING: more of it lies behind its hind legs than ahead of its forelegs: is its head at +Y? Look at its board")
fx, fy = float(np.abs(front[:, 0]).mean()), float(front[:, 1].mean())
hx, hy = float(np.abs(hind[:, 0]).mean()), float(hind[:, 1].mean())


def column(x, y, own=False):
    """A leg's centre line: [(z, x, y)] followed up from its foot, using both sides mirrored (own: its side only)."""
    pts = P.copy()
    if own:
        pts = pts[pts[:, 0] * x > 0]
    else:
        pts[:, 0] = np.abs(pts[:, 0])
    c, line = np.array([x, y]), []
    for z in np.arange(floor, floor + 0.7 * height, 0.02):
        s = pts[(pts[:, 2] >= z) & (pts[:, 2] < z + 0.02)]
        near = s[np.hypot(*(s[:, :2] - c).T) < 0.085]
        if len(near) < 4:
            line.append((z + 0.01, c[0], c[1])); continue
        m = near[:, :2].mean(0)
        c = 0.5 * c + 0.5 * m
        line.append((z + 0.01, float(c[0]), float(c[1])))
    return line


def at(line, z):
    return min(line, key=lambda p: abs(p[0] - z))[1:]


# --- the body's lines -------------------------------------------------------------------------------------------------
def slices(a, b, pick, half=None, wide=None):
    """pick(z values) of each 0.03-long slice of the body between y a and b (within |x| < half when given; only
    slices at least `wide` across, so a tail is not taken for the rump)."""
    out = []
    for y in np.arange(a, b, 0.03):
        s = P[(P[:, 1] >= y) & (P[:, 1] < y + 0.03)]
        if wide is not None and (not len(s) or np.abs(s[:, 0]).max() < wide):
            continue
        if half is not None:
            s = s[np.abs(s[:, 0]) < half]
        if len(s) > 3:
            out.append(float(pick(s[:, 2])))
    return out

inner = 0.6 * min(fx, hx)  # between the legs, clear of them
bl = slices(fy + 0.08, hy - 0.06, np.min, inner)
belly = float(np.median(bl)) if bl else floor + 0.45 * height
# the rump's top: the lowest of the top line over the hind legs (a crest, a mane or a moon stands higher elsewhere)
rl = slices(hy - 0.02, hy + 0.1, np.max, wide=0.7 * hx)
rump_top = min(rl) if rl else floor + 0.8 * height
joint_z = belly + 0.65 * (rump_top - belly)  # the line of the shoulders and hips
# a variant's crest, cloud or saddle stands on its rump and lifts the line: its joints can be no higher over its belly
# than its family's build allows (the share of the belly's clearance, measured on each family's base model, and half more)
CAP = {"cheetah": 0.26, "jackal": 0.43, "lion": 1.0, "rhino": 1.4, "elephant": 1.35, "giraffe": 0.4}
if clipset in CAP:
    joint_z = min(joint_z, belly + CAP[clipset] * (belly - floor))
if clipset == "tortoise":  # its legs come out from under a shell that must not bend: their joints are at its underside
    joint_z = belly + 0.03
leg = joint_z - floor
knee_z, ankle_z = floor + 0.5 * leg, floor + 0.12 * leg
legs = {}
for key, x, y in (("f", fx, fy), ("h", hx, hy)):
    line = column(x, y)
    # the shank: the leg's column above the paw and below the body, where it is cleanly a leg (higher, it merges
    # into the chest and its centre drifts); a neutral leg stands straight up from it
    sh = np.array([(lx, ly) for z, lx, ly in line if floor + 0.15 * leg <= z <= floor + 0.5 * leg])
    sx, sy = (float(sh[:, 0].mean()), float(sh[:, 1].mean())) if len(sh) else (x, y)
    ax, ay = at(line, ankle_z)
    ax, ay = 0.5 * (ax + sx), 0.5 * (ay + sy)
    bend = (0.06 if key == "f" else -0.06) * leg  # a slight bend the way the knee folds (front back, hind forward): a
    # dead-straight leg gives the rig no direction to bend it in
    legs[key] = {"top": r3((sx * 0.9, sy, joint_z)), "knee": r3((sx, sy + bend, knee_z)), "ankle": r3((ax, ay, ankle_z)),
                 "toe": r3((ax, ay - 0.16 * leg, floor + 0.004))}
# a model made mid-stride (a pair's feet apart along its body): a mirrored leg lies in neither real leg, so each leg of
# that pair is measured by itself, down its own slant from the pair's shared joint line ("fl", "fr", "hl", "hr";
# rigpose stands the animal level when it plays)
STRIDE = 0.03
for key, pair in (("f", front), ("h", hind)):
    if abs(pair[0, 1] - pair[1, 1]) <= STRIDE:
        continue
    for x, y in pair:
        ax, ay = at(column(float(x), float(y), own=True), ankle_z)
        tx, ty = math.copysign(legs[key]["top"][0], x), legs[key]["top"][1]  # (the shoulders and hips are the pair's)
        bend = (0.06 if key == "f" else -0.06) * leg
        # its knee: on the line from its joint to its ankle, bent the way the knee folds (the leg's own curve is the
        # stride's, and can fold the other way)
        legs[key + ("l" if x > 0 else "r")] = {
            "top": r3((tx, ty, joint_z)), "knee": r3(((tx + ax) / 2, (ty + ay) / 2 + bend, knee_z)),
            "ankle": r3((ax, ay, ankle_z)), "toe": r3((ax, ay - 0.16 * leg, floor + 0.004))}
    print("AUTOLAND mid-stride:", key, "feet", round(float(abs(pair[0, 1] - pair[1, 1])), 3), "apart; each leg measured by itself")
f_top_y, h_top_y = legs["f"]["top"][1], legs["h"]["top"][1]
nose_y = float(lo[1])
neck_end_y = f_top_y + 0.4 * (nose_y - f_top_y)
chest_end_y = f_top_y + 0.3 * (neck_end_y - f_top_y)
hips_y = h_top_y + 0.03
sz = joint_z + 0.03
head_pts = P[P[:, 1] < neck_end_y]
head_z = float(np.median(head_pts[:, 2]))
tip = P[P[:, 1] < nose_y + 0.08 * length]
spine = [(0, hips_y, sz - 0.02), (0, hips_y + (chest_end_y - hips_y) / 3, sz), (0, hips_y + 2 * (chest_end_y - hips_y) / 3, sz + 0.01),
         (0, chest_end_y, sz + 0.02), (0, neck_end_y, max(sz + 0.02, 0.5 * (sz + head_z))), (0, nose_y, float(np.median(tip[:, 2])))]

# --- tail -------------------------------------------------------------------------------------------------------------
behind = P[(P[:, 1] > hy + 0.04)]
tail = []
if len(behind):
    # the tail is what is left of the rear once the hind legs (wide, low) and rump are cut away: narrow about the middle
    ys = np.arange(hy + 0.04, hi[1], 0.02)
    root_y = None
    for y in ys:
        s = behind[(behind[:, 1] >= y) & (behind[:, 1] < y + 0.02)]
        if len(s) and np.abs(s[:, 0]).max() < 0.07 and (s[:, 2].min() > floor + 0.2 * leg or np.ptp(s[:, 2]) < 0.6 * leg):
            root_y = float(y); break
    if root_y is not None:
        t = behind[(behind[:, 1] >= root_y) & (np.abs(behind[:, 0]) < 0.09)]
        yz = t[:, 1:]
        c = yz.mean(0)
        axis = np.linalg.eigh(np.cov((yz - c).T))[1][:, -1]
        near_body = yz[np.argmin(yz[:, 0])]
        if (near_body - c) @ axis > 0:
            axis = -axis  # from the body outwards
        along = (yz - c) @ axis
        a0, a1 = np.percentile(along, 1), np.percentile(along, 99)
        n = 4 if a1 - a0 > 0.22 else 3
        for q in np.linspace(a0, a1, n + 1):
            s = yz[np.abs(along - q) < 0.035]
            p = s.mean(0) if len(s) else c + axis * q
            tail.append((0, float(p[0]), float(p[1])))
        tail[0] = (0, root_y - 0.01, tail[0][2])
if len(tail) < 3:  # no tail found: a stub, so the rig's shape is the same for every animal
    tail = [(0, hi[1] - 0.06, joint_z), (0, hi[1] - 0.03, joint_z - 0.01), (0, hi[1], joint_z - 0.02)]

# --- what a family has more ---------------------------------------------------------------------------------------------
trunk, extras = [], []
giraffe = {}
if clipset == "giraffe":
    # its neck stands up from its shoulders: followed up slice by slice from where it leaves the back, keeping to its own
    # column (a tree or crystals standing beside it are left out), to where it reaches forward into the head
    NR = 0.1  # how far from the column's centre a point still belongs to it
    mid = P[(np.abs(P[:, 0]) < 0.09) & (P[:, 1] < 0.5 * (fy + hy))]
    z0 = joint_z + 0.08  # (not from the rump's top: a tree or a crest stands on it)
    low = mid[(mid[:, 2] >= z0) & (mid[:, 2] < z0 + 0.03)]
    c = float(np.median(low[:, 1])) if len(low) else f_top_y
    col = []  # (z, the column's centre y, its front edge, its back edge)
    for z in np.arange(z0, float(hi[2]), 0.02):
        s_ = mid[(mid[:, 2] >= z) & (mid[:, 2] < z + 0.02)]
        near = s_[np.abs(s_[:, 1] - c) < NR]
        if len(near) < 8:
            break
        c = 0.5 * c + 0.5 * float(near[:, 1].mean())
        ahead = s_[(s_[:, 1] < c + NR) & (s_[:, 1] > c - 0.4)]
        col.append((z + 0.01, c, float(ahead[:, 1].min()), float(near[:, 1].max())))
    col = np.array(col)
    reach = col[:, 1] - col[:, 2]  # how far ahead of its centre the column reaches: the muzzle, at the head
    half = float(np.median(reach[: max(3, len(col) // 2)]))
    hd = next((i for i in range(len(col) // 2, len(col)) if reach[i] > 1.7 * half + 0.02), max(0, len(col) - 7))
    head_z = float(col[hd, 0])
    hp = mid[(mid[:, 2] > head_z) & (np.abs(mid[:, 1] - col[hd, 1]) < 0.4)]
    nose = hp[hp[:, 1] < np.percentile(hp[:, 1], 3)]
    idx = np.linspace(0, hd, 4).round().astype(int)
    line = [(0, float(col[i, 1]), float(col[i, 0])) for i in idx]  # the neck's base, two joints, the head's base
    spine = spine[:3] + line + [(0, float(nose[:, 1].mean()), float(nose[:, 2].mean()))]
    giraffe = {"head_from_z": round(head_z, 3), "head_back_y": round(float(col[hd:, 3].max()) + 0.02, 3),
               "neck": {"line": [r3(p[1:]) for p in line], "r": round(1.6 * half + 0.04, 3)}}
    print("AUTOLAND giraffe neck", [r3(p) for p in line], "head from z", round(head_z, 3), "nose", r3(spine[-1]), "half", round(half, 3))
if clipset == "elephant":
    # the trunk: the run along the middle that hangs from the face ahead of the forelegs. Followed up from its tip in
    # slices; it ends where it thickens into the face.
    strip = P[(np.abs(P[:, 0]) < 0.035) & (P[:, 1] < f_top_y - 0.08)]
    line = []
    for z in np.arange(float(strip[:, 2].min()), float(np.median(head_pts[:, 2])) + 0.1, 0.02):
        s_ = strip[(strip[:, 2] >= z) & (strip[:, 2] < z + 0.02)]
        if len(s_) > 5:
            line.append((z + 0.01, float(s_[:, 1].mean()), float(s_[:, 1].max() - s_[:, 1].min())))
    thick = float(np.median([t for _, _, t in line[: max(3, len(line) // 2)]]))
    top = next((i for i, (_, _, t) in enumerate(line) if i > 3 and t > 1.8 * thick), len(line) - 1)
    line = line[: top + 1][::-1]  # root first
    idx = np.linspace(0, len(line) - 1, 5).round().astype(int)
    trunk = [r3((0, line[i][1], line[i][0])) for i in idx]
    # the ears: what stands out sideways well past the body, beside the head; each swings on a hinge at its inner edge
    body_half = float(np.median([np.abs(P[(P[:, 1] >= y) & (P[:, 1] < y + 0.03)][:, 0]).max() for y in np.arange(fy + 0.08, hy - 0.06, 0.03)]))
    ear = P[(np.abs(P[:, 0]) > 1.4 * body_half) & (P[:, 1] < fy + 0.12)]
    if len(ear) > 300:
        ey, ez, ex = float(np.median(ear[:, 1])), float(np.median(ear[:, 2])), float(np.abs(ear[:, 0]).max())
        for side, sgn in (("l", 1), ("r", -1)):
            extras.append({"name": f"ear_{side}", "parent": "head", "head": r3((sgn * 0.8 * body_half, ey, ez)), "tail": r3((sgn * 0.95 * ex, ey, ez))})
    print("AUTOLAND trunk", trunk, "ears", extras)

S = {"name": "", "clips": clipset, "floor": round(floor, 3),
     "rate": 0.83, "step": round(0.3 * leg, 3), "lift": round(0.14 * leg, 3), "duty": 0.62,
     "spine": [r3(p) for p in spine], "tail": [r3(p) for p in tail], "trunk": trunk, "extras": extras, "legs": legs,
     "head_from_y": round(neck_end_y + 0.02, 3), "leg_from_z": round(joint_z - 0.02, 3),
     "back_z": round(rump_top + 0.07, 3), "smooth": [0.8, 100]}
if clipset == "tortoise":
    S.update({"leg_band": 0.03, "loose_head": True})  # (its head and neck slide into the shell as one piece)
S.update(giraffe)  # (its head is what is above its neck, and its neck is no saddle)
json.dump(S, open(out, "w"), indent=1)
print("AUTOLAND belly", round(belly, 3), "rump", round(rump_top, 3), "joint", round(joint_z, 3), "feet f", round(fx, 3), round(fy, 3), "h", round(hx, 3), round(hy, 3))
print("AUTOLAND legs", legs)
print("AUTOLAND spine", S["spine"], "tail", S["tail"], "head_from", S["head_from_y"], "leg_from", S["leg_from_z"], "back", S["back_z"])
