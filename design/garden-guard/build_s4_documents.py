"""S4 document authoring and proposal checks. Never edits the game or approval policy."""
from pathlib import Path
import argparse
import hashlib
import json
import os
import re

ROOT = Path(__file__).resolve().parent
WORK = ROOT.parents[1]
DOC = ROOT / "S4-完整设计与开发文档.md"
PLAN = ROOT / "s4_plan.json"
SNAPSHOT = ROOT / "s4_s3_snapshot.json"


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def runtime_hashes():
    result = {}
    for folder in (WORK / "game", WORK / "tools", WORK / "research/garden-guard"):
        for parent, dirs, files in os.walk(folder, followlinks=False):
            dirs[:] = [x for x in dirs if x not in (".godot", "__pycache__")
                       and not (folder == WORK / "research/garden-guard" and x == "s3")]
            for name in files:
                f = Path(parent) / name
                if f.suffix in (".import", ".pyc"):
                    continue
                result[f.relative_to(WORK).as_posix()] = sha(f)
    return result


def capture():
    if SNAPSHOT.exists():
        raise SystemExit("S3 document input snapshot already exists; never overwrite it to bypass a mismatch.")
    data = json.loads((WORK / "game/data/content.json").read_text(encoding="utf8"))
    if data.get("status") != "implemented_s3":
        raise SystemExit("Capture requires the actual implemented S3 working tree, not an assumed Git HEAD.")
    snapshot = {"kind": "frozen_design_input_not_an_asset_approval", "captured_date": "2026-11-12",
                "source": "Actual S3 working tree, including uncommitted files", "content": data,
                "runtime_files": runtime_hashes(),
                "counts": {"images": 110, "png": 68, "svg": 42, "actors": 9,
                           "effects": 2, "clips": 39, "frames": 115, "wav": 15}}
    SNAPSHOT.write_text(json.dumps(snapshot, ensure_ascii=False, indent=2) + "\n", encoding="utf8")
    print("Captured read-only S3 design input; no runtime/approval file changed.")


def validate(p):
    snapshot = json.loads(SNAPSHOT.read_text(encoding="utf8"))
    checks = []
    def check(name, condition):
        checks.append({"check": name, "passed": bool(condition)})
        if not condition:
            raise ValueError(name)
    check("planning state and frozen input", p["status"] == "proposed_document_only" and p["snapshot_sha256"] == sha(SNAPSHOT))
    check("speed button exact cycle", p["speed"]["cycle"] == [1, 1.5, 2, 3] and p["speed"]["first_click"] == 1.5)
    check("20Hz and separate desktop clock", p["speed"]["simulation_hz"] == 20 and p["speed"]["desktop_multiplier"] == 1)
    check("12 talents / 3 free / 2 equipped", len(p["talents"]) == 12 and sum(t["cost"] == 0 for t in p["talents"]) == 3 and p["talent_system"]["equip_limit"] == 2)
    ids = {t["id"] for t in p["talents"]}
    check("finite talent points and parent references", len(p["talent_system"]["point_sources"]) == 9 and sum(t["cost"] for t in p["talents"]) == 9 and all(t["parent"] is None or t["parent"] in ids for t in p["talents"]))
    check("6 exclusive forms and 1 fallback", len(p["forms"]) == 6 and len(p["form_fallbacks"]) == 1 and p["form_system"]["slots"] == 1)
    check("3 new enemy families / 4 new definitions", len(p["enemy_families_added"]) == 3 and len(p["enemy_definitions_added"]) == 4 and p["expected"]["enemy_definitions"] == 8)
    check("non-recursive slime children", p["enemy_definitions_added"][-1]["can_split"] is False and p["enemy_rules"]["child_spawn_delay_ticks"] == 1)
    check("2 shared commands / 2 baseline charges", len(p["commands"]) == 2 and p["command_system"]["charges"] == 2)
    levels = p["levels"]
    check("12 missions / 57 authored base waves", len(levels) == 12 and sum(len(l["waves"]) for l in levels) == 57)
    enemies = {e["id"] for e in snapshot["content"]["enemies"] + p["enemy_definitions_added"]}
    maps = {m["id"] for m in snapshot["content"]["maps"]}
    for l in levels:
        assert l["map"] in maps
        for w in l["waves"]:
            times = [s["at_tick"] for s in w["spawns"]]
            assert times == sorted(times)
            assert all(s["enemy"] in enemies and s["lane"] in (0, 1) and isinstance(s["at_tick"], int) and s["at_tick"] >= 0 for s in w["spawns"])
    check("all authored queues closed and sorted", True)
    check("new enemy introductions have fixed waves", all(any(s["enemy"] == enemy for s in next(l for l in levels if l["id"] == mission)["waves"][wave - 1]["spawns"]) for mission, wave, enemy in p["enemy_introductions"]))
    check("3 optional modifiers / 3 seedling objectives", len(p["modifiers"]) == 3 and len(p["seedling_system"]["missions"]) == 3)
    check("main layout and roster unchanged", len(snapshot["content"]["guardians"]) == 6 and [len(m["pads"]) for m in snapshot["content"]["maps"]] == [6, 8, 10])
    check("one plot / 3 material capacities / no offline growth", p["camp"]["plots"] == 1 and set(p["camp"]["material_caps"].values()) == {3} and not p["camp"]["offline_progress"])
    wishes = p["wishes"]
    check("18 wishes / 3 per companion", len(wishes) == 18 and all(sum(w["actor"] == a for w in wishes) == 3 for a in p["camp"]["companions"]))
    wish_ids = {w["id"] for w in wishes}
    materials = set(p["camp"]["material_caps"])
    for w in wishes:
        assert w["parent"] is None or w["parent"] in wish_ids
        assert set(w["materials"]) <= materials and all(0 < n <= 3 for n in w["materials"].values())
        assert w["action"] in ("pet", "feed", "water", "visitor")
    check("wish prerequisites, ingredients and actions closed", True)
    check("6 visitor records with no expiry", len(p["visitors"]) == 6 and p["camp"]["visitor_expiry"] is None)
    check("6 photos / 6 hangings / 6 themes", {kind: sum(w["reward_kind"] == kind for w in wishes) for kind in ("photo", "hanging", "theme")} == {"photo": 6, "hanging": 6, "theme": 6})
    check("3 preset slots / 3 report history entries", p["presets"]["slots"] == 3 and p["reports"]["history_limit"] == 3)
    assets = p["images_added"]
    check("78 new images / 31 PNG / 47 SVG", len(assets) == 78 and sum(a["target"].endswith(".png") for a in assets) == 31 and sum(a["target"].endswith(".svg") for a in assets) == 47)
    aliases = {a["id"] for a in assets}
    check("unique aliases and target paths", len(aliases) == len({a["target"] for a in assets}) == 78)
    check("all new art explicitly not produced", all(a["status"] == "required_not_created" and a["sha256"] is None for a in assets))
    check("all wish rewards have declared art", all(w["reward_alias"] in aliases for w in wishes))
    check("new enemy portrait and clip bindings declared", all(a["portrait_alias"] in aliases and all(c["source_alias"] in aliases for c in a["clips"]) for a in p["actors_added"]))
    by_alias = {a["id"]: a for a in assets}
    clips = [c for a in p["actors_added"] for c in a["clips"]]
    check("17 new enemy clips / 62 frames", len(clips) == 17 and sum(c["frames"] for c in clips) == 62)
    for c in clips + p["effects_added"]:
        a = by_alias[c["source_alias"]]
        assert a["canvas"] == [128 * c["frames"], 128]
    check("new actor and effect grids match canvases", True)
    check("19 resources / 61 clips / 197 frames", 11 + len(p["actors_added"]) + len(p["effects_added"]) == 19 and 39 + len(clips) + len(p["effects_added"]) == 61 and 115 + sum(c["frames"] for c in clips + p["effects_added"]) == 197)
    check("188 total images /22 WAV", 110 + len(assets) == 188 and 15 + len(p["audio_added"]) == 22)
    md = DOC.read_text(encoding="utf8")
    check("all asset paths are documented", all(a["target"] in md for a in assets))
    check("all wishes and forms documented", all(w["id"] in md for w in wishes) and all(f["id"] in md for f in p["forms"]))
    check("full delivery has no prototype acceptance gate", "完整S4交付" in md and "不设置小试玩版交付" in md)
    check("no unexpanded appendix marker", "<!-- S4_APPENDIX -->" not in md)
    live_match = runtime_hashes() == snapshot["runtime_files"]
    report = {"version": p["version"], "date": p["date"], "passed": len(checks), "failed": 0, "checks": checks,
              "current_s3_tree_matches_snapshot": live_match,
              "scope": "Document and proposed data only; not art, game balance, Windows behavior or S4 acceptance."}
    (ROOT / "validation").mkdir(exist_ok=True)
    (ROOT / "validation/s4_plan_checks.json").write_text(json.dumps(report, ensure_ascii=False, indent=2) + "\n", encoding="utf8")
    print(json.dumps({"passed": len(checks), "failed": 0, "current_s3_tree_matches_snapshot": live_match}))


def appendix(p):
    out = ["## 附录 A 天赋、改造与敌人数据", "", "以下与s4_plan.json同源；数值为首测值，尚未做S4游戏验证。"]
    for t in p["talents"]:
        out += ["", f"- {t['id']}／{t['name']}：{t['branch']}分支，解锁花费{t['cost']}点，前置{t['parent'] or '无'}。{t['effect']}。"]
    out += ["", "### A.1 六种互斥改造", ""]
    for f in p["forms"]:
        out += [f"- {f['id']}／{f['name']}（{f['actor']}）：{f['effect']}。"]
    for e in p["enemy_definitions_added"]:
        out += ["", f"- {e['id']}／{e['name']}：基础生命{e['hp']}、速度{e['speed']}、攻击{e['damage']}、间隔{e['interval_ticks']}逻辑帧、漏菜{e['leak']}。{e['rule']}。"]
    out += ["", "## 附录 B 十二关队列与变体", "", "完整57波逐只出场表存于s4_plan.json的levels；不在运行时临时猜队列。变体按正文确定规则从基准队列派生，开战预告展示派生后的真实队列。"]
    old = {"slime", "armadillo", "shell_slime", "roller"}
    for l in p["levels"]:
        out += ["", f"### {l['id']} {l['name']}", "", f"{l['map']}，{len(l['waves'])}波，上限{l['team_cap']}人，生命倍率{l['hp_multiplier']}。"]
        for i, w in enumerate(l["waves"]):
            special = [f"{s['enemy']}／路{s['lane']}／{s['at_tick'] / 20:g}秒" for s in w["spawns"] if s["enemy"] not in old]
            out += [f"- 第{i+1}波共{len(w['spawns'])}个预定来客，新行为：{'；'.join(special) if special else '无'}。分裂子体不计入预定来客数。"]
    out += ["", "## 附录 C 十八条心愿与六位访客", "", "亲密阶段仅推进收藏和故事；正文规定的交付与互动都完成后，用户主动领取一次奖励。"]
    for w in p["wishes"]:
        mats = "、".join(f"{k}×{v}" for k, v in w["materials"].items())
        out += ["", f"### {w['id']} {w['title']}", "", f"伙伴{w['actor']}，前置{w['parent'] or '无'}；材料{mats}，互动{w['action']}一次；奖励{w['reward_alias']}（{w['reward_kind']}）。",
                f"心愿：{w['request']}", f"完成故事：{w['story']}"]
    for v in p["visitors"]:
        out += ["", f"- {v['id']}／{v['name']}：{v['story']}。可打招呼、赠送{v['gift_material']}一份或请它下次再来；{v['reply']}。"]
    out += ["", "## 附录 D 七十八项新增图像与七个音效", "", "全部标为required_not_created；以下是正式成品要求，不是已生成文件。原110图和15 WAV不改写。角色源画布128×128，横条从左到右；无预览APNG或烘焙文字。"]
    for a in p["images_added"]:
        out += ["", f"- {a['id']}：{a['canvas'][0]}×{a['canvas'][1]}。{a['brief']}。", f"目标：{a['target']}"]
    out += ["", "### D.1 动画调用资源", ""]
    for a in p["actors_added"]:
        clips = "；".join(f"{c['name']}→{c['source_alias']}，{c['frames']}格／{c['fps']}FPS／{'循环' if c['loop'] else '单次'}" for c in a["clips"])
        out += [f"- {a['resource']}：{clips}。"]
    for f in p["effects_added"]:
        out += [f"- {f['resource']}：play→{f['source_alias']}，四格128×128、12FPS、单次。"]
    out += ["", "### D.2 七个原创短音效", ""]
    for a in p["audio_added"]:
        out += [f"- {a['target']}：{a['use']}。保留原音高，桌边服从静音。"]
    return "\n".join(out) + "\n"


def render(p):
    import build_documents as base
    from reportlab.platypus import Flowable, Paragraph, Preformatted, KeepTogether
    from reportlab.lib import colors
    class Sketch(Flowable):
        def __init__(self, kind):
            super().__init__(); self.kind = kind; self.width = base.WIDTH
            self.height = 120 if kind != "talent" else 160
        def draw(self):
            c = self.canv
            if self.kind == "talent":
                for n, branch in enumerate(("守护", "丰收", "巧匠")):
                    x = n * 171 + 3
                    c.setFont("GGBold", 10); c.setFillColor(colors.HexColor("#795247")); c.drawString(x, 144, branch)
                    for j, t in enumerate(t for t in p["talents"] if t["branch"] == branch):
                        y = 112 - j * 26
                        c.setFillColor(colors.HexColor("#e7efd7" if t["cost"] == 0 else "#f5e5cb")); c.roundRect(x, y, 160, 22, 4, fill=1, stroke=0)
                        c.setFont("GGBody", 9); c.setFillColor(colors.HexColor("#795247")); c.drawString(x + 6, y + 7, t["name"] + (" · 免费" if t["cost"] == 0 else " · 1点"))
                c.setFont("GGBody", 8); c.drawString(4, 5, "首通获得9点，三个基础节点免费；每次出征最多装备2项。示意，非实机。")
                return
            labels = ["1×", "1.5×", "2×", "3×"] if self.kind == "speed" else ["选一个心愿", "一格田照料", "交付与互动", "收藏与故事"]
            details = ["默认 / 循环起点", "首次点击", "再次点击", "再点回到1×"] if self.kind == "speed" else ["目标始终可见", "可选择托管", "满补给也能推进", "无每日或离线惩罚"]
            for i, (label, detail) in enumerate(zip(labels, details)):
                x = i * 129
                c.setFillColor(colors.HexColor("#f5e5cb")); c.roundRect(x, 45, 119, 62, 5, fill=1, stroke=0)
                c.setFillColor(colors.HexColor("#795247")); c.setFont("GGBold", 11); c.drawCentredString(x + 59, 83, label)
                c.setFont("GGBody", 8); c.drawCentredString(x + 59, 62, detail)
                if i < 3: c.drawString(x + 121, 74, "›")
            c.setFont("GGBody", 8); c.drawString(0, 23, "只加快主战斗；桌边、UI、声音音高和保存仍按真实时间。" if self.kind == "speed" else "S4桌边目标循环示意，非已实现界面。")
    flow, lines = [], DOC.read_text(encoding="utf8").splitlines()
    i = 0
    while i < len(lines):
        line = lines[i].strip(); i += 1
        if not line or line.startswith("<!--"): continue
        if line.startswith("# "): flow.append(Paragraph(base.inline(line[2:]), base.S["title"])); continue
        if line.startswith("版本 "): flow.append(Paragraph(base.inline(line), base.S["meta"])); continue
        if line.startswith("## "):
            flow.append(Paragraph(base.inline(line[3:]), base.S["h1"]))
            for prefix, kind in (("## 3 单按钮", "speed"), ("## 4 天赋", "talent"), ("## 11 桌边", "camp")):
                if line.startswith(prefix): flow.append(Sketch(kind))
            continue
        if line.startswith("### "): flow.append(Paragraph(base.inline(line[4:]), base.S["h2"])); continue
        if line.startswith("```"):
            code = []
            while i < len(lines) and not lines[i].strip().startswith("```"): code.append(lines[i]); i += 1
            i += 1; flow.append(Preformatted("\n".join(code), base.S["code"])); continue
        if line.startswith("- "):
            item = Paragraph(base.inline("• " + line[2:]), base.S["bullet"])
            if i < len(lines) and lines[i].strip().startswith("目标："):
                flow.append(KeepTogether([item, Paragraph(base.inline(lines[i].strip()), base.S["body"])])); i += 1
            else: flow.append(item)
            continue
        flow.append(Paragraph(base.inline(line), base.S["body"]))
    output = DOC.with_suffix(".pdf")
    base.PDF(output, "S4 完整设计与开发  S4-PLAN-1.0").build(flow)
    print(output.name, output.stat().st_size)


if __name__ == "__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("--capture-s3", action="store_true")
    cli.add_argument("--check", action="store_true")
    args = cli.parse_args()
    if args.capture_s3:
        capture()
    else:
        p = json.loads(PLAN.read_text(encoding="utf8"))
        if not args.check:
            import build_documents as shared
            fragment = ROOT / "s4_appendix.generated.md"
            fragment.write_text(appendix(p), encoding="utf8")
            shared.inject(DOC, "S4_APPENDIX", fragment)
        validate(p)
        if not args.check:
            render(p)
