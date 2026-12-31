"""Strict S5 approval, frozen inheritance and real Godot inspection."""
import json,os,re,shutil,xml.etree.ElementTree as ET
from pathlib import Path
from check_s4 import S4Checker
from reviewed_s7_content import matches_receipt
from check_assets import IMAGE_SUFFIXES,TEXT_SUFFIXES,exact_file,image_metadata,sha
from cute_ui_assets import check_cute_ui
from yard_art_assets import check_yard_art

# Original art/voice policies remain frozen. Only these files move outside res://.
RUNTIME_RETIREMENT = 'research/garden-guard/retired-runtime-20261215'
FRUIT_BUILD_INPUT = 'assets/garden_guard/s5_fruit_kit/result_blank.png'
RETIRED_VOICE = frozenset(
 'assets/audio/s5/fruit_machine_v3/voice/' + name
 for name in ('bonus_trigger.wav', 'fruit_voice_random_big.wav')
)
RETIRED_SFX = frozenset({"assets/audio/s5/new_friend.wav"})
class S5Checker(S4Checker):
 def __init__(self,root):super().__init__(root);self.stage='S5'
 def refresh_hash(self,path,previous):
  replacement=self.guardian_refresh['replacements'].get(path)
  if replacement is None:return previous
  self.require(replacement['previous_sha256']==previous,'guardian_refresh_base',path)
  self.refresh_checked.add(path)
  return replacement['sha256']
 def check_profile(self):
  approved=super().check_profile();old=self.policy;self.stage='S5'
  self.guardian_refresh=self.load('tools/policy_garden_guard_s5_guardian_refresh.json')
  self.refresh_checked=set()
  self.require(set(self.guardian_refresh['actors'])=={'deepseek','claude'}
               and bool(self.guardian_refresh['provenance']),'guardian_refresh_provenance','Two original character designs')
  for path,digest in self.guardian_refresh['sources'].items():
   self.require(sha(exact_file(self.root,path).read_bytes())==digest,'guardian_refresh_source',path)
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
   f=exact_file(self.root/'game',item['target'][6:]);raw=f.read_bytes()
   digest=self.refresh_hash('game/'+item['target'][6:],item['sha256'])
   if item['id']=='s5_tool_decoy':
    revision=self.load('tools/policy_s7_frontline_scarecrow.json')['ui']
    self.require(revision['id']==item['id'] and revision['target']==item['target'] and revision['previous_sha256']==digest,'scarecrow_ui_source',item['id'])
    digest=revision['sha256'] if b'\r\n' in raw else revision['lf_sha256']
   self.require(sha(raw)==digest,'generated_hash',item['id'])
   if f.suffix=='.svg':
    tree=ET.fromstring(raw);size=[int(tree.attrib['width']),int(tree.attrib['height'])];self.require(not any(e.tag.endswith('text') for e in tree.iter()),'art_placeholder',item['id'])
   else:
    w,h,frames=image_metadata(raw);size=[w,h];self.require(frames==1,'preview_import',item['id'])
   self.require(size==item['canvas'],'generated_canvas',item['id']);approved[item['target'][6:]]=digest
  for group in ['inherited_s4_audit','frozen_s4_runtime','s5_provenance']:
   for path,digest in policy[group].items():self.require(sha(exact_file(self.root,path).read_bytes())==digest,'frozen_drift',path)
  for r in plan['new_resources']:
   if r['context']=='fx':
    actual=next((x for x in policy['effects'] if x['resource']==r['target']),{});clip=r['clips'][0];self.require(all(actual.get(k)==v for k,v in clip.items()) and actual.get('clip')==clip['name'],'animation_mapping',r['id'])
   else:
    actual=next((x for x in policy['actors'] if x['resource']==r['target']),{});self.require(actual.get('clips')==r['clips'] and actual.get('context')==r['context'],'animation_mapping',r['id'])
  self.require(len(approved)==400 and len(policy['actors'])==22 and len(policy['effects'])==13,'counts','400 images/35 resources')
  self.policy=policy
  timelines=self.guardian_refresh['timelines']
  expected_timelines={}
  for actor in policy['actors']:
   guardian=actor['id'].removeprefix('life_')
   if guardian not in self.guardian_refresh['actors']:continue
   for clip in actor['clips']:
    expected_timelines[f"{guardian}/{actor['context']}/{clip['name']}"]=clip['frames']
  self.require(set(timelines)==set(expected_timelines),'guardian_refresh_clips','Both guardians have complete battle and life clips')
  for path,count in expected_timelines.items():
   sequence=timelines.get(path,[])
   self.require(len(sequence)==len(set(sequence))==count,'guardian_refresh_timeline',path)
  self.check_hd_life(approved)
  self.check_shop(approved)
  self.check_shop_expansion(approved)
  self.check_shop_disguises(approved)
  counts={'scene_plot':6,'scene_seed':6,'scene_home':0,'scene_cart':4,'scene_basket':4}
  self.check_scene_shop(approved, 'scene_shop', 's5_shop_scenes', counts)
  self.check_scene_shop(approved, 'scene_models', 's5_shop_scene_models',
                        {'scene_plot':6,'scene_seed':6,'scene_home':0,'scene_cart':6,'scene_basket':6},
                        {'scene_plot': 'field_default.svg'})
  typing=self.check_typing_art(approved)
  typing+=self.check_s6_typing_art(approved)
  card_pack=self.check_card_pack(approved)
  garden_art=self.check_garden_art(approved)
  self.check_root_bun_art(approved)
  thrower=self.check_shell_thrower(approved)
  self.check_radish_cat_idle(approved)
  support=self.check_battle_support(approved)
  furniture=self.check_pet_furniture(approved)
  sky_images=self.check_sky_art(approved)
  scene_images=self.check_scene_art(approved)
  arcade_covers=self.check_arcade_covers(approved)
  self.check_s7_lobby_art(approved)
  battle_polish=self.check_battle_polish(approved)
  png=sum(path.endswith('.png') for path in approved)
  clips=[clip for row in support['resources'] for clip in row['clips']]
  support_images=len(support['images'])
  self.stages['scene_art']={'status':'checked','images':scene_images}
  self.stages['arcade_covers']={'status':'checked','images':arcade_covers}
  self.stages['battle_polish']={'status':'checked','images':battle_polish}
  self.stages['garden_guard_profile']={'status':'checked','images':len(approved),'baseline_images':400,'hd_images':28,'shop_images':len(approved)-430-typing-card_pack-garden_art-1-thrower-support_images-len(furniture)-sky_images,'sky_images':sky_images,'pet_furniture_images':len(furniture),'typing_images':typing,'card_pack_images':card_pack,'garden_crop_images':garden_art,'revised_meal_images':1,'thrower_images':thrower,'radish_cat_idle_images':2,'battle_support_images':support_images,'png':png,'svg':len(approved)-png,'resources':51+len(support['resources']),'animations':331+len(clips),'frames':1199+sum(clip['frames'] for clip in clips)}
  self.check_seed_v2(approved)
  self.check_marble_v2(approved)
  self.check_s7_2b_art(approved)
  self.check_cabinet_art(approved)
  check_cute_ui(self, approved)
  check_yard_art(self, approved)
  self.check_s7_4_battle_maps(approved)
  self.check_s7_4_landmark_homes(approved)
  self.check_s7_4_atmosphere(approved)
  self.check_s7_5b_boss_art(approved)
  self.check_active_skill_art(approved)
  scarecrows=self.load('tools/policy_s7_frontline_scarecrow.json')
  self.require(scarecrows['id']=='scarecrow_art_20261219' and bool(scarecrows['provenance']) and [r['clip'] for r in scarecrows['atlas']]==['attack','death','dusk_attack','dusk_death'],'frontline_scarecrow_source','retained original and selected dusk battle clips')
  for r in scarecrows['atlas']:
   rel='assets/garden_guard/frontline_scarecrow/'+r['clip']+'.png'
   raw=exact_file(self.root/'game',rel).read_bytes()
   self.require(r['target']=='res://'+rel and sha(raw)==r['sha256'] and image_metadata(raw)==(960,160,1) and r['cell']==[160,160] and r['frames']==6 and r['feet']==[80,140],'frontline_scarecrow_sheet',rel)
   approved[rel]=r['sha256']
  counterraid=self.load('tools/policy_s7_counterraid_props.json')
  self.require(counterraid['id']=='counterraid_props_20261219' and bool(counterraid['provenance']) and [r['slug'] for r in counterraid['assets']]==['acorn','leaf'],'counterraid_art_source','two original G032 props')
  for r in counterraid['assets']:
   rel='assets/garden_guard_s7_4/special_pilots/counterraid_'+r['slug']+'_den.png'
   raw=exact_file(self.root/'game',rel).read_bytes()
   self.require(r['target']=='res://'+rel and sha(raw)==r['sha256'] and image_metadata(raw)==tuple(r['canvas'])+(1,),'counterraid_art_image',rel)
   approved[rel]=r['sha256']
  sluice=self.load('tools/policy_s7_sluice_art.json')
  rel='assets/garden_guard_s7_4/special_pilots/sluice_gear_base.png'
  raw=exact_file(self.root/'game',rel).read_bytes()
  self.require(sluice['id']=='sluice_gear_base_g038' and sluice['target']=='res://'+rel and bool(sluice['provenance']) and sha(raw)==sluice['sha256'] and image_metadata(raw)==(174,206,1),'sluice_art_image',rel)
  approved[rel]=sluice['sha256']
  shallow=self.load('tools/policy_s7_sluice_water_art.json')
  rel='assets/garden_guard_s7_4/special_pilots/sluice_shallow_water.png'
  raw=exact_file(self.root/'game',rel).read_bytes()
  self.require(shallow['id']=='sluice_shallow_water_g038' and shallow['target']=='res://'+rel and bool(shallow['provenance']) and sha(raw)==shallow['sha256'] and image_metadata(raw)==(308,74,1),'sluice_shallow_art_image',rel)
  approved[rel]=shallow['sha256']
  g152=self.load('tools/policy_s7_g152_inset_sluice_art.json')
  expected={'g152_inset_gate.png':(336,76), 'g152_road_film.png':(296,78)}
  self.require(g152['id']=='g152_inset_sluice_art_20261219' and g152['art_source']=='host_image' and [a['target'].rsplit('/',1)[-1] for a in g152['art']]==list(expected),'g152_inset_art_source_gate','two approved G152 originals')
  for asset in g152['art']:
   name=asset['target'].rsplit('/',1)[-1]
   rel='assets/garden_guard_s7_4/special_pilots/'+name
   raw=exact_file(self.root/'game',rel).read_bytes()
   self.require(asset['target']=='res://'+rel and bool(asset['provenance']) and sha(raw)==asset['sha256'] and tuple(asset['canvas'])==expected[name] and image_metadata(raw)==(*expected[name],1),'g152_inset_art_image',rel)
   approved[rel]=asset['sha256']
  self.check_footer_and_chestnut_art(approved)
  png=sum(path.endswith('.png') for path in approved)
  self.stages['garden_guard_profile'].update(images=len(approved),png=png,svg=len(approved)-png)
  return approved

 def check_footer_and_chestnut_art(self,approved):
  footer=self.load('tools/policy_s5_pinball_hd_footer.json')
  rel='assets/garden_guard/ui/cute_kit/scene/pinball/pin_footer_keys_hd.png'
  raw=exact_file(self.root/'game',rel).read_bytes()
  consumer=exact_file(self.root,footer['consumer']).read_text('utf8')
  self.require(footer['id']=='pinball_footer_hd_20261218' and bool(footer['provenance']) and footer['target']=='res://'+rel and sha(raw)==footer['sha256'] and image_metadata(raw)==(352,180,1) and footer['target'] in consumer and exact_file(self.root,footer['generator']).is_file(),'pinball_footer_art',rel)
  expected=[(f,s) for f in ('ivory','gold','tool') for s in ('normal','hover','pressed','disabled')]
  self.require([(r['family'],r['state']) for r in footer['tiles']]==expected,'pinball_footer_tiles',rel)
  for i,r in enumerate(footer['tiles']):
   name='pin_key_'+r['family']+'_'+r['state']
   width=80 if r['family']=='tool' else 88
   source='design/cute-ui-design-kit/07-art/pinball/png/@2x/'+name+'.png'
   data=exact_file(self.root,source).read_bytes()
   self.require(r['source']==source and r['source_rect']==[88*(i%4),60*(i//4),width,60] and sha(data)==r['sha256'] and image_metadata(data)==(width,60,1),'pinball_footer_tile',name)
  approved[rel]=footer['sha256']
  chestnut=self.load('tools/policy_s7_chestnut_battle_art.json')
  source=exact_file(self.root,chestnut['source_note']).read_text('utf8')
  frames=set(self.load('game/data/s7_chestnut_slinger.json')['frames'].values())
  self.require(chestnut['id']=='chestnut_slinger_battle_art_20261218' and bool(chestnut['provenance']) and [r['slug'] for r in chestnut['sheets']]==['chestnut_slinger','chestnut_slinger_tea'],'chestnut_art_source','two original battle sheets')
  for r in chestnut['sheets']:
   rel='assets/garden_guard_s5/chestnut_slinger/'+r['slug']+'_battle.png'
   raw=exact_file(self.root/'game',rel).read_bytes()
   master=exact_file(self.root,r['master']).read_bytes()
   resource=exact_file(self.root/'game',r['resource'][6:]).read_text('utf8')
   self.require(r['target']=='res://'+rel and sha(raw)==r['sha256'] and image_metadata(raw)==(512,384,1) and r['cell']==[128,128] and sha(master)==r['master_sha256'] and r['master_sha256'] in source and image_metadata(master)==(1448,1086,1) and r['resource'] in frames and r['target'] in resource,'chestnut_battle_art',rel)
   approved[rel]=r['sha256']

 def check_active_skill_art(self, approved):
  path='tools/policy_garden_guard_active_skill_fx.json'
  policy=self.load(path)
  generator=exact_file(self.root,policy['generator'])
  self.require(policy.get('id')=='active_skill_fx' and bool(policy.get('provenance'))
               and sha(generator.read_bytes())==policy.get('generator_sha256')
               and all(sha(exact_file(self.root,policy[k]).read_bytes())==policy[k+'_sha256']
                       for k in ('assembler','sound_generator')),
               'active_skill_fx_source',path)
  base={row['id'] for row in self.load('game/data/s5_rules.json')['tools']}
  rows=policy['images']
  mapping=policy['skills']
  expected_skills=base|{'quiet_whistle','store_bolt'}
  self.require(set(mapping)==expected_skills and policy.get('fps')==24,
               'active_skill_fx_coverage',path)
  mapped_ids=[sid for ids in mapping.values() for sid in ids]
  row_ids=[row['id'] for row in rows]
  self.require(len(rows)==11 and len(set(row_ids))==len(rows) and set(row_ids)==set(mapped_ids),
               'active_skill_fx_atlas_count',path)
  total_frames=0
  for row in rows:
   relative='assets/garden_guard/active_skill_fx/'+row['id']+'.png'
   raw=exact_file(self.root/'game',relative).read_bytes()
   tw,th=row['tile']
   gx,gy=row['grid']
   cw,ch=row['canvas']
   frames=int(row['frames'])
   total_frames+=frames
   self.require(relative not in approved and row['target']=='res://'+relative,
                'active_skill_fx_path',relative)
   self.require(sha(raw)==row['sha256'] and image_metadata(raw)==(cw,ch,1)
                and cw==tw*gx and ch==th*gy and 1<=frames<=gx*gy
                and row.get('skill') in mapping and row['id'] in mapping[row['skill']],
                'active_skill_fx_atlas',relative)
   approved[relative]=row['sha256']
  sounds=policy['audio']
  self.require(set(sounds)==expected_skills|{'cart_hit','straw_shot'},'active_skill_fx_sound_coverage',path)
  for id,clip in sounds.items():
   relative='assets/garden_guard/active_skill_fx/skill_'+id+'.tres'
   raw=exact_file(self.root/'game',relative).read_bytes()
   self.require(clip['target']=='res://'+relative and sha(raw)==clip['sha256']
                and raw.startswith(b'[gd_resource type="AudioStreamWAV" format=3]')
                and b'mix_rate = 22050' in raw and b'loop_mode' not in raw,
                'active_skill_fx_sound',relative)
  self.stages['active_skill_fx']={'status':'checked','images':len(rows),'frames':total_frames,'skill_effects':len(mapping),'sounds':len(sounds)}


 def check_s7_5b_boss_art(self, approved):
  path='tools/policy_garden_guard_s7_5b.json'
  policy=self.load(path)
  rows=policy.get('images',[])
  prefix='assets/garden_guard_s7_5b/'
  expected={f'res://{prefix}{level}/{pose}.png' for level in ('g050','g100','g150','g200','g300')
            for pose in (('idle',) if level=='g300' else ('idle','cast'))}
  self.require(policy.get('id')=='s7_5b_regional_bosses' and bool(policy.get('provenance'))
               and bool(policy.get('license')) and len(rows)==len(expected)
               and {row.get('target') for row in rows}==expected,'s7_5b_policy',path)
  for row in rows:
   if row.get('target') not in expected:continue
   relative=row['target'][6:]
   self.require(relative not in approved,'s7_5b_duplicate',relative)
   sources=row.get('source_records',[])
   level=relative.split('/')[-2]
   self.require(bool(sources) and all(s.startswith('design/garden-guard/s7-5b/'+level+'/')
                                     and bool(exact_file(self.root,s).read_bytes()) for s in sources),
                's7_5b_provenance',relative)
   raw=exact_file(self.root/'game',relative).read_bytes()
   self.require(sha(raw)==row['sha256'],'s7_5b_hash',relative)
   self.require(row.get('canvas')==[512,384] and row.get('pivot')==[256,364]
                and image_metadata(raw)==(512,384,1) and raw[25]==6,'s7_5b_rgba_canvas',relative)
   approved[relative]=row['sha256']
  self.stages['s7_5b_regional_boss_art']={'status':'checked','images':len(rows)}

 def check_s7_4_battle_maps(self, approved):
  path='tools/policy_garden_guard_s7_4.json'
  policy=self.load(path)
  self.require(policy.get('id')=='s7_4_battle_maps' and bool(policy.get('provenance'))
               and bool(policy.get('license')) and bool(policy.get('manifest')),
               's7_4_provenance',path)
  manifest_raw=exact_file(self.root,policy['manifest']).read_bytes()
  self.require(sha(manifest_raw)==policy.get('manifest_sha256'),'s7_4_manifest_hash',policy['manifest'])
  visual=self.load('game/data/s7_4_visual_themes.json')
  wl=visual.get('whitelist')
  rmap=visual.get('region_map',{})
  self.require(visual.get('batch')==policy.get('batch')
               and isinstance(wl,list) and set(wl)<=set(policy.get('whitelist',[]))
               and isinstance(rmap,dict) and set(rmap.keys())<=set(policy.get('regions',[])),
               's7_4_whitelist','game/data/s7_4_visual_themes.json')
  rows=policy['images']
  ids={row['id'] for row in rows}
  self.require(len(rows)>0 and len(ids)==len(rows),'s7_4_ids',path)
  for row in rows:
   relative=row['target'][6:]
   self.require(relative.startswith('assets/garden_guard_s7_4/') and relative not in approved,
                's7_4_target',relative)
   source=exact_file(self.root,row['source']).read_bytes()
   raw=exact_file(self.root/'game',relative).read_bytes()
   self.require(sha(source)==row['source_sha256'],'s7_4_source_hash',row['source'])
   self.require(sha(raw)==row['sha256'],'s7_4_hash',relative)
   self.require(image_metadata(raw)==(*row['canvas'],1),'s7_4_canvas',relative)
   approved[relative]=row['sha256']
  self.stages['s7_4_battle_maps']={'status':'checked','batch':policy.get('batch'),'images':len(rows)}

 def check_s7_4_atmosphere(self, approved):
  path='tools/policy_garden_guard_s7_4_atmosphere.json'
  policy=self.load(path)
  rows=policy['images']
  self.require(policy.get('id')=='s7_4_atmosphere_pilot' and bool(policy.get('provenance'))
               and len(rows)==10 and len({row['path'] for row in rows})==10,'s7_4_atmosphere_policy',path)
  for row in rows:
   relative=row['path']
   self.require(relative.startswith('assets/garden_guard_s7_4/atmosphere/') and relative not in approved,
                's7_4_atmosphere_target',relative)
   raw=exact_file(self.root/'game',relative).read_bytes()
   self.require(sha(raw)==row['sha256'],'s7_4_atmosphere_hash',relative)
   self.require(image_metadata(raw)==(*row['canvas'],1),'s7_4_atmosphere_canvas',relative)
   approved[relative]=row['sha256']
  self.stages['s7_4_atmosphere']={'status':'checked','images':len(rows)}

 def check_s7_4_landmark_homes(self, approved):
  path='tools/policy_garden_guard_s7_4_landmark_homes.json'
  policy=self.load(path)
  self.require(policy.get('id')=='s7_4_landmark_homes' and bool(policy.get('provenance'))
               and bool(policy.get('license')) and bool(policy.get('manifest')) and bool(policy.get('catalog')),
               's7_4_landmark_homes_provenance',path)
  manifest_raw=exact_file(self.root,policy['manifest']).read_bytes()
  self.require(sha(manifest_raw)==policy.get('manifest_sha256'),'s7_4_landmark_homes_manifest_hash',policy['manifest'])
  catalog_raw=exact_file(self.root,policy['catalog']).read_bytes()
  self.require(sha(catalog_raw)==policy.get('catalog_sha256'),'s7_4_landmark_homes_catalog_hash',policy['catalog'])
  catalog=self.load(policy['catalog'])
  skins=catalog.get('skins',[])
  defaults=[s for s in skins if s.get('role')=='default']
  shops=[s for s in skins if s.get('role')=='shop']
  self.require(len(skins)==31 and len(defaults)==6 and len(shops)==25
               and all(s.get('available_by_default') is True and s.get('price_gold') is None for s in defaults)
               and all(s.get('available_by_default') is False for s in shops),
               's7_4_landmark_homes_catalog',policy['catalog'])
  for retired in policy.get('retired_s5_home_assets',[]):
   self.require(not (self.root/'game'/retired).exists(),'s7_4_retired_home_exists',retired)
  rows=policy['images']
  ids={row['id'] for row in rows}
  self.require(len(rows)==62 and len(ids)==62,'s7_4_landmark_homes_ids',path)
  for row in rows:
   relative=row['target'][6:]
   self.require(relative.startswith('assets/garden_guard_s7_4/landmark_homes/') and relative not in approved,
                's7_4_landmark_homes_target',relative)
   source=exact_file(self.root,row['source']).read_bytes()
   raw=exact_file(self.root/'game',relative).read_bytes()
   self.require(sha(source)==row['source_sha256'],'s7_4_landmark_homes_source_hash',row['source'])
   self.require(sha(raw)==row['sha256'],'s7_4_landmark_homes_hash',relative)
   self.require(image_metadata(raw)==(*row['canvas'],1),'s7_4_landmark_homes_canvas',relative)
   approved[relative]=row['sha256']
  self.stages['s7_4_landmark_homes']={'status':'checked','skins':len(skins),'images':len(rows)}

 def check_s7_2b_art(self, approved):
  path='tools/policy_garden_guard_s7_2b.json'
  policy=self.load(path)
  self.require(policy['id']=='s7_2b' and bool(policy['provenance']),'s7_2b_provenance',path)
  for image in policy['images']:
   relative=image['target'][6:]
   raw=exact_file(self.root/'game',relative).read_bytes()
   source=exact_file(self.root,image['source']).read_bytes()
   self.require(sha(source)==image['source_sha256'],'s7_2b_source',image['source'])
   self.require(sha(raw)==image['sha256'],'s7_2b_hash',relative)
   self.require(image_metadata(raw)==(*image['canvas'],1),'s7_2b_canvas',relative)
   approved[relative]=image['sha256']
  self.stages['s7_2b_art']={'status':'checked','images':len(policy['images'])}


 def check_seed_v2(self, approved):
  '接种子第二轮美术：AI 生成原画 + 本地管路加工出的分层素材。'
  path='tools/policy_garden_guard_s5_seed_v2.json'
  policy=self.load(path)
  self.require(bool(policy.get('provenance')) and bool(policy.get('generator')) and bool(policy.get('build')),'seed_v2_provenance',path)
  folder='assets/garden_guard_s5_seed_v2/'
  directory=self.root/'game'/folder
  self.require(directory.is_dir(),'seed_v2_folder',folder)
  disk={p.name for p in directory.iterdir() if p.suffix.lower()=='.png'}
  self.require(disk==set(policy['images']),'seed_v2_images',path)
  for name,digest in policy['images'].items():
   relative=folder+name
   raw=exact_file(self.root/'game',relative).read_bytes()
   self.require(sha(raw)==digest,'seed_v2_image',relative)
   approved[relative]=digest
  self.stages['seed_v2']={'status':'checked','images':len(policy['images'])}

 def check_marble_v2(self, approved):
  '连珠小径方向 C 古园青苔石雕与定制 V2 石框美术资产。'
  path='tools/policy_garden_guard_s5_marble_v2.json'
  policy=self.load(path)
  self.require(bool(policy.get('provenance')) and bool(policy.get('generator')) and bool(policy.get('build')),'marble_v2_provenance',path)
  folder='assets/garden_guard_s5_marble_v2/'
  directory=self.root/'game'/folder
  self.require(directory.is_dir(),'marble_v2_folder',folder)
  disk={p.name for p in directory.iterdir() if p.suffix.lower()=='.png'}
  self.require(disk==set(policy['images']),'marble_v2_images',path)
  for name,digest in policy['images'].items():
   relative=folder+name
   raw=exact_file(self.root/'game',relative).read_bytes()
   self.require(sha(raw)==digest,'marble_v2_image',relative)
   approved[relative]=digest
  self.stages['marble_v2']={'status':'checked','images':len(policy['images'])}

 def check_cabinet_art(self, approved):
  policy=self.load('tools/policy_garden_guard_s5_cabinet_art.json')
  approval=policy['approval']
  self.require(policy['id']=='s5_cabinet_art' and approval['status']=='approved'
               and all(approval[key] for key in ('date','source','scope')),
               'cabinet_art_provenance','Both cabinet kits require recorded source and approval')
  self.cabinet_reference_art=set()
  counts={}
  archived=set()
  for kit,count in [('fruit',99),('reel',36)]:
   rows=policy['kits'][kit]['images']
   counts[f'{kit}_images']=len(rows)
   self.require(len(rows)==count,'cabinet_art_count',kit)
   for row in rows:
    name=row['file']
    path=f'assets/garden_guard/s5_{kit}_kit/{name}'
    self.require(re.fullmatch(r'[a-z0-9_]+\.png',name) is not None and path not in approved,
                 'cabinet_art_path',path)
    self.require(row['use'] in ('runtime','reference') and bool(row['source']),
                 'cabinet_art_provenance',path)
    retired=kit=='fruit' and row['use']=='reference' and path!=FRUIT_BUILD_INPUT
    raw=exact_file(self.root/RUNTIME_RETIREMENT if retired else self.root/'game',path).read_bytes()
    self.require(image_metadata(raw)==(*row['canvas'],1),'cabinet_art_canvas',path)
    self.require(sha(raw)==row['sha256'],'cabinet_art_hash',path)
    if retired:
     self.require(not (self.root/'game'/path).exists(),'cabinet_art_retirement',path)
     archived.add(path)
    else:
     approved[path]=row['sha256']
     if row['use']=='reference':self.cabinet_reference_art.add(path)
  self.require(len(archived)==84 and self.cabinet_reference_art=={FRUIT_BUILD_INPUT},
               'cabinet_art_retirement','84 archived reference slices plus one retained artwork build input')
  excludes=re.findall(r'^exclude_filter="([^"]*)"\s*$',(self.root/'game/export_presets.cfg').read_text('utf-8'),re.M)
  self.require(len(excludes)==1 and FRUIT_BUILD_INPUT in {x.strip() for x in excludes[0].split(',')},
               'cabinet_art_retirement','The retained artwork build input must be excluded from the candidate')
  self.stages['cabinet_art']={'status':'checked',**counts,'reference_images':85,'archived_reference_images':len(archived)}

 def check_arcade_covers(self, approved):
  """Independent approval for the nine stall covers cut from one contact sheet."""
  policy=self.load('tools/policy_garden_guard_s5_arcade_covers.json')
  self.require(policy.get('id')=='s5_arcade_covers' and bool(policy.get('license')) and bool(policy.get('provenance')),
               'arcade_covers_provenance','Original stall artwork and its generation record')
  self.require(len(policy.get('prompts',[]))==1 and bool(policy['prompts'][0].get('prompt')),
               'arcade_covers_prompt','The contact-sheet prompt is recorded')
  for row in policy['sources']:
   self.require(sha(exact_file(self.root,row['path']).read_bytes())==row['sha256'],
                'arcade_covers_source',row['path'])
  rows=policy['images']
  self.require(len(rows)==9 and len({row['id'] for row in rows})==9,
               'arcade_covers_count','One cover for each of the nine arcade games')
  for row in rows:
   path=row['target'][6:]
   digest=sha(exact_file(self.root/'game',path).read_bytes())
   self.require(digest==row['sha256'],'arcade_covers_hash',path)
   self.require(row['canvas']==[506,209],'arcade_covers_canvas',path)
   approved[path]=digest
  return len(rows)

 def check_s7_lobby_art(self, approved):
  policy=self.load('tools/policy_garden_guard_s7_lobby.json')
  self.require(policy.get('id')=='s7_lobby' and bool(policy.get('provenance')),
               's7_lobby_provenance','S7 lobby source record')
  layout=self.load('game/data/s7_arcade_lobby.json')
  expected={look['cover'] for look in layout['art'].values()}
  expected.update(companion['texture'] for companion in layout['companions'].values())
  rows=policy['images']
  self.require(len(rows)==11 and {row['id'] for row in rows}==expected,
               's7_lobby_inventory','Nine cover masters and two companion poses')
  for row in rows:
   path=row['target'][6:]
   self.require(path.startswith('assets/garden_guard_s7_lobby/') and path not in approved,
                's7_lobby_path',path)
   raw=exact_file(self.root/'game',path).read_bytes()
   self.require(sha(raw)==row['sha256'] and image_metadata(raw)==(*row['canvas'],1),
                's7_lobby_image',path)
   self.require(bool(row['sources']) and bool(row['method']) and bool(row['release_review']),
                's7_lobby_provenance',path)
   for source in row['sources']:
    self.require(sha(exact_file(self.root,source['path']).read_bytes())==source['sha256'],
                 's7_lobby_source',source['path'])
   approved[path]=row['sha256']
  self.stages['s7_lobby_art']={'status':'checked','images':len(rows)}

 def check_scene_art(self, approved):
  """Independent approval for the S5 main-map ground and environment art."""
  policy=self.load('tools/policy_garden_guard_s5_scene_art.json')
  self.require(policy.get('id')=='s5_scene_art' and bool(policy.get('license')) and bool(policy.get('provenance')),
               'scene_art_provenance','Original main-map artwork and generation record')
  self.require(len(policy.get('prompts',[]))>=1 and all(bool(p.get('prompt')) for p in policy['prompts']),
               'scene_art_prompts','Generation prompts must be recorded')
  for row in policy['sources']:
   self.require(sha(exact_file(self.root,row['path']).read_bytes())==row['sha256'],'scene_art_source',row['path'])
  rows=policy['images']
  ids={row['id'] for row in rows}
  self.require(len(ids)==len(rows) and all(row['id'].startswith('s5_scene_') for row in rows),'scene_art_ids','Unique s5_scene_* aliases')
  folder='assets/garden_guard_s5_scene/'
  for row in rows:
   relative=row['target'][6:]
   self.require(relative.startswith(folder) and relative not in approved,'scene_art_target',relative)
   raw=exact_file(self.root/'game',relative).read_bytes()
   self.require(sha(raw)==row['sha256'],'scene_art_hash',relative)
   self.require(list(image_metadata(raw)[:2])==row['canvas'],'scene_art_canvas',relative)
   approved[relative]=row['sha256']
  return len(rows)

 def check_battle_polish(self, approved):
  """Independent approval for the fifth-phase battle-polish art batch."""
  policy=self.load('tools/policy_garden_guard_s5_battle_polish.json')
  self.require(policy.get('id')=='s5_battle_polish' and bool(policy.get('license'))
               and bool(policy.get('provenance')) and bool(policy.get('processing')),
               'battle_polish_provenance','Derived battle frames and synthetic mist must record their source and processing')
  self.require(len(policy.get('prompts',[]))==3 and all(bool(row.get('prompt')) for row in policy['prompts']),
               'battle_polish_prompts','Three recorded generation briefs')
  for row in policy['sources']:
   self.require(sha(exact_file(self.root,row['path']).read_bytes())==row['sha256'],'battle_polish_source',row['path'])
  rows=policy['images']
  expected={'s5_battle_attack_bigmouth':[[896,128],7],'s5_battle_attack_longneck':[[640,128],5],
            's5_battle_mist_1':[[512,512],1],'s5_battle_mist_2':[[512,512],1],'s5_battle_mist_3':[[512,512],1]}
  self.require(len(rows)==5 and {row['id'] for row in rows}==set(expected),'battle_polish_inventory',
               'Two attack sheets and three mist clouds')
  for row in rows:
   relative=row['target'][6:]
   self.require(relative.startswith('assets/garden_guard_s5_battle/') and relative not in approved,
                'battle_polish_target',relative)
   raw=exact_file(self.root/'game',relative).read_bytes()
   self.require(sha(raw)==row['sha256'],'battle_polish_hash',relative)
   canvas,frames=expected[row['id']]
   self.require(row['canvas']==canvas and row['frames']==frames
                and image_metadata(raw)==(canvas[0],canvas[1],1),'battle_polish_canvas',relative)
   approved[relative]=row['sha256']
  library=self.load('game/data/art_library.json')
  self.require(library.get('textures',{}).get('s5_battle_attack_bigmouth')
               =='res://assets/garden_guard_s5_battle/bigmouth_attack.png'
               and library.get('battle_sheets',{}).get('bigmouth',{}).get('columns')==7
               and library.get('battle_sheets',{}).get('longneck',{}).get('columns')==5
               and len(library.get('mist',[]))==3,'battle_polish_binding','Battle sheets and mist are bound by data')
  return len(rows)

 def check_sky_art(self, approved):
  policy = self.load('tools/policy_garden_guard_s5_sky.json')
  inventory = {'mist', *(f'ship_{index:02d}' for index in range(13)),
               *(f'boss_{index}' for index in range(5)), *(f'terrain_{index}' for index in range(5))}
  self.require(len(policy['images']) == len(inventory) and {row['id'] for row in policy['images']} == inventory,
               'sky_inventory', 'Original aircraft, terrain and mist')
  self.require(len(policy['source']) == 5, 'sky_sources', 'Five immutable visual masters')
  for name, digest in policy['source'].items():
   self.require(sha(exact_file(self.root, name).read_bytes()) == digest, 'sky_source_hash', name)
  for row in policy['images']:
   path = f'assets/garden_guard_s5_sky/{row["id"]}.png'
   self.require(row['path'] == 'res://' + path and path not in approved and bool(row['provenance']),
                'sky_path', path)
   raw = exact_file(self.root/'game', path).read_bytes()
   width, height, frames = image_metadata(raw)
   self.require([width,height] == row['size'] and frames == 1 and sha(raw) == row['sha256'],
                'sky_image', path)
   approved[path] = row['sha256']
  return len(policy['images'])

 def check_pet_furniture(self,approved):
  policy=self.load('tools/policy_garden_guard_s5_pet_v21.json')
  rows=policy['images']
  self.require({row['id'] for row in rows}=={'cushion','cushion_back','cushion_front','plant','music_box'}
               and len(rows)==5 and bool(policy['provenance']) and bool(policy['license']),
               'pet_furniture_approval','Three furniture designs and two cushion layers')
  for path,digest in policy['sources'].items():
   self.require(sha(exact_file(self.root,path).read_bytes())==digest,'pet_furniture_source',path)
  for row in rows:
   relative=row['target'].removeprefix('res://')
   self.require(relative==f"assets/garden_guard_s5_pet_v21/{row['id']}.png" and relative not in approved
                and row['source'] in policy['sources'],'pet_furniture_target',relative)
   raw=exact_file(self.root/'game',relative).read_bytes()
   width,height,frames=image_metadata(raw)
   self.require([width,height]==row['canvas'] and frames==1 and sha(raw)==row['sha256'],
                'pet_furniture_image',relative)
   approved[relative]=row['sha256']
  return rows

 def check_battle_support(self,approved):
  policy=self.load('tools/policy_garden_guard_s5_battle_support.json')
  self.battle_support_policy=policy
  self.require(bool(policy['license']) and bool(policy['provenance']) and len(policy['sources'])==2,
               'battle_support_provenance','Two original source sheets')
  for row in policy['sources']:
   self.require(sha(exact_file(self.root,row['path']).read_bytes())==row['sha256'],'battle_support_source_hash',row['path'])
  data_path='game/data/s5_battle_support.json'
  data=self.load(data_path)
  self.require(sha(exact_file(self.root,data_path).read_bytes())==policy['runtime_data'],'battle_support_data_hash',data_path)
  images={row['id']:row for row in policy['images']}
  resources={row['id']:row for row in policy['resources']}
  self.require(len(images)==60 and len(resources)==8 and len(data['items'])==8,'battle_support_counts','Eight character looks and four hats')
  for row in images.values():
   relative=row['target'][6:]
   self.require(relative.startswith('assets/garden_guard_s5_battle_support/') and relative not in approved,
                'battle_support_image_path',relative)
   raw=exact_file(self.root/'game',relative).read_bytes()
   self.require(sha(raw)==row['sha256'] and image_metadata(raw)==(*row['canvas'],1),'battle_support_image_hash',relative)
   approved[relative]=row['sha256']
  bindings={row['resource'] for row in resources.values()}
  self.require(bindings==set(data['frames'].values()),'battle_support_bindings','All eight looks bound to gameplay and shop')
  for actor in data['enemies']:
   self.require(data['frames'].get(actor+'/default/battle')==resources[actor]['resource'],'battle_support_default',actor)
  for item in data['items']:
   actor=item['targets'][0]
   item_id=item['id']
   if item['slot']=='skin':
    self.require(data['frames'].get(f'{actor}/{item_id}/battle')==resources[item_id]['resource']
                 and data['visuals'][item_id]['portrait_actor']==actor,'battle_support_skin',item_id)
   else:
    self.require(data['visuals'][item_id]['texture']==images[item_id]['target'] and actor=='shell_thrower','battle_support_hat',item_id)
  for row in resources.values():
   resource=row['resource']
   self.require(sha(exact_file(self.root/'game',resource[6:]).read_bytes())==row['sha256'],'battle_support_resource_hash',resource)
   self.require({clip['name'] for clip in row['clips']}=={'idle','move','attack','hurt','support_windup','support_cast','support_interrupt'}
                and all(clip['fps']==60 for clip in row['clips']),'battle_support_clips',resource)
  return policy
 def check_radish_cat_idle(self,approved):
  revision=self.load('tools/policy_garden_guard_s5_radish_cat_idle.json')
  self.radish_cat_idle=revision
  actor=next(row for row in self.policy['actors'] if row['id']=='claude')
  clip=revision['clip']
  self.require(revision['resource']==actor['resource'] and clip['name']=='idle'
               and clip['fps']==4 and clip['loop'] is True and clip['cell']==[128,128],
               'radish_cat_idle_binding',revision['resource'])
  self.require(clip['frames']==len(clip['playback_cells'])==len(clip['frame_durations'])
               and set(clip['playback_cells'])==set(range(10)) and clip['playback_cells'][0]==clip['playback_cells'][-1]==0
               and all(weight>0 for weight in clip['frame_durations']) and abs(sum(clip['frame_durations'])-6)<1e-8,
               'radish_cat_idle_timeline','Ten cells in a three-second battle loop')
  for path,digest in revision['sources'].items():
   self.require(approved.get(path)==digest,'radish_cat_idle_source',path)
  self.require(bool(revision['license']) and bool(revision['provenance']) and len(revision['images'])==2,
               'radish_cat_idle_provenance',revision['id'])
  for image in revision['images']:
   relative=image['target'][6:]
   self.require(relative.startswith('assets/garden_guard_s5/battle/claude/') and relative not in approved,
                'radish_cat_idle_target',relative)
   raw=exact_file(self.root/'game',relative).read_bytes()
   self.require(sha(raw)==image['sha256'],'radish_cat_idle_hash',relative)
   self.require(image['canvas']==[1280,128] and image_metadata(raw)==(1280,128,1),'radish_cat_idle_canvas',relative)
   approved[relative]=image['sha256']
  cosmetics=revision['cosmetics']
  self.require(sha(exact_file(self.root/'game',cosmetics['path']).read_bytes())==cosmetics['sha256'],
               'radish_cat_idle_cosmetics',cosmetics['path'])
  cosmetic_data=self.load('game/'+cosmetics['path'])
  source_anchors=[1,2,1,1,1,1,1,1,1,3]
  self.require(cosmetic_data['anchor_frames']==[source_anchors[cell] for cell in clip['playback_cells']]
               and {row['id']:row['target'] for row in revision['images']}.get(clip['source_alias'])!=cosmetic_data['mask']
               and cosmetic_data['mask'] in {row['target'] for row in revision['images']},
               'radish_cat_idle_cosmetic_binding','Default battle look anchors and dye atlas')
 def check_shell_thrower(self,approved):
  policy=self.load('tools/policy_garden_guard_s5_shell_thrower.json')
  self.thrower_policy=policy
  self.require(bool(policy['license']) and bool(policy['provenance']),'thrower_provenance','Original attack and shop art')
  for row in policy['sources']:
   self.require(sha(exact_file(self.root,row['path']).read_bytes())==row['sha256'],'thrower_source_hash',row['path'])
  for row in policy['images']:
   relative=row['target'][6:]
   self.require(relative.startswith('assets/garden_guard_s5/shell_thrower/') and relative not in approved,'thrower_art_target',relative)
   raw=exact_file(self.root/'game',relative).read_bytes()
   self.require(sha(raw)==row['sha256'],'thrower_art_hash',relative)
   self.require(image_metadata(raw)==(*row['canvas'],1),'thrower_art_canvas',relative)
   approved[relative]=row['sha256']
  self.require(len(policy['images'])==12 and len(policy['sources'])==2 and {r['id'] for r in policy['resources']}=={'shell_thrower','shell_thrower_harvest'},'thrower_art_count','Two complete looks')
  self.require(all({c['name'] for c in row['clips']}=={'idle','move','windup','attack','interrupt','hurt'} for row in policy['resources']),'thrower_art_clips','Both looks have six clips')
  data=self.load('game/data/s5_shell_thrower.json')
  self.require(data['frames']=={f"shell_thrower/{'default' if r['id']=='shell_thrower' else r['id']}/battle":r['resource'] for r in policy['resources']} and data['item']['targets']==['shell_thrower'] and data['item']['id']=='shell_thrower_harvest','thrower_shop_binding','Skin and actor')
  return len(policy['images'])
 def garden_art(self):
  return self.load('tools/policy_garden_guard_s5_garden.json')
 def check_garden_art(self, approved):
  policy=self.garden_art()
  expected={}
  for crop in ('carrot','tomato','pumpkin'):
   expected['crop_'+crop]=f'res://assets/garden_guard_s5/crops/{crop}.svg'
   expected['s5_growth_'+crop]=f'res://assets/garden_guard_s5/crops/{crop}_middle.svg'
  rows=policy['images']
  self.require(len(rows)==len(expected) and {row['id']:row['target'] for row in rows}==expected,
               'garden_crop_binding','Three mature crops and their growing stages')
  self.require(bool(policy['license']) and bool(policy['provenance']),'garden_crop_provenance','S5 garden crops')
  for row in rows:
   relative=row['target'][6:]
   self.require(relative not in approved,'garden_crop_duplicate',relative)
   raw=exact_file(self.root/'game',relative).read_bytes()
   self.require(sha(raw)==row['sha256'],'garden_crop_hash',relative)
   svg=ET.fromstring(raw)
   self.require([int(svg.attrib['width']),int(svg.attrib['height'])]==row['canvas']==[96,96]
                and svg.attrib['viewBox']=='0 0 96 96'
                and not any(element.tag.endswith('text') for element in svg.iter()),'garden_crop_canvas',relative)
   approved[relative]=row['sha256']
  return len(rows)
 def root_bun_art(self):
  return self.load('tools/policy_garden_guard_s5_root_bun.json')
 def check_root_bun_art(self, approved):
  item=self.root_bun_art()
  relative='assets/garden_guard_s5/camp/meal_root_bun_fixed.svg'
  self.require(item['id']=='s5_meal_root_bun' and item['target']=='res://'+relative,
               'meal_art_binding',item['target'])
  self.require(bool(item['license']) and bool(item['provenance']),'meal_art_provenance',relative)
  raw=exact_file(self.root/'game',relative).read_bytes()
  self.require(sha(raw)==item['sha256'],'meal_art_hash',relative)
  svg=ET.fromstring(raw)
  self.require([int(svg.attrib['width']),int(svg.attrib['height'])]==item['canvas']==[64,64]
               and svg.attrib['viewBox']=='0 0 64 64','meal_art_canvas',relative)
  approved[relative]=item['sha256']
 def card_pack_art(self):
  return self.load('tools/policy_garden_guard_s5_card_pack.json')
 def check_card_pack(self, approved):
  policy=self.card_pack_art()
  rows=policy['images']
  self.require(len(rows)==4 and len({r['id'] for r in rows})==4,'card_pack_count','exactly 3 packs + 1 card back')
  for row in rows:
   self.require(row['target'].startswith('res://assets/garden_guard_s5/card_pack/'),'card_pack_target',row['id'])
   self.require(bool(policy['license']) and bool(policy['provenance']) and bool(row['prompt']),'card_pack_provenance',row['id'])
   relative=row['target'][6:]
   self.require(relative not in approved,'card_pack_duplicate',relative)
   raw=exact_file(self.root/'game',relative).read_bytes()
   self.require(sha(raw)==row['sha256'],'card_pack_hash',relative)
   self.require(image_metadata(raw)==(*row['canvas'],1),'card_pack_canvas',relative)
   approved[relative]=row['sha256']
  self.stages['card_pack']={'status':'checked','images':len(rows)}
  return len(rows)
 def typing_art(self):
  return self.load('tools/policy_garden_guard_s5_typing.json')
 def s6_typing_art(self):
  return self.load('tools/policy_garden_guard_s6_typing.json')
 def check_s6_typing_art(self, approved):
  policy=self.s6_typing_art()
  roster=self.load('game/data/s6_typing_actors.json')
  # The typing rig draws the limbs itself, so the roster only binds body
  # layers; the six-frame walk still belongs to the companionship chicken.
  parts={entry['alias'] for actor in ('fog','deepseek')
         for entry in roster[actor]['layers'].values()}
  rows=policy['images']
  self.require(len(rows)==len(parts)+1 and {row['id'] for row in rows}==parts|{'s6_pet_chicken_walk'},
               's6_typing_binding','Typing parts and the six-frame chicken walk')
  for path,digest in policy['sources'].items():
   self.require(sha(exact_file(self.root,path).read_bytes())==digest,'s6_typing_source',path)
  for row in rows:
   relative=row['target'].removeprefix('res://')
   self.require(relative.startswith('assets/garden_guard_s6_typing/') and relative not in approved
                and bool(row['sources']) and all(path in policy['sources'] for path in row['sources'])
                and bool(row['license']),'s6_typing_provenance',relative)
   raw=exact_file(self.root/'game',relative).read_bytes()
   self.require(sha(raw)==row['sha256'],'s6_typing_hash',relative)
   self.require(image_metadata(raw)==(*row['canvas'],1),'s6_typing_canvas',relative)
   approved[relative]=row['sha256']
  self.stages['s6_typing_art']={'status':'checked','images':len(rows)}
  return len(rows)
 def check_typing_art(self, approved):
  item=self.typing_art()
  cat=item['cat']
  self.require(cat['actor']=='claude' and bool(cat['license']) and bool(cat['provenance']),
               'typing_art_provenance',cat['master'])
  for source in ('master','reference','anchors'):
   self.require(sha(exact_file(self.root,cat[source]).read_bytes())==cat[source+'_sha256'],
                'typing_art_source_hash',cat[source])
  anchors=self.load(cat['anchors'])
  layers={'body','head','eyes_open','eyes_closed','left_upper','right_upper','left_fore','right_fore'}
  expected={f's5_typing_cat_{layer}':f'res://assets/garden_guard_s5_typing/{layer}.png' for layer in layers}
  self.require(len(cat['images'])==8 and {row['id']:row['target'] for row in cat['images']}==expected,
               'typing_art_binding',cat['master'])
  self.require(set(anchors['layers'])==layers and
               all(spec['alias']==f's5_typing_cat_{layer}' for layer,spec in anchors['layers'].items()),
               'typing_art_anchors',cat['anchors'])
  for row in cat['images']:
   relative=row['target'][6:]
   raw=exact_file(self.root/'game',relative).read_bytes()
   self.require(sha(raw)==row['sha256'],'typing_art_hash',relative)
   self.require(row['canvas']==anchors['canvas'] and image_metadata(raw)==(*row['canvas'],1),
                'typing_art_canvas',relative)
   approved[relative]=row['sha256']
  slender=item['slender']
  self.require(slender['actor']=='claude' and bool(slender['license']) and bool(slender['provenance']),
               'typing_art_provenance',slender['anchors'])
  for path,digest in slender['sources'].items():
   self.require(sha(exact_file(self.root,path).read_bytes())==digest,'typing_art_source_hash',path)
  config=self.load(slender['anchors'])
  poses={'head','blink','body','tail','sleep'}
  expected={f's5_typing_slender_{pose}':f'res://assets/garden_guard_s5_typing/slender_{pose}.png' for pose in poses}
  self.require(len(slender['images'])==len(poses) and
               {row['id']:row['target'] for row in slender['images']}==expected,
               'typing_art_binding',slender['anchors'])
  self.require(set(config['layers'])==poses and
               all(spec['alias']==f's5_typing_slender_{pose}' for pose,spec in config['layers'].items()),
               'typing_art_anchors',slender['anchors'])
  for row in slender['images']:
   relative=row['target'][6:]
   raw=exact_file(self.root/'game',relative).read_bytes()
   self.require(sha(raw)==row['sha256'],'typing_art_hash',relative)
   self.require(image_metadata(raw)==(*row['canvas'],1),'typing_art_canvas',relative)
   approved[relative]=row['sha256']
  return len(cat['images'])+len(slender['images'])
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
   if not path.endswith('.svg'):
    # 场景模型里允许放 PNG（如接种子背景板），只校验哈希，不做 SVG 画布断言。
    approved[path]=digest
    continue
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
  self.require(sha(exact_file(self.root, catalog_path).read_bytes()) == self.refresh_hash(catalog_path,manifest['catalog_sha256']),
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
   digest=self.refresh_hash('game/'+path,image['sha256'])
   self.require(sha(raw) == digest and image_metadata(raw) == (*image['canvas'], 1),
                'disguise_image', path)
   approved[path] = digest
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
  self.require(sha(exact_file(self.root,'game/data/s5_shop_expansion.json').read_bytes())==self.refresh_hash('game/data/s5_shop_expansion.json',policy['data_sha256']),'shop_expansion_hash','Second collection data')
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
   digest=self.refresh_hash('game/'+path,row['sha256'])
   self.require(sha(raw)==digest,'shop_expansion_image',path)
   svg=ET.fromstring(raw)
   self.require(not any(e.tag.endswith('text') for e in svg.iter()) and int(svg.attrib['width'])==128 and int(svg.attrib['height']) in [64,128],'shop_expansion_canvas',path)
   approved[path]=digest;paths.add('res://'+path)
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
   for path,digest in extension[group].items():
    reviewed=self.refresh_hash(path,digest) if group=='evidence' else digest
    self.require(sha(exact_file(self.root,path).read_bytes())==reviewed,'shop_'+group,path)
  for row in rows:
   self.require(row['target'].startswith('res://assets/garden_guard_s5_shop/') and row.get('status')=='complete' and bool(row.get('provenance')) and bool(row.get('license')),'shop_art',row['id'])
   path=exact_file(self.root/'game',row['target'][6:]);raw=path.read_bytes()
   digest=self.refresh_hash('game/'+row['target'][6:],row['sha256'])
   self.require(sha(raw)==digest,'shop_image_hash',row['target'])
   if path.suffix=='.svg':
    tree=ET.fromstring(raw);size=[int(tree.attrib['width']),int(tree.attrib['height'])];self.require(not any(e.tag.endswith('text') for e in tree.iter()),'shop_placeholder',row['id'])
   else:
    w,h,frames=image_metadata(raw);size=[w,h];self.require(frames==1,'shop_preview_import',row['id'])
   self.require(size==row['canvas'],'shop_canvas',row['id']);approved[row['target'][6:]]=digest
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
   self.policy['actors'] += self.thrower_policy['resources']
   self.policy['generated_assets'] += self.thrower_policy['images']
   self.policy['actors'] += self.battle_support_policy['resources']
   self.policy['generated_assets'] += self.battle_support_policy['images']
   for actor in self.policy['actors']:
    if actor['resource']==self.radish_cat_idle['resource']:
     actor['clips']=[self.radish_cat_idle['clip'] if clip['name']=='idle' else clip for clip in actor['clips']]
   self.policy['generated_assets'] += self.radish_cat_idle['images']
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
   digest=self.refresh_hash('game/'+row['target'][6:],row['sha256'])
   self.require(sha(raw)==digest,'hd_hash',row['target'])
   self.require(image_metadata(raw)==(row['canvas'][0],512,1),'hd_canvas',row['target'])
   approved[row['target'][6:]]=digest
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
  aliases.update({row['id']:row['target'] for row in self.garden_art()['images']})
  aliases.update({'s5_pet_'+row['id']:row['target'] for row in self.load('tools/policy_garden_guard_s5_pet_v21.json')['images']})
  aliases.update({row['id']:row['target'] for row in self.load('tools/policy_garden_guard_s5_scene_art.json')['images']})
  aliases.update({row['id']:row['target'] for row in self.load('tools/policy_garden_guard_s5_arcade_covers.json')['images']})
  aliases.update({row['id']:row['target'] for row in self.load('tools/policy_garden_guard_s7_lobby.json')['images']})
  aliases.update({row['id']:row['target'] for row in self.load('tools/policy_garden_guard_s5_battle_polish.json')['images']})
  aliases.update({row['id']:row['target'] for row in self.load('tools/policy_garden_guard_s7_4.json')['images']})
  aliases.update({row['id']:row['target'] for row in self.load('tools/policy_garden_guard_s7_4_landmark_homes.json')['images']})
  typing=self.typing_art()
  aliases.update({row['id']:row['target'] for row in typing['slender']['images']})
  aliases.update({row['id']:row['target'] for row in self.s6_typing_art()['images']})
  retired_typing=[*(row['target'] for row in typing['cat']['images'])]
  retired_planter=aliases['planter']
  aliases['planter']=self.load('game/data/s5_shop_scene_models.json')['default_images']['scene_plot']
  root_bun=self.root_bun_art()
  retired_root_bun=aliases[root_bun['id']]
  aliases[root_bun['id']]=root_bun['target']
  retired_paths={retired_planter[6:],retired_root_bun[6:],*(path[6:] for path in retired_typing)}
  # AudioService uses its built-in music when the licensed local MP3 is absent.
  # Its optional import is checked by the license registry when supplied.
  optional_music=set()
  for track in self.load('tools/policy_garden_guard_opentracks.json')['tracks']:
   path=track['file']
   optional_music.add(path)
   if (game/path[6:]).exists():
    self.require(sha(exact_file(game,path[6:]).read_bytes())==track['sha256'],'audio_hash',path)
  # Exact, independently hash-locked trial-only assets; never add them to the
  # permanent ArtLibrary, its frozen approval set, or the existing alias table.
  from m32_home_asset_policy import registration
  trial_images,trial_errors=registration(self.root)
  for message in trial_errors:self.error('m32_home_trial_registration',message)
  self.require(not(set(approved)&set(trial_images)),'m32_trial_overlap','Trial registration must not replace formally approved assets')
  from m3c_art_policy import registration as m3c_registration
  m3c_images,m3c_errors=m3c_registration(self.root)
  for message in m3c_errors:self.error('m3c_trial_registration',message)
  self.require(not((set(approved)|set(trial_images))&set(m3c_images)),'m3c_trial_overlap','M3-C may not replace formal nor four-facing home assets')
  from m8_art_policy import registration as m8_registration
  m8_images,m8_errors=m8_registration(self.root)
  for message in m8_errors:self.error('m8_trial_registration',message)
  self.require(not((set(approved)|set(trial_images)|set(m3c_images))&set(m8_images)),'m8_trial_overlap','M8 may not replace formally approved or any other trial assets')
  from m9_art_policy import registration as m9_registration
  m9_images,m9_errors=m9_registration(self.root)
  for message in m9_errors:self.error('m9_trial_registration',message)
  self.require(not((set(approved)|set(trial_images)|set(m3c_images)|set(m8_images))&set(m9_images)),'m9_trial_overlap','M9 isolated art may not replace any approved asset')
  from m10_badges_art_policy import registration as m10_badges_registration
  m10_badges,m10_badge_errors=m10_badges_registration(self.root)
  for message in m10_badge_errors:self.error('m10_badges_registration',message)
  self.require(not((set(approved)|set(trial_images)|set(m3c_images)|set(m8_images)|set(m9_images))&set(m10_badges)),'m10_badges_overlap','M10 trial badges must not replace another approved or trial asset')
  from m11_art_policy import registration as m11_registration
  m11_images,m11_errors,m11_audio=m11_registration(self.root)
  for message in m11_errors:self.error('m11_trial_registration',message)
  self.require(not((set(approved)|set(trial_images)|set(m3c_images)|set(m8_images)|set(m9_images)|set(m10_badges))&set(m11_images)),'m11_trial_overlap','M11 isolated attack art must not replace previous assets')
  deployed_images={**approved,**trial_images,**m3c_images,**m8_images,**m9_images,**m10_badges,**m11_images}
  from m12_asset_guard import registration as m12_registration
  m12_images,m12_errors,m12_audio=m12_registration(self.root)
  for message in m12_errors:self.error('m12_trial_registration',message)
  self.require(not(set(deployed_images)&set(m12_images)),'m12_trial_overlap','M12 isolated art may not replace formal or previous assets')
  deployed_images.update(m12_images)
  from m12_v2_asset_guard import registration as m12_v2_registration
  v2_images,v2_errors=m12_v2_registration(self.root)
  for message in v2_errors:self.error('m12_v2_trial_registration',message)
  self.require(not(set(deployed_images)&set(v2_images)),'m12_v2_trial_overlap','M12 V2 images must be separate from all older resources')
  deployed_images.update(v2_images)
  from m16_asset_guard import registration as m16_registration
  m16_images,m16_errors=m16_registration(self.root)
  for message in m16_errors:self.error('m16_original_art_registration',message)
  self.require(not(set(deployed_images)&set(m16_images)),'m16_art_overlap','M16 original art must use independent paths')
  deployed_images.update(m16_images)
  if m16_images:self.stages['m16_original_art']={'status':'checked','images':len(m16_images),'scope':'independent user-requested art'}
  from m16r_player_delta import art_registration as revision_registration
  revision_images,revision_errors=revision_registration(self.root)
  for message in revision_errors:self.error('m16r_original_art_registration',message)
  self.require(not(set(deployed_images)&set(revision_images)),'m16r_art_overlap','Revision art uses independent exact paths')
  deployed_images.update(revision_images)
  if revision_images:self.stages['m16r_corgi_art']={'status':'checked','images':len(revision_images),'scope':'independent drawn revision atlases'}
  from m20_player_delta import art_registration as m20_registered
  m20_images,m20_errors=m20_registered(self.root)
  for msg in m20_errors:self.error('m20_dynamic_skin_source',msg)
  self.require(not (set(deployed_images)&set(m20_images)),'m20_dynamic_skin_overlap','Separate M18 SKU scope')
  deployed_images.update(m20_images)
  if m20_images:self.stages['m20_dynamic_shop']={'status':'checked','images':len(m20_images),'scope':'signed SKU, route and prior source receipts'}
  from m21_player_delta import art_registration as m21_registration
  m21_images,m21_errors=m21_registration(self.root)
  for msg in m21_errors:self.error("m21_art_origin_delta",msg)
  self.require(not(set(deployed_images)&set(m21_images)),"m21_art_overlap","M21 art is additive, never replaces registered originals")
  deployed_images.update(m21_images)
  if m21_images:self.stages["m21_art_delta"]={"status":"checked","images":len(m21_images),"scope":"source and independent SKU authority"}
  from m19_player_delta import art_registration as m19_registration
  m19_images,m19_errors=m19_registration(self.root)
  for msg in m19_errors:self.error('m19_original_art_registration',msg)
  self.require(not(set(deployed_images)&set(m19_images)),'m19_original_art_overlap','M19 artwork must not modify previously registered art')
  deployed_images.update(m19_images)
  if m19_images:self.stages['m19_collection_art']={'status':'checked','images':len(m19_images),'scope':'seven original illustrated covers, back and binding'}
  from m19r_player_delta import art_registration as m19r_registration
  folio_images,folio_errors=m19r_registration(self.root)
  for msg in folio_errors:self.error('m19r_album_art_registration',msg)
  self.require(not(set(deployed_images)&set(folio_images)),'m19r_album_art_overlap','M19R album art never replaces card faces or an existing registration')
  deployed_images.update(folio_images)
  if folio_images:self.stages['m19r_album_furniture']={'status':'checked','images':len(folio_images),'scope':'three original raster book, desk and seal assets'}
  from m14_asset_registration import registration as m14_registration
  m14_images,m14_stage_refs,m14_errors=m14_registration(self.root,deployed_images)
  for message in m14_errors:self.error('m14_candidate_registration',message)
  self.require(not(set(deployed_images)&set(m14_images)),'m14_candidate_overlap','M14 must only relocate independently approved assets; never override an earlier registration')
  deployed_images.update(m14_images)
  if m14_images:self.stages['m14_candidate_media']={'status':'checked','images':len(m14_images),'stage_only_references':len(m14_stage_refs),'scope':'source candidate; actual packed deployment verified separately'}
  if v2_images:self.stages['m12_v2_character_trial']={'status':'checked','images':len(v2_images),'replaced_forms':12,'preserved_bell_forms':4,'shipping':False}
  if m12_images:self.stages['m12_character_trial']={'status':'checked','images':len(m12_images),'independent_forms':16,'original_one_shots':m12_audio,'shipping':False}
  if m11_images:self.stages['m11_attack_trial']={'status':'checked','images':len(m11_images),'states':40,'original_one_shots':m11_audio,'shipping':False}
  if m10_badges:self.stages['m10_badges_trial']={'status':'checked','images':len(m10_badges),'shipping':False}
  if m9_images:self.stages['m9_fire_trial']={'status':'checked','images':len(m9_images),'shipping':False}
  if m8_images:self.stages['m8_guard_trial']={'status':'checked','images':len(m8_images),'shipping':False}
  if m3c_images:self.stages['m3c_gemini_v2_trial']={'status':'checked','images':len(m3c_images),'shipping':False}
  if trial_images:self.stages['m32_home_trial']={'status':'checked','images':len(trial_images),'shipping':False}
  refs=set()
  for p in game.rglob('*'):
   if not p.is_file() or '.godot' in p.relative_to(game).parts:continue
   relative=p.relative_to(game).as_posix()
   if p.suffix.lower() in IMAGE_SUFFIXES:
    self.require(relative in deployed_images,'unregistered_image',relative)
    if relative in deployed_images:self.require(sha(p.read_bytes())==deployed_images[relative],'deployed_hash',relative)
   if p.suffix.lower() in TEXT_SUFFIXES|{'.json'}:
    text=p.read_text('utf-8-sig');self.require(not re.search(r'(?:["\s][A-Za-z]:[\\/]|research/|\.\./)',text),'external_path',relative)
    self.require(retired_planter not in text,'retired_planter_reference',relative)
    self.require(retired_root_bun not in text,'retired_meal_reference',relative)
    self.require(not any(path in text for path in retired_typing),'retired_typing_reference',relative)
    for path in re.findall(r'"(res://[^"\n]+)"',text):
     if '%' in path or path.endswith('/') or path=='res://assets/audio/':continue
     if (relative=='scripts/garden_guard/audio_service.gd' and path in optional_music
         and not (game/path[6:]).exists()):continue
     # The explicit M14 stage-only contract is independently checked above.
     # No other missing literal path is permitted.
     if (relative,path) not in m14_stage_refs:
      try:exact_file(game,path[6:])
      except ValueError as exc:self.error('missing_reference',str(exc))
     refs.add(path[6:])
  for path in approved:
   if path not in retired_paths and path not in self.cabinet_reference_art:
    self.require(path in refs,'missing_art_reference',path)
  library=self.load('game/data/art_library.json')
  self.require(library['textures']==aliases,'alias_mapping','S5 texture bindings')
  actor_bindings={a['id']:a['resource'] for a in self.policy['actors'] if a.get('context')!='life'}
  actor_bindings.update({a['id']:a['resource'] for a in self.thrower_policy['resources'] if a['id']=='shell_thrower'})
  self.require(library['actors']==actor_bindings,'actor_mapping','Battle binding')
  self.require(library['life']=={a['id'].removeprefix('life_'):a['resource'] for a in self.policy['actors'] if a.get('context')=='life'},'life_mapping','Life actor binding')
  self.require(library['effects']=={Path(e['resource']).stem:e['resource'] for e in self.policy['effects']},'effect_mapping','Effect bindings')
  for filename,key in [('content.json','runtime_content_sha256'),('s5_rules.json','rules_sha256')]:
   path='game/data/'+filename
   self.require(matches_receipt(path,exact_file(self.root,path).read_bytes(),self.refresh_hash(path,self.policy[key])),'content_drift',filename)
  self.require(self.refresh_checked==set(self.guardian_refresh['replacements']),'guardian_refresh_targets','Every replacement must match a frozen approval')
  for path,digest in self.guardian_refresh['runtime_data'].items():
   self.require(matches_receipt(path,exact_file(self.root,path).read_bytes(),digest),'guardian_refresh_data',path)
  content=self.load('game/data/content.json');plan=self.load('design/garden-guard/s5_plan.json')
  expected=json.loads(json.dumps(plan))
  characters=self.guardian_refresh['actors']
  for npc in expected['npc_added']:
   presentation=characters[npc['id']]
   npc.update(presentation)
   current=next(g for g in content['guardians'] if g['id']==npc['id'])
   self.require(all(current[key]==value for key,value in presentation.items()),'guardian_refresh_display',npc['id'])
  for section,entries in self.guardian_refresh['rules_text'].items():
   for row in expected[section]:
    row.update(entries.get(row['id'],{}))
  self.require(self.load('game/data/s5_rules.json')==expected,'rule_drift','Runtime S5 gameplay plan exact with reviewed presentation changes')
  for l in content['levels']:
   spec=next(x for x in plan['levels'] if x['id']==l['id']);self.require(l['waves']==spec['waves'] and l['goal']==spec['goal'],'objective_mapping',l['id'])
  self.check_audio(game)
  self.require(exact_file(game,'assets/fonts/noto_sans_cjk_sc_regular.otf').read_bytes()==exact_file(self.root,'research/shared-assets/fonts/noto_sans_cjk_sc_regular.otf').read_bytes(),'font_hash','Font unchanged')
  self.stages['game']={'status':'checked','images':len(approved),'literal_references':len(refs)}
  if not self.errors:self.inspect_s3(godot or os.environ.get('GODOT_BIN') or shutil.which('godot'),game)

 def check_audio(self, game):
  baseline = self.load('research/garden-guard/audio_manifest_s5.json')
  fruit = self.load('research/garden-guard/audio_manifest_s5_fruit_machine_v3.json')['sounds']
  voices = self.load('research/garden-guard/audio_manifest_s5_fruit_voice_v4.json')['sounds']
  generated = self.load('research/garden-guard/audio_manifest_s5_fruit_generated.json')['sounds']
  approved = {entry['path'][6:]: entry['sha256'] for entry in baseline + fruit + voices + generated}
  self.require(len(baseline) == 34 and len(fruit) == 9 and len(voices) == 23 and len(generated) == 25
               and len(approved) == 91,
               'audio_count', '34 baseline WAVs, 9 fruit machine effects, 22 V4 announcements, 1 retained voice and 25 prepared V4 assets')
  for path in RETIRED_VOICE | RETIRED_SFX:
   archived = exact_file(self.root / RUNTIME_RETIREMENT, path)
   self.require(sha(archived.read_bytes()) == approved.get(path), 'audio_hash', path)
  expected = approved.keys() - RETIRED_VOICE - RETIRED_SFX
  actual = {path.relative_to(game).as_posix() for path in (game / 'assets/audio').rglob('*.wav')}
  self.require(actual == expected, 'audio_inventory',
               f'Missing: {sorted(expected - actual)}; unregistered: {sorted(actual - expected)}')
  for path in actual & expected:
   self.require(sha(exact_file(game, path).read_bytes()) == approved[path], 'audio_hash', path)
