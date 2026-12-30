"""Bake one smooth radial hair shell from the Godot lock guides in Blender."""
import json
import math
import sys
from pathlib import Path

import bmesh
from mathutils import Vector
from mathutils.bvhtree import BVHTree

cache = Path(__file__).resolve().parents[1] / ".godot"
style = sys.argv[-1]
if style == "auburn":
    style = "crop"  # Same guide count and crown topology, different fringe.
rows, indices = json.loads((cache / "crown-input.json").read_text())
points = [Vector(row[:3]) for row in rows]
if style == "surf":
    # Lift the fringe in staggered rolls before sampling the shell. Each
    # cross-section moves together, keeping the root and tip anchored.
    rolls = {
        # guide: crest position, lift, sideways sweep, forward reach
        13: (.43, .135, -.036, .045),
        14: (.33, .102, -.070, .022),
        16: (.53, .026, .035, .010),
        18: (.38, .054, -.050, .031),
        19: (.28, .012, -.025, .010),
        21: (.30, .066, -.070, .021),
        22: (.31, .103, .058, .072),
    }
    for guide, (crest, lift, sweep, reach) in rolls.items():
        for j in range(20):
            t = j / 19
            arc = math.sin(math.pi*t)
            roll = arc * math.exp(-((t-crest)/.22)**2)
            bend = math.sin(math.tau*t) * arc
            delta = Vector((sweep*bend, lift*roll, reach*roll - .055*arc*t))
            start = guide*180 + j*9
            for point in points[start:start+9]:
                point += delta
faces = [indices[i:i+3] for i in range(0, len(indices), 3)]
tree = BVHTree.FromPolygons(points, faces, all_triangles=True)
# The guides are in head-local Y-up coordinates. Keep that basis throughout.
segments, rings = {"surf": (64, 25), "parted": (62, 26), "swept": (52, 20), "crop": (52, 22), "curtain": (52, 22), "bob": (54, 24)}[style]
radii = Vector((.448*1.09, .578*1.085, .525*1.085))
bm = bmesh.new()


def sample(theta, phi):
    ray = Vector((math.sin(theta)*math.sin(phi), math.cos(theta),
                  math.sin(theta)*math.cos(phi)))
    skull = sum(abs(x/r)**2.72 for x,r in zip(ray,radii))**(-1/2.72)
    hit, _, _, distance = tree.ray_cast(ray*1.2, -ray, 1.1)
    inset = .029
    if style == "surf" and hit is not None:
        # Leave clearance under the foremost wave, retaining the temple line.
        inset += .046 * min(1, max(0, (hit.z-.37)*9)) * min(1, max(0, (hit.y-.24)*9))
    if style == "crop" and ray.z < -.24 and ray.y < .18:
        # Keep the underside of the nape over the painted hairline.
        radius = max(skull+.008, 1.2-distance-inset if hit is not None else 0)
    else:
        radius = max(skull-.16, 1.2-distance-inset if hit is not None else 0)
    return bm.verts.new(ray*radius)


def hairline(phi):
    if style != "crop":
        return 1.91
    return 1.91 + max(0, -math.cos(phi)) * (.23 + .042*math.sin(9*phi))


pole = sample(0,0)
for j in range(1, rings+1):
    ring = [sample(hairline(math.tau*i/segments)*j/rings, math.tau*i/segments) for i in range(segments)]
    for i in range(segments):
        if j == 1:
            bm.faces.new((pole,ring[i-1],ring[i]))
        else:
            bm.faces.new((prev[i-1],ring[i-1],ring[i],prev[i]))
    prev = ring

# Relax small steps where neighboring locks intersect. Preserve the larger waves.
for _ in range(2):
    bmesh.ops.smooth_vert(bm, verts=list(bm.verts),factor=.55,
                          use_axis_x=True,use_axis_y=True,use_axis_z=True)
bmesh.ops.triangulate(bm,faces=list(bm.faces))
bm.normal_update()
bm.verts.index_update()
# Smooth the guide direction as a line field (opposite tangents are equivalent).
flows = []
for v in bm.verts:
    idx = tree.find_nearest(v.co)[2]
    ids = faces[idx]
    flows.append((points[ids[2 if idx%2==0 else 1]]-points[ids[0]]).normalized())
for _ in range(3):
    updated = []
    for v in bm.verts:
        axis = flows[v.index]
        total = axis*2
        for edge in v.link_edges:
            neighbor = flows[edge.other_vert(v).index]
            total += neighbor if neighbor.dot(axis)>0 else -neighbor
        updated.append(total.normalized())
    flows = updated
verts, triangles = [], []
for v in bm.verts:
    normal = v.normal.lerp(v.co.normalized(),.56).normalized()
    flow = flows[v.index]
    if flow.dot(Vector((.3,.6,-.7)))<0:
        flow.negate()
    # Low-frequency tint on the continuous base; the locks carry the fine grain.
    shade = .85+.07*normal.dot(v.co.normalized())
    verts.append([*v.co,*normal,*flow,v.co.y*.78,v.co.z,shade,.18])
for f in bm.faces:
    triangles.extend(v.index for v in reversed(list(f.verts)))
bm.free()
# Retain the leading curls over the continuous underlayer. Only their visible
# arcs are needed since the shell fills the underside.
accents = {"parted": [0,1,2,3,4,5,6,7,8,10,12,14], "swept": [0,2,3,4,5,6,8,9,10,11,12,13],
           "crop": list(range(18)),
           "curtain": [0,1,2,3,4,6,7,8,9,10,11,13], "bob": list(range(14)),
           "surf": [0,1,2,3,4,5,6,7,8,10,11,12,13,14,18,21,22]}[style]
starts = {}
assert len(rows) % 180 == 0 and len(indices) == len(rows)//180 * 19*9*6
for guide in accents:
    base = guide*180
    start = len(verts)
    starts[guide] = start
    for j in range(20):
        for k in range(7):
            i = base+j*9+k
            v = points[i]
            flow = (points[i+9 if j<19 else i]-points[i-9 if j else i]).normalized()
            across = points[i+1 if k<6 else i]-points[i-1 if k else i]
            normal = flow.cross(across).normalized()
            if normal.dot(v)<0:
                normal.negate()
            # Sink the cut edges so an open strip never ends in a flat lip.
            edge = (abs(k-3)/3)**4
            width = math.sin(math.pi*j/19)
            radial = v.normalized()
            blend = .33 if style == "surf" and guide >= 13 else .48
            normal = normal.lerp(radial,blend+.28*edge).normalized()
            inset = .027*width*edge
            if style == "surf" and guide == 22:
                inset -= .019*width*(1-edge)
            pos = v-radial*inset
            if style == "surf" and guide in (13,14,22):
                # Break up the regular arc without detaching either end.
                pos += across.normalized() * (.017*width*math.sin(j*.51+guide))
            verts.append([*pos,*normal,*flow,*rows[i][3:]])
            if j and k:
                a = start+(j-1)*7+k-1
                triangles.extend([a,a+1,a+7,a+1,a+8,a+7])


def wisp(guide, first, last, offset, wave, height):
    """Taper a narrow ridge into a parent lock at both ends and edges."""
    start = len(verts)
    for j in range(first,last+1):
        t = (j-first)/(last-first)
        taper = math.sin(math.pi*t)
        mid = offset+wave*math.sin(t*math.tau+guide)
        for k in range(5):
            u = (k-2)*.5
            col = mid+u*(.13+.67*taper)
            index = starts[guide]+j*7+int(col)
            a,b = verts[index:index+2]
            def interpolate(i):
                return Vector(a[i:i+3]).lerp(Vector(b[i:i+3]),col%1)
            n = interpolate(3).normalized()
            flow = interpolate(6).normalized()
            tangent = (Vector(b[:3])-Vector(a[:3])).normalized()
            pos = interpolate(0)+n*(height*taper*(1-u*u)*.79-.004)
            normal = (n+tangent*(u*.31*taper)).normalized()
            # Keep fibers in register at the seam, even where the ridge
            # tapers back into the main wave.
            uv_shade = interpolate(9)
            uv_shade.z *= 1+.035*taper*(1-u*u)
            verts.append([*pos,*normal,*flow,*uv_shade,a[12]])
            if j>first and k:
                p = start+(j-first-1)*5+k-1
                triangles.extend([p,p+1,p+5,p+1,p+6,p+5])


if style == "surf":
    wisp(22,2,14,2.35,.49,.022)
    wisp(22,4,17,3.92,.34,.014)
    wisp(13,3,15,3.35,.56,.023)
    wisp(14,2,13,2.35,.50,.018)
    wisp(7,2,12,3.12,.32,.016)
elif style == "crop":
    wisp(3,3,15,3.1,.27,.014)
    wisp(15,2,14,3.3,.31,.017)
elif style == "parted":
    wisp(0,3,15,3.2,.15,.012)
    wisp(3,3,14,2.9,.12,.011)
elif style in ("curtain","bob"):
    wisp(1,3,15,2.75,.22,.012)
    wisp(8,2,15,3.24,.21,.014)
else:
    wisp(12,2,14,3.35,.34,.018)
    wisp(9,3,13,2.74,.22,.014)

def wrapped_bun():
    """A gathered knot with curved grooves and a recessed central tuck."""
    axis = Vector((0,.55,-.84)).normalized()
    center = axis*.635
    right = Vector((1,0,0))
    up = axis.cross(right)
    segments, rings = 40, 13
    start = len(verts)
    def sample(t, a):
        angle = a + 1.3*t + .13*math.sin(2*a+t)
        radial = right*math.cos(angle)+up*math.sin(angle)
        fold = math.cos(7*a+.45*math.sin(3*a))
        radius = math.sin(t)*(.308+.018*fold+.012*math.sin(3*a+t))
        along = .249*math.cos(t)-.071*math.exp(-12*t*t)
        return center+axis*along+radial*radius
    for j in range(rings+1):
        t = math.pi*j/rings
        for i in range(segments+1):
            a = math.tau*i/segments
            p = sample(t,a)
            flow = (sample(t+.01,a)-sample(t-.01,a)).normalized()
            across = sample(t,a+.026)-sample(t,a-.026)
            n = flow.cross(across).normalized() if 0<j<rings else axis*math.cos(t)
            shade = .94+.046*math.cos(7*a+.45*math.sin(3*a))*math.sin(t)
            verts.append([*p,*n,*flow,2*i/segments-1,j/rings,shade,.36])
            if i and j:
                k = start+j*(segments+1)+i
                if j>1:
                    triangles.extend([k-segments-2,k-segments-1,k-1])
                if j<rings:
                    triangles.extend([k-1,k-segments-1,k])


if style == "bob":
    wrapped_bun()
(cache / "crown-output.json").write_text(json.dumps([verts,triangles],allow_nan=False))
