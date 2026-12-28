"""M11 replayable ranged encounter overlay. --write creates ONLY M11 derivatives; default verifies."""
from __future__ import annotations
import argparse,csv,io,json,math
from collections import Counter
from copy import deepcopy
from hashlib import sha256
from pathlib import Path
from random import Random
from m45_contract import canonical,digest,ROOT
from m45_wave_capacity import near,shape,paths,cell,idx_data
from m45_effective import _fixed_entrance_capacity
from m67_reference import original, reference_for
from m67_waves import shell_loadouts,FIRST

M9=ROOT/"game/tests/m9_waves"
BASE=ROOT/"game/tests/m67_frozen"
OUT=ROOT/"game/tests/m11_waves"
DOC=ROOT/"design/garden-guard/m11"
REV="m11.ranged/1.0"
REMOTE=("shell_thrower","chestnut_slinger")
ORDINARY=("slime","armadillo")
BANDS=((6,10,.40,.55,1,2),(11,30,.55,.65,1,3),(31,99,.65,.80,2,3),(100,199,.80,.90,2,4),(200,300,.90,1.,2,5))
def sha(data):return sha256(data).hexdigest()
def bytes_(v):return canonical(v)+b"\n"
def check(ok,detail):
    if not ok:raise ValueError(detail)
def nat(r):return r.get("enemy") in REMOTE and not r.get("boss")
def removable(r):return r.get("enemy") in ORDINARY and set(r)=={"lane","at_tick","enemy"}
def band(n):return next(b for b in BANDS if b[0]<=n<=b[1])
def unchanged_source(gid):
    b=(M9/(gid+".json")).read_bytes()
    o=json.loads(b); f=(BASE/(gid+".json")).read_bytes(); d=json.loads(f)
    check(o["id"]==gid and o["source_sha256"]==sha(f),(gid,"M9/M67 identity"))
    return o,d,sha(b)
def rowset(w):return [w["spawns"],*w.get("branches",{}).values()]
def min_remote(w):return min(sum(map(nat,q)) for q in rowset(w))
def worst_ordinary(w):return sum(nat(r) and not r.get("counterraid_group") and "ambush_progress" not in r for r in w["spawns"])
def shape_setup(d):
    pp=paths(d["route"]); return pp,[shape(x) for x in pp],reference_for(d["id"],goal=d["goal"]["kind"])
def add_to(w,wt,gi,n,ctx,limit):
    """Pinned physical mouths/ticks, exclude every non-basic and tagged donor.
    Try all safe donors; never alter historical actor parameters to pass capacity."""
    pp,ss,ref=ctx; rows=w["spawns"]; wi=w["wave"]; rng=Random(17011+n*9727+wi*193)
    order=list(range(len(rows))); rng.shuffle(order)
    edited=[];mouths=[cell(p[0]) for p in pp]; load=shell_loadouts(original(n)["waves"],wi)
    counts=Counter(r["enemy"] for r in rows)
    while min_remote(w)<limit or (min_remote(w)>0 and not worst_ordinary(w)):
        # Branches are mirrors of surviving rows, not independent cohorts.
        live=[r for r in rows if nat(r)]
        options=[]; sigs=[idx_data(ref,r["lane"],r,ss) for r in rows]
        for i in order:
            r=rows[i];src=r["enemy"];lane=r["lane"];t=r["at_tick"]
            if not removable(r) or counts[src]<2:continue  # keep every original enemy type in this wave
            types=REMOTE if n>=FIRST[REMOTE[1]] else REMOTE[:1]
            for en in types:
                nr=dict(r,enemy=en)
                if en==REMOTE[0]:nr.update(load[(n+wi+i)%len(load)])
                sig=idx_data(ref,lane,nr,ss); mouth=mouths[lane]
                conflict=False
                for j,b in enumerate(rows):
                    if j==i or "ambush_progress" in b or mouths[b["lane"]]!=mouth:continue
                    v=b["at_tick"]-t
                    if v==0 or (abs(v)<65 and (near(sig,sigs[j],v)[0] if v>0 else near(sigs[j],sig,-v)[0])):
                        conflict=True;break
                if conflict:continue
                same=[x for x in live if mouths[x["lane"]]==mouth]
                gap=min((abs(x["at_tick"]-t) for x in same),default=1000)
                if gap<16:continue
                if sum(x["at_tick"]==t for x in live)>=3:continue
                # Cohort role varies per wave: lead, middle or trailing support; prioritize spacing
                # when several shooters share a mouth and avoid spending all special slots on the opening beat.
                phase=(.28,.42,.57,.72)[(n+wi+len(live))%4]
                dis=abs(t-phase*max(1,w["effective_tail_tick"]))
                prefer=types[(n//3+wi+len(live))%len(types)]
                score=(int(gap>=30),int(en==prefer),min(60,gap)-len(same)*5-dis*.22+int(src=="slime")*4)
                options.append((score,i,nr))
        if not options:break
        _,i,nr=max(options,key=lambda z:z[0]); before=rows[i]
        counts[before["enemy"]]-=1;counts[nr["enemy"]]+=1
        edited.append({"wave":wi,"row":i,"ordinal":w["source_order"][i],"before":before,"after":nr})
        rows[i]=nr; rebuild_branches(w)
    return edited
def rebuild_branches(w):
    for tag in w.get("branches",{}):w["branches"][tag]=[r for r in w["spawns"] if r.get("counterraid_group")!=tag]
def capacity(w,ctx):
    pp,_,ref=ctx
    w["capacity"]=_fixed_entrance_capacity(w,pp,ref)
    check(w["capacity"]["accepted"],(w["wave"],"nominal entrance failed",w["capacity"]["witness"]))
    for tag,bb in w.get("branches",{}).items():
        br=dict(w,spawns=bb,source_order=[i for i,r in zip(w["source_order"],w["spawns"]) if r.get("counterraid_group")!=tag]); c=_fixed_entrance_capacity(br,pp,ref)
        check(c["accepted"] and len(bb)>=15,(w["wave"],tag,"branch invalid"))
        w["branch_receipts"][tag]={"direct":len(bb),"ports":{str(m["cell"]):m["counts"] for m in c["ports"]},"same_mouth_tick_pairs":c["same_tick_pairs"],"unforced_serious_frames":c["severe_ticks"]}
def post_validate(gid,old,ws):
    n=int(gid[1:]);check(len(old)==len(ws),(gid,"wave count"))
    for a,b in zip(old,ws):
        check(len(a["spawns"])==len(b["spawns"]) and set(r["enemy"] for r in a["spawns"])<=set(r["enemy"] for r in b["spawns"]),(gid,"lost units/type"))
        check(a["source_order"]==b["source_order"],(gid,"source ordinals"))
        for x,y in zip(a["spawns"],b["spawns"]):
            check(x==y or (removable(x) and nat(y) and x["lane"]==y["lane"] and x["at_tick"]==y["at_tick"] and not set(y)-{"enemy","lane","at_tick","throw_damage","throw_armor"} and (y["enemy"]!=REMOTE[0] or 1<=y["throw_damage"]<=40)),(gid,b["wave"],x,y))
        check(all(len(q)>=15 for q in rowset(b)) if n>=4 else True,(gid,b["wave"],"floor"))
        for tag,rows in b.get("branches",{}).items():
            check(rows==[r for r in b["spawns"] if r.get("counterraid_group")!=tag] and len(rows)==len(a["branches"][tag]),(gid,tag))
    if n<=5:check(old==ws,(gid,"tutorial changed"))
    else:check(any(worst_ordinary(w) for w in ws[1:]),(gid,"no post-draft ordinary ranged threat"))
def make(gid):
    o,d,source_hash=unchanged_source(gid); old=o["wave"]["waves"];ws=deepcopy(old);ctx=shape_setup(d);n=int(gid[1:]);changes=[]
    if n>=6:
        a,b,lo,hi,mn,mx=band(n);rng=Random(n*1999+151);N=len(ws)
        # Segment aggregate target with deterministic per-map fractional rounding and difficulty variation.
        rate=(lo+hi)/2 + {"relief":-.035,"challenge":.025,"manual_challenge":.025,"boss":.01}.get(d["brief"]["difficulty"],0)
        real=rate*N; wanted=max(1,min(N,math.floor(real)+int(rng.random()<real%1)))
        chosen={i for i,w in enumerate(ws) if min_remote(w)>0}
        priority=[rng.random()*.28 + (.35 if o["rhythm"][i]["role"] in ("screen","embers") else 0)-(.22 if o["rhythm"][i]["role"]=="breath" else 0)-(.48 if i==0 and n<20 else 0) for i in range(N)]
        def pick(i):
            gap=min((abs(i-j) for j in chosen),default=N)
            return min(3,gap)*.27+priority[i]+(.5 if i and not any(j for j in chosen) else 0)
        failed=set()
        for i in sorted(chosen): 
            lim=mn+rng.randrange(mx-mn+1);changes+=add_to(ws[i],o["rhythm"][i],gid,n,ctx,lim)
        while len(chosen)<wanted or not any(i>0 and worst_ordinary(ws[i]) for i in chosen):
            possible=set(range(N))-chosen-failed
            if not possible:break
            i=max(sorted(possible),key=pick);lim=mn+rng.randrange(mx-mn+1)
            changes+=add_to(ws[i],o["rhythm"][i],gid,n,ctx,lim)
            if min_remote(ws[i]) and worst_ordinary(ws[i]):chosen.add(i)
            else:failed.add(i)
        for i in sorted({x["wave"]-1 for x in changes}):capacity(ws[i],ctx)
    post_validate(gid,old,ws)
    queue=[w["spawns"] for w in ws]
    wave=dict(o["wave"],waves=ws)
    if changes:wave.update(revision=REV,scope="M11 ranged substitution at original signed ordinary slots; authored timings/objectives/volume unchanged.")
    return {"wave":wave,"schema":"m11.wave-overlay/1","revision":REV,"id":gid,"source_sha256":source_hash,"source_queue_sha256":digest([w["spawns"] for w in old]),"queue_sha256":digest(queue),"edits":changes},o,d,ws
def apply_packet(c,p):
    gid=c["id"];check(p.get("m10",{}).get("id")==gid and gid==p["id"],(gid,"requires genuine M10 predecessor"))
    ib=(OUT/"index.json").read_bytes();index=json.loads(ib);rb=(OUT/(gid+".json")).read_bytes();data=json.loads(rb);ref=index["levels"][gid]
    check(index["revision"]==REV==data["revision"] and data["id"]==gid and data["schema"]=="m11.wave-overlay/1" and sha(rb)==ref["sha256"] and data["source_sha256"]==p["m10"]["wave_sha256"]==ref["source_sha256"],(gid,"M11 source identity"))
    ws=deepcopy(c["wave"]["waves"]);old=c["wave"]["waves"]; before=[w["spawns"] for w in old]
    check(before==p["native"]["wave_spawns"] and digest(before)==data["source_queue_sha256"],(gid,"M10 signed native queue mismatch"))
    seen=set()
    for e in data["edits"]:
        wi,i=e["wave"]-1,e["row"];w=ws[wi]; check((wi,i) not in seen and w["source_order"][i]==e["ordinal"] and w["spawns"][i]==e["before"],(gid,"edit ordinal mismatch"));seen.add((wi,i));w["spawns"][i]=e["after"]
    if seen:
        ctx=shape_setup(c)
        for wi in sorted({x[0] for x in seen}):rebuild_branches(ws[wi]);capacity(ws[wi],ctx)
    post_validate(gid,old,ws);q=[w["spawns"] for w in ws];check(digest(q)==data["queue_sha256"]==ref["queue_sha256"],(gid,"M11 resulting queue mismatch"))
    c["wave"]["waves"]=ws;p["wave"]["waves"]=ws;p["native"]["wave_spawns"]=q
    if seen:c["wave"].update(revision=REV,scope="M11 ranged substitution at original signed ordinary slots; authored timings/objectives/volume unchanged.")
    check(c["wave"]==data["wave"],(gid,"derived full wave disagrees with replay"))
    p["source_candidate_digest"]=p["trial_v5"]["source_digest"]=digest(c)
    return dict(revision=REV,source_wave_sha256=data["source_sha256"],wave_sha256=ref["sha256"],index_sha256=sha(ib),queue_sha256=data["queue_sha256"],waves=len(q),direct=sum(map(len,q)))


def counts(q):return [sum(r["enemy"]==e and nat(r) for r in q) for e in REMOTE]
def audit_row(gid,o,d,ws,overlay):
    old=o["wave"]["waves"]; pairs=lambda q:[sum(counts(w["spawns"])) for w in q]
    pp=paths(d["route"]); branches={t:sum(sum(counts(w.get("branches",{}).get(t,w["spawns"]))) for w in ws) for t in sorted({t for w in ws for t in w.get("branches",{})})}
    branch_arms={tag:[{"wave":a["wave"],"old_direct":len(a.get("branches",{}).get(tag,a["spawns"])),"new_direct":len(b.get("branches",{}).get(tag,b["spawns"])),"old_shell_chestnut":counts(a.get("branches",{}).get(tag,a["spawns"])),"new_shell_chestnut":counts(b.get("branches",{}).get(tag,b["spawns"]))} for a,b in zip(old,ws)] for tag in branches}
    before_schedule=[[w["wave"],r["at_tick"],r["enemy"],"ambush" if "ambush_progress" in r else cell(pp[r["lane"]][0]),r["lane"],("nest:"+r["counterraid_group"] if r.get("counterraid_group") else "ambush" if "ambush_progress" in r else "ordinary")] for w in old for r in w["spawns"] if nat(r)]
    signatures=[];ranged=[]
    for w in ws:
        seen=Counter()
        for r in w["spawns"]:
            if nat(r):
                pos="ambush" if "ambush_progress" in r else cell(pp[r["lane"]][0])
                src="nest:"+r["counterraid_group"] if r.get("counterraid_group") else "ambush" if "ambush_progress" in r else "ordinary"
                ranged.append([w["wave"],r["at_tick"],r["enemy"],pos,r["lane"],src])
                seen[src]+=1
        signatures.append(digest(w["spawns"]))
    plan=[min_remote(w) for w in ws];oldmin=[min_remote(w) for w in old]
    used=[i+1 for i,x in enumerate(plan) if x]
    return dict(gid=gid,kind=d["goal"]["kind"],original_waves=len(old),new_waves=len(ws),
        before_direct=[len(w["spawns"]) for w in old],after_direct=[len(w["spawns"]) for w in ws],
        after_min_direct=[min(map(len,rowset(w))) for w in ws],
        before_ranged=pairs(old),after_ranged=pairs(ws),shell_by_wave=[counts(w["spawns"])[0] for w in ws],chestnut_by_wave=[counts(w["spawns"])[1] for w in ws],
        before_branch_min=oldmin,after_branch_min=plan,minimum_per_map=sum(plan),
        all_legal_demolition_arms=branch_arms,before_shell_by_wave=[counts(w["spawns"])[0] for w in old],before_chestnut_by_wave=[counts(w["spawns"])[1] for w in old],before_ranged_schedule_wave_tick_actor_mouth_lane_source=before_schedule,branches=branches,coverage_full=sum(bool(v) for v in pairs(ws))/len(ws),coverage_worst=len(used)/len(ws),
        first_last_worst=[used[0],used[-1]] if used else [],ordinary_per_wave=[worst_ordinary(w) for w in ws],
        ranged_schedule_wave_tick_actor_mouth_lane_source=ranged,edits=len(overlay["edits"]),queue_sha256=overlay["queue_sha256"],
        wave_queue_sha256=signatures,actual_spawn="见独立运行时回执；本表仅签名队列",actual_cast="未由本表验证",longneck_opportunity="未由本表验证")
def totals(rows):
    vals=[]
    for start,end,lo,hi,mn,mx in BANDS:
        group=[r for r in rows if start<=int(r["gid"][1:])<=end];N=sum(r["new_waves"] for r in group)
        if not N:continue
        def flat(k):return [x for r in group for x in r[k]]
        worst=flat("after_branch_min");base=flat("before_branch_min");full=flat("after_ranged");counts_=Counter(worst)
        vals.append(dict(band=[start,end],maps=len(group),waves=N,old_covered=sum(bool(x) for x in base),
            full_covered=sum(bool(x) for x in full),min_covered=sum(bool(x) for x in worst),covered_ratio=round(sum(bool(x) for x in worst)/N,5),
            after_min_ranged=sum(worst),before_min_ranged=sum(base),outside_suggested_nonzero=sum(x for v,x in counts_.items() if v and not mn<=v<=mx),
            min_nonzero=min((x for x in worst if x),default=0),max_nonzero=max(worst),target=[lo,hi,mn,mx]))
    return vals
def emit(path,data,write):
    if write:
        path.parent.mkdir(parents=True,exist_ok=True)
        if not path.exists() or path.read_bytes()!=data:path.write_bytes(data)
    else:check(path.exists() and path.read_bytes()==data,("reproduction mismatch",str(path)))
def main():
    ap=argparse.ArgumentParser(description=__doc__);ap.add_argument("--write",action="store_true");ap.add_argument("--only",nargs="+");args=ap.parse_args()
    allg=[f"G{i:03d}" for i in range(1,301)];gids=args.only or allg;check(set(gids)<=set(allg),"invalid G IDs")
    idx={};rows=[];m9i=json.loads((M9/"index.json").read_bytes())
    for gid in gids:
        ov,o,d,ws=make(gid);raw=bytes_(ov);h=sha(raw);check(m9i["levels"][gid]["sha256"]==ov["source_sha256"],(gid,"M9 index"))
        emit(OUT/(gid+".json"),raw,args.write)
        idx[gid]={"source_sha256":ov["source_sha256"],"sha256":h,"queue_sha256":ov["queue_sha256"],"waves":len(ws),"direct":sum(len(w["spawns"]) for w in ws),"replacements":len(ov["edits"])}
        rows.append(audit_row(gid,o,d,ws,ov))
    bands=totals(rows)
    if args.only:
        print(json.dumps(idx));return
    for b in bands:
        ll,hh,*_=b["target"]
        check(ll<=b["covered_ratio"]<=hh and ll<=b["full_covered"]/b["waves"]<=hh,("segment coverage",b))
    info=dict(maps=len(rows),waves=sum(x["waves"] for x in idx.values()),direct=sum(x["direct"] for x in idx.values()),direct_worst=sum(sum(r["after_min_direct"]) for r in rows),
        replacements=sum(x["replacements"] for x in idx.values()),segments=bands,source_revision=m9i["revision"])
    emit(OUT/"index.json",bytes_(dict(schema="m11.wave-index/1",revision=REV,source_index_sha256=sha((M9/"index.json").read_bytes()),levels=idx,summary=info)),args.write)
    b=io.StringIO(newline="");wr=csv.DictWriter(b,fieldnames=list(rows[0]));wr.writeheader()
    for r in rows:wr.writerow({k:json.dumps(v,ensure_ascii=False,separators=(",",":")) if isinstance(v,(list,dict)) else v for k,v in r.items()})
    emit(DOC/"M11-300关远程怪潮逐关签名表.csv",b.getvalue().encode("utf-8-sig"),args.write)
    print(json.dumps(info,ensure_ascii=False))
if __name__=="__main__": main()

