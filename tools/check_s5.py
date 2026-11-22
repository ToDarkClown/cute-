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
  self.policy=policy
  self.check_hd_life(approved)
  self.check_shop(approved)
  self.check_shop_expansion(approved)
  self.check_shop_disguises(approved)
  counts={'scene_plot':6,'scene_seed':6,'scene_home':6,'scene_cart':4,'scene_basket':4}
  self.check_scene_shop(approved, 'scene_shop', 's5_shop_scenes', counts)
  self.check_scene_shop(approved, 'scene_models', 's5_shop_scene_models',
                        dict.fromkeys(counts, 6), {'scene_plot': 'field_default.svg'})
  typing=self.check_typing_art(approved)
  png=sum(path.endswith('.png') for path in approved)
  self.stages['garden_guard_profile']={'status':'checked','images':len(approved),'baseline_images':400,'hd_images':28,'shop_images':len(approved)-428-typing,'typing_images':typing,'png':png,'svg':len(approved)-png,'resources':49,'animations':319,'frames':1170};return approved
 def typing_art(self):
  return self.load('tools/policy_garden_guard_s5_typing.json')
 def check_typing_art(self, approved):
  item=self.typing_art()
  relative='assets/garden_guard_s5_typing/duet.png'
  self.require(item['id']=='s5_typing_duet' and item['target']=='res://'+relative,
               'typing_art_binding',item['target'])
  self.require(bool(item['license']) and bool(item['provenance']) and bool(item['prompt']),
               'typing_art_provenance',relative)
  raw=exact_file(self.root/'game',relative).read_bytes()
  self.require(sha(raw)==item['sha256'],'typing_art_hash',relative)
  self.require(image_metadata(raw)==(*item['canvas'],1),'typing_art_canvas',relative)
  approved[relative]=item['sha256']
  return 1
 def check_scene_shop(self, approved, collection, catalog_name, counts, defaults=None):
  catalog_path=f'game/data/{catalog_name}.json'
  folder=f'assets/garden_guard_s5_{collection}/'
  catalog=self.load(catalog_path)
  policy=self.load(f'tools/policy_garden_guard_s5_{collection}.json')
  self.require(sha(exact_file(self.root,catalog_path).read_bytes())==policy['catalog_sha256'],
               'scene_shop_catalog',catalog_path)
  products={item['id']:item for item in catalog['items']}
  self.require(catalog['version']==1 and len(products)==len(catalog['items'])==sum(counts.values())
               and set(products)==set(catalog['visuals']),
               'scene_shop_products',catalog_path)
  if defaults is None:
   self.require(set(catalog['targets'])==set(counts),'scene_shop_targets',catalog_path)
  else:
   self.require(catalog.get('default_images')=={target:f'res://{folder}{name}' for target,name in defaults.items()}
                and bool(policy.get('license')),'scene_shop_defaults',catalog_path)
  for target,count in counts.items():
   self.require(sum(item['targets']==[target] for item in products.values())==count,
                'scene_shop_category',target)
  referenced={f'{folder}{name}' for name in (defaults or {}).values()}
  for id,item in products.items():
   self.require(item['slot']=='skin' and item['kind']=='scene' and item['price']>0,
                'scene_shop_product',id)
   visual=catalog['visuals'][id]
   versions=set(visual['variants'])
   required={'daikon','leafy','edamame'} if item['targets']==['scene_seed'] else {'default'}
   self.require(versions==required and visual['texture'] in visual['variants'].values(),
                'scene_shop_variants',id)
   referenced.update(path.removeprefix('res://') for path in visual['variants'].values())
  image_count=sum(counts.values())+counts['scene_seed']*2+len(defaults or {})
  self.require(len(referenced)==image_count and referenced==set(policy['images']) and bool(policy['provenance']),
               'scene_shop_images',catalog_path)
  for path,digest in policy['images'].items():
   self.require(path.startswith(folder) and path not in approved,
                'scene_shop_path',path)
   raw=exact_file(self.root/'game',path).read_bytes()
   self.require(sha(raw)==digest,'scene_shop_image',path)
   svg=ET.fromstring(raw)
   self.require(not any(element.tag.endswith('text') for element in svg.iter())
                and 72<=int(svg.attrib['height'])<=120 and 112<=int(svg.attrib['width'])<=160,
                'scene_shop_canvas',path)
   approved[path]=digest
  self.stages[collection]={'status':'checked','products':len(products),'images':image_count}
 def check_shop_disguises(self, approved):
  manifest_path = 'research/garden-guard/shop_disguises/revision2/manifest.json'
  catalog_path = 'game/data/s5_shop_disguises.json'
  approval = self.load('tools/policy_garden_guard_s5_shop_disguises_v2.json')
  manifest = self.load(manifest_path)
  data = self.load(catalog_path)
  for path, digest in approval['previous_approval'].items():
   self.require(sha(exact_file(self.root, path).read_bytes()) == digest, 'disguise_history', path)
  self.require(sha(exact_file(self.root, manifest_path).read_bytes()) == approval['manifest_sha256'],
               'disguise_manifest', manifest_path)
  self.require(sha(exact_file(self.root, catalog_path).read_bytes()) == manifest['catalog_sha256'],
               'disguise_catalog', catalog_path)
  for path, digest in manifest['source_masters'].items():
   self.require(sha(exact_file(self.root, path).read_bytes()) == digest, 'disguise_master', path)
  products = {item['id']: item['targets'] for item in data['items']}
  self.require(data['version'] == 1 and len(data['items']) == len(products) == len(data['visuals']) == 4
               and set(products) == set(data['visuals'])
               and sorted(products.values()) == [['claude'], ['claude'], ['deepseek'], ['deepseek']]
               and all(item['kind'] == item['slot'] == 'skin' and item['price'] == 60 for item in data['items']),
               'disguise_products', catalog_path)
  images = {image['id']: image for image in manifest['images']}
  for image in manifest['images']:
   path = image['target'][6:]
   self.require(path.startswith('assets/garden_guard_s5_shop_disguises/') and path not in approved,
                'disguise_target', path)
   raw = exact_file(self.root / 'game', path).read_bytes()
   self.require(sha(raw) == image['sha256'] and image_metadata(raw) == (*image['canvas'], 1),
                'disguise_image', path)
   approved[path] = image['sha256']
  originals = {actor['id']: actor for actor in self.policy['actors']}
  frames, masks, used_images = {}, set(), set()
  clips = count = 0
  for resource in manifest['resources']:
   actor, context, product = (resource[k] for k in ('actor', 'context', 'product'))
   key = f'{actor}/{product}/{context}'
   frames[key] = resource['resource']
   self.require(products.get(product) == [actor], 'disguise_binding', key)
   raw = exact_file(self.root / 'game', resource['resource'][6:]).read_bytes()
   self.require(sha(raw) == resource['sha256'], 'disguise_resource_hash', key)
   base = originals[('life_' if context == 'life' else '') + actor]
   self.require([c['name'] for c in resource['clips']] == [c['name'] for c in base['clips']],
                'disguise_clips', key)
   self.require(set(data['poses'].get(key, {})) == {c['name'] for c in base['clips']},
                'disguise_pose_clips', key)
   cell = 512 if context == 'life' else 128
   for clip, old in zip(resource['clips'], base['clips']):
    name = clip['name']
    entries = data['poses'].get(key, {}).get(name, {})
    image = images[clip['source_alias']]
    used_images.add(clip['source'])
    authored = image['provenance']['timeline']
    self.require(len(authored) == len(set(authored)) == clip['frames'],
                 'disguise_transition_coverage', key + '/' + name)
    self.require(all(clip[k] == old[k] for k in ['name', 'fps', 'loop', 'frames'])
                 and clip['cell'] == [cell, cell] and clip['source'] == image['target']
                 and image['canvas'] == [cell * clip['frames'], cell],
                 'disguise_animation_contract', key + '/' + name)
    self.require(set(entries) == {str(i) for i in range(clip['frames'])}
                 and all('head' in entry for entry in entries.values()), 'disguise_poses', key + '/' + name)
    clips += 1
    count += clip['frames']
   if actor == 'claude':
    masks.add(key)
    mask_clips = data['masks'].get(key, {})
    self.require(set(mask_clips) == {c['name'] for c in base['clips']}, 'disguise_masks', key)
    used_images.update(mask_clips.values())
  self.require(frames == data['frames'] and set(frames) == set(data['poses'])
               and set(frames) == {f'{actors[0]}/{product}/{context}' for product, actors in products.items() for context in ('battle', 'life')}
               and masks == set(data['masks']), 'disguise_coverage', catalog_path)
  self.require(len(images) == len(manifest['images']) == 120 and used_images == {i['target'] for i in images.values()}
               and len(manifest['resources']) == 8 and clips == 80 and count == 312,
               'disguise_counts', manifest_path)
  self.disguise_policy = manifest
  self.stages['shop_disguises'] = {'status': 'checked', 'products': 4, 'images': len(images),
                                  'resources': len(frames), 'animations': clips, 'frames': count}
 def check_shop_expansion(self,approved):
  policy=self.load('tools/policy_garden_guard_s5_shop_expansion.json')
  data=self.load('game/data/s5_shop_expansion.json')
  base=self.load('game/data/s5_shop_catalog.json')
  self.require(sha(exact_file(self.root,'game/data/s5_shop_expansion.json').read_bytes())==policy['data_sha256'],'shop_expansion_hash','Second collection data')
  self.require(data['version']==1 and len(data['items'])==policy['products']==33 and len(data['targets'])==12,'shop_expansion_products','22 hats, 8 hair accessories and 3 floating accessories')
  ids={row['id'] for row in data['items']}
  self.require(len(ids)==33 and ids==set(data['visuals']) and ids.isdisjoint(row['id'] for row in base['items']),'shop_expansion_ids','Distinct product identities')
  for kind,slot,amount in [('hat','head',22),('hair','head',8),('aura','aura',3)]:
   self.require(sum(row['kind']==kind and row['slot']==slot for row in data['items'])==amount,'shop_expansion_slots',kind)
  all_targets=set(data['targets'])|{'bigmouth','claude','slime','armadillo'}
  for actor in all_targets:
   self.require(sum(actor in row['targets'] and row['kind']=='hat' for row in data['items'])>=4,'shop_expansion_variety',actor)
  for row in data['items']:
   self.require(bool(row['targets']) and set(row['targets'])<=all_targets,'shop_expansion_targets',row['id'])
  paths=set()
  for row in policy['images']:
   path=row['path']
   self.require(path.startswith('assets/garden_guard_s5_shop_expansion/') and path not in approved and bool(row['provenance']),'shop_expansion_art',path)
   raw=exact_file(self.root/'game',path).read_bytes()
   self.require(sha(raw)==row['sha256'],'shop_expansion_image',path)
   svg=ET.fromstring(raw)
   self.require(not any(e.tag.endswith('text') for e in svg.iter()) and int(svg.attrib['width'])==128 and int(svg.attrib['height']) in [64,128],'shop_expansion_canvas',path)
   approved[path]=row['sha256'];paths.add('res://'+path)
  self.require(len(paths)==33 and paths=={row['texture'] for row in data['visuals'].values()},'shop_expansion_textures','Every product has unique artwork')
  resources={row['resource']:row for row in self.policy['actors']}
  count=0
  for actor,target in data['targets'].items():
   for context in (['battle','life'] if target['guardian'] else ['battle']):
    key=f'{actor}/default/{context}'
    source=resources[data['sources'][key]]
    self.require(source['id']==('life_' if context=='life' else '')+target['renderer'],'shop_expansion_renderer',key)
    clips=data['poses'][key]
    self.require(set(clips)=={clip['name'] for clip in source['clips']},'shop_expansion_clips',key)
    for clip in source['clips']:
     frames=clips[clip['name']]
     self.require(set(frames)=={str(i) for i in range(clip['frames'])},'shop_expansion_frames',key+'/'+clip['name'])
     self.require(all('head' in pose for pose in frames.values()),'shop_expansion_heads',key+'/'+clip['name'])
     count+=len(frames)
  self.require(len(data['sources'])==len(data['poses'])==18 and count==policy['poses']==508,'shop_expansion_coverage','All 508 second-collection frames')
  armadillo=next(row for row in self.policy['actors'] if row['id']=='armadillo')
  extra=data['extra_heads']
  self.require(set(extra)=={'armadillo/default/battle','armadillo/armadillo_garden/battle'},'shop_expansion_armadillo','Both armadillo looks')
  for key,clips in extra.items():
   self.require(set(clips)=={c['name'] for c in armadillo['clips']},'shop_expansion_armadillo',key)
   for clip in armadillo['clips']:
    self.require(set(clips.get(clip['name'],{}))=={str(i) for i in range(clip['frames'])},'shop_expansion_armadillo',key+'/'+clip['name'])
  self.stages['shop_expansion']={'status':'checked','products':33,'targets':12,'poses':count}
 def check_shop(self,approved):
  extension=self.load('tools/policy_garden_guard_s5_shop.json');self.shop_policy=extension
  rows=extension['images'];manifest=self.load('research/garden-guard/generated_art_manifest_s5_shop.json')
  self.require(rows==manifest and len(rows)==162,'shop_approval','Separate shop manifest must match its sealed increment')
  self.require(extension['counts']=={'images':162,'png':144,'svg':18,'resources':6,'animations':48,'frames':169,'body_poses':338,'head_poses':300,'products':18},'shop_counts','Exact reviewed first 18 products')
  for group in ['evidence','source_masters','frozen_baseline']:
   for path,digest in extension[group].items():self.require(sha(exact_file(self.root,path).read_bytes())==digest,'shop_'+group,path)
  for row in rows:
   self.require(row['target'].startswith('res://assets/garden_guard_s5_shop/') and row.get('status')=='complete' and bool(row.get('provenance')) and bool(row.get('license')),'shop_art',row['id'])
   path=exact_file(self.root/'game',row['target'][6:]);raw=path.read_bytes()
   self.require(sha(raw)==row['sha256'],'shop_image_hash',row['target'])
   if path.suffix=='.svg':
    tree=ET.fromstring(raw);size=[int(tree.attrib['width']),int(tree.attrib['height'])];self.require(not any(e.tag.endswith('text') for e in tree.iter()),'shop_placeholder',row['id'])
   else:
    w,h,frames=image_metadata(raw);size=[w,h];self.require(frames==1,'shop_preview_import',row['id'])
   self.require(size==row['canvas'],'shop_canvas',row['id']);approved[row['target'][6:]]=row['sha256']
  config=self.load('game/data/s5_cosmetic_art.json');catalog=self.load('game/data/s5_shop_catalog.json')
  self.require(config.get('ready') is True and config.get('version')==1 and catalog.get('version')==1,'shop_not_ready','Runtime shop art ready')
  self.require(len(catalog['items'])==18 and set(config['items'])=={x['id'] for x in catalog['items']},'shop_products','Every product has reviewed visual data')
  base={x['id']:x for x in self.policy['actors']};images={x['id']:x for x in rows};resources=extension['resources']
  self.require(len(resources)==6 and sum(len(x['clips']) for x in resources)==48 and sum(c['frames'] for x in resources for c in x['clips'])==169,'shop_animation_counts','48 skin clips / 169 true frames')
  poses=heads=0;expected_keys=set();expected_frames={}
  for resource in resources:
   _,actor,context=resource['id'].split('_');original=base[('life_' if context=='life' else '')+actor]
   self.require(sha(exact_file(self.root/'game',resource['resource'][6:]).read_bytes())==resource['sha256'],'shop_resource_hash',resource['resource'])
   self.require([c['name'] for c in resource['clips']]==[c['name'] for c in original['clips']],'shop_animation_mapping',resource['id'])
   for clip,old in zip(resource['clips'],original['clips']):
    self.require(all(clip[k]==old[k] for k in ['name','frames','fps','loop']),'shop_animation_contract',resource['id']+'/'+clip['name'])
    self.require(clip['cell']==([512,512] if actor=='claude' and context=='life' else [128,128]) and clip['source']==images[clip['source_alias']]['target'],'shop_animation_source',clip['source_alias'])
   expected_frames[actor+'/'+actor+'_garden/'+context]=resource['resource']
   for skin in ['default',actor+'_garden']:
    key=actor+'/'+skin+'/'+context;expected_keys.add(key)
    self.require(set(config['poses'].get(key,{}))=={c['name'] for c in original['clips']} and set(config['masks'].get(key,{}))=={c['name'] for c in original['clips']},'shop_pose_clips',key)
    for clip in original['clips']:
     entries=config['poses'].get(key,{}).get(clip['name'],{})
     self.require(set(entries)=={str(i) for i in range(clip['frames'])},'shop_pose_frames',key+'/'+clip['name'])
     for entry in entries.values():
      poses+=1
      if actor!='armadillo':
       heads+=1;self.require('head' in entry and len(entry['head']['position'])==2 and all(isinstance(v,(int,float)) and -128<=v<=128 for v in entry['head']['position']),'shop_head_pose',key)
     mask=config['masks'].get(key,{}).get(clip['name'],'');self.require(mask[6:] in approved,'shop_mask',key+'/'+clip['name'])
  self.require(config['frames']==expected_frames and set(config['poses'])==expected_keys and set(config['masks'])==expected_keys and poses==338 and heads==300,'shop_pose_coverage','All default/new looks and actions covered')
  self.stages['shop']={'status':'checked',**extension['counts']}
 def inspect_s3(self,binary,game):
  # Extend only the inspection input; all original policy and library assertions
  # above still use the untouched frozen S5 approval.
  original=self.policy
  if hasattr(self,'shop_policy'):
   self.policy=json.loads(json.dumps(original));self.policy['actors']+=self.shop_policy['resources'];self.policy['generated_assets']+=self.shop_policy['images']
   if hasattr(self, 'disguise_policy'):
    self.policy['actors'] += self.disguise_policy['resources']
    self.policy['generated_assets'] += self.disguise_policy['images']
  try:super().inspect_s3(binary,game)
  finally:self.policy=original
 def check_hd_life(self,approved):
  extension=self.load('tools/policy_garden_guard_s5_hd.json')
  rows=extension['files'];processing={x['id']:x for x in self.load('research/garden-guard/s5/processing.json')}
  expected={}
  for actor in ['deepseek','claude']:
   resource=next(a for a in self.policy['actors'] if a['id']=='life_'+actor)
   for clip in resource['clips']:expected[(actor,clip['name'])]=clip
  self.require(len(rows)==28 and {(x['actor'],x['clip']) for x in rows}==set(expected),'hd_mapping','Exactly both characters and all 14 original clips')
  bindings={}
  for row in rows:
   actor,clip=row['actor'],row['clip'];original=processing.get('s5_life_'+actor+'_'+clip,{})
   self.require(all(row.get(k)==original.get(k) for k in ['source','source_sha256','frames','frame_order','bounds']),'hd_provenance',actor+'/'+clip)
   self.require(row['target']==f'res://assets/garden_guard_s5/life_hd/{actor}/{clip}.png','hd_target',row['target'])
   self.require(row['canvas']==[512*row['frames'],512],'hd_canvas',row['target'])
   self.require(sha(exact_file(self.root,row['source']).read_bytes())==row['source_sha256'],'hd_source_hash',row['source'])
   raw=exact_file(self.root/'game',row['target'][6:]).read_bytes()
   self.require(sha(raw)==row['sha256'],'hd_hash',row['target'])
   self.require(image_metadata(raw)==(row['canvas'][0],512,1),'hd_canvas',row['target'])
   approved[row['target'][6:]]=row['sha256']
   bindings.setdefault(actor,{})[clip]=row['target']
  self.require(self.load('game/data/art_library.json').get('life_hd')==bindings,'hd_binding','HD sheet bindings exact')
 def check_new_game(self,approved,require_game,godot):
  game=self.root/'game'
  if not (game/'project.godot').is_file():
   self.stages['game']={'status':'not_checked','reason':'No project'}
   if require_game:self.error('game_missing','S5 project required')
   return
  aliases={x['alias']:x['target'] for x in self.policy['files']}
  aliases.update({x['id']:x['target'] for x in self.policy['generated_assets']})
  typing=self.typing_art()
  aliases[typing['id']]=typing['target']
  retired_planter=aliases['planter']
  aliases['planter']=self.load('game/data/s5_shop_scene_models.json')['default_images']['scene_plot']
  refs=set()
  for p in game.rglob('*'):
   if not p.is_file() or '.godot' in p.relative_to(game).parts:continue
   relative=p.relative_to(game).as_posix()
   if p.suffix.lower() in IMAGE_SUFFIXES:
    self.require(relative in approved,'unregistered_image',relative)
    if relative in approved:self.require(sha(p.read_bytes())==approved[relative],'deployed_hash',relative)
   if p.suffix.lower() in TEXT_SUFFIXES|{'.json'}:
    text=p.read_text('utf-8-sig');self.require(not re.search(r'(?:["\s][A-Za-z]:[\\/]|research/|\.\./)',text),'external_path',relative)
    self.require(retired_planter not in text,'retired_planter_reference',relative)
    for path in re.findall(r'"(res://[^"\n]+)"',text):
     if '%' in path or path.endswith('/') or path=='res://assets/audio/':continue
     try:exact_file(game,path[6:])
     except ValueError as exc:self.error('missing_reference',str(exc))
     refs.add(path[6:])
  for path in approved:
   if path!=retired_planter[6:]:self.require(path in refs,'missing_art_reference',path)
  library=self.load('game/data/art_library.json')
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
