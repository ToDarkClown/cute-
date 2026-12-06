"""Build the S7-3B review from completed, content-matched Godot evidence."""
from collections import Counter, defaultdict
from hashlib import sha256
from html import escape
import json
from pathlib import Path

from build_s7_3b_catalog import WORLD
from calibrate_s7_3a_campaign import DESIGN, DESTINATION, read, write_json
from check_assets import engine_errors
from run_s7_3b_campaign import BOSSES, CANDIDATE, EVIDENCE, ROSTERS
from run_s5_runtime import ROOT

DATA_NAME = "S7-3B-首领阵容与难度对照数据.json"
LABELS = dict(zip(ROSTERS, ("单大嘴", "大嘴与治疗", "前排治疗混编", "无大嘴控制", "纯蘑菇",
                           "纯长颈", "正常经营混编", "严格固定开局"), strict=True))
LABELS.update(mixed_focus_control="无大嘴控场集火", mixed_lane_response="补位控场与集火", mixed_boss="针对首领混编",
              mixed_rebalance="备战换位混编", mixed_move="战中换位混编", mixed_ranged="范围与远程混编",
              mixed_healing="重治疗混编", mixed_rotation="轮作混编",
              mixed_leafy="纯叶菜", mixed_daikon="纯白萝卜", mixed_edamame="纯毛豆", mixed_emergency="先叶菜后轮种")


def digest(path):
    return sha256(path.read_bytes()).hexdigest()


def rel(path):
    return path.relative_to(DESIGN).as_posix()


def result_rows(folder, slug="s7_3b_campaign_gate"):
    records = {}
    for file in sorted(folder.rglob(slug + ".json"), key=lambda item: (len(item.parts), item.as_posix())):
        try:
            result = read(file)
        except (OSError, json.JSONDecodeError):
            continue
        if not result.get("complete") or result.get("failures"):
            continue
        log = file.with_suffix(".engine.log")
        if log.is_file():
            errors, _ = engine_errors(log.read_text(encoding="utf-8", errors="replace"))
            if errors:
                continue
        stamp = file.with_name("inputs.json")
        stamp = read(stamp) if stamp.exists() else {}
        for row in result["traces"]:
            role = row.get("requested_policy", row["policy"])
            key = (row["level"], row["profile"], role)
            records[key] = {**row, "evidence": rel(file), "engine_inputs_sha256": stamp.get("engine_inputs_sha256"),
                            "formal_world_sha256": stamp.get("formal_world_sha256"),
                            "candidate_manifest_sha256": stamp.get("candidate_manifest_sha256")}
    return records


def summarize(row):
    keys = ("level", "profile", "outcome", "hp", "alive", "leaks", "leak_damage", "goal_result", "defeat_reason",
            "seconds", "start_food", "end_food", "food_sources", "food_spending", "opening_recruit_cost",
            "evidence", "sha256", "engine_inputs_sha256", "formal_catalog", "formal_world_sha256",
            "candidate_manifest_sha256", "boss_measure", "roster")
    result = {key: row[key] for key in keys if key in row}
    result["policy"] = row.get("requested_policy", row["policy"])
    result["actions"] = dict(Counter(action["action"] for action in row.get("actions", [])))
    result["purchases"] = row.get("growth", {}).get("purchase_total", row.get("growth", {}).get("spent"))
    result["wave_pressure"] = [{key: wave[key] for key in ("wave", "hp_end", "seconds", "leak_damage", "healing",
                                                         "effective_damage", "food_start", "food_end")}
                               for wave in row.get("waves", [])]
    return result


def collect():
    official = ROOT / "game" / WORLD
    candidate = CANDIDATE / WORLD
    world_hash = digest(candidate)
    manifest_hash = digest(CANDIDATE / "manifest.json")
    before_stamp = DESTINATION / WORLD
    before = result_rows(EVIDENCE / "before/boss")
    after = result_rows(EVIDENCE / "after/boss")
    before.update(result_rows(EVIDENCE / "before/routes"))
    after.update(result_rows(EVIDENCE / "after/routes"))
    before_hashes = {row["id"]: digest(DESTINATION / row["path"]) for row in read(DESTINATION / "manifest.json")["levels"]}
    before_fixed = {}
    for sample in ("strict", "strict-elite", "strict-follow-up", "final-opening"):
        traces = result_rows(DESTINATION.parent / "gate" / sample, "s7_3_campaign_gate")
        before_fixed.update({key: row for key, row in traces.items() if row["sha256"] == before_hashes[row["level"]]})
    after_fixed = result_rows(EVIDENCE / "after/fixed")
    after_all = result_rows(EVIDENCE / "after/all")
    for case in (EVIDENCE / "after").glob("retry*"):
        after_all.update(result_rows(case))
    checks = {}
    for folder in ("headless", "native", "native-large", "native-legacy", "regression", "formal", "published", "workbench"):
        for report in sorted((EVIDENCE / folder).glob("*.json")):
            data = read(report)
            checks[folder + "/" + report.stem] = {"evidence": rel(report), "assertions": data.get("assertions"),
                "failures": data.get("failures"), "screenshots": data.get("screenshots", []), "ready": data.get("ready"),
                "ok": data.get("ok"), "blockers": data.get("blockers"), "review_items": data.get("review_items")}
    levels = []
    calibration = read(EVIDENCE / "calibration.json")
    entries = read(CANDIDATE / "manifest.json")["levels"]
    for entry in entries:
        code = entry["id"]
        stage_path = CANDIDATE / entry["path"]
        current = digest(stage_path)
        authored = read(stage_path)
        battles = [row for (sid, profile, _), row in after_all.items() if sid == code and profile == "C"
                   and row["sha256"] == current and row.get("formal_catalog")
                   and row["formal_world_sha256"] == world_hash and row["candidate_manifest_sha256"] == manifest_hash]
        victory = next((row for row in battles if row["outcome"] == "victory"), None)
        stages = {str(row["requested_policy"]): row["outcome"] for row in battles}
        levels.append({"id": code, "sha256": current, "status": "C 档终局通过" if victory else "终局待通过" if battles else "待跑终局",
                       "goal": authored["goal"], "difficulty": authored["difficulty"],
                       "calibration": calibration.get(code), "attempts": stages,
                       "victory": summarize(victory) if victory else None})
    legacy_crops = result_rows(DESTINATION.parent / "gate/crop-timing", "s7_3_campaign_gate")
    after_crops = result_rows(EVIDENCE / "after/crops")
    return {
        "revision": "S7-3B", "candidate_world_sha256": world_hash, "candidate_manifest_sha256": manifest_hash,
        "s7_3a_world_sha256": digest(before_stamp), "formal_world_sha256": digest(official),
        "formal_stage_count": sum(len(chapter["levels"]) for region in read(official)["regions"] for chapter in region["chapters"]),
        "formal_matches_candidate": official.read_bytes() == candidate.read_bytes(),
        "levels": levels, "calibration": calibration, "checks": checks,
        "bosses": {side: [summarize(row) for row in data.values()] for side, data in (("before", before), ("after", after))},
        "fixed": {side: [summarize(row) for row in data.values() if row["policy"] == "mixed_strict_fixed"]
                  for side, data in (("before", before_fixed), ("after", after_fixed))},
        "crops": {"before": [summarize(row) for row in legacy_crops.values()],
                  "after": [summarize(row) for row in after_crops.values()]},
    }


def td(value):
    return f"<td>{escape(str(value))}</td>"


def row_link(row):
    if row is None:
        return "<td>待测</td>"
    label = {"victory": "胜", "defeat": "败", "not_applicable": "阵容不可用"}.get(row["outcome"], row["outcome"])
    value = f"{label} · 仓 {row.get('hp', '—')} · 存活 {row.get('alive', '—')}"
    return f'<td><a href="{escape(row["evidence"])}">{escape(value)}</a></td>'


def table(headers, rows):
    return ("<table><thead><tr>" + "".join("<th>" + escape(column) + "</th>" for column in headers)
            + "</tr></thead><tbody>" + "".join("<tr>" + item + "</tr>" for item in rows) + "</tbody></table>")


def render(data):
    accepted = sum(level["victory"] is not None for level in data["levels"])
    figures = []
    for report in data["checks"].values():
        folder = Path(report["evidence"]).parent
        if folder.name == "native-legacy":
            continue
        for name in report["screenshots"]:
            image = (folder / name).as_posix()
            if (DESIGN / image).is_file():
                label = {"g035-orders.png": "G035 菜地订单", "guard-capacity.png": "守卫满员反馈",
                         "g035-final-delivery.png": "末波补交", "01-doorstep.png": "运菜车到站",
                         "02-through-door.png": "运菜车入仓", "03-inside.png": "运输完成"}.get(name, name.upper().split("-")[0]
                             + (" 技能预警" if "-warning" in name else " 第二阶段"))
                if "native-large" in image:
                    label += " · 大字号"
                figures.append(f'<figure><a href="{escape(image)}"><img src="{escape(image)}" loading="lazy" alt="{escape(label)}"></a><figcaption>{escape(label)}</figcaption></figure>')
    pair = defaultdict(dict)
    for side in ("before", "after"):
        for row in data["bosses"][side]:
            pair[(row["level"], row["profile"], row["policy"])][side] = row
    boss_tables = []
    for number in BOSSES:
        code = f"G{number:03}"
        rows = []
        for (stage, profile, policy), change in sorted(pair.items()):
            if stage != code:
                continue
            old, new = change.get("before"), change.get("after")
            before = (old or {}).get("boss_measure", {})
            after = (new or {}).get("boss_measure", {})
            metrics = after.get("attacks", {})
            normal = metrics.get("boss_normal_hp", 0)
            impact = metrics.get("boss_impact_hp", 0)
            advance = f"{after['forward_distance']:.0f}" if after else "—"
            events = Counter(event["kind"] for event in after.get("timeline", []))
            rows.append(td(profile) + td(LABELS.get(policy, policy)) + row_link(old) + row_link(new)
                        + td(f"{before.get('blocked_ticks', '—')} → {after.get('blocked_ticks', '—')}")
                        + td(f"{normal} / {impact}" if after else "—") + td(after.get("front_healing", "—"))
                        + td(advance) + td(events["boss_interrupt"] if after else "—")
                        + td(events["boss_summon"] if after else "—"))
        boss_tables.append(f"<details><summary>{code} · {len(rows)} 组</summary>" + table(
            ("档案", "打法", "S7-3A", "S7-3B", "阻挡帧", "普攻 / 技能扣血", "大嘴治疗", "前进距离", "打断", "援军"), rows) + "</details>")
    fixed = defaultdict(dict)
    for side in ("before", "after"):
        for row in data["fixed"][side]:
            fixed[row["level"]][side] = row
    fixed_rows = [td(code) + row_link(pair.get("before")) + row_link(pair.get("after")) for code, pair in sorted(fixed.items())]
    standard = {level["id"] for level in data["levels"] if level["id"] > "G100"
                and level["goal"] == "survive" and level["difficulty"] == "standard"}
    fixed_count = []
    for side, label in (("before", "S7-3A"), ("after", "S7-3B")):
        sample = [row for row in data["fixed"][side] if row["level"] in standard]
        fixed_count.append(f"{label} {sum(row['outcome'] == 'victory' for row in sample)}/{len(sample)}")
    crop_rows = [td(side) + td(row["profile"]) + td(LABELS.get(row["policy"], row["policy"]))
                 + row_link(row) + td(row.get("food_sources", {}).get("harvest", "—"))
                 + td(" / ".join(str(wave["hp_end"]) for wave in row["wave_pressure"]))
                 for side, name in (("S7-3A", "before"), ("S7-3B", "after")) for row in data["crops"][name]]
    status_rows = [td(level["id"]) + td(level["status"]) + row_link(level["victory"]) + td(level["sha256"][:12])
                   for level in data["levels"]]
    readiness = "已启用 S7-3B 正式目录" if data["formal_matches_candidate"] else "S7-3B 保留隔离评审入口"
    return f"""<!doctype html>
<html lang="zh-CN"><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1">
<title>S7-3B 主线 300 关综合审阅</title>
<style>
:root {{color-scheme:light;font:16px/1.55 system-ui,sans-serif;color:#302b24;background:#f8f3e8}}
body {{max-width:1160px;padding:0 24px 64px;margin:auto}} a {{color:#355e43}} h1 {{margin-bottom:0}}
header,details,section {{margin:16px 0;padding:16px 20px;border:1px solid #ded0b7;border-radius:12px;background:#fffbf2}}
nav {{display:flex;flex-wrap:wrap;gap:16px;margin-top:10px}} summary {{cursor:pointer;font-weight:650}}
table {{width:100%;border-collapse:collapse;margin-top:10px;font-variant-numeric:tabular-nums;text-align:left}}
th,td {{padding:6px 10px;border-bottom:1px solid #e6dcc7}} th {{background:#e8ebda}}
figure {{margin:0}} figure img {{width:100%;border-radius:6px;background:#e4ddca}} figcaption {{color:#685b49}}
.shots {{display:grid;grid-template-columns:repeat(auto-fit,minmax(285px,1fr));gap:18px}} input {{font:inherit;padding:6px 10px}}
section, details {{overflow:auto}} label {{display:block;margin-top:12px}}
</style>
<header><h1>S7-3B 主线 300 关综合审阅</h1><p>{accepted}/300 关有本轮 C 档胜利。正式目录现有 {data["formal_stage_count"]} 关。{readiness}。</p>
<nav><a href="#screens">运行截图</a><a href="#bosses">首领实战</a><a href="#fixed">固定开局</a><a href="#crops">G099 周转</a>
<a href="#catalog">逐关验收</a><a href="{DATA_NAME}">对照数据与日志索引</a></nav></header>
<section id="screens"><h2>运行截图</h2><div class="shots">{''.join(figures) or '<p>原生窗口截图待采集。</p>'}</div></section>
<section id="bosses"><h2>首领实战</h2><p>A 为自然零天赋，C 为正常成长，D 为合法高成长，F 为全守卫零天赋。20 逻辑帧为 1 秒。表中技能扣血为护盾与抗性结算后实际扣到守卫生命的伤害。点击结果可查看完整动作、时间轴和波次。</p>
{''.join(boss_tables)}</section>
<section id="fixed"><h2>严格固定开局</h2><p>只做开局布阵，随后跳过改良。中后期常规守仓样本通关数为 {'，'.join(fixed_count)}。G158 与 G211 复核开粮和第四波压力。</p>
{table(('关卡', 'S7-3A', 'S7-3B'), fixed_rows)}</section>
<section id="crops"><h2>G099 作物周转</h2>
{table(('目录', '档案', '种植策略', '终局', '收粮', '各波仓库生命'), crop_rows)}</section>
<section id="catalog"><h2>逐关验收</h2><label for="filter">按关卡、终局状态筛选</label><input id="filter" type="search" placeholder="G035">
<div id="stages">{table(('关卡', '验收', '终局证据', '配置 SHA-256 前缀'), status_rows)}</div></section>
<section><h2>人工与发行待验</h2><p>人工试玩待确认。四项第三方许可仍需发行复核。历史 ObjectDB 警告缺少实例信息，当前详细日志复跑未复现。</p>
<p><a href="S7-3B-正式目录与兼容验收报告.md">正式目录、旧档与工程回归</a></p></section>
<script>const search=document.getElementById('filter');search.oninput=()=>{{const query=search.value.trim().toLowerCase();for(const row of document.querySelectorAll('#stages tbody tr'))row.hidden=!row.textContent.toLowerCase().includes(query);}};</script>
</html>
"""


def main():
    data = collect()
    write_json(DESIGN / DATA_NAME, data)
    (DESIGN / "S7-3B-主线300关综合审阅.html").write_text(render(data), encoding="utf-8")
    print("C 档胜利:", sum(bool(level["victory"]) for level in data["levels"]))


if __name__ == "__main__":
    main()
