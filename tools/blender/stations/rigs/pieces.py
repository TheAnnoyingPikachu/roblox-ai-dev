"""Do the pieces built onto a variant (variant.py) stay on it? preview.py asks of every frame. Self-check:
blender -b --factory-startup --python-exit-code 1 -P pieces.py"""
import numpy as np
from mathutils.bvhtree import BVHTree
from mathutils.kdtree import KDTree


def lumps(edges, start, count):
    """The pieces (vertices from `start` on) as separate lumps: each lump's vertex numbers."""
    root = list(range(count))

    def find(i):
        while root[i] != i:
            root[i] = i = root[root[i]]
        return i

    for a, b in edges:
        if a >= start and b >= start:
            root[find(a)] = find(b)
    out = {}
    for i in range(start, count):
        out.setdefault(find(i), []).append(i)
    return [np.array(v) for v in out.values()]


def floating(co, polys, parts):
    """The lumps that cut into nothing: how far each is from the nearest surface, and where its middle is."""
    pts, out = co.tolist(), []
    for lump in parts:
        mine = set(lump.tolist())
        own = BVHTree.FromPolygons(pts, [p for p in polys if p[0] in mine])
        other = BVHTree.FromPolygons(pts, [p for p in polys if p[0] not in mine])
        if not own.overlap(other):
            out.append((round(min(other.find_nearest(pts[i])[3] for i in mine), 3), [round(float(v), 2) for v in co[lump].mean(0)]))
    return sorted(out, reverse=True)


def anchors(co, start, parts):
    """Where each lump holds on at rest, grown out from the skin (the vertices before `start`), nearest first: a club's
    spikes hold on the club and the club on the tail, so a cluster that comes off together is still seen. Each:
    (lump, its three nearest holds), a hold being (gap, its own vertex, the vertex it holds on)."""
    if not parts:
        return []
    skin = KDTree(start)
    for i in range(start):
        skin.insert(co[i], i)
    skin.balance()
    best = [sorted((d, int(i), j) for i, (_, j, d) in ((i, skin.find(co[i])) for i in lump))[:3] for lump in parts]
    left, out = set(range(len(parts))), []
    while left:
        k = min(left, key=lambda k: best[k][0])
        left.remove(k)
        out.append((parts[k], best[k]))
        for n in left:
            d = np.linalg.norm(co[parts[n]][:, None] - co[parts[k]][None], axis=2)
            best[n] = sorted(best[n] + [(float(d[a].min()), int(i), int(parts[k][d[a].argmin()]))
                                        for a, i in enumerate(parts[n])])[:3]
    return out


def loosest(co, held):
    """How far the loosest lump has come from all it holds on, and that lump (0 and None when all stay put)."""
    worst, which = 0.0, None
    for lump, holds in held:
        d = min(float(np.linalg.norm(co[i] - co[j])) - gap for gap, i, j in holds)
        if d > worst:
            worst, which = d, lump
    return worst, which


if __name__ == "__main__":  # a flat body, a block on it, a block on that block, and one in the air
    faces = [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)]
    n = 21  # the body is finely divided, as a mesh is: holds are measured vertex to vertex
    body = [(x / (n - 1), y / (n - 1), 1.0) for x in range(n) for y in range(n)]
    polys = [[x * n + y, x * n + y + n, x * n + y + n + 1, x * n + y + 1] for x in range(n - 1) for y in range(n - 1)]
    start = len(body)
    boxes = [((0.4, 0.4, 1.05), 0.1), ((0.45, 0.45, 1.2), 0.1), ((0.5, 0.5, 2.0), 0.1)]
    for at, half in boxes:
        polys += [[len(body) + i for i in f] for f in faces]
        body += [tuple(np.array(at) + half * np.array((x, y, z))) for x in (-1, 1) for y in (-1, 1) for z in (-1, 1)]
    co = np.array(body)
    edges = [(a, b) for p in polys for a, b in zip(p, p[1:] + p[:1])]
    parts = lumps(edges, start, len(co))
    assert [len(p) for p in parts] == [8, 8, 8], "three lumps"
    off = floating(co, polys, parts)
    assert len(off) == 1 and off[0][1] == [0.5, 0.5, 2.0], f"only the block in the air floats: {off}"
    held = anchors(co, start, parts)
    assert loosest(co, held)[0] < 1e-5, "nothing has moved"  # (the tree keeps single floats)
    moved = co.copy()
    moved[start:start + 16, 2] += 0.5  # the two blocks leave the body together, still touching each other
    far, which = loosest(moved, held)
    assert far > 0.2 and which.tolist() == list(range(start, start + 8)), f"the lower block is seen to leave: {far}"
    print("ok")
