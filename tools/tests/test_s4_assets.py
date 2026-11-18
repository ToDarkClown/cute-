"""S4 faults on isolated copies: frozen inheritance cannot approve itself."""
import json,shutil,unittest
from pathlib import Path
import test_s3_assets as s3_fixtures
ROOT=s3_fixtures.ROOT
from check_s4 import S4Checker
class S4ProfileTests(unittest.TestCase):
    def setUp(self):
        s3_fixtures.S3ProfileTests.setUp(self)
        for relative in ['tools/policy_garden_guard_s4.json','tools/tests/s3_runtime_fixture.zip','research/garden-guard/catalog_garden_guard_s4.json','research/garden-guard/generated_art_manifest_s4.json','research/garden-guard/audio_manifest_s4.json','design/garden-guard/s4_plan.json','design/garden-guard/s4_s3_snapshot.json']:
            p=self.root/relative;p.parent.mkdir(parents=True,exist_ok=True);shutil.copyfile(ROOT/relative,p)
        shutil.copytree(ROOT/'research/garden-guard/s4',self.root/'research/garden-guard/s4')
    def tearDown(self):self.temp.cleanup()
    def checker(self):
        c=S4Checker(self.root);a=c.check_profile();return c,a
    def test_complete_188_images(self):
        c,a=self.checker();self.assertFalse(c.errors,c.errors);self.assertEqual(len(a),188)
    def test_s3_policy_frozen(self):
        p=self.root/'tools/policy_garden_guard_s3.json';p.write_bytes(p.read_bytes()+b' ')
        c,a=self.checker();self.assertIn('s3_audit_drift',{e['code'] for e in c.errors})
    def test_unregistered_theme(self):
        c,a=self.checker();p=self.root/'game/assets/garden_guard_s4/camp/island_extra.svg';shutil.copyfile(p.with_name('island_bell.svg'),p)
        c.check_new_game(a,True,None);self.assertIn('unregistered_image',{e['code'] for e in c.errors})
    def test_derived_child_wrong_actor(self):
        c,a=self.checker();p=self.root/'game/data/content.json';d=json.loads(p.read_text('utf8'));next(e for e in d['enemies'] if e['id']=='slimelet')['actor']='burrow_mole';p.write_text(json.dumps(d),'utf8')
        c.check_new_game(a,True,None);self.assertIn('derived_actor',{e['code'] for e in c.errors})
    def test_underground_wrong_actor_binding(self):
        c,a=self.checker();p=self.root/'game/data/art_library.json';d=json.loads(p.read_text('utf8'));d['actors']['burrow_mole']=d['actors']['herb_snail'];p.write_text(json.dumps(d),'utf8')
        c.check_new_game(a,True,None);self.assertIn('actor_mapping',{e['code'] for e in c.errors})
    def test_frozen_s3_loop(self):
        p=self.root/'game/scripts/garden_guard/s3_frozen/model.gd';p.write_bytes(p.read_bytes()+b'\n')
        c,a=self.checker();self.assertIn('s3_audit_drift',{e['code'] for e in c.errors})
if __name__=='__main__':unittest.main()
