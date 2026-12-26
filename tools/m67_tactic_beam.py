"""Bounded offline *ranking* for alternate lawful C-growth opening drafts.
Uses real route intervals, incoming resistance/health/speed, and paid actor costs.
Not a combat simulation; only native m67_fixed_counterstrategy may prove victory."""
from __future__ import annotations
import argparse,collections,itertools,json,math
from m45_contract import canonical,ROOT
from m45_capacity import intervals
from m45_road_similarity import _paths
from m67_maps import geometry_ref
from m67_effective import load
# Global count is an offline rank, not a gameplay cap.
OPENINGS=(("bigmouth",)*5,("fog",)+("bigmouth",)*4,("fog",)+("bigmouth",)*3+("healer",),("mushroom","fog","bigmouth"))
def dxy(c,d):return math.hypot(c%15-d%15,c//15-d//15)*56
def make(gid,budget,version):
    c,e=load(gid,"C");raw,ref=geometry_ref(c["brief"]);pp=_paths(c['route'])
    # Native free cells includes legal feet where treasure item envelopes are occluded;
    # blocked_click/loot icon audit is not a new guardian placement ban.
    free=set(e["native"]["free_cells"])-set(c["goal"]["seals"])
    actors=ref["actors"];rows=c["wave"]["waves"][0]["spawns"]
    high=c["goal"]["high_cell"];data={}
    enemies=[raw["enemies"][r["enemy"]]["spec"] for r in rows]
    counts=collections.Counter(x["lane"]for x in rows);allcost={k:int(actors[k]["cost"]) for k in actors}
    stage=e["trial_v5"]["actor_stages"]
    def get_range(a,k):
        return stage[a]["high_range" if k==high else "range"][0]
    for a in set(sum((list(x)for x in OPENINGS),[])):
        if a not in stage or a not in c["report"]["actors"]:continue
        for k in sorted(free):
            ray=get_range(a,k);cov=[]
            for j,r in enumerate(rows):
                en=enemies[j];ln=r["lane"]
                dist=sum(y-x for x,y in intervals(pp[ln],k,ray))
                # Conservative contention, geometric window, and real mitigation only.
                # Every opening is still a hypothesis; don't infer hit count or kill.
                period=max(1,actors[a]["stats"]["interval_ticks"])
                strike=actors[a]["stats"]["damage"]
                resistance=(en.get("arcane_resist_pct",0) if a=="fog" else en.get("physical_resist_pct",0))
                strike=max(0,strike*(1-resistance/100))
                contention=1.6+(counts[ln]-1)*(.15 if a=="mushroom" else .30)
                potential=(dist*20/max(1,en["speed"]))/period*strike/contention
                if a=="bigmouth" and dist>0:potential+=1.8*strike
                if a=="fog":potential*=1.6
                cov.append((potential/max(1,en["hp"]),dist,ray))
            data[(a,k)]=cov
    def score(state):
        value=0.;focus=0.;support=0.
        # Distinct lanes matter: short lanes need earlier stopping before the long lane arrives.
        for j,r in enumerate(rows):
            en=enemies[j];ln=r["lane"];dps=sum(data[x][j][0]for x in state)
            fog=any(a=="fog" and data[(a,k)][j][1]>0 for a,k in state)
            dps*=1.22 if fog else 1.
            value+=min(1.15,dps)*en.get("leak",1)*(1.+.3/max(.4,len(pp[ln])/max(map(len,pp))))
        for a,k in state:
            if a=="healer":
                support+=.7*sum(dxy(k,t)<=get_range(a,k) for role,t in state if role!="healer")
            if a=="bigmouth":
                # prefer intercept in legal footprint with fire support rather than far away block
                focus+=.17*sum(min(data[(a,k)][j][0],data[(b,t)][j][0]) for b,t in state if (a,k)!=(b,t) and b!="healer" for j in range(len(rows)))
        return value+min(3.5,focus)+support
    opt=[]
    for pattern in OPENINGS:
        if any(a not in c["report"]["actors"] for a in pattern) or sum(allcost[a]for a in pattern)>budget:continue
        beam=[()]
        for i,a in enumerate(pattern):
            # 30 safe map feet typical. Full candidate expansion, cap 48 intermediate states.
            # Deterministic role assignment, distinct cells, canonical dedup.
            states={tuple(sorted(b+((a,k),))) for b in beam for k in free if k not in {v for _,v in b} and (a,k) in data}
            beam=sorted(states,key=lambda s:(-score(s),s))[:48]
        if not beam:continue
        best=beam[0];opt.append({"roles":dict(collections.Counter(pattern)),"cost":sum(allcost[a]for a,_ in best),"score":round(score(best),4),"cells":[[a,k]for a,k in best]})
    if len(opt)<2:raise ValueError("map cannot support >=2 different role patterns at actual opening budget")
    later=[]
    for i,z in enumerate(opt):
        state=tuple(tuple(x)for x in z["cells"])
        # For G038, retain all opening defenders and reinforce between native waves.
        # Evaluate the top healers after the opening instead of blindly adding more
        # healers on the same pad. Attack fallback is reinforcements, not a scripted win.
        remaining=set(free)-set(k for _,k in state)
        medic=sorted(remaining,key=lambda k:(-sum(dxy(k,t)<=get_range("healer",k)for role,t in state),k))[:1] if any(a=="bigmouth" for a,_ in state) else []
        extra=[]
        if "healer" not in z["roles"] and "healer" in c["report"]["actors"] and medic:
            extra.append({"actor":"healer","cell":medic[0],"from_wave":2})
            remaining-=set(medic)
        # Put repeated defenders at the actual best uncovered battle-foot geometry.
        for a in ("mushroom","bigmouth","fog"):
            if a not in c["report"]["actors"] or not remaining:continue
            k=max(remaining,key=lambda k:(score(state+((a,k),)),-k))
            extra.append({"actor":a,"cell":k,"from_wave":2 if a=="mushroom" else 3,"min_food":allcost[a]})
            remaining.discard(k)
        variant={"name":"beam_composition_"+str(i+1),"tools":["store_bolt","radish_aid"],"fallback":"guard_screen" if "mushroom" in z["roles"] else "evolution_bank","adaptive_fallback":True,"reserve_from_wave":3,"reserve_health":4,"waves":{"1":[{"actor":a,"cell":k,"required":True}for a,k in z["cells"]]},"later":extra}
        later.append(variant)
    plan={"schema":"m67.tactical-plan/1","level":gid,"candidate_id":c["candidate_id"],"effective_id":e["effective_id"],"source":"bounded coverage/mitigation/role packing hypotheses from actual frozen wave_1; no asserted results or added food","variants":later}
    path=ROOT/"tools/m67_tactical_plans"/(gid+"-v"+str(version)+".json")
    if path.exists():raise FileExistsError(path)
    path.write_bytes(canonical(plan));print(json.dumps({"path":str(path),"candidate":c["candidate_id"],"opening_choices":opt},ensure_ascii=False))
if __name__=="__main__":
    p=argparse.ArgumentParser(description=__doc__);p.add_argument("gid");p.add_argument("--budget",type=int,required=True,help="native existing opening budget after actual harvest; no injected food");p.add_argument("--version",type=int,required=True);a=p.parse_args();make(a.gid,a.budget,a.version)

