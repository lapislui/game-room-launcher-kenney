import bpy,sys,os,math,addon_utils
S=os.environ['HERO_WORK'].rstrip('/')+'/'; X=S+'packs/'
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.context.preferences.extensions.repos
addon_utils.enable('bl_ext.user_default.mpfb',default_set=True)
from bl_ext.user_default.mpfb.services import HumanService,TargetService
d=TargetService.get_default_macro_info_dict()
d.update(gender=1.0,age=0.5,muscle=0.68,weight=0.45,proportions=0.85,height=0.55)
b=HumanService.create_human(mask_helpers=True,macro_detail_dict=d)
T=X+'mpfb/data/targets/'
def t(n,w):
    TargetService.load_target(b,T+n+'.target.gz',weight=min(w,1),name=os.path.basename(n))
    if w>1: TargetService.load_target(b,T+n+'.target.gz',weight=w-1,name=os.path.basename(n)+'-more')
# stylised: a bigger head and eyes, clean jaw, bigger hands and feet
for n,w in {'head/head-scale-horiz-incr':.55,'head/head-scale-vert-incr':.4,'head/head-scale-depth-incr':.5,
    'chin/chin-width-incr':.6,'chin/chin-triangle':.35,'nose/nose-scale-horiz-decr':.5,'nose/nose-scale-vert-decr':.35,'head/head-age-decr':.5,'chin/chin-bones-incr':.4,'neck/neck-scale-horiz-incr':.25,
    'torso/torso-vshape-incr':.45}.items(): t(n,w)
for s in 'lr':
    for n,w in {'eyes/%s-eye-scale-incr':1.5,'eyes/%s-eye-height2-incr':.7,'hands/%s-hand-scale-incr':.35,'feet/%s-foot-scale-incr':.25}.items(): t(n%s,w)
rig=HumanService.add_builtin_rig(b,'game_engine')
def add(p,kind,sub=0): 
    o=HumanService.add_mhclo_asset(X+p,b,asset_type=kind,subdiv_levels=sub,material_type='MAKESKIN'); print(kind,o.name,len(o.data.polygons),[m.name for m in o.data.materials]); return o
A=dict(a.split('=') for a in sys.argv[1:])
add('sys/eyes/low-poly/low-poly.mhclo','Eyes')
add('sys/eyebrows/%s/%s.mhclo'%((A.get('brow','eyebrow008'),)*2),'Eyebrows')
h=A.get('hair','culturalibre_hair_05'); add('hair01/hair/%s/%s.mhclo'%(h,h),'Hair')
import glob
def cl(pack,n): add(glob.glob(X+'%s/clothes/%s/*.mhclo'%(pack,n))[0][len(X):],'Clothes')
cl('sys','male_casualsuit05'); cl('sys','shoes01')
sk=A.get('skin','sys/skins/young_caucasian_male2'); HumanService.set_character_skin(glob.glob(X+sk+'/*.mhmat')[0],b,skin_type='MAKESKIN')
bpy.ops.wm.save_as_mainfile(filepath=S+'body.blend')
print('height',b.dimensions.z,len(rig.data.bones)); print(' '.join(x.name for x in rig.data.bones))
