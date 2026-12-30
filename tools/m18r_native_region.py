"""Compare pet-window viewport alpha against the real Win32 HRGN, never the desktop.
Called synchronously by the isolated native test while its exact HWND is alive.
No screenshots of other apps, global hooks, GetDC, or writes to the target window.
"""
import argparse
import ctypes as C
from ctypes import wintypes as W
import hashlib
import json
import os
from pathlib import Path
import struct
import zlib
from collections import Counter


def examine(hwnd, pid, filename, vw, vh):
    if os.name != "nt":
        raise RuntimeError("Win32 clipping can only be tested on Windows")
    win = C.WinDLL("user32", use_last_error=True)
    gdi = C.WinDLL("gdi32", use_last_error=True)

    def fn(lib, name, result, *params):
        proc = getattr(lib, name)
        proc.argtypes = list(params)
        proc.restype = result
        return proc

    handle, ptr = W.HANDLE, C.c_void_p
    fn(win, "SetProcessDpiAwarenessContext", W.BOOL, handle)(handle(-4))
    tid = W.DWORD()
    if not fn(win, "GetWindowThreadProcessId", W.DWORD, handle, C.POINTER(W.DWORD))(hwnd, C.byref(tid)) or tid.value != pid:
        raise RuntimeError("Target pet HWND is no longer owned by test process")
    if not fn(win, "IsWindowVisible", W.BOOL, handle)(hwnd):
        raise RuntimeError("Pet window is not visible")
    screen, client, origin = W.RECT(), W.RECT(), W.POINT()
    if not (fn(win, "GetWindowRect", W.BOOL, handle, ptr)(hwnd, C.byref(screen))
            and fn(win, "GetClientRect", W.BOOL, handle, ptr)(hwnd, C.byref(client))
            and fn(win, "ClientToScreen", W.BOOL, handle, ptr)(hwnd, C.byref(origin))):
        raise C.WinError(C.get_last_error())
    width, height = client.right, client.bottom
    if not (0 < width <= 8192 and 0 < height <= 8192):
        raise ValueError(f"Invalid client size: {width}x{height}")
    offset = (origin.x - screen.left, origin.y - screen.top)
    rgn = fn(gdi, "CreateRectRgn", handle, C.c_int, C.c_int, C.c_int, C.c_int)(0, 0, 0, 0)
    try:
        kind = fn(win, "GetWindowRgn", C.c_int, handle, handle)(hwnd, rgn)
        if kind not in (2, 3):
            raise RuntimeError(f"No nonempty native window region (GetWindowRgn={kind})")
        data = fn(gdi, "GetRegionData", W.DWORD, handle, W.DWORD, ptr)
        size = data(rgn, 0, None)
        if not 32 <= size <= 8_000_000:
            raise RuntimeError("Invalid Win32 RGNDATA size")
        buf = C.create_string_buffer(size)
        if data(rgn, size, buf) != size:
            raise C.WinError(C.get_last_error())
        raw = buf.raw
    finally:
        if rgn:
            fn(gdi, "DeleteObject", W.BOOL, handle)(rgn)
    start, typ, count, nbytes = struct.unpack_from("<4I", raw)
    if typ != 1 or count < 1 or nbytes not in (0,16*count) or start + 16*count > len(raw):
        raise RuntimeError("Unrecognized OS region data")
    nbytes = 16*count
    mask = bytearray(width * height)
    ox, oy = offset
    xlo, ylo, xhi, yhi = width, height, 0, 0
    for l, t, r, b in struct.iter_unpack("<4i", raw[start:start+nbytes]):
        l, t, r, b = max(0, l-ox), max(0, t-oy), min(width, r-ox), min(height, b-oy)
        if l >= r or t >= b:
            continue
        xlo, ylo, xhi, yhi = min(l,xlo), min(t,ylo), max(r,xhi), max(b,yhi)
        row = b"\xff" * (r-l)
        for y in range(t, b):
            mask[y*width+l:y*width+r] = row
    pix = filename.read_bytes()
    if not (0 < vw <= 8192 and 0 < vh <= 8192 and len(pix) == 4*vw*vh):
        raise ValueError("Incorrect RGBA8 pixel buffer or dimensions")
    xs = [min(width-1, (2*x+1)*width//(2*vw)) for x in range(vw)]
    alpha = pix[3::4]
    filtered = bytearray(pix)
    hist, lost = Counter(alpha), Counter()
    bounds = [vw, vh, 0, 0]
    for y in range(vh):
        rid = min(height-1, (2*y+1)*height//(2*vh))*width
        for x, nx in enumerate(xs):
            ix = y*vw+x
            a = alpha[ix]
            if a and not mask[rid+nx]:
                filtered[ix*4+3] = 0
                lost[a] += 1
                bounds[0], bounds[1] = min(bounds[0], x), min(bounds[1], y)
                bounds[2], bounds[3] = max(bounds[2], x+1), max(bounds[3], y+1)
    def chunk(tag, data):
        return struct.pack(">I", len(data))+tag+data+struct.pack(">I", zlib.crc32(tag+data)&0xffffffff)
    scan = b"".join(b"\0"+filtered[4*vw*y:4*vw*(y+1)] for y in range(vh))
    header = struct.pack(">2I5B", vw, vh, 8, 6, 0, 0, 0)
    png = b"\x89PNG\r\n\x1a\n"+chunk(b"IHDR",header)+chunk(b"IDAT",zlib.compress(scan,3))+chunk(b"IEND",b"")
    filename.with_name(filename.stem+"-native-mask.png").write_bytes(png)
    result = {
        "region_source": "GetWindowRgn/GetRegionData", "kind": kind, "rectangles": count,
        "dpi": fn(win, "GetDpiForWindow", W.UINT, handle)(hwnd),
        "physical_client": [width, height], "viewport": [vw,vh],
        "client_offset": list(offset), "mask_bounds": [xlo,ylo,xhi,yhi],
        "native_mask_sha": hashlib.sha256(mask).hexdigest(),
        "region_area": mask.count(255), "nonzero": len(alpha)-hist[0],
        "lost_nonzero": sum(lost.values()), "lost_alpha_gt8": sum(n for a,n in lost.items() if a>8),
        "lost_alpha_gt32": sum(n for a,n in lost.items() if a>32),
        "lost_alpha_gt127": sum(n for a,n in lost.items() if a>127),
        "loss_bbox": bounds if lost else None,
    }
    return result


def main():
    p = argparse.ArgumentParser()
    p.add_argument("hwnd", type=int)
    p.add_argument("pid", type=int)
    p.add_argument("viewport", type=Path)
    p.add_argument("width", type=int)
    p.add_argument("height", type=int)
    args = p.parse_args()
    print(json.dumps(examine(args.hwnd, args.pid, args.viewport, args.width, args.height)))


if __name__ == "__main__":
    main()
