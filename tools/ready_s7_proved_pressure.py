"""Assemble only original- and candidate-SHA-pinned regular-map pressure edits already compared in native combat.
The limited larger wave transfers are individually audited, not a blanket relaxation of the regular two-transfer guard.
"""
from copy import deepcopy
from collections import Counter
from argparse import ArgumentParser,Namespace
from calibrate_s7_campaign_ease import tag,canonical,exclusive,shadow,read,directory
from audit_s7_campaign_ease import OUT,WORLD,HARNESS,dig
from validate_s7_local_frontload import prove
NAMES={'G105':['药果随重壳','两拨抢线'],'G134':['北路钻地','南路护投'],'G286':['北芽南霜','南路冻阵']}
ORIG={'G105':'989eff0072c64a2b83e3dab0a0ee663ea17e3dd6873a7388eabfa55d00bc26f5','G134':'d42075c618baace3825964d4c0085f6ee4f9e477c769ce32a4f4d282f3292033','G286':'1bbd1ca5a77ba95f511d5e84f93016efe46372cc6a6f563b0865a2153b993b15'}
BASE={'G105':('phase5-singlefront-batch','8a960870ceaa53f47ef7c2284768051d7462e45ae909b5b6e4fedbd70d328360'),'G134':('phase5-two-frontiers','5b50400fd0e7c7a4cc4562939aeeda08c3e8c624bed9c6bb83a05d970dbb4d8c'),'G286':('phase5-two-frontiers','91971f9fd72bcc5da1992f8f3819fd11d52cf9ed2ab884977440d7647dcdc253')}
SHORT={'G134':('phase5-cooldown-short','00cf7c5c184c7fecfee1292beb642b8218f55587e4aab23d7bf40a235661b02a'),'G286':('phase5-cooldown-short','c12227d7db91d59866514c216b9904878354f24955ed043621c279905d439a1f')}
ONE=('phase5-g286-w2-only','612fe1cef841325128e5e395f8d2405f860ddd703bfd5c354a207dc5056a6a1e')
PICK={'phase5-ready-three-one':'one'}
def selected(label,k):
    assert label in PICK and k in ORIG
    return BASE[k] if k=='G105' else (ONE if k=='G286'and PICK[label]=='one' else SHORT[k])
def get_r(pack,k):return next(x for x in read(tag(pack)/'batch.json')['stages'] if x['id']==k)
def by_src(k,pin):
    group,sha=pin; rr=get_r(group,k); raw=(tag(group)/'maps'/f'{k}.json').read_bytes(); assert dig(raw)==sha==rr['after_sha']and rr['before_sha']==ORIG[k]
    return rr,read(tag(group)/'maps'/f'{k}.json')
def prepare(label,k,b):
    assert dig(canonical(b))==ORIG[k]
    base,hard=by_src(k,BASE[k]);prove(BASE[k][0],base,b,hard);rr,case=by_src(k,selected(label,k));out=deepcopy(case)
    # W1/2 pressure is exactly the same as native source, except the W2-only study explicitly restored W1 including original formation/name.
    assert case['waves'][1]==hard['waves'][1]
    assert case['waves'][0]==(b if k=='G286'and PICK[label]=='one' else hard)['waves'][0]
    evs=rr['changes'];moves=[e for e in evs if e.get('kind')=='cohort_transfer']
    exp=5 if k=='G286'and PICK[label]=='one' else {'G105':8,'G134':10,'G286':9}[k]
    assert len(moves)==exp and all(e['wave']in(1,2) and e['from_wave']>=3 for e in moves)
    assert sum(map(lambda w:len(w['spawns']),case['waves']))==sum(len(w['spawns'])for w in b['waves'])
    for i,(wb,wa)in enumerate(zip(b['waves'],case['waves'],strict=True),1):
        assert set(e['lane']for e in wa['spawns'])==set(e['lane']for e in wb['spawns'])
        delta=sum((e['wave']==i)-(e['from_wave']==i)for e in moves);assert len(wb['spawns'])+delta==len(wa['spawns'])
        assert max(e['at_tick'] for e in wa['spawns'])<=max(e['at_tick']for e in wb['spawns'])
        if i>=3:
            im=list(wb['spawns'])
            for e in moves:
                if e['from_wave']==i:im.remove(e['old'])
            pure=lambda xs:Counter(tuple(sorted((k,v)for k,v in x.items()if k!='at_tick'))for x in xs)
            assert pure(im)==pure(wa['spawns'])
            # Do not remove actual telegraphs/elite indicators; for approved short cases later immutable native attacks simply appear sooner on the same road.
            assert not any(e.get('boss')or e.get('cart_hunter')or e.get('counterraid_group')for e in im)
    for i,name in enumerate(NAMES[k]):
        if k=='G286'and PICK[label]=='one'and i==0:continue
        out['waves'][i]['name']=name
    rr=deepcopy(rr);rr.update(before_sha=ORIG[k],after_sha=dig(canonical(out)),tested_content_parent=selected(label,k)[0],tested_content_sha=selected(label,k)[1],player_facing_names=[w['name'] for w in out['waves'][:2]])
    return rr,out
def scoped(label,k,b,a,changes):
    if label not in PICK or k not in ORIG:return False
    r,target=prepare(label,k,b)
    return target==a and r['changes']==changes and dig(canonical(a))==r['after_sha']
def main():
    ap=ArgumentParser();ap.add_argument('--label',choices=PICK,required=True);a=ap.parse_args();db=directory();out=[]
    for k in ORIG:
        _,b,source=db[k];assert dig(source)==ORIG[k];r,n=prepare(a.label,k,b)
        exclusive(tag(a.label)/'maps'/f'{k}.json',canonical(n));out.append(r)
    exclusive(tag(a.label)/'batch.json',canonical(dict(world=dig(WORLD.read_bytes()),harness=HARNESS,scope='frozen curated regular-map edits, only titles changed from original tested contenders. No new rule, time-limit, or economy change. Native full replays required.',stages=out)))
    print([(s['id'],s['after_sha'])for s in out]);shadow(Namespace(output=a.label))
if __name__=='__main__':main()
