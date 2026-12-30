"""Read-only M20 evidence comparator. No engine, no saves, no mutable baselines."""
import argparse,json
from pathlib import Path
def compare(original,candidate):
    a,b=(json.loads(Path(path).read_text("utf-8")) for path in (original,candidate))
    if a["case"].split(":")[:3] != b["case"].split(":")[:3]:
        raise ValueError("not the same population, wave and runtime speed")
    for name,row in [("A",a),("B",b)]:
        if not row["complete"] or not row["source"]["ok"] or row["sample_source_drift"] or not row["same_rgba"]:
            raise ValueError(f"{name}: missing identity, pixel proof or scope drift")
    for key in ["guards","wave","queue","spawns","alive_min","signed_switch_tick"]:
        if a[key]!=b[key]: raise ValueError("population/route mismatch: "+key)
    for key in ["transactions","evolutions","selected_routes_controlled","renderer","viewport","targeted_role_swap"]:
        if a["load_inputs"][key]!=b["load_inputs"][key]:raise ValueError("different load: "+key)
    for key in ["index_sha256","gid","candidate_id","portrait_sha256","atlas_sha256"]:
        if a["source"].get(key)!=b["source"].get(key):raise ValueError("different effective source: "+key)
    for key in ["map","packet"]:
        if a["source"][key]["actual_sha256"]!=b["source"][key]["actual_sha256"]:raise ValueError("different level: "+key)
    allowed_changed={"game/scripts/garden_guard/s5_main_view.gd","game/scripts/garden_guard/m14/render_view.gd","game/scripts/garden_guard/s5_cosmetic_rig.gd"}
    signatures=[json.loads((Path(p).parent/"source-before.json").read_text("utf8")) for p in (original,candidate)]
    changed=sorted(k for k in set(signatures[0])|set(signatures[1]) if signatures[0].get(k)!=signatures[1].get(k))
    if set(changed)-allowed_changed:raise ValueError("different test/source input(s) outside rendering arms: "+str(changed))
    shared=sorted(set(a["ticks"])&set(b["ticks"]),key=int)
    differing=[k for k in shared if a["ticks"][k]!=b["ticks"][k]]
    if not shared or differing:raise ValueError("no shared equal combat ticks: "+str(differing))
    if a["monitor"]["vsync"]!=b["monitor"]["vsync"]:raise ValueError("different VSync")
    return {"population_wave_speed":a["case"].split(":")[:3],"shared_combat_ticks":len(shared),"tick_range":[shared[0],shared[-1]],"equal_queue":True,"model_divergence":differing,"frozen_rgba_each":True,"physical_p95":[a["p95_ms"],b["p95_ms"]],"advance_p95":[a["advancing_p95_ms"],b["advancing_p95_ms"]],"target_pass":[a["within_threshold"],b["within_threshold"]],"delta_advance_ms":round(b["advancing_p95_ms"]-a["advancing_p95_ms"],3),"host_cpu_before":[a["host_cpu_before"],b["host_cpu_before"]],"outfit_lookups":b.get("outfit_calls"),"specific_source_changes":changed,"sample_source_scope":[a["sample_scope_sha256"],b["sample_scope_sha256"]],"note":"Independent process runs. Present wait includes CPU work; P95 bins must not be added. One pair is not a portable speed claim."}
if __name__=="__main__":
    p=argparse.ArgumentParser(description=__doc__);p.add_argument("a");p.add_argument("b")
    args=p.parse_args();print(json.dumps(compare(args.a,args.b),indent=2,ensure_ascii=False))
