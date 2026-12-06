"""Drive the isolated bubble native test with actual Windows desktop events.

Unlike tools/run_s7_lobby_native.py this driver also supports:
  drag    - press at the first point, walk the remaining screen points, release
  key     - send a real virtual key to the focused window
  restore - SW_RESTORE a minimized window
  state   - report IsIconic / IsWindowVisible / window rect (driver-side truth)
"""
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

LEFT_DOWN = 0x0002
LEFT_UP = 0x0004
SW_RESTORE = 9
NO_MOVE_OR_RESIZE = 0x0003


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
    user.GetWindowRect.argtypes = [wintypes.HWND, ctypes.POINTER(wintypes.RECT)]

    def pid_for(window):
        pid = wintypes.DWORD()
        user.GetWindowThreadProcessId(window, ctypes.byref(pid))
        return pid.value

    def point(x, y):
        return wintypes.POINT(int(x), int(y))

    def raise_window(window):
        if user.IsIconic(window) or not user.IsWindowVisible(window):
            user.ShowWindow(window, SW_RESTORE)
        user.SetWindowPos(window, -1, 0, 0, 0, 0, NO_MOVE_OR_RESIZE)  # HWND_TOPMOST
        time.sleep(0.08)

    sequence = 0
    while not stopped.wait(0.012):
        try:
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
            hwnd = request.get("hwnd", 0)
        except BaseException as error:  # never let the channel thread die silently
            (channel / "driver-error.txt").write_text(repr(error), encoding="utf-8")
            continue
        try:
            if action == "state":
                rect = wintypes.RECT()
                user.GetWindowRect(hwnd, ctypes.byref(rect))
                status.update(iconic=bool(user.IsIconic(hwnd)), visible=bool(user.IsWindowVisible(hwnd)),
                              rect=[rect.left, rect.top, rect.right - rect.left, rect.bottom - rect.top],
                              foreground=bool(pid_for(user.GetForegroundWindow()) == pid))
            elif action == "restore":
                user.ShowWindow(hwnd, SW_RESTORE)
                time.sleep(0.12)
                user.SetForegroundWindow(hwnd)
                time.sleep(0.08)
                status.update(iconic=bool(user.IsIconic(hwnd)))
            elif action == "key":
                if pid_for(user.GetForegroundWindow()) != pid:
                    user.SetForegroundWindow(hwnd)
                    time.sleep(0.12)
                if pid_for(user.GetForegroundWindow()) != pid:
                    status.update(ok=False, message="The isolated game lost foreground focus")
                else:
                    vk = int(request.get("vk", 0))
                    user.keybd_event(vk, 0, 0, 0)
                    time.sleep(0.04)
                    user.keybd_event(vk, 0, 2, 0)
            else:
                # drag accepts absolute screen points; move/click accept client points
                if request.get("screen_points"):
                    targets = [(hwnd, int(x), int(y)) for x, y in request["screen_points"]]
                else:
                    targets = []
                    for window, x, y in request["points"]:
                        local = point(x, y)
                        if pid_for(window) != pid or not user.ClientToScreen(window, ctypes.byref(local)):
                            status.update(ok=False, message="The native client window is unavailable")
                            break
                        targets.append((window, local.x, local.y))
                if not status["ok"]:
                    pass
                elif not targets:
                    status.update(ok=False, message="No target point for " + action)
                else:
                    # A drag presses at the first point, so only that point may be pre-walked.
                    head = targets[:1] if action == "drag" else targets
                    for index, (window, x, y) in enumerate(head):
                        cursor_point = point(x, y)
                        if action != "drag" or index == 0:
                            hit = user.WindowFromPoint(cursor_point)
                            if hit != window:
                                raise_window(window)
                                hit = user.WindowFromPoint(cursor_point)
                            if hit != window:
                                title = ctypes.create_unicode_buffer(200)
                                user.GetWindowTextW(hit, title, len(title))
                                status.update(ok=False,
                                              message=f"Point ({x}, {y}) is covered by {title.value!r} (PID {pid_for(hit)})")
                                break
                        if not user.SetCursorPos(x, y):
                            status.update(ok=False, message="Windows rejected the cursor move")
                            break
                        time.sleep(0.018 if action == "sweep" else 0.065)
                    if status["ok"] and action in {"click", "drag"}:
                        if user.GetForegroundWindow() != targets[0][0]:
                            user.SetForegroundWindow(targets[0][0])
                            time.sleep(0.1)
                        if user.GetForegroundWindow() != targets[0][0]:
                            status.update(ok=False, message="The intended Godot window is not in the foreground")
                    if status["ok"]:
                        cursor = wintypes.POINT()
                        last = targets[-1]
                        expected = last if action != "drag" else targets[0]
                        if not user.GetCursorPos(ctypes.byref(cursor)) or (cursor.x, cursor.y) != (expected[1], expected[2]):
                            status.update(ok=False, message=f"Cursor reached ({cursor.x}, {cursor.y}), expected ({expected[1]}, {expected[2]})")
                        elif action == "click" and user.WindowFromPoint(cursor) != last[0]:
                            status.update(ok=False, message="Another window covered the test control before input")
                    if status["ok"] and action == "click":
                        user.mouse_event(LEFT_DOWN, 0, 0, 0, 0)
                        time.sleep(0.035)
                        user.mouse_event(LEFT_UP, 0, 0, 0, 0)
                    if status["ok"] and action == "drag":
                        user.mouse_event(LEFT_DOWN, 0, 0, 0, 0)
                        time.sleep(0.06)
                        for _, x, y in targets[1:]:
                            user.SetCursorPos(int(x), int(y))
                            time.sleep(0.045)
                        user.mouse_event(LEFT_UP, 0, 0, 0, 0)
        except BaseException as error:  # keep the channel alive, report the failure
            (channel / "driver-error.txt").write_text(repr(error), encoding="utf-8")
            status.update(ok=False, message="driver error: " + repr(error))
        try:
            scratch = channel / "response.tmp"
            scratch.write_text(json.dumps(status), encoding="utf-8")
            for _ in range(6):
                try:
                    scratch.replace(channel / "response.json")
                    break
                except OSError:
                    # Godot polls response.json every frame; Windows can refuse the
                    # atomic replace while the reader still holds the file open.
                    time.sleep(0.05)
        except BaseException as error:
            (channel / "driver-error.txt").write_text("response: " + repr(error), encoding="utf-8")


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--timeout", type=int, default=240)
    args = parser.parse_args()
    visible = subprocess.check_output(
        ["powershell.exe", "-NoProfile", "-Command",
         "[bool](Get-Process Godot* -ErrorAction SilentlyContinue | "
         "Where-Object { $_.MainWindowHandle -ne 0 })"],
        text=True,
    ).strip()
    if visible.lower() == "true":
        raise SystemExit("Close the existing visible Godot window before the native bubble test.")
    (ROOT / "tmp").mkdir(exist_ok=True)
    with TemporaryDirectory(prefix="s5-bubble-mouse-", dir=ROOT / "tmp") as folder:
        stopped = Event()
        thread = Thread(target=drive, args=(Path(folder), stopped), daemon=True)
        thread.start()
        try:
            run("s5_bubble_native", visible=True, extra=(os.fspath(folder), "--test-user"), timeout=args.timeout)
        finally:
            stopped.set()
            thread.join()
            error = Path(folder) / "driver-error.txt"
            if error.exists():
                print("driver thread error:", error.read_text(encoding="utf-8"))


if __name__ == "__main__":
    main()
