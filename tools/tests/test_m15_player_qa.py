"""Pure filesystem tests for the M15 native observer's import boundary; never run Godot."""
import hashlib,json,sys,tempfile,unittest
from pathlib import Path
from unittest.mock import patch
sys.path.insert(0,str(Path(__file__).resolve().parents[1]))
import m15_player_qa as qa

class NativeObserverInputs(unittest.TestCase):
    def setUp(self):
        self.tmp=tempfile.TemporaryDirectory();self.addCleanup(self.tmp.cleanup)
        self.root=Path(self.tmp.name).resolve()
        self.patch=patch.object(qa,'BASE',self.root);self.patch.start();self.addCleanup(self.patch.stop)
        self.id='m15-player-course-'+'a'*32
        self.r=self.root/self.id;self.bank=self.r/'appdata/GardenGuard/players/slot-main/state.a'
        self.bank.parent.mkdir(parents=True);self.bank.write_bytes(b'synthetic-matrix-only')
        self.v={'ok':True,'case':'course','namespace':'GardenGuard','banks_after':{'state.a':qa.sha(self.bank)}}
        self.update()
    def update(self):
        (self.r/'verdict.json').write_text(json.dumps(self.v),'utf8')
    def test_cold_input_is_exact_passed_formal_receipt(self):
        run,folder,v=qa.prior('resume',self.id)
        self.assertEqual((run,folder,v),(self.r,self.r/'appdata/GardenGuard',self.v))
    def test_rejects_other_namespaces_paths_missing_and_wrong_step(self):
        for key in (str(self.r),'../../real','m14-native-course-'+'a'*32,self.id+'/state.a',None):
            with self.subTest(key=key),self.assertRaises(ValueError):qa.prior('resume',key)
        with self.assertRaises(ValueError):qa.prior('after-switch',self.id)
        self.v['namespace']='GardenGuardCandidateM14';self.update()
        with self.assertRaises(ValueError):qa.prior('resume',self.id)
    def test_rejects_failed_tampered_or_empty_banks(self):
        self.bank.write_bytes(b'not the tested state')
        with self.assertRaises(ValueError):qa.prior('resume',self.id)
        self.v['banks_after']={};self.update()
        with self.assertRaises(ValueError):qa.prior('resume',self.id)
        self.v['ok']=False;self.update()
        with self.assertRaises(ValueError):qa.prior('resume',self.id)
    def test_rejects_alternate_files_even_if_receipt_claims_them(self):
        self.v['banks_after']={'../other':hashlib.sha256(b'anything').hexdigest()};self.update()
        with self.assertRaises(ValueError):qa.prior('resume',self.id)
if __name__=='__main__':unittest.main()
