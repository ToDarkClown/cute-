"""Build/check the private M3-B2 Godot fixtures from Annex A and the B1 atlas.
Read-only by default. No Godot, user profile, production tables or HTML writes.
"""
from __future__ import annotations
import argparse
import csv
import json
import math
import re
import struct
from itertools import combinations
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
DES = ROOT / "design/garden-guard"
OUT = ROOT / "game/tests/m32_blueprints.gd"

def read(p):
    return p.read_text(encoding="utf-8-sig")

def inputs():
    src = DES / "主线地图重构-M3第二批-十二张样板与出怪性能实施交接.md"
    fences = re.findall(r"```json\s*(.*?)\s*```", read(src), re.S)
    assert len(fences) == 1, "expected one Annex A JSON block"
    rows = json.loads(fences[0])
    atlas = {}
    with next(DES.glob("M3B-*.csv")).open(encoding="utf-8-sig", newline="") as f:
        for a in list(csv.reader(f))[1:]:
            region = int(a[0][-2:])
            atlas[region, a[2]] = [a[3].replace("game/", "res://", 1), int(a[4]), int(a[5]), float(a[6]), float(a[7]), int(a[10]), int(a[11])]
    bank_text = read(next(DES.glob("M3B-*.html")))
    bank = json.JSONDecoder().raw_decode(bank_text[bank_text.index("bank=[")+5:])[0]
    return rows, atlas, {b["id"]:b["P"] for b in bank}

def expand(p):
    cells = []
    for (x,y),(a,b) in zip(p,p[1:]):
        assert 0 <= x < 15 and 0 <= y < 8 and 0 <= a < 15 and 0 <= b < 8
        assert (a == x) != (b == y), ("diagonal/zero segment", p)
        dx,dy = int(a>x)-int(a<x),int(b>y)-int(b<y)
        cells += [(x+i*dx,y+i*dy) for i in range(abs(x-a)+abs(y-b))]
    cells.append(tuple(p[-1]))
    assert 9 <= len(cells) <= 71 and len(set(cells)) == len(cells)
    return cells

def man(a,b):
    return abs(a[0]-b[0])+abs(a[1]-b[1])

def cell(k):
    return k%15,k//15

def key(p):
    return p[1]*15+p[0]

def probe(paths,k,r):
    x,y = cell(k)
    hits,runs = set(),[]
    for line in paths:
        inside = False
        n = 0
        for a,b in line:
            hit = (a-x)**2+(b-y)**2 <= r*r
            if hit:
                hits.add((a,b))
                n += not inside
            inside = hit
        runs.append(n)
    return len(hits),runs

def adjacency(lines):
    road = set().union(*map(set,lines))
    return sum((x+1,y) in road for x,y in road)+sum((x,y+1) in road for x,y in road)-len(road)+1

def geom(row,atlas,bank,aliases):
    name = row["sample"]
    lines = list(map(expand,row["P"]))
    assert [len(v)-1 for v in lines] == row["len"]
    if name not in ("P10","P11"):
        original = list(map(expand,bank[row["id"]]))
        ratio = .16 if name=="P07" else .25
        assert all(abs(len(a)-len(b))<=max(3,int((len(b)-1)*ratio)) for a,b in zip(lines,original))
        assert adjacency(lines)<=adjacency(original)+(1 if name=="P07" else 2)
    states = [lines[:2],lines[2:]] if name=="P06" else [lines]
    if name=="P06":
        assert row["P"][0][:4]==row["P"][2][:4] and row["P"][1][:4]==row["P"][3][:4]
        assert all(p[3]==[5,4] for p in row["P"])
        for i in (0,1):
            assert row["P"][i][3:]==row["P"][0][3:] and row["P"][i+2][3:]==row["P"][2][3:]
            assert row["P"][i][4][1]<4<row["P"][i+2][4][1] and len(lines[i])-len(lines[i+2])>=3
        assert {(6,6),(7,6)}<=set(lines[2])-set(lines[0])
    goalcells=set(map(tuple,row["rs"]))
    reserve=set(map(key,goalcells))
    assert all(any(man(l[-1],g)==1 for g in goalcells) for l in lines)
    assert (len(goalcells),len(set(l[-1] for l in lines)))==((2,2) if name=="P10" else (1,1))
    for group in states:
        assert len(set(l[0] for l in group))==len(group)
        nxt={}
        for l in group:
            for p,q in zip(l,l[1:]):
                assert nxt.setdefault(p,q)==q, (name,"crossed/diverging lanes",p)
    for l,f in zip(lines,row["fac"]):
        assert tuple(f) in l[1:-1]
    assert all(man(a,b)>=3 for a,b in combinations(row["fac"],2))
    road=set(map(key,set().union(*map(set,lines))))
    assert not road&reserve
    solids=set()
    soft=set()
    for layer,kind in (("props",solids),("low",soft)):
        for alias,k,cx,cy in row[layer]:
            path,pw,ph,w,h,nx,ny=atlas[row["z"],alias]
            assert path==aliases[alias] and path.startswith("res://"), (name,alias,path,aliases.get(alias))
            png=(ROOT/"game"/path[6:]).read_bytes()
            assert struct.unpack(">II",png[16:24])==(pw,ph)
            assert (nx,ny)==tuple(max(1,math.ceil((n-4)/56)) for n in (w,h))
            x,y=cell(k)
            assert x+nx<=15 and y+ny<=8
            area={key((x+a,y+b)) for a in range(nx) for b in range(ny)}
            assert not area & (road|reserve|solids|soft)
            kind.update(area)
            # B1 centers are rounded to px; allow the prescribed 2px margin plus 0.5px rounding.
            left,top=32+56*x,60+56*y
            assert cx-w/2>=left-2.51 and cx+w/2<=left+nx*56+2.51 and cy-h/2>=top-2.51 and cy+h/2<=top+ny*56+2.51, (name,alias,k,cx,cy,w,h)
    assert solids==set(row["solid"])
    free=set(range(120))-road-reserve-solids-set(row["boxes"])-set(row["seals"])
    assert len(free)==row["free"] and len(row["boxes"])==3
    assert sum(map(len,(road,reserve,solids,row["boxes"],row["seals"],free)))==120
    assert row["high"] in free and set(row["top"][-2:])<=free and set(row["top"])&solids==set(row["hard"])
    for l in lines: assert any(min(man(cell(k),p) for p in l)==1 for k in free)
    boxes=[min(math.dist(cell(k),cell(b))*56 for k in free) for b in row["boxes"]]
    # Nearest *free ground*, not a claim about a recruited guard, unlock tier or combat.
    assert all(v<=204 for v in boxes)
    def score(k,g):
        s,_=probe(g,k,1.1); m,runs=probe(g,k,2.2); l,_=probe(g,k,3.3)
        return 2*s+3*m+.6*l+(sum(bool(x) for x in runs)-1)*3+4*sum(max(0,x-1) for x in runs)
    rankings=[(sum(score(k,g) for g in states)/len(states),k) for k in range(120) if k not in road|reserve]
    rankings.sort(key=lambda q:(-q[0],q[1]))
    top=[]
    for points,k in rankings:
        if points>=rankings[0][0]*.55 and len(top)<5 and all(man(cell(j),cell(k))>=3 for j in top):
            top.append(k)
    assert top == row["top"], (name,"B1 strongest annotations",top,row["top"])
    fronts=[]
    for g in states:
        choices=[k for k in sorted(free) if probe(g,k,2.2)[0]>=5]
        pair=next(((a,b) for a,b in combinations(choices,2) if man(cell(a),cell(b))>=5),None)
        assert pair, (name,"no second free front")
        fronts.append(pair)
    return [len(road),len(reserve),len(solids),3,len(row["seals"]),len(free),fronts,[round(v,1) for v in boxes]]

def build(rows,atlas):
    packed=lambda x: json.dumps(x,ensure_ascii=False,separators=(",",":"))
    lines=["extends RefCounted","## Frozen isolated inputs. Rebuild with tools/check_m32_layout.py --bake.","const ROWS = {"]
    for r in rows:lines.append("\t"+packed(r["sample"])+":"+packed(r)+",")
    lines+=["}","## region-specific CSV sizes; tuple: texture, PNG width/height, display width/height, occupied width/height.","const ART = {"]
    for z in range(1,7):
        used=sorted({p[0] for r in rows if r["z"]==z for p in r["props"]+r["low"]})
        lines.append("\t"+str(z)+":"+packed({k:atlas[z,k] for k in used})+",")
    return "\n".join(lines+["}",""])

def main():
    ap=argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--bake",action="store_true",help="write isolated generated GDScript data")
    args=ap.parse_args()
    rows,atlas,bank=inputs()
    assert [r["sample"] for r in rows]==[f"P{i:02d}" for i in range(1,13)]
    assert all(sum(r["z"]==z for r in rows)==2 for z in range(1,7))
    aliases=json.loads(read(ROOT/"game/data/art_library.json"))["textures"]
    failures=[]
    for r in rows:
        try: stats=geom(r,atlas,bank,aliases)
        except AssertionError as e:
            import traceback
            failures.append((r["sample"],traceback.extract_tb(e.__traceback__)[-1].lineno,str(e)))
            continue
        print(r["sample"],"road/depot/solid/box/seal/free; paired fronts; nearest free px:",stats)
    if failures: raise SystemExit(str(failures))
    # Fail-closed probes; use disposable clones, never touch official inputs.
    import copy
    rejected=[]
    for why,source,edit in [
        ("diagonal",0,lambda r:r["P"][0].__setitem__(1,[11,2])),
        ("swapped cache IDs",0,lambda r:r["boxes"].__setitem__(1,r["boxes"][0])),
        ("wrong free count",1,lambda r:r.__setitem__("free",r["free"]+1)),
        ("road obstacle",2,lambda r:r["props"][0].__setitem__(1,key(r["P"][0][0]))),
        ("reversed branch",5,lambda r:r["P"].reverse()),
        ("merged baskets",9,lambda r:r["rs"].pop()),
        ("wrong highground",4,lambda r:r.__setitem__("high",r["solid"][0])),
        ("detached art",6,lambda r:r["props"][0].__setitem__(2,-2000)),
    ]:
        bad=copy.deepcopy(rows[source]);edit(bad)
        try:geom(bad,atlas,bank,aliases)
        except AssertionError:rejected.append(why)
        else:raise AssertionError("failed to reject "+why)
    print("Rejected all eight invalid specimens:",", ".join(rejected))
    expected=build(rows,atlas)
    if args.bake: OUT.write_bytes(expected.encode("utf-8"))
    assert OUT.is_file() and read(OUT)==expected,"frozen fixture is stale: check diff before --bake"
    print("PASS: 12 frozen layout rows, assets, dimensions, routes, ranking and cell accounting.")
if __name__=="__main__": main()
