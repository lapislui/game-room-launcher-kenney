import bpy,glob,math,sys,os
import numpy as np
from mathutils import Vector,Matrix,Quaternion
from PIL import Image,ImageEnhance
S=os.environ['HERO_WORK'].rstrip('/')+'/'; X=S+'packs/'; FPS=30
bpy.ops.wm.open_mainfile(filepath=S+'body.blend')
sc=bpy.context.scene; sc.render.fps=FPS
rig=bpy.data.objects['Human.rig']; meshes=[o for o in bpy.data.objects if o.type=='MESH']; body=bpy.data.objects['Human']
bpy.context.view_layer.objects.active=body; body.shape_key_add(name='mix',from_mix=True)
mixed=[k.co.copy() for k in body.data.shape_keys.key_blocks['mix'].data]; body.shape_key_clear()
for v,c in zip(body.data.vertices,mixed): v.co=c
for o in meshes:
    bpy.ops.object.select_all(action='DESELECT'); o.select_set(True); bpy.context.view_layer.objects.active=o
    if o.data.shape_keys: o.shape_key_clear()
    for m in list(o.modifiers):
        if m.type!='ARMATURE': bpy.ops.object.modifier_apply(modifier=m.name)
# ---- a slightly bigger head reads better from behind (stylised)
HS=1.1; piv=rig.data.bones['neck_01'].head_local.copy()
for o in meshes:
    g=o.vertex_groups.get('head')
    if not g: continue
    for v in o.data.vertices:
        w=sum(x.weight for x in v.groups if x.group==g.index); tot=sum(x.weight for x in v.groups if o.vertex_groups[x.group].name in rig.data.bones) or 1
        v.co=v.co.lerp(piv+(v.co-piv)*HS,w/tot)
bpy.context.view_layer.objects.active=rig; bpy.ops.object.mode_set(mode='EDIT'); e=rig.data.edit_bones['head']
e.head=piv+(e.head-piv)*(1+(HS-1)*.5); e.tail=piv+(e.tail-piv)*HS; bpy.ops.object.mode_set(mode='OBJECT')
# ---- materials: one plain glTF material per part, textures cleaned up
def f(p): return glob.glob(X+p,recursive=True)[0]
def tex(src,out,size,sat=1.0,con=1.0,mul=None,ao=None):
    im=Image.open(src); a=im.getchannel('A') if im.mode=='RGBA' else None; im=im.convert('RGB').resize((size,size),Image.LANCZOS)
    if ao: im=Image.fromarray((np.asarray(im)*(.35+.65*np.asarray(Image.open(ao).convert('L').resize((size,size)))[...,None]/255.)).astype('uint8'))
    im=ImageEnhance.Contrast(ImageEnhance.Color(im).enhance(sat)).enhance(con)
    if mul: im=Image.fromarray(np.clip(np.asarray(im)*np.array(mul),0,255).astype('uint8'))
    if out.endswith('png') and a: im.putalpha(a.resize((size,size)))
    im.save(S+'tex/'+out,quality=90); return S+'tex/'+out
def mat(name,col,rough,nor=None,alpha=False,spec=.5):
    m=bpy.data.materials.new(name); m.use_nodes=True; n=m.node_tree; b=next(x for x in n.nodes if x.type=='BSDF_PRINCIPLED'); b.inputs['Roughness'].default_value=rough
    t=n.nodes.new('ShaderNodeTexImage'); t.image=bpy.data.images.load(col); n.links.new(t.outputs[0],b.inputs['Base Color'])
    if alpha: n.links.new(t.outputs[1],b.inputs['Alpha'])
    if nor:
        q=n.nodes.new('ShaderNodeTexImage'); q.image=bpy.data.images.load(nor); q.image.colorspace_settings.name='Non-Color'; k=n.nodes.new('ShaderNodeNormalMap'); n.links.new(q.outputs[0],k.inputs[1]); n.links.new(k.outputs[0],b.inputs['Normal'])
    m.use_backface_culling=True; return m
suit=f('sys/clothes/male_casualsuit05/*diffuse*.png')
M={'Human':mat('skin',tex(f('sys/skins/young_caucasian_male2/*diffuse2.png'),'skin.jpg',1024,1.12,1.0,(1.08,1.0,.93)),.7),
 'hair':mat('hair',tex(f('hair01/hair/culturalibre_hair_05/*.png'),'hair.jpg',1024,1.35,1.0,(1.2,1.2,1.15)),.88),
 'eyebrow':mat('brows',tex(f('sys/eyebrows/eyebrow008/*.png'),'brows.png',256),.9,alpha=True),
 'low-poly':mat('eyes',tex(f('sys/eyes/materials/bluegreen_eye.png'),'eyes.jpg',512,1.25),.12),
 'casualsuit':mat('outfit',tex(suit,'outfit.jpg',2048,1.4,1.05,(1.4,1.4,1.4),ao=f('sys/clothes/male_casualsuit05/*ao*.png')),.85,tex(f('sys/clothes/male_casualsuit05/*normal*.png'),'outfit_n.png',1024)),
 'shoes':mat('shoes',tex(f('sys/clothes/shoes01/*diffuse*.png'),'shoes.jpg',512,1.15),.6,tex(f('sys/clothes/shoes01/*normal*.png'),'shoes_n.png',512))}
for o in meshes:
    k=[x for x in M if x!='Human' and x in o.name] or ['Human']; o.data.materials.clear(); o.data.materials.append(M[k[0]])
    for p in o.data.polygons: p.material_index=0; p.use_smooth=True
    while len(o.data.uv_layers)>1: o.data.uv_layers.remove(o.data.uv_layers[-1])
    o.data.uv_layers[0].name='UVMap'
    for g in list(o.vertex_groups):
        if g.name not in rig.data.bones: o.vertex_groups.remove(g)
bpy.ops.object.select_all(action='DESELECT')
for o in meshes: o.select_set(True)
bpy.context.view_layer.objects.active=body; bpy.ops.object.join(); body.name='Hero'; rig.name='HeroRig'
bpy.ops.object.vertex_group_limit_total(group_select_mode='ALL',limit=4); bpy.ops.object.vertex_group_normalize_all(group_select_mode='ALL',lock_active=False)
bpy.context.view_layer.update()
zs=[v.co.z for v in body.data.vertices]; print('HERO tris',sum(len(p.vertices)-2 for p in body.data.polygons),'z',min(zs),max(zs))
# ---- retarget
B=rig.data.bones; order=[b.name for b in B if b.name!='Root']; assert all(B[n].parent is None or B[n].parent.name=='Root' or order.index(B[n].parent.name)<order.index(n) for n in order)
D1={'pelvis':'hips','spine_01':'spine.001','spine_02':'spine.002','spine_03':'spine.003','neck_01':'neck','head':'head'}
for s in 'lr':
    for a,b in {'clavicle':'shoulder','upperarm':'upper_arm','lowerarm':'forearm','hand':'hand','thigh':'thigh','calf':'shin','foot':'foot','ball':'toe'}.items(): D1[a+'_'+s]=b+'.'+s.upper()
    for a in 'index middle pinky ring thumb'.split():
        for i in '123': D1['%s_0%s_%s'%(a,i,s)]=('' if a=='thumb' else 'f_')+'%s.0%s.%s'%(a,i,s.upper())
D1={k:'DEF-'+v for k,v in D1.items()}; D2={k:('Head' if k=='head' else k) for k in order}
def child(n):
    p,_,s=n.rpartition('_')
    if p in('upperarm','lowerarm','hand','thigh','calf'): return {'upperarm':'lowerarm','lowerarm':'hand','hand':'middle_01','thigh':'calf','calf':'foot'}[p]+'_'+s
    if p.endswith('_01'): return p[:-1]+'2_'+s
    if p.endswith('_02'): return p[:-1]+'3_'+s
def frame(d,a):
    d=d.normalized(); z=d.cross(a).normalized(); y=z.cross(d); return Matrix((d,y,z)).transposed()
def aligns(src,D):
    H=lambda n:src.data.bones[D[n]].head_local; T=lambda n:B[n].head_local; A={}
    for n in order:
        c=child(n); s=n[-1]
        if c and (n.startswith('hand') or n[:-5] in('index','middle','ring','pinky')):
            A[n]=frame(H(c)-H(n),H('pinky_01_'+s)-H('index_01_'+s)) @ frame(T(c)-T(n),T('pinky_01_'+s)-T('index_01_'+s)).transposed()
        elif c: A[n]=(T(c)-T(n)).rotation_difference(H(c)-H(n)).to_matrix()
        elif n[:-5] in('index','middle','ring','pinky','thumb'): A[n]=A[B[n].parent.name]
        else: A[n]=Matrix.Identity(3)
    return A
REST={n:B[n].matrix_local.to_3x3() for n in order}; HEAD={n:B[n].head_local.copy() for n in order}
REL={n:(B[n].parent.matrix_local.inverted()@B[n].matrix_local) for n in order}
STR=[]
def write(name,frames):
    """frames: [(pelvis head Vector, {bone: world 3x3})]"""
    act=bpy.data.actions.new(name); act.use_fake_user=True; slot=act.slots.new(id_type='OBJECT',name='HeroRig'); st=act.layers.new('L').strips.new(type='KEYFRAME'); cb=st.channelbag(slot,ensure=True)
    n=len(frames); t=np.arange(n,dtype=float); Q={b:np.zeros((n,4)) for b in order}; P=np.zeros((n,3)); pq={}; ank=[]
    for i,(ph,W) in enumerate(frames):
        pose={'Root':B['Root'].matrix_local.copy()}
        for b in order:
            base=pose[B[b].parent.name]@REL[b]; m=W[b].to_4x4(); m.translation=ph if b=='pelvis' else base.translation; pose[b]=m; l=base.inverted()@m; q=l.to_quaternion()
            if b in pq and q.dot(pq[b])<0: q.negate()
            pq[b]=q; Q[b][i]=q[:]
            if b=='pelvis': P[i]=l.translation[:]
        ank.append([pose['ball_l'].translation[:],pose['ball_r'].translation[:],pose['foot_l'].translation[:]])
    def fc(path,ix,v):
        c=cb.fcurves.new(path,index=ix); c.keyframe_points.add(n); co=np.empty(2*n); co[::2]=t; co[1::2]=v; c.keyframe_points.foreach_set('co',co); c.keyframe_points.foreach_set('interpolation',[1]*n); c.update()
    for b in order:
        for k in range(4): fc('pose.bones["%s"].rotation_quaternion'%b,k,Q[b][:,k])
    for k in range(3): fc('pose.bones["pelvis"].location',k,P[:,k])
    ank=np.array(ank); STR.append((name,ank,n)); v=np.diff(ank[:,0,1])*FPS; z=ank[:-1,0,2]; g=v[z<z.min()+.02]
    print('%-14s %3d f  hip %.2f  lowest toe %.3f  ground speed %.2f'%(name,n,frames[0][0].z,ank[:,:2,2].min(),np.median(g) if len(g) else 0))
C1={'A_TPose':None,'Idle_Loop':'idle','Walk_Loop':'walk','Jog_Fwd_Loop':'jog','Sprint_Loop':'sprint','Crouch_Idle_Loop':'crouch_idle','Crouch_Fwd_Loop':'crouch_walk','Swim_Fwd_Loop':'swim','Swim_Idle_Loop':'swim_idle','Sitting_Idle_Loop':'sit','Jump_Start':'jump','Jump_Loop':'fall','Jump_Land':'land','Spell_Simple_Idle_Loop':'cast_hold','Spell_Simple_Shoot':'cast','Punch_Cross':'punch','PickUp_Table':'pickup','Dance_Loop':'dance','Driving_Loop':'drive','Hit_Chest':'hurt'}
C2={'Slide_Loop':'slide','ClimbUp_1m_RM':'mantle','OverhandThrow':'throw'}
def relax(fr):
    """The pack's idle is a fighting stance: stand taller, feet closer, face forward."""
    yaw=lambda n:sum(math.atan2(f.x,-f.y) for f in ((W[n]@REST[n].inverted()@Vector((0,-1,0))) for _,W in fr))/len(fr)
    pit=lambda n:sum(math.asin(max(-1,min(1,f.z))) for f in ((W[n]@REST[n].inverted()@Vector((0,-1,0))) for _,W in fr))/len(fr)
    hy,hp=yaw('head'),pit('head'); py,sy=yaw('pelvis'),yaw('spine_03'); sp=pit('spine_03'); print('idle yaw head %.2f pelvis %.2f chest %.2f, pitch head %.2f chest %.2f'%(hy,py,sy,hp,sp))
    Z=lambda a:Matrix.Rotation(a,3,'Z'); XR=lambda a:Matrix.Rotation(a,3,'X'); out=[]
    for ph,W in fr:
        N=dict(W); fix=XR(sp*.7)@Z(-sy)
        for n in order:
            top=n.startswith(('spine','clavicle','upperarm','lowerarm','hand','index','middle','ring','pinky','thumb'))
            if top: N[n]=fix@W[n]
            elif n in('neck_01','head'): N[n]=XR(hp*.95 if n=='head' else hp*.6)@Z(-hy)@W[n]
            elif n=='pelvis': N[n]=Z(-py)@W[n]
            elif n[:-2] in('thigh','calf'):
                k=n[:-2]; d=(W[n]@REST[n].inverted())@(HEAD[child(n)]-HEAD[n]); want=Vector((d.x*.35,d.y*.4,d.z)); N[n]=d.rotation_difference(want).to_matrix()@W[n]
            elif n[:-2] in('foot','ball'): 
                f=W['foot_'+n[-1]]@REST['foot_'+n[-1]].inverted()@Vector((0,-1,0)); a=math.atan2(f.x,-f.y); N[n]=Z(-a*.6)@W[n]
        low=0
        for s in 'lr':
            t=(N['thigh_'+s]@REST['thigh_'+s].inverted()@(HEAD['calf_'+s]-HEAD['thigh_'+s])).z+(N['calf_'+s]@REST['calf_'+s].inverted()@(HEAD['foot_'+s]-HEAD['calf_'+s])).z
            low=min(low,t)
        hip=(N['pelvis']@REST['pelvis'].inverted()@(HEAD['thigh_l']-HEAD['pelvis'])).z
        out.append((Vector((ph.x*.5,HEAD['pelvis'].y+(ph.y-HEAD['pelvis'].y)*.3,HEAD['foot_l'].z-low-hip)),N))
    return out
for path,D,C in((X+'ual1/*/Godot/*.glb',D1,C1),(X+'ual2/*/Unreal-Godot/*.glb',D2,C2)):
    po=set(bpy.data.objects); pa=set(bpy.data.actions); bpy.ops.import_scene.gltf(filepath=glob.glob(path)[0]); new=[o for o in bpy.data.objects if o not in po]; src=next(o for o in new if o.type=='ARMATURE')
    A=aligns(src,D); SR={n:src.data.bones[D[n]].matrix_local.to_3x3().inverted() for n in order}; ph0=src.data.bones[D['pelvis']].head_local; ratio=1.069
    for t in src.animation_data.nla_tracks: t.mute=True
    for a in [a for a in bpy.data.actions if a not in pa]:
        base=next((k for k in C if a.name==k or a.name.startswith(k+'_Armature') or a.name.startswith(k+'_Rig')),None)
        if not base or not C[base]: continue
        src.animation_data.action=a; src.animation_data.action_slot=a.slots[0]; fr=[]
        for i in range(int(a.frame_range[0]),int(round(a.frame_range[1]))+1):
            sc.frame_set(i); pb=src.pose.bones; W={n:pb[D[n]].matrix.to_3x3().normalized()@SR[n]@A[n]@REST[n] for n in order}
            r=pb['root'].head-src.data.bones['root'].head_local
            fr.append((HEAD['pelvis']+(pb[D['pelvis']].head-r-ph0)*ratio,W))
        if C[base]=='idle': fr=relax(fr)
        write(C[base],fr)
    for a in [a for a in bpy.data.actions if a not in pa and a.name not in list(C1.values())+list(C2.values())]: bpy.data.actions.remove(a)
    for o in new: bpy.data.objects.remove(o)
# ---- moves the packs don't have (Blender: forward is -Y, left is +X)
def posed(hip,pitch,dirs,head=0.0,spine=0.0):
    W={}; R0=Matrix.Rotation(pitch,3,'X')
    for n in order:
        p=B[n].parent.name; c=child(n); s=n[-1]; k=n[:-2]
        if n=='pelvis': R=R0
        elif n.startswith('spine'): R=Matrix.Rotation(pitch+spine*int(n[-1])/3,3,'X')
        elif n in('neck_01','head'): R=Matrix.Rotation(pitch+spine+head*(.5 if n=='neck_01' else 1),3,'X')
        elif n in dirs:
            R=(HEAD[c]-HEAD[n]).rotation_difference(Vector(dirs[n])).to_matrix() if c else Matrix.Rotation(dirs[n][0],3,'X')
        else: R=W[p]@REST[p].inverted()
        W[n]=R@REST[n]
    return (Vector(hip),W)
def mir(v): return (-v[0],v[1],v[2])
def mix(a,b,t): return tuple(x+(y-x)*t for x,y in zip(a,b))
def curl(d,s,a):  # fingers closed round something
    pass
def loop(name,secs,fn):
    n=int(secs*FPS); write(name,[fn(i/n*math.tau) for i in range(n+1)])
def limb(d,s,v): 
    for k,x in v.items(): d[k+'_'+s]=x if s=='l' else mir(x)
def climb(p):
    d={}
    for s,o in(('l',0),('r',math.pi)):
        u=.5+.5*math.sin(p+o); g=.5+.5*math.sin(p+o+math.pi)
        limb(d,s,{'upperarm':mix((.35,-.8,-.25),(.25,-.45,.85),u),'lowerarm':mix((-.1,-.55,.8),(-.05,-.3,1),u),'hand':(-.05,-.35,.9),'thigh':mix((.12,-.35,-1),(.25,-1,-.3),g),'calf':mix((0,.22,-1),(-.02,.3,-1),g)}); d['foot_'+s]=(-.1,)
    return posed((.02*math.sin(p),.05,.95+.02*math.sin(2*p)),.08,d,head=-.3)
def crawl(p):
    d={}
    for s,o in(('l',0),('r',math.pi)):
        c=math.sin(p+o); c2=math.sin(p+o+math.pi); lift=max(0,math.cos(p+o)); lift2=max(0,math.cos(p+o+math.pi))
        limb(d,s,{'upperarm':(.12,-.3*c-.1*lift,-1),'lowerarm':(-.05,-.3*c-.35*lift,-1),'hand':(0,-1,-.15),'thigh':(.1,-.35*c2-.1,-1),'calf':(0,1,-.02+.2*lift2)}); d['foot_'+s]=(2.45,)
    return posed((.02*math.sin(p),.15,.53),1.42,d,head=-.9)
def glide(p):
    d={}; w=math.sin(p)
    for s in 'lr': limb(d,s,{'upperarm':(.55,-.15,1),'lowerarm':(-.12,-.1,1),'hand':(-.05,-.1,1),'thigh':(.08,.12+.05*w,-1),'calf':(0,.5+.08*w,-1)}); d['foot_'+s]=(.6,)
    return posed((0,0,.96),.22+.03*w,d,head=-.25)
def fly(p):
    d={}; w=math.sin(p)
    limb(d,'l',{'upperarm':(.3,-1,.18),'lowerarm':(-.05,-1,.1),'hand':(0,-1,0)}); limb(d,'r',{'upperarm':(.35,.9,.05+.03*w),'lowerarm':(.1,1,0),'hand':(0,1,-.05)})
    limb(d,'l',{'thigh':(.06,1,-.12+.04*w),'calf':(0,1,.06)}); limb(d,'r',{'thigh':(.06,1,-.2-.04*w),'calf':(0,1,.25)}); d['foot_l']=d['foot_r']=(2.3,)
    return posed((0,.35,.9+.02*w),1.4,d,head=-.85)
for nm,a,n in STR:  # stride: how far the feet travel back while planted
    if nm in('walk','jog','sprint','crouch_walk'): print('stride',nm,'%.2f m/s'%((a[:,0,1].max()-a[:,0,1].min())*2/((n-1)/FPS)), 'contact speed', np.percentile(np.diff(a[:,0,1])*FPS,[60,75,90]).round(2))
loop('climb',1.0,climb); loop('crawl',1.4,crawl); loop('glide',2.0,glide); loop('fly',1.6,fly)
rig.animation_data_create()
for pb in rig.pose.bones: pb.rotation_mode='QUATERNION'
sc.frame_set(0); bpy.ops.wm.save_as_mainfile(filepath=S+'hero.blend')
for a in list(bpy.data.actions): 
    if a.name not in list(C1.values())+list(C2.values())+['climb','crawl','glide','fly']: print('drop',a.name); bpy.data.actions.remove(a)
bpy.ops.object.select_all(action='DESELECT'); rig.select_set(True); body.select_set(True)
bpy.ops.export_scene.gltf(filepath=S+'hero.glb',use_selection=True,export_animation_mode='ACTIONS',export_force_sampling=False,export_optimize_animation_size=True,export_image_format='AUTO',export_def_bones=False,export_yup=True,export_morph=False)
print('GLB',os.path.getsize(S+'hero.glb')/1e6,len(bpy.data.actions))
