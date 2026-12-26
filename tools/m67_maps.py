"""Offline deterministic isolated geometry/landscape producer for all G001..G300.
No combat simulations or Godot. Compose/verify waves by the separate m67_waves producer."""
from __future__ import annotations
import argparse,copy,itertools,json,math,random,hashlib,time
from collections import Counter
from functools import lru_cache
from pathlib import Path
from m45_contract import ROOT,FROZEN,canonical,digest,stream,goal_for,validate_goal,site_info,box_cells,cell,xy,d2,brief_for,pick_boxes,install_footprints
from m45_route_geometry import *
from m45_routes import _bank,_candidate
import m45_scene,m45_q04,m45_q05_gate,m45_q06,m45_q07
from m45_scene_production import stamped_input
from m45_production_roads import library,_morph
from m45_road_similarity import GlobalRoadCatalogue,_compare,_paths,_describe
from m45_capacity import tactics,intervals
from m45_seal_v4 import evaluate_seal_candidates
from m45_trial_v4 import effective_base_v4
from m45_map_routes_v5 import LONG,read
from m45_maps_v5 import resolve_v5_map
from m67_plan import PLAN,MIDDLE,source_level,rows
from m67_reference import reference_for
MAPS=MIDDLE/'maps'
REJECTIONS=MIDDLE/'rejections'

@lru_cache(None)
def qpool():
    out=[]
    for p in sorted(FROZEN.glob('Q*.json')):
        old=read(p);c,meta=resolve_v5_map(old);out.append((old,c,meta))
    return out
@lru_cache(maxsize=8)
def bank(seed):return _bank(seed)
@lru_cache(maxsize=2)
def art_roads():return library()
def route_kind(b):return b['goal_kind']
def path_length(r,l):return len(r['expanded'][l])-1
def arrange_boss(r,b):
    good=[i for i in range(len(r['lengths'])) if 33<=path_length(r,i)<=37]
    if not good:raise Rejected('BOSS_PATH_LENGTH',detail=r['lengths'])
    i=min(good,key=lambda j:(abs(path_length(r,j)-35),j))
    if i:
        order=[i]+[j for j in range(len(r['lengths'])) if j!=i]
        for key in ('paths','expanded','lengths','mouths','facility_cells'):r[key]=[r[key][j]for j in order]
        for j,p in enumerate(r['mouths']):p['lanes']=[j]
    cfg=b['boss_config'];spec={'kind':'boss','boss':copy.deepcopy(cfg),'enemy':b['boss_enemy'],'boss_lane':0,'boss_wave':6,'cleanup_wave':7,'rules':['low_fog'] if b['region']=='forest' else [],'reserved_cells':[],
      'markers':[{'id':'boss-arrival','type':'boss_entry','cell':r['mouths'][0]['cell'],'lane':0,'wave':6,'state':'scheduled','label':cfg['id']},
                 {'id':'boss-cleanup','type':'boss_cleanup','cell':r['terminal_cell'],'wave':7,'state':'required','label':'首领后清尾'}],
      'paths':[{'id':f'boss-lane-{j}','type':'boss_path' if j==0 else 'support_path','lane':j,'cells':[cell(p) for p in l],'label':'首领' if j==0 else '伴随怪潮'} for j,l in enumerate(r['expanded'])],
      'events':[{'id':'boss-arrives','type':'boss_entry','wave':6,'lane':0,'label':'首领入场'},{'id':'boss-cleanup','type':'cleanup_wave','wave':7,'label':'首领后清尾'}],
      'tactic':'首领集火与支路补防','shared_tail_steps':r['common_tail_steps'],'lane_lengths':r['lengths']}
    r['special']=spec;return r
def adapt(b,r,rng):
    kind=b['goal_kind']
    if kind=='boss':return arrange_boss(r,b)
    if kind=='escort':
        if not 32<=max(r['lengths'])<=40:raise Rejected('ESCORT_PATH_LENGTH',detail=r['lengths'])
        if r.get('special',{}).get('kind')=='escort' and r['special'].get('lane',0)==0:return r
        return m45_q07.annotate(r,b)
    if kind=='counterraid':return m45_q04.entrance_nests(r,b,rng)
    if kind=='outpost' and not r.get('outpost'):raise Rejected('OUTPOST_REAL_FOOT')
    if kind in ('warehouse','multilane','harvest'):
        r.pop('special',None);r.pop('outpost',None)
    return r
def static_legacy(b):
    """Existing tutorial geometry only: preserve existing recommended tutorial foot positions."""
    l=source_level(b['id']);src=l['recipe'];paths0=src['variants'][0]['paths']
    rng=random.Random(b['seed']);fam={'family':'tutorial-legacy','name':'逐步引导原布局'}
    # Preserve complete original path with its old endpoint as warehouse, no arbitrary
    # trimming/turning of tutorial steps. Use strict warehouse fit first.
    ls=[expand(v) for v in paths0];road,prev,nxt=components(ls)
    h=ls[0][-1];face=DIRECTIONS[sub(ls[0][-2],h)]
    if any(DIRECTIONS[sub(z[-2],h)]!=face for z in ls):raise Rejected('TUTORIAL_SHARED_HOME_DIRECTION')
    fp=fingerprint(ls)
    r={'id':b['id']+'-'+fp[:12],'family':'tutorial-legacy','family_label':'逐步引导','fingerprint':fp,'paths':paths0,'expanded':[[list(p) for p in ln] for ln in ls],
       'road_cells':sorted(map(cell,road)),'edges':sorted([cell(p),cell(q)] for p,children in nxt.items()for q in children),'mouths':[dict(cell=cell(ln[0]),lanes=[i],entry=DIRECTIONS[sub(ln[1],ln[0])],initial_straight=man(*bends(ln)[:2]))for i,ln in enumerate(ls)],
       'junctions':[dict(cell=cell(p),parents=sorted(map(cell,pr)),children=sorted(map(cell,nxt.get(p,())))) for p,pr in sorted(prev.items()) if len(pr)>1],
       'home_cell':cell(h),'terminal_cell':cell(h),'home_facing':face,'home_spur':False,'home_junction':None,'reserved_cells':[cell(h)],
       'facility_cells':[cell(p)for p in src['facility_cells']],'lengths':[len(ln)-1 for ln in ls],
       'melee_contact_cells':sorted({cell(q)for p in road for q in adj(p) if q not in road}),
       'common_tail_steps':max(0,max((len(list(itertools.takewhile(lambda z:z[0]==z[1],zip(a[::-1],bb[::-1]))))-1 for a,bb in itertools.combinations(ls,2)),default=0)),
       'lineage':{'source':'formal tutorial exact road','source_level':b['source'],'seed':b['seed']}}
    r['tutorial_original_pads']=[cell(p)for p in src['pad_cells']]
    r['scenery_keep_cells']=sorted(set(r['tutorial_original_pads'])-set(r['road_cells']))
    return r
def route_attempts(b,revision=0):
    rng=random.Random(stream(b['seed'],revision,'routes'));kind=b['goal_kind'];n=int(b['id'][1:]);minimum,maximum=b['mouth_range']
    if n<=3:
        r=static_legacy(b);yield r
        # If actual warehouse frontage inevitably overlaps an old cell, retain every
        # teaching pad and incoming route, allow only native choose_home terminal fit.
        f={'family':'tutorial-legacy-fit','name':'教程原路仓门接合'}
        src=source_level(b['id'])['recipe']['variants'][0]['paths']
        try:
            rr=_candidate(dict(b,goal_kind='tutorial'),f,{'p':src,'j':0},'formal',len(src),rng,b['seed'])
            rr['tutorial_original_pads']=r['tutorial_original_pads'];rr['scenery_keep_cells']=list(set(rr['tutorial_original_pads'])-set(rr['road_cells']))
            yield rr
        except Rejected:pass
        return
    candidates=[]
    for old,c,p in qpool():
        rk=c['goal']['kind'];actual=len(c['route']['mouths'])
        if not minimum<=actual<=maximum:continue
        if (kind in ('warehouse','multilane','harvest') and rk in ('warehouse','multilane')) or kind==rk:
            fam=c['route'].get('lineage',{}).get('prototype_id');priority=(15 if b['fun_family']==fam else 0)+(2 if c['brief']['region']==b['region'] else 0)+(1 if c['id'].endswith('-A') else 0)+rng.random()
            if b.get('fun_requested') and fam not in (b.get('fun_family'),):priority-=5
            candidates.append((priority,c))
    # Use approved/Q-derived geometry when affinity is genuine, but never duplicate.
    pref_q=sorted(candidates,key=lambda x:-x[0])
    # G008 revision 0 was accepted in the first ten before strict silhouette preference.
    # Reproduce the original Q-parent ordering and all rejection gates for this historical slot.
    # Later reviewer rerolls retain the stricter named-shape preference.
    initial_parent_policy=(n==8 and revision==0)
    if b.get('fun_requested') and not initial_parent_policy:
        pref_q=[p for p in pref_q if p[1]['route'].get('lineage',{}).get('prototype_id')==b.get('fun_family') or p[1]['route'].get('family')==b.get('fun_family')]
    for _,c in pref_q[:(24 if kind in ('escort','boss','dual','sluice') else 10)]:
        rr=copy.deepcopy(c['route']);rr['lineage']['parent_q_candidate']=c['candidate_id'];rr['lineage']['parent_q_slot']=c['id']
        if c['id']=='Q13-A':rr['scenery_keep_cells']=sorted(set(rr.get('scenery_keep_cells',[]))|{62})
        try:yield adapt(b,rr,rng)
        except Rejected:pass
    rows_,sha=art_roads();proto=b.get('fun_family')
    # Named silhouettes first on designated relief slots; otherwise mixed high-quality
    # source patterns. All geometry goes through original path constraints.
    if kind not in ('sluice','dual'):
        source_rows=sorted(rows_,key=lambda row:(row['prototype_id']!=proto if proto else False,b['region'] not in row['suitable_regions'],rng.random()))
        # Exhaust the requested silhouette first even if it needs a lawful morph.
        # Fallback to a different shape is accurately labelled, not called a success.
        test_order=[(serial,row) for row in source_rows if proto and row['prototype_id']==proto for serial in range(5)]
        test_order.extend((serial,row) for serial in range(3)for row in source_rows if row['prototype_id']!=proto)
        for serial,row in test_order:
            if True:
                p,ed=_morph(row,serial,rng)
                wanted=max(minimum,len(p))
                if wanted>maximum:continue
                if wanted<maximum and rng.random()<.35:wanted+=1
                try:
                    generic=dict(b,goal_kind='outpost' if kind=='outpost' else 'multilane' if kind in ('multilane','boss','escort') else 'silhouette' if proto==row['prototype_id'] else 'warehouse')
                    rr=_candidate(generic,{'family':row['prototype_id'],'name':row['name']},{'p':p,'j':serial},sha,wanted,rng,b['seed'])
                    rr['lineage'].update(source_candidate_id=row['candidate_id'],prototype_id=row['prototype_id'],similarity_family=row['similarity_family'],repetition_weight=row['repetition_weight'],morph=ed)
                    yield adapt(b,rr,rng)
                except Rejected:continue
    # Seeded A4.1 bank accessed on blocks, preserving full original constraints.
    for bank_idx in range(5):
        master=stream(671225,(n-1)//25,revision,bank_idx,'M3A-bank')
        if kind=='dual':
            for j in range(240):
                try:yield m45_q06._build(b,master,rng,j)
                except Rejected:continue
            continue
        bk=bank(master)
        if kind=='sluice':
            E=next(f for f in bk['bank'] if f['family']=='E')
            for j in range(300):
                basis=rng.choice(E['rows'])
                try:yield m45_q05_gate._geometry(b,basis,bk,rng,master)
                except Rejected:continue
            continue
        families=bk['bank'].copy();rng.shuffle(families);pairs=[(f,x)for f in families for x in f['rows']];rng.shuffle(pairs)
        for f,row in pairs:
            wanted=rng.randrange(minimum,maximum+1)
            generic=dict(b,goal_kind='outpost' if kind=='outpost' else 'multilane' if kind in ('multilane','boss','escort') else 'warehouse')
            try:
                r=_candidate(generic,f,row,bk['source_sha256'],wanted,rng,master)
                yield adapt(b,r,rng)
            except Rejected:continue

def geometry_ref(b):
    v=reference_for(b['id'],goal=b['goal_kind']);return v,effective_base_v4(v,b)
def provisional_rows(b,route,ref):
    # Geometry-only heat report. Final wave producer re-computes native damage / timing.
    # For analysis preserve authentic incoming enemy names/ticks and route lane modulo.
    ws=copy.deepcopy(ref['waves'])
    for w in ws:
        for row in w['spawns']:row['lane']=int(row.get('lane',0))%len(route['expanded'])
    return ws
def opening_ref(b,ref):
    # Existing legal starter harvest is quoted as part of opening budget. No synthetic
    # grant. A conservative 1st ripe white radish amount matching the actual crop plan
    # is used only when the initial reference cannot afford a legal ranged actor.
    # This geometry proof is marked not economy/runtime.
    r=copy.deepcopy(ref)
    if int(b['id'][1:])>=4 and r['food']<5:r['food']+=4
    return r
def compose_goal(b,r,s,seeds,ref):
    g=goal_for(b,r,s,seeds)
    tutorial=int(b['id'][1:])<=3
    protected=set(r.get('tutorial_original_pads',[])) if tutorial else set()
    if r.get('lineage',{}).get('parent_q_slot')=='Q13-A':protected.add(62)
    free,_=site_info(r,s)
    if tutorial:
        old=source_level(b['id'])['recipe'];pads=r['tutorial_original_pads'];valid=sorted(free&set(pads))
        if len(valid)<max(4,len(pads)-2):raise Rejected('TUTORIAL_VISIBLE_FEET',detail=valid)
        hp=pads[int(old.get('highground_pad',0))]
        g['high_cell']=hp if hp in valid else valid[0]
        g['seals']=[]
        g['boxes']=pick_boxes(r,s,seeds['treasure'],[g['high_cell'],*protected])
        g['box_footprints']={key:[v] for key,v in g['boxes'].items()}
        g['tutorial_primary_feet']=valid
    elif protected and (box_cells(g)&protected or g['high_cell'] in protected):
        if g['high_cell'] in protected:g['high_cell']=next(i for i in sorted(free)if i not in protected)
        g['boxes']=pick_boxes(r,s,seeds['treasure'],[g['high_cell'],*protected])
        g['seals']=[]
        g['box_footprints']={key:[v] for key,v in g['boxes'].items()}
    if g.get('outpost'):
        guard=set(g['outpost']['guard_feet']);ex=set(g['outpost']['approach_feet'])
        if box_cells(g)&guard:
            g['boxes']=pick_boxes(r,s,seeds['treasure'],[g['high_cell'],*guard]);g['box_footprints']={key:[v] for key,v in g['boxes'].items()}
        protected|=guard
    if g['seals'] or int(b['seal_count']):
        c={'id':b['id'],'qid':b['id'],'brief':b,'route':r,'scene':s,'goal':g};a=evaluate_seal_candidates(c,ref,'trial_60',exclude=protected)
        want=int(b['seal_count']);g['seals']=a['recommended_seals']
        # A weak current site is not installed simply because the planned quota calls
        # for it. Keep truly useful sites and leave the rest free.
        records=a['all_evaluated'];g['seals']=[k for k in g['seals'] if k not in protected and not any(t.startswith(('LOW_ROAD_CONTACT','OUTER_PERIPHERY_GRAZE','SUBSTITUTED_BY_FREE_NEIGHBOR','PROTECTED_FREE')) for t in records[k]['reject_reasons'])]
        g['seal_audit']={'requested':want,'installed':g['seals'],'protected':a['protected_free'],'reason':'V5 value selection; weak paid slots omitted rather than forcing quota'}
        g['seal_audit']['protected']={str(k):v for k,v in g['seal_audit']['protected'].items()}
    validate_goal(g,r,s);return g
def mechanism_gate(b,r,s,g,ref):
    free,_=site_info(r,s);free-=box_cells(g)|set(g['seals'])
    if r.get('outpost'):
        p=r['outpost'];xy0=xy(p['cell'])
        sides={xy(k)[1]-xy0[1]for k in set(p['guard_feet'])&free}
        if not {-1,1}<=sides or not (set(p['approach_feet'])&free):raise Rejected('OUTPOST_TWO_FLANKS')
    if r.get('special',{}).get('kind')=='escort':
        from m45_escort_v4 import plan_four_stations
        ss,wp=plan_four_stations(r,s,g)
        if len(ss)!=4:raise Rejected('ESCORT_4_STOPS')
        available=[k for k in free]
        for st in ss[:3]:
            if not any(math.dist(xy(st['cell']),xy(k))*56<=94 for k in available):raise Rejected('ESCORT_STATION_FOOT')
        return {'stations':ss,'wave_plan':wp,'safe_ambush_status':'final wave producer must solve with real events'}
    if r.get('special',{}).get('kind')=='sluice':
        branch=[tuple(map(xy,v['cells'][:len(v['exclusive_cells'])+2])) for v in r['special']['paths']]
        actor=[v for k,v in ref['actors'].items() if k in ('bigmouth','longneck','mushroom','deepseek','claude') and v['unlocked'] and v['cost']<=ref['food']]
        exclus=[set(),set()];worst=0
        for k in free:
            for a in actor:
                rad=a['high_radius' if k==g['high_cell'] else 'radius'];v=[sum(end-start for start,end in intervals(p,k,rad))/max(1,(len(p)-1)*56)for p in branch]
                worst=max(worst,min(v))
                for i in range(2):
                    if v[i]>=.35 and v[i]-v[1-i]>=.20:exclus[i].add(k)
        if worst>=.80:raise Rejected('GATE_SINGLE_SEAT')
        if not all(exclus):raise Rejected('GATE_NO_DISTINCT_BANK_SEATS')
        return {'max_shared_bank_coverage':worst,'exclusive_bank_seats':[sorted(v)for v in exclus]}
    if r.get('special',{}).get('kind')=='dual':
        pp=[tuple(map(tuple,p)) for p in r['expanded']]
        if not all(any(sum(v-u for u,v in intervals(p,k,94))>=112 for k in free) for p in pp):raise Rejected('DUAL_NO_FREE_OPENING')
    return {}
def build_map(b, catalogue, revision=0):
    raw,v5=geometry_ref(b);v5=opening_ref(b,v5)
    rejects=[];seen=set();best=[]
    attempts=route_attempts(b,revision)
    if revision>0:
        # New full-map rerolls rank 8 actual candidates at a time, not just the first
        # legal road. Board resemblance and repeated template families lower priority.
        # Do not change the journal of the initial 300 accepted revision-0 maps.
        def by_novelty(it):
            for start in range(0,260,8):
                bunch=list(itertools.islice(it,min(8,260-start)))
                if not bunch:return
                def key(r):
                    meta=catalogue.assess(r,None)
                    fam=r.get('lineage',{}).get('prototype_id') or r['family']
                    misses=bool(b.get('fun_requested') and fam!=b.get('fun_family'))
                    return (meta['reject'],misses,meta['penalty'],-meta['template_weight'])
                yield from sorted(bunch,key=key)
        attempts=by_novelty(attempts)
    for j,r in enumerate(attempts):
        if j>=260:break
        fp=_describe(_paths(r))[0]
        if fp in seen:continue
        seen.add(fp)
        r['id']=b['id']+'-'+r['fingerprint'][:12]
        simil=catalogue.assess(r,None)
        if simil['reject']:
            rejects.append({'stage':'geometry','fingerprint':fp,**simil});continue
        for slot in range(6):
            seeds={k:stream(b['seed'],revision,fp,slot,k)for k in ('scene','atmosphere','treasure','seal')}
            seeds.update(route=b['seed'],scene_slot=slot,revision=revision)
            try:
                s=m45_scene.compose(b,r,seeds)
                g=compose_goal(b,r,s,seeds,raw)
                ws=provisional_rows(b,r,raw)
                rep=tactics(b,tuple(tuple(map(tuple,ln))for ln in r['expanded']),s,g,v5,ws)
                tutorial=int(b['id'][1:])<=3
                # Tutorial intentionally has no unlocked ranged attacker. Record this
                # intended teaching condition, not a fake proof that treasure is shootable.
                if tutorial:
                    rep['tutorial_scope']={'allowed_treasure_locked_by_recruit':True,'original_teacher_feet':g['tutorial_primary_feet']}
                    rep['pending_until_unlock']=[x for x in rep['rejects'] if x['code']=='HUNT']
                    rep['rejects']=[x for x in rep['rejects'] if x['code']!='HUNT']
                if rep['rejects']:raise Rejected(rep['rejects'][0]['code'],detail=rep['rejects'])
                rep['special']=mechanism_gate(b,r,s,g,v5)
                rep['geometry_similarity']=catalogue.assess(r,rep)
                if rep['geometry_similarity']['reject']:raise Rejected('GLOBAL_TACTICAL_CLONE',detail=rep['geometry_similarity'])
                rep['scope']='M67 offline map geometry and actual reference radius; final queue/normal-grain validation separate'
                rep['original_reserved_tutorial']=r.get('tutorial_original_pads',[])
                ver={'contract':'garden-q/1.0','implementation':'m67-map/1','production_input_sha':art_roads()[1],'scene_catalog_sha':stamped_input()[0]}
                draft={'schema':'garden-q/1.0','qid':b['id'],'id':b['id'],'brief':copy.deepcopy(b),'route':r,'scene':s,'goal':g,'report':rep,'seeds':seeds,'versions':ver,
                    'parents':[r['lineage']['parent_q_candidate']] if r['lineage'].get('parent_q_candidate') else []}
                draft['brief']['fun_realized']=bool(b.get('fun_requested') and (r.get('lineage',{}).get('prototype_id')==b.get('fun_family') or r.get('family')==b.get('fun_family')))
                return draft,rejects
            except (ValueError,Rejected)as e:
                rejects.append({'stage':'scene_goal','fingerprint':fp,'slot':slot,'reason':str(e)[:1000],**(dict(rejected=e.row()) if isinstance(e,Rejected) else {})})
    error=ValueError(f"M67_MAP_EXHAUSTED {b['id']} {Counter(r.get('code') or r.get('reason','')[:90] for r in rejects)}")
    error.rejections=rejects
    raise error
def current_catalogue(exclude=None):
    catalogue=GlobalRoadCatalogue()
    for p in sorted(MAPS.glob('G*.json')):
        c=read(p)
        if c['id']!=exclude:catalogue.add(c['id'],c['route'],c['report'])
    return catalogue
def produce(start=1,stop=300,revision=0):
    maps=read(PLAN)['maps'];MAPS.mkdir(parents=True,exist_ok=True);REJECTIONS.mkdir(parents=True,exist_ok=True)
    catalogue=current_catalogue()
    for n in range(start,stop+1):
        sid=f'G{n:03d}';p=MAPS/(sid+'.json')
        if p.exists():continue
        t=time.monotonic()
        try:result,reject=build_map(maps[sid],catalogue,revision)
        except Exception as exc:
            (REJECTIONS/(sid+'.failed.txt')).write_text(str(exc),encoding='utf8')
            (REJECTIONS/(sid+'.failed.json')).write_bytes(canonical(getattr(exc,'rejections',[])))
            print('FAIL',sid,str(exc),flush=True);continue
        (REJECTIONS/(sid+'.json')).write_bytes(canonical(reject))
        tmp=p.with_suffix('.tmp');tmp.write_bytes(canonical(result));tmp.replace(p)
        catalogue.add(sid,result['route'],result['report'])
        print('MAP',sid,result['route']['lengths'],result['route']['family'],len(result['scene']['objects']),len(result['goal']['seals']),len(reject),round(time.monotonic()-t,1),flush=True)
if __name__=='__main__':
    a=argparse.ArgumentParser(description=__doc__);a.add_argument('--start',type=int,default=1);a.add_argument('--stop',type=int,default=300);a.add_argument('--revision',type=int,default=0);v=a.parse_args();produce(v.start,v.stop,v.revision)

