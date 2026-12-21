"""Compare two gated G134/G017 native resolver captures, excluding read-only art metadata."""
import argparse
import json
from pathlib import Path


def normalized(obj):
    if isinstance(obj, dict):
        return {k: normalized(v) for k, v in obj.items() if not k.startswith("t10_")}
    if isinstance(obj, list):
        return [normalized(v) for v in obj]
    return obj


def read(directory):
    directory = Path(directory)
    def load(name):
        return json.loads((directory / name).read_text("utf-8"))
    report = load("rework_play.json")
    assert report["complete"] and not report["failures"], (directory, report["failures"])
    data = {}
    for entry in report["steps"]:
        if "capture" in entry:
            data[entry["capture"]] = normalized({k: entry[k] for k in ("seed", "tier", "source", "source_pad", "receipts", "targets", "routes")})
    for entry in load("priority-route-events.json"):
        assert entry["receipt"], entry["route"]
        data[entry["route"]] = normalized({k: entry[k] for k in ("level", "tier", "expected", "receipt", "formal")})
    for entry in load("five-fx-events.json"):
        assert entry["expected_receipt"] != "not-observed", entry["sample"]
        data[entry["sample"]] = normalized({k: entry[k] for k in ("seed", "tier", "guard_pad", "expected_receipt", "events", "routes", "hp", "enemy_hp", "food")})
    return data


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("old"); parser.add_argument("new")
    parser.add_argument("--out", type=Path)
    args = parser.parse_args()
    old, new = read(args.old), read(args.new)
    keys = sorted(old.keys() | new.keys())
    different = {k: [q for q in old.get(k, {}) if old[k].get(q) != new.get(k, {}).get(q)]
                 for k in keys if old.get(k) != new.get(k)}
    result = {"same_scene_pairs": len(keys) - len(different), "total_pairs": len(keys), "differences": different,
              "old": str(Path(args.old)), "new": str(Path(args.new)), "receipt_scope": "same seed, actual resolver rows; read-only t10_ metadata ignored",
              "same_game_at_end": not different, "naturally_played_levels": False}
    out = json.dumps(result, ensure_ascii=False, indent=2)
    print(out)
    if args.out:
        args.out.write_text(out + "\n", encoding="utf-8")
    return 1 if different else 0


if __name__ == "__main__":
    raise SystemExit(main())

