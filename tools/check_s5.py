"""Strict S5 approval, frozen inheritance and real Godot inspection."""
import json,os,re,shutil,xml.etree.ElementTree as ET
from pathlib import Path
from check_s4 import S4Checker
from check_assets import IMAGE_SUFFIXES,TEXT_SUFFIXES,exact_file,image_metadata,sha
class S5Checker(S4Checker):
 def __init__(self,root):super().__init__(root);self.stage='S5'
 def check_profile(self):
  approved=super().check_profile();old=self.policy;self.stage='S5'
  policy=self.load('tools/policy_garden_guard_s5.json');catalog=self.load('research/garden-guard/catalog_garden_guard_s5.json');manifest=self.load('research/garden-guard/generated_art_manifest_s5.json');plan=self.load('design/garden-guard/s5_asset_plan.json')
  self.require(manifest[:134]==self.load('research/garden-guard/generated_art_manifest_s4.json') and len(manifest)==346,'s4_inheritance','S4 manifest frozen; exactly 212 S5 images')
  for key in ['files','actors','effects','generated_assets']:self.require(policy[key]==catalog[key],'profile_drift',key)
  self.require(policy['files']==old['files'] and policy['actors'][:12]==old['actors'] and policy['effects'][:7]==old['effects'],'s4_inheritance','S4 resources unchanged')
  facts={x['id']:x for x in policy['generated_assets']};planned={x['id']:x for x in plan['new_images']};new=manifest[134:]
  self.require({x['id'] for x in new}==set(planned),'unplanned','S5 image IDs differ')
  for item in new:
   self.require(item.get('status')=='complete' and bool(item.get('license')) and bool(item.get('provenance')),'unfinished_art',item['id'])
   self.require({k:item[k] for k in ['id','target','canvas','sha256']}==facts.get(item['id']),'art_drift',item['id'])
   self.require(all(item[k]==planned[item['id']][k] for k in ['target','canvas']),'approval_fact',item['id'])
   f=exact_file(self.root/'game',item['target'][6:]);raw=f.read_bytes();self.require(sha(raw)==item['sha256'],'generated_hash',item['id'])
   if f.suffix=='.svg':
    tree=ET.fromstring(raw);size=[int(tree.attrib['width']),int(tree.attrib['height'])];self.require(not any(e.tag.endswith('text') for e in tree.iter()),'art_placeholder',item['id'])
   else:
    w,h,frames=image_metadata(raw);size=[w,h];self.require(frames==1,'preview_import',item['id'])
   self.require(size==item['canvas'],'generated_canvas',item['id']);approved[item['target'][6:]]=item['sha256']
  for group in ['inherited_s4_audit','frozen_s4_runtime','s5_provenance']:
   for path,digest in policy[group].items():self.require(sha(exact_file(self.root,path).read_bytes())==digest,'frozen_drift',path)
  for r in plan['new_resources']:
   if r['context']=='fx':
    actual=next((x for x in policy['effects'] if x['resource']==r['target']),{});clip=r['clips'][0];self.require(all(actual.get(k)==v for k,v in clip.items()) and actual.get('clip')==clip['name'],'animation_mapping',r['id'])
   else:
    actual=next((x for x in policy['actors'] if x['resource']==r['target']),{});self.require(actual.get('clips')==r['clips'] and actual.get('context')==r['context'],'animation_mapping',r['id'])
  self.require(len(approved)==400 and len(policy['actors'])==22 and len(policy['effects'])==13,'counts','400 images/35 resources')
  self.policy=policy;self.stages['garden_guard_profile']={'status':'checked','images':400,'png':236,'svg':164,'resources':35,'animations':191,'frames':689};return approved
 def check_new_game(self,approved,require_game,godot):
  game=self.root/'game'
  if not (game/'project.godot').is_file():
   self.stages['game']={'status':'not_checked','reason':'No project'}
   if require_game:self.error('game_missing','S5 project required')
   return
  refs=set()
  for p in game.rglob('*'):
   if not p.is_file() or '.godot' in p.relative_to(game).parts:continue
   relative=p.relative_to(game).as_posix()
   if p.suffix.lower() in IMAGE_SUFFIXES:
    self.require(relative in approved,'unregistered_image',relative)
    if relative in approved:self.require(sha(p.read_bytes())==approved[relative],'deployed_hash',relative)
   if p.suffix.lower() in TEXT_SUFFIXES|{'.json'}:
    text=p.read_text('utf-8-sig');self.require(not re.search(r'(?:["\s][A-Za-z]:[\\/]|research/|\.\./)',text),'external_path',relative)
    for path in re.findall(r'"(res://[^"\n]+)"',text):
     if '%' in path or path.endswith('/') or path=='res://assets/audio/':continue
     try:exact_file(game,path[6:])
     except ValueError as exc:self.error('missing_reference',str(exc))
     refs.add(path[6:])
  for path in approved:self.require(path in refs,'missing_art_reference',path)
  library=self.load('game/data/art_library.json');aliases={x['alias']:x['target'] for x in self.policy['files']};aliases.update({x['id']:x['target'] for x in self.policy['generated_assets']})
  self.require(library['textures']==aliases,'alias_mapping','S5 texture bindings')
  self.require(library['actors']=={a['id']:a['resource'] for a in self.policy['actors'] if a.get('context')!='life'},'actor_mapping','Battle binding')
  self.require(library['life']=={a['id'].removeprefix('life_'):a['resource'] for a in self.policy['actors'] if a.get('context')=='life'},'life_mapping','Life actor binding')
  self.require(library['effects']=={Path(e['resource']).stem:e['resource'] for e in self.policy['effects']},'effect_mapping','Effect bindings')
  for filename,key in [('content.json','runtime_content_sha256'),('s5_rules.json','rules_sha256')]:self.require(sha((game/'data'/filename).read_bytes())==self.policy[key],'content_drift',filename)
  content=self.load('game/data/content.json');plan=self.load('design/garden-guard/s5_plan.json')
  expected=json.loads(json.dumps(plan))
  # The user's explicit 2026-11-16 character-reference correction overrides
  # only these two visual descriptions. Every gameplay field stays exact.
  for npc in expected['npc_added']:npc['design']=next(g['design'] for g in content['guardians'] if g['id']==npc['id'])
  self.require(self.load('game/data/s5_rules.json')==expected,'rule_drift','Runtime S5 gameplay plan exact; two reviewed visual descriptions follow user references')
  for l in content['levels']:
   spec=next(x for x in plan['levels'] if x['id']==l['id']);self.require(l['waves']==spec['waves'] and l['goal']==spec['goal'],'objective_mapping',l['id'])
  for audio in self.load('research/garden-guard/audio_manifest_s5.json'):self.require(sha(exact_file(game,audio['path'][6:]).read_bytes())==audio['sha256'],'audio_hash',audio['path'])
  self.require(len(list((game/'assets/audio').rglob('*.wav')))==34,'audio_count','34 WAV')
  self.require(exact_file(game,'assets/fonts/noto_sans_cjk_sc_regular.otf').read_bytes()==exact_file(self.root,'research/shared-assets/fonts/noto_sans_cjk_sc_regular.otf').read_bytes(),'font_hash','Font unchanged')
  self.stages['game']={'status':'checked','images':len(approved),'literal_references':len(refs)}
  if not self.errors:self.inspect_s3(godot or os.environ.get('GODOT_BIN') or shutil.which('godot'),game)
