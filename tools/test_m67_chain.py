"""Carry real, paid, isolated records through G001--G010 in fresh processes.
This script starts Godot; never invoke in parallel with other project tests."""
import argparse,os,time,shutil,json
from pathlib import Path
import run_s5_runtime as rt,play_m3,play_m3_batch2 as batch
from m67_effective import write_packet,ROOT

def main():
    a=argparse.ArgumentParser(description=__doc__);a.add_argument("--to",type=int,default=10);q=a.parse_args()
    if not 1<=q.to<=300:raise ValueError("stage 1..300")
    rt.GODOT=next((str(v) for v in [rt.GODOT,"D:/godot/Godot_v4.7.2-stable_win64_console.exe",shutil.which("godot")] if v and Path(v).is_file()),None)
    if not rt.GODOT:raise ValueError("Godot missing")
    token=time.time_ns();progress=None;history=[]
    for i in range(1,q.to+1):
        gid=f"G{i:03d}";d=ROOT/"tmp/checks"/f"m67-chain-{token}-{gid}";d.mkdir()
        if not play_m3.idle():raise RuntimeError("other Godot is running")
        _,_,cs,es=write_packet(gid,d,"live",progress)
        flags=batch.FLAGSET+["--m67","--m45-v5","--m32-opt","--m32-timing","--m3-wave-floor","--scenery=B2","--candidate-sha="+cs,"--effective-sha="+es]
        os.environ["GARDEN_GUARD_REPORT_DIR"]=str(d)
        try:rt.run("m67_chain",visible=False,extra=flags,timeout=100)
        finally:
            if not play_m3.idle():raise RuntimeError("Godot did not exit")
        rec=json.loads((d/"m67_chain.json").read_bytes());progress=json.loads((d/"progress.json").read_bytes())
        assert rec["complete"] and not rec["failures"] and gid in progress["profile"]["cleared"]
        if history:assert history[-1]["coins"]==rec["previous_coins"]
        history.append(rec)
    print(json.dumps([{"stage":r["stage"],"coins":r["coins"],"hp":r["hp"]} for r in history],ensure_ascii=False))
if __name__=="__main__":main()
