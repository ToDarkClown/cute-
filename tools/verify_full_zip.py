"""Unpack the final full ZIP and run fresh/S1-migration checks from its EXE."""
import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import time
import zipfile
from check_assets import engine_errors

ROOT=Path(__file__).resolve().parents[1]
def sha(path):return hashlib.sha256(path.read_bytes()).hexdigest()
def main():
    archive=ROOT/'builds/garden_guard_full_windows.zip'
    directory=ROOT/'tmp'/('full_zip_verify_'+str(time.time_ns()));directory.mkdir()
    with zipfile.ZipFile(archive) as z:
        assert z.testzip() is None
        for entry in z.infolist():
            target=(directory/entry.filename).resolve()
            assert target.is_relative_to(directory.resolve()),entry.filename
        z.extractall(directory)
    binary=directory/'garden_guard_full/GardenGuard.exe'
    version=json.loads((binary.parent/'version.json').read_text('utf8'))
    for name,digest in version['files'].items():assert sha(binary.parent/name)==digest
    runs=[]
    for case in ['fresh','s1_migration']:
        env=dict(os.environ)
        for key in ['APPDATA','LOCALAPPDATA']:
            target=directory/case/key.lower();target.mkdir(parents=True);env[key]=str(target)
        save=Path(env['APPDATA'])/'GardenGuardS1/test_garden_guard/save.json'
        if case=='s1_migration':
            save.parent.mkdir(parents=True);shutil.copyfile(ROOT/'tools/tests/s1_active_save.json',save)
            previous=json.loads(save.read_text('utf8'))
        log=directory/(case+'.log')
        result=subprocess.run([str(binary),'--log-file',str(log),'--','--test-user','--smoke-test'],cwd=binary.parent,env=env,capture_output=True,text=True,encoding='utf8',errors='replace',timeout=40)
        fatal,notes=engine_errors(result.stdout+result.stderr+log.read_text('utf8'))
        assert result.returncode==0 and not fatal,(case,fatal)
        state=json.loads(save.read_text('utf8'));assert state['schema_version']==2 and state['save_sequence']>=2
        record={'case':case,'ok':True,'schema_version':2,'save_sequence':state['save_sequence'],'environment_notes':list(dict.fromkeys(notes))}
        if case=='s1_migration':
            assert (save.parent/'save.s1-original.json').is_file()
            assert json.loads((save.parent/'save.s1-original.json').read_text('utf8'))==previous
            assert state['battle']['tick']==previous['battle']['tick'] and state['profile']['supply']==previous['profile']['supply']
            record.update(original_s1_preserved=True,battle_tick_preserved=state['battle']['tick'],supply_preserved=True)
        runs.append(record)
    report={'ok':True,'stage':'S2','version':'1.0.0','zip':archive.name,'zip_sha256':sha(archive),'bytes':archive.stat().st_size,'crc_valid':True,'extracted_binary_hashes_valid':True,'source_independent':True,'runs':runs,'scope':'this Windows computer only; no user S2 approval inferred'}
    for output in [ROOT/'builds/garden_guard_full_windows.verification.json',ROOT/'design/garden-guard/validation/s2_archive_checks.json']:
        output.write_text(json.dumps(report,ensure_ascii=False,indent=2),'utf8')
    print(json.dumps(report,ensure_ascii=False,indent=2))

if __name__=='__main__':main()
