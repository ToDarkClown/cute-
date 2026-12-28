"""Independent read-only verifier of actual engine receipts vs frozen queue, after the chosen raid.
--arm m10 --index tmp/checks/m10-final-serial-20261227/all_qualification/index.json --expect 300
--arm m11 --index .../index.json [--battle .../index.json ...] --expect 300 [--write-report]
No Godot, production data, historical receipt changes or assumption that a spawn is a cast.
"""
import argparse,csv,io,json,math
from pathlib import Path
from collections import Counter,defaultdict
from m11_wave_production import ROOT,DOC,OUT,M9,BASE,REMOTE,nat,check,digest,sha,bytes_
DOC=ROOT/'design/garden-guard/m12'
def read(p):return json.loads(Path(p).read_bytes())
def same_payload(a,b):
    # The only non-integral member in a spawn row is an original arc-length normalized ambush placement.
    if set(a)!=set(b):return False
    return all((math.isclose(a[k],b[k],rel_tol=0,abs_tol=1e-13) if k=="ambush_progress" else a[k]==b[k]) for k in a)
def same_queue(a,b):return len(a)==len(b) and all(same_payload(x,y) for x,y in zip(a,b))
def packets(indices,arm):
    builds=set();got=[]
    for index in indices:
        idx=read(index);check(idx["schema"]==arm+".qa-index/1" and idx["completed_jobs"]==idx["total_jobs"],(index,"incomplete index"))
        builds.add(idx["source"]["sha256"])
        for folder in idx["folders"]:
            d=Path(folder);d=d if d.is_absolute() else ROOT/d
            fn=d/(arm+"_qa_runner.json");data=read(fn);build=read(d/"model-build.json")
            check(data["complete"] and data["jobs_done"]==data["jobs_total"] and idx["source"]==build["start"]==build["finish"],(str(d),"stale or partial receipt"))
            for j in data["results"]:got.append((j,str(fn.relative_to(ROOT))))
    check(len(builds)<=1,"mixed model closures; separate the analysis")
    return got,builds
def signed_overlay(gid,arm,job):
    file=(M9 if arm=="m10" else OUT)/(gid+".json");b=file.read_bytes();ov=json.loads(b)
    signed=job["m10"]["wave_sha256"] if arm=="m10" else job["m11"]["waves"]["wave_sha256"]
    check(signed==sha(b),(gid,"wrong receipt/frozen wave SHA"))
    waves=ov["wave"]["waves"];check(job["waves_sha"]==digest([w["spawns"] for w in waves]),(gid,"receipt native queue SHA mismatch"))
    return waves
def qualify(j,src,arm):
    gid=j["level"]; check(j["m12_display"]["title"] and len(j["m12_display"]["wave_names"])==j["wave_count"],(gid,"actual title/waves missing"));check(j["loaded"] and j["technical_pass"] and not j["gate_failures"] and j["qualify"],(gid,j["gate_failures"]))
    frozen=signed_overlay(gid,arm,j);m=read(BASE/(gid+".json"));wa=j["qualification"]["waves"];check(len(frozen)==len(wa)==j["wave_count"],(gid,"number of runtime waves"))
    output=[]
    for expected,r in zip(frozen,wa):
        wi=r["wave"];check(wi==expected["wave"],(gid,wi))
        rows=sorted(r["actual_entrance_spawn"],key=lambda z:z["ordinal"])
        check([z["ordinal"] for z in rows]==list(range(len(rows))) and len(rows)==r["actual"]==r["queue"] and r["exact_signed_ordinals"],(gid,wi,"ordinal/count"))
        native=[z["row"] for z in rows];branches=expected.get("branches") or {"direct":expected["spawns"]}
        fits=[tag for tag,q in branches.items() if same_queue(q,native)]
        check(len(fits)==1,(gid,wi,"actual rows do not identify one legal native branch",fits))
        mouth_tick=set(); maxdelay=0;actual_range=[];specials=0;warndat=[]
        for z in rows:
            row=z["row"];i=z["ordinal"]
            check(z["source"]=="queue" and z["actual_payload_match"] and z["actor"]==row["enemy"] and z["scheduled_tick"]==row["at_tick"],(gid,wi,i,"actor or schedule"))
            check(z["tick"]-row["at_tick"]==z["delay_ticks"] and 0<=z["delay_ticks"]<=14,(gid,wi,i,"illegal release delay"))
            maxdelay=max(maxdelay,z["delay_ticks"])
            if "ambush_progress" in row:
                check(z["gate"].startswith("ambush:"),(gid,wi,i,"ambush not on actual road"));specials+=1
            else:
                port=m["route"]["expanded"][row["lane"]][0];port=(port%15,port//15) if isinstance(port,int) else tuple(port)
                check(z["gate"]=="%s,%s"%port,(gid,wi,i,"wrong physical gate",z["gate"],port))
                kt=(z["gate"],z["tick"]);check(kt not in mouth_tick,(gid,wi,i,"same physical gate and actual tick"));mouth_tick.add(kt)
            if nat(row):
                check(z["delay_ticks"]==0,(gid,wi,i,"existing ranged timing moved"))
                actual_range.append([i,z["actor"],z["gate"],row["lane"],z["scheduled_tick"],z["tick"],row.get("counterraid_group","ordinary"),row.get("throw_damage")])
        check(r["same_mouth"]==0 and r["unforced_frames"]==0 and r["unforced_severe_pairs"]=={},(gid,wi,"physical first84 gate",r["same_mouth"],r["unforced_frames"]))
        output.append(dict(gid=gid,wave=wi,arm=arm,branch=fits[0],actual_direct=len(rows),ranged=len(actual_range),shell=sum(x[1]==REMOTE[0] for x in actual_range),
             chestnut=sum(x[1]==REMOTE[1] for x in actual_range),ranged_ordinal_enemy_mouth_lane_scheduled_actual_source_damage=actual_range,warning_events=r["actual_warning_events"],
             first_tick=r["first_tick"],actual_tail=r["actual_direct_tail"],max_delay=maxdelay,ambushes=specials,same_mouth=r["same_mouth"],unforced_frames=r["unforced_frames"],job=src,
             cast_evidence="出生资格不证明实际投掷/打断"))
    return output
def observed_battle(j,src,arm):
    check(j["loaded"] and not j.get("intentional") and j.get("result",{}).get("outcome") in ("victory","defeat"),(j["level"],"not an observed active battle"))
    gid=j["level"];signed_overlay(gid,arm,j);r=j["result"];th=r.get("enemy_threats",{});actual={}
    for actor in REMOTE:
        t=th.get(actor);actual[actor]={k:t[k] for k in ("spawned","warnings","ranged_hits","ember_hits","shell_guard_hp","ember_guard_hp","leaks") if k in t} if t is not None else None
    effects=r.get("evolution_contributions",{}).get("effects",{})
    snipes={k:v for k,v in effects.items() if "longneck_snipe" in k and v.get("proof")=="realized" and v.get("quantity",0)>0}
    return dict(gid=gid,arm=arm,profile=j["profile"],roster=j["roster"],outcome=r["outcome"],waves_cleared=r["waves_cleared"],actual_threats=actual,
        realized_snipe_proofs=snipes,goal=r.get("special_goal"),leaks=r.get("leaks_total"),observations=r.get("m11_ranged",j.get("ranged_observations")),job=src)
def main():
    a=argparse.ArgumentParser(description=__doc__);a.add_argument("--arm",choices=["m12"],required=True);a.add_argument("--index",nargs="+",required=True,type=Path);a.add_argument("--battle",nargs="*",type=Path,default=[]);a.add_argument("--expect",type=int,default=0);a.add_argument("--write-report",action="store_true");args=a.parse_args()
    jobs,builds=packets(args.index,args.arm);results=[];seen=set()
    for j,folder in jobs:
        gid=j["level"];check(gid not in seen,(gid,"duplicate qualification"));seen.add(gid);results.extend(qualify(j,folder,args.arm))
    if args.expect:check(len(seen)==args.expect,("expected",args.expect,"got",len(seen)))
    arm=args.arm;battles,b_builds=packets(args.battle,arm);check(not b_builds or builds==b_builds,"different battle model");bs=[observed_battle(j,f,arm) for j,f in battles]
    group=defaultdict(list)
    for w in results:
        if int(w["gid"][1:])>=6:group[w["gid"]].append(w["ranged"])
    stats=dict(arm=arm,source=sorted(builds),maps=len(seen),waves=len(results),direct=sum(w["actual_direct"] for w in results),scope_g006_maps=len(group),scope_g006_waves=sum(map(len,group.values())),scope_g006_zero=sum(sum(x)==0 for x in group.values()),scope_g006_one=sum(sum(x)==1 for x in group.values()),scope_g006_no_ranged_waves=sum(x.count(0) for x in group.values()),scope_g006_ranged=sum(sum(x) for x in group.values()),
        max_delay=max(w["max_delay"] for w in results),same_mouth=sum(w["same_mouth"] for w in results),severe_unforced_first84=sum(w["unforced_frames"] for w in results),battle_samples=len(bs))
    if args.write_report:
        def output(rows,file):
            buf=io.StringIO(newline="");writer=csv.DictWriter(buf,fieldnames=list(rows[0]));writer.writeheader()
            for row in rows:writer.writerow({k:json.dumps(v,ensure_ascii=False,separators=(",",":")) if isinstance(v,(dict,list)) else v for k,v in row.items()})
            (DOC/file).write_bytes(buf.getvalue().encode("utf-8-sig"))
        # Write only in the M11 owner folder; leave all original receipts intact.
        DOC.mkdir(parents=True,exist_ok=True);output(results,f"M12-{arm.upper()}真实出生独立复核.csv")
        if bs:output(bs,f"M12-{arm.upper()}远程实战独立复核.csv")
    print(json.dumps(stats,ensure_ascii=False))
if __name__=="__main__":main()

