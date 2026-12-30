"""M20 controlled G300 final-wave/first-win and honor replay; never opens the home account."""
from __future__ import annotations
import argparse,datetime,hashlib,json,os,time,uuid
from pathlib import Path
from check_assets import engine_errors
from studio_guard import desktop_lock,native_engine,run_guarded
from play_level import idle
ROOT=Path(__file__).resolve().parents[1]
GAME=ROOT/"game"
EVIDENCE=ROOT/"design/garden-guard/m20/evidence/graduation"
SIGN=["game/project.godot","game/scripts/garden_guard/campaign.gd","game/scripts/garden_guard/m19/honor_model.gd","game/scripts/garden_guard/m19/honor_book.gd","game/scripts/garden_guard/m19/collection_navigation.gd","game/scripts/garden_guard/m20/graduation_show.gd","game/tests/m20_graduation_test.gd","game/tests/m20_formal_source.gd","tools/m20_graduation_qa.py"]
def hashes():
    return {s:hashlib.sha256((ROOT/s).read_bytes()).hexdigest() for s in SIGN}
def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("--visible",action="store_true")
    args=p.parse_args()
    config=(GAME/"project.godot").read_text("utf-8")
    if 'run/main_scene="res://scenes/garden_guard/campaign.tscn"' not in config or 'config/custom_user_dir_name="GardenGuard"' not in config:
        raise RuntimeError("Formal entry preflight rejected project")
    tag=uuid.uuid4().hex
    folder=ROOT/"tmp"/("s5_m20_graduation_test_"+tag)
    dest=EVIDENCE/(datetime.datetime.now().strftime("%Y%m%d-%H%M%S")+"-"+("native" if args.visible else "headless")+"-"+tag[:8])
    dest.mkdir(parents=True,exist_ok=False)
    folder.mkdir(parents=True,exist_ok=False)
    env={k:v for k,v in os.environ.items() if not k.startswith(("GG_M","M8_","M9_","M10_","M11_","M12_","M13_","M14_","M15_","M16_","M17_","M18_","M19_","M20_"))}
    for k in ("APPDATA","LOCALAPPDATA","TEMP","TMP"):
        loc=folder/k;loc.mkdir();env[k]=str(loc)
    home=folder/"APPDATA"/"GardenGuard";home.mkdir()
    # Previously-accepted synthetic fixture ONLY: no actual terms interaction and no personal bank.
    terms=(GAME/"data/opentracks_terms.txt").read_text("utf-8-sig").strip()
    if not terms:raise RuntimeError("no QA fixture terms")
    (home/"audio_terms.sha256").write_text(hashlib.sha256(terms.encode()).hexdigest(),"ascii")
    game=native_engine(env.get("GODOT_BIN",r"D:\godot\Godot_v4.7.2-stable_win64_console.exe"))
    report=dest/"graduation.json";log=dest/"engine.log";before=hashes()
    cmd=[game,"--path",str(GAME),"--script","res://tests/m20_graduation_test.gd","--accessibility","disabled"]
    if not args.visible:cmd.append("--headless")
    with desktop_lock():
        if not idle():raise RuntimeError("Refusing to start while Godot is already open")
        start=time.monotonic()
        code=run_guarded(cmd+["--",str(report),"--test-user"],env=env,logfile=log,timeout=90)
        clean=idle()
    after=hashes()
    result=json.loads(report.read_text("utf-8")) if report.exists() else {}
    fatal,notes=engine_errors(log.read_text("utf-8"))
    good=code==0 and not fatal and clean and before==after and result.get("complete") and bool(result.get("checks")) and not result.get("failures")
    recv={"complete":bool(good),"source_before":before,"source_after":after,"isolation":str(folder),"code":code,"seconds":round(time.monotonic()-start,3),"exit_verified":clean,"fatal":fatal,"notes":notes,"assertions":len(result.get("checks",[])),"screenshots":result.get("shots",[])}
    (dest/"receipt.json").write_text(json.dumps(recv,ensure_ascii=False,indent=2),"utf-8")
    print(dest,recv["assertions"],bool(good))
    if not good:raise SystemExit(1)
if __name__=="__main__":main()
