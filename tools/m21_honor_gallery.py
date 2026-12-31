"""Native six-page M21 §5.9 evidence in the source-gated campaign. Not a player entry."""
from __future__ import annotations
import argparse,hashlib,json,time
from m20_experience_qa import GAME,ROOT,preflight,fresh,desktop_lock,engine,run_guarded,idle,verify_live,engine_errors,write
def main():
    p=argparse.ArgumentParser()
    p.add_argument("phase",choices=("before","after"))
    p.add_argument("--narrow",action="store_true",help="controlled 1050x700 native window, larger type and reduced motion")
    a=p.parse_args()
    if a.narrow and a.phase!="after":p.error("narrow is an extra post-change test")
    preflight(GAME)
    with desktop_lock():
        env,placeholder=fresh("honor-gallery")
        dest=ROOT/"design/garden-guard/m21/evidence/honor"/(a.phase+("-narrow" if a.narrow else "")+"-"+placeholder.name)
        dest.parent.mkdir(parents=True,exist_ok=True)
        # Only the empty fresh evidence directory returned above is moved. No game data or saves.
        placeholder.rename(dest)
        out=dest/"native.json";log=dest/"engine.log"
        cmd=[engine(),"--path",str(GAME),"--accessibility","disabled","--log-file",str(dest/"godot.log"),"--script","res://tests/m21_honor_gallery.gd","--",str(out),"--test-user","--m19-capture"]
        if a.phase=="after":cmd+=["--m21-extra"]
        if a.narrow:cmd+=["--m21-narrow"]
        scripts={name:hashlib.sha256((GAME/"scripts/garden_guard/m19"/name).read_bytes()).hexdigest() for name in ("honor_book.gd","honor_components.gd","honor_model.gd")}
        start=time.monotonic();code=None;err=""
        try:code=run_guarded(cmd,env=env,logfile=log,timeout=70,cwd=GAME)
        except Exception as e:err=str(e)
        data=json.loads(out.read_bytes()) if out.is_file() else {}
        try:verify_live(data["source"],GAME)
        except Exception as e:err+="; "+str(e)
        fatal,notes=engine_errors(log.read_text("utf8",errors="replace")) if log.exists() else (["no log"],[])
        shotfiles=sorted(x.name for x in dest.glob("pack-honor-*.png"))
        exited=idle()
        ok=code==0 and not fatal and not err and exited and len(shotfiles)==6 and data.get("product_pass") is True
        write(dest/"receipt.json",dict(phase=a.phase,narrow=a.narrow,ok=ok,exit=code,source_sha=scripts,error=err,engine_errors=fatal,notes=notes,seconds=round(time.monotonic()-start,2),exited=exited,frames=shotfiles,roots={k:env[k] for k in ("APPDATA","LOCALAPPDATA","TEMP","TMP")},scope="verified formal default campaign; isolated stub consent hash; genuine displayed profile; viewport input; not independent human QA"))
        print(dest,ok,err,fatal,flush=True)
        return 0 if ok else 1
if __name__=="__main__":raise SystemExit(main())
