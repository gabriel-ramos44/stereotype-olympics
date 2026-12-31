"""Sculpt the first-person fist already closed around the machete handle.

Run: blender -b --python tools/sculpt_knife_hand.py, then tools/build_knife_hand.gd.
Units match the weapon grip: the handle follows Y and the blade points up.
"""
import json
from math import cos, sin
from pathlib import Path

import numpy as np
import openvdb

cache = Path(__file__).resolve().parents[1] / ".godot"
CELL = 0.0048
TURN = 0.35
WRIST = np.array((0.046, -0.034, 0.104))
# Halfway between the wind-up and follow-through elbow directions.
NEUTRAL = np.array((0.45, -0.82, 0.34))
NEUTRAL /= np.linalg.norm(NEUTRAL)


def turned(p, angle):
    c, s = cos(angle), sin(angle)
    return np.stack((p[..., 0]*c+p[..., 2]*s, p[..., 1], p[..., 2]*c-p[..., 0]*s), -1)


ARM = turned(NEUTRAL, -TURN)


def smin(a, b, k):
    h = np.maximum(k-np.abs(a-b), 0)/k
    return np.minimum(a, b)-h*h*k*0.25


def limb(p, points, radii, k=0.006):
    result = None
    for a, b, ra, rb in zip(points, points[1:], radii, radii[1:]):
        a, b = np.array(a), np.array(b)
        t = np.clip(((p-a)@(b-a))/((b-a)@(b-a)), 0, 1)
        d = np.linalg.norm(p-a-t[..., None]*(b-a), axis=-1)-(ra+(rb-ra)*t)
        result = d if result is None else smin(result, d, k)
    return result


# Height on the handle, thickness, depth of the tip resting on the handle's near face.
FINGERS = [(0.066, 0.0245, 0.046), (0.020, 0.0255, 0.048), (-0.027, 0.0245, 0.047), (-0.070, 0.0215, 0.043)]
THUMB = [(0.042, 0.000, 0.086), (0.016, 0.030, 0.092), (-0.030, 0.050, 0.088), (-0.070, 0.046, 0.056)]


def knuckle(h, r):
    return (0.060, h, -0.038)


def fist(p):
    palm = None
    for h, r, _ in FINGERS:
        bone = limb(p, [WRIST+np.array((0, h*0.25, -0.012)), (0.060, h*0.8, 0.030), knuckle(h, r)], [0.036, 0.031, r+0.002])
        palm = bone if palm is None else smin(palm, bone, 0.022)
    fingers = None
    for h, r, tip in FINGERS:
        path = [knuckle(h, r), (0.010, h+0.002, -0.066), (-0.046, h, -0.038), (-0.052, h-0.001, 0.012), (-0.020, h-0.003, tip)]
        finger = limb(p, path, [r+0.002, r+0.001, r, r, r-0.002], 0.010)
        fingers = finger if fingers is None else smin(fingers, finger, 0.005)
    hand = smin(palm, fingers, 0.010)
    thumb = limb(p, THUMB, [0.036, 0.030, 0.026, 0.0235], 0.012)
    return smin(smin(palm, thumb, 0.024), smin(hand, thumb, 0.005), 0.002)


def sdf(p):
    arm = limb(p, [WRIST-ARM*0.01, WRIST+ARM*0.10, WRIST+ARM*0.34, WRIST+ARM*0.95], [0.047, 0.047, 0.060, 0.074], 0.03)
    return smin(fist(p), arm, 0.034)


def step(a, b, x):
    t = np.clip((x-a)/(b-a), 0, 1)
    return t*t*(3-2*t)


ends = np.array([(-0.12, -0.11, -0.11), (0.11, 0.115, 0.16), WRIST+ARM*0.95+0.08, WRIST+ARM*0.95-0.08])
low, high = ends.min(0), ends.max(0)
size = np.ceil((high-low)/CELL).astype(int)
field = np.empty(size, np.float32)
rows = np.stack(np.meshgrid(np.arange(size[1]), np.arange(size[2]), indexing="ij"), -1)*CELL+low[1:]
for i in range(size[0]):
    field[i] = sdf(np.concatenate((np.full(rows.shape[:2]+(1,), low[0]+i*CELL), rows), -1))
grid = openvdb.FloatGrid(CELL*4)
grid.copyFromArray(np.clip(field, -CELL*4, CELL*4))
points, triangles, quads = grid.convertToPolygons(isovalue=0.0, adaptivity=0.012)
points = points.astype(float)*CELL+low
faces = np.concatenate((triangles, quads[:, [0, 1, 2]], quads[:, [0, 2, 3]])).astype(int)

normals = np.stack([sdf(points+axis)-sdf(points-axis) for axis in np.eye(3)*0.0012], -1)
normals /= np.linalg.norm(normals, axis=-1, keepdims=True)
a, b, c = (points[faces[:, i]] for i in range(3))
# Godot front faces wind clockwise.
if np.sum(np.cross(b-a, c-a)*normals[faces[:, 0]]) > 0:
    faces = faces[:, ::-1]

# Contact shade between fingers, and warmth on knuckles and fingertips.
light = np.ones(len(points))
for reach, amount in ((0.006, 0.45), (0.014, 0.35), (0.028, 0.25)):
    light -= amount*np.clip(1-sdf(points+normals*reach)/reach, 0, 1)
warm = np.zeros(len(points))
spots = [(knuckle(h, r), 0.026) for h, r, _ in FINGERS]+[((-0.020, h, tip+0.018), 0.022) for h, _, tip in FINGERS]+[(THUMB[-1], 0.030), (THUMB[-2], 0.022)]
for at, radius in spots:
    warm = np.maximum(warm, np.exp(-(np.linalg.norm(points-np.array(at), axis=-1)/radius)**2))

along = (points-WRIST)@ARM
off = np.linalg.norm(points-WRIST-along[:, None]*ARM, axis=-1)
bend = along-np.maximum(off-0.052, 0)*1.4
first, second = step(-0.045, 0.012, bend), step(0.012, 0.085, bend)
weights = np.stack((1-first, first-second, second), -1)

result = {
    "wrist": turned(WRIST, TURN).tolist(), "neutral": NEUTRAL.tolist(),
    "points": turned(points, TURN).round(5).ravel().tolist(),
    "normals": turned(normals, TURN).round(4).ravel().tolist(),
    "shade": np.stack((np.clip(light, 0, 1), warm), -1).round(4).ravel().tolist(),
    "weights": weights.round(4).ravel().tolist(), "faces": faces.ravel().tolist(),
}
(cache/"knife-hand.json").write_text(json.dumps(result, allow_nan=False))
print("KNIFE HAND", len(points), "points", len(faces), "triangles")
