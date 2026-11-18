"""Package the exact tested S3 export; verify real extracted EXE/PCK and migration."""
import argparse
import hashlib
import json
import os
import shutil
import subprocess
import time
import zipfile
from pathlib import Path
from check_assets import engine_errors
from export_s3 import sources
ROOT=Path(__file__).resolve().parents[1]
def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()
def write(p,d):p.parent.mkdir(parents=True,exist_ok=True);p.write_text(json.dumps(d,ensure_ascii=False,indent=2)+'\n','utf8')
def run(command,env,log,cwd=None):
    p=subprocess.run(command,env=env,cwd=cwd,capture_output=True,text=True,encoding='utf8',errors='replace',timeout=180)
    output=p.stdout+p.stderr;log.write_text(output,'utf8');fatal,notes=engine_errors(output)
    if p.returncode or fatal:raise RuntimeError(str(command[0])+': '+str(fatal))
    return notes
def verify_extracted(folder,tag):
    root=ROOT/'tmp'/('s3_independent_'+tag+'_'+str(time.time_ns()));root.mkdir(parents=True);env=dict(os.environ)
    for key in ['APPDATA','LOCALAPPDATA']:
        p=root/key.lower();p.mkdir();env[key]=str(p)
    save=root/'appdata/GardenGuardS1/test_garden_guard/save.json';save.parent.mkdir(parents=True,exist_ok=True)
    result={}
    for case in ['fresh','s2_migration']:
        if case=='s2_migration':
            old=(ROOT/'tmp/checks/s2_active_for_s3.json').read_bytes();save.write_bytes(old);before=json.loads(old)
        notes=run([str(folder/'GardenGuard.exe'),'--log-file',str(root/(case+'.log')),'--','--smoke-test','--test-user'],env,root/(case+'_console.log'),folder)
        output=(root/(case+'.log')).read_text('utf8');fatal,extra=engine_errors(output)
        if fatal:raise RuntimeError(case+': '+str(fatal))
        state=json.loads(save.read_text('utf8'))
        assert state['schema_version']==3 and state['save_sequence']>=2
        if case=='fresh':assert state['battle']['ruleset']=='S3' and state['battle']['level']=='L01' and state['battle']['team_cap']==4
        else:
            assert (save.parent/'save.s2-original.json').read_bytes()==old
            assert state['battle']==before['battle'],'Standalone migration changed battle fields'
            assert state['profile']['supply']==before['profile']['supply']
            assert state['camp']['remaining']==before['camp']['remaining'] and state['camp']['watered']==before['camp']['watered']
            assert state['camp']['decor_slots']=={'A':before['camp']['decor'],'B':'','C':''}
            assert state['profile']['unlocked'][-2:]==['mushroom','bell']
        result[case]={'passed':True,'schema':state['schema_version'],'ruleset':state['battle']['ruleset'],'save_sequence':state['save_sequence'],'environment_notes':list(dict.fromkeys(notes+extra))}
    return result
def main():
    parser=argparse.ArgumentParser();parser.add_argument('--godot',required=True);args=parser.parse_args()
    native=ROOT/'tmp/s3_native';receipt=json.loads((native/'export_receipt.json').read_text('utf8'))
    assert receipt['sources']==sources(),'Game sources changed after tested export'
    for name,digest in receipt['binaries'].items():assert sha(native/name)==digest,'Tested binary changed'
    frozen={}
    for name in ['garden_guard_s1_windows.zip','garden_guard_full_windows.zip']:
        p=ROOT/'builds'/name;expected=p.with_suffix('.zip.sha256').read_text('ascii').split()[0];assert sha(p)==expected;frozen[name]=expected
    report_names=['asset_check.json','s3_model_tests.json','s3_campaign_tests.json','s3_app_tests.json','s1_model_regression.json','s1_app_regression.json','s2_model_regression.json','s2_app_regression.json']
    for name in report_names:
        d=json.loads((ROOT/'tmp/checks'/name).read_text('utf8'));assert d.get('ok') is not False and not d.get('failures'),name
    assets=json.loads((ROOT/'tmp/checks/asset_check.json').read_text('utf8'));assert assets['stage']=='S3' and assets['stages']['godot']['frames']==115
    assert 'OK' in (ROOT/'tmp/s3_python_tests.log').read_text('utf8')
    assert 'PASS: rejected effect loop' in (ROOT/'tmp/s3_godot_faults.log').read_text('utf8')
    output=ROOT/'builds/garden_guard_s3';output.mkdir(parents=True,exist_ok=True)
    for name in receipt['binaries']:shutil.copyfile(native/name,output/name)
    licenses=output/'licenses';licenses.mkdir(exist_ok=True)
    shutil.copyfile(ROOT/'research/shared-assets/fonts/OFL.txt',licenses/'Noto-CJK-OFL.txt')
    shutil.copyfile(ROOT/'research/brown-bunny/SOURCE.md',licenses/'Brown-Bunny-source.md')
    for name in ['catalog_garden_guard_s3.json','generated_art_manifest_s3.json','audio_manifest_s3.json','catalog_garden_guard_full.json','generated_art_manifest_full.json','audio_manifest.json']:
        shutil.copyfile(ROOT/'research/garden-guard'/name,licenses/name)
    shutil.copyfile(ROOT/'tools/policy_garden_guard_s3.json',licenses/'policy_garden_guard_s3.json')
    shutil.copyfile(ROOT/'research/garden-guard/s3/prompts/generation_log.md',licenses/'S3-generation-prompts.md')
    env=dict(os.environ)
    for key in ['APPDATA','LOCALAPPDATA']:
        p=ROOT/'tmp/s3_license'/key.lower();p.mkdir(parents=True,exist_ok=True);env[key]=str(p)
    run([args.godot,'--headless','--path',str(ROOT/'game'),'--script','res://tests/engine_licenses.gd','--',str(licenses/'Godot-and-third-party.txt')],env,ROOT/'tmp/s3_license.log')
    standalone=verify_extracted(output,'prezip')
    release={'ok':True,'stage':'S3','version':'GG1.1.0-s3','platform':'this Windows x86_64 computer','binary_sha256':receipt['binaries'],'independent_exe_pck':standalone,'frozen_archives':frozen,'user_experience_acceptance':False,'not_verified':['second physical computer','physical system sleep/resume','monitor removal','human audio quality judgement']}
    write(ROOT/'design/garden-guard/validation/s3_release_checks.json',release)
    run([shutil.which('python') or 'python',str(ROOT/'tools/write_s3_delivery.py')],env,ROOT/'tmp/s3_delivery_document.log')
    for name in ['操作说明','许可与制作名单','交付报告']:shutil.copyfile(ROOT/f'design/garden-guard/S3-{name}.md',output/(name+'.md'))
    validation=output/'validation';validation.mkdir(exist_ok=True)
    for name in report_names:shutil.copyfile(ROOT/'tmp/checks'/name,validation/name)
    for name in ['s3_window_checks.json','s3_release_checks.json','s3_plan_checks.json','plan_checks.json','s3_audio_checks.json']:
        shutil.copyfile(ROOT/'design/garden-guard/validation'/name,validation/name)
    for name in ['s3_python_tests.log','s3_godot_checker_tests.log','s3_godot_faults.log','s3_frozen_s2_tests.log','s3_runtime_final.log']:
        shutil.copyfile(ROOT/'tmp'/name,validation/name)
    shutil.copytree(ROOT/'design/garden-guard/validation/s3_screenshots',output/'screenshots',dirs_exist_ok=True)
    version={'version':'1.1.0','content_version':'GG1.1.0-s3','engine':'Godot 4.7.2 Standard / GDScript / Compatibility','levels':12,'waves':57,'guardians':6,'upgrades':16,'images':110,'animations':39,'frames':115,'save_schema':3,'files':receipt['binaries'],'sources':receipt['sources']}
    write(output/'version.json',version)
    archive=ROOT/'builds/garden_guard_s3_windows.zip'
    with zipfile.ZipFile(archive,'w',zipfile.ZIP_DEFLATED,compresslevel=6) as z:
        for p in sorted(output.rglob('*')):
            if p.is_file():z.write(p,p.relative_to(output.parent))
    extracted=ROOT/'tmp'/('s3_final_zip_'+str(time.time_ns()));extracted.mkdir()
    with zipfile.ZipFile(archive) as z:
        assert z.testzip() is None
        for info in z.infolist():
            assert not info.filename.startswith('/') and '..' not in info.filename.split('/')
            assert (extracted/info.filename).resolve().is_relative_to(extracted.resolve())
        z.extractall(extracted)
    for name,digest in receipt['binaries'].items():assert sha(extracted/'garden_guard_s3'/name)==digest
    archived_runtime=verify_extracted(extracted/'garden_guard_s3','zip')
    verification={'ok':True,'zip_crc':True,'zip_sha256':sha(archive),'bytes':archive.stat().st_size,'extracted_binary_sha256':receipt['binaries'],'source_receipt_matches':receipt['sources']==sources(),'extracted_runtime':archived_runtime,'frozen_archives_unchanged':all(sha(ROOT/'builds'/n)==h for n,h in frozen.items())}
    assert verification['source_receipt_matches'] and verification['frozen_archives_unchanged']
    write(ROOT/'design/garden-guard/validation/s3_archive_checks.json',verification)
    write(ROOT/'builds/garden_guard_s3_windows.verification.json',verification)
    archive.with_suffix('.zip.sha256').write_text(verification['zip_sha256']+'  '+archive.name+'\n','ascii')
    print(json.dumps(verification,ensure_ascii=False,indent=2))
if __name__=='__main__':main()
