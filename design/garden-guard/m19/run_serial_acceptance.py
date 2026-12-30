"""Ordered final M19 check, never parallelizes engines. Failed jobs are retained and
are NEVER automatically retried. Operator chooses next test/range after inspection."""
import sys,subprocess,time,os
from pathlib import Path
ROOT=Path(__file__).resolve().parents[3]
sys.path.insert(0,str(ROOT/'tools'));from m19_acceptance import PY,write,new_run,identity
base=['tools/m19_acceptance.py','probe']
TASKS={'talent':base+['m19_talent_probe','--visible','--timeout','100'],
'album':base+['m19_album_test','--fixture-terms','--visible','--capture','--timeout','130'],
'pack':base+['m19_pack_flow_test','--fixture-terms','--visible','--capture','--timeout','140'],
'honors':base+['m19_honors_test','--timeout','95'],
'g004':base+['m19_honor_natural','--timeout','105'],
'normal':base+['m19_honor_view_test','--case','normal','--visible','--capture','--timeout','80'],
'small':base+['m19_honor_view_test','--case','small','--visible','--capture','--timeout','80'],
'large':base+['m19_honor_view_test','--case','large','--visible','--capture','--timeout','80'],
'nav':base+['m19_navigation_test','--fixture-terms','--visible','--capture','--timeout','105'],
'cold':['tools/m19_cold_pair.py'],'preview-card':['tools/play_m19_preview.py','collection','--verify'],
'preview-honor':['tools/play_m19_preview.py','honors','--verify']}
def main():
    jobs=sys.argv[1:]
    if not jobs or len(set(jobs))!=len(jobs) or any(key not in TASKS for key in jobs):raise ValueError('Specify distinct jobs: '+str(list(TASKS)))
    from play_level import idle
    if not idle():raise RuntimeError('Existing Godot, no action')
    p=new_run('serial-cohort');sig=identity()['source'];q=[];print(p,flush=True)
    for n in jobs:
        if not idle() or identity()['source']!=sig:raise RuntimeError('Intervening engine or source change; no startup')
        cmd=PY+TASKS[n];path=p/(n+'.log');st=time.monotonic()
        with path.open('wb') as f:r=subprocess.run(cmd,cwd=ROOT,stdout=f,stderr=subprocess.STDOUT,timeout=240).returncode
        end=identity()['source'];q.append(dict(job=n,rc=r,source=sig,end_source=end,engine_exited=idle(),time=round(time.monotonic()-st,3),log=path.name))
        write(p/'cohort.json',dict(ok=r==0 and len(q)==len(jobs) and end==sig,ordered=jobs,runs=q));print(n,r,path,flush=True)
        if r or not idle() or end!=sig:return 1
    return 0
if __name__=='__main__':raise SystemExit(main())
