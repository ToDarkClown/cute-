"""Second-batch backend/registry integration without Godot, production saves or Gemini UI."""
import argparse
import hashlib
import json
import sys
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

sys.path.insert(0,str(Path(__file__).resolve().parents[1]))
import m45_contract as c
import m45_review as review
import play_m45 as play

EXPECTED={"Q04":"counterraid","Q05":"sluice","Q06":"dual","Q07":"escort","Q08":"boss"}

class SecondRegistryTests(unittest.TestCase):
    def setUp(self):
        self.index=json.loads((c.FROZEN/"index.json").read_text(encoding="utf8"))
        self.studio=review.Studio()
        self.addCleanup(self.studio.worker.shutdown)

    def test_registry_and_backends_use_same_24_real_files(self):
        self.assertEqual(set(self.index["briefs"]),set(c.HISTORICAL_BRIEFS))
        self.assertEqual(set(self.studio.keys()),set(c.BRIEFS))
        self.assertEqual(len(self.index["files"]),24)
        all_hashes=set()
        for q,info in sorted(self.index["briefs"].items()):
            with self.subTest(q=q):
                self.assertEqual(set(info["top"]),{q+"-"+x for x in "ABC"})
                self.assertIn(info["recommended"],info["top"])
                res=self.studio.openset(q)
                self.assertTrue(res["frozen"]);self.assertEqual(len(res["top"]),3)
                self.assertEqual(play.choose(argparse.Namespace(sample=q,candidate_file=None)).name,self.index["files"][info["recommended"]])
                for rank in res["top"]:
                    doc=rank["raw"];self.assertTrue(c.verify(doc));self.assertTrue(rank["data"]["view_only"])
                    raw=play.choose(argparse.Namespace(sample=doc["id"],candidate_file=None)).read_bytes()
                    self.assertEqual(json.loads(raw),doc)
                    all_hashes.add(hashlib.sha256(raw).hexdigest())
                    self.assertEqual(doc["qid"],q)
                    if q in EXPECTED:
                        sp=doc["goal"]["special"]
                        self.assertEqual(sp["kind"],EXPECTED[q])
                        for field in ("markers","paths","events"):self.assertIsInstance(sp[field],list)
                        self.assertTrue(sp["markers"])
                        for m in sp["markers"]:
                            self.assertTrue(all(k in m for k in ("id","type","cell","label")))
                            self.assertIs(type(m["cell"]),int)
                            self.assertGreaterEqual(m["cell"],0);self.assertLess(m["cell"],120)
                        self.assertEqual(len({m["id"] for m in sp["markers"]}),len(sp["markers"]))
        self.assertEqual(len(all_hashes),24)

    def test_saved_and_restored_special_map_uses_playable_slug(self):
        with tempfile.TemporaryDirectory(prefix="m45-api-test-") as tmp, patch.object(review,"SAVES",Path(tmp)), patch.object(review,"ROOT",Path(tmp).parent):
            for q in EXPECTED:
                item=self.studio.openset(q)["top"][0]
                saved=self.studio.save(item["key"])
                self.assertTrue(saved["play"])
                self.assertTrue(saved["slug"].startswith(q+"-"))
                restored=self.studio.restore(saved["slug"])
                self.assertEqual(restored["data"],item["data"])
                self.assertEqual(restored["key"],item["key"])

    def test_rejects_unregistered_and_unsafe_keys(self):
        for key in ("Q31","Q04-D","../Q04-A","Q04-A/../../Q01-A"):
            with self.subTest(key=key):
                with self.assertRaises(ValueError):play.choose(argparse.Namespace(sample=key,candidate_file=None))
        with self.assertRaises(ValueError):self.studio.openset("Q31")

if __name__=="__main__":unittest.main()
