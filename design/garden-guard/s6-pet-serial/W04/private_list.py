"""Win10 native lab: hidden noninteractive private desktop, our own ListView only.
No enumeration, UIA tree, shell, text, pixel, keyboard or pointer APIs.
"""
from pathlib import Path
import ctypes as c
from ctypes import wintypes as w
import sys, time, secrets, threading
from reducer import Proof,Lease,collect,MAX_ROWS

# Reuse W02's private-thread window creation, PMv2 checks and cost sampler.
sys.path.insert(0,str(Path(__file__).resolve().parent.parent/'W02'))
import lab as own
U=own.U
C=own.winlib('comctl32')
P=c.c_void_p
I=c.c_int
class Init(c.Structure):
    _fields_=[('sz',w.DWORD),('types',w.DWORD)]
class Entry(c.Structure):
    # LVITEMW. Only LVIF_IMAGE, item number and iImage are used.
    _fields_=[('mask',w.UINT),('index',I),('subitem',I),('state',w.UINT),
              ('stateMask',w.UINT),('unused',P),('size',I),('image',I),
              ('param',c.c_ssize_t),('indent',I),('group',I),('columns',w.UINT),
              ('col',P),('format',P),('groupIndex',I)]
init=own.api(C,'InitCommonControlsEx',w.BOOL,c.POINTER(Init))
blank_images=own.api(C,'ImageList_Create',P,I,I,w.UINT,I,I)
allocate=own.api(C,'ImageList_SetImageCount',w.BOOL,P,w.UINT)
discard=own.api(C,'ImageList_Destroy',w.BOOL,P)
local_message=own.api(U,'SendMessageW',c.c_ssize_t,w.HWND,w.UINT,c.c_size_t,c.c_ssize_t)
project=own.api(U,'ClientToScreen',w.BOOL,w.HWND,c.POINTER(w.POINT))
client=own.api(U,'GetClientRect',w.BOOL,w.HWND,c.POINTER(w.RECT))
HOST=(134,72,1130,694)
OFF=(23,29)
EXT=(932,560)
VIEW=(HOST[0]+OFF[0],HOST[1]+OFF[1],HOST[0]+OFF[0]+EXT[0],HOST[1]+OFF[1]+EXT[1])
COUNT=12
LVM_GETITEMCOUNT=0x1004
LVM_GETITEMRECT=0x100E
LVM_INSERTITEMW=0x104D
LVM_SETIMAGELIST=0x1003

class PrivateList(own.Lab):
    def __init__(self,result):
        super().__init__(result)
        self.child=None
        self.images=None
        self.reads=0
        self.sequence=0
        self.lease=Lease()
        self.result['own_list_created']=False
        self.result['own_list_removed']=False

    def setup(self):
        flags=Init(c.sizeof(Init),1)  # ICC_LISTVIEW_CLASSES
        assert init(c.byref(flags)), 'no private list class'
        self.add(1,'fixture',HOST)
        # WS_CHILD | WS_VISIBLE | LVS_ICON | LVS_AUTOARRANGE | LVS_SHAREIMAGELISTS
        self.child=own.create(0,'SysListView32',None,0x50000140,*OFF,*EXT,self.live[1],None,None,None)
        if not self.child:
            raise OSError('private ListView unavailable')
        self.result['own_list_created']=True
        self.images=blank_images(40,40,32,1,1)
        assert self.images and allocate(self.images,1), 'blank slot'
        # One blank image slot. No text buffer or filesystem items. The two
        # setup messages below never run after this private fixture is built.
        local_message(self.child,LVM_SETIMAGELIST,0,self.images)
        for i in range(COUNT):
            item=Entry(mask=2,index=i,image=0)
            assert local_message(self.child,LVM_INSERTITEMW,0,c.addressof(item))==i, 'synthetic item setup'
        self.no_focus()
        self.sequence=1

    def screen(self,x,y):
        p=w.POINT(x,y)
        if not project(self.child,c.byref(p)):
            raise OSError('coordinate mapping')
        return (p.x,p.y)

    def box(self,idx,portion):
        r=w.RECT()
        r.left=portion  # LVIR_BOUNDS=0 or LVIR_ICON=1
        if not local_message(self.child,LVM_GETITEMRECT,idx,c.addressof(r)):
            raise OSError('geometry unavailable')
        return self.screen(r.left,r.top)+self.screen(r.right,r.bottom)

    def read(self):
        assert self.child and self.sequence==1
        self.reads+=1
        count=local_message(self.child,LVM_GETITEMCOUNT,0,0)
        if not 1<=count<=MAX_ROWS:
            return ()
        result=tuple((self.box(i,0),self.box(i,1)) for i in range(count))
        if count!=local_message(self.child,LVM_GETITEMCOUNT,0,0):
            raise OSError('item count changed')
        return result

    def proof(self):
        # "Exposed" describes *our artificial surface* with a known set of
        # fixture occluders; never infer real desktop exposure this way.
        if not self.child or not own.is_visible(self.child) or not own.is_visible(self.live[1]):
            return Proof(private=True,allowed=True,wanted=True,companion=True,exposed=True)
        r=w.RECT()
        if not client(self.child,c.byref(r)):
            return Proof()
        view=self.screen(r.left,r.top)+self.screen(r.right,r.bottom)
        blockers=[]
        for key in self.live:
            if key==1:
                continue
            if not own.is_visible(self.live[key]) or not own.get_rect(self.live[key],c.byref(r)):
                return Proof()
            blockers.append(own.bounds(r))
        scale=own.dpi(self.child)
        return Proof(True,True,True,True,True,True,True,
                     view==VIEW and scale>0 and scale==own.dpi(self.live[1]),
                     own.WORK,view,tuple(blockers),self.sequence,scale)

    def exercise(self):
        self.no_focus()
        self.setup()
        t0=time.perf_counter()
        def sample(tag):
            start=self.reads
            proof=self.proof()
            now=round((time.perf_counter()-t0)*1000)
            status=self.lease.sample(proof,self.read,now)
            self.no_focus()
            self.result['samples'][tag]={'ms':now,'status':status,'visible_style':bool(own.is_visible(self.child)),
                 'reads':self.reads-start,'candidate_count':len(self.lease.candidate)}
            return status

        assert sample('initial')=='pending', 'first read: see rejection reason'
        time.sleep(.475)
        assert sample('still')=='stable', 'second read: not stable'
        before=self.read()
        assert len(before)==COUNT
        self.result.update({'work':own.WORK,'view':self.proof().view,'dpi':self.proof().dpi,
            'items':before,'count':len(before),'coords':'left top right bottom; far edges exclusive; physical pixels; synthetic only'})
        # IsWindowVisible remains true with a covering window. We do not read
        # any row while covered, not even when just one corner is obstructed.
        l,t,r,b=before[0][0]
        for tag,rect in (('partial',(l+1,t+1,l+16,t+17)),('full',HOST)):
            self.add(2,'cover',rect)
            assert sample(tag)=='covered' and self.result['samples'][tag]['visible_style']
            assert not self.lease.candidate and self.result['samples'][tag]['reads']==0
            self.remove(2)
        own.show(self.child,0)
        assert sample('hidden_list')=='missing_visible' and self.result['samples']['hidden_list']['reads']==0
        own.show(self.child,8) # SW_SHOWNA, test list only
        own.show(self.live[1],0)
        assert sample('hidden_surface')=='missing_visible' and self.result['samples']['hidden_surface']['reads']==0
        own.show(self.live[1],8)
        assert sample('restored')=='pending'
        time.sleep(.475)
        assert sample('stable_again')=='stable'
        assert self.read()==before
        def clear():
            status,boxes=collect(self.proof(),self.read)
            assert status=='controlled' and len(boxes)==COUNT
        self.result['timings']={'uncovered':own.measure(clear,48)}
        self.add(2,'cover',HOST)
        baseline=self.reads
        def blocked():
            status,boxes=collect(self.proof(),self.read)
            assert status=='covered' and not boxes
        self.result['timings']['covered']=own.measure(blocked,48)
        assert self.reads==baseline and sample('withdrawn')=='covered' and not self.lease.candidate
        self.remove(2)
        assert self.read()==before
        self.result['geometry_unchanged']=True
        self.result['rejected_visible_style_count']=sum(s['visible_style'] and s['status']=='covered' for s in self.result['samples'].values())
        self.remove_list()
        assert sample('removed')=='missing_visible' and self.result['samples']['removed']['reads']==0
        self.result['geometry_fetches']=self.reads

    def remove_list(self):
        if self.child:
            assert own.destroy(self.child), 'private list teardown'
            self.child=None
            self.result['own_list_removed']=True
        if self.images:
            assert discard(self.images), 'blank slot teardown'
            self.images=None
            self.result['blank_slot_freed']=True
        self.no_focus()

    def cleanup(self):
        try:
            self.remove_list()
        finally:
            super().cleanup()

def probe():
    result={'source':'synthetic blank same-thread ListView on private Win32 desktop',
            'user_desktop_queried':False,'real_shell_icons':False,'provider_enabled':False}
    def worker():
        original=own.thread_desk(own.tid())
        desk=None
        if not original:
            result['unavailable']='thread_attachment'
            return
        try:
            c.set_last_error(0)
            desk=own.new_desk('W04_'+secrets.token_hex(16),None,None,0,0x83,None)
            if not desk or c.get_last_error()==183 or not own.assign(desk):
                result['unavailable']='isolated_desktop'
                return
            old=own.dpi_context(-4)
            if not old:
                result['unavailable']='pmv2'
                return
            test=PrivateList(result)
            try:
                test.exercise()
            finally:
                try:
                    test.cleanup()
                finally:
                    result['dpi_restored']=bool(own.dpi_context(old))
        except Exception as exc:
            result['error']=[type(exc).__name__,str(exc)[:135]]
        finally:
            if desk:
                result['thread_detached']=bool(own.assign(original))
                result['desktop_closed']=bool(own.close_desk(desk))
    thread=threading.Thread(target=worker)
    thread.start()
    thread.join()
    return result
