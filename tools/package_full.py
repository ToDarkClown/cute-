"""Export and verify the complete S2 Windows release without touching frozen S1."""
import argparse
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
S1_SHA='dc11849774382cc184ad96291709d0b3ec5a93e9761456c64527d29a98814bea'

def sha(path):return hashlib.sha256(path.read_bytes()).hexdigest()
def write(path,data):path.write_text(json.dumps(data,ensure_ascii=False,indent=2),'utf8')
def engine(command,env,log,cwd=None):
    result=subprocess.run(command,env=env,cwd=cwd,capture_output=True,text=True,encoding='utf8',errors='replace',timeout=180)
    output=result.stdout+result.stderr;log.write_text(output,'utf8');fatal,notes=engine_errors(output)
    if result.returncode or fatal:raise RuntimeError(str(command[0])+' failed: '+str(fatal))
    return notes

def main():
    parser=argparse.ArgumentParser();parser.add_argument('--godot',required=True);args=parser.parse_args()
    if json.loads((ROOT/'game/data/content.json').read_text('utf8'))['status']!='implemented_s2':raise RuntimeError('Full S2 project required')
    frozen=ROOT/'builds/garden_guard_s1_windows.zip'
    if sha(frozen)!=S1_SHA:raise RuntimeError('Frozen S1 archive differs')
    for name in ['asset_check.json','full_model_tests.json','full_app_tests.json','s1_model_regression.json','s1_app_regression.json']:
        data=json.loads((ROOT/'tmp/checks'/name).read_text('utf8'))
        if data.get('ok') is False or data.get('failures'):raise RuntimeError('Failed report '+name)
    output=ROOT/'builds/garden_guard_full';output.mkdir(parents=True,exist_ok=True)
    staging=ROOT/'tmp/package_full_staging';staging.mkdir(parents=True,exist_ok=True)
    env=dict(os.environ)
    for key in ['APPDATA','LOCALAPPDATA']:
        path=ROOT/'tmp/full_package_runtime'/key.lower();path.mkdir(parents=True,exist_ok=True);env[key]=str(path)
    engine([args.godot,'--headless','--path',str(ROOT/'game'),'--export-release','Windows Full',str(staging/'GardenGuard.exe')],env,ROOT/'tmp/full_export.log')
    for name in ['GardenGuard.exe','GardenGuard.pck']:os.replace(staging/name,output/name)
    licenses=output/'licenses';licenses.mkdir(exist_ok=True)
    shutil.copyfile(ROOT/'research/shared-assets/fonts/OFL.txt',licenses/'Noto-CJK-OFL.txt')
    shutil.copyfile(ROOT/'research/brown-bunny/SOURCE.md',licenses/'Brown-Bunny-source.md')
    for name in ['操作说明','许可与制作名单','交付报告']:shutil.copyfile(ROOT/f'design/garden-guard/S2-{name}.md',output/(name+'.md'))
    for name in ['catalog_garden_guard_full.json','generated_art_manifest_full.json','audio_manifest.json']:shutil.copyfile(ROOT/'research/garden-guard'/name,licenses/name)
    shutil.copyfile(ROOT/'tools/policy_garden_guard_full.json',licenses/'policy_garden_guard_full.json')
    engine([args.godot,'--headless','--path',str(ROOT/'game'),'--script','res://tests/engine_licenses.gd','--',str(licenses/'Godot-and-third-party.txt')],env,ROOT/'tmp/full_license_export.log')
    version={'version':'1.0.0','stage':'S2 complete launch scope','engine':'Godot 4.7.2 Standard / GDScript / Compatibility','platform':'Windows x86_64','levels':9,'waves':45,'source_pngs':54,'original_svgs':31,'animation_clips':29,'save_schema':2,'s1_migration':True,'files':{name:sha(output/name) for name in ['GardenGuard.exe','GardenGuard.pck']},'source_sha256':{p.relative_to(ROOT/'game').as_posix():sha(p) for p in sorted((ROOT/'game').rglob('*')) if p.is_file() and '.godot' not in p.parts and p.suffix in ['.gd','.tscn','.json','.godot']}}
    write(output/'version.json',version)
    reports=output/'validation';reports.mkdir(exist_ok=True)
    for name in ['asset_check.json','full_model_tests.json','full_app_tests.json','s1_model_regression.json','s1_app_regression.json']:shutil.copyfile(ROOT/'tmp/checks'/name,reports/name)
    for name in ['full_python_tests.log','full_godot_checker_tests.log','full_model_tests.log','full_app_tests.log']:shutil.copyfile(ROOT/'tmp'/name,reports/name)
    for name in ['s2_window_checks.json','s1_window_checks.json','s1_release_checks.json','plan_checks.json']:
        shutil.copyfile(ROOT/'design/garden-guard/validation'/name,reports/name)
    # Run only the exported EXE/PCK from an independent directory, never source.
    independent_root=ROOT/'tmp'/('full_independent_'+str(time.time_ns()))
    independent=independent_root/'bin';independent.mkdir(parents=True,exist_ok=True)
    for name in ['GardenGuard.exe','GardenGuard.pck']:shutil.copyfile(output/name,independent/name)
    clean_env=dict(env)
    for key in ['APPDATA','LOCALAPPDATA']:
        path=independent_root/key.lower();path.mkdir(parents=True,exist_ok=True);clean_env[key]=str(path)
    save=Path(clean_env['APPDATA'])/'GardenGuardS1/test_garden_guard/save.json';save.unlink(missing_ok=True)
    notes=engine([str(independent/'GardenGuard.exe'),'--log-file',str(ROOT/'tmp/full_independent.log'),'--','--smoke-test','--test-user'],clean_env,ROOT/'tmp/full_independent_console.log',independent)
    # Release GUI builds log to --log-file instead of stdout.
    runtime=(ROOT/'tmp/full_independent.log').read_text('utf8');fatal,runtime_notes=engine_errors(runtime)
    if fatal:raise RuntimeError('Standalone runtime errors: '+str(fatal))
    saved=json.loads(save.read_text('utf8'))
    if saved['schema_version']!=2 or saved['save_sequence']<2 or saved['battle']['level']!='L01':raise RuntimeError('Standalone save/exit failed')
    release={'stage':'S2','version':'1.0.0','ok':True,'platform':'this Windows x86_64 computer only','binary_sha256':version['files'],'independent_exe_pck_launch':True,'fresh_save_schema':saved['schema_version'],'fresh_save_sequence':saved['save_sequence'],'normal_save_exit':True,'environment_notes':list(dict.fromkeys(notes+runtime_notes)),'frozen_s1_zip_sha256':sha(frozen),'not_claimed':['second computer','physical system suspend','multi-monitor removal','human audio quality','user S2 acceptance']}
    write(ROOT/'design/garden-guard/validation/s2_release_checks.json',release);write(reports/'s2_release_checks.json',release)
    archive=ROOT/'builds/garden_guard_full_windows.zip'
    with zipfile.ZipFile(archive,'w',zipfile.ZIP_DEFLATED,compresslevel=6) as z:
        for p in sorted(output.rglob('*')):
            if p.is_file():z.write(p,p.relative_to(output.parent))
    with zipfile.ZipFile(archive) as z:
        if z.testzip() is not None:raise RuntimeError('ZIP CRC failed')
        for name,digest in version['files'].items():
            if hashlib.sha256(z.read('garden_guard_full/'+name)).hexdigest()!=digest:raise RuntimeError('ZIP binary hash failed')
    checksum=sha(archive);archive.with_suffix('.zip.sha256').write_text(checksum+'  '+archive.name+'\n','ascii')
    if sha(frozen)!=S1_SHA:raise RuntimeError('S1 unexpectedly changed')
    print(json.dumps({'zip':str(archive),'sha256':checksum,'bytes':archive.stat().st_size,'standalone':release},ensure_ascii=False,indent=2))

if __name__=='__main__':main()
