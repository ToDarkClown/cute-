"""X03 short safety and presentation replays; skips global input, no live OS data."""
import os, sys, time
from pathlib import Path
from native import idle, dump, read, sha, BASE, HERE, EXE, ROOT, desktop_lock, launch
from cross import invoke
from studio_guard import run_guarded
os.environ['GODOT_BIN']=EXE
from run_s5_runtime import run

def own_view(stage, card):
    display=card=='T15b'
    mode='native' if display else 'logic'
    env=dict(os.environ, GARDEN_GUARD_REPORT_DIR=str(stage))
    for key in ('APPDATA','LOCALAPPDATA','TEMP','TMP'):
        (stage/key.lower()).mkdir()
        env[key]=str(stage/key.lower())
    flags=['--resolution','268x282'] if display else ['--headless']
    cmd=[EXE,'--path',str(ROOT/'game'),*flags,'--audio-driver','Dummy','--accessibility','disabled',
         '--script',str(HERE.parent/card/(mode+'.gd')),'--quit-after','900','--',str(stage),mode,'--test-user']
    with desktop_lock():
        idle()
        try:
            if display:
                code=launch(cmd,env,stage,120)
            else:
                code=run_guarded(cmd,env=env,logfile=stage/'engine.log',timeout=95,cwd=ROOT)
        finally:
            idle()
    log=(stage/'engine.log').read_text('utf8',errors='replace')
    print(log[-530:],code,flush=True)
    if code or 'ERROR:' in log or 'WARNING:' in log:
        raise SystemExit('STOP: '+str(stage))
    return stage/'result.json'

def main():
    assert sys.flags.optimize==0 and sys.argv[-1]=='--test-user'
    job=sys.argv[1]
    assert job in ('legacy','safety','typing','render')
    out=BASE/('S6-X03-'+job+'-'+str(time.time_ns()))
    out.mkdir()
    print(out,flush=True)
    rows={}
    os.environ['P01_POST_HELPER']=str(HERE.parent/'P01/post_p01.py')
    os.environ['P01_PYTHON']=sys.executable
    jobs={'legacy':('s5_typing_test','s6_pet_gesture_test','s6_pet_sleep_test','s6_pet_bed_test'),
          'safety':('P10','P11','P11-pieces','P12','W03','W05'),
          'typing':('T11','T12','T13','T14'),'render':('T15b',)}
    for card in jobs[job]:
        stage=out/card
        stage.mkdir()
        if job=='legacy':
            os.environ['GARDEN_GUARD_REPORT_DIR']=str(stage)
            with desktop_lock():
                idle()
                try:
                    run(card,extra=['--simulation-only'] if card=='s5_typing_test' else [],timeout=108)
                finally:
                    idle()
            target=stage/(card+'.json')
        elif card=='T11':
            # Historical T11 seeks to 26s. T12 provides its current five-minute
            # cadence replay without rewriting that snapshot or its assertions.
            target=invoke(stage,HERE.parent/'T12'/'proof.py',['cadence'])/'result.json'
        elif job=='safety':
            args=['--furniture'] if card=='P11-pieces' else []
            target=invoke(stage,HERE.parent/card[:3]/'run.py',args)/'result.json'
        else:
            target=own_view(stage,card)
        report=read(target)
        assert not report['failures'] and int(report['assertions'])>0
        rec={'report':target.relative_to(BASE).as_posix(),'sha256':sha(target),'assertions':report['assertions']}
        if job=='render':
            control=read(HERE.parent/card/'native-result.json')
            old={x['case']:x for x in control['samples']}
            now={x['case']:x for x in report['samples']}
            assert len(old)==len(now)==324 and now.keys()==old.keys()
            rec.update(alpha_changed=report['alpha_changed'],alpha_compared=report['alpha_compared'],
                       max_tip_error=report['max_tip_error'],samples=len(now),
                       changed=[k for k in now if now[k]!=old[k]])
        print(rec,flush=True)
        rows[card]=rec
        dump(out/'replay.json',rows)
if __name__=='__main__':
    main()
