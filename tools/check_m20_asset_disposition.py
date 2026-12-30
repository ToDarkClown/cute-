"""M20 asset-disposition census. Read-only by default. Never deletes or re-signs assets.

The export preset/approval are NOT counted as observation of an asset in gameplay.
Unknown/dynamic-only paths remain protected. Historical projections are separate
from current production. UI, import and actual runtime validation are separate gates.
"""
from __future__ import annotations
import argparse,csv,hashlib,json,re,subprocess
from collections import Counter,defaultdict
from pathlib import Path

ROOT=Path(__file__).resolve().parents[1]
OUT=ROOT/"design/garden-guard/m20/evidence/asset-audit"
DEAD="game/tests/debug_save.gd.uid"
UID="uid://dlnol0wawdavy"
ORIGIN="c828708dda5faefa991f5d785767fa0cd09f1992"
HIST_SHA="17963cc0d964bc673c3e75261be6bb5d96750e77a938296aef5698d976172c39"
MEDIA={".png",".webp",".jpg",".jpeg",".svg",".wav",".mp3",".ogg",".otf",".ttf",".tres",".bin",".gz"}
ENGINE={".gd",".tscn",".tres",".cfg",".godot",".gdshader",".json",".gdextension"}
LITERAL=re.compile(r"""(?:["'])(res://[^"'\r\n]+|uid://[A-Za-z0-9]+)(?:["'])""")
DIGEST=lambda b: hashlib.sha256(b).hexdigest()

def git(*args):
    return subprocess.check_output(["git","-c","core.quotepath=false",*args],cwd=ROOT)
def lines(*args):
    return set(s.decode("utf-8") for s in git(*args,"-z").split(b"\0") if s)
def load(rel):
    return json.loads((ROOT/rel).read_bytes())
def list_view(x):
    return "; ".join(sorted(x))
def check_deletion():
    if (ROOT/DEAD).exists() or (ROOT/DEAD[:-4]).exists():
        raise ValueError("orphan marker or its source exists: re-review, never remove automatically")
    raw=git("show",ORIGIN+":"+DEAD)
    if DIGEST(raw.replace(b"\n",b"\r\n"))!=HIST_SHA or raw.decode().strip()!=UID:raise ValueError("historical recovery mismatch")
    return {"disposition":"deleted: orphan script UID only; not a texture/sound","path":DEAD,
            "bytes":21,"git_blob_bytes":len(raw),"git_content_sha256":DIGEST(raw),"sha256":HIST_SHA,"recovery_git":ORIGIN+":"+DEAD,
            "reason":"No live parent script, path or UID consumer. Historical ZIPs keep independent bytes."}
def retired_kit_files():
    policy_path="tools/policy_m20_retired_assets.json"
    raw=(ROOT/policy_path).read_bytes()
    if DIGEST(raw)!="a0f21ed30e547ccf7baf633bf6192130b78d2220539843ec60ba80ed5a768df0":
        raise ValueError("retirement receipt changed")
    rows=json.loads(raw)["retired_inputs"]; proof=[]
    if len(rows)!=100:raise ValueError("retirement receipt incomplete")
    # Single immutable tree query; each old file is individually recoverable at its recorded blob.
    git_blobs={path:meta.split()[2] for item in git("ls-tree","-r","-z",ORIGIN,"game/assets/garden_guard/ui/cute_kit/scene").decode("utf-8").split("\0") if item for meta,path in [item.split("\t",1)]}
    for rel,row in rows.items():
        path="game/"+rel
        if (ROOT/path).exists() or git_blobs.get(path)!=row["git_blob"]:raise ValueError("unexpected file/old blob: "+path)
        if not rel.endswith(".import") and DIGEST((ROOT/row["source"]).read_bytes())!=row["sha256"]:
            raise ValueError("original art no longer matches: "+row["source"])
        proof.append(dict(row, path=path, recovery_git=ORIGIN+":"+path,
                    reason="Superseded arcade renderer without a remaining consumer; source and historical approval retained."))
    return proof

def scan():
    tracked=lines("ls-files"); unknown=lines("ls-files","--others","--exclude-standard")
    modified=lines("diff","--name-only")|lines("diff","--cached","--name-only")|unknown
    candidates=sorted(s for s in tracked|unknown if s.startswith("game/") and Path(s).suffix in MEDIA and (ROOT/s).is_file())
    uid_owner={}; hashes={}; dup=defaultdict(list); sidecount=0
    keys=set(candidates)
    for s in candidates:
        p=ROOT/s
        digest=DIGEST(p.read_bytes());hashes[s]=digest;dup[digest].append(s)
        for ext in (".import",".uid"):
            side=ROOT/(s+ext)
            if not side.is_file():continue
            sidecount+=1
            found=re.search(r'(?m)^(?:uid=")?(uid://[A-Za-z0-9]+)"?\s*$',side.read_text("utf-8-sig",errors="replace"))
            if found:uid_owner.setdefault(found[1],set()).add(s)
    refs=defaultdict(lambda:defaultdict(set)); dead_uses=[]
    for s in sorted(tracked|unknown):
        p=ROOT/s
        if (not s.startswith(("game/","tools/"))) or p.suffix not in ENGINE|{".py",".ps1",".cmd",".bat"} or not p.is_file():continue
        if s==DEAD or s=="tools/check_m20_asset_disposition.py":continue
        if s.startswith("tools/policy_"):continue
        if p.stat().st_size>32*1024*1024:continue
        text=p.read_bytes().decode("utf-8-sig","replace")
        if UID in text or re.search(r'(?<![A-Za-z0-9_])(?:game/tests/|res://tests/|tests/)debug_save\.gd(?:\.uid)?(?![A-Za-z0-9_])',text):
            dead_uses.append(s)
        if s=="game/export_presets.cfg":scope="export_only"
        elif s.startswith("game/tests/"):scope="fixture"
        elif s.startswith(("game/data/m13/","game/scripts/garden_guard/m13/")):scope="historical_projection"
        elif s.startswith("tools/"):scope="tool"
        elif s in {"game/data/s8_cute_ui.json","game/data/art_library.json"}:scope="mapping"
        elif s.startswith("game/scripts/"):scope="source"
        elif s.startswith("game/assets/") or s.startswith("game/scenes/"):scope="scene_atlas"
        else:scope="data"
        for m in LITERAL.finditer(text):
            val=m[1]
            paths=uid_owner.get(val,()) if val.startswith("uid://") else ("game/"+val[6:],)
            for path in paths:
                if path in keys and path!=s:refs[path][scope].add(s)
    if dead_uses:raise ValueError("New live UID/path reference; halt and restore from Git if needed: "+str(dead_uses))
    registry=load("design/garden-guard/asset_registry.json")
    registry={r["res"].replace("res://","game/",1):r for r in registry["files"]}
    prov=load("design/garden-guard/m14/evidence/M14-resource-provenance.json")["sources"]
    sides={}
    for k,v in prov.items():
        if "file" not in v:
            if not {"map_sha256","original_effective_id","script_sets"} <= v.keys():raise ValueError("Unknown historical projection provenance row: "+k)
            continue  # effective runtime packet generated from map + signed script sets; no direct source file
        src=v["file"];dest=k.replace("res://","game/",1)
        sides.setdefault(src,[]).append(dest)
    manual={
        "game/assets/garden_guard/s5_fruit_kit/result_blank.png":"art-build input: tools/build_s7_lobby_art.py cabinet('fruit'), not a player-facing sprite",
        "game/assets/garden_guard/m19_album/linen_folio.svg":"historical M19 exact art and binding-only native import; replaced in M19R player renderer",
        "game/assets/garden_guard_s5/camp/meal_root_bun.svg":"original frozen S5 art; runtime alias resolves to meal_root_bun_fixed.svg, negative regression protects against old mapping",
        "game/assets/brown_bunny/Farming/bambooPlanter.png":"original art and inherited audit; current fixed fields do not authorize destroying original",
    }
    counts=Counter(); rows=[]; unsettled=[]; uncapped=0
    for s in candidates:
        ev=refs[s];alias=registry.get(s,{}).get("aliases",[])
        if s in manual:reason=manual[s]; disposition="retained_with_named_reason"
        elif s.startswith("game/assets/garden_guard_m18_shop/") and alias:reason="ID/SKU-based skin, scene, pose or accessory loader; alias: "+str(alias[0]);disposition="dynamic_shop"
        elif s in sides:reason="real M14 projection input: "+sides[s][0];disposition="projection_source"
        elif s in modified:reason="modified/untracked concurrent work; no retirement authorization";disposition="protected_local_change"
        elif s.startswith("game/data/m14/"):reason="formal deployment catalog or projection; registered in production data";disposition="formal_projection"
        elif s.startswith("game/data/m13/"):reason="independent M13 projected history and strict comparison gate";disposition="historical_projection"
        elif s.startswith("game/tests/"):reason="development art, fixture or source; not presumed obsolete";disposition="retained_fixture_or_source"
        elif ev["source"] or ev["scene_atlas"] or ev["data"]:reason="concrete script, scene, atlas or data edge (not proof of natural play)";disposition="source_edge"
        elif alias or ev["mapping"]:reason="catalog/alias, including dynamic asset lookups; not proof of actual current display";disposition="dynamic_or_registered"
        elif ev["fixture"] or ev["historical_projection"] or ev["tool"]:reason="controlled tests, historical projection or tool edge";disposition="fixture_or_tool_edge"
        else:reason="insufficient consumer evidence: preserve; export membership alone is not gameplay evidence";disposition="uncertain_preserved";unsettled.append(s)
        if not any(ev[k] for k in ("source","scene_atlas","data","fixture","historical_projection","mapping","tool")):uncapped+=1
        counts[disposition]+=1; rows.append({
            "path":s,"bytes":(ROOT/s).stat().st_size,"sha256":hashes[s],"disposition":disposition,"reason":reason,
            "dirty_or_untracked":int(s in modified),"identical_media_count":len(dup[hashes[s]]),"alias_or_sku":list_view(alias),
            "source":list_view(ev["source"]),"scene_or_atlas":list_view(ev["scene_atlas"]),"data":list_view(ev["data"]),
            "test":list_view(ev["fixture"]),"legacy_projection":list_view(ev["historical_projection"]),
            "mapping":list_view(ev["mapping"]),"tool":list_view(ev["tool"]),"export_reference":bool(ev["export_only"])})
    missing=[]
    for n in tracked|unknown:
        if n.startswith("game/") and n.endswith((".uid",".import")) and (ROOT/n).is_file() and not (ROOT/str(Path(n).with_suffix(""))).is_file():missing.append(n)
    return rows,{"schema":"m20.asset-disposition/1","head":git("rev-parse","HEAD").decode().strip(),"census_files":len(rows),
            "import_or_uid_sidecars_observed":sidecount,"frozen_originals_rewritten":False,"disposition_counts":dict(sorted(counts.items())),
            "fewer_literal_edges_than_preset_or_none":uncapped,"files_without_source_after":sorted(missing),
            "identical_digest_groups":sum(len(v)>1 for v in dup.values()),"unresolved_retained":unsettled,
            "deletions":[check_deletion()]+retired_kit_files(),"notes":["A referenced texture need not be naturally visible. No export or policy row proves functional reachability.",
            "Tool/fixture edge list is conservative, not a complete reverse graph for arbitrary expressions; unresolved files were not deleted.",
            "Frozen ZIPs, licenses, historical evidence, tracked original art, mutable user files and Godot import caches were not modified."]}
def main():
    ap=argparse.ArgumentParser(description=__doc__);ap.add_argument("--record",action="store_true",help="write only M20 evidence");a=ap.parse_args()
    rows,result=scan()
    if a.record:
        OUT.mkdir(parents=True,exist_ok=True)
        with (OUT/"retained-media.csv").open("w",encoding="utf-8-sig",newline="") as f:
            w=csv.DictWriter(f,fieldnames=rows[0]);w.writeheader();w.writerows(rows)
        (OUT/"retirement.json").write_text(json.dumps(result,indent=2,ensure_ascii=False)+"\n","utf-8")
    print(json.dumps({**{k:v for k,v in result.items() if k not in ("unresolved_retained","notes","deletions")},"deleted_count":len(result["deletions"]),"deleted_bytes":sum(r["bytes"] for r in result["deletions"])},ensure_ascii=True))
if __name__=="__main__":main()

