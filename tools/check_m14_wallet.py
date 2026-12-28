"""Real GDScript economy fixture. Never uses a normal user save or player slot."""
from pathlib import Path
import argparse, json, uuid
import play_m14 as play
from check_assets import engine_errors
from studio_guard import desktop_lock, run_guarded

def run(probe="wallet"):
    script={"wallet":"m14_wallet_probe","card":"m14_card_probe"}[probe]
    root=play.clean(play.R/"tmp/checks"/("m14-"+probe+"-"+uuid.uuid4().hex)); root.mkdir(parents=True)
    env=play.isolated(root); env["GG_M14_EVIDENCE"]=str(root)
    cmd=[play.engine(),"--headless","--path",str(play.PROJECT),"--log-file",str(root/"godot.log"),"--script","res://tests/"+script+".gd","--","--test-user"]
    play.write_json(root/"invocation.json",{"kind":"controlled Godot business API","script":script,"argv":cmd,"isolation":{k:env[k] for k in ("APPDATA","LOCALAPPDATA","TEMP","TMP")}})
    print(str(root),flush=True)
    with desktop_lock():
        if not play.idle():raise RuntimeError("another Godot already running")
        code=run_guarded(cmd,env=env,logfile=root/"engine.log",timeout=100,cwd=play.PROJECT)
        if not play.idle():raise RuntimeError("Godot did not exit; stop")
    errors,environment_errors=engine_errors((root/"engine.log").read_text("utf8",errors="replace")+((root/"godot.log").read_text("utf8",errors="replace") if (root/"godot.log").exists() else ""))
    evidence=root/(probe+".json")
    passed=evidence.is_file() and not json.loads(evidence.read_text("utf8")).get("failures",["missing failures"])
    play.write_json(root/"exit.json",{"exit":code,"engine_errors":errors,"environment_errors":environment_errors,"business_assertions_ok":passed})
    print("exit",code,"errors",len(errors)+len(environment_errors),"assertions",passed);return int(bool(code or errors or environment_errors or not passed))
if __name__=="__main__":
    p=argparse.ArgumentParser();p.add_argument("probe",choices=("wallet","card"),nargs="?",default="wallet")
    raise SystemExit(run(p.parse_args().probe))
