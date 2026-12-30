"""Catalog and isolated launcher shared by the workbench and S7 preview CLI."""
import argparse
import csv
from contextlib import contextmanager, nullcontext
import json
import os
from pathlib import Path
import re
import subprocess
import time

from campaign_s7 import catalog_entries, content_path
from run_s5_runtime import GODOT, ROOT

GAME = ROOT / "game"
DATA = GAME / "data/campaign_s7"
S7_3_CANDIDATES = ROOT / "design/garden-guard/s7-3-campaign/representatives-v2"
S7_3_REVIEW = S7_3_CANDIDATES.parent / "review-catalog"
S7_3_REVIEW_EVIDENCE = S7_3_CANDIDATES.parent.parent / "S7-3-正式300关平衡验收数据.json"
S7_3A_REVIEW = S7_3_CANDIDATES.parent.parent / "s7-3a-campaign/review-catalog"
S7_3A_EVIDENCE = S7_3_CANDIDATES.parent.parent / "S7-3A-逐关难度与经营对照数据.json"
S7_3B_REVIEW = S7_3A_REVIEW.parent.parent / "s7-3b-campaign/review-catalog"
S7_3B_EVIDENCE = S7_3A_REVIEW.parent.parent / "S7-3B-首领阵容与难度对照数据.json"
RUNS = ROOT / "tmp/workbench/runs"
GROWTH_PROFILES = ("A", "B", "C", "C-guard", "C-field", "C-tools", "D", "E", "F", "G")
TARGETS = ("battle", "main", "talents", "partners", "garden", "editor")
TYPES = {"survive": "仓库防守", "harvest": "收获", "escort": "旧版护送", "dual": "双筐守护"}
CROPS = {"leafy": "叶菜", "daikon": "白萝卜", "edamame": "毛豆"}
RULES = {"low_fog": "低雾", "rain_channels": "暴雨水渠", "market_crates": "集市补给",
         "quick_convoy": "急行车队"}
DEFAULTS = {"growth": "C", "recruits": "natural", "target": "battle", "block_rules": "S7-3C"}
MAX_COINS = 1_000_000_000


def read_json(path):
    return json.loads(path.read_text(encoding="utf-8"))


def campaign_catalog(*, include_candidates=False):
    """Use catalog order for progress, including each formal prerequisite chain."""
    world_path = DATA / "world.json"
    world = read_json(world_path)
    result = {}
    chains = {None: []}

    def add(path, origin, level, default_after, *, region=None, chapter=None, entry=None, key=None):
        level_id = level["id"]
        mechanics = level.get("mechanics", {})
        kind = TYPES.get(level["goal"], level["goal"])
        goal = kind
        if mechanics.get("escort"):
            kind = "分段护送"
            goal = f"护送运菜车经过 {len(mechanics['escort']['stops'])} 个站点"
        elif mechanics.get("orders"):
            kind = "收获订单"
            goal = "交货 " + "、".join(f"{CROPS.get(crop, crop)} {count} 株"
                                       for crop, count in mechanics["orders"].items())
        elif mechanics.get("boss"):
            kind = "区域 BOSS"
            goal = "击败区域首领并守住仓库"
        elif level["goal"] == "dual":
            goal = "保护两条路线终点的粮筐"
        rule_labels = [RULES.get(rule, rule) for rule in mechanics.get("rules", [])]
        tags = [kind]
        if any(spawn.get("elite", False) for wave in level["waves"] for spawn in wave["spawns"]):
            tags.append("精英")
        if rule_labels:
            tags.append("特殊规则")
            goal += " · " + "、".join(rule_labels)
        key = key or level_id
        if key not in result:
            entry = entry or {}
            difficulty = entry.get("difficulty", level.get("difficulty"))
            if isinstance(difficulty, dict):
                difficulty = difficulty.get("profile")
            difficulty_label = difficulty if isinstance(difficulty, str) and difficulty else "未标记"
            result[key] = {"id": level_id, "name": level["name"], "kind": kind,
                                "goal": goal, "tags": tags, "origin": origin, "after": default_after,
                                "path": path, "level": level,
                                "region": region["name"] if region else "",
                                "chapter": f"第{chapter['number']}章" if chapter else "",
                                "difficulty": difficulty_label,
                                "rules": rule_labels, "test_status": entry.get("test_status", "未标记")}

    for region, chapter, entry, path in catalog_entries(world_path, GAME):
        prior = chains[entry.get("unlock_after")]
        chains[entry["id"]] = [*prior, entry["id"]]
        add(path, "正式主线", read_json(path), len(prior), region=region, chapter=chapter, entry=entry)
    revisions = world.get("sample_revisions", {})
    for path in sorted((DATA / "samples").glob("*.json")):
        if not re.fullmatch(r"g\d{3,}", path.stem, re.IGNORECASE):
            continue
        revision = revisions.get(path.stem.upper())
        actual = content_path(revision["path"], GAME) if revision else path
        level = read_json(actual)
        add(actual, "S7-1 历史样板", level, level.get("sample_after", 0))
    for path in sorted((DATA / "s7_2").glob("*.json")):
        if re.fullmatch(r"s7m\d+", path.stem, re.IGNORECASE):
            level = read_json(path)
            add(path, "S7-2 机制样板", level, level.get("sample_after", 0))
    if include_candidates:
        status = {}
        if S7_3_REVIEW_EVIDENCE.is_file():
            for result_row in read_json(S7_3_REVIEW_EVIDENCE)["levels"]:
                outcomes = {trace["outcome"] for trace in result_row["review_catalog_terminal"]}
                if "victory" in outcomes:
                    status[result_row["id"]] = "有通关轨迹"
                elif "defeat" in outcomes:
                    status[result_row["id"]] = "有失败轨迹"
                elif (result_row.get("smoke") or {}).get("first_spawn"):
                    status[result_row["id"]] = "首波已验证"
        calibrated_status = {}
        if S7_3A_EVIDENCE.is_file():
            calibrated_status = {row["id"]: row["status"] for row in read_json(S7_3A_EVIDENCE)["levels"]}
        tactics_status = {}
        if S7_3B_EVIDENCE.is_file():
            tactics_status = {row["id"]: row["status"] for row in read_json(S7_3B_EVIDENCE)["levels"]}
        for folder, prefix, label, outcomes in (
                (S7_3_CANDIDATES, "S7-3/", "S7-3 代表候选", {}),
                (S7_3_REVIEW, "评审/", "S7-3 关卡评审", status),
                (S7_3A_REVIEW, "校准/", "S7-3A 校准评审", calibrated_status),
                (S7_3B_REVIEW, "战术/", "S7-3B 校准评审", tactics_status)):
            manifest = folder / "manifest.json"
            if not manifest.is_file():
                continue
            region_names = {}
            world = folder / "data/campaign_s7/world.json"
            if world.is_file():
                region_names = {row["id"]: row["name"] for row in read_json(world)["regions"]}
            for row in read_json(manifest)["levels"]:
                level_id = row["id"]
                path = folder / row.get("path", f"{level_id.lower()}.json")
                level = read_json(path)
                key = prefix + level_id
                add(path, label, level, int(level_id[1:]) - 1, key=key,
                    region={"name": region_names.get(level.get("region_id"), level["chapter_name"].split(" · ")[0])},
                    chapter={"number": level["chapter"]},
                    entry={"test_status": outcomes.get(level_id, "待验" if folder != S7_3_CANDIDATES else "候选试炼")})
                result[key]["candidate_manifest"] = manifest
    return result


def campaign_ids():
    return set(campaign_catalog())


def trial_options(level, settings, *, target=None):
    if not isinstance(settings, dict):
        raise ValueError("试炼配置需要 JSON 对象。")
    options = {**DEFAULTS, **settings, "action": "campaign_trial", "level": level["id"]}
    if target is not None:
        options["target"] = target
    if options["growth"] not in ("", *GROWTH_PROFILES):
        raise ValueError("未知成长档案。")
    if options["recruits"] not in {"natural", "all"} or options["target"] not in TARGETS:
        raise ValueError("未知守卫解锁方式或试炼入口。")
    if options["block_rules"] not in ("S7-3B", "S7-3C"):
        raise ValueError("未知阻挡规则。")
    for field, limit in {"progress_after":4096, "starting_coins":MAX_COINS, "partner_stars":3}.items():
        value = options.get(field)
        if value is not None and (type(value) is not int or not 0 <= value <= limit):
            raise ValueError(f"{field} 需要 0–{limit} 的整数。")
    for field in ("talent_ranks", "partner_ranks"):
        ranks = options.get(field)
        if ranks is not None and (not isinstance(ranks, dict) or any(type(rank) is not int or rank < 0 for rank in ranks.values())):
            raise ValueError(f"{field} 需要节点编号和非负整数等级。")
    if options.get("partner_ranks") is not None and options.get("partner_stars") is not None:
        raise ValueError("请在统一星级和单独专精中选择一种。")
    if options.get("max_talents") and options.get("talent_ranks") is not None:
        raise ValueError("请在满天赋和自定义天赋中选择一种。")
    extent = options.get("extent")
    if extent is not None and (not isinstance(extent, list) or len(extent) != 2
                               or any(type(size) is not int or size < minimum for size, minimum in zip(extent, (1280, 720)))):
        raise ValueError("试炼窗口最小尺寸为 1280×720。")
    options["natural_after"] = level["after"]
    after = options.get("progress_after")
    gate_after = min(level["after"], after) if after is not None else level["after"]
    partner_nodes = read_json(GAME / "data/s7_1c_growth.json")["partners"]
    partner_levels = options.get("partner_ranks") or {}
    if options.get("partner_stars") is not None:
        partner_levels = dict.fromkeys(partner_nodes, options["partner_stars"])
    for key, rank in partner_levels.items():
        if key not in partner_nodes or rank > len(partner_nodes[key]["levels"]):
            raise ValueError(f"未知专精节点或超出等级上限：{key}")
    locked_specialization = any(
        rank and int(partner_nodes[key]["levels"][rank - 1]["gate"].removeprefix("G") or "0") > gate_after
        for key, rank in partner_levels.items())
    boosted = (after is not None and after > level["after"]) or bool(
        options.get("max_talents") or options.get("legacy_full") or options["growth"] == "G"
        or locked_specialization)
    natural = options["growth"] not in ("", "F", "G") and options["recruits"] == "natural" and all(
        options.get(key) is None for key in ("progress_after", "starting_coins", "partner_stars", "partner_ranks", "talent_ranks"))
    options["classification"] = ("越级成长 · 不用于正常平衡" if boosted else
                                 "全守卫零天赋 · 压力对照" if options["growth"] == "F" and options["recruits"] == "natural" else
                                 f"自然成长 {options['growth']}" if natural else "对照或自定义档 · 单列比较")
    if level.get("candidate_manifest"):
        if options["target"] != "battle":
            raise ValueError("S7-3 隔离候选仅支持战场入口。")
        options["candidate_manifest"] = str(level["candidate_manifest"])
        options["classification"] = f"{level['origin']} · 隔离 · " + options["classification"]
        options["content_revision"] = level["level"].get("content_revision", 0)
    rule_label = "多挡" if options["block_rules"] == "S7-3B" else "单挡"
    options["classification"] += f" · {options['block_rules']} {rule_label}"
    return options


def trial_command(godot, run, options):
    path = run / "options.json"
    path.write_text(json.dumps(options, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    command = [godot, "--path", str(GAME), "--accessibility", "disabled", "--script",
               str(ROOT / "tools/workbench_runtime.gd")]
    if options.get("headless"):
        command.append("--headless")
    command += ["--", str(run / "report.json"), str(path), "--preview", "--test-user", "--legacy-test"]
    if options.get("extent"):
        width, height = options["extent"]
        command += ["--qa-size", f"{width}x{height}"]
    if options.get("large"):
        command.append("--qa-large-text")
    return command


def isolated_trial_environment(run):
    env = os.environ.copy()
    for key in ("APPDATA", "LOCALAPPDATA", "TEMP", "TMP", "XDG_DATA_HOME", "XDG_CONFIG_HOME", "XDG_CACHE_HOME"):
        destination = run / "profile" / key.lower()
        destination.mkdir(parents=True, exist_ok=True)
        env[key] = str(destination)
    return env


def preview_lock():
    if os.name != "nt":
        return nullcontext()
    from studio_playtest import RUNS as STUDIO_RUNS, desktop_lock
    STUDIO_RUNS.mkdir(parents=True, exist_ok=True)
    return desktop_lock()


@contextmanager
def game_slot(godot):
    with preview_lock():
        if os.name == "nt":
            listing = subprocess.run(["tasklist", "/FO", "CSV", "/NH"], check=True, capture_output=True,
                                     text=True, errors="replace", creationflags=subprocess.CREATE_NO_WINDOW)
            executable = Path(godot).name.casefold()
            names = [row[0].casefold() for row in csv.reader(listing.stdout.splitlines()) if row]
            if any(name.startswith("godot") or name in {"gardenguard.exe", executable} for name in names):
                raise RuntimeError("请先关闭正在运行的 Godot 或守住萝卜田，再启动试炼。")
        yield


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("level", type=str.upper, metavar="G编号或S7M编号")
    parser.add_argument("--recruits", choices=("natural", "all"))
    parser.add_argument("--talents", choices=("zero", "full"), help="旧版快捷配置")
    parser.add_argument("--growth", choices=GROWTH_PROFILES, help="S7-1C 隔离成长档案")
    parser.add_argument("--block-rules", choices=("S7-3B", "S7-3C"), help="大嘴多挡与单挡对照")
    parser.add_argument("--trial-config", type=Path, help="工作台运行目录中的 options.json")
    parser.add_argument("--preset", help="载入工作台中按名称保存的自定义预设")
    parser.add_argument("--target", choices=TARGETS, help="试炼入口")
    parser.add_argument("--editor", action="store_true", help="打开隔离地图编辑器")
    parser.add_argument("--candidate", action="store_true", help="试玩 S7-3 隔离代表关")
    parser.add_argument("--review", action="store_true", help="试玩隔离的 300 关评审目录")
    parser.add_argument("--calibrated", action="store_true", help="试玩隔离的 S7-3A 校准目录")
    parser.add_argument("--tactics", action="store_true", help="试玩隔离的 S7-3B 校准目录")
    parser.add_argument("--sluice-prototype", action="store_true", help="仅以隔离试炼体验 G038 双闸 r5 样板")
    args = parser.parse_args()
    try:
        if sum((args.candidate, args.review, args.calibrated, args.tactics)) > 1:
            parser.error("候选目录请选择一种")
        catalog = campaign_catalog(include_candidates=args.candidate or args.review or args.calibrated or args.tactics)
        prefix = "S7-3/" if args.candidate else "评审/" if args.review else "校准/" if args.calibrated else "战术/" if args.tactics else ""
        key = prefix + args.level
        if key not in catalog:
            parser.error("关卡编号未登记：" + args.level)
        if args.growth and (args.recruits == "all" or args.talents == "full"):
            parser.error("成长档案和旧版全守卫、全基础天赋快捷项请分开使用")
        if args.preset and args.trial_config:
            parser.error("--preset 与 --trial-config 请选择一种")
        settings = read_json(args.trial_config) if args.trial_config else {}
        if args.sluice_prototype and (args.level != "G038" or prefix or args.editor or args.target not in (None,"battle")):
            parser.error("--sluice-prototype 仅适用于 G038 隔离战场")
        if args.preset:
            settings = read_json(RUNS.parent / "campaign_trial_presets.json").get(args.preset)
            if not isinstance(settings, dict):
                parser.error("未找到已保存预设：" + args.preset)
        if args.growth:
            settings["growth"] = args.growth
        elif args.talents or args.recruits:
            settings["growth"] = ""
        if args.talents:
            settings["legacy_full"] = args.talents == "full"
        if args.recruits:
            settings["recruits"] = args.recruits
        if args.block_rules or any((args.candidate, args.review, args.calibrated, args.tactics)):
            settings["block_rules"] = args.block_rules or "S7-3B"
        if args.sluice_prototype:
            settings["sluice_prototype"] = True
        options = trial_options(catalog[key], settings, target="editor" if args.editor else args.target)
        options.pop("headless", None)
        with game_slot(GODOT):
            run = RUNS / f"{time.time_ns()}_campaign_trial"
            run.mkdir(parents=True)
            command = trial_command(GODOT, run, options)
            print(f"{options['classification']} · 报告 {run / 'report.json'}", flush=True)
            return subprocess.run(command, env=isolated_trial_environment(run)).returncode
    except (OSError, RuntimeError, ValueError, subprocess.SubprocessError) as error:
        parser.exit(2, str(error) + "\n")


if __name__ == '__main__':
    from m20_legacy_entry import require_legacy
    require_legacy('play_campaign_s7')

if __name__ == "__main__":
    raise SystemExit(main())
