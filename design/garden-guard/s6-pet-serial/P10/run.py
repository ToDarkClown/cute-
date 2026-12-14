"""P10. Run without options twice; --native records this process's own pet only."""
from pathlib import Path
import json,os,sys,subprocess,time
HERE=Path(__file__).resolve().parent
ROOT=HERE.parents[3]
sys.path.insert(0,str(ROOT/'tools'))
from studio_guard import desktop_lock,run_guarded

def idle():
 p=subprocess.run(['tasklist','/FO','CSV','/NH','/FI','IMAGENAME eq Godot*'],capture_output=True,timeout=8)
 if p.returncode or b'godot' in p.stdout.lower():raise RuntimeError('Godot active or process check unavailable')

def run(native=False):
 mode='native' if native else 'sim'
 out=ROOT/'tmp/checks'/('S6-P10-'+mode+'-'+str(time.time_ns()))
 out.mkdir(parents=True)
 print(out,flush=True)
 env=dict(os.environ,GARDEN_GUARD_REPORT_DIR=str(out))
 for key in ('APPDATA','LOCALAPPDATA','TEMP','TMP'):
  (out/key.lower()).mkdir()
  env[key]=str(out/key.lower())
 flags=['--position','-4096,-4096'] if native else ['--headless','--fixed-fps','20']
 cmd=[env.get('GODOT_BIN') or 'D:/godot/Godot_v4.7.2-stable_win64.exe','--path',str(ROOT/'game'),
      *flags,'--accessibility','disabled','--script',str(HERE/'observe.gd'),'--',str(out/'result.json'),'--test-user']
 with desktop_lock():
  idle()
  code=run_guarded(cmd,env=env,logfile=out/'engine.log',timeout=135,cwd=ROOT)
  idle()
 log=(out/'engine.log').read_text('utf8',errors='replace')
 print(log[:1200],'exit',code,'stopped',flush=True)
 if code or 'ERROR:' in log or json.loads((out/'result.json').read_text('utf8'))['failures']:
  raise SystemExit('Inspect '+str(out))
 if native:
  sys.path.insert(0,str(HERE.parent/'P09'))
  from pack import make
  tag=json.loads((out/'result.json').read_text('utf8'))
  times=[x["s"] for x in tag["frames"]]
  first=next(i for i,t in enumerate(times) if t>=tag["start"]-2.0)
  make(out,times,first,len(times),"walk.apng")
 return out

if __name__=='__main__':
 run('--native' in sys.argv[1:])
