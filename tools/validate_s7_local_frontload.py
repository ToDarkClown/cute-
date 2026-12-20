"""Phase-5 scoped proof for authored native formations; testable without the engine.
This authoring proof does not replace native catalog, A/C combat, target checks, or in-game smoke.
"""
from copy import deepcopy
from collections import Counter
from pathlib import Path
from audit_s7_campaign_ease import OUT,ROOT,dig,directory
import json
def xf(x):return json.dumps(x,sort_keys=True,ensure_ascii=False,separators=(',',':'))
POLICY={'phase5-two-frontiers':{'G134':'5b50400f','G277':'43748b3d','G286':'91971f9f'},'phase5-splitfront-batch':{'G113':'151bfb90','G130':'42f16eb9','G230':'d978cc82'},'phase5-singlefront-batch':{'G105':'8a960870','G140':'6c0a93f8','G238':'f421c9f4'}}
def prove(label,spec,b,a):
    key=spec['id'];assert key in POLICY[label] and spec['after_sha'].startswith(POLICY[label][key])
    assert a['id']==b['id']==key and b['goal']==a['goal']=='survive'and a['content_revision']==b['content_revision']+1
    assert not (set(a)^set(b))and {k for k in a if a[k]!=b[k]}<={'waves','threat_budget','content_revision'}
    assert len(a['waves'])==len(b['waves'])==len(a['threat_budget'])and len(b['waves'])>=4
    assert not b.get('mechanics',{}).get('boss')
    origin_count=[];new_count=[];ends=[];same_inventory=Counter();changes=spec['changes'];transfers=[x for x in changes if x.get('kind')=='cohort_transfer']
    assert 8<=len(transfers)<=10 and all(x['from_wave']>=3 and x['wave']in(1,2) for x in transfers)
    assert len({(c['from_wave'],c['old']['at_tick'],c['old']['lane'],c['old']['enemy'])for c in transfers})==len(transfers)
    assert all(set(c['old'])=={'enemy','lane','at_tick'} for c in transfers)
    for wi,(w,n) in enumerate(zip(b['waves'],a['waves']),1):
        assert w['wave']==n['wave']==wi
        assert {k for k in w.keys()|n.keys()if w.get(k)!=n.get(k)}<=({'spawns','resolved_threat','name','formation'} if wi<=2 else {'spawns','resolved_threat'})
        u,v=w['spawns'],n['spawns']; origin_count.append(len(u));new_count.append(len(v))
        protected=lambda x:Counter(xf(e)for e in x if set(e)-{'enemy','lane','at_tick'})
        assert protected(u)==protected(v)
        assert set(e['lane']for e in u)==set(e['lane']for e in v)
        assert min(e['at_tick']for e in u)==min(e['at_tick']for e in v)==0
        assert len(v)-len(u)==sum((c['wave']==wi)-(c['from_wave']==wi)for c in transfers)
        for c in transfers:
            if c['from_wave']==wi:assert c['old']in u
            if c['wave']==wi:assert c['new']in v
        window=max(e['at_tick']for e in v)-max(e['at_tick']for e in u);ends.append(window)
        assert window==0 if wi>=3 else -20<=window<=20
        if wi>=3:
            cpy=list(u)
            for move in transfers:
                if move['from_wave']==wi:cpy.remove(move['old'])
            assert Counter(map(xf,cpy))==Counter(map(xf,v))
        assert len(v)>=5
        same_inventory.update(e['enemy']for e in v);same_inventory.subtract(e['enemy']for e in u)
    assert sum(origin_count)==sum(new_count) and all(n>o for n,o in zip(new_count[:2],origin_count[:2]))
    return dict(stage=key,source_label=label,source_sha=spec['before_sha'],candidate_sha=spec['after_sha'],before_slots=origin_count,after_slots=new_count,shift_to_first_two=len(transfers),last_spawn_timing_delta_ticks=ends,same_actor_totals=not any(same_inventory.values()),native_ready=False,production_acceptance=False)
def main():
    db=directory();results=[]
    for label in POLICY:
        rs=json.loads((OUT/label/'batch.json').read_bytes())
        for spec in rs['stages']:
            k=spec['id'];orig=db[k][2];p=(OUT/label/'maps'/f'{k}.json');after=p.read_bytes()
            assert dig(orig)==spec['before_sha']and dig(after)==spec['after_sha']
            o,a=json.loads(orig),json.loads(after);results.append(prove(label,spec,o,a))
            for field,tamper in [('initial_food',999),('team_cap',999),('hp_multiplier',9.0)]:
                bad=deepcopy(a);bad[field]=tamper
                try:prove(label,spec,o,bad)
                except AssertionError:pass
                else:raise AssertionError(f'{k}: did not detect {field}')
    assert len(results)==9
    (OUT/'delivery'/'phase5-authoring-gates.json').write_text(json.dumps(results,ensure_ascii=False,indent=2),encoding='utf-8')
    print([(p['stage'],p['shift_to_first_two'],p['last_spawn_timing_delta_ticks']) for p in results])
if __name__=='__main__':main()
