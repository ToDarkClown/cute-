"""Compose an exact-byte staging catalog, not an export/build. Nothing is promoted here.
It never chooses what to ship; unlike our earlier exploratory pack builder, it cannot retune
a purportedly qualified map on combination. Must still run the real campaign against this world."""
import argparse,json
from copy import deepcopy
from pathlib import Path
from audit_s7_campaign_ease import OUT,WORLD,HARNESS,dig,directory
from calibrate_s7_campaign_ease import canonical,exclusive,tag,read
from qualify_s7_campaign_ease import native_legal,certified
def assemble(label,sources):
    base=tag(label);db=directory();original=dig(WORLD.read_bytes());selected=[];seen=set()
    for group,ids in sources.items():
        p=read(tag(group)/'batch.json'); assert p['world']==original,'world changed since shadow'
        qual={q['id']:q for q in read(tag(group)/'qualification.json')}
        spec={q['id']:q for q in p['stages']}
        for k in ids:
            assert k not in seen and k in db and k in qual and k in spec
            seen.add(k);r=qual[k];v=deepcopy(spec[k]);s=r['candidate_source'];prior=r['before_source']
            assert r['eligible'] and v['after_sha']==s and v['before_sha']==prior==dig(db[k][2])
            b=(tag(group)/'maps'/f'{k}.json').read_bytes();assert dig(b)==s and native_legal(k,s)and native_legal(k,prior)
            arms,_=certified(tag(r['record_batch']),k,s)
            assert {(a,str(t))for a in ('A','C')for t in (0,1)}<=set(arms)
            exclusive(base/'maps'/f'{k}.json',b)
            v.update(selected_from=group,matched_from=r['record_batch'],matched_ease=[r['before'],r['after']],partial_only=not r['in_band'])
            selected.append(v)
    assert selected
    exclusive(base/'batch.json',canonical(dict(scope='exact verified selected candidate bytes, not formal / no export',world=original,harness=HARNESS,stages=selected,source_groups=sources)))
    print(len(selected),','.join(r['id']for r in selected))
if __name__=='__main__':
    p=argparse.ArgumentParser();p.add_argument('--output',required=True);p.add_argument('--sources',type=Path,required=True);a=p.parse_args();assemble(a.output,read(a.sources))
