"""S5 fault rejection on isolated copies; source approvals are never refreshed."""
import json,shutil,unittest
from pathlib import Path
import test_s4_assets as fixtures
from check_s5 import RUNTIME_RETIREMENT, S5Checker
from cute_ui_assets import ARCHIVE, POLICY, M20_RETIREMENT, read_json
from yard_art_assets import POLICY as YARD_POLICY
ROOT=fixtures.ROOT
class S5ProfileTests(unittest.TestCase):
 def setUp(self):
  fixtures.S4ProfileTests.setUp(self)
  # Exact source inputs added by the existing approved S7 art checker.
  later_policies = (
   'tools/policy_s7_frontline_scarecrow.json',
   'tools/policy_s7_counterraid_props.json',
   'tools/policy_s7_sluice_art.json',
   'tools/policy_s7_sluice_water_art.json',
   'tools/policy_s7_g152_inset_sluice_art.json',
   'tools/policy_s5_pinball_hd_footer.json',
   'tools/policy_s7_chestnut_battle_art.json',
  )
  later_sources = set(later_policies)
  footer = read_json(ROOT/later_policies[-2])
  later_sources.add(footer['generator'])
  later_sources.update(row['source'] for row in footer['tiles'])
  chestnut = read_json(ROOT/later_policies[-1])
  later_sources.add(chestnut['source_note'])
  later_sources.update(row['master'] for row in chestnut['sheets'])
  for rel in sorted(later_sources):
   dest=self.root/rel;dest.parent.mkdir(parents=True,exist_ok=True);shutil.copyfile(ROOT/rel,dest)
  music_policy = 'tools/policy_garden_guard_opentracks.json'
  shutil.copyfile(ROOT/music_policy,self.root/music_policy)
  for rel in ['tools/policy_garden_guard_s5.json','tools/policy_garden_guard_s5_typing.json','tools/tests/s4_runtime_fixture.zip','research/garden-guard/catalog_garden_guard_s5.json','research/garden-guard/generated_art_manifest_s5.json','research/garden-guard/audio_manifest_s5.json','research/garden-guard/audio_manifest_s5_fruit_machine_v3.json','research/garden-guard/audio_manifest_s5_fruit_generated.json','design/garden-guard/s5_asset_plan.json','design/garden-guard/s5_plan.json']:
   dest=self.root/rel;dest.parent.mkdir(parents=True,exist_ok=True);shutil.copyfile(ROOT/rel,dest)
  shutil.copytree(ROOT/'research/garden-guard/s5',self.root/'research/garden-guard/s5')
  voice_manifest = 'research/garden-guard/audio_manifest_s5_fruit_voice_v4.json'
  shutil.copyfile(ROOT/voice_manifest, self.root/voice_manifest)
  shutil.copytree(ROOT/RUNTIME_RETIREMENT,self.root/RUNTIME_RETIREMENT)
  shutil.copyfile(ROOT/'tools/policy_garden_guard_s5_hd.json',self.root/'tools/policy_garden_guard_s5_hd.json')
  shutil.copyfile(ROOT/'tools/policy_garden_guard_s5_shop.json',self.root/'tools/policy_garden_guard_s5_shop.json')
  shutil.copyfile(ROOT/'tools/policy_garden_guard_s5_shop_expansion.json',self.root/'tools/policy_garden_guard_s5_shop_expansion.json')
  shutil.copyfile(ROOT/'tools/policy_garden_guard_s5_scene_shop.json',self.root/'tools/policy_garden_guard_s5_scene_shop.json')
  shutil.copyfile(ROOT/'tools/policy_garden_guard_s5_scene_models.json',self.root/'tools/policy_garden_guard_s5_scene_models.json')
  for name in ['card_pack','root_bun','garden','shell_thrower','guardian_refresh','radish_cat_idle','battle_support','pet_v21','sky','scene_art','scene_models','scene_shop','battle_polish','arcade_covers','cabinet_art']:
   rel=f'tools/policy_garden_guard_s5_{name}.json'
   shutil.copyfile(ROOT/rel,self.root/rel)
  rel='tools/policy_garden_guard_s6_typing.json'
  shutil.copyfile(ROOT/rel,self.root/rel)
  # The game copy already includes runtime layers, but not their design masters.
  for source in read_json(ROOT/rel)['sources']:
   if source.startswith('game/'):continue
   dest=self.root/source
   dest.parent.mkdir(parents=True,exist_ok=True)
   shutil.copyfile(ROOT/source,dest)
  shutil.copyfile(ROOT/'research/garden-guard/generated_art_manifest_s5_shop.json',self.root/'research/garden-guard/generated_art_manifest_s5_shop.json')
  extension=json.loads((ROOT/'tools/policy_garden_guard_s5_shop.json').read_text('utf8'))
  shutil.copyfile(ROOT/'tools/policy_garden_guard_s5_shop_disguises.json',self.root/'tools/policy_garden_guard_s5_shop_disguises.json')
  shutil.copyfile(ROOT/'tools/policy_garden_guard_s5_shop_disguises_v2.json',self.root/'tools/policy_garden_guard_s5_shop_disguises_v2.json')
  shutil.copytree(ROOT/'research/garden-guard/shop_disguises',self.root/'research/garden-guard/shop_disguises')
  shutil.copytree(ROOT/'research/garden-guard/shell_thrower',self.root/'research/garden-guard/shell_thrower')
  shutil.copytree(ROOT/'research/garden-guard/battle_support',self.root/'research/garden-guard/battle_support')
  shutil.copytree(ROOT/'research/garden-guard/guardian_refresh',self.root/'research/garden-guard/guardian_refresh')
  shutil.copytree(ROOT/'research/garden-guard/radish_cat_typing',self.root/'research/garden-guard/radish_cat_typing')
  shutil.copytree(ROOT/'research/garden-guard/sky',self.root/'research/garden-guard/sky')
  shutil.copytree(ROOT/'research/garden-guard/scene',self.root/'research/garden-guard/scene')
  shutil.copytree(ROOT/'research/garden-guard/arcade',self.root/'research/garden-guard/arcade')
  for rel in (POLICY, M20_RETIREMENT, ARCHIVE + '02-ui-kit/ui-kit-manifest.json',
              'tools/policy_garden_guard_s7_lobby.json', 'tools/policy_garden_guard_s7_2b.json',
              'tools/policy_garden_guard_s5_seed_v2.json', 'tools/policy_garden_guard_s5_marble_v2.json'):
   dest=self.root/rel;dest.parent.mkdir(parents=True,exist_ok=True);shutil.copyfile(ROOT/rel,dest)
  for row in read_json(ROOT/POLICY)['assets'].values():
   dest=self.root/row['source'];dest.parent.mkdir(parents=True,exist_ok=True);shutil.copyfile(ROOT/row['source'],dest)
   if row['target'].startswith('res://assets/garden_guard/ui/cute_kit/scene/'):
    module=row['target'].split('/')[-2]
    original=f"{ARCHIVE}07-art/{module}/png/@{row['scale']}/{dest.name}"
    for rel in (original, f"{ARCHIVE}07-art/{module}/manifest.json"):
     source=self.root/rel;source.parent.mkdir(parents=True,exist_ok=True);shutil.copyfile(ROOT/rel,source)
  sources={row['source'] for row in read_json(ROOT/'tools/policy_garden_guard_s7_2b.json')['images']}
  sources.add(YARD_POLICY)
  sources.update(row['source'] for row in read_json(ROOT/YARD_POLICY)['assets'].values())
  sources.update(source['path'] for row in read_json(ROOT/'tools/policy_garden_guard_s7_lobby.json')['images'] for source in row['sources'])
  # The production checker now visits S7 maps, home skins, atmosphere and
  # regional bosses. Copy only their independent policies and source records.
  for name in ('s7_4', 's7_4_landmark_homes', 's7_4_atmosphere', 's7_5b'):
   rel=f'tools/policy_garden_guard_{name}.json'
   sources.add(rel)
   policy=read_json(ROOT/rel)
   if 'manifest' in policy:sources.add(policy['manifest'])
   for row in policy['images']:
    if 'source' in row:sources.add(row['source'])
    sources.update(row.get('source_records',[]))
  fx_policy='tools/policy_garden_guard_active_skill_fx.json'
  fx=read_json(ROOT/fx_policy)
  sources.add(fx_policy)
  sources.update(fx[k] for k in ('generator','assembler','sound_generator'))
  for rel in sources:
   dest=self.root/rel;dest.parent.mkdir(parents=True,exist_ok=True);shutil.copyfile(ROOT/rel,dest)
  for path in set(extension['evidence'])|set(extension['source_masters']):
   dest=self.root/path
   if dest.exists():continue
   dest.parent.mkdir(parents=True,exist_ok=True);shutil.copyfile(ROOT/path,dest)
 def tearDown(self):self.temp.cleanup()
 def checker(self):
  checker=S5Checker(self.root);approved=checker.check_profile();return checker,approved
 def mutate(self,path,action):
  p=self.root/path;data=json.loads(p.read_text('utf8'));action(data);p.write_text(json.dumps(data),'utf8')
 def test_complete_frozen_baseline_plus_independent_shop(self):
  c,a=self.checker();self.assertFalse(c.errors,c.errors)
  historical_journal=read_json(self.root/POLICY)['assets']
  retired=read_json(self.root/M20_RETIREMENT)['retired_inputs']
  retired_ids={row['asset_id'] for row in retired.values()}
  journal={k:v for k,v in historical_journal.items() if k not in retired_ids}
  self.assertEqual((len(historical_journal),len(retired_ids),len(journal)),(441,50,391))
  self.assertEqual(c.stages['cute_ui_m20'],{'status':'checked','historical':441,'retired':50,'consumer_moved':4})
  self.assertFalse(set(retired)&a.keys())
  # 13 individually approved runtime images were registered after this count.
  later = {
   'tools/policy_s7_frontline_scarecrow.json':'atlas',
   'tools/policy_s7_counterraid_props.json':'assets',
   'tools/policy_s7_sluice_art.json':None,
   'tools/policy_s7_sluice_water_art.json':None,
   'tools/policy_s7_g152_inset_sluice_art.json':'art',
   'tools/policy_s5_pinball_hd_footer.json':None,
   'tools/policy_s7_chestnut_battle_art.json':'sheets',
  }
  additions={}
  for rel, key in later.items():
   policy=read_json(self.root/rel)
   for image in policy[key] if key else [policy]:
    additions[image['target'].removeprefix('res://')]=image['sha256']
  self.assertEqual(len(additions),13)
  # The ten V2 images are a separate audited addition to the old art denominator.
  marble=read_json(self.root/'tools/policy_garden_guard_s5_marble_v2.json')['images']
  self.assertEqual(len(marble),10)
  self.assertEqual({'assets/garden_guard_s5_marble_v2/'+n:d for n,d in marble.items()},
                   {n:a[n] for n in a if n.startswith('assets/garden_guard_s5_marble_v2/')})
  self.assertEqual({path:a.get(path) for path in additions},additions)
  yard={row['target'][6:]:row['sha256'] for row in read_json(ROOT/YARD_POLICY)['assets'].values()}
  self.assertEqual(c.stages['yard_art'],{'status':'checked','images':17})
  self.assertEqual({key:a[key] for key in yard},yard)
  self.assertTrue(yard.keys().isdisjoint(additions))
  self.assertEqual(len(a.keys()-yard.keys())-len(journal),1517+len(additions)+len(marble))
  self.assertEqual(c.stages['s7_2b_art']['images'],3)
  self.assertEqual(c.stages['s7_4_battle_maps']['images'],319)
  self.assertEqual(c.stages['active_skill_fx']['images'],11)
  self.assertEqual(c.stages['active_skill_fx']['sounds'],9)
  self.assertEqual(c.stages['s7_4_landmark_homes']['images'],62)
  self.assertEqual(c.stages['s7_4_atmosphere']['images'],10)
  self.assertEqual(c.stages['s7_5b_regional_boss_art']['images'],9)
  self.assertEqual(c.stages['cute_ui'],{'status':'checked','images':len(journal)})
  self.assertEqual(c.stages['cabinet_art'],{'status':'checked','fruit_images':99,'reel_images':36,'reference_images':85,'archived_reference_images':84})
 def test_active_skill_fx_tampering(self):
  path=self.root/'game/assets/garden_guard/active_skill_fx/rake_gale_b.png'
  path.write_bytes(path.read_bytes()+b'changed')
  c,_=self.checker();self.assertIn('active_skill_fx_atlas',{e['code'] for e in c.errors})
 def test_cabinet_art_tampering(self):
  path=self.root/'game/assets/garden_guard/s5_reel_kit/lever_ball.png'
  path.write_bytes(path.read_bytes()+b'changed')
  checker=S5Checker(self.root);checker.check_cabinet_art({})
  self.assertEqual({e['code'] for e in checker.errors},{'cabinet_art_hash'})
 def test_retired_cabinet_art_tampering_and_reentry(self):
  rel='assets/garden_guard/s5_fruit_kit/a0.png'
  path=self.root/RUNTIME_RETIREMENT/rel
  path.write_bytes(path.read_bytes()+b'changed')
  shutil.copyfile(path,self.root/'game'/rel)
  c=S5Checker(self.root);c.check_cabinet_art({})
  self.assertEqual({e['code'] for e in c.errors},{'cabinet_art_hash','cabinet_art_retirement'})
 def test_retired_audio_tampering_and_reentry(self):
  for rel in ('assets/audio/s5/fruit_machine_v3/voice/bonus_trigger.wav', 'assets/audio/s5/new_friend.wav'):
   with self.subTest(rel=rel):
    path=self.root/RUNTIME_RETIREMENT/rel
    original=path.read_bytes()
    path.write_bytes(original+b'changed')
    runtime=self.root/'game'/rel
    shutil.copyfile(path,runtime)
    c=S5Checker(self.root);c.check_audio(self.root/'game')
    self.assertEqual({e['code'] for e in c.errors},{'audio_hash','audio_inventory'})
    self.assertTrue(any(rel in e['message'] for e in c.errors))
    runtime.unlink()
    path.write_bytes(original)
 def test_s6_typing_part_tampering(self):
  path=self.root/'game/assets/garden_guard_s6_typing/fog_body.svg'
  path.write_bytes(path.read_bytes()+b'changed')
  checker=S5Checker(self.root)
  checker.check_s6_typing_art({})
  self.assertEqual({e['code'] for e in checker.errors},{'s6_typing_hash'})
 def test_sky_sprite_tampering(self):
  path=self.root/'game/assets/garden_guard_s5_sky/ship_00.png'
  path.write_bytes(path.read_bytes()+b'changed')
  c,_=self.checker();self.assertIn('sky_image',{e['code'] for e in c.errors})
 def test_fruit_machine_audio_inventory_and_hash(self):
  game = self.root / 'game'
  checker = S5Checker(self.root)
  checker.check_audio(game)
  self.assertFalse(checker.errors, checker.errors)
  audio = game / 'assets/audio/s5/fruit_machine_v3'
  hit = audio / '03c_bonus_1_hit.wav'
  (audio / 'voice' / 'fruit_voice_train.wav').unlink()
  hit.write_bytes(hit.read_bytes() + b'fault')
  (audio / 'preview.wav').write_bytes(b'preview')
  checker.check_audio(game)
  self.assertEqual({error['code'] for error in checker.errors}, {'audio_hash', 'audio_inventory'})
  self.assertTrue(any('fruit_voice_train.wav' in error['message'] for error in checker.errors
                      if error['code'] == 'audio_inventory'))
 def test_battle_support_art_tampering(self):
  path=self.root/'game/assets/garden_guard_s5_battle_support/wind_hare_support_cast.png'
  path.write_bytes(path.read_bytes()+b'changed')
  c,_=self.checker();self.assertIn('battle_support_image_hash',{e['code'] for e in c.errors})
 def test_radish_cat_idle_art_tampering(self):
  path=self.root/'game/assets/garden_guard_s5/battle/claude/idle_inbetweens.png'
  path.write_bytes(path.read_bytes()+b'changed')
  c,_=self.checker();self.assertIn('radish_cat_idle_hash',{e['code'] for e in c.errors})
 def test_shell_thrower_art_tampering(self):
  path=self.root/'game/assets/garden_guard_s5/shell_thrower/shell_thrower_windup.png'
  path.write_bytes(path.read_bytes()+b'changed')
  c,_=self.checker();self.assertIn('thrower_art_hash',{e['code'] for e in c.errors})
 def test_garden_crop_tampering(self):
  path=self.root/'game/assets/garden_guard_s5/crops/tomato.svg'
  path.write_bytes(path.read_bytes()+b'\n')
  c,_=self.checker();self.assertIn('garden_crop_hash',{e['code'] for e in c.errors})
 def test_retired_root_bun_binding_is_rejected(self):
  c,a=self.checker()
  previous=next(entry['target'] for entry in c.policy['generated_assets'] if entry['id']=='s5_meal_root_bun')
  self.mutate('game/data/art_library.json',lambda d:d['textures'].update(s5_meal_root_bun=previous))
  c.check_new_game(a,True,None)
  self.assertTrue({'alias_mapping','retired_meal_reference'}<={e['code'] for e in c.errors})
 def test_typing_cat_layer_tampering(self):
  path=self.root/'game/assets/garden_guard_s5_typing/left_fore.png'
  path.write_bytes(path.read_bytes()+b'changed')
  c,_=self.checker();self.assertIn('typing_art_hash',{e['code'] for e in c.errors})
 def test_slender_typing_pose_tampering(self):
  path=self.root/'game/assets/garden_guard_s5_typing/slender_sleep.png'
  path.write_bytes(path.read_bytes()+b'changed')
  c,_=self.checker();self.assertIn('typing_art_hash',{e['code'] for e in c.errors})
 def test_disguise_missing_skin_pose(self):
  self.mutate('game/data/s5_shop_disguises.json',lambda d:d['poses']['deepseek/deepseek_gqt/life']['held'].pop('1'))
  c,_=self.checker();self.assertIn('disguise_poses',{e['code'] for e in c.errors})
 def test_disguise_repeated_transition_pose(self):
  def duplicate_pose(manifest):
   image=next(row for row in manifest['images'] if row['id']=='disguise_deepseek_gamini_life_walk')
   timeline=image['provenance']['timeline']
   timeline[3]=timeline[0]
  self.mutate('research/garden-guard/shop_disguises/revision2/manifest.json',duplicate_pose)
  c,_=self.checker();self.assertIn('disguise_transition_coverage',{e['code'] for e in c.errors})
 def test_shop_png_tampering(self):
  p=self.root/'game/assets/garden_guard_s5_shop/skins/claude/life/wake.png';p.write_bytes(p.read_bytes()+b'fault');c,a=self.checker();self.assertIn('shop_image_hash',{e['code'] for e in c.errors})
 def test_shop_missing_head_pose(self):
  self.mutate('game/data/s5_cosmetic_art.json',lambda d:d['poses']['claude/claude_garden/life']['held'].pop('1'));c,a=self.checker();self.assertIn('shop_pose_frames',{e['code'] for e in c.errors})
 def test_shop_wrong_skin_binding(self):
  self.mutate('game/data/s5_cosmetic_art.json',lambda d:d['frames'].update({'slime/slime_garden/battle':d['frames']['armadillo/armadillo_garden/battle']}));c,a=self.checker();self.assertIn('shop_pose_coverage',{e['code'] for e in c.errors})
 def test_shop_price_drift(self):
  self.mutate('game/data/s5_shop_catalog.json',lambda d:d['items'][0].update(price=0));c,a=self.checker();self.assertIn('shop_evidence',{e['code'] for e in c.errors})
 def test_shop_resource_drift(self):
  p=self.root/'game/assets/animations/garden_guard/s5_shop/slime_battle.tres';p.write_text(p.read_text('utf8').replace('128, 128)','64, 128)',1),'utf8');c,a=self.checker();self.assertIn('shop_resource_hash',{e['code'] for e in c.errors})
 def test_second_collection_pose_is_bound_to_approval(self):
  self.mutate('game/data/s5_shop_expansion.json',lambda d:d['poses']['roller/default/battle']['curl'].pop('0'));c,a=self.checker();self.assertIn('shop_expansion_hash',{e['code'] for e in c.errors});self.assertIn('shop_expansion_frames',{e['code'] for e in c.errors})
 def test_hd_png_tampering(self):
  p=self.root/'game/assets/garden_guard_s5/life_hd/claude/wake.png';p.write_bytes(p.read_bytes()+b'fault');c,a=self.checker();self.assertIn('hd_hash',{e['code'] for e in c.errors})
 def test_hd_wrong_binding(self):
  self.mutate('game/data/art_library.json',lambda d:d['life_hd']['claude'].update(wake=d['life_hd']['deepseek']['wake']));c,a=self.checker();self.assertIn('hd_binding',{e['code'] for e in c.errors})
 def test_hd_missing_clip(self):
  self.mutate('tools/policy_garden_guard_s5_hd.json',lambda d:d['files'].pop());c,a=self.checker();self.assertIn('hd_mapping',{e['code'] for e in c.errors})
 def test_hd_wrong_frame_order(self):
  self.mutate('tools/policy_garden_guard_s5_hd.json',lambda d:d['files'][0]['frame_order'].reverse());c,a=self.checker();self.assertIn('hd_provenance',{e['code'] for e in c.errors})
 def test_wrong_life_actor_binding(self):
  c,a=self.checker();self.mutate('game/data/art_library.json',lambda d:d['life'].update(claude=d['life']['deepseek']));c.check_new_game(a,True,None);self.assertIn('life_mapping',{e['code'] for e in c.errors})
 def test_wrong_card_rarity_binding(self):
  c,a=self.checker();self.mutate('game/data/art_library.json',lambda d:d['textures'].update(s5_card_epic=d['textures']['s5_card_common']));c.check_new_game(a,True,None);self.assertIn('alias_mapping',{e['code'] for e in c.errors})
 def test_retired_planter_binding_is_rejected(self):
  c,a=self.checker()
  previous=next(entry['target'] for entry in c.policy['files'] if entry['alias']=='planter')
  self.mutate('game/data/art_library.json',lambda d:d['textures'].update(planter=previous))
  c.check_new_game(a,True,None)
  self.assertTrue({'alias_mapping','retired_planter_reference'}<={e['code'] for e in c.errors})
 def test_wrong_objective(self):
  c,a=self.checker();self.mutate('game/data/content.json',lambda d:next(l for l in d['levels'] if l['id']=='L08').update(goal='survive'));c.check_new_game(a,True,None);self.assertIn('objective_mapping',{e['code'] for e in c.errors})
 def test_disconnected_runtime_route(self):
  c,a=self.checker();self.mutate('game/data/s5_rules.json',lambda d:d['routes'][0]['variants'][0]['paths'][0].__setitem__(1,[99,99]));c.check_new_game(a,True,None);self.assertIn('rule_drift',{e['code'] for e in c.errors})
 def test_frozen_s4_code_drift(self):
  p=self.root/'game/scripts/garden_guard/s4_frozen/s4_model.gd';p.write_bytes(p.read_bytes()+b'\n');c,a=self.checker();self.assertIn('frozen_drift',{e['code'] for e in c.errors})
 def test_final_png_tampering(self):
  p=self.root/'game/assets/garden_guard_s5/life/claude/wake.png';p.write_bytes(p.read_bytes()+b'fault');c,a=self.checker();self.assertIn('generated_hash',{e['code'] for e in c.errors})
if __name__=='__main__':unittest.main()
