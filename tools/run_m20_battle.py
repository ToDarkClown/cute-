"""M20 source-only formal G143 pressure or M18 wardrobe. Never exports, no player profile."""
import argparse, hashlib, json, os, subprocess, time, uuid
from pathlib import Path
import run_s5_runtime as runtime
def idle_cpu():
    import ctypes
    from ctypes import wintypes as w
    def sample():
        rows=[w.FILETIME() for _ in range(3)]
        if not ctypes.windll.kernel32.GetSystemTimes(*(ctypes.byref(x) for x in rows)):raise OSError("GetSystemTimes")
        return [(x.dwHighDateTime<<32)+x.dwLowDateTime for x in rows]
    a=sample();time.sleep(1.3);b=sample()
    i,k,u=[y-x for x,y in zip(a,b)]
    return round(100*(1-i/max(1,k+u)),2)
ROOT = runtime.ROOT
def idle():
    proc = subprocess.run(["tasklist","/fo","csv","/nh"],capture_output=True)
    rows = proc.stdout.lower().splitlines()
    if proc.returncode != 0 or not any(row.startswith(b'"') and b'","' in row for row in rows):
        raise RuntimeError("Cannot inspect Windows process list: refuse to start or certify shutdown")
    return not any(row.startswith(b'"godot') for row in rows)
def quant(values):
    import math
    a=sorted(values)
    return {"n":len(a),"mean":round(sum(a)/len(a),3),"p50":round(a[(len(a)-1)//2],3),"p95":round(a[max(0,math.ceil(.95*len(a))-1)],3)} if a else {}
def sources():
    listed=("game/project.godot","game/scenes/garden_guard/campaign.tscn","game/scripts/garden_guard/campaign.gd","game/scripts/garden_guard/m14/player.gd","game/scripts/garden_guard/m14/render.gd","game/scripts/garden_guard/m14/render_view.gd","game/scripts/garden_guard/m14/generated/core/m67_map_view.gd","game/scripts/garden_guard/s5_main_view.gd","game/scripts/garden_guard/m19/honor_model.gd","game/scripts/garden_guard/s5_cosmetics.gd","game/scripts/garden_guard/s5_cosmetic_rig.gd","game/scripts/garden_guard/m18_abstract_skins.gd","game/scripts/garden_guard/m18_dynamic_fx.gd","game/data/m14/levels/G143.map.bin","game/data/m14/levels/G143.packet.bin","game/data/m18_fun_shop.json","game/tests/m8_pressure_probe.gd","game/tests/m14_pressure_probe.gd","game/tests/m15_player_journey.gd","game/tests/m20_formal_source.gd","game/tests/m20_battle_probe.gd","tools/run_m20_battle.py")
    return {f:hashlib.sha256((ROOT/f).read_bytes()).hexdigest() for f in listed}

def run(case):
    if "GODOT_BIN" not in os.environ:
        local=Path("D:/godot/Godot_v4.7.2-stable_win64_console.exe")
        if local.is_file():runtime.GODOT=str(local)
    if not idle(): raise RuntimeError("Godot already open: no launch")
    cpu=idle_cpu()
    if cpu>65 and case not in {"wardrobe","dual","escort"}: raise RuntimeError(f"busy before timing ({cpu}%); not retrying")
    out=ROOT/"design/garden-guard/m20/evidence"/("battle-"+case.replace(":","-")+"-"+uuid.uuid4().hex[:8])
    out.mkdir(parents=True)
    scope=sources(); (out/"source-before.json").write_text(json.dumps(scope,indent=2),"utf-8")
    before=dict(os.environ)
    try:
        for k in list(os.environ):
            if k.startswith(("GG_M","M8_","M9_","M10_","M11_","M12_","M13_","M14_","M15_","M67_","M45_","GARDEN_GUARD_REPORT")): del os.environ[k]
        w=2 if case in {"wardrobe","dual","escort"} else int(case.split(":")[1])
        os.environ.update(GARDEN_GUARD_REPORT_DIR=str(out),M8_REAL_PRESSURE="1",M8_PRESSURE_DUAL=str(int(w==4)),M67_FLOWER_BATCH="1",M45_PRESSURE_PROFILE="1")
        print(out,flush=True)
        tmp=runtime.run("m20_battle_probe",True,(case,),130)
    finally:
        os.environ.clear();os.environ.update(before)
        if not idle():raise RuntimeError("Godot did not exit; stop")
    data=json.loads((out/"m20_battle_probe.json").read_text("utf-8"))
    row={"scope":"formal controlled stress, not a natural run","complete":data["complete"],"case":case,"source":data["probe"]["provenance"],"host_cpu_before":cpu,"checks":len(data["checks"]),"errors":data["failures"],"exit_confirmed":True}
    post=sources();row["sample_source_drift"]=[k for k in scope if scope[k]!=post.get(k)]
    row["sample_scope_sha256"]=hashlib.sha256(json.dumps(scope,sort_keys=True).encode()).hexdigest()
    if case not in {"wardrobe","dual","escort"}:
        q=data["host"]["pressure"];p=data["probe"];cl=q["profile_live_frames"]
        row.update({k:q[k] for k in ["guards","wave","queue","spawns","alive_min","peak_enemies","live_frames","advancing_frames","p95_ms","advancing_p95_ms","within_threshold","signed_switch_tick","outlet_live_frames","actual_route_events","real_paid_effects","visual_activity","atlas_inventory_before_sample","captures_during_measurement"]})
        row["load_inputs"]={k:q[k] for k in ["transactions","evolutions","selected_routes_controlled","last_sample_tick","renderer","viewport","targeted_role_swap"]}
        row["outfit_calls"]=p.get("outfit_calls",{})
        row["ticks"]=p["ticks"];row["monitor"]=p["monitors"];row["same_rgba"]=p["same_rgba"]
        row["live_split_ms"]={str(a):{k:quant([r[i]*.001 for r in p["intervals"] if bool(r[1])==a]) for i,k in [(2,"interval"),(3,"post_to_next_pre_includes_present_wait"),(4,"pre_to_post_render")]} for a in [False,True]}
        row["cpu_bins_us"]={k:quant([c[4].get(k,0) for c in cl if c[3]]) for k in sorted({key for c in cl for key in c[4]})}
        row["draw_calls"]=quant([c[6] for c in cl]);row["primitives"]=quant([c[7] for c in cl])
        row["frozen_ms"]={k:quant([r[i] for r in p["freeze"]]) for i,k in enumerate(["physical_frame","render_cpu","render_gpu","setup_cpu"])}
    else:
        row["wardrobe"]=data["probe"]
    (out/"verdict.json").write_text(json.dumps(row,ensure_ascii=False,indent=2),"utf-8")
    print(case, row.get("p95_ms"),row.get("advancing_p95_ms"),row.get("within_threshold"),flush=True)
    return row
if __name__=="__main__":
    a=argparse.ArgumentParser(description=__doc__);a.add_argument("cases",nargs="+");args=a.parse_args()
    import re
    if not all(s in {"wardrobe","dual","escort"} or re.fullmatch(r"(18|24):(2|4):[123]:[01]",s) for s in args.cases):a.error("use wardrobe, dual, escort, or n:wave:speed:cache")
    for case in args.cases:run(case)
