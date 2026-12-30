"""Developer-only source shortcut. No real player save, fake consent, or shared stage."""
import argparse
import uuid
import os
import subprocess
import play_m14 as launch
from studio_guard import desktop_lock, run_guarded
from check_assets import engine_errors

SCENE = "res://tests/campaign_level_host.tscn"

def idle():
    # Historical selectors only know earlier product names; the formal
    # GardenGuard executable and source editor must also block a second run.
    if os.name!="nt":return launch.idle()
    q=subprocess.run(["powershell","-NoProfile","-NonInteractive","-Command",
                      "if(Get-Process -Name Godot*,GardenGuard* -ErrorAction SilentlyContinue){exit 3};exit 0"],
                     capture_output=True)
    return q.returncode==0

def command(engine,case,fresh):
    return [engine, "--path", str(launch.PROJECT), "--log-file", str(case / "godot.log"),
           *(["--script","res://tests/m20_fresh_observer.gd"] if fresh else [SCENE]), "--", "--test-user"]

def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("level", nargs="?", type=launch.gid)
    ap.add_argument("--fresh",action="store_true",help="进入全新自然 G001 档，不碰正常存档")
    ap.add_argument("--prepare-only", action="store_true")
    args = ap.parse_args()
    from m20_source_gate import preflight
    source = preflight(launch.PROJECT)
    if args.fresh and args.level:
        ap.error("新档模式不注入关号。")
    gid = "G001" if args.fresh else args.level or launch.gid(input("隔离试玩关号（1–300）[G143]：").strip() or "G143")
    if not args.prepare_only and not idle():
        raise RuntimeError("已有游戏或 Godot 正在使用桌面，本次未开始。")
    case = launch.clean(launch.R / "tmp/checks" / ("isolated-level-" + uuid.uuid4().hex))
    case.mkdir(parents=True, exist_ok=False)
    env = launch.isolated(case)
    for key in list(env):
        if key.startswith(("GG_M15_", "M15_")):
            env.pop(key, None)
    if not args.fresh:
        env["GG_M15_DEV_LEVEL"] = gid
    cmd = command(launch.engine(), case, args.fresh)
    launch.write_json(case/"launch.json", {"type":"fresh natural isolated" if args.fresh else "isolated normal-growth C fixture, not natural",
                      "preflight":source,"evidence_scope":"manual isolated play; not a formal QA receipt", "gid":gid, "scene":"project default" if args.fresh else SCENE, "env":{k: env[k] for k in ("APPDATA","LOCALAPPDATA","TEMP","TMP")}})
    print(gid, "独立测试档，不影响正常游戏。", case, flush=True)
    if args.prepare_only:
        return 0
    with desktop_lock():
        if not idle():
            raise RuntimeError("启动前检测到游戏正在运行。")
        code = run_guarded(cmd, env=env, logfile=case/"engine.log", timeout=1500, cwd=launch.PROJECT)
        if not idle():
            raise RuntimeError("进程没有退出，不启动第二个。")
    logs = "\n".join(p.read_text("utf8", errors="replace") for p in case.glob("*.log"))
    errors, notes = engine_errors(logs)
    launch.write_json(case/"exit.json",{"code":code,"errors":errors,"environment_notes":notes})
    return int(bool(code or errors))

if __name__ == "__main__":
    try:
        raise SystemExit(main())
    except (OSError, RuntimeError, ValueError) as error:
        print(error)
        raise SystemExit(1)
