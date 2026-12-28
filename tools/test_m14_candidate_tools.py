"""Offline regressions for the candidate launcher/packing boundaries (no Godot or user profile)."""
import hashlib,json,os,struct,tempfile,unittest
from pathlib import Path
from unittest.mock import patch
import m14_pck_inventory as pack
import play_m14 as launch
def fixture(where,files):
    body=bytearray();table=bytearray();base=112
    for n,d in files.items():
        b=n.encode();b+=b'\0'*(-len(b)%4)
        table+=struct.pack('<I',len(b))+b+struct.pack('<QQ16sI',len(body),len(d),hashlib.md5(d,usedforsecurity=False).digest(),0)
        body+=d;body+=b'\0'*(-len(body)%16)
    h=struct.pack('<4s5I2Q',b'GDPC',4,4,7,2,2,base,len(body)+base)
    where.write_bytes(h+b'\0'*(base-len(h))+body+struct.pack('<I',len(files))+table)
def spec(n,data):return dict(path=n,sha256=hashlib.sha256(data).hexdigest())
class Candidate(unittest.TestCase):
    def test_new_slot_and_resume_preserve_prior(self):
        with tempfile.TemporaryDirectory() as t:
            b=Path(t);s1=launch.new_slot(b);s2=launch.new_slot(b)
            self.assertNotEqual(s1,s2);self.assertEqual((s1/launch.MARK).read_text(),launch.NAMESPACE)
            launch.write_json(b/'current.json',dict(schema='gg.m14.dev-pointer/1',profile=s1.name))
            self.assertEqual(launch.current(b),s1)
            self.assertFalse(list(s2.glob('state.*')))
    def test_engine_errors_and_continue_pointer(self):
        from check_assets import engine_errors
        for code,raw,expected in [
            (0,'Godot Engine v4.7.2',True),
            (0,'ERROR: Failed to read the root certificate store.',True),
            (0,'SCRIPT ERROR: Invalid call',False),
            (0,'ERROR: Resource missing',False),
            (1,'',False)]:
            errors,notes=engine_errors(raw)
            self.assertIs(launch.normal_exit(code,errors),expected)
    def test_reject_external_pointer(self):
        with tempfile.TemporaryDirectory() as t:
            b=Path(t);launch.write_json(b/'current.json',dict(schema='gg.m14.dev-pointer/1',profile='../GardenGuardS1'))
            with self.assertRaises(ValueError):launch.current(b)
    def test_four_new_directories_and_scrub_env(self):
        with tempfile.TemporaryDirectory() as t,patch.dict(os.environ,{'GG_M14_PROFILE_ROOT':'dont-read','M14_PERF_RENDER':'bad'}):
            b=Path(t);env=launch.isolated(b)
            paths={Path(env[k]) for k in ('APPDATA','LOCALAPPDATA','TEMP','TMP')}
            self.assertEqual(len(paths),4);self.assertTrue(all(x.parent==b and x.is_dir() for x in paths))
            self.assertNotIn('GG_M14_PROFILE_ROOT',env);self.assertNotIn('M14_PERF_RENDER',env)
            with self.assertRaises(FileExistsError):launch.isolated(b)
    def test_numeric_level_boundaries(self):
        for s,t in [('1','G001'),('g300','G300'),('G009','G009')]:self.assertEqual(launch.gid(s),t)
        for k in ['0','301','../123','Ｇ001']:self.assertRaises(Exception,launch.gid,k)
    def test_positive_remap_and_negative_leaks(self):
        with tempfile.TemporaryDirectory() as t:
            p=Path(t)/'internal.pck';f={'project.binary':b'GG','scenes/main.tscn.remap':b'[remap]\npath="res://.godot/exported/x.scn"\n','.godot/exported/x.scn':b'zzz','data/m14/levels/G001.map.bin':b'foo'}
            wh=[spec('scenes/main.tscn',b'original'),spec('data/m14/levels/G001.map.bin',b'foo')]
            fixture(p,f);self.assertTrue(pack.audit(p,wh)['ok'])
            for bad in ['tests/x.gdc','scripts/card_pack/card_preview.gdc','tools/test.gd.remap','assets/audio/music/sweet_shade_in_summer_noon.mp3.import','arbitrary.jpeg']:
                fixture(p,f|{bad:b'bad'});self.assertFalse(pack.audit(p,wh)['ok'],bad)
            g=dict(f);g.pop('.godot/exported/x.scn');fixture(p,g);self.assertFalse(pack.audit(p,wh)['ok'])
    def test_detects_corrupt_plain_pck(self):
        with tempfile.TemporaryDirectory() as t:
            p=Path(t)/'internal.pck';fixture(p,{'data/a.bin':b'a'});v=bytearray(p.read_bytes());v[112]=4;p.write_bytes(v)
            self.assertRaises(ValueError,pack.directory,p)
if __name__=='__main__':unittest.main()
