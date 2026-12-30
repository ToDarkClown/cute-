"""M20 developer-only formal campaign QA. No arbitrary entry or external save path accepted."""
from __future__ import annotations
import argparse, datetime, hashlib, json, os, shutil, sys, time, uuid
from pathlib import Path
from check_assets import engine_errors
from studio_guard import desktop_lock, native_engine, run_guarded
from play_level import idle
from m20_source_gate import preflight, verify_live
ROOT = Path(__file__).resolve().parents[1]
GAME = ROOT / "game"
EVIDENCE = ROOT / "design/garden-guard/m20/evidence/experience"
TMP = ROOT / "tmp/checks"
FILES = ("state.a", "state.b")
PROBE = "m20_experience_probe"
def write(path, obj):
    path.write_text(json.dumps(obj, ensure_ascii=False, indent=2)+"\n", "utf-8")
def load(path):
    return json.loads(path.read_bytes())
def sha(path):
    with path.open("rb") as f:
        return hashlib.file_digest(f, "sha256").hexdigest()
def safe(path, root):
    if path != path.resolve() or not path.is_relative_to(root.resolve()):
        raise ValueError("Refusing path outside intended workspace: "+str(path))
    return path
def engine():
    p=Path(os.environ.get("GODOT_BIN") or r"D:\godot\Godot_v4.7.2-stable_win64_console.exe")
    if not p.is_file():raise FileNotFoundError(p)
    return native_engine(p)
def fresh(case, seed=None):
    if not idle():raise RuntimeError("Godot already open; do not start another instance")
    tag=uuid.uuid4().hex
    base=safe(TMP/("m20-experience-"+tag),TMP)
    dest=safe(EVIDENCE/(datetime.datetime.now().strftime("%Y%m%d-%H%M%S")+"-"+case+"-"+tag[:8]),EVIDENCE)
    base.mkdir(parents=True,exist_ok=False);dest.mkdir(parents=True,exist_ok=False)
    env={k:v for k,v in os.environ.items() if not k.startswith(("GG_M","M8_","M9_","M10_","M11_","M12_","M13_","M14_","M15_","M16_","M17_","M18_","M19_","M20_"))}
    for k in ("APPDATA","LOCALAPPDATA","TEMP","TMP"):
        d=safe(base/k,TMP);d.mkdir();env[k]=str(d)
    account=safe(base/"APPDATA/GardenGuard",TMP);account.mkdir()
    # Synthetic, already-consented fixture ONLY in the freshly created test account.
    # Never visits or agrees to any real user's terms dialog.
    terms=(GAME/"data/opentracks_terms.txt").read_text("utf-8-sig").strip()
    if not terms:raise ValueError("Missing fixture terms")
    (account/"audio_terms.sha256").write_text(hashlib.sha256(terms.encode()).hexdigest(),"ascii")
    if seed:
        if case!="cold" or seed.parent!=EVIDENCE or not seed.is_dir():raise ValueError("foreign seed evidence")
        previous=load(seed/"receipt.json")
        if previous["case"]!="wallet" or not previous["evidence_complete"]:raise ValueError("No valid isolated producer")
        source=safe(Path(previous["dirs"]["APPDATA"]),TMP)
        if source.parent.parent!=TMP or not source.parent.name.startswith("m20-experience-") or source.name!="APPDATA":raise ValueError("Unknown isolated producer")
        bank=safe(account/"players/slot-main",TMP);bank.mkdir(parents=True)
        hashes={}
        for name in FILES:
            src=safe(source/"GardenGuard/players/slot-main"/name,TMP)
            if not src.is_file():raise FileNotFoundError(src)
            with src.open("rb") as fin,(bank/name).open("xb") as fout:shutil.copyfileobj(fin,fout)
            hashes[name]=sha(src)
        write(dest/"bank-copy.json",dict(source=seed.name,files=hashes))
    return env,dest
def main():
    ap=argparse.ArgumentParser(description=__doc__)
    ap.add_argument("cases",nargs="+",choices=("wallet","arcade","collection","life"))
    args=ap.parse_args()
    if len(args.cases)!=len(set(args.cases)):ap.error("No automatic retry")
    preflight(GAME)
    config=(GAME/"project.godot").read_text("utf-8-sig")
    if 'run/main_scene="res://scenes/garden_guard/campaign.tscn"' not in config or 'config/custom_user_dir_name="GardenGuard"' not in config:raise ValueError("Wrong formal project")
    todo=[v for c in args.cases for v in (("wallet","cold") if c=="wallet" else (c,))]
    leg=None
    with desktop_lock():
        for case in todo:
            env,dest=fresh(case,leg if case=="cold" else None);leg=dest
            out=dest/(PROBE+".json");log=dest/"engine.log"
            driver="m20_collection_navigation" if case=="collection" else PROBE
            cmd=[engine(),"--path",str(GAME),"--accessibility","disabled","--log-file",str(dest/"godot.log"),"--script","res://tests/"+driver+".gd"]
            if case in ("wallet","cold"):cmd+=["--headless"]
            cmd+=["--",str(out),"--test-user","--case="+case]
            if case=="collection":cmd+=["--m19-capture"]
            started=time.monotonic()
            meta=dict(case=case,dirs={k:env[k] for k in ("APPDATA","LOCALAPPDATA","TEMP","TMP")},cmd=cmd,fixture="synthetic terms previously accepted, isolated only",utc=datetime.datetime.now(datetime.timezone.utc).isoformat())
            write(dest/"session.json",meta)
            print(dest,flush=True)
            err="";code=None
            try:code=run_guarded(cmd,env=env,logfile=log,timeout=118 if case=="arcade" else 72,cwd=GAME)
            except Exception as e:err=repr(e)
            fatal,notes=engine_errors(log.read_text("utf-8",errors="replace")) if log.exists() else (["missing log"],[])
            data=load(out) if out.is_file() else {}
            if data.get("source"):
                try:verify_live(data["source"],GAME)
                except (ValueError,KeyError,OSError) as e:err+="; "+str(e)
            if case=="cold" and data.get("snapshot")!=reader_expected:err+="; restored wallet and card ledgers differ"
            if case=="wallet":reader_expected=data.get("snapshot")
            exited=idle()
            ok=code==0 and not err and not fatal and exited and data.get("evidence_complete")==True and data.get("source",{}).get("ok")==True and len(data.get("checks",[]))>0
            write(dest/"receipt.json",dict(**meta,exit=code,seconds=round(time.monotonic()-started,3),exited=exited,error=err,engine_errors=fatal,notes=notes,evidence_complete=ok,checks=len(data.get("checks",[])),observed_failures=data.get("failures"),product_failures=data.get("known_product_failures"),product_pass=bool(ok and data.get("product_pass")),report_sha256=sha(out) if out.exists() else ""))
            if not ok:
                print("Incomplete, stop without retry:",dest,flush=True);return 1
            print("Evidence complete; product failures:",data.get("known_product_failures"),flush=True)
    return 0
if __name__=="__main__":raise SystemExit(main())
