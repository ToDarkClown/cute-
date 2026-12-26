"""M4/M5 Trial v4 Escort 7-wave 4-segment rhythm & 4-6 cell safe ambush planner.
Decouples '7 waves' from '7 stops':
  - W1, W3, W5: drive to Station 1, 2, 3
  - W2, W4, W6: hold & defend at Station 1, 2, 3 (supply/loading演出 with real threats)
  - W7: drive to Station 4 (terminal warehouse), deliver once & clear remaining enemies
Also checks dual-timepoint (warning & spawn) world/road clearance, un-intervened time-to-hit >= ~2s,
no cart crossing during 3s warning, legal defense seats between ambush & cart, and generates an
extended 32-40 step Q18-A derived comparison candidate without shrinking art or stretching coords.
"""
from __future__ import annotations

import copy
import json
import math
from pathlib import Path

from m45_capacity import intervals
from m45_contract import (
    FROZEN,
    REFERENCE,
    ROOT,
    box_cells,
    brief_for,
    canonical,
    cell,
    digest,
    goal_for,
    seal,
    site_info,
    stream,
    validate_goal,
    verify,
    xy,
)
from m45_seal_v4 import load_v4_rules, v4_actor_radii
from m45_wave_capacity import TILE

CART_REACH = 23.0


def _point(p):
    return [60 + TILE * p[0], 88 + TILE * p[1]]


def _along(tiles, distance_px: float):
    max_d = (len(tiles) - 1) * TILE
    d = max(0.0, min(max_d, float(distance_px)))
    t = d / TILE
    i = min(math.floor(t), len(tiles) - 2)
    frac = t - i
    return _point([tiles[i][0] + (tiles[i + 1][0] - tiles[i][0]) * frac,
                   tiles[i][1] + (tiles[i + 1][1] - tiles[i][1]) * frac])


def plan_four_stations(route: dict, scene: dict, goal: dict):
    """Snap 4 stops along lane 0 to defensible road cells (targets ~6, 13, 19, 26 on 26-step
    or proportional ~25%/50%/75%/100% on 32-40 step routes)."""
    rules = load_v4_rules()["escort_trial"]
    tiles = [tuple(p) for p in route["expanded"][0]]
    L = len(tiles) - 1
    road_set = set(route["road_cells"]) | {int(goal["home_cell"])}
    visible, _ = site_info(route, scene)
    free_now = visible - box_cells(goal) - set(goal.get("seals", []))

    def defend_score(step_idx: int):
        x, y = tiles[step_idx]
        adj_free = 0
        near_free = 0
        for fx in range(max(0, x - 2), min(15, x + 3)):
            for fy in range(max(0, y - 2), min(8, y + 3)):
                fk = fy * 15 + fx
                if fk not in free_now:
                    continue
                d2 = (fx - x) ** 2 + (fy - y) ** 2
                if d2 == 1:
                    adj_free += 1
                if d2 <= 4:
                    near_free += 1
        straight = (
            0 < step_idx < L
            and (tiles[step_idx][0] - tiles[step_idx - 1][0], tiles[step_idx][1] - tiles[step_idx - 1][1])
            == (tiles[step_idx + 1][0] - tiles[step_idx][0], tiles[step_idx + 1][1] - tiles[step_idx][1])
        )
        inside_row = 1 <= y <= 6
        return adj_free, near_free, straight, inside_row

    # Target cumulative steps: ~23%, 47%, 70%, 100% so segment 4 has a rich 7-10 step final sprint
    targets = [round(L * f) for f in (6 / 26, 12 / 26, 18 / 26)]
    min_seg = max(4, round(L * 0.18))
    max_seg = max(min_seg + 3, round(L * 0.34))
    min_last_seg = max(7, round(L * 0.28))

    best = None
    # Bounded DP over 3 intermediate stops (4th stop is terminal L)
    for s1 in range(max(4, targets[0] - 2), min(L - min_seg - min_last_seg, targets[0] + 3)):
        a1, n1, st1, in1 = defend_score(s1)
        if n1 == 0 or s1 < 4:
            continue
        for s2 in range(max(s1 + min_seg, targets[1] - 2), min(L - min_last_seg, targets[1] + 3)):
            if s2 - s1 > max_seg:
                continue
            a2, n2, st2, in2 = defend_score(s2)
            if n2 == 0:
                continue
            for s3 in range(max(s2 + min_seg, targets[2] - 2), min(L - min_last_seg + 1, targets[2] + 3)):
                if s3 - s2 > max_seg or L - s3 < min_last_seg or L - s3 > max_seg + 3:
                    continue
                a3, n3, st3, in3 = defend_score(s3)
                if n3 == 0:
                    continue
                # Cost: stay close to balanced targets, reward straightness, adjacent free seats, inside rows
                cost = (
                    abs(s1 - targets[0]) * 1.15
                    + abs(s2 - targets[1]) * 1.15
                    + abs(s3 - targets[2]) * 1.15
                    - (a1 + a2 + a3) * 0.65
                    - (n1 + n2 + n3) * 0.14
                    - (int(st1) + int(st2) + int(st3)) * 1.1
                    - (int(in1) + int(in2) + int(in3)) * 0.35
                )
                cand = (cost, (s1, s2, s3, L))
                if best is None or cand < best:
                    best = cand

    if best is None:
        s3 = max(12, L - min_last_seg)
        s2 = max(8, round(s3 * 2 / 3))
        s1 = max(4, round(s3 / 3))
        steps = (s1, s2, s3, L)
    else:
        steps = best[1]

    waits = list(rules["drive_wait_ticks"])
    names = list(rules["station_names_4"])
    stations = []
    for idx_s, step_k in enumerate(steps):
        stations.append({
            "index": idx_s,
            "cell": cell(tiles[step_k]),
            "step": step_k,
            "distance_px": step_k * TILE,
            "progress": step_k / L,
            "wait_ticks": int(waits[idx_s]),
            "name": names[idx_s],
        })

    # Brief pre-departure hitching pause on W7 when final segment is <12 cells
    # (driving speed stays exact 58 px/s) so both W7 ambushes land 4-6 cells ahead without crowding the barn.
    seg4_steps = L - steps[2]
    w7_depart_delay = 0 if seg4_steps >= 12 else 60
    # 7-wave explicit action schedule binding start/end distance, mode, station, hold/drive timing
    hold_wait = int(rules["hold_wait_ticks"])
    wave_plan = [
        {"wave": 1, "mode": "drive", "station_index": 0, "station_num": 1, "from_progress": 0.0, "to_progress": stations[0]["progress"], "wait_ticks": stations[0]["wait_ticks"], "depart_delay_ticks": 0, "label": f"驶向第 1 站 · {names[0]}"},
        {"wave": 2, "mode": "hold",  "station_index": 0, "station_num": 1, "from_progress": stations[0]["progress"], "to_progress": stations[0]["progress"], "wait_ticks": hold_wait, "depart_delay_ticks": 0, "label": f"驻守第 1 站 · {names[0]}（装卸补给）"},
        {"wave": 3, "mode": "drive", "station_index": 1, "station_num": 2, "from_progress": stations[0]["progress"], "to_progress": stations[1]["progress"], "wait_ticks": stations[1]["wait_ticks"], "depart_delay_ticks": 0, "label": f"驶向第 2 站 · {names[1]}"},
        {"wave": 4, "mode": "hold",  "station_index": 1, "station_num": 2, "from_progress": stations[1]["progress"], "to_progress": stations[1]["progress"], "wait_ticks": hold_wait, "depart_delay_ticks": 0, "label": f"驻守第 2 站 · {names[1]}（装卸补给）"},
        {"wave": 5, "mode": "drive", "station_index": 2, "station_num": 3, "from_progress": stations[1]["progress"], "to_progress": stations[2]["progress"], "wait_ticks": stations[2]["wait_ticks"], "depart_delay_ticks": 0, "label": f"驶向第 3 站 · {names[2]}"},
        {"wave": 6, "mode": "hold",  "station_index": 2, "station_num": 3, "from_progress": stations[2]["progress"], "to_progress": stations[2]["progress"], "wait_ticks": hold_wait, "depart_delay_ticks": 0, "label": f"驻守第 3 站 · {names[2]}（装卸补给）"},
        {"wave": 7, "mode": "drive", "station_index": 3, "station_num": 4, "from_progress": stations[2]["progress"], "to_progress": 1.0, "wait_ticks": 160, "depart_delay_ticks": w7_depart_delay, "label": f"冲刺终仓 · {names[3]}"},
    ]
    return stations, wave_plan


def _cart_distance_at(plan_row: dict, tick: int, length_px: float, speed: float, step: float) -> float:
    start = plan_row["from_progress"] * length_px
    end = plan_row["to_progress"] * length_px
    if plan_row["mode"] == "hold":
        return start
    delay = int(plan_row.get("depart_delay_ticks", 0))
    drive_ticks = max(0, tick - delay)
    return min(end, start + drive_ticks * speed * step)


def _simulate_unintervened_contact(plan_row: dict, spawn_tick: int, spawn_d: float, enemy_speed: float, length_px: float, cart_speed: float, step: float):
    """Exact tick-by-tick un-intervened simulation from spawn_tick to first possible hit on cart.
    Returns (ticks_to_reach, hit_tick, cart_d_at_hit, reachable_before_delivery).
    """
    e_d = float(spawn_d)
    end_d = plan_row["to_progress"] * length_px
    start_d = plan_row["from_progress"] * length_px
    delay = int(plan_row.get("depart_delay_ticks", 0))
    is_final = plan_row["wave"] == 7
    wait_left = -1
    if plan_row["mode"] == "hold":
        c_d = start_d
        wait_left = plan_row["wait_ticks"]
    else:
        drive_ticks = max(0, spawn_tick - delay)
        c_d = min(end_d, start_d + drive_ticks * cart_speed * step)
        if c_d >= end_d:
            arrive_tick = delay + math.ceil((end_d - start_d) / max(0.01, cart_speed * step))
            ticks_since_arrive = max(0, spawn_tick - arrive_tick)
            wait_left = max(0, plan_row["wait_ticks"] - ticks_since_arrive)
    # Track cart arrival & hunter movement up to 800 ticks (40s)
    for dt in range(0, 800):
        cur_tick = spawn_tick + dt
        if abs(e_d - c_d) <= CART_REACH:
            return dt, cur_tick, round(c_d, 2), True
        diff = c_d - e_d
        if abs(diff) > CART_REACH:
            e_d += math.copysign(min(abs(diff) - CART_REACH, enemy_speed * step), diff)
        if plan_row["mode"] == "drive" and cur_tick >= delay:
            if wait_left < 0:
                c_d = min(end_d, c_d + cart_speed * step)
                if c_d >= end_d:
                    wait_left = plan_row["wait_ticks"]
            elif wait_left > 0:
                wait_left -= 1
                if wait_left == 0 and is_final:
                    if abs(e_d - c_d) <= CART_REACH:
                        return dt + 1, cur_tick + 1, round(c_d, 2), True
                    return dt + 1, cur_tick + 1, round(c_d, 2), False
    return 800, spawn_tick + 800, round(c_d, 2), False


def plan_safe_ambushes_v4(route: dict, scene: dict, goal: dict, waves: list, stations: list, wave_plan: list, ref: dict, range_mode: str = "trial_60"):
    """Compute safe 4-6 cell road clearance & >=3 cell world clearance ambushes for 7-wave 4-segment escort."""
    cfg = load_v4_rules()["escort_trial"]
    tiles = [tuple(p) for p in route["expanded"][0]]
    L = len(tiles) - 1
    length_px = L * TILE
    speed = float(goal["special"]["speed"])
    step = float(ref["step"])
    warn_ticks = int(cfg["warning_ticks"])
    min_road = float(cfg["min_road_clearance_px"])   # 224 px (4 cells)
    max_road = float(cfg["max_road_clearance_px"])   # 336 px (6 cells)
    min_world = float(cfg["min_world_clearance_px"]) # 168 px (3 cells)
    min_adj = float(cfg["min_adjacent_spawn_world_px"])
    min_hit_s = float(cfg["min_unintervened_hit_seconds"])
    w0, w1 = cfg["progress_window"]

    visible, _ = site_info(route, scene)
    free_now = sorted(visible - box_cells(goal) - set(goal.get("seals", [])))
    actors = v4_actor_radii(ref, range_mode)
    def_r = max(actors["longneck"]["radius"], actors["mushroom"]["radius"])
    high = int(goal["high_cell"])
    pp0 = tuple(tiles)

    def has_defense_between(d_a: float, d_b: float) -> list:
        lo, hi = min(d_a, d_b), max(d_a, d_b)
        defenders = []
        for fk in free_now:
            r = actors["longneck"]["high_radius"] if fk == high else def_r
            ivs = intervals(pp0, fk, r)
            cov = sum(max(0.0, min(b, hi) - max(a, lo)) for a, b in ivs)
            if cov >= 42.0:
                defenders.append(fk)
        return defenders

    expected = goal["special"]["ambushes"]
    resolved = set()
    result = []

    # Candidate road distances sampled every quarter tile (14 px), avoiding mouth (< 2 tiles) and home (> L-1.5 tiles)
    grid_ds = [i * 14.0 for i in range(8, L * 4 - 5) if length_px * w0 <= i * 14.0 <= length_px * w1]

    for wi, wave in enumerate(waves):
        plan_row = wave_plan[wi]
        wave_items = []
        for ri, row in enumerate(wave["spawns"]):
            if "ambush_progress" not in row:
                continue
            matches = [
                (i, v)
                for i, v in enumerate(expected)
                if i not in resolved
                and v["wave"] == wi + 1
                and v["at_tick"] == row["at_tick"]
                and v["enemy"] == row["enemy"]
                and math.isclose(v["progress"], row["ambush_progress"], abs_tol=1e-8)
            ]
            if len(matches) != 1:
                raise ValueError(f"ESCORT_V4_AMBIGUOUS: W{wi+1}/{ri}")
            idx_e, source = matches[0]
            resolved.add(idx_e)
            at_tick = int(row["at_tick"])
            warn_tick = at_tick - warn_ticks
            if warn_tick < 0:
                raise ValueError(f"ESCORT_V4_WARN_UNDERFLOW: W{wi+1}/{ri}")
            e_speed = float(ref["enemies"][row["enemy"]]["speed"])
            car_warn = _cart_distance_at(plan_row, warn_tick, length_px, speed, step)
            car_spawn = _cart_distance_at(plan_row, at_tick, length_px, speed, step)
            car_mid = _cart_distance_at(plan_row, warn_tick + warn_ticks // 2, length_px, speed, step)
            pt_warn = _along(tiles, car_warn)
            pt_spawn = _along(tiles, car_spawn)
            pt_mid = _along(tiles, car_mid)
            # Build all valid individual options across tiers 0/1/2
            opts = []
            for d in grid_ds:
                road_gap = abs(d - car_spawn)
                if not (168.0 <= road_gap <= 504.0):
                    continue
                if plan_row["mode"] == "drive" and car_warn - 1.0 <= d <= car_spawn + 1.0:
                    continue
                pt = _along(tiles, d)
                w_spawn = math.dist(pt_spawn, pt)
                w_warn = math.dist(pt_warn, pt)
                w_mid = math.dist(pt_mid, pt)
                w_min = min(w_spawn, w_warn, w_mid)
                if w_min < 126.0:
                    continue
                hit_ticks, hit_at, cart_at_hit, catches = _simulate_unintervened_contact(
                    plan_row, at_tick, d, e_speed, length_px, speed, step
                )
                hit_s = hit_ticks * step
                if not catches:
                    continue
                defenders = has_defense_between(d, car_spawn)
                if min_road <= road_gap <= max_road and w_min >= min_world and hit_s >= min_hit_s and defenders:
                    tier = 0
                elif 196.0 <= road_gap <= 420.0 and w_min >= 150.0 and hit_s >= 1.85 and defenders:
                    tier = 1
                else:
                    tier = 2
                ahead_bonus = 0.0 if (plan_row["mode"] == "drive" and d > car_spawn) else (12.0 if plan_row["mode"] == "drive" else 0.0)
                score = (
                    tier * 1000.0
                    + ahead_bonus
                    + abs(road_gap - 280.0) * 0.40
                    - min(len(defenders), 6) * 6.0
                    - min(w_spawn, 260.0) * 0.08
                )
                opts.append((score, d, pt, road_gap, w_spawn, w_warn, w_mid, hit_s, hit_at, defenders, tier))
            if not opts:
                raise ValueError(f"ESCORT_V4_NO_SAFE_LANDING: W{wi+1} tick={at_tick} car={car_spawn:.1f}/{length_px}")
            opts.sort(key=lambda x: x[0])
            wave_items.append((ri, row, source, at_tick, warn_tick, car_warn, car_spawn, opts))

        if not wave_items:
            continue
        # Joint optimal assignment for waves with 1, 2, or 3 ambushes (guarantees no greedy lockout)
        chosen = None
        if len(wave_items) == 1:
            chosen = [wave_items[0][7][0]]
        elif len(wave_items) == 2:
            o0, o1 = wave_items[0][7][:45], wave_items[1][7][:45]
            best_pair = None
            for a0 in o0:
                for a1 in o1:
                    if math.dist(a0[2], a1[2]) < min_adj or abs(a0[1] - a1[1]) < 42.0:
                        continue
                    # Reward splitting ahead & behind on hold waves!
                    split_b = -18.0 if (plan_row["mode"] == "hold" and (a0[1] - wave_items[0][6]) * (a1[1] - wave_items[1][6]) < 0) else 0.0
                    tot = a0[0] + a1[0] + split_b
                    if best_pair is None or tot < best_pair[0]:
                        best_pair = (tot, [a0, a1])
            if best_pair is None:
                raise ValueError(f"ESCORT_V4_NO_JOINT_PAIR: W{wi+1}")
            chosen = best_pair[1]
        else:
            # General fallback for 3+ ambushes
            prior_pts, prior_ds, chosen = [], [], []
            for item in wave_items:
                pick = next((o for o in item[7] if all(math.dist(o[2], p) >= min_adj for p in prior_pts) and all(abs(o[1] - od) >= 42.0 for od in prior_ds)), None)
                if pick is None:
                    raise ValueError(f"ESCORT_V4_NO_JOINT_TRIPLE: W{wi+1}")
                prior_pts.append(pick[2]); prior_ds.append(pick[1]); chosen.append(pick)

        for (ri, row, source, at_tick, warn_tick, car_warn, car_spawn, _), sel in zip(wave_items, chosen):
            _, d, pt, road_gap, w_spawn, w_warn, w_mid, hit_s, hit_at, defenders, tier = sel
            result.append({
                **source,
                "spawn_index": ri,
                "id": f"ambush-{wi+1}-{source['source_index']}",
                "point": [round(x, 6) for x in pt],
                "cell": cell(tiles[min(L, math.floor(d / TILE + 0.5))]),
                "distance_px": round(d, 2),
                "progress": d / length_px,
                "authored_progress": source["progress"],
                "warning_tick": warn_tick,
                "car_distance_at_warn_px": round(car_warn, 2),
                "car_distance_px": round(car_spawn, 2),
                "clearance_px": round(road_gap, 2),
                "clearance_cells": round(road_gap / TILE, 2),
                "world_clearance_px": round(w_spawn, 2),
                "world_clearance_at_warn_px": round(w_warn, 2),
                "world_clearance_min_warn_window_px": round(min(w_spawn, w_warn, w_mid), 2),
                "unintervened_hit_seconds": round(hit_s, 2),
                "unintervened_hit_tick": int(hit_at),
                "side": "ahead" if d > car_spawn else "behind",
                "defender_feet_between": defenders[:8],
                "tier": tier,
            })

    if len(resolved) != len(expected):
        raise ValueError("ESCORT_V4_ORPHAN_EVENT")
    return result


def build_escort_v4_special(candidate: dict, ref: dict, range_mode: str = "trial_60"):
    """Build complete v4 7-wave 4-segment special projection for an escort candidate."""
    route = candidate["route"]
    scene = candidate["scene"]
    goal = candidate["goal"]
    waves = copy.deepcopy(candidate["wave"]["waves"])
    special = copy.deepcopy(goal["special"])

    stations, wave_plan = plan_four_stations(route, scene, goal)
    ambushes = plan_safe_ambushes_v4(route, scene, goal, waves, stations, wave_plan, ref, range_mode=range_mode)

    # Update waves with new ambush_progress
    for a in ambushes:
        waves[a["wave"] - 1]["spawns"][a["spawn_index"]]["ambush_progress"] = a["progress"]

    # Build markers & events cleanly for 4 stations + 7-wave schedule + safe ambushes
    markers = []
    for s in stations:
        markers.append({
            "id": f"station-{s['index'] + 1}",
            "type": "escort_stop",
            "cell": s["cell"],
            "label": f"{s['index'] + 1} {s['name']}",
            "lane": 0,
            "state": "waiting",
            "wave": s["index"] * 2 + 1,
        })
    markers.append({"id": "warehouse", "type": "escort_home", "cell": int(goal["home_cell"]), "label": "终仓", "lane": 1})
    for a in ambushes:
        markers.append({
            "id": a["id"],
            "type": "escort_ambush",
            "cell": a["cell"],
            "point": a["point"],
            "label": f"W{a['wave']} 伏击({a['clearance_cells']:.1f}格)",
            "lane": 0,
            "wave": a["wave"],
            "state": "warning",
            "progress": a["progress"],
        })

    events = []
    for wp in wave_plan:
        s = stations[wp["station_index"]]
        events.append({
            "kind": "cart_stop" if wp["mode"] == "drive" else "cart_hold",
            "wave": wp["wave"],
            "mode": wp["mode"],
            "station_index": wp["station_index"],
            "cell": s["cell"],
            "distance_px": s["distance_px"],
            "duration_ticks": wp["wait_ticks"],
            "lane": 0,
        })
    for a in ambushes:
        events.append({
            "kind": "ambush",
            "wave": a["wave"],
            "cell": a["cell"],
            "point": a["point"],
            "lane": 0,
            "tick": a["at_tick"],
            "source_index": a["source_index"],
            "enemy": a["enemy"],
            "warning_tick": a["warning_tick"],
            "progress": a["progress"],
        })

    special["schedule_mode"] = "seven_waves_four_segments"
    special["stations"] = stations
    special["wave_plan"] = wave_plan
    special["ambushes"] = ambushes
    special["markers"] = markers
    special["events"] = events
    special["planning"] = "Trial v4: 7 waves / 4 segments (drive W1/3/5/7, hold W2/4/6), 4-6 cell safe ambushes with 3s warning & dual-timepoint world clearance."
    return special, waves, ambushes


def generate_q18_extended_candidate(output_path: Path | None = None):
    """Build a playable 32-40 step extended-route autumn Q18-A derived comparison candidate.
    Uses real M45 route/scene/wave producers with zero asset scaling or coordinate stretching.
    """
    import m45_production_roads
    import m45_q07
    import m45_scene
    from m45_generate import base_for, seedmap, versions
    from m45_capacity import evaluate

    brief = brief_for("Q18")
    brief["title"] = "折返运粮线（加长四段对照）"
    brief["intent"] = "32–40格加长路线七波四段护送对照，每段8–10格，保留仓库旁路与正常车速。"
    ref = base_for("Q18", legacy_rules=True)
    # Search real production routes (and M3A fallback via Q07 bank) for an autumn escort route with L in 32..40!
    candidates = []
    from m45_routes import _bank, _candidate
    from m45_route_geometry import Rejected

    # Check both production_roads and M3A bank for clean 32..40 step routes with valid bypass & 4-segment stops
    for seed_offset in range(0, 8):
        seed = brief["seed"] + seed_offset * 97
        # 1. Production roads
        try:
            rr = m45_production_roads.generate(brief, seed, budget=24, adapt=lambda rt, b, rng: m45_q07.annotate(rt, b))
            for r in rr["routes"]:
                L = len(r["expanded"][0]) - 1
                if 32 <= L <= 40:
                    candidates.append((L, seed, r))
        except Exception:
            pass
        # 2. M3A bank (same bank that produced Q07-B L=36!)
        bank = _bank(seed)
        import random
        rng = random.Random(seed)
        for fam in bank["bank"]:
            for row in fam["rows"]:
                try:
                    raw_r = _candidate(brief, fam, row, bank["source_sha256"], 2, rng, seed)
                    r = m45_q07.annotate(raw_r, brief)
                    L = len(r["expanded"][0]) - 1
                    if 32 <= L <= 40:
                        candidates.append((L, seed, r))
                except Rejected:
                    continue
        if len(candidates) >= 12:
            break

    # Sort by closeness to 36 steps (ideal 4 × 9 steps!)
    candidates.sort(key=lambda x: (abs(x[0] - 36), -x[0], x[2]["fingerprint"]))
    seen_fp = set()
    ref_v3 = base_for("Q18", legacy_rules=False)
    ver = versions("Q18")

    for L, roadseed, r in candidates:
        fp = r["fingerprint"]
        if fp in seen_fp:
            continue
        seen_fp.add(fp)
        try:
            wave = m45_q07.compile_waves(brief, r, ref_v3)
        except ValueError:
            continue
        for j in range(6):
            seeds = seedmap(brief, r, j, roadseed)
            try:
                sc = m45_scene.compose(brief, r, seeds)
                g = goal_for(brief, r, sc, seeds)
                validate_goal(g, r, sc)
                rep = evaluate(brief, r, sc, wave, ref_v3, g)
                if rep["rejects"]:
                    continue
                cand = seal({
                    "schema": "garden-q/1.0",
                    "qid": "Q18",
                    "id": "Q18-A-LONG",
                    "brief": brief,
                    "route": r,
                    "scene": sc,
                    "goal": g,
                    "wave": wave,
                    "report": rep,
                    "seeds": seeds,
                    "versions": ver,
                    "parents": [],
                })
                # Verify it also passes full v4 4-segment + safe ambush solver!
                sp_v4, _, ambs_v4 = build_escort_v4_special(cand, ref, range_mode="trial_60")
                if all(a["tier"] == 0 for a in ambs_v4):
                    if output_path is not None:
                        output_path.parent.mkdir(parents=True, exist_ok=True)
                        output_path.write_text(json.dumps(cand, ensure_ascii=False, sort_keys=True, indent=1) + "\n", encoding="utf-8")
                    return cand, sp_v4, ambs_v4
            except ValueError:
                continue
    raise RuntimeError("Could not find a 32-40 step extended Q18-A route passing all hard gates")


if __name__ == "__main__":
    ref = json.loads((REFERENCE / "Q07.json").read_bytes())
    for cid in ("Q18-A", "Q18-B", "Q18-C", "Q07-A", "Q07-B", "Q07-C"):
        c = json.loads((FROZEN / f"{cid}.json").read_bytes())
        sp, ws, ambs = build_escort_v4_special(c, ref, "trial_60")
        L = len(c["route"]["expanded"][0]) - 1
        steps = [s["step"] for s in sp["stations"]]
        segs = [steps[0]] + [steps[i] - steps[i - 1] for i in range(1, 4)]
        print(f"=== {cid} (L={L}, segs={segs}, steps={steps}) ===")
        for a in ambs:
            print(
                f"  W{a['wave']} {a['enemy']:9s} t={a['at_tick']:3d} warn={a['warning_tick']:2d} "
                f"road_gap={a['clearance_px']:5.1f}px({a['clearance_cells']:.1f}c) "
                f"world_min={a['world_clearance_min_warn_window_px']:5.1f}px "
                f"hit={a['unintervened_hit_seconds']:.2f}s side={a['side']:6s} "
                f"defs={len(a['defender_feet_between'])} tier={a['tier']}"
            )
    out_p = ROOT / "game/tests/m45_derived/Q18-A-long.json"
    cand, sp, ambs = generate_q18_extended_candidate(out_p)
    L = len(cand["route"]["expanded"][0]) - 1
    steps = [s["step"] for s in sp["stations"]]
    segs = [steps[0]] + [steps[i] - steps[i - 1] for i in range(1, 4)]
    print(f"\n=== GENERATED {cand['id']} -> {out_p.relative_to(ROOT)} (L={L}, segs={segs}, steps={steps}, bypass={cand['route']['lengths'][1]}) ===")
    for a in ambs:
        print(
            f"  W{a['wave']} {a['enemy']:9s} t={a['at_tick']:3d} warn={a['warning_tick']:2d} "
            f"road_gap={a['clearance_px']:5.1f}px({a['clearance_cells']:.1f}c) "
            f"world_min={a['world_clearance_min_warn_window_px']:5.1f}px "
            f"hit={a['unintervened_hit_seconds']:.2f}s side={a['side']:6s} "
            f"defs={len(a['defender_feet_between'])} tier={a['tier']}"
        )
