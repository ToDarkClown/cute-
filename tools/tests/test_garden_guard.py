"""Fault injection for the independent S1 profile. Uses isolated copies only."""
import json
from pathlib import Path
import shutil
import sys
import tempfile
import unittest

sys.path.insert(0,str(Path(__file__).resolve().parents[1]))
from check_garden_guard import GardenChecker
from fixtures import prune_scratch

ROOT=Path(__file__).resolve().parents[2]

class GardenProfileTests(unittest.TestCase):
    def setUp(self):
        prune_scratch()
        scratch=ROOT/'tmp/checker-tests'; scratch.mkdir(parents=True,exist_ok=True)
        self.temp=tempfile.TemporaryDirectory(dir=scratch)
        self.root=Path(self.temp.name)
        for path in ['tools/policy_garden_guard.json','tools/policy_garden_guard_full.json','research/garden-guard/catalog_garden_guard.json','research/garden-guard/catalog_garden_guard_full.json','research/garden-guard/generated_art_manifest.json','research/garden-guard/generated_art_manifest_full.json','research/garden-guard/audio_manifest.json','design/garden-guard/asset_plan.json','design/garden-guard/content_plan.json']:
            target=self.root/path; target.parent.mkdir(parents=True,exist_ok=True); shutil.copyfile(ROOT/path,target)
        shutil.copytree(ROOT/'game',self.root/'game',ignore=shutil.ignore_patterns('.godot'))
        shutil.copytree(ROOT/'research/brown-bunny/assets',self.root/'research/brown-bunny/assets')
        shutil.copytree(ROOT/'research/shared-assets/fonts',self.root/'research/shared-assets/fonts')
    def tearDown(self): self.temp.cleanup()
    def mutate(self,path,action):
        p=self.root/path; data=json.loads(p.read_text('utf8')); action(data); p.write_text(json.dumps(data),'utf8')
    def profile(self):
        c=GardenChecker(self.root); approved=c.check_profile(); return c,approved
    def test_valid_profile(self):
        c,_=self.profile(); self.assertFalse(c.errors,c.errors)
    def test_catalog_cannot_bless_wrong_idle(self):
        self.mutate('research/garden-guard/catalog_garden_guard_full.json',lambda d:d['files'][0].update(source_path='Bunny Animation/Idle/Bunny_Idle.png'))
        c,_=self.profile(); self.assertIn('profile_drift',{e['code'] for e in c.errors})
    def test_source_tampering(self):
        p=self.root/'research/brown-bunny/assets/BunnyPopulationSprites/BunnySprite.png'; p.write_bytes(p.read_bytes()+b'fault')
        c,_=self.profile(); self.assertIn('source_hash',{e['code'] for e in c.errors})
    def test_generated_canvas_and_hash_drift(self):
        p=self.root/'game/assets/garden_guard/granary.svg'; p.write_text(p.read_text('utf8').replace('width="128"','width="127"'),'utf8')
        c,_=self.profile(); self.assertTrue({'generated_hash','generated_canvas'}.issubset({e['code'] for e in c.errors}))
    def test_unregistered_image(self):
        c,approved=self.profile(); shutil.copyfile(self.root/'game/assets/brown_bunny/BunnySprite.png',self.root/'game/assets/preview.png')
        c.check_new_game(approved,True,None); self.assertIn('unregistered_image',{e['code'] for e in c.errors})
    def test_wrong_scene_alias(self):
        c,approved=self.profile()
        self.mutate('game/data/art_library.json',lambda d:d['textures'].update(scene_garden_01=d['textures']['desktop_island']))
        c.check_new_game(approved,True,None); self.assertIn('alias_mapping',{e['code'] for e in c.errors})
    def test_stage_two_has_separate_full_approval(self):
        c,approved=self.profile(); self.assertFalse(c.errors,c.errors);self.assertEqual(len(approved),85)
    def test_stage_one_audit_still_checks_58_items(self):
        c=GardenChecker(self.root,'S1');approved=c.check_profile();self.assertFalse(c.errors,c.errors);self.assertEqual(len(approved),58)
    def test_new_map_canvas_fault(self):
        p=self.root/'game/assets/garden_guard/scene_garden_03.svg';p.write_text(p.read_text('utf8').replace('width="960"','width="959"'),'utf8')
        c,_=self.profile();self.assertIn('generated_canvas',{e['code'] for e in c.errors})
    def test_runtime_wave_drift_rejected(self):
        c,approved=self.profile()
        self.mutate('game/data/content.json',lambda d:d['levels'][0]['waves'][0]['spawns'][0].update(at_tick=77))
        c.check_new_game(approved,True,None); self.assertIn('content_drift',{e['code'] for e in c.errors})

if __name__=='__main__': unittest.main()
