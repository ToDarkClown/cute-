"""S3's fail-closed approval faults, on isolated copies only."""
import json
import shutil
import unittest
from pathlib import Path
import test_garden_guard as garden_fixtures
from check_s3 import S3Checker
ROOT=garden_fixtures.ROOT

class S3ProfileTests(unittest.TestCase):
    def setUp(self):
        garden_fixtures.GardenProfileTests.setUp(self)
        for relative in ['tools/policy_garden_guard_s3.json','tools/tests/s2_runtime_fixture.zip','research/garden-guard/catalog_garden_guard_s3.json','research/garden-guard/generated_art_manifest_s3.json','research/garden-guard/audio_manifest_s3.json','design/garden-guard/s3_plan.json']:
            path=self.root/relative;path.parent.mkdir(parents=True,exist_ok=True);shutil.copyfile(ROOT/relative,path)
        shutil.copytree(ROOT/'research/garden-guard/s3',self.root/'research/garden-guard/s3')
    def tearDown(self):self.temp.cleanup()
    def checker(self):
        c=S3Checker(self.root);a=c.check_profile();return c,a
    def test_complete_profile(self):
        c,a=self.checker();self.assertFalse(c.errors,c.errors);self.assertEqual(len(a),110)
    def test_new_image_tampering(self):
        path=self.root/'game/assets/garden_guard_s3/actors/mushroom/attack.png';path.write_bytes(path.read_bytes()+b'fault')
        c,a=self.checker();self.assertIn('generated_hash',{e['code'] for e in c.errors})
    def test_undocumented_png(self):
        c,a=self.checker();shutil.copyfile(self.root/'game/assets/garden_guard_s3/fx/haste_mark.png',self.root/'game/assets/s3_preview.png')
        c.check_new_game(a,True,None);self.assertIn('unregistered_image',{e['code'] for e in c.errors})
    def test_wrong_actor_binding(self):
        c,a=self.checker();p=self.root/'game/data/art_library.json';d=json.loads(p.read_text('utf8'));d['actors']['mushroom']=d['actors']['bell'];p.write_text(json.dumps(d),'utf8')
        c.check_new_game(a,True,None);self.assertIn('actor_mapping',{e['code'] for e in c.errors})
    def test_wrong_effect_binding(self):
        c,a=self.checker();p=self.root/'game/data/art_library.json';d=json.loads(p.read_text('utf8'));d['effects']['fx_bell_wave']=d['effects']['fx_spore_burst'];p.write_text(json.dumps(d),'utf8')
        c.check_new_game(a,True,None);self.assertIn('effect_mapping',{e['code'] for e in c.errors})
    def test_provenance_cannot_refresh_itself(self):
        p=self.root/'research/garden-guard/s3/prompts/generation_log.md';p.write_text('changed','utf8')
        c,a=self.checker();self.assertIn('provenance_drift',{e['code'] for e in c.errors})
    def test_s2_policy_is_still_frozen(self):
        p=self.root/'tools/policy_garden_guard_full.json';p.write_bytes(p.read_bytes()+b' ')
        c,a=self.checker();self.assertIn('s2_audit_drift',{e['code'] for e in c.errors})
    def test_s2_runtime_is_still_frozen(self):
        p=self.root/'game/scripts/garden_guard/s2_frozen/model.gd';p.write_bytes(p.read_bytes()+b'\n')
        c,a=self.checker();self.assertIn('s2_runtime_drift',{e['code'] for e in c.errors})
if __name__=='__main__':unittest.main()
