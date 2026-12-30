"""Serial, two-OS-process receipt with copied isolated banks. Refuses foreign paths."""
from pathlib import Path
import argparse,hashlib,json,os
from types import SimpleNamespace
from m19_acceptance import ROOT,checked,new_run,probe,sha,write,sig
def main():
    ap=argparse.ArgumentParser(description=__doc__);a=ap.parse_args()
    dest=new_run('cross-cold-pair');legs=[]
    for mode in ('write','read'):
        c=SimpleNamespace(name='m19_cross_probe',case=mode,fixture_terms=True,timeout=72,visible=False,capture=False,prior=legs[-1] if legs else None,produced=None)
        code=probe(c)
        if not c.produced:raise ValueError('No receipt produced')
        legs.append(c.produced)
        if code:raise ValueError('Isolated stage failed; no automatic retry: '+str(c.produced))
    data=[json.loads((x/'m19_cross_probe.json').read_bytes()) for x in legs]
    stages=[json.loads((x/'receipt.json').read_bytes()) for x in legs]
    ok=data[0]['pid']!=data[1]['pid'] and data[0]['state']==data[1]['state'] and stages[0]['post']==stages[1]['pre'] and all(v['ok'] for v in stages)
    write(dest/'result.json',dict(ok=ok,legs=[p.relative_to(ROOT).as_posix() for p in legs],processes=[s['pid'] for s in data],state=[sig(s['state']) for s in data],distinct_sandboxes=stages[0]['isolation']!=stages[1]['isolation'],scope='Natural 6000, real ordinary pack, actual isolated prior banks, two independent OS processes; no hardware interaction'))
    if not ok:raise ValueError('Independent account or source differs, see '+str(dest))
    print(dest)
if __name__=='__main__':main()
