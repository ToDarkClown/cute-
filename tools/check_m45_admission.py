"""Independently re-step frozen Q entrance trajectories. Writes one QA report, no game data."""
import argparse,json,math,sys,time
from collections import Counter,defaultdict
from itertools import combinations
from pathlib import Path
from m45_contract import ROOT,REFERENCE,FROZEN,brief_for,stream
from m45_wave_capacity import compile_waves,locked,common_merge
from m45_capacity import intervals,square_dist
import m45_routes
WINDUP={"shell_thrower":(196,24),"chestnut_slinger":(156,20)}
CELL=56.;LIMIT=84.


def load(p):return json.loads(p.read_text(encoding='utf-8-sig'))


def point(path,d):
    i=min(int(d//CELL),len(path)-2);f=d/CELL-i
    a=path[i];b=path[i+1]
    return (CELL*(a[0]+(b[0]-a[0])*f),CELL*(a[1]+(b[1]-a[1])*f))


def observe(src,wave,path,stop=None):
    """Independent frame-by-frame simulation of uncontested nominal movement.
    A separate stress hypothesis may pause a specified ranged actor; not game AI."""
    rows=wave['spawns']; ev=defaultdict(list);serial=Counter();stride=src['step']
    for i,r in enumerate(rows):
        if "ambush_progress" not in r:ev[r['at_tick']].append((i,r))
    end=max(ev)+math.ceil(LIMIT/min(src['enemies'][r['enemy']]['speed']*stride for r in rows))+1+(stop[1] if stop else 0)
    alive=[];prior={};bad=set();frames=0;same=0;affected=set()
    for t in range(min(ev),end+1):
        new=defaultdict(int)
        for i,r in ev.get(t,[]):
            j=int(r['lane']);mouth=tuple(path[j][0]);new[mouth]+=1
            e=src['enemies'][r['enemy']];v=e['speed']*stride
            alive.append([i,j,mouth,0.,v,e['width']])
        same+=sum(n*(n-1)//2 for n in new.values());now=defaultdict(list);remain=[]
        for unit in alive:
            i,j,mouth,dist,v,width=unit
            if not(stop and i==stop[0] and rows[i]['at_tick']<=t<rows[i]['at_tick']+stop[1]):dist+=v
            if dist<=LIMIT+1e-8:
                unit[3]=dist;remain.append(unit);now[mouth].append((i,point(path[j],dist),width))
        alive=remain;current={}
        for members in now.values():
            for (ai,(ax,ay),aw),(bi,(bx,by),bw) in combinations(members,2):
                k=(min(ai,bi),max(ai,bi));d=math.hypot(ax-bx,ay-by);limit=.6*min(24,max(16,.275*(aw+bw)))
                if d>=limit-1e-8:continue
                run=prior.get(k,0)+1;current[k]=run
                if run>=4:
                    bad.add(k);frames+=4 if run==4 else 1
                    if stop and stop[0] in k:affected.add(k)
        prior=current
    return same,len(bad),frames,len(affected)


def norm(r):
    return {k:v for k,v in r.items() if k not in ('at_tick','lane')}


def pair_details(src,rows,lines):
    buckets=defaultdict(list);info=[];step=src['step']
    for i,r in enumerate(rows):
        if 'ambush_progress' not in r:buckets[tuple(lines[r['lane']][0])].append((i,r))
    for mouth,members in buckets.items():
        for (i,a),(j,b) in zip(members,members[1:]):
            va=src['enemies'][a['enemy']]['speed']*step;vb=src['enemies'][b['enemy']]['speed']*step
            aa=lines[a['lane']];bb=lines[b['lane']]
            threshold=.6*min(24,max(16,.275*(src['enemies'][a['enemy']]['width']+src['enemies'][b['enemy']]['width'])))
            def safe(g):
                streak=0
                for t in range(1,math.floor(min(LIMIT/va-g,LIMIT/vb))+1):
                    x,y=point(aa,(t+g)*va);u,v=point(bb,t*vb)
                    streak=streak+1 if math.hypot(x-u,y-v)<threshold-1e-8 else 0
                    if streak>=4:return False
                return True
            g=b['at_tick']-a['at_tick'];needed=next(k for k in range(1,math.ceil(LIMIT/va)+2) if safe(k))
            info.append({'cell':mouth[1]*15+mouth[0],'unit_ids':[i,j],'actors':[a['enemy'],b['enemy']],'projected_feet_widths':[src['enemies'][a['enemy']]['width'],src['enemies'][b['enemy']]['width']],'per_step_px':[va,vb],'effective_gap':g,'minimum_gap_this_order':needed,'faster_follower':vb>va,'margin_ticks':g-needed})
    return sorted(info,key=lambda row:row['margin_ticks'])[:3]


def extra(c,src):
    q=c['report'];p=[tuple(tuple(pt) for pt in l) for l in c['route']['expanded']]
    treasury={};step=src['step'];food=src['food'];opening=c['wave']['waves'][0]['spawns']
    for kind,hp in {'box':12,'hay':24,'vault':40}.items():
        k=c['goal']['boxes'][kind];pairs=[]
        for h in q['heat']:
            site=h['cell']
            for a,info in q['actors'].items():
                if not info['opening_affordable']:continue
                rad=info['high_radius'] if site==c['goal']['high_cell'] else info['radius']
                if a=='bigmouth':rad=min(rad,72)
                if square_dist(site,k)>rad*rad:continue
                # Actual R2 hunt chip is exactly one. Cooldown excludes interleaving other actions.
                iv=int(src['actors'][a]['stats']['interval_ticks'])
                if a=='bell':iv=60
                # This bound only describes exposed arrival geometry of enemy attack roles.
                # Healers or bell can work while others are occupied under separate AI.
                threat=[]
                for r in opening:
                    if 'ambush_progress' in r:continue
                    coverage=intervals(p[r['lane']],site,info['high_radius'] if site==c['goal']['high_cell'] else info['radius'])
                    if coverage:threat.append(r['at_tick']+math.ceil(coverage[0][0]/(src['enemies'][r['enemy']]['speed']*step)))
                until=min(threat,default=None)
                pairs.append({'actor':a,'site':site,'cost':info['cost'],'first_enemy_in_personal_radius_tick':until,'contact_screen_only':a in ('healer','bell'),'single_guard_idle_clear_span_ticks':max(0,hp-1)*iv,'nominal_interval_ticks':iv})
        treasury[kind]={'cell':k,'hp':hp,'possible':len(pairs),'actors':sorted(set(v['actor'] for v in pairs)),
           'best_early_examples':sorted(pairs,key=lambda t:(-(t['first_enemy_in_personal_radius_tick'] if t['first_enemy_in_personal_radius_tick'] is not None else 10**6),t['single_guard_idle_clear_span_ticks']))[:3]}
    reports=[]
    for w in c['wave']['waves']:
        rows=w['spawns'];normal=observe(src,w,p)
        assert normal[:3]==(w['capacity']['same_tick_pairs'],w['capacity']['severe_pairs'],w['capacity']['severe_ticks'])
        stops=[]
        for i,r in enumerate(rows):
            if r['enemy'] not in WINDUP:continue
            # One plausible lock at the gate, with one actual affordable site;
            # what-if standstill only, not a guarantee of target acquisition.
            radius,ticks=WINDUP[r['enemy']];mouth=p[r['lane']][0];m=mouth[1]*15+mouth[0]
            seats=sorted((s['cell'] for s in q['heat'] if square_dist(s['cell'],m)<=radius*radius),key=lambda s:square_dist(s,m))
            if seats:
                obs=observe(src,w,p,(i,ticks))
                stops.append({'event':i,'actor':r['enemy'],'example_target_site':seats[0],'radius':radius,'windup_ticks':ticks,'possible_affected_pairs':obs[3]})
        merges=[]
        for la,lb in combinations(range(len(p)),2):
            idx=common_merge([p[la],p[lb]])
            arrivals=[]
            for ln,mid in zip([la,lb],idx):
                times=sorted(round(r['at_tick']+mid*CELL/(src['enemies'][r['enemy']]['speed']*step),1) for r in rows if r['lane']==ln and 'ambush_progress' not in r)
                arrivals.append([times[0],times[-1]] if times else None)
            pos=p[la][idx[0]]
            merges.append({'lanes':[la,lb],'cell':pos[1]*15+pos[0],'distance_px':[x*CELL for x in idx],'unopposed_arrivals_tick':arrivals})
        reports.append({'merge_pairs':merges,'wave':w['wave'],'count':len(rows),'independent_unopposed':normal[:3],'nearest_windows':pair_details(src,rows,p),'ranged_stalls_conditional':stops})
    post={}
    if c['goal'].get('outpost'):
        x,y=c['goal']['outpost']['point']
        for a in ('bigmouth','longneck','healer'):
            if a not in q['actors']:continue
            seats=[]
            for h in q['heat']:
                k=h['cell'];rad=q['actors'][a]['high_radius'] if k==c['goal']['high_cell'] else q['actors'][a]['radius']
                dst=math.hypot(60+56*(k%15)-x,88+56*(k//15)-y)
                if dst<=rad:seats.append({'cell':k,'distance':round(dst,2),'radius':rad})
            post[a]=sorted(seats,key=lambda t:t['distance'])
    return {'id':c['id'],'outpost_body_reach':post,'candidate_id':c['candidate_id'],'ranged_scope':'One deployed legal guard triggers aim on birth, no preceding cooldown/interrupt; what-if physics, NOT a native AI replay.','hunt_scope':'R2 idle chip=1; guardian-specific actual healing/control/return to defense determines realized timings. Not a predicted loot or victory.','open_food':food,'hunt':treasury,'waves':reports}


def main():
    ap=argparse.ArgumentParser(description=__doc__);ap.add_argument('--out',type=Path);a=ap.parse_args()
    out=a.out or ROOT/'tmp/checks'/('m45-admission-'+str(time.time_ns()))/'audit.json'
    checks=0;records=[];book={};extra_rows=[]
    def ck(ok,label):
        nonlocal checks
        if not ok:raise AssertionError(label)
        checks+=1
    for q in ('Q01','Q02','Q03'):
        src=load(REFERENCE/(q+'.json'));br=brief_for(q);ss=stream(br['seed'],q,'route')
        assert src['step']==.05 and all(len(w['spawns'])>=15 for w in src['waves'])
        rr=m45_routes.generate(br,ss,budget=24)['routes'];ck(len(rr)==24,q+' 24 routes')
        book[q]={'accepted_routes':0,'rejected_routes':0,'admitted_waves':0,'rejected_waves':0,'rejections':[]}
        for rt in rr:
            compiled=compile_waves(br,rt,src)
            book[q]['accepted_routes' if compiled['accepted'] else 'rejected_routes']+=1
            for sw,w in zip(src['waves'],compiled['waves']):
                rows=w['spawns'];orig=sw['spawns'];order=w['source_order'];cap=w['capacity'];tag=(q,rt['id'],w['wave'])
                ck(sorted(order)==list(range(len(orig))),tag);ck([norm(r) for r in rows]==[norm(orig[i]) for i in order],tag)
                ck({min(r['at_tick'] for r in rows),max(r['at_tick'] for r in rows)}=={sw['start_tick'],sw['effective_tail_tick']},tag)
                ck(all(r['at_tick']==orig[j]['at_tick'] for r,j in zip(rows,order) if locked(orig[j])),tag)
                ck(len(rows)>=15 and all(0<=r['lane']<len(rt['paths']) for r in rows),tag)
                actual=observe(src,w,rt['expanded'])
                ck(actual[:3]==(cap['same_tick_pairs'],cap['severe_pairs'],cap['severe_ticks']),tag)
                if cap['accepted']:
                    ck(actual[:3]==(0,0,0),tag);book[q]['admitted_waves']+=1
                else:book[q]['rejected_waves']+=1;book[q]['rejections'].append({'route':rt['id'],'wave':w['wave'],'ports':len(rt['mouths']),'attempts':cap['attempts'],'reason':cap['witness'],'proof':cap['lower_bound_proof']})
            records.append({'qid':q,'route':rt['id'],'accepted':compiled['accepted'],'ports':len(rt['mouths']),'loads':[[p['counts'] for p in w['capacity']['ports']] for w in compiled['waves']]})
        for f in sorted(FROZEN.glob(q+'-?.json')):
            c=load(f);v=extra(c,src);extra_rows.append(v);ck(all(x['possible'] for x in v['hunt'].values()),f.stem+' actual R2 reachable')
    # Negative case disproves ignoring physical-mouth identity. Same point,
    # two LANE LABELS; 15 slimes in four ticks are impossible. No delays/new exits.
    ref=load(REFERENCE/'Q01.json');raw=[{'at_tick':i%5,'enemy':'slime','lane':i%2} for i in range(15)];raw.sort(key=lambda x:x['at_tick'])
    ref['waves']=[{'wave':1,'spawns':raw,'start_tick':0,'effective_tail_tick':4}]
    bad=compile_waves({}, {'expanded':[[[0,0],[1,0],[2,0]],[[0,0],[1,0],[2,0]]]},ref)['waves'][0]
    ck(not bad['capacity']['accepted'] and bad['capacity']['lower_bound_proof']['required_window_lower_bound']>4,'impossible shared mouth')
    # Floor invariant also applies AFTER removing any legally marked raiding group.
    # These are contract fixtures (not another playable Q or a tested live nest).
    def direct_floor(q):
        direct=[r for r in q if r.get('source')!='pending' and not r.get('split_child')]
        sides=Counter(r['counterraid_group'] for r in direct if r.get('counterraid_group'))
        return len(direct)-max(sides.values(),default=0)
    ck(direct_floor([{'enemy':'slime'}]*15+[{'counterraid_group':'north'},{'counterraid_group':'south'}])==16,'conditional raid minimum')
    ck(direct_floor([{}]*12+[{'counterraid_group':'north'}]*3+[{'source':'pending'},{'split_child':True}])==12,'cannot count pending/split children or dismissed group')
    large=[{'enemy':'slime','lane':0,'at_tick':i*10} for i in range(105)]
    ref['waves']=[{'wave':1,'spawns':large,'start_tick':0,'effective_tail_tick':1040}]
    unlimited=compile_waves({}, {'expanded':[[[0,0],[1,0],[2,0]]]},ref)['waves'][0]
    ck(unlimited['capacity']['accepted'] and len(unlimited['spawns'])==105 and unlimited['effective_tail_tick']==1040,'no authored cap and no tail drag')
    result={'high_count_isolated':len(unlimited['spawns']),'scope':'Offline only: 20Hz no-player nominal motion, all pairs. Previously verified body-width estimates, actual native speed/wave/profile. Does not replace normal-economy Godot battles.', 'checks':checks,'books':book,'routes':records,'selected':extra_rows,'negative':bad['capacity']}
    out.parent.mkdir(parents=True,exist_ok=True);out.write_text(json.dumps(result,ensure_ascii=False,indent=1),encoding='utf-8');print(out);print(checks,[(q,b['accepted_routes'],b['admitted_waves'],b['rejected_waves']) for q,b in book.items()],len(extra_rows))
if __name__=='__main__':main()
