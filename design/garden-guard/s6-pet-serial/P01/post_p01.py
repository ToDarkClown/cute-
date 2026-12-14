"""Post a balanced zero-motion test click to a window of the parent test process only."""
import ctypes
from ctypes import wintypes
import os
import sys

pid, hwnd = map(int, sys.argv[1:])
if not (pid > 0 and hwnd > 0 and os.getppid() == pid):
    raise SystemExit(2)
u = ctypes.WinDLL("user32",use_last_error=True)
owner = wintypes.DWORD()
window = wintypes.HWND(hwnd)
rect = wintypes.RECT()
u.GetWindowThreadProcessId(window, ctypes.byref(owner))
if owner.value != pid or not u.IsWindowVisible(window) or not u.GetClientRect(window,ctypes.byref(rect)):
    raise SystemExit(3)
if not (20 < rect.right < 360 and 10 < rect.bottom < 180):
    raise SystemExit(4)
point = ((rect.bottom//2)<<16) | (rect.right//2)
for message, flags in ((0x201,1),(0x202,0)):
    if not u.PostMessageW(window,message,flags,point):
        raise SystemExit(5)
