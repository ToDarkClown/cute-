"""Probe our independently built Windows candidate: two consent refusals and two synthetic
post-consent starts. Never accepts terms for an actual user. No Python/editor/source in player path."""
import argparse,hashlib,os,shutil,subprocess,uuid
from pathlib import Path
import play_m14 as p
from m14_candidate_build import preflight,sh
from m14_pack_window import Window
from studio_guard import desktop_lock,check_memory
from check_assets import engine_errors
import opentracks_release as music
import license_registry

def bind_natural(source,proof):
    """Only a verified completed SOURCE test's own disposable accounts. Never copy actual user data."""
    path=p.clean(source)
    if path.name!='native.json' or path.parent.parent!=p.R/'tmp/checks' or not path.parent.name.startswith('m14-native-course-'):
        raise ValueError('expected an isolated natural course receipt')
    receipt=p.read(path)
    if not receipt.get('complete') or receipt.get('failures') or receipt.get('ready',{}).get('outgoing',{}).get('current')!='G004':
        raise ValueError('natural G004 completion proof required')
    old=p.clean(Path(p.read(path.parent/'input.json')['slot']))
    if old.parent!=p.STORE or not old.name.startswith('profile-') or p.clean(old/p.MARK).read_bytes()!=p.NAMESPACE.encode('ascii'):
        raise ValueError('untrusted natural test slot')
    new=p.new_slot(proof/'tmp/m14-profiles')
    dst=p.clean(new/'players/slot-main');dst.mkdir(parents=True)
    copies={}
    for name in ('state.a','state.b'):
        bank=p.clean(old/'players/slot-main'/name)
        if bank.is_file():
            if not 44<bank.stat().st_size<=32*1024*1024:raise ValueError('wrong bank size')
            shutil.copy2(bank,dst/name)
            if sh(bank)!=sh(dst/name):raise RuntimeError('bank changed while copying')
            copies[name]=sh(bank)
    if not copies:raise ValueError('no natural player banks')
    return new,dict(verified_source=str(path),receipt_sha256=sh(path),banks=copies)

def smoke(exe,prior=None):
    exe=p.clean(exe)
    if os.name!='nt' or exe.name!='GardenGuardCandidateM14.exe' or exe.is_relative_to(p.R) or not exe.is_file():raise ValueError('new external local M14 executable only')
    out=exe.parent;stage=out.parent
    if not all(c in str(out) for c in (' ','&')) or not any('\u4e00'<=c<='\u9fff' for c in str(out)):raise ValueError('need Chinese+space+& package path')
    if (out/'project.godot').exists() or any((out/k).exists() for k in ['game','scripts','tests','tools','design','tmp']):raise ValueError('not a standalone package directory')
    ready=preflight()
    if not ready['can_build_complete']:raise ValueError('source rights/input preflight blocked')
    pack=exe.with_suffix('.pck');packed=p.read(stage/'evidence/actual-packed-files.json')
    if not packed.get('ok') or sh(pack)!=packed.get('pck_sha256') or sh(exe)!=packed.get('exe_sha256'):raise ValueError('audited binary pair mismatch')
    music.check_pack(pack,packed['entries'])
    rights=license_registry.check_staged(out)
    if not rights['ok'] or (out/'AUDIO-TERMS.txt').read_bytes()!=(music.GAME/music.TERMS).read_bytes():raise ValueError('installed rights/terms mismatch')
    proof=stage/('standalone-evidence-'+uuid.uuid4().hex);proof.mkdir()
    slot=p.new_slot(proof/'tmp/m14-profiles');banks=slot/'players/slot-main';observer=Window()
    want=hashlib.sha256((out/'AUDIO-TERMS.txt').read_text('utf8').strip().encode('utf8')).hexdigest()
    cases=[]
    sequence=['first-refuse','fresh-reopen','qa-post-consent','qa-post-consent-resume']
    origin={}
    if prior:sequence.append('qa-g004-source-reopen')
    sequence.append('qa-default-no-slot')
    for case in sequence:
        if case=='qa-g004-source-reopen':
            slot,origin=bind_natural(prior,proof);banks=slot/'players/slot-main'
        run=proof/case;run.mkdir();env=p.isolated(run)
        env['PATH']=str(Path(os.environ['SystemRoot'])/'System32')+';'+os.environ['SystemRoot']
        for key in ('PYTHONPATH','GODOT_BIN','GODOT4_BIN','GODOT_PATH'):env.pop(key,None)
        if case!='qa-default-no-slot':
            env.update(GG_M14_PROFILE_ROOT=str(slot),GG_M14_SLOT='main')
        else:
            # No developer slot selection. The real application namespace must receive the
            # new test user's save under this disposable AppData, never GardenGuardS1.
            banks=Path(env['APPDATA'])/p.NAMESPACE/'players/slot-main'
        appdata=p.clean(Path(env['APPDATA']));sentinel=appdata/'GardenGuardS1/synthetic-only.marker'
        sentinel.parent.mkdir();sentinel.write_bytes(os.urandom(79));before=sh(sentinel)
        receipt=appdata/p.NAMESPACE/'audio_terms.sha256'
        starting={x.name:sh(x) for x in banks.glob('state.*') if x.is_file()}
        if bool(starting)!=(case in ('qa-post-consent-resume','qa-g004-source-reopen')):raise ValueError('unexpected initial slot state')
        gate=case in ('first-refuse','fresh-reopen')
        if not gate:
            # This is an explicit, synthetic branch fixture in our brand-new isolated test directory.
            # No production owner or end-user acceptance, no click of the Agree button, no real profile.
            if appdata.parent!=run or appdata.name!='appdata' or receipt.exists():raise ValueError('unsafe fixture')
            receipt.parent.mkdir();receipt.write_text(want,'ascii')
        cmd=[str(exe),'--windowed','--resolution','1280x720','--log-file',str(run/'godot.log'),'--','--test-user']
        scope='fresh terms UI and real decline' if gate else 'synthetic post-consent state; real package and player slot'
        r=dict(case=case,argv=cmd,cwd=str(out),scope=scope,explicit_dev_slot='GG_M14_PROFILE_ROOT' in env,actual_banks_root=str(banks),before=starting,environment={k:env[k] for k in ('PATH','APPDATA','LOCALAPPDATA','TEMP','TMP')})
        with desktop_lock():
            if not p.idle():raise RuntimeError('existing Godot or game; no second instance')
            check_memory()
            with (run/'stdout.log').open('wb') as log:
                child=subprocess.Popen(cmd,cwd=out,env=env,stdout=log,stderr=subprocess.STDOUT)
                try:r.update(observer.observe(child,run,case));r['exit_code']=child.wait(timeout=12)
                except Exception as exc:
                    if child.poll() is None:child.kill();child.wait(timeout=9)
                    p.write_json(run/'failure.json',dict(r,reason=str(exc)));raise
            if not p.idle():raise RuntimeError('game did not exit')
        d='\n'.join(x.read_text('utf8',errors='replace') for x in run.glob('*.log'));errors,notes=engine_errors(d)
        after={x.name:sh(x) for x in banks.glob('state.*') if x.is_file()}
        legacy_files={e.relative_to(sentinel.parent).as_posix():sh(e) for e in sentinel.parent.rglob('*') if e.is_file()}
        legacy_dirs=[e.name for e in sentinel.parent.iterdir() if e.is_dir()]
        r.update(engine_errors=errors,environment_notes=notes,after=after,untouched_legacy=(legacy_files=={sentinel.name:before} and not legacy_dirs),legacy_files=legacy_files,legacy_extra_dirs=legacy_dirs,screenshot_sha256=sh(run/'client.png'),terms_receipt='absent' if not receipt.exists() else receipt.read_text('ascii'))
        if not gate:
            expected_level='G004' if case=='qa-g004-source-reopen' else 'G001'
            if ' '+expected_level+' ' not in r['title']:r['engine_errors'].append('expected actual level '+expected_level+' in native title')
        if case=='qa-g004-source-reopen':r['natural_source']=origin
        cases.append(r);p.write_json(run/'verification.json',r)
        if r['exit_code'] or errors or not r['untouched_legacy'] or (gate and (after or receipt.exists())) or (not gate and (not after or r['terms_receipt']!=want)):raise RuntimeError('failed standalone acceptance: '+str(run))
    p.write_json(proof/'verification.json',dict(schema='m14.standalone-smoke/2',pck_sha256=sh(pack),exe_sha256=sh(exe),cases=cases,actual_music_streams=len(music.tracks()),staged_license_components=rights['components'],human_acceptance=False,public_distribution=False))
    return proof

if __name__=='__main__':
    a=argparse.ArgumentParser(description=__doc__);a.add_argument('exe',type=Path);a.add_argument('--natural-receipt',type=Path);q=a.parse_args();print(smoke(q.exe,q.natural_receipt))

