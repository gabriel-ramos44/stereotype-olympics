"""Bake all portrait textile maps. Follow with bake_kurta.gd and bake_tailoring.gd."""
from pathlib import Path
import bpy
import numpy as np

root = Path(__file__).resolve().parents[1]
image = bpy.data.images.load(str(root / "assets/characters/outfits/saffron_kurta/clothing.png"))
image.colorspace_settings.name = "Non-Color"
size = 2048
image.scale(size, size)
pixels = np.empty(size*size*4, dtype=np.float32)
image.pixels.foreach_get(pixels)
r,g,b,a = pixels.reshape(size,size,4)[::-1].transpose(2,0,1)
v,u = np.ogrid[:size,:size]
v,u = v.astype('f')/size,u.astype('f')/size


def smooth(x):
    x = np.clip(x,0,1)
    return x*x*(3-2*x)


def blur(x, steps):
    for k in steps:
        for axis in (0,1):
            x = (2*x + np.roll(x,k,axis) + np.roll(x,-k,axis))*.25
    return x


# Height in output texels. Recess the base beneath raised gold thread.
thread = smooth((g-.49)*4)*smooth((r-.63)*5)*smooth((g-b-.06)*5)
thread = blur(thread,[1])
stitch = thread*1.55 + blur(thread,[2,3])*.9
side = abs(u-.313)
sleeve = smooth((side-.15)*45)
trouser = smooth((u-.598)*80)*smooth((v-.74)*80)
waist = np.exp(-((v-.90)/.065)**2)*smooth((side-.018)*16)
elbow = np.exp(-((side-.228)/.044)**2)
# Curved folds change direction at the elbow, waist and gathered trouser legs.
s = side + .018*np.sin(v*23) + .007*np.sin(v*47)
t = v + .72*side + .012*np.sin(39*side)
leg = u + .036*np.sin(25*v + u*12)
folds = sleeve*elbow*(1.85*np.sin(297*s)+0.75*np.cos(465*s))
folds += waist*(1.75*np.sin(224*t)+0.85*np.sin(364*t))
folds = folds*(1-trouser) + trouser*(1.35*np.sin(157*leg)+0.68*np.cos(247*leg+v*24))
height = folds + stitch
for y in (.859,.887,.913):
    radius = ((u-.3135)/.0067)**2 + ((v-y)/.0067)**2
    height += 3.6*smooth(1-radius)
    thread = np.maximum(thread,smooth(2-2*radius))

def pack(name, height, roughness):
    dy,dx = np.gradient(height, .5)
    norm = np.sqrt(1+dx*dx+dy*dy)
    cavity = np.maximum(blur(height,[2,4,6,8])-height,0)
    ao = np.clip(1-.17*cavity,.55,1)
    packed = np.stack([.5-.5*dx/norm,.5+.5*dy/norm,ao,roughness],axis=-1)
    packed = packed.reshape(1024,2,1024,2,4).mean(axis=(1,3))
    np.rint(np.clip(packed,0,1)*255).astype('uint8').tofile(root/'.godot'/f'{name}.rgba')


pack('kurta',height,.62+.12*trouser-.39*thread)
del pixels, height, thread, stitch, r, g, b, a


def ridge(delta, width):
    return np.exp(-(delta/width)**2)


# Smooth cloth pulled toward the jacket closure, soft gathers above the shorts.
# Coordinates refer to the original 1254px garment artwork.
x,y = u*1254,v*1254
arm = smooth((side-.14)*60)*(1-trouser)
# Outback canvas. Match the double pockets and placket to the original UVs.
d = abs(x-375)
panel = smooth((y-900)/12)*smooth((1240-y)/12)*smooth((148-d)/10)
pocket = smooth((49-abs(d-79))/6)*smooth((y-1000)/7)*smooth((1108-y)/7)
flap = y-1048+.24*abs(d-79)
h = .9*arm*elbow*np.sin(258*s)+trouser*(1.25*np.sin(151*leg)+.62*np.sin(278*leg+16*v))
h += panel*(.8*np.sin(177*t)*waist+1.1*ridge(d-12,3))
h += pocket*(1.3+1.7*ridge(flap,4)-.6*ridge(flap-5,3)+.8*ridge(abs(d-79)-13,3))
buttons = pocket*ridge(d-79,5)*ridge(y-1034,5)
for row in (960,1010,1061,1112,1163,1213):
    buttons += ridge(d,5)*ridge(y-row,5)
pack('bush',h+3*buttons,.74+.06*trouser-.4*buttons)
for beach in (False,True):
    cx = 375 if beach else 376
    d = abs(x-cx)
    panel = smooth((y-894)/22)*smooth((1230-y)/20)*smooth((151-d)/33)
    h = 1.15*arm*elbow*(np.sin(281*s)+.5*np.sin(437*s+.6))
    h += trouser*(1.6*np.sin(151*leg)+.78*np.sin(283*leg+17*v))
    h += trouser*ridge(v-.848+.013*np.sin(33*u),.009)*1.7
    if beach:
        h += panel*(1.8*ridge(d,9)+1.7*ridge(y-1196+.14*d,7))
        pocket = smooth((x-415)/3)*smooth((478-x)/3)*smooth((y-1005)/3)
        h += 1.8*pocket*smooth((1079-.45*abs(x-446)-y)/3)
        h += 1.1*ridge(y-1010,1.8)*pocket
        heights = [961,1009,1062,1114,1164,1213]
    else:
        h += 2.3*panel*ridge(d-(1110-y)*.37,8)
        heights = [1150]
    for j in range(3):
        line = y-(1167-j*24)+(d*(.32+j*.18)) + 5*np.sin(x*.045+j)
        h += panel*(2.45*ridge(line,8)-.95*ridge(line-9,5))*smooth(d/74)
    gloss = np.zeros_like(h)
    for cy in heights:
        radius = ((x-cx)**2+(y-cy)**2)/(6 if beach else 15)**2
        h += 3.4*smooth(1-radius)
        gloss = np.maximum(gloss,smooth(2-radius*2))
    if not beach:
        tie = smooth((22-d)/6)*smooth((1108-y)/40)*smooth((y-900)/8)
        gloss = np.maximum(gloss,tie*.72)
        h += tie*3.2
    pack('beach' if beach else 'suit',h,.75+.04*trouser-.44*gloss)

# Commuter atlases share the sleeve and trouser layout.
for style, buttons in [('shirt',[959,1009,1061,1112,1163,1212]),('blouse',[972,1003,1034]),
                       ('white',[1074,1121,1168])]:
    d = abs(x-(393 if style == 'white' else 375))
    h = arm*elbow*(np.sin(281*s)+.5*np.sin(437*s+.6))
    h += trouser*(1.6*np.sin(151*leg)+.78*np.sin(283*leg+17*v))
    if style == 'white':
        h += panel*ridge(d,8)*smooth((y-1025)/18)
    else:
        h += panel*ridge(d,8)*(1.6 if style == 'shirt' else smooth((1020-y)/15))
    for j in range(3):
        line = y-1170+j*24+d*(.28+j*.12)+5*np.sin(x*.045+j)
        h += panel*1.8*ridge(line,8)*smooth(d/74)
    gloss = np.zeros_like(h)
    for cy in buttons:
        radius = 5 if style == 'shirt' else 7
        button = smooth(1-(d*d+(y-cy)**2)/(radius*radius))
        h += 3*button
        gloss = np.maximum(gloss,button)
    pack(style,h,.74+.06*trouser-.36*gloss)
