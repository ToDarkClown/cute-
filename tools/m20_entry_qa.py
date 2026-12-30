"""M20 source and retired-S5 checks; test accounts only. Run without another engine."""
from __future__ import annotations
import argparse,datetime,hashlib,json,os,uuid
from pathlib import Path
from check_assets import engine_errors
from m20_source_gate import preflight,verify_live,verify_controlled,sha,ROOT,GAME
import play_m14 as helpers
from play_level import idle
import run_s5_runtime as engine
from studio_guard import desktop_lock,run_guarded

def dump(path,data):
    path.write_text(json.dumps(data,ensure_ascii=False,indent=2)+"\n",encoding="utf8")
def need(ok,msg):
    if not ok:raise ValueError(msg)
def manual_entry_smoke(case,out):
    import play_level as level,workbench_formal as wb
    fresh=case=="fresh-command";workbench=case=="workbench-command"
    gid="G001" if fresh else "G143"
    runtime=helpers.clean(ROOT/"tmp/checks"/("isolated-level-"+uuid.uuid4().hex))
    runtime.mkdir(parents=True,exist_ok=False)
    if workbench:
        env=wb.environment(runtime)
        options=wb.preview_options({"level":gid,"mode":"main","unlock":"progress"})
        command=wb.command(helpers.engine(),GAME,runtime,options)
        # Real workbench control channel. It processes this only after the app is ready.
        dump(runtime/"command.json",{"id":"m20-verified-exit","action":"close"})
    else:
        env=helpers.isolated(runtime)
        for k in list(env):
            if k.startswith(("GG_M15_","M15_")):env.pop(k)
        if not fresh:env["GG_M15_DEV_LEVEL"]=gid
        command=level.command(helpers.engine(),runtime,fresh)
    # Only a newly created disposable fixture is ever seeded. Product commands
    # themselves show normal terms on a fresh account and never fake acceptance.
    appdata=Path(env["APPDATA"]);userdir=helpers.clean(appdata/"GardenGuard")
    userdir.mkdir(exist_ok=False)
    (userdir/"audio_terms.sha256").write_text(hashlib.sha256((GAME/"data/opentracks_terms.txt").read_text("utf-8-sig").strip().encode()).hexdigest(),encoding="ascii")
    command[1:1]=["--headless","--quit-after","300","--max-fps","60"]
    permitted_scope="formal-default" if fresh else "controlled-workbench" if workbench else "controlled-level"
    with desktop_lock():
        need(idle(),"Another process before launch.")
        code=run_guarded(command,env=env,logfile=out/"engine.log",timeout=40,cwd=GAME)
    errors,notes=engine_errors((out/"engine.log").read_text("utf8"))
    need(code==0 and not errors and idle(),"Failed entry/process exit: "+str([code,errors]))
    witness_path=appdata.parent/"m20-source.json"
    r=json.loads(witness_path.read_bytes());dump(out/"witness.json",r)
    need(r["gid"]==gid,"Wrong selected GID")
    if fresh:need(verify_live(r),"Wrong formal root")
    else:
        need(verify_controlled(r,permitted_scope),"Wrong controlled root")
        try:verify_live(r)
        except ValueError:pass
        else:raise ValueError("Controlled entry certified as a default process")
    if workbench:
        w=json.loads((runtime/"report.json").read_bytes());dump(out/"workbench.json",w)
        need(w.get("ready") and w["actual"]["level"]==gid and w["actual"]["candidate_id"]==r["candidate_id"] and w["revision"]=="signed-player","Workbench actual result mismatch")
    return {"ok":True,"case":case,"scope":permitted_scope,"real_command":command,"gid":gid,"pad_count":r["pad_count"],"project_default":r["default_scene"],"actual_scene":r["scene"],"runtime":str(runtime),"classification":"headless automated command smoke with explicit synthetic prior terms; not interactive mouse play or personal account","processes_zero":True,"engine_notes":notes}
def run(case,out):
    need(idle(),"Another Godot instance exists, not starting.")
    configured=preflight()
    if case.endswith("-command"):return manual_entry_smoke(case,out)
    if case in {"formal","legacy-component"}:
        os.environ["GARDEN_GUARD_REPORT_DIR"]=str(out)
        engine.GODOT=helpers.engine()
        test="m20_source_probe" if case=="formal" else "m45_v5_original_entry_probe"
        runtime=engine.run(test,visible=(case=="formal"),timeout=90)
        report=json.loads((out/(test+".json")).read_bytes())
        need(report["complete"] is True and not report["failures"],"Native report did not pass")
        if case=="formal":
            need(verify_live(report["provenance"]), "Not current formal build")
            need(all(report["rejected"][n]["ok"] is False for n in ("legacy","forged")),"Negative source gate did not reject")
            image=out/"formal-native.png"
            need(image.is_file() and image.stat().st_size>4096,"No actual viewport frame")
            data={"classification":"formal-default; native; controlled previously-consented test account", "map":report["provenance"]["gid"],"actual_pads":report["provenance"]["pad_count"],"checked":len(report["checks"]),"image_sha256":sha(image)}
        else:
            need("M20_LEGACY_COMPONENT" in (out/(test+".engine.log")).read_text("utf8"),"Historical isolation wrapper was not used")
            need(report["entry"]=="res://scenes/garden_guard/app.tscn" and report["model"].endswith("/s5_model.gd"),"Mismatched historical fixture")
            data={"classification":"isolated historical S5 positive control only","first_enemy":report["first_enemy"],"paid_foot":report["paid_foot"]}
    else:
        runtime=helpers.clean(ROOT/"tmp/checks"/("m20-old-refusal-"+uuid.uuid4().hex))
        runtime.mkdir(parents=True,exist_ok=False);env=helpers.isolated(runtime)
        command=[helpers.engine(),"--headless","--path",str(GAME),"res://scenes/garden_guard/app.tscn","--","--test-user","--preview"]
        with desktop_lock():
            need(idle(),"Another Godot before launch")
            code=run_guarded(command,env=env,logfile=out/"old-rejected.log",timeout=60,cwd=GAME)
        logs=(out/"old-rejected.log").read_text("utf8");errors,notes=engine_errors(logs)
        need(code==78 and "M20_RETIRED_SCENE:" in logs and not errors and "M20_LEGACY_COMPONENT:" not in logs,"Expected explicit retired-scene refusal")
        written=sorted(p.relative_to(runtime).as_posix() for p in runtime.rglob("*") if p.is_file())
        need(not any("test_garden_guard" in p.lower() or "/players/" in p.lower() or Path(p).name in {"state.a","state.b"} for p in written),"Unexpected old gameplay/profile writes")
        data={"classification":"actual headless direct retired scene; explicit refusal expected","code":code,"disposable_files":written,"notes":notes}
    need(idle(),"Engine did not exit cleanly")
    return {"ok":True,"test":case,"runtime":str(runtime),"configured":configured,"processes_zero":True,**data}
def main():
    ap=argparse.ArgumentParser(description=__doc__)
    ap.add_argument("case",choices=("formal","legacy-reject","legacy-component","fresh-command","level-command","workbench-command"))
    args=ap.parse_args()
    out=ROOT/"design/garden-guard/m20/evidence"/("entry-"+args.case+"-"+datetime.datetime.now().strftime("%Y%m%d-%H%M%S")+"-"+uuid.uuid4().hex[:6])
    out.mkdir(parents=True,exist_ok=False)
    try:result=run(args.case,out)
    except Exception as e:
        dump(out/"verdict.json",{"ok":False,"test":args.case,"error":str(e),"processes_zero":idle()})
        raise
    dump(out/"verdict.json",result);print(out,flush=True)
if __name__=="__main__":main()
