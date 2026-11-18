"""Export S3 once with a content receipt, so mouse QA and final ZIP use identical bytes."""
import argparse
import hashlib
import json
import os
import subprocess
from pathlib import Path
from check_assets import engine_errors
ROOT=Path(__file__).resolve().parents[1]
def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()
def sources(game=None):
    game=Path(game) if game is not None else ROOT/'game'
    return {p.relative_to(game).as_posix():sha(p) for p in sorted(game.rglob('*')) if p.is_file() and '.godot' not in p.parts and 'tests' not in p.relative_to(game).parts and p.suffix not in ['.import','.uid']}
def main():
    parser=argparse.ArgumentParser();parser.add_argument('--godot',required=True);args=parser.parse_args()
    native=ROOT/'tmp/s3_native';native.mkdir(parents=True,exist_ok=True);env=dict(os.environ)
    for key in ['APPDATA','LOCALAPPDATA']:
        p=ROOT/'tmp/s3_export'/key.lower();p.mkdir(parents=True,exist_ok=True);env[key]=str(p)
    before=sources()
    p=subprocess.run([args.godot,'--headless','--path',str(ROOT/'game'),'--export-release','Windows S3',str(native/'GardenGuard.exe')],env=env,capture_output=True,text=True,encoding='utf8',errors='replace',timeout=180)
    output=p.stdout+p.stderr;(ROOT/'tmp/s3_export.log').write_text(output,'utf8');fatal,_=engine_errors(output)
    if p.returncode or fatal:raise RuntimeError(str(fatal))
    if before!=sources():raise RuntimeError('Sources changed during export')
    receipt={'version':'GG1.1.0-s3','sources':before,'binaries':{name:sha(native/name) for name in ['GardenGuard.exe','GardenGuard.pck']}}
    (native/'export_receipt.json').write_text(json.dumps(receipt,ensure_ascii=False,indent=2)+'\n','utf8')
    print('S3 exported with source and binary SHA-256 receipt')
if __name__=='__main__':main()
