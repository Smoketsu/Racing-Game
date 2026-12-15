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
    angle = np.arange(n)*2*np.pi/n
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

def box(pos,d,color,rot=(0,0,0),bevel=.06):
    x,y,z=np.array(d)/2
    b=min(bevel,x*.45,y*.45,z*.45)
    loft(pos,[(-y,x-b,z-b),(-y+b,x,z),(y-b,x,z),(y,x-b,z-b)],color,12,rot,.22)

def disk(pos,r,h,color,rot=(0,0,0),n=16):
    a=h/2
    loft(pos,[(-a,r*.92,r*.92),(-a*.78,r,r),(a*.78,r,r),(a,r*.92,r*.92)],color,n,rot)

def paw(x,y,z,s,color,side=1):
    ball((x,y,z),(.15*s,.115*s,.033*s),color,n=10)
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
 'void':('262138','19162b','3b3450','cdf436','ac58ff')}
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
            loft((s*.56,1.66,z),[(-.18*size,.385*size,.28*size),(.22*size,.224*size,.157*size,s*.065,0),
              (.54*size,.056,.052,s*.17,0),(.56*size,.022,.021,s*.17,0)],col,10)
        ball((s*.408,.36,.425),(.17,.18,.39),fur,(-18,s*14,0))
        ball((s*.46,.47,.74),(.18,.17,.17),bib)
    ball((0,1.31,0),(.895,.742,.727),fur,n=24)
    # The back of the head is what players see for most of a lap.
    if cat in ('nardy','smokey','biscuit'):
        for i in (-1,0,1):
            ball((i*.288,1.75-.055*abs(i),-.423),(.086,.36,.16),spot,(38,0,-i*12))
            ball((i*.223,1.921-.025*abs(i),.3),(.068,.201,.071),spot,(-58,0,i*12))
        for s in (-1,1):
            for j in range(2):
                ball((s*.777,1.23+j*.17,.08),(.13,.049,.37),spot,(-9,s*4,0))
    if cat in ('patches','miso','oreo'):
        for s in (-1,1):
            col=spot if cat!='patches' or s<0 else INK
            ball((s*.391,1.39,.463),(.361,.369,.225),col,(0,s*25,0))
            if cat=='patches':
                ball((s*.34,1.42+s*.12,-.466),(.381,.362,.213),col,(0,-s*30,0))
    # Cheek tufts, whiskers, irises, tilted lids, eye shine
    for s in (-1,1):
        ball((s*.157,1.07,.654),(.236,.173,.121),bib)
        for j in (-1,1):
            ball((s*.687,1.077+j*.075,.61),(.32,.014,.014),WHITE if cat!='mochi' else INK,(0,s*15,j*s*10),8)
        for z,w,h,col in [(.635,.168,.208,INK),(.658,.144,.177,iris),(.68,.093,.162,INK)]:
            ball((s*.367,1.37,z),(w,h,.081),col,(0,s*21,0))
        ball((s*.342-.041,1.44,.762),(.046,.051,.026),'ffffff',n=8)
        ball((s*.37,1.533,.688),(.21,.046,.055),INK,(0,s*20,s*(14 if cat in ('nardy','void','smokey') else -8)))
        ball((s*.064,1.002,.771),(.076,.018,.019),INK,(0,0,s*14),8)
    ball((0,1.144,.79),(.093,.058,.039),'b54856' if cat!='void' else PINK)
    disk((0,.718,0),.586,.22,team)
    ball((0,.669,.565),(.112,.132,.058),GOLD)
    for s in (-1,1):
        ball((s*.175,.63,-.55),(.239,.119,.124),team,(0,0,s*29))
    if cat in ('mochi','patches'):
        for i in (-1,1):
            ball((.565+i*.134,1.878,.37),(.175,.146,.102),team,(0,0,i*23))
        ball((.565,1.878,.464),(.09,.085,.055),GOLD)
    if cat in ('void','biscuit','smokey'):
        for s in (-1,1):
            disk((s*.843,1.35,0),.283,.185,INK,(0,0,90))
            disk((s*.945,1.35,0),.212,.08,team,(0,0,90))
            disk((s*.99,1.35,0),.093,.05,WHITE,(0,0,90))
    if cat in ('nardy','oreo','miso'):
        # Padded racing goggles pushed up between the ears.
        for s in (-1,1):
            for z,r,c in [(.346,.255,INK),(.39,.212,GOLD),(.431,.173,'135076')]:
                ball((s*.25,1.923,z),(r,r*.79,.106),c,(-28,s*11,0))
            ball((s*.25-.035,1.965,.532),(.089,.035,.016),'98f7ff',(0,0,28))
    tail_uv = plume(cat, fur, spot, bib)
    save('cat-'+cat)

def shell(y,x,z,h,color,power=.33,taper=.88):
    loft((0,y,0),[(0,x*taper,z*taper),(.08,x*taper+.05,z*taper+.05),(h-.07,x,z),(h,x-.04,z-.04)],color,20,power=power)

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
    if name=='can':
        shell(.25,1.085,1.64,.82,paint,.61,.965)
        for y in (.34,.99): shell(y,1.132,1.69,.113,'cee8e6',.61,.98)
        for s in (-1,1):
            ball((0,.68,s*1.616),(.372,.177,.049),WHITE)
            ball((.356,.68,s*1.595),(.104,.156,.043),GOLD)
            ball((-.194,.706,s*1.67),(.041,.041,.02),INK)
        box((0,1.212,-1.31),(1.89,.115,.72),STEEL,(-31,0,0))
        disk((0,1.44,-1.57),.229,.089,GOLD,(-43,0,0))
        disk((0,1.48,-1.61),.126,.093,INK,(-43,0,0))
    if name=='sink':
        shell(.21,1.1,1.54,.777,paint,.54,.67)
        shell(.927,1.182,1.672,.2,'fffdf2')
        for s in (-1,1):
            disk((s*.698,1.209,-1.241),.134,.26,STEEL)
            disk((s*.698,1.37,-1.241),.16,.102,trim if s<0 else 'ff4e50')
        disk((0,1.42,-1.24),.142,.728,STEEL)
        box((0,1.792,-1.024),(.304,.22,.741),'b1d6ea')
        disk((0,1.68,-.752),.123,.184,STEEL)
    if name=='scratcher':
        box((0,.68,0),(2.046,.744,2.922),'a95732', (12,0,0))
        for j in range(17):
            z=-1.429+j*.178
            box((0,1.052-.213*z,z),(2.085,.11,.154),paint if j%2 else 'ffe2a2',(12,0,0))
        for s in (-1,1):
            box((s*1.04,.754,0),(.155,.276,3.12),trim,(12,0,0))
            box((s*.799,1.32,-1.266),(.12,.654,.177),INK)
        box((0,1.626,-1.417),(2.63,.146,.532),trim,(9,0,0))
    if name=='basket':
        shell(.24,1.08,1.522,.876,paint)
        shell(1.08,1.162,1.59,.172,trim)
        for s in (-1,1):
            for i in range(-3,4):
                box((i*.25,.755,s*1.475),(.119,.401,.059),'98255d',(-s*11,0,0))
                box((s*1.043,.755,i*.28),(.049,.401,.136),'98255d',(0,0,s*8))
            ball((s*.763,1.225,-1.128),(.263,.242,.395),WHITE if s==-1 else GOLD)
    if name=='litter':
        shell(.29,1.125,1.65,.692,paint)
        shell(.851,1.164,1.691,.201,trim)
        shell(1.021,1.02,1.543,.075,'dbad73')
        for i in range(17):
            ball((.786*np.cos(i*2.4),1.082,1.238*np.sin(i*2.4)),(.123,.107,.14),'ffe5a4',n=8)
        box((.817,1.317,-1.136),(.14,1.086,.135),trim,(0,0,-19))
        box((.99,1.785,-1.136),(.482,.242,.152),trim,(0,0,-19))
    # Seat well, steering column, rear lights, twin exhausts, racing bumpers
    disk((0,1.222 if name=='box' else 1.103,0),.797,.095,INK)
    disk((0,1.297,.751),.461,.123,INK,(49,0,0))
    for s in (-1,1):
        box((0,.22,s*1.614),(2.28,.208,.285),INK)
        box((0,.221,s*1.743),(1.811,.082,.052),trim)
        for j in (-1,1):
            disk((j*.793,.446,s*1.581),.211,.32,INK,(90,0,0))
            disk((j*.793,.446,s*1.755),.141,.071,'ff354c' if s<0 else WHITE,(90,0,0))
        disk((s*.359,.349,-1.7),.181,.405,STEEL,(90,0,0))
        disk((s*.359,.349,-1.909),.129,.031,INK,(90,0,0))
    save('kart-'+name)

part('Wheel')
loft((0,0,0),[(-.354,.48,.48),(-.325,.567,.567),(-.227,.62,.62),(.227,.62,.62),(.325,.567,.567),(.354,.48,.48)],'262338',20,(0,0,90))
for s in (-1,1):
    for x,r,c in [(.35,.444,'53536e'),(.38,.37,'ede9d6'),(.409,.293,INK),(.443,.142,GOLD)]:
        disk((s*x,0,0),r,.061,c,(0,0,90))
    for a in range(0,360,72):
        t=np.radians(a)
        box((s*.433,.23*np.cos(t),.23*np.sin(t)),(.056,.217,.081),'ede9d6',(a,0,0))
for a in range(0,360,24):
    t=np.radians(a)
    box((0,.616*np.cos(t),.616*np.sin(t)),(.451,.021,.078),'39364b',(a,0,0))
save('wheel-tour')

part('Treat')
shell(.02,.76,.451,1.301,'f34456')
box((0,1.441,0),(1.408,.28,.45),GOLD)
for s in (-1,1):
    paw(0,.575,s*.423,2.28,WHITE,s)
    box((0,1.671,s*.047),(1.588,.198,.256),'fa5563')
save('prop-treatbag')
