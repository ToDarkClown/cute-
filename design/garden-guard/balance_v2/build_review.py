"""Compile the S5 balance proposal; never modify game/, policies, or saves.

python -X utf8 design/garden-guard/balance_v2/build_review.py
python -X utf8 design/garden-guard/balance_v2/build_review.py --check
All time values are deterministic integer 20 Hz ticks. This is a design
compiler and arithmetic audit, not an implementation of the Godot combat.
"""
from __future__ import annotations

import argparse
from collections import Counter
from copy import deepcopy
import hashlib
import json
import math
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
SPEC = json.loads((HERE / "balance_spec.json").read_text(encoding="utf-8"))
BASELINE = json.loads((HERE / "baseline_inputs.json").read_text(encoding="utf-8"))
# Reproduce the approved Nov 19 proposal, without reinterpreting the running
# game's newer maps as the original audit. Runtime checks live in tools/.
for source_name, source_text in BASELINE["files"].items():
    assert hashlib.sha256(source_text.encode("utf-8")).hexdigest() == BASELINE["source_sha256"][source_name], source_name


def source_json(name):
    return json.loads(BASELINE["files"][name])


ENEMIES = {e["id"]: e for e in SPEC["enemies"]}
GUARDS = {g["id"]: g for g in SPEC["guardians"]}
PROFILES = {
    "probe": ("逐路试探", ["slime", "slime", "armadillo", "slime"]),
    "swarm": ("密集团", ["slime", "slime", "slime", "sprout_slime", "slime", "slime", "armadillo"]),
    "armor": ("重甲压线", ["shell_slime", "slime", "shell_slime", "slime", "armadillo"]),
    "rush": ("侧路快攻", ["slime", "roller", "armadillo", "slime", "slime", "slime"]),
    "support": ("重甲护送", ["shell_slime", "slime", "slime", "herb_snail", "slime", "shell_slime", "slime", "armadillo"]),
    "burrow": ("前后穿插", ["slime", "burrow_mole", "slime", "armadillo", "shell_slime", "slime"]),
    "converge": ("合流压力", ["shell_slime", "slime", "sprout_slime", "armadillo", "slime", "roller", "slime"]),
    "recovery": ("低压恢复", ["slime", "armadillo", "slime"]),
    "finale": ("分段总攻", ["shell_slime", "slime", "sprout_slime", "slime", "roller", "slime", "herb_snail", "slime", "burrow_mole", "armadillo"]),
}
SPECIAL = {"roller", "herb_snail", "burrow_mole"}
INTRO = {5: "armadillo", 11: "shell_slime", 15: "roller", 31: "sprout_slime", 41: "herb_snail", 46: "burrow_mole"}


def encoded(value):
    return json.dumps(value, ensure_ascii=False, indent=2) + "\n"


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def round_hp(value):
    return math.floor(value + 0.5)


def damage(raw, resist, penetration=0):
    return max(1, round_hp(raw * (100 - max(0, resist - penetration)) / 100))


def expand_cells(path):
    result = [tuple(path[0])]
    for a, b in zip(path, path[1:]):
        x, y = a
        dx = 0 if b[0] == x else (1 if b[0] > x else -1)
        dy = 0 if b[1] == y else (1 if b[1] > y else -1)
        while (x, y) != tuple(b):
            x, y = x + dx, y + dy
            result.append((x, y))
    return result


def free_ticks(enemy_id, distance):
    """Free-running forecast for shared-cell synchronization, no blocking/slow.

    Synchronization uses normal slimes only, but forecast roller timings fully
    here so analytical arrival annotations do not omit its charge warning.
    Mole arrival is not claimed by this helper.
    """
    e = ENEMIES[enemy_id]
    if enemy_id == "roller":
        normal_distance = e["speed"] * 3.75
        seconds = distance / e["speed"] if distance <= normal_distance else 3.75 + (distance - normal_distance) / e["charge_speed"]
    else:
        seconds = distance / e["speed"]
    return math.ceil(seconds * 20)


def select_profile(number, wave, waves):
    if wave == waves - 1:
        return "finale"
    if number in INTRO and wave == (1 if number == 41 else 0):
        return {5: "rush", 11: "armor", 15: "rush", 31: "swarm", 41: "support", 46: "burrow"}[number]
    if wave == 0:
        return "probe"
    if wave == 2:
        return "recovery"
    pool = ["swarm", "armor", "rush"] if number < 31 else ["swarm", "armor", "rush", "converge"] if number < 41 else ["support", "swarm", "burrow", "rush", "converge"]
    return pool[(number + wave - 1) % len(pool)]


def make_tokens(profile, budget, number, lane_count):
    wheel = PROFILES[profile][1]
    result, spent = [], 0.0
    for i in range(80):
        key = wheel[i % len(wheel)]
        if ENEMIES[key]["intro_level"] > number:
            key = "slime"
        cost = ENEMIES[key]["threat"]
        if spent + cost > budget + 0.01 and len(result) >= lane_count:
            break
        result.append(key)
        spent += cost
    # Guarantee a readable first introduction without stacking a second new rule.
    if number in INTRO and profile == {5: "rush", 11: "armor", 15: "rush", 31: "swarm", 41: "support", 46: "burrow"}[number]:
        key = INTRO[number]
        result = ["slime"] * max(len(result), 7 if key == "herb_snail" else 4)
        result[len(result) // 2] = key
    # A support enemy cannot occupy >15% of a small pack; remove excess, never
    # add hidden HP/armor or postpone spawns to repair a budget at runtime.
    supports = 0
    special = 0
    for i, key in enumerate(result):
        if key == "herb_snail":
            supports += 1
            if supports > min(lane_count, math.floor(len(result) * .15)):
                result[i] = "slime"
                key = "slime"
        if key in SPECIAL:
            special += 1
            if special > math.floor(len(result) * .35):
                result[i] = "slime"
    return result


def opening_coverage(level):
    """Find distinct cheap frontline pads touching each lane; not a win solver."""
    paths = [expand_cells(p) for p in level["recipe"]["variants"][0]["paths"]]
    pads = level["recipe"]["pad_cells"]
    used, selected = set(), []
    for lane, path in enumerate(paths):
        candidates = []
        for pad_index, pad in enumerate(pads):
            if pad_index in used:
                continue
            for index, cell in enumerate(path[1:-2], 1):
                distance = math.dist(pad, cell) * 56
                if distance <= GUARDS["bigmouth"]["radius"]:
                    candidates.append((abs(index / len(path) - .45), distance, pad_index, index))
        assert candidates, (level["id"], lane, "no distinct frontline pad")
        _, distance, pad_index, path_index = min(candidates)
        used.add(pad_index)
        selected.append({"lane": lane, "pad_index": pad_index, "cell": pads[pad_index], "distance_to_road_px": round(distance, 2), "path_fraction": round(path_index / (len(path)-1), 3)})
    return {"cost": len(selected) * GUARDS["bigmouth"]["cost"], "pads": selected, "limitation": "只证明每路有可负担的接战守位；不证明全波伤害、治疗或实际通关。"}


def make_wave(level, wave_index, chapter, previous=None):
    number = int(level["id"][1:])
    paths = [expand_cells(p) for p in level["recipe"]["variants"][0]["paths"]]
    lanes, wave_count = len(paths), len(level["waves"])
    profile = select_profile(number, wave_index, wave_count)
    if number == 1:
        profile = ["probe", "probe", "swarm"][wave_index]
        tokens = ["slime"] * [2, 4, 6][wave_index]
        budget = len(tokens)
    else:
        progress = wave_index / max(1, wave_count-1)
        budget = (chapter["budget_first"] + progress * (chapter["budget_last"] - chapter["budget_first"])) * (.9 + .02 * ((number-1) % 10))
        if profile == "recovery":
            budget = previous["resolved_threat"]*.78
        tokens = make_tokens(profile, budget, number, lanes)
    # Rotate lead lane per wave/level, so the same road is not permanently safe.
    lead = (number + wave_index - 1) % lanes
    order = [(lead+i) % lanes for i in range(lanes)]
    streams = {lane: [] for lane in order}
    for i, key in enumerate(tokens):
        streams[order[i % lanes]].append(key)
    # Keep the snail behind a heavy leader, at most one snail per lane in a wave.
    for sequence in streams.values():
        if "herb_snail" in sequence:
            while sequence.count("herb_snail") > 1:
                sequence[sequence.index("herb_snail")] = "slime"
            sequence.remove("herb_snail")
            if "shell_slime" in sequence:
                sequence.remove("shell_slime")
                sequence.insert(0, "shell_slime")
            elif sequence:
                sequence[0] = "shell_slime"
            sequence.insert(1, "herb_snail")
    groups, spawns = [], []
    prior_end = -1
    # Only explicit convergence packets synchronize arrival. Other packet
    # offsets are absolute designer-authored offsets, not aligned to tick 0.
    common = set(paths[0]).intersection(*(set(p) for p in paths[1:]))
    anchor_candidates = [cell for cell in common if all(.3 <= path.index(cell)/(len(path)-1) <= .8 for path in paths)]
    anchor = min(anchor_candidates, key=lambda cell: (sum(p.index(cell) for p in paths), cell)) if anchor_candidates and profile == "converge" and lanes <= chapter["peak_active_lanes"] else None
    arrival_ticks = [free_ticks("slime", p.index(anchor)*56) for p in paths] if anchor else []
    for rank, lane in enumerate(order):
        sequence = streams[lane]
        if not sequence:
            continue
        gap = chapter["gap_ticks"]
        if profile == "rush":
            gap = max(16, min(24, gap//2))
        if profile == "swarm":
            gap = max(24, gap-12)
        if profile == "recovery":
            gap += 16
        if profile == "probe":
            start = max(rank * chapter["lane_offset_ticks"], prior_end+60 if rank else 0)
        elif profile == "finale" and number >= 61:
            # two lanes, a readable handover, then the other one/two lanes.
            start = rank % 2 * 16 + (0 if rank < 2 else max(120, prior_end+60))
        else:
            start = rank * chapter["lane_offset_ticks"]
        if anchor:
            # Normal slimes lead this packet so the speed used in the forecast
            # matches the actual unit. Paid threat can only decrease here.
            sequence[0] = "slime"
            start = max(arrival_ticks) - arrival_ticks[lane]
        if not anchor and rank >= chapter["peak_active_lanes"]:
            # A chapter's stream concurrency limit is a real constraint, not
            # just a narrative label. Existing living monsters may overlap.
            older = groups[rank-chapter["peak_active_lanes"]]
            start = max(start, older["start_tick"]+older["offset_ticks"][-1]+60)
        offsets = []
        for i, key in enumerate(sequence):
            offset = i*gap
            if key == "herb_snail" and i == 1:
                offset = 76 if sequence[0] == "shell_slime" else gap
            if offsets:
                offset = max(offset, offsets[-1]+(24 if profile != "rush" else 16))
            offsets.append(offset)
        group_id = len(groups)
        for i, (key, offset) in enumerate(zip(sequence, offsets)):
            spawns.append({"enemy": key, "lane": lane, "at_tick": start+offset, "group_order": group_id, "index_in_group": i})
        prior_end = max(prior_end, start+offsets[-1])
        groups.append({"id": group_id, "lane": lane, "start_tick": start, "enemy_sequence": sequence, "offset_ticks": offsets, "default_interval_ticks": gap})
    spawns.sort(key=lambda s: (s["at_tick"], s["lane"], s["group_order"], s["index_in_group"]))
    # One advertised elite only at a chapter checkpoint's final pressure wave.
    if number >= 21 and number % 10 == 0 and wave_index == wave_count-1:
        eligible = [s for s in spawns if s["enemy"] in {"armadillo", "shell_slime", "sprout_slime"}]
        if eligible:
            eligible[len(eligible)//2]["elite"] = True
    hp_multiplier = round(1+.025*(chapter["chapter"]-1)+.002*((number-1) % 10), 3)
    possible = len(spawns)+2*sum(s["enemy"] == "sprout_slime" for s in spawns)
    total_hp = 0
    for s in spawns:
        factor = hp_multiplier * (1.6 if s.get("elite") else 1)
        total_hp += math.ceil(ENEMIES[s["enemy"]]["hp"]*factor)
        if s["enemy"] == "sprout_slime":
            total_hp += 2*math.ceil(ENEMIES["slimelet"]["hp"]*factor)
    first = {lane: min(s["at_tick"] for s in spawns if s["lane"] == lane) for lane in streams if streams[lane]}
    result = {"wave": wave_index+1, "profile": profile, "name": PROFILES[profile][0], "target_threat_budget": round(budget, 2), "resolved_threat": round(sum(ENEMIES[s["enemy"]]["threat"]*(1.6 if s.get("elite") else 1) for s in spawns), 2), "count": len(spawns), "total_entities_upper_bound": possible, "raw_hp_including_children": total_hp, "first_spawn_tick_by_lane": first, "last_spawn_tick": max(s["at_tick"] for s in spawns), "groups": groups, "spawns": spawns}
    if anchor:
        result["free_arrival_sync"] = {"cell": list(anchor), "arrival_tick": max(arrival_ticks), "enemy": "slime", "assumption": "仅自由行走预测；不含阻挡、减速与推退。"}
    elif profile == "converge":
        result["name"] = "分路交叉施压"
        result["geometry_note"] = "全路中段合流几何或本章并行组预算不满足；采用错峰入场，不宣称同步合流。"
    return result


def breakpoints():
    result = []
    for g in SPEC["guardians"]:
        if g["damage"] <= 0:
            continue
        for e in SPEC["enemies"]:
            hp, shots, dealt = e["hp"], 0, 0
            resist = e[g["damage_type"]+"_resist_pct"]
            while dealt < hp:
                shots += 1
                raw = g["damage"] + (4 if g["id"] == "longneck" and shots % 4 == 0 else 0)
                dealt += damage(raw, resist, g.get("penetration_pp", 0))
            result.append({"guardian": g["id"], "enemy": e["id"], "damage_per_normal_hit": damage(g["damage"], resist, g.get("penetration_pp", 0)), "attacks_to_defeat_parent": shots, "time_from_first_hit_seconds": round((shots-1)*g["interval_ticks"]/20, 2), "assumptions": "1倍HP、无改良无增益、首次攻击计数为1、目标持续可选且在射程；不算技能/治疗/子体/走位；蘑菇只计主目标。"})
    return result


def validate(proposal):
    assert len(proposal["levels"]) == 100
    assert sum(len(l["waves"]) for l in proposal["levels"]) == 516
    assert damage(8, 60) == 3
    assert damage(6, 0) == 6
    assert damage(5, 25) == 4
    assert damage(7, 100) == 1
    assert math.ceil(12*1.243*1.6) == 24  # child multiplier applied once
    points = {(b["guardian"],b["enemy"]):b for b in breakpoints()}
    assert points["longneck","slime"]["time_from_first_hit_seconds"] < points["deepseek","slime"]["time_from_first_hit_seconds"]
    assert points["deepseek","shell_slime"]["time_from_first_hit_seconds"] < points["longneck","shell_slime"]["time_from_first_hit_seconds"]
    assert points["longneck","herb_snail"]["time_from_first_hit_seconds"] < points["deepseek","herb_snail"]["time_from_first_hit_seconds"]
    sync = 0
    for level in proposal["levels"]:
        number, lanes = int(level["id"][1:]), level["lane_count"]
        assert level["initial_food"] >= level["opening_frontline"]["cost"]
        assert len(level["opening_frontline"]["pads"]) <= level["team_cap"]
        for previous, current in zip(level["waves"], level["waves"][1:]):
            if current["profile"] == "recovery":
                assert current["resolved_threat"] < previous["resolved_threat"]
        for w in level["waves"]:
            spawns = w["spawns"]
            assert 0 < len(spawns) <= 80 and spawns[0]["at_tick"] == 0
            assert w["total_entities_upper_bound"] <= 56
            assert w["last_spawn_tick"] <= 1400
            assert spawns == sorted(spawns, key=lambda s: (s["at_tick"], s["lane"], s["group_order"], s["index_in_group"]))
            assert sum(s["enemy"] in SPECIAL for s in spawns) <= math.floor(len(spawns)*.35)
            assert sum(s["enemy"] == "herb_snail" for s in spawns) <= math.floor(len(spawns)*.15)
            assert sum(bool(s.get("elite")) for s in spawns) <= 1
            for lane in range(lanes):
                assert sum(s["enemy"] == "herb_snail" and s["lane"] == lane for s in spawns) <= 1
            for s in spawns:
                assert s["enemy"] != "slimelet" and ENEMIES[s["enemy"]]["intro_level"] <= number
                assert 0 <= s["lane"] < lanes and isinstance(s["at_tick"], int)
            expanded = []
            for g in w["groups"]:
                for i, (key, offset) in enumerate(zip(g["enemy_sequence"], g["offset_ticks"])):
                    expanded.append((key, g["lane"], g["start_tick"]+offset, g["id"], i))
            for tick in {g["start_tick"] for g in w["groups"]}:
                assert sum(g["start_tick"] <= tick <= g["start_tick"]+g["offset_ticks"][-1] for g in w["groups"]) <= SPEC["chapters"][level["chapter"]-1]["peak_active_lanes"]
            assert sorted(expanded) == sorted((s["enemy"], s["lane"], s["at_tick"], s["group_order"], s["index_in_group"]) for s in spawns)
            first = list(w["first_spawn_tick_by_lane"].values())
            sync += len(set(first)) == 1
    assert sync < 516//5
    return {"result": "PASS_DESIGN_ONLY", "levels": 100, "waves": 516, "all_lane_first_spawns_same_tick": sync, "checks": SPEC["acceptance"]["design_checks"], "runtime_status": "NOT_IMPLEMENTED_NOT_TESTED"}


def current_audit(levels):
    content = source_json("game/data/content.json")
    guards = deepcopy(content["guardians"])
    offsets = {"bigmouth":32,"healer":-50,"longneck":-60,"fog":-20,"mushroom":-40,"bell":-20,"deepseek":-40,"claude":-40}
    for g in guards:
        if g["id"] == "bigmouth":
            g.update(cost=2, damage=3, interval_ticks=32)
        g["radius"] += offsets[g["id"]]
        if g["id"] in {"longneck", "mushroom"}:
            g["damage"] += 1
    chapter_stats = []
    for ch in range(1,11):
        subset = [l for l in levels if l["chapter"] == ch]
        waves = [w for l in subset for w in l["waves"]]
        sync = 0
        for w in waves:
            first = {}
            for s in w["spawns"]:
                first.setdefault(s["lane"], s["at_tick"])
            sync += len(set(first.values())) == 1
        chapter_stats.append({"chapter":ch, "waves":len(waves), "min_enemies":min(len(w["spawns"]) for w in waves), "max_enemies":max(len(w["spawns"]) for w in waves), "simultaneous_first_spawns":sync})
    hashes = BASELINE["source_sha256"]
    return {"date":"2026-11-19", "method":"读取当前工作区源码，应用S5反馈覆盖，计算零天赋／零改良／默认形态／非高地基础值；没有执行或修改游戏。", "guardians":guards, "chapters":chapter_stats, "all_lane_first_spawns_same_tick":sum(x["simultaneous_first_spawns"] for x in chapter_stats), "source_sha256":hashes, "findings":["现有100关516波均为所有已编队路线首怪同帧入场。", "S5Combat.move_enemies在调用父类移动前清空target；当前接触攻击不停止沿路移动。", "基础数据会被apply_feedback_balance、stats和effective_interval再次覆盖；只读content.json不能得到真实基础战斗值。", "硬壳固定护甲与关卡额外armor_bonus叠加，削弱小额高频攻击；各种普通守卫攻击尚未区分物理／术式。", "不同道路按归一化进度排序，未直接比较不同路长与速度下的预计出口时间。"]}


def compile_all():
    levels = [source_json(name) for name in sorted(BASELINE["files"]) if name.startswith("game/data/campaign100/g")]
    result = {"version":SPEC["version"], "status":SPEC["status"], "simulation_hz":20, "schedule_revision":"authored_v2", "level_ids_unchanged":True, "geometry_source":"game/data/campaign100/g*.json 当前工作区；不写回", "levels":[]}
    for original in levels:
        chapter = SPEC["chapters"][original["chapter"]-1]
        waves = []
        for i in range(len(original["waves"])):
            waves.append(make_wave(original, i, chapter, waves[-1] if waves else None))
        proposed = {"id":original["id"], "name":original["name"], "chapter":original["chapter"], "goal":original["goal"], "lane_count":len(original["recipe"]["variants"][0]["paths"]), "initial_food":max(original["initial_food"],chapter["initial_food_floor"]), "team_cap":original["team_cap"], "hp_multiplier":round(1+.025*(chapter["chapter"]-1)+.002*((int(original["id"][1:])-1) % 10),3), "source_level_sha256":BASELINE['source_sha256'][f"game/data/campaign100/{original['id'].lower()}.json"], "opening_frontline":opening_coverage(original), "waves":waves}
        result["levels"].append(proposed)
    audit = current_audit(levels)
    validation = validate(result)
    return {"current_audit.json":audit, "campaign_proposal.json":result, "breakpoints.json":breakpoints(), "design_validation.json":validation}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true", help="verify generated design files without writing")
    args = parser.parse_args()
    generated = compile_all()
    for name, obj in generated.items():
        expected = encoded(obj)
        path = HERE/name
        if args.check:
            assert path.read_text(encoding="utf-8") == expected, f"stale proposal: {name}"
        else:
            path.write_text(expected, encoding="utf-8")
    print(encoded(generated["design_validation.json"]))


if __name__ == "__main__":
    main()
