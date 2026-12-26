"""Build DOT Production Input Proposal for Fun & Curio Roads (Round 2).

- Preserves original fun_curio_road_library.json untouched as historical design baseline.
- Resolves the 3 strict_m45_home_ok failures (M3A-I-BASE, M3A-P-BASE, M3A-R-V2) via clean
  revised variants (M3A-I-REV, M3A-P-REV, M3A-R-V2-REV) verified strictly against untouched
  tools/m45_route_geometry.choose_home(lanes, False) WITHOUT shrinking warehouses or weakening checks.
- Preserves full original coordinates and explicit before/after diffs.
- Records visually blind-verified Top-20 priority picks (from blind no-title silhouette sheet).
- Outputs design/garden-guard/m45-gemini/production_roads_input.json.
"""
from __future__ import annotations

import json
import shutil
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(ROOT / "tools"))
sys.path.insert(0, str(HERE))

from m45_route_geometry import expand, cell, adj  # noqa: E402
from build_road_library import analyze_paths, canonical_max_overlap  # noqa: E402

SRC_LIB = HERE / "fun_curio_road_library.json"
OUT_PROD = HERE / "production_roads_input.json"

# 3 Strict-Home Revisions (minimal geometric edits preserving original silhouettes, zero rule relaxation)
STRICT_HOME_REVISIONS = {
    "M3A-I-BASE": {
        "revised_id": "M3A-I-REV",
        "name": "垂耳小狗（严格仓位修订版）",
        "reason": "原 M3A-I-BASE 在下巴终点 (7,7) 处，(6,6) 与 (8,6) 均为道路格，导致 (7,6) 仓位触及三条邻路并触发 HOME_NO_CLEAR_APPROACH。",
        "edit_summary": "完整保留双垂耳与额顶双入口，将下巴弯折由 [4,6]→[6,6]→[6,7]→[7,7] 改为 [4,7]→[7,7]（右侧对称），释放 (6,6)/(8,6) 为干净草地，使 (7,6) 仓位严格通过 choose_home 朝南落位。",
        "also_available_variant": "M3A-I-V2",
        "paths": [
            [[6, 1], [3, 1], [3, 2], [1, 2], [1, 5], [3, 5], [3, 3], [4, 3], [4, 7], [7, 7]],
            [[8, 1], [11, 1], [11, 2], [13, 2], [13, 5], [11, 5], [11, 3], [10, 3], [10, 7], [7, 7]],
        ],
    },
    "M3A-P-BASE": {
        "revised_id": "M3A-P-REV",
        "name": "王冠之巅（严格仓位修订版）",
        "reason": "原 M3A-P-BASE 在顶峰终点 (7,0) 处，(6,1) 与 (8,1) 均为道路格，导致 (7,1) 仓位触及三条邻路并触发 HOME_NO_CLEAR_APPROACH。",
        "edit_summary": "完整保留底座、双侧冠尖与底部双入口，将中央主峰肩部由 [5,3]→[5,2]→[6,2]→[6,0]→[7,0] 拓宽为 [5,3]→[5,0]→[7,0]（右侧对称），释放 (6,1)/(8,1) 为干净草地，使 (7,1) 仓位严格通过 choose_home 朝北落位。",
        "also_available_variant": "M3A-P-V2",
        "paths": [
            [[6, 7], [2, 7], [2, 5], [1, 5], [1, 1], [2, 1], [2, 2], [3, 2], [3, 3], [5, 3], [5, 0], [7, 0]],
            [[8, 7], [12, 7], [12, 5], [13, 5], [13, 1], [12, 1], [12, 2], [11, 2], [11, 3], [9, 3], [9, 0], [7, 0]],
        ],
    },
    "M3A-R-V2": {
        "revised_id": "M3A-R-V2-REV",
        "name": "黄金钥匙 · 齿槽双攻（严格仓位修订版）",
        "reason": "原 M3A-R-V2 在 (8,4) 汇合时，北邻 (8,3) 贴近长柄 (8,2)、南邻 (8,5) 贴近支路竖段 (7,5)，双向仓位均触发 HOME_NO_CLEAR_APPROACH。",
        "edit_summary": "保留左侧钥匙环、上方长柄与右下齿槽短袭结构，将末端齿槽微收 1 格至 (10,4) 汇合，支路改为 [14,7]→[8,7]→[8,4]→[10,4]（11 步），释放 (10,5) 及周边三向净空，严格通过 choose_home 朝北落位。",
        "also_available_variant": "M3A-R-BASE",
        "paths": [
            [[6, 4], [6, 6], [2, 6], [2, 5], [1, 5], [1, 2], [2, 2], [2, 1], [6, 1], [6, 2], [14, 2], [14, 5], [12, 5], [12, 4], [10, 4]],
            [[14, 7], [8, 7], [8, 4], [10, 4]],
        ],
    },
}

# Visually blind-verified Top-20 Priority Picks (evaluated on no-title silhouette contact sheet)
TOP20_PICKS = [
    ("M3A-T-BASE", "无标题 0.2s 一眼认出双长耳兔子；品牌招牌剪影，脸心与耳根双防区清晰，Q 系列标志性彩蛋。", ["spring", "summer", "autumn", "snow"]),
    ("FC-01-BASE", "无标题瞬间识别左叶右尖大萝卜；与《守住萝卜田》高度契合，双路合流萝卜腹内布阵舒服。", ["spring", "autumn", "summer"]),
    ("M3A-H-BASE", "尖猫耳+圆脸剪影辨识度极强；42 步单路大环绕中庭，360° 远程复射爽感足。", ["spring", "autumn", "snow"]),
    ("M3A-I-REV", "严格仓位修订后仍一眼认出垂耳小狗；对称双垂耳前伏击袋+开阔脸心，已解决原版仓位缺陷。", ["spring", "summer", "autumn"]),
    ("M3A-U-BASE", "经典心形轮廓无须任何标题提示；双路对称包抄心室，适合轻松治愈或节日穿插局。", ["spring", "autumn", "snow"]),
    ("M3A-R-BASE", "左环+长柄+右齿的钥匙剪影极稳；前绕环养成+尾齿连拐收割，已在 Q03-B 验证实战可读性。", ["ancient", "autumn", "forest"]),
    ("M3A-R-V2-REV", "严格仓位修订版黄金钥匙双攻；保留鲜明钥匙轮廓同时引入 34 步 vs 11 步极限长短差双口压力。", ["ancient", "autumn", "forest"]),
    ("M3A-Q-BASE", "童话古堡双塔+中楼+城门轮廓一眼可辨；48 步超长单路复射局（Q08-B 已验证高完成度）。", ["ancient", "forest", "snow"]),
    ("M3A-V-BASE", "高举双蟹钳+宽扁蟹壳极具夏趣；双钳前置削血+蟹壳横排布防，盛夏溪谷最佳趣味图之一。", ["summer", "spring"]),
    ("M3A-W-V2", "边界双翼入场版蝴蝶轮廓比原版更清爽（占路 45 格、留空更足）；外翼前截与腰心收火节奏好。", ["spring", "forest", "summer"]),
    ("M3A-X-BASE", "圆头+底部三锯齿波浪一眼认出小幽灵；46 步长线配底浪连拐，萤火幽林夜场氛围极佳。", ["forest", "ancient"]),
    ("M3B-Z12-BASE", "三层外扩圣诞松树+底干仓位；冬雪山谷节日辨识度拉满，树轴中心双侧辐射火力清晰。", ["snow", "forest"]),
    ("M3B-Z13-BASE", "饱满大伞盖+稳健粗菌柄蘑菇剪影；菌柄狭口交火与伞下大腹地形成鲜明两段节奏。", ["forest", "spring", "ancient"]),
    ("M3B-Z06-BASE", "烟囱+锅炉+驾驶室+双车轮蒸汽火车头；46 步非对称长单路，车身走廊覆盖极佳。", ["autumn", "snow", "spring"]),
    ("M3B-Z07-BASE", "左右梯形大蝶翼+细腰结心的糖果蝴蝶结；中心强交火节点辨识与战术价值兼备。", ["spring", "snow", "autumn"]),
    ("FC-04-BASE", "左大螺旋壳+右翘头触角蜗牛一眼认出；51 步真螺旋三圈复射，慢节奏养成体验独特。", ["spring", "summer", "forest"]),
    ("FC-05-BASE", "左燕尾+窄尾柄+饱满鱼身+右鱼嘴；双路在尾柄收束形成黄金交叉火力区，盛夏绝配。", ["summer", "spring"]),
    ("FC-08-BASE", "双悬圆樱桃+人字果梗顶汇；左右双环天然引导双核分防，节奏明快不拖沓。", ["spring", "summer", "autumn"]),
    ("FC-10-BASE", "粗壮弯月 C 形轮廓干脆利落；月弯内庭向右敞开，内外弧双向复射极具夜林/雪夜辨识度。", ["forest", "snow", "ancient"]),
    ("FC-13-BASE", "顶钮+左大方提手+右翘嘴圆茶壶；比旧茶杯清晰度大幅跃升，前后双段折返有趣且空间富裕。", ["spring", "autumn", "snow"]),
]

RUNNER_UP_IDS = {
    "M3A-P-REV", "M3A-P-V2", "M3A-I-V2", "M3A-T-V2", "M3B-Z19-BASE", "M3A-G-BASE",
    "M3A-S-BASE", "M3B-Z05-BASE", "FC-02-BASE", "FC-06-BASE", "FC-09-BASE",
    "FC-17-BASE", "M3B-Z09-BASE", "M3B-Z02-BASE", "FC-03-BASE", "FC-12-BASE",
}


def build_morph_bounds(proto: dict, is_variant: bool, paths: list) -> dict:
    """Structured deformation boundaries for DOT generator consumption."""
    pts = [p for lane in paths for p in lane]
    xs = [p[0] for p in pts]
    ys = [p[1] for p in pts]
    # Detect horizontal mirror symmetry around x=7
    pt_set = {(p[0], p[1]) for p in pts}
    sym_x = all((14 - x, y) in pt_set for x, y in pt_set)
    sym_y = all((x, 7 - y) in pt_set for x, y in pt_set)

    margin_x = min(min(xs), 14 - max(xs))
    margin_y = min(min(ys), 7 - max(ys))
    return {
        "symmetry_axis": "x=7" if sym_x else ("y=3.5" if sym_y else "none"),
        "max_translate_x": min(1, margin_x),
        "max_translate_y": min(1, margin_y),
        "allow_mirror_x": not sym_x and proto["id"] not in ("M3A-G",),
        "allow_mirror_y": False if proto["category"] in ("animal", "harvest", "festive", "curio") else sym_y,
        "allow_rotate_90": False,
        "preserve_silhouette_rule": proto.get("morph_range", "保持核心特征折点与比例，不得破坏主轮廓识别。"),
        "variant_mode": "tactical_variant" if is_variant else "base_prototype",
    }


def main():
    lib = json.loads(SRC_LIB.read_text("utf-8"))
    proto_map = {p["id"]: p for p in lib["prototypes"]}
    top20_rank = {cid: i + 1 for i, (cid, _, _) in enumerate(TOP20_PICKS)}
    top20_meta = {cid: (note, regs) for cid, note, regs in TOP20_PICKS}

    before_after_revisions = []
    prod_candidates = []
    seen_fp = set()

    for orig in lib["candidates"]:
        cid = orig["candidate_id"]
        pid = orig["prototype_id"]
        proto = proto_map[pid]

        if cid in STRICT_HOME_REVISIONS:
            rev_spec = STRICT_HOME_REVISIONS[cid]
            an_orig = analyze_paths(orig["paths"])
            an_rev = analyze_paths(rev_spec["paths"])
            assert an_rev["ok"] and an_rev["strict_m45_home_ok"], (
                f"Revised {rev_spec['revised_id']} must pass strict choose_home! errors={an_rev['errors']} warns={an_rev['warnings']}"
            )
            overlap = canonical_max_overlap(an_orig["lanes"], an_rev["lanes"])
            before_after_revisions.append({
                "original_candidate_id": cid,
                "revised_candidate_id": rev_spec["revised_id"],
                "prototype_id": pid,
                "name": rev_spec["name"],
                "failure_reason_before": rev_spec["reason"],
                "revision_summary": rev_spec["edit_summary"],
                "alternative_existing_variant": rev_spec["also_available_variant"],
                "rule_relaxation_used": False,
                "warehouse_shrunk": False,
                "canonical_silhouette_overlap": overlap,
                "before": {
                    "paths": orig["paths"],
                    "terminal": an_orig["terminal"],
                    "recommended_home": an_orig["recommended_home"],
                    "strict_m45_home_ok": an_orig["strict_m45_home_ok"],
                    "warnings": an_orig["warnings"],
                    "road_cells": len(an_orig["road_cells"]),
                    "free_cells_before_scene": an_orig["free_cells_count"],
                    "lengths": an_orig["lengths"],
                    "fingerprint": an_orig["fingerprint"],
                },
                "after": {
                    "paths": rev_spec["paths"],
                    "terminal": an_rev["terminal"],
                    "recommended_home": an_rev["recommended_home"],
                    "strict_m45_home_ok": an_rev["strict_m45_home_ok"],
                    "warnings": an_rev["warnings"],
                    "road_cells": len(an_rev["road_cells"]),
                    "free_cells_before_scene": an_rev["free_cells_count"],
                    "lengths": an_rev["lengths"],
                    "fingerprint": an_rev["fingerprint"],
                },
            })

            # Emit the strict-home revised version into the production pool
            use_id = rev_spec["revised_id"]
            use_name = rev_spec["name"]
            use_paths = rev_spec["paths"]
            use_an = an_rev
            use_note = f"由 {cid} 按严格四向仓规则修订：{rev_spec['edit_summary']}"
            replaced_from = cid
        else:
            use_id = cid
            use_name = orig["name"]
            use_paths = orig["paths"]
            use_an = analyze_paths(use_paths)
            assert use_an["ok"] and use_an["strict_m45_home_ok"], (
                f"Expected strict-home pass on {cid}, got warnings={use_an['warnings']}"
            )
            use_note = orig.get("variant_note", "基准原型坐标")
            replaced_from = None

        fp = use_an["fingerprint"]
        assert fp not in seen_fp, f"Duplicate production fingerprint: {use_id}"
        seen_fp.add(fp)

        tier_blind = (
            "S_top20" if use_id in top20_rank
            else "A_runner_up" if use_id in RUNNER_UP_IDS
            else "B_secondary"
        )
        risks = list(proto.get("known_risks", []))
        for w in use_an["warnings"]:
            txt = "几何提醒：" + w
            if txt not in risks:
                risks.append(txt)
        if replaced_from:
            risks = [r for r in risks if "严格四向仓" not in r and "顶点 (7,0)" not in r]
            risks.append(f"已由 {replaced_from} 修订并通过 strict choose_home（仍须 DOT Godot 实机验证）")

        prod_candidates.append({
            "prototype_id": pid,
            "candidate_id": use_id,
            "replaced_non_strict_original": replaced_from,
            "is_variant": bool(orig["is_variant"]),
            "name": use_name,
            "category": orig["category"],
            "tier": orig["tier"],
            "paths": use_paths,
            "entrances": use_an["entrances"],
            "terminal": use_an["terminal"],
            "recommended_home": use_an["recommended_home"],
            "suitable_regions": orig["suitable_regions"],
            "similarity_family": orig["similarity_family"],
            "fingerprint": fp,
            "morph_bounds": build_morph_bounds(proto, bool(orig["is_variant"]), use_paths),
            "repetition_weight": orig["recommended_weight"],
            "geometric_overlap_with_base": orig.get("geometric_overlap_with_base", 1.0),
            "known_risks": risks,
            "variant_note": use_note,
            "blind_recognition_tier": tier_blind,
            "top20_rank": top20_rank.get(use_id),
            "metrics": {
                "road_cells": len(use_an["road_cells"]),
                "free_cells_before_scene": use_an["free_cells_count"],
                "lengths": use_an["lengths"],
                "turns": use_an["turns"],
                "melee_contacts": use_an["melee_contacts_count"],
                "defense_pockets": use_an["defense_pockets"],
                "adjacency_excess": use_an["adjacency_excess"],
                "strict_m45_home_ok": True,
            },
            "validation_scope": {
                "geometry_15x8_checked": True,
                "strict_choose_home_checked": True,
                "godot_live_battle_verified": False,
                "note": "仅完成离线几何与严格四向仓预检，不冒充 Godot 实机可玩验收。",
            },
        })

    # Build Top-20 priority picks summary
    cand_by_id = {c["candidate_id"]: c for c in prod_candidates}
    top20_out = []
    for rank, (cid, note, regs) in enumerate(TOP20_PICKS, 1):
        c = cand_by_id[cid]
        top20_out.append({
            "rank": rank,
            "candidate_id": cid,
            "prototype_id": c["prototype_id"],
            "name": c["name"],
            "category": c["category"],
            "similarity_family": c["similarity_family"],
            "mouths": len(c["entrances"]),
            "lengths": c["metrics"]["lengths"],
            "road_cells": c["metrics"]["road_cells"],
            "free_cells_before_scene": c["metrics"]["free_cells_before_scene"],
            "strict_m45_home_ok": True,
            "recommended_home": c["recommended_home"],
            "suitable_regions": regs,
            "repetition_weight": c["repetition_weight"],
            "blind_recognition_verdict": note,
            "godot_live_battle_verified": False,
        })

    # Copy blind contact sheet into verification_r2 if present
    blind_src = Path(r"C:\Users\ye\.gemini\antigravity\brain\75c94e90-273e-48bd-9226-c110d88ee9dd\scratch\blind_63_roads.png")
    blind_dst = HERE / "verification_r2" / "blind_63_roads_preview.png"
    blind_dst.parent.mkdir(parents=True, exist_ok=True)
    if blind_src.is_file():
        shutil.copy2(blind_src, blind_dst)

    doc = {
        "schema": "m45-gemini.production-roads-input/2.0",
        "compatible_with": "tools/m45_route_geometry.py (15x8, 0-based cell=15*y+x, strict choose_home)",
        "disclaimer": "本文件为供 DOT 后续批次离线生成器读取的独立生产输入建议；全部 60 条候选均通过 15×8 几何与 strict choose_home 预检，但几何验证不等于 Godot 实机战斗与正式关表验收。",
        "blind_preview_evidence": "design/garden-guard/m45-gemini/verification_r2/blind_63_roads_preview.png",
        "summary": {
            "total_production_candidates": len(prod_candidates),
            "unique_prototypes_covered": len({c["prototype_id"] for c in prod_candidates}),
            "strict_m45_home_ok_count": sum(1 for c in prod_candidates if c["metrics"]["strict_m45_home_ok"]),
            "unique_fingerprints": len(seen_fp),
            "strict_home_revisions_count": len(before_after_revisions),
            "top20_priority_picks_count": len(top20_out),
            "godot_live_battle_verified_count": 0,
        },
        "before_after_revisions": before_after_revisions,
        "top20_priority_picks": top20_out,
        "candidates": prod_candidates,
    }
    OUT_PROD.write_text(json.dumps(doc, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print("PRODUCTION ROADS SUMMARY:", json.dumps(doc["summary"], ensure_ascii=False))
    print(f"Wrote {OUT_PROD.relative_to(ROOT)} ({OUT_PROD.stat().st_size} bytes)")


if __name__ == "__main__":
    main()
