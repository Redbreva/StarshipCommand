"""Parts for the Starship Command models. One unit is one pixel of the BBC sprite; the ship points along +y, seen from +z.
Run in Blender before fleet.py, raiders.py and globe.py (render.sh does)."""
import bpy,bmesh,math,random
from mathutils import Vector as V
CUR=None; ORG=(0,0)
def start(name,at=(0,0)):
    """A new, empty collection for one model, standing at `at`"""
    global CUR,ORG
    c=bpy.data.collections.get(name)
    if c:
        for o in list(c.objects): bpy.data.objects.remove(o,do_unlink=True)
    else: c=bpy.data.collections.new(name); bpy.context.scene.collection.children.link(c)
    CUR,ORG=c,at; return c
def add(name,data,mat=None):
    o=bpy.data.objects.new(name,data); CUR.objects.link(o); o.location=(ORG[0],ORG[1],0)
    if mat: data.materials.append(mat)
    return o
def rgb(h,k=1.):
    f=lambda c: (c/12.92 if c<=.04045 else ((c+.055)/1.055)**2.4)*k
    return tuple(f(int(h[i:i+2],16)/255) for i in (0,2,4))+(1,)
def mat(name,col,metal=.5,rough=.4,panels=0.,scale=1.,emit=None,power=0.,wear=.35,coat=0.):
    """Painted metal in panels, brighter on its worn edges; or a light, if it has power"""
    m=bpy.data.materials.get(name) or bpy.data.materials.new(name); m.use_nodes=True; t=m.node_tree; t.nodes.clear(); L=t.links.new
    N=lambda k,**a: [n:=t.nodes.new(k),[setattr(n,x,y) for x,y in a.items()]][0]
    out=N('ShaderNodeOutputMaterial'); b=N('ShaderNodeBsdfPrincipled'); L(b.outputs[0],out.inputs[0])
    col=rgb(col) if isinstance(col,str) else tuple(col)+(1,)*(4-len(col))
    b.inputs['Base Color'].default_value=col; b.inputs['Metallic'].default_value=metal; b.inputs['Roughness'].default_value=rough; b.inputs['Coat Weight'].default_value=coat
    if power: b.inputs['Emission Color'].default_value=rgb(emit) if emit else col; b.inputs['Emission Strength'].default_value=power
    if panels:
        tc=N('ShaderNodeTexCoord'); br=N('ShaderNodeTexBrick',offset=.37,squash=.7,squash_frequency=3); mp=N('ShaderNodeMapping'); mp.inputs['Rotation'].default_value=(0,0,math.pi/2)
        L(tc.outputs['Object'],mp.inputs[0]); L(mp.outputs[0],br.inputs['Vector'])
        k=1-panels; br.inputs['Color1'].default_value=col; br.inputs['Color2'].default_value=tuple(c*k for c in col[:3])+(1,); br.inputs['Mortar'].default_value=tuple(c*.38 for c in col[:3])+(1,)
        br.inputs['Scale'].default_value=1/scale; br.inputs['Mortar Size'].default_value=.014; br.inputs['Mortar Smooth'].default_value=.2; br.inputs['Brick Width'].default_value=2.3; br.inputs['Row Height'].default_value=.62
        ge=N('ShaderNodeNewGeometry'); ra=N('ShaderNodeValToRGB'); ra.color_ramp.elements[0].position=.515; ra.color_ramp.elements[1].position=.60
        mx=N('ShaderNodeMix',data_type='RGBA'); ins=[i for i in mx.inputs if i.type=='RGBA']; mu=N('ShaderNodeMath',operation='MULTIPLY'); mu.inputs[1].default_value=wear
        L(ge.outputs['Pointiness'],ra.inputs[0]); L(ra.outputs[0],mu.inputs[0]); L(mu.outputs[0],mx.inputs[0]); L(br.outputs['Color'],ins[0]); ins[1].default_value=(.9,.92,.95,1)
        ao=N('ShaderNodeAmbientOcclusion',samples=8); ao.inputs['Distance'].default_value=1.3; ag=N('ShaderNodeMapRange'); ag.inputs[1].default_value=.25; ag.inputs[2].default_value=.95; ag.inputs[3].default_value=.22; L(ao.outputs['AO'],ag.inputs[0])
        dk=N('ShaderNodeMix',data_type='RGBA',blend_type='MULTIPLY'); di=[i for i in dk.inputs if i.type=='RGBA']; dk.inputs[0].default_value=1
        L([o for o in mx.outputs if o.type=='RGBA'][0],di[0]); L(ag.outputs[0],di[1]); L([o for o in dk.outputs if o.type=='RGBA'][0],b.inputs['Base Color'])
        bu=N('ShaderNodeBump'); bu.inputs['Strength'].default_value=.55; bu.inputs['Distance'].default_value=.06; bu.invert=True; L(br.outputs['Fac'],bu.inputs['Height']); L(bu.outputs[0],b.inputs['Normal'])
        no=N('ShaderNodeTexNoise'); no.inputs['Scale'].default_value=1.4; no.inputs['Detail'].default_value=6; mr=N('ShaderNodeMapRange'); mr.inputs[3].default_value=max(rough-.14,.05); mr.inputs[4].default_value=rough+.16
        L(tc.outputs['Object'],no.inputs['Vector']); L(no.outputs[0],mr.inputs[0]); L(mr.outputs[0],b.inputs['Roughness'])
    return m
def curve(rows,m=7):
    """Rows of numbers with a smooth line through them that never overshoots"""
    n=len(rows)
    if n<3: return rows
    out=[]
    def slope(i,j):
        if i in (0,n-1): return (rows[1][j]-rows[0][j]) if i==0 else (rows[-1][j]-rows[-2][j])
        a,b=rows[i][j]-rows[i-1][j],rows[i+1][j]-rows[i][j]; return 0 if a*b<=0 else 2*a*b/(a+b)
    for i in range(n-1):
        for k in range(m):
            t=k/m; h=(2*t**3-3*t*t+1,t**3-2*t*t+t,-2*t**3+3*t*t,t**3-t*t)
            out.append(tuple(h[0]*rows[i][j]+h[1]*slope(i,j)+h[2]*rows[i+1][j]+h[3]*slope(i+1,j) for j in range(len(rows[0]))))
    return out+[tuple(rows[-1])]
def skin(name,rings,mt,smooth=True,angle=35):
    bm=bmesh.new(); vs=[[bm.verts.new(p) for p in r] for r in rings]; n=len(rings[0])
    for a,b in zip(vs,vs[1:]):
        for i in range(n): bm.faces.new((a[i],a[(i+1)%n],b[(i+1)%n],b[i]))
    bm.faces.new(vs[0][::-1]); bm.faces.new(vs[-1]); bmesh.ops.recalc_face_normals(bm,faces=bm.faces)
    me=bpy.data.meshes.new(name); bm.to_mesh(me); bm.free()
    if smooth: me.shade_smooth(); me.set_sharp_from_angle(angle=math.radians(angle))
    return add(name,me,mt)
def rounded(rows):
    """The same body with its blunt ends rounded off"""
    def end(a,b):
        y,w,h,z=a; e=min(w,h)*.75*(1 if a[0]>b[0] else -1); return [(y+e*math.sin(t),w*math.cos(t),h*math.cos(t),z) for t in (1.5,1.25,.95,.6,.3)]
    return end(rows[0],rows[1])+rows+end(rows[-1],rows[-2])[::-1]
def hull(name,rows,mt,x=0.,n=36,p=2.3,smooth=True,m=7,ends=True):
    """A body along y; rows of (y, half width, half height, z)"""
    rows=[tuple(r)+(0.,)*(4-len(r)) for r in rows]; rows=curve(rows,m) if smooth else rows; rows=rounded(rows) if ends and smooth else rows; g=lambda c: math.copysign(abs(c)**(2/p),c)
    return skin(name,[[(x+hw*g(math.cos(2*math.pi*i/n)),y,z+hh*g(math.sin(2*math.pi*i/n))) for i in range(n)] for y,hw,hh,z in rows],mt)
def wing(name,rows,mt,side=1,n=28,m=6):
    """A wing across x; rows of (x, front y, back y, half thickness, z)"""
    rows=curve([tuple(r)+(0.,)*(5-len(r)) for r in rows],m); R=[]
    for x,f,b,t,z in rows:
        ring=[]
        for i in range(n):
            a=2*math.pi*i/n; u=(1+math.cos(a))/2; ring.append((side*x,b+(f-b)*u,z+t*math.copysign(abs(math.sin(a))**.8,math.sin(a))*(.55+.6*u-.35*u*u)))
        R.append(ring)
    return skin(name,R,mt)
def plate(name,pts,mt,z=0.,t=.4,bevel=.12,side=1,seg=3):
    pts=[(side*x,y) for x,y in pts]; bm=bmesh.new(); f=bm.faces.new([bm.verts.new((x,y,z-t/2)) for x,y in pts]); r=bmesh.ops.extrude_face_region(bm,geom=[f])
    bmesh.ops.translate(bm,verts=[v for v in r['geom'] if isinstance(v,bmesh.types.BMVert)],vec=(0,0,t)); bmesh.ops.recalc_face_normals(bm,faces=bm.faces)
    me=bpy.data.meshes.new(name); bm.to_mesh(me); bm.free(); me.shade_smooth(); me.set_sharp_from_angle(angle=math.radians(35)); o=add(name,me,mt)
    if bevel: b=o.modifiers.new('Bevel','BEVEL'); b.width=bevel; b.segments=seg; b.limit_method='ANGLE'; b.harden_normals=True
    return o
def box(name,x,y,z,sx,sy,sz,mt,bevel=.06,turn=0.):
    c,s=math.cos(turn),math.sin(turn); return plate(name,[(x+a*sx/2*c-b*sy/2*s,y+a*sx/2*s+b*sy/2*c) for a,b in ((-1,-1),(1,-1),(1,1),(-1,1))],mt,z,sz,bevel)
def tube(name,pts,r,mt,closed=False):
    """A pipe through points of (x, y, z[, thickness])"""
    c=bpy.data.curves.new(name,'CURVE'); c.dimensions='3D'; c.bevel_depth=r; c.bevel_resolution=5; c.use_fill_caps=True; s=c.splines.new('POLY'); s.points.add(len(pts)-1); s.use_cyclic_u=closed; s.use_smooth=True
    for q,p in zip(s.points,pts): q.co=(*p[:3],1); q.radius=p[3] if len(p)>3 else 1
    return add(name,c,mt)
def ring(name,x,y,rx,ry,r,mt,z=0.,n=72,a0=0.,a1=360.,flat=1.):
    full=a1-a0>=360; k=n if full else n+1; pts=[(x+rx*math.cos(math.radians(a0+(a1-a0)*i/n)),y+ry*math.sin(math.radians(a0+(a1-a0)*i/n)),z/flat) for i in range(k)]
    o=tube(name,pts,r,mt,full); o.scale.z=flat; return o
def dome(name,x,y,z,rx,ry,rz,mt):
    bm=bmesh.new(); bmesh.ops.create_uvsphere(bm,u_segments=40,v_segments=20,radius=1)
    for v in bm.verts: v.co=(x+v.co.x*rx,y+v.co.y*ry,z+v.co.z*rz)
    me=bpy.data.meshes.new(name); bm.to_mesh(me); bm.free(); me.shade_smooth(); return add(name,me,mt)
def nozzle(x,y,r,z=0.):
    """An engine's bell, open to the rear"""
    hull('bell',[(y+r*1.3,r*.72,r*.72,z),(y+r*.5,r*.98,r*.98,z),(y,r*1.08,r*1.08,z)],DARK,x,p=2,ends=False); hull('fire',[(y+.02,r*.8,r*.8,z),(y-.12,r*.62,r*.62,z)],GLOW,x,p=2,smooth=False)
def studs(pts,mt,r=.13,z=.5):
    for x,y in pts: dome('light',x,y,z,r,r,r*.7,mt)
def bits(seed,n,area,z,mt,size=(.18,.55),high=.22):
    """Small machinery on a deck; z may be a height or a function of x and y"""
    R=random.Random(seed); x0,x1,y0,y1=area
    for i in range(n):
        x,y=R.uniform(x0,x1),R.uniform(y0,y1); a,b=R.uniform(*size),R.uniform(*size); h=R.uniform(.4,1)*high; q=z(x,y) if callable(z) else z
        if q is None: continue
        for s in ((1,-1) if x0>0 else (1,)): box('fitting',s*x,y,q+h/2-.04,a,b,h,mt,.03)
WHITE=mat('Hull','EEF2F8',.25,.34,.16,1.); GREY=mat('Hull grey','8E99AC',.6,.38,.35,.8); DARK=mat('Gunmetal','2C333F',.75,.36,.3,.6,wear=.5)
GLASS=mat('Glass','0A1A2A',.2,.08,coat=1.); GLOW=mat('Engine fire','BFE9FF',0,.5,emit='3FA8FF',power=5); LAMP=mat('Lamp','FFFFFF',0,.5,emit='FFE9B0',power=3); RED=mat('Port light','FF3020',0,.5,emit='FF1808',power=4); GREEN=mat('Starboard light','30FF70',0,.5,emit='10FF40',power=3)
def paint(name,h): return mat(name+' paint',h,.35,.32,.25,1.1,wear=.4,coat=.4), mat(name+' light',h,0,.4,emit=h,power=1.6)
def nacelle(x,y0,y1,w,h,z=0.,body=None,cap=None,glow=None,nose=.35):
    """An engine pod from y0 (front) to y1, with a painted back, a lit slit and a bell"""
    n=y0-y1; hull('pod',[(y0,w*nose,h*nose,z),(y0-n*.12,w*.85,h*.85,z),(y0-n*.35,w,h,z),(y0-n*.72,w,h,z),(y1+n*.05,w*.72,h*.75,z)],body or WHITE,x)
    if cap: hull('pod back',[(y0-n*.16,w*.25,.15,z+h*.72),(y0-n*.32,w*.55,.3,z+h*.85),(y0-n*.66,w*.55,.3,z+h*.85),(y0-n*.8,w*.25,.15,z+h*.7)],cap,x)
    if glow: box('slit',x,y0-n*.5,z+h*.85+.32,w*.26,n*.3,.12,glow,.04)
    nozzle(x,y1,w*.68,z)
def lance(x,y0,y1,r,mt,z=0.): hull('lance',[(y0,.04,.04,z),(y0-(y0-y1)*.45,r*.6,r*.6,z),(y1,r,r,z)],mt,x)
def strut(a,b,w,mt,z=0.,t=.35):
    """A flat arm between two points"""
    dx,dy=b[0]-a[0],b[1]-a[1]; n=math.hypot(dx,dy); box('arm',(a[0]+b[0])/2,(a[1]+b[1])/2,z,n,w,t,mt,.1,math.atan2(dy,dx))
