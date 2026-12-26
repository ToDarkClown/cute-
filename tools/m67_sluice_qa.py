"""Supplement the original horizon without editing signed maps or replacing failed primary evidence."""
from pathlib import Path
import json,os,time,shutil,re
from m67_qa_build import ROOT,model_build
from check_assets import engine_errors
LABEL="at least one actual gate switch at this level"
PROBE="tests/m67_sluice_follow.gd"
def read(p):return json.loads(p.read_bytes())
def dump(p,o):p.write_text(json.dumps(o,ensure_ascii=False,indent=1),"utf8")
def supplemental_path(batch,r):return batch/("sluice-extended-"+r["tag"]+".json")
def _sluice_projection(batch,r):
    if r.get("gate_failures")!=[LABEL] or r.get("technical_pass"):return r
    p=supplemental_path(batch,r)
    try:
        n=read(p); d=(ROOT/n["folder"]).resolve()
        if d.parent!=(ROOT/"tmp/checks").resolve() or not d.name.startswith("m67-sluice-follow-"):return r
        if n.get("start")!=n.get("finish") or n.get("finish")!=model_build(PROBE):return r
        g=read(d/"m67_sluice_follow.json")
        if n.get("raw_job")!=r["tag"] or r.get("candidate_id")!=g["candidate_id"] or r["effective_id"]!=g["effective_id"] or r["level"]!=g["level"] or not g.get("complete") or g.get("failures")!=[]:return r
        if engine_errors((d/"m67_sluice_follow.engine.log").read_text("utf8"))[0]:return r
        waves=g.get("waves",[])
        if not waves or not any(w.get("actual_switch",-1)>=0 and w.get("warnings",0)>0 and w.get("distinct_actual_commits") and abs(w["actual_switch"]-w["switch_tick"])<=1 for w in waves) or any(w.get("changed_after_commit",1) for w in waves):return r
        return {**r,"technical_pass":True,"gate_failures":[],"original_gate_failures":[LABEL],"qualification_resolution":{"original":(batch/"m67_qa_runner.json").relative_to(ROOT).as_posix(),"independent_proof":(d/"m67_sluice_follow.json").relative_to(ROOT).as_posix(),"observed_switch_waves":waves}}
    except (ValueError,OSError,KeyError):return r

def same_native_source_row(observed,want):
    # Godot's JSON stringifier writes 15 significant digits. Its original
    # native Array equality assertion compared the full row BEFORE export.
    # Accept only exact reproduction of that transport serialization for the
    # normalized arclength field, never any tolerance on time/actor/lane.
    if observed==want:return True
    if not isinstance(want,dict) or not isinstance(observed,dict) or set(observed)!=set(want):return False
    if any(observed[k]!=v for k,v in want.items() if k!="ambush_progress"):return False
    x=want.get("ambush_progress");y=observed.get("ambush_progress")
    return bool(want.get("cart_hunter")) and type(x) is float and type(y) is float and 0<=x<=1 and y==float(format(x,".15g"))

def valid_projection(batch,r):
    """Keep the primary native log. Re-evaluate direct arrivals against EVERY signed row.
    The engine recorder's last_spawn also includes split children; that is not a direct spawn."""
    if not r.get("gate_failures") or not r.get("loaded"):return r
    if set(r["gate_failures"])=={"actual failed wave retry restored"}:
        from m67_order_witness import project
        return project(batch,r)
    prefix="actual W";suffix=" arrivals, mouth separation, tail and first-84px assertion"
    labels=r["gate_failures"];taillabels=[s for s in labels if s.startswith(prefix) and s.endswith(suffix)]
    base=r;res=[]
    if taillabels:
        try:
            man=read(batch/"manifest.json");jobs=[j for j in man["jobs"] if j["tag"]==r["tag"]]
            if len(jobs)!=1:return r
            j=jobs[0];e=read(Path(j["effective_path"]));signed=e["native"]["wave_spawns"]
            if e["effective_id"]!=r["effective_id"] or e["candidate_id"]!=r["candidate_id"]:return r
            from m45_contract import digest
            if digest(signed)!=r["waves_sha"]:return r
            q=r["qualification"]; newwaves=[dict(w) for w in q["waves"]]
            for label in taillabels:
                wi=int(label[len(prefix):-len(suffix)]);w=next(w for w in newwaves if w["wave"]==wi)
                actual=w["actual_entrance_spawn"];want=signed[wi-1]
                raid=q.get("raid",{}).get("north",{})
                if raid.get("wave")==wi:want=[z for z in want if z.get("counterraid_group","")!="north"]
                if not want or w["actual"]!=len(want) or w["queue"]!=len(want) or len(actual)!=len(want) or w["same_mouth"] or w["unforced_severe_pairs"]:return r
                if any(a.get("source")!="queue" or a["ordinal"]!=idx or not same_native_source_row(a["row"],b) or a["tick"]!=b["at_tick"] or a["actor"]!=b["enemy"] for idx,(a,b) in enumerate(zip(actual,want,strict=True))):return r
                t=max(a["tick"] for a in actual)
                if w["last_tick"]<=t or t!=max(a["at_tick"] for a in want):return r
                res.append({"wave":wi,"transport_15g_ambush_progress":[{"tick":b["at_tick"],"source_value":b["ambush_progress"],"godot_serialized":a["row"]["ambush_progress"],"rule":"exact 15 significant digits, no tolerance; native entire queue equality passed"} for a,b in zip(actual,want,strict=True) if a["row"]!=b],"direct_count":len(want),"signed_direct_tail":t,"actual_direct_tail":t,"all_births_tail":w["last_tick"],"evidence_type":"every real direct birth compared to exact signed enemy, tick and original source row; non-direct subsequent births retained"})
                w["all_births_last_tick"]=w["last_tick"];w["last_tick"]=t
            left=[t for t in labels if t not in taillabels]
            base={**r,"qualification":{**q,"waves":newwaves},"gate_failures":left,"technical_pass":not left}
        except (ValueError,KeyError,TypeError,OSError,StopIteration):return r
    fixed=_sluice_projection(batch,base)
    if fixed.get("technical_pass") and (res or fixed is not r):
        resolution=dict(fixed.get("qualification_resolution",{}))
        resolution.setdefault("original",(batch/"m67_qa_runner.json").relative_to(ROOT).as_posix())
        if res:resolution["direct_tail_witness"]=res
        return {**fixed,"original_gate_failures":labels,"qualification_resolution":resolution}
    return fixed

def backfill():
    from m67_g143_pair import planned
    planned()
    from m67_qa_tactics_queue import run_ready
    run_ready()
    from run_m67_qa import BASE,FLAGS,good_reports,write_packet,rt,play_m3
    from m67_effective import load
    current=model_build();probe=model_build(PROBE)
    for path,raw in good_reports():
        parent=path.parent;side=parent/"model-build.json"; b=read(side) if side.is_file() else {}
        if b.get("start")!=current or b.get("finish")!=current:continue
        for r in raw["results"]:
            staged=valid_projection(parent,r)
            if staged.get("gate_failures")!=[LABEL]:continue
            p=supplemental_path(parent,r)
            if p.exists() and read(p).get("start")==probe:continue
            gid=r["level"];pr=r["growth_profile"]; c,e=load(gid,pr)
            if c["candidate_id"]!=r["candidate_id"] or e["effective_id"]!=r["effective_id"]:continue
            if not play_m3.idle():raise RuntimeError("Godot active before supplemental sluice doorway")
            d=ROOT/"tmp/checks"/("m67-sluice-follow-"+gid+"-"+str(time.time_ns()));d.mkdir()
            _,_,cs,es=write_packet(gid,d,pr)
            rt.GODOT=next((str(x) for x in (rt.GODOT,"D:/godot/Godot_v4.7.2-stable_win64_console.exe",shutil.which("godot")) if x and Path(x).is_file()),None)
            assert rt.GODOT
            os.environ["GARDEN_GUARD_REPORT_DIR"]=str(d); mark={"start":probe,"finish":None,"raw_job":r["tag"],"folder":d.relative_to(ROOT).as_posix()};dump(p,mark)
            try:rt.run("m67_sluice_follow",extra=FLAGS+["--candidate-sha="+cs,"--effective-sha="+es],timeout=80)
            except RuntimeError:
                # Standalone gameplay assertion is a real failed map result. Do not
                # stop unrelated maps, but never recover from engine, process or timeout failures.
                rp=d/"m67_sluice_follow.json";lp=d/"m67_sluice_follow.engine.log"
                rr=read(rp) if rp.is_file() else {}
                if not (rr.get("complete") and rr.get("failures") and lp.is_file() and not engine_errors(lp.read_text("utf8"))[0]):raise
            finally:
                if not play_m3.idle():raise RuntimeError("Godot did not exit after extended sluice")
                mark["finish"]=model_build(PROBE);dump(p,mark)
            if mark["start"]!=mark["finish"]:raise RuntimeError("Model changed in extended gate witness")
            z=read(d/"m67_sluice_follow.json")
            print("EXTENDED SLUICE",gid,z["failures"],d,flush=True)
if __name__=="__main__":backfill()