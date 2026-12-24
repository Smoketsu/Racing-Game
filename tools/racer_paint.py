"""Paints the pictures worn by the toy racers: a skin for each cat's head and one sheet of decals for the karts.
Used by tour_models.py. Needs NumPy and Pillow.

Heads: a direction out of the head is given by its yaw (0 is the face, + is the viewer's right, pi the back)
and its pitch (+ is up), both in radians. Shapes are drawn on the head itself, so nothing is stretched.
Decals: each picture fills one square of the sheet and is drawn on a canvas that runs from 0 to 100."""
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw

OUT = Path(__file__).resolve().parents[1] / 'godot/models'
INK, WHITE, PINK, GOLD = '33233f', 'fff8ea', 'ff8fa3', 'ffc545'
SKIN = (1024, 512)  # width and height of a head's skin (px)
YAW_ZOOM, PITCH_ZOOM = .45, .3  # how much finer the skin is over the face than on average (0 is even)

def rgb(color):
    return np.array(list(bytes.fromhex(color)), float)/255

def head_uv(yaw, pitch):
    """Where a direction out of the head lies on its skin."""
    return .5+(yaw+YAW_ZOOM*np.sin(yaw))/(2*np.pi), .5-(pitch+PITCH_ZOOM*np.sin(2*pitch)/2)/np.pi

def curve(points, steps=6):
    """The points with a smooth curve run through them."""
    p = np.array(points,float)
    if len(p)<3: return p
    q = np.vstack([2*p[0]-p[1],p,2*p[-1]-p[-2]])
    t = np.arange(steps)[:,None]/steps
    out = [.5*(2*b+(c-a)*t+(2*a-5*b+4*c-d)*t*t+(3*b-a-3*c+d)*t**3) for a,b,c,d in zip(q,q[1:],q[2:],q[3:])]
    return np.vstack(out+[p[-1:]])

class Skin:
    """A head being painted. Shapes sit at (yaw, pitch); x runs right and y up from there, in radians."""
    def __init__(self, color):
        w,h = SKIN[0]*2, SKIN[1]*2  # painted at twice the size, then shrunk
        fine = np.linspace(-np.pi,np.pi,4001)
        yaw = np.interp((np.arange(w)+.5)/w, head_uv(fine,0*fine)[0], fine)
        pitch = np.interp((np.arange(h)+.5)/h, head_uv(0*fine,-fine/2)[1], -fine/2)
        a,b = np.meshgrid(yaw,pitch)
        self.out = np.stack([np.sin(a)*np.cos(b),np.sin(b),np.cos(a)*np.cos(b)],-1)
        self.image = np.ones((h,w,3))*rgb(color)

    def flat(self, yaw, pitch):
        """Every point's x and y as seen from a spot on the head."""
        a,b = yaw,pitch
        out = np.array((np.sin(a)*np.cos(b),np.sin(b),np.cos(a)*np.cos(b)))
        side = np.array((np.cos(a),0,-np.sin(a)))
        up = np.cross(out,side)
        x,y,z = self.out@side, self.out@up, self.out@out
        far = np.arctan2(np.hypot(x,y),z)/np.maximum(np.hypot(x,y),1e-6)
        return x*far, y*far

    def fill(self, inside, color, alpha=1.):
        """Lays colour over the picture. inside runs from 0 (untouched) to 1; color may differ per point."""
        a = np.clip(inside,0,1)[...,None]*alpha
        self.image = self.image*(1-a)+(rgb(color) if isinstance(color,str) else color)*a

    def oval(self, at, w, h, turn=0, soft=.008, wobble=0):
        """How far inside an oval each point is. soft is the width of its edge; wobble makes it uneven."""
        x,y = self.flat(*at)
        x,y = x*np.cos(turn)+y*np.sin(turn), y*np.cos(turn)-x*np.sin(turn)
        far = np.hypot(x/w,y/h)*(1+wobble*np.sin(3*np.arctan2(y,x)+at[0]))
        return .5+(1-far)*min(w,h)/soft

    def line(self, at, points, thick, thin=None, soft=.008):
        """How far inside a brush stroke through points each point is; it narrows from thick to thin."""
        x,y = self.flat(*at)
        points = curve(points)
        thin = thick if thin is None else thin
        best = np.full(x.shape,-9.)
        n = len(points)-1
        for i,((ax,ay),(bx,by)) in enumerate(zip(points,points[1:])):
            dx,dy = bx-ax,by-ay
            t = np.clip(((x-ax)*dx+(y-ay)*dy)/(dx*dx+dy*dy),0,1)
            size = thick+(thin-thick)*(i+t)/n
            best = np.maximum(best,(size-np.hypot(x-ax-t*dx,y-ay-t*dy))/soft)
        return best+.5

    def save(self, name):
        picture = Image.fromarray((np.clip(self.image,0,1)*255+.5).astype('uint8'))
        picture.resize(SKIN,Image.LANCZOS).save(OUT/f'{name}.png',optimize=True)

EYE = (.50,-.07)  # yaw and pitch of an eye
EYE_W, EYE_H = .235, .295  # half its width and height

## Each cat's face. lid: how far up the eye the eyelid sits (1 is wide open); tilt: how much it slopes down to
## the nose; brow: whether it has eyebrows; lashes: how many; tongue and fang: what shows under the mouth.
FACES = {
 'nardy':dict(lid=.18,tilt=0,brow=True), 'oreo':dict(tongue=True), 'patches':dict(lashes=2,tongue=True),
 'smokey':dict(lid=.12,tilt=-.05), 'miso':dict(), 'biscuit':dict(lid=.62,tilt=.42,brow=True,fang=True),
 'mochi':dict(lashes=3), 'void':dict(fang=True)}

def paint_cat(cat, fur, spot, bib, iris):
    """Paints one cat's head: coat, markings, eyes, nose, mouth and blush."""
    s = Skin(fur)
    dark = cat in ('void','oreo')
    face = FACES[cat]
    if cat=='patches':
        s.fill(s.oval((-.62,.16),.50,.52,.3,wobble=.05),spot)
        s.fill(s.oval((.66,.12),.48,.50,-.3,wobble=.05),INK)
        s.fill(s.oval((-2.45,.30),.52,.44,.4,wobble=.08),spot)
        s.fill(s.oval((2.55,-.10),.40,.36,0,wobble=.08),INK)
    if cat=='miso':
        s.fill(s.oval((0,-.22),.86,.56,0,.34),spot)
    if cat in ('nardy','smokey','biscuit'):
        for i in (-1,0,1):  # forehead, then the back of the head
            s.fill(s.line((i*.22,.62),[(0,.27),(-i*.02,-.02-.07*(i==0))],.052,.016),spot)
            s.fill(s.line((np.pi-i*.44,.30),[(0,.42),(i*.03,.1),(i*.02,-.25)],.075,.016),spot)
        for side in (-1,1):
            for j in (0,1):
                s.fill(s.line((side*1.62,-.10-j*.26),[(side*.30,.05),(0,0),(-side*.22,.0)],.055,.014),spot)
    # White muzzle and chin
    if cat not in ('miso','void'):
        s.fill(s.oval((0,-.92),.62,.42),bib)
        for side in (-1,1):
            s.fill(s.oval((side*.13,-.42),.215,.175),bib)
    if cat=='oreo':
        s.fill(s.line((0,0),[(0,.62),(0,.1),(0,-.35)],.045,.20),bib)
    for side in (-1,1):
        s.fill(s.oval((side*.93,-.42),.17,.115,0,.10),PINK,.62 if not dark else .5)
        for j in (0,1,2):  # whiskers
            s.fill(s.line((side*.98,-.26-j*.12),[(-side*.10,0),(side*.22,.05-j*.05)],.0075,.003),
                   'b8a9d9' if dark else INK,.55)
        at = (side*EYE[0],EYE[1])
        x,y = s.flat(*at)
        toward = -side*x  # grows toward the nose
        s.fill(s.oval(at,EYE_W+.024,EYE_H+.024),INK if not dark else '120c1c')
        # Iris: deep at the top, glowing at the bottom
        t = np.clip(.5-y/EYE_H*.62,0,1)[...,None]
        s.fill(s.oval(at,EYE_W,EYE_H),rgb(iris)*(.42+.58*t)+(1-rgb(iris))*np.clip(t-.6,0,1)*.9)
        s.fill(s.oval((at[0],at[1]+.02),EYE_W*.60,EYE_H*.66),'1d1226')
        lid,tilt = face.get('lid',1),face.get('tilt',0)
        s.fill(s.oval((at[0]-.075,at[1]+.105),.083,.090),'ffffff')
        s.fill(s.oval((at[0]+.085,at[1]-.125),.040,.043),'ffffff')
        if lid<1:
            edge = y-(EYE_H*lid-tilt*toward-.9*x*x)  # above the edge of the eyelid, which droops at both ends
            around = s.oval(at,EYE_W+.045,EYE_H+.045)
            here = {'patches':INK}.get(cat,fur)
            s.fill(np.minimum(around,.5+edge/.008),here)
            rim = [(p,EYE_H*lid+tilt*side*p-.9*p*p) for p in np.linspace(-EYE_W*1.12,EYE_W*1.12,7)]
            s.fill(s.line(at,rim,.023),INK)
        else:
            top = [(EYE_W*1.07*np.sin(a),EYE_H*1.05*np.cos(a)) for a in np.linspace(-1.15,1.15,9)]
            s.fill(s.line(at,top,.026),INK if not dark else '120c1c')
        for j in range(face.get('lashes',0)):
            a = 1.0+j*.30
            p = np.array((side*EYE_W*np.sin(a),EYE_H*np.cos(a)))
            s.fill(s.line(at,[p*1.02,p*1.22+(side*.035,.035)],.020,.006),INK)
        if face.get('brow'):
            s.fill(s.line((at[0],at[1]+.42),[(-side*.12,-tilt*.17),(side*.10,tilt*.12)],.030,.020),spot)
    # Mouth, nose
    ink = 'cbbcf0' if cat=='void' else ('f3dcc8' if cat=='miso' else '4a2b3f')
    mouth = (0,-.40)
    if face.get('tongue'):
        s.fill(np.minimum(s.oval((0,-.475),.062,.072),.5+(-.035-s.flat(*mouth)[1])/.008),'ff7d92')
    if face.get('fang'):
        s.fill(s.line(mouth,[(.085,-.052),(.080,-.105)],.022,.004),'ffffff')
    for side in (-1,1):
        s.fill(s.line(mouth,[(0,.04),(0,0),(side*.03,-.038),(side*.075,-.055),(side*.12,-.042),(side*.145,-.005)],.0125),ink)
    nose = 'e0607c' if cat!='void' else PINK
    s.fill(s.line((0,-.345),[(-.030,.012),(.030,.012),(0,-.016),(-.030,.012)],.026),nose)
    s.fill(s.oval((-.014,-.330),.018,.009),'ffffff',.8)
    s.save('skin-'+cat)

# ---- Kart decals ----

CELL, SIDE = 256, 4  # size of one decal (px), and how many fit across the sheet
DECALS = ['paw','fish','label','face','holes','slats','sand','scratch','sock','hub','tread','bubbles','slots','heart','paws','drip']

def decal_uv(name, x, y):
    """Where a point of a decal lies on the sheet; x and y run from 0 to 1, y up."""
    i,edge = DECALS.index(name),.02
    x,y = edge+(1-2*edge)*x, edge+(1-2*edge)*(1-y)
    return (i%SIDE+x)/SIDE, (i//SIDE+y)/SIDE

def paint_decals():
    """Paints the sheet. Colours are stored already multiplied by their opacity, which toy.gdshader expects."""
    zoom = 8  # drawn this many times larger, then shrunk
    sheet = Image.new('RGBa',(CELL*SIDE,CELL*SIDE))
    for i,name in enumerate(DECALS):
        art = Image.new('RGBA',(CELL*zoom,)*2,(0,0,0,0))
        d = ImageDraw.Draw(art)
        k = CELL*zoom/100
        def oval(x,y,w,h,color): d.ellipse([(x-w)*k,(y-h)*k,(x+w)*k,(y+h)*k],fill='#'+color)
        def slab(x,y,w,h,r,color): d.rounded_rectangle([(x-w)*k,(y-h)*k,(x+w)*k,(y+h)*k],r*k,fill='#'+color)
        def line(points,w,color):
            points = curve(points)
            d.line([(x*k,y*k) for x,y in points],fill='#'+color,width=int(w*k),joint='curve')
            for x,y in (points[0],points[-1]): oval(x,y,w/2,w/2,color)
        def paw(x,y,s,color):
            oval(x,y+11*s,17*s,13*s,color)
            for a,b in ((-20,-5),(-7.5,-15),(7.5,-15),(20,-5)): oval(x+a*s,y+b*s,6*s,7.5*s,color)
        def heart(x,y,s,color):
            for a in (-1,1): oval(x+a*5*s,y-3*s,6*s,6*s,color)
            d.polygon([((x+a*s)*k,(y+b*s)*k) for a,b in ((-10.4,-.4),(10.4,-.4),(0,11.5))],fill='#'+color)
        if name=='paw': paw(50,51,1.75,'8a4b32')
        if name=='paws':
            for x,y in ((24,64),(50,36),(76,64)): paw(x,y,.82,WHITE)
        if name=='heart': heart(50,48,3.4,'ff6f8f'); oval(34,34,5,4,'ffc9d5')
        if name=='fish':
            d.polygon([(a*k,b*k) for a,b in ((66,50),(92,28),(88,50),(92,72))],fill='#'+GOLD)
            oval(90,33,5,6,GOLD); oval(90,67,5,6,GOLD)
            oval(44,50,34,24,WHITE); oval(27,45,5.5,7,INK); oval(25.4,42.5,1.9,2.2,WHITE)
            line([(18,57),(23,60),(28,58)],2,INK); oval(33,57,4.5,3,PINK)
            for x in (46,56): line([(x,39),(x+5,50),(x,61)],2.4,'e3cfb8')
        if name=='face':
            for a in (-1,1):
                oval(50+a*22,46,8,10.5,INK); oval(47+a*22,42,3,3.6,'ffffff'); oval(53+a*22,51,1.6,1.8,'ffffff')
                oval(50+a*36,62,7,4.4,'ffa3b5')
            line([(42,59),(45,63),(50,64.5),(55,63),(58,59)],3,INK)
        if name=='holes':
            for x in range(5): slab(12+x*19,50,5.6,28,5.6,'c43a76')
        if name=='slats':
            for y in range(6): slab(50,8.3+y*16.7,50,3.4,3.4,'f0a94e')
        if name=='label':
            slab(50,50,46,33,5,WHITE); slab(50,26,46,9,5,'ff6b6b'); slab(50,31,46,4,0,'ff6b6b')
            for x,w in ((14,2),(19,1),(23,2.6),(30,1),(34,2),(40,1),(44,2.4),(50,1)): slab(x+2,60,w,14,0,INK)
            heart(77,58,1.2,'ff6b6b')
        if name=='sand':
            rng = np.random.default_rng(4)  # always the same speckles
            for x,y in rng.uniform(4,96,(70,2)): oval(x,y,*(rng.uniform(1.2,2.6)*np.array((1.2,1))),('fff0c4','c89560')[int(x)%2])
        if name=='scratch':
            for x in (28,46,64): line([(x+10,18),(x+4,46),(x-4,82)],4.4,'7d4326')
        if name=='sock':
            slab(46,34,13,34,4,'fff8ea'); slab(56,74,24,13,13,'ff5a6e'); oval(46,66,13,13,'fff8ea')
            for y in (8,26,44): slab(46,y,13,4.6,0,'ff5a6e')
        if name=='hub':
            oval(50,50,49,49,'f3e8d4'); oval(50,50,43,43,'2f2b42'); oval(50,50,37,37,'fff4dc'); paw(50,49,1.15,'ffb52e')
        if name=='tread': paw(50,50,1.75,'4b4766')
        if name=='bubbles':
            for x,y,r in ((26,62,17),(54,40,22),(80,66,13),(76,22,8)):
                oval(x,y,r,r,'8ed4ff'); oval(x,y,r*.86,r*.86,'d8f2ff'); oval(x-r*.35,y-r*.35,r*.22,r*.22,'ffffff')
        if name=='slots':
            for x in (24,50,76): slab(x,50,6.5,32,6.5,'b8751a')
        if name=='drip':
            slab(50,30,34,20,18,'aebfd4')
            for x in (32,50,68): slab(x,30,4.5,12,4.5,INK)
        sheet.paste(art.convert('RGBa').resize((CELL,CELL),Image.BOX),(i%SIDE*CELL,i//SIDE*CELL))
    Image.frombytes('RGBA',sheet.size,sheet.tobytes()).save(OUT/'decals.png',optimize=True)
