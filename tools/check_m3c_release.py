"""Re-run independent M3-C evidence cases serially, never replacing an existing session."""
from __future__ import annotations
import argparse,json,os,subprocess,sys,time
from pathlib import Path
import play_m3,run_s5_runtime as rt
R=rt.ROOT
def menu(*a):return ["cmd.exe","/d","/c",str(R/"tools/play_m3_batch2.cmd"),*a]
def tool(name,*a):return [sys.executable,"-B","-X","utf8",str(R/"tools"/name),*a]
def rtcase(s):return tool("run_s5_runtime.py",s,"--timeout","140")
def matrix():
    return {
    "features":[("P02-4plus4",menu("P02","--m3c-check","field","--field-evolution")),
        ("P01-natural-hunt",menu("P01","--m3c-check","hunt","--headless-check")),
        *[(p+"-special",menu(p,"--m3c-check","field")) for p in ("P04","P12","P06","P11")],
        *[(p+"-postcards",menu(p,"--m3c-check","postcards")) for p in ("P03","P08","P10")]],
    "shop":[(p+"-real-buy",menu(p,"--home-shop",*(["--look"] if p=="P07" else []))) for p in ("P01","P02","P03","P05","P07","P08")],
    "compat":[("P07-B1",menu("P07","--scenery","B1","--look")),("M1-A",tool("play_m1_g134.py","A","--probe")),("M2",tool("check_m32_delivery.py","legacy-m2")),("M3-S0",tool("check_m32_delivery.py","legacy-range")),("original",tool("check_m32_delivery.py","formal-trace")),("lobby",rtcase("s7_lobby_test")),("arcade",rtcase("s5_arcade_integration_test")),("sky",rtcase("s5_sky_test")),("save",rtcase("s75_save_shop_guard_test"))]}
def main():
    ap=argparse.ArgumentParser(description=__doc__);ap.add_argument("suites",nargs="+",choices=("features","shop","compat"));ap.add_argument("--only",nargs="*");a=ap.parse_args()
    os.environ["GODOT_BIN"]=str(next(x for x in (Path(rt.GODOT),Path("D:/godot/Godot_v4.7.2-stable_win64_console.exe")) if x.is_file()));os.environ["PYTHONIOENCODING"]="utf-8"
    out=R/"tmp/checks"/("m3c-release-"+str(time.time_ns()));out.mkdir(parents=True)
    print(out,flush=True);rows=[]
    for suite in a.suites:
        for name,cmd in matrix()[suite]:
            if a.only and name not in a.only:continue
            if not play_m3.idle():raise RuntimeError("Godot busy: nothing further started")
            log=out/(name+".log");env=dict(os.environ,GARDEN_GUARD_REPORT_DIR=str(out/name));print(name,flush=True)
            with log.open("wb") as f:r=subprocess.run(cmd,cwd=R,env=env,stdout=f,stderr=subprocess.STDOUT)
            msg=log.read_text(encoding="utf-8",errors="replace")
            idle=play_m3.idle();rows.append({"suite":suite,"job":name,"exit":r.returncode,"idle":idle,"cmd":cmd,"log":log.name})
            (out/"results.json").write_text(json.dumps(rows,ensure_ascii=False,indent=2),encoding="utf-8")
            print(r.returncode,msg[-340:],flush=True)
            if not idle or "TimeoutExpired" in msg:raise RuntimeError("abnormal process; stop without restarting")
    return int(any(q["exit"] for q in rows))
if __name__=="__main__":raise SystemExit(main())
