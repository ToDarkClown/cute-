"""Run production S2 model/controller tests, rejecting engine errors and stale reports."""
import argparse
import json
import os
from pathlib import Path
import subprocess
from check_assets import engine_errors

ROOT = Path(__file__).resolve().parents[1]

def main():
    parser=argparse.ArgumentParser();parser.add_argument('--godot',required=True);args=parser.parse_args()
    env=dict(os.environ)
    for key in ['APPDATA','LOCALAPPDATA']:
        path=ROOT/'tmp/full_runtime_tests'/key.lower();path.mkdir(parents=True,exist_ok=True);env[key]=str(path)
    reports=ROOT/'tmp/checks';reports.mkdir(exist_ok=True)
    for name,headless in [('full_model',True),('full_app',False)]:
        report=reports/(name+'_tests.json')
        report.unlink(missing_ok=True)
        script='full_model_test.gd' if headless else 'app_test.gd'
        command=[args.godot,'--path',str(ROOT/'game'),'--script','res://tests/'+script,'--quit-after','1000']
        if headless:command.append('--headless')
        command+=['--']+([str(report),str(reports/'full_campaign_save.json')] if headless else ['--preview','--report',str(report)])
        result=subprocess.run(command,env=env,capture_output=True,text=True,encoding='utf8',errors='replace',timeout=120)
        output=result.stdout+result.stderr;(ROOT/'tmp'/(name+'_tests.log')).write_text(output,'utf8')
        fatal,notes=engine_errors(output)
        if result.returncode or fatal or not report.exists():raise RuntimeError(name+' failed: '+str(fatal))
        data=json.loads(report.read_text('utf8'))
        if data['failures']:raise RuntimeError(str(data['failures']))
        print(name+': '+str(data['assertions'])+' assertions passed; '+str(len(notes))+' environment notes')
    return 0

if __name__=='__main__':raise SystemExit(main())
