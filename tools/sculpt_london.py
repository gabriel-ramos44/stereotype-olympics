"""Run Blender -b --factory-startup --python tools/sculpt_london.py then bake_london.gd."""
import json
from math import pi, sin, cos
from pathlib import Path
import bmesh
from mathutils import Matrix, Vector

# Author in the game's Y-up basis. Each prop becomes one indexed surface.
models = {}
red, scarlet, wine = 'c6202c', 'eb3738', '761728'
iron, black, brass = '243442', '121825', 'd49a46'
warm, gold, glass = 'ffcf78', 'ffa742', '35486a'
turn = Matrix.Identity(3)


def emit(mesh, tint, light=0, bevel=0, segments=2):
    if bevel:
        bmesh.ops.bevel(mesh, geom=list(mesh.edges), offset=bevel,
                        segments=segments, affect='EDGES', clamp_overlap=True)
    mesh.normal_update()
    mesh.verts.index_update()
    base = len(vertices)
    lo = min(v.co.y for v in mesh.verts)
    span = max(v.co.y for v in mesh.verts)-lo
    for v in mesh.verts:
        # Weight by area to keep broad body panels flat next to rounded edges.
        n = sum((f.normal * f.calc_area() for f in v.link_faces), Vector()).normalized()
        vertices.append([*turn @ v.co, *turn @ n, tint, light, (v.co.y-lo)/span])
    bmesh.ops.triangulate(mesh, faces=list(mesh.faces))
    for f in mesh.faces:
        indices.extend(base+v.index for v in reversed(list(f.verts)))
    mesh.free()


def box(p, size, color, bevel=0, light=0, segments=2):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1)
    for v in bm.verts:
        v.co = Vector(p)+Vector(size)*v.co
    emit(bm, color, light, bevel, segments)


def panel(p, w, h, r, color, light=0, *, frame=False):
    """Rounded panel or open window surround with a recessed inner edge."""
    bm = bmesh.new()
    rings = []
    profile = ((0,0),(.012,.062),(.045,.062),(.068,.017)) if frame else ((0,0),(.022,.02))
    for offset, depth in profile:
        row = []
        for i in range(4):
            cx = (w*.5-r)*(1 if i in (0,3) else -1)
            cy = (h*.5-r)*(1 if i<2 else -1)
            for j in range(4):
                a = (i+j/3)*pi/2
                row.append(bm.verts.new(Vector(p)+Vector((cx+(r-offset)*cos(a),
                                                          cy+(r-offset)*sin(a),depth))))
        rings.append(row)
    for outer, inner in zip(rings,rings[1:]):
        for i in range(len(inner)):
            bm.faces.new((outer[i-1],outer[i],inner[i],inner[i-1]))
    if not frame:
        bm.faces.new(rings[-1])
    emit(bm,color,light)


def lathe(p, rings, color, count=12, wheel=False, light=0):
    bm = bmesh.new()
    rows = []
    for h, r in rings:
        row = []
        for i in range(count):
            a = (i+.5)*2*pi/count
            x, z = r*cos(a), r*sin(a)
            row.append(bm.verts.new(Vector(p)+Vector((x,-z,h) if wheel else (x,h,z))))
        rows.append(row)
    bm.faces.new(rows[0])
    for a,b in zip(rows,rows[1:]):
        for i in range(count):
            bm.faces.new((a[i-1],b[i-1],b[i],a[i]))
    bm.faces.new(rows[-1][::-1])
    emit(bm,color,light)


vertices, indices = models['lantern'] = ([],[])
lathe((0,0,0),[(0,.12),(.11,.13),(.28,.095),(.36,.062),(1.1,.05),
               (1.19,.09),(1.24,.085),(1.34,.21),(1.4,.23)],iron)
for y,r in [(.31,.104),(1.17,.102),(1.36,.22),(2.29,.085)]:
    lathe((0,y,0),[(0,r),(.037,r)],brass)
lathe((0,0,0),[(1.38,.28),(1.44,.28)],black,4)
lathe((0,0,0),[(1.43,.25),(1.99,.366)],warm,4,light=1.0)
for i in range(4):
    turn = Matrix.Rotation(i*pi/2,3,'Y')
    bm = bmesh.new()
    bmesh.ops.create_cube(bm,size=1)
    for v in bm.verts:
        d = .22+.085*v.co.y
        v.co = Vector((d+v.co.x*.042,1.71+.58*v.co.y,d+v.co.z*.042))
    emit(bm,iron)
turn = Matrix.Identity(3)
lathe((0,0,0),[(1.98,.43),(2.04,.44),(2.08,.39),(2.17,.19),(2.27,.083)],iron,4)
lathe((0,0,0),[(2.02,.445),(2.046,.445)],brass,4)
lathe((0,0,0),[(2.28,.038),(2.35,.079),(2.44,.012)],black)

vertices, indices = models['kiosk'] = ([],[])
box((0,1.37,0),(1.19,2.73,1.19),red,.056)
box((0,.09,0),(1.29,.18,1.29),wine,.035)
box((0,2.74,0),(1.34,.105,1.34),scarlet,.034)
# A low domed cast cap with curved fascia on all four sides.
bm = bmesh.new()
bmesh.ops.create_cube(bm,size=1)
bmesh.ops.subdivide_edges(bm,edges=list(bm.edges),cuts=9,use_grid_fill=True)
for v in bm.verts:
    x,y,z = v.co*2
    v.co = (.64*x,2.78+(y+1)*.5*(.34-.146*(x*x+z*z)),.64*z)
emit(bm,red)
for i in range(4):
    turn = Matrix.Rotation(i*pi/2,3,'Y')
    box((0,1.29,.594),(1.01,2.12,.048),wine,.02)
    box((0,1.31,.621),(.9,1.96,.02),gold,light=.88)
    for x in [-.15,.15]:
        box((x,1.31,.65),(.043,1.98,.05),red)
    for j in range(1,7):
        box((0,.33+j*.28,.649),(.94,.042,.046),red)
    for x in [-.536,.536]:
        box((x,1.33,.603),(.108,2.25,.104),scarlet,.022)
    box((0,2.52,.6),(1.10,.31,.048),wine,.022)
    box((0,2.52,.626),(1.02,.23,.012),'fff2cb',light=1)
    for j in range(-2,3):
        box((j*.052,2.85,.647),(.04,.09+(.048 if j%2==0 else 0),.024),brass)
    box((0,2.785,.647),(.245,.026,.028),brass)
    if i==0:
        box((-.493,1.24,.698),(.057,.34,.073),brass,.024)

turn = Matrix.Identity(3)
vertices, indices = models['omnibus'] = ([],[])
crimson, enamel, cream = 'b51726', 'd72730', 'f5d596'
# Roll the roof over the upper deck, keeping the sides straight below the eaves.
bm = bmesh.new()
rows = []
for y, inset in ((.31,.11),(.45,0),(.68,0),(3.91,0),(4.04,.006),
                 (4.19,.065),(4.32,.185),(4.42,.38),(4.51,.72),(4.55,1.04)):
    ring = []
    r = min(.33,1.22-inset)
    for i in range(4):
        cx = (4.8-inset-r)*(1 if i in (0,3) else -1)
        cz = (1.23-inset-r)*(1 if i<2 else -1)
        for j in range(7):
            angle = (i+j/6)*pi/2
            ring.append(bm.verts.new((cx+r*cos(angle),y,cz+r*sin(angle))))
    rows.append(ring)
bm.faces.new(rows[0])
for a,b in zip(rows,rows[1:]):
    for i in range(len(a)):
        bm.faces.new((a[i-1],b[i-1],b[i],a[i]))
bm.faces.new(rows[-1][::-1])
emit(bm,crimson)
box((0,.46,0),(9.42,.28,2.47),wine,.135,segments=4)

def fender(x):
    # Raised pressed-steel wheel arch, with a shadow line inside the lip.
    bm = bmesh.new()
    rows = []
    for i in range(21):
        a = pi*i/20
        rows.append([bm.verts.new((x+cos(a)*r,.535+sin(a)*r,z))
                     for r,z in ((.61,1.24),(.61,1.424),(.65,1.45),(.694,1.43),(.71,1.22))])
    for a,b in zip(rows,rows[1:]):
        for i in range(4):
            bm.faces.new((a[i],a[i+1],b[i+1],b[i]))
    emit(bm,enamel)

for side in (-1,1):
    turn = Matrix.Rotation(0 if side==1 else pi,3,'Y')
    for y,h,c in ((1.21,.04,brass),(2.10,.09,cream),(2.85,.048,brass),(4.02,.052,wine)):
        box((0,y,1.241),(8.58,h,.035),c)
    for j in range(8):
        x = (j-3.5)*1.058
        for floor,y in enumerate((1.66,3.43)):
            if not floor and j==7 and side==1:
                continue
            h = 1.055 if floor else .80
            lit = (j+2*floor)%5!=2
            panel((x,y,1.23),1.005,h,.138,black,frame=True)
            panel((x,y,1.234),.955,h-.05,.113,'ffd692' if lit else glass,.93 if lit else .18)
            box((x,y+h*.23,1.275),(.946,.034,.035),iron)
            if lit:
                box((x,y+h*.34,1.265),(.58,.037,.018),'fff3ca',light=1)
    panel((.88,2.48,1.237),5.96,.57,.135,wine)
    panel((.88,2.48,1.26),5.85,.49,.106,black)
    for x in (-3.03,2.26) if side==1 else (-2.26,3.03):
        p=(x,.545,1.21)
        lathe(p,[(-.14,.49),(.02,.58),(.14,.58),(.196,.51)],black,28,True)
        lathe(p,[(.18,.342),(.21,.34),(.226,.29)],'ab9483',24,True)
        lathe(p,[(.22,.273),(.25,.238)],wine,20,True)
        lathe(p,[(.24,.129),(.29,.088)],brass,16,True)
        fender(x)
    # Coachwork vents and polished waist trim.
    for j in range(5):
        box((-.34,.61+.076*j,1.24),(1.12,.035,.042),wine)
    if side==1:
        panel((3.682,1.188,1.254),1.06,1.85,.11,black)
        for dx in (-.245,.245):
            panel((3.682+dx,1.29,1.28),.458,1.43,.055,'69362a')
            panel((3.682+dx,1.58,1.31),.368,.737,.055,warm,.9)
        for y in (.36,.49):
            box((3.682,y,1.34),(1.042,.072,.18),cream)
        box((3.68,1.235,1.34),(.043,1.53,.04),brass)
        for j in range(6):
            box((-3.82+.075*j,2.46,1.244),(.036,.265,.04),wine)
    turn = Matrix.Rotation(side*pi/2,3,'Y')
    for x in (-.445,.445):
        for y in (1.69,3.43):
            panel((x,y,4.803),.88,1.032,.16,black)
            panel((x,y,4.83),.79,.925,.12,glass if y<2 else warm,.27 if y<2 else .86)
            box((x,y+.255,4.862),(.81,.038,.025),iron)
    panel((0,2.53,4.803),1.81,.545,.092,black)
    box((0,.45,4.856),(2.225,.16,.265),'4a4540',.075,segments=4)
    if side==-1:
        box((0,.876,4.91),(1.96,.707,.554),enamel,.195,segments=5)
        panel((0,.865,5.19),.895,.64,.117,brass)
        panel((0,.865,5.212),.823,.59,.098,black)
        for j in range(-3,4):
            box((j*.10,.86,5.243),(.023,.48,.018),'8a7760')
        for x in (-.73,.73):
            lathe((x,.884,5.152),[(0,.162),(.088,.144)],brass,18,True)
            lathe((x,.884,5.152),[(.089,.125),(.125,.092)],warm,18,True,1)
            box((x*1.58,1.88,4.786),(.495,.045,.063),iron)
            box((x*1.896,1.80,4.797),(.153,.321,.11),black,.05)
    else:
        for x in (-.86,.86):
            panel((x,.824,4.815),.145,.316,.054,scarlet,.81)

(Path(__file__).resolve().parents[1]/'.godot'/'london.json').write_text(json.dumps(models))
