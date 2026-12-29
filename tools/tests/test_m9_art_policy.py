import sys,tempfile,unittest,shutil
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parents[1]))
import m9_art_policy as policy

ROOT=Path(__file__).resolve().parents[2]

class M9TrialFireRegistration(unittest.TestCase):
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
    def test_only_two_reviewed_generator_identities(self):
        b=self.src.read_bytes()
        if policy.sha256(b).hexdigest()==policy.SOURCE_HASH:b=b[:-1]
        self.assertEqual(policy.sha256(b).hexdigest(),policy.MERGED_SOURCE_HASH)
        for good in (b,b+b"\n"):
            self.src.write_bytes(good)
            self.assertEqual(policy.registration(self.root),({policy.REL:policy.ART_HASH},[]))
        for bad in (b+b"\n\n",b.replace(b"\n",b"\r\n"),b[:-1],b+b" "):
            self.src.write_bytes(bad)
            a,e=policy.registration(self.root);self.assertFalse(a);self.assertTrue(e)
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
