"""Cosine-weighted local occlusion in bind space, with separate moving regions."""
import json
import math
from pathlib import Path
from mathutils import Vector
from mathutils.bvhtree import BVHTree

cache = Path(__file__).resolve().parents[1] / ".godot/character-ao.json"
parts = json.loads(cache.read_text())
points, groups, triangles = [], [], {}


def region(p, part):
    side = 1 if p.x > 0 else -1
    if part == 1 or p.y > 2.56:
        return "head"
    if p.y < 1.35:
        return side
    if abs(p.x) > .51 and p.y > 1.94:
        return side * 2
    return "torso"


for part, (rows, indices) in enumerate(parts):
    start = len(points)
    for row in rows:
        p = Vector(row[:3])
        points.append(p)
        groups.append(region(p, part))
    for i in range(0, len(indices), 3):
        tri = [start+j for j in indices[i:i+3]]
        for group in {groups[j] for j in tri}:
            triangles.setdefault(group, []).append(tri)

trees = {key: BVHTree.FromPolygons(points, faces, all_triangles=True)
         for key, faces in triangles.items()}
samples = []
for i in range(64):
    r = (i+.5)/64
    a = i*2.39996323
    samples.append(Vector((math.sqrt(r)*math.cos(a), math.sqrt(r)*math.sin(a), math.sqrt(1-r))))

result = []
idx = 0
for part, (rows, _) in enumerate(parts):
    values = []
    for row in rows:
        p, group = points[idx], groups[idx]
        idx += 1
        normal = Vector(row[3:]).normalized()
        basis = normal.to_track_quat('Z', 'Y').to_matrix()
        origin = p + normal*.004
        radius = (.145, .115, .09)[part]
        blocked = 0
        for sample in samples:
            distance = trees[group].ray_cast(origin, basis @ sample, radius)[3]
            if distance is not None:
                blocked += 1 - (distance/radius)**2
        # Keep some sky fill even inside overlapping panels and lock roots.
        values.append(round(min(.54, .82*blocked/len(samples)), 4))
    result.append(values)
cache.write_text(json.dumps(result, allow_nan=False))
