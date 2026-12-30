"""Strict candidate-only asset registration; no change to ArtLibrary or any old approval.

M14 relocates approved image bytes verbatim into a distinct signed runtime namespace.
The claims in a new manifest are insufficient without the existing independently reviewed
source registration and stable import settings. A packed deployment is a separate product.
"""
import collections
import hashlib
import json
import re
from pathlib import Path
from check_assets import exact_file, IMAGE_SUFFIXES, sha

PREFIX = "res://data/m14/runtime/"
INDEX = "data/m14/index.json"
CATALOG = "scripts/garden_guard/m14/resource_catalog.gd"
RESOURCE_STAMP = "scripts/garden_guard/m14/resource_stamp.gd"
DEPLOYMENT_STAMP = "scripts/garden_guard/m14/deployment_stamp.gd"
DEPLOYED = "res://data/m14/deployed.json"
REVIEW = "design/garden-guard/m14/evidence/"
EXPECTED_KINDS = {"B2-render":245, "form-atlas":128, "form-portrait":12,
                  "F1-business":8, "effect-resource":3}
# The exact 396 name/digest pairs independently rechecked against old approvals
# in the final current candidate; a same-cardinality substitute is not approval.
EXPECTED_IMAGE_SET_SHA = "f66cf9dff1d6fc7344c7f036a0de735656d5acff11d71074bfbf8b3bdeff570b"

def image_set_sha(images):
    return sha(("\n".join(k+" "+v for k,v in sorted(images.items()))+"\n").encode())
# Exact already-audited source-mode template and _verify_runtime body. Any change
# to the guard itself requires a fresh review, not automatic reference exemption.
SOURCE_TEMPLATE_SHA = "6f77f78ec46a0f288be157e41a792d2333b26f6259f20b2fc09dded85a3d16ee"
VERIFY_RUNTIME_SHA = "d5c85ee25e6faad76d5b82af20384dbbabe9695334c08cfd9eff57eb54b62819"

def need(ok, message):
    if not ok:
        raise ValueError(message)

def unique_pairs(pairs):
    result = {}
    for k, v in pairs:
        need(k not in result, "duplicate registration key: " + k)
        result[k] = v
    return result

def document(raw):
    result = json.loads(raw, object_pairs_hook=unique_pairs)
    need(isinstance(result, dict), "not a registration object")
    return result

def by_path(rows):
    result = {}
    for row in rows:
        key = row["path"]
        need(isinstance(key, str) and key.startswith("res://") and key not in result,
             "invalid or duplicate media path: " + str(key))
        result[key] = row
    return result

def matching(game, row):
    data = exact_file(game, row["path"][6:]).read_bytes()
    need(type(row["bytes"]) is int and row["bytes"] > 0 and len(data) == row["bytes"]
         and sha(data) == row["sha256"], "signed file changed: " + row["path"])
    return data

def verify_source_stage_contract(game, files):
    """Classify exactly one build-generated reference, not an optional/missing file."""
    template = matching(game, files["res://" + DEPLOYMENT_STAMP])
    need(sha(template) == SOURCE_TEMPLATE_SHA, "not the reviewed source-only deployment template")
    loader = matching(game, files["res://" + CATALOG]).decode("utf8")
    runtime_body = loader.split("static func _verify_runtime", 1)[1].split("\nstatic func ", 1)[0]
    need(sha(runtime_body.encode("utf8")) == VERIFY_RUNTIME_SHA
         and loader.count('"' + DEPLOYED + '"') == 1,
         "M14 source/packed runtime validation branch changed")
    output = game / DEPLOYED[6:]
    need(not output.exists() and not output.is_symlink(), "source checkout must not contain a staged deployment manifest")
    return {(CATALOG, DEPLOYED)}

def derived_import(game, name, reference, side):
    # Mirror the explicitly reviewed deterministic namespace/UID/path rewrite.
    # Everything else, including original importer options, is unchanged.
    src, dst = "res://tests/" + name, PREFIX + name
    old = exact_file(game, src[6:] + ".import").read_text("utf8")
    old_digest = hashlib.md5(src.encode(), usedforsecurity=False).hexdigest()
    new_digest = hashlib.md5(dst.encode(), usedforsecurity=False).hexdigest()
    uid = "uid://" + "".join(chr(97+int(x,16)) for x in ("1"+sha(dst.encode())[:10]))
    expected = re.sub(r'(?m)^uid="uid://[a-z0-9]+"$', 'uid="'+uid+'"',
                      old.replace(src, dst).replace(old_digest, new_digest))
    need("[params]" in expected and src not in expected
         and (".godot/imported/" not in expected or new_digest in expected),
         "unrecognized importer path contract: " + name)
    need(side == expected.encode("utf8") and reference["uid"] == uid
         and reference["params_sha256"] == sha(expected[expected.index("[params]"):].encode()),
         "M14 importer differs from independently approved source settings: " + name)
    return uid

def registration(root, approved):
    root = Path(root)
    game = root / "game"
    if not any((game/p).exists() for p in ("data/m14", CATALOG, RESOURCE_STAMP, DEPLOYMENT_STAMP)):
        return {}, set(), []
    try:
        project = game / "project.godot"
        formal = project.is_file() and 'run/main_scene="res://scenes/garden_guard/campaign.tscn"' in project.read_text("utf8").splitlines()
        from m16_player_delta import active as m16_active, policy as m16_policy
        newest = formal and m16_active(root)
        if newest:m16_policy(root)
        from m16r_player_delta import active as revision_active, IMAGES as revision_roster
        revision=newest and revision_active(root)
        prefix = "design/garden-guard/m16/revision/evidence/resources/M16R" if revision else "design/garden-guard/m16/evidence/resources/M16" if newest else "design/garden-guard/m15/evidence/resources/M15" if formal else REVIEW+"M14"
        allow = document(exact_file(root, prefix+"-resource-allowlist.json").read_bytes())
        provenance = document(exact_file(root, prefix+"-resource-provenance.json").read_bytes())
        need(allow["schema"]=="m14.release-resource-inputs/1"
             and provenance["schema"]=="m14.development-resource-disposition/1",
             "M14 resource witness schema")
        files = by_path(allow["files"])
        import_inputs = by_path(allow["import_inputs"])
        raw = matching(game, files["res://"+INDEX])
        stamp = matching(game, files["res://"+RESOURCE_STAMP]).decode("utf8")
        need(re.findall(r"(?m)^const SIZE := (\d+)$",stamp)==[str(len(raw))]
             and re.findall(r'(?m)^const SHA := "([0-9a-f]{64})"$',stamp)==[sha(raw)],
             "signed M14 resource index mismatch")
        index = document(raw)
        need(index["schema"]=="garden-guard.player-resources/1", "M14 resource index schema")
        # Exact current media set, not a wildcard extension to any formal asset directory.
        image_rows = {name: row for name, row in index["runtime"].items()
                      if Path(name).suffix.lower() in IMAGE_SUFFIXES}
        expected_kinds=dict(EXPECTED_KINDS)
        if newest:expected_kinds.update({"m16-HD-life":3,"m16-original-wardrobe":2})
        if revision:expected_kinds.update({"m16r-corgi-atlas":len(revision_roster)})
        need(collections.Counter(r["kind"] for r in image_rows.values())==expected_kinds,
             "Approved media class/cardinality changed")
        paths = {PREFIX + name for name,row in image_rows.items() if row["kind"]!="m16-original-wardrobe"}
        all_paths={row["path"] for row in image_rows.values()}
        listed = {p for p in files if p.startswith("res://data/m14/")
                  and Path(p).suffix.lower() in IMAGE_SUFFIXES}
        need(paths == listed, "M14 image allowlist/index differ")
        side_paths = {p+".import" for p in all_paths}
        imported_images = {p for p in import_inputs if
                           Path(p.removesuffix(".import")).suffix.lower() in IMAGE_SUFFIXES}
        need(side_paths == imported_images, "M14 image import inputs do not match index")
        # Source and target bytes must match the already verified OLD asset hash.
        # Passing a self-consistent but unapproved M14 manifest is not enough.
        media = {}
        uids = set()
        for name, row in sorted(image_rows.items()):
            if row["kind"]=="m16-original-wardrobe":
                need(newest,"M16 art not active")
                dest=row["path"]
                need(dest=="res://assets/garden_guard_m16_wardrobe/"+Path(name).name
                     and row==files[dest], "M16 wardrobe runtime entry mismatch")
                origin=provenance["sources"][dest]
                want=row["sha256"]
                need(origin["file"]=="game/"+dest[6:] and origin["sha256"]==want==approved.get(dest[6:]),
                     "M16 wardrobe lacks independent art approval")
                matching(game,row)
                side=import_inputs[dest+".import"]
                text=matching(game,side).decode("utf8")
                uid=re.search(r'(?m)^uid="(uid://[a-z0-9]+)"$',text)
                need(uid is not None and uid[1]==side["uid"] and uid[1] not in uids
                     and f'source_file="{dest}"' in text and "[params]" in text
                     and sha(text[text.index("[params]"):].encode())==side["params_sha256"], "M16 direct import mismatch")
                uids.add(uid[1])
                # Direct approved wardrobe asset already accounted for in source art.
                continue
            dest = PREFIX + name
            source = "tests/" + name
            need(row["path"] == dest and row == files[dest], "M14 relocated entry mismatch: " + name)
            origin = provenance["sources"][dest]
            want = row["sha256"]
            need(origin["file"] == "game/" + source
                 and origin["sha256"] == want == approved.get(source)
                 and dest[6:] not in approved,
                 "M14 media lacks independent prior approval or overlaps it: " + name)
            target = matching(game, row)
            need(target == exact_file(game, source).read_bytes(),
                 "M14 media not a byte-for-byte approved relocation: " + name)
            side = import_inputs[dest+".import"]
            uid = derived_import(game, name, side, matching(game, side))
            need(uid not in uids, "M14 importer UID collision")
            media[dest[6:]] = want
            uids.add(uid)
        on_disk = {p.relative_to(game).as_posix() for p in (game/"data/m14").rglob("*")
                   if p.is_file() and p.suffix.lower() in IMAGE_SUFFIXES}
        need(set(media)==on_disk, "M14 undeclared/missing candidate media")
        original={k:v for k,v in media.items() if not k.startswith(("data/m14/runtime/m16_corgi_life/","data/m14/runtime/m16r_corgi/"))}
        need(image_set_sha(original)==EXPECTED_IMAGE_SET_SHA, "M14 exact approved image set changed")
        stage_refs = verify_source_stage_contract(game, files)
        return media, stage_refs, []
    except (OSError, ValueError, KeyError, TypeError, IndexError, AttributeError) as e:
        return {}, set(), [str(e)]
