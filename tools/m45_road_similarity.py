"""Directed route identity and soft template pressure across the entire Q production catalogue.

Compare full paths including origin/goal roles, independent of lane names and
of any D4 isometry. Near comparisons also test a one-cell bounding-box drift:
changing one elbow must not reset the rest of a road's identity.
"""
from __future__ import annotations
from functools import lru_cache
from hashlib import sha256
from itertools import permutations

VERSION = "global-road-v2"
GRID = 24
DIR = {(1,0):0, (0,1):1, (-1,0):2, (0,-1):3}

def _forms(paths):
    for transpose in (False, True):
        for sx,sy in ((1,1),(-1,1),(1,-1),(-1,-1)):
            lanes=[[(sx*(y if transpose else x),sy*(x if transpose else y)) for x,y in line] for line in paths]
            mx=min(x for line in lanes for x,_ in line);my=min(y for line in lanes for _,y in line)
            yield tuple(sorted(tuple((x-mx,y-my) for x,y in l) for l in lanes))

@lru_cache(maxsize=2048)
def _describe(paths):
    forms=tuple(_forms(paths));n=len(paths)
    exact=sha256(repr(min(forms)).encode("ascii")).hexdigest()
    masks=[]
    for f in forms:
        edges=starts=ends=0
        for line in f:
            def pos(a):return ((a[1]+2)*GRID+a[0]+2)*4
            starts|=1<<pos(line[0]);ends|=1<<pos(line[-1])
            for a,b in zip(line,line[1:]):
                edges|=1<<(pos(a)+DIR[b[0]-a[0],b[1]-a[1]])
        masks.append((edges,starts,ends))
    return exact,tuple(masks),tuple(sorted(len(l)-1 for l in paths))

def _paths(r):return tuple(tuple(tuple(a) for a in l) for l in r['expanded'])
def _sig(report):return (report or {}).get('tactical_signature',{})
def _fam(r):return r.get('lineage',{}).get('similarity_family') or r.get('family','')
def _family_weight(r):return max(.1,min(1.,float(r.get('lineage',{}).get('repetition_weight',1.))))
def _shift(z,k):return z<<k if k>=0 else z>>(-k)
def _compare(desc1,desc2,a,b):
    if desc1[0]==desc2[0]:
        return dict(reject=True,code="GLOBAL_D4_IDENTICAL",score=1.,edge_iou=1.,endpoint_match=1.,tactical_similarity=1.,penalty=100.)
    first=desc1[1][0]; edge,starts,ends=first
    ea=edge.bit_count();best=(0.,0.);nr=len(desc1[2]);same_lanes=nr==len(desc2[2])
    for other,os,oe in desc2[1]:
        eb=other.bit_count()
        for dx,dy in ((0,0),(-1,0),(1,0),(0,1),(0,-1),(-1,-1),(1,-1),(-1,1),(1,1)):
            off=(dy*GRID+dx)*4
            common=(edge&_shift(other,off)).bit_count()
            ratio=common/max(1,ea+eb-common)
            if ratio<best[0]:continue
            match=((starts&_shift(os,off)).bit_count()+(ends&_shift(oe,off)).bit_count())/max(
                starts.bit_count()+ends.bit_count(),os.bit_count()+oe.bit_count(),1)
            best=max(best,(ratio,match))
    iou,end=best
    sig_a,sig_b=_sig(a),_sig(b)
    metrics=("early_access","late_access","cross_access","shared_fraction","repeat_access","fire_cover")
    ds=[abs(float(sig_a[k])-float(sig_b[k])) for k in metrics if k in sig_a and k in sig_b]
    lengthdiff=sum(abs(x-y)/max(1,x,y) for x,y in zip(desc1[2],desc2[2]))/max(1,nr) if same_lanes else 1.
    tac=max(0.,1.-(.6*sum(ds)/len(ds)+.4*lengthdiff if ds else lengthdiff))
    score=.72*iou+.13*end+.15*tac
    reject=same_lanes and ((iou>=.87 and tac>=.80) or (iou>=.78 and end>=.99 and tac>=.93))
    return dict(reject=reject,code="GLOBAL_LOCAL_CLONE" if reject else "GLOBAL_NEAR" if score>=.67 else "OK",
                score=round(score,5),edge_iou=round(iou,5),endpoint_match=round(end,5),
                tactical_similarity=round(tac,5),penalty=100. if reject else round(max(0.,score-.62)*24.,4))

def audit_pair(route_a,route_b,report_a=None,report_b=None):
    return _compare(_describe(_paths(route_a)),_describe(_paths(route_b)),report_a,report_b)

class GlobalRoadCatalogue:
    def __init__(self):self._entries=[];self._counts={}
    def add(self,id,route,report=None):
        f=_fam(route)
        self._entries.append((str(id),_describe(_paths(route)),report))
        self._counts[f]=self._counts.get(f,0)+1
    def assess(self,route,report=None):
        desc=_describe(_paths(route));best=None;id_=None
        for name,other,sig in self._entries:
            verdict=_compare(desc,other,report,sig)
            if best is None or (verdict['reject'],verdict['score'])>(best['reject'],best['score']):
                best,id_=verdict,name
        best=dict(best or dict(reject=False,code="OK",score=0.,edge_iou=0.,endpoint_match=0.,tactical_similarity=0.,penalty=0.))
        repeats=self._counts.get(_fam(route),0);weight=_family_weight(route)/(1.+repeats*.32)
        best.update(nearest_id=id_,fingerprint=desc[0],template_uses=repeats,template_weight=round(weight,6),
                    penalty=round(best['penalty']+(1.-weight)*4,4),version=VERSION)
        return best

