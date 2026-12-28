"""M12 exclusive, serial native AB/BA budget checks. No renderer or VSync switches."""
import argparse, hashlib, json, os, subprocess, sys, time
from pathlib import Path
from m12_effective import model_signature
from m12_asset_guard import verify as verify_m12_art
from run_m11_pressure_suite import ROOT, CHECKS, asset_signature, engine_errors, require_idle, IDLE_BACKGROUND, layer_summary

def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()

def signatures():
    extra = [ROOT/"tools"/"run_m12_perf.py", ROOT/"game/tests/m8_pressure_probe.gd"]
    for folder in ("m12_corgi","m12_forms"):
        base=ROOT/"game/tests"/folder
        if base.is_dir():
            extra.extend(p for p in base.rglob("*") if p.is_file() and p.suffix.lower() in (".png",".webp",".svg",".json",".ogg",".wav",".gd",".gdshader"))
    return {"model":model_signature(),"older_checked_art":asset_signature(),"additional_art_checks":{p.relative_to(ROOT).as_posix():digest(p) for p in extra}}

def environment():
    if os.name!="nt":return {"os":os.name}
    kw={"capture_output":True,"text":True,"timeout":10,"errors":"replace"}
    power=subprocess.run(["powercfg","/getactivescheme"],**kw)
    import ctypes,re
    scheme=re.search(r"[0-9a-fA-F]{8}(?:-[0-9a-fA-F]{4}){3}-[0-9a-fA-F]{12}",power.stdout)
    from ctypes import wintypes
    class Power(ctypes.Structure):
        _fields_=[("ac",ctypes.c_ubyte),("battery",ctypes.c_ubyte),("percent",ctypes.c_ubyte),("saver",ctypes.c_ubyte),("life",wintypes.DWORD),("full",wintypes.DWORD)]
    batt=Power();ok=ctypes.windll.kernel32.GetSystemPowerStatus(ctypes.byref(batt))
    # Only aggregate environment fields. Do not capture user/session identities.
    return {"os":sys.getwindowsversion().build,"power_scheme_guid":scheme.group(0) if scheme else None,"remote_session_metric":bool(ctypes.windll.user32.GetSystemMetrics(0x1000)),"ac_line":int(batt.ac) if ok else None,"battery_saver":int(batt.saver) if ok else None,"cpu":os.environ.get("PROCESSOR_IDENTIFIER")}

def identify_idle(ids):
    if not ids:return
    if os.name!="nt":raise RuntimeError("Idle exception supported for Windows only")
    def sample():
        cmd="Get-Process -Id "+",".join(map(str,ids))+" -ErrorAction SilentlyContinue | Select-Object Id,CPU,@{Name='Started';Expression={$_.StartTime.ToFileTimeUtc()}} | ConvertTo-Json -Compress"
        p=subprocess.run(["powershell","-NoProfile","-Command",cmd],capture_output=True,text=True,timeout=15)
        rows=json.loads(p.stdout or "[]")
        return {int(r["Id"]):r for r in (rows if isinstance(rows,list) else [rows])}
    a=sample();time.sleep(10);b=sample()
    for pid in ids:
        if pid not in b:continue
        if pid not in a or a[pid]["Started"]!=b[pid]["Started"] or float(b[pid]["CPU"] or 0)-float(a[pid]["CPU"] or 0)>.05:
            raise RuntimeError(f"Other active process {pid}; not measuring")
        IDLE_BACKGROUND[pid]=b[pid]

def main():
    ap=argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--guards",nargs="+",type=int,choices=(18,24),default=[18,24])
    ap.add_argument("--waves",nargs="+",type=int,choices=(2,4),default=[2,4])
    ap.add_argument("--repeat",type=int,choices=(1,2),default=1)
    ap.add_argument("--include-m11",action="store_true",help="additional historical-code/current-host control, not used to attribute M12 cache deltas")
    ap.add_argument("--pixels",action="store_true",help="full frozen live-scene framebuffer AB/AA/ABA AFTER scored interval")
    ap.add_argument("--verified-idle-python",nargs="+",type=int,default=[])
    opt=ap.parse_args()
    art=verify_m12_art(ROOT)
    identify_idle(opt.verified_idle_python);require_idle()
    stable=signatures()
    out=CHECKS/("m12-sluice-stable-"+str(time.time_ns()));out.mkdir()
    dst=out/"results.json"
    data={"schema":"m12-perf-paired-v1","stable":stable,"environment":environment(),"runs":[],"comparisons":[],"completed":False}
    def save():dst.write_text(json.dumps(data,ensure_ascii=False,indent=2),encoding="utf8")
    save();print(out,flush=True)
    for rep in range(opt.repeat):
        for n in opt.guards:
            for wave in opt.waves:
                arms=["A","B"] if (rep+int(wave==4)+int(n==24))%2==0 else ["B","A"]
                if opt.include_m11:arms=["M11"]+arms
                pair={}
                for arm in arms:
                    require_idle()
                    if stable!=signatures():raise RuntimeError("Source changed; preserve prior trials, do not mix")
                    version="11" if arm=="M11" else "12"
                    flags=["--m12-no-perf"] if arm=="A" else []
                    env=dict(os.environ,PYTHONDONTWRITEBYTECODE="1")
                    for k in ("M45_CACHE_ROAD","M45_PRESSURE_PROFILE","M8_LAYER_DIAG","M8_NATIVE_ACTION","M8_PRESSURE_CENTER","M8_PRESSURE_DUAL","M8_PRESSURE_LEGACY_MATCH","M8_REAL_PRESSURE","M67_LAYER_DIAG","M67_FLOWER_COMPARE","M12_PERF_COMPARE"):env.pop(k,None)
                    env.update(M8_REAL_PRESSURE="1",M45_PRESSURE_PROFILE="1",M67_FLOWER_BATCH="1")
                    if wave==4:env["M8_PRESSURE_DUAL"]="1"
                    if arm=="B" and opt.pixels:env["M12_PERF_COMPARE"]="1"
                    cmd=[sys.executable,"-B","-X","utf8","tools/play_m"+version+".py","G143","--profile","C","--check","pressure"+str(n),*flags]
                    pat="m67-m"+version+"-G143-*";before=set(CHECKS.glob(pat));log=out/(f"r{rep+1}-{n}-W{wave}-{arm}.log")
                    print("START",arm,n,wave,flush=True)
                    with log.open("wb") as fp:
                        try:proc=subprocess.run(cmd,cwd=ROOT,env=env,stdout=fp,stderr=subprocess.STDOUT,timeout=270)
                        finally:require_idle()
                    folders=set(CHECKS.glob(pat))-before
                    if len(folders)!=1:raise RuntimeError("No uniquely attributable native report")
                    folder=folders.pop();p=folder/"m67_play.json";r=json.loads(p.read_bytes()) if p.exists() else {}
                    e=folder/"m67_play.engine.log";errors=engine_errors(e.read_text("utf8",errors="replace"))[0] if e.is_file() else ["missing log"]
                    q=r.get("ready",{}).get("pressure",{})
                    info=next((s for s in r.get("steps",[]) if "m12_perf_framebuffer" in s),{})
                    pixels=bool(info and len(info["m12_perf_framebuffer"])==3 and all(v["AA"] and v["AB"] and v["ABA"] for v in info["m12_perf_framebuffer"]))
                    good=bool(not errors and proc.returncode==0 and r.get("complete") and not r.get("failures") and q.get("guards")==n and q.get("alive_min")==n and q.get("wave")==wave and q.get("spawns",0)>=15 and q.get("valid_pressure") and q.get("actual_skill_pressure") and q.get("flower_batch_active") and q.get("live_frames",0)>=30 and q.get("advancing_frames",0)>=12 and q.get("captures_during_measurement")==0 and len(q.get("outlet_live_frames",{}))==2 and stable==signatures() and (arm!="B" or not opt.pixels or pixels))
                    fields=("transactions","evolutions","selected_routes_controlled","wave","spawns","queue","viewport","renderer","candidate_id","guards","alive_min","live_frames","advancing_frames","outlet_live_frames","atlas_inventory_before_sample","p95_ms","advancing_p95_ms","actual_route_events","real_paid_effects","visual_activity")
                    row={k:q.get(k) for k in fields}
                    budget=33.3 if n==18 else 41.7
                    row.update(trial=rep+1,arm=arm,valid=good,threshold_ms=budget,within_target=bool(good and q.get("threshold_ms")==budget and max(q["p95_ms"],q["advancing_p95_ms"])<=budget),
                        evidence=folder.relative_to(ROOT).as_posix(),engine_errors=errors,failures=r.get("failures",[]),returncode=proc.returncode,
                        full_rgba=pixels if opt.pixels and arm=="B" else None,snapshot=info,measures=layer_summary(q.get("profile_live_frames",[])))
                    data["runs"].append(row);pair[arm]=row;save()
                    print("FINISH",arm,n,wave,row["p95_ms"],row["advancing_p95_ms"],"valid",good,flush=True)
                    if not good:raise RuntimeError("Invalid fixture, engine or diagnostics; preserved original failure. No automatic retry.")
                a,b=pair["A"],pair["B"]
                equal=all(a[k]==b[k] for k in ("candidate_id","queue","transactions","evolutions","selected_routes_controlled","wave","spawns","viewport","renderer","guards","alive_min"))
                data["comparisons"].append({"trial":rep+1,"guards":n,"wave":wave,"same_inputs":equal,"A_ms":[a["p95_ms"],a["advancing_p95_ms"]],"B_ms":[b["p95_ms"],b["advancing_p95_ms"]],"B_minus_A_ms":round(b["advancing_p95_ms"]-a["advancing_p95_ms"],3) if equal else None})
                save()
                if not equal:raise RuntimeError("Arms differ; no cache attribution")
    data["environment_end"]=environment();data["completed"]=True;save()
    return 0 if all(r["within_target"] for r in data["runs"] if r["arm"]=="B") else 1

if __name__=="__main__":raise SystemExit(main())
