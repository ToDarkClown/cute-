import sys,tempfile,unittest,shutil
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parents[1]))
import m10_badges_art_policy as policy

ROOT=Path(__file__).resolve().parents[2]

class M10TrialBadgeRegistration(unittest.TestCase):
    def setUp(self):
        self.tmp=tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.root=Path(self.tmp.name)
        self.dest=self.root/"game"/policy.REL
        self.dest.parent.mkdir(parents=True)
        self.src=self.root/policy.SOURCE
        self.src.parent.mkdir(parents=True)
        shutil.copy2(ROOT/"game"/policy.REL,self.dest)
        shutil.copy2(ROOT/policy.SOURCE,self.src)
    def test_exact(self):
        a,e=policy.registration(self.root)
        self.assertEqual(a,{policy.REL:policy.ART_HASH});self.assertEqual(e,[])
    def test_corrupt_art(self):
        self.dest.write_bytes(self.dest.read_bytes()+b" ")
        a,e=policy.registration(self.root);self.assertFalse(a);self.assertTrue(e)
    def test_missing_art(self):
        self.dest.unlink()
        a,e=policy.registration(self.root);self.assertFalse(a);self.assertTrue(e)
    def test_extra_art(self):
        shutil.copy2(self.dest,self.dest.parent/"extra.svg")
        a,e=policy.registration(self.root);self.assertFalse(a);self.assertTrue(e)
    def test_source_drift(self):
        self.src.write_bytes(self.src.read_bytes()+b" ")
        a,e=policy.registration(self.root);self.assertFalse(a);self.assertTrue(e)

