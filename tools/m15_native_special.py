"""M15 controlled native final qualification: current source, formal banks, no real account.
Each process uses brand-new APPDATA/LOCALAPPDATA/TEMP/TMP, with --test-user.
Run only in the root-assigned serial Godot test slot. No package/export or long soak.
"""
from __future__ import annotations
import argparse, hashlib, json, os, subprocess, time, uuid, wave, shutil
from pathlib import Path
import play_m14 as play
from studio_guard import desktop_lock, native_engine, run_guarded, check_memory
from check_assets import engine_errors
from opentracks_release import tracks
ROOT=play.R
PROJECT=ROOT/'game'
NAMESPACE='GardenGuard'
FOUR=('APPDATA','LOCALAPPDATA','TEMP','TMP')
SCRIPTS={'paths':'m14_save_probe','matrix':'m14_save_probe','seed':'m14_save_probe','interrupted':'m14_save_probe','verify':'m14_save_probe','wallet':'m14_wallet_probe','card':'m14_card_probe','resources':'m14_resource_probe','media':'m15_media_probe','copy':'m15_player_copy_probe'}

def hash_file(p): return hashlib.sha256(p.read_bytes()).hexdigest()
def copy_banks(source,dest):
    a=play.clean(source); b=play.clean(dest)
    assert a.is_relative_to(ROOT/'tmp/checks') and b.is_relative_to(ROOT/'tmp/checks')
    assert not b.exists()
    b.mkdir(parents=True)
    for name in ('state.a','state.b','slot.new'):
        s=a/name
        if s.is_file():
            assert s not in (b/name,)
            shutil.copyfile(s,b/name)
            assert hash_file(s)==hash_file(b/name)
    assert (b/'state.a').is_file()

def media_inputs(folder):
    src=PROJECT/'tests/m11_fx_audio'
    offsets=play.read(src/'manifest.json')['clips']; expected={}
    with wave.open(str(src/'one_shots.wav'),'rb') as pcm:
        assert (pcm.getnchannels(),pcm.getsampwidth(),pcm.getframerate())==(1,2,24000)
        for key,row in offsets.items():
            pcm.setpos(row['start']);data=pcm.readframes(row['frames']);assert len(data)==2*row['frames']
            expected[key]={'frames':row['frames'],'sha256':hashlib.sha256(data).hexdigest()}
    assert len(expected)==31
    corgi={}
    for key in ('bite','paw'):
        with wave.open(str(PROJECT/'tests/m12_corgi'/f'{key}.wav'),'rb') as f:
            assert (f.getnchannels(),f.getsampwidth(),f.getframerate())==(1,2,24000)
            frames=f.getnframes();corgi[key]={'frames':frames,'sha256':hashlib.sha256(f.readframes(frames)).hexdigest()}
    play.write_json(folder/'inputs.json',dict(expected_pcm=expected,corgi_pcm=corgi,tracks=[{k:r[k] for k in ('id','mode','file','sha256')} for r in tracks()]))

def run(suite):
    assert play.idle(), 'A Godot/game process already running; stop.'
    setting=(PROJECT/'project.godot').read_text('utf8')
    assert 'run/main_scene="res://scenes/garden_guard/campaign.tscn"' in setting and 'config/custom_user_dir_name="GardenGuard"' in setting
    home=play.clean(ROOT/'tmp/checks'/('m15-native-special-'+uuid.uuid4().hex));home.mkdir(parents=True)
    print(home,flush=True); rows=[]; last_cold=None
    before={str(p.relative_to(ROOT)).replace('\\','/'):hash_file(p) for p in [PROJECT/'project.godot',PROJECT/'data/m14/index.json',*(PROJECT/'scripts/garden_guard/m14').glob('*.gd'),*(PROJECT/'tests'/f'{s}.gd' for s in set(SCRIPTS.values()))]}
    for phase in suite:
        assert play.idle(), 'Previous process not exited; stop.'
        case=home/phase;case.mkdir();env=play.isolated(case)
        for k in list(env):
            if k.startswith(('GG_M15_','M15_')):env.pop(k)
        env['GG_M14_EVIDENCE']=str(case);env['GG_M15_MEDIA_PROOF']=str(case)
        assert 'GG_M14_PROFILE_ROOT' not in env and 'GG_M14_SLOT' not in env
        base=Path(env['APPDATA'])/NAMESPACE;bank=base/'players/slot-main'
        if phase in ('interrupted','verify'):
            assert last_cold is not None;copy_banks(last_cold,bank)
        if phase=='card':
            # Explicitly synthetic previously-agreed fixture: never click agreement for a real person.
            base.mkdir(parents=True,exist_ok=False)
            terms=(PROJECT/'data/opentracks_terms.txt').read_text('utf8').strip()
            (base/'audio_terms.sha256').write_text(hashlib.sha256(terms.encode('utf8')).hexdigest(),encoding='ascii')
        if phase=='media':media_inputs(case)
        out=case/'result.json';log=case/'engine.log'
        args=[str(out),phase] if phase in ('paths','matrix','seed','interrupted','verify') else []
        cmd=[native_engine(play.engine()),'--headless','--audio-driver','Dummy','--accessibility','disabled','--path',str(PROJECT),'--script',f'res://tests/{SCRIPTS[phase]}.gd','--',*args,'--test-user','--m15-formal-qa']
        play.write_json(case/'invocation.json',dict(argv=cmd,isolation={k:env[k] for k in FOUR},scope='controlled formal namespace; source-only',synthetic_prior_consent=phase=='card'))
        check_memory();controlled_kill=phase in ('seed','interrupted')
        with desktop_lock():
            assert play.idle(), 'Another engine started; stop'
            if controlled_kill:
                with log.open('wb') as f:
                    proc=subprocess.Popen(cmd,stdout=f,stderr=subprocess.STDOUT,env=env,cwd=PROJECT)
                    try:
                        until=time.monotonic()+35;receipt=None
                        while proc.poll() is None and time.monotonic()<until:
                            if out.is_file():
                                try:receipt=play.read(out);break
                                except (ValueError,PermissionError):pass
                            time.sleep(.05)
                        assert receipt and not receipt['done'] and not receipt['failures'] and receipt['native_pid']==proc.pid and proc.poll() is None, 'Durable marker absent; stop'
                        proc.kill();rc=proc.wait(timeout=10)
                    finally:
                        if proc.poll() is None:proc.kill();proc.wait(timeout=8)
                last_cold=bank
            else:
                rc=run_guarded(cmd,env=env,logfile=log,timeout=120,cwd=PROJECT)
        assert play.idle(), 'Godot process remained; stop'
        raw=log.read_text('utf8',errors='replace');errors,env_errors=engine_errors(raw)
        if phase in ('wallet','card'):out=case/(phase+'.json')
        if phase=='media':out=case/'actual.json'
        if phase in ('resources','copy'):
            marker='M14_RESOURCE_QUALIFICATION ' if phase=='resources' else 'M15_PLAYER_COPY '
            matches=[x.partition(marker)[2] for x in raw.splitlines() if marker in x]
            if len(matches)==1:play.write_json(out,json.loads(matches[0]))
        receipt=play.read(out) if out.is_file() else {}
        passed=bool(receipt) and not errors and not env_errors and (controlled_kill or rc==0) and not receipt.get('failures',[]) and receipt.get('ok',True)
        if phase=='media':passed=passed and len(receipt.get('streams',[]))==11 and len(receipt.get('verified_combat_clips',[]))==31 and len(receipt.get('actual_corgi_foley',[]))==2
        if phase=='resources':passed=passed and receipt.get('map_packets')==300 and receipt.get('waves')==2652 and receipt.get('direct_before_choice')==52442 and receipt.get('home_faces')==124 and receipt.get('native_clips')==128
        if phase=='copy':passed=passed and bool(receipt.get('checks')) and not receipt.get('failed',[])
        if phase=='card':passed=passed and any(x.get('label')=='card cabinet uses formal bank' and x.get('ok') for x in receipt.get('checks',[]))
        row=dict(phase=phase,exit_code=rc,controlled_kill=controlled_kill,receipt=receipt,errors=errors,environment_errors=env_errors,ok=passed,original_dir=str(case),log_sha256=hash_file(log))
        rows.append(row);play.write_json(case/'verdict.json',row)
        play.write_json(home/'summary.json',dict(suite=suite,rows=rows,signatures_before=before,signatures_unchanged=all(hash_file(ROOT/k)==v for k,v in before.items())))
        print(phase, 'PASS' if passed else 'FAIL', len(receipt.get('checks',receipt.get('cases',[]))),flush=True)
        if not passed:return 1
    return 0

if __name__=='__main__':
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('suite',choices=('all','save','economy','media','resources','copy'))
    arg=p.parse_args().suite
    seq={'save':['paths','matrix','seed','interrupted','verify'],'economy':['wallet','card'],'media':['media'],'resources':['resources'],'copy':['copy']}
    raise SystemExit(run(sum(seq.values(),[]) if arg=='all' else seq[arg]))
