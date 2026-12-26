"""Requested paired G143 controls: own-device only, no concurrent game or open-ended soak."""
from pathlib import Path
import json,sys,os,subprocess
from m67_qa_build import ROOT,model_build
from play_m3 import idle
from check_assets import engine_errors
def read(p):return json.loads(p.read_bytes())
def save(p,o):p.write_text(json.dumps(o,ensure_ascii=False,indent=1),"utf8")
def planned():
    base=ROOT/"tmp/checks"
    for req in base.glob("m67-sluice-ab-*/request-g143-control.json"):
        src=req.parent; marker=src/"g143-control.json"
        sequence=[(18,True),(18,False),(24,False),(24,True)]
        suffix=""
        if marker.is_file():
            if not (src/"request-g143-24-final.json").is_file() or read(marker).get("state")!="reference failed":continue
            marker=src/"g143-control-24-r2.json";sequence=[(24,False),(24,True)];suffix="-r2"
            if marker.is_file():continue
        if not (src/"results.json").is_file() or not (src/"G143-24-on.log").is_file():continue
        result={"scope":"matched same-G, source-locked. Two real gate states, no economy win; all screenshots after timed samples","state":"running","runs":[],"pairs":[]}
        save(marker,result)
        target=model_build("tests/m67_play.gd","tests/m45_pressure_probe.gd")
        for n,on in sequence:
            if not idle():raise RuntimeError("Another Godot is running before G143 reference")
            env=dict(os.environ)
            for tag in ("M67_FLOWER_BATCH","M67_FLOWER_COMPARE","M67_FLOWER_EXTRA_SIZE","M67_LAYER_DIAG","M45_PRESSURE_PROFILE","M45_CACHE_ROAD"):env.pop(tag,None)
            env["M67_FLOWER_BATCH"]="1" if on else "0"
            if not on and n==24:env.update(M67_FLOWER_COMPARE="1",M67_FLOWER_EXTRA_SIZE="1")
            before=set(base.glob("m67-G143-*"))
            log=src/("G143-final"+suffix+"-%d-%s.log"%(n,"on" if on else "off"))
            with log.open("wb") as f:proc=subprocess.run([sys.executable,"-B","-X","utf8","tools/run_m67_window_qa.py","G143","pressure"+str(n)],env=env,cwd=ROOT,stdout=f,stderr=subprocess.STDOUT,timeout=270)
            if not idle():raise RuntimeError("Godot did not exit after G143 reference")
            after=set(base.glob("m67-G143-*"))-before
            if len(after)!=1:raise RuntimeError("Missing/ambiguous G143 reference")
            d,=after;o=read(d/"m67_play.json");v=o.get("ready",{}).get("pressure",{});build=read(d/"native-build.json")
            if proc.returncode or not o.get("complete") or o.get("failures") or not v or engine_errors((d/"m67_play.engine.log").read_text("utf8"))[0] or build.get("start")!=target or build.get("finish")!=target:
                result["state"]="reference failed";result["error_evidence"]=d.relative_to(ROOT).as_posix();save(marker,result);return
            facts={k:v.get(k) for k in ("wave","signed_switch_tick","p95_ms","advancing_p95_ms","threshold_ms","within_threshold","flower_batch_requested","flower_batch_active","measure_evolution_telemetry","both_gate_states_with_live_enemies","outlet_live_frames","live_frames","captures_during_measurement","queue","renderer","viewport","candidate_id","alive_min","transactions","spawns")}
            facts.update(enabled=on,guards=n,proof=d.relative_to(ROOT).as_posix(),pixel_comparison=o["ready"].get("flower_compare",{}));result["runs"].append(facts)
            if not v.get("both_gate_states_with_live_enemies") or v.get("measure_evolution_telemetry") or n!=v["alive_min"] or v.get("flower_batch_active")!=on:
                result["state"]="invalid real-gate observation";save(marker,result);return
            for other in result["runs"][:-1]:
                if other["guards"]!=n:continue
                match=all(facts[k]==other[k] for k in ("wave","spawns","queue","viewport","renderer","transactions","candidate_id","alive_min","signed_switch_tick"))
                result["pairs"].append({"guards":n,"matched":match})
                if not match:result["state"]="different native battle";save(marker,result);return
            save(marker,result)
        result["state"]="complete";save(marker,result)