"""Diffuse sky and single-bounce sunlight, sampled in Godot world coordinates."""
import json
import math
from pathlib import Path

import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

cache = Path(__file__).resolve().parents[1] / ".godot" / "india-gi"
size, light, charts = json.loads(cache.with_suffix(".json").read_text())
sun = Vector(light).normalized()
vertices = np.fromfile(cache.with_suffix(".tri"), "<f4").reshape(-1, 3)
tree = BVHTree.FromPolygons(vertices.tolist(), np.arange(len(vertices)).reshape(-1, 3).tolist(), all_triangles=True)

# Cosine-weighted hemisphere. Occluded rays pick up diffuse light from
# the first surface hit, including a second visibility test towards the sun.
def rays(normal, count=48):
    rotation = normal.to_track_quat("Z", "Y")
    for i in range(count):
        t = (i + .5) / count
        a = i * 2.39996323
        yield rotation @ Vector((math.sqrt(t)*math.cos(a), math.sqrt(t)*math.sin(a), math.sqrt(1-t)))

sky = Vector((.453,.51,.61))
fill = Vector((.064,.062,.071))
warm = Vector((.71,.59,.49))
sand = Vector((.48,.364,.288))
atlas = np.full((size,size,3), .42, dtype=np.float32)

def irradiance(p, directions):
    total = Vector()
    for ray in directions:
        point, n, _, distance = tree.ray_cast(p,ray,42)
        if point is None:
            total += sky
            continue
        if n.dot(ray)>0:
            n.negate()
        facing = n.dot(sun)
        pigment = sand if point.y < .05 else warm
        energy = .18
        if facing > 0 and tree.ray_cast(point+n*.012,sun,45)[0] is None:
            energy += .71*facing
        total += pigment * (energy * min(1, .38 + distance*1.7))
    return fill + total / len(directions)

for normal, corners in charts:
    n = Vector(normal)
    directions = list(rays(n))
    points = np.asarray(corners)
    left, top = points[:,:2].min(axis=0)
    right, bottom = points[:,:2].max(axis=0)
    # Solve the UV2 to world transform without relying on BoxMesh vertex order.
    matrix = np.column_stack((points[:,:2],np.ones(len(points))))
    du,dv,origin = map(Vector,np.linalg.lstsq(matrix,points[:,2:],rcond=None)[0])
    x0,y0,x1,y1 = map(round,(left,top,right,bottom))
    tile = np.empty((y1-y0,x1-x0,3),dtype=np.float32)
    for y in range(y0,y1):
        start = origin + n*.017 + dv*(y+.5)
        for x in range(x0,x1):
            tile[y-y0,x-x0] = irradiance(start+du*(x+.5),directions)
    # Filter and dilate each face independently to avoid light leaking across UV seams.
    for axis in (0,1):
        pad = np.pad(tile,((1,1),(1,1),(0,0)),mode="edge")
        tile = (.5*pad+.25*(np.roll(pad,1,axis)+np.roll(pad,-1,axis)))[1:-1,1:-1]
    atlas[y0-2:y1+2,x0-2:x1+2] = np.pad(tile,((2,2),(2,2),(0,0)),mode="edge")
atlas.astype("<f2").tofile(cache.with_suffix(".rgb"))
