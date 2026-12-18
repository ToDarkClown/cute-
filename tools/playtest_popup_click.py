"""Send a test click to a pixel in this process's own isolated Godot parent window.
Never moves the desktop cursor or posts to another application or process.
"""
import ctypes
from ctypes import wintypes
import os
import sys

def click(pid, hwnd, x, y, render_w, render_h):
    if os.name != "nt" or pid != os.getppid():
        raise ValueError("only the parent process may request a click")
    windows = ctypes.windll.user32
    # GetClientRect must be queried in the same per-monitor DPI space as Godot.
    if hasattr(windows, 'SetThreadDpiAwarenessContext'):
        windows.SetThreadDpiAwarenessContext.argtypes = [wintypes.HANDLE]
        windows.SetThreadDpiAwarenessContext(wintypes.HANDLE(-4))
    else:
        windows.SetProcessDPIAware()
    windows.GetWindowThreadProcessId.argtypes = [wintypes.HWND, ctypes.POINTER(wintypes.DWORD)]
    windows.GetClientRect.argtypes = [wintypes.HWND, ctypes.POINTER(wintypes.RECT)]
    windows.PostMessageW.argtypes = [wintypes.HWND, wintypes.UINT, wintypes.WPARAM, wintypes.LPARAM]
    owner = wintypes.DWORD()
    windows.GetWindowThreadProcessId(hwnd, ctypes.byref(owner))
    if owner.value != pid:
        raise ValueError("window is not owned by the calling process")
    rect = wintypes.RECT()
    if not windows.GetClientRect(hwnd, ctypes.byref(rect)) or min(rect.right,rect.bottom,render_w,render_h) <= 0:
        raise ValueError("invalid renderer/window geometry")
    if not (0 <= x < render_w and 0 <= y < render_h):
        raise ValueError("outside renderer")
    old = x,y
    x,y = round(x*rect.right/render_w),round(y*rect.bottom/render_h)
    print(f"render={render_w}x{render_h} client={rect.right}x{rect.bottom} point={old}->{(x,y)}",flush=True)
    if not (0 <= x < rect.right and 0 <= y < rect.bottom):
        raise ValueError("point outside client")
    point = (y << 16) | x
    for message, buttons in ((0x200, 0), (0x201, 1), (0x202, 0)):
        if not windows.PostMessageW(hwnd, message, buttons, point):
            raise OSError("test post failed")

if __name__ == "__main__":
    click(*map(int, sys.argv[1:]))
