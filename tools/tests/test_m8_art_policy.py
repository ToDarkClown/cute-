"""M8 registration fault injection. Never mutate delivered PNG or the provenance archive."""
import copy,json,sys,unittest
from pathlib import Path
from unittest.mock import patch
TOOLS=Path(__file__).resolve().parents[1]
sys.path.insert(0,str(TOOLS))
import m8_art_policy as policy
import m8_asset_guard as launcher
ROOT=TOOLS.parent

class M8TrialAssetApproval(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.manifest=json.loads((ROOT/"game"/policy.BASE/"manifest.json").read_bytes())
        cls.images=ROOT/"game"/policy.BASE
        cls.image=cls.images/"bell_duet_1_idle.png"
    def rejected(self,change):
        fake=copy.deepcopy(self.manifest);change(fake)
        accepted,issues=policy.registration(ROOT,manifest_override=fake)
        self.assertEqual(accepted,{});self.assertTrue(issues)
    def test_exact_isolated_scope(self):
        accepted,issues=policy.registration(ROOT)
        self.assertEqual(issues,[]);self.assertEqual(len(accepted),96)
        self.assertTrue(all(p.startswith(policy.BASE) and p.endswith(".png") for p in accepted))
        self.assertEqual(launcher.verify(ROOT)["verified_atlases"],96)
    def test_refuse_foreign_or_escape_paths(self):
        for target in ("res://assets/guard.png","res://../tmp/injected.png","D:/original.png","res://tests/m8_forms/other.png"):
            with self.subTest(target=target):
                self.rejected(lambda m:m["forms"]["bell_duet:1"]["clips"]["idle"].update(path=target))
    def test_refuse_missing_form_or_changed_hash(self):
        self.rejected(lambda m:m["forms"].pop("bell_duet:1"))
        self.rejected(lambda m:m["forms"]["bell_duet:1"]["clips"]["idle"].update(sha256="0"*64))
    def test_refuse_missing_actual_image(self):
        original=Path.is_file
        image=self.image
        with patch.object(Path,"is_file",lambda p:False if p==image else original(p)):
            accepted,issues=policy.registration(ROOT)
            self.assertEqual(accepted,{});self.assertTrue(issues)
            with self.assertRaises(launcher.AssetGuardError):launcher.verify(ROOT)
    def test_refuse_tampered_image(self):
        original=Path.read_bytes
        image=self.image
        with patch.object(Path,"read_bytes",lambda p:b"tampered PNG" if p==image else original(p)):
            accepted,issues=policy.registration(ROOT)
            self.assertEqual(accepted,{});self.assertTrue(issues)
            with self.assertRaises(launcher.AssetGuardError):launcher.verify(ROOT)
    def test_refuse_tampered_provenance(self):
        original=Path.read_bytes
        receipt=ROOT/policy.ARCHIVE/"manifest.json"
        with patch.object(Path,"read_bytes",lambda p:b"modified receipt" if p==receipt else original(p)):
            accepted,issues=policy.registration(ROOT)
            self.assertEqual(accepted,{});self.assertTrue(issues)
    def test_refuse_matching_forged_runtime_manifest(self):
        original=Path.read_bytes
        runtime=self.images/"manifest.json"
        fake=copy.deepcopy(self.manifest)
        fake["forms"]["bell_duet:1"]["clips"]["idle"]["sha256"]="0"*64
        with patch.object(Path,"read_bytes",lambda p:launcher.canonical(fake) if p==runtime else original(p)):
            accepted,issues=policy.registration(ROOT)
            self.assertEqual(accepted,{});self.assertTrue(issues)
            with self.assertRaises(launcher.AssetGuardError):launcher.verify(ROOT)

if __name__=="__main__":unittest.main()
