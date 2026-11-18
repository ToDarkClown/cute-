"""One-time S5 approval from actual produced bytes. Existing approvals never resealed."""
import copy,hashlib,json,zipfile
from pathlib import Path
from PIL import Image
from prepare_s5 import dump,sha
ROOT=Path(__file__).resolve().parents[1]
def read(p):return json.loads((ROOT/p).read_text('utf8'))
def main():
 policy_path=ROOT/'tools/policy_garden_guard_s5.json'
 if policy_path.exists():raise RuntimeError('S5 approval exists. Refusing automatic refresh.')
 plan=read('design/garden-guard/s5_asset_plan.json');old=read('tools/policy_garden_guard_s4.json');manifest=read('research/garden-guard/generated_art_manifest_s4.json');audio=read('research/garden-guard/audio_manifest_s4.json')
 process={x['id']:x for x in read('research/garden-guard/s5/processing.json')};native={x['id']:x for x in read('research/garden-guard/s5/native_art.json')}
 for item in plan['new_images']:
  p=ROOT/'game'/item['target'][6:]
  if not p.is_file():raise RuntimeError('Missing final asset '+item['id'])
  if item['method']=='imagegen':
   fact=process[item['id']];im=Image.open(p)
   if list(im.size)!=item['canvas']:raise RuntimeError('Canvas mismatch '+item['id'])
   if item['kind']!='collection' and (im.mode!='RGBA' or im.getchannel('A').getextrema()[0]!=0):raise RuntimeError('Transparent alpha required '+item['id'])
   source=fact['source'];provenance={'tool':'built-in image_gen','job':fact['job'],'source':source,'source_sha256':sha(ROOT/source),'processing':'research/garden-guard/s5/processing.json','direction':'research/garden-guard/s5/art_direction.md'}
  else:provenance={'source':'tools/build_s5_art.py','method':'original native SVG'}
  manifest.append({'id':item['id'],'target':item['target'],'canvas':item['canvas'],'sha256':sha(p),'status':'complete','license':'Project original generated/hand-authored artwork; user-provided character references for Claude and DeepSeek; see S5 source notices','provenance':provenance})
 policy=copy.deepcopy(old);policy['stage']='S5';policy['generated_assets']=[{k:x[k] for k in ['id','target','canvas','sha256']} for x in manifest]
 for r in plan['new_resources']:
  if not (ROOT/'game'/r['target'][6:]).is_file():raise RuntimeError('Missing SpriteFrames '+r['id'])
  if r['context']=='fx':
   c=r['clips'][0];policy['effects'].append(dict(c,id=r['id'],resource=r['target'],clip=c['name']))
  else:policy['actors'].append({'id':r['actor'] if r['context']=='battle' else r['id'],'context':r['context'],'resource':r['target'],'clips':r['clips']})
 for a in plan['new_audio']:audio.append({'id':a['id'],'path':a['target'],'sha256':sha(ROOT/'game'/a['target'][6:]),'source':'original synthesis tools/build_s5_art.py','license':'Project original synthesized audio'})
 assert len(manifest)==346 and len(audio)==34 and len(policy['actors'])+len(policy['effects'])==35
 policy['runtime_content_sha256']=sha(ROOT/'game/data/content.json');policy['rules_sha256']=sha(ROOT/'game/data/s5_rules.json')
 policy['inherited_s4_audit']={p:sha(ROOT/p) for p in ['tools/policy_garden_guard_s4.json','research/garden-guard/catalog_garden_guard_s4.json','research/garden-guard/generated_art_manifest_s4.json','research/garden-guard/audio_manifest_s4.json','tools/tests/s4_runtime_fixture.zip']}
 policy['frozen_s4_runtime']={p.relative_to(ROOT).as_posix():sha(p) for folder in ['game/data/s4_frozen','game/scripts/garden_guard/s4_frozen'] for p in (ROOT/folder).rglob('*') if p.is_file() and p.suffix=='.json' or p.is_file() and p.suffix=='.gd'}
 provenance=[p for p in (ROOT/'research/garden-guard/s5').rglob('*') if p.is_file() and p.suffix in ['.png','.json','.md'] and p.parent.name!='rejected']
 policy['s5_provenance']={p.relative_to(ROOT).as_posix():sha(p) for p in provenance}
 catalog={k:policy[k] for k in ['files','actors','effects','generated_assets']};catalog['stage']='S5'
 dump(ROOT/'research/garden-guard/catalog_garden_guard_s5.json',catalog);dump(ROOT/'research/garden-guard/generated_art_manifest_s5.json',manifest);dump(ROOT/'research/garden-guard/audio_manifest_s5.json',audio);dump(policy_path,policy)
 print('Approved S5 actual bytes once: 400 images, 35 resources, 191 clips/689 frames, 34 WAV. Previous approvals unchanged.')
if __name__=='__main__':main()
