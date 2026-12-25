"""Native-independent terminology checks for current Q presentation; no new combat model."""
import hashlib,json,sys,unittest
from pathlib import Path
from tempfile import TemporaryDirectory
sys.path.insert(0,str(Path(__file__).resolve().parents[1]))
import m45_effective as stable,m45_target_words as words,m45_review
from m45_contract import FROZEN,digest,canonical
from m45_generate import versions

class TargetNames(unittest.TestCase):
    def test_actual_axis_and_inverse_indices(self):
        for a,b,expected in [(46,58,["左筐","右筐"]),(26,76,["右筐","左筐"]),(4,109,["上筐","下筐"]),(109,4,["下筐","上筐"]),(17,33,["左筐","右筐"])]:
            self.assertEqual(words.basket_names(a,b),expected)
    def test_twelve_real_candidates_legacy_and_default_projection(self):
        studio=m45_review.Studio()
        try:
            for q in ("Q04","Q06","Q20","Q22"):
                for item in studio.openset(q)["top"]:
                    c=item["raw"];path=FROZEN/(c["id"]+".json");raw=path.read_bytes()
                    for original in (False,True):
                        old=stable.project_candidate(c,original_range=original)
                        new=words.project_candidate(c,original,False)
                        self.assertEqual(old["native"],new["native"])
                        self.assertEqual(old["wave"],new["wave"])
                        self.assertEqual(new["presentation"]["legacy_effective_id"],old["effective_id"])
                        self.assertEqual(new["effective_id"],digest({k:v for k,v in new.items() if k!="effective_id"}))
                        self.assertEqual(studio.effective(c,original,True),old)
                        self.assertEqual(studio.effective(c,original),new)
                        if not original:self.assertEqual(item["effective"],new)
                        by_id={r["id"]:r for r in new["presentation"]["targets"]}
                        v=words.view_as_candidate(c,new)
                        for m in v["goal"]["special"]["markers"]:self.assertEqual(m["label"],by_id[m["id"]]["label"])
                        if q in ("Q04","Q22"):
                            for r in v["wave"]["special"]["source_target_spec"]:
                                self.assertEqual(r["name"],by_id[r["id"]]["name"]);self.assertEqual(r["route"],by_id[r["id"]]["route"])
                                self.assertIn("号窝",r["name"])
                        else:
                            for r in v["scene"]["home"]["targets"]:self.assertEqual(r["label"],by_id[r["id"]]["name"])
                        with TemporaryDirectory() as td:
                            sha=words.write_snapshot(c,td,original);rec=(Path(td)/"effective.json").read_bytes()
                            self.assertEqual(hashlib.sha256(rec).hexdigest(),sha)
                            self.assertEqual(rec,canonical(new))
                    self.assertEqual(path.read_bytes(),raw)
                    if q in ("Q20","Q22"):self.assertEqual(versions(q),c["versions"])
        finally:studio.worker.shutdown()
if __name__=="__main__":unittest.main()
