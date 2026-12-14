"""Re-check T15 preferences on fresh test profiles. Never touch player data."""
import os, sys, shutil, time
from native import ROOT, HERE, EXE, PROFILE, BASE, read, dump, sha, idle, desktop_lock
from studio_guard import run_guarded

def main():
    assert not sys.flags.optimize and sys.argv[1:]==['--test-user']
    out=BASE/('S6-X03-settings-'+str(time.time_ns()))
    out.mkdir()
    print(out,flush=True)
    reports={}
    for letter,m1,m2,key in [('a','rich','simple','typing_feedback_level'),
                             ('b','sport','cloud','typing_desk_theme'),
                             ('c','feather','paw','typing_tone')]:
        card='T15'+letter
        seed=None
        for mode in ('write',m1,m2,'legacy'):
            tag='S6-'+card+'-'+mode
            stage=out/tag
            stage.mkdir()
            env=dict(os.environ,GARDEN_GUARD_REPORT_DIR=str(stage))
            for k in ('APPDATA','LOCALAPPDATA','TEMP','TMP'):
                (stage/k.lower()).mkdir()
                env[k]=str(stage/k.lower())
            dest=stage/PROFILE
            if seed:
                assert seed.resolve().is_relative_to(out.resolve())
                dest.parent.mkdir(parents=True)
                if mode=='legacy':
                    data=read(seed)
                    del data['settings'][key]
                    dump(dest,data)
                else:
                    shutil.copyfile(seed,dest)
                    assert sha(seed)==sha(dest)
            cmd=[EXE,'--path',str(ROOT/'game'),'--headless','--audio-driver','Dummy','--accessibility','disabled',
                 '--script',str(HERE.parent/card/'logic.gd'),'--quit-after','900','--',str(stage),mode,'--test-user']
            with desktop_lock():
                idle()
                try:
                    code=run_guarded(cmd,env=env,logfile=stage/'engine.log',timeout=95,cwd=ROOT)
                finally:
                    idle()
            log=(stage/'engine.log').read_text('utf8',errors='replace')
            print(tag,log[-460:],code,flush=True)
            if code or 'ERROR:' in log or 'WARNING:' in log:
                raise SystemExit('STOP '+str(stage))
            target=stage/'result.json'
            result=read(target)
            assert not result['failures'] and result['assertions']>0 and result['phase']==mode
            reports[tag]={'report':target.relative_to(BASE).as_posix(),'sha256':sha(target),'assertions':result['assertions']}
            dump(out/'replay.json',reports)
            seed=dest
    print('preferences passed',sum(item['assertions'] for item in reports.values()),flush=True)
if __name__=='__main__':main()
