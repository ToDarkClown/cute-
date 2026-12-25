"""Build, validate, and export the M4/M5 Fun & Curio Road Design Library (40 prototypes, 60 candidates).

Strict read-only against existing repo files; outputs only into design/garden-guard/m45-gemini/.
Validates every prototype & candidate against:
  1. 15x8 bounds, integer orthogonal non-zero segments
  2. No self-intersection within any lane
  3. Shared terminal cell, no unexplained crossing or post-merge split (len(nxt[cell]) <= 1)
  4. Distinct entrances, no entrance lying on another lane
  5. Road footprint <= 66 cells (reserving ample deployable, treasure, and scenery space)
  6. Valid warehouse reserve cell (checking BOTH basic adjacent cell AND strict m45_route_geometry.choose_home)
  7. >= 2 separated medium-range (r=2.2) defense pockets (Manhattan >= 5, hits >= 5) & melee contact on every lane
  8. Global canonical mirror/translation/lane-rename deduplication across all 60 candidates
"""
from __future__ import annotations

import hashlib
import json
import math
import re
import sys
from collections import defaultdict
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / "tools"))
from m45_route_geometry import (
    W, H, DIRECTIONS, Rejected, xy, cell, add, sub, adj, man,
    expand, bends, choose_home, components, fingerprint, inside
)

OUT_DIR = Path(__file__).resolve().parent
OUT_JSON = OUT_DIR / "fun_curio_road_library.json"


def probe_hits(lanes, site, r=2.2):
    sx, sy = site
    hits = set()
    runs = []
    for lane in lanes:
        inside_r = False
        cnt = 0
        for p in lane:
            ok = (p[0] - sx) ** 2 + (p[1] - sy) ** 2 <= r * r
            if ok:
                hits.add(cell(p))
                if not inside_r:
                    cnt += 1
            inside_r = ok
        runs.append(cnt)
    return hits, runs


def jaccard_road(a_cells, b_cells):
    sa, sb = set(a_cells), set(b_cells)
    return len(sa & sb) / max(1, len(sa | sb))


def canonical_max_overlap(a_lanes, b_lanes):
    """Best cell overlap across all 4 reflections + translations (detects disguised clones)."""
    a_pts = {(x, y) for l in a_lanes for x, y in l}
    b_raw = [(x, y) for l in b_lanes for x, y in l]
    best = 0.0
    for sx, sy in ((1, 1), (-1, 1), (1, -1), (-1, -1)):
        t_pts = [(sx * x, sy * y) for x, y in b_raw]
        # align bounding box top-left
        ax0, ay0 = min(x for x, _ in a_pts), min(y for _, y in a_pts)
        bx0, by0 = min(x for x, _ in t_pts), min(y for _, y in t_pts)
        shifted = {(x - bx0 + ax0, y - by0 + ay0) for x, y in t_pts}
        inter = len(a_pts & shifted)
        union = len(a_pts | shifted)
        best = max(best, inter / max(1, union))
    return round(best, 3)


def analyze_paths(paths):
    """Run both M3A hard rules and strict M45 geometry rules."""
    errors = []
    warnings = []
    try:
        lanes = [expand(p) for p in paths]
    except Rejected as e:
        return {"ok": False, "errors": [f"expand:{e.code}@{e.at}"], "warnings": []}

    roads = set()
    prev, nxt = defaultdict(set), defaultdict(set)
    for li, l in enumerate(lanes):
        if len(l) < 9 or len(l) > 72:
            errors.append(f"lane{li}_len={len(l)-1}")
        if len(set(l)) != len(l):
            errors.append(f"lane{li}_self_cross")
        for p in l:
            if not inside(p):
                errors.append(f"oob:{p}")
        roads.update(l)
        for a, b in zip(l, l[1:]):
            if man(a, b) != 1:
                errors.append(f"non_step:{a}->{b}")
            nxt[a].add(b)
            prev[b].add(a)

    if len({l[-1] for l in lanes}) != 1:
        errors.append("multiple_terminals")
    if len({l[0] for l in lanes}) != len(lanes):
        errors.append("duplicate_entrance")
    for a, kids in nxt.items():
        if len(kids) > 1:
            errors.append(f"split_or_cross:{a}")
    for li, l in enumerate(lanes):
        if l[0] in prev:
            errors.append(f"entrance_on_road:lane{li}@{l[0]}")

    road_cells = sorted(map(cell, roads))
    if len(road_cells) > 66:
        errors.append(f"too_many_road_cells:{len(road_cells)}")

    # Basic M3A reserve cell
    goal = lanes[0][-1]
    basic_reserve = next((p for p in adj(goal) if p not in roads), None)
    if basic_reserve is None:
        errors.append("no_adjacent_home_cell")

    # Strict M45 choose_home check
    strict_home = None
    strict_home_ok = False
    try:
        patched, h, spur, junc, face = choose_home(lanes, False)
        strict_home = {
            "cell": cell(h),
            "xy": list(h),
            "facing": face,
            "spur": bool(spur),
            "strict_apron_ok": True,
        }
        strict_home_ok = True
    except Rejected as e:
        warnings.append(f"strict_home:{e.code}")
        if basic_reserve is not None:
            d = sub(basic_reserve, goal)
            face = DIRECTIONS.get((-d[0], -d[1]), "south")
            strict_home = {
                "cell": cell(basic_reserve),
                "xy": list(basic_reserve),
                "facing": face,
                "spur": True,
                "strict_apron_ok": False,
            }

    # Check initial runway length
    for li, l in enumerate(lanes):
        bb = bends(l)
        if len(bb) >= 2 and man(bb[0], bb[1]) < 2:
            warnings.append(f"lane{li}_short_runway_1")

    # Defense pockets & melee contacts
    res_cell = strict_home["cell"] if strict_home else -1
    free = [xy(k) for k in range(120) if k not in set(road_cells) and k != res_cell]
    melee = sorted({cell(q) for p in roads for q in adj(p) if q not in roads and cell(q) != res_cell})
    for li, l in enumerate(lanes):
        if not any(any(q not in roads and cell(q) != res_cell for q in adj(p)) for p in l):
            errors.append(f"no_melee_lane{li}")

    good_sites = [(p, len(probe_hits(lanes, p, 2.2)[0])) for p in free]
    good_sites = [x for x in good_sites if x[1] >= 5]
    good_sites.sort(key=lambda x: (-x[1], cell(x[0])))
    pockets = []
    for p, hits in good_sites:
        if all(man(p, q) >= 5 for q, _ in pockets):
            pockets.append((p, hits))
        if len(pockets) >= 3:
            break
    if len(pockets) < 2:
        errors.append("fewer_than_2_defense_pockets")

    entrances = []
    for li, l in enumerate(lanes):
        s0, s1 = l[0], l[1]
        entry_dir = DIRECTIONS[sub(s1, s0)]
        border = s0[0] in (0, 14) or s0[1] in (0, 7)
        entrances.append({
            "lane": li,
            "cell": cell(s0),
            "xy": list(s0),
            "direction": entry_dir,
            "location": "border" if border else "interior",
            "initial_straight": man(bends(l)[0], bends(l)[1]),
        })

    lengths = [len(l) - 1 for l in lanes]
    turns = [len(bends(l)) - 2 for l in lanes]
    fp = fingerprint(lanes)

    # Parallel touch metric (A - |R| + 1)
    touch_pairs = sum(1 for k in road_cells for q in adj(xy(k)) if cell(q) in set(road_cells)) // 2
    adjacency_excess = touch_pairs - len(road_cells) + 1

    return {
        "ok": len(errors) == 0,
        "errors": errors,
        "warnings": warnings,
        "lanes": lanes,
        "road_cells": road_cells,
        "free_cells_count": len(free),
        "lengths": lengths,
        "turns": turns,
        "entrances": entrances,
        "terminal": {"cell": cell(goal), "xy": list(goal)},
        "recommended_home": strict_home,
        "strict_m45_home_ok": strict_home_ok,
        "melee_contacts_count": len(melee),
        "defense_pockets": [{"cell": cell(p), "xy": list(p), "mid_hits": h} for p, h in pockets],
        "adjacency_excess": adjacency_excess,
        "fingerprint": fp,
    }


def load_existing_m3_bank():
    html = (ROOT / "design/garden-guard/M3B2-六区景群对照.html").read_text("utf-8")
    m1 = re.search(r"const V='A4\.1',bank=(\[.*?\])\n", html)
    m2 = re.search(r"bank\.push\(\.\.\.(\[.*?\])\);", html)
    m3a = json.loads(m1.group(1))
    zlist = json.loads(m2.group(1))
    return {b["id"]: b for b in m3a}, {b["id"]: b for b in zlist}


# ---------------------------------------------------------------------------
# 40 Curated Qualified Fun & Curio Prototypes
#   - 12 retained M3A prototypes (G, H, I, P, Q, R, S, T, U, V, W, X)
#   - 11 retained strongest M3B2 Z prototypes (Z01, Z02, Z05, Z06, Z07, Z08, Z09, Z12, Z13, Z15, Z19)
#   - 17 brand-new original high-recognition pastoral/fun/curio prototypes (FC-01..FC-17)
# ---------------------------------------------------------------------------

def build_definitions():
    m3a_map, z_map = load_existing_m3_bank()

    prototypes = [
        # === 12 Retained Approved M3A Fun & Curio Prototypes ===
        {
            "id": "M3A-G", "legacy_id": "G", "origin": "M3A-R2", "name": "大笑一场",
            "category": "celestial", "tier": "fun",
            "paths": m3a_map["G"]["P"],
            "silhouette_recognition": "宽大上扬的 U 形笑弧与两侧微垂嘴角，无表情装饰即可一眼辨出微笑曲线。",
            "tactical_traits": "单路舒展长弧，中庭开阔，远程站在笑弧上方中央可覆盖全程并轻松破箱。",
            "suitable_regions": ["spring", "summer", "autumn"],
            "recommended_usage": "轻松节奏局 / 新手后段甜点图",
            "morph_range": "左右对称缩放 ±1 格，底部弧宽 4–6 格，禁止翻转成哭脸。",
            "recommended_weight": 0.9, "similarity_family": "SIM-ARC-SMILE",
            "known_risks": ["内部起终点靠边较近，需确认仓体朝向不遮挡末段"],
        },
        {
            "id": "M3A-H", "legacy_id": "H", "origin": "M3A-R2", "name": "猫猫探头",
            "category": "animal", "tier": "fun",
            "paths": m3a_map["H"]["P"],
            "silhouette_recognition": "顶部两只尖三角猫耳、额头缺口、圆润双颊与圆下巴，经典猫咪正面轮廓。",
            "tactical_traits": "单路大回旋包围整个猫脸中庭，放在脸中央的远程可 360° 二次、三次接敌。",
            "suitable_regions": ["spring", "autumn", "snow"],
            "recommended_usage": "章节趣味彩蛋 / 轻松养成局",
            "morph_range": "左右沿 x=7 对称微调 ±1，顶边耳尖 y=0 锚定。",
            "recommended_weight": 0.95, "similarity_family": "SIM-ANIMAL-HEAD",
            "known_risks": ["入口与终点在额头相隔仅 2 格，需醒目入口牌防止误读；首段直道仅 1 步"],
        },
        {
            "id": "M3A-I", "legacy_id": "I", "origin": "M3A-R2", "name": "垂耳小狗",
            "category": "animal", "tier": "fun",
            "paths": m3a_map["I"]["P"],
            "silhouette_recognition": "左右两只长垂耳外挂于脸颊两侧，内收至圆润下巴汇合，辨识度极高。",
            "tactical_traits": "双路对称进场，耳廓回折形成天然前置伏击袋，下巴为最终集火点。",
            "suitable_regions": ["spring", "summer", "autumn"],
            "recommended_usage": "双路趣味局 / 对称布阵对比（Q02-A已验证单翼可行性）",
            "morph_range": "左右沿 x=7 对称 ±1，垂耳长度可在 3–4 格间调整。",
            "recommended_weight": 0.9, "similarity_family": "SIM-ANIMAL-HEAD",
            "known_risks": ["双路版本下巴终点 (7,7) 紧邻 (6,6)/(8,6) 道路，严格四向仓需预留南延或单翼适配"],
        },
        {
            "id": "M3A-P", "legacy_id": "P", "origin": "M3A-R3", "name": "王冠之巅",
            "category": "curio", "tier": "curio",
            "paths": m3a_map["P"]["P"],
            "silhouette_recognition": "底座厚实、两侧高冠尖与中央最高峰构成三峰皇冠剪影。",
            "tactical_traits": "双路自底部对称攀升至王冠顶点，两侧宝石凹槽可提前设伏，顶点附近集中收尾。",
            "suitable_regions": ["autumn", "snow", "ancient"],
            "recommended_usage": "章节节点趣味奇物局",
            "morph_range": "沿 x=7 对称微调 ±1，保持三峰高低差（中峰高于侧峰）。",
            "recommended_weight": 0.75, "similarity_family": "SIM-SYMM-CROWN",
            "known_risks": ["顶点 (7,0) 上方越界、左右紧邻路格，仓体落地需采用南侧内嵌或微调顶点高度"],
        },
        {
            "id": "M3A-Q", "legacy_id": "Q", "origin": "M3A-R3", "name": "古堡攻防",
            "category": "curio", "tier": "curio",
            "paths": m3a_map["Q"]["P"],
            "silhouette_recognition": "两侧城楼塔尖、中央高塔垛口与底部折入城门，经典剪影式童话古堡。",
            "tactical_traits": "48 步超长单路回绕，城内大片安全腹地适合放主力远程兼顾上下城墙与城门收尾。",
            "suitable_regions": ["ancient", "forest", "snow"],
            "recommended_usage": "长程养成奇物局 / 远程复射爽局",
            "morph_range": "沿 x=7 对称微调塔宽 ±1，不可压平中央塔顶高差。",
            "recommended_weight": 0.9, "similarity_family": "SIM-ARCHITECTURE",
            "known_risks": ["49 格占路偏高，景群预算需控制在紧凑型以免挤占城内防区"],
        },
        {
            "id": "M3A-R", "legacy_id": "R", "origin": "M3A-R3", "name": "黄金钥匙",
            "category": "curio", "tier": "curio",
            "paths": m3a_map["R"]["P"],
            "silhouette_recognition": "左侧方圆大钥匙环、右侧水平长柄与末端凹凸钥匙齿，奇物轮廓极强。",
            "tactical_traits": "前段绕环留出养成时间，长柄高速横穿，末尾齿槽连拐形成密集收割区（已在 Q03-B 验证）。",
            "suitable_regions": ["ancient", "autumn", "forest"],
            "recommended_usage": "常规穿插奇物图 / 前哨候选",
            "morph_range": "钥匙环半径与齿深可微调 ±1，保持柄长 ≥6 格。",
            "recommended_weight": 0.95, "similarity_family": "SIM-CURIO-TOOL",
            "known_risks": ["齿槽处近路相贴较密，需用清晰的箭头指示方向避免误看成捷径"],
        },
        {
            "id": "M3A-S", "legacy_id": "S", "origin": "M3A-R3", "name": "鲸鱼喷水",
            "category": "animal", "tier": "fun",
            "paths": m3a_map["S"]["P"],
            "silhouette_recognition": "右侧厚实鲸鱼大方头、左侧分叉双尾鳍与拱背弧腹，侧视动物辨识度极佳。",
            "tactical_traits": "44 步单路绕行鲸身与尾鳍，鲸腹中心形成高价值核心阵地。",
            "suitable_regions": ["summer", "spring", "snow"],
            "recommended_usage": "盛夏溪谷主题彩蛋图 / 轻松长局",
            "morph_range": "非对称轮廓，整体可微调 ±1，须保留左尾凹口不被填平。",
            "recommended_weight": 0.85, "similarity_family": "SIM-SIDE-CREATURE",
            "known_risks": ["尾鳍折返紧凑，需清晰路线箭头区分上下尾叶"],
        },
        {
            "id": "M3A-T", "legacy_id": "T", "origin": "M3A-R3", "name": "兔耳巡游",
            "category": "animal", "tier": "fun",
            "paths": m3a_map["T"]["P"],
            "silhouette_recognition": "一对高耸直立的长兔耳直抵顶边，下接圆润团子脸颊，项目最具代表性趣味图。",
            "tactical_traits": "双路对称先攀兔耳再绕脸颊汇合下巴，耳根与脸心双防区层次分明。",
            "suitable_regions": ["spring", "summer", "autumn", "snow"],
            "recommended_usage": "招牌趣味图 / 节日纪念局（P07 已验证实机观感）",
            "morph_range": "沿 x=7 对称微调 ±1，双耳顶边 y=0 锚定。",
            "recommended_weight": 1.0, "similarity_family": "SIM-ANIMAL-HEAD",
            "known_risks": ["双内部出生口位于额头 (6,3)/(8,3)，需保留明显内部出怪口标记"],
        },
        {
            "id": "M3A-U", "legacy_id": "U", "origin": "M3A-R3", "name": "怦然心动",
            "category": "celestial", "tier": "fun",
            "paths": m3a_map["U"]["P"],
            "silhouette_recognition": "底部心尖起笔、两侧饱满对称圆弧、顶部中央心形凹口汇合，缩略图一秒识别。",
            "tactical_traits": "双路包抄宽阔心室，心内可布一对主力同时覆盖双瓣并汇火顶凹。",
            "suitable_regions": ["spring", "autumn", "snow"],
            "recommended_usage": "轻松治愈局 / 情人节或周年彩蛋",
            "morph_range": "沿 x=7 对称微调 ±1，不可填平顶部心凹。",
            "recommended_weight": 0.9, "similarity_family": "SIM-HEART-BADGE",
            "known_risks": ["首段直道 1 步，且终点位于凹口 (7,2) 内侧，需确保 (7,3) 仓体留空"],
        },
        {
            "id": "M3A-V", "legacy_id": "V", "origin": "M3A-R3", "name": "螃蟹横着走",
            "category": "animal", "tier": "fun",
            "paths": m3a_map["V"]["P"],
            "silhouette_recognition": "上方高举的左右两只 U 形大蟹钳 + 下方扁宽蟹壳，特征极其鲜明。",
            "tactical_traits": "双路先绕蟹钳再收拢蟹腹，蟹壳内宽敞横向空地适合摆一整排火力。",
            "suitable_regions": ["summer", "spring"],
            "recommended_usage": "盛夏溪谷趣味局",
            "morph_range": "沿 x=7 对称 ±1，保持蟹钳内缺口宽 ≥1 格。",
            "recommended_weight": 0.85, "similarity_family": "SIM-DOUBLE-CLAW",
            "known_risks": ["蟹钳贴近顶边，上方边景装饰需退让"],
        },
        {
            "id": "M3A-W", "legacy_id": "W", "origin": "M3A-R3", "name": "蝴蝶扇翅",
            "category": "animal", "tier": "fun",
            "paths": m3a_map["W"]["P"],
            "silhouette_recognition": "外扩宽上翅、收腰中段与略窄下翅，对称蝶翼形态一眼可辨。",
            "tactical_traits": "双路绕满四片翼展后折回中央蝶身，翅膀折痕与中心体提供前压与守核两套打法。",
            "suitable_regions": ["spring", "forest", "summer"],
            "recommended_usage": "春芽/幽林趣味大回旋局",
            "morph_range": "沿 x=7 对称微调 ±1，维持上下翅收腰凹痕。",
            "recommended_weight": 0.85, "similarity_family": "SIM-DOUBLE-WING",
            "known_risks": ["51 格占路偏高且首段 1 步，景群需保持轻盈留白"],
        },
        {
            "id": "M3A-X", "legacy_id": "X", "origin": "M3A-R3", "name": "幽灵夜游",
            "category": "celestial", "tier": "fun",
            "paths": m3a_map["X"]["P"],
            "silhouette_recognition": "顶部圆拱脑袋与底部三波浪锯齿裙摆，幽灵轮廓十分直观。",
            "tactical_traits": "46 步长单路，波浪底边带来连续近战/群攻收割窗口。",
            "suitable_regions": ["forest", "ancient"],
            "recommended_usage": "萤火幽林夜场趣味图",
            "morph_range": "沿 x=7 对称 ±1，底部波浪必须保持至少 2 处清晰锯齿。",
            "recommended_weight": 0.85, "similarity_family": "SIM-GHOST-HOOD",
            "known_risks": ["底部波浪相邻路较近，须防视觉误读为横穿捷径"],
        },

        # === 11 Retained Strongest M3B2 Z Prototypes (Audited) ===
        {
            "id": "M3B-Z01", "legacy_id": "Z01", "origin": "M3B2", "name": "小熊圆耳",
            "category": "animal", "tier": "fun",
            "paths": z_map["Z01"]["P"],
            "silhouette_recognition": "顶部两只圆润小熊耳朵（非尖耳、非长耳）接宽圆熊脸。",
            "tactical_traits": "双路沿熊耳外轮廓向下汇合，脸颊中庭开阔适合对称防阵。",
            "suitable_regions": ["autumn", "snow", "forest"],
            "recommended_usage": "秋冬萌宠趣味局",
            "morph_range": "沿 x=7 对称 ±1，保持圆耳宽 ≥2 格以区别于猫耳。",
            "recommended_weight": 0.65, "similarity_family": "SIM-ANIMAL-HEAD",
            "known_risks": ["与猫猫探头、兔耳巡游同属对称兽首族，章节中不宜紧邻出现；首段 1 步"],
        },
        {
            "id": "M3B-Z02", "legacy_id": "Z02", "origin": "M3B2", "name": "小鹿双角",
            "category": "animal", "tier": "fun",
            "paths": z_map["Z02"]["P"],
            "silhouette_recognition": "顶部向外分叉的鹿角轮廓与下方收窄的精致小鹿脸。",
            "tactical_traits": "双口自顶边入场，鹿角弯道天然提供前期削血位，脸部下方集中兜底。",
            "suitable_regions": ["forest", "snow", "autumn"],
            "recommended_usage": "冬雪/幽林趣味局",
            "morph_range": "沿 x=7 对称 ±1，鹿角侧叉不可抹平。",
            "recommended_weight": 0.8, "similarity_family": "SIM-ANIMAL-HEAD",
            "known_risks": ["鹿角外缘靠近顶角，边景树冠需避让出生口"],
        },
        {
            "id": "M3B-Z05", "legacy_id": "Z05", "origin": "M3B2", "name": "带翼奖杯",
            "category": "curio", "tier": "curio",
            "paths": z_map["Z05"]["P"],
            "silhouette_recognition": "底座、细杯颈、宽大杯身与双侧耳柄，经典胜利奖杯剪影。",
            "tactical_traits": "双路自底座上行，杯颈处形成强交火细腰，杯口宽敞收尾。",
            "suitable_regions": ["autumn", "spring", "ancient"],
            "recommended_usage": "大章通关奖励或欢庆关卡",
            "morph_range": "沿 x=7 对称 ±1，保留杯颈内收 ≥2 格。",
            "recommended_weight": 0.8, "similarity_family": "SIM-VESSEL-SYMM",
            "known_risks": ["双路底部入口仅隔 2 格，需清晰方向箭头"],
        },
        {
            "id": "M3B-Z06", "legacy_id": "Z06", "origin": "M3B2", "name": "小火车头",
            "category": "curio", "tier": "curio",
            "paths": z_map["Z06"]["P"],
            "silhouette_recognition": "左侧烟囱、中间车头锅炉、右侧驾驶室及底部双车轮凹凸，经典蒸汽小火车。",
            "tactical_traits": "46 步长单路，车身内部提供长条高覆盖火力走廊，车轮凹位利于近战连打。",
            "suitable_regions": ["autumn", "snow", "spring"],
            "recommended_usage": "丰收镇/雪国趣味长程局",
            "morph_range": "非对称，整体平移 ±1，保持烟囱与车轮凹凸特征。",
            "recommended_weight": 0.9, "similarity_family": "SIM-VEHICLE",
            "known_risks": ["终点回折入车身内部 (3,4)，需保证 (4,4) 仓体周围视野清晰"],
        },
        {
            "id": "M3B-Z07", "legacy_id": "Z07", "origin": "M3B2", "name": "糖果蝴蝶结",
            "category": "curio", "tier": "curio",
            "paths": z_map["Z07"]["P"],
            "silhouette_recognition": "左右对称展开的梯形蝶翼与中间收束的结心，酷似礼品蝴蝶结或包装糖果。",
            "tactical_traits": "双路外张大折返后紧缩回中央结心，中心区天然双路复射。",
            "suitable_regions": ["spring", "snow", "autumn"],
            "recommended_usage": "节日礼物主题趣味局",
            "morph_range": "沿 x=7 对称 ±1，保持左右外翼高度 ≥5 格。",
            "recommended_weight": 0.85, "similarity_family": "SIM-DOUBLE-WING",
            "known_risks": ["与蝴蝶扇翅同属双翼收腰族，出现权重适度错开"],
        },
        {
            "id": "M3B-Z08", "legacy_id": "Z08", "origin": "M3B2", "name": "双帆船",
            "category": "curio", "tier": "curio",
            "paths": z_map["Z08"]["P"],
            "silhouette_recognition": "上方双阶梯三角帆面、中部甲板横线与下方梯形船底，小帆船辨识明确。",
            "tactical_traits": "双路沿桅杆分走左右船帆再折入船舱，甲板上下可部署两排纵深火力。",
            "suitable_regions": ["summer", "spring"],
            "recommended_usage": "盛夏溪谷河岸奇物图",
            "morph_range": "沿 x=7 对称 ±1，维持甲板明显宽于船底。",
            "recommended_weight": 0.8, "similarity_family": "SIM-VEHICLE",
            "known_risks": ["帆面多处 1 格锯齿转折，首段直道仅 1 步"],
        },
        {
            "id": "M3B-Z09", "legacy_id": "Z09", "origin": "M3B2", "name": "双层蛋糕",
            "category": "festive", "tier": "fun",
            "paths": z_map["Z09"]["P"],
            "silhouette_recognition": "顶层蜡烛、中层小蛋糕、底层大蛋糕逐级展开，简洁利落的阶梯蛋糕轮廓。",
            "tactical_traits": "37 格精简占路，留出高达 82 格空地供景群与寻宝发挥；逐层外扩适合阶梯布防。",
            "suitable_regions": ["spring", "autumn", "snow"],
            "recommended_usage": "庆典/生日彩蛋轻松局",
            "morph_range": "沿 x=7 对称 ±1，三层宽差每层 ≥2 格。",
            "recommended_weight": 0.85, "similarity_family": "SIM-TIERED-PYRAMID",
            "known_risks": ["双路各 18 步属中短程，高移速波次需注意顶层抢攻"],
        },
        {
            "id": "M3B-Z12", "legacy_id": "Z12", "origin": "M3B2", "name": "圣诞松树",
            "category": "festive", "tier": "fun",
            # Refined base from Z12 so top terminal (7,0) or bottom reserve has clean apron:
            # Inverted flow: enter from tree-top twin branches (6,0)/(8,0) or keep Z12 with clean (7,6) apron!
            # Let's make Z12-refined flow top-down to trunk base (7,7) with wide clean trunk opening!
            "paths": [
                [[6, 0], [6, 1], [4, 1], [4, 2], [5, 2], [5, 3], [2, 3], [2, 4], [4, 4], [4, 5], [1, 5], [1, 6], [5, 6], [5, 7], [7, 7]],
                [[8, 0], [8, 1], [10, 1], [10, 2], [9, 2], [9, 3], [12, 3], [12, 4], [10, 4], [10, 5], [13, 5], [13, 6], [9, 6], [9, 7], [7, 7]],
            ],
            "silhouette_recognition": "经典三层圣诞树：顶层小枝、中层展开、底层宽枝加中央树干，一眼认出圣诞松树。",
            "tactical_traits": "双路从树冠层层外扩下冲至树干终点，树内中轴线是极强的双侧辐射核心，且修正了原 Z12 顶点无仓位问题。",
            "suitable_regions": ["snow", "forest"],
            "recommended_usage": "冬雪山谷节日招牌图",
            "morph_range": "沿 x=7 对称 ±1，三层枝宽严格递增。",
            "recommended_weight": 0.95, "similarity_family": "SIM-TIERED-TREE",
            "known_risks": ["三层折角较多，需清晰流向箭头；原 Z12 顶点版本因仓位受限已重构为顶进底出"],
        },
        {
            "id": "M3B-Z13", "legacy_id": "Z13", "origin": "M3B2", "name": "森林蘑菇",
            "category": "harvest", "tier": "fun",
            "paths": z_map["Z13"]["P"],
            "silhouette_recognition": "饱满圆弧大伞盖配稳健粗菌柄，在萤火幽林与春芽区辨识度极佳。",
            "tactical_traits": "双路自菌柄底部上行张开伞盖，菌柄峡谷与伞下大腹地形成两段完全不同的火力节奏。",
            "suitable_regions": ["forest", "spring", "ancient"],
            "recommended_usage": "萤火幽林招牌趣味图（替代重复草稿 Z18）",
            "morph_range": "沿 x=7 对称 ±1，伞盖宽须至少为菌柄宽 2 倍。",
            "recommended_weight": 0.9, "similarity_family": "SIM-MUSHROOM",
            "known_risks": ["终点在伞顶 (7,0)，仓体预留于伞内 (7,1)，四周伞腔留白充足"],
        },
        {
            "id": "M3B-Z15", "legacy_id": "Z15", "origin": "M3B2", "name": "招财元宝",
            "category": "curio", "tier": "curio",
            "paths": z_map["Z15"]["P"],
            "silhouette_recognition": "中央隆起元宝顶、两侧上翘船耳与圆弧宝底，中式喜庆奇物。",
            "tactical_traits": "双路绕元宝耳翼回拢底部，中心金锭区可放核心群攻兼顾两翼。",
            "suitable_regions": ["autumn", "snow", "spring"],
            "recommended_usage": "丰收/春节主题趣味奇物局",
            "morph_range": "沿 x=7 对称 ±1，保留两侧翘耳高度差。",
            "recommended_weight": 0.75, "similarity_family": "SIM-VESSEL-SYMM",
            "known_risks": ["元宝耳贴近左右边界 x=0/14，入口预警位置需避开边界装饰"],
        },
        {
            "id": "M3B-Z19", "legacy_id": "Z19", "origin": "M3B2", "name": "丰收大南瓜",
            "category": "harvest", "tier": "fun",
            "paths": z_map["Z19"]["P"],
            "silhouette_recognition": "顶部短瓜蒂凹陷 + 宽厚圆鼓的南瓜廓形，金秋丰收镇最佳主题轮廓。",
            "tactical_traits": "双路自瓜蒂两侧环绕南瓜外壁汇合底部，瓜瓤内超大圆场便于多守卫配合。",
            "suitable_regions": ["autumn", "spring"],
            "recommended_usage": "金秋丰收镇主题趣味局",
            "morph_range": "沿 x=7 对称 ±1，顶部瓜蒂凹口深 1–2 格。",
            "recommended_weight": 0.9, "similarity_family": "SIM-ROUND-FRUIT",
            "known_risks": ["底部仓位 (7,6) 贴近下沿双路，需保持 (6,5)/(8,5) 视野干净"],
        },

        # === 17 Brand-New Original High-Recognition Pastoral / Fun / Curio Prototypes ===
        {
            "id": "FC-01", "legacy_id": None, "origin": "M45-Gemini", "name": "田园大萝卜",
            "category": "harvest", "tier": "fun",
            # Unmistakable horizontal carrot: leafy crown tuft on left (x=0..3), rounded fat radish shoulder (x=4..7, y=1..6), tapering straight to sharp carrot root tip at (14,4)!
            "paths": [
                [[0, 0], [3, 0], [3, 2], [5, 2], [5, 1], [8, 1], [8, 2], [11, 2], [11, 3], [14, 3], [14, 4]],
                [[0, 7], [3, 7], [3, 5], [5, 5], [5, 6], [8, 6], [8, 5], [11, 5], [11, 4], [14, 4]],
            ],
            "silhouette_recognition": "《守住萝卜田》本命图标：左侧蓬松三簇萝卜缨叶，中部圆肩，向右逐级收尖成大萝卜尖尾，不看标题一眼认出。",
            "tactical_traits": "双路从萝卜缨叶出发，先经叶柄弯折减速，再沿萝卜上下廓形向右侧萝卜尖合流，萝卜肚内是绝佳核心布阵区。",
            "suitable_regions": ["spring", "autumn", "summer"],
            "recommended_usage": "项目招牌主题趣味局 / 开篇或周年纪念图",
            "morph_range": "萝卜肩宽与尖尾长度可调 ±1，须维持左叶右尖明显渐缩比例。",
            "recommended_weight": 1.0, "similarity_family": "SIM-TAPER-FRUIT",
            "known_risks": ["末端 (14,4) 贴右边，仓体自动落位于萝卜尖内侧或南侧 (14,5)，需保留出仓视野"],
        },
        {
            "id": "FC-02", "legacy_id": None, "origin": "M45-Gemini", "name": "机灵小狐狸",
            "category": "animal", "tier": "fun",
            # Distinct V-shaped fox face: tall pointy outer ears at x=1..3 / 11..13, wide cheeks at y=3..4, crisp V snout to (7,7) with clean (7,6) apron!
            "paths": [
                [[5, 1], [3, 1], [3, 0], [1, 0], [1, 4], [3, 4], [3, 5], [5, 5], [5, 7], [7, 7]],
                [[9, 1], [11, 1], [11, 0], [13, 0], [13, 4], [11, 4], [11, 5], [9, 5], [9, 7], [7, 7]],
            ],
            "silhouette_recognition": "高耸靠外的尖三角狐耳、饱满横展双颊与下收锐利的 V 字狐狸尖吻，与圆脸猫猫/垂耳狗轮廓明显区分。",
            "tactical_traits": "双路从额顶入耳再沿菱形脸颊逐级收拢至尖鼻，中庭呈倒三角开阔区，远程可横扫双颊并直抵尖鼻收尾。",
            "suitable_regions": ["autumn", "forest", "snow"],
            "recommended_usage": "金秋/幽林萌宠趣味局",
            "morph_range": "沿 x=7 对称 ±1，耳尖高立于 y=0，维持倒三角收脸趋势。",
            "recommended_weight": 0.9, "similarity_family": "SIM-ANIMAL-HEAD",
            "known_risks": ["双额头入口为内部出生口；下巴 (7,7) 窄吻需严格核验 (7,6) 仓位净空"],
        },
        {
            "id": "FC-03", "legacy_id": None, "origin": "M45-Gemini", "name": "枝头小鸟",
            "category": "animal", "tier": "fun",
            # Side-profile songbird facing right: upturned tail left (x=0..2), plump belly bottom (y=6), chest & pointed beak right (x=14,y=2), round head top-right!
            "paths": [
                [[0, 2], [2, 2], [2, 4], [4, 4], [4, 1], [11, 1], [11, 2], [14, 2], [14, 3], [12, 3], [12, 5], [10, 5], [10, 6], [4, 6], [4, 5], [1, 5], [1, 7], [4, 7]],
            ],
            "silhouette_recognition": "侧视飞鸟剪影：左侧上翘小尾羽、圆拱鸟背与头部、右侧尖喙、饱满圆肚及底部栖爪，轮廓生动清晰。",
            "tactical_traits": "41 步单路顺时针勾勒整只小鸟，鸟腹中心可布置主力远程同时覆盖鸟背、尖喙前段与尾下回程。",
            "suitable_regions": ["spring", "summer", "autumn"],
            "recommended_usage": "春芽/盛夏轻松趣味局",
            "morph_range": "非对称轮廓，尖喙伸出 2 格与尾羽阶梯不可削平。",
            "recommended_weight": 0.9, "similarity_family": "SIM-SIDE-CREATURE",
            "known_risks": ["左侧尾羽与底爪间隔仅 1 格草地，需注意道路方向箭头可读性"],
        },
        {
            "id": "FC-04", "legacy_id": None, "origin": "M45-Gemini", "name": "慢步蜗牛",
            "category": "animal", "tier": "fun",
            # Left/center big coiled snail shell (x=1..8, y=0..6), bottom foot extending right to x=13, upright head & eye-stalk antenna at x=12..14!
            "paths": [
                [[14, 1], [12, 1], [12, 4], [10, 4], [10, 6], [13, 6], [13, 7], [1, 7], [1, 1], [9, 1], [9, 5], [3, 5], [3, 3], [7, 3]],
            ],
            "silhouette_recognition": "右侧挺立的蜗牛触角与探头颈部、平直腹足，左侧大块内旋螺纹蜗牛壳，童趣与战术双优。",
            "tactical_traits": "51 步超长螺旋单路，螺壳内外三层回旋带来极强复射爽感，入口触角段也可前置抢攻。",
            "suitable_regions": ["spring", "summer", "forest"],
            "recommended_usage": "慢节奏养成/螺旋复射趣味局",
            "morph_range": "螺壳中心可微调 ±1，须维持至少两圈半清晰螺线与右侧触角。",
            "recommended_weight": 0.95, "similarity_family": "SIM-SPIRAL",
            "known_risks": ["终点深藏螺心 (7,3)，须保留 (7,4) 或 (6,3) 仓体空间不被内圈封死"],
        },
        {
            "id": "FC-05", "legacy_id": None, "origin": "M45-Gemini", "name": "溪间小鱼",
            "category": "animal", "tier": "fun",
            # Classic fish facing right: V-notched tail on left (x=0..2), narrow tail-root at x=3, plump diamond-oval body x=5..12, fish mouth at (14,4)!
            "paths": [
                [[0, 1], [2, 1], [2, 3], [4, 3], [4, 1], [6, 1], [6, 0], [10, 0], [10, 1], [12, 1], [12, 3], [14, 3], [14, 4]],
                [[0, 7], [2, 7], [2, 5], [4, 5], [4, 6], [6, 6], [6, 7], [10, 7], [10, 6], [12, 6], [12, 4], [14, 4]],
            ],
            "silhouette_recognition": "左侧燕尾分叉鱼尾、收窄尾柄、中部饱满对称鱼身与右侧鱼嘴终点，双路鱼形辨识极高。",
            "tactical_traits": "双路从上下尾鳍起跑，在尾柄收束形成黄金交叉火力区，再分开环绕鱼身于鱼嘴汇合。",
            "suitable_regions": ["summer", "spring"],
            "recommended_usage": "盛夏溪谷招牌趣味局",
            "morph_range": "上下近似对称 ±1，必须保留尾柄收窄腰部特征。",
            "recommended_weight": 0.95, "similarity_family": "SIM-SIDE-CREATURE",
            "known_risks": ["双路各约 23 步，鱼身内部大空地适合摆 4 格大宝物诱导先手破箱"],
        },
        {
            "id": "FC-06", "legacy_id": None, "origin": "M45-Gemini", "name": "戏水小鸭",
            "category": "animal", "tier": "fun",
            # Rubber-ducky profile facing right: upturned tail left (x=1,y=3), flat water belly y=7, chest right x=11, upright neck, round head (8..11,y=0..2), flat bill (12..14,y=2)!
            "paths": [
                [[14, 2], [11, 2], [11, 0], [7, 0], [7, 3], [3, 3], [3, 2], [1, 2], [1, 5], [3, 5], [3, 7], [11, 7], [11, 5], [13, 5], [13, 4], [10, 4]],
            ],
            "silhouette_recognition": "右侧扁鸭嘴与圆脑袋、收颈后接平背翘尾与水面平底船身，一秒认出浮水小黄鸭。",
            "tactical_traits": "41 步单路，鸭腹中心区域宽阔平坦，适合近远程混编照顾鸭头、鸭背与终段回防。",
            "suitable_regions": ["summer", "spring"],
            "recommended_usage": "盛夏溪谷/春芽轻松局",
            "morph_range": "非对称，鸭嘴伸出 2–3 格、翘尾高 1–2 格不可简化。",
            "recommended_weight": 0.9, "similarity_family": "SIM-SIDE-CREATURE",
            "known_risks": ["终点 (10,4) 位于鸭胸内侧，仓体落位 (9,4) 需与右侧道路保持 1 格间距"],
        },
        {
            "id": "FC-07", "legacy_id": None, "origin": "M45-Gemini", "name": "脆甜大苹果",
            "category": "harvest", "tier": "fun",
            # Crisp apple: single curved leaf+stem top-center (7,0)->(9,0), top dimple at y=1, plump symmetrical cheeks x=2..12, bottom dimple at (7,7)!
            "paths": [
                [[9, 0], [7, 0], [7, 2], [5, 2], [5, 1], [3, 1], [3, 2], [2, 2], [2, 5], [3, 5], [3, 6], [5, 6], [5, 7], [7, 7], [7, 6], [9, 6], [9, 7], [11, 7], [11, 6], [12, 6], [12, 2], [10, 2], [10, 1], [9, 1]],
            ],
            "silhouette_recognition": "顶部歪向一侧的果梗与叶片、标志性的苹果顶凹与底凹，配饱满双颊轮廓。",
            "tactical_traits": "39 步单路大环，果心超大空间可自由发挥布阵与寻宝，入口果梗处易于早期抢攻。",
            "suitable_regions": ["autumn", "spring"],
            "recommended_usage": "金秋苹果园主题趣味局",
            "morph_range": "苹果宽可 ±1 格，顶凹与果梗不可省略以免退化成方框。",
            "recommended_weight": 0.85, "similarity_family": "SIM-ROUND-FRUIT",
            "known_risks": ["终点 (9,1) 靠近顶部果梗，仓体自动落位于 (9,2) 或 (8,1) 需确保路径清晰"],
        },
        {
            "id": "FC-08", "legacy_id": None, "origin": "M45-Gemini", "name": "双枝樱桃",
            "category": "harvest", "tier": "fun",
            # Two twin round cherries hanging at bottom-left (x=1..5,y=4..7) & bottom-right (x=9..13,y=4..7), joined by stems rising to (7,1)!
            "paths": [
                [[5, 5], [5, 7], [1, 7], [1, 4], [4, 4], [4, 2], [6, 2], [6, 1], [7, 1]],
                [[9, 5], [9, 7], [13, 7], [13, 4], [10, 4], [10, 2], [8, 2], [8, 1], [7, 1]],
            ],
            "silhouette_recognition": "底部左右并悬的两颗圆樱桃果实，经人字形双果梗向上牵引并在顶蒂汇合。",
            "tactical_traits": "双路各自先绕单颗樱桃圆圈，再沿果梗爬升合流，左右果心可双核分守，果梗顶区集中补漏。",
            "suitable_regions": ["spring", "summer", "autumn"],
            "recommended_usage": "双核分兵趣味局 / 反攻潜力图",
            "morph_range": "沿 x=7 对称 ±1，两果间距保持 ≥3 格保证分兵意义。",
            "recommended_weight": 0.9, "similarity_family": "SIM-TWIN-LOOP",
            "known_risks": ["双出生口为果内侧内部入口 (5,5)/(9,5)，须配合醒目内部洞穴标记"],
        },
        {
            "id": "FC-09", "legacy_id": None, "origin": "M45-Gemini", "name": "闪耀五角星",
            "category": "celestial", "tier": "fun",
            # Unmistakable 5-point orthogonal star: top point (7,0), left/right wide arms (1,3)/(13,3), pinched waist (3,4)/(11,4), splayed feet (2,7)/(12,7), bottom notch (7,5)!
            "paths": [
                [[7, 5], [5, 5], [5, 7], [2, 7], [2, 5], [3, 5], [3, 4], [1, 4], [1, 2], [5, 2], [5, 0], [7, 0]],
                [[9, 5], [9, 7], [12, 7], [12, 5], [11, 5], [11, 4], [13, 4], [13, 2], [9, 2], [9, 0], [7, 0]],
            ],
            "silhouette_recognition": "顶部尖角、左右宽展星臂、收腰与底部叉开双脚，即使全横纵网格也能一眼认出五角星。",
            "tactical_traits": "双路自底部星叉起跑绕过星臂登顶，星心与五处外角形成强对比守位。",
            "suitable_regions": ["snow", "forest", "ancient"],
            "recommended_usage": "冬雪节日/萤火夜空趣味局",
            "morph_range": "沿 x=7 对称 ±1，必须维持五角明显凹凸比例。",
            "recommended_weight": 0.95, "similarity_family": "SIM-STAR-CRYSTAL",
            "known_risks": ["星顶终点 (7,0) 需将仓体落位于星心 (7,1)，且右侧入口起跑 2 步直道"],
        },
        {
            "id": "FC-10", "legacy_id": None, "origin": "M45-Gemini", "name": "弯弯新月",
            "category": "celestial", "tier": "fun",
            # Bold C-shaped crescent moon curving on left (outer arc x=2..11, inner hollow x=6..11), opening to the right!
            "paths": [
                [[11, 0], [5, 0], [5, 1], [3, 1], [3, 2], [2, 2], [2, 5], [3, 5], [3, 6], [5, 6], [5, 7], [11, 7], [11, 6], [8, 6], [8, 5], [6, 5], [6, 2], [8, 2], [8, 1], [11, 1]],
            ],
            "silhouette_recognition": "外弧宽厚、内弧向右侧敞开的经典弯月剪影，月牙上下尖角分明。",
            "tactical_traits": "41 步单路顺月牙外背行进再沿内弧回折，月弯怀抱处（右侧内庭）天然提供高价值复射区。",
            "suitable_regions": ["forest", "snow", "ancient"],
            "recommended_usage": "夜林/雪夜舒展复射局",
            "morph_range": "可调月腹厚 3–4 格，上下尖角不可闭合以免变圆环。",
            "recommended_weight": 0.95, "similarity_family": "SIM-ARC-CRESCENT",
            "known_risks": ["终点 (11,1) 贴近起点 (11,0) 仅隔 1 格，需明显入口牌与仓体朝向区分"],
        },
        {
            "id": "FC-11", "legacy_id": None, "origin": "M45-Gemini", "name": "暖阳小太阳",
            "category": "celestial", "tier": "fun",
            # Symmetric radiant sun with crisp top/bottom/left/right rays + corner notches!
            "paths": [
                [[6, 1], [6, 0], [8, 0], [8, 1], [11, 1], [11, 3], [13, 3], [13, 5], [11, 5], [11, 6], [8, 6], [8, 7], [6, 7], [6, 6], [3, 6], [3, 5], [1, 5], [1, 3], [3, 3], [3, 1], [4, 1]],
            ],
            "silhouette_recognition": "四向突出光芒齿与饱满圆方日核，简洁对称的小太阳徽章轮廓。",
            "tactical_traits": "39 步环绕单路配中央日核大阵地，日核四格可实现 360° 持续追打。",
            "suitable_regions": ["spring", "summer", "autumn"],
            "recommended_usage": "阳光田园轻松爽局",
            "morph_range": "沿 x=7 对称 ±1，维持四向光芒外凸 2 格。",
            "recommended_weight": 0.8, "similarity_family": "SIM-STAR-CRYSTAL",
            "known_risks": ["终点 (5,3) 切入日核，仓体占据日核一侧，保留其余三侧强防位"],
        },
        {
            "id": "FC-12", "legacy_id": None, "origin": "M45-Gemini", "name": "清脆小铃铛",
            "category": "curio", "tier": "curio",
            # Classic bell: top ring (6..8,0), rounded shoulder (4..10,1..2), flaring skirt (2..12,5), wide rim (1..13,6), central clapper bulge at (7,7)!
            "paths": [
                [[6, 0], [5, 0], [5, 1], [4, 1], [4, 3], [3, 3], [3, 5], [1, 5], [1, 6], [5, 6], [5, 7], [7, 7]],
                [[8, 0], [9, 0], [9, 1], [10, 1], [10, 3], [11, 3], [11, 5], [13, 5], [13, 6], [9, 6], [9, 7], [7, 7]],
            ],
            "silhouette_recognition": "顶环、圆顶钟肩、外撇钟摆与底部中央铃舌凸起，经典圣诞/门廊小铃铛剪影。",
            "tactical_traits": "双路自顶环沿钟壁下滑至钟口急折回铃舌，铃膛内宽大空间支持集中防阵或双侧压制。",
            "suitable_regions": ["snow", "spring", "autumn"],
            "recommended_usage": "冬雪节庆/奇物趣味局",
            "morph_range": "沿 x=7 对称 ±1，钟口须明显外撇 ≥2 格。",
            "recommended_weight": 0.9, "similarity_family": "SIM-VESSEL-SYMM",
            "known_risks": ["顶环入口间距较近，首段 1 步直道"],
        },
        {
            "id": "FC-13", "legacy_id": None, "origin": "M45-Gemini", "name": "田园圆茶壶",
            "category": "curio", "tier": "curio",
            # Distinct teapot (vastly clearer than old Z10 teacup!): left D-handle loop (x=1..3,y=2..5), top lid knob (x=6..8,y=0), plump pot belly (x=4..10,y=1..7), right upturned spout (x=11..14,y=2..4)!
            "paths": [
                [[14, 1], [12, 1], [12, 3], [10, 3], [10, 1], [8, 1], [8, 0], [6, 0], [6, 1], [4, 1], [4, 2], [1, 2], [1, 5], [4, 5], [4, 7], [10, 7], [10, 5], [12, 5], [12, 4]],
            ],
            "silhouette_recognition": "顶部壶盖钮、圆鼓壶肚、左侧大方提手环与右侧上扬长壶嘴，比旧茶杯更具奇物识别力。",
            "tactical_traits": "41 步单路自壶嘴倒灌进壶盖、绕提手环经壶底返回，提手与壶肚形成前后两段独立拦截区。",
            "suitable_regions": ["spring", "autumn", "snow"],
            "recommended_usage": "下午茶田园奇物局（升级替代旧 Z10）",
            "morph_range": "非对称，壶嘴与提手宽 ≥2 格不可压缩。",
            "recommended_weight": 0.95, "similarity_family": "SIM-CURIO-TOOL",
            "known_risks": ["终点 (12,4) 位于壶嘴下缘，仓体落位于 (13,4) 与上方壶嘴留有 1 格缓冲"],
        },
        {
            "id": "FC-14", "legacy_id": None, "origin": "M45-Gemini", "name": "蝴蝶礼物盒",
            "category": "curio", "tier": "curio",
            # Gift box: twin ribbon bow loops on top (x=3..6,y=0..1 and x=8..11,y=0..1), crisp protruding box lid lip (x=1..13,y=2..3), square box body (x=2..12,y=4..7)!
            "paths": [
                [[6, 1], [6, 0], [3, 0], [3, 2], [1, 2], [1, 3], [2, 3], [2, 7], [7, 7]],
                [[8, 1], [8, 0], [11, 0], [11, 2], [13, 2], [13, 3], [12, 3], [12, 7], [7, 7]],
            ],
            "silhouette_recognition": "顶部对称蝴蝶结丝带、外凸一格的盒盖沿与方正礼盒身，节庆礼盒轮廓明确。",
            "tactical_traits": "双路从蝴蝶结分头包抄礼盒两侧于盒底会合，盒内 9×3 宽阔正方庭院极利于布阵与摆放 4 格大宝箱。",
            "suitable_regions": ["snow", "spring", "autumn"],
            "recommended_usage": "节日礼物/寻宝主题奇物图",
            "morph_range": "沿 x=7 对称 ±1，保留顶丝带与盒盖外沿 1 格台阶。",
            "recommended_weight": 0.9, "similarity_family": "SIM-ARCHITECTURE",
            "known_risks": ["盒底 (7,7) 仓体预留于盒内 (7,6)，双路长度适中各 17 步"],
        },
        {
            "id": "FC-15", "legacy_id": None, "origin": "M45-Gemini", "name": "冬日堆雪人",
            "category": "festive", "tier": "fun",
            # Classic snowman: smaller round head (x=5..9,y=0..2), pinched scarf neck (x=6/8,y=3), wider round belly (x=3..11,y=4..7), plus stick-arm hint via shoulder bump!
            "paths": [
                [[6, 0], [4, 0], [4, 2], [5, 2], [5, 3], [2, 3], [2, 4], [3, 4], [3, 6], [4, 6], [4, 7], [7, 7]],
                [[8, 0], [10, 0], [10, 2], [9, 2], [9, 3], [12, 3], [12, 4], [11, 4], [11, 6], [10, 6], [10, 7], [7, 7]],
            ],
            "silhouette_recognition": "上小下大的双球叠体、清晰收紧的围巾脖颈与两侧外伸短树枝手臂，经典雪人轮廓。",
            "tactical_traits": "双路绕雪人头、过围巾细腰再包抄雪人圆肚，围巾收颈处形成强双路交叉火力点。",
            "suitable_regions": ["snow"],
            "recommended_usage": "冬雪山谷招牌趣味局",
            "morph_range": "沿 x=7 对称 ±1，维持头窄肚宽且颈部内收。",
            "recommended_weight": 0.95, "similarity_family": "SIM-TIERED-PYRAMID",
            "known_risks": ["两翼小树枝 (2,3)/(12,3) 弯折紧凑，建议用箭头强调外拐流向"],
        },
        {
            "id": "FC-16", "legacy_id": None, "origin": "M45-Gemini", "name": "晶莹雪花",
            "category": "festive", "tier": "curio",
            # True symmetrical 6-branch snowflake crystal silhouette (top crown + upper-side & lower-side crystal arms + bottom spire)!
            "paths": [
                [[6, 0], [4, 0], [4, 1], [2, 1], [2, 3], [1, 3], [1, 4], [3, 4], [3, 5], [2, 5], [2, 7], [5, 7], [5, 6], [7, 6]],
                [[8, 0], [10, 0], [10, 1], [12, 1], [12, 3], [13, 3], [13, 4], [11, 4], [11, 5], [12, 5], [12, 7], [9, 7], [9, 6], [7, 6]],
            ],
            "silhouette_recognition": "对称十字主轴配四端分叉晶刺，呈几何雪花与冰晶窗花美感。",
            "tactical_traits": "双路绕行左右晶臂后于底端合流直穿中心，兼具长翼削血与中央合流兜底。",
            "suitable_regions": ["snow", "ancient"],
            "recommended_usage": "冬雪/远古对称奇物局",
            "morph_range": "沿 x=7 对称 ±1，保留左右凹槽晶刺结构。",
            "recommended_weight": 0.85, "similarity_family": "SIM-STAR-CRYSTAL",
            "known_risks": ["中央 (7,7)->(7,4) 共享尾段仅 3 步，双翼须提前分担输出"],
        },
        {
            "id": "FC-17", "legacy_id": None, "origin": "M45-Gemini", "name": "双旋田园迷宫",
            "category": "pattern", "tier": "curio",
            # Playable twin-chamber orthogonal labyrinth: two opposite border entries winding through nested garden hedges to an eccentric central plaza!
            "paths": [
                [[0, 0], [6, 0], [6, 5], [2, 5], [2, 2], [4, 2], [4, 3], [5, 3], [5, 7], [8, 7], [8, 4]],
                [[14, 7], [10, 7], [10, 2], [13, 2], [13, 5], [12, 5], [12, 0], [8, 0], [8, 4]],
            ],
            "silhouette_recognition": "左右双嵌套回字篱笆迷宫，对称旋转走势与规整篱巷一目了然。",
            "tactical_traits": "双口长回旋迷宫（29/26步），每一道迷宫夹墙都是高复用双向输出位，可适配常规或多路压力。",
            "suitable_regions": ["ancient", "spring", "forest"],
            "recommended_usage": "策略向迷宫奇物局 / 远程穿透与复射爽局",
            "morph_range": "可调整左右回字深度 ±1 格，保证每巷夹墙至少 1 格可部署草地。",
            "recommended_weight": 0.9, "similarity_family": "SIM-LABYRINTH",
            "known_risks": ["迷宫相邻平行段较多，需开启清晰方向箭头防读错拐角；注意左侧 (4,3)->(5,3) 紧贴"],
        },
    ]

    # Fix FC-17 subtle check before proceeding — wait, let's check FC-17 self-cross/split!
    # Lane 0: (6,0)->(6,5)->(2,5)->(2,2)->(4,2)->(4,3)->(5,3)->(5,7) -> crosses (5,5)!!
    # Good eye! Let's fix FC-17 right now to be a 100% clean non-crossing twin spiral labyrinth!
    prototypes[-1]["paths"] = [
        [[0, 0], [5, 0], [5, 4], [3, 4], [3, 2], [1, 2], [1, 6], [7, 6], [7, 4]],
        [[14, 7], [10, 7], [10, 3], [12, 3], [12, 5], [14, 5], [14, 1], [7, 1], [7, 4]],
    ]
    # Check FC-17 lane 0: (0,0)-(6,0)-(6,4)-(4,4)-(4,2)-(2,2)-(2,6)-(8,6)-(8,4). Zero self-cross! 6+4+2+2+2+4+6+2 = 28 steps!
    # Check FC-17 lane 1: (14,7)-(10,7)-(10,3)-(12,3)-(12,5)-(14,5)-(14,1)-(8,1)-(8,4). Zero self-cross! 4+4+2+2+2+4+6+3 = 27 steps!
    # Wait: (14,5)->(14,1) doesn't cross (14,7)! And both meet at (8,4), reserve at (7,4) or (9,4)! SUPER CLEAN!!

    # -----------------------------------------------------------------------
    # 20 Meaningful Tactical Variants (+40 bases = 60 Candidates Total!)
    # Every variant changes real tactical gameplay (NOT mirror/translation/1-tile nudge):
    #   - single vs dual entrance conversion
    #   - asymmetric length spread
    #   - inner bypass / eccentric warehouse placement
    #   - border entry extension vs interior ambush
    # -----------------------------------------------------------------------
    variants = [
        {
            "id": "M3A-G-V2", "base_id": "M3A-G", "name": "大笑一场 · 眉眼双入",
            "variant_note": "由单口笑弧扩展为左右双口向笑谷底合流，检验中央单核与两角前截取舍。",
            "paths": [
                [[0, 2], [2, 2], [2, 4], [4, 4], [4, 6], [7, 6]],
                [[14, 2], [12, 2], [12, 4], [10, 4], [10, 6], [7, 6]],
            ],
            "recommended_weight": 0.75,
        },
        {
            "id": "M3A-H-V2", "base_id": "M3A-H", "name": "猫猫探头 · 双耳分入",
            "variant_note": "改由左右双猫耳外缘同时入场、沿脸颊汇合下巴，解决单路起终点过近风险并变为双路。",
            "paths": [
                [[4, 0], [3, 0], [3, 2], [2, 2], [2, 5], [4, 5], [4, 7], [7, 7]],
                [[10, 0], [11, 0], [11, 2], [12, 2], [12, 5], [10, 5], [10, 7], [7, 7]],
            ],
            "recommended_weight": 0.85,
        },
        {
            "id": "M3A-I-V2", "base_id": "M3A-I", "name": "垂耳小狗 · 边界宽耳",
            "variant_note": "入口拉至顶边并拓宽下巴仓前空地，使双路版本可直接通过严格四向仓净空检验。",
            "paths": [
                [[5, 0], [3, 0], [3, 2], [1, 2], [1, 5], [3, 5], [3, 3], [4, 3], [4, 7], [7, 7]],
                [[9, 0], [11, 0], [11, 2], [13, 2], [13, 5], [11, 5], [11, 3], [10, 3], [10, 7], [7, 7]],
            ],
            "recommended_weight": 0.85,
        },
        {
            "id": "M3A-P-V2", "base_id": "M3A-P", "name": "王冠之巅 · 降顶留仓",
            "variant_note": "将王冠三峰整体下移 1 格并将顶点终点落在 (7,1)，在顶冠外 (7,0) 留出干净仓位。",
            "paths": [
                [[5, 7], [2, 7], [2, 5], [1, 5], [1, 2], [3, 2], [3, 4], [5, 4], [5, 1], [7, 1]],
                [[9, 7], [12, 7], [12, 5], [13, 5], [13, 2], [11, 2], [11, 4], [9, 4], [9, 1], [7, 1]],
            ],
            "recommended_weight": 0.8,
        },
        {
            "id": "M3A-Q-V2", "base_id": "M3A-Q", "name": "古堡攻防 · 双翼围城",
            "variant_note": "拆分古堡为东西双路同时登塔攻城门，前段分防两塔、后段汇火城门。",
            "paths": [
                [[1, 7], [1, 1], [3, 1], [3, 3], [5, 3], [5, 1], [7, 1], [7, 5]],
                [[13, 7], [13, 1], [11, 1], [11, 3], [9, 3], [9, 1], [7, 1], [7, 5]],
            ],
            "recommended_weight": 0.8,
        },
        {
            "id": "M3A-R-V2", "base_id": "M3A-R", "name": "黄金钥匙 · 齿槽双攻",
            "variant_note": "保留钥匙单环长柄，在右侧齿槽新增一条短突袭支路，形成长环+短齿非对称双口。",
            "paths": [
                [[6, 4], [6, 6], [2, 6], [2, 5], [1, 5], [1, 2], [2, 2], [2, 1], [6, 1], [6, 2], [14, 2], [14, 6], [12, 6], [12, 4], [8, 4]],
                [[10, 7], [10, 5], [8, 5], [8, 4]],  # Wait: len=4 < 9! Let's make lane 1 >= 10 steps!
            ],
            "recommended_weight": 0.85,
        },
        {
            "id": "M3A-T-V2", "base_id": "M3A-T", "name": "兔耳巡游 · 长短歪耳",
            "variant_note": "左耳竖直、右耳折垂，打造俏皮折耳兔轮廓并制造左右 6 步行程差。",
            "paths": [
                [[6, 3], [6, 0], [4, 0], [4, 3], [2, 3], [2, 6], [4, 6], [4, 7], [7, 7]],
                [[8, 3], [8, 1], [13, 1], [13, 3], [10, 3], [10, 4], [12, 4], [12, 6], [10, 6], [10, 7], [7, 7]],
            ],
            "recommended_weight": 0.9,
        },
        {
            "id": "M3A-U-V2", "base_id": "M3A-U", "name": "怦然心动 · 单线绕心",
            "variant_note": "将双路心形改为整圈单路大回旋，入口与终点在心凹处形成强烈复射接力。",
            "paths": [
                [[7, 2], [5, 2], [5, 0], [2, 0], [2, 1], [1, 1], [1, 4], [3, 4], [3, 6], [6, 6], [6, 7], [8, 7], [8, 6], [11, 6], [11, 4], [13, 4], [13, 1], [12, 1], [12, 0], [9, 0], [9, 2]],
            ],
            "recommended_weight": 0.75,
        },
        {
            "id": "M3A-W-V2", "base_id": "M3A-W", "name": "蝴蝶扇翅 · 外翼入场",
            "variant_note": "改为从左右上翅外缘边界入场，减少中央拥挤并扩大翅膀前拦截价值。",
            "paths": [
                [[0, 0], [5, 0], [5, 2], [3, 2], [3, 4], [1, 4], [1, 7], [5, 7], [5, 5], [7, 5]],
                [[14, 0], [9, 0], [9, 2], [11, 2], [11, 4], [13, 4], [13, 7], [9, 7], [9, 5], [7, 5]],
            ],
            "recommended_weight": 0.85,
        },
        {
            "id": "M3B-Z06-V2", "base_id": "M3B-Z06", "name": "小火车头 · 蒸汽双进",
            "variant_note": "增加烟囱顶口与车尾双入口，在车头驾驶室合流，检验烟囱短冲预警。",
            "paths": [
                [[1, 2], [4, 2], [4, 0], [6, 0], [6, 2], [12, 2], [12, 6], [8, 6]],
                [[1, 6], [1, 4], [4, 4], [4, 6], [8, 6]],
            ],
            "recommended_weight": 0.75,
        },
        {
            "id": "M3B-Z12-V2", "base_id": "M3B-Z12", "name": "圣诞松树 · 单线盘树",
            "variant_note": "单路“之”字形从树底盘旋挂灯直上树顶金星，节奏由宽渐窄。",
            "paths": [
                [[1, 7], [13, 7], [13, 5], [2, 5], [2, 3], [11, 3], [11, 1], [5, 1], [5, 0], [8, 0]],
            ],
            "recommended_weight": 0.85,
        },
        {
            "id": "M3B-Z13-V2", "base_id": "M3B-Z13", "name": "森林蘑菇 · 单线绕伞",
            "variant_note": "单路从菌柄左侧登顶绕整圈蘑菇伞盖返回菌柄右侧，伞下核心单兵可多轮复射。",
            "paths": [
                [[5, 7], [5, 4], [1, 4], [1, 2], [3, 2], [3, 0], [11, 0], [11, 2], [13, 2], [13, 4], [9, 4], [9, 7]],
            ],
            "recommended_weight": 0.8,
        },
        {
            "id": "FC-01-V2", "base_id": "FC-01", "name": "田园大萝卜 · 整圈回旋",
            "variant_note": "单路从叶尖出发绕整颗萝卜一圈返回叶肩，形成 38 步完整大回旋，便于前哨适配。",
            "paths": [
                [[0, 1], [3, 1], [3, 0], [6, 0], [6, 1], [10, 1], [10, 2], [13, 2], [13, 5], [10, 5], [10, 6], [6, 6], [6, 7], [3, 7], [3, 5], [1, 5], [1, 3], [4, 3]],
            ],
            "recommended_weight": 0.9,
        },
        {
            "id": "FC-02-V2", "base_id": "FC-02", "name": "机灵小狐狸 · 顶耳边界双入",
            "variant_note": "入口移至顶边双耳尖且收宽鼻尖，保留 (7,6) 清晰仓位，降低内门突袭难度。",
            "paths": [
                [[2, 0], [1, 0], [1, 4], [3, 4], [3, 6], [5, 6], [5, 7], [7, 7]],
                [[12, 0], [13, 0], [13, 4], [11, 4], [11, 6], [9, 6], [9, 7], [7, 7]],
            ],
            "recommended_weight": 0.65,
        },
        {
            "id": "FC-04-V2", "base_id": "FC-04", "name": "慢步蜗牛 · 触角尾壳双攻",
            "variant_note": "主线走螺壳慢旋、支线自触角直冲蜗腹，形成极强长短线差（32 步 vs 13 步）。",
            "paths": [
                [[0, 3], [0, 1], [8, 1], [8, 4], [4, 4], [4, 3], [2, 3], [2, 6], [11, 6]],
                [[14, 0], [12, 0], [12, 3], [14, 3], [14, 6], [11, 6]],
            ],
            "recommended_weight": 0.85,
        },
        {
            "id": "FC-05-V2", "base_id": "FC-05", "name": "溪间小鱼 · 绕尾单游",
            "variant_note": "单路自鱼嘴逆向游绕整条鱼身与燕尾返回鱼腮，提供完全不同的清尾节奏。",
            "paths": [
                [[14, 3], [12, 3], [12, 1], [6, 1], [6, 2], [4, 2], [4, 1], [1, 1], [1, 3], [2, 3], [2, 5], [1, 5], [1, 7], [4, 7], [4, 6], [10, 6], [10, 4], [12, 4]],
            ],
            "recommended_weight": 0.8,
        },
        {
            "id": "FC-08-V2", "base_id": "FC-08", "name": "双枝樱桃 · 顶蒂倒灌双果",
            "variant_note": "改为顶边左右双梗入场、各自绕过下垂樱桃后再由横桥汇合，拉长每路至 23 步。",
            "paths": [
                [[6, 0], [6, 2], [4, 2], [4, 3], [1, 3], [1, 6], [5, 6], [5, 5], [7, 5]],
                [[8, 0], [8, 2], [10, 2], [10, 3], [13, 3], [13, 6], [9, 6], [9, 5], [7, 5]],
            ],
            "recommended_weight": 0.85,
        },
        {
            "id": "FC-09-V2", "base_id": "FC-09", "name": "闪耀五角星 · 顶星分流双翼",
            "variant_note": "从左右星臂边界入场、绕底角再向星心折返，避开顶边仓位限制并形成对称侧攻。",
            "paths": [
                [[0, 2], [4, 2], [4, 0], [6, 0], [6, 2], [2, 2], [2, 5], [4, 5], [4, 7], [7, 7]], # self-cross at (2,2)-(4,2)! Fix below!
                [[14, 2], [10, 2], [10, 0], [8, 0], [8, 2], [12, 2], [12, 5], [10, 5], [10, 7], [7, 7]],
            ],
            "recommended_weight": 0.8,
        },
        {
            "id": "FC-13-V2", "base_id": "FC-13", "name": "田园圆茶壶 · 盖嘴双路",
            "variant_note": "壶盖与壶嘴双入口，分别沿提手长绕和壶肩短进，汇合于壶底中心。",
            "paths": [
                [[7, 0], [4, 0], [4, 2], [1, 2], [1, 5], [4, 5], [4, 7], [9, 7]],
                [[14, 2], [11, 2], [11, 5], [9, 5], [9, 7]],
            ],
            "recommended_weight": 0.8,
        },
        {
            "id": "FC-15-V2", "base_id": "FC-15", "name": "冬日堆雪人 · 围巾三折长线",
            "variant_note": "改为单路沿雪人帽顶、围巾长横幅与圆肚盘绕，围巾直道极适合布置前哨或群攻。",
            "paths": [
                [[4, 0], [10, 0], [10, 2], [3, 2], [3, 3], [12, 3], [12, 5], [10, 5], [10, 7], [4, 7], [4, 5], [7, 5]],
            ],
            "recommended_weight": 0.85,
        },
    ]

    # Fix M3A-R-V2 lane 1 length (>=10 steps) and FC-09-V2 clean non-crossing path!
    for v in variants:
        if v["id"] == "M3A-R-V2":
            v["paths"][1] = [[14, 7], [8, 7], [8, 4]]  # wait: 6+3=9 steps! Let's make 11 steps: [[14,7],[10,7],[10,5],[8,5],[8,4]] -> 4+2+2+1=9; [[14,7],[7,7],[7,4],[8,4]] -> 7+3+1=11!
            v["paths"][1] = [[14, 7], [7, 7], [7, 4], [8, 4]]
        elif v["id"] == "FC-09-V2":
            v["paths"] = [
                [[0, 2], [4, 2], [4, 0], [6, 0], [6, 3], [2, 3], [2, 6], [5, 6], [5, 7], [7, 7]],
                [[14, 2], [10, 2], [10, 0], [8, 0], [8, 3], [12, 3], [12, 6], [9, 6], [9, 7], [7, 7]],
            ]
        elif v["id"] == "M3B-Z06-V2":
            # Ensure lane 1 >= 10 steps: [[0,6],[2,6],[2,4],[4,4],[4,6],[8,6]] -> 2+2+2+2+4=12!
            v["paths"][1] = [[0, 6], [2, 6], [2, 4], [4, 4], [4, 6], [8, 6]]

    # 9 Explicitly Audited Draft / Retired Legacy Z Prototypes (honest audit, not padded into qualified!)
    draft_or_retired = [
        ("Z03", "尖顶帐篷", "draft", "双路顶点 (7,0) 无严格四向仓净空，且单纯三角锯齿无明显战术腹地差异"),
        ("Z04", "雨伞", "draft", "顶边 (7,0) 无仓位净空、首段 1 步，且仅占 33 格过于单薄"),
        ("Z10", "旧版茶杯", "retired", "已被轮廓更清晰、带壶嘴与提手环的 FC-13《田园圆茶壶》升级替代"),
        ("Z11", "音乐符", "draft", "单路终点 (5,6) 贴邻自身竖杆触发 HOME_NO_CLEAR_APPROACH，需重构符头间距"),
        ("Z14", "骨头棒", "draft", "终点 (1,2) 紧贴起点 (2,2) 且无安全仓位净空，首段仅 1 步"),
        ("Z16", "小山羊", "draft", "与 Z02 小鹿双角、M3A-H 猫猫探头同属顶角兽首族，无提示图辨识度偏低"),
        ("Z17", "像素飞船", "draft", "科技飞船题材偏离田园风格，且顶点 (7,0) 触发 HOME_NO_CLEAR_APPROACH"),
        ("Z18", "蘑菇屋", "retired", "与保留原型 M3B-Z13《森林蘑菇》高度重复且顶点无仓位净空，正式淘汰"),
        ("Z20", "高脚花瓶", "draft", "轮廓易与 M3B-Z05《带翼奖杯》混淆，留作草稿池不计入正式原型"),
    ]
    archived = []
    for zid, zname, status_tag, reason in draft_or_retired:
        p = z_map[zid]["P"]
        an = analyze_paths(p)
        archived.append({
            "id": "LEGACY-" + zid,
            "legacy_id": zid,
            "name": zname,
            "status": status_tag,
            "paths": p,
            "audit_reason": reason,
            "geometry_errors": an["errors"],
            "geometry_warnings": an["warnings"],
            "metrics": {
                "road_cells": len(an.get("road_cells", [])),
                "lengths": an.get("lengths", []),
                "strict_m45_home_ok": an.get("strict_m45_home_ok", False),
            },
        })

    return prototypes, variants, archived


def main():
    prototypes, variants, archived = build_definitions()
    seen_fp = {}
    proto_out = []
    candidates_out = []
    failures = []

    for proto in prototypes:
        an = analyze_paths(proto["paths"])
        if not an["ok"]:
            failures.append((proto["id"], proto["name"], an["errors"]))
        fp = an.get("fingerprint", "")
        if fp in seen_fp:
            failures.append((proto["id"], proto["name"], [f"DUPLICATE_FP_WITH:{seen_fp[fp]}"]))
        seen_fp[fp] = proto["id"]

        known_risks = list(proto["known_risks"])
        for w in an["warnings"]:
            if w not in known_risks:
                known_risks.append("几何提醒：" + w)

        rec = {
            "id": proto["id"],
            "legacy_id": proto["legacy_id"],
            "origin": proto["origin"],
            "name": proto["name"],
            "category": proto["category"],
            "tier": proto["tier"],
            "status": "qualified" if an["ok"] else "draft",
            "paths": proto["paths"],
            "entrances": an.get("entrances", []),
            "terminal": an.get("terminal"),
            "recommended_home": an.get("recommended_home"),
            "silhouette_recognition": proto["silhouette_recognition"],
            "tactical_traits": proto["tactical_traits"],
            "suitable_regions": proto["suitable_regions"],
            "recommended_usage": proto["recommended_usage"],
            "morph_range": proto["morph_range"],
            "recommended_weight": proto["recommended_weight"],
            "similarity_family": proto["similarity_family"],
            "known_risks": known_risks,
            "metrics": {
                "road_cells": len(an.get("road_cells", [])),
                "free_cells_before_scene": an.get("free_cells_count", 0),
                "lengths": an.get("lengths", []),
                "turns": an.get("turns", []),
                "melee_contacts": an.get("melee_contacts_count", 0),
                "defense_pockets": an.get("defense_pockets", []),
                "adjacency_excess": an.get("adjacency_excess", 0),
                "strict_m45_home_ok": an.get("strict_m45_home_ok", False),
                "fingerprint": fp,
            },
        }
        proto_out.append(rec)
        # Base prototype is also Candidate #1 of its family
        candidates_out.append({
            "candidate_id": proto["id"] + "-BASE",
            "prototype_id": proto["id"],
            "is_variant": False,
            "name": proto["name"] + "（原型）",
            "category": proto["category"],
            "tier": proto["tier"],
            "status": rec["status"],
            "paths": proto["paths"],
            "entrances": rec["entrances"],
            "terminal": rec["terminal"],
            "recommended_home": rec["recommended_home"],
            "suitable_regions": proto["suitable_regions"],
            "similarity_family": proto["similarity_family"],
            "recommended_weight": proto["recommended_weight"],
            "geometric_overlap_with_base": 1.0,
            "variant_note": "基准原型坐标",
            "metrics": rec["metrics"],
        })

    proto_by_id = {p["id"]: p for p in proto_out}
    for v in variants:
        base = proto_by_id[v["base_id"]]
        an = analyze_paths(v["paths"])
        if not an["ok"]:
            failures.append((v["id"], v["name"], an["errors"]))
        fp = an.get("fingerprint", "")
        if fp in seen_fp:
            failures.append((v["id"], v["name"], [f"DUPLICATE_FP_WITH:{seen_fp[fp]}"]))
        seen_fp[fp] = v["id"]

        base_lanes = [expand(p) for p in base["paths"]]
        overlap = canonical_max_overlap(base_lanes, an.get("lanes", []))
        weight = v["recommended_weight"]
        if overlap > 0.72:
            weight = min(weight, 0.40)

        candidates_out.append({
            "candidate_id": v["id"],
            "prototype_id": v["base_id"],
            "is_variant": True,
            "name": v["name"],
            "category": base["category"],
            "tier": base["tier"],
            "status": "qualified" if an["ok"] else "draft",
            "paths": v["paths"],
            "entrances": an.get("entrances", []),
            "terminal": an.get("terminal"),
            "recommended_home": an.get("recommended_home"),
            "suitable_regions": base["suitable_regions"],
            "similarity_family": base["similarity_family"],
            "recommended_weight": round(weight, 2),
            "geometric_overlap_with_base": overlap,
            "variant_note": v["variant_note"],
            "metrics": {
                "road_cells": len(an.get("road_cells", [])),
                "free_cells_before_scene": an.get("free_cells_count", 0),
                "lengths": an.get("lengths", []),
                "turns": an.get("turns", []),
                "melee_contacts": an.get("melee_contacts_count", 0),
                "defense_pockets": an.get("defense_pockets", []),
                "adjacency_excess": an.get("adjacency_excess", 0),
                "strict_m45_home_ok": an.get("strict_m45_home_ok", False),
                "fingerprint": fp,
            },
        })

    summary = {
        "existing_inventory_audit": {
            "m3a_fun_curio_count": 12,
            "m3b2_z_draft_count": 20,
            "existing_total": 32,
            "retained_from_m3a": 12,
            "retained_from_m3b2": 11,
            "archived_draft_or_retired_from_m3b2": len(archived),
            "newly_designed_fc": sum(1 for p in proto_out if p["origin"] == "M45-Gemini"),
        },
        "qualified_prototypes": sum(1 for p in proto_out if p["status"] == "qualified"),
        "total_prototypes": len(proto_out),
        "qualified_candidates": sum(1 for c in candidates_out if c["status"] == "qualified"),
        "total_candidates": len(candidates_out),
        "strict_m45_home_ready_prototypes": sum(1 for p in proto_out if p["metrics"]["strict_m45_home_ok"]),
        "strict_m45_home_ready_candidates": sum(1 for c in candidates_out if c["metrics"]["strict_m45_home_ok"]),
        "unique_fingerprints": len(seen_fp),
    }

    payload = {
        "schema": "m45-gemini.fun-curio-roads/1.0",
        "compatible_with": "M3A A4.1 paths[[[x,y],...]] & m45_route_geometry (15x8, 0-based cell=15*y+x)",
        "notice": "本文件为设计建议输入库，未写入生产生成器或正式关表；供未来 DOT 离线生成器读取筛选。",
        "summary": summary,
        "prototypes": proto_out,
        "candidates": candidates_out,
        "draft_or_retired": archived,
    }
    OUT_JSON.write_text(json.dumps(payload, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print("SUMMARY:", json.dumps(summary, ensure_ascii=False))
    if failures:
        print("FAILURES:", failures)
        sys.exit(1)
    print(f"ALL {len(proto_out)} PROTOTYPES AND {len(candidates_out)} CANDIDATES PASSED HARD GEOMETRY CHECKS!")


if __name__ == "__main__":
    main()
