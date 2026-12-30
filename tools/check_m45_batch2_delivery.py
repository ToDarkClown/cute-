"""Run short isolated serial QA against exact staged frozen JSON. No player-profile writes."""
from pathlib import Path
import argparse, hashlib, json, shutil, subprocess, sys, time
from play_m3 import idle
from m45_contract import ROOT,FROZEN,verify,SPECIAL_MODULES
from m45_generate import atomic

def main():
    a=argparse.ArgumentParser(description=__doc__)
    a.add_argument('suite',choices=['models','special','pressure','legacy'])
    a.add_argument('--stage',type=Path);a.add_argument('--ids',nargs='*')
    o=a.parse_args()
    src=o.stage/'staged' if o.stage else FROZEN
    idx=json.loads((src/'index.json').read_bytes())
    review=ROOT/'tmp/checks/m45-reviewed';review.mkdir(exist_ok=True)
    receipt=ROOT/'tmp/checks'/('m45-batch2-'+o.suite+'-'+str(time.time_ns()));receipt.mkdir()
    runs=[];wanted=set(o.ids or [])
    print(receipt,flush=True)
    jobs=[]
    for qid,b in idx['briefs'].items():
        if o.suite=='legacy':
            if qid in SPECIAL_MODULES:continue
        elif qid not in SPECIAL_MODULES:continue
        for id in b['top']:
            if wanted and id not in wanted and qid not in wanted:continue
            if o.suite in ('models','legacy'):jobs.append((qid,id,['--battle','--qualify'] if o.suite=='models' or id==b['recommended'] else ['--build','--qualify']))
            elif id==b['recommended'] and o.suite=='special':jobs.append((qid,id,['--check','special']))
            elif id==b['recommended'] and o.suite=='pressure' and qid in ('Q05','Q07','Q08'):
                jobs.extend((qid,id,['--check','pressure'+str(n)]) for n in (18,24))
    if not jobs:raise ValueError("no jobs selected")
    for i,(qid,id,args) in enumerate(jobs):
        if not idle():raise RuntimeError("Godot not exited; stop")
        p=src/idx['files'][id];data=p.read_bytes();d=json.loads(data);verify(d)
        sha=hashlib.sha256(data).hexdigest()
        selected=review/(id+'-qa-'+sha[:12]+'.json')
        if not selected.is_file():shutil.copyfile(p,selected)
        assert hashlib.sha256(selected.read_bytes()).hexdigest()==sha
        before={q.name for q in receipt.parent.glob('m45-'+qid+'-*')}
        with (receipt/f'{i:02}-{id}.log').open('wb') as log:
            rc=subprocess.run([sys.executable,'-X','utf8',str(ROOT/'tools/play_m45.py'),'--legacy-test','--candidate-file',str(selected),*args],cwd=ROOT,stdout=log,stderr=subprocess.STDOUT).returncode
        paths=[q for q in receipt.parent.glob('m45-'+qid+'-*') if q.name not in before]
        path=paths[0] if len(paths)==1 else None
        name='m45_battle.json' if '--battle' in args or '--build' in args else 'm45_play.json'
        result=json.loads((path/name).read_bytes()) if path and (path/name).is_file() else {}
        ok=rc==0 and result.get('complete') and not result.get('failures') and idle() and path and hashlib.sha256((path/'candidate.json').read_bytes()).hexdigest()==sha
        natural=result.get('natural',[])
        win=any(r.get('phase')=='victory' for r in natural)
        row={'id':id,'candidate_id':d['candidate_id'],'sha256':sha,'args':args,'exit':rc,'verified':bool(ok),'natural_victory':win,'natural_outcomes':[[r.get('policy'),r.get('phase'),r.get('hp')] for r in natural],'failures':result.get('failures',[]),'path':str(path.relative_to(ROOT)) if path else None}
        if o.suite=='pressure':
            row['pressure']=result.get('ready',{}).get('pressure',{})
            row['performance_pass']=bool(row['pressure'].get('within_threshold'))
        runs.append(row);atomic(receipt/'index.json',{'suite':o.suite,'expected':len(jobs),'runs':runs})
        print(id, args[-1], 'exit',rc,'verified',bool(ok),'normal wins',win,row['path'],row['failures'],flush=True)
        if not idle():raise RuntimeError("Godot failed to exit; preserve all receipts")
    return 0 if all(r['verified'] and (o.suite!='models' or r['natural_victory']) and (o.suite!='pressure' or r.get('performance_pass')) for r in runs) else 1
if __name__=='__main__':raise SystemExit(main())
