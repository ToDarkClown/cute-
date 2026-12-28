"""Run exactly one fresh isolated native G window and bind its proof to static and runtime builds."""
import argparse,os,sys,json,subprocess
from pathlib import Path
from m67_qa_build import model_build
from run_m67_qa import BASE,ROOT,read,stamp,write
from play_m3 import idle
FIX={"world":"m3c_world_probe","guard-size":"m45_v5_guard_size_probe","leak":"m67_leak_probe","spacing":"m67_spacing_probe","tour":"m67_ui_tour","pressure18":"m45_pressure_probe","pressure24":"m45_pressure_probe","teaching":"m67_guide_probe"}
def main():
    p=argparse.ArgumentParser();p.add_argument("gid");p.add_argument("check",choices=list(FIX));p.add_argument("--profile",choices=["A","C","D"],default="C")
    a=p.parse_args()
    if not idle():raise RuntimeError("Another Godot instance exists")
    base=BASE.parent
    # Optional one-time handoff when a four-run Q comparison must finish BEFORE installing
    # a G-only wave selector. No engine may be started while its test is being replaced.
    import time
    for hold in base.glob("m67-sluice-ab-*/hold-g143.flag") if a.gid=="G143" and a.check.startswith("pressure") else []:
        end=time.monotonic()+120
        while not (hold.parent/"g-ready.txt").is_file() and time.monotonic()<end:time.sleep(1)
        if not (hold.parent/"g-ready.txt").is_file():raise RuntimeError("G143 fixture handoff not ready; no engine launched")

    extra=["tests/m67_play.gd","tests/"+FIX[a.check]+".gd"]
    vb=model_build(*extra);mb=model_build()
    before=set(base.glob("m67-"+a.gid+"-*"))
    args=[sys.executable,"-B","-X","utf8","tools/play_m67.py",a.gid,"--profile",a.profile,"--check",a.check]
    try:rc=subprocess.call(args,cwd=ROOT)
    finally:
        if not idle():raise RuntimeError("Native window did not exit")
    after=set(base.glob("m67-"+a.gid+"-*"))-before
    if len(after)!=1:raise RuntimeError("Unambiguous fresh native evidence missing")
    d,=after;e=read(d/"effective.json");c=read(d/"candidate.json")
    if e["m67"]["growth_profile"]!=a.profile or e["m67"]["identity"]!=a.gid:raise RuntimeError("Wrong native packet")
    fs=model_build();fv=model_build(*extra)
    evidence=stamp(a.gid,a.profile,c,e)
    proof=d/"m67_play.json"
    result=read(proof) if proof.is_file() else {}
    finished=result.get("complete",False) and not result.get("failures") and rc==0
    write(d/"model-build.json",{"start":mb,"finish":fs})
    write(d/"native-build.json",{**evidence,"schema":"m67.native-proof/1","category":"artificial-pressure" if a.check.startswith("pressure") else "native-automated-input","check":a.check,"complete":bool(finished),"start":vb,"finish":fv,"probes":extra,"model_source_same":mb==fs and vb==fv,"argv":args[4:],"screens":[x.name for x in d.glob("*.png")],"report":proof.name,"engine_log":"m67_play.engine.log","code":rc})
    print("NATIVE",a.gid,a.check,"pass",finished,"build_stable",mb==fs and vb==fv,"evidence",d.name,flush=True)
    if not (finished and mb==fs and vb==fv):raise SystemExit(1)
if __name__=="__main__":main()
