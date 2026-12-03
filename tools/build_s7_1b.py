"""Freeze the S7-1B campaign revisions from the original production catalog audit."""

import argparse
from collections import defaultdict
from copy import deepcopy
import json
from pathlib import Path

from campaign_s7 import GAME, WORLD


WEIGHT = dict(slime=1, armadillo=1.6, shell_slime=2.5, shell_thrower=2.1,
              roller=1.6, sprout_slime=2.3, herb_snail=2, burrow_mole=1.8,
              wind_hare=1.7, clover_medic=2, brass_beetle=2.1, frost_moth=2)
PACK = "res://data/campaign_s7/s7_1b/"
FARM = "campaign_s7_1b"


def budget(level, opening):
    number = int(level["id"][1:])
    if level["id"] == "G1007":
        return 18
    if number > 100:
        return min(level["initial_food"], 11)
    if number <= 10:
        return min(level["initial_food"], 6 if number < 8 else 7)
    chapter = (number - 1) // 10
    lanes = opening["lanes"]
    complex_goal = level["goal"] in {"dual", "escort"}
    return min(13, 6 + chapter // 2 + int(lanes >= 3) + int(complex_goal)
               + int(number == 100))


def press_wave(wave, index, total, level):
    spawns = wave["spawns"]
    profile = wave.get("profile", "")
    number = int(level["id"][1:])
    if number <= 12 or level["id"] == "G1007" or profile == "recovery" or index == 0:
        return
    lanes = defaultdict(list)
    for spawn in spawns:
        lanes[spawn["lane"]].append(spawn)
    lane_factor = 0.85 if number >= 31 else 0.94
    gap_factor = 0.90
    if profile in {"swarm", "converge", "finale"} or index == total - 1:
        gap_factor = 0.78 if number >= 31 else 0.88
    for lane in lanes.values():
        first = lane[0]["at_tick"]
        for spawn in lane:
            spawn["at_tick"] = round(first * lane_factor + (spawn["at_tick"] - first) * gap_factor)

    if number >= 15 and profile == "swarm":
        split_count = sum(s["enemy"] == "sprout_slime" for s in spawns)
        if len(spawns) + 2 * split_count <= 54 and split_count < 5:
            lane = max(lanes.values(), key=len)
            candidate = next((s for s in lane[1:] if s["enemy"] == "slime" and not s.get("elite")), None)
            if candidate:
                candidate["enemy"] = "sprout_slime"

    if number >= 41 and (profile in {"support", "converge", "finale"} or level["id"] == "G1004"):
        for lane in lanes.values():
            heavy = next((i for i, s in enumerate(lane) if s["enemy"] == "shell_slime"), None)
            medic = next((i for i, s in enumerate(lane) if s["enemy"] in {"herb_snail", "clover_medic"}), None)
            if heavy is not None and medic is not None:
                first = lane[heavy]["at_tick"]
                lane[medic]["at_tick"] = min(lane[-1]["at_tick"], first + 18)
    spawns.sort(key=lambda item: (item["at_tick"], item["lane"]))


def revision_for(level, opening, stage):
    level.pop("tuning_revision", None)
    level["content_revision"] = opening["content_revision"] + 1
    level["initial_food"] = budget(level, opening)
    level["campaign_rules"] = 2
    level["stat_revision"] = (FARM if stage == "D" else opening["stat_revision"] or "campaign_support_control")
    if stage in {"B", "C", "D"}:
        level["farm_revision"] = FARM
    if stage in {"C", "D"}:
        for index, wave in enumerate(level["waves"]):
            press_wave(wave, index, len(level["waves"]), level)
    for wave in level["waves"]:
        for spawn in wave["spawns"]:
            spawn.pop("group_order", None)
            spawn.pop("index_in_group", None)
        for field in ("count", "groups", "target_threat_budget", "resolved_threat", "raw_hp_including_children",
                      "total_entities_upper_bound", "first_spawn_tick_by_lane", "last_spawn_tick"):
            wave.pop(field, None)
        wave["resolved_threat"] = round(sum(WEIGHT[s["enemy"]] * (1.6 if s.get("elite") else 1.0)
                                            for s in wave["spawns"]), 2)
    return level


def write_level(path, level):
    path.parent.mkdir(parents=True, exist_ok=True)
    # Keep one line per spawn-bearing wave, preserving readability without a large diff.
    fields = [f"  {json.dumps(key)}: {json.dumps(value, ensure_ascii=False)}"
              for key, value in level.items() if key != "waves"]
    waves = ",\n".join("    " + json.dumps(wave, ensure_ascii=False) for wave in level["waves"])
    fields.append('  "waves": [\n' + waves + "\n  ]")
    path.write_text("{\n" + ",\n".join(fields) + "\n}\n", encoding="utf-8")


def install_revisions(levels, openings):
    world = json.loads(WORLD.read_text(encoding="utf-8"))
    entries = {entry["id"]: entry for region in world["regions"] for chapter in region["chapters"]
               for entry in chapter["levels"]}
    for level_id, level in levels.items():
        old = openings[level_id]
        name = f"{level_id.lower()}.json"
        new_path = PACK + name
        write_level(GAME / new_path.removeprefix("res://"), level)
        if level_id in entries:
            entry = entries[level_id]
        else:
            entry = world.setdefault("sample_revisions", {}).setdefault(level_id, {})
        if entry.get("path") == new_path:
            continue
        entry.setdefault("history", []).append({"revision": old["content_revision"], "path": old["source"]})
        entry.update(path=new_path, revision=level["content_revision"])
    WORLD.write_text(json.dumps(world, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("audit", type=Path)
    parser.add_argument("output", type=Path)
    parser.add_argument("--install", action="store_true")
    args = parser.parse_args()
    source = json.loads(args.audit.read_text(encoding="utf-8"))
    openings = {row["id"]: row for row in source["openings"]}
    if len(openings) != 108 or openings["G099"]["initial_food"] != 36:
        parser.error("需要 S7-1 改前的完整 100 + 8 关运行时审计。")
    for stage in ("A", "B", "C", "D"):
        levels = {key: revision_for(deepcopy(level), openings[key], stage) for key, level in source["levels"].items()}
        for key, level in levels.items():
            write_level(args.output / stage / f"{key.lower()}.json", level)
        if args.install and stage == "D":
            install_revisions(levels, openings)


if __name__ == "__main__":
    main()
