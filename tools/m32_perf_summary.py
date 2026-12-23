"""Offline aggregation of M3 native wall clocks; only finished runs enter a median."""
import argparse,json,math,re,statistics as st
from pathlib import Path
from collections import defaultdict
ROOT=Path(__file__).resolve().parents[1]
def q(xs,k):
    return sorted(xs)[math.ceil((len(xs)-1)*k)] if xs else None
def stats(a):
    return {k:v for k,v in [("frames",len(a)),("p50",q(a,.50)),("p95",q(a,.95)),("p99",q(a,.99)),("max",max(a) if a else None),("gt50_pct",100*sum(x>50 for x in a)/len(a) if a else None)]}
def scan(paths):
    groups=defaultdict(list); runs=[]; audit=[]
    for fol in sorted(paths):
        if not (fol/"m3_play.json").exists():continue
        cell,roster,rep=re.search(r"m32-perf-([ABCD])(18|24|17|low)-r(\d+)",fol.name).groups()
        end=json.loads((fol/"m3_play.json").read_text("utf8"))
        if not end.get("complete") or end.get("failures") or not (fol/"native-frames.json").is_file():
            audit.append({"folder":fol.name,"failed":end.get("failures"),"complete":end.get("complete")});continue
        data=json.loads((fol/"late-pressure.json").read_text("utf8"))
        if data.get("measurement_version")!=2:continue
        raw=json.loads((fol/"native-frames.json").read_text("utf8")); full=[r[2] for r in raw]; advance=[r for r in raw if r[3]]
        t=data["model_tick"]
        # Compare the same spawn workload within a queue: fixed ticks plus visible enemies and current visual FX.
        match=[r for r in advance if 25<=r[0]<=155 and 3<=r[1]<=18]
        seg={k:q([r[4].get(k,0)/1000 for r in advance],.95) for k in set().union(*(r[4] for r in advance))}
        row=dict(folder=fol.name,cell=cell,roster=roster,rep=int(rep),registered=data["measured_roster"],all_live=stats(full),
                 advanced=stats([r[2] for r in advance]),match=stats([r[2] for r in match]),matched_enemy_p50=q([r[1] for r in match],.5),matched_fx_p50=q([r[10] for r in match],.5),model_p95=t["p95_us"]/1000,
                 segment_p95_ms=seg,ticks=data["combat"]["native_tick_range"],peak_enemies=data["combat"]["peak_enemies"],peak_fx=max(r[10] for r in raw),peak_projectiles=max(r[11] for r in raw),
                 drawcall_p50=q([r[5] for r in raw],.5),node_peak=max(r[7] for r in raw),static_peak=max(r[8] for r in raw),conditions=data["conditions"])
        groups[roster+cell].append(row);runs.append(row)
    summary={}
    for k,rows in groups.items():
        rs=list({r["rep"]:r for r in rows}.values()) # newer full re-runs supersede stale revision or failure
        summary[k]={"n":len(rs),"rep":sorted(r["rep"] for r in rs)}
        for name,fn in {"p50":lambda r:r["advanced"]["p50"],"p95":lambda r:r["advanced"]["p95"],"p99":lambda r:r["advanced"]["p99"],"longest":lambda r:r["all_live"]["max"],
                        "gt50_pct":lambda r:r["all_live"]["gt50_pct"],"model":lambda r:r["model_p95"],"matched_p95":lambda r:r["match"]["p95"]}.items():
            vals=[fn(r) for r in rs if fn(r)!=None]
            if vals:summary[k][name]={"med":round(st.median(vals),3),"worst":round(max(vals),3)}
    # Same native work as far as the sampler can observe: match each pair once per
    # key, within a repeat, rather than weighting the faster arm's extra frames.
    pairs={}
    for roster in ("low","17","18","24"):
        for left,right in (("A","B"),("C","D"),("A","D")):
            both=[]
            for rep in (1,2,3):
                sides=[]
                for cell in (left,right):
                    found=[r for r in runs if r["roster"]==roster and r["cell"]==cell and r["rep"]==rep]
                    if not found:break
                    src=json.loads((ROOT/"tmp/checks"/found[-1]["folder"]/"native-frames.json").read_text("utf8"))
                    keys=defaultdict(list)
                    for row in src:
                        if not row[3] or not 25<=row[0]<=155:continue
                        # Same timing: match exact ticks, enemies, projectiles, T10 FX.
                        # Cross-timing: 5-tick buckets, paired enemy and T10 FX count bins.
                        key=(row[0],row[1],row[11],row[10]) if (left,right)!=("A","D") else (row[0]//5,row[1]//2,row[11],row[10]//2)
                        keys[key].append(row[2])
                    sides.append(keys)
                if len(sides)<2:continue
                joined=sorted(set(sides[0])&set(sides[1]))
                if joined:
                    both.append(dict(rep=rep,common=len(joined),left=q([st.median(sides[0][k]) for k in joined],.95),right=q([st.median(sides[1][k]) for k in joined],.95)))
            if both:pairs[roster+left+right]=both
    return dict(groups=summary,runs=runs,excluded=audit,matched_pairs=pairs)
if __name__=="__main__":
    p=argparse.ArgumentParser(description=__doc__);p.add_argument("--save",type=Path);a=p.parse_args()
    out=scan((ROOT/"tmp/checks").glob("m32-perf-*-r*-*"))
    if a.save:a.save.write_text(json.dumps(out,ensure_ascii=False,indent=2),"utf8")
    print(json.dumps(out["groups"],ensure_ascii=False))
