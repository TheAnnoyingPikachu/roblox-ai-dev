"""A generated model's skin is full of holes. This fills its shape as voxels and makes one solid skin of it: the
surface's cells are swollen by `reach` cells, the outside floods in from the edges (it cannot get through a swollen
hole), and what the flood never reached is shrunk back. The cells carry the model's colours to the new skin."""
import numpy as np

STEPS = [(s, a) for a in (0, 1, 2) for s in (1, -1)]


def grown(m):
    out = m.copy()
    for shift, axis in STEPS:
        out |= np.roll(m, shift, axis)
    return out


def shrunk(m):
    out = m.copy()
    for shift, axis in STEPS:
        out &= np.roll(m, shift, axis)
    return out


class Cells:
    def __init__(self, points, colours, voxel, reach=5):
        """points: a dense sampling of the surface (n, 3); colours: (n, 3) at those points."""
        self.voxel = voxel
        self.lo = points.min(0) - voxel * (reach + 3)
        shape = tuple(((points.max(0) - self.lo) / voxel).astype(int) + reach + 4)
        at = self.index(points, shape)
        wall = np.zeros(shape, bool)
        wall[at] = True
        total, count = np.zeros(shape + (3,)), np.zeros(shape)
        np.add.at(total, at, colours)
        np.add.at(count, at, 1)
        colour = total / np.maximum(count, 1)[..., None]
        for _ in range(reach):
            wall = grown(wall)
        outside = np.zeros(shape, bool)
        outside[0], outside[-1], outside[:, 0], outside[:, -1], outside[:, :, 0], outside[:, :, -1] = (True,) * 6
        while True:
            more = grown(outside) & ~wall
            more |= outside
            if more.sum() == outside.sum():
                break
            outside = more
        solid = ~outside
        for _ in range(reach):
            solid = shrunk(solid)
        self.solid = solid
        known = count > 0
        for _ in range(reach + 4):  # colour spreads to the cells the new skin passes through
            for shift, axis in STEPS:
                take = np.roll(known, shift, axis) & ~known
                colour[take] = np.roll(colour, shift, axis)[take]
                known |= take
        colour[~known] = np.median(colours, axis=0)
        self.colour = colour

    def index(self, points, shape=None):
        shape = shape or self.solid.shape
        cell = ((points - self.lo) / self.voxel).astype(int)
        return tuple(np.clip(cell[:, a], 0, shape[a] - 1) for a in (0, 1, 2))

    def colour_at(self, points):
        return self.colour[self.index(points)]

    def faces(self):
        """The solid's outer squares as (vertices, quads), for Blender to remesh."""
        corners = []
        for shift, axis in STEPS:
            cells = np.argwhere(self.solid & ~np.roll(self.solid, shift, axis))
            a, b = [i for i in (0, 1, 2) if i != axis]
            quad = np.zeros((4, 3), int)
            quad[:, axis] = 1 if shift < 0 else 0
            quad[1, a] = quad[2, a] = quad[2, b] = quad[3, b] = 1
            corners.append(cells[:, None, :] + quad[None])
        corners = np.concatenate(corners).reshape(-1, 3)
        unique, inverse = np.unique(corners, axis=0, return_inverse=True)
        return self.lo + unique * self.voxel, inverse.reshape(-1, 4)


if __name__ == "__main__":  # self-check (uv run --with numpy python close_skin.py): a box with a hole in its lid
    g = np.linspace(0, 1, 101)
    u, v = [a.ravel() for a in np.meshgrid(g, g)]
    sides = []
    for axis in range(3):
        for k in (0.0, 1.0):
            side = np.full((u.size, 3), k)
            side[:, (axis + 1) % 3], side[:, (axis + 2) % 3] = u, v
            sides.append(side)
    points = np.concatenate(sides)
    points = points[~((points[:, 2] == 1) & (np.abs(points[:, :2] - 0.5) < 0.03).all(1))]
    cells = Cells(points, np.ones_like(points), 0.02)
    inside, out = np.array([[0.5, 0.5, 0.5]]), np.array([[0.5, 0.5, 1.1]])
    assert cells.solid[cells.index(inside)].all(), "the hole let the flood in: the middle is not solid"
    assert not cells.solid[cells.index(out)].any(), "solid outside the box"
    assert len(cells.faces()[1]) > 0 and np.allclose(cells.colour_at(inside + [0, 0, 0.5]), 1)
    print("ok")
