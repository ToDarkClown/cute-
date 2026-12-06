"""Compose the 300-stage review catalog. Publication is a separate acceptance step."""
from argparse import ArgumentParser
from collections import Counter
from copy import deepcopy
import json
from pathlib import Path

from build_s7_3_representatives import DATA, REGIONS, reward
from campaign_s7 import GAME, read, signatures, validate_geometry
from s7_3_formations import compile_formation, enemy_speeds


# A chapter chooses different preferred threats and terrain rather than
# ramping path count or adding enemies to every later stage.
CHAPTERS = (
    ("早市双畦", "harvest", "support", "M01"),
    ("谷仓换班", "dual", "offset", "M02"),
    ("满车赶集", "escort", "rush", "M01"),
    ("坡地秤盘", "harvest", "armor", "M02"),
    ("荆篱外环", "survive", "concentrated", "M01"),
    ("萤灯守夜", "survive", "swarm", "M03"),
    ("水渠分工", "dual", "offset", "M02"),
    ("木桥换车", "escort", "rush", "M03"),
    ("湿地订单", "harvest", "support", "M02"),
    ("幽林边哨", "survive", "armor", "M03"),
    ("山口接力", "escort", "rush", "M02"),
    ("冬储小站", "harvest", "support", "M03"),
    ("雪坡两仓", "dual", "armor", "M03"),
    ("冻溪通道", "survive", "offset", "M02"),
    ("凛风关隘", "escort", "concentrated", "M03"),
    ("林缘货栈", "harvest", "support", "M01"),
    ("古道车队", "escort", "offset", "M03"),
    ("树根双守", "dual", "armor", "M01"),
    ("终章市集", "survive", "swarm", "M02"),
    ("森林仓门", "survive", "concentrated", "M01"),
)
MAP_SOURCES = {
    "single": ("g001", "g1001", "g1003", "g1004", "g1007", "s7m01", "s7m02", "s7m09", "s7m10"),
    "double": ("g003", "g007", "g012", "g019", "g023", "g028", "g033", "s7m04", "s7m05", "s7m08", "s7m11"),
    "triple": ("g042", "g044", "g048", "g062", "s7m03", "s7m12"),
    "quad": ("g081", "g086", "g092"),
    "dual": ("g020", "g030", "g040", "g060", "g1008", "s7m06", "s7m07"),
}
GOAL_LABELS = {"survive": "守仓", "escort": "转运", "harvest": "交货", "dual": "护筐"}
GOAL_HINTS = {
    "survive": "用前排拖住来敌，留下第二道输出防线。",
    "escort": "观察下一站，从站点两侧保护运菜车。",
    "harvest": "预留一块田交货，其他作物用来补粮。",
    "dual": "分开保护两筐，按受损一侧调配守卫。",
}
EU = {
    "patrol": ("slime", "armadillo", "slime"),
    "swarm": ("slime", "sprout_slime", "slime", "slime"),
    "rush": ("armadillo", "slime", "roller", "wind_hare"),
    "armor": ("shell_slime", "slime", "brass_beetle", "armadillo"),
    "support": ("shell_slime", "slime", "clover_medic", "wind_hare"),
    "offset": ("slime", "frost_moth", "armadillo", "burrow_mole"),
    "concentrated": ("wind_hare", "shell_slime", "roller", "slime"),
}
THREAT = {"slime": 1.0, "armadillo": 1.6, "roller": 1.6, "wind_hare": 1.7,
          "shell_slime": 2.6, "brass_beetle": 2.4, "clover_medic": 2.4,
          "frost_moth": 2.2, "burrow_mole": 2.0, "sprout_slime": 2.2}
TERRAIN_RULES = ("market_crates", "quick_convoy", "low_fog", "rain_channels")
RHYTHMS = (
    ("easy", "standard", "standard", "advanced", "standard", "easy", "standard", "advanced", "standard", "elite"),
    ("standard", "standard", "easy", "standard", "advanced", "standard", "advanced", "standard", "easy", "elite"),
    ("easy", "standard", "advanced", "standard", "standard", "advanced", "easy", "advanced", "standard", "elite"),
)


def source(name):
    return read(DATA / ("s7_2" if name.startswith("s7m") else "s7_1b") / f"{name}.json")


def map_for(index, goal, chapter, used_last):
    choices = MAP_SOURCES["dual"] if goal == "dual" else MAP_SOURCES[
        ("single", "double", "single", "triple", "double", "quad", "double")[index % 7]]
    if goal == "escort":
        choices = MAP_SOURCES["single"] if index % 3 == 0 else MAP_SOURCES["double"] + MAP_SOURCES["triple"]
    offset = (index // 2 + chapter * 3) % len(choices)
    name = choices[offset] if choices[offset] != used_last else choices[(offset + 1) % len(choices)]
    return name, source(name)["recipe"]


def formation(number, index, routes, profile, difficulty, escort):
    count = 4 + routes + index * 2
    if difficulty == "easy":
        count = max(4, count - 2)
    if difficulty in ("advanced", "elite"):
        count += 2 if index >= 1 else 0
    roster = EU[profile]
    waves = []
    for slot in range(count):
        actor = roster[(slot + number // 10) % len(roster)]
        if index == 0 and slot < routes + 1:
            actor = "slime" if slot % 2 == 0 else "armadillo"
        if profile == "concentrated":
            lane = (index + (slot // 3) + number) % routes
        else:
            lane = (slot + index + number) % routes
        tick = (slot // routes) * (28 if profile in ("rush", "swarm") else 39)
        if profile == "offset":
            tick += (slot % routes) * 9
        row = {"enemy": actor, "lane": lane, "at_tick": tick}
        if difficulty == "elite" and index >= 3 and slot == count - 2:
            row.update(enemy="shell_slime" if profile in ("armor", "support") else "roller", elite=True)
        if escort is not None and lane == escort["lane"] and slot % 3 == 1:
            row["cart_hunter"] = True
        waves.append(row)
    if escort is not None and index < len(escort["stops"]) - 1 and difficulty in ("advanced", "elite"):
        progress = escort["stops"][index]["progress"]
        waves.append({"enemy": "slime" if index == 0 else "armadillo", "lane": escort["lane"],
                      "at_tick": 80 + 6 * index, "cart_hunter": True,
                      "ambush_progress": min(.90, round(progress + .06, 2))})
    waves.sort(key=lambda row: row["at_tick"])
    return {"wave": index + 1, "name": {"patrol": "侦察前队", "swarm": "成群来客", "rush": "快速冲线",
            "armor": "重甲前卫", "support": "分队掩护", "offset": "错时分路",
            "concentrated": "换路压线"}[profile],
            "formation": "escort" if escort is not None else "elite" if difficulty == "elite" and index >= 3 else profile,
            "spawns": waves, "resolved_threat": round(sum(THREAT[row["enemy"]] * (1.6 if row.get("elite") else 1)
                                                        for row in waves), 2)}


def new_stage(number, used_last):
    chapter = (number - 1) // 10 + 1
    zone = (number - 1) // 50 + 1
    index = (number - 1) % 10
    section, main_goal, signature, theme = CHAPTERS[chapter - 11]
    difficulty = RHYTHMS[chapter % 3][index]
    # Three stage patterns vary the placement of a chapter's repeated
    # objective and its cross-mechanic breaks.
    major_slots = ((0, 3, 8), (1, 4, 7), (2, 5, 8))[chapter % 3]
    side_goal = ("dual", "harvest", "escort")[chapter % 3]
    goal = main_goal if index in major_slots else side_goal if index == (chapter + 4) % 10 else "survive"
    if difficulty == "elite":
        goal = "survive"
    name, recipe = map_for(number, goal, chapter, used_last)
    level_id = f"G{number:03d}"
    stage_title = f"{section} · {GOAL_LABELS[goal]}" if difficulty != "elite" else f"{section} · 精英前锋"
    map_id = level_id + "_map"
    recipe["id"] = map_id
    recipe["name"] = stage_title
    routes = len(recipe["variants"][0]["paths"])
    wave_count = 3 if difficulty == "easy" else 5 if goal in ("harvest", "dual") or difficulty == "elite" else 4
    mechanics = {"version": 1, "briefing": GOAL_HINTS[goal], "rules": []}
    rules = mechanics["rules"]
    if zone >= 4 and index in (2, 6, 7):
        rule = TERRAIN_RULES[(chapter + index) % len(TERRAIN_RULES)]
        if rule != "rain_channels" or recipe["wetland_cells"]:
            rules.append(rule)
    if goal == "escort":
        mechanics["escort"] = {"lane": (chapter + index) % routes, "hp": 16 if difficulty == "advanced" else 14,
                               "speed": 58 if routes == 1 else 66,
                               "stops": [{"progress": round((i + 1) / wave_count, 3),
                                          "wait_ticks": 30 + 8 * (i % 2),
                                          "name": "装载站" if i == 0 else "终点卸货" if i == wave_count - 1 else f"中转站 {i}"}
                                         for i in range(wave_count)]}
    elif goal == "harvest":
        mechanics["orders"] = {"leafy": 2, "daikon": 1} if number % 2 else {"daikon": 1, "edamame": 1}
    sequence = ["patrol", signature, "offset" if signature != "offset" else "support", signature, "concentrated"]
    waves = [formation(number, wave, routes, sequence[wave], difficulty, mechanics.get("escort"))
             for wave in range(wave_count)]
    if goal == "dual":
        pressure = []
        for wave in waves:
            count = Counter(spawn["lane"] % 2 for spawn in wave["spawns"])
            pressure.append("两侧来敌相近" if count[0] == count[1] else "上方粮筐压力较高" if count[0] > count[1] else "下方粮筐压力较高")
        mechanics["dual"] = {"names": ["上方粮筐", "下方粮筐"], "pressure": pressure}
    terrains = ["fertile", "highground"]
    if recipe["wetland_cells"] and (zone >= 4 or "rain_channels" in rules):
        terrains.append("wetland")
    return {"id": level_id, "name": f"{number:03d} · {stage_title}", "map": theme,
            "stage": "S5", "campaign_rules": 2, "content_revision": 1, "balance_revision": "S5-2",
            "schedule_revision": "authored_v2", "stat_revision": "campaign_s7_1b",
            "farm_revision": "campaign_s7_1b", "goal": goal, "region_id": f"region-{zone:02d}",
            "chapter": chapter, "chapter_id": f"chapter-{chapter:02d}", "chapter_name": section,
            "map_template": name, "difficulty": difficulty, "strategy_hint": GOAL_HINTS[goal],
            "initial_food": 16 if difficulty == "easy" else 9 + (index % 3),
            "team_cap": min(len(recipe["pad_cells"]), 8 + (index % 2)), "granary_hp": 10,
            "hp_multiplier": (1.04, 1.12, 1.19, 1.24)[zone - 3] + (0.05 if difficulty == "elite" else 0),
            "unlock_after": f"G{number - 1:03d}", "legacy_milestone": "", "first_clear_unlocks": [],
            "enabled_terrain": terrains, "route_pool": [map_id], "recipe": recipe, "waves": waves,
            "mechanics": mechanics, "economy": reward(number, difficulty), "note": GOAL_HINTS[goal],
            "allow_gate_switch": False, "elite_offer": difficulty == "elite", "seedling_objective": True}


def assemble(candidates):
    original = read(DATA / "world.json")
    world = deepcopy(original)
    world["regions"] = []
    schedule = []
    speeds = enemy_speeds()
    prior_template = ""
    for rindex, title in enumerate(REGIONS):
        region = {"id": f"region-{rindex+1:02d}", "name": title, "version": 3 if rindex < 2 else 1, "chapters": []}
        world["regions"].append(region)
        for cindex in range(5):
            chapter_number = rindex * 5 + cindex + 1
            legacy = original["regions"][rindex]["chapters"][cindex] if rindex < 2 else None
            section = legacy["name"] if legacy else CHAPTERS[chapter_number-11][0]
            chapter = {"id": f"chapter-{chapter_number:02d}", "number": chapter_number, "name": section, "levels": []}
            region["chapters"].append(chapter)
            for index in range(10):
                number = (chapter_number - 1) * 10 + index + 1
                code = f"G{number:03d}"
                archived = legacy["levels"][index] if legacy else None
                candidate = candidates / (code.lower() + ".json")
                if candidate.is_file():
                    level = read(candidate)
                elif archived:
                    level = read(GAME / archived["path"].removeprefix("res://"))
                    level["content_revision"] = archived["revision"] + 1
                    level["map_template"] = code.lower()
                    level["difficulty"] = RHYTHMS[chapter_number % 3][index]
                    level["strategy_hint"] = level.get("note", GOAL_HINTS[level["goal"]])
                    compile_formation(level, speeds)
                else:
                    level = new_stage(number, prior_template)
                    compile_formation(level, speeds)
                prior_template = level["map_template"]
                level.update(region_id=region["id"], chapter_id=chapter["id"], chapter_name=section)
                level["threat_budget"] = [wave.get("resolved_threat", len(wave["spawns"])) for wave in level["waves"]]
                validate_geometry(level["recipe"], level["goal"])
                entry = {"id": code, "revision": level["content_revision"],
                         "path": f"res://data/campaign_s7/s7_3/{region['id']}/{code.lower()}.json",
                         "unlock_after": level["unlock_after"], "difficulty": level["difficulty"], "test_status": "待验"}
                if archived:
                    entry["history"] = [*archived.get("history", []),
                                        {"revision": archived["revision"], "path": archived["path"]}]
                chapter["levels"].append(entry)
                schedule.append((entry, level))
    return world, schedule


def write_json(path, value):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(value, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")


def main():
    parser = ArgumentParser(description=__doc__)
    parser.add_argument("candidates", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    if args.output.resolve().is_relative_to(GAME):
        parser.error("Review output must be outside the game project.")
    world, schedule = assemble(args.candidates)
    gameplay = Counter()
    for entry, level in schedule:
        gameplay[signatures(level)[1]] += 1
        write_json(args.output / entry["path"].removeprefix("res://"), level)
    if any(count > 1 for count in gameplay.values()):
        raise RuntimeError("Identical gameplay rows remain in the review catalog.")
    write_json(args.output / "data/campaign_s7/world.json", world)
    official = read(GAME / "data/economy_v3.json")["campaign"]
    write_json(args.output / "manifest.json", {"version": 1, "status": "candidate",
               "levels": [{"id": entry["id"], "path": entry["path"].removeprefix("res://"),
                           "candidate_prior_income_after_g100": 0} for entry, _ in schedule],
               "progression_payouts": [quote["first"] + quote["chapter_end"]
                                       for _, level in schedule
                                       for quote in [official.get(level["id"], level.get("economy", {}))]]})
    write_json(args.output / "summary.json",
               {"status": "review", "levels": len(schedule), "regions": len(world["regions"]),
                "chapters": sum(len(region["chapters"]) for region in world["regions"]),
                "templates": dict(Counter(level["map_template"] for _, level in schedule)),
                "goals": dict(Counter("boss" if level.get("mechanics", {}).get("boss") else level["goal"] for _, level in schedule)),
                "difficulty": dict(Counter(level["difficulty"] for _, level in schedule)),
                "duplicate_gameplay": 0})


if __name__ == "__main__":
    main()
