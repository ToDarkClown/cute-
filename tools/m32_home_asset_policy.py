"""Hash-locked, source-backed M3 illustration registration; never alters S1-S5 approval.
Only explicit tests/m32_home_art/{region}/{catalog_stem}/{face}.png paths can qualify.
Failure is closed: no images get added to the independent deployment list.
"""
from __future__ import annotations
from pathlib import Path
import hashlib,json
from collections import Counter
from check_assets import exact_file
DIGEST="a9286db01bf0af3295af123eee1f736b9b4d659f237f4db09aad4c0166ad4fbd"
SOURCE_DIGEST="683d37d9508d11c70292be33e3db527654c2f9c0aaf28f525f8a4a3c2a48d942"
SOURCE="design/garden-guard/M3仓库四向/原门与正向修订/M32-R3-仓库原比例-原模型和制作工具.zip"
BODY_LIMITS="game/tests/m32_home_body_sizes.json"
BODY_LIMITS_DIGEST="ca4d2bda81c9c92aa1b9fa6b5afc720a5360e4f59c032e2d7ea196ec8c430b06"
PROOF="design/garden-guard/M3仓库四向/原门与正向修订/真实原门与四向投影证据.json"
PROOF_DIGEST="fa69cd586135c75cbaad312a847396ecd1db9095206b0052791048aa60f4a08a"
FACES={"west","east","north","south"}
def sha(b):return hashlib.sha256(b).hexdigest()
def registration(root,override=None):
    root=Path(root);game=root/"game";f=root/"tools/policy_m32_isolated_homes.json"
    if not any(p.exists() for p in (f,game/"tests/m32_home_art",game/"tests/m32_directional_homes.gd")):return {},[]
    result={};issues=[]
    def require(condition,description):
        if not condition:issues.append(description)
    try:
        pol=json.loads(f.read_text("utf8")) if override is None else override
        catalog=json.loads(exact_file(game,"data/s7_4_landmark_homes.json").read_text("utf8"))["skins"]
        require(pol["image_index_sha256"]==DIGEST,"unexpected art approval digest")
        require(pol["source_archive"]==SOURCE and pol["source_archive_sha256"]==SOURCE_DIGEST,"unexpected source archive declaration")
        require(sha(exact_file(root,SOURCE).read_bytes())==SOURCE_DIGEST,"model source archive hash")
        require(pol["prior_whole_house_sizes_sha256"]==BODY_LIMITS_DIGEST and sha(exact_file(root,BODY_LIMITS).read_bytes())==BODY_LIMITS_DIGEST,"previously accepted whole-building size measurements")
        require(pol["model_proportion_evidence"]==PROOF and pol["model_proportion_evidence_sha256"]==PROOF_DIGEST and sha(exact_file(root,PROOF).read_bytes())==PROOF_DIGEST,"independent model proportion evidence")
        index={r["id"]:r for r in pol["skins"]}
        require(len(pol["skins"])==len(index)==len(catalog)==31 and set(index)=={s["skin_id"] for s in catalog},"31 exact catalog IDs required")
        require(Counter(s["role"] for s in catalog)=={"default":6,"shop":25},"6 defaults + 25 shop definitions")
        fingerprints=[]; anchorpaths=set()
        for item in catalog:
            r=index[item["skin_id"]];ref=item["battle_texture"];slug=Path(ref).stem
            base=item["theme"]+"/"+slug;prefix="tests/m32_home_art/"+base+"/"
            require(r["source"]==ref and r["directory"]==base,"wrong reference/asset directory: "+base)
            require(r["reference_sha256"]==item["battle_texture_sha256"]==sha(exact_file(game,ref.removeprefix("res://")).read_bytes()),"original reference changed: "+base)
            require(set(r["directions"])==FACES,"unexpected face fields: "+base)
            mf=prefix+"anchors.json";anchorpaths.add(mf)
            mb=exact_file(game,mf).read_bytes()
            require(sha(mb)==r["anchors_sha256"] and set(json.loads(mb))==FACES,"door calibration changed: "+base)
            for face in sorted(FACES):
                record=json.loads(mb)[face]
                require(record["source_reference_sha256"]==r["reference_sha256"] and record["source_door_span"]>0 and abs(record["source_door_span"]-record["model_door_span"])<1e-4,"true model aperture differs from original: "+base+"/"+face)
                for key in ("source_mesh_span_xy","mesh_span_xy"):
                    require(len(record[key])==2 and min(record[key])>0,"missing body measurement: "+base+"/"+face)
                require(abs(record["source_door_span"]/record["source_mesh_span_xy"][1]-record["model_door_span"]/record["mesh_span_xy"][1])<=.012,"original aperture/body proportion: "+base+"/"+face)
                if face in ("north","south"):
                    require(abs(record["a"][1]-record["b"][1])<.05 and abs(record["bound_a"][1]-record["bound_b"][1])<.05,"upright sill projection: "+base+"/"+face)
                relative=prefix+face+".png"; want=r["directions"][face]
                require(sha(exact_file(game,relative).read_bytes())==want,"deployed illustration hash: "+relative)
                result[relative]=want;fingerprints.append(base+"/"+face+" "+want)
        require(len(result)==len(set(result.values()))==124,"124 distinct illustrations required")
        require(sha(("\n".join(sorted(fingerprints))+"\n").encode())==DIGEST,"collective approval differs from the model-source image index")
        got={p.relative_to(game).as_posix() for p in (game/"tests/m32_home_art").rglob("*.json")}
        require(got==anchorpaths,"only the 31 registered calibration tables are allowed")
    except (ValueError,KeyError,TypeError,OSError) as exc:issues.append(str(exc))
    return ({} if issues else result),issues
