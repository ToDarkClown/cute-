"""M11 serial native pressure, M10 control/matched waves and full new waves on G143."""
import argparse, hashlib, json, os, subprocess, sys, time
from pathlib import Path

from play_m3 import idle
from m67_qa_build import ROOT, model_build
from check_assets import engine_errors
from m11_effective import model_signature

HERE = Path(__file__).resolve()
CHECKS = ROOT / "tmp/checks"
OLD = {"Q13-A": {18:[46.470,47.520],24:[44.717,46.814]}, "G143":{18:[41.029,42.816],24:[54.762,62.700]}}


def read(path):
    return json.loads(path.read_bytes())


def write(path, data):
    path.write_text(json.dumps(data, ensure_ascii=False, indent=2), encoding="utf-8")


IDLE_BACKGROUND={}
IDLE_RECEIPTS=[]
def require_idle():
    if not idle():
        raise RuntimeError("Godot is still running; no overlap/restart authorized")
    if os.name != "nt": return
    # Take a snapshot before/after each run, never poll during live timing.
    # Get-Process works even where WMI process-commandline access is restricted.
    cmd = r"""Get-Process | Where-Object { $_.ProcessName -match "^(python|pythonw|py)$" } | Select-Object Id,ProcessName,CPU,@{Name="Started";Expression={$_.StartTime.ToFileTimeUtc()}} | ConvertTo-Json -Compress"""
    x = subprocess.run(["powershell","-NoProfile","-Command",cmd],capture_output=True,text=True,check=True,timeout=15)
    rows=json.loads(x.stdout) if x.stdout.strip() else []
    if isinstance(rows,dict): rows=[rows]
    competing=[]
    for row in rows:
        proc=int(row.get("Id",0))
        if proc in (os.getpid(),os.getppid()):continue
        if proc in IDLE_BACKGROUND:
            prev=IDLE_BACKGROUND[proc];cpu=float(row.get("CPU") or 0)
            if row.get("Started")!=prev["Started"] or cpu-prev["CPU"]>.05:competing.append(proc)
            else:IDLE_RECEIPTS.append({"pid":proc,"started":row.get("Started"),"cpu":cpu,"baseline":prev["CPU"]})
        elif proc>0:competing.append(proc)
    if competing:
        raise RuntimeError(f"Other Python processes (cannot assert idle background): {competing}. Wait; never terminate unrelated work.")


def asset_signature():
    art = ROOT/"game/tests/m8_forms"
    p=art/"manifest.json"
    data=read(p)
    rows=data["forms"]
    if len(rows)!=32: raise RuntimeError("M8 form manifest missing full 32 forms")
    files={p}
    for form in rows.values():
        for pose in ("idle","attack","death"):
            path=ROOT/"game"/str(form["clips"][pose]["path"]).removeprefix("res://")
            if not path.is_file() or not path.resolve().is_relative_to(art.resolve()):
                raise RuntimeError(f"M8 art missing/unexpected: {path}")
            files.add(path)
    fire=ROOT/"game/tests/m9_fire/fire_atlas.svg"
    if not fire.is_file():raise RuntimeError("M9 fire atlas missing")
    files.add(fire)
    for folder in (ROOT/"game/tests/m10_badges", ROOT/"game/tests/m10_fire", ROOT/"game/tests/m11_fx", ROOT/"game/tests/m11_fx_audio"):
        if folder.exists():
            files.update(p for p in folder.rglob("*") if p.is_file() and p.suffix in (".png",".svg",".json",".wav"))
    return {p.relative_to(ROOT).as_posix():hashlib.sha256(p.read_bytes()).hexdigest() for p in sorted(files)}


def layer_summary(samples):
    if not samples: return {}
    def quant(rows):
        if not rows:return {}
        a=sorted(float(x) for x in rows)
        import math
        return {"p50":a[(len(a)-1)//2],"p95":a[math.ceil((len(a)-1)*.95)],"mean":sum(a)/len(a),"max":a[-1],"n":len(a)}
    keys=set(k for row in samples for k in row[4])
    return {
        "cpu_ms":{k:quant([float(row[4].get(k,0))/1000. for row in samples]) for k in sorted(keys)},
        "engine_process_ms":quant([row[5] for row in samples]),
        "draw_calls":quant([row[6] for row in samples]),
        "primitives":quant([row[7] for row in samples]),
        "caveat":"CPU counters overlap (children/parents); do not add them as a GPU decomposition. Global draw-call/primitive monitors are not exact overdraw/driver attribution.",
    }


def main():
    a=argparse.ArgumentParser(description=__doc__)
    a.add_argument("--phase",choices=("baseline","matched","w2","w4","all"),default="all")
    a.add_argument("--guards",nargs="+",type=int,choices=(18,24),default=(18,24))
    a.add_argument("--repeat",type=int,choices=(1,2),default=1)
    a.add_argument("--layer-diagnostic",action="store_true",help="After live score, short paused layer/render-time diagnosis; never included in score")
    a.add_argument("--no-profile",action="store_true",help="Disable short CPU bins for a second unbiased live-only score")
    a.add_argument("--verified-idle-python",nargs="*",type=int,default=[],help="Only explicitly identified pre-existing idle processes; reject CPU growth, no termination")
    o=a.parse_args()
    if o.verified_idle_python:
        # Verify idle from actual process CPU and creation time, no process killed.
        cmd=r"Get-Process -Id "+",".join(map(str,o.verified_idle_python))+r" -ErrorAction SilentlyContinue | Select-Object Id,CPU,@{Name='Started';Expression={$_.StartTime.ToFileTimeUtc()}} | ConvertTo-Json -Compress"
        def snap():
            x=subprocess.run(["powershell","-NoProfile","-Command",cmd],capture_output=True,text=True,check=True,timeout=15)
            y=json.loads(x.stdout) if x.stdout.strip() else []
            if isinstance(y,dict):y=[y]
            return {int(r["Id"]):r for r in y}
        before=snap();time.sleep(10);after=snap()
        for pid in o.verified_idle_python:
            if pid not in after:continue
            if pid not in before or before[pid].get("Started")!=after[pid].get("Started") or float(after[pid].get("CPU") or 0)-float(before[pid].get("CPU") or 0)>.05:
                raise RuntimeError(f"Background PID {pid} not demonstrably idle; no test")
            IDLE_BACKGROUND[pid]={"Started":after[pid]["Started"],"CPU":float(after[pid].get("CPU") or 0)}
    require_idle()
    art=asset_signature() # final assets prerequisite even for baseline
    source=model_signature()
    out=CHECKS/("m11-sluice-stable-"+str(time.time_ns()));out.mkdir()
    print(out.name,flush=True)
    data={"schema":"m11.watergate.native-stable/1",
          "scope":"single native windows; no concurrent project Python tests; no screenshot inside measurement; no gameplay/scene reductions. W2 and W4 different queues. M11 matched old waves use same cells/tier, new recruit cost as actual; isolated no-FX diagnostic uses original effects. No QA damage/spacing telemetry.",
          "art_files":art,"initial_build":source,"runs":[],"comparisons":[]}
    def persist():
        data["verified_idle_background_processes"]=IDLE_RECEIPTS.copy()
        write(out/"results.json",data)
    persist()
    for attempt in range(o.repeat):
        cases=[]
        # Alternate order on repeat; Q13 is true historical map, not re-labelled.
        for n in o.guards:
            if o.phase=="baseline":cases.append(("Q13-A",n,"legacy"))
            if o.phase in ("matched","w2","all"):
                cases.extend(("G143",n,x) for x in ("m10-full-w2","m11-control-no-fx-w2","m11-control-full-w2","m11-full-w2"))
            if o.phase in ("matched","w4","all"):
                cases.extend(("G143",n,x) for x in ("m10-full-w4","m11-control-no-fx-w4","m11-control-full-w4","m11-full-w4"))
        if attempt%2:cases.reverse()
        for gid,n,arm in cases:
            require_idle()
            if source!=model_signature() or art!=asset_signature():
                persist();raise RuntimeError("Source/art changed between arms; preserve earlier evidence and stop")
            env=dict(os.environ,PYTHONDONTWRITEBYTECODE="1")
            for key in ("M67_FLOWER_COMPARE","M67_FLOWER_BATCH","M67_LAYER_DIAG","M45_CACHE_ROAD","M8_REAL_PRESSURE","M8_PRESSURE_DUAL","M8_PRESSURE_LEGACY_MATCH","M8_PRESSURE_CENTER","M8_NATIVE_ACTION","M8_LAYER_DIAG","M45_PRESSURE_PROFILE"):
                env.pop(key,None)
            env["M67_FLOWER_BATCH"]="1"
            if not o.no_profile:env["M45_PRESSURE_PROFILE"]="1"
            if arm!="legacy":
                env["M8_REAL_PRESSURE"]="1"
                if o.layer_diagnostic:env["M8_LAYER_DIAG"]="1"
                if arm.endswith("-w4"):env["M8_PRESSURE_DUAL"]="1"
                if arm=="legacy-targeted":env["M8_PRESSURE_LEGACY_MATCH"]="1"
            if gid.startswith("Q"):
                tag="m45_play";target="m45-Q13-*"
                cmd=[sys.executable,"-B","-X","utf8","tools/play_m45.py",gid,"--check","pressure"+str(n)]
            elif arm.startswith("m9-"):
                tag="m67_play";target="m67-m9-"+gid+"-*"
                cmd=[sys.executable,"-B","-X","utf8","tools/play_m9.py",gid,"--profile","C","--check","pressure"+str(n)]
            elif arm.startswith("m11-"):
                tag="m67_play";target="m67-m11-"+gid+"-*"
                cmd=[sys.executable,"-B","-X","utf8","tools/play_m11.py",gid,"--profile","C","--check","pressure"+str(n)]
                if "control" in arm:cmd.append("--m11-m10-waves")
                if "no-fx" in arm:cmd.append("--m11-no-fx")
            else:
                tag="m67_play";target="m67-m10-"+gid+"-*"
                cmd=[sys.executable,"-B","-X","utf8","tools/play_m10.py",gid,"--profile","C","--check","pressure"+str(n)]
                if arm.startswith("m10-old-"):cmd.append("--old-spacing")
            before=set(CHECKS.glob(target))
            log=out/(f"{attempt+1}-{gid}-{n}-{arm}.log")
            print("START",gid,n,arm,flush=True)
            with log.open("wb") as fp:
                try:exec_=subprocess.run(cmd,cwd=ROOT,env=env,stdout=fp,stderr=subprocess.STDOUT,timeout=270)
                finally:require_idle()
            after=set(CHECKS.glob(target))-before
            if len(after)!=1:
                persist();raise RuntimeError("No unique native evidence; do not relabel run")
            folder,=after
            path=folder/(tag+".json")
            result=read(path) if path.is_file() else {}
            r=result.get("ready",{}).get("pressure",{})
            errlog=folder/(tag+".engine.log")
            engine_ok=errlog.is_file() and not engine_errors(errlog.read_text("utf-8",errors="replace"))[0]
            budget=33.3 if n==18 else 41.7
            n_ok=r.get("guards")==n and r.get("alive_min")==n
            gate_ok=all(int(r.get("outlet_live_frames",{}).get(k,0))>0 for k in ("0","1"))
            frame_ok=r.get("live_frames",0)>=30 and r.get("advancing_frames",0)>=12 and r.get("captures_during_measurement")==0
            visual_ok=r.get("actual_skill_pressure",False) if arm!="legacy" else True
            correct=r.get("flower_batch_active") is True and r.get("threshold_ms")==budget and r.get("spawns",0)>=15
            stable=source==model_signature() and art==asset_signature()
            valid=bool(result.get("complete") and engine_ok and exec_.returncode==0 and not result.get("failures") and n_ok and gate_ok and frame_ok and visual_ok and correct and stable)
            target_ok=bool(valid and max(r.get("p95_ms",1e9),r.get("advancing_p95_ms",1e9))<=budget)
            row={k:r.get(k) for k in ("guards","alive_min","transactions","evolutions","selected_routes_controlled","wave","spawns","queue","viewport","renderer","candidate_id","peak_enemies","outlet_live_frames","p95_ms","advancing_p95_ms","measure_evolution_telemetry","atlas_inventory_before_sample","actual_route_events","real_paid_effects","visual_activity","live_frames","advancing_frames","targeted_role_swap","legacy_match","m10_enemy_hud","m11_visual_events","m11_attack_audio","m11_full_fx")}
            row.update(gid=gid,arm=arm,attempt=attempt+1,threshold_ms=budget,valid_pressure=valid,within_target=target_ok,
                       source_stable=stable,engine_ok=engine_ok,failures=result.get("failures",[]),process_returncode=exec_.returncode,
                       history_final=OLD.get(gid,{}).get(n) if arm=="legacy" else None,evidence=folder.relative_to(ROOT).as_posix(),
                       measurements=layer_summary(r.get("profile_live_frames",[])))
            data["runs"].append(row)
            persist()
            print("NATIVE",gid,n,arm,row["p95_ms"],row["advancing_p95_ms"],"valid",valid,"budget",target_ok,flush=True)
            if not stable or not engine_ok or not result.get("complete"):
                raise RuntimeError("Incomplete engine/source run; retain raw results and stop before retry")
            # Low-pressure/no trigger is not a valid score; retain and continue other independent arms.
    for row in data["runs"]:
        if not row["arm"].startswith("m11-full-"):continue
        wave=row["arm"].rsplit("-",1)[-1]
        for prefix in ("m10-full-","m11-control-no-fx-","m11-control-full-"):
            match=next((p for p in data["runs"] if p["gid"]==row["gid"] and p["guards"]==row["guards"] and p["attempt"]==row["attempt"] and p["arm"]==prefix+wave),None)
            if not match:continue
            same=all(row[k]==match[k] for k in ("candidate_id","transactions","evolutions","queue","spawns","wave","viewport","renderer"))
            data["comparisons"].append({"gid":row["gid"],"guards":row["guards"],"attempt":row["attempt"],"wave":wave,
                "reference":match["arm"],"same_signed_wave_and_deployment":same,
                "both_valid":row["valid_pressure"] and match["valid_pressure"],"reference_ms":[match["p95_ms"],match["advancing_p95_ms"]],
                "m11_ms":[row["p95_ms"],row["advancing_p95_ms"]],"scope":"preserved features; no timing when fixture differs"})
    data["completed"]=True;persist()
    return 0 if all(r["within_target"] for r in data["runs"]) else 1


if __name__=="__main__":raise SystemExit(main())
