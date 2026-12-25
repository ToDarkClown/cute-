"""Resume only after all 90 normal-map wave simulations finish. One foreground owner; no retries on a failed process."""
from __future__ import annotations
import argparse, json, os, subprocess, sys, time
from pathlib import Path
from run_m45_v5_qa import ROOT,BASE,read,save,play_m3
def completed_normal():
    return {e["id"] for p in BASE.glob("v5-normal-*/*_runner.json") for d in [read(p)] if d["complete"] and not d["failures"] for e in d["results"] if e.get("runs")}
def main():
    parser=argparse.ArgumentParser()
    parser.add_argument("--start-at",type=int,default=0,help="explicit resume after inspected, cleanly exited failure")
    parser.add_argument("--end-at",type=int,default=99,help="stop after the specified numbered job")
    opt=parser.parse_args()
    start=time.monotonic(); last_delta=start; last_n=-1
    while len(completed_normal())<90:
        n=len(completed_normal())
        if n!=last_n:last_delta=time.monotonic();last_n=n
        if time.monotonic()-last_delta>420:raise RuntimeError(f"Normal-map suite stalled at {n}; no retry or additional engine started")
        time.sleep(4)
    for _ in range(8):
        if play_m3.idle():break
        time.sleep(1)
    if not play_m3.idle():raise RuntimeError("Godot still present after 90-map run; stop here")
    out=BASE/("suite-"+str(time.time_ns()));out.mkdir()
    py=[sys.executable,"-B","-X","utf8"]
    cmds=[
        ["tools/run_m45_v5_native.py","art","--ids","Q09-A"],
        ["tools/run_m45_v5_native.py","window","--ids","Q08-A"],
        ["tools/run_m45_v5_qa.py","wave","--ids","Q14-C","--chunk","1"],
        ["tools/play_m45.py","Q25-C","--battle","--outpost-policy","--qualify"],
        ["tools/run_m45_v5_native.py","art","--ids","Q01-A"],
        ["tools/run_m45_v5_qa.py","growth_edges"],
        ["tools/check_m45_v5_engine_gate.py"],
        ["tools/run_m45_v5_native.py","window","--ids","Q09-A","Q13-A","Q18-A","Q25-C","Q30-A","Q20-A","Q21-A"],
        ["tools/run_m45_v5_qa.py","budget","--ids","Q09-A","Q13-A","Q14-C","Q18-A","Q20-A","Q30-A","--chunk","2"],
        ["tools/run_m45_v5_qa.py","budget","--ids","Q14-C","--subset","food"],
        ["tools/run_m45_v5_qa.py","budget","--ids","Q14-C","--subset","evo"],
        ["tools/run_m45_v5_qa.py","budget","--ids","Q09-A","--subset","credit"],
        ["tools/run_m45_v5_qa.py","challenge","--chunk","2"],
        ["tools/run_m45_v5_qa.py","wave","--ids","Q09-A","Q12-A","Q21-A","--chunk","1"],
        ["tools/run_m45_v5_qa.py","qualification","--chunk","4"],
        ["tools/run_m45_v5_qa.py","mechanic","--chunk","2"],
        ["tools/run_m45_v5_qa.py","roster","--chunk","2"],
    ]
    # The six performance passes are separately started only after other work on the host is quiescent.
    idx=[]
    for i,args in enumerate(cmds):
        if not opt.start_at<=i<=opt.end_at:continue
        print("START",i,args,flush=True);log=out/(str(i)+".log")
        with log.open("wb") as f:p=subprocess.run(py+args,stdout=f,stderr=subprocess.STDOUT,cwd=ROOT)
        rec={"index":i,"args":args,"log":log.relative_to(ROOT).as_posix(),"rc":p.returncode};idx.append(rec);save(out/"index.json",idx)
        if p.returncode:raise RuntimeError(f"Stopped with evidence: {log}")
        if not play_m3.idle():raise RuntimeError(f"Godot still alive after {args}")
        subprocess.run(py+["tools/index_m45_v5_qa.py"],cwd=ROOT,check=True)
        print("PASS",i,flush=True)
if __name__=="__main__":main()
