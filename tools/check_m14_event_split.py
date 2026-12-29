"""Short, two-process, strictly serial, fresh-sandbox player event qualification."""
import json,uuid,sys,hashlib
from pathlib import Path
import play_m14 as P
from studio_guard import desktop_lock,run_guarded
from check_assets import engine_errors

def run(kind):
    budget={"events":45,"startup":60}[kind]
    d=P.clean(P.R/"tmp/checks"/("m14-"+kind+"-"+uuid.uuid4().hex))
    d.mkdir(parents=True)
    env=P.isolated(d);env["GG_M14_EVIDENCE"]=str(d)
    cmd=[P.engine(),"--headless","--path",str(P.PROJECT),"--log-file",str(d/"godot.log")]
    cmd+=["--script","res://tests/m14_event_split_probe.gd"] if kind=="events" else [P.SCENE,"--quit-after","45"]
    cmd+=["--","--test-user"]
    P.write_json(d/"invocation.json",{"argv":cmd,"dirs":{k:env[k] for k in ("APPDATA","LOCALAPPDATA","TEMP","TMP")},"scope":"source/headless - not human, window or independent PCK"})
    print(d,flush=True)
    with desktop_lock():
        if not P.idle():raise RuntimeError("Godot is running; stop")
        rc=run_guarded(cmd,env=env,logfile=d/"engine.log",timeout=budget,cwd=P.PROJECT)
        if not P.idle():raise RuntimeError("Godot did not exit; stop")
    errs,notes=engine_errors((d/"engine.log").read_text("utf8",errors="replace")+((d/"godot.log").read_text("utf8",errors="replace") if (d/"godot.log").exists() else ""))
    data=P.read(d/"events.json") if (d/"events.json").exists() else {}
    saves=[str(p.relative_to(d)) for p in d.rglob("state.a")]
    ok=not rc and not errs and not notes and (data.get("ok") and data.get("assertions",0)>200 if kind=="events" else bool(saves))
    out=dict(ok=bool(ok),exit=rc,errors=errs,environment=notes,receipt=data,save_files=saves,exited=True)
    P.write_json(d/"verdict.json",out)
    print(json.dumps(out,ensure_ascii=False))
    return 0 if ok else 1
if __name__=="__main__":raise SystemExit(run(sys.argv[1]))
