"""The game's pictures, from the models as they stand in Starships.blend (after studio.py; see render.sh).
OUT is where they go; WHICH picks some: 'ships', 'title', 'maps' or an attacker's name."""
import bpy,math,os
SHIPS=['Excalibur','Valiant','Spitfire','Centurion','Vanguard','Sovereign','Lancer','Titan','Arrowhead','Colossus','Aurora']; RAIDERS=['Raider','Cloaker','Viper','Stalker','Corsair','Dreadnought']
OUT=globals()['OUT']; WHICH=globals().get('WHICH') or ['ships','title','maps']+RAIDERS; os.makedirs(OUT+'/turns',exist_ok=True)
TURNS=64          # pictures to a full turn; Art.swift turns the nearest one the rest of the way
if 'ships' in WHICH:
    for i,n in enumerate(SHIPS): top(f'{OUT}/ship_{i}.png',*where(n),18,18,20,128)
if 'title' in WHICH: sunlit(f'{OUT}/ship_title.png',*where(SHIPS[0]),18,18,50,256)
for i,n in enumerate(RAIDERS):
    if n not in WHICH: continue
    for k in range(TURNS): turn(n,360*k/TURNS); top(f'{OUT}/turns/{n}_{k:02}.png',*where(n),23,23,8,48)
    turn(n,0)
if 'maps' in WHICH:
    # The planet laid out flat: longitude across, latitude up. First its colours, then cloud, lights and water as red, green and blue
    m=bpy.data.materials.get('Planet map') or bpy.data.materials.new('Planet map'); m.use_nodes=True; t=m.node_tree; t.nodes.clear(); L=t.links.new
    N=lambda k,**a: [n:=t.nodes.new(k),[setattr(n,x,y) for x,y in a.items()]][0]
    def f(op,a,b=None):
        q=N('ShaderNodeMath',operation=op)
        for i,v in enumerate((a,b)):
            if isinstance(v,(int,float)): q.inputs[i].default_value=v
            elif v is not None: L(v,q.inputs[i])
        return q.outputs[0]
    s=N('ShaderNodeSeparateXYZ'); L(N('ShaderNodeTexCoord').outputs['Object'],s.inputs[0]); lon,lat=f('MULTIPLY',s.outputs[0],math.pi),f('MULTIPLY',s.outputs[1],math.pi)
    v=N('ShaderNodeCombineXYZ'); L(f('MULTIPLY',f('COSINE',lat),f('COSINE',lon)),v.inputs[0]); L(f('MULTIPLY',f('COSINE',lat),f('SINE',lon)),v.inputs[1]); L(f('SINE',lat),v.inputs[2])
    g=N('ShaderNodeGroup'); g.node_tree=bpy.data.node_groups['Planet']; L(v.outputs[0],g.inputs[0]); c=N('ShaderNodeCombineColor'); [L(g.outputs[a],c.inputs[i]) for i,a in enumerate(('Cloud','Lights','Water'))]
    e=N('ShaderNodeEmission'); o=N('ShaderNodeOutputMaterial'); L(e.outputs[0],o.inputs[0])
    me=bpy.data.meshes.new('map'); me.from_pydata([(-1,-.5,0),(1,-.5,0),(1,.5,0),(-1,.5,0)],[],[(0,1,2,3)]); me.materials.append(m); ob=bpy.data.objects.new('map',me); sc.collection.objects.link(ob); ob.location=(0,200,0)
    vs=sc.view_settings; keep=(vs.view_transform,vs.look,vs.exposure,sc.cycles.use_denoising); vs.look='None'; vs.exposure=0; sc.cycles.use_denoising=False
    for name,src,view in (('planet_land',g.outputs['Land'],'Standard'),('planet_masks',c.outputs[0],'Raw')):
        L(src,e.inputs[0]); vs.view_transform=view; top(f'{OUT}/{name}.png',0,200,2,1,1024,32)
    vs.view_transform,vs.look,vs.exposure,sc.cycles.use_denoising=keep; bpy.data.objects.remove(ob,do_unlink=True)
