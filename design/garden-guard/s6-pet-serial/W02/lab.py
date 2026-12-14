"""W02 laboratory. Only blank synthetic HWNDs created here, never a desktop switch.
No interactive-desktop fallback, enumeration, window metadata, pixel or input capture.
"""
import ctypes as c
from ctypes import wintypes as w
import math, secrets, threading, time
from policy import Item, Probe, inspect

def winlib(name):
    return c.WinDLL(name, use_last_error=True)
def api(lib,name,result,*args):
    fn=getattr(lib,name)
    fn.argtypes=args
    fn.restype=result
    return fn
tid=api(winlib('kernel32'),'GetCurrentThreadId',w.DWORD)
U=winlib('user32')
D=winlib('dwmapi')
P=c.c_void_p
I=c.c_int
T=w.LPCWSTR
B=w.BOOL
DW=w.DWORD
H=w.HWND
RECT=w.RECT
thread_desk=api(U,'GetThreadDesktop',P,DW)
new_desk=api(U,'CreateDesktopW',P,T,P,P,DW,DW,P)
assign=api(U,'SetThreadDesktop',B,P)
close_desk=api(U,'CloseDesktop',B,P)
dpi_context=api(U,'SetThreadDpiAwarenessContext',P,P)
create=api(U,'CreateWindowExW',H,DW,T,T,DW,I,I,I,I,H,P,P,P)
destroy=api(U,'DestroyWindow',B,H)
position=api(U,'SetWindowPos',B,H,H,I,I,I,I,DW)
show=api(U,'ShowWindow',B,H,I)
is_visible=api(U,'IsWindowVisible',B,H)
is_mini=api(U,'IsIconic',B,H)
is_max=api(U,'IsZoomed',B,H)
dpi=api(U,'GetDpiForWindow',c.c_uint,H)
get_rect=api(U,'GetWindowRect',B,H,c.POINTER(RECT))
dwm=api(D,'DwmGetWindowAttribute',w.LONG,H,DW,P,DW)
active=api(U,'GetActiveWindow',H)
focus=api(U,'GetFocus',H)
# All work and monitor rectangles are synthetic constants. No system query.
SCREEN=(0,0,1280,800)
WORK=(0,0,1280,752)
TARGET=(325,116,826,498)
MOVED=(339,127,840,509)
def bounds(r): return r.left,r.top,r.right,r.bottom

def measure(fn,n):
    times=[]
    for _ in range(n):
        t=time.perf_counter_ns()
        fn()
        times.append(time.perf_counter_ns()-t)
    times.sort()
    return {'n':n,'p50_us':times[(n-1)//2]/1000,'p95_us':times[math.ceil(n*.95)-1]/1000,'max_us':times[-1]/1000}

class Lab:
    def __init__(self,report):
        self.live={}
        self.types={}
        self.result=report
        self.result.update({'created':0,'destroyed':0,'focus_tests':0,'samples':{},'skipped':[]})
    def no_focus(self):
        # Only our own calling thread's queue; do not inspect system foreground.
        assert not active() and not focus(), 'test thread unexpectedly active'
        self.result['focus_tests']+=1
    def add(self,key,role,rect,style=0):
        assert key not in self.live
        l,t,r,b=rect
        # WS_EX_TOOLWINDOW | WS_EX_NOACTIVATE; WS_POPUP; no title, no owner.
        h=create(0x08000080,'STATIC','',0x80000000|style,l,t,r-l,b-t,None,None,None,None)
        if not h: raise RuntimeError('private window unavailable',c.get_last_error())
        self.live[key]=h
        self.types[key]=role
        self.result['created']+=1
        self.move(key,rect)
    def move(self,key,rect):
        x,y,r,b=rect
        # SWP_NOZORDER | NOACTIVATE | SHOWWINDOW | NOOWNERZORDER
        assert position(self.live[key],None,x,y,r-x,b-y,0x254), 'own placement failed'
        self.no_focus()
    def remove(self,key):
        assert destroy(self.live[key]), 'cannot remove own window'
        del self.live[key]
        del self.types[key]
        self.result['destroyed']+=1
        self.no_focus()
    def read(self,key):
        h=self.live[key]
        visible=bool(is_visible(h))
        mini=bool(is_mini(h))
        zoom=bool(is_max(h))
        if not visible or mini or zoom or self.types[key]!='candidate':
            # Role exclusion and visibility guards precede native geometry.
            return Item(key,self.types[key],None,0,visible,mini,zoom,None,True,False),{}
        raw=RECT()
        frame=RECT()
        state=DW()
        is_raw=get_rect(h,c.byref(raw))
        dp=dpi(h)
        rc=dwm(h,9,c.byref(frame),c.sizeof(frame))
        cc=dwm(h,14,c.byref(state),c.sizeof(state))
        d=bounds(frame) if rc==0 else None
        cloak=state.value if cc==0 else None
        # Only the blank borderless fixture may use exact raw equality as a
        # consistency check. NEVER substitute raw for an absent DWM frame.
        agree=bool(is_raw) and bool(d) and bounds(raw)==d
        return Item(key,self.types[key],d,dp,visible,mini,zoom,cloak,True,agree),{
            'dpi':dp,'raw':bounds(raw) if is_raw else None,'frame':d,'frame_hr':rc,
            'cloak':cloak,'cloak_hr':cc,'borderless_match':agree}
    def once(self,key,tag=None):
        row,meta=self.read(key)
        why,_=inspect([row],key,SCREEN,WORK,complete=True,fullscreen=False)
        if tag:
            self.result['samples'][tag]={**meta,'result':why,'visible':row.visible,'iconic':row.iconic,'zoomed':row.zoomed}
        return row,why
    def sweep(self):
        rows=[self.read(k)[0] for k in self.live]
        return inspect(rows,1,SCREEN,WORK,complete=True,fullscreen=False)
    def exercise(self):
        self.no_focus()
        self.add(1,'candidate',TARGET)
        p=Probe()
        start=time.perf_counter()
        def step(tag):
            row,why=self.once(1,tag)
            now=round((time.perf_counter()-start)*1000)
            status=p.sample(now,1,[row],1,SCREEN,WORK,armed=True,context='companion',complete=True,fullscreen=False)
            self.result['samples'][tag].update({'age_ms':now,'stability':status})
            return why
        step('first')
        time.sleep(.475)
        why=step('still')
        still=self.result['samples']['still']
        assert tuple(still['raw'])==TARGET and still['dpi']>0, 'own PMv2 placement'
        if why!='candidate' or not p.accepted:
            self.result['skipped'].append('no_stable_native_frame')
        # Temporary read-only control: the calling thread alone is unaware.
        # DWM is left in physical pixels. Reject mixed spaces, never rescale it.
        pm=dpi_context(-1)
        if pm:
            try:
                self.once(1,'unaware_control')
            finally:
                assert dpi_context(pm), 'restore PMv2 worker'
            self.once(1,'physical_restored')
            back=self.result['samples']['physical_restored']
            control=self.result['samples']['unaware_control']
            assert back['raw']==TARGET
            if control['frame'] is not None and control['frame']!=control['raw']:
                assert control['result']!='candidate', 'mixed coordinate spaces'
            if still.get('borderless_match'):
                assert control['frame']==back['frame']==still['frame'], 'DWM must stay physical'
        else:
            self.result['skipped'].append('unaware_control')
        for k,role in [(2,'own'),(3,'furniture'),(4,'menu')]:
            self.add(k,role,(940,120,1020,200))
            assert self.once(k,role)[1]=='self'
            self.remove(k)
        self.move(1,MOVED)
        step('moved')
        moved=self.result['samples']['moved']
        assert tuple(moved['raw'])==MOVED and not p.accepted
        # Only our own rectangles, deliberately blocked by a second private HWND.
        self.add(5,'candidate',(420,215,511,378))
        row5,why5=self.once(5,'obstacle')
        pair=self.sweep()[0]
        self.result['overlap_decision']=pair
        assert pair!='candidate'
        if pair!='overlap':
            self.result['skipped'].append('overlap_native_uncertain')
        self.remove(5)
        for tag,rect in [('offscreen',(-740,140,-512,342)),('partial',(-54,100,335,250)),('fullscreen',SCREEN)]:
            self.move(1,rect)
            why=step(tag)
            assert why!='candidate'
            if why!=('fullscreen' if tag=='fullscreen' else 'offscreen_or_partial'):
                self.result['skipped'].append(tag+'_native_uncertain')
        self.move(1,TARGET)
        show(self.live[1],0)
        self.no_focus()
        assert self.once(1,'hidden')[1]=='hidden'
        self.move(1,TARGET)
        show(self.live[1],7) # SW_SHOWMINNOACTIVE
        self.no_focus()
        row,why=self.once(1,'minimized')
        if not row.iconic:
            self.result['skipped'].append('private_minimize_unsupported')
        else:
            assert why in ('hidden','minimized')
        self.remove(1)
        assert inspect([],1,SCREEN,WORK,complete=True,fullscreen=False)[0]=='gone'
        self.result['closed']='gone'
        # Destruction removes the token before another query. No stale HWND.
        assert p.sample(1200,1,[],1,SCREEN,WORK,armed=True,context='companion',complete=True,fullscreen=False)=='gone' and not p.accepted
        self.add(7,'candidate',TARGET,0x01000000) # WS_MAXIMIZE, private only
        row,why=self.once(7,'maximize_style')
        if row.zoomed:
            assert why=='maximized'
        else:
            self.result['skipped'].append('private_maximize_unsupported')
        self.remove(7)
        self.add(1,'candidate',TARGET)
        time.sleep(.03)
        t=self.result['timings']={}
        self.once(1,'cost_sample')
        t['single']=measure(lambda:self.once(1),64)
        for i in range(7):
            l=902+42*i
            self.add(30+i,'candidate',(l,136,l+32,205))
        t['eight']=measure(self.sweep,32)
        self.result['eight_status']=self.sweep()[0]
        self.no_focus()
    def cleanup(self):
        for key in reversed(list(self.live)):
            self.remove(key)

def run():
    result={'lab':'own static popups on non-switched private desktop','privacy':'no external HWNDs queried',
            'active_desktop_tested':False,'default_live_enabled':False}
    def worker():
        # Borrow the worker thread attachment for restoration only. Never query
        # its properties, inspect attached windows, or switch input desktops.
        original=thread_desk(tid())
        hd=None
        if not original:
            result['unavailable']=['thread_attachment',c.get_last_error()]
            return
        try:
            c.set_last_error(0)
            hd=new_desk('W02_'+secrets.token_hex(16),None,None,0,0x83,None)
            code=c.get_last_error()
            if not hd or code==183 or not assign(hd):
                result['unavailable']=['isolated_desktop',code if not hd or code==183 else c.get_last_error()]
                return
            old=dpi_context(-4) # DPI_AWARENESS_CONTEXT_PER_MONITOR_AWARE_V2
            if not old:
                result['unavailable']=['pmv2',c.get_last_error()]
                return
            lab=Lab(result)
            try:
                lab.exercise()
            finally:
                lab.cleanup()
                result['dpi_restored']=bool(dpi_context(old))
        except Exception as exc:
            result['error']=[type(exc).__name__,str(exc)[:138]]
        finally:
            if hd:
                result['thread_detached']=bool(assign(original))
                if not result['thread_detached']:
                    result['detach_error']=c.get_last_error()
                result['desktop_closed']=bool(close_desk(hd))
                if not result['desktop_closed']:
                    result['close_error']=c.get_last_error()
    t=threading.Thread(target=worker)
    t.start()
    t.join()
    return result
