"""Author fixed S7 campaign candidates and prepare reviewed content-pack handoffs."""

import argparse
from collections import defaultdict
from copy import deepcopy
import hashlib
import json
from pathlib import Path
import re
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
GAME = ROOT / "game"
WORLD = GAME / "data/campaign_s7/world.json"
TEMPLATES = ROOT / "tools/campaign_s7_templates.json"
GENERATOR_VERSION = 1


def read(path):
    return json.loads(path.read_text(encoding="utf-8"))


def write_new(path, value):
    with path.open("x", encoding="utf-8") as stream:
        json.dump(value, stream, ensure_ascii=False, indent=2)
        stream.write("\n")


def digest(value):
    encoded = json.dumps(value, ensure_ascii=False, sort_keys=True, separators=(",", ":"))
    return hashlib.sha256(encoded.encode("utf-8")).hexdigest()


def require(condition, message):
    if not condition:
        raise ValueError(message)


def integer(value, low, high=None):
    return type(value) is int and low <= value and (high is None or value <= high)


def campaign_id(level_id):
    if not isinstance(level_id, str) or re.fullmatch(r"G[0-9]{3,}", level_id) is None:
        return False
    number = int(level_id[1:])
    return number > 0 and level_id == f"G{number:03d}"


def content_path(resource, game=GAME):
    require(isinstance(resource, str) and resource.startswith("res://data/") and "\\" not in resource,
            f"关卡路径必须在 res://data 下：{resource}")
    destination = (game / resource.removeprefix("res://")).resolve()
    require(destination.is_relative_to((game / "data").resolve()) and destination.suffix == ".json",
            f"关卡路径必须指向 data 内的 JSON：{resource}")
    return destination


def catalog_entries(world, game=GAME):
    """Read lightweight catalog rows in campaign order, without opening level data."""
    manifest = read(world)
    require(manifest["version"] == 1, "未知主线目录版本")
    ids, chapter_ids, chapter_numbers, regions, paths = set(), set(), set(), set(), set()
    for region in manifest["regions"]:
        require(region["id"] not in regions and integer(region["version"], 1),
                f"区域编号或版本无效：{region['id']}")
        regions.add(region["id"])
        for chapter in region["chapters"]:
            number = chapter["number"]
            require(chapter["id"] not in chapter_ids and number not in chapter_numbers and integer(number, 1),
                    f"章节编号不唯一或无效：{chapter['id']}")
            chapter_ids.add(chapter["id"])
            chapter_numbers.add(number)
            for row in chapter["levels"]:
                level_id = row["id"]
                require(campaign_id(level_id) and level_id not in ids and integer(row["revision"], 1),
                        f"关卡编号或版本无效：{level_id}")
                require(row.get("unlock_after") is None or row["unlock_after"] in ids,
                        f"前置关卡必须在本关前面登记：{level_id}")
                path = content_path(row["path"], game)
                require(path not in paths, f"多个关卡引用同一文件：{row['path']}")
                revisions = set()
                for archived in row.get("history", []):
                    revision = archived["revision"]
                    require(integer(revision, 1, row["revision"] - 1) and revision not in revisions,
                            f"历史修订版本无效：{level_id}")
                    content_path(archived["path"], game)
                    revisions.add(revision)
                ids.add(level_id)
                paths.add(path)
                yield region, chapter, row, path


def expanded(path):
    for (x, y), (next_x, next_y) in zip(path, path[1:]):
        dx, dy = (next_x > x) - (next_x < x), (next_y > y) - (next_y < y)
        require(bool(dx) != bool(dy), "道路段须正交且不可长度为零")
        for step in range(abs(next_x - x) + abs(next_y - y)):
            yield x + step * dx, y + step * dy
    yield tuple(path[-1])


def signatures(level):
    recipe = level["recipe"]
    paths = recipe["variants"][0]["paths"]
    geometry = [tuple(expanded(path)) for path in paths]
    map_signature = digest(sorted(geometry))
    # Replace lane indices with physical paths so swapping lane numbers does not evade comparison.
    waves = [
        sorted((spawn["at_tick"], geometry[spawn["lane"]], spawn["enemy"], spawn.get("elite", False),
                spawn.get("throw_damage", 0), spawn.get("throw_armor", 0), spawn.get("boss", False),
                spawn.get("cart_hunter", False), spawn.get("ambush_progress", -1))
               for spawn in wave["spawns"])
        for wave in level["waves"]
    ]
    play_signature = digest({
        "map": map_signature,
        "goal": level["goal"],
        "pads": sorted(recipe["pad_cells"]),
        "terrain": [sorted(level.get("enabled_terrain", [])), recipe.get("highground_pad"),
                    sorted(recipe.get("wetland_cells", [])), recipe.get("fertile_plot")],
        "facility": sorted(recipe.get("facility_cells", [])),
        "difficulty_values": [level.get(key) for key in ("hp_multiplier", "initial_food", "team_cap")],
        "rules": level.get("special_rules", []),
        "boss": level.get("boss"),
        "mechanics": {key: value for key, value in level.get("mechanics", {}).items() if key != "briefing"},
        "waves": waves,
    })
    return map_signature, play_signature


def validate_geometry(recipe, goal):
    paths = recipe["variants"][0]["paths"]
    require((2 if goal == "dual" else 1) <= len(paths) <= 4, "路线数量与目标不兼容")
    cells = [list(expanded(path)) for path in paths]
    # The G038 pilot has one inlet and a physical gate, not simultaneous entrances.
    shared_sluice = (recipe.get("id") == "G038_map" and goal == "survive" and len(paths) == 2
                     and all(len(p) >= 3 for p in paths) and paths[0][:2] == paths[1][:2]
                     and paths[0][1] == recipe.get("sluice_fork") and paths[0][2] != paths[1][2])
    auto_sluice = False
    if goal == "survive" and len(paths) == 4 and recipe.get("sluice_fork") is not None:
        manifest = read(GAME / "data/campaign_s7/auto_sluice_rollout.json")
        declared_ids = set(manifest["official_revisions"]) | set(manifest["historical_revisions"])
        require(recipe.get("id") in {f"{name}_map" for name in declared_ids}, "自动分流未列入已批准范围")
        pivot = recipe.get("sluice_fork")
        if all(pivot in p and 0 < p.index(pivot) < len(p)-1 for p in paths):
            a, b, c, d = (p.index(pivot) for p in paths)
            auto_sluice = (paths[0][0] != paths[1][0] and paths[0][:a+1] == paths[2][:c+1]
                           and paths[1][:b+1] == paths[3][:d+1] and paths[0][a:] == paths[1][b:]
                           and paths[2][c:] == paths[3][d:] and paths[0][a+1] != paths[2][c+1])
    require(shared_sluice or auto_sluice or len({path[0] for path in cells}) == len(cells), "各路线须使用独立入口")
    roads = set()
    for lane, path in enumerate(cells):
        require(path[0][0] == 0 and path[-1][0] == 14, "入口和基地必须分别在左右边界")
        require(len(set(path)) == len(path), "单条路线不可自交")
        exit_point = (14, 2 if lane % 2 == 0 else 5) if goal == "dual" else cells[0][-1]
        require(path[-1] == exit_point, "路线末点与目标不兼容")
        roads.update(path)
    pads = {tuple(point) for point in recipe["pad_cells"]}
    require(len(pads) == len(recipe["pad_cells"]) and pads.isdisjoint(roads), "守位不可重复或压路")
    wetland = {tuple(point) for point in recipe["wetland_cells"]}
    require(all(0 <= x <= 14 and 0 <= y <= 7 for x, y in roads | pads | wetland), "超出 15×8 网格")
    for path in cells:
        require(any(abs(x - u) + abs(y - v) == 1 for x, y in pads for u, v in path), "道路缺少近战守位")
    slots = [tuple(point) for point in recipe["facility_cells"]]
    require(len(slots) == len(cells), "每路须有一个设施槽")
    for i, (slot, path) in enumerate(zip(slots, cells)):
        require(slot in path[1:-1] and slot not in wetland, "设施槽须在本路内部且避开湿地")
        require(all((slot[0] - x) ** 2 + (slot[1] - y) ** 2 >= 9 for x, y in slots[:i]),
                "设施槽之间须相隔至少三格")


def compile_wave(spec, registry, lane_count, actors, seed, wave_number):
    spawns = []
    counters = []
    for index, group in enumerate(spec["groups"]):
        lane, start = group["lane"], group["start_tick"]
        require(integer(lane, 0, lane_count - 1) and integer(start, 0, 3600), "编队入口或开始时间无效")
        candidates = group["formation"]
        if isinstance(candidates, str):
            candidates = [candidates]
        require(candidates and all(item in registry["formations"] for item in candidates), "未知编队")
        selected = int(digest([seed, wave_number, index]), 16) % len(candidates)
        cadence = registry["cadences"][group["cadence"]]
        for candidate in candidates:
            formation = registry["formations"][candidate]
            require(len(formation["enemies"]) == len(cadence), "编队与节奏长度不一致")
            require(not formation.get("counters") or set(formation["counters"]) & actors,
                    f"缺少编队 {candidate} 对应的可招募守卫")
        formation = registry["formations"][candidates[selected]]
        if formation.get("counters"):
            counters.append(formation["counters"])
        for enemy, offset in zip(formation["enemies"], cadence):
            entry = {"enemy": enemy, "lane": lane, "at_tick": start + offset}
            entry.update(formation.get("spawn_stats", {}).get(enemy, {}))
            spawns.append(entry)
    spawns.sort(key=lambda spawn: (spawn["at_tick"], spawn["lane"]))
    require(spawns and spawns[0]["at_tick"] == 0 and spawns[-1]["at_tick"] <= 3600,
            "每波须从第 0 帧开始，且不超过 3600 帧")
    require(len(spawns) + 2 * sum(s["enemy"] == "sprout_slime" for s in spawns) <= 56,
            "波次可能产生超过 56 个实体")
    threat = round(sum(registry["enemy_cost"][spawn["enemy"]] for spawn in spawns), 2)
    require(threat <= spec["budget"], f"第 {wave_number} 波威胁 {threat} 超过预算 {spec['budget']}")
    return {"wave": wave_number, "name": spec["name"], "target_threat_budget": spec["budget"],
            "resolved_threat": threat, "spawns": spawns, "counter_groups": counters}


def compile_level(spec, registry, themes, seed):
    level_id = spec["id"]
    require(campaign_id(level_id) and integer(spec["content_revision"], 1), "关卡编号或修订版本无效")
    require(spec["unlock_after"] is None or (campaign_id(spec["unlock_after"]) and spec["unlock_after"] != level_id),
            "前置关卡无效")
    require(integer(spec["chapter"], 1), "章节编号无效")
    require(all(isinstance(spec[key], str) and 0 < len(spec[key].strip()) <= 48
                for key in ("name", "chapter_name")), "关卡名或章节名无效")
    require(spec["map"] in themes, "场景未登记")
    require(integer(spec["initial_food"], 4, 40) and integer(spec["team_cap"], 4, 12), "初粮或上场人数无效")
    require(0.6 <= spec.get("hp_multiplier", 1.0) <= 3, "生命倍率无效")
    require(set(spec.get("enabled_terrain", [])) <= {"highground", "wetland", "fertile"}, "地形未登记")
    require(set(spec.get("special_rules", [])) <= set(registry["special_rules"]), "特殊规则尚未登记")
    require(spec.get("boss") is None or spec["boss"] in registry["bosses"], "首领机制尚未登记")
    goal, map_template = spec["goal"], spec["map_template"]
    template = registry["maps"][map_template]
    require(goal in registry["goals"] and goal in template["goals"], "目标与地图模板不兼容")
    profile = spec["difficulty"]["profile"]
    lane_count = len(template["paths"])
    require(lane_count <= registry["difficulty_profiles"][profile]["lane_limit"], "路数超过难度档案限制")
    recipe = {
        "id": level_id + "_map", "name": spec["name"], "campaign": True,
        "variants": [{"id": "A", "paths": deepcopy(template["paths"])}],
        "pad_cells": deepcopy(registry["pad_layouts"][template["pad_layout"]]),
        "facility_cells": deepcopy(template["facility_cells"]),
        "wetland_cells": deepcopy(template["wetland_cells"]),
        "highground_pad": template.get("highground_pad", 0),
        "fertile_plot": template.get("fertile_plot", 0),
    }
    require(spec["team_cap"] <= len(recipe["pad_cells"]), "上场人数超过守位数量")
    validate_geometry(recipe, goal)
    require(3 <= len(spec["waves"]) <= 8, "每关需有 3 至 8 波")
    waves = [compile_wave(wave, registry, lane_count, set(spec["available_recruits"]), seed, index)
             for index, wave in enumerate(spec["waves"], 1)]
    require(max(wave["target_threat_budget"] for wave in waves) <= spec["difficulty"]["budget"],
            "波次预算超过难度档案总预算")
    economy = spec.get("economy", {})
    require(isinstance(economy, dict) and set(economy) <= {"first", "replay", "chapter_end", "schedule_ticks"}
            and all(integer(value, 0) for value in economy.values()), "经济字段须是非负整数")
    return {
        **{key: spec[key] for key in ("id", "name", "chapter", "chapter_name", "map", "goal",
                                     "initial_food", "team_cap", "unlock_after", "content_revision")},
        "stage": "S5", "granary_hp": 10, "hp_multiplier": spec.get("hp_multiplier", 1.0),
        "campaign_rules": 2, "balance_revision": "S5-2", "schedule_revision": "authored_v2",
        "map_template": map_template, "recipe": recipe, "route_pool": [recipe["id"]],
        "legacy_milestone": f"L{int(level_id[1:]):02d}" if int(level_id[1:]) <= 9 else "",
        "waves": waves, "difficulty": spec["difficulty"],
        "enabled_terrain": spec.get("enabled_terrain", []), "teach": spec.get("teach", []),
        "first_clear_unlocks": spec.get("first_clear_unlocks", []), "allow_gate_switch": False,
        "special_rules": spec.get("special_rules", []), "boss": spec.get("boss"),
        "note": spec.get("note", ""),
        **({"economy": economy} if economy else {}),
        "generation": {"version": GENERATOR_VERSION, "templates_version": registry["version"],
                       "templates_sha256": digest(registry), "seed": seed, "plan_sha256": digest(spec)},
    }


def audit_catalog(world):
    entries = list(catalog_entries(world))
    formal_ids = {row["id"] for _, _, row, _ in entries}
    sample_revisions = read(world).get("sample_revisions", {})
    for level_id, row in sample_revisions.items():
        require(campaign_id(level_id) and level_id not in formal_ids and integer(row.get("revision"), 1),
                f"样板编号或修订无效：{level_id}")
        current = read(content_path(row["path"]))
        require(current.get("id") == level_id and current.get("content_revision") == row["revision"]
                and integer(current.get("sample_after"), 0, len(formal_ids)), f"样板修订与目录不一致：{level_id}")
        previous_revisions = set()
        for old in row.get("history", []):
            previous = read(content_path(old["path"]))
            require(integer(old["revision"], 1, row["revision"] - 1) and old["revision"] not in previous_revisions
                    and previous.get("id") == level_id and previous.get("content_revision", 1) == old["revision"],
                    f"样板历史修订无效：{level_id}")
            previous_revisions.add(old["revision"])
    maps, mechanics = defaultdict(list), defaultdict(list)
    for _, chapter, row, path in entries:
        level = read(path)
        level_id = row["id"]
        require(level["id"] == level_id and level["chapter"] == chapter["number"]
                and level["chapter_name"] == chapter["name"]
                and level.get("content_revision", row["revision"]) == row["revision"]
                and level.get("unlock_after") == row.get("unlock_after"),
                f"目录和关卡元数据不一致：{level_id}")
        for archived in row.get("history", []):
            old_level = read(content_path(archived["path"]))
            require(old_level["id"] == level_id
                    and old_level.get("content_revision", archived["revision"]) == archived["revision"],
                    f"历史关卡与目录修订不一致：{level_id}")
        map_signature, play_signature = signatures(level)
        maps[map_signature].append(level_id)
        mechanics[play_signature].append(level_id)
    return {"regions": len({region["id"] for region, *_ in entries}),
            "chapters": len({chapter["id"] for _, chapter, *_ in entries}), "levels": len(entries),
            "sample_revisions": len(sample_revisions),
            "repeated_geometry": [ids for ids in maps.values() if len(ids) > 1],
            "repeated_play": [ids for ids in mechanics.values() if len(ids) > 1]}


def review_directory(path):
    path = path.resolve()
    require(not path.is_relative_to(GAME.resolve()), "候选与审核输出须使用 game 之外的新目录")
    return path


def run_engine(godot, level_path):
    from check_assets import engine_errors
    import os

    with tempfile.TemporaryDirectory(prefix="garden_guard_s7_candidate_") as temporary:
        folder = Path(temporary)
        env = os.environ.copy()
        for key in ("APPDATA", "LOCALAPPDATA", "TEMP", "TMP"):
            isolated = folder / key.lower()
            isolated.mkdir()
            env[key] = str(isolated)
        report = folder / "runtime.json"
        command = [str(godot.resolve()), "--headless", "--accessibility", "disabled", "--path", str(GAME),
                   "--script", str(ROOT / "tools/campaign_s7_runtime.gd"), "--",
                   str(report), str(level_path), "--test-user"]
        result = subprocess.run(command, capture_output=True, encoding="utf-8", errors="replace", env=env, timeout=30)
        fatal, _ = engine_errors(result.stdout + result.stderr)
        evidence = read(report) if report.exists() else {}
        require(not fatal and result.returncode == 0 and evidence.get("ok"),
                f"Godot 运行时关卡检查失败：{evidence.get('error', result.stdout + result.stderr)}")
        return evidence


def seal(candidate, output, world, reviewer, godot, simulation=None):
    candidate = candidate.resolve()
    output = review_directory(output)
    require(not output.exists(), f"审核目录已存在：{output}")
    payload = candidate.read_bytes()
    level = json.loads(payload)
    require(reviewer.strip(), "审核记录需要审阅者")
    require(level.get("campaign_rules") == 2, "候选必须使用固定波次规则")
    require(not level.get("tuning_revision"), "固定波次规则不能混用旧版调参")
    validate_geometry(level["recipe"], level["goal"])
    geometry, play = signatures(level)
    similar_maps = []
    matching = None
    known_ids = set()
    for _, chapter, row, path in catalog_entries(world):
        known_ids.add(row["id"])
        if chapter["number"] == level["chapter"]:
            require(chapter["name"] == level["chapter_name"], "章节名与目录不一致")
        if row["id"] == level["id"]:
            matching = row
            require(chapter["number"] == level["chapter"], "已有 ID 不能通过内容修订更换章节")
        other = read(path)
        other_geometry, other_play = signatures(other)
        require(other_play != play or row["id"] == level["id"], f"玩法内容与 {row['id']} 重复")
        if other_geometry == geometry and row["id"] != level["id"]:
            similar_maps.append(row["id"])
    expected_revision = matching["revision"] + 1 if matching else 1
    require(level["content_revision"] == expected_revision, f"内容修订应为 {expected_revision}")
    require(level["unlock_after"] is None or level["unlock_after"] in known_ids, "前置关卡还未登记")
    if matching:
        require(level["unlock_after"] == matching.get("unlock_after"), "已有 ID 的前置不能通过内容修订改变")
    runtime = run_engine(godot, candidate)
    require(runtime.get("sha256") == hashlib.sha256(payload).hexdigest(), "候选文件在审核时发生修改")
    receipt = {"reviewer": reviewer, "runtime": runtime, "similar_maps": similar_maps}
    if simulation:
        evidence = read(simulation)
        require(evidence.get("level_sha256") == runtime["sha256"], "模拟报告与候选文件哈希不符")
        require(isinstance(evidence.get("results"), list) and evidence["results"], "模拟报告无记录")
        receipt["simulation"] = evidence
    row = {"id": level["id"], "revision": level["content_revision"], "unlock_after": level["unlock_after"],
           "path": f"res://data/campaign_s7/packs/{level['id'].lower()}/r{level['content_revision']}.json"}
    output.mkdir(parents=True, exist_ok=False)
    with (output / f"r{level['content_revision']}.json").open("xb") as stream:
        stream.write(payload)
    write_new(output / "catalog_row.json", row)
    write_new(output / "review.json", receipt)
    print(f"审核产物已写入 {output}，可按 catalog_row.json 将新修订登记进正式区域内容包。")


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--world", type=Path, default=WORLD)
    actions = parser.add_subparsers(dest="action", required=True)
    actions.add_parser("audit", help="核对正式目录、修订、前置、地图与玩法重复")
    generate = actions.add_parser("generate", help="用模板和固定种子生成候选关卡")
    generate.add_argument("plan", type=Path)
    generate.add_argument("output", type=Path)
    generate.add_argument("--seed", required=True, type=int)
    generate.add_argument("--templates", type=Path, default=TEMPLATES)
    review = actions.add_parser("seal", help="用运行时校验候选并输出待登记版本")
    review.add_argument("candidate", type=Path)
    review.add_argument("output", type=Path)
    review.add_argument("--reviewer", required=True)
    review.add_argument("--godot", required=True, type=Path)
    review.add_argument("--simulation", type=Path)
    options = parser.parse_args(argv)
    try:
        if options.action == "audit":
            print(json.dumps(audit_catalog(options.world), ensure_ascii=False, indent=2))
        elif options.action == "generate":
            registry = read(options.templates)
            themes = read(GAME / "data/s5_scene_themes.json")["themes"]
            level = compile_level(read(options.plan), registry, themes, options.seed)
            output = review_directory(options.output)
            output.mkdir(parents=True, exist_ok=False)
            write_new(output / f"{level['id'].lower()}.json", level)
        else:
            seal(options.candidate, options.output, options.world, options.reviewer, options.godot,
                 options.simulation)
    except (OSError, ValueError, KeyError, TypeError, subprocess.TimeoutExpired) as error:
        parser.exit(1, f"主线内容处理失败：{error}\n")


if __name__ == "__main__":
    main()
