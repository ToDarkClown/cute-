"""Explicit byte-locked trial namespace. No wildcard is admitted into the formal policy.
An altered index, substituted PNG, leaked source frame, forged table or hidden image
causes the *entire* approval to fail closed. This validator never writes files."""
from __future__ import annotations
import hashlib,json,re
from pathlib import Path
from check_assets import exact_file,IMAGE_SUFFIXES
from audit_m3c_art import SHA_INDEX,SHA_JSON,SHA_CSV,SHA_SOURCE
BASE="tests/m3c_art/"
ORIGIN="design/garden-guard/art-delivery/M3-B-UI/"
REGISTRY_SHA="6342f2063a0e99e24baac65e38271fd325bb7553a60feddfe4ba3636f9fd4b42"
APPROVED_IMAGES="3b89a376eb0cf75baedce6dbf838bbd164c7fca685e9bbe0231f849a526c6b4e"
COUNT=245
def sha(b):return hashlib.sha256(b).hexdigest()
def canonical(m):return ("\n".join(k+" "+v for k,v in sorted(m.items()))+"\n").encode()
def valid_id(k):
    return isinstance(k,str) and re.fullmatch(r"0[1-9]_[a-z_]+/(?:[a-z0-9_]+/)*[a-z0-9_]+",k) is not None
def registration(root,index_override=None):
    root=Path(root);game=root/"game"; folder=game/BASE; accepted={}
    if not folder.exists() and not (game/"tests/m3c_art.gd").exists():return {},[]
    try:
        ib=exact_file(game,BASE+"index.json").read_bytes()
        if sha(ib)!=REGISTRY_SHA:raise ValueError("unapproved isolated resource index sha256")
        table=json.loads(ib)
        if index_override is not None and index_override!=table:raise ValueError("trial index differs from fixed receipt")
        assets=table.get("assets",{});ks=set(assets)
        if table["scope"]!="isolated-b2" or len(ks)!=COUNT or not all(valid_id(k) for k in ks):raise ValueError("invalid dedicated path / source count")
        src=root/ORIGIN
        md="11_manifest/M3-B-UI-接入说明与美术自审报告.md"
        for tail,h in [(md,SHA_SOURCE),("11_manifest/asset_manifest.json",SHA_JSON),("11_manifest/asset_manifest.csv",SHA_CSV)]:
            if sha(exact_file(src,tail).read_bytes())!=h:raise ValueError("changed declared source/provenance: "+tail)
        recs=json.loads((src/"11_manifest/asset_manifest.json").read_text("utf8"))["assets"]
        sources={r["relative_path"][:-4]:r for r in recs}
        if len(sources)!=537 or not ks.issubset(sources):raise ValueError("unregistered original source")
        # All sources are stable, including reserve rows; only explicitly chosen keys go into game.
        source_files={k+".png":sha((src/(k+".png")).read_bytes()) for k in sources}
        if sha(canonical(source_files))!=SHA_INDEX:raise ValueError("source bytes differ from approved V2 (never update frozen history)")
        files={p.relative_to(folder).as_posix() for p in folder.rglob("*") if p.is_file() and p.suffix.lower() in IMAGE_SUFFIXES}
        if files!={k+".png" for k in ks}:raise ValueError("extra/missing/case-changed image in isolated runtime folder")
        selected={}
        for k in sorted(ks):
            p=k+".png";row=sources[k];m=assets[k]
            if row["resolution_tier"]=="anim_frame":raise ValueError("loose frames must not duplicate atlas")
            if m["uid"]!="m3c.v2/"+row["biome"]+"/"+k:raise ValueError("source identity mismatch")
            h=sha(exact_file(folder,p).read_bytes())
            if h!=source_files[p]:raise ValueError("deployed data differs from approved source: "+p)
            selected[k]=h;accepted[BASE+p]=h
        if sha(canonical(selected))!=APPROVED_IMAGES:raise ValueError("unapproved trial art set")
        return accepted,[]
    except (OSError,KeyError,TypeError,ValueError) as exc:return {},[str(exc)]
if __name__=="__main__":
    ok,errors=registration(Path(__file__).resolve().parents[1]);print("M3-C registered:",len(ok),"errors:",errors);raise SystemExit(bool(errors))
