"""W01 only. No app scene, real desktop geometry, mouse, or screenshot capture."""
from pathlib import Path
import hashlib,json,os,sys,time,subprocess
HERE=Path(__file__).resolve().parent
ROOT=HERE.parents[3]
sys.path.insert(0,str(ROOT/'tools'))
from studio_guard import desktop_lock,run_guarded

def idle():
    # Project's single-engine guard. No foreground or other-window query.
    p=subprocess.run(['tasklist','/FO','CSV','/NH','/FI','IMAGENAME eq Godot*'],capture_output=True,timeout=8)
    if p.returncode or b'godot' in p.stdout.lower(): raise RuntimeError('Godot present or guard unavailable')

def digest(file):
    return hashlib.sha256(file.read_bytes()).hexdigest()

def run():
    d=ROOT/'tmp/checks'/('S6-W01-geometry-'+str(time.time_ns()))
    d.mkdir(parents=True)
    print(d,flush=True)
    env=dict(os.environ,GARDEN_GUARD_REPORT_DIR=str(d))
    for key in ('APPDATA','LOCALAPPDATA','TEMP','TMP'):
        (d/key.lower()).mkdir()
        env[key]=str(d/key.lower())
    files=['rectangles.gd','observe.gd','run.py']
    ids={f:digest(HERE/f) for f in files}
    (d/'sources.json').write_text(json.dumps(ids,indent=2),'utf8')
    executable=env.get('GODOT_BIN') or 'D:/godot/Godot_v4.7.2-stable_win64.exe'
    cmd=[executable,'--headless','--path',str(ROOT/'game'),'--accessibility','disabled',
         '--script',str(HERE/'observe.gd'),'--',str(d/'result.json'),'--test-user']
    with desktop_lock():
        idle()
        code=run_guarded(cmd,env=env,logfile=d/'engine.log',timeout=40,cwd=ROOT)
        idle()
    log=(d/'engine.log').read_text('utf8',errors='replace')
    print(log[:1900],'exit',code,'stopped',flush=True)
    if code or 'ERROR:' in log or 'WARNING:' in log:
        raise SystemExit('inspect '+str(d))
    data=json.loads((d/'result.json').read_text('utf8'))
    if data['failures'] or data['matrix']!=1024 or data['compared']!=384:
        raise SystemExit('fixture incomplete')
    print('sha256',digest(d/'result.json'))

if __name__=='__main__':
    run()
