"""Crosswalk original V2 evidence, accepted changes, and final production battles (not shadow)."""
import csv,json
from pathlib import Path
from collections import Counter
from statistics import median
from audit_s7_campaign_ease import BASELINE,RECHECK,OUT,annotate,roles,static_rows,id_rows,dig,dump,write_csv,directory
from observed_s7_campaign_peaks import match
def main():
    db=directory();targets=static_rows(db,roles(db));rows=[];accepted={}
    trials=Counter();reasons={};pending=[];variant_keys=set()
    for file in sorted(OUT.glob('*/qualification.json')):
        data=json.loads(file.read_bytes())
        if not data:continue
        for x in data:
            if 'candidate_source'not in x:continue
            # Superseded fixture-only pilots never enter present measurements.
            if not x.get('before_source') or not id_rows(OUT/BASELINE,x['id']):continue
            records=id_rows(OUT/x['record_batch'],x['id'])
            if not {('C','0'),('C','1'),('A','0'),('A','1')} <= set(records):continue
            key=(x['id'],x['candidate_source'])
            trials['qualified_report_rows']+=1
            if key in variant_keys:continue
            variant_keys.add(key)
            trials['stage_variants']+=1;trials['approved_candidates'if x['eligible']else'rejected_candidates']+=1
            if not x['eligible']:reasons[x['id']+':'+x['source_batch']]=x['reason']
    for file in sorted(OUT.glob('*/promotion-*.json')):
        for v in json.loads(file.read_bytes())['detail']:accepted[v['id']]=v
    for t in targets:
        k=t['id'];b=id_rows(OUT/BASELINE,k);c=id_rows(OUT/RECHECK,k); keys={('C','0'),('C','1'),('A','0'),('A','1')};ap=accepted.get(k)
        old={b[u]['level_sha']for u in keys if u in b}; baseline_ok=len(old)==1 and keys<=b.keys()
        baseline_sha=next(iter(old)) if len(old)==1 else ''
        expected=t['sha']; changed=baseline_ok and baseline_sha!=expected
        final=c if changed else b
        if c and not changed and all(p in c for p in keys):final=c
        final={p:v for p,v in final.items() if v['level_sha']==expected and not v['error'] and not v['assist']}
        final_ok=keys<=final.keys()
        if changed and not(ap and ap['before_source']==baseline_sha and ap['candidate_source']==expected):
            final_ok=False;pending.append((k,'unknown change in production source'))
        s=annotate(t,b)if baseline_ok else {}
        f=annotate(t,final)if final_ok else {}
        low,high=(8,9)if int(k[1:])<=60 else(7,9)if int(k[1:])<=100 else (6,8)if int(k[1:])<=200 else (5.5,7.5)if int(k[1:])<=240 else(5,7)
        extra=id_rows(OUT/'alt-v2',k,('2','3'))
        alt=[v for (p,st),v in extra.items()if p=='A' and v['level_sha']==expected and not v['error'] and not v['assist']]
        r=dict(stage=k,goal=t['mode'],role=t['role'],wanted=t['normal_target'],broad_band=f'{low}-{high}',old_SHA=baseline_sha,current_SHA=expected,
          verified_baseline=baseline_ok,production_changed=bool(changed),verified_final=final_ok,
          original_score=s.get('C_ease'),current_score=f.get('C_ease'),original_normal=s.get('C_scores'),current_normal=f.get('C_scores'),
          original_zero=s.get('A_scores'),current_zero=f.get('A_scores'),original_zero_wins=s.get('A_wins'),current_zero_wins=f.get('A_wins'),
          original_normal_wins=s.get('C_wins'),current_normal_wins=f.get('C_wins'),alternative_zero_wins=sum(v['phase']=='victory'for v in alt),alternative_zero_attempts=len(alt),
          original_hit=(low<=s['C_ease']<=high)if s else None,current_hit=(low<=f['C_ease']<=high)if f else None,reason=(ap or {}).get('reason',''),
          accepted_shadow=(ap or {}).get('record_batch',''),remaining='await baseline'if not baseline_ok else'await production replay'if not final_ok else
          'normal profiles both lose'if not f['C_wins']else'tactic dependent'if f['C_wins']==1 else
          'too easy for segment'if f['C_ease']>high else'too hard for segment'if f['C_ease']<low else'')
        rows.append(r)
    dest=OUT/'delivery';dest.mkdir(exist_ok=True)
    write_csv(dest/'before-after-300.csv',rows)
    architecture=[]
    for a,b in ((1,30),(31,60),(61,100),(101,150),(151,200),(201,250),(251,300)):
        samples=[z for k,(_,z,_)in db.items()if a<=int(k[1:])<=b]
        r=[row for row in rows if a<=int(row['stage'][1:])<=b and row['verified_final']]
        architecture.append(dict(stages=f'G{a:03}-G{b:03}',stage_count=len(samples),
            median_units=median(sum(len(w['spawns'])for w in z['waves'])for z in samples),median_waves=median(len(z['waves'])for z in samples),
            median_hp_multiplier=median(z['hp_multiplier']for z in samples),median_starting_food=median(z['initial_food']for z in samples),
            median_capacity=median(z['team_cap']for z in samples),verified_C=len(r),C_ease=median(x['current_score']for x in r)if r else None))
    write_csv(dest/'segment-shape.csv',architecture)
    good=[r for r in rows if r['verified_baseline']and r['verified_final']];blocks=[]
    for a,b,lo,hi in ((1,60,8,9),(61,100,7,9),(101,200,6,8),(201,240,5.5,7.5),(241,300,5,7)):
        g=[r for r in good if a<=int(r['stage'][1:])<=b]
        blocks.append(dict(section=f'G{a:03}-G{b:03}',consistent=len(g),total=b-a+1,band=[lo,hi],
          before_median=round(median(z['original_score']for z in g),2)if g else None,after_median=round(median(z['current_score']for z in g),2)if g else None,
          before_in_band=sum(z['original_hit']for z in g),after_in_band=sum(z['current_hit']for z in g),
          zero_neither=sum(z['current_zero_wins']==0 and not z['alternative_zero_wins'] for z in g),formed_both_normal_wins=sum(z['current_normal_wins']==2 for z in g),
          still_high=sum(z['current_score']>hi for z in g),still_low=sum(z['current_score']<lo for z in g)))
    def cadence(prefix):
        summary=[dict(id=r['stage'],role=r['role'],normal_target=r['wanted'],**({'C_ease':r[prefix+'_score'],'C_wins':r[prefix+'_normal_wins']} if r[prefix+'_score'] is not None else{})) for r in rows]
        f=list(match(summary).values())
        return {'observed':sum(q['status']=='matched nearby natural beat' for q in f),'evaluated':sum(q['status'] in('matched nearby natural beat','no verified local beat')for q in f)}
    frontier=0;blocked=None
    for r in rows:
        if not r['verified_final']:break
        if not r['current_zero_wins'] and not r['alternative_zero_wins']:blocked=r['stage'];break
        frontier+=1
    groups={'complete_comparison':len(good),'production_changed':sorted(accepted),'unmatched':pending,'phase':blocks,'candidate_test':trials,'rejected':reasons,
        'peak_pairs_before':cadence('original'),'peak_pairs_after':cadence('current'),'zero_contiguous_passes':frontier,'first_zero_stop':blocked,
        'scope':'Actual isolated Godot combat A/C x two formations, bonus alternate tactics separately. Not a human playtest; raw V1 invalid, no Windows build.'}
    dump(dest/'matched-summary.json',groups)
    print(json.dumps({k:v for k,v in groups.items() if k not in ('rejected','phase')},ensure_ascii=True))
if __name__=='__main__':main()
