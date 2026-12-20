"""Read only paired formal battle traces, never start Godot. Separate observations from interventions."""
from pathlib import Path
from statistics import median as med
from collections import Counter
import json,csv
from audit_s7_campaign_ease import OUT,ROOT,WORLD,BASELINE,RECHECK,directory,dig,id_rows
def main():
    final=OUT/'delivery';sig=json.loads((final/'final-official-300-games.json').read_bytes())
    assert sig['all_four']==300 and sig['actual_matched']==1200 and not sig['errors'] and not sig['missing'] and sig['current_world_sha']==dig(WORLD.read_bytes())
    db=directory();stages={}
    for k,(_,z,data) in db.items():
        q=id_rows(OUT/BASELINE,k);q.update(id_rows(OUT/RECHECK,k));assert len(q)==4 and all(r['level_sha']==dig(data) for r in q.values())
        r=q['C','0']
        if r['goal']=='survive' and not any((r['auto_sluice'],r['counterraid_present'],r['outpost'],z.get('mechanics',{}).get('boss'))):stages[k]=(z,q)
    rows=[]; groups=[]
    for lo,hi in [(61,100),(101,150),(151,200),(201,240),(241,300)]:
        ss=[(k,z,q)for k,(z,q) in stages.items() if lo<=int(k[1:])<=hi]
        c=[r for _,_,q in ss for (p,t),r in q.items()if p=='C'];a=[r for _,_,q in ss for (p,t),r in q.items()if p=='A']
        groups.append(dict(stages=f'G{lo:03}-G{hi:03}',ordinary_map_count=len(ss),normal_matches=len(c),zero_wins=sum(r['phase']=='victory'for r in a),zero_attempts=len(a),normal_open_grain=med(r['initial_food'] for r in c),normal_w2_median_danger_ticks=med(r['waves'][1]['danger_ticks']for r in c if len(r['waves'])>1),
            **{f'W{i+1}_authored_enemies':med(len(z['waves'][i]['spawns']) for _,z,q in ss if len(z['waves'])>i) for i in range(3)},
            **{f'W{i+1}_deployed_ordinary':med(len(r['waves'][i]['lineup'])for r in c if len(r['waves'])>i) for i in range(3)}))
        for k,z,q in ss:
            for (p,t),r in q.items():
                rows.append(dict(stage=k,sha=r['level_sha'],profile=p,formation=t,template=z['map_template'],authored_difficulty=z['difficulty'],authored_starts=z['initial_food'],play_starts=r['initial_food'],W1_authored_enemies=len(z['waves'][0]['spawns']),W2_authored_enemies=len(z['waves'][1]['spawns']),W1_deployed=len(r['waves'][0]['lineup']),W2_deployed=len(r['waves'][1]['lineup']) if len(r['waves'])>1 else '',W2_danger=r['waves'][1]['danger_ticks'] if len(r['waves'])>1 else '',W2_leaks=r['waves'][1]['leaks'] if len(r['waves'])>1 else '',W2_guard_losses=r['waves'][1]['deaths']if len(r['waves'])>1 else '',result=r['phase'],primary_hp=r['goal_hp'][0],losses=r['guard_deaths']))
    for fn,r in [('ordinary-onset-grouped.csv',groups),('ordinary-onset-raw.csv',rows)]:
        with (final/fn).open('w',encoding='utf-8-sig',newline='')as f:
            w=csv.DictWriter(f,fieldnames=r[0].keys());w.writeheader();w.writerows(r)
    specific=[]
    for a,b in [('G108','G199'),('G157','G276'),('G237','G263')]:
        aa,ar=stages[a];bb,br=stages[b]; va=aa['recipe']['variants'][0];vb=bb['recipe']['variants'][0]
        assert va['paths']==vb['paths'] and aa['recipe']['pad_cells']==bb['recipe']['pad_cells']
        row=dict(earlier=a,later=b,same_paths=True,same_pads=True,starting_grain=[aa['initial_food'],bb['initial_food']],same_grain_locks=aa.get('grain_pad_ids',[])==bb.get('grain_pad_ids',[]),same_C0_W1_side=ar['C','0']['waves'][0]['lineup']==br['C','0']['waves'][0]['lineup'],comparisons={})
        for k,s,q in [(a,aa,ar),(b,bb,br)]:
            sp=s['waves'][1]['spawns'];row['comparisons'][k]=dict(hp_multiplier=s.get('hp_multiplier',1.0),number=len(sp),roles=Counter(e['enemy']for e in sp),sources=sorted({e['lane']for e in sp}),duration_injection=[min(e['at_tick']for e in sp),max(e['at_tick']for e in sp)],actual_W2={f'{p}{t}':{field:r['waves'][1].get(field) for field in ('danger_ticks','deaths','leaks','peak_progress','ticks')} for (p,t),r in q.items()})
        specific.append(row)
    (final/'ordinary-identical-roads.json').write_text(json.dumps(dict(world=sig['current_world_sha'],scope='matched geometry only; purchases, per-stage skill choices, schedules and emissions can differ; no causality claimed',pairs=specific),ensure_ascii=False,indent=2),encoding='utf-8')
    print(groups)
if __name__=='__main__':main()
