"""Hard geometry on real traversed directed edges. No route instructions are inferred from cell adjacency."""
from __future__ import annotations
import hashlib
import math
from collections import Counter, defaultdict

W, H = 15, 8
DIRECTIONS = {(1, 0): "east", (-1, 0): "west", (0, -1): "north", (0, 1): "south"}
def cell(p): return W*p[1]+p[0]
def xy(k): return k%W, k//W
def add(a,b): return a[0]+b[0],a[1]+b[1]
def sub(a,b): return a[0]-b[0],a[1]-b[1]
def man(a,b): return abs(a[0]-b[0])+abs(a[1]-b[1])
def inside(p): return 0<=p[0]<W and 0<=p[1]<H
def adj(p): return [q for d in DIRECTIONS if inside(q:=add(p,d))]
class Rejected(ValueError):
    def __init__(self,code,at=None,detail=None):
        self.code,self.at,self.detail=code,at,detail
        super().__init__(code)
    def row(self):return {k:v for k,v in (("code",self.code),("at",self.at),("detail",self.detail)) if v is not None}

def expand(path):
    out=[tuple(path[0])]
    for p in path[1:]:
        q=out[-1];dx,dy=sub(p,q)
        if bool(dx)==bool(dy):raise Rejected("GEOM_NONAXIAL_OR_ZERO",list(q))
        d=(int(math.copysign(1,dx)) if dx else 0,int(math.copysign(1,dy)) if dy else 0)
        out.extend((q[0]+d[0]*n,q[1]+d[1]*n) for n in range(1,abs(dx)+abs(dy)+1))
    return out

def bends(lane):
    return [tuple(p) for i,p in enumerate(lane) if i in (0,len(lane)-1) or sub(p,lane[i-1])!=sub(lane[i+1],p)]

def fingerprint(lanes):
    # Expanded directed paths remove arbitrary collinear authoring points. Keep endpoint role.
    options=[]
    for sx,sy in ((1,1),(-1,1),(1,-1),(-1,-1)):
        paths=[[(sx*x,sy*y) for x,y in l] for l in lanes]
        u=min(x for l in paths for x,y in l);v=min(y for l in paths for x,y in l)
        options.append(tuple(sorted(tuple((x-u,y-v) for x,y in l) for l in paths)))
    return hashlib.sha256(repr(min(options)).encode("ascii")).hexdigest()

def choose_home(lanes,central):
    # Fit a continuation or a short side bay. Never copy the P12 road warp.
    goal=lanes[0][-1]
    roads=set().union(*map(set,lanes))
    incoming={sub(l[-1],l[-2]) for l in lanes}
    options=[]
    if len(incoming)==1:
        d=next(iter(incoming));dst=add(goal,d)
        if inside(dst) and dst not in roads:options.append((False,dst,d,goal,0))
        # A border-facing terminus can retreat one step without losing an entrance or junction.
        if not options and min(map(len,lanes))>=11 and all(l[-2]==lanes[0][-2] and sub(l[-2],l[-3])==d for l in lanes):
            options.append((False,goal,d,lanes[0][-2],1))
    for d in DIRECTIONS:
        h=add(goal,d)
        if h in roads or not inside(h):continue
        if any(add(h,side) in roads for side in DIRECTIONS if add(h,side)!=goal):continue
        if len(incoming)==1 and d==next(iter(incoming)) and options:continue
        options.append((True,h,d,h,0))
    scored=[]
    for spur,home,d,end,trim in options:
        if central and (home[0] in (0,14) or home[1] in (0,7)):continue
        # Need breathing room past the sill; a nearby nontraversed parallel road is not a usable apron.
        behind=add(end,d)
        if behind!=home and behind in roads:continue
        around=sum(1 for p in roads if p!=end and man(p,home)<=2)
        score=around*2 + (5 if spur and len(incoming)==1 else 0) + (4 if home[0] in (0,14) and d[0] else 0)
        scored.append((score,spur,home,d,end,trim))
    if not scored:raise Rejected("HOME_NO_CLEAR_APPROACH",list(goal))
    _,spur,home,d,end,trim=min(scored)
    patched=[l[:-1] if trim else (l+[home] if spur else l[:]) for l in lanes]
    return patched,home,spur,goal,DIRECTIONS[(-d[0],-d[1])]

def components(lanes):
    prev,nxt=defaultdict(set),defaultdict(set)
    roads=set()
    for l in lanes:
        if len(l)<9 or len(l)>72:raise Rejected("GEOM_LANE_LENGTH",list(l[0]),len(l)-1)
        if len(set(l))!=len(l):raise Rejected("GEOM_SELF_CROSS",list(l[0]))
        for p in l:
            if not inside(p):raise Rejected("GEOM_OUT_OF_BOUNDS",list(p))
        roads.update(l)
        for a,b in zip(l,l[1:]):
            if man(a,b)!=1:raise Rejected("GEOM_STEP",list(a),list(b))
            nxt[a].add(b);prev[b].add(a)
    if len({l[-1] for l in lanes})!=1:raise Rejected("GEOM_MULTIPLE_GOALS")
    if len({l[0] for l in lanes})!=len(lanes):raise Rejected("GEOM_DUPLICATE_MOUTH")
    for a,kids in nxt.items():
        if len(kids)>1:raise Rejected("GEOM_REVERSE_OR_SPLIT",list(a))
    for l in lanes:
        if l[0] in prev:raise Rejected("GEOM_GATE_ON_OTHER_LANE",list(l[0]))
    return roads,prev,nxt

def fixtures(lanes,road,home,kind):
    out=None
    if kind=="outpost":
        l=lanes[0];options=[]
        for a,b in zip(bends(l),bends(l)[1:]):
            if a[1]!=b[1] or man(a,b)<3:continue
            n=man(a,b);off=l.index(a);dx=int(math.copysign(1,b[0]-a[0]))
            for k in range(2*n+1):
                steps=k*.5;ratio=(off+steps)/(len(l)-1)
                # Distance along the actual marched route, not the screen midpoint or turn count.
                # Round-tripped combat snapshots historically require an absolute distance <1800.
                if not (.40<=ratio<=.60 and (off+steps)*56<1800 and min(steps,n-steps)>=1.5):continue
                # At least one adjacent farmable guard foot on this actual straight, plus a separate rear line.
                place=(a[0]+steps*dx,a[1]);anchor=(int(math.floor(place[0]+.5)),a[1])
                # At a half-cell center the two *straddling* real path cells each have
                # an adjacent side foot. No diagonal over roads, no arbitrary 3x3 halo.
                feet=sorted({(x,a[1]+dy) for x in {math.floor(place[0]),math.ceil(place[0])}
                             for dy in (-1,1) if inside((x,a[1]+dy)) and
                             (x,a[1]+dy) not in road and (x,a[1]+dy)!=home},key=cell)
                if not feet:continue
                # A second, independently deployable line must hit *before* the post:
                # use side-adjacent cells along the earlier path, never the post's own flank.
                before={q for p in l[2:math.floor(off+steps)-2] for q in adj(p)
                        if q not in road and q!=home and q not in feet}
                if not before:continue
                options.append((abs(ratio-.5),abs(steps-n*.5),off+steps,ratio,anchor,place,dx,feet,sorted(before,key=cell)))
        if not options:raise Rejected("GOAL_OUTPOST_NO_HORIZONTAL_MIDPOINT")
        _,_,steps,ratio,p,place,dx,feet,before=min(options)
        out={"lane":0,"cell":cell(p),"progress":ratio,"position_ratio":ratio,"at_steps":steps,"distance_px":steps*56,
             "point":[60+56*place[0],88+56*place[1]],"facing":"west" if dx>0 else "east","face":-dx,"guard_feet":[cell(x) for x in feet],
             "policy":"route-middle-v1","approach_feet":[cell(x) for x in before]}
    fs=[];ends={l[0] for l in lanes}|{lanes[0][-1]}
    for l in lanes:
        candidates=[p for p in l[2:-2] if p not in ends and all(man(p,q)>=3 for q in fs) and (not out or man(p,xy(out["cell"]))>=2)]
        if not candidates:raise Rejected("GEOM_FACILITY_SPACING",list(l[0]))
        # prefer lane-exclusive cells before a common tail
        q=min(candidates,key=lambda p:(sum(p in x for x in lanes),abs(l.index(p)-len(l)*.49),cell(p)))
        fs.append(q)
    return out,list(map(cell,fs))

