"""Serial final M18 QA repair run. Never opens a real user's save, and never packages."""
from pathlib import Path
import datetime, hashlib, json, os, subprocess, sys, time
from run_s5_runtime import ROOT, run
from replay_m18r_qa3 import engine_processes

def identity():
    game = ROOT / "game"
    files = set((game / "scripts").rglob("*.gd"))
    files.update((game / "assets/garden_guard_m18_shop").rglob("*.png"))
    files.update((game / "tests").glob("m18*.gd"))
    files.update((game / "scenes").rglob("*.tscn"))
    files.update([game/"data/m18_fun_shop.json", game/"project.godot"])
    files.update(ROOT/"tools"/n for n in ("m18r_native_region.py","run_m18r_final.py","policy_garden_guard_m18r_qa_repair.json"))
    return {p.relative_to(ROOT).as_posix():hashlib.sha256(p.read_bytes()).hexdigest() for p in sorted(files)}

def digest(rows):
    return hashlib.sha256(json.dumps(rows, sort_keys=True, separators=(",",":")).encode()).hexdigest()

def main():
    out = ROOT/"design/garden-guard/m18-qa-repair/evidence"/("final-"+datetime.datetime.now().strftime("%Y%m%d-%H%M%S-%f"))
    out.mkdir(parents=True, exist_ok=False)
    if engine_processes(): raise RuntimeError("Godot already active: no test started")
    before = identity()
    (out/"before.json").write_text(json.dumps(before,indent=2),encoding="utf8")
    rows=[]; failure=""
    print(out, flush=True)
    for name, visible in [
        ("m18_fun_shop_test",False), ("m18_idle_accessory_cadence_test",False),
        ("s5_cosmetic_rig_test",False), ("s5_cosmetics_test",False), ("s5_shop_v2_test",False),
        ("m18r_pet_rgn",True), ("m18r_visual_matrix",True), ("m18r_field_probe",True),
    ]:
        dest=out/name; dest.mkdir()
        os.environ["GARDEN_GUARD_REPORT_DIR"] = str(dest)
        os.environ["M18_QA_PYTHON"]=sys.executable
        if name=="m18r_field_probe":os.environ["M18R_FIELD_SIZE"]="2680x1508"
        else:os.environ.pop("M18R_FIELD_SIZE",None)
        t=time.monotonic()
        try:
            if engine_processes():raise RuntimeError("Godot already active: stop")
            run(name,visible,timeout=180 if name=="m18r_field_probe" else 120 if visible else 75)
            if engine_processes():raise RuntimeError("Godot not exited: stop")
            report=json.loads((dest/(name+".json")).read_bytes())
            checks=report.get("assertions",report.get("checks",0))
            if not isinstance(checks,int):checks=len(checks)
            if not checks:raise RuntimeError("No recorded assertions")
            row=dict(test=name,checks=checks,failures=report.get("failures",[]),ok=True,seconds=round(time.monotonic()-t,2))
            rows.append(row); print(json.dumps(row),flush=True)
        except Exception as e:
            failure=str(e); rows.append(dict(test=name,ok=False,reason=failure));break
    after=identity()
    (out/"after.json").write_text(json.dumps(after,indent=2),encoding="utf8")
    changed=[name for name in before.keys()|after.keys() if before.get(name)!=after.get(name)]
    ok=not failure and not changed and len(rows)==8 and all(r["ok"] for r in rows)
    receipt=dict(ok=ok,source_stable=not changed,pre=digest(before),post=digest(after),changed=changed,rows=rows,assertions=sum(r.get("checks",0) for r in rows),failure=failure)
    (out/"receipt.json").write_text(json.dumps(receipt,indent=2),encoding="utf8")
    print(json.dumps(receipt),flush=True)
    return 0 if ok else 1

if __name__=="__main__":
    raise SystemExit(main())

