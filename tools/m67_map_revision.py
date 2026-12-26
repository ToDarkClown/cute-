"""M67 reviewer revisions reuse the actual producer and its hard gates. No production registry mutation."""
from __future__ import annotations
from copy import deepcopy
import json, tempfile
from pathlib import Path
from m67_freeze import freeze, verify_m67 as verify
from m45_contract import canonical, seal, validate_goal, box_cells, digest, stream
from m45_capacity import tactics
from m67_maps import (build_map,geometry_ref,opening_ref,compose_goal,mechanism_gate,GlobalRoadCatalogue)
from m67_waves import compose as compose_waves
import m45_scene
from m67_review import FROZEN,index,checked_path
def revise_map(c,layer,iteration,scratch):
    b=deepcopy(c["brief"]);old_id=c["candidate_id"]
    protected_wave=deepcopy(c["wave"]);protected_route=deepcopy(c["route"])
    if layer=="full":
        allroads=GlobalRoadCatalogue()
        for gid,name in index().get("files",{}).items():
            old=json.loads(checked_path(FROZEN,name).read_bytes());allroads.add(gid,old["route"],old["report"])
        if c["candidate_id"]!=index()["briefs"][c["id"]]["candidate_id"]:allroads.add(c["id"]+"-review-parent",c["route"],c["report"])
        d,rejected=build_map(b,allroads,revision=iteration)
        # Use exactly the production freezer (including real contacts, tutorial and escort exceptions).
        scratch.mkdir(parents=True,exist_ok=True)
        with tempfile.TemporaryDirectory(dir=scratch) as temp:
            path=Path(temp)/"middle.json";path.write_bytes(canonical(d));d=freeze(path)
        if d["route"]["fingerprint"]==c["route"]["fingerprint"]:raise ValueError("No change in full route")
        proof={"generation_rejected":len(rejected),"examples":rejected[:12],"scope":"offline producer; normal battle untested"}
    else:
        d=deepcopy(c);r=d["route"];s=d["scene"];g=d["goal"];seeds=d["seeds"]
        seeds[layer]=stream(b["seed"],b["id"],r["fingerprint"],seeds.get("scene_slot",0),layer,"review",seeds.get(layer,0),iteration)
        raw,v5=geometry_ref(b)
        if layer in ("scene","atmosphere"):
            rr=deepcopy(r);rr["scenery_keep_cells"]=sorted({g["high_cell"],*box_cells(g),*g["seals"],*g.get("tutorial_primary_feet",[])})
            pr=m45_scene.compose(b,rr,seeds,prior=s)
            if layer=="scene":
                if pr.get("edges")!=s.get("edges") or pr.get("atmosphere")!=s.get("atmosphere"):
                    raise ValueError("Scene revision alters protected atmosphere")
                d["scene"]=pr
            else:
                for key in ("atmosphere","ambient","resources","edges","dynamic","weather","ambient_points","atmosphere_seed","environment","environment_seed"):
                    if key in pr:s[key]=pr[key]
        else:
            proposal=compose_goal(b,r,s,seeds,raw)
            if layer=="seal" and proposal["seals"]==g["seals"]:
                if not g["seals"]:raise ValueError("This candidate has no paid foot. No seal added to change difficulty.")
                from m45_seal_v4 import evaluate_seal_candidates
                old=g["seals"]
                # Preserve the original guard flanks, warehouse access, Q13-A natural 62 and all treasure.
                excluded=set(map(int,g.get("seal_audit",{}).get("protected",{})))|set(g.get("outpost",{}).get("guard_feet",[]))|{old[(iteration-1)%len(old)]}
                if r["lineage"].get("parent_q_slot")=="Q13-A":excluded.add(62)
                a=evaluate_seal_candidates(d,raw,"trial_60",exclude=excluded)
                bad=("LOW_ROAD_CONTACT","OUTER_PERIPHERY_GRAZE","SUBSTITUTED_BY_FREE_NEIGHBOR","PROTECTED_FREE")
                alt=[k for k in a["recommended_seals"] if k not in excluded and not any(z.startswith(bad) for z in a["all_evaluated"][k]["reject_reasons"])]
                if len(alt)!=len(old) or set(old)==set(alt):raise ValueError("No equally useful alternative paid position; original kept.")
                proposal["seals"]=alt
                proposal["seal_audit"]={**g["seal_audit"],"installed":alt,"review_alternative":True}
            keys=("boxes","box_footprints") if layer=="treasure" else ("seals","seal_audit")
            for key in keys:
                if key in proposal:g[key]=proposal[key]
        if d["scene"]==c["scene"] and d["goal"]==c["goal"]:raise ValueError("This bounded seed produced no actual change; original retained")
        if layer not in ("scene","atmosphere") and d["scene"]!=c["scene"]:raise ValueError("Nonselected scene drift")
        if d["route"]!=protected_route or d["wave"]!=protected_wave or d["goal"].get("special")!=c["goal"].get("special"):raise ValueError("Scope drift")
        proof={"scope":"layer-only, original gameplay queue retained; new branch must be real tested"}
    r=d["route"];s=d["scene"];g=d["goal"];raw,v5=geometry_ref(b);v5=opening_ref(b,v5)
    if int(d["id"][1:])<=3:
        if layer in ("treasure","seal"):raise ValueError("G001–G003 keep the project-approved teaching area open; treasure/seal reroll not applicable")
        verify(seal(d))
    else:validate_goal(g,r,s)
    rep=tactics(b,tuple(tuple(map(tuple,ln))for ln in r["expanded"]),s,g,v5,d["wave"]["waves"])
    if int(d["id"][1:])<=3:
        rep["pending_until_unlock"]=[x for x in rep["rejects"] if x["code"]=="HUNT"]
        rep["rejects"]=[x for x in rep["rejects"] if x["code"]!="HUNT"]
    if rep["rejects"]:raise ValueError("Tactical geometry rejected: "+str(rep["rejects"]))
    rep["special"]=mechanism_gate(b,r,s,g,v5)
    # Preserve production display records not recalculated by tactics() (e.g. actual queues).
    d["report"]={**d.get("report",{}),**rep}
    if layer!="full":d["report"]["review_tactics_updated"]=True
    d.setdefault("parents",[]).append({"id":old_id,"action":layer,"iteration":iteration})
    d.setdefault("versions",{})["review_revision"]="m67-review/1"
    d=seal(d);verify(d)
    proof["new_candidate_id"]=d["candidate_id"];proof["prior_candidate_id"]=old_id
    return d,proof

