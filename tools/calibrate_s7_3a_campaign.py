"""Build the isolated S7-3A candidate from the archived S7-3 review catalog."""
from argparse import ArgumentParser
from collections import Counter
from hashlib import sha256
from itertools import groupby
from pathlib import Path
import shutil

from campaign_s7 import ROOT, read, signatures, validate_geometry
from compose_s7_3_campaign import THREAT, write_json
from s7_3_formations import compile_formation, enemy_speeds, spacing_summary


DESIGN = ROOT / "design/garden-guard"
SOURCE = DESIGN / "s7-3-campaign/review-catalog"
DESTINATION = DESIGN / "s7-3a-campaign/review-catalog"
BEFORE_SAMPLE = (102, 104, 107, 152, 175, 203, 252, 254)
REPRESENTATIVES = (12, 17, 25, 35, 44, 50, 54, 62, 67, 75, 80, 89, 99, 100,
                   102, 104, 107, 116, 125, 137, 146, 150, 152, 158, 167, 175,
                   183, 196, 200, 203, 211, 219, 225, 234, 243, 250, 252, 254,
                   261, 269, 275, 285, 290, 296, 300)
ROUTE_BREAKS = {81: 33, 86: 42, 91: 23, 96: 48}
# First strict-fixed review found these late waves could still be cleared
# without reacting. Add a checked side or back-line threat at a known opening.
FOLLOW_UP_PRESSURE = {
    54: (4, [(0, 127, "shell_thrower"), (1, 180, "armadillo")]),
    158: (4, [(1, 75, "wind_hare"), (0, 91, "brass_beetle")]),
    175: (4, [(1, 80, "shell_thrower"), (0, 135, "armadillo")]),
    196: (3, [(0, 111, "shell_thrower"), (0, 192, "wind_hare"), (0, 258, "shell_thrower")]),
    200: (4, [(0, 105, "clover_medic"), (0, 128, "shell_thrower")]),
    203: (4, [(0, 70, "shell_thrower"), (0, 142, "brass_beetle"), (0, 220, "wind_hare")]),
    211: (4, [(0, 96, "shell_thrower"), (1, 136, "wind_hare")]),
    234: (4, [(2, 124, "shell_thrower"), (1, 148, "shell_slime"), (0, 169, "wind_hare")]),
}
OPENING_BUDGET_REVIEW = {158: 6, 196: 7, 200: 11, 203: 7, 234: 8}


def calibrate(level, number, speeds):
    """Preserve established objective stages and tailor the guard-hold weak points."""
    mode = level["difficulty"]
    if number < 51 or level["goal"] != "survive" or mode not in {"standard", "advanced", "elite"}:
        return []
    if level.get("mechanics", {}).get("boss") or number == 99:
        return []
    waves = level["waves"]
    lanes = len(level["recipe"]["variants"][0]["paths"])
    if number <= 100 and (lanes > 2 or mode == "standard"):
        return []
    if level["initial_food"] > (8 if lanes <= 2 else 10):
        level["initial_food"] -= 1 if lanes >= 3 or mode == "elite" else 2
    toughest = len(waves) - (1 if number % 3 == 0 else 2)
    wave = waves[toughest]
    # A limited fast flank, an armored pair or a split-front arrival tests
    # different cover. Preserve the existing wave's entry times and geometry.
    counter = ("burrow_mole", "armadillo", "roller")[number % 3]
    if mode == "elite":
        counter = ("shell_slime", "burrow_mole", "roller")[number % 3]
    positions = list(range(1, len(wave["spawns"]), max(2, lanes)))
    for index in positions[:2 if mode == "standard" else 3]:
        if not wave["spawns"][index].get("elite"):
            wave["spawns"][index]["enemy"] = counter
    target_lane = (number + toughest) % lanes
    flank = next((row for row in wave["spawns"] if row["lane"] == target_lane), None)
    if flank is not None:
        reinforcement = {"enemy": "shell_slime" if number % 4 == 0 and number >= 151 else counter,
                         "lane": target_lane, "at_tick": flank["at_tick"] + (18 if number % 3 == 0 else 30)}
        wave["spawns"].append(reinforcement)
        if mode != "standard" or number >= 201:
            wave["spawns"].append({"enemy": "armadillo", "lane": (target_lane + 1) % lanes,
                                   "at_tick": reinforcement["at_tick"] + 17})
    wave["spawns"].sort(key=lambda row: row["at_tick"])
    wave["resolved_threat"] = round(sum(THREAT.get(row["enemy"], 2) * (1.6 if row.get("elite") else 1)
                                         for row in wave["spawns"]), 2)
    level["threat_budget"] = [row.get("resolved_threat", len(row["spawns"])) for row in waves]
    level["content_revision"] += 1
    compile_formation(level, speeds)
    return [f"wave_{toughest + 1}", counter]


def vary_route(level, donor, speeds):
    old_recipe = level["recipe"]
    recipe = donor["recipe"]
    recipe["id"] = old_recipe["id"]
    recipe["name"] = old_recipe["name"]
    level["recipe"] = recipe
    level["map_template"] = donor["id"].lower()
    lanes = len(recipe["variants"][0]["paths"])
    for wave in level["waves"]:
        for spawn in wave["spawns"]:
            spawn["lane"] = (spawn["lane"] + wave["wave"] - 1) % lanes
    compile_formation(level, speeds)
    level["content_revision"] += 1
    return ["route", f"{lanes}_lanes"]


def apply_follow_up(level, proposal, speeds):
    wave_number, reinforcements = proposal
    wave = level["waves"][wave_number - 1]
    for lane, tick, actor in reinforcements:
        spawn = {"enemy": actor, "lane": lane, "at_tick": tick}
        if actor == "shell_thrower":
            spawn.update(throw_damage=12, throw_armor=8)
        wave["spawns"].append(spawn)
    wave["spawns"].sort(key=lambda row: row["at_tick"])
    wave["resolved_threat"] = round(sum(THREAT.get(row["enemy"], 2) * (1.6 if row.get("elite") else 1)
                                         for row in wave["spawns"]), 2)
    level["threat_budget"] = [row.get("resolved_threat", len(row["spawns"])) for row in level["waves"]]
    compile_formation(level, speeds)
    level["content_revision"] += 1
    return [f"follow_up_wave_{wave_number}", "/".join(dict.fromkeys(actor for _, _, actor in reinforcements))]


def main():
    parser = ArgumentParser(description=__doc__)
    parser.add_argument("--output", type=Path, default=DESTINATION)
    args = parser.parse_args()
    manifest = read(SOURCE / "manifest.json")
    world_path = "data/campaign_s7/world.json"
    world = read(SOURCE / world_path)
    world_entries = {entry["id"]: entry for region in world["regions"] for chapter in region["chapters"]
                     for entry in chapter["levels"]}
    speeds = enemy_speeds()
    changes = {}
    gameplay = Counter()
    route_counts = {}
    for number, entry in enumerate(manifest["levels"], 1):
        path = entry["path"]
        level = read(SOURCE / path)
        former_food = level["initial_food"]
        donor_number = ROUTE_BREAKS.get(number)
        if donor_number:
            donor = read(SOURCE / manifest["levels"][donor_number - 1]["path"])
            revisions = vary_route(level, donor, speeds)
        else:
            revisions = calibrate(level, number, speeds)
        if number in FOLLOW_UP_PRESSURE:
            revisions += apply_follow_up(level, FOLLOW_UP_PRESSURE[number], speeds)
        if number in OPENING_BUDGET_REVIEW:
            level["initial_food"] = OPENING_BUDGET_REVIEW[number]
            level["content_revision"] += 1
            revisions.append("opening_food_after_fixed_review")
        validate_geometry(level["recipe"], level["goal"])
        gameplay[signatures(level)[1]] += 1
        route_counts[level["id"]] = len(level["recipe"]["variants"][0]["paths"])
        if revisions:
            world_entries[level["id"]]["revision"] = level["content_revision"]
            changes[level["id"]] = {"food_before": former_food, "food_after": level["initial_food"],
                                    "adjustments": revisions, "spacing": spacing_summary(level, speeds)}
            write_json(args.output / path, level)
        else:
            (args.output / path).parent.mkdir(parents=True, exist_ok=True)
            if not (args.output / path).exists() or (SOURCE / path).read_bytes() != (args.output / path).read_bytes():
                shutil.copyfile(SOURCE / path, args.output / path)
    write_json(args.output / world_path, world)
    write_json(args.output / "manifest.json", {**manifest, "review_revision": "S7-3A"})
    longest_quad = []
    for routes, stages in groupby(route_counts, route_counts.get):
        sequence = list(stages)
        if routes == 4 and len(sequence) > len(longest_quad):
            longest_quad = sequence
    write_json(args.output.parent / "calibration.json", {"levels": changes, "route_counts": route_counts,
               "longest_four_lane_sequence": longest_quad,
               "duplicate_gameplay_count": sum(count - 1 for count in gameplay.values()),
               "world_sha256": sha256((args.output / world_path).read_bytes()).hexdigest(),
               "representatives": REPRESENTATIVES, "before_sample": BEFORE_SAMPLE,
               "adjustments": dict(Counter(change["adjustments"][1] for change in changes.values()))})


if __name__ == "__main__":
    main()
