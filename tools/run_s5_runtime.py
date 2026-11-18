"""Isolated automated S5 checks. Never use the player's saves; no manual play."""
import argparse,json,os,subprocess,time
from pathlib import Path
from check_assets import engine_errors
ROOT=Path(__file__).resolve().parents[1]
GODOT='E:/Godot_v4.7.2-stable_win64.exe/Godot_v4.7.2-stable_win64_console.exe'
def run(name,visible=False,extra=(),timeout=600,project=None):
 runtime=ROOT/'tmp'/('s5_'+name+'_'+str(time.time_ns()));runtime.mkdir(parents=True);env=dict(os.environ)
 for key in ['APPDATA','LOCALAPPDATA','TEMP','TMP']:
  p=runtime/key.lower();p.mkdir();env[key]=str(p)
 report=ROOT/'tmp/checks'/(name+'.json');report.parent.mkdir(exist_ok=True);report.unlink(missing_ok=True)
 cmd=[GODOT,'--path',str(project or ROOT/'game'),'--script','res://tests/'+name+'.gd']
 if not visible:cmd.append('--headless')
 with (runtime/'engine.log').open('w',encoding='utf8') as log:
  result=subprocess.run(cmd+['--',str(report),*extra],env=env,stdout=log,stderr=subprocess.STDOUT,text=True,encoding='utf8',errors='replace',timeout=timeout)
 output=(runtime/'engine.log').read_text('utf8');fatal,notes=engine_errors(output)
 print(output[-9000:],flush=True)
 if result.returncode or fatal:raise RuntimeError('Automated engine check failed; '+str(runtime/'engine.log'))
 if not report.exists():raise RuntimeError('Missing fresh report')
 data=json.loads(report.read_text('utf8'))
 if data.get('failures'):raise RuntimeError(str(data['failures']))
 return runtime
if __name__=='__main__':
 p=argparse.ArgumentParser();p.add_argument('name');p.add_argument('--visible',action='store_true');p.add_argument('--timeout',type=int,default=600);a=p.parse_args();run(a.name,a.visible,timeout=a.timeout)
