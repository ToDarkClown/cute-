"""Preflight all three Q groups out of tree; atomically replace each validated file, then swap the manifest last."""
import argparse
import contextlib
import io
import json
import os
import sys
import time
import unittest
from pathlib import Path
import m45_contract as con
import m45_generate as gen

def run(publish=False):
    root=con.ROOT
    # A separate evidence directory for every run, including failures.
    out=root/'tmp/checks'/('m45-production-release-'+str(time.time_ns()))
    temp=out/'validated';out.mkdir(parents=True)
    protected={}
    for k in ('APPDATA','LOCALAPPDATA','TEMP','TMP'):
        dest=out/k;dest.mkdir();protected[k]=os.environ.get(k);os.environ[k]=str(dest)
    real=con.FROZEN;gen.FROZEN=con.FROZEN=temp
    try:
        results={}
        for q in con.BRIEFS:
            a=gen.generate_set(q);gen.freeze_result(a);results[q]=a
            gen.atomic(out/q/'selection.json',{k:v for k,v in a.items() if k!='top'})
            print('staged',q,a['statistics']['valid'],[c['candidate_id'] for c in a['top']],flush=True)
        # Independent second generation includes all rejections, distances and source receipts, not just seed.
        for q,a in results.items():
            b=gen.generate_set(q)
            if con.canonical(a)!=con.canonical(b):raise ValueError('第二次生产与首轮全量候选/拒因不同：'+q)
        sys.path.insert(0,str(root/'tools/tests'))
        suite=unittest.TestLoader().loadTestsFromNames(['test_m45_contract','test_m45_production_edits'])
        log=io.StringIO()
        r=unittest.TextTestRunner(stream=log,verbosity=2).run(suite);(out/'checks.log').write_text(log.getvalue(),encoding='utf8')
        if not r.wasSuccessful() or r.skipped:raise RuntimeError('专项或重抽未全部成功，停止发布；'+str(out/'checks.log'))
        diff={};index=json.loads((temp/'index.json').read_text('utf8'))
        allnew={}
        for q,a in results.items():
            if gen.versions(q)!=a['versions']:raise ValueError('暂存期间组件变动：'+q)
            for d in a['top']:
                name=d['id']+'.json';con.verify(d);gen.require_frontline_seat(d['goal'],d['route'],d['scene'])
                oldp=real/name;old=None
                if oldp.is_file():
                    old=json.loads(oldp.read_text('utf8'));con.verify(old);gen.atomic(out/'previous'/name,old)
                diff[d['id']]={'before':old['candidate_id'] if old else None,'after':d['candidate_id'],'changed':[k for k in d['hashes'] if not old or d['hashes'][k]!=old['hashes'][k]]}
                allnew[name]=d
        gen.atomic(out/'change-summary.json',diff)
        if publish:
            gen.FROZEN=con.FROZEN=real
            # No process is asked to open a transient map during publication. Keep old versions above.
            if (real/'index.json').is_file():gen.atomic(out/'previous/index.json',json.loads((real/'index.json').read_text('utf8')))
            for name,d in allnew.items():gen.atomic(real/name,d)
            for q,a in results.items():
                b=a['brief'];p=root/'tmp/checks/m45-production'/q/f"{b['region']}-{b['seed']}"
                gen.atomic(p/'selection.json',{k:v for k,v in a.items() if k!='top'})
                for d in a['top']:gen.atomic(p/(d['id']+'.json'),d)
            gen.atomic(real/'index.json',index)
            for name,d in allnew.items():
                if con.canonical(json.loads((real/name).read_text('utf8')))!=con.canonical(d):raise RuntimeError('发布复读失败：'+name)
        gen.atomic(out/'result.json',{'state':'published' if publish else 'stage_only','maps':len(allnew),'tests':r.testsRun,'full_replays':3,'data':diff})
        print(out, 'published' if publish else 'stage_only',r.testsRun,'tests',flush=True)
    finally:
        gen.FROZEN=con.FROZEN=real
        for k,v in protected.items():
            if v is None:os.environ.pop(k,None)
            else:os.environ[k]=v

if __name__=='__main__':
    ap=argparse.ArgumentParser(description=__doc__);ap.add_argument('--publish',action='store_true')
    run(ap.parse_args().publish)
