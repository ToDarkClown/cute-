"""Entrance capacity checker for isolated M4/M5. No engine writes, fake wins or unit scaling."""
from collections import Counter, defaultdict
from functools import lru_cache
from itertools import combinations
from math import ceil, floor, hypot
from statistics import median
import copy
import hashlib
import json

WINDOW=84.
TILE=56.
WINDUP={"shell_thrower":(196,24),"chestnut_slinger":(156,20)}
RANGED={"longneck","mushroom","deepseek","claude"}
SUPPORT={"healer","bell"}


def cell(v):
    return v if isinstance(v,int) else int(v[0])+15*int(v[1])


def xy(v):
    return (v%15,v//15) if isinstance(v,int) else (int(v[0]),int(v[1]))


def paths(route):
    return tuple(tuple(xy(q) for q in lane) for lane in route["expanded"])


def shape(lane):
    return tuple((b[0]-a[0],b[1]-a[1]) for a,b in zip(lane[:2],lane[1:3]))


def percentile(values,f):
    if not values:return None
    s=sorted(values);return round(s[floor((len(s)-1)*f)],2)


@lru_cache(maxsize=2048)
def points(shape_,v):
    if v<=0:raise ValueError("Invalid actual speed")
    (dx,dy)=shape_[0];(ex,ey)=shape_[1] if len(shape_)>1 else (dx,dy)
    return tuple((dx*min(t*v,TILE)+ex*max(0,t*v-TILE),dy*min(t*v,TILE)+ey*max(0,t*v-TILE)) for t in range(floor(WINDOW/v+1e-8)+1))


@lru_cache(maxsize=150000)
def near(front,back,gap):
    # m32_timing_recorder: after movement (first elapsed tick=1), four
    # consecutive close frames, attributed to a pair of persistent actors.
    pa=points(front[0],front[1]);pb=points(back[0],back[1])
    n=min(len(pa)-gap,len(pb));limit=.6*min(24,max(16,.275*(front[2]+back[2])))
    best=float('inf');run=0;serious=0
    for t in range(1,n):
        ax,ay=pa[t+gap];bx,by=pb[t]
        ds=(ax-bx)**2+(ay-by)**2;best=min(best,ds)
        if ds+1e-8<limit*limit:
            run+=1
            if run>=4:serious+=4 if run==4 else 1
        else:run=0
    return serious,None if best==float('inf') else round(best**.5,3)


def locked(r):
    return bool(r.get("boss") or r.get("elite") or r.get("cart_hunter") or r["enemy"] in WINDUP or any(k in r for k in ("throw_damage","ambush_progress","counterraid_group","sluice_state","gate_phase")))


def digest(d):
    return hashlib.sha256(json.dumps(d,sort_keys=True,separators=(',',':')).encode()).hexdigest()


def idx_data(ref,lane,row,ss):
    d=ref["enemies"][row["enemy"]]
    return (ss[lane],float(d["speed"])*float(ref["step"]),float(d["width"]))


def common_merge(pp):
    if len(pp)<2:return [len(pp[0])-1]
    # First cell of common continuous suffix, not an earlier crossover which diverges.
    n=0
    for pt in zip(*(reversed(p) for p in pp)):
        if len(set(pt))!=1:break
        n+=1
    return [len(p)-max(n,1) for p in pp]


def schedule_wave(ref,pp,src,preserve_lanes=False):
    rows=src["spawns"];n=len(rows);nt=len(pp);ss=list(map(shape,pp))
    gate=[cell(p[0]) for p in pp];ports=sorted(set(gate))
    raw=[int(r["at_tick"]) for r in rows];first=min(raw);tail=max(raw)
    original=[int(r["lane"])%nt for r in rows]
    base_fixed={i for i,r in enumerate(rows) if locked(r)}
    others=[i for i in range(n) if i not in base_fixed]
    bypass={i for i,r in enumerate(rows) if "ambush_progress" in r}
    signatures=[[idx_data(ref,j,r,ss) for j in range(nt)] for r in rows]
    # Effective window edges are pinned even when occupied by ordinary actors.
    allpin=sorted(base_fixed|{raw.index(first),len(raw)-1-raw[::-1].index(tail)})
    fixed_times={i:raw[i] for i in allpin}
    speed=[s[0][1] for s in signatures]
    idents=list(range(n))
    plans=[sorted(idents,key=f) for f in [lambda i:raw[i],lambda i:-speed[i],lambda i:speed[i],lambda i:(raw[i]//32,-speed[i]),lambda i:(raw[i]//16,-speed[i]),lambda i:(-raw[i]//24,speed[i]),lambda i:-raw[i]]]
    attempts=0;witness=None;result=None
    def trial(plan,variant):
        nonlocal attempts,witness
        attempts+=1; bins={g:[] for g in ports};at={}
        def legal(i,j,t):
            if i in bypass:return True
            si=signatures[i][j]
            for tj,k,kj in bins[gate[j]]:
                if t==tj:return False
                lead,trail=(signatures[k][kj],si) if tj<t else (si,signatures[k][kj])
                if near(lead,trail,abs(t-tj))[0]:return False
            return True
        def insert(i,j,t):
            at[i]=(j,t)
            if i not in bypass:bins[gate[j]].append((t,i,j))
        for i in sorted(allpin,key=lambda i:(i not in base_fixed,raw[i],i)):
            # Fixed scripted lane stays mapped to source lane index. Range-warning
            # times stay pinned, while direction may be assigned to a live gate.
            ls=[original[i]] if preserve_lanes or rows[i].get("counterraid_group") or (i in base_fixed and rows[i]["enemy"] not in WINDUP) else sorted(range(nt),key=lambda j:(len(bins[gate[j]]),(j-original[i]-variant)%nt))
            for j in ls:
                if legal(i,j,raw[i]):insert(i,j,raw[i]);break
            else:
                witness={"event":i,"enemy":rows[i]["enemy"],"tick":raw[i],"why":"fixed anchor conflict"};return
        free=[i for i in plan if i not in at]
        for k,i in enumerate(free):
            target=raw[i]
            if variant==1:target=round(first+(tail-first)*(k+1)/(len(free)+1))
            if variant==2:target=round(first+(tail-first)*(len(free)-k)/(len(free)+1))
            ls=[original[i]] if preserve_lanes else sorted(range(nt),key=lambda j:(len(bins[gate[j]]),(j-original[i]-variant)%nt))
            # Try all ticks/entrances at symmetric distance from preferred time.
            for diff in range(max(tail-target,target-first)+1):
                found=False
                for t in ((target,) if not diff else (target-diff,target+diff)):
                    if t<first or t>tail:continue
                    for j in ls:
                        if legal(i,j,t):
                            insert(i,j,t);found=True;break
                    if found:break
                if found:break
            else:
                witness={"event":i,"enemy":rows[i]["enemy"],"why":"no insertion in attempted ordering","window":[first,tail],"placed":len(at)}
                return
        return at
    for variant in range(3):
        for plan in plans:
            result=trial(plan,variant)
            if result is not None:break
        if result is not None:break
    ok=result is not None
    if not ok:
        # Never offer a rejected wave to gameplay; original slots are just a diagnostic witness.
        result={i:(original[i],raw[i]) for i in idents}
    order=sorted(idents,key=lambda i:(result[i][1],i))
    out=[dict(rows[i],lane=result[i][0],at_tick=result[i][1]) for i in order]
    buckets=defaultdict(list)
    for i in idents:
        if i not in bypass:buckets[gate[result[i][0]]].append(i)
    pp_merge=common_merge(pp);arrivals=defaultdict(list);mergeat=defaultdict(list)
    for i in idents:
        if i in bypass:continue
        j,t=result[i];v=speed[i]
        arrivals[j].append(t+(len(pp[j])-1)*TILE/v)
        mergeat[j].append(t+pp_merge[j]*TILE/v)
    gaps=[];dist=[];count=severe=same=0;bad=[];loads=[]
    for g in ports:
        ordered=sorted(buckets[g],key=lambda i:result[i][1])
        for a,b in zip(ordered,ordered[1:]):
            ja,ta=result[a];jb,tb=result[b]
            lead,back=signatures[a][ja],signatures[b][jb]
            min_safe=next(gap for gap in range(1,ceil(WINDOW/lead[1])+2) if not near(lead,back,gap)[0])
            gaps.append({"cell":g,"from":ta,"to":tb,"gap":tb-ta,"minimum_safe_this_order":min_safe,"margin_ticks":tb-ta-min_safe,"faster_follower":back[1]>lead[1],"stride_px":[lead[1],back[1]],"visual_feet_width_px":[lead[2],back[2]],"actors":[rows[a]["enemy"],rows[b]["enemy"]]})
        for a,b in combinations(ordered,2):
            ja,ta=result[a];jb,tb=result[b]
            frames,d=near(signatures[a][ja],signatures[b][jb],tb-ta)
            same+=ta==tb
            if d is not None:dist.append(d)
            if frames:
                count+=1;severe+=frames
                if len(bad)<5:bad.append({"cell":g,"ids":[a,b],"ticks":[ta,tb],"near_px":d,"frames":frames})
        ts=[result[i][1] for i in ordered]
        loads.append({"cell":g,"counts":len(ts),"start_tick":min(ts,default=None),"tail_tick":max(ts,default=None),"enemies":dict(Counter(rows[i]["enemy"] for i in ordered))})
    # Admissible, order-independent packing lower bound: minimum for any two
    # exported actors/lanes even allowing arbitrary type repetition. Only label
    # impossible if this relaxation already cannot fit.
    proof=None
    if not ok and len(ports)==1:
        shapeset=set(s for row in signatures for s in row)
        mind=min(next((g for g in range(1,max(2,ceil(WINDOW/min(a[1],b[1]))+1)) if near(a,b,g)[0]==0),1) for a in shapeset for b in shapeset)
        minimum=max(0,n-len(bypass)-1)*mind
        if minimum>tail-first:proof={"minimum_gap":mind,"required_window_lower_bound":minimum,"available":tail-first}
    cap={"accepted":ok and same==0 and count==0,"scope":"20 Hz; all-pair nominal movement, first 84px; not a real battle","ports":loads,"start_tick":first,"tail_tick":tail,"same_tick_pairs":same,"severe_pairs":count,"severe_ticks":severe,"tightest":sorted(gaps,key=lambda v:(v["margin_ticks"],v["gap"]))[:3],"nearest_px":{"min":min(dist,default=None),"p10":percentile(dist,.1)},"merge_cell":cell(pp[0][pp_merge[0]]),"merge_eta":[percentile(mergeat[i],.5) for i in range(nt)],"merge_eta_range":[[percentile(mergeat[i],0),percentile(mergeat[i],1)] for i in range(nt)],"home_eta":[[percentile(arrivals[i],0),percentile(arrivals[i],.5),percentile(arrivals[i],1)] for i in range(nt)],"fixed_warning_ticks":[{"source_index":i,"actor":rows[i]["enemy"],"tick":raw[i],"lane":result[i][0]} for i in sorted(base_fixed)],"attempts":attempts,"witness":None if ok else witness,"overlap_witnesses":bad,"lower_bound_proof":proof}
    return {"wave":int(src["wave"]),"spawns":out,"source_order":order,"effective_tail_tick":tail,"capacity":cap}


_WAVES={}
def compile_waves(brief,route,base):
    pp=paths(route)
    preserve_lanes=brief.get("goal_kind")=="dual"
    k=(digest(base),pp,preserve_lanes)
    if k not in _WAVES:
        if len(_WAVES)>192:_WAVES.clear()
        ws=[schedule_wave(base,pp,s,preserve_lanes=preserve_lanes) for s in base["waves"]]
        _WAVES[k]={"source":base["source"],"sample":base["sample"],"source_digest":k[0],"waves":ws,"accepted":all(w["capacity"]["accepted"] for w in ws),"roster_scaled":False}
    return copy.deepcopy(_WAVES[k])
