"""Real authored order plan + final-wave retry witness. Only signed C isolated data."""
import argparse, hashlib, os, re, shutil, time
from pathlib import Path
import run_m67_qa as qa
from m67_qa_build import model_build

def main():
    p=argparse.ArgumentParser();p.add_argument("level");p.add_argument("--profile",choices=["A","C","D"],default="C");a=p.parse_args()
    gid=a.level.upper()
    if not re.fullmatch(r"G\d{3}",gid) or not 1<=int(gid[1:])<=300:raise ValueError("G001...G300")
    if not qa.play_m3.idle():raise RuntimeError("Godot already active")
    d=qa.ROOT/"tmp/checks"/("m67-specialized-"+gid+"-"+str(time.time_ns()));d.mkdir()
    c,e,cs,es=qa.write_packet(gid,d,a.profile)
    if c["goal"]["kind"]!="harvest":raise ValueError("actual order level required")
    # Use previously observed ordinary surviving-defense opening, even its
    # order result was a true defeat. This is a decision guide, never copied HP.
    ref={"opening":[],"origin":None,"candidate_id":c["candidate_id"],"effective_id":e["effective_id"]}
    best=-1
    for path,doc in qa.good_reports():
        for r in doc["results"]:
            if r.get("level")!=gid or r.get("growth_profile")!=a.profile or r.get("candidate_id")!=c["candidate_id"] or r.get("effective_id")!=e["effective_id"]:continue
            for attempt in r.get("runs",[]):
                if attempt.get("hp",0)<=best or attempt.get("orders",{}).get("result")!="failed_harvest":continue
                opening=[x for x in attempt.get("placements",[]) if int(x[0])==1]
                if not opening:continue
                best=attempt["hp"];ref.update({"opening":opening,"origin":str(path.relative_to(qa.ROOT)),"prior_strategy":attempt["profile"]})
    qa.write(d/"order_reference.json",ref)
    sha=hashlib.sha256((d/"order_reference.json").read_bytes()).hexdigest()
    identity=qa.stamp(gid,a.profile,c,e);identity.update({"candidate_sha":cs,"effective_sha":es,"tag":gid+"-"+a.profile,"group":"authored_orders_final_retry","reference_sha":sha})
    qa.write(d/"identity.json",identity)
    start=model_build();qa.write(d/"model-build.json",{"start":start,"finish":None})
    files=[qa.ROOT/"game/tests/m67_authored_order_recovery.gd",qa.ROOT/"game/tests/m67_generic_counterstrategy.gd",qa.ROOT/"game/tests/m67_counterstrategy.gd",Path(__file__)]
    def supplementary():return [hashlib.sha256(f.read_bytes()).hexdigest() for f in files]
    own=supplementary()
    os.environ["GARDEN_GUARD_REPORT_DIR"]=str(d)
    qa.rt.GODOT=next((str(x) for x in (qa.rt.GODOT,"D:/godot/Godot_v4.7.2-stable_win64_console.exe",shutil.which("godot")) if x and Path(x).is_file()),None)
    if not qa.rt.GODOT:raise RuntimeError("Godot unavailable")
    try:qa.rt.run("m67_authored_order_recovery",extra=qa.FLAGS+["--candidate-sha="+cs,"--effective-sha="+es,"--reference-sha="+sha],timeout=180)
    finally:
        finish=model_build();qa.write(d/"model-build.json",{"start":start,"finish":finish,"supplement_start":own,"supplement_finish":supplementary(),"reference_sha":sha})
        if not qa.play_m3.idle():raise RuntimeError("Godot still present")
        if start!=finish or own!=supplementary():raise RuntimeError("source changed during attempt")
    r=qa.read(d/"m67_authored_order_recovery.json")
    assert r["complete"] and all(r[k]==v for k,v in identity.items())
    assert not qa.engine_errors((d/"m67_authored_order_recovery.engine.log").read_text("utf8"))[0]
    print("NORMAL_ORDERS",[(x["profile"],x["outcome"],x["hp"],x["goal"].get("shipped")) for x in r["runs"]],flush=True)
    print("MISSING_ORDER_RETRY",r.get("missing_order_retry"),flush=True)
    print(d,flush=True)
    if not r["technical_pass"]:raise RuntimeError("specialized proof found a real unresolved branch")
if __name__=="__main__":main()
