"""The title's planet. One group of nodes, 'Planet', gives its land, sea, cloud and lights for any point on a sphere: the
globe wears it, and maps() lays it out flat (longitude across, latitude up) for the game to turn."""
import bpy,math
from mathutils import Vector
start('Planet',(0,60))
def group():
    old=bpy.data.node_groups.get('Planet')
    if old: bpy.data.node_groups.remove(old)
    G=bpy.data.node_groups.new('Planet','ShaderNodeTree'); L=G.links.new
    G.interface.new_socket('Point',in_out='INPUT',socket_type='NodeSocketVector')
    for n,k in (('Land','Color'),('Height','Float'),('Water','Float'),('Cloud','Float'),('Lights','Float')): G.interface.new_socket(n,in_out='OUTPUT',socket_type='NodeSocket'+k)
    N=lambda k,**a: [n:=G.nodes.new(k),[setattr(n,x,y) for x,y in a.items()]][0]
    I=N('NodeGroupInput'); O=N('NodeGroupOutput')
    def math_(op,a,b=None,c=None,clamp=False):
        m=N('ShaderNodeMath',operation=op,use_clamp=clamp)
        for i,v in enumerate((a,b,c)):
            if v is None: continue
            if isinstance(v,(int,float)): m.inputs[i].default_value=v
            else: L(v,m.inputs[i])
        return m.outputs[0]
    def noise(scale,detail,rough,dist,shift,stretch=(1,1,1)):
        m=N('ShaderNodeMapping'); m.inputs['Location'].default_value=shift; m.inputs['Scale'].default_value=stretch; L(I.outputs[0],m.inputs[0]); n=N('ShaderNodeTexNoise'); L(m.outputs[0],n.inputs['Vector'])
        for k,v in (('Scale',scale),('Detail',detail),('Roughness',rough),('Distortion',dist)): n.inputs[k].default_value=v
        return n.outputs[0]
    def ramp(v,stops):
        r=N('ShaderNodeValToRGB'); e=r.color_ramp.elements; e[0].position,e[0].color=stops[0][0],rgb(stops[0][1]); e[1].position,e[1].color=stops[-1][0],rgb(stops[-1][1])
        for p,c in stops[1:-1]: e.new(p).color=rgb(c)
        L(v,r.inputs[0]); return r.outputs[0]
    def mix(f,a,b):
        m=N('ShaderNodeMix',data_type='RGBA'); s=[i for i in m.inputs if i.type=='RGBA']; L(f,m.inputs[0]); L(a,s[0]); L(b,s[1]); return [o for o in m.outputs if o.type=='RGBA'][0]
    big=noise(1.25,14,.56,.35,(3.1,7.4,1.9)); fine=noise(7,12,.62,.2,(1,2,5)); h=math_('ADD',big,math_('MULTIPLY',math_('SUBTRACT',fine,.5),.10))
    land=math_('MULTIPLY',math_('SUBTRACT',h,.515),70,clamp=True); xyz=N('ShaderNodeSeparateXYZ'); L(I.outputs[0],xyz.inputs[0]); lat=math_('ABSOLUTE',xyz.outputs[2]); edge=math_('ADD',lat,math_('MULTIPLY',math_('SUBTRACT',fine,.5),.5))
    sea=ramp(h,[(.30,'04122E'),(.44,'0A2F63'),(.50,'12608F'),(.516,'2FA3B0')]); high=math_('DIVIDE',math_('SUBTRACT',h,.515),.22,clamp=True)
    green=ramp(high,[(0,'5E8A3C'),(.22,'3C6E30'),(.5,'6E6A3E'),(.75,'8A7760'),(1,'E8E8EA')]); dry=ramp(high,[(0,'C9A566'),(.4,'B07C45'),(.8,'7E5638'),(1,'D8CFC4')])
    arid=math_('MULTIPLY',math_('SUBTRACT',math_('ADD',noise(1.7,4,.5,0,(9,4,2)),math_('MULTIPLY',math_('SUBTRACT',.45,lat),.25)),.52),9,clamp=True); ground=mix(arid,green,dry)
    ice=math_('MULTIPLY',math_('SUBTRACT',edge,.87),12,clamp=True); white=N('ShaderNodeRGB'); white.outputs[0].default_value=rgb('EEF5FA'); L(mix(ice,mix(land,sea,ground),white.outputs[0]),O.inputs['Land'])
    L(math_('MULTIPLY',high,land),O.inputs['Height']); L(math_('MULTIPLY',math_('SUBTRACT',1,land),math_('SUBTRACT',1,ice)),O.inputs['Water'])
    c=math_('ADD',math_('MULTIPLY',noise(1.9,14,.62,1.1,(5,1,8),(1,1,2.1)),.72),math_('MULTIPLY',noise(6,10,.65,.6,(2,8,3),(1,1,1.7)),.28)); L(math_('POWER',math_('MULTIPLY',math_('SUBTRACT',c,.50),6.5,clamp=True),1.25),O.inputs['Cloud'])
    towns=noise(3.2,3,.6,0,(4,4,1)); dots=noise(120,4,.75,0,(0,0,0)); L(math_('MULTIPLY',math_('MULTIPLY',math_('MULTIPLY',math_('SUBTRACT',towns,.50),9,clamp=True),math_('MULTIPLY',math_('SUBTRACT',dots,.56),11,clamp=True)),math_('MULTIPLY',land,math_('SUBTRACT',1,ice))),O.inputs['Lights'])
    return G
PG=group()
SUN=Vector((-.34,.88,-.26)).normalized()            # where the light comes from, as seen: above, a little left and just behind, so that the text is over the night side
def skin_(name):
    m=bpy.data.materials.get(name) or bpy.data.materials.new(name); m.use_nodes=True; t=m.node_tree; t.nodes.clear(); return m,t,(lambda k,**a: [n:=t.nodes.new(k),[setattr(n,x,y) for x,y in a.items()]][0]),t.links.new
def planet_skin():
    m,t,N,L=skin_('Planet'); o=N('ShaderNodeOutputMaterial'); tc=N('ShaderNodeTexCoord'); g=N('ShaderNodeGroup'); g.node_tree=PG; L(tc.outputs['Object'],g.inputs[0]); b=N('ShaderNodeBsdfPrincipled')
    mx=N('ShaderNodeMix',data_type='RGBA'); s=[i for i in mx.inputs if i.type=='RGBA']; s[1].default_value=(.92,.94,.97,1); L(g.outputs['Cloud'],mx.inputs[0]); L(g.outputs['Land'],s[0]); L([q for q in mx.outputs if q.type=='RGBA'][0],b.inputs['Base Color'])
    r=N('ShaderNodeMapRange'); r.inputs[3].default_value=.85; r.inputs[4].default_value=.42; L(g.outputs['Water'],r.inputs[0]); L(r.outputs[0],b.inputs['Roughness'])
    bu=N('ShaderNodeBump'); bu.inputs['Strength'].default_value=.6; bu.inputs['Distance'].default_value=.05; ad=N('ShaderNodeMath',operation='ADD'); L(g.outputs['Height'],ad.inputs[0]); L(g.outputs['Cloud'],ad.inputs[1]); L(ad.outputs[0],bu.inputs['Height']); L(bu.outputs[0],b.inputs['Normal'])
    ge=N('ShaderNodeNewGeometry'); d=N('ShaderNodeVectorMath',operation='DOT_PRODUCT'); d.inputs[1].default_value=SUN; L(ge.outputs['Normal'],d.inputs[0]); n=N('ShaderNodeMapRange'); n.inputs[1].default_value=.06; n.inputs[2].default_value=-.14; L(d.outputs['Value'],n.inputs[0])
    k=N('ShaderNodeMath',operation='MULTIPLY'); L(n.outputs[0],k.inputs[0]); L(g.outputs['Lights'],k.inputs[1]); k2=N('ShaderNodeMath',operation='MULTIPLY'); k2.inputs[1].default_value=2.4; L(k.outputs[0],k2.inputs[0]); b.inputs['Emission Color'].default_value=(1,.62,.25,1); L(k2.outputs[0],b.inputs['Emission Strength']); L(b.outputs[0],o.inputs[0]); return m
def air():
    """The air's glow round the edge, on the lit side"""
    m,t,N,L=skin_('Air'); o=N('ShaderNodeOutputMaterial'); lw=N('ShaderNodeLayerWeight'); ge=N('ShaderNodeNewGeometry'); d=N('ShaderNodeVectorMath',operation='DOT_PRODUCT'); d.inputs[1].default_value=SUN; L(ge.outputs['Normal'],d.inputs[0]); n=N('ShaderNodeMapRange'); n.inputs[1].default_value=-.35; n.inputs[2].default_value=.7; L(d.outputs['Value'],n.inputs[0])
    r=N('ShaderNodeValToRGB'); e=r.color_ramp.elements; e[0].position=.0; e[0].color=(0,0,0,1); e[1].position=1; e[1].color=(0,0,0,1)
    for p,v in ((.35,.04),(.62,.26),(.735,.80),(.76,.72),(.83,.30),(.91,.08)): e.new(p).color=(v,v,v,1)
    L(lw.outputs['Facing'],r.inputs[0]); k=N('ShaderNodeMath',operation='MULTIPLY'); L(r.outputs[0],k.inputs[0]); L(n.outputs[0],k.inputs[1]); em=N('ShaderNodeEmission'); em.inputs[0].default_value=(.16,.45,1,1); em.inputs[1].default_value=2.2; tr=N('ShaderNodeBsdfTransparent'); mx=N('ShaderNodeMixShader'); L(k.outputs[0],mx.inputs[0]); L(tr.outputs[0],mx.inputs[1]); L(em.outputs[0],mx.inputs[2]); L(mx.outputs[0],o.inputs[0]); return m
def ball(name,r,mt):
    bm=bmesh.new(); bmesh.ops.create_uvsphere(bm,u_segments=192,v_segments=96,radius=1); me=bpy.data.meshes.new(name); bm.to_mesh(me); bm.free(); me.shade_smooth(); o=add(name,me,mt); o.scale=(r,r,r); return o
globe=ball('globe',10,planet_skin()); globe.rotation_euler=(math.radians(-78),math.radians(20),math.radians(35)); shell=ball('air',10.45,air()); shell.visible_shadow=False
def sky(path,x,y,w,h,px,samples):
    """The globe by its own light"""
    old=[(s,s.rotation_euler.copy(),s.data.energy) for s in SUNS]; SUNS[0].rotation_euler=SUN.to_track_quat('Z','Y').to_euler(); SUNS[0].data.energy=9; SUNS[1].data.energy=0; bg=next(n for n in sc.world.node_tree.nodes if n.type=='BACKGROUND'); k=bg.inputs[1].default_value; bg.inputs[1].default_value=.02
    top(path,x,y,w,h,px,samples); bg.inputs[1].default_value=k
    for s,r,e in old: s.rotation_euler=r; s.data.energy=e
