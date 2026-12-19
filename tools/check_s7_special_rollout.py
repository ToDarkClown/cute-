#!/usr/bin/env python3
"""Check the unshipped special-stage plan. --phase1 also seals the first pilot catalog."""
import argparse
from collections import Counter
from copy import deepcopy
from hashlib import sha256
import json
from pathlib import Path

from campaign_s7 import audit_catalog, catalog_entries, content_path


ROOT = Path(__file__).resolve().parents[1]
GAME = ROOT / "game"
WORLD = GAME / "data/campaign_s7/world.json"
PLAN = ROOT / "design/garden-guard/special-campaign-rollout-20261219.json"
KEYS = ("frontline_outpost", "counterraid", "auto_sluice")
META = ("goal", "difficulty", "unlock_after", "region_id", "chapter_id", "chapter",
        "chapter_name", "first_clear_unlocks", "economy", "initial_food", "team_cap")


def read(path):
    return json.loads(path.read_bytes())


def fingerprint(data):
    return sha256(data).hexdigest()


def rows(world):
    return {level["id"]: level for region in world["regions"] for chapter in region["chapters"]
            for level in chapter["levels"]}


def mech(level):
    return level.get("mechanics", {})


def canonical_bytes(data):
    return (json.dumps(data, ensure_ascii=False, indent=2) + "\n").encode("utf-8")


def children_with_target(value):
    if isinstance(value, dict):
        if isinstance(value.get("target"), str) and value["target"].startswith("res://assets/"):
            yield value
        for child in value.values():
            yield from children_with_target(child)
    elif isinstance(value, list):
        for child in value:
            yield from children_with_target(child)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--phase1", action="store_true",
                        help="also check the seven exact source changes and their original archives")
    parser.add_argument("--phase2", action="store_true", help="also audit incremental source receipts")
    args = parser.parse_args()
    if args.phase1 and args.phase2: parser.error("select only one phase")
    checks = 0

    def check(condition, reason):
        nonlocal checks
        if not condition:
            raise ValueError(reason)
        checks += 1

    plan = read(PLAN)
    world = read(WORLD)
    report = audit_catalog(WORLD)
    entries = list(catalog_entries(WORLD))
    ids = [entry["id"] for _, _, entry, _ in entries]
    entry_by_id = {entry["id"]: entry for _, _, entry, _ in entries}
    levels = {entry["id"]: read(path) for _, _, entry, path in entries}
    immutable = plan["immutable"]
    check(plan["status"] == "design_candidates_not_runtime_gate" and plan["version"] == 1,
          "候选计划不应作为游戏启动脚本")
    check(ids == [f"G{i:03d}" for i in range(1, 301)], "正式关卡顺序或编号已变")
    check((report["regions"], report["chapters"]) == (6, 30), "区域或章节数已变")
    for index, level_id in enumerate(ids):
        check(entry_by_id[level_id].get("unlock_after") == (ids[index - 1] if index else None),
              f"{level_id} 解锁链不连续")
    check(Counter(level["goal"] for level in levels.values()) == immutable["goal_counts"],
          "正式关卡目标分布有变")
    bosses = [i for i, level in levels.items() if mech(level).get("boss")]
    check(bosses == immutable["boss_ids"], "首领集合有变")
    check(sum(bool(mech(level).get("rules")) for level in levels.values()) == immutable["old_rule_stages"],
          "既有独立玩法规则的关数有变")
    escorts = [i for i, level in levels.items() if level["goal"] == "escort"]
    check(escorts[0] == immutable["escort_first"], "护送首遇有变")

    families = plan["families"]
    ordered = {k: [int(level_id[1:]) for level_id in families[k]["candidates"]] for k in KEYS}
    candidates = [level_id for k in KEYS for level_id in families[k]["candidates"]]
    check(tuple(len(ordered[k]) for k in KEYS) == (30, 25, 20), "三种计划配额不匹配")
    check(len(set(candidates)) == 75, "多个机制占用同一个候选关")
    for k in KEYS:
        values = families[k]["candidates"]
        check(values == sorted(values) and values[:2] == [families[k]["first"], families[k]["revisit"]],
              f"{k} 顺序、首遇或复见不匹配")
        for level_id in values:
            level = levels[level_id]
            check(level["goal"] == "survive" and not any((mech(level).get("boss"), mech(level).get("rules"),
                  level.get("allow_gate_switch"), level.get("teach"), level.get("first_clear_unlocks"))),
                  f"{level_id} 不适合作为单机制候选：已有目标/规则/教学")
        by_window = []
        for block in plan["windows"]:
            count = sum(block["from"] <= n <= block["to"] for n in ordered[k])
            check(count == block["quota"][k], f"{k} {block} 计数不匹配")
            by_window.append((count, block["from"], block["to"]))
        peak = max(by_window)
        check(list(peak[1:]) == families[k]["peak"] and sum(x[0] == peak[0] for x in by_window) == 1,
              f"{k} 峰段不唯一或不匹配")
    s = plan["spacing"]
    seq = sorted(n for a in ordered.values() for n in a)
    check(min(b - a for a, b in zip(seq, seq[1:])) >= s["min_stage_delta_any"], "新机制连关")
    check(max(sum(i <= n < i + 10 for n in seq) for i in range(1, 301)) <= s["max_per_10"],
          "连续十关机制过密")
    for k, a in ordered.items():
        lo, hi = s["tail_stage_delta"]
        check(all(lo <= b - c <= hi for c, b in zip(a, a[1:]) if b >= s["tail_from"]),
              f"{k} 终段复见不满足间隔范围")

    actual_waves = sum(len(level["waves"]) for level in levels.values())
    archived_count = 0
    if args.phase1:
        phase = plan["phase1"]
        base = deepcopy(world)
        base_rows = rows(base)
        for patch in phase["patches"]:
            level_id = patch["id"]
            before, after = patch["before"], patch["after"]
            entry = entry_by_id[level_id]
            live = levels[level_id]
            archive_ref = {"revision": before, "path": patch["archive"]}
            check(entry["revision"] == live["content_revision"] == after and after == before + 1,
                  f"{level_id} 的版本未对齐")
            check(entry["history"].count(archive_ref) == 1, f"{level_id} 的原版存档未正确登记")
            old_bytes = content_path(patch["archive"]).read_bytes()
            old = json.loads(old_bytes)
            check(fingerprint(old_bytes) == patch["archive_sha256"] and old["id"] == level_id
                  and old["content_revision"] == before, f"{level_id} 的历史原件已变化")
            delta = {key: [old.get(key), live.get(key)] for key in META if old.get(key) != live.get(key)}
            check(delta == patch.get("local_battle_metadata_delta", {}),
                  f"{level_id} 有未登记的进度/任务或局内资源改动：{delta}")
            check(len(old["waves"]) == patch["waves_before"] and len(live["waves"]) == patch["waves_after"],
                  f"{level_id} 的波数与首批交接不符")
            check([wave["wave"] for wave in live["waves"]] == list(range(1, len(live["waves"]) + 1))
                  and len(live["threat_budget"]) == len(live["waves"]),
                  f"{level_id} 波号或预算未对齐")
            base_rows[level_id]["revision"] = before
            base_rows[level_id]["history"].remove(archive_ref)
            archived_count += 1
        check(fingerprint(canonical_bytes(base)) == phase["catalog_before_sha256"],
              "还原这七条目录变更后，目录与开工基线不同")
        check(actual_waves == phase["wave_total_after"] ==
              phase["wave_total_before"] + sum(p["waves_after"] - p["waves_before"] for p in phase["patches"]),
              "全线波数与首批承诺不一致")
        authored = {k: [i for i, level in levels.items() if (level.get("sluice_revision") == 2
                    if k == "auto_sluice" else k in level)] for k in KEYS}
        check(authored == {k: [families[k]["first"]] for k in KEYS}, "首批之外出现了额外正式机制")
        for level_id in phase["old_demo_releases_no_longer_trigger_as_new_runs"]:
            check(not any(key in levels[level_id] for key in ("sluice_revision", "sluice_waves", "counterraid")),
                  f"{level_id} 的旧试玩仍会抢跑")
        check(levels[phase["legacy_frontline_revisit"]]["goal"] == "survive",
              "已有前哨复见的目标已变")

    phase2_count = 0
    if args.phase2:
        phase2 = read(ROOT / "design/garden-guard/special-campaign-phase2-receipts-20261219.json")
        base = deepcopy(world)
        b_rows = rows(base)
        source_bytes = {entry["id"]: path.read_bytes() for _, _, entry, path in entries}
        for patch in reversed(phase2["patches"]):
            level_id = patch["id"]
            before, after = patch["before"], patch["after"]
            v = b_rows[level_id]
            current = source_bytes[level_id]
            changed = json.loads(current)
            check(before + 1 == after == v["revision"] == changed["content_revision"],
                  f"{level_id}: 阶段2现行修订不匹配")
            check(fingerprint(current) == patch["after_sha256"], f"{level_id}: 阶段2已验来源字节被替换")
            archive_ref = {"revision": before, "path": patch["archive"]}
            check(v["history"].count(archive_ref) == 1, f"{level_id}: 原样历史登记缺失或重复")
            archive = content_path(patch["archive"]).read_bytes()
            before_level = json.loads(archive)
            check(fingerprint(archive) == patch["before_sha256"] and before_level["id"] == level_id
                  and before_level["content_revision"] == before, f"{level_id}: 原样历史字节被替换")
            delta = {k:[before_level.get(k), changed.get(k)] for k in META if before_level.get(k) != changed.get(k)}
            check(delta == patch.get("local_battle_metadata_delta", {}), f"{level_id}: 未经登记的规则/粮食改动")
            require_keys = {"frontline_outpost": {"frontline_outpost"}, "counterraid": {"counterraid"},
                            "auto_sluice": {"sluice_revision", "sluice_waves"}, "grain_pad_ids": {"grain_pad_ids"},
                            "wave_trim": set(), "rotation": set(), "enemy_role": set(), "difficulty": set()}
            check(require_keys[patch["role"]] <= changed.keys(), f"{level_id}: 正式文件未挂已验字段")
            check(0 < len(changed["waves"]) == len(changed["threat_budget"])
                  and [q["wave"] for q in changed["waves"]] == list(range(1,len(changed["waves"])+1)),
                  f"{level_id}: 正式波号与预算数目不符")
            v["revision"] = before
            v["history"].remove(archive_ref)
            source_bytes[level_id] = archive
            phase2_count += 1
        check(fingerprint(canonical_bytes(base)) == phase2["catalog_before_sha256"], "阶段2目录有未登记改动")
        check(sum(len(json.loads(d)["waves"]) for d in source_bytes.values()) == phase2["wave_total_before"],
              "还原阶段2已登记关卡后的基线总波数不符")

    registry = {entry["res"]: entry for entry in read(ROOT / "design/garden-guard/asset_registry.json")["files"]}
    asset_count = 0
    for p in ("frontline_scarecrow", "counterraid_props", "sluice_art", "sluice_water_art"):
        policy = read(ROOT / f"tools/policy_s7_{p}.json")
        for item in children_with_target(policy):
            key = item["target"]
            source = GAME / key.removeprefix("res://")
            check(source.is_file() and key in registry, f"{key} 缺少素材或登记")
            check(fingerprint(source.read_bytes()) in {item["sha256"], item.get("lf_sha256")},
                  f"{key} 未匹配已审计的素材字节")
            asset_count += 1

    print(json.dumps({"checks": checks, "levels": len(levels), "waves": actual_waves,
                      "bosses": len(bosses), "escort": len(escorts), "draft_candidates": len(candidates),
                      "phase1_archives": archived_count, "phase2_receipts": phase2_count, "checked_asset_sources": asset_count,
                      "scope": "catalog, compatibility archive bytes, and plan only; no Godot"},
                     ensure_ascii=False))


if __name__ == "__main__":
    try:
        main()
    except (OSError, ValueError, KeyError, TypeError) as error:
        raise SystemExit(f"主线机制计划检查失败：{error}") from error
