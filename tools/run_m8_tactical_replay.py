"""Replay named normal-C recommendations in the signed M8 sandbox, with original receipts intact."""
import argparse
import copy
import hashlib
import json
import os
import shutil
import time
from pathlib import Path

import m8_effective
import run_m67_qa as qa
from m67_qa_build import model_build
from run_m67_fixed_counterstrategy import validate
from run_m67_support_counterstrategy import PLANS

FIXED = {
    "G041": ("G041-m8-baseline-plan.json", ""),
    "G041-old": ("G041-v4.json", ""),
    "G143": ("G143-m8-rear-anchors.json", ""),
    "G260": ("G260-v4.json", ""),
}

def hashfile(p):
    return hashlib.sha256(p.read_bytes()).hexdigest()

def signed_prior(src, gid, candidate, expected_id):
    """When the old effective ID differs, require its exact signed archived input, not just a matching name."""
    for d in sorted((qa.ROOT/"tmp/checks").glob(f"m67-specialized-{gid}-*")):
        p, i, c, e = (d/n for n in ("strategy.json","identity.json","candidate.json","effective.json"))
        if not all(f.is_file() for f in (p,i,c,e)) or hashfile(p)!=hashfile(src):continue
        identity=qa.read(i)
        if not all((identity.get("candidate_sha")==hashfile(c), identity.get("effective_sha")==hashfile(e),
                    identity.get("plan_sha")==hashfile(p), identity.get("candidate_id")==candidate["candidate_id"],
                    identity.get("effective_id")==expected_id, qa.read(c)["candidate_id"]==candidate["candidate_id"],
                    qa.read(e)["effective_id"]==expected_id)):continue
        return d.name
    raise ValueError("Archived plan receipt not found; refusing unverified rebind")

def run(label, rules, mat_limit=2, support_variant=None):
    gid=label.split("-")[0]
    if not qa.play_m3.idle():raise RuntimeError("Another Godot process is running")
    d=qa.ROOT/"tmp/checks"/("m67-m8-plan-"+label+"-"+rules+"-"+str(time.time_ns()))
    d.mkdir()
    c,e,cs,es=m8_effective.write_packet(gid,d,"C",rules=rules,fx=False,mat_limit=mat_limit)
    flags=qa.FLAGS+["--m8","--candidate-sha="+cs,"--effective-sha="+es]
    identity={**qa.stamp(gid,"C",c,e),"candidate_sha":cs,"effective_sha":es,"tag":gid+"-C","group":"M8-normal-C-tactical","m8_mode":rules}
    if gid in ("G125","G200","G300"):
        script="m67_boss_counterstrategy"
    elif gid=="G278":
        script="m67_counterstrategy";identity["group"]="protected"
    elif gid=="G024":
        script="m67_generic_counterstrategy";identity["attempts"]=4
    elif gid in PLANS:
        script="m67_support_counterstrategy"
        if support_variant is not None and support_variant not in PLANS[gid]:raise ValueError("Unknown fixed support plan")
        identity["variants"]=[support_variant] if support_variant else list(PLANS[gid])
    else:
        fn,_=FIXED[label]
        src=qa.ROOT/"tools/m67_tactical_plans"/fn
        old=qa.read(src); old_id=old["effective_id"]
        if old["candidate_id"]!=c["candidate_id"]:raise ValueError("Map changed: refusing historical replay")
        prior="current-base" if old_id==e["m8"]["base_effective_id"] else signed_prior(src,gid,c,old_id)
        # New derivative in fresh evidence folder, never replace/re-sign a historical original.
        new=copy.deepcopy(old);new["effective_id"]=e["effective_id"]
        validate(new,gid,c,e)
        qa.write(d/"strategy.json",new)
        plan_sha=hashfile(d/"strategy.json")
        identity.update(plan_file=fn,plan_sha=plan_sha,source_plan_sha=hashfile(src),source_effective_id=old_id,source_proof=prior)
        flags+=["--strategy-sha="+plan_sha]
        script="m67_fixed_counterstrategy"
    qa.write(d/"identity.json",identity)
    files=[Path(__file__),qa.ROOT/"tools/run_m67_fixed_counterstrategy.py",qa.ROOT/"tools/run_m67_support_counterstrategy.py"]
    if label in FIXED:files.append(src)
    def state():
        return {"model":model_build("tests/"+script+".gd"),"launcher_and_plan":{p.name:hashfile(p) for p in files},"m8_scope":m8_effective._native_sources()}
    pre=state();qa.write(d/"model-build.json",{"start":pre,"finish":None})
    os.environ["GARDEN_GUARD_REPORT_DIR"]=str(d)
    qa.rt.GODOT=next((str(p) for f in (qa.rt.GODOT,"D:/godot/Godot_v4.7.2-stable_win64_console.exe",shutil.which("godot")) if f and (p:=Path(f)).is_file()),None)
    if not qa.rt.GODOT:raise RuntimeError("Godot not found")
    print("BEGIN",d,script,flush=True)
    try:qa.rt.run(script,extra=flags,timeout=180)
    finally:
        end=state();qa.write(d/"model-build.json",{"start":pre,"finish":end})
        if not qa.play_m3.idle():raise RuntimeError("Godot still present; no automatic retry")
        if pre!=end:raise RuntimeError("Runtime changed; retained historical receipt only")
    receipt=qa.read(d/(script+".json"))
    assert receipt["complete"] and receipt["technical_pass"] and all(receipt[k]==v for k,v in identity.items())
    for r in receipt["runs"]:print(label,r["variant"],r["outcome"],r["hp"],flush=True)
    return d

if __name__=="__main__":
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("level",choices=[*FIXED,*PLANS,"G125","G200","G300","G278","G024"])
    p.add_argument("--rules",choices=m8_effective.MODES,default="full")
    p.add_argument("--mat-limit",type=int,choices=(1,2),default=2)
    p.add_argument("--support-plan",help="one available historical support plan")
    a=p.parse_args();run(a.level,a.rules,a.mat_limit,a.support_plan)
