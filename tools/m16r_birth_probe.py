"""Headless short controlled birth fixture, only temporary isolated paths."""
import json,uuid
from pathlib import Path
import play_m14 as legacy
from studio_guard import desktop_lock,run_guarded,native_engine
ROOT=Path(__file__).resolve().parent.parent
def main():
    evidence=legacy.clean(ROOT/'tmp/checks'/('m16r-births-'+uuid.uuid4().hex))
    evidence.mkdir(parents=True);env=legacy.isolated(evidence)
    for k in list(env):
        if k.startswith(('GG_M14_','GG_M15_','M8_','M9_','M10_','M11_','M12_','M13_','M14_','M15_')):env.pop(k)
    cmd=[native_engine(legacy.engine()),'--headless','--path',str(ROOT/'game'),'--log-file',str(evidence/'godot.log'),'--script','res://tests/m16r_birth_probe.gd','--','--test-user']
    print(evidence,flush=True)
    with desktop_lock():
        if not legacy.idle():raise RuntimeError('engine already running')
        code=run_guarded(cmd,env=env,logfile=evidence/'engine.log',timeout=50,cwd=ROOT/'game')
        if not legacy.idle():raise RuntimeError('engine still running; no retry')
    print((evidence/'engine.log').read_text('utf8',errors='replace'))
    return code
if __name__=='__main__':raise SystemExit(main())
