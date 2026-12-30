"""M16 AAA: independent exact additions, retaining the previous M16 and M15 approval bytes."""
from pathlib import Path, PurePosixPath
import hashlib,json,struct
from m14_pck_inventory import forbidden
ROOT=Path(__file__).resolve().parents[1]
POLICY="tools/policy_m16r_player_delta.json"
ART="tools/policy_m16r_corgi_art.json"
PREV="tools/policy_m16_player_delta.json"
OLD_SEAL="design/garden-guard/m16/revision/evidence/baseline/player_media.bin"
PREV_SHA="a40a8ab76502562ce55c116639f0af58481f4db7ebe42bc45ca28ccd36f2937b"
SEAL_SHA="dd66fd2d5d3dadb50894cb8adb76cd4a961dc90c4c79276c34e8f7155e7dda95"
DIR="m16r_corgi"
FORMS={f"bigmouth_{branch}_{tier}" for branch in ("bump","cover") for tier in (1,2)}
IMAGES={f"tests/{DIR}/{name}_{action}.png" for name in FORMS for action in ("idle","strike")}

def sha(b):return hashlib.sha256(b).hexdigest()
def active(root=ROOT):return (root/POLICY).is_file()
def art_registration(root=ROOT):
    if not (root/ART).is_file():return {},[]
    try:
        obj=json.loads((root/ART).read_bytes())
        if obj["schema"]!="gg.m16r-corgi-art/1":raise ValueError("Revision art policy schema")
        source_dir="design/garden-guard/m16/combat-r2-art/"
        source_names={source_dir+n+"-source.png" for n in FORMS}|{source_dir+"bigmouth_cover_2_ground-source.png"}
        sources=obj["source_hashes"]
        if set(sources)!=source_names or any(sha((root/k).read_bytes())!=v for k,v in sources.items()):raise ValueError("Drawn source sheets absent/changed")
        names={}
        for row in obj["images"]:
            p=row["path"]
            if p not in IMAGES or p in names or not row.get("source") or not set(row["source"])<=source_names or not row.get("method"):raise ValueError("Unapproved revision art "+p)
            b=(root/"game"/p).read_bytes(); canvas=list(struct.unpack(">II",b[16:24]))
            if b[:8]!=b"\x89PNG\r\n\x1a\n" or canvas!=row["canvas"] or canvas[1]!=128 or canvas[0]%128 or row["sha256"]!=sha(b):raise ValueError("Revision art changed: "+p)
            names[p]=sha(b)
        if set(names)!=IMAGES:raise ValueError("Revision atlas set incomplete")
        m=root/"game/tests"/DIR/"manifest.json"
        if sha(m.read_bytes())!=obj["manifest_sha256"]:raise ValueError("Revision manifest changed")
        return names,[]
    except (OSError,KeyError,TypeError,ValueError,AssertionError,struct.error) as exc:return {},[str(exc)]

def policy(root,prior):
    if not active(root):return None
    if sha((root/PREV).read_bytes())!=PREV_SHA or sha((root/OLD_SEAL).read_bytes())!=SEAL_SHA:raise ValueError("Previous M16 approval/media seal changed")
    d=json.loads((root/POLICY).read_bytes())
    if (d.get("schema"),d.get("m16_policy_sha"),d.get("m16_media_sha"))!=("gg.m16r-player-delta/1",PREV_SHA,SEAL_SHA):raise ValueError("Invalid M16R revision policy")
    approved,errors=art_registration(root)
    if errors or set(approved)!=IMAGES or d.get("art_policy_sha")!=sha((root/ART).read_bytes()):raise ValueError("M16R art approval absent/different")
    names=[]; previous={x.casefold() for x in prior}
    for row in d["additions"]:
        n=row["path"]; p=PurePosixPath(n)
        if (n.casefold() in previous or p.is_absolute() or p.as_posix()!=n or ".." in p.parts or forbidden(n)
            or not n.startswith(("scripts/garden_guard/","data/m14/runtime/m16r_corgi/")) or not row.get("origin") or not row.get("kind")):
            raise ValueError("Unauthorized revision input "+n)
        f=root/"game"/n
        if not f.is_file() or sha(f.read_bytes())!=row["sha256"]:raise ValueError("Revision input changed: "+n)
        names.append(n);previous.add(n.casefold())
    if not names or names!=sorted(names):raise ValueError("Revision additions not unique/sorted")
    media={"res://data/m14/runtime/"+p.removeprefix("tests/") for p in IMAGES}
    raw={"res://data/m14/runtime/"+DIR+"/manifest.json"}
    if set(d["new_logical_media"])!=media or len(d["new_logical_media"])!=len(media) or set(d["new_raw_media"])!=raw or len(d["new_raw_media"])!=1:raise ValueError("Revision media set not the approved atlas and manifest set")
    if any(x[6:] not in names or x[6:]+".import" not in names for x in media) or any(x[6:] not in names for x in raw):raise ValueError("Unregistered revision media")
    return d

def verify_media(im,bs,root,prior):
    d=policy(root,prior)
    if d is None:return im,bs
    old=json.loads((root/OLD_SEAL).read_bytes());oldim,oldbs=old["media"],old["bytes"]
    if set(im)!=set(oldim)|set(d["new_logical_media"]):raise ValueError("M16R logical media set changed beyond exact additions")
    expected=set(oldbs)|set(d["new_raw_media"])
    for k in d["new_logical_media"]:expected.update(im[k])
    if set(bs)!=expected or any(im[k]!=v for k,v in oldim.items()) or any(bs[k]!=v for k,v in oldbs.items()):raise ValueError("Previous M16 media changed or M16R actual import membership mismatch")
    return oldim,oldbs
