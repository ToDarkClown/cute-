"""Build/replay the isolated M12 form manifest; never changes legacy assets/gameplay."""
import argparse, hashlib, json, os
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont
ROUTES={'bigmouth':('bigmouth_bump','bigmouth_cover'),'bell':('bell_duet','bell_watch'),'fog':('fog_corridor','fog_runner'),'mushroom':('mushroom_burst','mushroom_mat')}
CNS={'bigmouth':'菜叶柯基','bell':'铃铛团子','fog':'雾团守护','mushroom':'蘑菇投手'}
CHNAME={'bigmouth_bump':'反撞护田','bigmouth_cover':'替身护卫','bell_duet':'双铃乐师','bell_watch':'守望铃骑','fog_corridor':'绵雨精灵','fog_runner':'疾风精灵','mushroom_burst':'爆破菇','mushroom_mat':'森林菌灵'}
SH=lambda p:hashlib.sha256(p.read_bytes()).hexdigest()
def dump(d):return json.dumps(d,ensure_ascii=False,indent=2,sort_keys=True)+'\n'
def secure(root,path):
 p=(root/path).resolve(); assert p.is_relative_to(root.resolve()),p
 return p
def sheet(root,doc,forms):
 w,h=1336,956;canvas=Image.new('RGB',(w,h),'#f9f2e4');d=ImageDraw.Draw(canvas)
 candidates=[Path(os.environ.get('WINDIR','C:/Windows'))/'Fonts/msyh.ttc',Path('/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc'),Path('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf')]
 fontfile=next((x for x in candidates if x.is_file()),None);font=lambda s:ImageFont.truetype(str(fontfile),s) if fontfile else ImageFont.load_default()
 d.text((35,16),'M12  /  四位守卫 · 两种进化方向',font=font(32),fill='#3a4637')
 d.text((37,67),'原画与运行图集实际首帧  /  每条路线依次为 E1、E2  /  非战斗窗口截图',font=font(16),fill='#726a58')
 for i,name in enumerate(['守卫原形 E0','路线 A  ·  进化','路线 A  ·  超级进化','路线 B  ·  进化','路线 B  ·  超级进化']):d.text((34+263*i,111),name,font=font(18),fill='#4a5d4d')
 for row,(actor,rr) in enumerate(ROUTES.items()):
  y=151+198*row
  basepath=(root/'game/tests/m12_corgi/f1_idle_source.png') if actor=='bigmouth' else (root/'game/assets/garden_guard_s5/life'/actor/'idle.png')
  example=doc/'art-sources'/'e0-references'/(('corgi' if actor=='bigmouth' else actor)+'_e0.png')
  if example.exists():base=Image.open(example).convert('RGBA')
  else:
   base=Image.open(basepath).convert('RGBA')
   if actor!='bigmouth':base=base.crop((0,0,base.width//4,base.height))
  choices=[(base,CNS[actor])]
  for rid in rr:
   for tier in (1,2):
    c=forms[f'{rid}:{tier}']['clips']['idle'];q=Image.open(root/'game'/c['path'][6:]).convert('RGBA').crop((0,0,128,128));choices.append((q,CHNAME[rid]+'  E'+str(tier)))
  for i,(q,label) in enumerate(choices):
   x=26+i*263
   d.rounded_rectangle((x,y,x+244,y+179),radius=13,fill='#fffaf0',outline='#d6c8ac',width=2)
   q=q.crop(q.getbbox());q.thumbnail((182,123),Image.Resampling.LANCZOS)
   canvas.paste(q,(x+(244-q.width)//2,y+132-q.height),q)
   d.text((x+13,y+140),label,font=font(19),fill='#4b4940')
 p=doc/'M12-四守卫原形与两路线进化对照.png';canvas.save(p,optimize=True);return p
def main():
 a=argparse.ArgumentParser();a.add_argument('--root',type=Path,required=True);a.add_argument('--write',action='store_true');a.add_argument('contribution',nargs='+',type=Path);args=a.parse_args()
 root=args.root.resolve();reg=root/'game/tests/m12_forms';doc=root/'design/garden-guard/m12';forms={};unique={};checks=[];srch={}
 for path in args.contribution:
  data=json.loads(path.read_text('utf-8-sig'))
  for key,src in data['forms'].items():
   assert key not in forms,('duplicate form',key)
   route,ts=key.rsplit(':',1);tier=int(ts);actor=next(a for a,rs in ROUTES.items() if route in rs);assert tier in (1,2) and list(src['cell'])==[128,128]
   dst=dict(src);dst.update({'actor':actor,'route':route,'tier':tier,'foot_anchor':src.get('foot_anchor',[64,116]),'foot':52})
   assert dst['foot_anchor']==[64,116]
   for k in ['attack_origin','hit_anchor']:
    assert len(dst[k])==2 and all(0<=x<128 for x in dst[k]),(key,k)
   if src.get('source_file'):
    srel=src['source_file'].removeprefix('design/garden-guard/m12/'); sf=secure(doc,srel); assert sf.is_file(),(key,sf)
    dst['source_file']=srel; dst['source_size']=list(Image.open(sf).size)
    realsha=SH(sf);assert realsha==src['source_sha256'],(key,sf,realsha)
    srch[key]=realsha
   else: raise ValueError((key,'unverified original sheet source'))
   clips=src['clips']; assert {'idle','attack','death','hurt'}.issubset(clips)
   for anim,item in clips.items():
    assert item['path'].startswith('res://tests/m12_forms/') and item['path'].endswith('.png'),(key,anim)
    png=secure(root/'game',item['path'][6:]);sha=SH(png);assert item.get('sha256',sha)==sha
    item['sha256']=sha; im=Image.open(png).convert('RGBA');n=int(item['frames']); assert n>=1 and im.size==(128*n,128),(key,anim,im.size,n)
    if 'durations' in item:assert len(item['durations'])==n and all(v>0 for v in item['durations'])
    hashes=set()
    for j in range(n):
     sub=im.crop((128*j,0,128*(j+1),128)); alpha=sub.getchannel('A')
     bb=alpha.point(lambda v:255 if v>=32 else 0).getbbox(); assert bb is not None and max(bb[2]-bb[0],bb[3]-bb[1])>=24,(key,anim,j,bb)
     assert sum(alpha.histogram()[:8])>80,(key,anim,j,'opaque canvas')
     digest=hashlib.sha256(sub.tobytes()).hexdigest();hashes.add(digest)
     if j==0 and anim=='idle':
      assert digest not in unique,(key,unique.get(digest));unique[digest]=key
      dst['idle_alpha_bounds']=list(bb);dst['idle_opaque_pixels']=sum(alpha.histogram()[128:])
    assert len(hashes)>={'idle':2,'attack':3,'death':2}.get(anim,1),(key,anim,'insufficient distinct keyframes')
    checks.append((key,anim,n,len(hashes),sha))
   forms[key]=dst
 keys={f'{rid}:{t}' for rows in ROUTES.values() for rid in rows for t in (1,2)}
 assert set(forms)==keys and len(set(srch.values()))==16,('must have all 16 independent originals',sorted(keys-set(forms)))
 final={'version':'m12-forms-v1','forms':forms}
 out=reg/'manifest.json';e=dump(final)
 if args.write:
  out.write_text(e,encoding='utf-8',newline='\n')
  sheet(root,doc,forms)
  (doc/'M12-forms-static-validation.json').write_text(dump({'kind':'offline image/sheet verification; not native combat, human test or independent QA','forms':len(forms),'independent_action_sources':len(set(srch.values())),'clips':len(checks),'frames':sum(x[2] for x in checks),'checks':checks,'manifest_sha256':SH(out)}),encoding='utf-8')
 else:assert out.read_text('utf-8')==e,'manifest drift'
 print('M12_FORMS_VALID',len(forms),len(checks),sum(x[2] for x in checks),SH(out))
if __name__=='__main__':main()

