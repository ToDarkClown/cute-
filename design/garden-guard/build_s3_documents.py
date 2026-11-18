"""Build S3 planning data and its document, never game art or an approval policy."""
from pathlib import Path
import argparse
import hashlib
import json
import math
import re

ROOT = Path(__file__).resolve().parent
WORK = ROOT.parents[1]
DOCUMENT = ROOT / "S3-扩展设计与素材制作文档.md"
PLAN = ROOT / "s3_plan.json"
BASE_FILES = ["game/data/content.json", "research/garden-guard/catalog_garden_guard_full.json",
              "research/garden-guard/generated_art_manifest_full.json", "tools/policy_garden_guard_full.json"]


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()

def baseline_path(relative):
    """After implementation the original S2 content lives in its frozen snapshot."""
    frozen = WORK / "game/data/s2_frozen/content.json"
    return frozen if relative == BASE_FILES[0] and frozen.is_file() else WORK / relative


def build_plan():
    base = json.loads(baseline_path(BASE_FILES[0]).read_text(encoding="utf8"))
    maps = []
    additions = {"M01": [[230, 180], [120, 465]], "M02": [[460, 185], [330, 495]],
                 "M03": [[130, 175], [130, 365], [530, 125], [530, 415]]}
    for m in base["maps"]:
        maps.append({"id": m["id"], "paths": m["paths"], "original_pad_count": len(m["pads"]),
                     "pads": m["pads"] + additions[m["id"]], "team_cap": 4 if m["id"] == "M01" else 5,
                     "facility_path_fraction": [0.60, 0.60] if m["id"] == "M01" else [0.12, 0.12] if m["id"] == "M02" else [0.25, 0.25]})
    guardians = [
        {"id": "mushroom", "name": "蘑菇投手", "unlock_after": "L02", "cost": 5, "hp": 18,
         "damage": 4, "interval_ticks": 40, "radius": 240, "splash_radius": 72, "max_targets": 4, "block": 0},
        {"id": "bell", "name": "铃铛团子", "unlock_after": "L04", "cost": 3, "hp": 16,
         "damage": 0, "pulse_ticks": 60, "buff_ticks": 60, "radius": 200,
         "max_targets": 3, "interval_multiplier": 0.8, "block": 0},
    ]
    upgrades = [
        {"id": "s3_spore_power", "target": "mushroom", "stat": "damage", "amount": 1},
        {"id": "s3_spore_area", "target": "mushroom", "stat": "splash_radius", "amount": 18},
        {"id": "s3_bell_range", "target": "bell", "stat": "radius", "amount": 30},
        {"id": "s3_bell_group", "target": "bell", "stat": "max_targets", "amount": 1},
    ]
    facilities = [
        {"id": "root_trap", "name": "缠脚草环", "cost": 2, "radius": 70, "max_targets": 4,
         "slow": 0.35, "duration_ticks": 60, "damage": 0},
        {"id": "pod_trap", "name": "豆荚陷阱", "cost": 3, "radius": 70, "damage": 8},
    ]
    challenges = []
    specs = [
        ("C01", "孢子小试", "M01", "L03", [8, 10, 12, 14], ["slime", "slime", "armadillo"], 4, 1.05),
        ("C02", "两路合拍", "M02", "L06", [10, 12, 14, 16], ["armadillo", "roller", "slime", "shell_slime"], 5, 1.20),
        ("C03", "四席守夜", "M03", "L09", [12, 14, 16, 18], ["shell_slime", "roller", "armadillo", "slime"], 4, 1.30),
    ]
    for ident, name, map_id, unlock, counts, types, cap, hp_scale in specs:
        waves = []
        for w, count in enumerate(counts):
            spawns = []
            for i in range(count):
                # Two-visitor clusters; deterministic and all actual rows materialized.
                tick = (i // 2) * (80 if ident == "C01" else 70 if ident == "C02" else 64) + (i % 2) * 8
                lane = (i // 2 + w) % 2 if ident != "C03" else (i + w) % 2
                spawns.append({"enemy": types[(i + w) % len(types)], "lane": lane, "at_tick": tick})
            waves.append({"index": w + 1, "spawns": spawns})
        challenges.append({"id": ident, "name": name, "map": map_id, "unlock_after": unlock,
                           "team_cap": cap, "initial_food": 4, "granary_hp": 10,
                           "hp_multiplier": hp_scale, "badge": "s3_badge_" + ident.lower(), "waves": waves})
    assets, actors = [], []

    def image(ident, rel, canvas, brief, method="imagegen", frames=1, cell=None):
        assets.append({"id": ident, "target": "res://assets/garden_guard_s3/" + rel,
                       "canvas": canvas, "brief": brief, "method": method,
                       "frames": frames, "cell": cell, "status": "required_not_created", "sha256": None})

    for g in guardians:
        clips = []
        for action, frames, fps, loop in [("idle", 4, 4, True), ("attack", 6, 8, False),
                                           ("hurt", 2, 8, False), ("celebrate", 4, 6, False)]:
            ident = f"s3_{g['id']}_{action}"
            image(ident, f"actors/{g['id']}/{action}.png", [128 * frames, 128],
                  f"{g['name']} {action}；透明横条，固定造型与脚底，不把镜像计为新动作", frames=frames, cell=[128, 128])
            clips.append({"name": action, "source_alias": ident, "frames": frames, "cell": [128, 128], "fps": fps, "loop": loop,
                          "pose_ticks": 0 if loop else math.ceil(frames / fps * 20)})
        image(f"s3_{g['id']}_portrait", f"actors/{g['id']}/portrait.png", [96, 96], f"{g['name']}头像，与动作同一角色")
        actors.append({"id": g["id"], "resource": f"res://assets/animations/garden_guard/s3/{g['id']}.tres", "clips": clips})
    image("s3_spore_projectile", "fx/spore_projectile.png", [64, 64], "一颗柔和浅粉孢子，飞行轨迹仅负责表现")
    image("s3_spore_burst", "fx/spore_burst.png", [512, 128], "四格孢子散开；只表达一次已结算范围攻击", frames=4, cell=[128, 128])
    image("s3_bell_wave", "fx/bell_wave.png", [512, 128], "四格浅金音波，透明柔边，无伤害含义", frames=4, cell=[128, 128])
    image("s3_haste_mark", "fx/haste_mark.png", [32, 32], "短时加速标记，与护甲、减速清晰区分")
    for ident, rel, canvas, brief in [
        ("s3_splash_icon", "ui/splash_icon.svg", [32, 32], "范围攻击图标"),
        ("s3_haste_icon", "ui/haste_icon.svg", [32, 32], "节拍辅助图标"),
        ("s3_root_ready", "facilities/root_ready.svg", [96, 64], "缠脚草环待触发"),
        ("s3_root_used", "facilities/root_used.svg", [96, 64], "草环已经展开，不可再次触发"),
        ("s3_pod_ready", "facilities/pod_ready.svg", [96, 64], "豆荚陷阱待触发"),
        ("s3_pod_used", "facilities/pod_used.svg", [96, 64], "豆荚打开后的已使用状态"),
        ("s3_facility_socket", "facilities/socket.svg", [96, 64], "设施落点，与守卫草垫不同形状"),
        ("s3_badge_c01", "ui/badge_c01.svg", [64, 64], "孢子纪念章，无文字烘焙"),
        ("s3_badge_c02", "ui/badge_c02.svg", [64, 64], "铃铛纪念章，无文字烘焙"),
        ("s3_badge_c03", "ui/badge_c03.svg", [64, 64], "守夜纪念章，无文字烘焙"),
        ("s3_desktop_island", "desktop/island.svg", [480, 240], "沿用原岛风格重新留出三个摆件位；透明边缘，保留互动区域"),
    ]:
        image(ident, rel, canvas, brief, "native_svg")
    fx = [{"resource": f"res://assets/animations/garden_guard/s3/{name}.tres",
           "clip": "play", "source_alias": alias, "frames": 4, "cell": [128, 128], "fps": 12, "loop": False}
          for name, alias in [("fx_spore_burst", "s3_spore_burst"), ("fx_bell_wave", "s3_bell_wave")]]
    return {"version": "S3-PLAN-1.0", "date": "2026-11-10", "status": "proposed_document_only",
            "baseline_commit": "097910c", "baseline_files": {f: digest(baseline_path(f)) for f in BASE_FILES},
            "main_missions": [l["id"] for l in base["levels"]], "main_waves": 45,
            "main_hp_multipliers": {"M01": 1.0, "M02": 1.15, "M03": 1.25},
            "maps": maps, "guardians_added": guardians, "upgrades_added": upgrades,
            "facilities": facilities, "challenges": challenges,
            "desktop": {"plot_count": 1, "guardian_count": 1, "decor_slots": [
                {"id": "A", "rect": [240, 90, 64, 64]}, {"id": "B", "rect": [25, 100, 60, 60]},
                {"id": "C", "rect": [405, 180, 60, 60]}], "decor_items": 8, "supply_cap": 3, "offline_progress": False},
            "actors_added": actors, "effects_added": fx, "images_added": assets,
            "bindings": {"guardians": {
                "mushroom": {"portrait": "s3_mushroom_portrait", "role_icon": "s3_splash_icon"},
                "bell": {"portrait": "s3_bell_portrait", "role_icon": "s3_haste_icon"}},
                "facilities": {"root_trap": {"armed": "s3_root_ready", "used": "s3_root_used"},
                               "pod_trap": {"armed": "s3_pod_ready", "used": "s3_pod_used"}},
                "facility_socket": "s3_facility_socket", "desktop_island": "s3_desktop_island",
                "upgrades": {"s3_spore_power": "attack_icon", "s3_spore_area": "s3_splash_icon",
                             "s3_bell_range": "range_icon", "s3_bell_group": "s3_haste_icon"},
                "events": {"mushroom_attack": ["s3_spore_projectile", "s3_spore_burst"],
                           "bell_pulse": ["s3_bell_wave", "s3_haste_mark"]}},
            "audio_added": [{"id": s, "target": f"res://assets/audio/s3/{s}.wav", "status": "required_not_created"}
                            for s in ["spore_pop", "bell_chime", "root_rustle", "pod_snap"]],
            "reference_images": ["research/brown-bunny/assets/BunnyPopulationSprites/" + s for s in [
                "Creatures Animated/Big Mouth/BigMouth_idle.png", "Creatures Animated/Healer/Healer_Idle.png",
                "Creatures Animated/Long neck/LongNeck_idle.png", "Creatures Animated/Fog/Fog_idle.png"]],
            "expected": {"guardian_types": 6, "missions": 12, "waves": 57, "upgrades": 16,
                "new_png": 14, "new_svg": 11, "new_images": 25, "all_images": 110,
                "actor_resources": 9, "actor_clips": 37, "actor_frames": 107,
                "effect_resources_added": 2, "all_sprite_resources": 11, "all_sprite_clips": 39,
                "all_sprite_frames": 115, "all_wav": 15}}


def appendix(p):
    lines = ["## 附录 A 可执行的数据明细", "", "本附录与s3_plan.json同源；所有数值是首测起点，尚未进行S3可解性验证。"]
    for m in p["maps"]:
        entries = "；".join(f"{i + 1}号({x},{y})" for i, (x, y) in enumerate(m["pads"]))
        lines += ["", f"### A.{len([x for x in lines if x.startswith('### A.')]) + 1} {m['id']}守位", "",
                  f"原有前{m['original_pad_count']}个索引保持不变，新增只追加。上场上限{m['team_cap']}人。", entries + "。",
                  f"两路设施落点分别在各自路径总长度的{m['facility_path_fraction'][0] * 100:g}%处；点位按折线距离计算。"]
    lines += ["", "### A.4 挑战关逐波队列", "", "括号内依次为来客ID、路号、出现秒；时间从本波开始计算，时间戳等于逻辑帧除以20。"]
    for c in p["challenges"]:
        lines += ["", f"{c['id']} {c['name']}：{c['map']}，通关{c['unlock_after']}后开放，最多{c['team_cap']}人，生命倍率{c['hp_multiplier']}。"]
        for w in c["waves"]:
            q = "；".join(f"({s['enemy']},路{s['lane']},{s['at_tick'] / 20:g}s)" for s in w["spawns"])
            lines += [f"- 第{w['index']}波，共{len(w['spawns'])}只：{q}。"]
    lines += ["", "## 附录 B 新素材逐项交付与调用", "", "全部为尚未制作的交付要求。PNG必须是真透明成品，SVG是正式原生图形。路径是计划目标，不代表文件已存在。"]
    for a in p["images_added"]:
        cell = f"，切格{a['cell'][0]}×{a['cell'][1]}、{a['frames']}格" if a["cell"] else ""
        lines += ["", f"- {a['id']}：{a['canvas'][0]}×{a['canvas'][1]}{cell}。{a['brief']}。", f"目标：{a['target']}。"]
    lines += ["", "### B.1 角色与特效动画资源", ""]
    for a in p["actors_added"]:
        parts = "；".join(f"{c['name']}→{c['source_alias']}，{c['frames']}格，{c['fps']}FPS，{'循环' if c['loop'] else '单次'}" for c in a["clips"])
        lines += [f"- {a['id']}：{a['resource']}。{parts}。"]
    for f in p["effects_added"]:
        lines += [f"- {f['resource']}：play→{f['source_alias']}，4格128×128，12FPS，单次；没有业务回调。"]
    lines += ["", "### B.2 声音", ""]
    for a in p["audio_added"]:
        lines += [f"- {a['target']}：原创短音效；默认跟随主音量，桌边遵守静音。"]
    return "\n".join(lines)


def validate(p):
    checks = []
    def check(name, passed):
        checks.append({"check": name, "passed": bool(passed)})
        if not passed:
            raise ValueError(name)
    check("document-only state", p["status"] == "proposed_document_only")
    check("S2 audit and frozen content baseline unchanged", all(digest(baseline_path(f)) == h for f, h in p["baseline_files"].items()))
    base = json.loads(baseline_path(BASE_FILES[0]).read_text(encoding="utf8"))
    check("6 guardian types / 16 upgrades", len(base["guardians"]) + len(p["guardians_added"]) == 6 and len(base["upgrades"]) + len(p["upgrades_added"]) == 16)
    check("6/8/10 pads and 4/5/5 caps", [len(m["pads"]) for m in p["maps"]] == [6, 8, 10] and [m["team_cap"] for m in p["maps"]] == [4, 5, 5])
    for old, new in zip(base["maps"], p["maps"]):
        assert new["paths"] == old["paths"] and new["pads"][:len(old["pads"])] == old["pads"]
        assert len(set(map(tuple, new["pads"]))) == len(new["pads"])
        assert all(50 <= x <= 900 and 70 <= y <= 500 for x, y in new["pads"])
    check("preserved old pad indices, paths and valid new bounds", True)
    check("12 missions / 57 waves", len(base["levels"]) + len(p["challenges"]) == 12 and sum(len(l["waves"]) for l in base["levels"] + p["challenges"]) == 57)
    enemies = {e["id"] for e in base["enemies"]}
    for c in p["challenges"]:
        assert c["map"] in {m["id"] for m in p["maps"]} and c["unlock_after"] in p["main_missions"]
        for w in c["waves"]:
            assert all(s["enemy"] in enemies and s["lane"] in (0, 1) and isinstance(s["at_tick"], int) for s in w["spawns"])
            assert [s["at_tick"] for s in w["spawns"]] == sorted(s["at_tick"] for s in w["spawns"])
    check("12 explicit challenge waves and closed spawn references", True)
    images = p["images_added"]
    check("25 required images /14 PNG /11 SVG", len(images) == 25 and sum(a["target"].endswith(".png") for a in images) == 14 and sum(a["target"].endswith(".svg") for a in images) == 11)
    check("no invented finished art hashes", all(a["status"] == "required_not_created" and a["sha256"] is None for a in images))
    check("unique source aliases and target paths", len({a["id"] for a in images}) == len({a["target"] for a in images}) == 25)
    by_id = {a["id"]: a for a in images}
    clips = [c for a in p["actors_added"] for c in a["clips"]]
    check("8 actor clips /32 frames", len(clips) == 8 and sum(c["frames"] for c in clips) == 32)
    for c in clips + p["effects_added"]:
        a = by_id[c["source_alias"]]
        assert a["canvas"] == [c["cell"][0] * c["frames"], c["cell"][1]]
    check("all actor/effect frame grids match planned canvases", True)
    check("full non-loop pose durations", all(c["pose_ticks"] == math.ceil(c["frames"] / c["fps"] * 20) for c in clips if not c["loop"]))
    referenced = [x for b in p["bindings"]["guardians"].values() for x in b.values()]
    referenced += [x for b in p["bindings"]["facilities"].values() for x in b.values()]
    referenced += [x for b in p["bindings"]["events"].values() for x in b]
    referenced += list(p["bindings"]["upgrades"].values()) + [p["bindings"]["facility_socket"], p["bindings"]["desktop_island"]]
    check("new semantic bindings have declared assets", all(x in by_id or x in {"attack_icon", "range_icon"} for x in referenced))
    check("39 total sprite clips /115 frames", 29 + len(clips) + len(p["effects_added"]) == 39 and 75 + sum(c["frames"] for c in clips) + sum(c["frames"] for c in p["effects_added"]) == 115)
    check("2 facilities / 3 desktop slots / no offline inflation", len(p["facilities"]) == 2 and len(p["desktop"]["decor_slots"]) == 3 and p["desktop"]["plot_count"] == 1 and p["desktop"]["supply_cap"] == 3 and not p["desktop"]["offline_progress"])
    check("4 new sounds", len(p["audio_added"]) == 4)
    check("reference artwork exists", all((WORK / f).is_file() for f in p["reference_images"]))
    md = DOCUMENT.read_text(encoding="utf8")
    check("all 25 targets and 12 wave lines documented", all(a["target"] in md for a in images) and len(re.findall(r"^- 第[1-4]波，共", md, flags=re.M)) == 12)
    check("no unexpanded appendix placeholder", "<!-- S3_APPENDIX -->" not in md)
    report = {"version": p["version"], "date": p["date"], "passed": len(checks), "failed": 0,
              "checks": checks, "scope": "Proposed document, source references and arithmetic only; no S3 gameplay/art acceptance."}
    (ROOT / "validation").mkdir(exist_ok=True)
    (ROOT / "validation/s3_plan_checks.json").write_text(json.dumps(report, ensure_ascii=False, indent=2) + "\n", encoding="utf8")
    print(json.dumps({"S3_plan_checks_passed": len(checks), "failed": 0}, ensure_ascii=False))


def render(p):
    import build_documents as pdf
    from reportlab.platypus import Flowable, Paragraph, Preformatted, KeepTogether
    from reportlab.lib import colors
    class Board(Flowable):
        def __init__(self):
            super().__init__()
            self.width, self.height = pdf.WIDTH, 156
        def draw(self):
            c = self.canv
            for n, m in enumerate(p["maps"]):
                x, y, scale = n * 172 + 5, 44, 0.158
                c.setFont("GGBold", 10); c.setFillColor(colors.HexColor("#795247"))
                c.drawString(x, 137, f"{m['id']}：{len(m['pads'])}位 / 上场{m['team_cap']}人")
                c.setStrokeColor(colors.HexColor("#c5ac88")); c.setLineWidth(5)
                for path in m["paths"]:
                    line = c.beginPath(); line.moveTo(x + path[0][0] * scale, y + (540 - path[0][1]) * scale)
                    for px, py in path[1:]: line.lineTo(x + px * scale, y + (540 - py) * scale)
                    c.drawPath(line)
                for i, (px, py) in enumerate(m["pads"]):
                    c.setFillColor(colors.HexColor("#b4ca8b" if i < m["original_pad_count"] else "#eeb998"))
                    c.circle(x + px * scale, y + (540 - py) * scale, 4, stroke=0, fill=1)
                c.setFont("GGBody", 8); c.setFillColor(colors.HexColor("#666666")); c.drawString(x, 27, "绿色原位，浅橘新增守位")
            c.setFont("GGBody", 8); c.drawString(5, 8, "S3布局示意，非实机画面；点击范围和遮挡需在实施时验证。")
    flow = []
    lines = DOCUMENT.read_text(encoding="utf8").splitlines()
    i = 0
    while i < len(lines):
        line = lines[i].strip(); i += 1
        if not line or line.startswith("<!--"): continue
        if line.startswith("# "): flow.append(Paragraph(pdf.inline(line[2:]), pdf.S["title"])); continue
        if line.startswith("版本 "): flow.append(Paragraph(pdf.inline(line), pdf.S["meta"])); continue
        if line.startswith("## "):
            flow.append(Paragraph(pdf.inline(line[3:]), pdf.S["h1"]))
            if line.startswith("## 4 守位"): flow.append(Board())
            continue
        if line.startswith("### "): flow.append(Paragraph(pdf.inline(line[4:]), pdf.S["h2"])); continue
        if line.startswith("```"):
            code = []
            while i < len(lines) and not lines[i].strip().startswith("```"):
                code.append(lines[i]); i += 1
            i += 1; flow.append(Preformatted("\n".join(code), pdf.S["code"])); continue
        if line.startswith("- "):
            item = Paragraph(pdf.inline("• " + line[2:]), pdf.S["bullet"])
            if i < len(lines) and lines[i].strip().startswith("目标："):
                target = Paragraph(pdf.inline(lines[i].strip()), pdf.S["body"])
                i += 1
                flow.append(KeepTogether([item, target]))
            else:
                flow.append(item)
            continue
        flow.append(Paragraph(pdf.inline(line), pdf.S["body"]))
    out = DOCUMENT.with_suffix(".pdf")
    pdf.PDF(out, "S3 阵容与布置扩展  S3-PLAN-1.0").build(flow)
    print(out.name, out.stat().st_size)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true", help="Validate existing planned files without generating or approving assets")
    args = parser.parse_args()
    if args.check:
        validate(json.loads(PLAN.read_text(encoding="utf8")))
    else:
        p = build_plan()
        PLAN.write_text(json.dumps(p, ensure_ascii=False, indent=2) + "\n", encoding="utf8")
        import build_documents as shared
        fragment = ROOT / "s3_appendix.generated.md"
        fragment.write_text(appendix(p) + "\n", encoding="utf8")
        shared.inject(DOCUMENT, "S3_APPENDIX", fragment)
        validate(p)
        render(p)
