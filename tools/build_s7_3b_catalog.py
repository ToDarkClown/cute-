"""Overlay the focused S7-3B changes on the reviewed S7-3A catalog."""
from hashlib import sha256
import shutil

from calibrate_s7_3a_campaign import DESTINATION, apply_follow_up, enemy_speeds, read, write_json
from run_s7_3b_campaign import CANDIDATE, EVIDENCE

WORLD = "data/campaign_s7/world.json"
BOSS_LEVELS = (100, 150, 200, 250, 300)
PRESSURE = {
    158: (4, [(1, 110, "shell_thrower"), (1, 148, "roller")]),
    211: (4, [(0, 144, "brass_beetle"), (1, 154, "burrow_mole")]),
}
OPENING_FOOD = {158: 4, 211: 5}


def copy_file(source, target):
    target.parent.mkdir(parents=True, exist_ok=True)
    if not target.is_file() or source.read_bytes() != target.read_bytes():
        shutil.copyfile(source, target)


def build():
    manifest = read(DESTINATION / "manifest.json")
    world = read(DESTINATION / WORLD)
    entries = {row["id"]: row for region in world["regions"] for chapter in region["chapters"]
               for row in chapter["levels"]}
    speeds = enemy_speeds()
    changes = {}
    for number, row in enumerate(manifest["levels"], 1):
        path = row["path"]
        source = DESTINATION / path
        target = CANDIDATE / path
        if number not in BOSS_LEVELS and number not in PRESSURE:
            copy_file(source, target)
            continue
        level = read(source)
        previous = level["content_revision"]
        if number in BOSS_LEVELS:
            level["mechanics"]["boss"]["tactics_revision"] = 1
            level["content_revision"] += 1
            details = ["首领战术配置 v1"]
        else:
            details = apply_follow_up(level, PRESSURE[number], speeds)
            details.append(f"开局粮 {level['initial_food']} → {OPENING_FOOD[number]}")
            level["initial_food"] = OPENING_FOOD[number]
        old_path = path.replace("/s7_3/", "/s7_3_history/").removesuffix(".json") + f"-r{previous}.json"
        copy_file(source, CANDIDATE / old_path)
        entry = entries[row["id"]]
        entry.setdefault("history", []).append({"revision": previous, "path": "res://" + old_path})
        entry["revision"] = level["content_revision"]
        write_json(target, level)
        changes[row["id"]] = {"previous_revision": previous, "revision": level["content_revision"],
                              "before_sha256": sha256(source.read_bytes()).hexdigest(),
                              "after_sha256": sha256(target.read_bytes()).hexdigest(), "changes": details}
    write_json(CANDIDATE / WORLD, world)
    write_json(CANDIDATE / "manifest.json", {**manifest, "review_revision": "S7-3B"})
    write_json(EVIDENCE / "calibration.json", changes)


if __name__ == "__main__":
    build()
