"""S5 fault rejection on isolated copies; source approvals are never refreshed."""
import json,shutil,unittest
from pathlib import Path
import test_s4_assets as fixtures
from check_s5 import S5Checker
ROOT=fixtures.ROOT
class S5ProfileTests(unittest.TestCase):
 def setUp(self):
  fixtures.S4ProfileTests.setUp(self)
  for rel in ['tools/policy_garden_guard_s5.json','tools/tests/s4_runtime_fixture.zip','research/garden-guard/catalog_garden_guard_s5.json','research/garden-guard/generated_art_manifest_s5.json','research/garden-guard/audio_manifest_s5.json','design/garden-guard/s5_asset_plan.json','design/garden-guard/s5_plan.json']:
   dest=self.root/rel;dest.parent.mkdir(parents=True,exist_ok=True);shutil.copyfile(ROOT/rel,dest)
  shutil.copytree(ROOT/'research/garden-guard/s5',self.root/'research/garden-guard/s5')
 def tearDown(self):self.temp.cleanup()
 def checker(self):
  checker=S5Checker(self.root);approved=checker.check_profile();return checker,approved
 def mutate(self,path,action):
  p=self.root/path;data=json.loads(p.read_text('utf8'));action(data);p.write_text(json.dumps(data),'utf8')
 def test_complete_400_images(self):
  c,a=self.checker();self.assertFalse(c.errors,c.errors);self.assertEqual(len(a),400)
 def test_wrong_life_actor_binding(self):
  c,a=self.checker();self.mutate('game/data/art_library.json',lambda d:d['life'].update(claude=d['life']['deepseek']));c.check_new_game(a,True,None);self.assertIn('life_mapping',{e['code'] for e in c.errors})
 def test_wrong_card_rarity_binding(self):
  c,a=self.checker();self.mutate('game/data/art_library.json',lambda d:d['textures'].update(s5_card_epic=d['textures']['s5_card_common']));c.check_new_game(a,True,None);self.assertIn('alias_mapping',{e['code'] for e in c.errors})
 def test_wrong_objective(self):
  c,a=self.checker();self.mutate('game/data/content.json',lambda d:next(l for l in d['levels'] if l['id']=='L08').update(goal='survive'));c.check_new_game(a,True,None);self.assertIn('objective_mapping',{e['code'] for e in c.errors})
 def test_disconnected_runtime_route(self):
  c,a=self.checker();self.mutate('game/data/s5_rules.json',lambda d:d['routes'][0]['variants'][0]['paths'][0].__setitem__(1,[99,99]));c.check_new_game(a,True,None);self.assertIn('rule_drift',{e['code'] for e in c.errors})
 def test_frozen_s4_code_drift(self):
  p=self.root/'game/scripts/garden_guard/s4_frozen/s4_model.gd';p.write_bytes(p.read_bytes()+b'\n');c,a=self.checker();self.assertIn('frozen_drift',{e['code'] for e in c.errors})
 def test_final_png_tampering(self):
  p=self.root/'game/assets/garden_guard_s5/life/claude/wake.png';p.write_bytes(p.read_bytes()+b'fault');c,a=self.checker();self.assertIn('generated_hash',{e['code'] for e in c.errors})
if __name__=='__main__':unittest.main()
