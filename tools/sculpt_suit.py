"""Shape the fitted suit in Blender's mathutils, keeping UV seams and trim together."""
import json
from math import exp, sin
from pathlib import Path
from mathutils import Matrix, Vector

cache = Path(__file__).resolve().parents[1] / ".godot"


def ramp(a, b, x):
    t = min(1, max(0, (x-a)/(b-a)))
    return t*t*(3-2*t)


def bell(x, center, width):
    return exp(-((x-center)/width)**2)


def tailor(p):
    x, y, z = abs(p.x), p.y, p.z
    side = 1 if p.x >= 0 else -1
    if y < 1.33:
        # Follow the shin's changing axis, easing out the pinch below the knee.
        shin = ramp(.37,.56,y)*ramp(1.33,1.09,y)
        axis = Vector((x-.29, z+.135*ramp(.97,.51,y))).normalized()
        knee = bell(y,.81,.16)
        fold = sin(33*y+6*z+side*.8)*knee
        room = (.026+.012*knee+.008*fold)*shin*ramp(.01,.15,x)
        return p + Vector((side*axis.x,0,axis.y))*room

    # Shoulder pad, elbow compression and a short stack over the cuff.
    arm = ramp(.34,.60,x)*ramp(1.95,2.17,y)*ramp(1.32,1.19,x)
    shoulder = bell(x,.48,.20)*ramp(2.08,2.4,y)*ramp(.21,.38,x)
    axis = Vector((y-2.36+.065*x,z-.036)).normalized()
    creases = sin(39*x+7*z+side*.5)*bell(x,.84,.17)
    sleeve = arm*(.047+.016*creases+.023*bell(x,1.14,.085)
                  +.009*bell(x,.62,.17))
    torso = ramp(1.33,1.61,y)*ramp(2.57,2.35,y)*(1-arm)
    skirt = bell(y,1.53,.19)
    chest = bell(y,2.16,.24)
    ease = torso*(.124+.068*skirt+.057*chest)
    return p + Vector((p.x*ease+side*.024*shoulder,
                       .034*shoulder+axis.x*sleeve,
                       z*ease+axis.y*sleeve+.065*z*shoulder))


rows = json.loads((cache/"suit-input.json").read_text())
for row in rows:
    p = Vector(row[1:4])
    # Local deformation gradient transports the smooth normals without welding
    # the independent panels, cuffs or vertices on atlas boundaries.
    basis = Matrix([(tailor(p+d)-tailor(p-d))/.002 for d in
                    (Vector((.001,0,0)),Vector((0,.001,0)),Vector((0,0,.001)))]).transposed()
    n = (basis.inverted().transposed() @ Vector(row[4:7])).normalized()
    t = basis @ Vector(row[7:10])
    row[1:] = [*tailor(p), *n, *(t-n*t.dot(n)).normalized()]
(cache/"suit-output.json").write_text(json.dumps(rows,allow_nan=False))
