"""Optional local standalone verification AFTER positive real pack+license receipt.
Never starts from repo, uses a project path, or reads/changes an actual legacy profile."""
import argparse, hashlib, os, re, subprocess, time, uuid
from pathlib import Path
import play_m14 as p
from m14_candidate_build import preflight,sh
from studio_guard import desktop_lock,run_guarded
from check_assets import engine_errors
def smoke(exe):
    exe=p.clean(exe)
    if os.name!='nt' or exe.name!='GardenGuardCandidateM14.exe' or exe.is_relative_to(p.R) or not exe.is_file():raise ValueError('new external local M14 executable only')
    out=exe.parent; stage=out.parent
    if not all(c in str(out) for c in (' ','&')) or not any('\u4e00'<=c<='\u9fff' for c in str(out)):raise ValueError('need a Chinese+space+& path for this acceptance')
    if (out/'project.godot').exists() or any((out/k).exists() for k in ['game','scripts','tests','tools','design','tmp']):raise ValueError('not a standalone package directory')
    ready=preflight()
    if not ready['can_build_complete']:raise ValueError('source license/required-track preflight BLOCKED; no launch')
    packed=p.read(stage/'evidence/actual-packed-files.json')
    if not packed.get('ok') or not packed.get('pck_sha256') or sh(exe.with_suffix('.pck'))!=packed['pck_sha256'] or sh(exe)!=packed['exe_sha256']:raise ValueError('audited binary pair does not match')
    proof=stage/('standalone-evidence-'+uuid.uuid4().hex);proof.mkdir()
    slot=p.new_slot(proof/'tmp/m14-profiles')
    cases=[]
    for i in [1,2]:
        run=proof/('run-'+str(i));run.mkdir();env=p.isolated(run)
        # Only the packaged binary and matched PCK exist at cwd. No Python, editor, PYTHONPATH or repo in its PATH.
        env['PATH']=str(Path(os.environ['SystemRoot'])/'System32')+';'+os.environ['SystemRoot']
        for key in ('PYTHONPATH','GODOT_BIN','GODOT4_BIN','GODOT_PATH'):env.pop(key,None)
        env.update(GG_M14_PROFILE_ROOT=str(slot),GG_M14_SLOT='main')
        sentinel=Path(env['APPDATA'])/'GardenGuardS1/synthetic-only.marker'
        sentinel.parent.mkdir();sentinel.write_bytes(os.urandom(79));before=sh(sentinel)
        banks=slot/'players/slot-main'
        previous=sorted(x.name for x in banks.glob('state.*')) if banks.exists() else []
        if (i==1 and previous) or (i==2 and not previous):raise ValueError('unexpected isolated bank starting state')
        cmd=[str(exe),'--log-file',str(run/'godot.log'),'--quit-after','220','--','--test-user']
        with desktop_lock():
            if not p.idle():raise RuntimeError('game/editor currently open')
            rc=run_guarded(cmd,env=env,logfile=run/'stdout.log',timeout=85,cwd=out)
            if not p.idle():raise RuntimeError('candidate did not exit')
        d='\n'.join(x.read_text('utf8',errors='replace') for x in run.glob('*.log'))
        errors,notes=engine_errors(d)
        after=sorted((x.name,sh(x)) for x in banks.glob('state.*') if x.is_file())
        case={'run':i,'cwd':str(out),'pid_observer':'single native Windows exe; guarded natural exit','argv':cmd,'engine_errors':errors,'environment_notes':notes,'rc':rc,'legacy_synthetic_untouched':sh(sentinel)==before,'previous_banks':previous,'after':after,'scope':'native opening/resume with forced short test exit only; not human or full gameplay'}
        cases.append(case);p.write_json(run/'verification.json',case)
        if rc or errors or not case['legacy_synthetic_untouched'] or not after:raise RuntimeError('failed standalone smoke: '+str(run))
    return proof
if __name__=='__main__':
    a=argparse.ArgumentParser(description=__doc__);a.add_argument('exe',type=Path)
    print(smoke(a.parse_args().exe))
