"""W02 synthetic observations only. Never returns or acts on a native handle."""
from dataclasses import dataclass
from typing import Optional
Rect=tuple[int,int,int,int] # left, top, right, bottom; half-open

@dataclass(frozen=True)
class Item:
    key:int
    role:str
    frame:Optional[Rect]
    dpi:int=96
    visible:bool=True
    iconic:bool=False
    zoomed:bool=False
    cloak:Optional[int]=0
    here:Optional[bool]=True
    trusted:bool=True

def valid(r):
    return bool(r and r[0]<r[2] and r[1]<r[3])

def inside(r,area):
    return area[0]<=r[0] and area[1]<=r[1] and r[2]<=area[2] and r[3]<=area[3]

def intersects(a,b):
    return max(a[0],b[0])<min(a[2],b[2]) and max(a[1],b[1])<min(a[3],b[3])

def spans(r,m):
    # Also block large borderless surfaces near the monitor edges.
    return r[0]<=m[0]+2 and r[1]<=m[1]+2 and r[2]>=m[2]-2 and r[3]>=m[3]-2

BLOCKED={'own','menu','furniture','overlay','game','helper'}
def inspect(rows,target,screen,work,*,complete=False,fullscreen=None):
    if not valid(screen) or not valid(work) or not inside(work,screen):
        return 'work_unknown',None
    if fullscreen is not False:
        return 'fullscreen_or_unknown',None
    if complete is not True or not target or len(rows)>64:
        return 'uncertain_set',None
    unique={}
    for item in rows:
        if item.key<=0 or item.key in unique and unique[item.key]!=item:
            return 'ambiguous',None
        unique[item.key]=item
    if target not in unique:
        return 'gone',None
    x=unique[target]
    if x.role in BLOCKED:
        return 'self',None
    if x.role!='candidate':
        return 'unknown_owner',None
    if not x.visible: return 'hidden',None
    if x.iconic: return 'minimized',None
    if x.zoomed: return 'maximized',None
    if x.here is not True: return 'other_or_unknown_desktop',None
    if x.cloak!=0: return 'cloaked_or_unknown',None
    if not x.trusted or x.dpi<=0 or not valid(x.frame):
        return 'unknown_geometry',None
    if spans(x.frame,screen):
        return 'fullscreen',None
    if not inside(x.frame,work): return 'offscreen_or_partial',None
    for other in unique.values():
        if other.key==target or not other.visible or other.iconic or other.here is False or other.cloak in (1,2,4):
            continue
        if other.here is not True or other.cloak!=0 or not other.trusted or other.dpi<=0 or not valid(other.frame):
            return 'uncertain_blocker',None
        if spans(other.frame,screen):
            return 'fullscreen',None
        # Never guess whether an overlap is behind, transparent, or clipped.
        if intersects(other.frame,x.frame):
            return 'overlap',None
    return 'candidate',x.frame

class Probe:
    """A time-bounded stable sample, not an authority to act or move."""
    def __init__(self):
        self.reset()
    def reset(self):
        self.stamp=None
        self.last=None
        self.accepted=False
    def ready(self,now):
        if self.last is not None and not 0<=now-self.last<=750:
            self.reset()
        return self.accepted
    def sample(self,now,revision,rows,key,screen,work,*,armed=False,context='off',complete=False,fullscreen=None):
        if armed is not True or context!='companion' or revision<=0:
            self.reset()
            return 'inactive'
        self.ready(now)
        reason,frame=inspect(rows,key,screen,work,complete=complete,fullscreen=fullscreen)
        if reason!='candidate':
            self.reset()
            return reason
        signature=(revision,key,screen,work,frame,tuple(sorted({item.key:item for item in rows}.items())))
        if self.stamp!=signature:
            prior=self.stamp
            self.stamp,self.last,self.accepted=signature,now,False
            return 'changed' if prior else 'settling'
        # A duplicate or too-early sample cannot promote or refresh a target.
        if now-self.last<450:
            return 'duplicate'
        self.accepted=True
        self.last=now
        return 'stable'

def run_pure():
    from dataclasses import replace
    out=[]
    screen=(0,0,1440,960)
    work=(0,0,1440,912)
    target=Item(11,'candidate',(308,115,822,492))
    def test(rows,expect,**kwargs):
        flags={'complete':True,'fullscreen':False}
        flags.update(kwargs)
        why,pos=inspect(rows,11,screen,work,**flags)
        assert why==expect and (pos is None)==(why!='candidate'), (why,expect)
        out.append(why)
    test([target],'candidate')
    for role in sorted(BLOCKED):
        test([replace(target,role=role)],'self')
    test([replace(target,role='unknown')],'unknown_owner')
    test([], 'gone')
    test([target,target], 'candidate')
    test([target,replace(target,dpi=120)], 'ambiguous')
    test([target], 'uncertain_set', complete=False)
    test([target]*65,'uncertain_set')
    for value in [None,True]:
        test([target],'fullscreen_or_unknown',fullscreen=value)
    for field,values,why in [('visible',[False],'hidden'),('iconic',[True],'minimized'),('zoomed',[True],'maximized'),
                            ('here',[False,None],'other_or_unknown_desktop'),('cloak',[None,1,2,4,6],'cloaked_or_unknown'),
                            ('dpi',[0],'unknown_geometry'),('trusted',[False],'unknown_geometry'),
                            ('frame',[None,(3,5,3,11)],'unknown_geometry'),('frame',[screen,(1,1,1438,958)],'fullscreen'),
                            ('frame',[(-88,7,125,144),(-820,222,-542,456),(100,840,720,940)],'offscreen_or_partial')]:
        for value in values:
            test([replace(target,**{field:value})],why)
    overlay=Item(12,'menu',(510,302,818,480))
    for role in ('candidate','furniture','own','menu','overlay','unknown'):
        test([target,replace(overlay,role=role)],'overlap')
    test([target,replace(overlay,frame=None)],'uncertain_blocker')
    test([target,replace(overlay,here=None)],'uncertain_blocker')
    test([target,replace(overlay,frame=screen)],'fullscreen')
    test([target,replace(overlay,frame=(822,120,872,220))],'candidate')
    test([target,replace(overlay,visible=False)],'candidate')
    test([target,replace(overlay,iconic=True)],'candidate')
    test([target,replace(overlay,cloak=2)],'candidate')
    test([target,replace(overlay,here=False)],'candidate')
    def send(p,t,rows=(target,),rev=1,w=work,mode='companion'):
        return p.sample(t,rev,rows,11,screen,w,armed=True,context=mode,complete=True,fullscreen=False)
    scenarios={}
    for key,scenario in {
        'changed_bounds':{'rows':[replace(target,frame=(310,115,824,492))]},
        'disappeared':{'rows':[]},'overlay':{'rows':[target,overlay]},
        'new_desktop_epoch':{'rev':2},'changed_work':{'w':(0,48,1440,960)},
        'changed_dpi':{'rows':[replace(target,dpi=144)]},'lost_dpi':{'rows':[replace(target,dpi=0)]},
        **{k:{'mode':k} for k in ['typing','hidden','focus','locked','reduced','quiet','menu','no_request','drag','off']}
    }.items():
        p=Probe()
        assert send(p,0)=='settling' and send(p,0)=='duplicate' and send(p,449)=='duplicate'
        assert not p.ready(449) and send(p,450)=='stable' and p.ready(451)
        why=send(p,460,**scenario)
        assert why not in ('stable','duplicate') and not p.ready(460),key
        scenarios[key]=why
    p=Probe()
    assert p.sample(0,1,[target],11,screen,work)=='inactive'
    assert send(p,0)=='settling' and send(p,450)=='stable' and send(p,899)=='duplicate'
    assert p.ready(1200) and not p.ready(1201) and send(p,1202)=='settling'
    assert send(p,1652)=='stable' and not p.ready(972)
    for idx in range(1,40):
        x=replace(target,frame=(300+idx,100,800+idx,410))
        assert send(p,1700+idx*450,[x])!='stable' and not p.accepted
    # Synthetic PMv2 pixel-space geometry: never multiply the physical frame by DPI.
    coords=[]
    for scale in [96,120,144,192]:
        for offset in [0,-2032]:
            local=replace(target,frame=(offset+17,75,offset+645,498),dpi=scale)
            mon=(offset,-100,offset+1920,980)
            safe=(offset,-100,offset+1920,940)
            answer=inspect([local],11,mon,safe,complete=True,fullscreen=False)
            assert answer==('candidate',local.frame)
            coords.append([scale,offset,local.frame])
    return {'filters':out,'invalidation':scenarios,'coordinate_fixtures':coords,
            'moving_not_stable':39,'duplicate_cannot_refresh':True,'expired_after_ms':750}
