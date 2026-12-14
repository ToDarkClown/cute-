"""P12 bounded tests on our isolated profile; stop at the first failed gate."""
from pathlib import Path
import json,os,sys,subprocess,time,hashlib
HERE=Path(__file__).resolve().parent
ROOT=HERE.parents[3]
sys.path.insert(0,str(ROOT/'tools'))
from studio_guard import desktop_lock,run_guarded

def idle():
 p=subprocess.run(['tasklist','/FO','CSV','/NH','/FI','IMAGENAME eq Godot*'],capture_output=True,timeout=8)
 if p.returncode or b'godot' in p.stdout.lower():raise RuntimeError('Godot active or process check unavailable')

def run(native=False):
 stage=os.environ.get('P12_STAGE','complete')
 assert stage in ('baseline','respect','tempo','cat','fog','complete')
 src=ROOT/'game/scripts/garden_guard'
 ids={name:hashlib.sha256((src/(name+'.gd')).read_bytes()).hexdigest() for name in ('s5_pet_life','s5_companion_view','s6_desktop_furniture','s5_pet_profiles')}
 if stage=='baseline':
  assert ids['s5_pet_life']=='d4c671c34ceee61b6a1f570a210b4dbe0e47b47a5ae36a2916adf9fe6348bcee'
 mode='native' if native else 'sim'
 out=ROOT/'tmp/checks'/('S6-P12-'+stage+'-'+mode+'-'+str(time.time_ns()))
 out.mkdir(parents=True)
 (out/'sources.json').write_text(json.dumps(ids,indent=2),'utf8')
 print(out,flush=True)
 env=dict(os.environ,GARDEN_GUARD_REPORT_DIR=str(out),P12_STAGE=stage)
 for key in ('APPDATA','LOCALAPPDATA','TEMP','TMP'):
  (out/key.lower()).mkdir()
  env[key]=str(out/key.lower())
 flags=['--position','-4096,-4096'] if native else ['--headless','--fixed-fps','20']
 cmd=[env.get('GODOT_BIN') or 'D:/godot/Godot_v4.7.2-stable_win64.exe','--path',str(ROOT/'game'),
      *flags,'--accessibility','disabled','--script',str(HERE/'observe.gd'),'--',str(out/'result.json'),'--test-user']
 with desktop_lock():
  idle()
  code=run_guarded(cmd,env=env,logfile=out/'engine.log',timeout=145,cwd=ROOT)
  idle()
 log=(out/'engine.log').read_text('utf8',errors='replace')
 print(log[:1200],'exit',code,'stopped',flush=True)
 if code or 'ERROR:' in log or json.loads((out/'result.json').read_text('utf8'))['failures']:
  raise SystemExit('Inspect '+str(out))
 if native:
  sys.path.insert(0,str(HERE.parent/'P09'))
  from pack import make
  tag=json.loads((out/'result.json').read_text('utf8'))
  times=[x['s'] for x in tag['frames']]
  for strip in tag['segments']:
   make(out,times,strip['first'],strip['last'],strip['actor']+'.apng')
 return out

if __name__=='__main__':
 run('--native' in sys.argv[1:])
