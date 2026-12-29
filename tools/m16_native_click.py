"""Private QA helper. Posts narrowly scoped test clicks ONLY to this native child of this Python process.
No global mouse moves, no activation and no desktop capture. Never clicks a quit/buy/confirm control."""
import ctypes as C
from ctypes import wintypes as W
import json
import os
from pathlib import Path
import threading
import time
from m14_pack_window import Window

def owner_parent(pid):
    """Find parent PID via read-only Windows Toolhelp snapshot (no injection)."""
    k=C.WinDLL("kernel32",use_last_error=True)
    class P(C.Structure):
        _fields_=[("sz",W.DWORD),("usage",W.DWORD),("pid",W.DWORD),("heap",C.c_size_t),("module",W.DWORD),("threads",W.DWORD),("parent",W.DWORD),("prio",W.LONG),("flags",W.DWORD),("exe",W.WCHAR*260)]
    k.CreateToolhelp32Snapshot.argtypes=[W.DWORD,W.DWORD];k.CreateToolhelp32Snapshot.restype=W.HANDLE
    k.Process32FirstW.argtypes=k.Process32NextW.argtypes=[W.HANDLE,C.POINTER(P)]
    k.CloseHandle.argtypes=[W.HANDLE]
    h=k.CreateToolhelp32Snapshot(2,0);p=P();p.sz=C.sizeof(p)
    try:
        ok=k.Process32FirstW(h,C.byref(p))
        while ok:
            if p.pid==pid:return p.parent
            ok=k.Process32NextW(h,C.byref(p))
    finally:k.CloseHandle(h)
    return None

def listen(run,done):
    # Only strict one-shot request filenames from the newly-created unique run.
    for phase in ("default","scaled"):
        req=run/(phase+"-menu-request.json");reply=run/(phase+"-menu-reply.json")
        while not req.is_file():
            if done.wait(.04):return
        record={"posted":False}
        try:
            d=json.loads(req.read_text("utf-8"));h=int(d["hwnd"]);pid=int(d["pid"])
            if d.get("schema")!="m16.safe-settings-click/1" or d.get("phase")!=phase or owner_parent(pid)!=os.getpid():
                raise ValueError("not the current scoped QA child")
            window=Window();u=window.u;pt=(int(d["y"])<<16)|int(d["x"])
            for mid,wp in [(0x200,0),(0x201,1),(0x202,0)]:
                own=W.DWORD();u.GetWindowThreadProcessId(h,C.byref(own))
                rect=W.RECT();title=C.create_unicode_buffer(512);u.GetWindowTextW(h,title,512)
                if own.value!=pid or not u.IsWindowVisible(h) or not u.GetClientRect(h,C.byref(rect)) or title.value!=d["title"] or (rect.right,rect.bottom)!=(d["width"],d["height"]) or not (0<d["x"]<rect.right and 0<d["y"]<rect.bottom):
                    raise ValueError("HWND/title/client size/PID changed; refused")
                if not u.PostMessageW(h,mid,wp,pt):raise RuntimeError("window input post failed")
                time.sleep(.035)
            record=dict(posted=True,client=[rect.right,rect.bottom],pixel=[d["x"],d["y"]],pid=pid)
        except Exception as exc:
            record["error"]=str(exc)
        tmp=reply.with_suffix(".new");tmp.write_text(json.dumps(record),"utf-8");tmp.replace(reply)

def start(run):
    done=threading.Event();worker=threading.Thread(target=listen,args=(run,done),daemon=True);worker.start()
    return done,worker
