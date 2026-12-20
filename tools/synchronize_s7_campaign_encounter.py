"""Synchronize a portion of *existing* attacking waves, not their total length, global stats or count.
Metric: independent before/after arrival density at two different board positions (screening only).
Final eligibility still needs actual Godot selected-level matches with two builds and zero progression."""
from collections import Counter
from itertools import combinations
from copy import deepcopy
from math import hypot,dist
from statistics import median
import argparse
from calibrate_s7_campaign_ease import *
from probe_s7_campaign_cadence import WEIGHT,enemy_speeds
def poly(p):
    step=0.0;out=[]
    for a,b in zip(p,p[1:]):
        length=56*dist(a,b)
        for i in range(max(1,int(length/20))):
            n=max(1,int(length/20));out.append((step+length*i/n,(a[0]+(b[0]-a[0])*i/n,a[1]+(b[1]-a[1])*i/n)))
        step+=length
    return step,out
def focal(paths,pads,lines,l):
    length,s=poly(paths[l]);post=[];others=[]
    for team in lines:
        actual=[(a,pads[i])for a,i in team]
        # Use position only. Do not claim damage/range: buff/true block and wave AI are simulated.
        def distguard(point):
            nearby=[dist(point,q)for typ,q in actual if typ=='bigmouth']
            return min(nearby or [dist(point,q)for _,q in actual]or[99])
        useful=[(distguard(y),abs(x/length-.49),x)for x,y in s if .28*length<=x<=.71*length]
        post.append(min(useful)[2])
    return median(post)
def risk(ats,rows,distances,speed,offset=1.):
    arrivals=sorted((at+20*distances[s['lane']]*offset/speed[s['enemy']],WEIGHT.get(s['enemy'],1)*(1.5 if s.get('elite')else 1))for at,s in zip(ats,rows))
    peak=max(sum(v for t,v in arrivals if x<=t<=x+48)for x,_ in arrivals)
    near=sum(min(v,vv)for i,(x,v)in enumerate(arrivals)for y,vv in arrivals[i+1:]if y-x<=42)
    return peak+.11*near
def candidate_sync(db,key):
    entry,z,raw=db[key];n=int(key[1:]); rr=id_rows(OUT/BASELINE,key)
    if not all((p,t) in rr for p in ('A','C')for t in ('0','1')):return
    goal=z['goal']
    if n<61 or n in {101,190,270,271,276,292}or goal not in ('survive','dual','harvest')or z.get('mechanics',{}).get('boss')or len(z['recipe']['variants'])!=1 or any(z.get(x)for x in ('frontline_outpost','counterraid','sluice_revision','intro_course')):return
    cr=[rr['C',t]for t in ('0','1')]; ar=[rr['A',t]for t in ('0','1')]
    if not all(r['phase']=='victory'for r in cr)or not any(r['phase']=='victory'for r in ar):return
    paths=z['recipe']['variants'][0]['paths'];pads=z['recipe']['pad_cells'];sp=enemy_speeds();best=(0,None,None)
    for i,w in enumerate(z['waves']):
        rows=w['spawns'];lanes=sorted({r['lane']for r in rows})
        if i==0 or len(rows)<8 or len(lanes)<1 or not all(i<len(r['waves']) for r in cr):continue
        real=[r['waves'][i]for r in cr]
        if sum(r['deaths']for r in real)>2 or max(r['leaks']for r in real)>1:continue
        end=max(r['at_tick']for r in rows);opening=[r['lineup'] for r in real]
        loc={l:focal(paths,pads,opening,l) for l in lanes}
        if any(l>=len(paths)for l in lanes):continue
        starts=[s['at_tick']for s in rows]
        primary=[l for l,c in Counter(q['lane']for q in rows).most_common() if c>=3]
        for ls in [(l,) for l in primary]+list(combinations(primary[:3],2)):
            # At most two existing attacking roads in the chosen packet; four unrelated
            # entrances cannot abruptly switch to/reinforce our focus through this tool.
            eligible=[j for j,s in enumerate(rows) if s['lane']in ls and 0<starts[j]<end and not any(s.get(k)for k in ('boss','ambush_progress','cart_hunter','counterraid_group'))]
            if len(eligible)<3:continue
            for a in range(0,len(eligible)-2,3):
                ix=eligible[a:a+8]
                if len(ix)<3:continue
                etas=[starts[j]+20*loc[rows[j]['lane']]/sp[rows[j]['enemy']] for j in ix]
                orig=sum(risk(starts,rows,loc,sp,d) for d in (.92,1.08))*.5
                for delta in (-25,0,25):
                    target=median(etas)+delta;new=starts[:]; taken={(q['lane'],t)for j,(q,t)in enumerate(zip(rows,starts))if j not in ix}
                    for j in sorted(ix,key=lambda j:(sp[rows[j]['enemy']],rows[j]['lane'],starts[j])):
                        r=rows[j];l=r['lane'];at=starts[j];ideal=target-20*loc[l]/sp[r['enemy']]
                        # Never increase the original battle window or surprise the player
                        # with multiple enemies sitting in exactly the same footprint.
                        allowed=[x for x in range(max(1,at-160),min(end-1,at+160)+1) if all(ln!=l or abs(x-tt)>=12 for ln,tt in taken)]
                        t=min(allowed,key=lambda x:(abs(x-ideal),abs(x-at)))if allowed else at
                        if (l,t)in taken:break
                        new[j]=t;taken.add((l,t))
                    else:
                        after=sum(risk(new,rows,loc,sp,d)for d in (.92,1.08))*.5
                        if after<orig*1.23 or after<orig+2.0:continue
                        changed=[j for j in ix if abs(new[j]-starts[j])>=3]
                        if len(changed)<2:continue
                        actual=starts[:]
                        for j in changed:actual[j]=new[j]
                        if any(Counter((rows[j]['lane'],t)for j,t in enumerate(actual))[cell]>max(1,Counter((r['lane'],tt)for r,tt in zip(rows,starts))[cell])for cell in {(r['lane'],t)for r,t in zip(rows,actual)}):continue
                        gain=after-orig-.012*len(changed);gainratio=gain/max(1,orig)
                        merit=gainratio+.03*gain-.00012*sum(abs(new[j]-starts[j])for j in changed)
                        if merit>best[0]:
                            spec=[(i+1,starts[j],rows[j]['lane'],rows[j]['enemy'],{'at_tick':new[j]}) for j in changed]
                            view=dict(wave=i+1,roads=ls,original_density=round(orig,2),candidate_density=round(after,2),focal_pixels={l:round(loc[l],1) for l in ls},slots=len(changed))
                            best=(merit,spec,view)
    if best[1]: return dict(id=key,base_sha=dig(raw),mode='press',slots=best[1]), best[2]
def main():
    p=argparse.ArgumentParser();p.add_argument('--output',required=True);p.add_argument('--ids',required=True);a=p.parse_args();d=directory();spec=[];meta={}
    for key in a.ids.split(','):
        out=candidate_sync(d,key)
        if out:
            s,r=out;spec.append(s);meta[key]=r
    dest=tag(a.output);exclusive(dest/'focused.json',canonical(spec));exclusive(dest/'design.json',canonical(meta))
    print(len(spec),meta)
if __name__=='__main__':main()
