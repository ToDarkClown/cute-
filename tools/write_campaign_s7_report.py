import argparse
from collections import Counter
from html import escape
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
DESIGN = ROOT / "design/garden-guard"
CONTENT = ROOT / "game/data/campaign_s7"
EVIDENCE = DESIGN / "s7-1-evidence"
ACTORS = {"bigmouth":"大嘴守卫","healer":"叶帽医师","fog":"雾团守护","mushroom":"蘑菇投手",
          "longneck":"长颈哨兵","bell":"铃铛团子","deepseek":"篮球鸡","claude":"萝卜猫"}
ENEMIES = {"slime":"普通史莱姆","armadillo":"犰狳","shell_slime":"硬壳史莱姆","roller":"滚团",
           "sprout_slime":"分裂芽怪","herb_snail":"草药蜗牛","burrow_mole":"钻地鼹鼠","clover_medic":"苜蓿医师",
           "wind_hare":"风兔","brass_beetle":"铜甲虫","frost_moth":"霜蛾","shell_thrower":"远投壳怪"}
POLICIES = {"mixed":"混合阵容","frontline":"前排与治疗","ranged_control":"远程与群控","longneck":"长颈主力",
            "mushroom":"群攻主力","bigmouth":"大嘴堆叠","mismatched":"缺少克制","bad_positions":"不良站位",
            "mixed_tools":"混合＋技能和设施","mixed_no_farm":"混合＋不种植","mixed_rotation":"混合＋轮种",
            "mixed_tools_available_tree":"混合＋满天赋", "mixed_tools_full_tree":"混合＋满天赋"}


def read(path):
    return json.loads(path.read_text(encoding="utf-8-sig"))


def table(headers, rows):
    header = "".join(f"<th scope='col'>{escape(str(key))}</th>" for key in headers)
    body = "".join("<tr>" + "".join(f"<td>{escape(str(value))}</td>" for value in row) + "</tr>" for row in rows)
    return f"<div class='table'><table><thead><tr>{header}</tr></thead><tbody>{body}</tbody></table></div>"


def deaths(row):
    recorded = row.get("deaths")
    return len(recorded) if isinstance(recorded, dict) else recorded


def stats(report):
    if not report:
        return "<p>运行时属性记录待补。</p>"
    values = report["attributes"]
    fields = ["cost", "damage", "damage_type", "interval_ticks", "radius", "hp", "physical_resist_pct",
              "arcane_resist_pct", "max_targets", "block", "heal", "slow", "push"]
    labels = ["招募粮", "伤害", "伤害类型", "间隔／帧", "射程", "生命", "物抗", "术抗", "目标数", "阻挡", "治疗", "减速", "推距"]
    rows = []
    for key, label in ACTORS.items():
        old = values["legacy"]["stats"][key]
        new = values["authored"]["stats"][key]
        rows.append([label, *(f"{old.get(field, '·')} → {new.get(field, '·')}" for field in fields)])
    result = table(["守卫", *labels], rows)
    result += "<details><summary>自动技能、天赋加成与形态的运行时记录</summary>"
    for key, label in ACTORS.items():
        old = values["legacy"]["stats"][key]
        new = values["authored"]["stats"][key]
        tree = values["authored_with_full_tree"]["stats"][key]
        changed = [(field, new.get(field, "·"), tree.get(field, "·")) for field in fields if new.get(field) != tree.get(field)]
        form_rows = [[name, json.dumps(value["effective"], ensure_ascii=False)] for name, value in values["authored"]["forms"].items() if name.startswith(key + "_")]
        result += f"<h3>{label}</h3><p>{escape(str(old.get('skill', {})))} → {escape(str(new.get('skill', {})))}</p>"
        if changed:
            result += table(["属性", "零天赋", "满天赋"], changed)
        if form_rows:
            result += table(["形态", "实际属性"], form_rows)
    result += "</details><details><summary>正式解析后的怪物属性</summary>"
    fields = ["hp", "speed", "damage", "physical_resist_pct", "arcane_resist_pct", "leak"]
    result += table(["怪物", "生命", "速度", "伤害", "物抗", "术抗", "漏怪伤害"],
                    ([ENEMIES.get(enemy, enemy), *(entry.get(field, "·") for field in fields)]
                     for enemy, entry in values["authored"]["enemies"].items()))
    return result + "</details>"


def map_svg(level):
    def xy(cell):
        return 20 + cell[0] * 22, 20 + cell[1] * 22
    colors = ["#876546", "#607c58", "#88687c", "#9d653e"]
    nodes = ['<rect width="350" height="194" rx="14" fill="#ebe5cc"/>']
    for i, route in enumerate(level["recipe"]["variants"][0]["paths"]):
        points = " ".join(f"{x},{y}" for x, y in map(xy, route))
        nodes.append(f'<polyline points="{points}" stroke="{colors[i]}" fill="none" stroke-width="6" stroke-linejoin="round"/>')
        x, y = xy(route[0])
        nodes.append(f'<circle cx="{x}" cy="{y}" r="6" fill="{colors[i]}"/>')
        x, y = xy(route[-1])
        nodes.append(f'<rect x="{x-6}" y="{y-6}" width="12" height="12" fill="#57422b"/>')
    for x, y in map(xy, level["recipe"]["pad_cells"]):
        nodes.append(f'<circle cx="{x}" cy="{y}" r="4" fill="#3f693e"/>')
    for x, y in map(xy, level["recipe"].get("facility_cells", [])):
        nodes.append(f'<circle cx="{x}" cy="{y}" r="7" fill="#efc364" stroke="#57422b"/>')
    return '<svg viewBox="0 0 350 194" role="img" aria-label="路线、守位与设施">' + "".join(nodes) + "</svg>"


def sample(level, report):
    waves = []
    for wave in level["waves"]:
        groups = Counter((row["lane"], row["enemy"]) for row in wave["spawns"])
        composition = " · ".join(f"{lane + 1}路 {ENEMIES.get(enemy, enemy)}×{count}"
                                 for (lane, enemy), count in sorted(groups.items()))
        timing = " | ".join(f"{spawn['at_tick']/20:g}s {spawn['lane']+1}路 {ENEMIES.get(spawn['enemy'], spawn['enemy'])}" for spawn in wave["spawns"])
        waves.append([wave["wave"], wave["name"], wave.get("threat_budget", "·"), composition, timing])
    trials = [] if not report else [row for row in report["traces"] if row["level"] == level["id"]]
    rows = []
    for row in trials:
        outcome = {"victory":"通关", "defeat":"失败", "invalid":"测试异常", "ineligible":"阵容未解锁", "unavailable":"阵容未解锁", "not_applicable":"阵容未解锁"}.get(row["outcome"], row["outcome"])
        peaks = [wave.get("peak_late_hp", 0) for wave in row.get("waves", [])]
        time_seconds = sum(wave["seconds"] for wave in row.get("waves", []))
        rows.append([POLICIES.get(row["policy"], row["policy"]), outcome, row.get("hp", "·"),
                     "/".join(map(str, row.get("basket_hp", []))) or "·", row.get("leaks", "·"),
                     deaths(row) if deaths(row) is not None else "·", row.get("alive", "·"),
                     f"{time_seconds:.1f}" if peaks else "·", row.get("operations", "·"),
                     row.get("food_gained", "·"), row.get("food_spent", "·"),
                     len(row.get("tools", [])), len(row.get("facilities", [])),
                     f"{max(peaks):.1f}" if peaks else "·"])
    return (f'<article id="{level["id"]}"><h3>{escape(level["id"])} {escape(level["name"])}</h3>'
            f'<p>{escape(level["design_intent"])} · 初粮 {level["initial_food"]} · 上场 {level["team_cap"]} · 模拟已通关 {level["sample_after"]} 关</p>'
            f'<div class="map">{map_svg(level)}</div><details open><summary>编队与出场</summary>'
            + table(["波", "用途", "威胁预算", "各路编成", "出场时间线"], waves)
            + '</details><details open><summary>阵容实测</summary>'
            + (table(["阵容", "结果", "仓库", "双筐", "漏怪", "阵亡", "存活", "战斗秒", "操作", "粮收入", "粮支出",
                     "技能施放", "设施触发", "压力峰值"], rows) if rows else "<p>暂无本轮运行数据。</p>")
            + '</details></article>')


def performance(report):
    if not report or not report.get("complete"):
        return ""
    counts = Counter(row["outcome"] for row in report["traces"])
    eligibility = counts["not_applicable"] + counts["unavailable"]
    rows = []
    for level_id in sorted({row["level"] for row in report["traces"]}):
        traces = {row["policy"]: row for row in report["traces"] if row["level"] == level_id}
        mixed = traces["mixed"]
        for name in ("longneck", "mismatched", "bad_positions", "mixed_no_farm", "mixed_tools"):
            case = traces.get(name, {})
            if "leaks" not in case or "leaks" not in mixed:
                continue
            peak = max((wave["peak_late_hp"] for wave in case["waves"]), default=0)
            baseline_peak = max((wave["peak_late_hp"] for wave in mixed["waves"]), default=0)
            rows.append([level_id, POLICIES[name], f'{case["leaks"]-mixed["leaks"]:+d}',
                         f'{deaths(case)-deaths(mixed):+d}', f"{peak - baseline_peak:+.2f}"])
    return (f"<p>{counts['victory']} 条通关、{counts['defeat']} 条失败，{eligibility} 条因阵容尚未解锁而跳过。"
            "下表以同关的混合阵容为基准展示差值。</p>"
            + table(["样板", "阵容", "漏怪变化", "阵亡变化", "压力峰值变化"], rows))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--strategy", type=Path, default=EVIDENCE / "strategy.json")
    args = parser.parse_args()
    strategy = read(args.strategy) if args.strategy.exists() else None
    progression = read(CONTENT / "progression.json")
    names = [("G001 开局", actor) for actor in progression["initial"]]
    names += [(gate + " 首通", actor) for actor, gate in progression["recruit_after"].items()]
    trial_note = ("已记录 " + str(len(strategy["traces"])) + " 条阵容轨迹。" if strategy else "等待策略测试。")
    screenshot_labels = {
        "campaign_M01": "G001 · 初春草甸",
        "campaign_M02": "G031 · 金色麦田",
        "campaign_M03": "G066 · 林间湿地",
        "retry_M03": "G066 · 原路重试",
        "skin_M03": "G066 · 装备商城粮仓",
        "reload_M03": "G066 · 重载装扮",
    }
    screenshots = ""
    for filename, label in screenshot_labels.items():
        if (EVIDENCE / "themes" / (filename + ".png")).exists():
            screenshots += f'<figure><img src="s7-1-evidence/themes/{filename}.png" loading="lazy" alt="{label}"><figcaption>{label}</figcaption></figure>'
    levels = [read(path) for path in sorted((CONTENT / "samples").glob("g*.json"))]
    samples = "".join(sample(level, strategy) for level in levels)
    sample_links = "".join(f'<a href="#{level["id"]}">{level["id"]} {escape(level["name"])}</a>' for level in levels)
    output = f"""<!DOCTYPE html>
<html lang="zh-CN">
<head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>S7-1 主线塔防验收</title>
<style>
:root{{color-scheme:light;background:#f4f0e4;color:#282820;font:16px/1.55 system-ui,"Microsoft YaHei",sans-serif}}
body{{margin:0 auto;max-width:1240px;padding:32px clamp(18px,5vw,64px)}}
header{{border-bottom:4px solid #617951;padding:24px 0}}h1{{font-size:clamp(28px,5vw,52px);margin:.15em 0}}
h2{{font-size:1.7rem;margin-top:48px}}h3{{font-size:1.2rem}}nav{{display:flex;flex-wrap:wrap;gap:18px;margin:16px 0}}
a{{color:#305934;text-underline-offset:4px}}.table{{overflow:auto;margin:14px 0}}
table{{width:100%;border-collapse:collapse;background:#fffdf4}}th,td{{border-bottom:1px solid #dfd7c3;padding:9px 11px;text-align:left;vertical-align:top}}th{{background:#e2ead8}}
.grid{{display:grid;grid-template-columns:repeat(auto-fit,minmax(260px,1fr));gap:14px}}figure{{margin:0;background:#fffdf4;border-radius:10px;overflow:hidden}}img{{width:100%;display:block}}figcaption{{padding:8px 12px}}
article{{border:1px solid #dcd4bd;border-radius:16px;background:#fffdf4;margin:16px 0;padding:12px 18px}}.map{{max-width:420px}}summary{{cursor:pointer;font-weight:650;padding:8px 0}}td:first-child{{font-weight:600}}
</style></head>
<body><header><h1>S7-1 主线塔防验收</h1><p>{trial_note} 自动模拟结果只描述本次可复现打法。</p>
<nav><a href="#guards">守卫实测属性</a><a href="#progression">解锁</a><a href="#themes">正式地图主题</a><a href="#samples">样板关与阵容</a></nav></header>
<main><section id="guards"><h2>守卫实测属性</h2>{stats(strategy)}</section>
<section id="progression"><h2>主线招募</h2>{table(["节点", "守卫"], ((gate, ACTORS[actor]) for gate, actor in names))}</section>
<section id="themes"><h2>正式地图主题</h2><div class="grid">{screenshots}</div></section>
<section id="samples"><h2>样板关与阵容</h2><p>地图来自样板 JSON 的固定路线。黄点为设施，绿点为守位。双筐关以各筐生命衡量防守结果。压力峰值统计每条道路最后 260 像素内未被阻挡的敌人，对其剩余生命按接近出口的程度加权。</p>
<nav aria-label="样板关">{sample_links}</nav>
<p><a href="s7-1-evidence/strategy.json">逐波原始数据、守卫贡献和操作账本</a> · <a href="validation/s7-campaign/strategy-calibration-cost-only.json">仅调整招募粮的校准对照</a></p>{samples}
<h2>阵容压力对照</h2>{performance(strategy)}</section></main></body></html>
"""
    (DESIGN / "S7-1-主线塔防审阅.html").write_text(output, encoding="utf-8")


if __name__ == "__main__":
    main()
