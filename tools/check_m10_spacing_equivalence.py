"""Strict gameplay-equivalence reader for two already-produced M10 receipts.
No Godot, no rerun, no changing prior evidence. Compare same spacing arm.
"""
import argparse,json
from pathlib import Path
def read(p):return json.loads(Path(p).read_bytes())
def normalize_spacing(x):
    v=dict(x)
    # Diagnostic text changed after the separately documented boss alpha table.
    v.pop("method",None)
    # Mission-local dictionary keys may include mission ids. Compare actual
    # recorded wave number and payload, not incidental generated identifiers.
    if isinstance(v.get("waves"),dict):v["waves"]=sorted(v["waves"].values(),key=lambda w:w["wave"])
    return v
def equal(a,b,path,failures):
    if type(a)!=type(b):failures.append((path,"type",str(a)[:120],str(b)[:120]));return
    if isinstance(a,dict):
        if set(a)!=set(b):failures.append((path,"keys",str(set(a)-set(b)),str(set(b)-set(a))))
        for k in a.keys()&b.keys():equal(a[k],b[k],f"{path}/{k}",failures)
    elif isinstance(a,list):
        if len(a)!=len(b):failures.append((path,"length",len(a),len(b)))
        for i,(x,y) in enumerate(zip(a,b)):equal(x,y,f"{path}/{i}",failures)
    elif a!=b:failures.append((path,"value",a,b))
def normal(path):
    idx=read(path);out={}
    assert idx["completed_jobs"]==idx["total_jobs"],path
    for folder in idx["folders"]:
        packet=read(Path(folder)/"m10_qa_runner.json")
        assert packet["complete"] and not packet["failures"],folder
        for row in packet["results"]:
            assert not row["gate_failures"],(folder,row["level"])
            r=row.get("result")
            if not r:continue
            key=(row["level"],row["profile"],row["policy"],row["roster"],row["old_spacing"],row["early_dual"])
            r=dict(r);r["m10_spacing"]=normalize_spacing(r["m10_spacing"])
            out[key]=r
    return out,idx["source"]
def controlled(path):
    packet=read(path);assert not packet["failures"]
    out={}
    for r in packet["runs"]:
        r=dict(r);r["receipt"]=normalize_spacing(r["receipt"]);out[(r["level"],r["mode"],r["spacing"])]=r
    return out
def main():
    p=argparse.ArgumentParser();p.add_argument("prior");p.add_argument("after");p.add_argument("--controlled",action="store_true")
    p.add_argument("--ids",nargs="+");a=p.parse_args()
    if a.controlled: first,last=controlled(a.prior),controlled(a.after);sources={}
    else:
        first,src=normal(a.prior);last,dst=normal(a.after);sources={"prior_model":src,"after_model":dst}
    common=sorted(first.keys()&last.keys())
    if a.ids:
        common=[k for k in common if k[0] in a.ids]
        assert set(k[0] for k in common)==set(a.ids),(a.ids,common)
    if not common:raise SystemExit("no identical signed arm/level/policy matches")
    if a.controlled:assert set(first)==set(last)
    failures=[]
    for k in common:equal(first[k],last[k],str(k),failures)
    print(json.dumps({"scope":"exact actual gameplay and measurement payload equivalence; not wall-clock perf",
        "matched":common,"differences":len(failures),"examples":failures[:20],**sources},ensure_ascii=False))
    return bool(failures)
if __name__=="__main__":raise SystemExit(main())

