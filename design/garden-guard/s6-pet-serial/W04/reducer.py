"""W04 test reducer: only same-process private list rectangles; no live provider."""
from dataclasses import dataclass, replace

MIN_MS, TTL_MS = 450, 750
MAX_ROWS = 48

@dataclass(frozen=True)
class Proof:
    private: bool = False
    allowed: bool = False
    wanted: bool = False
    companion: bool = False
    exposed: bool = False
    visible: bool = False
    complete: bool = False
    physical: bool = False
    work: tuple = ()
    view: tuple = ()
    blockers: tuple = ()
    generation: int = 0
    dpi: int = 0

def valid(box):
    return (type(box) is tuple and len(box)==4 and all(type(v) is int and -2**30 < v < 2**30 for v in box)
            and box[0] < box[2] and box[1] < box[3])

def inside(a,b):
    return a[0]<=b[0] and a[1]<=b[1] and b[2]<=a[2] and b[3]<=a[3]

def intersects(a,b):
    return a[0]<b[2] and a[1]<b[3] and a[2]>b[0] and a[3]>b[1]

def gate(p):
    # No geometry fetch unless the entire test surface is known and clear.
    for attr in ('private','allowed','wanted','companion','exposed','visible','complete','physical'):
        if getattr(p,attr) is not True:
            return "missing_"+attr
    if type(p.generation) is not int or p.generation<=0 or type(p.dpi) is not int or p.dpi<=0:
        return 'unknown_identity'
    if not valid(p.work) or not valid(p.view) or not inside(p.work,p.view):
        return 'viewport'
    if type(p.blockers) is not tuple or len(p.blockers)>64 or not all(valid(r) for r in p.blockers):
        return 'unknown_cover'
    if any(intersects(r,p.view) for r in p.blockers):
        return 'covered'
    return ''

def collect(p,read):
    why=gate(p)
    if why:
        return why,()
    try:
        rows=read()
    except (OSError,TimeoutError):
        return 'inaccessible',()
    if type(rows) is not tuple or not 1<=len(rows)<=MAX_ROWS:
        return 'count',()
    boxes=[]
    for item in rows:
        if type(item) is not tuple or len(item)!=2:
            return 'invalid',()
        bounds,icon=item
        if not valid(bounds) or not valid(icon) or not inside(bounds,icon):
            return 'invalid',()
        if not inside(p.view,bounds):
            return 'clipped',()
        if any(intersects(b,bounds) for b in boxes):
            return 'overlap',()
        boxes.append(bounds)
    return 'controlled',tuple(boxes)

class Lease:
    def __init__(self):
        self.clear()
    def clear(self):
        self.pending=None
        self.at=-1
        self.candidate=()
    def alive(self,now):
        if not 0<=now-self.at<=TTL_MS:
            self.clear()
        return bool(self.candidate)
    def sample(self,p,read,now):
        status,boxes=collect(p,read)
        if status!='controlled':
            self.clear()
            return status
        key=(p,boxes)
        if self.pending!=key or not 0<=now-self.at<=TTL_MS:
            self.clear()
            self.pending=key
            self.at=now
            return 'pending'
        if now-self.at<MIN_MS:
            return 'early'
        self.candidate=boxes
        self.at=now
        return 'stable'

def synthetic():
    # Negative monitor, nonempty icon and larger reservation; synthetic only.
    p=Proof(True,True,True,True,True,True,True,True,(-1460,-550,0,500),
            (-1380,-420,-100,450),(),1,192)
    rows=(((-950,-198,-830,-95),(-922,-194,-858,-130)),
          ((-775,-201,-660,-98),(-753,-197,-689,-133)))
    test=lambda:rows
    out={}
    assert collect(p,test)==('controlled',tuple(r[0] for r in rows))
    denied=dict(non_fixture={'private':False}, no_permission={'allowed':False}, no_demand={'wanted':False},
                inactive={'companion':False}, desktop_covered={'exposed':False}, icons_hidden={'visible':False},
                incomplete={'complete':False}, mixed_dpi={'physical':False}, unknown_dpi={'dpi':0},
                invalid_generation={'generation':0}, unavailable_work={'work':()},
                monitor_removed={'work':(-300,-400,0,300)}, unknown_cover={'blockers':((),)},
                partial_cover={'blockers':((-1100,-120,-940,-102),)})
    def forbidden():
        raise AssertionError('read before proven visible')
    for reason,changes in denied.items():
        why,boxes=collect(replace(p,**changes),forbidden)
        assert why!='controlled' and not boxes
        out[reason]=why
    malformed={'none':(), 'non_geometry':(None,), 'too_many':rows*25, 'duplicate':rows[:1]*2,
        'overlap':(rows[0],((-856,-155,-784,-70),(-841,-129,-798,-91))),
        'partial':((( -1410,100,-1310,200),(-1400,130,-1320,195)),),
        'zero':((( -1010,130,-1010,240),(-1010,152,-1010,212)),),
        'wrong_extent':((rows[0][1],rows[0][0]),)}
    for reason,items in malformed.items():
        why,boxes=collect(p,lambda:items)
        assert why!='controlled' and not boxes
        out[reason]=why
    for error in (PermissionError,TimeoutError):
        def unavailable():
            raise error()
        status,boxes=collect(p,unavailable)
        assert status=='inaccessible' and not boxes
        out[error.__name__]=status
    shifted=tuple(tuple((x+11,y-27,r+11,b-27) for x,y,r,b in item) for item in rows)
    for reason,what in [('removed',()),('reordered',rows[::-1]),('moved',shifted),('generation',rows),('dpi',rows),
                        ('lost_proof',rows),('expired',rows),('clock_rewind',rows)]:
        s=Lease()
        assert s.sample(p,test,0)=='pending' and s.sample(p,test,200)=='early' and not s.candidate
        assert s.sample(p,test,470)=='stable' and s.alive(1200)
        q=replace(p,generation=2) if reason=='generation' else replace(p,dpi=144) if reason=='dpi' else replace(p,complete=False) if reason=='lost_proof' else p
        if reason=='expired':
            assert not s.alive(1221)
        else:
            s.sample(q,lambda:what,455 if reason=='clock_rewind' else 1205)
        assert not s.candidate
        out['clear_'+reason]='withdrawn'
    # Visibility/permission loss must revoke even between refreshes, with
    # zero list reads. Stable controls cannot stay cached or silently reopen.
    for reason,changes in denied.items():
        s=Lease()
        assert s.sample(p,test,0)=='pending' and s.sample(p,test,470)=='stable'
        s.sample(replace(p,**changes),forbidden,500)
        assert not s.candidate and not s.pending
        assert s.sample(p,test,520)=='pending' and not s.candidate
        out['revoke_'+reason]='withdrawn'
    return {'control_bounds':[r[0] for r in rows], 'rejections':out, 'third_party_enabled':False}
