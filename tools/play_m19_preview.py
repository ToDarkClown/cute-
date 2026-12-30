"""Launch a user-operated collection preview. No export, no actual profile or M18 writes."""
import argparse,hashlib,os,sys
from pathlib import Path
from m19_acceptance import ROOT,GAME,checked,isolation,new_run,identity,write
from play_level import idle
from play_m14 import engine
from studio_guard import run_guarded,desktop_lock,native_engine
from check_assets import engine_errors
def main():
    ap=argparse.ArgumentParser(description=__doc__);ap.add_argument('view',choices=['collection','honors']);ap.add_argument('--prepare-only',action='store_true');ap.add_argument('--verify',action='store_true',help='developer smoke, default is always manual');a=ap.parse_args()
    src=GAME/'tests/m19_player_preview.gd'
    if not src.is_file():raise FileNotFoundError(src)
    with desktop_lock():
        if not idle():raise RuntimeError('Close the current game/editor first; no process was interrupted.')
        run=new_run('manual-preview-'+a.view);env,d=isolation(run)
        profile=checked(Path(d['APPDATA'])/'GardenGuard');profile.mkdir()
        terms=(GAME/'data/opentracks_terms.txt').read_text('utf-8-sig').strip()
        if not terms:raise ValueError('Missing approved project terms for the isolated QA fixture')
        (profile/'audio_terms.sha256').write_text(hashlib.sha256(terms.encode()).hexdigest(),'ascii')
        args=[native_engine(engine()),'--path',str(GAME),'--log-file',str(run/'godot.log'),'--script','res://tests/m19_player_preview.gd','--','--m19-preview='+a.view,'--test-user']
        print('M19 interactive sandbox. Use the preview toolbar to change progress, or close the window. No permanent collection, payout or player consent is recorded. Evidence:',run,flush=True)
        if a.prepare_only:return 0
        if a.verify:
            args.append('--m19-verify='+str(run/'preview.json'))
            before=identity();write(run/'before.json',before)
        rc=run_guarded(args,env=env,logfile=run/'engine.log',timeout=65 if a.verify else 1500,cwd=GAME)
        if not idle():raise RuntimeError('Owned session ended but another engine is present; do not relaunch automatically.')
        fatal,_=engine_errors((run/'engine.log').read_text('utf-8',errors='replace'))
        if a.verify:
            import json
            after=identity();write(run/'after.json',after);v=json.loads((run/'preview.json').read_bytes()) if (run/'preview.json').is_file() else {}
            good=rc==0 and not fatal and before['source']==after['source'] and v.get('ok') is True
            write(run/'verify.json',dict(ok=good,source_before=before['source'],source_after=after['source'],engine_exited=True,checks=v,scope='Actual interactive launcher, developer smoke branch; no hardware or player testing'))
            if not good:return 1
        if rc or fatal:raise RuntimeError('See retained preview log: '+str(run))
        return 0
if __name__=='__main__':raise SystemExit(main())
