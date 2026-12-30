"""Isolated automated S5 checks. Never use the player's saves; no manual play."""
import argparse,json,os,time,tempfile
from contextlib import nullcontext
from studio_guard import desktop_lock, run_guarded
from pathlib import Path
from check_assets import engine_errors
ROOT=Path(__file__).resolve().parents[1]
DEFAULT_GODOT='E:/Godot_v4.7.2-stable_win64.exe/Godot_v4.7.2-stable_win64_console.exe'
GODOT=os.environ.get('GODOT_BIN') or DEFAULT_GODOT
def run(name,visible=False,extra=(),timeout=600,project=None):
 parent=ROOT/'tmp';parent.mkdir(parents=True,exist_ok=True);runtime=Path(tempfile.mkdtemp(prefix='s5_'+name+'_'+str(time.time_ns())+'_',dir=parent));env=dict(os.environ)
 for key in ['APPDATA','LOCALAPPDATA','TEMP','TMP']:
  p=runtime/key.lower();p.mkdir();env[key]=str(p)
 if name=='m18r_pet_rgn':
  # The legacy QA script must never traverse out of res:// or execute an arbitrary helper.
  import hashlib,sys
  source=ROOT/'tools'/'m18r_native_region.py'; helper=Path(env['TEMP'])/source.name
  payload=source.read_bytes()
  if hashlib.sha256(payload).hexdigest()!='b8b78f988733d675a5617e289a7b1943b5ce7e03989ee1b3c2afe23d2c2a3cb0':
   raise ValueError('M18R HWND helper differs from its reviewed source')
  with helper.open('xb') as dest:dest.write(payload)
  env['M18_QA_PYTHON']=sys.executable
 if name in {'s7_sluice_five_flow_visual','s7_sluice_g152_04_pool_options'}:
  from sluice_preview_fixture import stage
  stage(ROOT/'research/garden-guard/sluice-waterflow-choices-20261220',Path(env['TEMP']))
 # Godot changes its working directory to --path. Resolve reports before
 # handing paths to it so relative CLI/workbench destinations still work.
 report_dir=Path(os.environ.get('GARDEN_GUARD_REPORT_DIR') or ROOT/'tmp/checks').resolve()
 report=report_dir/(name+'.json');report.parent.mkdir(parents=True,exist_ok=True)
 # Keep optional positional arguments before the test profile flag.
 args=[arg for arg in extra if arg != '--test-user']
 defaults={'s5_bubble_shots':'bubble','s5_pinball_shots':'pinball','s6_capture':'all','s5_pet_v21_soak':'300'}
 if not args and name in defaults:args.append(defaults[name])
 if name=='full_model_test' and not args:args.append(str(runtime/'campaign.json'))
 cmd=[GODOT,'--path',str(project or ROOT/'game'),'--script','res://tests/'+name+'.gd','--accessibility','disabled']
 if not visible:cmd.append('--headless')
 with desktop_lock() if visible else nullcontext():
  report.unlink(missing_ok=True)
  code=run_guarded(cmd+['--',str(report),*args,'--test-user'],env=env,logfile=runtime/'engine.log',timeout=timeout)
 output=(runtime/'engine.log').read_text('utf8');fatal,notes=engine_errors(output)
 print(output[-9000:],flush=True)
 if os.environ.get('GARDEN_GUARD_REPORT_DIR'):
  (report_dir/(name+'.engine.log')).write_text(output,encoding='utf8')
 if code or fatal:raise RuntimeError('Automated engine check failed; '+str(runtime/'engine.log'))
 if not report.exists():raise RuntimeError('Missing fresh report')
 data=json.loads(report.read_text('utf8'))
 if data.get('failures'):raise RuntimeError(str(data['failures']))
 return runtime
if __name__=='__main__':
 p=argparse.ArgumentParser();p.add_argument('name');p.add_argument('--visible',action='store_true');p.add_argument('--timeout',type=int,default=600);a=p.parse_args();run(a.name,a.visible,timeout=a.timeout)
