"""Sculpts, textures, rigs and animates the golem, all from nothing. Facing +Y, so it faces -Z in Godot.
MONSTER_WORK=/some/folder python golem.py   (needs bpy, numpy; about a minute)"""
import bpy,bmesh,math,os,random
import numpy as np
from mathutils import Vector,Matrix,Euler,noise
W=os.environ['MONSTER_WORK'].rstrip('/')+'/'; os.makedirs(W,exist_ok=True); FPS=30; SIZE=int(os.environ.get('SIZE','2048'))
bpy.ops.wm.read_factory_settings(use_empty=True); sc=bpy.context.scene; rng=random.Random(7)
def sel(*o):
    bpy.ops.object.select_all(action='DESELECT')
    for x in o: x.select_set(True)
    bpy.context.view_layer.objects.active=o[0]
def add(me,name): o=bpy.data.objects.new(name,me); sc.collection.objects.link(o); return o

# ---------------------------------------------------------------- materials (for the bake)
def nodes(name):
    m=bpy.data.materials.new(name); m.use_nodes=True; t=m.node_tree; t.nodes.clear(); return m,t
def stone_material():
    m,t=nodes('stone'); N=t.nodes.new; L=t.links.new
    out=N('ShaderNodeOutputMaterial'); bs=N('ShaderNodeBsdfPrincipled'); L(bs.outputs[0],out.inputs[0]); geo=N('ShaderNodeNewGeometry')
    pos=N('ShaderNodeAttribute'); pos.attribute_name='rest'
    def noise_(scale,detail=8,rough=.6):
        n=N('ShaderNodeTexNoise'); n.inputs['Scale'].default_value=scale; n.inputs['Detail'].default_value=detail; n.inputs['Roughness'].default_value=rough; L(pos.outputs['Vector'],n.inputs['Vector']); return n.outputs[0]
    def ramp(v,*stops):
        r=N('ShaderNodeValToRGB'); e=r.color_ramp.elements
        while len(e)<len(stops): e.new(.5)
        for i,(p,c) in enumerate(stops): e[i].position=p; e[i].color=(*c,1) if isinstance(c,tuple) else (c,c,c,1)
        L(v,r.inputs[0]); return r.outputs[0]
    def mix(f,a,b,mode='MIX'):
        x=N('ShaderNodeMix'); x.data_type='RGBA'; x.blend_type=mode; ins=[i for i in x.inputs if i.enabled]
        for s,v in zip(ins,(f,a,b)):
            if hasattr(v,'node'): L(v,s)
            else: s.default_value=v
        return [o for o in x.outputs if o.enabled][0]
    def math_(op,a,b):
        x=N('ShaderNodeMath'); x.operation=op
        for s,v in zip(x.inputs,(a,b)):
            if hasattr(v,'node'): L(v,s)
            else: s.default_value=v
        return x.outputs[0]
    base=ramp(noise_(2.2),(.3,(.13,.135,.15)),(.5,(.27,.265,.26)),(.7,(.40,.375,.34)))
    base=mix(.45,base,ramp(noise_(18),(.35,.25),(.65,.8)),'OVERLAY')
    base=mix(math_('MULTIPLY',ramp(noise_(1.3,4),(.52,0),(.6,1)),.45),base,(.33,.22,.13,1))                      # rusty patches
    edge=ramp(geo.outputs['Pointiness'],(.5,0),(.56,1)); hollow=ramp(geo.outputs['Pointiness'],(.42,1),(.495,0))
    base=mix(math_('MULTIPLY',edge,.55),base,(.62,.59,.54,1)); base=mix(math_('MULTIPLY',hollow,.8),base,(.035,.035,.045,1))
    # glowing cracks: the borders of big cells, only where a slow noise and the "glow" attribute let them
    warp=N('ShaderNodeTexNoise'); warp.inputs['Scale'].default_value=5; L(pos.outputs['Vector'],warp.inputs['Vector'])
    wv=mix(.09,pos.outputs['Vector'],warp.outputs[1]); vo=N('ShaderNodeTexVoronoi'); vo.feature='DISTANCE_TO_EDGE'; vo.inputs['Scale'].default_value=3.4; L(wv,vo.inputs['Vector'])
    ga=N('ShaderNodeAttribute'); ga.attribute_name='glow'; where=math_('MULTIPLY',ramp(noise_(1.9,2),(.5,0),(.62,1)),ga.outputs['Fac'])
    glow=math_('MULTIPLY',ramp(vo.outputs[0],(.0,1),(.012,.7),(.032,0)),where); halo=math_('MULTIPLY',ramp(vo.outputs[0],(0,1),(.16,0)),where)
    crack=ramp(vo.outputs[0],(0,0),(.045,1)); base=mix(math_('MULTIPLY',ramp(vo.outputs[0],(0,1),(.05,0)),.75),base,(.03,.03,.035,1))
    # moss on what faces up
    sep=N('ShaderNodeSeparateXYZ'); L(geo.outputs['Normal'],sep.inputs[0]); up=math_('ADD',sep.outputs[2],math_('MULTIPLY',math_('SUBTRACT',noise_(6),.5),1.7))
    moss=math_('MULTIPLY',ramp(up,(.72,0),(.9,1)),math_('SUBTRACT',1,glow)); base=mix(moss,base,ramp(noise_(40),(.3,(.035,.07,.012)),(.7,(.17,.27,.045))))
    L(base,bs.inputs['Base Color']); L(mix(moss,ramp(noise_(9),(.3,.72),(.7,.95)),(1,1,1,1)),bs.inputs['Roughness'])
    L(math_('ADD',glow,math_('MULTIPLY',halo,.13)),bs.inputs['Emission Color']); bs.inputs['Emission Strength'].default_value=1
    h=math_('ADD',math_('MULTIPLY',crack,.9),math_('ADD',math_('MULTIPLY',noise_(24,10,.68),.55),math_('MULTIPLY',moss,math_('ADD',math_('MULTIPLY',noise_(90),.7),.3))))
    bu=N('ShaderNodeBump'); bu.inputs['Strength'].default_value=.75; bu.inputs['Distance'].default_value=.03; L(h,bu.inputs['Height']); L(bu.outputs[0],bs.inputs['Normal']); return m
def light_material(name,strength):
    m,t=nodes(name); bs=t.nodes.new('ShaderNodeBsdfPrincipled'); out=t.nodes.new('ShaderNodeOutputMaterial'); t.links.new(bs.outputs[0],out.inputs[0])
    bs.inputs['Base Color'].default_value=(.35,.4,.42,1); bs.inputs['Roughness'].default_value=.25; bs.inputs['Emission Color'].default_value=(1,1,1,1); bs.inputs['Emission Strength'].default_value=strength; return m
STONE,LIGHT,DIM=stone_material(),light_material('eyes',.9),light_material('dim',.3)   # dim: crystals and joints

# ---------------------------------------------------------------- shapes
def rock(at,size,turn=(0,0,0),n=20,square=.55):
    """A boulder: the hull of points on something between a ball and a box."""
    bm=bmesh.new(); M=Matrix.Translation(at)@Euler([math.radians(a) for a in turn]).to_matrix().to_4x4()
    for k in range(n):
        z=1-2*(k+.5)/n; a=k*2.39996+rng.uniform(-.35,.35); r=math.sqrt(1-z*z); d=Vector((r*math.cos(a),r*math.sin(a),z)); d/=(max(map(abs,d))**square); d*=rng.uniform(.88,1.05)
        bm.verts.new(M@Vector((d.x*size[0]/2,d.y*size[1]/2,d.z*size[2]/2)))
    r=bmesh.ops.convex_hull(bm,input=bm.verts); bmesh.ops.delete(bm,geom=list({g for g in r['geom_interior']+r['geom_unused'] if isinstance(g,bmesh.types.BMVert)}),context='VERTS')
    bmesh.ops.recalc_face_normals(bm,faces=bm.faces); bmesh.ops.bevel(bm,geom=bm.edges[:],offset=min(size)*.045,segments=2,affect='EDGES',profile=.6,clamp_overlap=True)
    me=bpy.data.meshes.new('r'); bm.to_mesh(me); bm.free(); return add(me,'r')
def crystal(at,way,long,thick):
    bm=bmesh.new(); bmesh.ops.create_cone(bm,cap_ends=True,segments=6,radius1=thick,radius2=thick*.72,depth=long*.7); 
    top=[v for v in bm.verts if v.co.z>0]; tip=bm.verts.new((thick*.15,0,long*.68)); cap=[f for f in bm.faces if all(v in top for v in f.verts)]; bmesh.ops.delete(bm,geom=cap,context='FACES_ONLY')
    for e in [e for e in bm.edges if e.is_boundary]: bm.faces.new((*e.verts,tip))
    bmesh.ops.recalc_face_normals(bm,faces=bm.faces); q=Vector((0,0,1)).rotation_difference(Vector(way).normalized()); bm.transform(Matrix.Translation(at)@q.to_matrix().to_4x4()); me=bpy.data.meshes.new('c'); bm.to_mesh(me); bm.free(); return me
def ball(at,size):
    bm=bmesh.new(); bmesh.ops.create_icosphere(bm,subdivisions=2,radius=1); bm.transform(Matrix.Translation(at)@Matrix.Diagonal((*size,1))); me=bpy.data.meshes.new('b'); bm.to_mesh(me); bm.free(); return me

J={'pelvis':(0,0,1.12),'chest':(0,-.02,1.38),'head':(0,.36,2.16)}
PARENT={'pelvis':None,'chest':'pelvis','head':'chest'}
for s,x in (('l',-1),('r',1)):
    J.update({'arm_'+s:(x*.6,.02,1.98),'fore_'+s:(x*.86,.02,1.42),'fist_'+s:(x*.9,.14,.86),'thigh_'+s:(x*.34,0,1.08),'shin_'+s:(x*.38,.05,.6),'foot_'+s:(x*.4,0,.17)})
    PARENT.update({'arm_'+s:'chest','fore_'+s:'arm_'+s,'fist_'+s:'fore_'+s,'thigh_'+s:'pelvis','shin_'+s:'thigh_'+s,'foot_'+s:'shin_'+s})
J={k:Vector(v) for k,v in J.items()}; ORDER=list(J)
R,G={},{}   # rocks and glowing bits of each bone
R['pelvis']=[((0,0,1.1),(.72,.56,.42),(0,0,8)),((0,.2,1.0),(.36,.26,.36),(20,0,0)),((0,-.22,1.08),(.44,.3,.4),(-10,0,0))]
R['chest']=[((0,0,1.78),(1.3,.86,.94),(-6,0,0),30),((-.3,.32,1.86),(.62,.36,.56),(-8,6,8)),((.31,.32,1.88),(.62,.36,.54),(-8,-8,-8)),((0,.27,1.45),(.62,.42,.36),(8,0,0)),
    ((-.26,-.3,2.12),(.66,.56,.5),(12,14,0)),((.3,-.28,2.1),(.62,.5,.5),(8,-16,10)),((0,-.12,2.24),(.5,.5,.34),(0,0,30)),((-.52,.02,1.52),(.36,.5,.42),(0,20,0)),((.52,.0,1.5),(.36,.5,.44),(0,-20,0))]
R['head']=[((0,.46,2.3),(.46,.46,.4),(0,0,0),22),((0,.64,2.41),(.5,.2,.15),(-14,0,0)),((0,.58,2.11),(.38,.32,.17),(6,0,0)),((-.2,.48,2.24),(.14,.3,.3),(0,0,6)),((.2,.48,2.24),(.14,.3,.3),(0,0,-6)),((0,.68,2.27),(.1,.12,.18),(0,0,0))]
G['head']=[ball((x*.105,.662,2.29),(.052,.045,.03)) for x in (-1,1)]
G['chest']=[crystal((-.36,-.46,2.28),(-.35,-.75,1),.62,.1),crystal((-.12,-.52,2.32),(-.05,-.9,1),.48,.075),crystal((-.5,-.34,2.24),(-.9,-.5,1),.4,.07),crystal((.38,-.48,2.2),(.5,-1,.9),.36,.06),ball((0,.0,1.33),(.2,.18,.13))]
for s,x in (('l',-1),('r',1)):
    b=1.08 if s=='r' else 1.0; near=lambda l,z:[((p[0]-x*.12,p[1],p[2]+z),*rest) for p,*rest in l]
    R['arm_'+s]=[((x*.86,0,2.12),(.66*b,.68,.6*b),(0,x*14,0),24),((x*.98,-.04,2.36),(.4,.44,.26),(0,x*24,20)),((x*.92,.02,1.72),(.42,.44,.52),(0,x*6,0))]
    R['fore_'+s]=[((x*1.0,.05,1.12),(.56*b,.58*b,.6),(8,0,x*10),24),((x*1.16,.0,1.24),(.3,.46,.44),(0,x*12,0)),((x*1.0,-.18,1.34),(.32,.26,.3),(20,0,0))]
    R['fist_'+s]=[((x*1.02,.16,.62),(.52*b,.54*b,.44),(0,0,0),22)]+[((x*(.86+.125*k),.4,.52+.02*(k%2)),(.135,.24,.26),(-14,0,rng.uniform(-8,8)),14) for k in range(4)]+[((x*.76,.26,.58),(.16,.34,.2),(0,0,-x*20),14)]
    R['arm_'+s]=near(R['arm_'+s],-.06); R['fore_'+s]=near(R['fore_'+s],.07); R['fist_'+s]=near(R['fist_'+s],.12)
    R['thigh_'+s]=[((x*.36,0,.88),(.46,.5,.52),(0,x*4,0))]
    R['shin_'+s]=[((x*.4,.02,.42),(.44,.46,.44),(0,0,x*10)),((x*.4,.2,.58),(.3,.18,.26),(-12,0,0))]
    R['foot_'+s]=[((x*.41,.09,.15),(.5,.62,.3),(0,0,-x*8),22)]+[((x*(.27+.14*k),.38,.1),(.16,.2,.2),(0,0,0),14) for k in range(3)]
    G['arm_'+s]=[ball((x*.6,.02,1.98),(.13,.16,.14))]; G['fore_'+s]=[ball((x*.86,.03,1.47),(.1,.12,.12))]; G['fist_'+s]=[ball((x*.89,.1,.92),(.11,.12,.09))]
    G['shin_'+s]=[ball((x*.38,.03,.63),(.1,.11,.1))]; G['thigh_'+s]=[ball((x*.33,0,1.08),(.13,.16,.11))]
CRACKS={'chest':1,'arm_l':.8,'arm_r':.8,'fore_l':1,'fore_r':1,'fist_l':1,'fist_r':1,'head':.5,'shin_l':.5,'shin_r':.5}
BUDGET={'chest':1500,'head':900,'fist_l':900,'fist_r':900,'arm_l':620,'arm_r':620,'fore_l':520,'fore_r':520,'foot_l':420,'foot_r':420,'pelvis':300}
highs,lows=[],[]
for i,b in enumerate(ORDER):
    rocks=[rock(*r) for r in R[b]]; sel(*rocks); bpy.ops.object.join(); hi=bpy.context.object; hi.name='hi_'+b
    m=hi.modifiers.new('v','REMESH'); m.mode='VOXEL'; m.voxel_size=.0095; m.use_smooth_shade=True; bpy.ops.object.modifier_apply(modifier='v')
    n=len(hi.data.vertices); co=np.empty(n*3); no=np.empty(n*3); hi.data.vertices.foreach_get('co',co); hi.data.vertices.foreach_get('normal',no); co=co.reshape(-1,3); no=no.reshape(-1,3)
    d=np.array([noise.fractal(Vector(p)*3.1,.9,2.1,5)*.017+noise.ridged_multi_fractal(Vector(p)*2.2,.9,2.0,4,1.0,2.0)*-.006 for p in co]); hi.data.vertices.foreach_set('co',(co+no*d[:,None]).ravel()); hi.data.update()
    lo=hi.copy(); lo.data=hi.data.copy(); lo.name='lo_'+b; sc.collection.objects.link(lo); sel(lo)
    tri=sum(len(p.vertices)-2 for p in lo.data.polygons); m=lo.modifiers.new('d','DECIMATE'); m.ratio=BUDGET.get(b,340)/tri; bpy.ops.object.modifier_apply(modifier='d')
    for o in (hi,lo):
        o.data.materials.clear(); o.data.materials.append(STONE if o is hi else LIGHT); 
        for me in G.get(b,[]):
            x=add(me.copy(),'g'); x.data.materials.append(LIGHT if b=='head' else DIM); sel(o,x); bpy.ops.object.join()
        for p in o.data.polygons: p.use_smooth=True
        me=o.data; a=me.attributes.new('rest','FLOAT_VECTOR','POINT'); v=np.empty(len(me.vertices)*3,np.float32); me.vertices.foreach_get('co',v); a.data.foreach_set('vector',v)
        a=me.attributes.new('glow','FLOAT','POINT'); a.data.foreach_set('value',[CRACKS.get(b,0)]*len(me.vertices)); o.location.x=i*4
    g=lo.vertex_groups.new(name=b); g.add(range(len(lo.data.vertices)),1,'REPLACE'); highs.append(hi); lows.append(lo)
sel(*lows); bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.uv.smart_project(angle_limit=math.radians(62),island_margin=.003,area_weight=.3); bpy.ops.object.mode_set(mode='OBJECT')
print('LOW tris',sum(sum(len(p.vertices)-2 for p in o.data.polygons) for o in lows),'HIGH verts',sum(len(o.data.vertices) for o in highs))

# ---------------------------------------------------------------- bake
sc.render.engine='CYCLES'; sc.cycles.device='CPU'; bake=sc.render.bake; bake.use_selected_to_active=True; bake.cage_extrusion=.035; bake.max_ray_distance=.09; bake.margin=8; sc.world=bpy.data.worlds.new('w')
low_m,t=nodes('golem'); bs=t.nodes.new('ShaderNodeBsdfPrincipled'); out=t.nodes.new('ShaderNodeOutputMaterial'); t.links.new(bs.outputs[0],out.inputs[0]); tex=t.nodes.new('ShaderNodeTexImage'); t.nodes.active=tex
for o in lows: o.data.materials.clear(); o.data.materials.append(low_m)
def run(kind,samples,colour=False,size=SIZE,**k):
    im=bpy.data.images.new(kind,size,size,alpha=False,is_data=not colour); tex.image=im; sc.cycles.samples=samples; bake.use_clear=True
    for i,(h,l) in enumerate(zip(highs,lows)): sel(l,h); bake.use_clear=i==0; bpy.ops.object.bake(type=kind,use_clear=i==0,**k)
    a=np.empty(size*size*4,np.float32); im.pixels.foreach_get(a); return a.reshape(size,size,4)
def save(a,name,colour,q=92):
    im=bpy.data.images.new(name,a.shape[1],a.shape[0],alpha=False,is_data=not colour); im.pixels.foreach_set(np.clip(a,0,1).astype(np.float32).ravel()); im.file_format='JPEG'; im.filepath_raw=W+name+'.jpg'; im.save(quality=q); return bpy.data.images.load(W+name+'.jpg')
bake.use_pass_direct=bake.use_pass_indirect=False; bake.use_pass_color=True
col=run('DIFFUSE',4,True); ao=run('AO',24,size=SIZE//2).repeat(2,0).repeat(2,1); nor=run('NORMAL',4); emi=run('EMIT',4); rou=run('ROUGHNESS',2,size=SIZE//2)
col[...,:3]*=.35+.65*ao[...,:1]; col=save(col,'golem_albedo',True); nor=save(nor,'golem_normal',False,94); emi=save(emi[::2,::2],'golem_glow',False); print('BAKED')
def img(i,data): 
    x=t.nodes.new('ShaderNodeTexImage'); x.image=i
    if data: i.colorspace_settings.name='Non-Color'
    return x.outputs[0]
t.nodes.remove(tex); L=t.links.new; L(img(col,False),bs.inputs['Base Color']); nm=t.nodes.new('ShaderNodeNormalMap'); L(img(nor,True),nm.inputs['Color']); L(nm.outputs[0],bs.inputs['Normal']); L(img(emi,False),bs.inputs['Emission Color']); bs.inputs['Emission Strength'].default_value=1; bs.inputs['Roughness'].default_value=.92; bs.inputs['Metallic'].default_value=0
for o in highs: bpy.data.objects.remove(o)
for o in lows: o.location.x=0
sel(*lows); bpy.ops.object.transform_apply(location=True); bpy.ops.object.join(); body=bpy.context.object; body.name='Golem'
for a in ('rest','glow'): body.data.attributes.remove(body.data.attributes[a])

# ---------------------------------------------------------------- skeleton: every bone lies along +Y, so a pose is a plain turn about the world's axes
ar=bpy.data.armatures.new('GolemRig'); rig=add(ar,'GolemRig'); sel(rig); bpy.ops.object.mode_set(mode='EDIT')
for b in ORDER:
    e=ar.edit_bones.new(b); e.head=J[b]; e.tail=J[b]+Vector((0,.2,0)); e.roll=0
    if PARENT[b]: e.parent=ar.edit_bones[PARENT[b]]
bpy.ops.object.mode_set(mode='OBJECT'); body.parent=rig; body.modifiers.new('a','ARMATURE').object=rig
verts={b:np.array([v.co-J[b] for v in body.data.vertices if v.groups[0].group==body.vertex_groups[b].index]) for b in ORDER}
E=lambda x=0,y=0,z=0:Euler((x,y,z)).to_matrix()
def fk(hip,T,feet=None):
    """hip: where the pelvis is; T: turns about the world's axes relative to the parent; feet: where the ankles go."""
    P={}
    for b in ORDER:
        p=PARENT[b]; r=T.get(b,E())
        if p is None: P[b]=(Vector(hip),r); continue
        at=P[p][0]+P[p][1]@(J[b]-J[p]); P[b]=(at,P[p][1]@r)
    for s in 'lr' if feet else '':
        h=P['pelvis'][0]+P['pelvis'][1]@(J['thigh_'+s]-J['pelvis']); goal,pitch=feet[s]; d=Vector(goal)-h; u,v=J['shin_'+s]-J['thigh_'+s],J['foot_'+s]-J['shin_'+s]; a,b,c=u.length,v.length,min(d.length,u.length+v.length-.004); d=d.normalized()*c
        k=math.acos(max(-1,min(1,(a*a+c*c-b*b)/(2*a*c)))); side=Vector((1,0,0)); fwd=Matrix.Rotation(k,3,side)@d.normalized(); knee=h+fwd*a; ank=h+d
        P['thigh_'+s]=(h,u.rotation_difference(knee-h).to_matrix()); P['shin_'+s]=(knee,v.rotation_difference(ank-knee).to_matrix()); P['foot_'+s]=(ank,E(pitch))
    return P
def lowest(P): return min((np.array(P[b][1])@verts[b].T)[2].min()+P[b][0].z for b in ORDER)
def write(name,frames):
    act=bpy.data.actions.new(name); act.use_fake_user=True; slot=act.slots.new(id_type='OBJECT',name='GolemRig'); cb=act.layers.new('L').strips.new(type='KEYFRAME').channelbag(slot,ensure=True); n=len(frames)
    for b in ORDER:
        q=np.empty((n,4)); l=np.empty((n,3)); last=None; p=PARENT[b]
        for i,P in enumerate(frames):
            at,r=P[b]; off=J[b]-(J[p] if p else Vector())
            if p: pat,pr=P[p]; r=pr.transposed()@r; at=pr.transposed()@(at-pat)
            x=r.to_quaternion(); 
            if last and x.dot(last)<0: x.negate()
            last=x; q[i]=x[:]; l[i]=(at-off)[:]
        for path,v in (('rotation_quaternion',q),('location',l)):
            if path=='location' and np.abs(v).max()<1e-4: continue
            for k in range(v.shape[1]):
                c=cb.fcurves.new('pose.bones["%s"].%s'%(b,path),index=k); c.keyframe_points.add(n); co=np.empty(2*n); co[::2]=np.arange(n); co[1::2]=v[:,k]; c.keyframe_points.foreach_set('co',co); c.keyframe_points.foreach_set('interpolation',[1]*n); c.update()
    print('%-8s %3d frames, lowest %.3f'%(name,n,min(map(lowest,frames))))
ez=lambda x:x*x*(3-2*x)
def keys(t,*ks):
    """Eased between (time, value...) rows; a value may be a tuple."""
    if t<=ks[0][0]: return ks[0][1]
    for (a,x),(b,y) in zip(ks,ks[1:]):
        if t<=b: f=ez((t-a)/(b-a)); return tuple(p+(q-p)*f for p,q in zip(x,y)) if isinstance(x,tuple) else x+(y-x)*f
    return ks[-1][1]
ANK={s:J['foot_'+s] for s in 'lr'}; WIDE={'l':Vector((-.06,-.05,0)),'r':Vector((.06,.09,0))}
REST_ARM={'l':(.18,.12,0),'r':(.18,-.12,0)}
def idle(t,T=3.2):
    w=t/T*2*math.pi; b=math.sin(w); T_={'chest':E(-.13+.035*b,0,.03*math.sin(w+1)),'head':E(.09-.03*b,0,.10*math.sin(w+.6)),'pelvis':E(0,.015*b,0)}
    for s,x in (('l',-1),('r',1)): T_['arm_'+s]=E(.12+.05*math.sin(w-.8),x*(-.10-.03*b),0); T_['fore_'+s]=E(.30+.04*b); T_['fist_'+s]=E(-.12)
    return (0,-.02,1.05+.014*b),T_,{s:(ANK[s]+WIDE[s],0) for s in 'lr'}
def walk(t,T=.9,speed=2.0):
    p=t/T; w=2*math.pi*p; sw=math.sin(w); stance=.6; reach=speed*T*stance/2; feet={}
    for s,ph in (('l',0),('r',.5)):
        u=(p+ph)%1
        if u<stance: f=u/stance; y,z,a=reach*(1-2*f),0,keys(f,(0,.16),(.15,0.),(.8,0.),(1,-.3))
        else: f=(u-stance)/(1-stance); y,z,a=-reach+2*reach*ez(f),.2*math.sin(math.pi*f)**.8,keys(f,(0,-.3),(.4,-.35),(1,.16))
        feet[s]=(ANK[s]+Vector((0,y,z+max(0,-a)*.3+max(0,a)*.05)),a)
    c=math.cos(w-math.pi*.3); drop=abs(math.sin(w-.6)); T_={'pelvis':E(-.06,.05*c,-.22*c),'chest':E(-.2-.03*drop,-.09*c,.42*c),'head':E(.2,.03*c,-.18*c)}
    for s,x in (('l',-1),('r',1)): k=-x*c; T_['arm_'+s]=E(.12-.55*k*-1 if 0 else .12+.5*k,x*-.12,0); T_['fore_'+s]=E(.42+.22*k); T_['fist_'+s]=E(-.1)
    return (.045*-c,0,1.0+.045*drop),T_,feet
def attack(t):
    # both fists up (0.55 s), down on the ground, a beat, and back
    ch=keys(t,(0,-.13),(.42,.32),(.5,.34),(.62,-.95),(.85,-.9),(1.2,-.13)); up=keys(t,(0,.12),(.42,2.75),(.5,2.85),(.62,1.05),(.85,1.0),(1.2,.12)); el=keys(t,(0,.3),(.42,.75),(.5,.8),(.62,.12),(.85,.15),(1.2,.3))
    hz=keys(t,(0,1.05),(.42,1.08),(.5,1.08),(.62,.8),(.85,.82),(1.2,1.05)); hy=keys(t,(0,-.02),(.42,-.12),(.62,.16),(.85,.15),(1.2,-.02))
    T_={'chest':E(ch),'pelvis':E(ch*.25),'head':E(keys(t,(0,.09),(.42,-.15),(.62,.75),(.85,.7),(1.2,.09)))}
    for s,x in (('l',-1),('r',1)): T_['arm_'+s]=E(up,x*keys(t,(0,-.1),(.42,.12),(.62,.1),(1.2,-.1)),0); T_['fore_'+s]=E(el); T_['fist_'+s]=E(keys(t,(0,-.12),(.42,-.35),(.62,.1),(1.2,-.12)))
    return (0,hy,hz),T_,{s:(ANK[s]+WIDE[s],0) for s in 'lr'}
def hit(t):
    k=keys(t,(0,0.),(.09,1.),(.2,.8),(.45,0.)); h,T_,f=idle(0); T_['chest']=E(-.13+.42*k,.1*k,.34*k); T_['head']=E(.09+.3*k,0,-.3*k)
    for s,x in (('l',-1),('r',1)): T_['arm_'+s]=E(.12-.35*k,x*(-.10-.45*k),0); T_['fore_'+s]=E(.3+.5*k)
    return (0,-.02-.13*k,1.05-.05*k),T_,f
def settled(P): # never through the floor
    l=lowest(P); return {b:(a+Vector((0,0,-l)),r) for b,(a,r) in P.items()} if l<0 else P
def clip(f,T): return [settled(fk(*f(i/FPS))) for i in range(round(T*FPS)+1)]
write('idle',clip(idle,3.2)); write('walk',clip(walk,.9)); write('attack',clip(attack,1.2)); write('hit',clip(hit,.45))
hull={b:v[v[:,2]+J[b].z<2.4] if b=='chest' else v for b,v in verts.items()}   # his crystals dig in
def crumble(T=1.8,sub=8):
    """The light goes out and every piece falls, bounces and rolls by itself."""
    P=fk(*hit(.12)); r2=random.Random(3); S={}
    for b,(a,r) in P.items():
        out=Vector((a.x*.9+r2.uniform(-.3,.3),a.y*.8+r2.uniform(-.35,.45),0)); c=Vector(verts[b].mean(0)); S[b]=[a+r@c,r,out*(.5+a.z*.45)+Vector((0,0,r2.uniform(.2,.9))),Vector((r2.uniform(-2,2),r2.uniform(-2,2),r2.uniform(-1,1)))*(1+.3*a.z),c,.02+.10*(a.z<.7)+.06*r2.random()*(b!='head')]
    frames=[]
    for i in range(round(T*FPS)+1):
        frames.append({b:(p-r@c,r.copy()) for b,(p,r,v,w,c,_) in S.items()})
        for k in range(sub):
            dt=1/FPS/sub; t=i/FPS+k*dt
            for b,q in S.items():
                if t<q[5]: continue
                q[2].z-=11*dt; q[0]=q[0]+q[2]*dt
                if q[3].length>1e-3: q[1]=Matrix.Rotation(q[3].length*dt,3,q[3])@q[1]
                low=(np.array(q[1])@(hull[b]-np.array(q[4])).T); j=low[2].argmin(); under=q[0].z+low[2][j]
                if under<0:
                    q[0].z-=under; arm=Vector(low[:,j]); 
                    if q[2].z<0: q[2].z*=-.24
                    q[2].x*=.93; q[2].y*=.93; q[3]=q[3]*.9+Vector((arm.y,-arm.x,0))*-(.9 if q[2].length>.25 or t<1.2 else .3)*.9
                    if t>1.25: q[2]*=.8; q[3]*=.8
    return frames
fr=crumble(); write('die',fr); write('rise',[fr[round(len(fr)*.72*(1-ez(i/30)))] for i in range(30)]+[fk(*idle(0))])
sc.render.fps=FPS; rig.animation_data_create(); bpy.ops.wm.save_as_mainfile(filepath=W+'golem.blend')
sel(rig,body); bpy.ops.export_scene.gltf(filepath=W+'golem.glb',use_selection=True,export_animation_mode='ACTIONS',export_force_sampling=False,export_optimize_animation_size=True,export_image_format='AUTO',export_yup=True,export_morph=False)
print('GLB %.2f MB'%(os.path.getsize(W+'golem.glb')/1e6),[a.name for a in bpy.data.actions])
