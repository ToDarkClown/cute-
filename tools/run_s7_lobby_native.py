"""Drive the isolated S7 native lobby test with actual Windows desktop events."""
import argparse
import ctypes
from ctypes import wintypes
import json
import os
from pathlib import Path
import subprocess
from threading import Event, Thread
import time
from tempfile import TemporaryDirectory

from run_s5_runtime import ROOT, run


def drive(channel, stopped):
    user = ctypes.windll.user32
    user.SetProcessDPIAware()
    user.WindowFromPoint.argtypes = [wintypes.POINT]
    user.WindowFromPoint.restype = wintypes.HWND
    user.GetWindowThreadProcessId.argtypes = [wintypes.HWND, ctypes.POINTER(wintypes.DWORD)]
    user.ClientToScreen.argtypes = [wintypes.HWND, ctypes.POINTER(wintypes.POINT)]
    user.GetForegroundWindow.restype = wintypes.HWND
    user.SetForegroundWindow.argtypes = [wintypes.HWND]
    user.GetCursorPos.argtypes = [ctypes.POINTER(wintypes.POINT)]
    user.IsWindowVisible.argtypes = [wintypes.HWND]
    user.IsIconic.argtypes = [wintypes.HWND]
    user.ShowWindow.argtypes = [wintypes.HWND, ctypes.c_int]
    user.SetWindowPos.argtypes = [wintypes.HWND, wintypes.HWND, ctypes.c_int, ctypes.c_int,
                                 ctypes.c_int, ctypes.c_int, wintypes.UINT]
    user.GetWindowTextW.argtypes = [wintypes.HWND, wintypes.LPWSTR, ctypes.c_int]

    def pid_for(window):
        pid = wintypes.DWORD()
        user.GetWindowThreadProcessId(window, ctypes.byref(pid))
        return pid.value

    sequence = 0
    while not stopped.wait(0.012):
        try:
            request = json.loads((channel / "request.json").read_text(encoding="utf-8"))
        except (FileNotFoundError, json.JSONDecodeError, PermissionError):
            continue
        if request["seq"] == sequence:
            continue
        sequence = request["seq"]
        status = {"seq": sequence, "ok": True}
        pid = request["pid"]
        action = request["action"]
        for window, x, y in request["points"]:
            point = wintypes.POINT(x, y)
            if pid_for(window) != pid or not user.ClientToScreen(window, ctypes.byref(point)):
                status.update(ok=False, message="The native client window is unavailable")
                break
            hit = user.WindowFromPoint(point)
            if hit != window:
                if user.IsIconic(window) or not user.IsWindowVisible(window):
                    user.ShowWindow(window, 9)  # SW_RESTORE
                no_move_or_resize = 0x0003
                user.SetWindowPos(window, -1, 0, 0, 0, 0, no_move_or_resize)  # HWND_TOPMOST
                time.sleep(0.08)
                hit = user.WindowFromPoint(point)
            if hit != window:
                title = ctypes.create_unicode_buffer(200)
                user.GetWindowTextW(hit, title, len(title))
                status.update(ok=False, message=f"Point ({point.x}, {point.y}) is covered by {title.value!r} (PID {pid_for(hit)})")
                break
            if not user.SetCursorPos(point.x, point.y):
                status.update(ok=False, message="Windows rejected the cursor move")
                break
            time.sleep(0.018 if action == "sweep" else 0.065)
        if status["ok"] and request["points"]:
            cursor = wintypes.POINT()
            if action in {"click", "escape"} and user.GetForegroundWindow() != window:
                user.SetForegroundWindow(window)
                time.sleep(0.08)
            if action in {"click", "escape"} and user.GetForegroundWindow() != window:
                status.update(ok=False, message="The intended Godot window is not in the foreground")
            if not user.GetCursorPos(ctypes.byref(cursor)) or (cursor.x, cursor.y) != (point.x, point.y):
                status.update(ok=False, message=f"Cursor reached ({cursor.x}, {cursor.y}), expected ({point.x}, {point.y})")
            elif user.WindowFromPoint(cursor) != window:
                status.update(ok=False, message="Another window covered the test control before input")
        if status["ok"] and action == "click":
            user.mouse_event(0x0002, 0, 0, 0, 0)
            time.sleep(0.035)
            user.mouse_event(0x0004, 0, 0, 0, 0)
        if status["ok"] and action == "escape":
            if pid_for(user.GetForegroundWindow()) == pid:
                user.keybd_event(0x1B, 0, 0, 0)
                user.keybd_event(0x1B, 0, 2, 0)
            else:
                status.update(ok=False, message="The isolated game lost foreground focus")
        scratch = channel / "response.tmp"
        scratch.write_text(json.dumps(status), encoding="utf-8")
        scratch.replace(channel / "response.json")


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--swap", action="store_true")
    args = parser.parse_args()
    visible = subprocess.check_output(
        ["powershell.exe", "-NoProfile", "-Command",
         "[bool](Get-Process Godot* -ErrorAction SilentlyContinue | "
         "Where-Object { $_.MainWindowHandle -ne 0 })"],
        text=True,
    ).strip()
    if visible.lower() == "true":
        raise SystemExit("Close the existing visible Godot window before the native S7 test.")
    (ROOT / "tmp").mkdir(exist_ok=True)
    with TemporaryDirectory(prefix="s7-mouse-", dir=ROOT / "tmp") as folder:
        stopped = Event()
        thread = Thread(target=drive, args=(Path(folder), stopped), daemon=True)
        thread.start()
        try:
            extra = (os.fspath(folder), "--test-user")
            run("s7_lobby_native", visible=True, extra=extra + (("--swap",) if args.swap else ()), timeout=60)
        finally:
            stopped.set()
            thread.join()


if __name__ == "__main__":
    main()
