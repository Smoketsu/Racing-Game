"""Build the Godot toy racers. Run with Python 3, NumPy and Pillow. Y up, +Z forward.
racer_paint.py paints the cats' heads and the decals that the shapes below wear."""
import json
import struct
from pathlib import Path
import numpy as np
from racer_paint import decal_uv, head_uv, paint_cat, paint_decals

OUT = Path(__file__).resolve().parents[1] / 'godot/models'
INK, WHITE, PINK, GOLD, STEEL = '33233f', 'fff8ea', 'ff8fa3', 'ffc545', '9fb4c9'
parts = {}
def part(name, pivot=(0, 0, 0)):
    global current
    current = parts.setdefault(name, [pivot, [], [], [], []])

def mesh(vertices, triangles, color, uv=None):
    """Adds a shape. uv places it on the part's picture; without one it is plain colour, marked by -1."""
    pivot, points, indices, colors, places = current
    places.extend(np.full((len(vertices),2),-1.) if uv is None else uv)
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
    for i, (key, (offset, vertices, indices, colors, places)) in enumerate(parts.items()):
        p, f = np.array(vertices), np.array(indices)
        a,b,c = p[f].transpose(1,0,2)
        face = np.cross(b-a,c-a)
        normals = np.zeros_like(p)
        for j in range(3):
            np.add.at(normals, f[:,j], face)  # larger faces count for more, which keeps flat sides flat
        same = np.unique(p.round(5),axis=0,return_inverse=True)[1].reshape(-1)  # points that meet at a seam share one normal
        joined = np.zeros_like(p)
        np.add.at(joined, same, normals)
        normals = joined[same]
        normals /= np.maximum(np.linalg.norm(normals,axis=1,keepdims=True),1e-10)
        attributes=dict(POSITION=buffer(p,'VEC3'), NORMAL=buffer(normals,'VEC3'), COLOR_0=buffer(colors,'VEC3'),
                        TEXCOORD_0=buffer(places,'VEC2'))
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

def ball(pos,r,color,rot=(0,0,0),n=16):
    x,y,z=r
    loft(pos,[(y*np.sin(t),x*np.cos(t),z*np.cos(t)) for t in np.linspace(-1.54,1.54,n//2+1)],color,n,rot)

def disk(pos,r,h,color,rot=(0,0,0),n=20):
    a=h/2
    loft(pos,[(-a,r*.92,r*.92),(-a*.78,r,r),(a*.78,r,r),(a,r*.92,r*.92)],color,n,rot)

def tube(points, radius, color, n=8, closed=False, up=(0,1,0), flat=1):
    """A round bar along a line of points. closed joins its ends; flat squashes it along `up` into a band."""
    p=np.array(points,float)
    count=len(p)
    size=np.broadcast_to(radius,count)  # one thickness, or one per point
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
            verts.append(p[i]+size[i]*(np.cos(a)*u*flat+np.sin(a)*across))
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

HEAD, SKULL = np.array((0,1.36,0)), np.array((.96,.80,.80))  # middle and half-sizes of the cats' heads

def on_head(x,y,z,lift=1.):
    """The point of the head in the direction x, y, z; lift 1.1 is a tenth further out.
    Chubby cheeks and a small muzzle swell out of the round head."""
    d=np.array((x,y,z),float)
    d/=np.linalg.norm(d)
    yaw,pitch=np.arctan2(d[0],d[2]),np.arcsin(d[1])
    swell=.075*np.exp(-((abs(yaw)-.85)/.55)**2-((pitch+.38)/.36)**2)+.075*np.exp(-(yaw/.30)**2-((pitch+.40)/.20)**2)
    return HEAD+SKULL*d*(lift+swell)

def skull(color, across=40, rows=24):
    """The head: one smooth shape that wears the painted skin."""
    verts,faces,uv=[],[],[]
    look_up=rotation((-6,0,0))  # tips the face towards the camera
    for i in range(rows+1):
        pitch=np.pi*(i/rows-.5)*.999
        for j in range(across+1):  # the first and last point of a row meet at the back of the head
            yaw=2*np.pi*j/across-np.pi
            verts.append(on_head(np.sin(yaw)*np.cos(pitch),np.sin(pitch),np.cos(yaw)*np.cos(pitch)))
            uv.append(head_uv(yaw,pitch))
            if i and j:
                a,b=i*(across+1)+j,(i-1)*(across+1)+j
                faces.extend([(b-1,b,a),(a,a-1,b-1)])
    mesh((np.array(verts)-HEAD)@look_up.T+HEAD,faces,color,uv)

def slab(pos, d, color, r=.3, e=.1, rot=(0,0,0), taper=1., n=4):
    """A block with rounded corners (radius r, seen from above) and soft edges (radius e).
    taper is the size of its underside compared with its top."""
    x,y,z=np.array(d)/2
    e=min(e,y*.98)
    turn=rotation(rot)
    levels=[(-y+e-e*np.sin(a),e-e*np.cos(a)) for a in np.radians((90,55,25,0))]
    levels+=[(-h,inset) for h,inset in reversed(levels)]  # height, and how far the outline is drawn in there
    verts,faces=[],[]
    ring=4*(n+1)
    for i,(h,inset) in enumerate(levels):
        size=taper+(1-taper)*(h+y)/(2*y)
        c=min(r,x*size-inset-.001,z*size-inset-.001)
        for k in range(4):
            for a in np.linspace(0,np.pi/2,n+1)+k*np.pi/2:
                sx,sz=(1,-1,-1,1)[k],(1,1,-1,-1)[k]
                verts.append((sx*(x*size-inset-c)+c*np.cos(a),h,sz*(z*size-inset-c)+c*np.sin(a)))
        if i:
            for j in range(ring):
                a,b=i*ring+j,i*ring+(j+1)%ring
                faces.extend([(a-ring,a,b),(b,b-ring,a-ring)])
    k=(len(levels)-1)*ring
    for j in range(1,ring-1):
        faces.extend([(0,j,j+1),(k,k+j+1,k+j)])
    mesh(np.array(verts)@turn.T+pos,faces,color)

def plate(name, pos, w, h, color, rot=(0,0,0), flip=False):
    """Sticks a decal on a surface. It faces +Z before rot; color is the paint underneath it."""
    verts=np.array([(x*w,y*h,0) for y in (-.5,.5) for x in (-.5,.5)])@rotation(rot).T+pos
    uv=[decal_uv(name,1-x if flip else x,y) for y in (0,1) for x in (0,1)]
    mesh(verts,[(0,1,3),(3,2,0)],color,uv)

def sides(name, y, x, z, w, h, color, lean=0, which='fblr', long=None):
    """Sticks a decal on the front, back, left and right of a kart body: x and z are how far out its sides
    are at height y, lean how much they slope in towards the bottom (degrees), long the width on the flanks."""
    for face in which:
        turn={'f':0,'b':180,'l':-90,'r':90}[face]
        out={'f':(0,y,z),'b':(0,y,-z),'l':(-x,y,0),'r':(x,y,0)}[face]
        plate(name,out,w if face in 'fb' else long or w,h,color,(lean,turn,0),face in 'br' and name=='fish')

# Coat, darker patches, bib, iris, team scarf
cats = {
 'nardy':('f99a3a','d9641f',WHITE,'ffb92e','ff4d5e'),
 'oreo':('3a3450','241f38',WHITE,'5fe3c4','ffc02e'),
 'patches':('fff4de','f08a35','ffffff','7ccf4e','22c3a6'),
 'smokey':('a3abc4','6f7896','e8ecf8','ffc93d','5479ff'),
 'miso':('fbe3bd','8a5a4c','fff0d6','4fc6ff','ff6f7d'),
 'biscuit':('d18550','94492f','ffe8bf','8fdc4a','22cbd3'),
 'mochi':('fffaf4','f3cfd8','ffffff','6fa8ff','ff5fa8'),
 'void':('3d3560','241d3d','544a7a','d4f23a','b46bff')}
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
    n = 16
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
    mesh(verts,faces,fur,uv)
    rgb = np.array(paint)/255
    current[3][:] = np.where(rgb < .04045, rgb/12.92, ((rgb+.055)/1.055)**2.4)

def bow(at, size, color):
    """A ribbon with a gold middle."""
    for s in (-1,1):
        ball((at[0]+s*.155*size,at[1],at[2]),(.17*size,.145*size,.10*size),color,(0,0,s*22))
    ball((at[0],at[1],at[2]+.05),(.085*size,.085*size,.075*size),GOLD,n=12)

for cat,(fur,spot,bib,iris,team) in cats.items():
    paint_cat(cat,fur,spot,bib,iris)
    part('Driver')
    ball((0,.42,-.02),(.52,.56,.46),fur,n=20)
    ball((0,.40,.20),(.40,.48,.31),bib)
    skull(fur)
    for s in (-1,1):
        tip = spot if cat in ('miso','patches') else fur
        if cat=='patches' and s==1: tip=INK
        for size,z,col in [(1,-.02,tip),(.62,.115,'ffa3ae')]:
            loft((s*.55,1.80,z),[(-.20*size,.33*size,.23*size),(-.02*size,.31*size,.20*size,s*.01,0),(.16*size,.245*size,.155*size,s*.035,0),
              (.32*size,.165*size,.11*size,s*.065,0),(.42*size,.10*size,.075*size,s*.085,0),(.47*size,.045*size,.035*size,s*.095,0)],
              col,16,(0,0,-s*14))
        # Arms reach down to the steering wheel and end in round mittens.
        ball((s*.41,.34,.38),(.17,.18,.40),fur,(4,s*6,0))
        ball((s*.385,.365,.72),(.185,.17,.185),bib)
    for x,h,lean in [(0,.30,.03),(-.085,.20,-.07),(.09,.18,.10)]:  # a cowlick between the ears
        tube([(x+lean*t*t,2.10+.85*h*t-.02*abs(x)/.09,.08-.20*t*t) for t in (0,.35,.7,1)],np.array((.075,.066,.042,.012)),fur,10,up=(1,0,0))
    if cat in ('mochi','smokey'):
        for s in (-1,1):  # the fluffy ones have ruffled cheeks
            for y,x,size,drop in [(1.17,.80,1.,.08),(.98,.72,.85,.13)]:
                tube([(s*(x+.30*size*t),y-drop*t*t*1.3,.02-.1*t) for t in (0,.35,.7,1)],np.array((.15,.125,.075,.018))*size,fur,10)
    # Scarf, with a bell in front and a knot behind
    ring((0,.70,0),.47,.135,team,n=28,m=10)
    ball((0,.625,.60),(.105,.105,.09),GOLD)
    ball((0,.59,.675),(.065,.014,.012),INK,n=8)
    for s in (-1,1):
        ball((s*.17,.60,-.61),(.20,.105,.085),team,(0,0,s*32))
    ball((0,.665,-.62),(.09,.09,.08),team)
    if cat in ('mochi','patches'):
        bow((.52,2.05,.38),1.15,team)
    if cat in ('void','biscuit','smokey'):
        # Headphones, joined by a band that runs behind the ears.
        for s in (-1,1):
            ball((s*.955,1.42,-.05),(.15,.30,.30),INK,n=20)
            ball((s*1.05,1.42,-.05),(.105,.235,.235),team,n=20)
            ball((s*1.135,1.42,-.05),(.04,.10,.10),WHITE)
        arc=[(np.cos(a),.05+np.sin(a),-.62*np.sin(a)-.04) for a in np.linspace(.03,np.pi-.03,21)]
        tube([on_head(*d,1.045) for d in arc],.085,team,10,up=arc,flat=.6)
    if cat in ('nardy','oreo','miso'):
        # Racing goggles pushed up on the forehead, on a strap round the back of the head.
        loop=[(np.sin(a),.46+.36*np.cos(a),np.cos(a)) for a in np.arange(32)*2*np.pi/32]
        tube([on_head(*d,1.015) for d in loop],.08,team,10,True,loop,.5)
        for s in (-1,1):
            out=np.array((s*.33,.86,.80))
            lens=on_head(*out,1.02)
            tilt=(-44,s*17,0)
            ball(lens,(.265,.225,.10),team,tilt,20)
            ball(lens+(0,.028,.030),(.215,.178,.092),'9fe9ff',tilt,20)
            ball(lens+(-.07,.115,.075),(.055,.028,.022),'ffffff',(-44,s*17,24),8)
        ball(on_head(0,.86,.80,1.045),(.085,.05,.05),team,(-44,0,0),10)
    plume(cat, fur, spot, bib)
    save('cat-'+cat)

paint_decals()
for name,paint,trim in [('box','e39a52','ff5a5f'),('can','2fb9bd','ff6b5e'),('sink','e9f6ff','4aa3ff'),
                        ('scratcher','ffd58a','8a63e0'),('basket','ff9dc0','5fe0cf'),('litter','9d7df0','ffc545')]:
    part('Coachwork')
    slab((0,.21,0),(2.14,.36,3.16),INK,.4,.14)
    slab((0,.36,0),(2.30,.16,3.26),trim,.45,.075)
    if name=='box':
        slab((0,.80,0),(2.10,.90,2.84),paint,.14,.09)
        for s in (-1,1):
            slab((s*1.16,1.14,0),(.34,.10,2.74),'ffcf86',.05,.045,(0,0,-s*40))
            slab((0,1.20,s*1.53),(2.06,.10,.42),'ffdc9e',.05,.045,(s*22,0,0))
        slab((0,1.225,0),(2.06,.05,2.80),'c97f3d',.1,.02)
        sides('paw',.80,1.055,1.425,.66,.66,paint,which='fb')
        sides('label',.84,1.055,1.425,.80,.80,paint,which='lr')
    if name=='can':
        slab((0,.70,0),(2.16,.84,3.28),paint,.86,.10,n=6)
        for y in (.36,1.08): slab((0,y,0),(2.32,.16,3.44),'e6f4f3',.94,.08,n=6)
        sides('fish',.72,1.09,1.65,.80,.80,paint)
        # The lid is peeled back into a roll, key and all.
        slab((0,1.24,-1.36),(1.76,.08,.66),'cfe3e4',.1,.035,(24,0,0))
        disk((0,1.42,-1.66),.18,1.80,'e6f4f3',(0,0,90),24)
        ring((1.0,1.42,-1.66),.17,.05,GOLD,(0,0,90))
    if name=='sink':
        slab((0,.64,0),(2.12,.86,3.06),paint,.5,.12,taper=.72)
        slab((0,1.07,0),(2.36,.22,3.34),'ffffff',.6,.11)
        for s in (-1,1):
            disk((s*.72,1.22,-1.27),.12,.20,STEEL)
            ball((s*.72,1.36,-1.27),(.185,.10,.185),trim if s<0 else 'ff6b6b')
        tube([(0,1.1,-1.30),(0,1.55,-1.30),(0,1.78,-1.22),(0,1.86,-1.02),(0,1.80,-.84),(0,1.66,-.78)],
             np.array((.16,.125,.125,.125,.125,.14)),'b9cbdc',12,up=(1,0,0))
        sides('face',.66,.87,1.34,1.10,1.10,paint,lean=19,which='f')
        sides('bubbles',.66,.87,1.34,.74,.74,paint,lean=19,which='blr')
        for x,z,r in [(-.84,1.26,.21),(-.60,1.42,.15),(-.97,1.0,.14),(.95,-.62,.17),(.98,-.36,.12)]:
            ball((x,1.19,z),(r,r,r),'cdefff')  # soap suds
    if name=='scratcher':
        slab((0,.70,0),(2.04,.70,2.92),'c98552',.16,.10,(12,0,0))
        slab((0,1.075,0),(2.12,.17,2.98),paint,.16,.08,(12,0,0))
        slope=np.sin(np.radians(12)),np.cos(np.radians(12))
        for s in (-1,1):
            plate('slats',(0,1.075+.088*slope[1]-s*.725*slope[0],.088*slope[0]+s*.725*slope[1]),1.90,1.42,paint,(-78,0,0))
            slab((s*1.05,.74,0),(.16,.28,3.06),trim,.07,.07,(12,0,0))
            for i in range(5):  # the wing stands on two posts wound with rope
                ball((s*.78,1.16+i*.10,-1.32),(.125,.065,.125),'f6dda8' if i%2 else 'd9a566',n=12)
        plate('face',(0,1.075+.094*slope[1]-1.15*slope[0],.094*slope[0]+1.15*slope[1]),1.0,.86,paint,(-78,0,0))
        sides('paws',.88,0,1.462,.62,.62,'c98552',lean=-12,which='b')
        slab((0,1.67,-1.40),(2.62,.16,.54),trim,.10,.075,(9,0,0))
        for s in (-1,1):
            slab((s*1.32,1.70,-1.40),(.11,.38,.62),paint,.05,.05,(9,0,0))
        tube([(1.0,1.62,-1.66),(1.02,1.45,-1.76),(1.0,1.28,-1.76)],.024,INK,6)  # a bobble to bat at
        ball((1.0,1.15,-1.76),(.16,.16,.16),'ff6b6b')
    if name=='basket':
        slab((0,.70,0),(2.16,.84,3.06),paint,.45,.12,taper=.90)
        slab((0,1.14,0),(2.34,.19,3.22),trim,.55,.09)
        sides('holes',.74,1.035,1.47,1.30,.62,paint,lean=8,which='fblr',long=1.10)
        # A heap of washing behind the driver, with a stripy sock hanging out.
        for x,z,w,h,d,c in [(-.62,-1.12,.40,.27,.36,WHITE),(.60,-1.16,.42,.30,.33,GOLD),(0,-1.24,.44,.23,.27,'7cc4ff'),
                            (-.84,-.72,.20,.17,.30,'b79bff'),(.86,-.74,.19,.16,.28,'ff8f9c')]:
            ball((x,1.22,z),(w,h,d),c)
        plate('sock',(-.42,.98,-1.625),.62,.72,paint,(0,180,0))
    if name=='litter':
        slab((0,.68,0),(2.22,.78,3.22),paint,.45,.12,taper=.92)
        slab((0,1.06,0),(2.34,.19,3.36),trim,.55,.09)
        slab((0,1.11,0),(1.98,.14,3.0),'f0d29b',.45,.05)
        for s in (-1,1):
            plate('sand',(0,1.183,s*1.14),1.60,.66,'f0d29b',(-90,0,0))
        sides('face',.70,1.07,1.57,.95,.95,paint,lean=9,which='f')
        sides('paws',.70,1.07,1.57,.70,.70,paint,lean=9,which='blr')
        slab((.80,1.40,-1.16),(.15,1.0,.14),trim,.06,.06,(0,0,-19))
        slab((.99,1.88,-1.16),(.52,.32,.16),trim,.07,.07,(0,0,-19))
        plate('slots',(.99,1.88,-1.243),.40,.30,trim,(0,180,19))
    # Bumpers, axles, side steps, lights, twin exhausts
    for z in (-1.273,1.273):
        disk((0,.34,z),.105,2.7,STEEL,(0,0,90),10)
    for s in (-1,1):
        slab((s*1.18,.36,0),(.36,.20,.94),trim,.12,.09)
        slab((0,.27,s*1.67),(2.14,.22,.24),trim,.11,.11)
        for j in (-1,1):
            ball((j*.80,.52,s*1.60),(.215,.215,.13),INK)
            ball((j*.80,.52,s*1.655),(.165,.165,.12),'ff5a74' if s<0 else WHITE)
            ball((j*.80-.05,.575,s*1.762),(.04,.04,.02),'ffffff',n=8)
        disk((s*.359,.36,-1.72),.165,.36,STEEL,(90,0,0),16)
        disk((s*.359,.36,-1.905),.115,.03,INK,(90,0,0),16)
    # Seat well with a padded edge
    y={'box':1.235,'basket':1.215,'scratcher':1.14}.get(name,1.155)
    slope=(12 if name=='scratcher' else 0,0,0)
    disk((0,y,0),.80,.08,INK,slope,28)
    ring((0,y+.045,0),.80,.07,trim if name!='basket' else 'ff6fa3',slope,28,8)
    # Steering wheel on its column, facing the driver
    wheel=np.array((0,1.56,.76))
    ring(wheel,.385,.07,INK,(-52,0,0),24,8)
    face=rotation((-52,0,0))
    for a in np.radians((90,-90,180)):
        tube([wheel,wheel+face@(.36*np.sin(a),0,.36*np.cos(a))],.045,STEEL,6,up=face[:,1])
    ball(wheel,(.13,.07,.13),trim,(-52,0,0),12)
    tube([wheel,(0,1.05,1.12)],.065,INK,8,up=(0,0,1))
    save('kart-'+name)

part('Wheel')  # a soft balloon tyre; its hubcap and tread are decals
loft((0,0,0),[(-.36,.40,.40),(-.40,.48,.48),(-.365,.56,.56),(-.26,.61,.61),(-.10,.628,.628),(.10,.628,.628),
              (.26,.61,.61),(.365,.56,.56),(.40,.48,.48),(.36,.40,.40)],'3a344f',28,(0,0,90))
for s in (-1,1):
    a=np.arange(24)*np.pi/12
    verts,uv=[(s*.42,0,0)],[decal_uv('hub',.5,.5)]
    for r,x in ((.30,.415),(.46,.408)):
        verts+=[(s*x,r*np.cos(t),r*np.sin(t)) for t in a]
        uv+=[decal_uv('hub',.5+.5*r/.46*np.sin(t),.5+.5*r/.46*np.cos(t)) for t in a]
    faces=[f for j in range(24) for k in [(j+1)%24] for f in [(0,1+j,1+k),(1+j,25+j,25+k),(25+k,1+k,1+j)]]
    mesh(verts,[f[::s] for f in faces],'3a344f',uv)
for i in range(9):
    a=360*i/9
    t=np.radians(a)
    plate('tread',(0,.634*np.cos(t),.634*np.sin(t)),.30,.30,'3a344f',(a-90,0,0))
save('wheel-tour')

part('Treat')
slab((0,.70,0),(1.52,1.36,.90),'ff5a6e',.2,.14)
slab((0,1.44,0),(1.44,.28,.62),GOLD,.12,.10)
slab((0,1.67,0),(1.62,.22,.42),'ff7f8d',.10,.09)
for s in (-1,1):
    plate('paws',(0,.68,s*.456),1.16,1.16,'ff5a6e',(0,90-90*s,0))
save('prop-treatbag')
