"""Freeze isolated M67 wave+geometry packets as maps arrive. No formal source mutations."""
from pathlib import Path
from collections import Counter
from hashlib import sha256
import json,argparse
from copy import deepcopy
from m45_contract import ROOT,canonical,digest,seal,verify,data_hashes,checked_cells,site_info
from m67_waves import compose
from m67_reference import reference_for,number
from m45_escort_v4 import build_escort_v4_special
from m45_capacity import tactics
from m45_trial_v4 import effective_base_v4
from m45_wave_capacity import paths
MID=ROOT/"tmp/checks/m67-production/maps"
OUT=ROOT/"game/tests/m67_frozen"
EVIDENCE=ROOT/"tmp/checks/m67-production/waves"
def read(p):return json.loads(p.read_bytes())
def replace_new(path,data):
    temp=path.with_name(path.name+".tmp")
    temp.write_bytes(data);temp.replace(path)
def verify_m67(c):
    # Only introductory G001–3 may omit treasures: the roster has no eligible
    # ranged treasure attacker and every tutorial step must remain reachable.
    if c["id"] not in ("G001","G002","G003"):
        return verify(c)
    assert c["schema"]=="garden-q/1.0" and c["qid"]==c["id"]
    assert c["hashes"]==data_hashes(c) and c["candidate_id"]==c["qid"]+"-"+digest(c["hashes"])[:18]
    g,r,s=c["goal"],c["route"],c["scene"]
    assert g["boxes"]=={} and g.get("box_footprints",{})=={} and g["seals"]==[]
    assert g.get("special")==r.get("special") and not g.get("special")
    free,_=site_info(r,s);used=checked_cells([g["high_cell"]],"tutorial")
    assert used<=free and len(free)>=6
    return True

def settle_escort(c,ref):
    """Keep all 8 real hunters, the full ordinary queue and the 60-tick warning.
    For a folded road, move only the affected wave's ambush beats deterministically;
    never substitute tier 1/2, ordinary mouth units or a shortened road.
    """
    result=build_escort_v4_special(c,ref)
    failed=sorted({e["wave"] for e in result[2] if e["tier"]!=0})
    if not failed:return result
    plan=c["goal"]["special"]
    changes=[]
    for wi in failed:
        marks=sorted([e for e in plan["ambushes"] if e["wave"]==wi],key=lambda e:e["at_tick"])
        for offsets in ((0,12),(0,24),(8,24),(12,32),(24,48),(0,40),(4,52),(24,72),(40,80),(0,80),(32,96),(0,100)):
            trial=deepcopy(c);ts=trial["goal"]["special"];tested=[e for e in ts["ambushes"] if e["wave"]==wi];tested.sort(key=lambda e:e["at_tick"])
            if len(tested)>len(offsets):raise ValueError("M67_ESCORT_UNSUPPORTED_BURST_SIZE")
            for e,d in zip(tested,offsets):
                event=next(t for t in ts["events"] if t.get("kind")=="ambush" and t["wave"]==wi and t["source_index"]==e["source_index"])
                e["at_tick"]+=d;event["tick"]=e["at_tick"]
            trial["wave"]=compose(trial,ref)
            try:projected=build_escort_v4_special(trial,ref)
            except ValueError:continue
            if any(e["tier"]!=0 for e in projected[2] if e["wave"]==wi):continue
            changes.append({"wave":wi,"before":[e["at_tick"] for e in marks],"after":[e["at_tick"] for e in tested],"reason":"tight_fold_warning_distance"})
            c["wave"]=trial["wave"];plan=trial["goal"]["special"];c["goal"]["special"]=plan;result=projected;break
        else:raise ValueError("M67_ESCORT_STRICT_CLEARANCE_INFEASIBLE W"+str(wi))
    if any(e["tier"]!=0 for e in result[2]):raise ValueError("M67_ESCORT_FINAL_CLEARANCE")
    result[0]["timing_repairs"]=changes
    return result

def freeze(middle):
    c=read(middle);ref=reference_for(c["id"],goal=c["goal"]["kind"])
    if c["goal"]["kind"]=="escort":
        # Geometry-only inputs may have station markers but no native encounter list.
        # Reuse the approved 7-wave encounter roles/times; do not reuse Q coordinates.
        # The four-section solver below binds warning, landing and defender feet to THIS path.
        sp=c["goal"]["special"]
        expected=sp.get("ambushes")
        if not expected:
            source=read(ROOT/"game/tests/m45_reference/Q07.json")
            expected=[{"wave":i+1,"source_index":j,"at_tick":r["at_tick"],"enemy":r["enemy"],"lane":0,"progress":r["ambush_progress"]} for i,w in enumerate(source["waves"]) for j,r in enumerate(w["spawns"]) if "ambush_progress" in r]
        if not expected:raise ValueError("M67_ESCORT_MISSING_AUTHORED_ENCOUNTER")
        sp["ambushes"]=expected
        sp["events"]=[e for e in sp["events"] if e.get("kind")!="ambush"]+[{"kind":"ambush","wave":e["wave"],"source_index":e["source_index"],"tick":e["at_tick"],"enemy":e["enemy"],"progress":e["progress"]} for e in expected]
    c["wave"]=compose(c,ref)
    if c["id"] in ("G001","G002","G003"):
        c["goal"]["boxes"]={};c["goal"]["box_footprints"]={};c["goal"]["seals"]=[]
        c["report"]["tutorial_rule"]="未解锁可寻宝远程伙伴；新手只练核心操作，宝物后续开放。"
    if c["goal"]["kind"]=="boss":
        from m67_boss_spacing import fix_if_required,effective_native_boss_config
        sp=c["goal"]["special"]
        sp["boss"]=effective_native_boss_config(c["id"],sp["boss"])
        if fix_if_required(c,ref):c["versions"]["boss_spacing"]="m67.boss-spacing/1"
    if c["goal"]["kind"]=="escort":
        sp,ws,amb=settle_escort(c,ref)
        c["goal"]["special"]=sp
        c["wave"]["waves"]=ws
    # If the geometry already has a four-section escort, compose() rebinds
    # its real ambushes to the newly authored queue, preserving the original
    # station geometry and actual 3-second prewarnings.
    if "special" in c["route"]:
        c["route"]["special"]=c["goal"].get("special",{})
    c["report"]["actual_wave_projection"]={"counts":[len(w["spawns"]) for w in c["wave"]["waves"]],
         "families":[w["family"] for w in c["wave"]["waves"]],"accepted":True,"pressure_scope":"nominal, not actual play","counts_by_enemy":[dict(Counter(r["enemy"] for r in w["spawns"])) for w in c["wave"]["waves"]]}
    c["versions"]["m67_waves"]=c["wave"]["revision"]
    c["versions"]["wave_source_sha256"]=sha256((Path(__file__).parent/"m67_waves.py").read_bytes()).hexdigest()
    c["versions"]["reference_source_sha256"]=sha256((Path(__file__).parent/"m67_reference.py").read_bytes()).hexdigest()
    seal(c);verify_m67(c);return c
def build(lo,hi):
    OUT.mkdir(parents=True,exist_ok=True);EVIDENCE.mkdir(parents=True,exist_ok=True)
    summary=[];failures=[]
    for n in range(lo,hi+1):
        g=f"G{n:03d}";p=MID/(g+".json");dest=OUT/(g+".json")
        if not p.is_file():continue
        try:
            c=freeze(p);buf=canonical(c)
            if dest.exists() and dest.read_bytes()!=buf:
                rev=OUT/"history";rev.mkdir(exist_ok=True)
                old=read(dest);name=rev/(g+"-"+old["candidate_id"]+".json")
                if not name.exists():name.write_bytes(dest.read_bytes())
            if not dest.exists() or dest.read_bytes()!=buf:replace_new(dest,buf)
            summary.append({"id":g,"candidate_id":c["candidate_id"],"source_middle_digest":sha256(p.read_bytes()).hexdigest(),"counts":[len(w["spawns"]) for w in c["wave"]["waves"]],"family":[w["family"] for w in c["wave"]["waves"]],"hp_source":reference_for(g,goal=c["goal"]["kind"])["mechanic_spec"]["hp_multiplier"]})
        except Exception as e:failures.append({"id":g,"reason":str(e),"exception":type(e).__name__})
    files={p.stem:p.name for p in sorted(OUT.glob("G[0-9][0-9][0-9].json"))}
    briefs={}
    for g,title in files.items():
        c=read(OUT/title);briefs[g]={"recommended":g,"top":[g],"source":g,"region":c["brief"]["region"],"candidate_id":c["candidate_id"],"wave_counts":c["report"]["actual_wave_projection"]["counts"]}
    replace_new(OUT/"index.json",canonical({"schema":"m67.frozen/1.0","version":1,"files":files,"briefs":briefs,"size":len(files),"scope":"isolated candidates; no battle success assertion"}))
    replace_new(EVIDENCE/("batch-%03d-%03d.json"%(lo,hi)),canonical({"produced":summary,"failures":failures,"frozen_now":len(files)}))
    print("produced",len(summary),"current frozen",len(files),"failures",failures)
    return failures
if __name__=="__main__":
    p=argparse.ArgumentParser();p.add_argument("--range",type=int,nargs=2,default=[1,300]);args=p.parse_args()
    raise SystemExit(bool(build(*args.range)))
