"""Publish a local S7-1B review from immutable Godot strategy batch reports."""

import argparse
from collections import Counter, defaultdict
from html import escape
import json
from pathlib import Path
from statistics import median


ROOT = Path(__file__).resolve().parents[1]
DESIGN = ROOT / "design/garden-guard"
JSON_NAME = "S7-1B-正式百关资源与阵容平衡数据.json"
HTML_NAME = "S7-1B-战斗平衡审阅.html"
FORMAL_IDS = tuple(f"G{number:03d}" for number in range(1, 101))
ACTORS = dict(zip(("bigmouth", "healer", "fog", "mushroom", "longneck", "bell", "deepseek", "claude"),
                  ("大嘴守卫", "叶帽医师", "雾团守护", "蘑菇投手", "长颈哨兵", "铃铛团子", "篮球鸡", "萝卜猫")))
CROPS = {"leafy": "叶菜", "daikon": "白萝卜", "edamame": "毛豆"}
POLICIES = {
    "mixed": "混合阵容", "mixed_tools": "混合、种植、技能与设施", "mixed_no_farm": "混合、不种植",
    "mixed_no_skill": "混合、不用主动技能", "mixed_no_skills": "混合、不用主动技能",
    "mixed_rotation": "混合、轮种", "mixed_fixed": "混合、开局固定",
    "mixed_mistakes": "混合、少量失误", "mixed_error": "混合、少量失误",
    "mixed_move": "混合、允许换位", "frontline": "前排与治疗", "longneck": "只招长颈、正常种植",
    "longneck_idle": "只招长颈、开局固定", "longneck_fixed": "只招长颈、开局固定",
    "longneck_recruit": "只招长颈、允许补招", "longneck_reinforce": "只招长颈、允许补招",
    "mushroom": "群攻主力", "bigmouth": "大嘴堆叠", "arcane": "术式主力", "ranged_control": "远程与群控",
    "bad_positions": "不良站位", "mismatched": "不良阵容", "bad_roster": "不良阵容",
    "mixed_all": "混合、全守卫", "mixed_full": "混合、满天赋", "mixed_mistake": "混合、少量失误", "magic": "术式主力",
    "mixed_lanes": "混合、优先覆盖弱势粮筐", "mixed_lanes_no_farm": "优先覆盖弱势粮筐、不种植",
    "mixed_no_skill_mistake": "混合、不用技能且有一次站位失误", "mixed_no_skill_no_farm": "混合、不种植且不用技能",
}
PROFILES = {"natural": "自然解锁、零天赋", "all": "全守卫、零天赋", "full": "全守卫、满天赋",
            "natural-zero": "自然解锁、零天赋", "natural-full": "自然解锁、满天赋",
            "all-zero": "全守卫、零天赋", "all-full": "全守卫、满天赋",
            "progression": "自然解锁、零天赋", "all_zero": "全守卫、零天赋", "all_full": "全守卫、满天赋"}
OUTCOMES = {"victory": "通关", "defeat": "战败", "invalid": "测试异常",
            "not_applicable": "阵容未解锁", "unavailable": "阵容未解锁", "ineligible": "阵容未解锁"}
SOURCE_LABELS = {"cap": "人数追加", "team_cap": "人数追加", "wave_tuning": "旧波次调优",
                 "talents": "出征天赋", "external": "外部补给", "residual": "未归因差额",
                 "initial": "初粮", "harvest": "种植收获", "refund": "返还",
                 "wave": "波内收入", "reward": "粮食奖励", "other": "其他关内收入"}


def label(mapping, value):
    return mapping.get(value, value) if isinstance(value, str) else value


def fmt(value):
    if value is None or value == "":
        return "—"
    if isinstance(value, bool):
        return "是" if value else "否"
    if isinstance(value, (list, tuple)):
        return " / ".join(map(fmt, value)) or "—"
    if isinstance(value, dict):
        return " · ".join(f"{key} {fmt(amount)}" for key, amount in value.items()) or "—"
    if isinstance(value, float):
        return f"{value:.2f}".rstrip("0").rstrip(".")
    return str(value)


def e(value):
    return escape(fmt(value))


def table(headers, rows, attrs=""):
    head = "".join(f"<th scope='col'>{e(item)}</th>" for item in headers)
    body = "".join("<tr>" + "".join(f"<td>{e(item)}</td>" for item in row) + "</tr>" for row in rows)
    return f"<div class='scroll'><table {attrs}><thead><tr>{head}</tr></thead><tbody>{body}</tbody></table></div>"


def relative(path):
    try:
        return path.resolve().relative_to(ROOT).as_posix()
    except ValueError:
        return path.as_posix()


def load_batches(inputs, before, final):
    files = set()
    engine_logs = set()
    for path in inputs:
        if not path.exists():
            raise FileNotFoundError(path)
        files.update(item.resolve() for item in (path.rglob("*.json") if path.is_dir() else [path]))
        if path.is_dir():
            engine_logs.update(item.resolve() for item in path.rglob("*.engine.log"))
    batches = []
    for path in sorted(files):
        with path.open(encoding="utf-8-sig") as stream:
            document = json.load(stream)
        if not isinstance(document, dict):
            continue
        if not any(key in document for key in ("openings", "traces", "assertions")):
            continue
        if "stage" not in document:
            stages = {before, "A", "B", "C", "D", "D2", final}
            stage = next((part for part in reversed(path.parent.parts) if part in stages), None)
            if stage is None:
                raise ValueError(f"无法从目录推断报告阶段 {path}")
            document["stage"] = stage
        # The catalog audit carries complete source definitions for the builder.
        # Its observed ledger and checks are retained separately from those inputs.
        if "levels" in document:
            document["resolved_level_count"] = len(document.pop("levels"))
        batches.append({"source": relative(path), "report": document})
    if not batches:
        raise ValueError("指定目录内没有 S7-1B 测试批次")
    errors = []
    for path in sorted(engine_logs):
        lines = path.read_text(encoding="utf-8", errors="replace").splitlines()
        findings = [line for line in lines if line.startswith(("ERROR:", "SCRIPT ERROR:"))]
        if findings or not path.with_suffix("").with_suffix(".json").is_file():
            errors.append({"source": relative(path), "findings": findings, "tail": lines[-12:]})
    return batches, errors


def index_records(batches):
    openings, traces = [], []
    for batch_index, batch in enumerate(batches, 1):
        report = batch["report"]
        for index, item in enumerate(report.get("openings", []), 1):
            ident = f"b-{batch_index}-o-{index}"
            openings.append({"stage": report["stage"], **catalog_opening(item), "record": ident})
        for index, item in enumerate(report.get("traces", []), 1):
            ident = f"b-{batch_index}-t-{index}"
            trace = {"stage": report["stage"], **item, "record": ident}
            traces.append(trace)
            if trace.get("opening"):
                openings.append({"stage": trace["stage"], "profile": trace.get("profile"), **trace["opening"],
                                 "record": ident})
    return openings, traces


def catalog_opening(item):
    if "level" in item:
        return item
    sources = {"cap": item.get("team_cap_food"), "wave_tuning": item.get("wave_tuning_food"),
               "talents": item.get("tree_food"), "external": item.get("external_food")}
    opening = {**item, "level": item["id"], "profile": item.get("profile", "progression"),
               "runtime_initial_food": item.get("initial_food"), "sources": sources,
               "recruits": item.get("unlocked"), "plots": item.get("ripe")}
    if "opening_longnecks_before_harvest" in item:
        opening["opening_longneck"] = {"count": item["opening_longnecks_before_harvest"],
                                       "cost": item.get("prices", {}).get("longneck"),
                                       "food": item.get("opening_longnecks_food_left")}
    return opening


def opening_comparisons(openings, before, final):
    by_level = defaultdict(dict)
    for row in openings:
        key = (row["stage"], row.get("profile"))
        existing = by_level[row["level"]].get(key)
        if existing is None or ("-o-" in row["record"] and "-o-" not in existing["record"]):
            by_level[row["level"]][key] = row
    comparisons = []
    for level in FORMAL_IDS:
        candidates = by_level[level]
        profiles = sorted({profile for _, profile in candidates},
                          key=lambda value: (value not in ("all", "all-zero", "all_zero"), str(value)))
        matched = next((profile for profile in profiles if (before, profile) in candidates and
                        (final, profile) in candidates), None)
        compare_profile = matched if matched is not None else next(iter(profiles), None)
        comparisons.append({"level": level, "profile": compare_profile,
                            "before": candidates.get((before, compare_profile)),
                            "after": candidates.get((final, compare_profile))})
    return comparisons


def in_game_seconds(row):
    samples = [wave["seconds"] for wave in row.get("waves", []) if "seconds" in wave]
    return sum(samples) if samples else row.get("seconds")


def count(value):
    return len(value) if isinstance(value, (dict, list)) else value


def resource_amounts(row):
    sources = row.get("food_sources", {})
    initial = sources.get("initial", row.get("start_food"))
    harvest = sources.get("net_farming", sources.get("harvest", sources.get("farming", row.get("harvest_food"))))
    other = sources.get("other")
    if harvest is not None:
        # Refunds return past spending and are excluded from newly available grain.
        other = sum(sources.get(key, 0) for key in ("wave", "wave_income", "reward", "upgrade", "upgrades", "other_income")) + (other or 0)
    return initial, harvest, other


def proportions(row):
    values = resource_amounts(row)
    if any(value is None or not isinstance(value, (int, float)) or value < 0 for value in values):
        return None
    total = sum(values)
    return [value / total * 100 for value in values] if total else None


def budget_bar(row):
    ratios = proportions(row)
    if ratios is None:
        return "<p>收入分类尚无完整账本。</p>"
    amounts = resource_amounts(row)
    names = ("初粮", "收获", "其他")
    segments = "".join(f"<i style='width:{amount:.3f}%'></i>" for amount in ratios)
    legend = "".join(f"<li>{name} <strong>{e(value)} 粮</strong> · {ratio:.1f}%</li>"
                     for name, value, ratio in zip(names, amounts, ratios))
    return f"<div class='budget' aria-hidden='true'>{segments}</div><ul class='legend'>{legend}</ul>"


def read_actors(row):
    planned = row.get("recruits", row.get("available_recruits", row.get("profile_recruits", [])))
    return [label(ACTORS, value) for value in planned or []]


def opening_table(row):
    if not row:
        return "<p class='missing'>尚无运行时入口记录。</p>"
    rows = [("档案", label(PROFILES, row.get("profile"))), ("JSON 初粮", row.get("raw_initial_food"))]
    rows.extend((label(SOURCE_LABELS, key), value) for key, value in row.get("sources", {}).items())
    patches = row.get("opening_longneck", {})
    unit_price = row.get("prices", {}).get("longneck")
    count_ruled = (f"{fmt(patches.get('count'))} 名 · {fmt(unit_price)} 粮／名 · 余 {fmt(patches.get('food'))} 粮"
                   if patches else None)
    plots = row.get("ripe", row.get("plots", []))
    rows.extend([("实际初粮", row.get("runtime_initial_food")), ("正式人数上限", row.get("team_cap")),
                 ("规则／数值／内容", [row.get("campaign_rules"), row.get("stat_revision"), row.get("content_revision")]),
                 ("初始田地", plots), ("可招募", read_actors(row)),
                 ("招募价格", {label(ACTORS, k): v for k, v in row.get("prices", {}).items()}),
                 ("首波前纯长颈部署", count_ruled)])
    return table(("项目", "实测值"), rows)


def coverage_table(before, after):
    rows = []
    for stage, opening in (("整改前", before), ("整改后", after)):
        if not opening:
            continue
        shooter = opening.get("stats", {}).get("longneck", {})
        pads = [row["approx_lane_px"] for row in opening.get("coverage", []) if row["actor"] == "longneck"]
        if pads:
            rows.append((stage, shooter.get("radius"), shooter.get("interval_ticks"), opening.get("shell_armor"),
                         sum(all(length > 0 for length in lane_lengths) for lane_lengths in pads),
                         max(sum(lane_lengths) for lane_lengths in pads)))
    if not rows:
        return ""
    return ("<p>按守卫基础半径、每 24 像素采样，不计高地附加射程。共用路段分别计入对应路线。</p>"
            + table(("阶段", "长颈基础射程", "普攻间隔帧", "硬壳物抗％", "可触及全部路线的守位", "单守位覆盖总长度上限"), rows))


def wave_rows(trace):
    for wave in trace.get("waves", []):
        yield (wave.get("wave"), wave.get("food_open"), wave.get("food_start"), wave.get("food_end"),
               count(wave.get("guardians_start")), count(wave.get("guardians_end")), wave.get("leaks"),
               wave.get("leak_damage"), wave.get("hp_end"), wave.get("basket_hp_end"), wave.get("peak_late_hp"),
               wave.get("peak_enemies"), wave.get("seconds"), wave.get("plots_start"), wave.get("plots_end"))


def wave_table(trace):
    if not trace.get("waves"):
        return "<p class='missing'>该次运行没有逐波记录。</p>"
    return table(("波", "筹备前粮", "开波粮", "结束粮", "开波守卫", "结束守卫", "漏怪", "漏怪承伤",
                  "仓库", "各筐生命", "末段压力峰值", "同时来敌峰值", "战斗秒", "开波作物", "结波作物"), wave_rows(trace))


def curve(trace):
    data = [(wave.get("wave"), count(wave.get("guardians_start")), count(wave.get("guardians_end")))
            for wave in trace.get("waves", [])]
    if not data or any(not all(isinstance(n, (int, float)) for n in row) for row in data):
        return ""
    cap = max(trace.get("opening", {}).get("team_cap", 0), 4, *(max(start, end) for _, start, end in data))
    x = lambda index: 58 + index * 466 / max(1, len(data) - 1)
    y = lambda value: 144 - value * 112 / cap
    axis = [f"<path d='M58 24 V144 H524'/>", "<text x='8' y='20'>守卫数</text>",
            "<text x='526' y='170'>波次</text>"]
    for value in sorted(set((0, cap // 2, cap))):
        axis.append(f"<text x='34' y='{y(value)+4:.1f}'>{value}</text>")
    for index, (wave, _, _) in enumerate(data):
        axis.append(f"<text x='{x(index):.1f}' y='164' text-anchor='middle'>{wave}</text>")
    paths = []
    for field, series in ((1, "start"), (2, "end")):
        points = " ".join(f"{x(index):.1f},{y(row[field]):.1f}" for index, row in enumerate(data))
        paths.append(f"<polyline class='{series}' points='{points}'/>")
        paths.extend(f"<circle class='{series}' cx='{x(index):.1f}' cy='{y(row[field]):.1f}' r='3'><title>"
                     f"第{row[0]}波 {'开波' if field == 1 else '结束'} {row[field]} 人</title></circle>"
                     for index, row in enumerate(data))
    return ("<figure class='curve'><svg viewBox='0 0 572 180' role='img' aria-label='各波开波及结束的守卫数'>"
            + "".join(axis + paths) + "</svg><figcaption><span>开波守卫</span><span>结束守卫</span></figcaption></figure>")


def trace_summary(row):
    return (label(OUTCOMES, row.get("outcome")), row.get("hp"), row.get("basket_hp"), row.get("leaks"),
            row.get("leak_damage"), count(row.get("deaths")), in_game_seconds(row), row.get("operations"))


SUMMARY_HEADERS = ("结果", "仓库", "双筐", "漏怪", "漏怪承伤", "阵亡", "战斗秒", "操作")


def trace_details(row, open_details=False):
    policy = label(POLICIES, row.get("policy"))
    profile = label(PROFILES, row.get("profile"))
    outcome = label(OUTCOMES, row.get("outcome"))
    log = row.get("actions", [])
    actions = table(("波", "帧", "动作", "粮食差额", "详情"),
                    ((a.get("wave"), a.get("tick"), a.get("action"), a.get("food"), a.get("detail")) for a in log)) if log else ""
    spending = row.get("food_spending", {})
    contributors = row.get("guard_contribution", {})
    physical = sum(unit.get("physical_damage", 0) for unit in contributors.values())
    arcane = sum(unit.get("arcane_damage", 0) for unit in contributors.values())
    replacements = sum(a.get("action") == "place" and a.get("wave", 0) > 1 for a in log)
    result = table(SUMMARY_HEADERS, [trace_summary(row)])
    metrics = [("收支结余", row.get("end_food")), ("支出分类", spending), ("阵容计划", [label(ACTORS, a) for a in row.get("roster", [])]),
               ("首波以后招募次数", replacements),
               ("技能／设施触发", [count(row.get("tools")), count(row.get("facilities"))]),
               ("守卫实际物理／术式输出", [physical, arcane] if contributors else None),
               ("策略许可", row.get("allow")),
               ("轨迹失败或跳过原因", row.get("error") or row.get("defeat_reason") or row.get("reason"))]
    description = f"{row['level']} · {row['stage']} · {fmt(profile)} · {fmt(policy)} · {fmt(outcome)}"
    tactical_data = {key: row[key] for key in ("guard_contribution", "contributors", "damage_types", "skills", "strategy") if row.get(key)}
    more = ("<details><summary>有效输出、过量伤害与策略记录</summary><pre>" +
            e(json.dumps(tactical_data, ensure_ascii=False, indent=2)) + "</pre></details>") if tactical_data else ""
    return (f"<details class='trace' id='{e(row['record'])}' data-level='{e(row['level'])}' data-stage='{e(row['stage'])}' "
            f"data-profile='{e(row.get('profile'))}' data-policy='{e(row.get('policy'))}' data-outcome='{e(row.get('outcome'))}'"
            f"{' open' if open_details else ''}><summary>{e(description)}</summary>{result}{budget_bar(row)}"
            + curve(row) + wave_table(row) + table(("项目", "实测值"), ((k, v) for k, v in metrics if v not in (None, "", [])))
            + more + (f"<details><summary>操作账本 · {len(log)} 项</summary>{actions}</details>" if actions else "") + "</details>")


def compare_strategies(traces, final):
    actual = [row for row in traces if row["stage"] == final and row.get("outcome") in ("victory", "defeat")]
    groups = defaultdict(dict)
    for row in actual:
        opening = row.get("opening", {})
        settings = (tuple(sorted(opening.get("recruits", []))), tuple(sorted(opening.get("tree", []))),
                    opening.get("runtime_initial_food")) if opening else row.get("profile")
        groups[row["level"], settings].setdefault(row.get("policy"), row)
    pairs = []
    for (level, _), group in groups.items():
        standard = group.get("mixed") or group.get("mixed_all") or group.get("mixed_full") or group.get("mixed_tools")
        if standard is None:
            continue
        for policy, comparison in group.items():
            baseline = {"mixed_lanes_no_farm": "mixed_lanes", "mixed_no_skill_no_farm": "mixed_no_skill",
                        "mixed_no_skill_mistake": "mixed_no_skill", "mixed_move": "mixed_mistake"}.get(policy)
            mixed = group.get(baseline, standard)
            if comparison is mixed:
                continue
            comparisons = {}
            for metric in ("leaks", "hp", "leak_damage"):
                if isinstance(comparison.get(metric), (int, float)) and isinstance(mixed.get(metric), (int, float)):
                    comparisons[metric] = comparison[metric] - mixed[metric]
            seconds, mixed_seconds = in_game_seconds(comparison), in_game_seconds(mixed)
            if seconds is not None and mixed_seconds is not None:
                comparisons["seconds"] = round(seconds - mixed_seconds, 3)
            comparisons["waves_reached"] = len(comparison.get("waves", [])) - len(mixed.get("waves", []))
            health_drop = comparisons.get("hp", 0) <= -2
            baskets, mix_baskets = comparison.get("basket_hp"), mixed.get("basket_hp")
            if baskets and mix_baskets and len(baskets) == len(mix_baskets):
                health_drop |= any(base - check >= 2 for base, check in zip(mix_baskets, baskets))
            worse_defense = ((mixed["outcome"] == "victory" and comparison["outcome"] == "defeat")
                             or comparisons.get("leaks", 0) >= 2 or health_drop or comparisons["waves_reached"] < 0)
            profile = mixed.get("profile") if mixed.get("profile") == comparison.get("profile") else "等效开放阵容及天赋"
            pairs.append({"level": level, "profile": profile, "policy": policy, "mixed": mixed["record"],
                          "baseline_policy": mixed["policy"],
                          "comparison": comparison["record"], "mixed_outcome": mixed["outcome"],
                          "outcome": comparison["outcome"], "deltas": comparisons, "worse_defense": worse_defense})
    return pairs


def chapter_rows(comparisons):
    rows = []
    for item in comparisons:
        old, new = item["before"] or {}, item["after"] or {}
        prior, current = old.get("runtime_initial_food"), new.get("runtime_initial_food")
        difference = current - prior if prior is not None and current is not None else None
        rows.append((item["level"], label(PROFILES, item["profile"]), old.get("raw_initial_food"),
                     old.get("sources", {}).get("cap"), old.get("sources", {}).get("wave_tuning"), prior,
                     new.get("raw_initial_food"), current, difference, new.get("team_cap"),
                     new.get("campaign_rules"), new.get("stat_revision")))
    return rows


def formal_summary(openings, traces, stage):
    per_level = defaultdict(list)
    for trace in traces:
        if trace["stage"] == stage and trace["level"] in FORMAL_IDS:
            per_level[trace["level"]].append(trace)
    rows = []
    initial_shares = []
    harvest_share = []
    for item in openings:
        level = item["level"]
        recorded = per_level[level]
        regular = next((row for row in recorded if row.get("policy") == "mixed" and row.get("profile") == "progression"), None)
        viable = [row["policy"] for row in recorded if row["outcome"] == "victory" and row["policy"].startswith("mixed")
                  and row.get("allow", {}).get("sow", False) and not row.get("opening", {}).get("tree")]
        rows.append({"level": level, "waves_in_catalog": (item["after"] or {}).get("waves", (item["after"] or {}).get("wave_count")),
                     "mixed_trace": regular["record"] if regular else None, "mixed_outcome": regular["outcome"] if regular else None,
                     "waves_reached": len(regular.get("waves", [])) if regular else None, "zero_talent_mixed_victories": viable})
        if regular and int(level[1:]) >= 31 and regular.get("opening_count") and regular.get("opening", {}).get("team_cap"):
            initial_shares.append(100 * regular["opening_count"] / regular["opening"]["team_cap"])
            shares = proportions(regular)
            if shares and regular["outcome"] == "victory":
                harvest_share.append(shares[1])
    return {"levels": rows, "opening_share_median_from_g031": median(initial_shares) if initial_shares else None,
            "opening_share_30_to_45": sum(30 <= share <= 45 for share in initial_shares),
            "opening_share_samples": len(initial_shares),
            "harvest_share_median_for_victories_from_g031": median(harvest_share) if harvest_share else None,
            "harvest_share_50_to_70": sum(50 <= share <= 70 for share in harvest_share), "harvest_share_samples": len(harvest_share)}


def options(values, mapping=None):
    return "<option value=''>全部</option>" + "".join(f"<option value='{e(v)}'>{e(label(mapping or {}, v))}</option>"
                                                   for v in sorted({v for v in values if isinstance(v, str)}))


def render(data):
    traces = data["traces"]
    pairs = data["strategy_pairs"]
    stage_before, stage_final = data["before_stage"], data["final_stage"]
    g099 = next(row for row in data["formal_openings"] if row["level"] == "G099")
    report_rows = chapter_rows(data["formal_openings"])
    compared = sum(row[5] is not None and row[7] is not None for row in report_rows)
    final_rows = [row for row in traces if row["stage"] == stage_final]
    opening_highlight = ""
    if g099["before"] and g099["after"]:
        old, new = g099["before"], g099["after"]
        old_shooters = old.get("opening_longneck", {}).get("count")
        new_shooters = new.get("opening_longneck", {}).get("count")
        if old_shooters is not None and new_shooters is not None:
            opening_highlight = (f"<p><strong>实际初粮 {e(old['runtime_initial_food'])} → {e(new['runtime_initial_food'])}。</strong> "
                                 f"收获前可招募的长颈由 {e(old_shooters)} 名降至 {e(new_shooters)} 名。</p>")
    stage_groups = defaultdict(list)
    for row in traces:
        stage_groups[row["stage"]].append(row)
    stage_rows = []
    for stage, records in stage_groups.items():
        counts = Counter(row.get("outcome") for row in records)
        stage_rows.append((stage, len(records), counts["victory"], counts["defeat"], counts["invalid"],
                           len(records) - (counts["victory"] + counts["defeat"] + counts["invalid"])))
    defeats = [row for row in traces if row.get("outcome") in ("defeat", "invalid")]
    checks = [failed for batch in data["batches"] for failed in batch["report"].get("failures", [])]
    final_counts = Counter(row.get("outcome") for row in final_rows)
    harvest_objectives = {row["level"] for row in final_rows if row.get("opening", {}).get("goal") == "harvest"}
    no_farm = [pair for pair in pairs if pair["level"] in FORMAL_IDS and pair["level"] not in harvest_objectives
               and pair["policy"] == "mixed_no_farm"]
    worse = sum(pair["worse_defense"] for pair in no_farm)
    inactive = {(row["level"], row.get("profile", "")) for row in final_rows
                if row.get("policy") in ("mixed", "mixed_all", "mixed_full", "mixed_tools") and row.get("outcome") == "defeat"}
    severe = [(p["level"], label(PROFILES, p["profile"]), label(POLICIES, p["baseline_policy"]), label(POLICIES, p["policy"]), label(OUTCOMES, p["mixed_outcome"]),
               label(OUTCOMES, p["outcome"]), p["deltas"].get("leaks"), p["deltas"].get("leak_damage"),
               p["deltas"].get("hp"), p["deltas"].get("waves_reached"), p["deltas"].get("seconds"), p["worse_defense"]) for p in pairs]
    stage_control = [row for row in traces if row["level"] in {"G099", "G1004"}
                     and row.get("policy") in {"mixed", "longneck"}]
    controls = table(("关卡", "阶段", "档案", "打法", *SUMMARY_HEADERS),
                     ((row["level"], row["stage"], label(PROFILES, row.get("profile")), label(POLICIES, row.get("policy")),
                       *trace_summary(row)) for row in stage_control)) if stage_control else "<p class='missing'>目前无分阶段对照轨迹。</p>"
    failures = "".join(f"<li><a href='#{e(row['record'])}'>{e(row['level'])} · {e(row['stage'])} · {e(label(PROFILES, row.get('profile')))} · "
                       f"{e(label(POLICIES, row.get('policy')))} · {e(label(OUTCOMES, row.get('outcome')))}</a></li>" for row in defeats)
    source_rows = ((batch["source"], batch["report"]["stage"], batch["report"].get("complete"), batch["report"].get("assertions"),
                    len(batch["report"].get("failures", [])), len(batch["report"].get("openings", [])),
                    len(batch["report"].get("traces", []))) for batch in data["batches"])
    trace_html = "".join(trace_details(row) for row in traces)
    g099_links = "".join(f"<li><a href='#{e(row['record'])}'>{e(row['stage'])} · {e(label(PROFILES, row.get('profile')))} · "
                         f"{e(label(POLICIES, row.get('policy')))} · {e(label(OUTCOMES, row.get('outcome')))}</a></li>"
                         for row in traces if row["level"] == "G099")
    paired_note = (f"正式关共有 {worse}/{len(no_farm)} 组同档案对照出现不种植的一方防守明显落后，收获目标关单独展示。" if no_farm else
                   "正式关暂缺可配对的种植与不种植数据。")
    food_gap = "100 关均有同档案前后值。" if compared == 100 else f"{100 - compared} 关缺少可直接对照的运行值。"
    mixed_formal = {row["level"] for row in final_rows if row.get("policy") == "mixed" and row["level"] in FORMAL_IDS}
    blocked = table(("引擎日志", "末尾记录"), ((entry["source"], entry["findings"] or entry["tail"]) for entry in data["engine_issues"]))
    formal = data["formal_summary"]
    formal_rows = ((row["level"], row["waves_in_catalog"], label(OUTCOMES, row["mixed_outcome"]), row["waves_reached"],
                    [label(POLICIES, policy) for policy in row["zero_talent_mixed_victories"]]) for row in formal["levels"])
    return f"""<!doctype html>
<html lang="zh-CN"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>S7-1B 战斗平衡审阅</title>
<style>
:root{{color-scheme:light;background:#f6f3e9;color:#23271f;font:15px/1.65 system-ui,"Microsoft YaHei",sans-serif;--line:#dbddce;--green:#35624e;--ochre:#9e5b25;--muted:#535c50}}

*{{box-sizing:border-box}}
body{{margin:0 auto;max-width:1340px;padding:0 clamp(15px,4vw,62px) 72px}}
header{{padding:55px 0 24px;border-bottom:2px solid var(--green)}}
h1{{font-size:clamp(2rem,5vw,3.55rem);letter-spacing:-.035em;line-height:1.15;margin:0 0 10px}}
h2{{margin:42px 0 8px;font-size:1.73rem}}
h3{{font-size:1.15rem;margin:0 0 8px}}
p{{margin:8px 0 14px}}
a{{color:#245740;text-underline-offset:.19em}}
nav,.links{{display:flex;flex-wrap:wrap;gap:8px 22px;margin-top:22px}}
.metrics{{display:grid;grid-template-columns:repeat(auto-fit,minmax(145px,1fr));gap:1px;background:var(--line);border:1px solid var(--line);margin:26px 0 0}}
.metrics div{{background:#fffcf4;padding:12px 16px}}
.metrics strong{{display:block;font-size:1.4rem}}
.metrics span,.missing,figcaption{{color:var(--muted)}}
.side-by-side{{display:grid;grid-template-columns:repeat(auto-fit,minmax(min(100%,380px),1fr));gap:14px;margin-top:14px}}
.side-by-side article{{background:#fffdf7;border:1px solid var(--line);border-radius:8px;padding:14px}}
.scroll{{overflow:auto;margin:12px 0}}
table{{width:100%;border-collapse:collapse;font-variant-numeric:tabular-nums;background:#fffdf7}}
th,td{{padding:8px 10px;border-bottom:1px solid var(--line);text-align:left;vertical-align:top}}
th{{background:#e8eddf}}
td:first-child{{font-weight:650}}
td:not(:first-child){{min-width:58px}}
summary{{cursor:pointer;color:#274e3a;font-weight:650}}
details{{padding:10px 0;border-bottom:1px solid var(--line)}}
details details{{margin-left:11px}}
.trace{{scroll-margin-top:12px}}
.filters{{display:flex;flex-wrap:wrap;align-items:end;gap:9px 14px;margin:11px 0 19px}}
.filters label{{display:grid;gap:3px;color:var(--muted)}}
input,select{{background:#fffdf7;border:1px solid #9aab98;border-radius:5px;font:inherit;color:#23271f;padding:5px 8px;min-height:36px;max-width:100%}}
pre{{background:#fffdf7;overflow:auto;max-height:32em;padding:10px}}
.budget{{display:flex;max-width:572px;height:11px;overflow:hidden;border-radius:8px;background:#e9e5d6;margin-top:16px}}
.budget i:nth-child(1){{background:var(--green)}}
.budget i:nth-child(2){{background:var(--ochre)}}
.budget i:nth-child(3){{background:#737e79}}
.legend{{display:flex;flex-wrap:wrap;list-style:none;gap:5px 18px;margin:7px 0;padding:0}}
.curve{{margin:10px 0;max-width:572px}}
.curve svg{{width:100%;display:block;background:#fffdf7;border:1px solid var(--line)}}
.curve svg path{{fill:none;stroke:#70796d}}
.curve svg text{{font-size:12px}}
.curve polyline{{fill:none;stroke-width:2}}
.curve .start{{stroke:var(--green)}}
.curve .end{{stroke:var(--ochre)}}
.curve circle.start{{fill:var(--green)}}
.curve circle.end{{fill:var(--ochre)}}
.curve figcaption span{{display:inline-block;margin-right:16px}}
.curve figcaption span::before{{content:'';display:inline-block;width:.75em;height:.55em;margin-right:.45em;background:var(--green)}}
.curve figcaption span+span::before{{background:var(--ochre)}}
.compact{{columns:2 280px}}
[hidden]{{display:none!important}}
section{{scroll-margin-top:8px}}


.side-by-side article {{min-width:0}}
.side-by-side td:first-child {{width:128px;min-width:90px}}
section {{overflow-wrap:anywhere}}
@media(max-width:520px) {{
  header {{padding-top:30px}}
  .metrics {{grid-template-columns:repeat(2,minmax(0,1fr))}}
  .metrics div {{padding:10px}}
  .side-by-side td:first-child {{width:100px;min-width:75px}}
}}
</style></head><body>
<header><h1>S7-1B 战斗平衡审阅</h1><p>正式百关的开场粮食、田地收入与阵容成长。自动模拟记录固定脚本下的结果，人工试玩结论待录。</p>
<nav aria-label="章节"><a href="#g099">G099 前后对照</a><a href="#openings">百关初粮</a><a href="#comparison">打法差异</a><a href="#traces">逐波轨迹</a><a href="#gaps">失败与缺口</a><a href="{JSON_NAME}">完整 JSON</a></nav>
<div class="metrics"><div><span>同档案开局对照</span><strong>{compared} / 100</strong></div><div><span>最终阶段轨迹</span><strong>{len(final_rows)}</strong></div><div><span>最终阶段胜／败</span><strong>{final_counts['victory']} / {final_counts['defeat']}</strong></div><div><span>全阶段测试异常</span><strong>{sum(row.get('outcome') == 'invalid' for row in traces)}</strong></div></div></header>
<main>
<section id="g099"><h2>G099 逐波对照</h2>{opening_highlight}<p>开局账来自正式出征。初始成熟作物仍在田里时，其实际收获记在关内账本。</p>
<div class="side-by-side"><article><h3>整改前</h3>{opening_table(g099['before'])}</article><article><h3>整改后</h3>{opening_table(g099['after'])}</article></div>
{coverage_table(g099['before'], g099['after'])}
<p>打开轨迹查看阵容规划、开波人数、波尾余粮、作物进度、漏怪与支出。</p><ul class="compact">{g099_links}</ul></section>
<section id="openings"><h2>正式百关初粮</h2><p>前后值按同档案配对。人数追加、调优和天赋分别归账。{food_gap}</p>
<label>查找正式关 <input id="opening-query" placeholder="如 G099" type="search"></label>
{table(('关卡','档案','旧 JSON','旧人数追加','旧波次调优','旧实际','新 JSON','新实际','实际变化','人数上限','关卡规则','数值版本'), report_rows, 'id="opening-table"')}</section>
<section id="comparison"><h2>种植、阵容与难度调整</h2><p>{paired_note} 防守明显落后指由胜转败、更早失守、增加至少 2 只漏怪，或仓库／任一粮筐少至少 2 点生命。</p>
<details open><summary>最终同关同档案，和混合阵容配对</summary>{table(('关卡','档案','基准打法','对照打法','混合结果','对照结果','漏怪差','承伤差','仓库差','波次差','战斗秒差','防守明显落后'), severe) if severe else '<p class="missing">尚无最终阶段配对数据。</p>'}</details>
<details><summary>各阶段测试覆盖</summary>{table(('阶段','轨迹','胜','败','异常','未执行或其他'), stage_rows)}</details>
<details><summary>分阶段实际结果 · G099／G1004</summary>{controls}</details></section>
<section id="traces"><h2>逐波轨迹和粮食账</h2><p>收入比例使用初粮、扣除播种支出的收获和已归类的其他收入。撤回等粮食返还单列。操作数量沿用各轨迹记录口径。</p>
<div class="filters" aria-label="轨迹筛选">
<label>关卡<select id="trace-level">{options(row['level'] for row in traces)}</select></label>
<label>阶段<select id="trace-stage">{options(row['stage'] for row in traces)}</select></label>
<label>档案<select id="trace-profile">{options((row.get('profile') for row in traces), PROFILES)}</select></label>
<label>打法<select id="trace-policy">{options((row.get('policy') for row in traces), POLICIES)}</select></label>
<label>结果<select id="trace-outcome">{options((row.get('outcome') for row in traces), OUTCOMES)}</select></label>
<output id="trace-count" aria-live="polite"></output></div><div id="trace-list">{trace_html}</div></section>
<section id="gaps"><h2>失败、异常与验收缺口</h2><p>最终阶段记录了 {len(mixed_formal)}/100 个正式关的自然进度混合轨迹。{len(inactive)} 个关卡／档案组合出现混合阵容战败。人工试玩待完成。</p>
<p>G031 起的自然进度混合策略中，含开局收获的开波人数占比中位数为 {e(formal['opening_share_median_from_g031'])}%，{formal['opening_share_30_to_45']}/{formal['opening_share_samples']} 关落在 30%～45%。通关样本的种植收入占比中位数为 {e(formal['harvest_share_median_for_victories_from_g031'])}%，{formal['harvest_share_50_to_70']}/{formal['harvest_share_samples']} 关落在 50%～70%。</p>
<details><summary>逐关覆盖与其他零天赋混合解</summary>{table(('关卡','配置波数','自然混合结果','到达波数','零天赋、种植并通关的混合打法'), formal_rows)}</details>
<details open><summary>战败与异常轨迹 · {len(defeats)} 条</summary><ul class="compact">{failures}</ul></details>
<details><summary>断言失败 · {len(checks)} 条</summary><ul>{''.join(f'<li>{e(line)}</li>' for line in checks)}</ul></details>
<details><summary>引擎异常与未写完报告 · {len(data['engine_issues'])} 条</summary>{blocked}</details>
<details><summary>证据文件与完整性</summary>{table(('来源','阶段','报告完成','断言','断言失败','开局行','轨迹'), source_rows)}</details>
<p><a href="S7-1B-战斗粮食经济与难度专项整改报告.md">专项结论与未达标项</a> · <a href="S7-1B-人工试玩说明.md">隔离试玩入口</a> · <a href="S7-1-主线塔防审阅.html">历史 S7-1 结果</a></p></section>
</main>
<script>
const fieldNames = ['level', 'stage', 'profile', 'policy', 'outcome'];
const fields = fieldNames.map(name => document.getElementById('trace-' + name));
const traces = [...document.querySelectorAll('.trace')];
function filterTraces() {{
  let visible = 0;
  for (const record of traces) {{
    record.hidden = fields.some((field, index) => field.value && field.value !== record.dataset[fieldNames[index]]);
    if (!record.hidden) visible++;
  }}
  document.getElementById('trace-count').textContent = visible + ' 条轨迹';
}}
for (const field of fields) field.addEventListener('change', filterTraces);
document.getElementById('opening-query').addEventListener('input', event => {{
  const query = event.target.value.trim().toUpperCase();
  for (const row of document.querySelectorAll('#opening-table tbody tr')) row.hidden = !row.cells[0].textContent.includes(query);
}});
function revealLinkedTrace() {{
  const target = document.getElementById(location.hash.slice(1));
  if (!target?.classList.contains('trace')) return;
  for (const field of fields) field.value = '';
  filterTraces();
  target.open = true;
  target.scrollIntoView();
}}
window.addEventListener('hashchange', revealLinkedTrace);
filterTraces();
revealLinkedTrace();
</script></body></html>"""


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("inputs", type=Path, nargs="+", help="Batch report files or directories")
    parser.add_argument("--before-stage", default="before")
    parser.add_argument("--final-stage", default="D")
    parser.add_argument("--output", type=Path, default=DESIGN)
    args = parser.parse_args()
    batches, engine_issues = load_batches(args.inputs, args.before_stage, args.final_stage)
    openings, traces = index_records(batches)
    formal_openings = opening_comparisons(openings, args.before_stage, args.final_stage)
    data = {
        "schema": 1, "before_stage": args.before_stage, "final_stage": args.final_stage,
        "measurement": "Godot production mission entry and combat; automated strategies; isolated user data",
        "formal_openings": formal_openings,
        "formal_summary": formal_summary(formal_openings, traces, args.final_stage),
        "strategy_pairs": compare_strategies(traces, args.final_stage),
        "traces": traces, "batches": batches, "engine_issues": engine_issues,
    }
    args.output.mkdir(parents=True, exist_ok=True)
    (args.output / JSON_NAME).write_text(json.dumps(data, ensure_ascii=False, separators=(",", ":")) + "\n", encoding="utf-8")
    (args.output / HTML_NAME).write_text(render(data), encoding="utf-8")
    print(f"{len(batches)} batches, {len(openings)} openings, {len(traces)} traces")


if __name__ == "__main__":
    main()
