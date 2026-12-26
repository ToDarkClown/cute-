"""Naturally acquire and re-break the same cache across two isolated game processes.
Also test claimed vs abandoned outpost on actual G010. No real save access."""
from pathlib import Path
import os,sys,time,json,shutil
import run_m67_qa as qa
from m67_qa_build import model_build
def main():
    # Use only a locally generated isolated progress checkpoint, never a user save.
    options=sorted(qa.BASE.parent.glob("m67-chain-*-G004"),reverse=True)
    old=next((d for d in options if (d/"progress.json").is_file() and (d/"m67_chain.json").is_file() and (r:=qa.read(d/"m67_chain.json")).get("outcome")=="victory" and not r.get("failures")),None)
    if old is None:raise ValueError("First run python -B -X utf8 tools/test_m67_chain.py --to 4 to generate a real G004 settlement. No user saves are accepted.")
    career=qa.read(old/"progress.json")
    assert career["schema"]=="m67.isolated-profile/1" and career["current"]=="G004" and "G005" not in career["profile"]["cleared"]
    qa.rt.GODOT=next((str(x) for x in [qa.rt.GODOT,"D:/godot/Godot_v4.7.2-stable_win64_console.exe",shutil.which("godot")] if x and Path(x).is_file()),None)
    if not qa.rt.GODOT:raise RuntimeError("Godot unavailable")
    receipts=[]
    for gid,profile,progress in [("G005","live","first"),("G005","live","replay"),("G010","C",None)]:
        if not qa.play_m3.idle():raise RuntimeError("Another Godot is running")
        d=qa.BASE.parent/("m67-reward-"+gid+"-"+str(time.time_ns()));d.mkdir()
        c,e,cs,es=qa.write_packet(gid,d,profile,career if progress else None)
        build=model_build("tests/m67_reward_follow.gd"); record={"live_origin_checkpoint":str(old.relative_to(qa.ROOT)) if progress=="first" else (str(receipts[0].relative_to(qa.ROOT)) if progress=="replay" else None),"start":build,"finish":None,"candidate_id":c["candidate_id"],"effective_id":e["effective_id"],"purpose":progress or "outpost"}
        qa.write(d/"model-build.json",record)
        os.environ["GARDEN_GUARD_REPORT_DIR"]=str(d)
        try:qa.rt.run("m67_reward_follow",extra=qa.FLAGS+["--candidate-sha="+cs,"--effective-sha="+es],timeout=110)
        finally:
            record["finish"]=model_build("tests/m67_reward_follow.gd");qa.write(d/"model-build.json",record)
            if not qa.play_m3.idle():raise RuntimeError("Godot still running after reward probe")
        r=qa.read(d/"m67_reward_follow.json")
        assert build==record["finish"] and r["complete"] and r["failures"]==[] and r["candidate_id"]==c["candidate_id"] and r["effective_id"]==e["effective_id"]
        print(d,r.get("paid"),r.get("broken"),r.get("outpost",{}),flush=True)
        receipts.append(d)
        if progress:career=qa.read(d/"progress.json")
    print("complete",*[str(x) for x in receipts])
if __name__=="__main__":main()