"""Serial QA for the M13 production-candidate session. Requires explicit --execute.
A distinct M12 arm is an optional reference, never an M13 pass. No user saves.
"""
from __future__ import annotations
import argparse, hashlib, json, os, shutil, time
from pathlib import Path
import run_m67_qa as qa
import m12_effective as m12
from m67_qa_build import model_build
from m45_contract import digest

TEST="m13_legacy_qa_runner"
ROUTES=("fog_corridor","fog_runner","bell_duet","deepseek_pool","claude_trap","bigmouth_bump","mushroom_mat","reference")
PATH="scripts/garden_guard/m13/packet.gd"
ACTIONS={"fog_corridor":{"rain_net_step"},"fog_runner":{"rain_net_step"},"bell_duet":{"actual_action_after_advance"},
 "deepseek_pool":{"tidal_relocated_step"},"claude_trap":{"fire_tick"}}
def hexfile(p):return hashlib.sha256(p.read_bytes()).hexdigest()
def script_for(arm):return "m13_candidate_qa_runner" if arm=="m13" else TEST
def signature(arm):
    if arm=="m13" and not (qa.ROOT/"game"/PATH).is_file():raise RuntimeError("M13 candidate factory not installed; never fall back to M12")
    old=m12.model_signature()
    native=model_build("tests/"+script_for(arm)+".gd",*([PATH] if arm=="m13" else []))
    data={"m12_control_build":old,"candidate_and_probe_closure":native,"runner_sha":hexfile(Path(__file__)),
          "map_catalog_sha":(hexfile(qa.ROOT/"game/data/m13/catalog.json") if arm=="m13" else None),
          "production_files":{p.relative_to(qa.ROOT).as_posix():hexfile(p) for p in sorted((qa.ROOT/"game/scripts/garden_guard/m13").rglob("*")) if arm=="m13" and p.suffix in (".gd",".tscn",".json",".gdshader") and p.is_file()}}
    return {"schema":"m13.legacy-qa-build/1","arm":arm,"sha256":digest(data),**data}

def evidence(row):
    r=row["result"];p=r.get("evolution_contributions",{});target=row["focus"]
    if not row["technical_pass"] or r["category"]!="normal-grain-model" or r["outcome"] not in ("victory","defeat"):
        raise ValueError(("invalid terminal natural battle",row["tag"]))
    if any(x[4]!=4 for x in r["evolutions"]) or p.get("violations"):raise ValueError(("invalid cost/evidence",row["tag"]))
    approved=ACTIONS.get(target,set())
    purchases=[x for x in r["evolutions"] if x[2]==target]
    witnesses=[]
    if purchases:
        for k,group in p.get("witnesses",{}).items():
            if k.split("/")[0]!=target:continue
            for w in group:
                e=w["evidence"]
                if e["effect"] in approved and e["proof"]=="realized" and int(e["required_tier"])>0 and float(e["value"])>0:
                    witnesses.append({x:w[x] for x in ("wave","tick","unit_id","target_id")} | {x:e[x] for x in ("effect","required_tier","value")})
    wave_evidence=[]
    for wave,data in p.get("by_wave",{}).items():
        for k,item in data.items():
            fields=k.split("/")
            if fields[0]==target and any(v in approved for v in fields[1:]) and item["proof"]=="realized" and item["required_tier"]>0 and item["quantity"]>0:
                wave_evidence.append(dict(wave=wave,metric=k,quantity=item["quantity"],tier=item["required_tier"]))
    if (witnesses or wave_evidence) and not purchases:raise ValueError("paid impact reported without payment")
    selected=target in r["chosen_routes"].values()
    if purchases and not selected:raise ValueError("purchase without election")
    status=("付费后有实际增量" if witnesses or wave_evidence else "有付费但未观察到指定实益" if purchases else "已选未付费" if selected else "未自然选中")
    opportunities=[{"metric":k,**{n:v.get(n) for n in ("effect","unit","observed_tier","required_tier","proof","events","quantity")}} for k,v in p.get("effects",{}).items() if k.split("/")[0]==target]
    return {"level":row["level"],"focus":target,"goal":row.get("goal"),"actual_opening":row.get("opening",{}).get("food"),"placements":r.get("placements",[]),
       "wave_spending":[{"wave":w["wave"],"warehouse":w.get("hp"),"phase":w.get("phase"),"kills":w.get("kills"),"leaks":w.get("leaks"),"seconds_at_20hz":w.get("ticks",0)/20,"ledger":{k:n for k,n in w.get("ledger",{}).items() if isinstance(n,(float,int))}} for w in r.get("waves",[])],
       "opportunities_and_effects_not_summed_across_units":opportunities,"policy":"normal grain; legal focus/decline" if target!="reference" else "historical reference",
       "warehouse":r["hp"],"outcome":r["outcome"],"last_wave":len(r.get("waves",[])),"selected":selected,"purchases":purchases,"status":status,
       "witnesses":witnesses,"wave_evidence":wave_evidence,"headless_only":True}

def execute(args):
    levels=["G%03d"%n for n in range(1,301)] if args.all_levels else args.ids
    if not levels or any(not (len(x)==4 and x[0]=="G" and x[1:].isdigit() and 1<=int(x[1:])<=300) for x in levels):raise ValueError("require legal G001–G300")
    if args.all_levels and args.suite!="load":raise ValueError("No automatic all-level win search")
    tasks=[(g,f) for g in levels for f in (["load"] if args.suite=="load" else args.focus)]
    if not args.execute:
        print("DRY: %d %s %s; no packets, files or Godot. Pass --execute after serial slot is allocated."%(len(tasks),args.arm,args.suite));return
    if not qa.play_m3.idle():raise RuntimeError("Godot busy, do not retry")
    build=signature(args.arm);working=qa.BASE/("m13-legacy-"+time.strftime("%Y%m%d-%H%M%S")+"-"+str(time.time_ns()));working.mkdir(parents=True)
    idx={"schema":"m13.legacy-index/1","arm":args.arm,"tasks":len(tasks),"done":0,"failures":[],"folders":[],"natural":[],"source_sha":build["sha256"]}
    qa.write(working/"source.json",build);qa.write(working/"index.json",idx)
    qa.rt.GODOT=next((str(x) for x in (os.environ.get("GODOT_BIN"),qa.rt.GODOT,"D:/godot/Godot_v4.7.2-stable_win64_console.exe",shutil.which("godot")) if x and Path(x).is_file()),None)
    if not qa.rt.GODOT:raise RuntimeError("Godot not found")
    for off in range(0,len(tasks),args.chunk):
        if not qa.play_m3.idle():raise RuntimeError("Godot busy")
        if signature(args.arm)!=build:raise RuntimeError("source changed before batch; preserve partial receipt")
        dest=working/("batch-%03d"%off);dest.mkdir();jobs=[]
        for i,(g,f) in enumerate(tasks[off:off+args.chunk]):
            unit=dest/("%02d-%s-%s"%(i,g,f));unit.mkdir();c,e,cs,es=m12.write_packet(g,unit,"C")
            job={**qa.stamp(g,"C",c,e),"profile":"C","policy":"early","roster":"reference","focus":f,"tag":g+"-"+f,
                 "candidate_path":(unit/"candidate.json").as_posix(),"effective_path":(unit/"effective.json").as_posix(),"candidate_sha":cs,"effective_sha":es}
            jobs.append(job)
        man=dest/"manifest.json";qa.write(man,{"schema":"m13.legacy-manifest/1","arm":args.arm,"source_sha":build["sha256"],"jobs":jobs});os.environ["GARDEN_GUARD_REPORT_DIR"]=str(dest)
        flags=qa.FLAGS+["--m8","--m9","--m10","--m11","--m12","--m67-evolution-evidence","--manifest="+man.as_posix()]
        if args.arm=="m13":flags.append("--m13")
        try:qa.rt.run(script_for(args.arm),extra=flags,timeout=360)
        finally:
            if not qa.play_m3.idle():raise RuntimeError("Godot did not exit; stop")
            if signature(args.arm)!=build:raise RuntimeError("source changed during test; discard no receipts but do not count")
        raw=dest/(script_for(args.arm)+".json");d=qa.read(raw)
        if not d["complete"] or d["arm"]!=args.arm or d["jobs_done"]!=len(jobs):raise ValueError("incomplete/cross-arm result")
        idx["folders"].append(dest.relative_to(qa.ROOT).as_posix())
        for j,r in zip(jobs,d["results"],strict=True):
            if any(r[k]!=j[k] for k in ("candidate_sha","effective_sha","level","growth_id","waves_sha","focus")):raise ValueError("mismatched packet/outcome")
            if not r.get("technical_pass"):idx["failures"].append({"job":j["tag"],"gates":r["gate_failures"]})
            elif args.suite!="load":idx["natural"].append({**evidence(r),"receipt":raw.relative_to(qa.ROOT).as_posix()})
        idx["done"]+=len(jobs);qa.write(working/"index.json",idx)
        if idx["failures"]:raise ValueError("technical failure; see "+str(working))
        print("progress",idx["done"],"/",len(tasks),working,flush=True)
    print("index",working/"index.json")
if __name__=="__main__":
    p=argparse.ArgumentParser(description=__doc__);p.add_argument("--arm",choices=["m12","m13"],default="m13")
    p.add_argument("--suite",choices=["load","battle"],default="load");p.add_argument("--all-levels",action="store_true")
    p.add_argument("--ids",nargs="+",default=["G291"]);p.add_argument("--focus",nargs="+",choices=ROUTES,default=list(ACTIONS))
    p.add_argument("--chunk",type=int,choices=range(1,13),default=6);p.add_argument("--execute",action="store_true")
    execute(p.parse_args())
