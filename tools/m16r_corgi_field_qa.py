"""M16r: one disposable formal-player model arm; no UI, personal save or music consent."""
import argparse
import json
import uuid
from pathlib import Path
from check_assets import engine_errors
from play_level import idle
from play_m14 import engine, isolated, write_json
from studio_guard import desktop_lock, run_guarded

ROOT = Path(__file__).resolve().parents[1]
def run(mode, gid):
    with desktop_lock():
        if not idle():
            raise RuntimeError("Godot already open; not started")
        dst=ROOT/"tmp/checks"/("m16r-corgi-"+mode+"-"+uuid.uuid4().hex)
        dst.mkdir(parents=True)
        env=isolated(dst)
        env["GG_M16R_EVIDENCE"]=str(dst)
        args=[engine(),"--headless","--path",str(ROOT/"game"),"--accessibility","disabled",
              "--log-file",str(dst/"godot.log"),"--script","res://tests/m16r_corgi_field_qa.gd",
              "--","--test-user","--m67-evolution-evidence","--m16r-check="+mode,"--m16r-gid="+gid]
        write_json(dst/"launch.json",{"mode":mode,"gid":gid,"args":args})
        print(dst,flush=True)
        try:
            rc=run_guarded(args,env=env,logfile=dst/"engine.log",timeout=240,cwd=ROOT/"game")
        except Exception as error:
            write_json(dst/"stopped.json",{"error":str(error),"idle":idle()})
            raise
        p=dst/f"m16r-{mode}.json"
        report=json.loads(p.read_text("utf-8")) if p.exists() else {}
        errors,notes=engine_errors("\n".join(f.read_text("utf-8",errors="replace") for f in dst.glob("*.log")))
        verdict={"ok":bool(report) and rc==0 and idle() and not errors and not report.get("failures"),"exit":rc,
                 "idle":idle(),"checks":len(report.get("checks",[])),"errors":errors,"notes":notes,
                 "failures":report.get("failures",[]),"realized":report.get("run",{}).get("realized_special",{})}
        write_json(dst/"verdict.json",verdict)
        print(verdict,flush=True)
        return int(not verdict["ok"])
if __name__=="__main__":
    cli=argparse.ArgumentParser(description=__doc__)
    cli.add_argument("mode",choices=["words","field","loss","wardrobe"])
    cli.add_argument("--gid",choices=["G134","G227","G291"],default="G134")
    opt=cli.parse_args()
    raise SystemExit(run(opt.mode,opt.gid))
