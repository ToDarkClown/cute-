"""Explicit M8 trial-only deployment approval. Full source provenance remains outside game/.
The release ArtLibrary and every formal frozen approval remain untouched.
Only an exact projection of the recorded source receipt and 96 unique image hashes may register.
"""
from __future__ import annotations
import copy,json
from pathlib import Path
from check_assets import exact_file,IMAGE_SUFFIXES
from m8_asset_guard import EXPECTED,ROUTES,POSES,verify,digest,canonical,AssetGuardError

BASE="tests/m8_forms/"
ARCHIVE="research/garden-guard/m8/assembly-ready/m8-forms-004fedc27978c201/"
SOURCE_SHA="e2a3f6f2176c1f038beec3e03170ea9e25bd448af832bcbf71b363ab477da0f4"
AUDIT_SHA="4840ba2ecaef4540ae9b573bc218101ea14d816ad1d3bf2fa8723f96ea37d2f1"

def projection(original):
    """Preserve all deployed clip, body, anchor and specific origin facts; replace external paths with source IDs."""
    v=copy.deepcopy(original)
    paths={}
    for actor,src in v["sources"].items():
        paths[src["path"]]=actor
        extra={}
        for i,(key,row) in enumerate(sorted(src["supplemental_sources"].items()),1):
            source_id=actor+"_variant_"+str(i)
            paths[row["path"]]=source_id
            extra[source_id]={"source_id":source_id,"sha256":row["sha256"],"size":row["size"],"cell_normalization":row["cell_normalization"]}
        v["sources"][actor]={"source_id":actor,"sha256":src["sha256"],"size":src["size"],"cut_audit_sha256":src["cut_audit_sha256"],"supplemental_sources":extra}
    for form in v["forms"].values():
        form["source_id"]=paths[form.pop("source_art")]
        for spec in form["clips"].values():
            for origin in spec["source_frame_origins"]:
                origin["source_id"]=paths[origin.pop("path")]
    v["provenance_manifest_sha256"]=SOURCE_SHA
    return v

def registration(root,manifest_override=None):
    root=Path(root);game=root/"game";folder=game/BASE
    if not folder.exists() and not (game/"tests/m8_form_view.gd").exists():return {},[]
    try:
        raw=exact_file(root,ARCHIVE+"manifest.json").read_bytes()
        if digest(raw)!=SOURCE_SHA:raise ValueError("M8 original provenance receipt changed")
        orig=json.loads(raw)
        audit=exact_file(root,ARCHIVE+"art-offline-audit.json").read_bytes()
        if digest(audit)!=AUDIT_SHA or not json.loads(audit).get("complete"):raise ValueError("M8 original cut/assembly audit changed or incomplete")
        for actor,src in orig["sources"].items():
            if actor not in ROUTES:raise ValueError("M8 undocumented actor")
            paths=[(src["path"],src["sha256"]),("research/garden-guard/m8/cut-preview/"+actor+"/cut-audit.json",src["cut_audit_sha256"])]
            paths += [(row["path"],row["sha256"])for row in src["supplemental_sources"].values()]
            for path,h in paths:
                if digest(exact_file(root,path).read_bytes())!=h:raise ValueError("M8 source/cut approval changed: "+actor)
        expected=projection(orig)
        actual_raw=exact_file(game,BASE+"manifest.json").read_bytes()
        if actual_raw!=canonical(expected) or (manifest_override is not None and manifest_override!=expected):
            raise ValueError("M8 runtime manifest is not the exact approved provenance projection")
        # Same strict renderer gate the launch path uses: exact identities, PNG format, dimensions and real hashes.
        out=verify(root)
        if out["registered_forms"]!=32 or out["verified_atlases"]!=96:raise ValueError("M8 full 32/96 gate missing")
        accepted={row["path"].removeprefix("res://"):row["sha256"]for f in expected["forms"].values()for row in f["clips"].values()}
        exact={BASE+f"{r}_{tier}_{pose}.png" for _,r,tier in EXPECTED.values()for pose in POSES}
        images={p.relative_to(game).as_posix()for p in folder.rglob("*")if p.is_file() and p.suffix.lower() in IMAGE_SUFFIXES}
        manifests={p.relative_to(game).as_posix()for p in folder.rglob("*.json")}
        if len(accepted)!=96 or set(accepted)!=exact or images!=exact or manifests!={BASE+"manifest.json"}:
            raise ValueError("M8 trial directory has extra/missing/foreign images or manifests")
        for rel in accepted:exact_file(game,rel)
        return accepted,[]
    except (ValueError,KeyError,TypeError,OSError,AssetGuardError) as exc:
        return {},[str(exc)]
if __name__=="__main__":
    accepted,issues=registration(Path(__file__).resolve().parents[1])
    print(json.dumps({"registered":len(accepted),"issues":issues},ensure_ascii=False))
    raise SystemExit(bool(issues) or len(accepted)!=96)
