"""Verify the actual project default. Never points to a legacy, personal, rich or candidate slot.
Each invocation creates four new disposable sibling dirs. A cold test may copy only the bank
bytes created by an explicitly successful earlier M15 native QA run in this same worktree.
The standalone gate/plain cases launch without a script, overrides or a positional scene.
"""
import argparse, hashlib, json, os, re, shutil, subprocess, sys, time, uuid
from pathlib import Path
import play_m14 as legacy
from studio_guard import desktop_lock, run_guarded, native_engine, check_memory
from m14_pack_window import Window
from check_assets import engine_errors
from m20_source_gate import preflight,verify_live

ROOT=Path(__file__).resolve().parents[1]
GAME=ROOT/'game'
BASE=ROOT/'tmp/checks'
NS='GardenGuard'
SCENE='res://scenes/garden_guard/campaign.tscn'
SCRIPT='res://tests/m15_player_journey.gd'
LEVELS={'course':'G001','resume':'G004','loss':'G004','modes':'G004','after-switch':'G002'}
SRC={'resume':{'course'},'modes':{'course','resume'},'loss':{'course','resume'},'after-switch':{'loss'},'plain':{'course','loss'}}
class FormalGateWindow(Window):
    """Only a stable, correctly titled (non-debug) native client is eligible.
    The existing observer still confirms same PID, handle, exact title and size
    immediately before WM_LBUTTONDOWN, and refuses if anything changed."""
    def __init__(self,title):
        super().__init__();self.title=title;self.previous=None;self.when=0
    def find(self,pid):
        current=super().find(pid)
        if not current or current[1]!=self.title or 'DEBUG' in current[1].upper():
            self.previous=None;self.when=0;return None
        if current!=self.previous:
            self.previous=current;self.when=time.monotonic();return None
        if time.monotonic()-self.when<.45:return None
        return current
def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()
def prior(case,path):
    if not path:
        if case in {'resume','modes','loss','after-switch'}:raise ValueError('supply the preceding M15 QA run directory name')
        return None
    if case not in SRC or not re.fullmatch(r'm15-player-(?:course|resume|loss)-[a-f0-9]{32}',str(path)):raise ValueError('only a matching local QA run basename may be selected')
    run=legacy.clean(BASE/path)
    v=legacy.read(run/'verdict.json')
    if v.get('ok') is not True or v['case'] not in SRC[case] or v.get('namespace')!=NS:raise ValueError('not a completed matching M15 formal QA run')
    folder=legacy.clean(run/'appdata'/NS)
    for name,want in v['banks_after'].items():
        if name not in ('state.a','state.b') or sha(legacy.clean(folder/'players/slot-main'/name))!=want:raise ValueError('source QA bank hash mismatch')
    if not v['banks_after']:raise ValueError('source has no actual bank')
    return (run,folder,v)
def banks(userdir):
    return {name:sha(legacy.clean(p)) for name in ('state.a','state.b') if (p:=userdir/'players/slot-main'/name).is_file()}
def run(case,src_run=None,timeout=360):
    if not 15<=timeout<=900:raise ValueError('short test time only')
    preflight(GAME)
    config=(GAME/'project.godot').read_text('utf-8-sig')
    if f'run/main_scene="{SCENE}"' not in config or f'config/custom_user_dir_name="{NS}"' not in config:raise ValueError('formal main scene/namespace not registered; no candidate substitution')
    if not legacy.idle():raise RuntimeError('game or Godot already in use')
    origin=prior(case,src_run);run=legacy.clean(BASE/('m15-player-'+case+'-'+uuid.uuid4().hex));run.mkdir(parents=True)
    env=legacy.isolated(run)
    for k in list(env):
        if k.startswith(('GG_M15_','GG_M14_','M8_','M9_','M10_','M11_','M12_','M13_','M14_','M15_')):env.pop(k)
    env['GG_M15_EVIDENCE']=str(run)
    userdir=legacy.clean(Path(env['APPDATA'])/NS)
    if userdir.exists():raise RuntimeError('fresh accounts only')
    ro=case=='gate'
    if origin:
        _,previous,v=origin
        ds=legacy.clean(userdir/'players/slot-main');ds.mkdir(parents=True)
        for name in v['banks_after']:
            shutil.copyfile(legacy.clean(previous/'players/slot-main'/name),legacy.clean(ds/name))
        if banks(userdir)!=v['banks_after']:raise RuntimeError('cold copied bank bytes mismatch')
        if case in ('resume','after-switch'):
            # Existing test-only comparison helper consumes a prior report, not a save pointer.
            env['GG_M14_EXPECTED']=str(legacy.clean(origin[0]/'native.json'))
    want=hashlib.sha256((GAME/'data/opentracks_terms.txt').read_text('utf-8-sig').strip().encode()).hexdigest()
    terms=legacy.clean(userdir/'audio_terms.sha256')
    if not ro:
        userdir.mkdir(exist_ok=True);terms.write_text(want,encoding='ascii')
    sentinels={}
    for old in ('GardenGuardCandidateM14','GardenGuardS1'):
        s=legacy.clean(Path(env['APPDATA'])/old/'synthetic.marker');s.parent.mkdir()
        s.write_bytes(os.urandom(32));sentinels[s]=sha(s)
    plain=case in ('gate','plain')
    cmd=[native_engine(legacy.engine()),'--path',str(GAME),'--log-file',str(run/'godot.log')]
    if not plain:cmd+=['--script',SCRIPT]
    cmd+=['--','--test-user']+([] if plain else ['--qa='+case])
    first=banks(userdir)
    info={'case':case,'namespace':NS,'default_scene':SCENE,'plain_default':plain,'evidence_type':'native source, input-driven; not human QA','argv':cmd,'terms':'no receipt, decline only' if ro else 'synthetic already accepted fixture only; no personal agreement','dirs':{k:env[k] for k in ('APPDATA','LOCALAPPDATA','TEMP','TMP')},'source':origin[0].name if origin else None,'initial_banks':first}
    legacy.write_json(run/'input.json',info);print(run,flush=True)
    with desktop_lock():
        if not legacy.idle():raise RuntimeError('Godot is already running; not opened')
        if not plain:
            code=run_guarded(cmd,env=env,logfile=run/'engine.log',timeout=timeout,cwd=GAME)
        else:
            check_memory()
            with (run/'engine.log').open('wb') as log:
                child=subprocess.Popen(cmd,cwd=GAME,env=env,stdout=log,stderr=subprocess.STDOUT)
                try:
                    observer=FormalGateWindow(re.search(r'^config/name="([^"]+)"',config,re.M).group(1)) if ro else Window()
                    info['plain_observation']=observer.observe(child,run,'first-refuse' if ro else 'clean-reopen')
                    code=child.wait(timeout=15)
                except BaseException as exc:
                    if child.poll() is None:child.kill();child.wait(timeout=10)
                    legacy.write_json(run/'stopped.json',dict(info,error=str(exc)))
                    raise
        if not legacy.idle():raise RuntimeError('process did not exit; no retry')
    after=banks(userdir)
    result={} if plain or not (run/'native.json').is_file() else legacy.read(run/'native.json')
    errors,notes=engine_errors('\n'.join(x.read_text('utf8',errors='replace') for x in run.glob('*.log')))
    safe=all({x.name for x in p.parent.iterdir()}=={'synthetic.marker'} and sha(p)==h for p,h in sentinels.items())
    receipt=(terms.read_text('ascii') if terms.exists() else None)
    issues=[]
    if not safe:issues.append('isolated legacy sentinel changed')
    if code!=0 or errors:issues.append('nonzero exit or Godot errors')
    if ro and (after or receipt is not None):issues.append('decline must leave bank and consent empty')
    if not ro and (not after or receipt!=want):issues.append('formal save or explicit synthetic receipt unavailable')
    if not plain and (not result.get('complete') or result.get('failures') or not result.get('checks')):issues.append('real native observer incomplete or failed')
    if not plain and result.get("complete"):
        try: verify_live(result.get("ready",{}).get("source_witness",{}),GAME)
        except (ValueError,OSError,KeyError,TypeError) as exc: issues.append(str(exc))
    info["qualification_scope"]="native formal source with live witness" if not plain else "terms/cold-start process check only; no full runtime source signature"
    verification=dict(info,ok=not issues,exit_code=code,errors=errors,notes=notes,issues=issues,checks=len(result.get('checks',[])),failures=result.get('failures',[]),banks_after=after,terms_after=receipt,legacy_untouched=safe)
    if plain and not ro and origin:
        expected='G002' if origin[2]['case']=='loss' else 'G004'
        # The displayed heading can be localized. Exact persisted level is independently proven by the observer.
        verification['restored_expected']=expected
    legacy.write_json(run/'verdict.json',verification)
    print(json.dumps({k:verification[k] for k in ('case','ok','checks','failures','issues','exit_code')},ensure_ascii=False),flush=True)
    return 0 if verification['ok'] else 1
if __name__=='__main__':
    a=argparse.ArgumentParser(description=__doc__);a.add_argument('case',choices=('gate','plain',*LEVELS));a.add_argument('--from-run');a.add_argument('--timeout',type=int,default=360)
    args=a.parse_args();raise SystemExit(run(args.case,args.from_run,args.timeout))
