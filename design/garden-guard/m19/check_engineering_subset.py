"""Read-only driver of existing pure Python suites and M19 mutation cases; no engine."""
from pathlib import Path
import json,os,shutil,subprocess,sys,unittest,tempfile,time
R=Path(__file__).resolve().parents[3];D=Path(__file__).parent
sys.path[:0]=[str(R/'tools'),str(R/'tools/tests')]
import m19_player_delta as m
from m19_acceptance import new_run,isolation,write,identity
class M19Exact(unittest.TestCase):
    def test_explicit_roster(self):
        s=set('scripts/garden_guard/m19/'+k+'.gd' for k in 'album_marks card_face collection_book collection_navigation honor_book honor_components honor_illustration honor_index honor_model honors'.split())|{'scripts/card_pack/m19_pack_notes.gd','scripts/card_pack/m19_pack_view.gd'}
        a=set('assets/garden_guard/m19_album/'+k+'.svg' for k in 'field_note garden_back glasshouse herbarium linen_folio rose_theatre sun_observatory'.split())
        d=m.facts();self.assertEqual(set(d['inputs']),s|a|{k+'.uid' for k in s}|{k+'.import' for k in a});self.assertEqual(len(d['imports']),7)
    def test_mutated_signed_image_refused(self):
        with tempfile.TemporaryDirectory() as tmp:
            r=Path(tmp);shutil.copytree(R/m.ART,r/m.ART)
            for n in m.IMAGES:
                f=r/'game'/n;f.parent.mkdir(parents=True,exist_ok=True);shutil.copyfile(R/'game'/n,f)
            self.assertEqual(m.art_registration(r)[1],[])
            f=r/'game'/m.IMAGES[0];f.write_bytes(f.read_bytes()+b' ')
            self.assertTrue(m.art_registration(r)[1])
    def test_source_roster_never_drops_historical(self):
        d=m.facts()
        with tempfile.TemporaryDirectory() as tmp:
            root=Path(tmp);self.assertEqual(m.extend_names(root,['named-old.gd']),['named-old.gd'])
        with self.assertRaises(ValueError):m.extend_names(R,[next(iter(d['inputs']))])
    def test_no_project_metadata_in_new_inputs(self):
        from m14_pck_inventory import forbidden
        for path in m.facts()['inputs']:
            self.assertFalse(forbidden(path));self.assertFalse(path.startswith(('data/','tests/','tools/','design/','assets/audio')))
def main():
    stage=new_run('python-subset');env,paths=isolation(stage);before=identity();beg=time.monotonic()
    modules=['test_m15_player_inputs','test_m15_formal_gate','test_m15_music_preset','test_m16_player_delta','test_m16r_player_delta','test_license_registry','test_s5_balance_data']
    with (stage/'test.log').open('wb') as f:
        cmd=[sys.executable,'-B','-X','utf8',str(Path(__file__).resolve()),'--execute',*modules]
        result=subprocess.run(cmd,cwd=R,env=env,stderr=subprocess.STDOUT,stdout=f,timeout=300)
    d=identity()
    write(stage/'python-regression.json',dict(scope='M19 exact registrations / anti-tamper + 7 related existing pure Python unittest modules, not complete discovery',returncode=result.returncode,modules=modules,source_before=before['source'],source_after=d['source'],seconds=time.monotonic()-beg,isolation=paths));print(stage,result.returncode);return result.returncode
if __name__=='__main__':
    if sys.argv[1:2]==['--execute']:
        alltests=unittest.TestSuite([unittest.defaultTestLoader.loadTestsFromTestCase(M19Exact),unittest.defaultTestLoader.loadTestsFromNames(sys.argv[2:])])
        raise SystemExit(not unittest.TextTestRunner(verbosity=2).run(alltests).wasSuccessful())
    raise SystemExit(main())
