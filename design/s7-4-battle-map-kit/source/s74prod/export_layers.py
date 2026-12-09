"""Blender entry point: blender -b -t 3 -P export_layers.py -- spring"""
from pathlib import Path
import json,os,sys,math,random
D=Path(__file__).resolve().parent
root=D.parent
region=sys.argv[-1]
prod_layout=json.loads((D/'layouts.json').read_text())
if region in ('forest','snow'):
 src=(root/'s74demo2d/board.py').read_text()
 lo=src.index('spec=json.loads(');hi=src.index('\ncos=',lo)
 src=src[:lo]+"spec=next(q for q in prod_layout if q['theme']==region)"+src[hi:]
 src=src.replace('P=D\nspec=', 'P=D\nspec=')
 src=src.replace('cos=.874;','cos=.874;')
 idx=src.index('# Trace road')
 trail=src.index('if snow:\n for k,(x,y,a,b,ph)',idx)
 end=src.index('# Real deploy anchors')
 scene_code=src[:idx]+src[trail:end]
 exec(compile(scene_code,str(root/'s74demo2d/board.py'),"exec"),globals())
else:
 src=(root/'s74more/common.py').read_text()
 src=src.replace("D=Path(__file__).resolve().parent","D=Path(__file__).resolve().parent.parent/'s74more'")
 cut=src[:src.index('import ctypes')]
 # Expose ancient region helpers for isolated sprite render without swapping models.
 cut=cut.replace('exec(compile(module.read_text(),str(module),"exec"),region_scope)', '''module_text=module.read_text()
if region=='ancient':
 module_text=module_text.replace(' return custom_goal',' globals().update(a_tree_export=a_tree,a_rock_export=a_rock,a_growth_export=a_growth,a_slate_export=a_slate,a_side_export=a_side,a_inlay_export=a_inlay)\\n return custom_goal')
exec(compile(module_text,str(module),"exec"),region_scope)''')
 exec(compile(cut,str(root/'s74more/common.py'),"exec"),globals())
# common.py rebinds D; output always belongs to this script folder
D=Path(__file__).resolve().parent
root=D.parent
out=D/'renders';out.mkdir(parents=True,exist_ok=True)
sc.use_nodes=False
sc.cycles.max_bounces=4
sc.cycles.transparent_max_bounces=8
sc.cycles.adaptive_threshold=.094
sc.render.resolution_x=1440;sc.render.resolution_y=810;sc.render.resolution_percentage=100
sc.render.image_settings.file_format='PNG';sc.render.image_settings.compression=20
original=set(bpy.data.objects)
renderable={o for o in original if o.type not in ('CAMERA','LIGHT','EMPTY')}
BASE=("world floor","ground below the entire board","sweeping low land color","broad field tone","soft pasture terraces")
LAND={
'spring':("rounded nursery shelf","quiet irrigation ribbon"),
'summer':("silhouette of grassy banks","shallow water over","clear slow turquoise","deep central current","faint sun strokes"),
'autumn':("dry harvest orchard terrace","honey-brick orchard market yard"),
'ancient':("ancient fractured slate lift","sage moss cushion"),
'forest':("recessed low shore","water lip","opaque pool watercolor","shallow cove color","broken watercolor glint","raised moss rim shadow","rounded green nursery bank"),
'snow':("recessed low shore","water lip","opaque pool watercolor","shallow cove color","broken watercolor glint","snow-covered terrace side","fold of settled snow"),
}[region]
ground={o for o in renderable if o.name.lower().startswith(BASE)}
terrain={o for o in renderable if o.name.lower().startswith(LAND)}
scenery=renderable-ground-terrain
def process(kind,front,shade,transparent,samples):
 for o in bpy.data.objects:
  if o.type in ('CAMERA','LIGHT','EMPTY'):continue
  o.hide_render=not (o in front or o in shade)
  if hasattr(o,'visible_camera'):o.visible_camera=(o in front)
 sc.render.film_transparent=transparent
 sc.cycles.samples=samples
 sc.render.image_settings.color_mode='RGBA' if transparent else 'RGB'
 sc.render.filepath=str(out/f'{region}_{kind}.png')
 if kind=='ground':sc.render.resolution_percentage=75
 else:sc.render.resolution_percentage=100
 print('EXPORT',region,kind,len(front),flush=True)
 bpy.ops.render.render(write_still=True)
def mini_plan():
 slots=[(147,168),(476,168),(798,168),(147,430),(476,430),(798,430)]
 for O in original:
  if O.type=='LIGHT' and O.data.type=='POINT':O.hide_render=True
 def mk(x,y,z,s,cat):
  if region in ('forest','snow'):spr(x,y,z,s,cat)
  else:region_scope['spr'](x,y,z,s,cat)
 recorded=[]
 def take(k,key,name,F,pivot=(0,10),kind='environment'):
  x,y=slots[k];F(x,y)
  recorded.append({'key':key,'name':name,'slot':k,'anchor_board_px':[x+pivot[0],y+pivot[1]],'kind':kind})
 if region=='spring':
  q=region_scope
  take(0,'propagation_house','玻璃育苗棚',lambda x,y:q['glasshouse'](x,y,1.12))
  take(1,'pear_blossom','粉白梨花树',lambda x,y:q['pear'](x,y,.021,1.23,1),(0,3),'tree')
  take(2,'spring_pear','青叶春树',lambda x,y:q['pear'](x,y,.021,1.12,0),(0,3),'tree')
  take(3,'nursery_bed','三垄育苗床',lambda x,y:q['field'](x,y,140,68,3,2),(0,20),'low')
  take(4,'garden_flower','田边小花',lambda x,y:mk(x,y,.024,1.42,'flowers'),(0,1),'low')
  take(5,'pale_boundary','矮木围栏',lambda x,y:q['lowfence'](x-44,x+44,y),(0,0),'low')
 elif region=='summer':
  q=region_scope
  take(0,'watermill','蓝瓦水车磨坊',lambda x,y:q['sum_gable'](x,y,1.05),(0,15))
  take(1,'riverside_willow','垂枝溪柳',lambda x,y:q['sum_willow'](x,y,1.16),(0,2),'tree')
  take(2,'blue_roof_shed','蓝瓦溪畔小屋',lambda x,y:q['sum_gable'](x,y,.89,False))
  take(3,'reed_clump','溪岸芦苇',lambda x,y:mk(x,y,.022,1.4,'reeds'),(0,1),'low')
  take(4,'smooth_stone','溪岸卵石',lambda x,y:mk(x,y,.022,.81,'rock'),(0,2),'low')
  take(5,'lotus_leaf','水面睡莲',lambda x,y:mk(x,y,.022,1.64,'lily'),(0,0),'low')
 elif region=='autumn':
  q=region_scope
  take(0,'copper_market','铜瓦果市',lambda x,y:q['a_house'](x,y,1.02,True),(0,12))
  take(1,'harvest_apple_tree','秋色苹果树',lambda x,y:q['a_tree'](x,y,1.15,1),(0,3),'tree')
  take(2,'copper_barn','铜瓦小粮仓',lambda x,y:q['a_house'](x,y,.93),(0,12))
  take(3,'harvest_furrows','收割麦垄',lambda x,y:q['a_furrow'](x,y,71,34,.4),(0,24),'low')
  take(4,'apple_crate','盛苹果木箱',lambda x,y:q['a_woven_crate'](x,y,1.30),(0,5),'low')
  take(5,'wheat_bale','扎绳麦捆',lambda x,y:q['a_token_bale'](x,y,1.4),(0,3),'low')
 elif region=='forest':
  take(0,'acorn_workshop','橡果灯工坊',lambda x,y:mk(x,y,.029,1.23,'shop'))
  take(1,'soft_forest_tree','团冠幽林树',lambda x,y:mk(x,y,.024,1.18,'tree'),(0,2),'tree')
  take(2,'leaf_tile_hut','叶瓦小作坊',lambda x,y:mk(x,y,.024,1.03,'hut'))
  take(3,'acorn_lantern','橡果吊灯',lambda x,y:mk(x,y,.024,1.45,'light'),(0,0))
  take(4,'forest_lily','幽林睡莲叶',lambda x,y:mk(x,y,.025,1.70,'lily'),(0,2),'low')
  take(5,'pond_reeds','池畔水草',lambda x,y:mk(x,y,.025,1.45,'reeds'),(0,1),'low')
 elif region=='snow':
  take(0,'snow_spa_lodge','粉瓦暖泉住屋',lambda x,y:mk(x,y,.029,1.05,'shop'))
  take(1,'frosted_berry_tree','挂霜红果枝',lambda x,y:mk(x,y,.024,1.44,'tree'),(0,1),'tree')
  take(2,'cedar_warm_tub','雪地杉木小汤桶',lambda x,y:mk(x,y,.024,1.26,'tub'),(0,10),'low')
  take(3,'snow_rock','覆雪圆石',lambda x,y:mk(x,y,.024,1.35,'rock'),(0,4),'low')
  take(4,'warm_porch_lamp','雪村暖灯',lambda x,y:mk(x,y,.024,1.20,'light'),(0,1))
  def tiles(x,y):
   steps(x,y,4,1.0)
  take(5,'bath_steps','雪村浅台阶',tiles,(0,2),'low')
 else:
  q=region_scope
  take(0,'ancient_roots','盘根古树',lambda x,y:q['a_tree_export'](x,y,1.04),(0,3),'tree')
  take(1,'moss_stone','苔藓石台组合',lambda x,y: [q['a_rock_export'](x+dx,y+dy,s,.035) for dx,dy,s in [(-21,4,.87),(13,4,.69),(22,-11,.81),(2,-13,.65),(-1,16,.56)]],(0,7),'low')
  def archive(x,y):
   sl=q['a_slate_export'];side=q['a_side_export'];ink=q['a_inlay_export']
   for j,(radius,z) in enumerate([(.91,.10),(.75,.23),(.620,.31)]):
    u,v=pos(x,y,z);cy('Little slate altar',u,v,z,radius,radius,.15,sl[j],10,.047)
   u,v=pos(x,y,.4);donut('Jade altar sigil',u,v,.399,.40,.29,ink,.03)
   orb('Carved radish mark',u,v,.408,(.19,.21,.039),ink)
   for sign in (-1,1):
    tube('Stone-cut leaves',[(u,v+.12,.46),(u+sign*.12,v+.25,.462),(u+sign*.25,v+.24,.465)],ink,.027)
   for j,(dx,dy) in enumerate([(-39,-17),(32,-19),(12,-34)]):
    h=.63 if j==1 else .53
    box('Guarding broken pillar',pos(x+dx,y+dy,.26),.26,(.29,.31,h),sl[j+1],.046,.2*j)
  take(2,'jade_archive','萝卜浮雕祭台',archive,(0,16))
  take(3,'tiny_ground_cover','古根草石',lambda x,y:q['a_growth_export'](x,y,1.62,.028),(0,3),'low')
  def gate(x,y):
   before=set(bpy.data.objects)
   q['custom_goal']()
   old=pos(907,294,0);new=pos(x,y,0)
   for ob in set(bpy.data.objects)-before:
    ob.location.x+=new[0]-old[0];ob.location.y+=new[1]-old[1]
  take(4,'stone_gate_reference','古森石门纯视觉参考',gate,(0,14),'reference_goal')
  def seal(x,y):
   sl=q['a_slate_export'];ink=q['a_inlay_export']
   xx,yy=pos(x,y,.20);box('Weathered slate marker',(xx,yy),.20,(.61,.48,.43),sl[1],.058,.2)
   donut('Inlaid jade bead',xx,yy,.417,.18,.142,ink,.023,part=.81)
  take(5,'moss_marker','苔石小碑',seal,(0,3),'low')
 return recorded
if os.environ.get('ONLY_HERO')!='1':
 if not os.environ.get('SKIP_GROUND'):process('ground',ground,set(),False,8)
 if not os.environ.get('SKIP_TERRAIN'):process('terrain',terrain,ground,True,10)
 if not os.environ.get('SKIP_SCENERY'):process('scenery',scenery,ground|terrain,True,13)
if not os.environ.get('SKIP_HERO'):
 before=set(bpy.data.objects)
 records=mini_plan()
 (out/f'{region}_hero.json').write_text(json.dumps(records,ensure_ascii=False,indent=2))
 front={o for o in set(bpy.data.objects)-before if o.type not in ('CAMERA','LIGHT','EMPTY')}
 process('hero',front,set(),True,13)
