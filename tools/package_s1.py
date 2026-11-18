"""Reproducible S1 Windows export, licenses, and zip. Uses official templates."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import zipfile
from check_assets import engine_errors

ROOT=Path(__file__).resolve().parents[1]

def main():
    parser=argparse.ArgumentParser()
    parser.add_argument('--godot',required=True)
    args=parser.parse_args()
    if json.loads((ROOT/'game/data/content.json').read_text('utf8')).get('status')!='implemented_s1':
        raise RuntimeError('S1 is frozen. The active project is S2; use package_full.py. Existing S1 package was not changed.')
    for name in ['asset_check.json','model_tests.json','app_tests.json']:
        report=json.loads((ROOT/'tmp/checks'/name).read_text('utf8'))
        if report.get('ok') is False or report.get('failures'):
            raise RuntimeError('Verification has unresolved failures: '+name)
    for path in ['design/garden-guard/S1-交付报告.md','design/garden-guard/validation/s1_window_checks.json']:
        if not (ROOT/path).is_file(): raise RuntimeError('Missing delivery evidence: '+path)
    output=ROOT/'builds/garden_guard_s1'; output.mkdir(parents=True,exist_ok=True)
    staging=ROOT/'tmp/package_s1_staging'; staging.mkdir(parents=True,exist_ok=True)
    env=dict(os.environ)
    for variable in ['APPDATA','LOCALAPPDATA']:
        path=ROOT/'tmp/runtime'/variable.lower(); path.mkdir(parents=True,exist_ok=True); env[variable]=str(path)
    result=subprocess.run([args.godot,'--headless','--path',str(ROOT/'game'),'--export-release','Windows S1',str(staging/'GardenGuard.exe'),'--log-file',str(ROOT/'tmp/export.log')],env=env,capture_output=True,text=True,encoding='utf8',errors='replace')
    (ROOT/'tmp/export_console.log').write_text(result.stdout+result.stderr,'utf8')
    fatal,_=engine_errors(result.stdout+result.stderr)
    if result.returncode or fatal: raise RuntimeError('Export failed; see tmp/export_console.log')
    # Windows refuses replacing a running EXE. Publish it first so that refusal
    # leaves the old PCK intact, and never export in place over a live archive.
    for name in ['GardenGuard.exe','GardenGuard.pck']:
        os.replace(staging/name,output/name)
    licenses=output/'licenses'; licenses.mkdir(exist_ok=True)
    shutil.copyfile(ROOT/'research/shared-assets/fonts/OFL.txt',licenses/'Noto-CJK-OFL.txt')
    shutil.copyfile(ROOT/'research/brown-bunny/SOURCE.md',licenses/'Brown-Bunny-source.md')
    shutil.copyfile(ROOT/'design/garden-guard/S1-操作说明.md',output/'操作说明.md')
    shutil.copyfile(ROOT/'design/garden-guard/S1-许可与制作名单.md',output/'许可与制作名单.md')
    # Engine's complete compiled license information is provided by a tiny
    # locked-version engine query; no third-party license text is invented.
    source=ROOT/'game/tests/engine_licenses.gd'
    subprocess.run([args.godot,'--headless','--path',str(ROOT/'game'),'--script',str(source),'--',str(licenses/'Godot-and-third-party.txt')],env=env,check=True,capture_output=True)
    reports=output/'validation'; reports.mkdir(exist_ok=True)
    for path in [ROOT/'tmp/checks/asset_check.json',ROOT/'tmp/checks/model_tests.json',ROOT/'tmp/checks/app_tests.json',ROOT/'tmp/python_tests.log',ROOT/'tmp/godot_checker_tests.log',ROOT/'design/garden-guard/S1-交付报告.md',ROOT/'design/garden-guard/validation/s1_window_checks.json',ROOT/'design/garden-guard/validation/s1_release_checks.json']:
        if path.exists(): shutil.copyfile(path,reports/path.name)
    for path in (ROOT/'research/garden-guard').glob('*.json'): shutil.copyfile(path,licenses/path.name)
    version={'version':'S1.0.1','engine':'Godot 4.7.2 Standard / GDScript / Compatibility','stage':'S1 only','platform':'Windows x86_64','files':{f.name:hashlib.sha256(f.read_bytes()).hexdigest() for f in output.iterdir() if f.suffix in ['.exe','.pck']}}
    (output/'version.json').write_text(json.dumps(version,ensure_ascii=False,indent=2),'utf8')
    archive=ROOT/'builds/garden_guard_s1_windows.zip'
    with zipfile.ZipFile(archive,'w',zipfile.ZIP_DEFLATED,compresslevel=6) as z:
        for file in output.rglob('*'):
            if file.is_file(): z.write(file,file.relative_to(output.parent))
    checksum=hashlib.sha256(archive.read_bytes()).hexdigest()
    archive.with_suffix('.zip.sha256').write_text(checksum+'  '+archive.name+'\n','ascii')
    print(json.dumps({'directory':str(output),'zip':str(archive),'zip_sha256':checksum,'zip_bytes':archive.stat().st_size},ensure_ascii=False,indent=2))

if __name__=='__main__': main()
