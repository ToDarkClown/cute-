"""Run complete S2 behavior tests from the pre-S3 snapshot, not current game code."""
import argparse
import json
import os
import subprocess
import sys
import time
from pathlib import Path
sys.path.insert(0,str(Path(__file__).parent/'tests'))
from s2_fixture import install_s2_runtime
from check_assets import engine_errors
ROOT=Path(__file__).resolve().parents[1]
def main():
    parser=argparse.ArgumentParser();parser.add_argument('--godot',required=True);args=parser.parse_args()
    name = f'frozen_s2_regression_{time.time_ns()}' if os.environ.get('GARDEN_GUARD_REPORT_DIR') else 'frozen_s2_regression'
    root=ROOT/'tmp'/name;root.mkdir(parents=True,exist_ok=True);game=install_s2_runtime(ROOT,root)
    env=dict(os.environ)
    for key in ['APPDATA','LOCALAPPDATA']:
        p=root/key.lower();p.mkdir(exist_ok=True);env[key]=str(p)
    command=[args.godot,'--headless','--path',str(game),'--editor','--import']
    p=subprocess.run(command,env=env,capture_output=True,text=True,encoding='utf8',errors='replace',timeout=180)
    fatal,_=engine_errors(p.stdout+p.stderr)
    if p.returncode or fatal:raise RuntimeError(str(fatal))
    report_dir=Path(os.environ.get('GARDEN_GUARD_REPORT_DIR') or ROOT/'tmp/checks')
    report_dir.mkdir(parents=True,exist_ok=True)
    for script,name,headless in [('full_model_test.gd','s2_model_regression',True),('app_test.gd','s2_app_regression',False)]:
        report=report_dir/(name+'.json');report.unlink(missing_ok=True)
        command=[args.godot,'--path',str(game),'--script','res://tests/'+script]
        if headless:command.append('--headless')
        command+=['--']+([str(report)] if headless else ['--preview','--report',str(report)])
        p=subprocess.run(command,env=env,capture_output=True,text=True,encoding='utf8',errors='replace',timeout=180)
        output=p.stdout+p.stderr;(ROOT/'tmp'/(name+'.log')).write_text(output,'utf8');fatal,_=engine_errors(output)
        if p.returncode or fatal or not report.exists():raise RuntimeError(name+str(fatal))
        data=json.loads(report.read_text('utf8'))
        if data['failures']:raise RuntimeError(str(data['failures']))
        print(name+': '+str(data['assertions'])+' assertions passed',flush=True)
if __name__=='__main__':main()
