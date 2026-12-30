"""Short native sidebar checks: one engine, fresh four sibling dirs, no real profile."""
import argparse,hashlib,sys,uuid
from pathlib import Path
import play_m14 as P
from studio_guard import desktop_lock,run_guarded
from check_assets import engine_errors
def main():
    a=argparse.ArgumentParser(description=__doc__);a.add_argument("--before",action="store_true");a.add_argument("--level",choices=("G001","G003","G143","G291"),default="G001");a.add_argument("--m16r-crowd",action="store_true");q=a.parse_args()
    if q.m16r_crowd and (q.before or q.level!="G143"):raise SystemExit("--m16r-crowd requires G143 after")
    if q.before:
        source_hashes={"scripts/garden_guard/s5_main_view.gd":"64f12ff0211a19e50e3a57ac21245e4fc3f5666732e68b945b7e2f54f6873a03","tests/m3_map_view.gd":"dc0d851510da6ca13a824f3acf532640e56e9135f4eea3167fc3db29ec19a56f"}
        if q.level!="G001" or any(hashlib.sha256((P.PROJECT/k).read_bytes().replace(b"\r\n",b"\n")).hexdigest()!=v for k,v in source_hashes.items()):
            raise SystemExit("Historical baseline only: do not run --before on the revised tree. Read the archived before-G001 measurements and native screenshots.")
    if not P.idle():raise RuntimeError("A game or editor is active")
    root=P.clean(P.R/"tmp/checks"/("m15-sidebar-"+uuid.uuid4().hex));root.mkdir(parents=True)
    env=P.isolated(root)
    if q.before:env.update(GG_M14_PROFILE_ROOT=str(P.new_slot()),GG_M14_SLOT="main")
    for k in list(env):
        if k.startswith("GG_M15_"):env.pop(k,None)
    if not q.before:
        testroot=Path(env["APPDATA"])/"GardenGuard"
        testroot.mkdir()
        text=(P.PROJECT/"data/opentracks_terms.txt").read_text("utf-8-sig").strip()
        (testroot/"audio_terms.sha256").write_text(hashlib.sha256(text.encode("utf8")).hexdigest(),"ascii")
        if q.level!="G001":env["GG_M15_DEV_LEVEL"]=q.level
    env["GG_M15_LAYOUT_EVIDENCE"]=str(root)
    env["GG_M15_LAYOUT_LEVEL"]=q.level
    cmd=[P.engine(),"--path",str(P.PROJECT),"--log-file",str(root/"godot.log"),"--script","res://tests/m15_sidebar_probe.gd","--","--test-user"]+(["--m15-sidebar-before"] if q.before else [])+(["--m16r-crowd"] if q.m16r_crowd else [])
    P.write_json(root/"input.json",{"cmd":cmd,"four_dirs":{k:env[k] for k in ("APPDATA","LOCALAPPDATA","TEMP","TMP")}})
    print(root,flush=True)
    with desktop_lock():
        if not P.idle():raise RuntimeError("A game or editor is active")
        rc=run_guarded(cmd,env=env,logfile=root/"engine.log",timeout=140,cwd=P.PROJECT)
        if not P.idle():raise RuntimeError("Game did not exit cleanly; stop")
    errors,notes=engine_errors((root/"engine.log").read_text("utf8",errors="replace")+((root/"godot.log").read_text("utf8",errors="replace") if (root/"godot.log").exists() else ""))
    out=P.read(root/"layout.json") if (root/"layout.json").exists() else {}
    P.write_json(root/"verdict.json",{"exit":rc,"errors":errors,"notes":notes,"records":len(out.get("records",[])),"layout_errors":out.get("errors",["missing output"])})
    return 0 if rc==0 and not errors and out.get("records") and not out.get("errors") else 1
if __name__=="__main__":sys.exit(main())
