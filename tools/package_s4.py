"""Package the exact reviewed S4 build and run the extracted EXE independently twice."""
import json,os,shutil,subprocess,time,zipfile
from pathlib import Path
from export_s4 import sources,sha,ROOT
from run_s4_runtime import GODOT
from check_assets import engine_errors
def dump(p,v):p.parent.mkdir(parents=True,exist_ok=True);p.write_text(json.dumps(v,ensure_ascii=False,indent=2)+'\n','utf8')
def run(cmd,env,log,cwd=None):
    p=subprocess.run(cmd,env=env,cwd=cwd,capture_output=True,text=True,encoding='utf8',errors='replace',timeout=120);output=p.stdout+p.stderr;log.write_text(output,'utf8');fatal,notes=engine_errors(output);assert not p.returncode and not fatal,(cmd[0],output[-3000:]);return notes
def independent(folder,tag):
    root=ROOT/'tmp'/('s4_independent_'+tag+'_'+str(time.time_ns()));root.mkdir(parents=True);env=dict(os.environ)
    for key in ['APPDATA','LOCALAPPDATA']:
        p=root/key.lower();p.mkdir();env[key]=str(p)
    save=root/'appdata/GardenGuardS1/test_garden_guard/save.json';save.parent.mkdir(parents=True,exist_ok=True);checks={}
    for case in ['fresh','s3_migration']:
        if case=='s3_migration':original=(ROOT/'tmp/checks/s3_migration_fixture.json').read_bytes();save.write_bytes(original);before=json.loads(original)
        run([str(folder/'GardenGuard.exe'),'--log-file',str(root/(case+'.log')),'--','--smoke-test','--test-user'],env,root/(case+'_console.log'),folder)
        fatal,notes=engine_errors((root/(case+'.log')).read_text('utf8'));assert not fatal,fatal
        state=json.loads(save.read_text('utf8'));assert state['schema_version']==4 and state['save_sequence']>=2
        if case=='fresh':assert state['battle']['ruleset']=='S4' and state['battle']['level']=='L01' and state['settings']['main_speed_index']==0
        else:
            assert (save.parent/'save.s3-original.json').read_bytes()==original
            assert state['battle']==before['battle'],'S3 current scene changed while upgrading'
            for key in ['supply','cleared','unlocked','crops','decor']:assert state['profile'][key]==before['profile'][key],key
            for key in ['remaining','watered','crop_id','guardian','decor_slots']:assert state['camp'][key]==before['camp'][key],key
            assert state['camp']['materials']=={'leaf':0,'root':0,'bean':0} and not state['camp']['auto_care']
        checks[case]={'passed':True,'schema':4,'ruleset':state['battle']['ruleset'],'save_sequence':state['save_sequence'],'original_preserved':case=='s3_migration','environment_notes':notes}
    return checks
def main():
    native=ROOT/'tmp/s4_native';receipt=json.loads((native/'export_receipt.json').read_text('utf8'));assert receipt['sources']==sources(),'Source changed since export'
    for name,digest in receipt['binaries'].items():assert sha(native/name)==digest
    tests=['s4_model_test','s4_campaign_test','s4_app_test','s4_bugfix_test']
    for name in tests:
        d=json.loads((ROOT/'tmp/checks'/(name+'.json')).read_text('utf8'));assert not d['failures'],name
    asset=json.loads((ROOT/'tmp/checks/asset_check.json').read_text('utf8'));assert asset['ok'] and asset['stages']['godot']['frames']==197
    frozen={}
    for name in ['garden_guard_s1_windows.zip','garden_guard_full_windows.zip','garden_guard_s3_windows.zip']:
        p=ROOT/'builds'/name;digest=p.with_suffix('.zip.sha256').read_text('ascii').split()[0];assert sha(p)==digest;frozen[name]=digest
    for name in ['s4_python_tests.log','s4_new_python_tests.log']:assert 'OK' in (ROOT/'tmp'/name).read_text('utf8',errors='replace')
    assert 'rejected underground wrong speed' in (ROOT/'tmp/s4_engine_fault_tests.log').read_text('utf8')
    output=ROOT/'builds/garden_guard_s4';output.mkdir(parents=True,exist_ok=True)
    for name in receipt['binaries']:shutil.copyfile(native/name,output/name)
    licenses=output/'licenses';licenses.mkdir(exist_ok=True)
    shutil.copyfile(ROOT/'research/shared-assets/fonts/OFL.txt',licenses/'Noto-CJK-OFL.txt');shutil.copyfile(ROOT/'research/brown-bunny/SOURCE.md',licenses/'Brown-Bunny-source.md')
    for pattern in ['*s4.json','*s3.json']:
        for p in (ROOT/'research/garden-guard').glob(pattern):shutil.copyfile(p,licenses/p.name)
    for name in ['master_generations.json','generation_progress.json','generation_fx_and_repairs.json','generation_photos.json']:shutil.copyfile(ROOT/'research/garden-guard/s4'/name,licenses/name)
    shutil.copyfile(ROOT/'research/garden-guard/s4/README.md',licenses/'S4-image-provenance.md')
    shutil.copyfile(ROOT/'tools/policy_garden_guard_s4.json',licenses/'policy_garden_guard_s4.json')
    env=dict(os.environ)
    for key in ['APPDATA','LOCALAPPDATA']:
        p=ROOT/'tmp/s4_license'/key.lower();p.mkdir(parents=True,exist_ok=True);env[key]=str(p)
    run([GODOT,'--headless','--path',str(ROOT/'game'),'--script','res://tests/engine_licenses.gd','--',str(licenses/'Godot-and-third-party.txt')],env,ROOT/'tmp/s4_license.log')
    checks=independent(output,'prezip')
    release={'ok':True,'stage':'S4','version':'GG1.2.0-s4','binary_sha256':receipt['binaries'],'independent_exe_pck':checks,'frozen_archives':frozen,'user_experience_acceptance':False,'unverified':['Human new-player 30-second comprehension study','Second physical computer','Actual hardware sleep/resume and monitor removal','Human audio preference judgement']}
    dump(ROOT/'design/garden-guard/validation/s4_release_checks.json',release)
    for name in ['操作说明','许可与制作名单','交付报告']:shutil.copyfile(ROOT/f'design/garden-guard/S4-{name}.md',output/(name+'.md'))
    validation=output/'validation';validation.mkdir(exist_ok=True)
    for name in tests:shutil.copyfile(ROOT/'tmp/checks'/(name+'.json'),validation/(name+'.json'))
    shutil.copyfile(ROOT/'tmp/checks/asset_check.json',validation/'asset_check.json')
    # The ZIP checksum belongs outside the ZIP; never ship a stale previous
    # archive receipt inside the next archive.
    (validation/'s4_archive_checks.json').unlink(missing_ok=True)
    for p in (ROOT/'design/garden-guard/validation').glob('s4_*.json'):
        if p.name!='s4_archive_checks.json':shutil.copyfile(p,validation/p.name)
    for p in (ROOT/'tmp').glob('s4_*tests.log'):shutil.copyfile(p,validation/p.name)
    shutil.copytree(ROOT/'design/garden-guard/validation/s4_screenshots',output/'screenshots',dirs_exist_ok=True)
    shutil.copytree(ROOT/'tmp/checks/s4_bugfix_screenshots',output/'screenshots/bugfix',dirs_exist_ok=True)
    dump(output/'version.json',{'version':'1.2.0','content_version':'GG1.2.0-s4','engine':'Godot 4.7.2 Standard / GDScript / Compatibility','levels':12,'waves':57,'guardians':6,'enemy_families':7,'enemy_definitions':8,'talents':12,'forms':6,'wishes':18,'images':188,'animations':61,'frames':197,'audio':22,'save_schema':4,'files':receipt['binaries'],'sources':receipt['sources']})
    archive=ROOT/'builds/garden_guard_s4_windows.zip'
    with zipfile.ZipFile(archive,'w',zipfile.ZIP_DEFLATED,compresslevel=6) as z:
        for p in sorted(output.rglob('*')):
            if p.is_file():z.write(p,p.relative_to(output.parent))
    extracted=ROOT/'tmp'/('s4_final_zip_'+str(time.time_ns()));extracted.mkdir()
    with zipfile.ZipFile(archive) as z:
        assert z.testzip() is None
        for info in z.infolist():assert not info.filename.startswith('/') and '..' not in info.filename.split('/') and (extracted/info.filename).resolve().is_relative_to(extracted.resolve())
        z.extractall(extracted)
    for name,digest in receipt['binaries'].items():assert sha(extracted/'garden_guard_s4'/name)==digest
    runtime=independent(extracted/'garden_guard_s4','zip')
    result={'ok':True,'zip_crc':True,'zip_sha256':sha(archive),'bytes':archive.stat().st_size,'extracted_binary_sha256':receipt['binaries'],'source_receipt_matches':receipt['sources']==sources(),'extracted_runtime':runtime,'frozen_archives_unchanged':all(sha(ROOT/'builds'/n)==h for n,h in frozen.items())}
    assert result['source_receipt_matches'] and result['frozen_archives_unchanged'];dump(ROOT/'builds/garden_guard_s4_windows.verification.json',result);dump(ROOT/'design/garden-guard/validation/s4_archive_checks.json',result)
    archive.with_suffix('.zip.sha256').write_text(result['zip_sha256']+'  '+archive.name+'\n','ascii');print(json.dumps(result,ensure_ascii=False,indent=2))
if __name__=='__main__':main()
