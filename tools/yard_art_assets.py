"""Verify the redrawn garden art set (yard_v3) against its own registry."""
from check_assets import exact_file, image_metadata, sha

POLICY = "tools/policy_garden_guard_yard_v3.json"
SOURCES = "research/garden-guard/yard-v3/svg/"
TARGETS = "res://assets/garden_guard/ui/yard_v3/"


def check_yard_art(checker, approved):
    policy = checker.load(POLICY)
    assets = policy.get("assets") if isinstance(policy, dict) else None
    if not isinstance(assets, dict) or not assets or not policy.get("provenance"):
        checker.error("yard_art_policy", POLICY)
        return
    for name, row in assets.items():
        checker.require(row["source"] == SOURCES + name + ".svg" and row["target"] == TARGETS + name + ".png",
                        "yard_art_path", name)
        deployed = exact_file(checker.root / "game", row["target"][6:]).read_bytes()
        checker.require(row["sha256"] == sha(deployed) and row["canvas"] == list(image_metadata(deployed)[:2]),
                        "yard_art_bytes", name)
        checker.require(row["source_sha256"] == sha(exact_file(checker.root, row["source"]).read_bytes()),
                        "yard_art_source", name)
        consumer = exact_file(checker.root, row["consumer"]).read_text(encoding="utf8")
        checker.require(row["consumer"].startswith("game/scripts/") and row["token"] in consumer,
                        "yard_art_consumer", name)
        checker.require(row["target"][6:] not in approved, "yard_art_collision", name)
        approved[row["target"][6:]] = row["sha256"]
    checker.stages["yard_art"] = {"status": "checked", "images": len(assets)}
