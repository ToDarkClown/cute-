"""Replay only an observed missing-order ordinary policy, with final-wave retry proof."""
import argparse,hashlib,os,re,shutil,time
from pathlib import Path
import run_m67_qa as qa
from m67_qa_build import model_build

def main():
    p=argparse.ArgumentParser();p.add_argument("level");p.add_argument("--profile",choices=["A","C","D"],default="C");p.add_argument("--policy")
    a=p.parse_args();gid=a.level.upper()
    if not re.fullmatch(r"G\d{3}",gid) or not 1<=int(gid[1:])<=300:raise ValueError("G001...G300")
    if not qa.play_m3.idle():raise RuntimeError("Godot already active")
    d=qa.ROOT/"tmp/checks"/("m67-specialized-"+gid+"-"+str(time.time_ns()));d.mkdir()
    c,e,cs,es=qa.write_packet(gid,d,a.profile)
    if c["goal"]["kind"]!="harvest":raise ValueError("actual harvest required")
    witnesses=[]
    for path,doc in qa.good_reports():
        for r in doc["results"]:
            if r.get("level")!=gid or r.get("growth_profile")!=a.profile or r.get("candidate_id")!=c["candidate_id"] or r.get("effective_id")!=e["effective_id"]:continue
            for run in r.get("runs",[]):
                policy=run.get("profile","")
                if a.policy and policy!=a.policy:continue
                if policy not in ["supplement_forward_army","supplement_paid_hybrid"] and not policy.startswith("normal_reference_"):continue
                if run.get("outcome")!="defeat" or run.get("orders",{}).get("result")!="failed_harvest" or int(run.get("hp",0))<=0:continue
                witnesses.append({"origin":str(path.relative_to(qa.ROOT)),"candidate_id":c["candidate_id"],"effective_id":e["effective_id"],"growth_profile":a.profile,"profile":policy,"previous_hp":int(run["hp"]),"previous_goal":run["orders"],"placements":run["placements"],"previous_retry":run.get("retry",{})})
    if not witnesses:raise RuntimeError("no matching observed real failed order ordinary trajectory")
    best=max(witnesses,key=lambda x:x["previous_hp"]);qa.write(d/"replay.json",best)
    sha=hashlib.sha256((d/"replay.json").read_bytes()).hexdigest()
    identity=qa.stamp(gid,a.profile,c,e);identity.update({"candidate_sha":cs,"effective_sha":es,"tag":gid+"-"+a.profile,"group":"exact_ordinary_order_retry_replay","replay_sha":sha})
    qa.write(d/"identity.json",identity)
    start=model_build();qa.write(d/"model-build.json",{"start":start,"finish":None})
    files=[qa.ROOT/"game/tests/m67_order_retry_replay.gd",qa.ROOT/"game/tests/m67_authored_order_recovery.gd",qa.ROOT/"game/tests/m67_generic_counterstrategy.gd",qa.ROOT/"game/tests/m67_counterstrategy.gd",Path(__file__)]
    def supplementary():return [hashlib.sha256(f.read_bytes()).hexdigest() for f in files]
    own=supplementary()
    os.environ["GARDEN_GUARD_REPORT_DIR"]=str(d)
    qa.rt.GODOT=next((str(x) for x in (qa.rt.GODOT,"D:/godot/Godot_v4.7.2-stable_win64_console.exe",shutil.which("godot")) if x and Path(x).is_file()),None)
    if not qa.rt.GODOT:raise RuntimeError("Godot unavailable")
    try:qa.rt.run("m67_order_retry_replay",extra=qa.FLAGS+["--candidate-sha="+cs,"--effective-sha="+es,"--replay-sha="+sha],timeout=150)
    finally:
        end=model_build();qa.write(d/"model-build.json",{"start":start,"finish":end,"supplement_start":own,"supplement_finish":supplementary(),"replay_sha":sha})
        if not qa.play_m3.idle():raise RuntimeError("Godot still present")
        if start!=end or own!=supplementary():raise RuntimeError("source changed during documented replay")
    r=qa.read(d/"m67_order_retry_replay.json")
    assert r["complete"] and all(r[k]==v for k,v in identity.items())
    assert not qa.engine_errors((d/"m67_order_retry_replay.engine.log").read_text("utf8"))[0]
    print("EXACT_RETRY",r["missing_order_retry"],flush=True);print(d,flush=True)
    if not r["technical_pass"]:raise RuntimeError("actual replay did not establish correct missing-order retry")
if __name__=="__main__":main()
