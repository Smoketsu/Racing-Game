"""Build the Godot toy racers. Run with Python 3 and NumPy. Y up, +Z forward."""
import json
import struct
from pathlib import Path
import numpy as np

OUT = Path(__file__).resolve().parents[1] / 'godot/models'
INK, WHITE, PINK, GOLD, STEEL = '241d35', 'fff4da', 'ff8892', 'ffbd32', '7894aa'
parts = {}
def part(name, pivot=(0, 0, 0)):
    global current
    current = parts.setdefault(name, [pivot, [], [], []])

def mesh(vertices, triangles, color):
    pivot, points, indices, colors = current
    points.extend(np.asarray(vertices) - pivot)
    indices.extend(np.array(triangles) + len(colors))
    rgb = np.array(list(bytes.fromhex(color))) / 255
    colors.extend([np.where(rgb < .04045, rgb / 12.92, ((rgb + .055) / 1.055)**2.4)] * len(vertices))

def save(name):
    binary = bytearray()
    doc = dict(asset=dict(version="2.0"), scene=0, scenes=[dict(nodes=list(range(len(parts))))],
               meshes=[], nodes=[], bufferViews=[], accessors=[], materials=[
               dict(pbrMetallicRoughness=dict(metallicFactor=0, roughnessFactor=.72))])
    def buffer(data, kind, dtype='<f4', code=5126):
        a = np.asarray(data, dtype=dtype)
        i = len(doc['accessors'])
        doc['bufferViews'].append(dict(buffer=0, byteOffset=len(binary), byteLength=a.nbytes))
        doc['accessors'].append(dict(bufferView=i, componentType=code, count=len(a), type=kind,
            min=a.min(axis=0).reshape(-1).tolist(), max=a.max(axis=0).reshape(-1).tolist()))
        binary.extend(a.tobytes())
        binary.extend(bytes(-len(binary) % 4))
        return i
    for i, (key, (offset, vertices, indices, colors)) in enumerate(parts.items()):
        p, f = np.array(vertices), np.array(indices)
        a,b,c = p[f].transpose(1,0,2)
        face = np.cross(b-a,c-a)
        normals = np.zeros_like(p)
        for j in range(3):
            np.add.at(normals, f[:,j], face / np.maximum(np.linalg.norm(face,axis=1,keepdims=True),1e-10))
        normals /= np.maximum(np.linalg.norm(normals,axis=1,keepdims=True),1e-10)
        attributes=dict(POSITION=buffer(p,'VEC3'), NORMAL=buffer(normals,'VEC3'), COLOR_0=buffer(colors,'VEC3'))
        if key == 'Tail':
            attributes['TEXCOORD_0'] = buffer(tail_uv, 'VEC2')
        primitive=dict(attributes=attributes, indices=buffer(f.flatten(),'SCALAR','<u2',5123),material=0)
        doc['meshes'].append(dict(name=key, primitives=[primitive]))
        doc['nodes'].append(dict(name=key, mesh=i, translation=offset))
    doc['buffers']=[dict(byteLength=len(binary))]
    header=json.dumps(doc,separators=(',',':')).encode()
    header+=b' '*(-len(header)%4)
    (OUT/(name+'.glb')).write_bytes(struct.pack('<4sIII4s',b'glTF',2,28+len(header)+len(binary),len(header),b'JSON')
        +header+struct.pack('<I4s',len(binary),b'BIN\0')+binary)
    parts.clear()

def rotation(angles):
    x,y,z=np.radians(angles)
    a,b,c=np.cos([x,y,z])
    u,v,w=np.sin([x,y,z])
    return np.array([[c,-w,0],[w,c,0],[0,0,1]]) @ np.array([[b,0,v],[0,1,0],[-v,0,b]]) @ np.array([[1,0,0],[0,a,-u],[0,u,a]])

def loft(pos, rows, color, n=16, rot=(0,0,0), power=1):
    # Rings run from the underside to the crown. Optional horizontal offsets bend the spine.
    angle = (np.arange(n)+(.5 if n == 4 else 0))*2*np.pi/n  # a four-sided bar has its corners on the diagonals
    circle = np.array([np.cos(angle),np.sin(angle)]).T
    circle = np.sign(circle)*np.abs(circle)**power
    verts, faces = [], []
    for i,(y,rx,rz,*shift) in enumerate(rows):
        dx,dz = shift or (0,0)
        for j,(x,z) in enumerate(circle):
            verts.append([x*rx+dx,y,z*rz+dz])
            a,b = i*n+j, i*n+(j+1)%n
            if i: faces.extend([(a-n,a,b),(b,b-n,a-n)])
    k=(len(rows)-1)*n
    for j in range(1,n-1):
        faces.extend([(0,j,j+1),(k,k+j+1,k+j)])
    mesh(np.array(verts) @ rotation(rot).T+pos,faces,color)

def ball(pos,r,color,rot=(0,0,0),n=12):
    x,y,z=r
    loft(pos,[(y*np.sin(t),x*np.cos(t),z*np.cos(t)) for t in np.linspace(-1.54,1.54,n//2+1)],color,n,rot)

def box(pos,d,color,rot=(0,0,0),bevel=.06,n=12):
    x,y,z=np.array(d)/2
    b=min(bevel,x*.45,y*.45,z*.45)
    loft(pos,[(-y,x-b,z-b),(-y+b,x,z),(y-b,x,z),(y,x-b,z-b)],color,n,rot,.22)

def disk(pos,r,h,color,rot=(0,0,0),n=16):
    a=h/2
    loft(pos,[(-a,r*.92,r*.92),(-a*.78,r,r),(a*.78,r,r),(a,r*.92,r*.92)],color,n,rot)

def tube(points, radius, color, n=8, closed=False, up=(0,1,0), flat=1):
    """A round bar along a line of points. closed joins its ends; flat squashes it along `up` into a band."""
    p=np.array(points,float)
    count=len(p)
    ahead=np.roll(p,-1,0)-np.roll(p,1,0)
    if not closed:
        ahead[0],ahead[-1]=p[1]-p[0],p[-1]-p[-2]
    verts,faces=[],[]
    for i in range(count):
        t=ahead[i]/np.linalg.norm(ahead[i])
        u=np.array(up[i] if np.ndim(up)==2 else up,float)  # one direction for the whole bar, or one per point
        u-=t*np.dot(t,u)
        u/=np.linalg.norm(u)
        across=np.cross(t,u)
        for j in range(n):
            a=j*2*np.pi/n
            verts.append(p[i]+radius*(np.cos(a)*u*flat+np.sin(a)*across))
        if i or closed:
            h=(i-1)%count
            for j in range(n):
                k=(j+1)%n
                faces.extend([(h*n+j,h*n+k,i*n+j),(i*n+j,h*n+k,i*n+k)])
    if not closed:
        k=(count-1)*n
        for j in range(1,n-1):
            faces.extend([(0,j+1,j),(k,k+j,k+j+1)])
    mesh(verts,faces,color)

def ring(pos, r, thick, color, rot=(0,0,0), n=20, m=6):
    """A hoop of radius r lying flat (before rot), made from a bar of the given thickness."""
    a=np.arange(n)*2*np.pi/n
    turn=rotation(rot)
    tube(np.array([r*np.sin(a),0*a,r*np.cos(a)]).T @ turn.T+pos,thick,color,m,True,turn[:,1])

HEAD, SKULL = np.array((0,1.31,0)), np.array((.895,.742,.727))  # middle and half-sizes of the cats' heads

def on_head(x,y,z,lift=1.):
    """The point of the head's surface in the direction x, y, z; lift 1.1 is a tenth further out."""
    d=np.array((x,y,z),float)
    return HEAD+SKULL*d/np.linalg.norm(d)*lift

def mark(yaw, pitch, w, h, color, roll=0, point=0, wobble=0, lift=1.024, n=18):
    """Paints a smooth patch flush with the head. yaw 0 is the face and 180 the back (degrees); w and h are
    half its width and height, as shares of the head. point 1 narrows its lower end; wobble makes it uneven."""
    a,b,c=np.radians([yaw,pitch,roll])
    out=np.array((np.sin(a)*np.cos(b),np.sin(b),np.cos(a)*np.cos(b)))
    side=np.array((np.cos(a),0,-np.sin(a)))
    up=np.cross(out,side)
    side,up=side*np.cos(c)+up*np.sin(c),up*np.cos(c)-side*np.sin(c)
    verts,faces=[on_head(*out,lift)],[]
    for k in range(1,4):
        for j in range(n):
            t=j*2*np.pi/n
            size=k/3*(1+wobble*np.sin(3*t+yaw))
            x=np.cos(t)*w*size*(1+point*(np.sin(t)*size-1)/2)
            verts.append(on_head(*(out+side*x+up*np.sin(t)*h*size),lift-(.018 if k==3 else 0)))
            p,q=1+(k-1)*n+j,1+(k-1)*n+(j+1)%n
            faces.extend([(0,p,q)] if k==1 else [(p-n,p,q),(q,q-n,p-n)])
    mesh(verts,faces,color)

def tuft(pos, size, color, rot):
    """A soft pointed lock of fur."""
    loft(pos,[(0,.12*size,.075*size),(.1*size,.115*size,.07*size),(.24*size,.06*size,.045*size),(.33*size,.012,.012)],color,8,rot)

def paw(x,y,z,s,color,side=1):
    ball((x,y,z),(.15*s,.115*s,.033*s),color,n=16)
    for i in [-1,0,1]:
        ball((x+i*.131*s,y+.18*s-.04*abs(i),z+side*.005),(.059*s,.075*s,.033*s),color,n=8)

# Coat, darker patches, bib, iris, team scarf
cats = {
 'nardy':('f79328','b44719',WHITE,'ffb41e','ee3547'),
 'oreo':('302b40','181625',WHITE,'6be6c5','ffb517'),
 'patches':('fff1d6','e67a27',WHITE,'89be45','13ae98'),
 'smokey':('9099b3','48506a','d9deeb','fac433','4765ed'),
 'miso':('f9deb0','69423c','fff0d6','57d8fc','ec586b'),
 'biscuit':('ca7644','873e2c','ffe3ae','9cde51','19bec9'),
 'mochi':('fff8f0','e9c0cb','fff6ed','6aa3ff','e54391'),
 'void':('302a4b','1d1932','453d63','cdf436','ac58ff')}
def plume(cat, fur, spot, bib):
    """A single swept, closed mesh. UV.x weights the swish from hip to tip."""
    root = (0, .32, -.29)
    part('Tail', root)
    n = 14
    side = -1 if cat in ('miso', 'patches', 'smokey', 'mochi') else 1
    width = 1.14 if cat in ('biscuit','mochi') else .94 if cat in ('miso','void') else 1.
    curl = .12 if cat in ('oreo','miso','biscuit') else 0
    # Two cubic spans with matching derivatives, carried out behind the scarf.
    knots = np.array([root, (.14,.31,-.67), (.58,.32,-.84), (.84,.54,-.88),
                      (1.10,.76,-.92), (1.22,1.10+curl,-.89), (1.06-curl,1.22,-.84)])
    knots[:,0] *= side
    points, tangents, radii, weights = [], [], [], []
    for i in range(33):
        t = i / 32
        u = min(t*2, 1) if i <= 16 else t*2-1
        v = 1-u
        a,b,c,d = knots[:4] if i <= 16 else knots[3:]
        points.append(v**3*a + 3*v*v*u*b + 3*v*u*u*c + u**3*d)
        tangent = v*v*(b-a)+2*v*u*(c-b)+u*u*(d-c)
        tangents.append(tangent/np.linalg.norm(tangent))
        radii.append(width*(.128 + .034*np.sin(np.pi*t)**2 - .023*t))
        weights.append(t)
    tip, axis, radius = points[-1], tangents[-1], radii[-1]
    for angle in np.radians([22,44,66,82]):
        points.append(tip + radius*np.sin(angle)*axis)
        tangents.append(axis)
        radii.append(radius*np.cos(angle))
        weights.append(1.)
    verts, faces, uv, paint = [], [], [], []
    up = np.array([0.,1.,0.])
    for i,(pos,tangent,r,t) in enumerate(zip(points,tangents,radii,weights)):
        # Transport the frame so the stripe boundaries flow around the curve.
        up -= tangent*np.dot(tangent,up)
        up /= np.linalg.norm(up)
        across = np.cross(tangent,up)
        col = fur
        if cat in ('nardy','smokey','biscuit') and (11 <= i <= 13 or 21 <= i <= 23):
            col = spot
        if cat == 'patches':
            col = INK if i < 14 else spot
        if cat == 'miso' and i >= 15:
            col = spot
        if i >= 28 and cat not in ('void','miso'):
            col = bib if cat != 'mochi' else spot
        for j in range(n):
            angle = j*2*np.pi/n
            verts.append(pos + r*(np.cos(angle)*up + np.sin(angle)*across))
            uv.append((t,0))
            paint.append(list(bytes.fromhex(col)))
            a,b = i*n+j, i*n+(j+1)%n
            if i:
                faces.extend([(a-n,b-n,a),(a,b-n,b)])
    k = (len(points)-1)*n
    for j in range(1,n-1):
        faces.extend([(0,j+1,j),(k,k+j,k+j+1)])
    mesh(verts,faces,fur)
    rgb = np.array(paint)/255
    current[3][:] = np.where(rgb < .04045, rgb/12.92, ((rgb+.055)/1.055)**2.4)
    return uv

for cat,(fur,spot,bib,iris,team) in cats.items():
    part('Driver')
    ball((0,.43,0),(.53,.57,.47),fur)
    ball((0,.41,.31),(.39,.49,.24),bib)
    # Ears, inset ear leather, paws on the wheel
    for s in (-1,1):
        tip = spot if cat in ('miso','patches','oreo','smokey') else fur
        if cat=='patches' and s==1: tip=INK
        for size,z,col in [(1,0,tip),(.65,.153,'fc9092')]:
            loft((s*.56,1.66,z),[(-.18*size,.34*size,.27*size),(.22*size,.224*size,.157*size,s*.065,0),
              (.54*size,.056,.052,s*.17,0),(.56*size,.022,.021,s*.17,0)],col,10)
        # Arms reach down to the steering wheel; three toes curl over its rim.
        ball((s*.41,.33,.40),(.17,.18,.39),fur,(4,s*6,0))
        ball((s*.38,.36,.70),(.17,.155,.17),bib)
        for i in (-1,0,1):
            ball((s*.38+i*.092,.375-.02*abs(i),.83),(.058,.072,.056),bib,n=8)
    ball(HEAD,SKULL,fur,n=28)
    # The back of the head is what players see for most of a lap.
    if cat in ('nardy','smokey','biscuit'):
        for i in (-1,0,1):
            mark(180-i*24,34-5*abs(i),.085,.40,spot,i*6,.8)
            mark(i*17,58-4*abs(i),.07,.25,spot,-i*6,.8)
        for s in (-1,1):
            for j in (0,1):
                mark(s*98,-10+j*17,.055,.30,spot,s*90,.8)
    if cat=='patches':
        mark(-29,8,.40,.45,spot,12,0,.07)
        mark(29,8,.42,.47,INK,-8,0,.07)
        mark(-152,18,.42,.38,spot,20,0,.09)
        mark(143,-4,.33,.30,INK,0,0,.09)
    if cat=='miso':
        mark(0,-4,.66,.52,spot,0,.35)
    if cat=='oreo':
        mark(0,10,.15,.50,WHITE,0,-.8)
    if cat in ('mochi','smokey'):
        for s in (-1,1):  # the fluffy ones have ruffled cheeks
            for y,x,size,turn in [(1.16,.76,1.25,-118),(.98,.64,1.35,-134)]:
                tuft((s*x,y,.10),size,fur,(0,0,s*turn))
    for i in (-1,0,1):  # a cowlick between the ears, swept back
        tuft((i*.075,2.0-.02*abs(i),-.02),.56-.1*abs(i),fur,(-42,0,-i*20))
    # Cheeks, whiskers, irises, eyelids, eye shine
    cheek = '9a6a59' if cat=='miso' else bib
    for s in (-1,1):
        ball((s*.157,1.07,.654),(.236,.173,.121),cheek)
        for j in (-1,1):
            ball((s*.76,1.077+j*.085,.57),(.27,.013,.013),WHITE if cat!='mochi' else INK,(0,s*22,j*s*10),8)
        for z,w,h,col in [(.635,.168,.208,INK),(.658,.144,.177,iris),(.68,.088,.150,INK)]:
            ball((s*.367,1.37,z),(w,h,.081),col,(0,s*21,0),14)
        ball((s*.342-.041,1.44,.762),(.046,.051,.026),'ffffff',n=8)
        ball((s*.342+.05,1.30,.755),(.024,.026,.018),'ffffff',n=6)
        # Each cat's own look: Nardy and Smokey are half asleep, Void and Biscuit glare, the rest are wide awake.
        if cat in ('nardy','smokey'):
            ball((s*.367,1.475,.66),(.19,.125,.098),fur,(0,s*21,s*4))
            ball((s*.375,1.400,.742),(.172,.024,.036),INK,(0,s*21,s*4),8)
        elif cat in ('void','biscuit'):
            ball((s*.37,1.535,.688),(.205,.042,.055),INK,(0,s*20,s*15))
        else:
            ball((s*.372,1.565,.675),(.17,.027,.05),INK,(0,s*20,-s*9))
            for i in (0,1) if cat in ('mochi','patches') else ():  # lashes
                ball((s*(.53+i*.03),1.535-i*.07,.64),(.075,.02,.024),INK,(0,s*35,s*(38-i*18)),8)
        # The mouth is a thin line curling out over each cheek.
        line=[(0,1.10),(.012,1.04),(.05,1.0),(.105,.985),(.16,1.0),(.195,1.045)]
        tube([(s*x,y,.662+.121*np.sqrt(max(0,1-((x-.157)/.236)**2-((y-1.07)/.173)**2))) for x,y in line],
             .015,INK if cat!='void' else '8f7fc0',6,up=(0,0,1))
    ball((0,1.144,.79),(.093,.058,.039),'b54856' if cat not in ('void','miso') else PINK)
    disk((0,.718,0),.586,.22,team)
    ball((0,.669,.565),(.112,.132,.058),GOLD)
    ball((0,.635,.615),(.07,.016,.014),INK,n=8)
    for s in (-1,1):
        ball((s*.175,.63,-.55),(.239,.119,.124),team,(0,0,s*29))
    ball((0,.645,-.645),(.1,.1,.075),team,n=10)
    if cat in ('mochi','patches'):
        for i in (-1,1):
            ball((.565+i*.134,1.878,.37),(.175,.146,.102),team,(0,0,i*23))
        ball((.565,1.878,.464),(.09,.085,.055),GOLD)
    if cat in ('void','biscuit','smokey'):
        # Headphones, joined by a band that runs behind the ears.
        for s in (-1,1):
            disk((s*.843,1.35,0),.283,.185,INK,(0,0,90))
            disk((s*.945,1.35,0),.212,.08,team,(0,0,90))
            disk((s*.99,1.35,0),.093,.05,WHITE,(0,0,90))
        arc=[(np.cos(a),np.sin(a),-.62*np.sin(a)) for a in np.linspace(.03,np.pi-.03,15)]
        tube([on_head(*d,1.045) for d in arc],.085,team,8,up=arc,flat=.5)
    if cat in ('nardy','oreo','miso'):
        # Racing goggles pushed up on the forehead, on a strap round the back of the head.
        loop=[(np.sin(a),.42+.38*np.cos(a),np.cos(a)) for a in np.arange(24)*2*np.pi/24]
        tube([on_head(*d,1.015) for d in loop],.08,team,8,True,loop,.45)
        for s in (-1,1):
            for z,r,c in [(.505,.262,INK),(.545,.232,team),(.575,.182,'8fe6ff')]:
                ball((s*.262,1.80+(z-.505)*.8,z),(r,r*.82,.10),c,(-42,s*13,0),16)
            ball((s*.262-.06,1.905,.653),(.062,.022,.016),'ffffff',(-42,s*13,28),8)
        ball((0,1.83,.60),(.075,.045,.06),INK,n=8)
    tail_uv = plume(cat, fur, spot, bib)
    save('cat-'+cat)

def shell(y,x,z,h,color,power=.33,taper=.88):
    b=min(.08,h*.36)  # height of the rounded edges, less on a thin rim
    loft((0,y,0),[(0,x*taper,z*taper),(b,x*taper+.05,z*taper+.05),(h-b*.875,x,z),(h,x-.04,z-.04)],color,20,power=power)

for name,paint,trim in [('box','d98a43','f0413d'),('can','25a5ad','fa5344'),('sink','e0f6ff','298cff'),
                        ('scratcher','f2ad4a','6e49bf'),('basket','f96694','49dbcc'),('litter','8666de','ffba28')]:
    part('Coachwork')
    box((0,.14,0),(2.16,.28,3.1),INK)
    box((0,.29,0),(2.32,.16,3.21),trim)
    if name=='box':
        box((0,.775,0),(2.12,.94,2.85),paint)
        for s in (-1,1):
            box((s*1.142,1.12,0),(.29,.084,2.82),'ffc46e',(0,0,-s*42))
            box((0,1.19,s*1.536),(2.13,.082,.39),'ffd387',(s*19,0,0))
            box((s*.71,.806,0),(.19,.95,2.886),'f7c473')
            paw(0,.74,s*1.431,1.34,'78412d',s)
        for s in (-1,1):  # posted: tape along the sides, a parcel label with its bar code
            box((s*1.062,.84,-.05),(.03,.40,.66),WHITE)
            for i,wide in enumerate((.05,.03,.07,.03,.05,.03)):
                box((s*1.076,.80,-.28+i*.085),(.022,.22,wide),INK)
            box((s*1.076,.985,.12),(.022,.05,.24),trim)
    if name=='can':
        shell(.25,1.085,1.64,.82,paint,.61,.965)
        for y in (.30,.985): shell(y,1.165,1.72,.13,'cee8e6',.61,.985)
        for s in (-1,1):
            ball((0,.68,s*1.616),(.372,.177,.049),WHITE,n=18)
            ball((.356,.68,s*1.595),(.104,.156,.043),GOLD)
            ball((-.194,.706,s*1.67),(.041,.041,.02),INK)
            ball((s*1.10,.68,0),(.049,.15,.33),WHITE)
            ball((s*1.09,.68,-.33),(.043,.14,.10),GOLD)
            ball((s*1.145,.705,.19),(.02,.036,.036),INK)
        # The lid is peeled back into a roll, key and all.
        box((0,1.20,-1.33),(1.80,.075,.62),'b9d3d6',(24,0,0))
        disk((0,1.375,-1.66),.165,1.86,'dcebea',(0,0,90))
        disk((0,1.375,-1.66),.085,1.90,STEEL,(0,0,90))
        ring((.985,1.375,-1.66),.17,.045,GOLD,(0,0,90))
    if name=='sink':
        shell(.21,1.1,1.54,.777,paint,.54,.67)
        shell(.927,1.182,1.672,.2,'fffdf2')
        for s in (-1,1):
            disk((s*.698,1.209,-1.241),.134,.26,STEEL)
            disk((s*.698,1.37,-1.241),.16,.102,trim if s<0 else 'ff4e50')
        disk((0,1.42,-1.24),.142,.728,STEEL)
        box((0,1.792,-1.024),(.304,.22,.741),'b1d6ea')
        disk((0,1.68,-.752),.123,.184,STEEL)
        disk((0,.80,1.46),.17,.07,STEEL,(76,0,0))  # overflow
        for i in (-1,0,1):
            box((i*.09,.80,1.495),(.04,.17,.05),INK,(-14,0,0))
        for x,z,r in [(-.86,1.28,.20),(-.62,1.42,.15),(-.98,1.02,.14),(.95,-.62,.17),(.98,-.36,.12)]:
            ball((x,1.16,z),(r,r,r),'c9ecff')  # soap suds
    if name=='scratcher':
        box((0,.68,0),(2.046,.744,2.922),'a95732', (12,0,0))
        for j in range(17):
            z=-1.429+j*.178
            box((0,1.052-.213*z,z),(2.085,.11,.154),paint if j%2 else 'ffe2a2',(12,0,0))
        for s in (-1,1):
            box((s*1.04,.754,0),(.155,.276,3.12),trim,(12,0,0))
            for i in range(6):  # the wing stands on two posts wound with rope
                disk((s*.799,1.10+i*.092,-1.30),.115 if i%2 else .098,.094,'f6d9a0' if i%2 else 'c98f4e',n=10)
        box((0,1.626,-1.417),(2.63,.146,.532),trim,(9,0,0))
        for s in (-1,1):
            box((s*1.32,1.66,-1.417),(.09,.36,.60),'ffe2a2',(9,0,0))
        tube([(1.0,1.62,-1.70),(1.02,1.45,-1.80),(1.0,1.28,-1.80)],.022,INK,6)  # a bobble to bat at
        ball((1.0,1.17,-1.80),(.145,.145,.145),'fa5344')
    if name=='basket':
        shell(.24,1.08,1.522,.876,paint)
        shell(1.08,1.162,1.59,.172,trim)
        for s in (-1,1):
            for i in range(-3,4):
                box((i*.25,.755,s*1.475),(.119,.401,.059),'98255d',(-s*11,0,0))
                box((s*1.043,.755,i*.28),(.049,.401,.136),'98255d',(0,0,s*8))
        # A heap of washing behind the driver, with a stripy sock hanging out.
        for x,z,w,h,d,c in [(-.62,-1.12,.38,.24,.36,WHITE),(.60,-1.16,.40,.27,.33,GOLD),(0,-1.24,.42,.20,.27,'5fb4ff'),
                            (-.84,-.72,.20,.17,.30,'9b7bf0'),(.86,-.74,.19,.16,.28,'ff6f7d')]:
            ball((x,1.25,z),(w,h,d),c)
        for i in range(5):
            ball((-.36,1.27-i*.105,-1.60-.03*min(i,2)),(.13,.085,.075),WHITE if i%2 else 'ee3547',n=10)
        ball((-.30,.80,-1.69),(.19,.10,.09),'ee3547',n=10)
    if name=='litter':
        shell(.29,1.125,1.65,.692,paint)
        shell(.851,1.164,1.691,.201,trim)
        shell(1.03,1.03,1.553,.10,'dbad73')
        for i in range(17):
            ball((.786*np.cos(i*2.4),1.115,1.238*np.sin(i*2.4)),(.123,.095,.14),'ffe5a4',n=8)
        box((.817,1.317,-1.136),(.14,1.086,.135),trim,(0,0,-19))
        box((.99,1.785,-1.136),(.482,.242,.152),trim,(0,0,-19))
        for i in (-1,0,1):  # slots of the scoop
            box((.99+i*.13,1.785-i*.045,-1.136),(.05,.15,.165),INK,(0,0,-19))
    # Axles out to the wheels, and side steps that fill the gap between them
    for z in (-1.273,1.273):
        disk((0,.34,z),.105,2.7,STEEL,(0,0,90),10)
    for s in (-1,1):
        box((s*1.19,.30,0),(.30,.22,.92),INK)
        box((s*1.20,.43,0),(.30,.07,.86),trim)
    # Seat well, steering column, rear lights, twin exhausts, racing bumpers
    y={'box':1.222,'basket':1.225,'scratcher':1.125}.get(name,1.103)
    slope=(12 if name=='scratcher' else 0,0,0)
    disk((0,y,0),.797,.095,INK,slope)
    ring((0,y+.042,0),.80,.055,trim if name!='basket' else '98255d',slope)
    # Steering wheel on its column, facing the driver
    wheel=np.array((0,1.56,.76))
    ring(wheel,.385,.06,INK,(-52,0,0))
    face=rotation((-52,0,0))
    for a in np.radians((90,-90,180)):
        tube([wheel,wheel+face@(.36*np.sin(a),0,.36*np.cos(a))],.042,STEEL,6,up=face[:,1])
    disk(wheel,.12,.09,trim,(-52,0,0),12)
    tube([wheel,(0,1.05,1.12)],.06,INK,8,up=(0,0,1))
    for s in (-1,1):
        box((0,.22,s*1.614),(2.28,.208,.285),INK)
        box((0,.221,s*1.743),(1.811,.082,.052),trim)
        for j in (-1,1):
            disk((j*.793,.446,s*1.581),.211,.32,INK,(90,0,0))
            ring((j*.793,.446,s*1.735),.165,.032,'c3cfdd',(90,0,0),14,5)
            disk((j*.793,.446,s*1.755),.141,.071,'ff354c' if s<0 else WHITE,(90,0,0))
        disk((s*.359,.349,-1.7),.181,.405,STEEL,(90,0,0))
        disk((s*.359,.349,-1.909),.129,.031,INK,(90,0,0))
    save('kart-'+name)

part('Wheel')
loft((0,0,0),[(-.354,.48,.48),(-.325,.567,.567),(-.227,.62,.62),(.227,.62,.62),(.325,.567,.567),(.354,.48,.48)],'262338',20,(0,0,90))
for s in (-1,1):
    for x,r,c in [(.325,.45,'53536e'),(.345,.385,'ede9d6'),(.36,.31,INK),(.385,.13,GOLD)]:
        disk((s*x,0,0),r,.061,c,(0,0,90))
    for a in range(0,360,72):
        t=np.radians(a)
        box((s*.372,.23*np.cos(t),.23*np.sin(t)),(.05,.23,.085),'ede9d6',(a,0,0),n=4)
for a in range(0,360,24):
    t=np.radians(a)
    box((0,.616*np.cos(t),.616*np.sin(t)),(.451,.021,.078),'39364b',(a,0,0),n=4)
for s in (-1,1):  # pale line round each sidewall
    ring((s*.338,0,0),.522,.017,'d9d3c4',(0,0,90),20,4)
save('wheel-tour')

part('Treat')
shell(.02,.76,.451,1.301,'f34456')
box((0,1.441,0),(1.408,.28,.45),GOLD)
for s in (-1,1):
    paw(0,.575,s*.423,2.28,WHITE,s)
    box((0,1.671,s*.047),(1.588,.198,.256),'fa5563')
save('prop-treatbag')
