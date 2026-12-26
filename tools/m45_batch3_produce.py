"""Sequential, isolated, replayable Q09-Q30 freeze. An interrupted pass can resume.
Stage under tmp/checks first; do not revise any of the historical twenty-four files.
"""
import argparse, hashlib, json, os, sys, time
from pathlib import Path
from m45_contract import ROOT,FROZEN,BRIEFS,SCHEMA,canonical,digest,verify,HISTORICAL_BRIEFS,frozen_index
from m45_generate import generate_set,atomic,versions,prior_catalogue

def stage_file(root,qid):return root/qid/'selection.json'
def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('--stage',required=True,type=Path)
    p.add_argument('--only',nargs='+')
    p.add_argument('--publish',action='store_true')
    p.add_argument('--resume',action='store_true')
    args=p.parse_args();root=args.stage.resolve()
    if not root.is_relative_to((ROOT/'tmp/checks').resolve()):raise ValueError('staging must be inside project tmp/checks')
    root.mkdir(parents=True,exist_ok=True);earlier=[];index={'version':SCHEMA,'edition':'batch3/1','briefs':{},'files':{}}
    for q,b in BRIEFS.items():
        if q in HISTORICAL_BRIEFS:continue
        files=[root/q/(q+'-'+letter+'.json') for letter in 'ABC'];sel=stage_file(root,q)
        fixed=versions(q)
        cache=(sel.is_file() and all(f.is_file() for f in files))
        if (args.only and q not in args.only) or (args.resume and cache):
            if not cache:continue
            rr=json.loads(sel.read_bytes());group=[json.loads(f.read_bytes()) for f in files]
            for c in group:verify(c)
            if rr['versions']!=fixed or rr.get('prior')!=[c['candidate_id'] for c in earlier]:
                if args.only and q not in args.only:raise ValueError('stale staged group '+q)
                cache=False
            else:cache=True
        else:cache=False
        if not cache:
            now=time.perf_counter();cat=prior_catalogue(q,earlier);r=generate_set(q,catalogue=cat)
            rr={k:v for k,v in r.items() if k!='top'};rr['prior']=[c['candidate_id'] for c in earlier];rr['elapsed_s']=round(time.perf_counter()-now,2)
            atomic(sel,rr)
            print(q,'routes',rr['statistics']['distinct_routes'],'scene_valid',rr['statistics']['valid'],'top',len(r['top']),'time',rr['elapsed_s'],flush=True)
            if len(r['top'])!=3 or rr['statistics']['distinct_routes']!=b.get('route_budget',24):
                print('UNFILLED',q,'diagnostic',sel,flush=True)
                continue
            group=r['top']
            for f,c in zip(files,group):atomic(f,c);verify(json.loads(f.read_bytes()))
        earlier+=group
        index['briefs'][q]=dict(recommended=group[0]['id'],top=[c['id'] for c in group],source=b['source'],region=b['region'],seed=b['seed'])
        index['files'].update({c['id']:c['id']+'.json' for c in group});atomic(root/'staged-index.json',index)
    if args.publish:
        if len(earlier)!=66 or len(index['briefs'])!=22:raise ValueError('incomplete batch; not published')
        protected={f.name:hashlib.sha256(f.read_bytes()).hexdigest() for f in FROZEN.glob('*.json') if f.name=='index.json' or f.stem.split('-')[0] in HISTORICAL_BRIEFS}
        for c in earlier:
            if c['versions']!=versions(c['qid']):raise ValueError('stale producer '+c['id'])
            verify(c);atomic(FROZEN/(c['id']+'.json'),c)
            if canonical(json.loads((FROZEN/(c['id']+'.json')).read_bytes()))!=canonical(c):raise ValueError('published content differs')
        atomic(FROZEN/'index-v3.json',index)
        assert len(frozen_index()['files'])==90
        if not all(hashlib.sha256((FROZEN/k).read_bytes()).hexdigest()==v for k,v in protected.items()):raise ValueError('historical content drift')
        atomic(root/'published.json',{'historical':protected,'files':{c['id']:hashlib.sha256((FROZEN/(c['id']+'.json')).read_bytes()).hexdigest() for c in earlier}})
        print('PUBLISHED',len(earlier),len(index['briefs']),flush=True)
    return 0 if args.only or len(earlier)==66 else 1
if __name__=='__main__':sys.exit(main())
