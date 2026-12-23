"""The player's starships, each from its own BBC sprite (ShipData.swift): x is the sprite's column less 7, y is 7.5 less its row."""
AT={}
def ship(i,name,h):
    global P,E; AT[name]=(24*(i%6),-24*(i//6)); start(name,AT[name]); P,E=paint(name,h); return name
def both(f):
    for s in (1,-1): f(s)
def excalibur():
    """Three spears before a round engine: the sprite's own shape, with a nod to a certain television ship"""
    ship(0,'Excalibur','5EEAD4'); BRASS=mat('Brass','C9A25A',.9,.28,.2,.7); fire=mat('Green fire','2BFF6A',0,.4,emit='08FF38',power=1.5); core=mat('Green core','60FF80',0,.4,emit='30FF60',power=3)
    # the middle spear, the command hull and its bridge
    hull('spear',[(8.1,.05,.05,0),(6.6,.26,.24,0),(4.6,.55,.5,0),(2,.7,.7,.1)],WHITE); tube('spear band',[(0,5.0,.0),(0,4.7,.0)],.62,BRASS)
    hull('command',[(5.0,.45,.35,0),(4.0,1.35,.7,0),(2.6,2.3,.95,0),(1.0,2.5,1.05,0),(-.5,1.75,1.0,0),(-2.2,1.25,.9,0)],WHITE,p=2.6)
    hull('bridge',[(3.6,.35,.2,.7),(2.5,.95,.5,.85),(.9,1.2,.65,.95),(-.6,.8,.5,.9),(-1.6,.4,.3,.8)],P); hull('canopy',[(3.0,.2,.15,1.1),(2.3,.5,.35,1.2),(1.6,.45,.3,1.35)],GLASS)
    def side(s):
        x=s*6
        # the swept arm, then the spear at its end
        wing('arm',[(.9,-.2,-2.9,.42,0),(2.6,-.55,-2.3,.32,.05),(5.6,.4,-1.0,.24,.1)],WHITE,s); wing('arm flash',[(2.2,-1.0,-1.9,.14,.33),(4.7,-.35,-1.0,.10,.28)],P,s)
        hull('pod',[(8.2,.04,.04,.1),(6.6,.24,.24,.1),(4.4,.62,.55,.1),(2.4,1.02,.8,.1),(.4,1.08,.85,.1),(-1.2,.72,.62,.1),(-3.1,.2,.2,.1)],WHITE,x)
        hull('pod collar',[(4.75,.62,.57,.1),(4.35,.7,.64,.1)],BRASS,x,ends=False); hull('pod collar',[(-.85,.84,.72,.1),(-1.25,.78,.68,.1)],BRASS,x,ends=False)
        hull('pod back',[(3.6,.2,.15,.75),(2.2,.42,.3,.85),(.4,.45,.3,.88),(-.5,.2,.15,.75)],P,x); box('pod slit',x,1.3,1.17,.17,2.7,.12,fire,.04)
        studs([(s*1.6,2.2),(s*1.75,1.5),(s*1.75,.8)],LAMP,.12,.72)
    both(side)
    # the engine: a globe of white ribs with the fire showing between them
    dome('fire',0,-5.2,0,2.95,2.75,2.5,fire); dome('core',0,-7.0,0,1.5,1.05,1.4,core)
    hull('engine neck',[(-1.6,1.2,.9,0),(-2.4,1.7,1.4,0),(-3.0,2.3,1.9,0)],GREY,ends=False); hull('neck band',[(-2.75,2.2,1.85,0),(-3.05,2.42,2.02,0)],BRASS,ends=False)
    R=3.45
    for a,wd in ((0,.52),(38,.62),(-38,.62),(72,.55),(-72,.55)):
        t=math.radians(a); pts=[]
        for k in range(25):
            u=math.radians(-62+k*(62+78)/24)          # from the neck round to the tail
            pts.append((math.sin(t)*math.cos(u)*R,-5.15-math.sin(u)*R*.86,math.cos(t)*math.cos(u)*R*.82))
        tube('rib',pts,wd,WHITE if a else P)
    ring('tail ring',0,-8.0,1.25,.12,.3,GREY)
    studs([(6.85,1.6)],GREEN,.14,.6); studs([(-6.85,1.6)],RED,.14,.6); bits(3,8,(.75,1.3,-2.3,-1.1),.62,GREY)
excalibur()
def valiant():
    ship(1,'Valiant','60A5FA')
    ring('great ring',0,3,4.7,4.3,.72,WHITE,flat=.75); ring('ring stripe',0,3,4.7,4.3,.2,P,z=.5)
    dome('hub',0,2.7,0,2.35,2.35,.9,WHITE); dome('hub cap',0,2.7,.65,1.45,1.45,.55,P); dome('eye',0,2.7,1.05,.55,.55,.35,GLASS); ring('hub light',0,2.7,1.8,1.8,.09,E,z=.72)
    for a in (90,210,330): t=math.radians(a); strut((1.9*math.cos(t),2.7+1.9*math.sin(t)),(4.3*math.cos(t),3+3.9*math.sin(t)),.75,GREY,0,.4)
    for i in range(12): t=math.radians(30*i+15); dome('port',4.7*math.cos(t),3+4.3*math.sin(t),.56,.13,.13,.09,LAMP)
    hull('keel',[(-.8,.7,.5,0),(-2,1.0,.8,0),(-3.4,2.0,1.0,0),(-5,2.3,1.1,0),(-6.6,1.6,.9,0)],WHITE); hull('keel back',[(-2,.3,.2,.75),(-3.6,.8,.4,.95),(-5.4,.7,.4,.95),(-6.3,.3,.2,.75)],P); nozzle(0,-7.0,.95)
    def side(s):
        strut((s*1.8,-4.4),(s*5,-4.4),1.5,WHITE,0,.5); strut((s*2.4,-4.4),(s*4.8,-4.4),.5,P,.2,.4)
        nacelle(s*6,-1.0,-7.0,1.45,1.15,.05,WHITE,P,E,.5); lance(s*6,.4,-1.2,.3,GREY); plate('fin',[(5.8,-5.6),(6.2,-5.6),(6.15,-8.1),(5.85,-8.1)],GREY,1.0,.5,.05,s); dome('side light',s*7.35,-3.4,.2,.13,.13,.1,GREEN if s>0 else RED)
    both(side); bits(12,8,(1.0,1.8,-5.8,-3.4),.85,GREY)
def spitfire():
    ship(2,'Spitfire','FBBF24')
    hull('nose',[(8.2,.05,.05,.1),(6.4,.75,.5,.1),(4.2,1.7,.85,.1),(2.2,2.7,1.0,.1),(.6,3.0,.95,.05),(-1.2,1.6,.8,0),(-2.4,.9,.6,0)],WHITE,p=2.6); hull('nose back',[(6.0,.15,.1,.62),(4.0,.6,.4,.85),(1.6,1.1,.5,1.0),(-.6,.7,.4,.85),(-1.8,.3,.2,.6)],P); hull('canopy',[(4.6,.2,.12,1.15),(3.7,.5,.36,1.28),(2.7,.42,.3,1.45)],GLASS)
    box('nose band',0,1.1,1.42,2.4,.16,.12,E,.04)
    def side(s):
        strut((s*2.3,.6),(s*6.6,-.4),1.0,WHITE,0,.45); strut((s*3.0,.45),(s*6.2,-.3),.35,P,.2,.35)
        nacelle(s*7,2.0,-6.3,.68,.62,.05,WHITE,P,E,.3); lance(s*7,3.2,1.8,.2,GREY)
        plate('chevron',[(0,-.9),(1.0,-1.6),(6.6,-6.3),(6.3,-7.2),(5.2,-7.2),(0,-3.0)],WHITE,0,.6,.16,s); plate('chevron paint',[(1.0,-2.3),(1.9,-2.75),(5.6,-6.1),(4.9,-6.5)],P,.28,.2,.05,s)
        for x in (1.1,3.3): nozzle(s*x,-7.75,.5)
        dome('side light',s*7,-1.8,.8,.12,.12,.1,GREEN if s>0 else RED)
    both(side); box('drive bar',0,-7.05,0,11.4,.95,.75,GREY,.16); box('drive bar paint',0,-7.0,.4,8.4,.36,.12,P,.04); bits(21,10,(.5,5,-7.3,-6.8),.42,DARK,(.15,.35))
def centurion():
    ship(3,'Centurion','F472B6')
    ring('head',0,5.2,2.8,1.9,.62,WHITE,flat=.85); ring('head stripe',0,5.2,2.8,1.9,.17,P,z=.5); lance(0,8.1,6.6,.4,GREY); dome('sensor',0,5.2,-.1,1.75,.95,.35,E); dome('sensor hood',0,5.2,.12,1.0,.6,.4,GLASS); [strut((s*.9,5.2),(s*2.6,5.2),.22,DARK,.25,.2) for s in (1,-1)]
    hull('neck',[(3.3,.7,.5,0),(1.5,.62,.5,0),(-.6,.7,.55,0),(-2.4,1.4,.8,0)],GREY)
    for i in range(5): dome('rung',0,2.6-i*.95,.42,.8 if i%2 else .55,.24,.3,P if i%2 else DARK)
    hull('heart',[(-1.6,1.0,.6,0),(-2.8,2.9,1.0,0),(-4.4,3.1,1.1,0),(-6.2,1.7,.9,0),(-7.6,.6,.5,0)],WHITE,p=2.5); hull('heart back',[(-2.2,.4,.2,.75),(-3.6,1.4,.4,.95),(-5.2,1.2,.4,.95),(-6.6,.4,.2,.65)],P); dome('heart eye',0,-3.9,1.35,.6,.6,.25,E); nozzle(0,-7.85,.5)
    def side(s):
        nacelle(s*6,1.6,-5.6,1.25,.85,.05,WHITE,P,E,.4); lance(s*6,5.8,1.2,.4,GREY); strut((s*2.2,-3.4),(s*5.2,-1.8),1.0,WHITE,0,.5); strut((s*2.3,-4.6),(s*5.2,-4.7),.6,GREY,0,.4); nozzle(s*1.9,-6.5,.45); dome('side light',s*7.1,-.8,.4,.12,.12,.1,GREEN if s>0 else RED)
    both(side); bits(33,8,(1.5,2.6,-5.0,-2.8),.8,GREY)
def vanguard():
    ship(4,'Vanguard','34D399')
    lance(0,6.8,4.4,.42,GREY); hull('hull',[(4.9,.7,.5,0),(3.6,1.5,.85,0),(.5,1.65,1.0,0),(-2.6,1.75,1.0,0),(-4.4,2.4,1.0,0),(-6.4,2.5,1.0,0),(-7.5,1.9,.8,0)],WHITE,p=2.8); hull('hull back',[(3.9,.3,.2,.7),(2.4,.8,.4,.9),(-2.4,.85,.4,.95),(-5.6,1.2,.35,.9),(-6.7,.5,.2,.75)],P); hull('canopy',[(3.2,.2,.12,1.1),(2.4,.5,.34,1.2),(1.2,.42,.3,1.35)],GLASS)
    [box('spine light',0,-.6-i*1.0,1.34,.5,.42,.12,E,.04) for i in range(4)]
    def side(s):
        c=curve([(5.1,8.0,.1,.06),(6.2,5.4,.1,.62),(6.75,2.4,.1,.95),(6.6,-.8,.1,1.05),(5.4,-3.3,.05,1.1),(3.4,-5.2,0,1.1),(2.0,-6.0,0,.9)],7); o=tube('claw',[(s*a,b,z,r) for a,b,z,r in c],.72,WHITE); c=curve([(6.25,3.8,.62,.4),(6.7,1.6,.72,1),(6.4,-.9,.78,1),(5.2,-3.1,.74,1),(3.7,-4.5,.66,.4)],7); tube('claw paint',[(s*a,b,z,r) for a,b,z,r in c],.3,P)
        c=curve([(5.1,7.9,.1,.05),(4.6,5.4,.1,.6),(3.6,3.2,.1,.95),(2.0,1.6,.05,1),(1.0,.6,0,1)],7); tube('inner claw',[(s*a,b,z,r) for a,b,z,r in c],.42,GREY)
        box('gun bed',s*3.6,-.6,.05,4.6,.6,.4,WHITE); box('gun bed paint',s*2.6,-.6,.28,1.3,.22,.1,P,.03); lance(s*4.05,2.0,-1.4,.42,DARK,.2); hull('gun',[(.3,.3,.25,.25),(-.6,.55,.45,.25),(-1.8,.3,.25,.25)],P,s*4.05); dome('gun light',s*4.05,-.6,.72,.2,.2,.12,E); nozzle(s*1.3,-7.75,.78); dome('side light',s*7.25,.8,.3,.12,.12,.1,GREEN if s>0 else RED)
    both(side); bits(44,8,(1.2,2.0,-6.6,-4.6),.82,GREY)
def slab(s,x,y0,y1,w,h):
    hull('slab',[(y0,w*.75,h*.6,0),(y0-.8,w,h*.95,0),(y1+1,w,h,0),(y1,w*.85,h*.8,0)],WHITE,s*x,p=5); plate('slab deck',[(x-w*.55,y0-1.2),(x+w*.55,y0-1.2),(x+w*.55,y1+1.2),(x-w*.55,y1+1.2)],P,h+.02,.22,.07,s); box('slab light',s*x,(y0+y1)/2,h+.18,w*.28,(y0-y1)*.45,.1,E,.03)
    [box('hatch',s*x,y0-1.7-i*1.0,h+.15,w*.8,.12,.1,DARK,.02) for i in range(int(y0-y1-2.6))]; nozzle(s*x,y1-.12,w*.62)
def sovereign():
    ship(5,'Sovereign','A78BFA')
    lance(0,8.1,5.4,.4,GREY); hull('dart',[(6.4,.3,.3,0),(4.4,1.4,.75,0),(2.0,2.4,1.0,0),(-.4,3.2,1.05,0),(-2.6,2.6,1.05,0),(-5.2,2.7,1.0,0),(-7.3,1.9,.8,0)],WHITE,p=2.5); hull('dart back',[(5.0,.2,.15,.5),(3.0,.8,.4,.8),(.2,1.3,.45,.95),(-3,1.0,.45,1.0),(-6.4,.5,.25,.8)],P); hull('canopy',[(3.4,.2,.12,1.1),(2.6,.5,.35,1.2),(1.5,.42,.3,1.35)],GLASS); dome('core',0,-2.0,1.32,.7,.7,.25,E); ring('core ring',0,-2.0,.95,.95,.13,DARK,z=1.36)
    def side(s):
        slab(s,6.5,4.6,-7.0,1.0,.95)
        for y in (-.5,-2.7): strut((s*1.8,y),(s*5.8,y),.95,WHITE,0,.55); strut((s*3.0,y),(s*5.4,y),.3,DARK,.25,.16)
        strut((s*1.9,-6.0),(s*5.7,-4.9),.7,GREY,0,.4); nozzle(s*1.15,-7.55,.72); dome('side light',s*7.45,1,.3,.12,.12,.1,GREEN if s>0 else RED)
    both(side); bits(55,12,(1.5,2.4,-5.8,-1.0),.78,GREY)
def lancer():
    ship(6,'Lancer','38BDF8')
    both(lambda s: wing('manta',[(0,6.0,-6.2,1.15,0),(1.5,4.8,-6.4,1.1,0),(3.2,3.2,-6.3,.9,0),(4.8,2.4,-5.8,.7,0),(6.2,1.2,-4.9,.5,0),(7.1,-.6,-3.6,.22,0)],WHITE,s))
    hull('beak',[(8.1,.05,.05,.1),(6.2,.6,.5,.1),(4,1.1,.8,.2),(1.5,1.3,.9,.4),(-2,1.2,.8,.5),(-5,.8,.6,.45),(-6.6,.4,.4,.3)],P); hull('canopy',[(4.8,.2,.12,.95),(3.8,.5,.36,1.15),(2.6,.44,.3,1.4)],GLASS)
    def side(s):
        for n,(x,y) in enumerate(((2.6,.6),(4.6,.2),(3.5,-1.6),(5.4,-1.8),(2.5,-3.6),(4.5,-3.6))):
            z=.86-.09*abs(x-2)-.02*n; plate('cell',[(x,y+1.0),(x+.85,y),(x,y-1.0),(x-.85,y)],P if n%2 else DARK,z,.24,.07,s); plate('cell light',[(x,y+.45),(x+.38,y),(x,y-.45),(x-.38,y)],E,z+.12,.1,.03,s)
        c=curve([(5.2,-4.9,0,1.2),(6.3,-6.2,0,1),(7.05,-8.0,0,.1)],7); tube('tail spike',[(s*a,b,z,r) for a,b,z,r in c],.42,GREY); nozzle(s*1.5,-6.75,.66); dome('side light',s*6.7,-1.2,.35,.13,.13,.1,GREEN if s>0 else RED)
    both(side); nozzle(0,-6.9,.5); bits(66,6,(1.4,2.0,-5.4,-4.4),.85,GREY)
def titan():
    ship(7,'Titan','FB923C')
    dome('saucer',0,2.9,0,4.4,4.1,1.05,WHITE); ring('rim',0,2.9,4.25,3.95,.42,GREY,flat=.8); ring('rim paint',0,2.9,3.2,2.95,.2,P,z=.72); dome('turret',0,2.9,.85,1.5,1.5,.6,P); dome('turret eye',0,2.9,1.35,.55,.55,.25,E)
    for i in range(4): t=math.radians(90*i); strut((.7*math.cos(t),2.9+.7*math.sin(t)),(2.2*math.cos(t),2.9+2.2*math.sin(t)),.3,DARK,1.18,.3)
    for i in range(16): t=math.radians(22.5*i+11); dome('port',3.8*math.cos(t),2.9+3.5*math.sin(t),.55,.12,.12,.09,LAMP)
    hull('keel',[(-.8,1.3,.7,0),(-2.6,1.8,.9,0),(-4.4,2.5,1.0,0),(-6,1.6,.8,0),(-7.9,.25,.25,0)],WHITE,p=2.6); hull('keel back',[(-1.4,.3,.2,.65),(-3,.8,.4,.85),(-5,.8,.35,.85),(-6.6,.25,.15,.6)],P)
    def side(s):
        nacelle(s*6,-.2,-6.8,1.45,1.2,.1,WHITE,P,E,.5); lance(s*6,1.1,-.6,.4,GREY,.1); [tube('barrel',[(s*(6+d),-.9,.75),(s*(6+d),.7,.75)],.16,DARK) for d in (-.75,.75)]; strut((s*2.0,-4.7),(s*5.0,-3.6),1.4,WHITE,0,.55); strut((s*2.6,-4.5),(s*4.7,-3.7),.45,P,.22,.35); nozzle(s*1.35,-6.6,.55); dome('side light',s*7.4,-2.6,.35,.13,.13,.1,GREEN if s>0 else RED)
    both(side); bits(77,10,(1.0,1.9,-5.4,-2.4),.75,GREY)
def arrowhead():
    ship(8,'Arrowhead','2DD4BF')
    plate('head',[(-1.2,8.0),(1.2,8.0),(2.4,6.8),(3.3,5.4),(2.4,4.3),(-2.4,4.3),(-3.3,5.4),(-2.4,6.8)],WHITE,0,1.1,.4); plate('head paint',[(-1.0,7.4),(1.0,7.4),(2.2,5.9),(1.7,4.9),(-1.7,4.9),(-2.2,5.9)],P,.52,.3,.12); hull('canopy',[(6.9,.3,.15,.7),(6.2,.8,.3,.75),(5.4,.6,.25,.72)],GLASS)
    for s in (1,-1): hull('neck',[(4.6,.42,.42,0),(1.5,.5,.5,0),(-2.5,.6,.6,0)],GREY,s*1.0)
    hull('neck light',[(3.9,.22,.2,.1),(0,.3,.3,.1),(-2.4,.25,.2,.1)],E); [box('neck clamp',0,3.2-i*1.35,.1,2.9,.32,.95,WHITE if i%2 else P,.08) for i in range(4)]
    hull('dart',[(-1.6,1.0,.6,0),(-3,2.1,.95,0),(-4.6,2.0,.95,0),(-6.4,1.1,.7,0),(-8.0,.2,.2,0)],WHITE); hull('dart back',[(-2.2,.3,.2,.7),(-3.6,.95,.4,.85),(-5.4,.7,.35,.8),(-6.8,.2,.12,.5)],P)
    def side(s):
        plate('blade',[(6.6,2.4),(7.35,1.2),(7.4,-4.6),(6.4,-7.2),(5.7,-5.6),(1.6,-5.9),(1.4,-3.2),(4.6,-1.6),(5.3,.6)],WHITE,0,.55,.18,s); plate('blade paint',[(6.4,1.3),(6.85,.6),(6.85,-4.2),(6.3,-5.4),(5.9,-4.4),(5.8,-.4)],P,.26,.2,.06,s); plate('blade light',[(2.3,-3.5),(4.9,-2.1),(4.9,-2.45),(2.3,-3.85)],E,.28,.12,.03,s)
        lance(s*6.1,5.8,1.2,.42,GREY); nozzle(s*1.1,-6.2,.5); nozzle(s*4.3,-5.9,.38); nozzle(s*5.3,-5.8,.3); dome('side light',s*7.1,-1,.32,.13,.13,.1,GREEN if s>0 else RED)
    both(side); bits(88,8,(2.4,5.2,-5.2,-3.9),.28,GREY)
def colossus():
    ship(9,'Colossus','F87171')
    lance(0,8.1,5.0,.5,GREY); hull('citadel',[(6.0,.5,.4,0),(4.6,1.5,.8,0),(2.4,2.4,1.1,0),(0,3.1,1.25,0),(-3,2.9,1.2,0),(-5.6,2.7,1.1,0),(-7.4,1.8,.8,0)],WHITE,p=3.2)
    plate('citadel deck',[(0,4.8),(1.1,3.6),(1.7,.6),(1.5,-5.6),(-1.5,-5.6),(-1.7,.6),(-1.1,3.6)],P,1.18,.36,.12); plate('tower',[(0,2.6),(.8,1.6),(.8,-.6),(-.8,-.6),(-.8,1.6)],WHITE,1.5,.6,.16); hull('canopy',[(2.1,.2,.1,1.75),(1.4,.5,.25,1.8),(.6,.4,.2,1.82)],GLASS)
    for y in (3.4,-2.2,-4.4): dome('turret',0,y,1.42,.72,.72,.35,GREY); [tube('barrel',[(d,y+.3,1.62),(d,y+1.6,1.62)],.1,DARK) for d in (-.25,.25)]
    def side(s):
        slab(s,6,2.6,-7.0,1.5,1.1); lance(s*6,5.9,2.2,.42,GREY)
        for y in (.0,-3.0,-5.4): strut((s*2.2,y),(s*4.8,y),1.2,WHITE,0,.7); strut((s*2.8,y),(s*4.6,y),.35,E if y==-3 else DARK,.32,.14)
        nozzle(s*1.05,-7.65,.75); dome('side light',s*7.5,-1,.3,.13,.13,.1,GREEN if s>0 else RED)
    both(side); bits(99,14,(1.9,2.6,-6,1),1.0,GREY)
def aurora():
    ship(10,'Aurora','C084FC')
    ring('halo',0,4.0,3.9,3.55,.75,WHITE,flat=.75); ring('halo stripe',0,4.0,3.9,3.55,.2,P,z=.52); dome('star',0,4.0,0,1.65,1.65,.8,P); dome('star eye',0,4.0,.62,.75,.75,.35,E)
    for i in range(4): t=math.radians(45+90*i); strut((1.3*math.cos(t),4+1.3*math.sin(t)),(3.6*math.cos(t),4+3.3*math.sin(t)),.42,GREY,0,.3)
    hull('body',[(.6,.6,.5,0),(-.6,.8,.6,0),(-2.2,1.6,.9,0),(-5,1.7,.95,0),(-6.9,1.2,.7,0)],WHITE); hull('body back',[(-1.0,.25,.15,.6),(-2.6,.75,.4,.8),(-5,.7,.4,.85),(-6.4,.25,.15,.65)],P); nozzle(0,-7.3,.8)
    def side(s):
        plate('blade',[(6.4,1.4),(7.2,.2),(7.45,-6.4),(6.9,-8.0),(5.7,-7.0),(5.5,-.4)],WHITE,0,.75,.24,s); plate('blade paint',[(6.4,.4),(6.8,-.3),(6.95,-6),(6.5,-6.9),(6.1,-6.3),(6.0,-.3)],P,.36,.2,.06,s); plate('blade light',[(6.4,-.8),(6.55,-.8),(6.6,-5.6),(6.35,-5.6)],E,.48,.1,.02,s)
        strut((s*5.8,-1.6),(s*1.4,-4.4),1.15,WHITE,0,.5); strut((s*5.2,-1.98),(s*2.0,-4.0),.35,P,.22,.3); dome('side light',s*7.1,-3,.42,.12,.12,.1,GREEN if s>0 else RED)
    both(side); bits(111,8,(.9,1.4,-6,-2.4),.75,GREY)
for f in (valiant,spitfire,centurion,vanguard,sovereign,lancer,titan,arrowhead,colossus,aurora): f()
