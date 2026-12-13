"""The Ankylo Rhino, the Dino Egg's rhino: the rhino's own body and horns in a moss-green striped hide, bony plates
down its back, spikes along its sides, a horned skull and a long heavy tail ending in a club. Its family look is the
Dino-Elephant's: stripes, bone-white spikes, orange armour, a long armed tail."""
import math

import numpy as np
from mathutils import Vector

from variant import mix, smooth

VOXEL, TRIS = 0.0045, 8000
TAIL = [(0, 0.315, 0.06), (0, 0.45, 0.056), (0, 0.57, 0.046), (0, 0.68, 0.038), (0, 0.79, 0.036)]
CUT_TAIL_Y = 0.35

BACK, FLANK, BELLY = (48, 78, 56), (101, 134, 78), (210, 182, 124)
STRIPE, LEG = (206, 94, 34), (78, 94, 62)
BONE, BONE_DARK = (238, 224, 190), (158, 128, 92)
AMBER, AMBER_DARK = (232, 134, 44), (136, 68, 32)


def rgb(c):
    return np.array(c) / 255


def paint(P, src):
    """The base rhino's light and dark kept (its facets), its grey hide recoloured; its horns, nails and eyes stay."""
    x, y, z = P[:, 0], P[:, 1], P[:, 2]
    lum = src @ np.array([0.3, 0.59, 0.11])
    top = src.max(axis=1)
    sat = (top - src.min(axis=1)) / np.maximum(top, 1e-3)
    bone = (lum > 0.62) & (sat < 0.3) & (z > -0.12)  # (the horns; the nails are pieces)
    col = mix(rgb(FLANK) * np.ones((len(P), 3)), rgb(BACK), smooth((z - 0.015) / 0.09))
    # stripes: wavy bands across the back and down the flanks
    band = np.sin(y * math.tau / 0.092 + 1.5 * np.sin(z * 34) + np.abs(x) * 11)
    col = mix(col, rgb(STRIPE), smooth((band - 0.62) / 0.12) * smooth((z + 0.035) / 0.05) * smooth((y + 0.2) / 0.05))
    # a pale belly: under the body's middle, not on the legs
    out_z = (z - 0.02) / np.maximum(np.hypot(x, z - 0.02), 1e-3)
    belly = smooth((-out_z - 0.3) / 0.35) * smooth((0.11 - np.abs(x)) / 0.03) * smooth((z + 0.15) / 0.03)
    belly *= smooth((y + 0.23) / 0.05)  # the face keeps its green
    col = mix(col, rgb(BELLY), belly)
    col = mix(col, rgb(LEG), smooth((-0.12 - z) / 0.05) * 0.85)
    # small scales: each little block of hide its own shade
    cell = np.floor(P * 48)
    speck = np.modf(np.abs(np.sin(cell @ np.array([12.99, 78.23, 37.72])) * 43758.5))[0]
    col = col * np.clip(lum / 0.43, 0.68, 1.3)[:, None] * (0.93 + 0.14 * speck)[:, None]
    col[bone] = rgb(BONE) * np.clip(lum[bone] / 0.78, 0.75, 1.12)[:, None]
    return np.clip(col, 0, 1)


def tail_hide(s, up):
    if up < -0.45:
        return BELLY
    if s % 0.5 < 0.15 and up > -0.2:
        return STRIPE
    return tuple(a + (b - a) * float(smooth((up - 0.1) / 0.6)) for a, b in zip(FLANK, BACK))


def torso(y):
    """Armour rides the trunk, never a leg."""
    return "chest" if y < -0.05 else "spine" if y < 0.13 else "hips"


def build(kit):
    # the back: a ridge of tall keeled spikes, big plates beside it, small ones lower down
    for k, y in enumerate([-0.135, -0.065, 0.01, 0.085, 0.16, 0.235]):
        at = kit.surface((0, y, 0.7), (0, 0, -1))
        if at:
            high = [0.075, 0.095, 0.085, 0.078, 0.082, 0.062][k]
            kit.spike(at, (0, 0.45, 1), high, 0.03, AMBER_DARK, AMBER, sides=4, bend=(0, 0.028, 0), bone=torso(y))
    for side in (-1, 1):
        for y in [-0.1, -0.02, 0.06, 0.14, 0.215]:
            at = kit.surface((side * 0.45, y, 0.55), (-side * 0.62, 0, -0.78))
            if at:
                kit.plate(at, (side * 0.62, 0, 0.78), 0.037, 0.031, 0.03, BONE_DARK, AMBER, bone=torso(y))
        for y in [-0.075, 0.015, 0.105, 0.19]:
            at = kit.surface((side * 0.6, y, 0.26), (-side * 0.93, 0, -0.37))
            if at:
                kit.plate(at, (side * 0.93, 0, 0.37), 0.024, 0.021, 0.019, BONE_DARK, BONE, bone=torso(y))
        # the sides: a row of long spikes, back-swept, and one great one at the shoulder
        for y, length in [(-0.015, 0.085), (0.07, 0.095), (0.155, 0.09), (0.235, 0.07)]:
            at = kit.surface((side * 0.7, y, -0.012), (-side, 0, 0))
            if at:
                kit.spike(at, (side, 0.45, 0.05), length, 0.027, BONE_DARK, BONE, bend=(0, 0.022, 0.006), bone=torso(y))
        at = kit.surface((side * 0.6, -0.105, 0.2), (-side * 0.87, 0, -0.49))
        if at:
            kit.spike(at, (side * 0.85, 0.35, 0.55), 0.17, 0.045, BONE_DARK, BONE, sides=6, bend=(0, 0.06, 0.012), bone="chest")
        # the skull: swept-back corner horns, cheek spikes, brow and crown plates
        at = kit.toward((0, -0.245, 0.04), (side * 0.75, 0.25, 0.6))
        if at:
            kit.spike(at, (side * 0.62, 0.6, 0.45), 0.105, 0.027, BONE_DARK, BONE, bend=(0, 0.035, 0.008), bone="head")
        at = kit.toward((0, -0.285, -0.01), (side, 0.1, -0.3))
        if at:
            kit.spike(at, (side * 0.85, 0.35, -0.4), 0.062, 0.021, BONE_DARK, BONE, bone="head")
        for y, size in [(-0.335, 0.024), (-0.285, 0.028)]:
            at = kit.surface((side * 0.04, y, 0.7), (0, 0, -1))
            if at:
                kit.plate(at, (side * 0.3, -0.1, 1), size, size * 0.85, size * 0.8, BONE_DARK, AMBER, bone="head")

    # eyes under a heavy brow, where the rhino's are
    for side in (-1, 1):
        at = kit.toward((0, -0.314, 0.008), (side, -0.22, 0.05))
        if at:
            kit.blob(at + Vector((side * 0.001, 0, 0)), (0.007, 0.015, 0.0105), (255, 204, 48), "head", rough=0)
            kit.blob(at + Vector((side * 0.0075, -0.002, 0)), (0.0022, 0.0038, 0.0085), (36, 20, 10), "head", rough=0)
            kit.plate(at + Vector((side * 0.004, 0, 0.016)), (side * 0.8, -0.15, 0.6), 0.028, 0.014, 0.017, (40, 62, 46), BACK, bone="head")
    # three blunt claws on every foot
    for name, x, y in (("fl", 0.137, -0.1), ("fr", -0.134, -0.1), ("hl", 0.132, 0.245), ("hr", -0.131, 0.245)):
        for a in (-0.75, 0.0, 0.75):
            out = Vector((math.sin(a), -math.cos(a), 0))
            at = kit.toward((x, y, -0.207), out)
            if at:
                kit.spike(at, out + Vector((0, 0, -0.3)), 0.032, 0.019, BONE_DARK, BONE)  # (moves with the toe skin under it)

    # the tail: thick at the rump, plated on top, spiked at the sides
    radii = [0.092, 0.068, 0.049, 0.037, 0.032]
    kit.tail(TAIL, radii, tail_hide)
    n = len(TAIL) - 1

    def along(s):
        i = min(int(s), n - 1)
        a, b = np.array(TAIL[i]), np.array(TAIL[i + 1])
        return a + (b - a) * (s - i), radii[i] + (radii[i + 1] - radii[i]) * (s - i), f"tail{i + 1}"

    for s, size in [(0.55, 0.033), (1.25, 0.029), (1.95, 0.025), (2.65, 0.021)]:
        c, r, bone = along(s)
        kit.spike((c[0], c[1], c[2] + r * 0.85), (0, 0.5, 1), size * 2.1, size * 0.85, AMBER_DARK, AMBER, sides=4, bone=bone)
    for side in (-1, 1):
        for s, length in [(1.55, 0.062), (2.35, 0.055), (3.1, 0.048)]:
            c, r, bone = along(s)
            kit.spike((c[0] + side * r * 0.9, c[1], c[2]), (side, 0.55, 0.3), length, 0.017, BONE_DARK, BONE, bone=bone)

    # the club: two knobs of bone and amber, studded
    end = np.array(TAIL[-1])
    club = end + (0, 0.045, 0)
    for side in (-1, 1):
        lobe = club + (side * 0.05, 0.004, 0)
        kit.blob(lobe, (0.062, 0.07, 0.056), BONE_DARK, "tail4")
        for d, length in [((side, -0.15, 0.1), 0.045), ((side * 0.6, 0.5, 0.65), 0.04), ((side * 0.6, 0.7, -0.35), 0.036)]:
            d = np.array(d) / np.linalg.norm(d)
            kit.spike(lobe + d * 0.052, d, length, 0.019, AMBER_DARK, BONE, bone="tail4")
    kit.blob(club + (0, 0.022, 0.006), (0.043, 0.056, 0.043), AMBER_DARK, "tail4")
    kit.spike(club + (0, 0.07, 0.006), (0, 1, 0.1), 0.05, 0.022, AMBER_DARK, BONE, bone="tail4")
