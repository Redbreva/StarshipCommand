"""Light, camera and pictures: every model is seen from straight above, lit from the front left, whichever way it points."""
import bpy,math,os
from mathutils import Vector
sc=bpy.context.scene
for o in list(bpy.data.objects):
    if o.name in ('Cube','Light','Camera') and o.users_collection and o.users_collection[0].name in ('Collection','Scene Collection'): bpy.data.objects.remove(o,do_unlink=True)
def get(name,make):
    o=bpy.data.objects.get(name)
    if not o: o=bpy.data.objects.new(name,make()); sc.collection.objects.link(o)
    return o
def sun(name,power,col,tilt,turn,angle):
    s=get(name,lambda: bpy.data.lights.new(name,'SUN')); s.data.energy=power; s.data.color=col; s.data.angle=math.radians(angle); s.rotation_euler=(math.radians(tilt),0,math.radians(turn)); return s
SUNS=[sun('Key',7.6,(1,.95,.87),56,218,3),sun('Rim',4.6,(.45,.66,1),76,24,8)]
w=bpy.data.worlds.get('Space') or bpy.data.worlds.new('Space'); sc.world=w; w.use_nodes=True; t=w.node_tree; t.nodes.clear()
o=t.nodes.new('ShaderNodeOutputWorld'); b=t.nodes.new('ShaderNodeBackground'); r=t.nodes.new('ShaderNodeValToRGB'); s=t.nodes.new('ShaderNodeSeparateXYZ'); g=t.nodes.new('ShaderNodeTexCoord'); m=t.nodes.new('ShaderNodeMapRange'); m.inputs[1].default_value=-1
ad=t.nodes.new('ShaderNodeVectorMath'); ad.operation='DOT_PRODUCT'; ad.inputs[1].default_value=(-.45,.62,.64)
t.links.new(g.outputs['Generated'],ad.inputs[0]); t.links.new(ad.outputs['Value'],m.inputs[0]); t.links.new(m.outputs[0],r.inputs[0]); t.links.new(r.outputs[0],b.inputs[0]); t.links.new(b.outputs[0],o.inputs[0]); b.inputs[1].default_value=.5
e=r.color_ramp.elements
while len(e)>2: e.remove(e[-1])
e[0].position=.25; e[0].color=(.012,.018,.035,1); e[1].position=1; e[1].color=(1,.97,.92,1)
for p,c in ((.62,(.10,.14,.24,1)),(.86,(.42,.50,.66,1))): e.new(p).color=c
cam=get('Picture',lambda: bpy.data.cameras.new('Picture')); cam.data.type='ORTHO'; sc.camera=cam
sc.render.engine='CYCLES'
try:
    cp=bpy.context.preferences.addons['cycles'].preferences; cp.compute_device_type='METAL'; cp.get_devices(); [setattr(d,'use',True) for d in cp.devices]; sc.cycles.device='GPU'
except Exception as x: print(x)
sc.cycles.use_denoising=True; sc.render.film_transparent=True; sc.view_settings.view_transform='AgX'; sc.view_settings.exposure=.5
for k in ('AgX - Medium High Contrast','AgX - Punchy'):
    try: sc.view_settings.look=k
    except TypeError: pass
def top(path,x,y,w,h,px,samples=64):
    """What is w by h units round (x, y), px dots to a unit"""
    cam.location=(x,y,60); cam.rotation_euler=(0,0,0); cam.data.ortho_scale=max(w,h); cam.data.clip_end=200
    sc.render.resolution_x=round(w*px); sc.render.resolution_y=round(h*px); sc.render.resolution_percentage=100; sc.cycles.samples=samples
    sc.render.image_settings.file_format='PNG'; sc.render.image_settings.color_mode='RGBA'; sc.render.filepath=path; bpy.ops.render.render(write_still=True)
def sunlit(path,x,y,w,h,px,samples=64,sun=(-.30,.93,-.14)):
    """The title's ship, in the same sun as the planet under it: bright in front, its engine in deep shade with the fire showing through"""
    keep=[(s,s.rotation_euler.copy(),s.data.energy) for s in SUNS]; bg=next(n for n in sc.world.node_tree.nodes if n.type=='BACKGROUND'); k=bg.inputs[1].default_value
    SUNS[0].rotation_euler=Vector(sun).to_track_quat('Z','Y').to_euler(); SUNS[0].data.energy=26; SUNS[1].data.energy=.2; bg.inputs[1].default_value=.10
    top(path,x,y,w,h,px,samples); bg.inputs[1].default_value=k
    for s,r,e in keep: s.rotation_euler=r; s.data.energy=e
def turn(name,degrees):
    """Points a model clockwise from straight up; the light stays where it is"""
    for o in bpy.data.collections[name].objects: o.rotation_euler.z=-math.radians(degrees)
def where(name):
    """Where a model stands"""
    p=bpy.data.collections[name].objects[0].location; return p.x,p.y
