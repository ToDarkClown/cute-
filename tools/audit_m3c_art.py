"""Read-only Gemini V2 audit. Use --out <new-file> for 537-row evidence; never refresh policy.
Dependencies: Pillow (developer tool, not a game dependency)."""
from __future__ import annotations
import argparse,csv,hashlib,json,re,sys
from collections import Counter,defaultdict
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
SRC=ROOT/"design/garden-guard/art-delivery/M3-B-UI"
LEDGER=ROOT/"design/garden-guard/m3c-art"
TIERS=Counter({"01_treasure":234,"02_spawn":82,"03_locked_cell":73,"04_route":13,"05_deployment":19,"06_treasure_ui":23,"07_special_modes":48,"08_evolution_ui":18,"09_effects":27})
SHA_INDEX="d4d5f5d455bfab8dfab3d08fcd42df428a80de8dd03bac9413dc32d376d6df02"
SHA_JSON="0361448b9d943acee24dd69a9e00d7efed04e0cc832831785ee597533b40a7ea"
SHA_CSV="4cf0512625662330ab039023442368eb1a78b85caa1e741cd0e80b4df2cd6255"
SHA_SOURCE="c90d31ac8ff90b5249bdc8c26a1a87d9afeae23f270da9eb24ac6c72a5181dc1"
def sha(b):return hashlib.sha256(b).hexdigest()
def dump(x):return json.dumps(x,ensure_ascii=False,indent=1)+"\n"
def evidence():
    sys.path.insert(0,str(ROOT/"tmp/m3c_image_audit_deps"))
    from PIL import Image,ImageChops
    root=SRC/"11_manifest"; fm=root/"asset_manifest.json";fc=root/"asset_manifest.csv"
    assert sha(fm.read_bytes())==SHA_JSON and sha(fc.read_bytes())==SHA_CSV
    assert sha(next(root.glob("*.md")).read_bytes())==SHA_SOURCE
    j=json.loads(fm.read_text("utf-8-sig")); rows=j["assets"]
    with fc.open(encoding="utf-8-sig",newline="") as f:cs=list(csv.DictReader(f))
    assert len(rows)==len(cs)==537 and len({r["asset_id"] for r in rows})==325
    assert all({k:str(v) for k,v in a.items()}==b for a,b in zip(rows,cs))
    ids=[r["relative_path"] for r in rows]; assert len(set(x.lower() for x in ids))==537
    assert set(ids)=={p.relative_to(SRC).as_posix() for group in TIERS for p in (SRC/group).rglob("*.png")}
    assert Counter(r['category'] for r in rows)==TIERS
    seen=defaultdict(list); pix=defaultdict(list); frames=defaultdict(list); parsed={}; by_id={}; notes=[]
    for r in rows:
        p=r["relative_path"]; k=p[:-4]; b=(SRC/p).read_bytes(); d=sha(b); seen[d].append(k)
        assert re.fullmatch(r"0[1-9]_[a-z_]+/(?:[a-z0-9_]+/)*[a-z0-9_]+\.png",p)
        assert r["source_method"] and r["audit_status"]=="PASS" and r["biome"] in j["biomes"]+["shared"]
        with Image.open(SRC/p) as im:
            assert im.format=="PNG" and im.mode=="RGBA" and im.n_frames==1 and list(im.size)==[r["pixel_width"],r["pixel_height"]]
            A=im.getchannel("A");hh=A.histogram();assert hh[0]>0 and sum(hh[1:])>0
            x,y=im.size;uv=[float(v) for v in r["anchor_uv"].split(",")];assert len(uv)==2 and all(0<=v<=1 for v in uv)
            bbox=A.getbbox();edge=max(A.crop(box).getextrema()[1] for box in [(0,0,x,1),(0,y-1,x,y),(0,0,1,y),(x-1,0,x,y)])
            # A faint antialias pixel is not an opaque cut edge / white matte.
            assert edge<32, (p,"opaque outer edge",edge)
            # Chroma-key diagnostic evaluates visible pixels only (alpha >= 80).
            rr,gg,bb,_=im.split()
            excess=ImageChops.darker(ImageChops.subtract(rr,gg),ImageChops.subtract(bb,gg))
            mask=ImageChops.multiply(excess.point(lambda v:255 if v>110 else 0),A.point(lambda v:255 if v>=80 else 0))
            key_count=mask.histogram()[255]
            raw_px=sha(im.tobytes());pix[raw_px].append(k)
            n=int(r["anim_frames"]);tier=r["resolution_tier"]; sheet=tier=="spritesheet"; nf=n if sheet else 1
            assert n>0 and (not sheet or (x%n==0 and im.height>0))
            size=[int(t) for t in r["recommended_display_px"].split("x")];assert len(size)==2 and min(size)>0
            runtime={"width":x,"height":y,"display":size,"anchor":uv,"frames":nf,"fps":r["anim_fps"] if sheet else 0,"loop":r["anim_loop"] if sheet else "single"}
            rec={"id":"m3c.v2/"+r["biome"]+"/"+k,"lookup":k,"source":p,"legacy_asset_id":r["asset_id"],"category":r["category"],"biome":r["biome"],"tier":tier,"source_method":r["source_method"],"use":r["legacy_feature_name"],"code_overlay":r["dynamic_by_code"],"sha256":d,"rgba_sha256":raw_px,"rgba_mode":"RGBA","alpha_bbox":bbox,"alpha_max":A.getextrema()[1],"alpha_outer_edge_max":edge,"alpha_zero_samples":hh[0],"visible_key_magenta_samples":key_count,"runtime":runtime,"issues":[]}
            if key_count:rec["issues"].append("可见高饱和色键疑点，需实景复核")
            if sheet:
                assert int(r["anim_fps"])>0
                block=(x//n,im.height); rec["frame_size"]=list(block)
                if not r["anim_strip_layout"].endswith(f"_{block[0]}x{block[1]}"):
                    rec["issues"].append("交付图集标称帧尺寸与实物不符；按实测帧宽高切分")
                strip=[]
                for i in range(n):
                    f=im.crop((i*block[0],0,(i+1)*block[0],block[1]))
                    strip.append((sha(f.tobytes()),sha(f.convert("RGBa").tobytes())))
                frames["sheet"].append((k,strip))
            elif tier=='anim_frame':
                frames["frame"].append((k,raw_px,sha(im.convert("RGBa").tobytes())))
            elif n>1:
                rec["issues"].append("此文件是独立静态贴图，源表批量给出动画信息；运行按1帧")
            parsed[k]=rec;by_id[k]=runtime
    assert sha(("\n".join(sorted(k+".png "+r["sha256"] for k,r in parsed.items()))+"\n").encode())==SHA_INDEX
    hashes=defaultdict(list)
    for k,raw,visible in frames["frame"]:hashes[visible].append((k,raw))
    frame_total=0;rgba_identical=0
    for k,strip in frames["sheet"]:
        rr=parsed[k];parts=k.split("/");prefix=parts[0];region=rr["biome"]
        if prefix=="01_treasure": sub=parts[-1][len("treasure_"):-len("_sheet")];parent=f"{prefix}/{region}/anim_{sub}"
        elif prefix=="03_locked_cell":parent=f"{prefix}/{region}/anim_{region}_unlock"
        else:
            name=parts[-1].split("_",1)[1][:-len("_sheet")];parent=f"{prefix}/anim_{name}"
        for i,(raw,vis) in enumerate(strip):
            fr=f"{parent}/frame_{i+1:02d}";assert fr in parsed and any(a==fr for a,_ in hashes[vis]),(k,fr)
            exact=any(a==fr and raw==v for a,v in hashes[vis]); rgba_identical+=exact;frame_total+=1
            parsed[fr]["sheet_key"]=k;parsed[fr]["sheet_index"]=i;parsed[fr]["exact_rgba"]=exact
    assert frame_total==len(frames["frame"])==220
    for rec in parsed.values():
        rec["same_file_as"]=[v for v in seen[rec["sha256"]] if v!=rec["lookup"]]
    summary={"source_package":j["delivery_package"],"records":len(parsed),"unique_legacy_ids":325,"source_sha256":SHA_INDEX,"png_count_by_category":dict(TIERS),"unique_encoded_images":len(seen),"unique_pixel_images":len(pix),"duplicate_byte_groups":sum(len(v)>1 for v in seen.values()),"sheet_count":len(frames['sheet']),"separate_frames":frame_total,"verified_visible_equivalent_frames":frame_total,"byte_identical_rgba_frames":rgba_identical,"rgba_difference_only_invisible_or_rounding":frame_total-rgba_identical,"max_alpha_at_canvas_border":max(r["alpha_outer_edge_max"] for r in parsed.values()),"magenta_candidates":sum(bool(r["visible_key_magenta_samples"]) for r in parsed.values()),"retained_base_assets":j['retained_existing_assets']}
    return {"summary":summary,"rows":list(parsed.values())}
if __name__=="__main__":
    a=argparse.ArgumentParser(description=__doc__);a.add_argument("--out",type=Path);args=a.parse_args();data=evidence();print(dump(data["summary"]))
    if args.out:
        args.out.parent.mkdir(parents=True,exist_ok=True);args.out.write_text(dump(data),"utf8")
