"""M8 visible player asset gate: bounded read-only PNG identity/dimension check.

The full offline alpha/source/shape audit is separate; this verifies that the
already-audited 32 authored forms and all 96 expected immutable PNGs actually
exist at the paths the isolated renderer will load. Never calls Godot.
"""
from __future__ import annotations
from hashlib import sha256
from pathlib import Path
import argparse
import json
import re
import struct
import sys
import zlib

ROOT=Path(__file__).resolve().parents[1]
ROUTES={
    "bigmouth":("bigmouth_bump","bigmouth_cover"),
    "healer":("healer_relay","healer_leaf"),
    "fog":("fog_corridor","fog_runner"),
    "bell":("bell_duet","bell_watch"),
    "deepseek":("deepseek_rebound","deepseek_pool"),
    "claude":("claude_fold","claude_trap"),
    "longneck":("longneck_pierce","longneck_snipe"),
    "mushroom":("mushroom_burst","mushroom_mat"),
}
EXPECTED={f"{r}:{t}":(a,r,t) for a,rr in ROUTES.items() for r in rr for t in (1,2)}
HEX=re.compile(r"^[0-9a-f]{64}$")
POSES={"idle":("idle",),"attack":("windup","release"),"death":("death",)}
class AssetGuardError(RuntimeError):pass

def need(condition,message):
    if not condition:raise AssetGuardError(message)
def canonical(d):
    return json.dumps(d,ensure_ascii=False,sort_keys=True,separators=(",",":")).encode("utf-8")
def digest(b):return sha256(b).hexdigest()
def object_pairs(raw):
    pairs={}
    for k,v in raw:
        need(k not in pairs,"素材清单 JSON 键重复："+str(k))
        pairs[k]=v
    return pairs

def png_dimensions(data:bytes,label:str)->tuple[int,int]:
    need(57<=len(data)<=8*1024*1024 and data[:8]==b"\x89PNG\r\n\x1a\n",label+" 不是有效的非空 PNG")
    size,kind=struct.unpack_from(">I4s",data,8)
    need(size==13 and kind==b"IHDR",label+" 缺有效 IHDR")
    w,h,depth,color,compression,filter_,interlace=struct.unpack_from(">2I5B",data,16)
    need(w>0 and h>0 and (depth,color,compression,filter_,interlace)==(8,6,0,0,0),label+" 不是所需 RGBA8 非隔行图集")
    pos=8;payload=0;ended=False;headers=0
    # Validate the container without an expensive image decode or per-pixel scan.
    while pos+12<=len(data):
        n,k=struct.unpack_from(">I4s",data,pos)
        end=pos+12+n
        need(end<=len(data),label+" PNG 数据截断")
        check=struct.unpack_from(">I",data,end-4)[0]
        need(zlib.crc32(data[pos+4:end-4])&0xffffffff==check,label+" PNG 校验和错误")
        if k==b"IHDR":
            headers+=1;need(pos==8,label+" 重复 PNG 头")
        elif k==b"IDAT":
            payload+=n
        elif k==b"IEND":
            need(n==0 and end==len(data),label+" PNG 结尾非法")
            ended=True;break
        pos=end
    need(headers==1 and ended and payload>0,label+" PNG 无图像数据或未完整结束")
    return w,h

def verify(root:Path=ROOT)->dict:
    folder=Path(root)/"game/tests/m8_forms"
    manifest=folder/"manifest.json"
    need(folder.is_dir() and not folder.is_symlink() and manifest.is_file() and not manifest.is_symlink(),"缺少完整 M8 美术资产清单："+str(manifest))
    try:
        source=manifest.read_bytes()
        need(digest(source)=="8fd65b1eca94c296ff3bd1d64e04cf982010c6090e08262824c06cc724800a85","M8 运行时素材清单不是已审计来源的固定投影")
        need(0<len(source)<=4*1024*1024,"M8 素材清单大小异常")
        doc=json.loads(source,object_pairs_hook=object_pairs)
    except (OSError,ValueError) as e:raise AssetGuardError("M8 素材清单无法读取："+str(e)) from e
    need(isinstance(doc,dict) and doc.get("schema")=="m8.forms/1","M8 素材清单版本错误")
    forms=doc.get("forms")
    need(isinstance(forms,dict) and set(forms)==set(EXPECTED),"必须实际注册八个守卫两条路线各两阶，共 32 个指定形态")
    sources=doc.get("sources")
    need(isinstance(sources,dict) and set(sources)==set(ROUTES),"M8 原始母版来源登记不全")
    files={};hashes=set()
    for key,(actor,route,tier) in EXPECTED.items():
        spec=forms[key]
        need(isinstance(spec,dict) and spec.get("actor")==actor and spec.get("route")==route and spec.get("tier")==tier and spec.get("cell")==[128,128] and spec.get("foot")==52,key+" 注册信息或足点不同")
        clips=spec.get("clips")
        need(isinstance(clips,dict) and set(clips)==set(POSES),key+" 缺待机、出手或死亡图集")
        for pose,authored in POSES.items():
            c=clips[pose]
            need(isinstance(c,dict),key+"/"+pose+" 图集格式错误")
            name=f"{route}_{tier}_{pose}.png"
            need(c.get("path")=="res://tests/m8_forms/"+name,key+"/"+pose+" 未指向自己的隔离图集")
            count=c.get("frames")
            # Native mode uses 2 authored action poses. A future real
            # independently-drawn 3-pose action may include a recovery pose.
            good_count=(type(count) is int and (count==len(authored) or (pose=="attack" and count==3)))
            need(good_count,key+"/"+pose+" 图集帧数错误")
            expected_poses=list(authored)+(["recovery"] if count==3 else [])
            need(c.get("authored_poses")==expected_poses,key+"/"+pose+" 原始独立姿势记录不全")
            h=c.get("sha256","")
            need(isinstance(h,str) and HEX.fullmatch(h) and h not in hashes and name not in files,key+"/"+pose+" SHA缺失或与其他图集重复")
            path=folder/name
            need(path.is_file() and not path.is_symlink(),key+"/"+pose+" 实际 PNG 缺失")
            try:raw=path.read_bytes()
            except OSError as e:raise AssetGuardError(key+"/"+pose+" 图集无法读取："+str(e)) from e
            need(digest(raw)==h,key+"/"+pose+" PNG 与审核清单 SHA 不符")
            need(png_dimensions(raw,name)==(128*count,128),key+"/"+pose+" 图集实际像素尺寸不符")
            hashes.add(h);files[name]=h
    try:actual={p.name for p in folder.glob("*.png")}
    except OSError as e:raise AssetGuardError("M8 素材目录无法读取："+str(e)) from e
    need(len(files)==96 and actual==set(files),"隔离 M8 目录必须严格包含登记的 96 个 PNG；发现缺失或旧多余资产")
    return {"complete":True,"registered_forms":32,"verified_atlases":96,
            "manifest_sha256":digest(source),"asset_sha256":digest(canonical(files)),
            "build_fingerprint":doc.get("build_fingerprint")}

def requires_art(argv:list[str])->bool:
    # The user-facing option parser still lives in play_m67. Parse only
    # documented modes here, with full visual checks as the strict default.
    # Repeated --rules uses the last value, like the launcher itself.
    if "-h" in argv or "--help" in argv:return False
    a=argparse.ArgumentParser(add_help=False,allow_abbrev=False)
    a.add_argument("--rules",choices=["full","cards-only","skills-only","legacy"],default="full")
    a.add_argument("--no-fx",action="store_true")
    q,_=a.parse_known_args(argv)
    return q.rules in ("full","skills-only") and not q.no_fx

def main()->int:
    try:print(json.dumps(verify(),ensure_ascii=False,indent=2))
    except AssetGuardError as e:
        print("M8 美术资产预检失败："+str(e),file=sys.stderr)
        return 2
    return 0
if __name__=="__main__":sys.exit(main())
