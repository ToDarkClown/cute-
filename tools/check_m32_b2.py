"""Rebuild/check reversible scenery from the existing M3-B2 source; no engine, HTML or art writes.
Default checks the committed-in-worktree fixture for staleness. --bake updates only m32_b2_blueprints.gd.
"""
import argparse, copy, hashlib, json, math, pathlib, struct, subprocess
import check_m32_layout as b1

OUT = b1.ROOT / "game/tests/m32_b2_blueprints.gd"
SCRIPT = b1.ROOT / "tools/bake_m32_b2.cjs"
ALGORITHM = "a0d59df91b2913d78d6c1c62e4cc2910311824eff0279e2bfedb51fdd23e0744"
def packed(v): return json.dumps(v, ensure_ascii=False, separators=(",",":"))

def make():
    rows,b1art,bank=b1.inputs()
    a=json.loads(b1.read(b1.ROOT/"game/data/art_library.json"))["textures"]
    rev={v:k for k,v in a.items()}
    raw=subprocess.run(["node",str(SCRIPT)],input=json.dumps(rows),stdout=subprocess.PIPE,check=True,encoding="utf8")
    data=json.loads(raw.stdout)
    assert data["recipe_sha256"]==ALGORITHM, "approved source functions changed; compare before a new bake"
    outrows={}; art={}; dec={}; summaries=[]
    for row,res in zip(rows,data["rows"],strict=True):
        sample=row["sample"];assert res["sample"]==sample
        z=row["z"]; byname={};aliascheck={}
        used={i[0] for i in res["props"]+res["low"]}
        for texture,(file,w,h) in res["sz"].items():
            if texture not in used:continue
            path=file.replace("game/","res://",1)
            name=texture if a.get(texture)==path else rev[path]
            px,py=struct.unpack(">II",(b1.ROOT/file).read_bytes()[16:24])
            dims=[path,px,py,w,h,max(1,math.ceil((w-4)/56)),max(1,math.ceil((h-4)/56))]
            byname[z,texture]=dims
            art.setdefault(z,{})[texture]=[*dims,name]
            aliascheck[texture]=path
            if (z,texture) in b1art:assert all(abs(u-v)<.15 for u,v in zip(dims[3:5],b1art[z,texture][3:5]))
        # Original Annex geometry validator checks both branch alternatives, B1 strongest, no overlaps,
        # agreed true asset extents, 2 spread fronts and 3 free-to-target shots. Free is actual, not B1.
        candidate=copy.deepcopy(row); candidate.update({k:res[k] for k in ('free','solid')})
        for k in ('props','low'):candidate[k]=[p[:4] for p in res[k]]
        counts=b1.geom(candidate,byname,bank,aliascheck)
        assert all(v==56 for v in counts[-1]) and res["free"]>=20
        assert all(k not in res["solid"] for k in res["keep"])
        for p in res["props"]:
            assert p[4]>0 or p[1] in row["hard"]
        assert res["groups"]>=2
        def detail(rec,host):
            file,x,y,w,h=rec;path=file.replace("game/","res://",1);alias=rev[path]
            assert (b1.ROOT/file).is_file() and w>0 and h>0
            dec[alias]=path
            return [alias,x,y,w,h,host]
        ac=[detail(r[1:],r[0]) for r in res['accents']]
        ed=[detail(r,-1) for r in res['edges']]
        d={k:res[k] for k in ("groups","props","low","solid","free","keep")}
        d.update(accents=ac,edges=ed)
        d["rev"]=hashlib.sha256(packed(d).encode()).hexdigest()[:12]
        outrows[sample]=d
        stars=sum(p[0] in ("star","littleStar") for p in d["props"])
        trees=sum(p[0] in ("spruce","littlePine") for p in d["props"])
        if z==5:assert stars>=4 and trees>=2
        summaries.append([sample,row["free"],d["free"],len(row["solid"]),len(d["solid"]),d["groups"],stars,trees])
    fmt=lambda k,rows:"const "+k+" = {\n"+"\n".join("\t"+(str(a) if type(a)==int else packed(a))+":"+packed(v)+"," for a,v in rows.items())+"\n}"
    src="extends RefCounted\n## Isolated frozen B2.0. Check/bake with tools/check_m32_b2.py. Files are references, not copied assets.\n"
    src+=fmt("ROWS",outrows)+"\n"+fmt("ART",art)+"\n"+fmt("DECOR",dict(sorted(dec.items())))+"\n"
    return src,summaries

if __name__=="__main__":
    p=argparse.ArgumentParser(description=__doc__);p.add_argument("--bake",action="store_true");args=p.parse_args()
    text,summaries=make()
    if args.bake:OUT.write_bytes(text.encode("utf8"))
    assert b1.read(OUT)==text,"B2 fixture stale; inspect and intentionally --bake"
    print("sample B1_free B2_free B1_solid B2_solid groups holiday_stars pines")
    for row in summaries:print(*row)
    print("PASS 12/12 actual B2 compositions; 36/36 treasure sites have a 56px free opening. No Godot/production writes.")
