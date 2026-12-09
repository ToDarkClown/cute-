from pathlib import Path
from PIL import Image,ImageOps,ImageDraw,ImageFont
import json,hashlib,math,shutil,html,sys
D=Path(__file__).resolve().parent
R=D/'renders'; P=D/'pack'; A=P/'assets'
def read(p):return json.loads(p.read_text())
def put(p,obj):
 p.parent.mkdir(parents=True,exist_ok=True)
 p.write_text(json.dumps(obj,ensure_ascii=False,indent=2)+"\n")
layouts=read(D/'layouts.json')
names={'spring':'春芽萝卜田','summer':'盛夏溪谷','autumn':'金秋丰收镇','forest':'萤火幽林','snow':'冬雪山谷','ancient':'远古萝卜之森'}
hero={}
for d in layouts:
 reg=d['theme'];p=R/f'{reg}_hero.png'
 if not p.exists() or not p.with_suffix('.json').exists():raise RuntimeError(f'缺少 {reg} 独立道具渲染')
 records=read(p.with_suffix('.json'));image=Image.open(p).convert('RGBA')
 w,h=image.size; sx=w/960;sy=h/540
 for item in records:
  slot=item['slot'];c=slot%3;r=slot//3
  l,t,rr,b=round(c*w/3),round(r*h/2),round((c+1)*w/3),round((r+1)*h/2)
  piece=image.crop((l,t,rr,b));alpha=piece.getchannel('A')
  bbox=alpha.point(lambda i:255 if i>=4 else 0).getbbox()
  if bbox is None:raise ValueError((reg,item['key'],'empty'))
  lx,ty,rx,by=bbox
  if lx<2 or ty<2 or rx>piece.width-2 or by>piece.height-2:raise ValueError((reg,item['key'],'sprite touches atlas slot',bbox,piece.size))
  lx-=2;ty-=2;rx+=2;by+=2
  piece=piece.crop((lx,ty,rx,by))
  asset_path=f'assets/{reg}/props/hero_{item["key"]}.png'
  dest=P/asset_path;dest.parent.mkdir(parents=True,exist_ok=True);piece.save(dest,'PNG',optimize=True)
  x,y=item["anchor_board_px"]
  fx=max(0,min(piece.width-1,x*sx-l-lx));fy=max(0,min(piece.height-1,y*sy-t-ty))
  item=dict(item,asset_id=f's74_{reg}_hero_{item["key"]}',path=asset_path,pivot_px=[round(fx,2),round(fy,2)],
   pivot_uv=[round(fx/piece.width,6),round(fy/piece.height,6)],draw_size_board_px=[round(piece.width/sx,3),round(piece.height/sy,3)],
   footprint_anchor_advisory=True,clipped=False)
  item.pop('slot');item.pop('anchor_board_px')
  hero[asset_path]=item
put(P/'data/hero_props.json',{'schema_version':1,'props':list(hero.values())})
scenes=read(P/'data/placements.json')
S=scenes["regions"]
split_idx={}
for reg,q in S.items():
 known={item['asset_id']:item for item in q.get('sprites',[])}
 for rec in q.get('reusable_props',[]):
  if not isinstance(rec,dict) or not rec.get('path'):continue
  canonical=known.get(rec['asset_id'])
  old=P/rec['path']
  if canonical is not None and rec['path']!=canonical['path'] and old.exists() and old.read_bytes()==(P/canonical['path']).read_bytes():
   old.unlink()
   rec['path']=canonical['path']
   rec['published_as_sprite_alias']=True
 for rec in reversed([*q.get('sprites',[]),*q.get('reusable_props',[])]):
  if isinstance(rec,dict) and 'path' in rec:split_idx[rec['path']]=rec
put(P/'data/placements.json',scenes)
def id_for(rel):
 if rel in hero:return hero[rel]['asset_id']
 if rel in split_idx:return split_idx[rel]['asset_id']
 _,r,*tail=rel.split('/')
 return 's74_'+r+'_'+'_'.join(tail).removesuffix('.png')
prefix='res://assets/garden_guard_s7_4/'
assets={}
for p in sorted(A.rglob('*.png')):
 rel=p.relative_to(P).as_posix();aid=id_for(rel);reg=rel.split('/')[1];m={**split_idx.get(rel,{}),**hero.get(rel,{})}
 im=Image.open(p);im.load()
 if rel in hero:k=m.get('kind','environment')
 elif '/sprites/' in rel:k='sample_sprite'
 elif '/props/' in rel:k='reusable_group'
 else:k=p.stem
 w,h=im.size
 assert w>0 and h>0
 if k=='ground':assert im.size==(960,560),p
 if k=='terrain':assert im.size==(960,540) and im.mode=='RGBA',p
 if k.endswith('_tile'):assert im.size==(512,512) and im.mode=='RGB',p
 if '/sprites/' in rel or '/props/' in rel:
  assert im.mode=='RGBA' and im.getchannel('A').getextrema()[0]==0 and im.getchannel('A').getextrema()[1]>0,p
  assert m or '/props/' in rel,p
 alias=aid
 if k=='tree':
  alias='s5_scene_tree_'+aid
 assert alias not in assets,alias
 group={'asset_id':aid,'file':rel,'region':reg,'kind':k,'size_px':[w,h],'mode':im.mode,
        'sha256':hashlib.sha256(p.read_bytes()).hexdigest(),'art_library_alias':alias,
        'runtime_ref':prefix+rel.removeprefix('assets/'),'source':'Original S7-4 project art, rendered/procedurally painted from package source',
        'baked_actor_shadows':False}
 for key in ("name","pivot_px","pivot_uv","draw_size_board_px","clipped"):
  if key in m:group[key]=m[key]
 if 'pivot_px' in group:group['anchor_px']=group['pivot_px'];group['anchor_uv']=group['pivot_uv']
 if k=='reference_goal':group['production_enabled']=False
 assets[alias]=group
put(P/'data/asset_manifest.json',{'schema_version':1,'count':len(assets),'region_names':names,'assets':assets})
# Same approved crossing intervals as sum_center/sum_width in summer.py.
def bridge_endpoints(y):
 c=149+33*math.sin((y-120)/117)+.030*y+22*math.exp(-((y-315)/63)**2)-36*math.exp(-((y-200)/25)**2)-8*math.exp(-((y-368)/24)**2)
 w=41+13*math.sin(y/53+.44)**2+15*math.exp(-((y-317)/72)**2)+9
 return {'from_board_px':[round(c-w,1),y],'to_board_px':[round(c+w,1),y]}
spans={'forest' :[{'from_board_px':[0,200],'to_board_px':[257,200]}],
       'summer':[bridge_endpoints(y) for y in [144,424]]}
ref_by_reg={}
for d in layouts:
 reg=d['theme'];i=d['id']
 d['region_name']=names[reg]
 d['route_variant']='A'
 d['source_runtime_config']='res://data/campaign_s7/s7_3/region-'+str(['spring','summer','autumn','forest','snow','ancient'].index(reg)+1).zfill(2)+'/'+i.lower()+'.json'
 d['bridge_spans_visual_only']=spans.get(reg,[])
 f=next((D.parent/'s74more').glob(f'{i}_*Demo.png'),None) or next((D.parent/'s74demo2d').glob(f'{i}_*Demo.png'))
 ref_by_reg[reg]=f'{i}_{reg}_approved.png'
 shutil.copy2(f,P/'reference'/ref_by_reg[reg])
put(P/'data/layouts.json',{'schema_version':1,'board_size_px':[960,540],'grid_origin_px':[60,88],'cell_size_px':56,'engine_road_half_width_px':27,'coordinate_space':'Godot board logical pixels, not window','samples':layouts})
themes={}
for d in layouts:
 reg=d['theme']
 themes[f's74_{reg}']={'sample_level':d['id'],'ground_alias':f's74_{reg}_ground','terrain_alias':f's74_{reg}_terrain',
   'road_tile_alias':f's74_{reg}_road_tile','shoulder_tile_alias':f's74_{reg}_road_shoulder_tile',
   'bridge_tile_alias':f's74_{reg}_bridge_tile' if reg in spans else None,
   'bridge_visual_spans':spans.get(reg,[]),'sample_placements_key':reg,'fallback':'current map_id theme'}
runtime={k:v['runtime_ref'] for k,v in assets.items() if v.get("production_enabled",True)}
anchors={k:{'anchor_uv':v['pivot_uv'],'anchor_px':v['pivot_px'],'scale_hint_size_px':v.get('draw_size_board_px',v['size_px'])}
 for k,v in assets.items() if k in runtime and 'pivot_px' in v}
put(P/'data/integration_candidates.json',{'schema_version':1,'merge_only':True,'stage_A_whitelist':['G200','G250'],
'stage_B_extra_after_visual_approval':['G050','G100','G150','G300'],'default_mode':'existing theme','visual_themes':themes,
'candidate_art_library':{'textures':runtime},'candidate_anchors':{'items':anchors},
'notes':'Candidate names/values; adapt to existing audited schemas. Never replace existing files wholesale. Sample geography and sprites only on exact named layout. Do not enable purely visual gate reference by default.'})
src=P/'source'
for group,files in {'s74prod':['export_layers.py','post.py','roads.py','finalize_pack.py','check_pack.py','build_preview.py','layouts.json'],
                    's74more':['common.py','spring.py','summer.py','autumn.py','ancient.py','layouts.json'],
                    's74demo2d':['board.py'],
                    's74fresh':['miniatures.py']}.items():
 srcdir=src/group;srcdir.mkdir(parents=True,exist_ok=True)
 for name in files:shutil.copy2(D.parent/group/name,srcdir/name)
(src/'README.txt').write_text('Re-render assets only if necessary. Directory tree mirrors source groups. Blender 4.3/Cycles + Python with Pillow/NumPy/SciPy. In source/s74prod run blender -b -t 3 -P export_layers.py -- spring (repeat summer/autumn/forest/snow/ancient); then python post.py. Use python roads.py to rebuild the procedural tiles. finalize_pack.py is the delivery build script; approved reference PNGs are supplied separately in reference/. Game only imports assets, not this source directory.\n')
# 6 region × 6 prop index board for visual QC (not an importable game asset)
font_candidates=list(Path('/usr/share/fonts/opentype/noto').glob('*CJK*Regular*'))
font=ImageFont.truetype(str(font_candidates[0]),22) if font_candidates else ImageFont.load_default()
small=ImageFont.truetype(str(font_candidates[0]),15) if font_candidates else font
atlas=Image.new('RGB',(1260,990),(31,45,42));draw=ImageDraw.Draw(atlas)
for j,d in enumerate(layouts):
 reg=d['theme'];yy=j*165
 draw.text((18,yy+17),f'{d["id"]}  {names[reg]}',font=font,fill=(246,229,191))
 cards=[m for m in hero.values() if f'assets/{reg}/' in m['path']]
 for i,m in enumerate(cards):
  x=235+i*171;y=yy+9
  draw.rounded_rectangle((x,y,x+160,y+143),radius=13,fill=(48,64,58),outline=(82,100,86))
  pic=Image.open(P/m['path']);pic.thumbnail((145,107),Image.Resampling.LANCZOS)
  atlas.paste(pic,(x+(160-pic.width)//2,y+6+(107-pic.height)//2),pic)
  txt=str(m['name']); size=draw.textlength(txt,font=small)
  draw.text((x+(160-size)/2,y+119),txt,font=small,fill=(230,226,209))
atlas.save(P/'reference/独立道具索引.jpg',quality=90)
print('PACK ASSETS',len(assets),'HERO',len(hero),'BYTES',sum(p.stat().st_size for p in A.rglob('*.png')))
