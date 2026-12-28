"""Read-only M13 qualification receipt reconciliation; export a compact durable artifact on request."""
import argparse, hashlib, json
from pathlib import Path
from collections import Counter
ROOT=Path(__file__).resolve().parents[1]
def read(p):return json.loads(p.read_bytes())
def digest(p):return hashlib.sha256(p.read_bytes()).hexdigest()
def audit(p):
    idx=read(p);src=read(p.parent/"source.json")
    if idx["schema"]!="m13.legacy-index/1" or idx["arm"]!="m13" or idx["source_sha"]!=src["sha256"] or idx["done"]!=300 or idx["tasks"]!=300 or idx["failures"]:raise ValueError("wrong identity or incomplete batch")
    catfile=ROOT/"game/data/m13/catalog.json"
    if digest(catfile)!=src["map_catalog_sha"]:raise ValueError("different map registry")
    cat=read(catfile)["maps"]; seen={};sha_rows=[]; gates=0; errors=[]
    for folder in idx["folders"]:
        d=ROOT/folder;proof=d/"m13_candidate_qa_runner.json";data=read(proof);mf=read(d/"manifest.json")
        if not data["complete"] or data["failures"] or len(data["results"])!=len(mf["jobs"]) or mf["source_sha"]!=idx["source_sha"]:raise ValueError(str(d))
        log=(d/"m13_candidate_qa_runner.engine.log").read_text("utf8")
        # Unlike a geometry preview every accepted level had its actual GDScript candidate factory.
        if any(l.lstrip().startswith(("ERROR:","SCRIPT ERROR:")) for l in log.splitlines()):raise ValueError("non-clean native log "+str(d))
        sha_rows.append({"dir":folder,"native_receipt_sha":digest(proof),"manifest_sha":digest(d/"manifest.json"),"engine_log_sha":digest(d/"m13_candidate_qa_runner.engine.log")})
        for spec,row in zip(mf["jobs"],data["results"],strict=True):
            g=row["level"];meta=cat[g];wc=row["wave_counts"]
            if g in seen or not row["technical_pass"] or row["gate_failures"] or row["focus"]!="load":raise ValueError("not unique, clean, load-only: "+g)
            if row["opening"]["model_script"]!="res://scripts/garden_guard/m13/generated/session.gd" or not row["loaded"]:raise ValueError("wrong session for "+g)
            if not (row["candidate_sha"]==spec["candidate_sha"]==meta["map_sha256"] and row["effective_id"]==spec["effective_id"] and row["waves_sha"]==spec["waves_sha"] and row["candidate_id"]==meta["candidate_id"]):raise ValueError("binding disagreement "+g)
            if len(wc)!=meta["waves"] or sum(wc)!=meta["direct_before_choices"] or row["goal"]!=meta["kind"]:raise ValueError("loaded wave/goal projection disagreement "+g)
            if int(g[1:])>=4 and min(wc)<15:errors.append(g)
            gates+=row["assertion_count"]
            seen[g]={"level":g,"id":row["candidate_id"],"map_sha":row["candidate_sha"],"effective_id":row["effective_id"],"wave_table_sha":row["waves_sha"],"goal":row["goal"],"theme":row["theme"],"region":meta["region"],"counts_before_choices":wc,"assertions":row["assertion_count"]}
    if sorted(seen)!=["G%03d"%n for n in range(1,301)] or errors:raise ValueError("coverage/floor incomplete: "+str(errors))
    return {"schema":"m13.qualification/1","scope":"actual candidate first preparation, installed wave table including entries before optional counter-raids; not natural victories or direct spawn observation","source":str(p.resolve().relative_to(ROOT)).replace(chr(92),"/"),"source_sha":idx["source_sha"],"control_prior_model_sha":src["m12_control_build"]["sha256"],"candidate_model_and_probe":src["candidate_and_probe_closure"],"m13_session_sha":src["production_files"]["game/scripts/garden_guard/m13/generated/session.gd"],"native_maps_catalog_sha":src["map_catalog_sha"],"unique_loaded":len(seen),"waves":sum(len(x["counts_before_choices"]) for x in seen.values()),"direct_before_choices":sum(sum(x["counts_before_choices"]) for x in seen.values()),"checks":gates,"kinds":dict(Counter(x["goal"] for x in seen.values())),"regions":dict(Counter(x["region"] for x in seen.values())),"batch_evidence":sha_rows,"levels":list(seen.values())}
if __name__=="__main__":
    p=argparse.ArgumentParser(description=__doc__);p.add_argument("index",type=Path);p.add_argument("--out",type=Path);a=p.parse_args();s=audit(a.index)
    if a.out:
        a.out.parent.mkdir(parents=True,exist_ok=True)
        with a.out.open("x",encoding="utf8") as f:json.dump(s,f,ensure_ascii=False,indent=1)
    print(s["unique_loaded"],s["waves"],s["direct_before_choices"],s["checks"],s["source_sha"])
