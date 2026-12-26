"""Plan-only dual-target C strategies from signed geometry and real prior failed runs.

Never launches Godot, changes maps, injects grain, or changes the signed fixture.
Positions are hypotheses; only the existing fixed-counterstrategy engine can
prove them. New versioned JSON preserves every previously tested plan.
"""
from __future__ import annotations
import argparse,hashlib,json,math,re,time
from pathlib import Path
import run_m67_qa as qa
import run_m67_fixed_counterstrategy as fixed

GEN="m67.dual-wall-planner/1"
EXCLUDE={"G040","G060","G278"} # separately verified real legal wins
PLAN_DIR=qa.ROOT/"tools/m67_tactical_plans"
CHECK=qa.ROOT/"tmp/checks"

def rows_for_c():
    rows={}
    for p,doc in qa.good_reports():
        for r in doc["results"]:
            if r.get("growth_profile")!="C" or r.get("goal_kind")!="dual" or not r.get("runs"):continue
            rows.setdefault(r["level"],[]).append((p,r))
    return rows

def is_win(r):
    return r.get("outcome")=="victory" and len(r.get("special_goal",{}).get("dual_hp",[]))==2 and min(r["special_goal"]["dual_hp"])>0

def actual_special_win(gid,c,e):
    for p in CHECK.glob(f"m67-specialized-{gid}-*/m67*.json"):
        if not ("counterstrategy" in p.name or "authored_order" in p.name):continue
        try:
            d=qa.read(p)
            if d.get("candidate_id")!=c["candidate_id"] or d.get("effective_id")!=e["effective_id"] or d.get("growth_profile")!="C" or not d.get("technical_pass") or not d.get("complete"):continue
            build=qa.read(p.parent/"model-build.json")
            if build.get("start")!=build.get("finish"):continue
            if any(is_win(r) for r in d.get("runs",[])) and not qa.engine_errors(p.with_suffix(".engine.log").read_text("utf8"))[0]:
                return str(p.relative_to(qa.ROOT))
        except (OSError,KeyError,ValueError):pass
    return None

def ordinary_failure(gid,entries,c,e):
    matching=[(p,r) for p,r in entries if r.get("candidate_id")==c["candidate_id"] and r.get("effective_id")==e["effective_id"]]
    if any(any(is_win(x) for x in r["runs"]) for _,r in matching):return None
    candidates=[(p,r) for p,r in matching if r.get("technical_pass") and len(r["runs"])>=3 and all(x.get("outcome")=="defeat" for x in r["runs"])]
    if not candidates:return None
    return candidates[-1]

def pos(cell):return (float(cell%15)*56,float(cell//15)*56)
def dist(a,b):return math.hypot(a[0]-b[0],a[1]-b[1])
def sample_path(expanded):
    points=[(float(x)*56,float(y)*56) for x,y in expanded]
    lens=[dist(a,b) for a,b in zip(points,points[1:])]
    total=sum(lens);span=0.;samples=[]
    for a,b,length in zip(points,points[1:],lens):
        n=max(1,math.ceil(length/14.0))
        for i in range(n):
            t=i/n
            samples.append(((a[0]+(b[0]-a[0])*t,a[1]+(b[1]-a[1])*t),(span+length*t)/max(1.,total)))
        span+=length
    samples.append((points[-1],1.0))
    return samples,total

class Draft:
    def __init__(self,c,e,opening):
        self.c=c;self.e=e;self.stats=opening["stats"]
        self.high=int(c["goal"].get("high_cell",-1))
        seals=set(c["goal"].get("seals",[]))
        treasures={int(x) for group in c["goal"].get("box_footprints",{}).values() for x in group}
        self.free=sorted(set(map(int,e["native"]["free_cells"]))-seals-treasures)
        self.paths,self.lengths=zip(*(sample_path(p) for p in c["route"]["expanded"]))
        assert len(self.paths)==2 and len(c["goal"]["special"]["home_cells"])==2
        self.actors=e["native"]["actors"]
        self.contacts={}
        for lane,points in enumerate(self.paths):
            for foot in self.free:
                self.contacts[(lane,foot)]=[(i,p,dist(pos(foot),point)) for i,(point,p) in enumerate(points)]
        self.first=[0,0]
        for r in c["wave"]["waves"][0]["spawns"]:
            lane=int(r["lane"])
            if lane in (0,1):self.first[lane]+=1
        self.opening=[];self.used=set();self.sectors={0:[],1:[]}

    def cost(self,actor):return int(self.stats[actor]["cost"])
    def legal_actor(self,actor):
        return actor in self.stats and bool(self.actors.get(actor,{}).get("unlocked"))
    def radius(self,actor,foot):
        # Actual measured C normal radius; signed neutral high-ground delta
        # is added for offline positioning, never used as actual damage proof.
        base=float(self.stats[actor]["radius"]);n=self.actors[actor]
        return base+(max(0.,float(n["high_radius"])-float(n["radius"])) if foot==self.high else 0.)
    def can_foot(self,foot):return foot in self.free and foot not in self.used
    def choose_mouth(self,lane,target,flavor):
        choices=[]
        band_available=any(abs(p-target)<.30 and d<=self.radius("bigmouth",foot)*.87
                           for foot in self.free if self.can_foot(foot)
                           for _,p,d in self.contacts[(lane,foot)])
        for foot in self.free:
            if not self.can_foot(foot):continue
            rad=self.radius("bigmouth",foot);hits=self.contacts[(lane,foot)]
            near=[(i,p,d) for i,p,d in hits if d<=rad*.87]
            if not near:continue
            center=min(near,key=lambda x:(abs(x[1]-target),x[2]))
            if abs(center[1]-target)>.30 and band_available:continue
            score=0.
            for _,p,d in near:
                weight=max(0.,1.-abs(p-target)/.24)*(1.-.42*d/max(1.,rad))
                if not weight:continue
                point=self.paths[lane][_][0]
                coverage=sum(dist(pos(old),point)<=self.radius("bigmouth",old)*.87 for old in self.sectors[lane])
                score+=weight/(1.+.72*coverage)
            off=len([d for _,p,d in self.contacts[(1-lane,foot)] if d<=rad*.77])
            own=max(1,len(near))
            space=min((dist(pos(foot),pos(old)) for old in self.used),default=200.)
            score+=2.5*(1.-abs(center[1]-target))+.28*min(space,160.)/56.-.4*min(1.,off/own)
            # Tail-biased wall differs in path progress, not in resource grants.
            if flavor==1:score+=.65*max(0.,center[1]-.55)
            choices.append((score,space,-foot,foot,center[1],center[2]))
        if not choices:return None
        w=max(choices)
        return (w[3],w[4],w[5])

    def add(self,actor,foot,lane=None,target=None):
        assert self.can_foot(foot)
        self.used.add(foot)
        self.opening.append({"actor":actor,"cell":foot,"required":True})
        if actor=="bigmouth" and lane is not None:self.sectors[lane].append(foot)
        return {"actor":actor,"cell":foot,"lane":lane,"route_fraction":round(target,3) if target is not None else None}
    def mouth(self,lane,target,flavor=0):
        found=self.choose_mouth(lane,target,flavor)
        if found is None:return None
        foot,p,d=found;result=self.add("bigmouth",foot,lane,p);result["edge_dist_px"]=round(d,1);return result
    def choose_ranged(self,actor,lane,target=.67,used=None):
        blocked=self.used if used is None else used
        scored=[]
        for foot in self.free:
            if foot in blocked:continue
            rad=self.radius(actor,foot)
            score=0.
            for _,p,d in self.contacts[(lane,foot)]:
                if d>rad:continue
                score+=(.55+1.0*p+max(0.,1.-abs(p-target)*2.0))*(1.-.3*d/max(1.,rad))
            far=sum(max(0.,1.-d/rad) for _,p,d in self.contacts[(1-lane,foot)] if d<=rad)
            score+=.20*far
            if foot==self.high:score+=1.1
            scored.append((score,-foot,foot))
        if not scored:return None
        win=max(scored);return win[2] if win[0]>0 else None

    def healers(self,coverage_order,flavor=0):
        candidates=[];used=set(self.used);covered=set()
        if not self.legal_actor("healer"):return []
        # First healer maximizes coverage of actual planned defenders; the
        # second prioritizes previously uncovered sectors. AI later chooses
        # its *actual* wounded targets, not manufactured low HP.
        for index in range(2):
            choices=[]
            for foot in self.free:
                if foot in used:continue
                rad=self.radius("healer",foot);score=0.;covered_now=set();sectors=set()
                for row in coverage_order:
                    unit=int(row["cell"])
                    if dist(pos(foot),pos(unit))>rad:continue
                    covered_now.add(unit)
                    if row.get("lane") is not None:sectors.add(row["lane"])
                    weight=1.65 if row["actor"]!="bigmouth" else 1.+.35*(row.get("route_fraction",.5) or .5)
                    score+=weight*(.32 if unit in covered else 1.)
                if flavor==1 and index==0:score+=1.0*(0 in sectors)
                if flavor==1 and index==1:score+=1.0*(1 in sectors)
                if len(sectors)==2:score+=.65
                if candidates:score+=.1*min(dist(pos(foot),pos(candidates[0][0])),140.)/56.
                if covered_now:choices.append((score,-foot,foot,covered_now))
            if not choices:break
            best=max(choices,key=lambda x:x[:3])
            candidates.append((best[2],sorted(best[3])))
            used.add(best[2]);covered.update(best[3])
        return candidates

def act(actor,cell,**kwargs):return {"actor":actor,"cell":int(cell),**kwargs}
def build_plan(c,e,actual,first_food):
    stats=actual["stats"];plans=[];details=[]
    if not all(a in stats for a in ("bigmouth","healer")):raise ValueError("mouth/healer not actually available")
    mcost=int(stats["bigmouth"]["cost"])
    for flavor in (0,1):
        draft=Draft(c,e,actual)
        count=first_food//mcost
        if count<4:continue
        # Split all affordable mouths; do not cap the real game. Here the
        # strategy deliberately invests in distributed screening.
        per=[count//2,count//2]
        if count%2:
            weak=0 if (draft.first[0]/draft.lengths[0])>(draft.first[1]/draft.lengths[1]) else 1
            per[weak]+=1
        sequence=[]
        for i in range(max(per)):
            order=(0,1) if flavor==0 else (1,0)
            for lane in order:
                if i>=per[lane]:continue
                fractions=[.18+.70*j/max(1,per[lane]-1) for j in range(per[lane])] if flavor==0 else [.10+.83*j/max(1,per[lane]-1) for j in range(per[lane])]
                entry=draft.mouth(lane,fractions[i],flavor)
                if entry:sequence.append(entry)
        if len(sequence)<4 or any(not draft.sectors[lane] for lane in (0,1)):continue
        if flavor and plans and set((x["actor"],x["cell"]) for x in draft.opening)==set((x["actor"],x["cell"]) for x in plans[0]["waves"]["1"]):continue
        finish_variant(draft,sequence,first_food,flavor,plans,details,["distributed_wall_then_cross_heal","lane_tail_wall_then_sector_heal"][flavor])
    # Distinct real two-firepower option with two tail blockers; paid healing
    # is deferred to the next genuine harvest. On low budget use two cheap
    # legal ranged actors instead of assuming late unlocks.
    draft=Draft(c,e,actual)
    ranged=[a for a in ("mushroom","longneck","deepseek","claude") if draft.legal_actor(a)]
    combos=[]
    for a in ranged:
        for b in ranged:
            cost=draft.cost(a)+draft.cost(b)+2*mcost
            if cost<=first_food:
                preference=(1. if a=="mushroom" else .65 if a=="longneck" else .4)+(1. if b=="mushroom" else .65 if b=="longneck" else .4)
                combos.append((preference,cost,a,b))
    if combos:
        _,_,a,b=max(combos)
        pair=[a,b]
        # Give the splash role to the shorter/higher-density lane when possible.
        weak=0 if draft.first[0]/draft.lengths[0]>draft.first[1]/draft.lengths[1] else 1
        if pair[weak]!="mushroom" and "mushroom" in pair:pair.reverse()
        sequence=[]
        for lane in (0,1):
            foot=draft.choose_ranged(pair[lane],lane,.63)
            if foot is None:break
            sequence.append(draft.add(pair[lane],foot,lane,.63))
        if len(sequence)==2:
            for lane in (0,1):
                entry=draft.mouth(lane,.79,1)
                if entry:sequence.append(entry)
            if len(sequence)==4 and sum(draft.cost(r["actor"]) for r in draft.opening)<=first_food:
                finish_variant(draft,sequence,first_food,2,plans,details,"split_firepower_then_heal")
    if len(plans)<2:raise ValueError("insufficient distinct legal geometry")
    return plans[:3],details[:3]

def finish_variant(draft,sequence,budget,flavor,plans,details,name):
    doctors=draft.healers(sequence,flavor%2)
    w2=[act("healer",foot) for foot,covered in doctors]
    # Replace actual dead guards at their paid original feet. The fixed
    # runner skips living feet, so no forced relocation or additional cap.
    tailfirst=sorted([r for r in sequence if r["actor"]=="bigmouth"],key=lambda r:(-(r["route_fraction"] or 0.),r["lane"],r["cell"]))
    w2 += [act("bigmouth",r["cell"],dead_any=[r["cell"]]) for r in tailfirst]
    blocked=set(draft.used)|{p for p,c in doctors}
    guns=[]
    gor=[a for a in ("mushroom","longneck","deepseek","claude") if draft.legal_actor(a)]
    if gor:
        for lane in (0,1):
            actor=gor[0] if flavor!=1 else next((a for a in ("longneck","mushroom","deepseek","claude") if a in gor),gor[0])
            foot=draft.choose_ranged(actor,lane,.70,blocked)
            if foot is not None:
                blocked.add(foot);guns.append(act(actor,foot,from_wave=3,min_food=draft.cost(actor)))
    later=[act("healer",foot,from_wave=3,dead_any=[foot]) for foot,covers in doctors]
    # Affordable offense before filling every former wall foot. If a wave
    # removes front units, the next actions perform genuine paid replacements.
    later+=guns+[act(r["actor"],r["cell"],from_wave=3,dead_any=[r["cell"]]) for r in sequence]
    v={"name":name,"tools":["store_bolt","radish_aid"],"fallback":["protected_anchor","lane_clusters","evolution_bank"][flavor],
       "reserve_from_wave":3,"reserve_health":5,"waves":{"1":draft.opening,"2":w2},"later":later,
       "adaptive_fallback":True}
    cost=sum(draft.cost(r["actor"]) for r in draft.opening)
    assert cost<=budget and len({x["cell"] for x in draft.opening})==len(draft.opening)
    plans.append(v);details.append({"variant":name,"opening_grain":cost,"left":budget-cost,"opening_positions":sequence,"healer_coverage":[{"cell":f,"actual_planned_feet_in_measured_radius":c} for f,c in doctors],"later_offense":guns})

def main():
    cli=argparse.ArgumentParser();cli.add_argument("--ids",nargs="*");cli.add_argument("--emit",action="store_true");a=cli.parse_args()
    groups=rows_for_c()
    target=sorted(groups if not a.ids else set(g.upper() for g in a.ids))
    result=[];skipped=[]
    for gid in target:
        if gid in EXCLUDE:skipped.append([gid,"already observed successful strategy"]);continue
        c,e=qa.load(gid,"C")
        if c["goal"]["kind"]!="dual":skipped.append([gid,"not dual"]);continue
        f=ordinary_failure(gid,groups.get(gid,[]),c,e)
        if not f:skipped.append([gid,"no signed current ordinary 3-defeat case or previously won"]);continue
        victory=actual_special_win(gid,c,e)
        if victory:skipped.append([gid,"already specialized real win",victory]);continue
        src,row=f
        opening=row["opening"];harvests=[int(x["waves"][0]["ledger"]["harvest"]) for x in row["runs"] if x.get("waves")]
        if not harvests:skipped.append([gid,"no witness of natural first harvest"]);continue
        first=int(opening["food"])+min(harvests)
        variants,basis=build_plan(c,e,opening,first)
        existing=sorted(PLAN_DIR.glob(f"{gid}-v*.json"))
        already=[p for p in existing if qa.read(p).get("planning_basis",{}).get("generator")==GEN and qa.read(p).get("effective_id")==e["effective_id"]]
        if already:skipped.append([gid,"same signed generated draft already exists",already[-1].name]);continue
        ver=1+max([int(re.search(r"-v(\d+)\.json$",p.name).group(1)) for p in existing],default=0)
        dest=PLAN_DIR/f"{gid}-v{ver}.json"
        plan={"schema":"m67.tactical-plan/1","level":gid,"candidate_id":c["candidate_id"],"effective_id":e["effective_id"],
              "source":"Previously three genuine routine C defeats; offline hypothesis based on actual opening and frozen route. No battle result implied.",
              "planning_basis":{"generator":GEN,"prior_receipt":str(src.relative_to(qa.ROOT)),"growth":"C","opening_food":int(opening["food"]),"first_real_harvest":min(harvests),"available_grain":first,"variants":basis},"variants":variants}
        fixed.validate(plan,gid,c,e)
        raw=(json.dumps(plan,ensure_ascii=False,indent=2)+"\n").encode("utf8")
        sha=hashlib.sha256(raw).hexdigest()
        if a.emit:
            PLAN_DIR.mkdir(parents=True,exist_ok=True)
            with dest.open("xb") as out:out.write(raw)
        result.append({"level":gid,"version":ver,"path":str(dest.relative_to(qa.ROOT)),"sha256":sha,"available_grain":first,"variants":[(v["variant"],v["opening_grain"]) for v in basis],"written":a.emit})
    report={"generator":GEN,"generated":result,"skipped":skipped}
    if a.emit:
        out=CHECK/("m67-dual-tactical-plans-"+str(time.time_ns()));out.mkdir()
        qa.write(out/"plan-index.json",report);print("INDEX",out/"plan-index.json")
    print(json.dumps(report,ensure_ascii=False,indent=1))
if __name__=="__main__":main()
