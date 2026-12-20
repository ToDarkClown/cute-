"""One ordinary map pad may be moved for a shadow A/B. Never change paths, highground, locked guard slots or abilities.
Match real deployed ranged guards against genuinely separate directed road edges (exclude shared end paths).
Run engine & visual gating separately. Screen only; mark unsupported if an equivalent nearby pad remains."""
from calibrate_s7_campaign_ease import *
from observed_s7_campaign_peaks import match
from math import dist
from itertools import combinations, product
from statistics import mean
import argparse
R={'longneck':204,'mushroom':228,'claude':232,'deepseek':240}
def edges(path):
    segs=[];p=tuple(path[0])
    for dest in path[1:]:
        q=tuple(dest);delta=tuple((b>a)-(b<a)for a,b in zip(p,q));assert not all(delta)
        while p!=q:
            end=tuple(a+b for a,b in zip(p,delta));segs.append((p,end));p=end
    return segs
def samples(es):
    return [((a[0]*(10-i)+b[0]*i)/10,(a[1]*(10-i)+b[1]*i)/10)for a,b in es for i in range(1,11)]
def covers(pad,pts,r):
    return sum(dist(pad,t)*56<=r for t in pts)/len(pts)
def screen(cfg,stage,obs,db):
    k=cfg['id'];n=int(k[1:]);r=stage['recipe']
    if cfg['role']not in('peak','normal') or n<101 or stage['goal']not in ('survive','dual')or any(stage.get(f)for f in ('auto_sluice','sluice_revision','counterraid','frontline_outpost','intro_course'))or (stage.get('mechanics')or{}).get('boss') or len(r['variants'])!=1 or obs.get('C_wins')!=2 or obs['C_ease']<9.35 or obs['A_wins']<1:return
    paths=r['variants'][0]['paths'];raw=id_rows(OUT/BASELINE,k);units=list(map(edges,paths));field=set(c for e in units for edge in e for c in edge)
    pads=list(map(tuple,r['pad_cells']));reserved=set(map(tuple,r.get('wetland_cells',[])+r.get('facility_cells',[])))
    blocked=set(stage.get('grain_pad_ids',[]))|{r['highground_pad']}
    proposals=[]
    # Only actual formations, not a range circle stamped on an unoccupied pad.
    for i,p in enumerate(pads):
        if i in blocked:continue
        armed=[]
        for s0 in ('0','1'):
            matches=[R[a]for w in raw['C',s0]['waves'] for a,ix in w['lineup']if ix==i and a in R]
            if matches:armed.append(max(matches))
        if not armed:continue
        radius=min(armed)
        for l,m in combinations(range(len(units)),2):
            left=[e for e in units[l]if e not in units[m]];right=[e for e in units[m]if e not in units[l]]
            if min(map(len,(left,right)))<5:continue
            L,U=samples(left),samples(right);a1,b1=covers(p,L,radius),covers(p,U,radius)
            if min(a1,b1)<.36:continue
            backups=[min(covers(q,L,radius),covers(q,U,radius))for j,q in enumerate(pads)if j!=i and j not in blocked]
            rival=max(backups,default=0)
            if rival>min(a1,b1)-.025:continue
            for q in product(range(1,14),range(8)):
                if q in field or q in pads or q in reserved or dist(p,q)>4.3 or dist(p,q)<1.5 or min(dist(q,t)for t in field)>1.42:continue
                # Don't create a visually paired/clustered pad or a useless specialist spot.
                if any(dist(q,z)<1.42 for j,z in enumerate(pads)if j!=i):continue
                a2,b2=covers(q,L,radius),covers(q,U,radius);strong=max(a2,b2);weak=min(a2,b2)
                if weak>min(a1,b1)-.15 or strong<min(.62,max(a1,b1)-.04):continue
                other=U if a2>b2 else L
                if not any(covers(t,other,radius)>.50 for j,t in enumerate(pads)if j!=i and j not in blocked):continue
                merit=(len(armed)-1)*.3+(min(a1,b1)-rival)*2+(min(a1,b1)-weak)*.7+max(0,strong-max(a1,b1))-.028*dist(p,q)
                proposals.append((merit,dict(id=k,pad=i,old=list(p),new=list(q),lanes=[l,m],range_ceiling=radius,
                    original_coverage=[round(a1,3),round(b1,3)],replacement_coverage=[round(a2,3),round(b2,3)],other_pad_best=round(rival,3),teams_using=len(armed))))
    if proposals:return max(proposals,key=lambda v:v[0])
def main():
    ap=argparse.ArgumentParser();ap.add_argument('--out');ap.add_argument('--ids',default='');a=ap.parse_args();D=directory()
    cs=static_rows(D,roles(D));obs=[annotate(c,id_rows(OUT/BASELINE,c['id']))for c in cs];protect={m['recovery']for m in match(obs).values()if m.get('recovery')};options=[]
    ns=set(a.ids.split(','))if a.ids else set()
    for c,o in zip(cs,obs):
        k=c['id']
        if k in protect or (ns and k not in ns):continue
        v=screen(c,D[k][1],o,D)
        if v:options.append(v)
    options.sort(reverse=True,key=lambda v:v[0])
    print([(round(x,3),y['id'],y['pad'],y['old'],y['new'],y['original_coverage'],y['replacement_coverage'])for x,y in options[:12]])
    if not a.out:return
    assert ns and 1<=len(ns)<=2 and {y['id']for x,y in options}==ns
    dst=tag(a.out);answers=[];source=dig(WORLD.read_bytes())
    for _,v in options:
        k=v['id'];c=next(z for z in cs if z['id']==k);_,b,raw=D[k];q=deepcopy(b);assert q['recipe']['pad_cells'][v['pad']]==v['old']
        q['recipe']['pad_cells'][v['pad']]=v['new'];q['content_revision']+=1
        assert q['waves']==b['waves'] and len(q['recipe']['pad_cells'])==len(b['recipe']['pad_cells'])
        blob=canonical(q);exclusive(dst/'maps'/f'{k}.json',blob)
        answers.append(dict(id=k,mode='press',target=c['normal_target'],before_sha=dig(raw),after_sha=dig(blob),changes=[dict(kind='one_sided_guard_pad',**v)],threat_change=0))
    exclusive(dst/'batch.json',canonical(dict(scope='isolated native branch-specific pad experiment; not production',world=source,stages=answers,skipped=[])))
if __name__=='__main__':main()
