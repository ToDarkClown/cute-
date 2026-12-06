"""Publish an evidence-linked S7-3A review from the completed and partial test batches."""
from collections import Counter, defaultdict
from hashlib import sha256
from html import escape
import json

from campaign_s7 import GAME
from calibrate_s7_3a_campaign import BEFORE_SAMPLE, DESIGN, DESTINATION, REPRESENTATIVES, SOURCE
from compose_s7_3_campaign import write_json
from s7_3_formations import enemy_speeds, spacing_summary


EVIDENCE = DESTINATION.parent
POLICIES = {"mixed_story": "正常经营", "mixed_fixed": "历史固定开局", "mixed_strict_fixed": "固定开局",
            "mixed_low": "低操作", "mushroom": "纯蘑菇", "longneck": "纯长颈", "frontline": "重前排",
            "mixed_healing": "治疗混编", "mixed_ranged": "远程混编"}
RECOMMENDED = {35: "C-field", 67: "C", 99: "F", 102: "C", 125: "C-guard", 150: "D", 225: "C", 300: "C"}
MILESTONES = {"G050", "G100", "G150", "G200", "G250", "G300"}
NORMAL = {"C", "C-field", "C-guard", "C-tools"}


def read(path):
    return json.loads(path.read_text(encoding="utf-8-sig"))


def relative(path):
    return path.relative_to(DESIGN).as_posix()


def trace_summary(row, path, batch):
    actions = row.get("actions", [])
    waves = row.get("waves", [])
    return {"source": relative(path), "batch": batch, "profile": row["profile"], "policy": row["policy"],
            "requested": row.get("requested_policy", row["policy"]), "outcome": row["outcome"],
            "engine_outcome": "blocked" if row.get("defeat_reason") else row["outcome"],
            "allow": row.get("allow"), "hp": row.get("hp"), "basket_hp": row.get("basket_hp"), "cart": row.get("cart"),
            "goal_result": row.get("goal_result"), "leaks": row.get("leaks"), "food": row.get("food_sources"),
            "food_spending": row.get("food_spending"), "opening_food_used": row.get("opening_recruit_cost"),
            "opening_guards": row.get("opening_count"), "ending_food": row.get("end_food"),
            "damaging_wave": max(waves, key=lambda wave: wave.get("leak_damage", 0), default={}).get("wave")
            if any(wave.get("leak_damage") for wave in waves) else None,
            "late_pressure_wave": max(waves, key=lambda wave: wave.get("peak_late_hp", 0), default={}).get("wave"),
            "first_zero_food": next(({"wave": wave["wave"], "period": "before_start"}
                                     for wave in waves if wave.get("food_start") == 0), None),
            "first_below_two_food": next(({"wave": action["wave"], "tick": action["tick"],
                                          "action": action["action"], "food": action["food_after"]}
                                         for action in actions if action.get("food_after", 2) < 2), None),
            "first_harvest": next(({"wave": action["wave"], "tick": action["tick"], "crop": action["detail"]["crop"]}
                                   for action in actions if action["action"] == "harvest"), None),
            "deaths": row.get("deaths"), "first_wounds": row.get("first_wounds"),
            "actions": dict(Counter(action["action"] for action in actions)),
            "recruits": dict(Counter(action["detail"]["actor"] for action in actions if action["action"] == "place")),
            "opening": row.get("opening"), "growth": row.get("growth"), "seconds": row.get("seconds"),
            "sha256": row["sha256"]}


def collect():
    manifest = read(DESTINATION / "manifest.json")
    world = read(DESTINATION / "data/campaign_s7/world.json")
    names = {region["id"]: region["name"] for region in world["regions"]}
    levels = {}
    speeds = enemy_speeds()
    prior = 0
    edited = read(EVIDENCE / "calibration.json")["levels"]
    for entry, payout in zip(manifest["levels"], manifest["progression_payouts"], strict=True):
        path = DESTINATION / entry["path"]
        level = read(path)
        code = entry["id"]
        levels[code] = {"id": code, "name": level["name"], "difficulty": level["difficulty"],
                        "region": names[level["region_id"]], "chapter": level["chapter"],
                        "goal": level["goal"], "boss": level.get("mechanics", {}).get("boss", {}).get("id"),
                        "boss_config": level.get("mechanics", {}).get("boss"),
                        "revision": level["content_revision"], "config": relative(path),
                        "sha256": sha256(path.read_bytes()).hexdigest(), "initial_food": level["initial_food"],
                        "lanes": len(level["recipe"]["variants"][0]["paths"]), "wave_count": len(level["waves"]),
                        "spacing": spacing_summary(level, speeds), "changes": edited.get(code),
                        "prior_income_if_all_cleared": prior, "first_clear_and_chapter": payout,
                        "attempts": [], "baseline": [], "smoke": None}
        prior += payout
    for folder in (EVIDENCE / "gate", DESIGN / "s7-3-campaign/gate"):
        history = folder.parent != EVIDENCE
        for path in sorted(folder.rglob("s7_3_campaign_gate.json")):
            batch = path.relative_to(folder).parts[0]
            if history and batch not in {"review-fixed-1", "review-fixed-2", "review-fixed-3"}:
                continue
            if not history and batch.startswith("pilot"):
                continue
            try:
                rows = read(path)["traces"]
            except (OSError, json.JSONDecodeError):
                continue
            for row in rows:
                level = levels.get(row["level"])
                if level is None:
                    continue
                if history or batch == "baseline":
                    source_file = SOURCE / manifest["levels"][int(level["id"][1:]) - 1]["path"]
                    if row["sha256"] == sha256(source_file.read_bytes()).hexdigest():
                        level["baseline"].append(trace_summary(row, path, batch))
                elif row["sha256"] == level["sha256"]:
                    level["attempts"].append(trace_summary(row, path, batch))
    for path in sorted((EVIDENCE / "gate").rglob("s7_3_review_catalog_test.json")):
        for row in read(path)["stages"]:
            level = levels[row["id"]]
            if row["sha256"] == level["sha256"]:
                level["smoke"] = {**row, "source": relative(path)}
    for level in levels.values():
        attempts = level["attempts"]
        for row in [*attempts, *level["baseline"]]:
            if level["boss_config"] is not None and row["opening"]:
                for wave in row["opening"].get("wave_schedules", []):
                    for enemy in wave["composition"]:
                        if enemy["boss"]:
                            enemy["hp"] = level["boss_config"]["hp"]
        normal = [row for row in attempts if row["profile"] in NORMAL and not row["policy"].endswith("_fixed")]
        winning = next((row for row in normal if row["engine_outcome"] == "victory"), None)
        level["status"] = "正常成长胜利" if winning else "终局待通过" if normal else "待跑终局"
        level["validated_win"] = {"source": winning["source"], "profile": winning["profile"],
                                  "policy": winning["policy"]} if winning else None
    return levels, prior


def table(headers, rows):
    return ("<table><thead><tr>" + "".join(f"<th>{escape(str(cell))}</th>" for cell in headers) + "</tr></thead><tbody>"
            + "".join("<tr>" + "".join(f"<td>{cell}</td>" for cell in row) + "</tr>" for row in rows) + "</tbody></table>")


def link(path, label):
    return f'<a href="{escape(path, quote=True)}">{escape(label)}</a>'


def mark(row):
    if not row:
        return "待测"
    hp = f" · 仓 {row['hp']}" if row["hp"] is not None else ""
    return link(row["source"], {"victory": "胜利", "defeat": "战败", "blocked": "备战或任务未通过"}.get(
        row["engine_outcome"], row["engine_outcome"]) + hp)


def select(rows, predicate):
    return next((row for row in rows if predicate(row)), None)


def html_report(levels, payout, formal_count):
    all_rows = list(levels.values())
    wins = sum(bool(row["validated_win"]) for row in all_rows)
    regions = []
    for name in dict.fromkeys(row["region"] for row in all_rows):
        rows = [row for row in all_rows if row["region"] == name]
        regions.append([escape(name), sum(bool(row["validated_win"]) for row in rows),
                        " / ".join(str(sum(row["difficulty"] == difficult for row in rows))
                                   for difficult in ["easy", "standard", "advanced", "elite", "boss"]),
                        " / ".join(str(sum(row["lanes"] == lane for row in rows)) for lane in range(1, 5))])
    fixed_rows = []
    for number in REPRESENTATIVES:
        level = levels[f"G{number:03}"]
        fixed_rows.append([level["id"], escape(level["difficulty"]), escape(level["goal"]),
                           mark(select(level["baseline"], lambda row: row["policy"] == "mixed_fixed")),
                           mark(select(level["attempts"], lambda row: row["policy"] == "mixed_fixed")),
                           mark(select(level["attempts"], lambda row: row["policy"] == "mixed_strict_fixed")),
                           mark(select(level["attempts"], lambda row: row["profile"] == "C" and row["engine_outcome"] == "victory"
                                       and not row["policy"].endswith("_fixed")) or
                                select(level["attempts"], lambda row: row["profile"] == "C" and row["batch"] == "all"))])
    fixed_bands = []
    for role in ["easy", "standard", "advanced", "elite", "boss"]:
        results = [trace for level in all_rows if level["difficulty"] == role and level["goal"] != "harvest"
                   for trace in level["attempts"] if trace["policy"] == "mixed_strict_fixed"]
        tested = len(results)
        victories = sum(row["engine_outcome"] == "victory" for row in results)
        fixed_bands.append([role, tested, victories, f"{victories / tested:.0%}" if tested else "—"])
    profile_rows = []
    for profile in ["A", "B", "C", "C-field", "C-guard", "C-tools", "D", "E", "F", "G"]:
        results = [row for level in all_rows for row in level["attempts"]
                   if row["profile"] == profile and not row["policy"].endswith("_fixed")]
        profile_rows.append([profile, len(results), sum(row["engine_outcome"] == "victory" for row in results),
                             sum(row["engine_outcome"] == "defeat" for row in results),
                             sum(row["engine_outcome"] == "blocked" for row in results)])
    roster_rows = []
    for policy in ("mixed_low", "mushroom", "longneck", "frontline", "mixed_ranged", "mixed_healing"):
        results = [row for level in all_rows for row in level["attempts"] if row["policy"] == policy and row["batch"] == "rosters"]
        roster_rows.append([POLICIES[policy], len(results), sum(row["engine_outcome"] == "victory" for row in results),
                            sum(len(row["deaths"] or {}) for row in results)])
    crop_names = {"mixed_leafy": "叶菜", "mixed_daikon": "白萝卜", "mixed_edamame": "毛豆", "mixed_emergency": "先叶菜，随后轮种"}
    crop_rows = [[crop_names[row["policy"]], row["food"]["harvest"], mark(row)]
                 for row in levels["G099"]["attempts"] if row["batch"] == "crop-timing"]
    stage_rows, economy, tactics = [], [], []
    for level in all_rows:
        code = level["id"]
        trace = select(level["attempts"], lambda row: row["profile"] in NORMAL and row["engine_outcome"] == "victory"
                       and not row["policy"].endswith("_fixed"))
        stage_rows.append([code, link(level["config"], str(level["revision"])), escape(level["name"]),
                           escape(level["region"]), level["lanes"], level["initial_food"],
                           escape(level["status"]), mark(trace)])
        if trace and int(code[1:]) in REPRESENTATIVES:
            crop = trace["first_harvest"] or {}
            pressure = trace["first_zero_food"] or {}
            tactics.append([code, trace["opening_guards"], trace["opening_food_used"], trace["food"]["harvest"],
                            trace["food"]["net_farming"], len(trace["deaths"]), trace["damaging_wave"] or "—",
                            pressure.get("wave", "—"), crop.get("wave", "—"), escape(str(trace["recruits"]))])
        if code in MILESTONES:
            receipt = trace.get("growth", {}) if trace else {}
            economy.append([code, f"{level['prior_income_if_all_cleared']:,}", receipt.get("spent", "待测"),
                            receipt.get("remaining", "待测"), mark(trace)])
    images = []
    for name, label in (("01-doorstep.png", "入仓前"), ("02-through-door.png", "入仓中"), ("03-inside.png", "入仓后")):
        path = EVIDENCE / "escort-native" / name
        if path.exists():
            images.append(f'<figure><img src="{relative(path)}" alt="{label}"><figcaption>{label}</figcaption></figure>')
    docs = {"人工试玩": "S7-3A-人工试玩及工作台说明.md", "工程回归": "S7-3A-存档奖励与工程回归报告.md",
            "逐关原始索引": "S7-3A-逐关难度与经营对照数据.json"}
    qa_path = EVIDENCE / "formal-entry-qa/s7_3a_independent_qa.json"
    qa_text = "隔离接入夹具待运行。"
    if qa_path.exists():
        qa = read(qa_path)
        counts = qa.get("special", {})
        same_world = qa.get("world_sha256", "").lower() == read(EVIDENCE / "calibration.json")["world_sha256"]
        errors = qa_path.with_suffix(".engine.log").read_text(encoding="utf-8", errors="replace")
        engine_result = "存在引擎错误，整项待复验" if "SCRIPT ERROR" in errors else "引擎日志无脚本错误"
        qa_text = (f"{'当前候选' if same_world else '前次候选'}隔离正式目录夹具运行 {qa['assertions']} 条断言，"
                   f"{len(qa['failures'])} 条失败，{engine_result}。从旧版 G100 通关档打开 G101；"
                   f"夹具检查 {counts.get('wallet', {}).get('first_victories', 0)} 个新关首通、章末、重玩与读档去重，"
                   f"以及 G067 旧快照和编辑器 {counts.get('editor', {}).get('rows', 0)} 关入口。"
                   f"{link(relative(qa_path), '隔离夹具结果')}")
    return f'''<!doctype html><html lang="zh-CN"><meta charset="utf-8"><meta name="viewport" content="width=device-width"><title>S7-3A 主线 300 关综合审阅</title>
<style>body{{max-width:1350px;margin:2rem auto;padding:0 1rem;color:#302719;background:#f6f0e3;font:16px/1.6 system-ui,sans-serif}} section{{background:#fffaf0;padding:1rem 1.5rem;margin:1rem 0;border:1px solid #decfb2;border-radius:12px;overflow:auto}} h1,h2{{color:#294731}} table{{width:100%;border-collapse:collapse;font-size:.9rem}} td,th{{padding:.36rem .55rem;border-bottom:1px solid #e4dccb;text-align:left}} th{{background:#e1ebd8}} a{{color:#28563d}} figure{{display:inline-block;margin:.5rem 1%;max-width:30%;vertical-align:top}} img{{max-width:100%;height:auto}} input{{margin:.5rem 0;padding:.6rem;font:inherit}} @media(max-width:700px){{figure{{max-width:95%}}}}</style>
<h1>S7-3A 主线 300 关综合审阅</h1><p>正常成长胜利证据 {wins}/300。当前正式目录 {formal_count} 关。脚本结果用于比较策略与定位风险，主观难度由人工试玩确认。</p>
<nav>{' · '.join(link(path, label) for label, path in docs.items())}</nav>
<section><h2>六区难度与路线</h2>{table(['区域','正常成长胜利','轻松 / 常规 / 进阶 / 精英 / 首领','1 / 2 / 3 / 4 路'], regions)}</section>
<section><h2>固定开局与经营对照</h2><p>原 S7-3 八关使用当时的开局后必选改良流程。S7-3A 的历史打法列沿用该口径，严格固定列跳过改良。订单的失败需要结合战斗漏怪和交货记录判读，比例表排除了收获关。</p>{table(['难度','严格固定样本','胜利','比例'], fixed_bands)}{table(['关卡','难度','目标','原 S7-3 固定','S7-3A 同口径','S7-3A 严格固定','正常经营 C'], fixed_rows)}</section>
<section><h2>成长档案与真实终局</h2>{table(['档案','实测局次','胜利','战败','策略卡住'], profile_rows)}</section>
<section><h2>经营、阵容和压力</h2><p>缺粮统计取实际开波余粮为零的首波。最高末段敌人压力和守卫有效伤害、控制时间、过量伤害见对应轨迹。粮食净收益扣除实际播种消费。</p>{table(['关卡','开局守卫','开局招募用粮','收粮','种植净粮','阵亡','失血最重波','首次开波零粮','首收波','守卫招募'], tactics)}</section>
<section><h2>G099 低养成作物周转</h2><p>四条轨迹使用 F 档，均从同一开局收取成熟白萝卜。表内作物指后续播种策略。</p>{table(['播种策略','收粮总计','终局'], crop_rows)}</section>
<section><h2>操作与阵容对照</h2>{table(['策略','实测局次','胜利','阵亡数'], roster_rows)}</section>
<section><h2>区域首领与金币</h2><p>300 关首通与章奖账面合计 {payout:,} 金币。下列关前累计收入假设所有前关完成。轨迹列提供实际使用的预算购买记录。</p>{table(['首领关','关前累计首通与章奖','档案实购','剩余金币','正常成长结果'], economy)}</section>
<section><h2>推车入仓</h2><p>分段护送末站脚本夹具，镜头保持正式战场视图。</p>{''.join(images) or '<p>原生截图待采。</p>'}</section>
<section><h2>旧档与奖励去重</h2><p>{qa_text}</p></section>
<section><h2>推荐试玩</h2>{table(['关卡','配置修订','成长档'], [[f'G{number:03}', levels[f'G{number:03}']['revision'], profile] for number, profile in RECOMMENDED.items()])}</section>
<section><h2>逐关证据</h2><label>筛选关卡 <input id="search" type="search" placeholder="G225、区域或状态"></label><div id="stages">{table(['关卡','修订','名称','区域','路线','基础粮','验收状态','经营轨迹'], stage_rows)}</div></section>
<section><h2>待确认</h2><p>中后期常规守仓的严格固定开局仍高于设计参考，晚期成长门槛和阵容差异需要人工验收。资产许可仍有四项待复核。具体判定见 {link('S7-3A-主线300关难度校准与正式接入报告.md', '实施报告')}。</p></section>
<script>document.querySelector('#search').addEventListener('input', e => {{const q=e.target.value.trim().toLowerCase(); document.querySelectorAll('#stages tbody tr').forEach(r => r.hidden=!r.textContent.toLowerCase().includes(q));}})</script></html>'''


def main():
    levels, payout = collect()
    formal = read(GAME / "data/campaign_s7/world.json")
    formal_count = sum(len(chapter["levels"]) for region in formal["regions"] for chapter in region["chapters"])
    write_json(DESIGN / "S7-3A-逐关难度与经营对照数据.json", {"revision": "S7-3A", "levels": list(levels.values()),
               "normal_growth_wins": sum(bool(row["validated_win"]) for row in levels.values()),
               "formal_stage_count": formal_count, "first_clear_and_chapter_total": payout,
               "historical_fixed_sample": BEFORE_SAMPLE})
    (DESIGN / "S7-3A-主线300关综合审阅.html").write_text(html_report(levels, payout, formal_count), encoding="utf-8")


if __name__ == "__main__":
    main()
