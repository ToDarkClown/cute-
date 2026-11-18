"""Run actual S3 model, campaign and controller tests; reject stale reports/errors."""
import argparse
import json
import os
import subprocess
import time
from pathlib import Path
from check_assets import engine_errors
ROOT=Path(__file__).resolve().parents[1]
def main():
    parser=argparse.ArgumentParser();parser.add_argument('--godot',required=True);args=parser.parse_args()
    env=dict(os.environ);runtime=ROOT/'tmp'/('s3_runtime_'+str(time.time_ns()))
    for key in ['APPDATA','LOCALAPPDATA']:
        p=runtime/key.lower();p.mkdir(parents=True,exist_ok=True);env[key]=str(p)
    for name,headless in [('s3_model',True),('s3_campaign',True),('s3_app',False)]:
        report=ROOT/'tmp/checks'/(name+'_tests.json');report.unlink(missing_ok=True)
        command=[args.godot,'--path',str(ROOT/'game'),'--script','res://tests/'+name+'_test.gd']
        if headless:command.append('--headless')
        command+=['--']+([str(report)] if headless else ['--preview','--report',str(report)])
        p=subprocess.run(command,env=env,capture_output=True,text=True,encoding='utf8',errors='replace',timeout=240)
        output=p.stdout+p.stderr;(ROOT/'tmp'/(name+'_tests.log')).write_text(output,'utf8');fatal,_=engine_errors(output)
        if p.returncode or fatal or not report.exists():raise RuntimeError(name+': '+str(fatal)+' '+output[-1500:])
        data=json.loads(report.read_text('utf8'))
        if data['failures']:raise RuntimeError(str(data['failures']))
        print(name+': '+str(data['assertions'])+' assertions passed',flush=True)
if __name__=='__main__':main()
