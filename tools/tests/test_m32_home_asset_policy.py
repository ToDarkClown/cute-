"""Negative controls mutate an in-memory copy only; working art files are read-only."""
import copy,json,sys,unittest
from pathlib import Path
TOOLS=Path(__file__).resolve().parents[1]
sys.path.insert(0,str(TOOLS))
from m32_home_asset_policy import registration
ROOT=TOOLS.parent
class M32HomeApproval(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.manifest=json.loads((TOOLS/"policy_m32_isolated_homes.json").read_text("utf8"))
    def reject(self,change):
        v=copy.deepcopy(self.manifest);change(v)
        allowed,errors=registration(ROOT,v)
        self.assertTrue(errors);self.assertEqual(allowed,{})
    def test_exact_scope(self):
        allowed,errors=registration(ROOT)
        self.assertEqual(errors,[]);self.assertEqual(len(allowed),124)
        self.assertTrue(all(k.startswith("tests/m32_home_art/") and k.endswith(".png") for k in allowed))
    def test_missing_id(self):self.reject(lambda v:v["skins"].pop())
    def test_insert_foreign_skin(self):self.reject(lambda v:v["skins"].append(dict(v["skins"][0],id="alien")))
    def test_reregister_source_or_image(self):self.reject(lambda v:v["skins"][0]["directions"].update(north="0"*64))
    def test_wrong_body_reference(self):self.reject(lambda v:v.update(prior_whole_house_sizes_sha256="0"*64))
    def test_moved_sill(self):self.reject(lambda v:v["skins"][0].update(anchors_sha256="0"*64))
    def test_replacing_formal_path(self):self.reject(lambda v:v["skins"][0].update(directory="assets/garden_guard_s5"))
    def test_moved_source_archive(self):self.reject(lambda v:v.update(source_archive="game/source.zip"))
if __name__=="__main__":unittest.main()
