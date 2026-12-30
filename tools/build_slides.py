"""Run Blender -b --factory-startup --python tools/build_slides.py, then bake_slides.gd."""
import json
import sys
from math import sin, cos, tau, copysign
from pathlib import Path

import bpy
import bmesh

root = Path(__file__).resolve().parents[1]
parts = []


def shell(name, rings, tint):
    # Cross sections in character bind space, converted to Blender Z-up.
    count = len(rings[0])
    verts = [(x, -z, y) for ring in rings for x, y, z in ring]
    faces = [tuple(range(count)), tuple(range(len(verts)-count, len(verts)))]
    for base in range(0, len(verts)-count, count):
        for i in range(count):
            a, b = base+i, base+(i+1)%count
            faces.append((a, b, b+count, a+count))
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(verts, [], faces)
    bm = bmesh.new()
    bm.from_mesh(mesh)
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    bmesh.ops.triangulate(bm, faces=list(bm.faces))
    bm.to_mesh(mesh)
    bm.free()
    mesh.update()
    parts.append(dict(label=name, color=tint, vertices=[[v.co.x,v.co.z,-v.co.y] for v in mesh.vertices],
                      indices=[i for f in mesh.polygons for i in reversed(f.vertices)]))




pairs = {}


def section(y, back, front, width, steps=24):
    # Broad toe box, inturned heel and a small toe spring.
    ring = []
    for i in range(steps):
        a = tau*i/steps
        t = .5 + .5*copysign(abs(sin(a))**.81, sin(a))
        z = back + (front-back)*t
        x = .329 + .15*z + width*copysign(abs(cos(a))**.82, cos(a))*(.89+.17*t)
        ring.append((x, y+.014*max(0, (z-.18)/.15)**2, z))
    return ring


def loft(name, profile, color):
    shell(name, [section(*row) for row in profile], color)


def pipe(name, path, radius, color):
    from mathutils import Vector
    rings = []
    for i, p in enumerate(path):
        along = (Vector(path[min(i+1,len(path)-1)])-Vector(path[max(i-1,0)])).normalized()
        u = along.cross(Vector((0,0,1))).normalized()
        v = along.cross(u)
        rings.append([Vector(p)+radius*(cos(tau*j/8)*u+sin(tau*j/8)*v) for j in range(8)])
    shell(name, rings, color)


for sport in (False, True):
    h = .064 if sport else .047
    w = .183 if sport else .173
    loft('Outsole', [(-.012,-.287,.315,w-.015),(-.005,-.30,.33,w),
                     (h-.009,-.30,.33,w),(h,-.294,.324,w-.005)],
         'ede4dd' if sport else '1b1416')
    loft('Welt', [(h-.012,-.302,.332,w+.002),(h+.003,-.302,.332,w+.002),
                  (h+.008,-.294,.322,w-.004)], 'fff9ee' if sport else '49342b')
    loft('Upper', [(h,-.29,.32,w-.01),(h+.045,-.29,.322,w-.008),
                   (h+.081,-.287,.301,w-.013),(h+.11,-.28,.25,w-.022),
                   (h+.13,-.275,.138,w-.03),(.244,-.26,.04,.134),
                   (.279,-.24,-.018,.119),(.281,-.211,-.048,.087)],
         'f7f1eb' if sport else '241f20')
    if sport:
        loft('Toe guard', [(h+.005,-.28,.326,w-.006),(h+.035,-.284,.326,w-.006),
                           (h+.046,-.282,.32,w-.008)], 'f4e9df')
        loft('Collar', [(.248,-.263,.036,.135),(.278,-.257,.015,.133),
                        (.294,-.238,-.007,.12),(.289,-.218,-.03,.097)],'f6eee4')
        # Raised eyestays follow the slope of the instep.
        for side in (-1, 1):
            pipe('Facing', [(.329+.15*z+side*x,y,z) for x,y,z in
                            ((.083,.159,.186),(.098,.181,.14),(.092,.206,.086),
                             (.085,.236,.024),(.078,.245,-.005))], .015,'e3d6cc')
        loft('Foxing', [(.018,-.302,.332,w+.001),(.026,-.302,.332,w+.001)],
             'd3c2b5')
    for i in range(3):
        z = .139-.036*i
        y = h+.13+(.018 if sport else .026)*i+.008
        slope = (-1)**i*.145 if sport else 0
        pipe('Lace', [(.329+.15*z+dx,y-2.45*dx*dx-.5*slope*dx,z+slope*dx+.004*sin(dx*40+i*3))
                      for dx in (-.102,-.077,-.04,0,.04,.077,.102)],
             .012 if sport else .008, 'fffaf0' if sport else '181415')
    pairs['trainers' if sport else 'oxfords'] = parts
    parts = []

loft('Tread', [(-.019,-.28,.304,.158),(-.012,-.292,.316,.17),
               (.013,-.292,.316,.17)],'076367')
loft('Footbed', [(.009,-.294,.318,.172),(.035,-.294,.318,.172),
                 (.041,-.284,.31,.164)],'11b9ae')
skin = 'ffb87e'
loft('Foot', [(.035,-.263,.201,.141),(.064,-.268,.21,.154),
              (.112,-.264,.18,.144),(.143,-.255,.116,.128),
              (.194,-.236,.014,.104),(.221,-.223,-.008,.094),
              (.25,-.207,-.038,.077),(.284,-.189,-.06,.065),(.31,-.18,-.075,.054)],skin)
for i, (x,z,r) in enumerate([(.279,.242,.046),(.353,.245,.032),(.401,.231,.029),
                             (.442,.208,.026),(.479,.177,.023)]):
    rings = []
    for t in (-1,-.55,0,.52,.85,.98):
        s = (1-t*t)**.5
        rings.append([(x+r*s*cos(tau*j/10),.082+r*s*sin(tau*j/10),z-.038+.079*t)
                      for j in range(10)])
    shell('Toe', rings, skin)
for side in (-1,1):
    path = [(.33,.061,.214),(.33,.143,.204),(.34,.156,.176),
            (.349+side*.04,.167,.14),(.351+side*.074,.168,.104),(.35+side*.107,.158,.073),(.342+side*.129,.135,.04),
            (.332+side*.142,.109,.015),(.33+side*.148,.078,-.005),(.33+side*.15,.028,-.018)]
    pipe('Thong',path,.021,'02aaa5')
pairs['slides'] = parts
if '--outback' in sys.argv:
    parts = []
    loft('Outsole',[(-.014,-.29,.316,.17),(-.004,-.306,.337,.185),
                    (.045,-.306,.337,.185),(.055,-.30,.33,.18)],'39261d')
    loft('Welt',[(.044,-.305,.335,.185),(.061,-.304,.334,.185),
                 (.069,-.294,.323,.177)],'be854c')
    loft('Upper',[(.056,-.295,.326,.175),(.108,-.29,.324,.173),
                  (.15,-.287,.301,.163),(.18,-.282,.25,.155),
                  (.196,-.275,.138,.148),(.275,-.27,.026,.145),
                  (.324,-.266,.016,.142),(.325,-.24,-.015,.114)],'824629')
    loft('Collar',[(.292,-.266,.026,.143),(.307,-.276,.032,.151),
                   (.343,-.271,.024,.148),(.346,-.245,-.013,.117)],'492e21')
    for i in range(4):
        z = .145-.032*i
        pipe('Lace',[(.329+.15*z+dx,.203+.021*i-2.3*dx*dx,z+(-1)**i*.13*dx)
                     for dx in (-.10,-.06,0,.06,.10)],.009,'e1b77c')
    pairs = {'bush_boots': parts}
output = 'bush_boots.json' if '--outback' in sys.argv else 'slides.json'
(root/'.godot'/output).write_text(json.dumps(pairs), encoding='utf8')
