"""Register one used Small Garden Journal asset without refreshing prior approvals."""
import argparse
import json
import re
import shutil
from pathlib import Path

from check_assets import exact_file, image_metadata, sha

ROOT = Path(__file__).resolve().parents[1]
ARCHIVE = "design/cute-ui-design-kit/"
POLICY = "tools/policy_garden_guard_cute_ui.json"
RUNTIME = "game/data/s8_cute_ui.json"
PROVENANCE = "Project-owner supplied Claude design kit v2, archived 2026-12-08."
REVISIONS = "design/garden-guard/cute-ui-v2-revisions/"
REVISION_PROVENANCE = "Project revision of the project-owner supplied Claude design kit v2."
SCENE_MODULES = ("breakout", "bubble", "garden", "lobby", "marble", "pinball", "seed")
SCENE_SCALES = ("1x", "2x", "2.5x", "3x")


def asset_paths(asset_id):
    if not re.fullmatch(r"(?:color/|mono/)?[a-z][a-z0-9_]*", asset_id):
        raise ValueError(f"Invalid asset ID: {asset_id}")
    if "/" in asset_id:
        source = "03-icons/svg/" + asset_id + ".svg"
        deployed = "icons/" + asset_id + ".svg"
    else:
        source = "02-ui-kit/png/@1x/" + asset_id + ".png"
        deployed = "parts/" + asset_id + ".png"
    return ARCHIVE + source, "res://assets/garden_guard/ui/cute_kit/" + deployed


def runtime_entry(asset_id, manifest, canvas):
    _, target = asset_paths(asset_id)
    result = {"texture": target}
    if "/" in asset_id:
        return result
    spec = manifest[asset_id]
    sides = ("left", "top", "right", "bottom")
    pad = [(spec.get("pad") or {}).get(side, 0) for side in sides]
    result["pad"] = pad
    result["visible"] = [canvas[0] - pad[0] - pad[2], canvas[1] - pad[1] - pad[3]]
    if spec.get("slice") is not None and asset_id != "badge_count":
        result["slice"] = [spec["slice"][side] for side in sides]
        result["content"] = [(spec.get("content") or {}).get(side, 0) for side in sides]
        result["tile"] = spec["stretch"] == "tile"
        # The three-pixel rule and the rail cross sections keep their native thickness.
        # Leave a one-pixel centre for Godot's nine-patch draw on eaten axes.
        for axis in (0, 1):
            if result["slice"][axis] + result["slice"][axis + 2] == canvas[axis]:
                result["slice"][axis + 2] -= 1
    return result


def scene_asset(root, asset_id, scale, revision):
    match = re.fullmatch(r"scene/([a-z]+)/([a-z][a-z0-9_]*)", asset_id)
    if not match or match[1] not in SCENE_MODULES or scale not in SCENE_SCALES:
        raise ValueError(f"Invalid scene asset or scale: {asset_id} / {scale}")
    module, name = match.groups()
    folder = ARCHIVE + f"07-art/{module}/"
    items = read_json(exact_file(root, folder + "manifest.json"))["items"]
    if isinstance(items, list):
        items = {item["name"]: item for item in items}
    if name not in items:
        raise ValueError(f"Unknown scene asset: {asset_id}")
    spec = items[name]
    files = spec["file"]
    relative = f"png/@{scale}/{name}.png"
    if isinstance(files, dict):
        available = files.get(scale) == relative
    else:
        available = files == name + ".png" and any(
            str(value).removeprefix("@").removesuffix("x") == scale[:-1] for value in spec["scales"]
        )
    if not available:
        raise ValueError(f"Scale {scale} is unavailable for {asset_id}")
    original = exact_file(root, folder + relative)
    source = REVISIONS + module + "/" + relative if revision else folder + relative
    data = exact_file(root, source).read_bytes() if revision else original.read_bytes()
    if not data.startswith(b"\x89PNG\r\n\x1a\n"):
        raise ValueError(f"Scene asset must be a PNG: {source}")
    width, height, frames = image_metadata(data)
    if frames != 1:
        raise ValueError(f"Scene asset must be a single frame: {source}")
    canvas = [width, height]
    if revision and canvas != list(image_metadata(original.read_bytes())[:2]):
        raise ValueError(f"Revision must match the original {scale} canvas: {asset_id}")
    target = f"res://assets/garden_guard/ui/cute_kit/{asset_id}.png"
    sides = ("left", "top", "right", "bottom")
    pad = [(spec.get("pad") or {}).get(side, 0) for side in sides]
    size = spec["size_1x"]
    visible = spec.get("visible_1x") or {"w": size["w"] - pad[0] - pad[2], "h": size["h"] - pad[1] - pad[3]}
    entry = {"texture": target, "visible": [visible["w"], visible["h"]]}
    # Higher-resolution scene layers are drawn into logical Rect2s. StyleBoxTexture
    # uses source pixels for its slice margins, so shared UI styles use the 1x slice.
    if scale == "1x" and spec.get("slice"):
        entry["slice"] = [spec["slice"][side] for side in sides]
        entry["pad"] = pad
        entry["content"] = [(spec.get("content") or {}).get(side, 0) for side in sides]
        entry["tile"] = spec.get("stretch") == "tile"
        if spec.get("stretch") == "tile-x":
            entry["tile_x"] = True
    return source, target, data, canvas, entry


def asset_data(root, asset_id, specs, scale=None, revision=False):
    if asset_id.startswith("scene/"):
        return scene_asset(root, asset_id, scale, revision)
    if scale is not None or revision:
        raise ValueError("Scale and revision options apply to scene assets only")
    source, target = asset_paths(asset_id)
    data = exact_file(root, source).read_bytes()
    canvas = list(image_metadata(data)[:2])
    return source, target, data, canvas, runtime_entry(asset_id, specs, canvas)


def read_json(path):
    return json.loads(path.read_text(encoding="utf8"))


def manifest(root):
    return read_json(root / ARCHIVE / "02-ui-kit/ui-kit-manifest.json")["items"]


def write_json(path, value):
    path.write_text(json.dumps(value, ensure_ascii=False, indent=2, sort_keys=True) + "\n", encoding="utf8")


def register(root, asset_id, consumer, token, scale=None, revision=False):
    usage = exact_file(root, consumer)
    if not consumer.startswith("game/scripts/") or not token or token not in usage.read_text(encoding="utf8"):
        raise ValueError(f"Missing scripted consumer: {consumer} / {token}")
    policy_path, runtime_path = root / POLICY, root / RUNTIME
    policy = read_json(policy_path) if policy_path.exists() else {"provenance": PROVENANCE, "assets": {}}
    runtime = read_json(runtime_path) if runtime_path.exists() else {}
    source, target, data, canvas, entry = asset_data(root, asset_id, manifest(root), scale, revision)
    destination = root / "game" / target[6:]
    if asset_id in policy["assets"] or asset_id in runtime or destination.exists():
        raise ValueError(f"Asset is already present. Review its registered entry: {asset_id}")
    runtime[asset_id] = entry
    row = {
        "source": source, "target": target, "canvas": canvas, "sha256": sha(data),
        "consumer": consumer, "token": token,
        "provenance": REVISION_PROVENANCE if revision else PROVENANCE,
    }
    if scale is not None:
        row["scale"] = scale
        row["revision"] = revision
    policy["assets"][asset_id] = row
    destination.parent.mkdir(parents=True, exist_ok=True)
    shutil.copyfile(root / source, destination)
    write_json(policy_path, policy)
    write_json(runtime_path, runtime)


M20_RETIREMENT = "tools/policy_m20_retired_assets.json"
M20_BASE = "e6878074c93db89488d69363012186cb0aba7d429f7b47b70d2d495270e26e5b"
M20_DELTA = "a0f21ed30e547ccf7baf633bf6192130b78d2220539843ec60ba80ed5a768df0"

def retirement(root, assets):
    # Isolated registration fixtures and historical copies can still have their
    # own smaller, fully verified policy. The actual 441-entry predecessor must
    # have its independently pinned M20 decision, never a set inferred from disk.
    policy_sha = sha((root / POLICY).read_bytes())
    f = root / M20_RETIREMENT
    if not f.exists() and policy_sha != M20_BASE:
        return {}, {}
    if policy_sha != M20_BASE or not f.is_file() or sha(f.read_bytes()) != M20_DELTA:
        raise ValueError("M20 predecessor or approved retirement receipt is missing/changed")
    doc = read_json(f)
    rows = doc["retired_inputs"]
    retired = {v["asset_id"]: k for k,v in rows.items() if k.endswith(".png")}
    if (len(retired) != 50 or len(rows) != 100 or len(doc["moved_consumers"]) != 4
            or doc["predecessor_sha256"] != policy_sha or set(retired) & set(doc["moved_consumers"])):
        raise ValueError("Invalid M20 asset decision")
    for key, n in retired.items():
        original = assets[key]
        if (original["target"] != "res://"+n or rows[n]["source"] != original["source"]
                or rows[n]["sha256"] != original["sha256"] or rows[n+".import"]["asset_id"] != key):
            raise ValueError("Not the exact approved retirement: "+key)
    return retired, doc["moved_consumers"]

def check_retired_copy(checker, name, asset_id, approved):
    dest=checker.root / "game" / name
    checker.require(all(not (p.exists() or p.is_symlink()) for p in (dest,Path(str(dest)+".import"))),
                    "cute_ui_retired_reentry",asset_id)
    checker.require(name not in approved,"cute_ui_collision",asset_id)

def check_cute_ui(checker, approved):
    policy = checker.load(POLICY)
    runtime = checker.load(RUNTIME)
    assets = policy.get("assets") if isinstance(policy, dict) else None
    if not isinstance(runtime, dict) or not isinstance(assets, dict) or not assets:
        checker.error("cute_ui_mapping", RUNTIME)
        return
    try:
        retired,moved = retirement(checker.root,assets)
    except (OSError, ValueError, TypeError, KeyError) as err:
        checker.error("cute_ui_retirement_policy",err)
        return
    if set(runtime) != set(assets)-set(retired):
        checker.error("cute_ui_mapping", RUNTIME)
        return
    specs = manifest(checker.root)
    checker.require(policy.get("provenance") == PROVENANCE, "cute_ui_provenance", POLICY)
    for asset_id, row in assets.items():
        revision = row.get("revision", False)
        source, target, data, canvas, entry = asset_data(checker.root, asset_id, specs, row.get("scale"), revision)
        provenance = REVISION_PROVENANCE if revision else PROVENANCE
        checker.require(row["source"] == source and row["target"] == target and row["provenance"] == provenance,
                        "cute_ui_provenance", asset_id)
        # All original authorities, including the fifty retired deployment copies,
        # still verify against the frozen art masters, dimensions and hashes.
        checker.require(row["canvas"] == canvas and row["sha256"] == sha(data),"cute_ui_bytes",asset_id)
        if asset_id in retired:
            check_retired_copy(checker,retired[asset_id],asset_id,approved)
            continue
        deployed = exact_file(checker.root / "game", target[6:]).read_bytes()
        checker.require(row["sha256"] == sha(deployed), "cute_ui_bytes", asset_id)
        checker.require(runtime.get(asset_id) == entry, "cute_ui_geometry", asset_id)
        use = moved.get(asset_id, row)
        consumer = exact_file(checker.root, use["consumer"])
        checker.require(use["consumer"].startswith("game/scripts/") and bool(use["token"])
                        and use["token"] in consumer.read_text(encoding="utf8"), "cute_ui_consumer", asset_id)
        checker.require(target[6:] not in approved, "cute_ui_collision", asset_id)
        approved[target[6:]] = row["sha256"]
    checker.stages["cute_ui"] = {"status": "checked", "images": len(assets)-len(retired)}
    if retired:checker.stages["cute_ui_m20"] = {"status":"checked","historical":len(assets),"retired":len(retired),"consumer_moved":len(moved)}


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("asset_id")
    parser.add_argument("--consumer", required=True, help="Game script path relative to repository root")
    parser.add_argument("--token", help="Literal ID or family stem in the consumer script")
    parser.add_argument("--scale", choices=SCENE_SCALES, help="Source scale for scene/<module>/<name>")
    parser.add_argument("--revision", action="store_true", help="Use the same-named project revision")
    args = parser.parse_args()
    register(ROOT, args.asset_id, args.consumer, args.token or args.asset_id, args.scale, args.revision)
