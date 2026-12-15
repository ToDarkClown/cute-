"""Build a disposable S7 review catalog for s7_3b_campaign_gate.

Use --sequential-growth and --natural-seed. Revisions match the source for
paired tests only. Publishing would require new revisions and history entries.
"""
import json
from pathlib import Path
from tempfile import mkdtemp

from s7_3_formations import compile_formation, enemy_speeds, spacing_summary

ROOT = Path(__file__).resolve().parents[1]
# Keep recruitment, first use, G071 lane expansion and first star windows intact.
LONG = (64, 65, 66, 68, 73, 74, 76, 77, 83, 84, 85, 87, 88, 92, 95, 97, 99)


def tune(level, speeds):
    # Only change timing. Keep enemy counts, income, threat accounting and
    # the entire first, escort and ranged waves exactly as authored.
    for wave in level["waves"][1:]:
        if wave["formation"] == "escort" or any(
                row["enemy"] == "shell_thrower" for row in wave["spawns"]):
            continue
        factor = .67 if wave["formation"] == "patrol" else .84
        original_order = list(wave["spawns"])
        for spawn in original_order:
            spawn["at_tick"] = round(spawn["at_tick"] * factor)
        # Reapply lane spacing after a delay propagates across lanes. Each
        # pass fixes at least the next entry in the original queue.
        for _ in range(len(original_order) + 1):
            compile_formation({**level, "waves": [wave]}, speeds)
            if wave["spawns"] == original_order:
                break
            wave["spawns"] = original_order.copy()
            previous = 0
            for spawn in original_order:
                previous = spawn["at_tick"] = max(previous, spawn["at_tick"])
        else:
            raise ValueError("Unstable queue in " + level["id"])
    if spacing_summary(level, speeds)["same_position_and_tick"]:
        raise ValueError("Coincident spawns in " + level["id"])


def build():
    base = ROOT / "tmp/checks"
    base.mkdir(parents=True, exist_ok=True)
    out = Path(mkdtemp(prefix="pace-review-", dir=base))
    speeds = enemy_speeds()
    world = json.loads((ROOT / "game/data/campaign_s7/world.json").read_text("utf8"))
    entries = [e for r in world["regions"] for c in r["chapters"] for e in c["levels"]]
    economy = json.loads((ROOT / "game/data/economy_v3.json").read_text("utf8"))["campaign"]
    manifest = {"version": 1, "status": "candidate", "levels": [], "progression_payouts": []}
    if len(entries) != 300:
        raise ValueError("Expected the reviewed 300-level catalog")
    for n, entry in enumerate(entries, 1):
        key = f"G{n:03}"
        path = entry["path"].removeprefix("res://")
        target = (out / path).resolve()
        if not target.is_relative_to(out) or not path.startswith("data/campaign_s7/"):
            raise ValueError(path)
        raw = (ROOT / "game" / path).read_bytes()
        level = json.loads(raw)
        if entry["id"] != key or level["id"] != key or level["content_revision"] != entry["revision"]:
            raise ValueError(key)
        reward = economy.get(key, level.get("economy", {}))
        # The sequential ledger replays all payouts. No additional income.
        manifest["levels"].append({"id": key, "path": path, "candidate_prior_income_after_g100": 0})
        manifest["progression_payouts"].append(reward["first"] + reward.get("chapter_end", 0))
        target.parent.mkdir(parents=True, exist_ok=True)
        if n in LONG:
            tune(level, speeds)
            target.write_text(json.dumps(level, ensure_ascii=False, indent=2) + "\n", encoding="utf8")
        else:
            target.write_bytes(raw)
    (out / "manifest.json").write_text(json.dumps(manifest, indent=2), encoding="utf8")
    return out


if __name__ == "__main__":
    print(build())
