"""Copy built-in imagegen outputs; slice true poses into fixed transparent cells."""
import hashlib,json,re,shutil
from pathlib import Path
from PIL import Image,ImageOps,ImageDraw
from prepare_s4_sprites import resource
ROOT=Path(__file__).resolve().parents[1]
def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()
def main():
 plan=json.loads((ROOT/'design/garden-guard/s5_asset_plan.json').read_text('utf8'));dest=ROOT/'research/garden-guard/s5';log=[];missing=[]
 for item in plan['new_images']:
  if item['method']!='imagegen':continue
  job=dest/'jobs'/(item['id']+'.json')
  if job.with_name(item['id']+'.retry1.json').exists():job=job.with_name(item['id']+'.retry1.json')
  repair=dest/'jobs'/(item['id']+'.repair2.json')
  if repair.exists():job=repair
  repair3=dest/'jobs'/(item['id']+'.repair3.json')
  if repair3.exists():job=repair3
  if not job.exists():missing.append(item['id']);continue
  meta=json.loads(job.read_text('utf8'))
  if not meta.get('ok'):missing.append(item['id']);continue
  found=re.search(r' as (C:.*?\.png) by default',meta['hint'])
  if not found:raise ValueError('Missing generated source path '+str(job))
  src=Path(found.group(1));original=dest/'originals'/(item['id']+('.'+meta['revision'] if meta.get('revision') else '')+'.png');original.parent.mkdir(parents=True,exist_ok=True)
  if original.exists() and sha(original)!=sha(src):raise RuntimeError('Do not overwrite selected source '+str(original))
  shutil.copy2(src,original);im=Image.open(original).convert('RGBA');target=ROOT/'game'/item['target'][6:];target.parent.mkdir(parents=True,exist_ok=True)
  frames=item.get('frames',1);bounds=[]
  if frames==1:
   if item['kind']=='collection':out=ImageOps.fit(im,tuple(item['canvas']),Image.Resampling.LANCZOS)
   else:
    box=im.getchannel('A').point(lambda a:255 if a>48 else 0).getbbox()
    if not box:raise ValueError('Empty image '+str(src))
    piece=im.crop(box);out=Image.new('RGBA',tuple(item['canvas']));piece.thumbnail((out.width-10,out.height-10),Image.Resampling.LANCZOS);out.alpha_composite(piece,((out.width-piece.width)//2,out.height-piece.height-5))
  else:
   if im.getchannel('A').getextrema()[0]!=0:
    missing.append({'id':item['id'],'reason':'no transparent alpha','source':str(src)});continue
   pieces=[]
   for i in range(frames):
    piece=im.crop((round(im.width*i/frames),0,round(im.width*(i+1)/frames),im.height));box=piece.getchannel('A').point(lambda a:255 if a>64 else 0).getbbox()
    if not box:raise ValueError('Empty frame '+str(src))
    pieces.append(piece.crop(box))
   order={'s5_life_bigmouth_wake':[3,2,1,0],'s5_life_bell_wake':[3,2,1,0],'s5_life_claude_wake':[3,2,0,1]}.get(item['id'],list(range(frames)))
   pieces=[pieces[i] for i in order]
   clip=target.stem;max_height={'sleep_start':89,'sleep_loop':64,'land':89,'held':102,'pet_start':100,'pet_loop':96}.get(clip,108)
   factor=min(110/max(x.width for x in pieces),max_height/max(x.height for x in pieces));out=Image.new('RGBA',tuple(item['canvas']))
   for i,piece in enumerate(pieces):
    piece=piece.resize((max(1,round(piece.width*factor)),max(1,round(piece.height*factor))),Image.Resampling.LANCZOS);x=(128-piece.width)//2;y=112-piece.height
    if item['kind']=='fx':y=(128-piece.height)//2
    out.alpha_composite(piece,(128*i+x,y));bounds.append([x,y,piece.width,piece.height])
  out.save(target)
  log.append({'id':item['id'],'target':item['target'],'source':original.relative_to(ROOT).as_posix(),'job':job.relative_to(ROOT).as_posix(),'source_sha256':sha(original),'sha256':sha(target),'canvas':list(out.size),'frames':frames,'bounds':bounds,'frame_order':order if frames>1 else [0],'processing':'equal horizontal cells, recorded real-pose order, alpha bounds, common scale per strip, feet y112, no fabricated or duplicated poses'})
 by_id={x['id']:x for x in plan['new_images']}
 for r in plan['new_resources']:
  clips=[dict(c,source=by_id[c['source_alias']]['target']) for c in r['clips']]
  if all((ROOT/'game'/c['source'][6:]).exists() for c in clips):resource(r['target'],clips)
 config=json.loads((ROOT/'game/data/art_library.json').read_text('utf8'));config.setdefault('life',{})
 for item in plan['new_images']:config['textures'][item['id']]=item['target']
 for r in plan['new_resources']:
  if r['context']=='life':config['life'][r['actor']]=r['target']
  elif r['context']=='battle':config['actors'][r['actor']]=r['target']
  else:config['effects'][r['id']]=r['target']
 (ROOT/'game/data/art_library.json').write_text(json.dumps(config,ensure_ascii=False,indent=2)+'\n','utf8')
 (dest/'processing.json').write_text(json.dumps(log,ensure_ascii=False,indent=2)+'\n','utf8')
 (dest/'pending_images.json').write_text(json.dumps(missing,ensure_ascii=False,indent=2)+'\n','utf8')
 # QA sheets are research artifacts, never imported by the game.
 for actor in ['deepseek','claude']:
  rows=[x for x in log if '/'+actor+'/' in x['target'] and '/life/' in x['target']]
  sheet=Image.new('RGB',(870,max(1,len(rows))*148),'#f7edda');draw=ImageDraw.Draw(sheet)
  for n,row in enumerate(rows):
   img=Image.open(ROOT/'game'/row['target'][6:]);sheet.paste(img,(90,n*148+10),img);draw.text((5,n*148+20),Path(row['target']).stem,fill='#493126')
  sheet.save(dest/(actor+'_life_review.png'))
 print('Imported',len(log),'PNG; pending',len(missing),'; resources created only from complete real clips.')
if __name__=='__main__':main()
