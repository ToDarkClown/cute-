"""Exact offline generation-only promotion. No game or player store is opened."""
import json,shutil,sys,tempfile,unittest
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parents[1]))
import build_asset_registry as r

class BuildSourceReceipt(unittest.TestCase):
    def setUp(self):
        self.temp=tempfile.TemporaryDirectory(prefix='m20-build-source-')
        self.addCleanup(self.temp.cleanup);self.root=Path(self.temp.name)
        self.files=['game/assets/'+r.BUILD_REL,'game/export_presets.cfg','tools/build_s7_lobby_art.py','tools/policy_garden_guard_s5_cabinet_art.json','tools/policy_garden_guard_s7_lobby.json']
        for key in self.files:
            p=self.root/key;p.parent.mkdir(parents=True,exist_ok=True);shutil.copyfile(r.ROOT/key,p)

    def mutate(self,key,a,b):
        p=self.root/self.files[key];txt=p.read_text('utf-8-sig');self.assertIn(a,txt)
        p.write_text(txt.replace(a,b),encoding='utf-8')

    def passes(self):
        return r.confirmed_build_input(self.root,r.BUILD_REL)

    def test_actual_original_only_not_an_extension_allowlist(self):
        self.assertTrue(self.passes());self.assertFalse(r.confirmed_build_input(self.root,'another/path/result_blank.png'))
        self.assertFalse(r.confirmed_build_input(self.root,'garden_guard/s5_fruit_kit/other.png'))

    def test_changed_or_missing_source_does_not_pass(self):
        p=self.root/self.files[0];p.write_bytes(p.read_bytes()+b'x');self.assertFalse(self.passes())
        p.unlink();self.assertFalse(self.passes())

    def test_comment_and_uncalled_recipe_do_not_pass(self):
        p=self.root/self.files[2];old=p.read_text('utf-8');p.write_text('def cabinet(name):\n    pass # read(ASSETS / "'+r.BUILD_REL+'")\ncabinet("fruit")\n',encoding="utf-8")
        self.assertFalse(self.passes());p.write_text(old.replace('cabinet("fruit"','cabinet("other"'),encoding='utf-8');self.assertFalse(self.passes())

    def test_missing_exclusion_or_readded_positive_fails(self):
        p=self.root/self.files[1];old=p.read_text('utf-8');self.mutate(1,'assets/'+r.BUILD_REL,'assets/temp.png');self.assertFalse(self.passes())
        p.write_text(old+'\nexport_files=PackedStringArray("res://assets/'+r.BUILD_REL+'")\n',encoding='utf-8');self.assertFalse(self.passes())

    def test_approval_and_actual_lobby_provenance_are_independent(self):
        self.mutate(3,'"approved"','"withdrawn"');self.assertFalse(self.passes())
        shutil.copyfile(r.ROOT/self.files[3],self.root/self.files[3]);self.mutate(4,r.BUILD_SHA,'0'*64);self.assertFalse(self.passes())
