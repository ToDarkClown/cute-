"""A single, bounded, source-only native import with a fresh profile. No export or real save."""
import argparse, datetime, json, os, sys, uuid
from pathlib import Path
import m21_player_delta as p
from check_assets import engine_errors
from m21_joint_acceptance import godot_idle, env_for
from studio_guard import desktop_lock, native_engine, run_guarded
from m20_source_gate import preflight

def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot",type=Path,default=Path("D:/godot/Godot_v4.7.2-stable_win64_console.exe"))
    parser.add_argument("--shared-first",action="store_true",help="Explicit partial import: 80 SKU/warehouse + one honor image; never includes gift")
    a=parser.parse_args();games=p.ROOT/"game";pics,_=p.expected(p.ROOT);code=p.CODE
    if a.shared_first:
        allowed,_=p.historical_art(p.ROOT);pics=set(allowed)|{p.HONOR}
        code={p.m20.PREFIX+"m21/honor_materials.gd"}
    sources={n:p.sha(p.regular(games,n)) for n in sorted(pics|code)}
    # Must not sign or auto-create expected images. Metadata and CTEX are produced by the real importer.
    if a.shared_first:
        evidence="design/garden-guard/m21/art_source/shared-first-origins.json"
        authority=p.audit_rows(p.ROOT,pics,p.read(p.ROOT,evidence))
    else:
        authority=p.audited_art(p.ROOT)
    if set(authority)!=pics or any(sources[n]!=h for n,h in authority.items()):raise ValueError("Missing reviewed art origin")
    eng=Path(native_engine(a.godot.resolve()))
    run=p.ROOT/"design/garden-guard/m21/evidence"/("import-"+datetime.datetime.now().strftime("%Y%m%d-%H%M%S-")+uuid.uuid4().hex[:8])
    with desktop_lock():
        if not godot_idle():raise RuntimeError("Another game/editor is running. Import not started.")
        run.mkdir(exist_ok=False,parents=True)
        env,dirs=env_for(run,"import",eng)
        cmd=[str(eng),"--headless","--editor","--path",str(games),"--import","--log-file",str(run/"godot.log"),"--","--test-user"]
        info={"schema":"gg.m21.native-import/1","source":preflight(),"command":cmd,
              "dirs":dirs,"inputs_before":sources,"partial_81":a.shared_first,"scope":"Source editor import only; no player or gameplay claim.",
              "exit_before":True,"passed":False}
        def save(): (run/"receipt.json").write_text(json.dumps(info,indent=2,ensure_ascii=False)+"\n","utf8")
        save()
        try:
            info["code"]=run_guarded(cmd,env=env,cwd=p.ROOT,logfile=run/"engine.log",timeout=135,import_idle=65)
            info["errors"],info["notes"]=engine_errors((run/"engine.log").read_text("utf8",errors="replace"))
            info["exited"]=godot_idle()
            if info["code"] or info["errors"] or not info["exited"]:raise RuntimeError("Native import not clean; preserve log")
            info["products"]={n:dict(zip(("path","sha256"),p.native_texture(games,n))) for n in sorted(pics)}
            info["inputs_after"]={n:p.sha(p.regular(games,n)) for n in sources}
            info["input_drift"]=info["inputs_after"]!=sources
            if info["input_drift"]:raise RuntimeError("Sources changed while importer ran; not final evidence")
            info["uid_inputs"]={n+".uid":p.sha(p.regular(games,n+".uid")) for n in code}
            info["passed"]=True
        except BaseException as error:
            info["exception"]=str(error)
            info["exited"]=godot_idle()
            raise
        finally:
            save()
            print(run,flush=True)
    return 0
if __name__=="__main__":sys.exit(main())

