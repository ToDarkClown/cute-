"""Explicit M16 positive additions over the unchanged, independent M15 release-input baseline.
No filesystem discovery, no history rewrite, no export. Every new selected input is signed.
"""
from pathlib import Path, PurePosixPath
import hashlib
import json
from m14_pck_inventory import forbidden

ROOT=Path(__file__).resolve().parents[1]
BASE="tools/policy_m15_player_inputs.txt"
POLICY="tools/policy_m16_player_delta.json"
SEAL="design/garden-guard/m16/evidence/baseline/M15-player-media-seal.json"
BASE_SHA="be8ee27c0372d9a149de27a3e3d484c271dd1459e2a3f0f377bb0765754e7d8e"
MEDIA_SHA="aaefa9ab10d746635de30f3dccadd174b4c8f0b803c29cb5623c24ddbd36e603"

def sha(data):return hashlib.sha256(data).hexdigest()

def active(root=ROOT):return (root/POLICY).is_file()

def policy(root=ROOT):
    if not active(root):return None
    b=(root/BASE).read_bytes()
    if sha(b)!=BASE_SHA or sha((root/SEAL).read_bytes())!=MEDIA_SHA:
        raise ValueError("Historical M15 baseline changed")
    d=json.loads((root/POLICY).read_bytes())
    if (d.get("schema"),d.get("m15_policy_sha"),d.get("m15_media_sha"))!=("gg.m16-player-delta/1",BASE_SHA,MEDIA_SHA):
        raise ValueError("Unreviewed M16 policy version")
    old=set(b.decode("utf8").splitlines())
    names=set()
    for row in d["additions"]:
        n=row["path"]
        p=PurePosixPath(n)
        if (n in names or n in old or any(x.casefold()==n.casefold() for x in old|names)
            or p.is_absolute() or p.as_posix()!=n or ".." in p.parts or forbidden(n)
            or not n.startswith(("scripts/garden_guard/","assets/garden_guard_m16_","data/m14/runtime/m16_"))
            or not row.get("origin") or not row.get("kind")):
            raise ValueError("Unsafe or unreviewed M16 addition "+n)
        f=root/"game"/n
        if not f.is_file() or sha(f.read_bytes())!=row["sha256"]:
            raise ValueError("M16 approved input changed: "+n)
        names.add(n)
    if not names or sorted(names)!=[r["path"] for r in d["additions"]]:
        raise ValueError("M16 additions absent or unsorted")
    media=set(d["new_logical_media"])
    raw=set(d.get("new_raw_media",[]))
    if len(media)!=len(d["new_logical_media"]) or len(raw)!=len(d.get("new_raw_media",[])):
        raise ValueError("Duplicate M16 media")
    for path in media|raw:
        if not path.startswith("res://") or path[6:] not in names:
            raise ValueError("Media not named in signed M16 addition "+path)
    if any(path[6:]+".import" not in names for path in media):
        raise ValueError("Missing explicit M16 import sidecar")
    return d

def historical_m16r_names(root=ROOT):
    names=(root/BASE).read_text("utf8").splitlines()
    d=policy(root)
    prior=sorted(names+[r["path"] for r in d["additions"]]) if d else names
    from m16r_player_delta import policy as revision_policy
    rev=revision_policy(root,prior)
    prior=sorted(prior+[r["path"] for r in rev["additions"]]) if rev else prior
    return prior


def historical_m20_names(root=ROOT):
    from m19_player_delta import extend_names
    from m20_player_delta import extend as current
    return current(root,extend_names(root,historical_m16r_names(root)))

def current_names(root=ROOT):
    from m21_player_delta import extend
    return extend(root,historical_m20_names(root))

def verify_media(im,bs,root=ROOT):
    d=policy(root)
    if d is None:
        if (len(im),len(bs))!=(527,547):
            raise ValueError("M15 needs exactly 527 logical and 547 physical items")
        return
    from m16r_player_delta import verify_media as verify_revision_media
    prior=sorted((root/BASE).read_text("utf8").splitlines()+[r["path"] for r in d["additions"]])
    im,bs=verify_revision_media(im,bs,root,prior)
    old=json.loads((root/SEAL).read_bytes())
    oldim,oldbs=old["media"],old["bytes"]
    if set(im)!=set(oldim)|set(d["new_logical_media"]):
        raise ValueError("M16 logical media membership not exactly approved delta")
    if any(im[k]!=v for k,v in oldim.items()):
        raise ValueError("An M15 media import remap changed")
    expected=set(oldbs)|set(d.get("new_raw_media",[]))
    for k in d["new_logical_media"]:
        expected.update(im[k])
    if set(bs)!=expected:
        raise ValueError("M16 actual physical media membership mismatch")
    for k,v in oldbs.items():
        if bs[k]!=v:
            raise ValueError("Historical approved media bytes changed: "+k)
