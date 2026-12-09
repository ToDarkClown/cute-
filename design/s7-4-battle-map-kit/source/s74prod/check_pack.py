from pathlib import Path
import json,hashlib,sys,numpy as np
from PIL import Image
D=Path(__file__).resolve().parent
P=D/'pack'
load=lambda name:json.loads((P/'data'/name).read_text())
M=load('asset_manifest.json')
layout=load('layouts.json')
placement=load('placements.json')
stats={'registered_assets':M['count'],'opaque_grounds':0,'terrain_rgba':0,'road_tiles':0,'shoulder_tiles':0,'bridge_tiles':0,'hero_props':0,'sample_sprites':0}
hashes=set()
for k,v in M['assets'].items():
 f=P/v['file']
 assert f.exists() and hashlib.sha256(f.read_bytes()).hexdigest()==v['sha256'],k
 img=Image.open(f);img.load();assert list(img.size)==v['size_px'],k
 ef=(v['kind']
     if v['kind'] in ('ground','terrain','road_tile','road_shoulder_tile','bridge_tile','sample_sprite')
     else 'hero' if '/props/hero_' in v['file'] else None)
 if ef:stats[{'ground':'opaque_grounds','terrain':'terrain_rgba','road_tile':'road_tiles','road_shoulder_tile':'shoulder_tiles','bridge_tile':'bridge_tiles','hero':'hero_props','sample_sprite':'sample_sprites'}[ef]]+=1
 if 'pivot_px' in v:
  px,py=v['pivot_px'];u,vv=v['pivot_uv']
  assert 0<=px<=img.width and 0<=py<=img.height
  assert abs(px/img.width-u)<1e-5 and abs(py/img.height-vv)<1e-5
 assert v['file'] not in hashes
 hashes.add(v['file'])
assert hashes=={p.relative_to(P).as_posix() for p in (P/'assets').rglob('*.png')}
statrows=[]
for L in layout['samples']:
 theme=L['theme'];e=placement['regions'][theme]
 for v in e['sprites']:
  assert v['path'] in hashes
  x,y=v['top_left_board_px'];w,h=v['draw_size_board_px']
  assert x>=0 and y>=0 and x+w<960.001 and y+h<=540.001
  px,py=v['pivot_px'];ax,ay=v['anchor_board_px']
  r=e['source_pixels_per_board_pixel'];sx,sy=(r,r) if isinstance(r,(float,int)) else r
  assert abs(x+px/sx-ax)<1e-5 and abs(y+py/sy-ay)<1e-5
 assert all(v['asset_id'] in {r['asset_id'] for r in M['assets'].values() if r.get('production_enabled',True)} for v in e['sprites'])
 qa=e['reconstruction_qa']
 # Exact output measures saved by the renderer split. Do not confuse with runtime QA.
 statrows.append((L['id'], theme,len(e['sprites']),qa))
print(json.dumps({'counts':stats,'regions':statrows},ensure_ascii=False,indent=2))
