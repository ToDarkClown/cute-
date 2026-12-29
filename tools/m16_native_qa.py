"""M16 native source QA for the actual formal main scene. No player save or content injections.
One bounded, serialized native process per case. Does not change OS DPI/audio or take desktop photos.
Only disposable acceptance-receipt and case user dirs are created. No candidate bank reuse."""
from __future__ import annotations
from contextlib import contextmanager
import time
import argparse
import hashlib
import json
import os
import platform
import sys
import uuid
from pathlib import Path

import play_m14 as legacy
from play_level import idle
from check_assets import engine_errors
from studio_guard import desktop_lock, run_guarded, native_engine

ROOT = Path(__file__).resolve().parents[1]
GAME = ROOT / "game"
CASES = ("windows", "arcade", "pet", "typing", "shop")
MAIN = 'run/main_scene="res://scenes/garden_guard/campaign.tscn"'

def display_inventory():
    """Independent Windows monitor/work-area + effective DPI, no OS settings writes or screen capture."""
    if os.name != "nt":
        return []
    import ctypes as ct
    from ctypes import wintypes as wt
    class MonitorInfo(ct.Structure):
        _fields_=[("cbSize",wt.DWORD),("rcMonitor",wt.RECT),("rcWork",wt.RECT),("flags",wt.DWORD)]
    u=ct.WinDLL("user32",use_last_error=True)
    sh=ct.WinDLL("shcore")
    u.SetThreadDpiAwarenessContext.argtypes=[ct.c_void_p]
    u.SetThreadDpiAwarenessContext.restype=ct.c_void_p
    u.GetMonitorInfoW.argtypes=[wt.HANDLE,ct.POINTER(MonitorInfo)]
    sh.GetDpiForMonitor.argtypes=[wt.HANDLE,ct.c_int,ct.POINTER(ct.c_uint),ct.POINTER(ct.c_uint)]
    callback=ct.WINFUNCTYPE(wt.BOOL,wt.HANDLE,wt.HDC,ct.POINTER(wt.RECT),wt.LPARAM)
    rows=[]
    def observe(handle,dc,rect,data):
        info=MonitorInfo();info.cbSize=ct.sizeof(info)
        if u.GetMonitorInfoW(handle,ct.byref(info)):
            x=ct.c_uint(); y=ct.c_uint(); trial=sh.GetDpiForMonitor(handle,0,ct.byref(x),ct.byref(y))
            r=info.rcMonitor; a=info.rcWork
            rows.append(dict(screen_rect=[r.left,r.top,r.right,r.bottom],work_rect=[a.left,a.top,a.right,a.bottom],
                             width=r.right-r.left,height=r.bottom-r.top,effective_dpi=[x.value,y.value] if trial==0 else None,
                             primary=bool(info.flags & 1)))
        return True
    old=u.SetThreadDpiAwarenessContext(ct.c_void_p(-4))  # Per-monitor-v2, only this QA thread; restore below.
    try:
        func=callback(observe);u.EnumDisplayMonitors(None,None,func,0)
    finally:
        if old:u.SetThreadDpiAwarenessContext(old)
    return rows

def contact_sheet(run, report):
    """Review derivatives of actual bound frames. No design changes / no subjective PASS."""
    from html import escape
    import subprocess
    rows=report.get("observed",{}).get("actual_bound_clips",{})
    if not rows:return None
    page=[]
    for clip,info in sorted(rows.items()):
        path=legacy.clean(run / info["native_frame_strip"])
        if path.parent != run or not path.is_file():
            raise ValueError("missing native clip strip: "+clip)
        page.append("<tr><th>"+escape(clip)+"<small>"+str(info["frames"])+" frames; "+escape(info["dimensions"])+
                    "</small></th><td><img src='./"+escape(path.name,quote=True)+"'></td></tr>")
    (run/"actual-bound-animation-overview.html").write_text("<!doctype html><meta charset='utf-8'><title>Actual bound pet frames</title><style>body{background:#f6f1e6;font:16px sans-serif;color:#412b20}td,th{border-bottom:1px solid #d6c7ac;padding:6px;text-align:left}small{display:block;font-weight:normal}</style><h1>Actual bound pet frames</h1><table>"+"".join(page)+"</table>","utf-8")
    # Windows inbox GDI+, never an installation requirement. Native JSON was already path-checked.
    if os.name!="nt":return "actual-bound-animation-overview.html"
    script=r"""
$ErrorActionPreference='Stop'; Add-Type -AssemblyName System.Drawing
$root=[IO.Path]::GetFullPath($env:GG_M16_SHEETS);$j=Get-Content -Encoding UTF8 -Raw -LiteralPath ([IO.Path]::Combine($root,'native.json')) | ConvertFrom-Json
$rows=@($j.observed.actual_bound_clips.PSObject.Properties | Sort-Object Name);$canvas=New-Object Drawing.Bitmap(1040,($rows.Count*126))
$g=[Drawing.Graphics]::FromImage($canvas);$font=New-Object Drawing.Font('Segoe UI',10);$g.Clear([Drawing.Color]::FromArgb(246,241,230))
try{for($i=0;$i -lt $rows.Count;$i++){$q=$rows[$i];$v=$q.Value;$y=$i*126;$f=[IO.Path]::Combine($root,[IO.Path]::GetFileName($v.native_frame_strip));$im=[Drawing.Image]::FromFile($f)
try{$g.DrawImageUnscaled($im,140,$y)}finally{$im.Dispose()}
$g.DrawString($q.Name,$font,[Drawing.Brushes]::SaddleBrown,4,$y+4);$g.DrawString(('{0} frames' -f $v.frames),$font,[Drawing.Brushes]::DimGray,4,$y+32)
$g.DrawLine([Drawing.Pens]::Wheat,0,($y+123),1039,($y+123))}
$canvas.Save([IO.Path]::Combine($root,'actual-bound-animation-overview.png'),[Drawing.Imaging.ImageFormat]::Png)
} finally {$font.Dispose();$g.Dispose();$canvas.Dispose()}
"""
    env=dict(os.environ,GG_M16_SHEETS=str(run))
    chk=subprocess.run(["powershell","-NoProfile","-NonInteractive","-Command",script],env=env,capture_output=True,timeout=30)
    if chk.returncode==0:return "actual-bound-animation-overview.png"
    (run/"sheet-render-warning.txt").write_bytes(chk.stderr)
    return "actual-bound-animation-overview.html"


@contextmanager
def wait_slot(seconds):
    # No game is started or retried here. Only wait for a legitimate external
    # workspace owner to release the slot, and then retain the same lock.
    until=time.monotonic()+int(seconds)
    while True:
        candidate=desktop_lock()
        try:
            candidate.__enter__()
        except RuntimeError:
            if time.monotonic()>=until:raise
            time.sleep(2);continue
        if not idle():
            candidate.__exit__(None,None,None)
            if time.monotonic()>=until:raise RuntimeError("external game still open, no run launched")
            time.sleep(2);continue
        try:yield
        finally:candidate.__exit__(None,None,None)
        return

def execute(case: str, timeout: int, expect: str | None, expected_dpi: int | None=None, wait_for_slot:int=0) -> int:
    if case not in CASES or not 20 <= timeout <= 240:
        raise ValueError("invalid case / short-test timeout")
    if expect:
        import re
        if not re.fullmatch(r"[1-9][0-9]{2,4}x[1-9][0-9]{2,4}", expect):
            raise ValueError("expected physical screen format: 3072x1920")
    config = (GAME / "project.godot").read_text("utf-8-sig")
    if MAIN not in config or 'config/custom_user_dir_name="GardenGuard"' not in config:
        raise RuntimeError("unexpected formal default or namespace")
    if not 0<=wait_for_slot<=600:raise ValueError("bounded foreground wait only")
    with wait_slot(wait_for_slot):
        if not idle():
            raise RuntimeError("A game/editor is open; no second instance and no kill")
        run = legacy.clean(ROOT / "tmp/checks" / ("m16-formal-" + case + "-" + uuid.uuid4().hex))
        run.mkdir(parents=True, exist_ok=False)
        env = legacy.isolated(run)
        for k in tuple(env):
            if k.startswith(("GG_M", "M8_", "M9_", "M10_", "M11_", "M12_", "M13_", "M14_", "M15_", "M16_")):
                del env[k]
        paths = [legacy.clean(Path(env[x])) for x in ("APPDATA", "LOCALAPPDATA", "TEMP", "TMP")]
        if len(set(paths)) != 4 or any(x.parent != run or any(x.iterdir()) for x in paths):
            raise RuntimeError("all four isolation siblings must be distinct and unused")
        account = paths[0] / "GardenGuard"
        account.mkdir()
        terms = hashlib.sha256((GAME/"data/opentracks_terms.txt").read_text("utf-8-sig").strip().encode()).hexdigest()
        (account/"audio_terms.sha256").write_text(terms, "ascii")
        env["GG_M16_QA"] = str(run)
        args = [native_engine(legacy.engine()), "--path", str(GAME), "--log-file", str(run/"godot.log"),
                "--script", "res://tests/m16_final_probe.gd", "--", "--test-user", "--qa="+case]
        if expect:
            args.append("--screen="+expect)
        meta = {"schema":"m16.native/1","scope":"actual formal source on new synthetic QA account; app-level inputs, not human QA",
                "os":platform.platform(),"physical_displays":display_inventory(),"expected_effective_dpi":expected_dpi,"case":case,"screen_requested":expect,"command":args,
                "immutable_receipt":"synthetic fixture only","isolation":[str(p) for p in paths]}
        legacy.write_json(run/"input.json",meta)
        print(run, flush=True)
        from m16_native_click import start
        observer = start(run) if case=="windows" else None
        try:
            code = run_guarded(args, env=env, logfile=run/"engine.log", timeout=timeout, cwd=GAME)
        except Exception as exc:
            legacy.write_json(run/"stopped.json",dict(meta,ok=False,scope="watchdog interruption; no native pass",reason=str(exc),idle_after=idle()))
            raise
        finally:
            if observer:
                observer[0].set();observer[1].join(timeout=2)
        exited = idle()
        result = legacy.read(run/"native.json") if (run/"native.json").exists() else {}
        errors, notes = engine_errors("\n".join(p.read_text("utf8",errors="replace") for p in run.glob("*.log")))
        issues = []
        if case=="pet" and result:
            meta["bound_clip_contact_sheet"]=contact_sheet(run,result)
        if expected_dpi is not None:
            geometry=result.get("observed",{}).get("geometry",{})
            displays=meta["physical_displays"]
            # Resolve actual measured screen at the corresponding original pixel-space origin.
            used={(tuple(v["screen_xy"]),tuple(v["screen_wh"])) for v in geometry.values() if "screen_xy" in v}
            if not used or any(not any(tuple(d["screen_rect"][:2])==xy and (d["width"],d["height"])==wh
                                      and d["effective_dpi"]==[expected_dpi,expected_dpi] for d in displays) for xy,wh in used):
                issues.append("expected effective Windows DPI not observed for actual client monitor")
        if code or not exited or errors or not result.get("complete") or not result.get("checks") or result.get("failures"):
            issues.append("incomplete run, failed assertions, engine error, or process not exited; see raw evidence")
        summary = dict(meta, ok=not issues, issues=issues, exit_code=code, process_exited=exited, errors=errors,
                       notes=notes, checks=len(result.get("checks",[])), failures=result.get("failures",[]))
        legacy.write_json(run/"verdict.json",summary)
        print(json.dumps({k:summary[k] for k in ("case","ok","checks","failures","issues","errors","process_exited")},ensure_ascii=False))
        return int(bool(issues))

if __name__=="__main__":
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("case",choices=CASES)
    p.add_argument("--timeout",type=int,default=120)
    p.add_argument("--expect-screen",help="assert actual display, e.g. 3072x1920; never emulates or forces it")
    p.add_argument("--expect-dpi",type=int,help="also compare usable monitor to Windows effective DPI (geometry cases only)")
    p.add_argument("--wait-slot",type=int,default=0,help="wait for external capture lock; never retries a started test")
    a=p.parse_args()
    raise SystemExit(execute(a.case,a.timeout,a.expect_screen,a.expect_dpi,a.wait_slot))
