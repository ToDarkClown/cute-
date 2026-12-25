"""M4/M5 tactical screen. Exact segment/circle coverage, not a substitute combat engine."""
from m45_contract import box_cells
from collections import Counter
from functools import lru_cache
from itertools import combinations
from math import ceil,hypot,sqrt
from statistics import median
from m45_wave_capacity import compile_waves,cell,xy,paths,TILE,RANGED,SUPPORT,WINDUP,percentile,common_merge


def square_dist(a,b):
    x,y=xy(a);u,v=xy(b);return ((x-u)**2+(y-v)**2)*TILE*TILE


@lru_cache(maxsize=200000)
def intervals(p,site,radius):
    # Expanded axis-aligned logical polyline; intersect each 56-world-pixel
    # segment exactly, then coalesce touching intervals at every corner.
    ox,oy=xy(site);out=[]
    for i,(a,b) in enumerate(zip(p,p[1:])):
        ax=(a[0]-ox)*TILE;ay=(a[1]-oy)*TILE
        dx=b[0]-a[0];dy=b[1]-a[1]
        dot=ax*dx+ay*dy;cross=ax*dy-ay*dx;disc=radius*radius-cross*cross
        if disc<0:continue
        root=sqrt(disc);lo=max(0.,-dot-root);hi=min(TILE,-dot+root)
        if hi<=lo:continue
        start=i*TILE+lo;end=i*TILE+hi
        if out and start<=out[-1][1]+.00001:out[-1]=(out[-1][0],end)
        else:out.append((start,end))
    return tuple(out)


def tactics(brief,pp,scene,goal,ref,waves):
    high=int(goal["high_cell"]);seals=set(goal["seals"]);boxes=goal["boxes"]
    hidden=set(scene.get("hidden_cells",[]))|set(scene.get("blocked_click_cells",[]));free=set(scene["free_cells"])-seals-box_cells(goal)-hidden
    actors={a:{"cost":s["cost"],"radius":s["radius"],"high_radius":s["high_radius"],"opening_affordable":s["cost"]<=ref["food"],"role":"support" if a in SUPPORT else ("ranged" if a in RANGED else "front")}
            for a,s in ref["actors"].items() if s["unlocked"]}
    lens=[TILE*(len(p)-1) for p in pp]
    merge=common_merge(pp);roads={cell(p) for line in pp for p in line};mouths={cell(p[0]) for p in pp}
    def cover_at(s,a):
        r=float(actors[a]['high_radius' if s==high else 'radius'])
        iv=[intervals(p,s,r) for p in pp]
        cc=[sum(b-a for a,b in segments)/max(1,L) for segments,L in zip(iv,lens)]
        return r,iv,cc
    heat=[];boxhits={k:[] for k in boxes};box_all={k:[] for k in boxes};reachbest={}
    def treasure_dist(site,kind):
        foot=goal.get("box_footprints",{}).get(kind,[boxes[kind]])
        return min(square_dist(site,v) for v in foot)
    for site in sorted(free):
        by={};pot=[];opener=relief=passes=cross=0.;treas=0;contact=float('inf')
        for name,info in actors.items():
            radius,iv,cc=cover_at(site,name); earliest=[round(s[0][0],1) if s else None for s in iv]
            hunt_radius=min(radius,72.) if name=="bigmouth" else radius
            for kind,bpos in boxes.items():
                if treasure_dist(site,kind)<=hunt_radius**2:box_all[kind].append([site,name])
            if not any(cc):continue
            ct=min(x for x in earliest if x is not None)
            ps=max(map(len,iv))
            by[name]={"radius":radius,"cover":[round(x,3) for x in cc],"contact_px":ct,"contact_by_lane_px":earliest,"passes":ps}
            if name in RANGED:
                for kind,bpos in boxes.items():
                    if treasure_dist(site,kind)<=radius**2:
                        boxhits[kind].append([site,name]);treas+=1
            if name in SUPPORT or not info["opening_affordable"]:continue
            pot.append(sum(cc)/len(cc));cross=max(cross,min(cc))
            front=sum(max(0.,1-(s[0][0]/max(1,L))*2) if s else 0 for s,L in zip(iv,lens))/len(iv)
            late=sum(max(0.,1-((L-s[-1][-1])/max(1,L))*2) if s else 0 for s,L in zip(iv,lens))/len(iv)
            opener=max(opener,front);relief=max(relief,late);passes=max(passes,ps);contact=min(contact,ct)
        B=max(pot,default=0.);score=min(100,100*(.47*min(1.,B/.55)+.16*opener+.14*relief+.11*min(1.,cross/.45)+.09*min(1.,passes/2)+.03*min(1.,treas/2)))
        heat.append({"cell":site,"score":round(score,2),"contact_px":None if contact==float('inf') else contact,"cover":[round(max((d["cover"][i] for a,d in by.items() if a not in SUPPORT),default=0),3) for i in range(len(pp))],"passes":int(passes),"by_actor":by,"front":round(opener,3),"late":round(relief,3),"shared":round(cross,3),"treasure":bool(treas)})
    usable=sorted((h for h in heat if h["passes"]),key=lambda h:(-h["score"],h["cell"]))
    # Find genuinely different useful districts rather than just two adjacent best pads.
    choices=[]
    def score_kind(h,k):
        allow=h["score"]*.003
        return allow+({"front":h["front"],"back":h["late"],"cross":h["shared"],"return":min(1.,(h["passes"]-1)*.8),"hunt":float(h["treasure"])}[k])
    for kind in ("front","back","return","cross","hunt"):
        ranked=sorted(usable,key=lambda h:(-score_kind(h,kind),h["cell"]))
        if not ranked:break
        best=next((h for h in ranked if all(square_dist(h["cell"],old["cell"])>=4*TILE*TILE for old in choices) and score_kind(h,kind)>=score_kind(ranked[0],kind)*.76),None)
        if best:choices.append({"role":kind,"cell":best["cell"],"score":best["score"],"potential":round(score_kind(best,kind),3)})
    rejects=[]
    if len(choices)<2:rejects.append({"code":"CHOICE","reason":"正常粮预算未找到两处相距两格、有不同射界的免费开局选择。","cell":high})
    for name,possibilities in boxhits.items():
        if not any(actors[a]["opening_affordable"] for _,a in possibilities):rejects.append({"code":"HUNT","reason":name+" 没有解锁且开局粮能招的远程守卫射位。","cell":boxes[name]})
    fw=waves[0]["spawns"];step=ref["step"]
    freq=Counter(r["enemy"] for w in waves for r in w["spawns"])
    actor_rows={}
    for name,info in actors.items():
        candidates=[(h["cell"],h["by_actor"][name]) for h in usable if name in h["by_actor"]]
        if not candidates:continue
        bydistrict=[]
        for c in choices:
            at=next((h["by_actor"].get(name) for h in usable if h["cell"]==c["cell"]),None)
            if not at:continue
            impacts=[r["at_tick"]+ceil(at["contact_by_lane_px"][r["lane"]]/(ref["enemies"][r["enemy"]]["speed"]*step)) for r in fw if at["contact_by_lane_px"][r["lane"]] is not None and "ambush_progress" not in r]
            bydistrict.append({"cell":c["cell"],"first_possible_tick":min(impacts,default=None),"role":c["role"]})
        actor_rows[name]=bydistrict
    # Geometry-based ranged lock sensitivity per candidate cluster. A standing
    # guard at a site is an external interaction; the zero-overlap entrance
    # certificate does NOT classify such a stoppage as independent movement.
    risks=[]
    for a,(rad,windup) in WINDUP.items():
        if not freq[a]:continue
        opts=[]
        for c in choices:
            for j,p in enumerate(pp):
                iv=intervals(p,c["cell"],rad)
                if iv:opts.append({"site":c["cell"],"lane":j,"first_lock_px":round(iv[0][0],1),"inside_entrance":iv[0][0]<=84})
        risks.append({"actor":a,"radius":rad,"windup_ticks":windup,"deploy_sensitive":opts,"actual_halt":"requires live target and combat recorder"})
    # Separate the tactical signature from art/seed to avoid scoring a skin change
    # as a different strategy. Returns are repeated reachable intervals, not bends.
    sig={"ports":len(mouths),"lanes":len(pp),"length":sum(lens)/len(lens)/TILE,"spread":(max(lens)-min(lens))/TILE,
         "shared_fraction":sum((len(p)-1-i)/max(1,len(p)-1) for p,i in zip(pp,merge))/len(pp),
         "early_access":sum(h["front"]>.72 for h in usable)/max(1,len(usable)),
         "late_access":sum(h["late"]>.72 for h in usable)/max(1,len(usable)),
         "cross_access":sum(h["shared"]>.29 for h in usable)/max(1,len(usable)),
         "repeat_access":sum(h["passes"]>=2 for h in usable)/max(1,len(usable)),
         "fire_cover":sum(h["score"] for h in usable[:5])/max(1,100*min(5,len(usable))),
         "districts":len(choices),"box_access":sum(len({k for k,a in sites}) for sites in boxhits.values())/max(1,len(free)*3)}
    outpost=goal.get("outpost")
    if outpost:
        pos=outpost.get("cell",outpost.get("anchor_cell",None)) if isinstance(outpost,dict) else outpost
        if pos is not None:
            post=cell(pos); protect=[h["cell"] for h in usable if square_dist(h["cell"],post)<=max(v['radius'] for a,v in actors.items() if a not in SUPPORT)**2]
            if not protect:rejects.append({"code":"POST","cell":post,"reason":"真实解锁进攻伙伴没有可支付的前哨支援位。"})
            sig['outpost_access']=len(protect)/max(1,len(free))
    advantages=[v["cell"] for v in choices]
    quality=min(100.,35.+12*min(3,len(choices))+19*sig['fire_cover']+6*min(1,sig['repeat_access']*2)+4*min(1,sig['box_access']*2))
    return {"hunt_enabled":"R2 all-guardian idle; ranged-only site minimum also required","actors":actors,"heat":heat,"advantages":advantages,"districts":choices,"score":round(quality,3),"rejects":rejects,"tactical_signature":sig,"coverage_scope":"Continuous segment/circle intersections using native unlocked guardian ranges at normal food. Support radii are not damage. No simulated wins.","opening_food":ref["food"],"opening_actor_first_opportunity":actor_rows,"treasure_reach":{k:{"cell":boxes[k],"sites":sorted({s for s,a in v}),"actors":sorted({a for s,a in v}),"ranged_sites":sorted({s for s,a in boxhits[k]}),"ranged_actors":sorted({a for s,a in boxhits[k]}),"rule":"R2 idle all guardians; bigmouth contact <=72px; no guaranteed casts while occupied"} for k,v in box_all.items()},"ranged_stop_conditions":risks,"actual_first_contact":None,"natural_win":None}


def evaluate(brief,route,scene,wave,base,goal=None):
    goal=goal or scene['goal']
    report=tactics(brief,paths(route),scene,goal,base,wave["waves"])
    for w in wave["waves"]:
        cap=w["capacity"]
        if not cap["accepted"]:
            proof=cap["lower_bound_proof"]
            report["rejects"].insert(0,{"code":"CAPACITY","reason":("顺序无关净距下界超过原时间窗" if proof else "固定原时间窗内未找到满足净距/预警的合法排布；非全局无解证明"),"wave":w["wave"],"cell":max(cap["ports"],key=lambda p:p["counts"])["cell"],"witness":cap["witness"],"proof":proof,"observed_severe":cap["severe_pairs"],"threshold":0})
    if report["rejects"]:report["score"]=0.
    return report


def tactical_distance(a,b):
    x=a.get("tactical_signature",a);y=b.get("tactical_signature",b)
    scales={"length":13,"spread":8,"shared_fraction":.40,"early_access":.25,"late_access":.25,"cross_access":.36,"repeat_access":.36,"fire_cover":.20,"districts":2,"box_access":.28,"outpost_access":.3,"ports":1,"lanes":1}
    keys=sorted(set(x)&set(y)&set(scales))
    if not keys:return 0.
    return round(sum(min(1.,abs(x[k]-y[k])/scales[k]) for k in keys)/len(keys),4)
