"""The S7 postimages must still prove the older independent approvals."""
import json
from pathlib import Path
import shutil
import sys
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
from check_s5 import S5Checker
from reviewed_s7_content import AMENDMENTS, NEW, OLD, matches_receipt


class ContentReceipts(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        policy = json.loads((ROOT / "tools/policy_garden_guard_s5_guardian_refresh.json").read_bytes())
        cls.frozen = {k: v["sha256"] for k, v in policy["replacements"].items()}
        cls.frozen.update(policy["runtime_data"])

    def test_both_checkout_styles_and_exact_ancestor(self):
        self.assertEqual(set(AMENDMENTS), {
            "game/data/content.json", "game/data/s5_rules.json", "game/data/s5_balance_v2.json",
        })
        for path in AMENDMENTS:
            with self.subTest(path=path):
                lf = (ROOT / path).read_bytes().replace(b"\r\n", b"\n")
                self.assertTrue(matches_receipt(path, lf, self.frozen[path]))
                self.assertTrue(matches_receipt(path, lf.replace(b"\n", b"\r\n"), self.frozen[path]))
                self.assertFalse(matches_receipt(path, lf, "0" * 64))
                self.assertFalse(matches_receipt(path, lf.replace(b"\n", b"\r\n", 1), self.frozen[path]))
                self.assertFalse(matches_receipt(path, lf + b"\n", self.frozen[path]))
                self.assertFalse(matches_receipt(path, lf.replace(NEW, OLD, 1), self.frozen[path]))
                self.assertFalse(matches_receipt(path, lf.replace(NEW, OLD), self.frozen[path]))

    def test_extra_gameplay_change_or_reverted_block(self):
        path = "game/data/s5_balance_v2.json"
        raw = (ROOT / path).read_bytes()
        for changed in (
            raw.replace(b'"bigmouth_capacity": 1', b'"bigmouth_capacity": 2'),
            raw.replace(b'double_block', b'triple_block'),
            raw[:raw.index(b'  "single_block_rules":')] + raw[raw.index(b'  "date":'):],
        ):
            self.assertNotEqual(raw, changed)
            self.assertFalse(matches_receipt(path, changed, self.frozen[path]))

    def test_unrelated_frozen_file_stays_byte_exact(self):
        path = "game/data/s5_hat_fit.json"
        raw = (ROOT / path).read_bytes()
        self.assertTrue(matches_receipt(path, raw, self.frozen[path]))
        self.assertFalse(matches_receipt(path, raw + b" ", self.frozen[path]))

    def test_escort_source_and_runtime_tampering(self):
        with tempfile.TemporaryDirectory() as scratch:
            root = Path(scratch)
            policy = "tools/policy_garden_guard_s7_2b.json"
            images = json.loads((ROOT / policy).read_bytes())["images"]
            self.assertEqual(len(images), 3)
            paths = [policy] + [p for row in images for p in (row["source"], "game/" + row["target"][6:])]
            for rel in paths:
                (root / rel).parent.mkdir(parents=True, exist_ok=True)
                shutil.copyfile(ROOT / rel, root / rel)
            checker = S5Checker(root)
            checker.check_s7_2b_art({})
            self.assertFalse(checker.errors)
            for row in images:
                if row["target"].endswith(".svg"):
                    (root / row["source"]).write_bytes(b"altered")
                    target = root / "game" / row["target"][6:]
                    target.write_bytes(target.read_bytes() + b"\n")
            checker = S5Checker(root)
            checker.check_s7_2b_art({})
            self.assertCountEqual([e["code"] for e in checker.errors], ["s7_2b_source", "s7_2b_hash"] * 2)


if __name__ == "__main__":
    unittest.main()
