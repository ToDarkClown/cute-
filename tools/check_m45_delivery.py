"""Fresh serial real-engine validation for the nine frozen candidates. No generation or approval by score."""
import argparse, hashlib, json, os, subprocess, sys, time
from pathlib import Path
from play_m3 import idle
from run_s5_runtime import ROOT
from m45_contract import verify

def main():
    ap=argparse.ArgumentParser()
    ap.add_argument("suite",choices=["models","visual","tour","dense"])
    ap.add_argument("ids",nargs="*")
    a=ap.parse_args()
    src=ROOT/"game/tests/m45_frozen"
    table=json.loads((src/"index.json").read_bytes())
    wanted=set(x.upper() for x in a.ids)
    jobs=[]
    for brief in ("Q01","Q02","Q03"):
        cols=table["briefs"][brief]
        for code in cols["top"]:
            if wanted and code not in wanted and brief not in wanted:continue
            recom=code==cols["recommended"]
            checks=(["battle" if recom else "build"] if a.suite=="models" else ([a.suite] if a.suite!="visual" else ["tour","dense"]) if recom else [])
            for ch in checks:jobs.append((brief,code,ch))
    if not jobs:raise SystemExit("No matching checks")
    out=ROOT/"tmp/checks"/("m45-delivery-"+a.suite+"-"+str(time.time_ns()))
    out.mkdir(exist_ok=False)
    runs=[]
    print(out,flush=True)
    for brief,code,ch in jobs:
        if not idle():raise SystemExit("Godot session still active; stopped.")
        f=src/table["files"][code];d=json.loads(f.read_bytes());verify(d);sha=hashlib.sha256(f.read_bytes()).hexdigest()
        before={p.name for p in out.parent.glob("m45-"+brief+"-*")}
        cmd=[sys.executable,"-B","-X","utf8",str(ROOT/"tools/play_m45.py"),code]
        cmd+=(["--"+ch,"--qualify"] if ch in ("battle","build") else ["--check",ch])
        logfile=out/f"{code}-{ch}.log"
        with logfile.open("wb") as log:rc=subprocess.run(cmd,cwd=ROOT,stdout=log,stderr=subprocess.STDOUT).returncode
        active=not idle()
        paths=[p for p in out.parent.glob("m45-"+brief+"-*") if p.name not in before]
        p=paths[0] if len(paths)==1 else None
        receipts=list(p.glob("m45_*.json")) if p else []
        r=json.loads(receipts[0].read_bytes()) if len(receipts)==1 else {}
        verified=(bool(r.get("complete")) and not r.get("failures") and p is not None and hashlib.sha256((p/"candidate.json").read_bytes()).hexdigest()==sha)
        row={"id":code,"candidate_id":d["candidate_id"],"sha256":sha,"case":ch,"exit":rc,"idle":not active,"verified":verified,"errors":r.get("failures",[]),"path":p.relative_to(ROOT).as_posix() if p else None}
        runs.append(row)
        (out/"index.json").write_text(json.dumps({"suite":a.suite,"jobs":len(jobs),"runs":runs},indent=2,ensure_ascii=False),encoding="utf8")
        print(code,ch,rc,verified,row["path"],row["errors"],flush=True)
        if active or rc or not verified:return 1
    return 0
if __name__=="__main__":raise SystemExit(main())
