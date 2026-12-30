"""Round the shared character in bind space, retaining Godot vertex order and skin."""
import json
from pathlib import Path
import bpy
import bmesh
from mathutils import Vector

cache = Path(__file__).resolve().parents[1] / ".godot"
positions, indices = json.loads((cache / "body-input.json").read_text())

# Weld only the smoothing proxy. The exported body retains all UV seams.
ids, lookup = [], {}
for point in positions:
    key = tuple(round(x, 5) for x in point)
    ids.append(lookup.setdefault(key, len(lookup)))
faces = []
for i in range(0, len(indices), 3):
    face = tuple(ids[j] for j in reversed(indices[i:i+3]))
    if len(set(face)) == 3:
        faces.append(face)
mesh = bpy.data.meshes.new("Body")
mesh.from_pydata(list(lookup), [], faces)
bm = bmesh.new()
bm.from_mesh(mesh)
bm.verts.ensure_lookup_table()
original = [v.co.copy() for v in bm.verts]


def ramp(x, a, b):
    t = min(1, max(0, (x-a)/(b-a)))
    return t*t*(3-2*t)


# Pin the shoulders at the neck and taper the rounding into wrists and ankles.
weights = []
for x, y, z in original:
    weights.append(ramp(y, .25, .54) * ramp(y, 2.59, 2.42) * ramp(abs(x), 1.37, 1.06))
active = [v for v in bm.verts if weights[v.index] > 0]
for _ in range(2):
    bmesh.ops.smooth_vert(bm, verts=active, factor=.46, use_axis_x=True,
                          use_axis_y=True, use_axis_z=True)
bm.normal_update()
for v in active:
    p = original[v.index]
    x, y, z = p
    # Preserve joint volume, adding fullness at the deltoids, forearms and calves.
    if abs(x) > .35 and y > 2:
        fullness = .012 + .017*ramp(abs(x), .73, .42)
    elif y < 1.35:
        fullness = .009 + .012*ramp(abs(y-.62), .28, 0)
    else:
        fullness = .008 + .013*ramp(y, 1.76, 2.26)
    delta = v.co - p
    delta -= v.normal * min(0, delta.dot(v.normal)) * .55
    v.co = p + (delta + v.normal*fullness)*weights[v.index]

# Shape the silhouette around the existing joint axes. Fade the shoulder
# expansion along the sleeve so the wrist stays on its original pivot.
for v in active:
    x, y, z = original[v.index]
    side = 1 if x >= 0 else -1
    arm = ramp(abs(x), .315, .54) * ramp(y, 1.96, 2.18)
    torso = ramp(y, 1.16, 1.51)
    hip = .24 * side * ramp(abs(x), 0, .17)
    offset = Vector((.23*(x-hip), 0, .24*z))
    chest = Vector((.18*x, .045*ramp(y, 2.05, 2.4), .21*z))
    sleeve = Vector((.088*side*ramp(abs(x), 1.02, .5),
                     .26*(y-2.36+.065*abs(x)), .26*(z-.035)))
    v.co += offset.lerp(chest.lerp(sleeve, arm), torso)*weights[v.index]
bm.normal_update()
result = [[*bm.verts[i].co, *bm.verts[i].normal, weights[i]] for i in ids]
(cache / "body-output.json").write_text(json.dumps(result))
bm.free()
