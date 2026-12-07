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
PROVENANCE = "Project-owner supplied Claude design kit, archived 2026-12-07."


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


def read_json(path):
    return json.loads(path.read_text(encoding="utf8"))


def manifest(root):
    return read_json(root / ARCHIVE / "02-ui-kit/ui-kit-manifest.json")["items"]


def write_json(path, value):
    path.write_text(json.dumps(value, ensure_ascii=False, indent=2, sort_keys=True) + "\n", encoding="utf8")


def register(root, asset_id, consumer, token):
    source, target = asset_paths(asset_id)
    usage = exact_file(root, consumer)
    if not consumer.startswith("game/scripts/") or not token or token not in usage.read_text(encoding="utf8"):
        raise ValueError(f"Missing scripted consumer: {consumer} / {token}")
    policy_path, runtime_path = root / POLICY, root / RUNTIME
    policy = read_json(policy_path) if policy_path.exists() else {"provenance": PROVENANCE, "assets": {}}
    runtime = read_json(runtime_path) if runtime_path.exists() else {}
    data = exact_file(root, source).read_bytes()
    canvas = list(image_metadata(data)[:2])
    destination = root / "game" / target[6:]
    if asset_id in policy["assets"] or asset_id in runtime or destination.exists():
        raise ValueError(f"Asset is already present. Review its registered entry: {asset_id}")
    runtime[asset_id] = runtime_entry(asset_id, manifest(root), canvas)
    policy["assets"][asset_id] = {
        "source": source, "target": target, "canvas": canvas, "sha256": sha(data),
        "consumer": consumer, "token": token, "provenance": PROVENANCE,
    }
    destination.parent.mkdir(parents=True, exist_ok=True)
    shutil.copyfile(root / source, destination)
    write_json(policy_path, policy)
    write_json(runtime_path, runtime)


def check_cute_ui(checker, approved):
    policy = checker.load(POLICY)
    runtime = checker.load(RUNTIME)
    assets = policy.get("assets") if isinstance(policy, dict) else None
    if not isinstance(runtime, dict) or not isinstance(assets, dict) or not assets or assets.keys() != runtime.keys():
        checker.error("cute_ui_mapping", RUNTIME)
        return
    specs = manifest(checker.root)
    checker.require(policy.get("provenance") == PROVENANCE, "cute_ui_provenance", POLICY)
    for asset_id, row in assets.items():
        source, target = asset_paths(asset_id)
        entry = exact_file(checker.root, source).read_bytes()
        deployed = exact_file(checker.root / "game", target[6:]).read_bytes()
        canvas = list(image_metadata(entry)[:2])
        checker.require(row["source"] == source and row["target"] == target and row["provenance"] == PROVENANCE,
                        "cute_ui_provenance", asset_id)
        checker.require(row["canvas"] == canvas and row["sha256"] == sha(entry) == sha(deployed),
                        "cute_ui_bytes", asset_id)
        checker.require(runtime.get(asset_id) == runtime_entry(asset_id, specs, canvas), "cute_ui_geometry", asset_id)
        consumer = exact_file(checker.root, row["consumer"])
        checker.require(row["consumer"].startswith("game/scripts/") and bool(row["token"])
                        and row["token"] in consumer.read_text(encoding="utf8"), "cute_ui_consumer", asset_id)
        checker.require(target[6:] not in approved, "cute_ui_collision", asset_id)
        approved[target[6:]] = row["sha256"]
    checker.stages["cute_ui"] = {"status": "checked", "images": len(assets)}


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("asset_id")
    parser.add_argument("--consumer", required=True, help="Game script path relative to repository root")
    parser.add_argument("--token", help="Literal ID or family stem in the consumer script")
    args = parser.parse_args()
    register(ROOT, args.asset_id, args.consumer, args.token or args.asset_id)
