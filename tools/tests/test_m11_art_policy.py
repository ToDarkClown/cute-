import sys,tempfile,unittest,shutil
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parents[1]))
from m11_art_policy import registration,HASH,ART,WAV
ROOT=Path(__file__).resolve().parents[2]
class M11TrialPolicy(unittest.TestCase):
    def test_exact(self):
        images,errors,clips=registration(ROOT)
        self.assertEqual(set(images),{ART});self.assertEqual(errors,[]);self.assertEqual(clips,31)
    def fixture(self,d):
        root=Path(d)
        for name in HASH:
            dest=root/"game"/name
            dest.parent.mkdir(parents=True,exist_ok=True)
            shutil.copyfile(ROOT/"game"/name,dest)
        return root
    def test_tampered_atlas(self):
        with tempfile.TemporaryDirectory() as d:
            root=self.fixture(d);p=root/"game"/ART;p.write_bytes(p.read_bytes()+b" ")
            self.assertTrue(registration(root)[1])
    def test_tampered_audio(self):
        with tempfile.TemporaryDirectory() as d:
            root=self.fixture(d);p=root/"game"/WAV;p.write_bytes(p.read_bytes()+b" ")
            self.assertTrue(registration(root)[1])
    def test_missing_audio(self):
        with tempfile.TemporaryDirectory() as d:
            root=self.fixture(d);(root/"game"/WAV).unlink()
            self.assertTrue(registration(root)[1])
    def test_legacy_absent(self):
        with tempfile.TemporaryDirectory() as d:self.assertEqual(registration(d),({},[],0))
