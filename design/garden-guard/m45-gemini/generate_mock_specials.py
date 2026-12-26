"""Generate clearly-marked frontend mock JSON for Q04-Q08 special mechanism verification.

Uses real B2 assets from tools/m45_scene_catalog.json and real home skin metadata
(read-only) so the workbench renders authentic art while never touching game/ or DOT files.
Every mock candidate carries `"mock": true` and `"data_origin": "m45-gemini-mock"`.
"""
from __future__ import annotations

import hashlib
import json
import math
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
OUT = Path(__file__).resolve().parent / "mock_special_q04_q08.json"
CATALOG = json.loads((ROOT / "tools/m45_scene_catalog.json").read_text("utf-8-sig"))
REF_Q03 = json.loads((ROOT / "game/tests/m45_reference/Q03.json").read_text("utf-8-sig"))

TILE = 56
W, H = 15, 8


def cell(xy):
    return int(xy[1]) * W + int(xy[0])


def xy(k):
    return (k % W, k // W)


def world(k):
    x, y = xy(k) if isinstance(k, int) else k
    return [60 + TILE * x, 88 + TILE * y]


def expand(pts):
    out = [list(pts[0])]
    for a, b in pts[1:]:
        x, y = out[-1]
        while x != a or y != b:
            if a != x:
                x += 1 if a > x else -1
            else:
                y += 1 if b > y else -1
            out.append([x, y])
    return out


def sha(obj):
    raw = json.dumps(obj, ensure_ascii=False, sort_keys=True, separators=(",", ":")).encode("utf-8")
    return hashlib.sha256(raw).hexdigest()


def build_home(region, home_cell, terminal_cell, facing):
    skin_id = f"s74_landmark_home_{region}_default"
    skin = CATALOG["homes"][skin_id]
    view = skin["views"][facing]
    cx, cy = world(home_cell)
    w, h = 92.0, 82.0
    if "source_size" in view and view["source_size"][0] > 0:
        ratio = view["source_size"][1] / view["source_size"][0]
        h = round(w * ratio, 1)
    rect = [round(cx - w / 2, 1), round(cy - h / 2 - 6, 1), round(w, 1), round(h, 1)]
    tx, ty = world(terminal_cell)
    mid_x, mid_y = (cx + tx) / 2, (cy + ty) / 2
    if facing in ("east", "west"):
        sill = [[mid_x, mid_y - 16], [mid_x, mid_y + 16]]
    else:
        sill = [[mid_x - 16, mid_y], [mid_x + 16, mid_y]]
    skin_fits = {}
    for sid, hmeta in CATALOG["homes"].items():
        if hmeta["region"] != region:
            continue
        hv = hmeta["views"][facing]
        skin_fits[sid] = {
            "path": hv["path"],
            "facing": facing,
            "world_rect": rect,
            "source_crop": hv.get("source_crop"),
            "sill_world": sill,
            "fit_kind": "mock-preview",
            "covered_legal_foot_cells": [],
            "cap_uncovered_samples": 0,
            "other_road_footprints": [],
            "treasure_envelope_conflicts": [],
            "exposed_south_spur_px": 18 if facing == "south" else None,
        }
    hx, hy = xy(home_cell)
    avoid = [home_cell]
    if hy > 0:
        avoid.append(cell((hx, hy - 1)))
    return {
        "skin_id": skin_id,
        "path": view["path"],
        "facing": facing,
        "world_rect": rect,
        "source_crop": view.get("source_crop"),
        "sill_world": sill,
        "terminal_cell": terminal_cell,
        "avoid_cells": sorted(set(avoid)),
        "covered_legal_foot_cells": [],
        "skin_fits": skin_fits,
        "fit_kind": "mock-preview",
    }


def find_slot(nx, ny, forbidden, pref_xy=None):
    best = None
    for y in range(H - ny + 1):
        for x in range(W - nx + 1):
            occ = [cell((x + dx, y + dy)) for dy in range(ny) for dx in range(nx)]
            if any(k in forbidden for k in occ):
                continue
            score = 0
            if pref_xy is not None:
                score = -(abs(x - pref_xy[0]) + abs(y - pref_xy[1]))
            cand = (score, -y, -x, cell((x, y)), occ)
            if best is None or cand > best:
                best = cand
    return (best[3], best[4]) if best else (None, None)


def build_scene(region, road_cells, reserved_cells, protected_cells, desired_placements, home_obj):
    z = CATALOG["regions"][region]
    objects = []
    resources = {}
    solid = set()
    forbidden = set(road_cells) | set(reserved_cells) | set(protected_cells)
    groups_map = {}
    for gid, alias, pref_xy, kind, role in desired_placements:
        meta = z["art"][alias]
        nx, ny = meta["footprint"]
        anchor_k, occ = find_slot(nx, ny, forbidden, pref_xy)
        if anchor_k is None:
            continue
        src = CATALOG["sources"][meta["path"]]
        resources[alias] = {**meta, "source_size": src["source_size"], "tight_alpha_bbox": src["tight_alpha_bbox"]}
        if kind == "solid":
            solid.update(occ)
            forbidden.update(occ)
        ax, ay = xy(anchor_k)
        w, h = meta["display_size"]
        cx = 60 + (ax + (nx - 1) / 2) * TILE
        cy = 88 + (ay + (ny - 1) / 2) * TILE
        rect = [round(cx - w / 2, 1), round(cy - h / 2, 1), round(w, 1), round(h, 1)]
        obj = {
            "id": f"{gid}:{kind}:{anchor_k}:{alias}",
            "group": gid,
            "asset_id": alias,
            "asset": meta["path"],
            "role": role,
            "kind": kind,
            "world_rect": rect,
            "alpha_rect": rect,
            "footprint_cells": occ,
            "scale": [1, 1],
            "rotation": 0,
        }
        objects.append(obj)
        groups_map.setdefault(gid, []).append(obj)
    groups = []
    for gid, objs in sorted(groups_map.items()):
        xs = [o["world_rect"][0] for o in objs]
        ys = [o["world_rect"][1] for o in objs]
        rs = [o["world_rect"][0] + o["world_rect"][2] for o in objs]
        bs = [o["world_rect"][1] + o["world_rect"][3] for o in objs]
        groups.append({
            "id": gid,
            "members": [o["id"] for o in objs],
            "world_rect": [round(min(xs), 1), round(min(ys), 1), round(max(rs) - min(xs), 1), round(max(bs) - min(ys), 1)],
            "footprint_cells": sorted({k for o in objs for k in o["footprint_cells"]}),
            "roles": [o["role"] for o in objs],
            "fingerprint": sha([o["id"] for o in objs])[:24],
        })
    free = sorted(set(range(120)) - set(road_cells) - set(reserved_cells) - solid)
    blocked = [k for k in home_obj["avoid_cells"] if k in free]
    return {
        "schema": "m45.b2-scene/1",
        "region": region,
        "region_no": z["region_no"],
        "background": z["background"],
        "home": home_obj,
        "objects": objects,
        "props": [],
        "low": [],
        "accents": [],
        "edges": [],
        "groups": groups,
        "resources": resources,
        "free_cells": free,
        "solid": sorted(solid),
        "blocked_click_cells": blocked,
        "click_audit": {"covered_foot_cells": [], "obscured_item_badge_cells": [], "blocked": blocked},
        "grid": [15, 8],
        "board_size": [960, 540],
        "atmosphere": {"seed": 0, "region": region, "renderer": "mock-static-preview"},
    }


def compute_heat(expanded_lanes, free_cells, actors, high_cell):
    heat = []
    for site in free_cells:
        sx, sy = world(site)
        by = {}
        best = 0.0
        max_passes = 0
        for aid, info in actors.items():
            rad = float(info["high_radius"] if site == high_cell else info["radius"])
            covers = []
            passes = 0
            contact = None
            for lane in expanded_lanes:
                in_rng = False
                hits = 0
                lp = 0
                for idx_step, pt in enumerate(lane):
                    px, py = world(pt)
                    ok = math.hypot(px - sx, py - sy) <= rad
                    if ok:
                        hits += 1
                        if not in_rng:
                            lp += 1
                            if contact is None:
                                contact = idx_step * TILE
                    in_rng = ok
                covers.append(round(hits / max(1, len(lane)), 2))
                passes = max(passes, lp)
            if any(covers):
                by[aid] = {"radius": rad, "cover": covers, "contact_px": contact, "passes": passes}
                if info["role"] != "support":
                    best = max(best, sum(covers) / len(covers))
                    max_passes = max(max_passes, passes)
        score = round(min(98.0, 22.0 + best * 110.0 + (6.0 if max_passes >= 2 else 0.0)), 1)
        heat.append({"cell": site, "score": score, "passes": max_passes, "by_actor": by})
    heat.sort(key=lambda r: (-r["score"], r["cell"]))
    return heat


def make_candidate(spec):
    region = spec["region"]
    paths = spec["paths"]
    expanded = [expand(p) for p in paths]
    road_cells = sorted({cell(pt) for lane in expanded for pt in lane})
    road_set = set(road_cells)
    lengths = [len(lane) - 1 for lane in expanded]
    mouths = []
    seen_mouth = {}
    for li, lane in enumerate(expanded):
        mc = cell(lane[0])
        dx = lane[1][0] - lane[0][0]
        dy = lane[1][1] - lane[0][1]
        entry = {(1, 0): "east", (-1, 0): "west", (0, -1): "north", (0, 1): "south"}[(dx, dy)]
        if mc in seen_mouth:
            seen_mouth[mc]["lanes"].append(li)
        else:
            m = {"cell": mc, "lanes": [li], "entry": entry, "initial_straight": 2}
            seen_mouth[mc] = m
            mouths.append(m)
    melee = sorted({
        cell((x + dx, y + dy))
        for k in road_cells
        for x, y in [xy(k)]
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))
        if 0 <= x + dx < W and 0 <= y + dy < H and cell((x + dx, y + dy)) not in road_set
    })
    home_cell = spec["home_cell"]
    terminal_cell = spec.get("terminal_cell", cell(expanded[0][-1]))
    reserved = sorted({home_cell, *spec.get("extra_reserved", [])})
    home_obj = build_home(region, home_cell, terminal_cell, spec["home_facing"])

    # Pick conflict-free boxes (including one 2x2 large box!), seals, high cell, and districts first
    protected = set(road_cells) | set(reserved) | set(home_obj["avoid_cells"])
    for m in spec["special"].get("markers", []):
        if m.get("cell") is not None:
            protected.add(m["cell"])
        for pd in m.get("pre_deploy", []):
            protected.add(pd)

    # Validate explicit goal cells against road/reserved
    high_cell = spec["high_cell"]
    assert high_cell not in road_set and high_cell not in reserved, f"{spec['qid']} high_cell conflict"
    box_fp = spec["box_footprints"]
    box_all = {k for fp in box_fp.values() for k in fp}
    assert not (box_all & (road_set | set(reserved))), f"{spec['qid']} box conflict: {box_all & (road_set | set(reserved))}"
    seals = spec["seals"]
    assert not (set(seals) & (road_set | set(reserved) | box_all | {high_cell})), f"{spec['qid']} seal conflict"
    district_cells = {c for _, c in spec["districts"]}
    assert not (district_cells & (road_set | set(reserved) | box_all | set(seals))), f"{spec['qid']} district conflict"

    scene_protected = protected | box_all | set(seals) | {high_cell} | district_cells
    scene = build_scene(region, road_cells, reserved, scene_protected, spec["placements"], home_obj)
    solid_set = set(scene["solid"])
    free_set = set(scene["free_cells"])
    assert box_all <= free_set, f"{spec['qid']} boxes not in free"
    assert set(seals) <= free_set, f"{spec['qid']} seals not in free"
    assert high_cell in free_set, f"{spec['qid']} high not in free"

    actors = {
        k: {
            "cost": v["cost"],
            "radius": v["radius"],
            "high_radius": v["high_radius"],
            "opening_affordable": v["cost"] <= spec["opening_food"],
            "role": "support" if k in ("healer", "bell") else ("ranged" if k in ("longneck", "deepseek", "claude", "mushroom") else "front"),
        }
        for k, v in REF_Q03["actors"].items()
        if k in spec["unlocked"]
    }
    goal = {
        "kind": spec["goal_kind"],
        "home_cell": home_cell,
        "terminal_cell": terminal_cell,
        "home_facing": spec["home_facing"],
        "facility_cells": spec["facility_cells"],
        "high_cell": high_cell,
        "boxes": spec["boxes"],
        "box_footprints": box_fp,
        "seals": seals,
        "special": spec["special"],
    }
    usable_free = [k for k in scene["free_cells"] if k not in set(seals) and k not in box_all]
    heat = compute_heat(expanded, usable_free, actors, high_cell)
    districts = [
        {"role": role, "cell": c, "score": next((h["score"] for h in heat if h["cell"] == c), 75.0)}
        for role, c in spec["districts"]
    ]
    route = {
        "id": f"{spec['qid']}-mock-route",
        "family": spec["family"],
        "family_label": spec["family_label"],
        "fingerprint": sha(expanded)[:32],
        "paths": paths,
        "expanded": expanded,
        "road_cells": road_cells,
        "mouths": mouths,
        "junctions": spec.get("junctions", []),
        "terminal_cell": terminal_cell,
        "home_cell": home_cell,
        "home_facing": spec["home_facing"],
        "reserved_cells": reserved,
        "facility_cells": spec["facility_cells"],
        "lengths": lengths,
        "melee_contact_cells": [k for k in melee if k not in solid_set and k not in set(reserved)],
        "common_tail_steps": spec.get("common_tail_steps", 0),
    }
    brief = {
        "id": spec["qid"],
        "title": spec["title"],
        "region": region,
        "region_no": CATALOG["regions"][region]["region_no"],
        "goal_kind": spec["goal_kind"],
        "source": spec["source"],
        "seed": spec["seed"],
        "intent": spec["intent"],
        "exploratory": False,
        "mock": True,
        "data_origin": "m45-gemini-frontend-mock",
        "grid": [15, 8],
        "wave_minimum": 15,
    }
    report = {
        "actors": actors,
        "heat": heat,
        "advantages": [d["cell"] for d in districts],
        "districts": districts,
        "score": None,
        "rejects": [],
        "tactical_signature": {
            "ports": len(mouths),
            "lanes": len(paths),
            "length": round(sum(lengths) / len(lengths), 2),
            "spread": max(lengths) - min(lengths),
            "districts": len(districts),
            "fire_cover": round(sum(h["score"] for h in heat[:5]) / max(1, 100 * min(5, len(heat))), 3),
        },
        "coverage_scope": "模拟样本静态几何覆盖（仅用于前端特殊机制可视化验证，非DOT真实生成或实机胜负）",
        "opening_food": spec["opening_food"],
        "ranged_stop_conditions": [],
        "actual_first_contact": None,
        "natural_win": None,
    }
    waves = []
    for wi, wspec in enumerate(spec["waves"], start=1):
        spawns = []
        tick = 4
        for li, count in enumerate(wspec["by_lane"]):
            for n in range(count):
                spawns.append({
                    "at_tick": tick + n * 9 + li * 3,
                    "lane": li,
                    "enemy": wspec.get("boss") if (wspec.get("boss") and li == wspec.get("boss_lane", 0) and n == count - 1) else ("armadillo" if n % 3 == 0 else "slime"),
                })
        ports = []
        for m in mouths:
            mc_count = sum(wspec["by_lane"][l] for l in m["lanes"] if l < len(wspec["by_lane"]))
            ports.append({"cell": m["cell"], "counts": mc_count, "start_tick": 4, "tail_tick": 4 + max(1, mc_count) * 9})
        waves.append({
            "wave": wi,
            "spawns": spawns,
            "capacity": {
                "accepted": None,
                "same_tick_pairs": None,
                "severe_pairs": None,
                "ports": ports,
                "note": "前端模拟样本：未经过DOT真实承载验证",
            },
        })
    cand = {
        "schema": "garden-q/1.0-mock",
        "mock": True,
        "data_origin": "m45-gemini-frontend-mock",
        "qid": spec["qid"],
        "id": spec["id"],
        "brief": brief,
        "route": route,
        "scene": scene,
        "goal": goal,
        "wave": {"waves": waves},
        "report": report,
        "seeds": {"route": spec["seed"], "scene": spec["seed"] + 1, "atmosphere": spec["seed"] + 2, "treasure": spec["seed"] + 3, "seal": spec["seed"] + 4},
        "versions": {"contract": "garden-q/1.0-mock", "build": "m45-gemini-mock-preview"},
    }
    cand["candidate_id"] = spec["qid"] + "-mock-" + sha(cand)[:12]
    return cand


SPECS = [
    # Q04 冬雪山谷 · 反攻拆窝
    {
        "qid": "Q04",
        "id": "Q04-A",
        "title": "冬雪山谷 · 反攻拆窝",
        "region": "snow",
        "goal_kind": "counterraid",
        "source": "G212-MOCK",
        "seed": 450401,
        "intent": "双钳两翼各有一座雪地怪窝；拆西窝或拆东窝会真实扣减对应线路的增援波量，中路主压仍须守仓。",
        "family": "C",
        "family_label": "双钳抱月",
        "paths": [
            [[0, 1], [5, 1], [5, 3], [2, 3], [2, 6], [7, 6], [7, 4]],
            [[14, 6], [9, 6], [9, 4], [12, 4], [12, 1], [7, 1], [7, 4]],
        ],
        "home_cell": cell((6, 4)),
        "home_facing": "east",
        "facility_cells": [cell((5, 2)), cell((9, 5))],
        "high_cell": cell((8, 3)),
        "boxes": {"box": cell((3, 4)), "hay": cell((10, 2)), "vault": cell((1, 7))},
        "box_footprints": {"box": [cell((3, 4)), cell((4, 4)), cell((3, 5)), cell((4, 5))], "hay": [cell((10, 2))], "vault": [cell((1, 7))]},
        "seals": [cell((8, 5)), cell((6, 2))],
        "opening_food": 11,
        "unlocked": ["bigmouth", "healer", "longneck", "fog", "deepseek", "claude"],
        "districts": [("front", cell((4, 2))), ("back", cell((8, 3))), ("cross", cell((6, 5))), ("hunt", cell((5, 5)))],
        "junctions": [{"cell": cell((7, 4)), "parents": [cell((7, 5)), cell((7, 3))], "children": []}],
        "placements": [
            (1, "s74_snow_hero_snow_spa_lodge", (11, 0), "solid", "主景"),
            (1, "s74_snow_hero_warm_porch_lamp", (13, 2), "solid", "伴景"),
            (2, "star", (0, 4), "solid", "金星树"),
            (2, "littleStar", (0, 6), "solid", "小金星树"),
            (3, "spruce", (11, 5), "solid", "雪松"),
            (3, "s74_snow_hero_snow_rock", (8, 6), "solid", "雪岩"),
        ],
        "waves": [
            {"by_lane": [10, 10]},
            {"by_lane": [11, 10]},
            {"by_lane": [12, 12]},
            {"by_lane": [13, 12]},
        ],
        "special": {
            "kind": "counterraid",
            "summary": "两座可主动拆除的雪地窝点分别绑定西翼（路1）与东翼（路2）；拆窝后对应路增援永久减少，剩余总量仍≥15只。",
            "markers": [
                {"id": "den_west", "type": "den", "cell": cell((0, 1)), "label": "西翼霜窝（A）", "lane": 0, "state": "active", "hp": 120, "reduction_total": 14, "reduction_by_wave": {"2": 4, "3": 5, "4": 5}},
                {"id": "den_east", "type": "den", "cell": cell((14, 6)), "label": "东翼雪窝（B）", "lane": 1, "state": "active", "hp": 120, "reduction_total": 12, "reduction_by_wave": {"2": 3, "3": 4, "4": 5}},
                {"id": "raid_warn_1", "type": "raid_rally", "cell": cell((2, 3)), "label": "西翼折返集结点", "lane": 0},
                {"id": "raid_warn_2", "type": "raid_rally", "cell": cell((12, 4)), "label": "东翼折返集结点", "lane": 1},
            ],
            "paths": [
                {"id": "raid_lane_west", "label": "西翼霜窝增援线", "lane": 0, "den_id": "den_west", "path": [[0, 1], [5, 1], [5, 3], [2, 3], [2, 6], [7, 6], [7, 4]]},
                {"id": "raid_lane_east", "label": "东翼雪窝增援线", "lane": 1, "den_id": "den_east", "path": [[14, 6], [9, 6], [9, 4], [12, 4], [12, 1], [7, 1], [7, 4]]},
            ],
            "events": [
                {"wave": 1, "type": "choice_open", "label": "W1 备战后可择一窝点反攻，另一窝继续满额增援", "cell": cell((0, 1))},
                {"wave": 2, "type": "reinforce", "label": "W2 霜窝增援：西窝+4 / 东窝+3（拆除对应窝即真实扣减）", "lane": 0, "delta_if_demolished": {"den_west": -4, "den_east": -3}},
                {"wave": 3, "type": "reinforce", "label": "W3 霜窝增援：西窝+5 / 东窝+4（不动态补怪）", "lane": 1, "delta_if_demolished": {"den_west": -5, "den_east": -4}},
                {"wave": 4, "type": "reinforce", "label": "W4 决胜增援：西窝+5 / 东窝+5（剩单窝后每波仍≥15只）", "lane": 0, "delta_if_demolished": {"den_west": -5, "den_east": -5}},
            ],
        },
    },
    # Q05 盛夏溪谷 · 自动水闸
    {
        "qid": "Q05",
        "id": "Q05-A",
        "title": "盛夏溪谷 · 自动水闸",
        "region": "summer",
        "goal_kind": "sluice",
        "source": "G152-MOCK",
        "seed": 450501,
        "intent": "双入口经中段自动水闸切换北长渠与南短湿地渠；检查单守位能否无代价包办双渠，以及切闸前后覆盖差。",
        "family": "E",
        "family_label": "鱼腹分水",
        "paths": [
            [[0, 1], [3, 1], [3, 4], [5, 4], [5, 1], [12, 1], [12, 5], [13, 5]],
            [[0, 6], [3, 6], [3, 4], [5, 4], [5, 1], [12, 1], [12, 5], [13, 5]],
            [[0, 1], [3, 1], [3, 4], [5, 4], [5, 6], [10, 6], [10, 5], [12, 5], [13, 5]],
            [[0, 6], [3, 6], [3, 4], [5, 4], [5, 6], [10, 6], [10, 5], [12, 5], [13, 5]],
        ],
        "home_cell": cell((14, 5)),
        "home_facing": "west",
        "facility_cells": [cell((8, 1)), cell((11, 1)), cell((7, 6)), cell((9, 6))],
        "high_cell": cell((9, 3)),
        "boxes": {"box": cell((7, 2)), "hay": cell((1, 3)), "vault": cell((11, 7))},
        "box_footprints": {"box": [cell((7, 2)), cell((8, 2)), cell((7, 3)), cell((8, 3))], "hay": [cell((1, 3))], "vault": [cell((11, 7))]},
        "seals": [cell((4, 3)), cell((10, 3))],
        "opening_food": 12,
        "unlocked": ["bigmouth", "healer", "longneck", "fog", "deepseek", "bell"],
        "districts": [("front", cell((4, 5))), ("back", cell((11, 4))), ("cross", cell((6, 3))), ("return", cell((9, 4)))],
        "junctions": [{"cell": cell((3, 4)), "parents": [cell((3, 3)), cell((3, 5))], "children": [cell((4, 4))]}],
        "placements": [
            (1, "s74_summer_hero_blue_roof_shed", (13, 0), "solid", "主景"),
            (1, "s74_summer_hero_riverside_willow", (13, 2), "solid", "柳树"),
            (2, "s74_summer_sprite_039", (0, 3), "solid", "草丛"),
            (2, "s74_summer_hero_smooth_stone", (2, 7), "solid", "溪石"),
            (3, "s74_summer_sprite_026", (6, 4), "solid", "林荫"),
        ],
        "waves": [
            {"by_lane": [8, 8, 0, 0]},
            {"by_lane": [0, 0, 9, 8]},
            {"by_lane": [6, 5, 5, 5]},
            {"by_lane": [5, 5, 7, 7]},
        ],
        "special": {
            "kind": "sluice",
            "summary": "两入口在 (5,4) 水闸分流：北渠绕大弯（23/22步）利长程输出，南渠经湿地短冲（19/18步）减速并逼近仓口。",
            "states": [
                {"id": "north", "label": "北渠开放（长弯绕行）", "active_lanes": [0, 1], "wetland_active": False},
                {"id": "south", "label": "南渠开放（短湿地渠）", "active_lanes": [2, 3], "wetland_active": True},
            ],
            "markers": [
                {"id": "sluice_main", "type": "sluice", "cell": cell((5, 4)), "label": "自动水闸（5,4）", "state": "north"},
                {"id": "split_north", "type": "branch", "cell": cell((5, 2)), "label": "北渠入口", "state": "north", "lane": 0},
                {"id": "split_south", "type": "branch", "cell": cell((5, 5)), "label": "南渠入口", "state": "south", "lane": 2},
                {"id": "wet_1", "type": "wetland", "cell": cell((7, 6)), "label": "湿地减速带 A", "state": "south"},
                {"id": "wet_2", "type": "wetland", "cell": cell((8, 6)), "label": "湿地减速带 B", "state": "south"},
                {"id": "wet_3", "type": "wetland", "cell": cell((9, 6)), "label": "湿地减速带 C", "state": "south"},
            ],
            "paths": [
                {"id": "sluice_north_0", "label": "北入口→北长渠", "state": "north", "lane": 0, "path": [[0, 1], [3, 1], [3, 4], [5, 4], [5, 1], [12, 1], [12, 5], [13, 5]]},
                {"id": "sluice_north_1", "label": "南入口→北长渠", "state": "north", "lane": 1, "path": [[0, 6], [3, 6], [3, 4], [5, 4], [5, 1], [12, 1], [12, 5], [13, 5]]},
                {"id": "sluice_south_0", "label": "北入口→南湿地渠", "state": "south", "lane": 2, "path": [[0, 1], [3, 1], [3, 4], [5, 4], [5, 6], [10, 6], [10, 5], [12, 5], [13, 5]]},
                {"id": "sluice_south_1", "label": "南入口→南湿地渠", "state": "south", "lane": 3, "path": [[0, 6], [3, 6], [3, 4], [5, 4], [5, 6], [10, 6], [10, 5], [12, 5], [13, 5]]},
            ],
            "events": [
                {"wave": 1, "tick": 0, "type": "sluice_state", "state": "north", "label": "W1 默认走北长渠，适合观察长湾火力", "cell": cell((5, 4))},
                {"wave": 2, "tick": 0, "type": "sluice_switch", "state": "south", "label": "W2 自动切换至南湿地渠（已过闸敌人保持原路）", "cell": cell((5, 4))},
                {"wave": 3, "tick": 90, "type": "sluice_switch", "state": "south", "label": "W3 波中 4.5s 自动切闸：前半走北、后半走南", "cell": cell((5, 4))},
                {"wave": 4, "tick": 75, "type": "sluice_switch", "state": "north", "label": "W4 两次换闸：快慢怪交汇合流口 (12,5)", "cell": cell((12, 5))},
            ],
        },
    },
    # Q06 春芽萝卜田 · 双筐守护
    {
        "qid": "Q06",
        "id": "Q06-A",
        "title": "春芽萝卜田 · 双筐分防",
        "region": "spring",
        "goal_kind": "dual",
        "source": "G056-MOCK",
        "seed": 450601,
        "intent": "上下两只独立萝卜筐各自计血；两条路线分别攻向 A 筐与 B 筐，检验中路集火与两翼分防的机会成本。",
        "family": "DUAL-MOCK",
        "family_label": "春圃双筐",
        "paths": [
            [[0, 1], [5, 1], [5, 3], [11, 3], [11, 1], [12, 1]],
            [[0, 6], [6, 6], [6, 4], [10, 4], [10, 6], [12, 6]],
        ],
        "home_cell": cell((13, 1)),
        "terminal_cell": cell((12, 1)),
        "extra_reserved": [cell((13, 6))],
        "home_facing": "west",
        "facility_cells": [cell((8, 3)), cell((8, 4))],
        "high_cell": cell((7, 2)),
        "boxes": {"box": cell((3, 3)), "hay": cell((8, 1)), "vault": cell((1, 4))},
        "box_footprints": {"box": [cell((3, 3)), cell((4, 3)), cell((3, 4)), cell((4, 4))], "hay": [cell((8, 1))], "vault": [cell((1, 4))]},
        "seals": [cell((7, 5)), cell((9, 2))],
        "opening_food": 13,
        "unlocked": ["bigmouth", "healer", "longneck", "fog", "bell", "deepseek", "claude", "mushroom"],
        "districts": [("front", cell((4, 2))), ("cross", cell((7, 2))), ("back", cell((11, 4))), ("hunt", cell((2, 4)))],
        "placements": [
            (1, "s74_spring_hero_propagation_house", (6, 0), "solid", "主景"),
            (2, "s74_spring_hero_nursery_bed", (0, 2), "solid", "育苗畦"),
            (2, "s74_spring_hero_pear_blossom", (13, 3), "solid", "梨花树"),
            (3, "s74_spring_hero_spring_pear", (12, 3), "solid", "春梨"),
        ],
        "waves": [
            {"by_lane": [9, 8]},
            {"by_lane": [10, 9]},
            {"by_lane": [11, 11]},
            {"by_lane": [12, 13]},
        ],
        "special": {
            "kind": "dual",
            "summary": "两只独立萝卜筐（北筐 A / 南筐 B）分别独立计血，不共用血条、不借仓库等比放大；单筐失守即判定失败。",
            "markers": [
                {"id": "basket_a", "type": "basket", "cell": cell((13, 1)), "label": "北萝卜筐 A", "lane": 0, "hp": 6, "target_key": "A"},
                {"id": "basket_b", "type": "basket", "cell": cell((13, 6)), "label": "南萝卜筐 B", "lane": 1, "hp": 6, "target_key": "B"},
                {"id": "choke_mid", "type": "split_risk", "cell": cell((7, 3)), "label": "中轴双顾位（距两筐均较远）"},
            ],
            "paths": [
                {"id": "dual_lane_a", "label": "北筐 A 进攻线", "lane": 0, "target_id": "basket_a", "path": [[0, 1], [5, 1], [5, 3], [11, 3], [11, 1], [12, 1]]},
                {"id": "dual_lane_b", "label": "南筐 B 进攻线", "lane": 1, "target_id": "basket_b", "path": [[0, 6], [6, 6], [6, 4], [10, 4], [10, 6], [12, 6]]},
            ],
            "events": [
                {"wave": 1, "type": "dual_pressure", "label": "W1 北筐与南筐错峰试探（9/8只）", "cell": cell((13, 1))},
                {"wave": 3, "type": "dual_pressure", "label": "W3 两筐同步施压，检验中轴集火与两翼分防", "cell": cell((13, 6))},
                {"wave": 4, "type": "dual_pressure", "label": "W4 南筐高密突进（13只），防漏后方短弯", "cell": cell((13, 6))},
            ],
        },
    },
    # Q07 金秋丰收镇 · 七站护送
    {
        "qid": "Q07",
        "id": "Q07-A",
        "title": "金秋丰收镇 · 七站护送",
        "region": "autumn",
        "goal_kind": "escort",
        "source": "G180-MOCK",
        "seed": 450701,
        "intent": "丰收运菜车沿秋镇长折返停靠7个站点，站点触发伏击与预警；须利用固定位提前布防，车血与仓血分别核对。",
        "family": "K",
        "family_label": "四渡长堤",
        "paths": [
            [[0, 1], [12, 1], [12, 3], [2, 3], [2, 5], [11, 5], [11, 6], [13, 6]],
        ],
        "home_cell": cell((14, 6)),
        "home_facing": "west",
        "facility_cells": [cell((6, 3))],
        "high_cell": cell((7, 4)),
        "boxes": {"box": cell((4, 6)), "hay": cell((9, 2)), "vault": cell((1, 6))},
        "box_footprints": {"box": [cell((4, 6)), cell((5, 6)), cell((4, 7)), cell((5, 7))], "hay": [cell((9, 2))], "vault": [cell((1, 6))]},
        "seals": [cell((6, 2)), cell((8, 6))],
        "opening_food": 15,
        "unlocked": ["bigmouth", "healer", "longneck", "fog", "bell", "deepseek", "claude", "mushroom"],
        "districts": [("front", cell((4, 2))), ("return", cell((7, 4))), ("back", cell((10, 4))), ("hunt", cell((8, 2)))],
        "placements": [
            (1, "s74_autumn_hero_harvest_furrows", (0, 6), "solid", "主景"),
            (2, "s74_autumn_hero_copper_barn", (13, 0), "solid", "谷仓"),
            (2, "s74_autumn_hero_harvest_apple_tree", (13, 2), "solid", "苹果树"),
            (3, "s74_autumn_cider_press", (13, 4), "solid", "榨果坊"),
        ],
        "waves": [
            {"by_lane": [15]},
            {"by_lane": [16]},
            {"by_lane": [18]},
            {"by_lane": [20]},
            {"by_lane": [22]},
        ],
        "special": {
            "kind": "escort",
            "summary": "丰收菜车（14血）依次停靠 7 个装货站，最终汇入终点仓库（10血）；不可移动守卫，需在伏击站周边提前布防。",
            "cart_hp": 14,
            "home_hp": 10,
            "markers": [
                {"id": "stop_1", "type": "stop", "stop_index": 1, "cell": cell((3, 1)), "label": "1站 · 镇口装筐", "wave": 1, "pre_deploy": [cell((3, 2)), cell((4, 2)), cell((2, 2))]},
                {"id": "stop_2", "type": "stop", "stop_index": 2, "cell": cell((9, 1)), "label": "2站 · 麦田北角", "wave": 1, "pre_deploy": [cell((8, 2)), cell((10, 2))]},
                {"id": "stop_3", "type": "stop", "stop_index": 3, "cell": cell((12, 3)), "label": "3站 · 东弯压榨坊", "wave": 2, "pre_deploy": [cell((11, 2)), cell((11, 4))]},
                {"id": "stop_4", "type": "stop", "stop_index": 4, "cell": cell((7, 3)), "label": "4站 · 中央晒场（高危）", "wave": 3, "pre_deploy": [cell((7, 2)), cell((7, 4)), cell((8, 4))]},
                {"id": "stop_5", "type": "stop", "stop_index": 5, "cell": cell((2, 3)), "label": "5站 · 西转角", "wave": 3, "pre_deploy": [cell((3, 2)), cell((3, 4)), cell((1, 4))]},
                {"id": "stop_6", "type": "stop", "stop_index": 6, "cell": cell((6, 5)), "label": "6站 · 南垄货站", "wave": 4, "pre_deploy": [cell((6, 4)), cell((7, 4)), cell((6, 6))]},
                {"id": "stop_7", "type": "stop", "stop_index": 7, "cell": cell((11, 5)), "label": "7站 · 仓前总检", "wave": 5, "pre_deploy": [cell((10, 4)), cell((11, 4)), cell((10, 6))]},
                {"id": "ambush_a", "type": "ambush", "cell": cell((10, 1)), "label": "伏击点 A（2站旁）", "wave": 2, "stop_index": 2},
                {"id": "ambush_b", "type": "ambush", "cell": cell((6, 3)), "label": "伏击点 B（4站截击）", "wave": 3, "stop_index": 4},
                {"id": "ambush_c", "type": "ambush", "cell": cell((9, 5)), "label": "伏击点 C（7站前突袭）", "wave": 5, "stop_index": 7},
            ],
            "paths": [
                {"id": "escort_convoy_route", "label": "运菜车七站主干线", "lane": 0, "path": [[0, 1], [12, 1], [12, 3], [2, 3], [2, 5], [11, 5], [11, 6], [13, 6]]},
            ],
            "events": [
                {"wave": 1, "type": "stop_plan", "label": "W1 停靠 1站→2站，常规护送起手", "cell": cell((3, 1))},
                {"wave": 2, "type": "ambush", "label": "W2 抵达 2–3站时东侧触发伏击 A", "cell": cell((10, 1))},
                {"wave": 3, "type": "ambush", "label": "W3 中央 4站停留并触发伏击 B，建议提前占据高地 (7,4)", "cell": cell((6, 3))},
                {"wave": 4, "type": "stop_plan", "label": "W4 经 5–6站回折，中线守卫可二次掩护", "cell": cell((6, 5))},
                {"wave": 5, "type": "ambush", "label": "W5 终站 7站伏击 C，同时防快怪绕后偷仓", "cell": cell((9, 5))},
            ],
        },
    },
    # Q08 萤火幽林 · 首领围攻
    {
        "qid": "Q08",
        "id": "Q08-A",
        "title": "萤火幽林 · 首领围攻",
        "region": "forest",
        "goal_kind": "boss",
        "source": "G280-MOCK",
        "seed": 450801,
        "intent": "三入口萤火夜林，真实首领于第5波（非固定末波）由东口登场并附带预警，第6波仍须清尾防漏。",
        "family": "F",
        "family_label": "风车三叶",
        "paths": [
            [[0, 2], [3, 2], [3, 1], [7, 1], [7, 4]],
            [[14, 2], [11, 2], [11, 4], [7, 4]],
            [[11, 7], [11, 6], [4, 6], [4, 4], [7, 4]],
        ],
        "home_cell": cell((7, 3)),
        "home_facing": "south",
        "facility_cells": [cell((5, 1)), cell((12, 2)), cell((7, 6))],
        "high_cell": cell((8, 5)),
        "boxes": {"box": cell((8, 2)), "hay": cell((1, 5)), "vault": cell((12, 5))},
        "box_footprints": {"box": [cell((8, 2)), cell((9, 2)), cell((8, 3)), cell((9, 3))], "hay": [cell((1, 5))], "vault": [cell((12, 5))]},
        "seals": [cell((6, 3)), cell((9, 5))],
        "opening_food": 14,
        "unlocked": ["bigmouth", "healer", "longneck", "fog", "bell", "deepseek", "claude", "mushroom"],
        "districts": [("front", cell((10, 3))), ("back", cell((8, 5))), ("cross", cell((6, 5))), ("hunt", cell((10, 2)))],
        "junctions": [{"cell": cell((7, 4)), "parents": [cell((6, 4)), cell((8, 4)), cell((7, 5))], "children": []}],
        "placements": [
            (1, "s74_forest_hero_acorn_workshop", (0, 4), "solid", "主景"),
            (1, "s74_forest_hero_acorn_lantern", (3, 5), "solid", "挂灯"),
            (2, "s74_forest_hero_leaf_tile_hut", (12, 3), "solid", "叶瓦屋"),
            (3, "s74_forest_hero_soft_forest_tree", (0, 0), "solid", "林木"),
            (3, "s5_scene_wet_mushroom", (5, 7), "solid", "菌丛"),
        ],
        "waves": [
            {"by_lane": [6, 5, 5]},
            {"by_lane": [6, 6, 6]},
            {"by_lane": [7, 7, 6]},
            {"by_lane": [8, 7, 7]},
            {"by_lane": [6, 8, 6], "boss": "forest_lantern_boss", "boss_lane": 1},
            {"by_lane": [8, 6, 8]},
        ],
        "special": {
            "kind": "boss",
            "summary": "唯一真实首领「提灯古兽」在 W5（倒数第二波）从东危险口 (14,2) 登场；W6 仍有双侧清尾潮，不可把首领写死末波。",
            "boss_wave": 5,
            "cleanup_waves": [6],
            "boss_name": "提灯古兽（模拟）",
            "markers": [
                {"id": "boss_gate", "type": "boss_spawn", "cell": cell((14, 2)), "label": "首领危险入口（W5）", "lane": 1, "wave": 5, "warn_ticks": 100},
                {"id": "boss_phase_1", "type": "boss_phase", "cell": cell((11, 2)), "label": "首领50%血相位转弯", "lane": 1, "wave": 5},
                {"id": "boss_warn_torch", "type": "torch_zone", "cell": cell((10, 4)), "label": "火把照明与预警边缘区", "lane": 1},
                {"id": "cleanup_gate", "type": "cleanup_spawn", "cell": cell((11, 7)), "label": "W6 后续清尾主口", "lane": 2, "wave": 6},
            ],
            "paths": [
                {"id": "boss_main_route", "label": "首领主攻路线（东口→中仓）", "lane": 1, "wave": 5, "path": [[14, 2], [11, 2], [11, 4], [7, 4]]},
            ],
            "events": [
                {"wave": 4, "tick": 120, "type": "boss_foreshadow", "label": "W4 尾声提前点亮东口首领预警（5秒倒数）", "cell": cell((14, 2)), "lane": 1},
                {"wave": 5, "tick": 80, "type": "boss_entry", "label": "W5 唯一真实首领由东口登场（100 tick 预警后实入）", "cell": cell((14, 2)), "lane": 1},
                {"wave": 5, "tick": 210, "type": "boss_phase", "label": "W5 东弯 (11,2) 触发相位召唤护卫", "cell": cell((11, 2)), "lane": 1},
                {"wave": 6, "tick": 0, "type": "cleanup", "label": "W6 首领后清尾波（22只三口合攻），核验残局防线", "cell": cell((11, 7)), "lane": 2},
            ],
        },
    },
]


def main():
    sets = {}
    for spec in SPECS:
        cand = make_candidate(spec)
        sets[spec["qid"]] = {
            "schema": "garden-q/1.0-mock",
            "mock": True,
            "data_origin": "m45-gemini-frontend-mock",
            "brief": cand["brief"],
            "recommended": cand["id"],
            "top": [{"key": "mock-" + spec["qid"].lower() + "-a", "data": cand}],
            "rejections": [],
            "statistics": {"distinct_routes": None, "scene_attempts": None, "valid": None, "note": "仅前端模拟校验样本，非真实离线生产统计"},
        }
    payload = {
        "schema": "m45-gemini.mock-special-samples/1.0",
        "mock": True,
        "notice": "以下 Q04–Q08 均为前端验证用独立模拟 JSON；当 DOT 在 /api/session 返回真实冻结 Q04–Q08 时，审图台自动优先读取真实数据，不再加载模拟样本。",
        "sets": sets,
    }
    OUT.parent.mkdir(parents=True, exist_ok=True)
    OUT.write_text(json.dumps(payload, ensure_ascii=False, separators=(",", ":")) + "\n", encoding="utf-8")
    print(f"Wrote {OUT.relative_to(ROOT)} ({OUT.stat().st_size} bytes, {len(sets)} special sets)")
    for qid, s in sets.items():
        c = s["top"][0]["data"]
        print(f"  {qid}: objects={len(c['scene']['objects'])} groups={len(c['scene']['groups'])} road={len(c['route']['road_cells'])} solid={len(c['scene']['solid'])} free={len(c['scene']['free_cells'])} special={c['goal']['special']['kind']}")


if __name__ == "__main__":
    main()
