"""Collect real S7-3 evidence and render the standalone review page."""
from collections import Counter, defaultdict
from html import escape
import json
from pathlib import Path

from build_s7_3_representatives import SCENARIOS
from campaign_s7 import read


ROOT = Path(__file__).resolve().parents[1]
DESIGN = ROOT / "design/garden-guard"
EVIDENCE = DESIGN / "s7-3-campaign"
REVIEW = EVIDENCE / "review-catalog"
REPRESENTATIVES = {f"G{number:03d}" for number in SCENARIOS} - {"G067", "G156", "G266"}
DIFFICULTY = {"easy": "轻松", "standard": "常规", "advanced": "进阶", "elite": "精英", "boss": "区域首领"}
GOALS = {"survive": "守仓", "harvest": "收获", "dual": "双筐", "escort": "护送"}


def output(name, data):
    (DESIGN / name).write_text(json.dumps(data, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")


def relative(path):
    return path.relative_to(DESIGN).as_posix()


def collect():
    traces = []
    smoke = {}
    checks = []
    for path in sorted((EVIDENCE / "gate").glob("*/*.json")):
        doc = read(path)
        src = relative(path)
        checks.append({"source": src, "assertions": doc.get("assertions"), "complete": doc.get("complete", True),
                       "failures": doc.get("failures", [])})
        for row in doc.get("stages", []):
            smoke[row["id"]] = row
        for trace in doc.get("traces", []):
            traces.append({"source": src, **trace})
    assets = EVIDENCE / "gate/assets-engine.json"
    licenses = EVIDENCE / "gate/licenses.json"
    return traces, smoke, checks, read(assets) if assets.exists() else None, read(licenses) if licenses.exists() else None


def table(headers, rows):
    return ("<table><thead><tr>" + "".join(f"<th>{escape(h)}</th>" for h in headers)
            + "</tr></thead><tbody>" + "".join("<tr>" + "".join(f"<td>{cell}</td>" for cell in row) + "</tr>" for row in rows)
            + "</tbody></table>")


def link(path, label):
    return f'<a href="{escape(path, quote=True)}">{escape(label)}</a>'


def main():
    traces, smoke, checks, assets, licenses = collect()
    world = read(REVIEW / "data/campaign_s7/world.json")
    manifest = read(REVIEW / "manifest.json")
    formation = read(EVIDENCE / "gate/formation-final/s7_3_formation_test.json")
    profile = read(EVIDENCE / "gate/growth-ledger/s7_3_growth_ledger_test.json")
    review_profile_path = EVIDENCE / "gate/growth-review/s7_3_growth_ledger_test.json"
    review_profiles = read(review_profile_path) if review_profile_path.is_file() else None
    spacing = read(EVIDENCE / "representatives-v2/manifest.json")["levels"]
    profiles = {**profile, "formal_levels_available_at_capture": 100,
                "review_catalog_payout_by_clear": manifest["progression_payouts"],
                "review_catalog_profiles": review_profiles,
                "representative_payout_note": "阶段档案使用代表关预算。评审目录的逐关报价和对应连续账号档案另列。"}
    output("S7-3-正式300关成长档案.json", profiles)
    by_id = defaultdict(list)
    for trace in traces:
        by_id[trace["level"]].append(trace)
    all_levels = []
    for region in world["regions"]:
        for chapter in region["chapters"]:
            for entry in chapter["levels"]:
                stage = read(REVIEW / entry["path"].removeprefix("res://"))
                objective = GOALS[stage["goal"]]
                mechanics = stage.get("mechanics", {})
                if mechanics.get("boss"):
                    objective = "区域首领" if stage["difficulty"] == "boss" else "首领试炼"
                elif mechanics.get("orders"):
                    objective = "收获订单"
                elif mechanics.get("escort"):
                    objective = "分段护送"
                row = {"id": entry["id"], "region": region["name"], "chapter": chapter["number"],
                       "chapter_name": chapter["name"], "name": stage["name"], "goal": objective,
                       "difficulty": stage["difficulty"], "map_template": stage["map_template"],
                       "lanes": len(stage["recipe"]["variants"][0]["paths"]),
                       "start_food": stage["initial_food"], "cap": stage["team_cap"],
                       "rules": mechanics.get("rules", []), "formation": [w["formation"] for w in stage["waves"]],
                       "boss": mechanics.get("boss"), "first_and_chapter": manifest["progression_payouts"][int(entry["id"][1:])-1],
                       "smoke": smoke.get(entry["id"]), "review_catalog_terminal": []}
                for trace in by_id[entry["id"]]:
                    if row["smoke"] and trace.get("sha256") == row["smoke"]["sha256"]:
                        row["review_catalog_terminal"].append({"outcome": trace["outcome"], "profile": trace["profile"],
                                                               "policy": trace["policy"], "source": trace["source"]})
                all_levels.append(row)
    output("S7-3-正式300关平衡验收数据.json",
           {"status": "review", "official_count": 100, "review_count": len(all_levels), "levels": all_levels,
            "candidate_traces": traces, "spacing": spacing, "formation_runtime": formation,
            "assertion_suites": checks, "assets": assets, "licenses": licenses,
            "release_gate": {"status": "未通过", "reason": "普通策略及进阶抽样的固定开局通关过多",
                             "fixed_opening_comparisons": [row for row in traces if
                                 "/review-fixed-" in row["source"] and row["policy"] == "mixed_fixed"]}})

    chapter_rows = []
    for number in range(1, 31):
        group = [row for row in all_levels if row["chapter"] == number]
        goals = Counter(row["goal"] for row in group)
        chapter_rows.append([str(number), escape(group[0]["region"]), escape(group[0]["chapter_name"]),
                             f"{group[0]['id']}–{group[-1]['id']}", escape(" · ".join(f"{key} {count}" for key, count in goals.items())),
                             f"{sum(row['first_and_chapter'] for row in group):,}"])
    stage_rows = []
    for row in all_levels:
        smoke_status = "已开波" if (row["smoke"] or {}).get("first_spawn") else "待测"
        variants = row["review_catalog_terminal"]
        terminal = "、".join(("胜利" if trace["outcome"] == "victory" else "失败") + " " + trace["profile"] for trace in variants) or "待测"
        stage_rows.append([row["id"], escape(row["name"]), escape(row["goal"]), DIFFICULTY[row["difficulty"]],
                           escape(row["map_template"]), str(row["lanes"]), smoke_status, terminal])
    trace_rows = []
    for row in traces:
        if row["level"] not in REPRESENTATIVES and not any(token in row["source"] for token in ("rest", "review-play", "review-fixed", "counter")):
            continue
        trace_rows.append([row["level"], escape(row["profile"]), escape(row["policy"]), escape(row["outcome"]),
                           escape(row.get("goal_result", "")), str(row.get("hp", "—")), str(row.get("seconds", "—")),
                           link(row["source"], "战报")])
    payout = manifest["progression_payouts"]
    region_rows = [[escape(title["name"]), f"G{n + 1:03d}–G{n + 50:03d}", f"{sum(payout[n:n + 50]):,}"]
                   for n, title in zip(range(0, 300, 50), world["regions"])]
    boss_rows = []
    for row in all_levels:
        if row["difficulty"] != "boss":
            continue
        actual = [trace for trace in by_id[row["id"]] if trace["outcome"] == "victory"]
        last = actual[-1] if actual else None
        events = Counter(e["kind"] for e in last.get("report", {}).get("mechanics", [])) if last else Counter()
        boss_rows.append([row["id"], escape(row["name"]), str(row["boss"]["hp"]), str(events["boss_warning"]),
                          str(events["boss_phase"]), str(events["boss_summon"]),
                          link(last["source"], "成功轨迹") if last else "待测"])
    profile_rows = [[key, escape(value["label"]), f"{value['spent']:,}", f"{value['remaining']:,}",
                     str(len(value["purchases"]))]
                    for key, value in (review_profiles or profile)["profiles"].items()]
    footprint = [sum(row[key]["within_footprint_px"] for row in spacing) for key in ("source_spacing", "candidate_spacing")]
    review_victories = sum(any(trace["outcome"] == "victory" for trace in row["review_catalog_terminal"]) for row in all_levels)
    illustrations = ""
    if (EVIDENCE / "workbench/g225-briefing.png").is_file():
        illustrations = '<img src="s7-3-campaign/workbench/g225-briefing.png" alt="工作台启动的 G225 护送简报">'
    if (EVIDENCE / "workbench/g300-review.png").is_file():
        illustrations += '<img src="s7-3-campaign/workbench/g300-review.png" alt="工作台启动的 G300 评审关">'
    body = f"""<!doctype html><html lang="zh-CN"><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>S7-3 主线 300 关评审</title>
<style>
body{{font:16px/1.65 system-ui,sans-serif;background:#f3eee2;color:#272e26;margin:0}}
main{{width:min(1180px,calc(100% - 32px));margin:36px auto 72px}}
h1{{font-size:clamp(30px,5vw,52px);line-height:1.1}} h2{{color:#365a40;margin-top:2em}}
section{{background:#fffcf4;padding:16px 24px;border:1px solid #d7cdb7;border-radius:12px;margin:16px 0;overflow:auto}}
nav a{{display:inline-block;margin:0 16px 5px 0}} a{{color:#375f45}} img{{max-width:100%;height:auto}}
table{{width:100%;border-collapse:collapse}} th,td{{text-align:left;padding:6px 9px;border-bottom:1px solid #e8dfca}}
th{{background:#e7eadb}} td:first-child{{white-space:nowrap}} tbody tr:nth-child(even){{background:#f8f3e6}}
summary{{cursor:pointer;font-weight:650}} .note{{font-weight:700;color:#803224}}
</style><main>
<h1>主线 300 关评审</h1>
<p class="note">正式目录 100 关。评审目录 300 关，{len(smoke)} 关已验证首波实际出怪，{review_victories} 关已有评审版本胜利轨迹。</p>
<p class="note">难度门禁未通过。固定开局的八个抽样关全部通关，其中七关满仓。抽样包含六个常规关、一个进阶关和一个轻松关。</p>
<nav><a href="#chapters">六区三十章</a><a href="#levels">逐关状态</a><a href="#formation">出生间距</a>
<a href="#bosses">首领</a><a href="#economy">成长经济</a><a href="#traces">战斗轨迹</a><a href="#workbench">工作台</a></nav>
<section id="chapters"><h2>六区三十章</h2>{table(["章","区域","名称","范围","玩法分布","首通和章末"],chapter_rows)}</section>
<section id="levels"><details open><summary>逐关目录、拓扑来源与运行状态</summary>
{table(["关卡","名称","目标","难度","模板","路线","开波","终局"],stage_rows)}</details></section>
<section id="formation"><h2>出生间距</h2>
<p>代表候选的同点连续入场距离按定速估算。落入体型参考间距的相邻出生对从 {footprint[0]} 对降到 {footprint[1]} 对。
G099 首波 1×、2×、3× 的出生逻辑帧与位置一致，3× 中途保存恢复也一致。
这项测量覆盖入场，战斗中的追赶、减速和阻挡仍会使敌人聚集。</p>
<p>{link('s7-3-campaign/gate/formation-final/s7_3_formation_test.json','读取实际出生样本和 23 条断言')}</p>
<h2>任务与失败原因</h2><ul>
<li>分段护送要求逐站停靠卸货、清理余敌并守仓。车辆生命归零立即战败。</li>
<li>收获订单消耗成熟作物。最后一波结束后可补交现有成熟作物；凑不齐即战败。</li>
<li>双筐路线按奇偶编号分流。任一粮筐失守立即战败。</li>
<li>区域首领需要被击败。首领逃逸立即战败，击败后还需清理余敌。</li></ul></section>
<section id="bosses"><h2>六个区域首领</h2>
{table(["关卡","首领","生命","预警","阶段变化","援军","代表关"],boss_rows)}</section>
<section id="economy"><h2>评审金币预算</h2>
{table(["区域","关卡","净首通和章末奖励"],region_rows)}
<p>当前正式百关合计 337,500。六区评审合计 {sum(payout):,}，全永久成长约 3,217,300，开局钱包另有 6,000。</p>
{table(["档案","预算方向","已花","余额","购买次数"],profile_rows)}
<p>连续购买档案覆盖历次真实购买操作，所用未来收入仍为候选预算。G 为越级叠加压力档。</p></section>
<section id="traces"><details open><summary>代表关、受阻轨迹及评审目录实战批次</summary>
{table(["关卡","成长","打法","胜负","目标结果","仓库","模拟秒","证据"],trace_rows)}</details></section>
<section id="workbench"><h2>工作台</h2>{illustrations}
<p>{link('s7-3-campaign/workbench/g225-report.json','查看工作台实际启动记录')}</p>
<h2>验收边界</h2><p>逐关开波检查独立于通关证据。待完成项为逐关可复现通关、旧快照和正式新关奖励覆盖、人工玩法与发行环境验收。</p></section>
</main></html>"""
    (DESIGN / "S7-3-主线300关综合审阅.html").write_text(body, encoding="utf-8")
    print(f"{len(all_levels)} review levels; {len(smoke)} smoke checks; {len(traces)} traces; {review_victories} review wins")


if __name__ == "__main__":
    main()
