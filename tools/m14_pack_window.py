"""Development-only observer of our local M14 candidate Win32 client. Never clicks Agree.
Captures only the tested PID's client, not the user's whole desktop. No external libraries."""
import ctypes as C
from ctypes import wintypes as W
import struct,time,zlib

def png(path,w,h,bgra):
    def chunk(tag,data):
        return struct.pack('>I',len(data))+tag+data+struct.pack('>I',zlib.crc32(tag+data)&0xffffffff)
    out=bytearray()
    for y in range(h):
        row=bgra[4*w*y:4*w*(y+1)]
        rgb=bytearray(w*3)
        rgb[0::3],rgb[1::3],rgb[2::3]=row[2::4],row[1::4],row[0::4]
        out.extend(b'\0'+rgb)
    path.write_bytes(b'\x89PNG\r\n\x1a\n'+chunk(b'IHDR',struct.pack('>IIBBBBB',w,h,8,2,0,0,0))+chunk(b'IDAT',zlib.compress(out,3))+chunk(b'IEND',b''))

class Window:
    def __init__(self):
        self.u=u=C.windll.user32;self.g=g=C.windll.gdi32
        try:u.SetProcessDPIAware()
        except OSError:pass
        self.callback=C.WINFUNCTYPE(W.BOOL,W.HWND,W.LPARAM)
        for lib,name,r,args in [
          (u,'EnumWindows',W.BOOL,[self.callback,W.LPARAM]),(u,'GetWindowThreadProcessId',W.DWORD,[W.HWND,C.POINTER(W.DWORD)]),
          (u,'IsWindowVisible',W.BOOL,[W.HWND]),(u,'GetWindowTextW',C.c_int,[W.HWND,W.LPWSTR,C.c_int]),
          (u,'GetClientRect',W.BOOL,[W.HWND,C.POINTER(W.RECT)]),(u,'GetDC',W.HDC,[W.HWND]),(u,'ReleaseDC',C.c_int,[W.HWND,W.HDC]),
          (u,'PrintWindow',W.BOOL,[W.HWND,W.HDC,W.UINT]),(u,'PostMessageW',W.BOOL,[W.HWND,W.UINT,W.WPARAM,W.LPARAM]),
          (g,'CreateCompatibleDC',W.HDC,[W.HDC]),(g,'CreateCompatibleBitmap',W.HANDLE,[W.HDC,C.c_int,C.c_int]),
          (g,'SelectObject',W.HANDLE,[W.HDC,W.HANDLE]),(g,'DeleteObject',W.BOOL,[W.HANDLE]),(g,'DeleteDC',W.BOOL,[W.HDC]),
          (g,'BitBlt',W.BOOL,[W.HDC,C.c_int,C.c_int,C.c_int,C.c_int,W.HDC,C.c_int,C.c_int,W.DWORD]),
          (g,'GetDIBits',C.c_int,[W.HDC,W.HANDLE,W.UINT,W.UINT,W.LPVOID,W.LPVOID,W.UINT])]:
            fn=getattr(lib,name);fn.restype=r;fn.argtypes=args
    def find(self,pid):
        found=[]
        @self.callback
        def collect(h,_):
            owner=W.DWORD();self.u.GetWindowThreadProcessId(h,C.byref(owner))
            if owner.value==pid and self.u.IsWindowVisible(h):
                title=C.create_unicode_buffer(512);self.u.GetWindowTextW(h,title,512)
                rc=W.RECT();self.u.GetClientRect(h,C.byref(rc))
                if title.value and rc.right>=480 and rc.bottom>=300:found.append((h,title.value,rc.right,rc.bottom))
            return True
        self.u.EnumWindows(collect,0)
        return found[0] if len(found)==1 else None
    def unobscured(self,h,w,hh):
        # Never rely on pixels from behind a foreign window. For GDI fallback only,
        # require our top-level client to be entirely on-screen and unobstructed.
        u=self.u
        for name,ret,args in [('ClientToScreen',W.BOOL,[W.HWND,C.POINTER(W.POINT)]),('GetWindowRect',W.BOOL,[W.HWND,C.POINTER(W.RECT)]),('IsIconic',W.BOOL,[W.HWND])]:
            fn=getattr(u,name);fn.restype=ret;fn.argtypes=args
        pt=W.POINT(0,0)
        if not u.ClientToScreen(h,C.byref(pt)) or u.IsIconic(h):return False
        left,top=pt.x,pt.y
        if not (0<=left and 0<=top and left+w<=u.GetSystemMetrics(0) and top+hh<=u.GetSystemMetrics(1)):return False
        state={'seen':False,'covered':False}
        @self.callback
        def scan(other,_):
            if other==h:state['seen']=True;return False
            if u.IsWindowVisible(other) and not u.IsIconic(other):
                rc=W.RECT()
                if not u.GetWindowRect(other,C.byref(rc)) or (rc.left<left+w and rc.right>left and rc.top<top+hh and rc.bottom>top):
                    state['covered']=True;return False
            return True
        u.EnumWindows(scan,0)
        return state['seen'] and not state['covered']
    def capture(self,h,w,hh,gate):
        u=self.u;g=self.g;src=u.GetDC(h);dc=g.CreateCompatibleDC(src);bm=g.CreateCompatibleBitmap(src,w,hh);old=g.SelectObject(dc,bm)
        try:
            def extract():
                header=C.create_string_buffer(struct.pack('<IiiHHIIiiII',40,w,-hh,1,32,0,w*hh*4,0,0,0,0))
                data=C.create_string_buffer(w*hh*4)
                g.SelectObject(dc,old)
                try:
                    if g.GetDIBits(src,bm,0,hh,data,header,0)!=hh:return None
                finally:g.SelectObject(dc,bm)
                b=data.raw
                samples=[b[(y*w+x)*4:(y*w+x)*4+3] for x in range(12,w,27) for y in range(12,hh,29)]
                sep=len(set(samples))
                scale=min(w/1280,hh/720)
                def matches(dx,dy,bgr,tol=18):
                    x,y=round(w/2+dx*scale),round(hh/2+dy*scale)
                    pixel=b[(y*w+x)*4:(y*w+x)*4+3]
                    return len(pixel)==3 and all(abs(a-v)<=tol for a,v in zip(pixel,bgr))
                # Check the journal paper and both button interiors away from icons/labels.
                paper=(matches(-250,-145,(230,245,252),26) or matches(-244,-145,(230,245,252),26))
                welcome=(paper and matches(-166,166,(220,238,248),18)
                         and matches(220,166,(108,190,150),18))
                if sep>=5 and welcome==gate:return b
            if u.PrintWindow(h,dc,3):
                b=extract()
                if b:return b
            if u.PrintWindow(h,dc,1):
                b=extract()
                if b:return b
            if self.unobscured(h,w,hh) and g.BitBlt(dc,0,0,w,hh,src,0,0,0x00cc0020) and self.unobscured(h,w,hh):
                b=extract()
                if b:return b
        finally:
            g.SelectObject(dc,old);g.DeleteObject(bm);g.DeleteDC(dc);u.ReleaseDC(h,src)
    def observe(self,child,run,kind):
        gate=kind in ('first-refuse','fresh-reopen')
        until=time.monotonic()+48;last='';seen=None
        while child.poll() is None and time.monotonic()<until:
            frame=self.find(child.pid)
            if frame:
                h,title,w,hh=frame;last=title
                if gate or title.startswith('守住萝卜田 · '):
                    data=self.capture(h,w,hh,gate)
                    if data:
                        png(run/'client.png',w,hh,data);seen=frame;break
            time.sleep(.3)
        if not seen:raise RuntimeError('expected tagged client pixels/title not observed: '+repr(last))
        h,title,w,hh=seen
        if gate:
            # Button row belongs to the tested client. Left button is Exit in the gate source.
            # No attempt to agree. First real decline leaves the independent player slot empty.
            scale=min(w/1280,hh/720)
            x,y=round(w/2-213*scale),round(hh/2+166*scale)
            pt=(y<<16)|x
            if self.find(child.pid)!=seen:raise RuntimeError('candidate changed before test input')
            for m,b in [(0x200,0),(0x201,1),(0x202,0)]:
                if not self.u.PostMessageW(h,m,b,pt):raise RuntimeError('decline input failed')
                time.sleep(.06)
        else:
            time.sleep(.8)
            if not self.u.PostMessageW(h,0x10,0,0):raise RuntimeError('could not close tested window')
        return dict(title=title,width=w,height=hh,input='decline only' if gate else 'close only')

