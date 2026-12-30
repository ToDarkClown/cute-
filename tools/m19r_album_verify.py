"""Comparable M19R native album regressions; no player saves, no retry or export."""
from __future__ import annotations
from argparse import Namespace
from pathlib import Path
import argparse,json
from m19_acceptance import probe,new_run,write,identity,ROOT,sha
import m19r_player_delta as delta

NAMES={'album':'m19_album_test','navigation':'m19_navigation_test','pack':'m19_pack_flow_test'}
def main():
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('suite',nargs='*',choices=tuple(NAMES),default=None);a=p.parse_args()
    suite=a.suite or list(NAMES)
    if len(set(suite))!=len(suite):raise ValueError('Duplicate tests not allowed')
    if delta.facts()!=json.loads((ROOT/delta.POLICY).read_bytes()):raise ValueError('Stale formal player art registration; no test started')
    dest=new_run('m19r-acceptance');start=identity();rows=[]
    print(dest,flush=True)
    for key in suite:
        args=Namespace(name=NAMES[key],visible=True,capture=True,fixture_terms=True,timeout=140,case=None)
        if identity()['source']!=start['source']:raise ValueError('Suite source changed before run; stopped')
        rc=probe(args)
        path=args.produced
        rec=json.loads((path/'receipt.json').read_bytes())
        rows.append(dict(name=key,path=path.relative_to(ROOT).as_posix(),receipt_sha256=sha(path/'receipt.json'),ok=not rc,assertions=rec['checks'],start_source=rec['pre'],end_source=rec['post'],images=len(list(path.glob('*.png'))),engine_exited=rec['engine_exited']))
        end=identity()
        all_ok=len(rows)==len(suite) and all(row['ok'] for row in rows) and start['source']==end['source']
        write(dest/'result.json',dict(source=start['source'],final_source=end['source'],head=start['head'],ok=all_ok,suite=suite,runs=rows,checks=sum(r['assertions'] for r in rows),view_scope='Developer-operated formal native windows and isolated simulated inputs; not independent QA, human visual approval, or export'))
        if rc or end['source']!=start['source']:return 1
    print(dest,'complete',flush=True);return 0
if __name__=='__main__':raise SystemExit(main())

