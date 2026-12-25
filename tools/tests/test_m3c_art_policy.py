"""Independent negative gates; never edit the user's working art to test corruption."""
import copy,hashlib,json,sys,unittest
from pathlib import Path
from unittest.mock import patch
TOOLS=Path(__file__).resolve().parents[1];sys.path.insert(0,str(TOOLS))
import m3c_art_policy as P
ROOT=TOOLS.parent
class M3CAssetGate(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.index=json.loads((ROOT/"game"/P.BASE/"index.json").read_text("utf8"))
        cls.ledger=json.loads((ROOT/"design/garden-guard/m3c-art/m3c-image-evidence.json").read_text("utf8"))
    def rejects(self,change):
        fake=copy.deepcopy(self.index);change(fake);a,e=P.registration(ROOT,index_override=fake)
        self.assertEqual(a,{});self.assertTrue(e)
    def test_exact_scope(self):
        a,e=P.registration(ROOT);self.assertEqual(e,[]);self.assertEqual(len(a),P.COUNT)
        self.assertTrue(all(k.startswith("tests/m3c_art/") for k in a))
        self.assertFalse(any("anim_" in k or "/1x/" in k for k in a))
    def test_deny_duplicate_frame(self):
        self.rejects(lambda x:x["assets"].update({"02_spawn/anim_warn_pulse/frame_01":{}}))
    def test_deny_wrong_scope(self):
        self.rejects(lambda x:x.update(scope="formal"))
        for s in ["00_aa/foo","01_treasure/../formal","01_treasure/X","C:/work","res://assets/x","02_spawn/x.png","10_preview/composite"]:
            self.assertFalse(P.valid_id(s))
    def test_deny_incorrect_shape_or_uid(self):
        k=next(k for k in self.index["assets"] if k.endswith("_sheet"))
        self.rejects(lambda x:x["assets"][k].update(frames=1))
        self.rejects(lambda x:x["assets"][k].update(uid="frame_01"))
    def test_deny_replaced_png(self):
        original=P.exact_file;seen=[]
        class Corrupt:
            def read_bytes(self):return b"not the delivered PNG"
        def replace(folder,p):
            if p=="02_spawn/spawn_dir_marker.png" and str(folder).replace("\\","/").endswith("tests/m3c_art"):
                seen.append(p);return Corrupt()
            return original(folder,p)
        with patch.object(P,"exact_file",side_effect=replace):
            a,e=P.registration(ROOT)
        self.assertEqual(len(seen),1);self.assertEqual(a,{});self.assertTrue(any("differs" in issue for issue in e))
    def test_true_frames_and_review(self):
        s=self.ledger["summary"];self.assertEqual((s["records"],s["unique_legacy_ids"],s["sheet_count"],s["verified_visible_equivalent_frames"]),(537,325,29,220))
        frames=[x for x in self.ledger["rows"] if x.get("sheet_key")];self.assertEqual(len(frames),220)
        self.assertTrue(all(x["sheet_key"] in self.index["assets"] and x["lookup"] not in self.index["assets"] for x in frames))
        f=self.index["assets"];self.assertEqual(f["09_effects/fx_break_dust_sheet"]["width"]//6,160);self.assertEqual(f["09_effects/fx_coin_glint_sheet"]["width"]//8,96)
if __name__=="__main__":unittest.main()
