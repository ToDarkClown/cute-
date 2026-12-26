"""M67 isolated 300-slot production plan; does not mutate shipped campaign."""
from __future__ import annotations
import copy,json,random,re,hashlib
from pathlib import Path
from collections import Counter
from m45_contract import ROOT,REGIONS,canonical,stream,brief_for
from functools import lru_cache
PLAN=ROOT/'game/tests/m67_plan.json'
MIDDLE=ROOT/'tmp/checks/m67-production'
CAMPAIGN=ROOT/'game/data/campaign_s7'
REGION_NAMES=dict(zip(REGIONS,('春芽萝卜田','盛夏溪谷','金秋丰收镇','萤火幽林','冬雪山谷','远古萝卜之森')))
MUSIC=dict(zip(REGIONS,('sweet_shade_in_summer_noon','constellation_journey','sunset','melty_night','snow_puppet','hidden_land')))
ORIGIN={'warehouse':'Q01','multilane':'Q03','outpost':'Q02','counterraid':'Q04','sluice':'Q05','dual':'Q06','escort':'Q07','boss':'Q08','harvest':'Q01'}
FUN_ROAD_FAMILIES=('M3A-T','FC-01','M3A-H','M3A-I','M3A-U','M3A-V','M3A-W','M3B-Z12','M3B-Z13','FC-05','FC-08','FC-10','M3A-R','M3A-Q','M3A-P','M3B-Z06','M3B-Z07','FC-13','FC-17')
@lru_cache
def source_rows():
    w=json.loads((CAMPAIGN/'world.json').read_bytes())
    return {l['id']:(json.loads((ROOT/'game'/l['path'].removeprefix('res://')).read_bytes()),l['path'],r['id']) for r in w['regions'] for c in r['chapters'] for l in c['levels']}
def source_level(gid):return source_rows()[gid][0]
def kind_for(l):
    if l.get('mechanics',{}).get('boss'):return 'boss'
    if l.get('counterraid'):return 'counterraid'
    if l.get('sluice_waves'):return 'sluice'
    if l.get('frontline_outpost'):return 'outpost'
    if l['goal'] in ('escort','dual','harvest'):return l['goal']
    return 'warehouse'
def rows():
    src=source_rows()
    mech={int(g[1:]):kind_for(l) for g,(l,_,__) in src.items()}
    rng=random.Random(671225)
    olds={int(g[1:]):g for g,(l,_,__) in src.items() if kind_for(l)=='boss'}
    # Preserve all eight authored identities; add six meaningful encounters at nearby
    # otherwise ordinary positions, preserving old task goals and first-unlock nodes.
    from m67_reference import BOSS_ADDITIONS,boss_for
    origin_by_type={'iron_shell':'G050','furrow_ram':'G100','bramble_caller':'G150','lantern_warden':'G200','frost_ram':'G250','root_caller':'G300'}
    extras={n:origin_by_type[row[0]] for n,row in BOSS_ADDITIONS.items()}
    # 10 tours of 30 levels. Each region exact five per tour, but not the same
    # order; prefer themed mechanism alignment without disrupting G identity.
    themes=list(REGIONS);segments=[]
    prefers={'sluice':'summer','escort':'autumn','counterraid':'snow','outpost':'summer'}
    for tour in range(10):
        if tour==0:chosen=themes[:]
        else:
            options=[]
            for p in __import__('itertools').permutations(themes):
                if p[0]==segments[-1]:continue
                score=0
                for j,r in enumerate(p):
                    ids=range(tour*30+j*5+1,tour*30+j*5+6)
                    score+=sum(3 for n in ids if prefers.get(mech[n])==r)
                    score+=sum(3 for n in ids if n in {**olds,**extras} and r==themes[(n//50-1)%6])
                score+=sum(1.0 for j,r in enumerate(p) if r!=segments[-6+j])
                options.append((score+rng.random()*2,p))
            chosen=list(max(options)[1])
        segments+=chosen
    prog=json.loads((CAMPAIGN/'progression.json').read_bytes())
    fun=set();last=-20
    for window in range(4,301,8):
        options=[n for n in range(max(window,4),min(window+8,301)) if mech[n]=='warehouse' and n not in extras and n-last>=5 and n%5!=0]
        if options:
            n=options[len(options)//2]; fun.add(n);last=n
    out={}
    for i in range(1,301):
        gid=f'G{i:03d}';l,path,orig_region=src[gid];kind='boss' if i in extras else mech[i]
        region=segments[(i-1)//5]; special=kind not in ('warehouse','multilane','harvest')
        # Challenge position rotates inside each 5-slot segment; then recover.
        high=int((i-1)%5)==(2+((i-1)//5)%2)
        difficulty='boss' if kind=='boss' else 'tutorial' if i<=3 else 'relief' if i in fun or i-1 in olds or i-1 in extras else 'challenge' if high else 'tactical' if special else 'normal'
        if kind=='warehouse' and i>=4 and i%4!=1 and i not in fun:kind='multilane' if i%3!=0 else kind
        if i<=3:mouth=[len(l['recipe']['variants'][0]['paths'])]*2
        elif kind in ('counterraid','sluice','escort','dual'):mouth=[2,2]
        elif kind=='boss':mouth=[2,3]
        elif i<12:mouth=[1,1] if kind=='warehouse' else [1,2]
        elif kind=='multilane':mouth=[2,3]
        else:mouth=[1,2]
        seals=0 if i<15 else (1 if i==15 or (i<70 and i%10==5) else 2 if 70<=i<200 and i%3==0 else 2 if i>=200 else 0)
        unlocks=list(prog['initial'])+[a for a,at in prog['recruit_after'].items() if int(at[1:])<i]
        b=brief_for(ORIGIN[kind],seed=stream(671225,gid,'map'),region=region)
        b.update(id=gid,source=gid,reference=ORIGIN[kind],source_path=path,original_region=orig_region,default_region=region,exploratory=False,
                 title=f'{gid} · '+l['name'].split('·')[-1].strip(),region_title=REGION_NAMES[region],bgm='res://assets/audio/music/'+MUSIC[region]+'.mp3',
                 segment=(i-1)//5+1,chapter=(i-1)//10+1,mouth_range=mouth,goal_kind=kind,seal_count=seals,wave_minimum=[2,5,8][i-1] if i<=3 else 15,
                 original_goal=l['goal'],original_mechanism=mech[i],difficulty=difficulty,stage='early' if i<=80 else 'mid' if i<=180 else 'late',
                 unlocked=unlocks,fun_requested=i in fun,fun_family=FUN_ROAD_FAMILIES[sorted(fun).index(i)%len(FUN_ROAD_FAMILIES)] if i in fun else None)
        if kind=='boss':
            from m67_boss_spacing import effective_native_boss_config
            origin=extras.get(i,gid);q=source_level(origin);cfg=effective_native_boss_config(gid,boss_for(gid))
            sp=next(row for w in q['waves'] for row in w['spawns'] if row.get('boss'))
            # New optional meeting of the real identity uses a distinct boss spec;
            # growth producer owns final per-stage HP/speed, not the map generator.
            b['boss_source']=origin;b['boss_config']=cfg;b['boss_enemy']=cfg['enemy'];b['boss_lane']=0;b['boss_added']=i in extras
        out[gid]=b
    return out
def produce():
    out=rows()
    assert Counter(b['region'] for b in out.values())=={r:50 for r in REGIONS}
    assert all(b['region']==out[f'G{((i-1)//5)*5+1:03d}']['region'] for i,b in enumerate(out.values(),1))
    assert sum(b['goal_kind']=='boss' for b in out.values())==14
    d={'schema':'m67.production-plan/1','maps':out,'region_counts':dict(Counter(b['region']for b in out.values())),
       'kind_counts':dict(Counter(b['goal_kind']for b in out.values())),'boss_nodes':[dict(gid=b['id'],origin=b['boss_source'],boss_id=b['boss_config']['id'],added=b['boss_added'])for b in out.values() if b['goal_kind']=='boss'],
       'fun_requests':sum(b['fun_requested'] for b in out.values()),'scope':'isolated plan; not produced maps or validated battle'}
    PLAN.write_bytes(canonical(d))
    print(d['kind_counts'], d['boss_nodes'],d['fun_requests'])
if __name__=='__main__':produce()

