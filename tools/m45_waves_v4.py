"""M4/M5 Trial v4 differentiated playable wave comparisons (Q09-A, Q12-A, Q14-C, Q21-A).
Keeps frozen waves untouched; generates controlled experimental waves matching original per-wave
direct counts (>=15) and time windows while diversifying enemy threats:
  - AoE swarm (sprout_slime / slime clusters)
  - Staggered dual-ranged pressure (shell_thrower + chestnut_slinger in appropriate waves)
  - Burrow bypass (burrow_mole flanking frontline blockers)
  - Multi-lane staggered surges & armored/support pairings
Validated with m45_wave_capacity entrance spacing (same-mouth-tick=0, unforced serious overlap=0).
"""
from __future__ import annotations

import copy
import json
from collections import Counter
from pathlib import Path

from m45_contract import FROZEN, REFERENCE, ROOT, cell
from m45_effective import _fixed_entrance_capacity
from m45_wave_capacity import paths, shape, idx_data, near

WAVE_TRIAL_TARGETS = ("Q09-A", "Q12-A", "Q14-C", "Q21-A")

# Controlled experimental wave blueprints: exact same wave count and per-wave total as original,
# designed to test distinct tactical archetypes without inflating total count or wave duration.
BLUEPRINTS = {
    "Q09-A": {
        "theme": "兔耳清群与远程/遁地交替压制",
        "intent": "保留4波各15只；W1清群测试蘑菇/群控，W2果壳压前排+遁地绕内弯，W3烤栗鼠错峰压制+分裂群，W4双远程错路+三遁地决战。",
        "throw_damage": 10,
        "throw_armor": None,
        "waves": [
            # W1 (15): Swarm + fast rush across both rabbit ears
            {"counts": {"slime": 5, "sprout_slime": 4, "armadillo": 4, "wind_hare": 2},
             "lane_bias": {"sprout_slime": 0, "wind_hare": 1}},
            # W2 (15): Shell thrower front pressure + burrow mole bypassing inner bend
            {"counts": {"slime": 4, "armadillo": 3, "shell_slime": 2, "shell_thrower": 2, "burrow_mole": 3, "clover_medic": 1},
             "lane_bias": {"shell_thrower": 0, "burrow_mole": 1}},
            # W3 (15): Chestnut slinger burn pressure + sprout swarm + frost moth
            {"counts": {"slime": 4, "sprout_slime": 3, "armadillo": 3, "chestnut_slinger": 2, "frost_moth": 2, "shell_slime": 1},
             "lane_bias": {"chestnut_slinger": 1, "sprout_slime": 0}},
            # W4 (15): Split-lane dual ranged (staggered) + 3 burrow moles + armored escort
            {"counts": {"slime": 2, "armadillo": 2, "shell_slime": 3, "burrow_mole": 3, "shell_thrower": 2, "chestnut_slinger": 1, "clover_medic": 2},
             "lane_bias": {"shell_thrower": 0, "chestnut_slinger": 1, "burrow_mole": 1}},
        ],
    },
    "Q12-A": {
        "theme": "蟹钳左右错峰·滚甲突袭与烤栗压心",
        "intent": "保留4波各15只；左右蟹钳错峰波次，强化滚甲高速冲锋、热栗远程灼烧与遁地穿钳，逼出减速/控制与双侧协防。",
        "throw_damage": 10,
        "throw_armor": None,
        "waves": [
            # W1 (15): Staggered pincer rush (slime + armadillo + roller)
            {"counts": {"slime": 5, "armadillo": 5, "roller": 3, "wind_hare": 2},
             "lane_bias": {"roller": 0, "wind_hare": 1}, "stagger_lane1": 28},
            # W2 (15): Chestnut slinger suppression + armored crab shell push
            {"counts": {"slime": 4, "shell_slime": 4, "armadillo": 3, "chestnut_slinger": 2, "burrow_mole": 2},
             "lane_bias": {"chestnut_slinger": 0, "burrow_mole": 1}, "stagger_lane1": 22},
            # W3 (15): Dual-pincer roller surge + shell thrower + frost moth
            {"counts": {"slime": 3, "roller": 4, "armadillo": 3, "shell_thrower": 2, "frost_moth": 2, "wind_hare": 1},
             "lane_bias": {"shell_thrower": 1, "roller": 0}, "stagger_lane1": 32},
            # W4 (15): Asymmetric final clamp: ranged burn + shell thrower + burrow + medic sustain
            {"counts": {"shell_slime": 3, "roller": 3, "burrow_mole": 3, "chestnut_slinger": 2, "shell_thrower": 1, "clover_medic": 2, "armadillo": 1},
             "lane_bias": {"chestnut_slinger": 0, "shell_thrower": 1, "burrow_mole": 1}, "stagger_lane1": 24},
        ],
    },
    "Q14-C": {
        "theme": "长蛇溪回·双远程错峰与遁地穿蛇",
        "intent": "保留6波[15,15,15,15,20,24]；突出长蛇路径上果壳与烤栗在不同波次与不同入口交替施压，结合掘地绕前排与药篓续航。",
        "throw_damage": 12,
        "throw_armor": 8,
        "waves": [
            # W1 (15): Opening mix + early burrow probe
            {"counts": {"slime": 5, "armadillo": 4, "shell_slime": 3, "burrow_mole": 2, "wind_hare": 1},
             "lane_bias": {"burrow_mole": 1}},
            # W2 (15): Chestnut slinger + sprout swarm
            {"counts": {"slime": 4, "sprout_slime": 4, "armadillo": 3, "chestnut_slinger": 2, "clover_medic": 2},
             "lane_bias": {"chestnut_slinger": 0, "sprout_slime": 1}},
            # W3 (15): Shell thrower volley + armored front
            {"counts": {"slime": 4, "shell_slime": 3, "armadillo": 3, "shell_thrower": 3, "burrow_mole": 2},
             "lane_bias": {"shell_thrower": 0, "burrow_mole": 1}},
            # W4 (15): Burrow bypass wave + frost moth + roller
            {"counts": {"slime": 3, "armadillo": 3, "burrow_mole": 4, "frost_moth": 3, "roller": 2},
             "lane_bias": {"burrow_mole": 0, "roller": 1}},
            # W5 (20): Staggered dual ranged + brass beetle + sustain
            {"counts": {"slime": 5, "armadillo": 3, "shell_slime": 3, "shell_thrower": 2, "chestnut_slinger": 2, "burrow_mole": 2, "brass_beetle": 2, "clover_medic": 1},
             "lane_bias": {"shell_thrower": 0, "chestnut_slinger": 1}},
            # W6 (24): Full crescendo swarm + dual ranged + burrow + armored
            {"counts": {"slime": 6, "sprout_slime": 4, "armadillo": 3, "shell_slime": 3, "shell_thrower": 2, "chestnut_slinger": 2, "burrow_mole": 2, "brass_beetle": 2},
             "lane_bias": {"shell_thrower": 0, "chestnut_slinger": 1, "burrow_mole": 2}},
        ],
    },
    "Q21-A": {
        "theme": "四口错峰围灯·分口职能怪潮",
        "intent": "保留6波[15,15,15,15,20,24]与4物理入口；四口各自承担清群/重甲/双远程/遁地突袭职能并错峰出击，测试多向协防与8守卫组合。",
        "throw_damage": 12,
        "throw_armor": 8,
        "waves": [
            # W1 (15): Four-mouth staggered opening (swarm + armor + mole probe)
            {"counts": {"slime": 5, "sprout_slime": 3, "armadillo": 4, "shell_slime": 2, "burrow_mole": 1},
             "lane_roles": {0: ["sprout_slime", "slime"], 1: ["armadillo", "shell_slime"], 2: ["slime", "armadillo"], 3: ["burrow_mole", "slime"]},
             "lane_staggers": [0, 14, 26, 38]},
            # W2 (15): Chestnut slinger on lane 2 + burrow on lane 3 + swarm on lane 0
            {"counts": {"slime": 4, "sprout_slime": 3, "armadillo": 3, "chestnut_slinger": 2, "burrow_mole": 2, "clover_medic": 1},
             "lane_roles": {0: ["sprout_slime", "slime"], 1: ["armadillo", "clover_medic"], 2: ["chestnut_slinger", "slime"], 3: ["burrow_mole", "armadillo"]},
             "lane_staggers": [0, 18, 10, 30]},
            # W3 (15): Shell thrower on lane 1 + roller rush on lane 3 + armor on lane 0
            {"counts": {"slime": 4, "shell_slime": 3, "roller": 3, "shell_thrower": 3, "wind_hare": 2},
             "lane_roles": {0: ["shell_slime", "slime"], 1: ["shell_thrower", "slime"], 2: ["wind_hare", "slime"], 3: ["roller", "shell_slime"]},
             "lane_staggers": [0, 12, 24, 34]},
            # W4 (15): Burrow encirclement + frost moth freeze pressure
            {"counts": {"slime": 3, "armadillo": 3, "burrow_mole": 4, "frost_moth": 3, "chestnut_slinger": 2},
             "lane_roles": {0: ["burrow_mole", "slime"], 1: ["frost_moth", "armadillo"], 2: ["chestnut_slinger", "slime"], 3: ["burrow_mole", "frost_moth"]},
             "lane_staggers": [0, 16, 28, 8]},
            # W5 (20): Four-mouth alternating ranged + swarm + beetle
            {"counts": {"slime": 5, "sprout_slime": 3, "armadillo": 3, "shell_slime": 2, "shell_thrower": 2, "chestnut_slinger": 2, "burrow_mole": 2, "brass_beetle": 1},
             "lane_roles": {0: ["sprout_slime", "slime"], 1: ["shell_thrower", "shell_slime"], 2: ["chestnut_slinger", "armadillo"], 3: ["burrow_mole", "brass_beetle"]},
             "lane_staggers": [0, 14, 24, 36]},
            # W6 (24): Grand 4-mouth finale (all roles active, zero overlap)
            {"counts": {"slime": 6, "sprout_slime": 4, "armadillo": 3, "shell_slime": 3, "shell_thrower": 2, "chestnut_slinger": 2, "burrow_mole": 2, "brass_beetle": 2},
             "lane_roles": {0: ["sprout_slime", "slime"], 1: ["shell_thrower", "shell_slime"], 2: ["chestnut_slinger", "brass_beetle"], 3: ["burrow_mole", "armadillo"]},
             "lane_staggers": [0, 12, 22, 32]},
        ],
    },
}


def _ensure_ref_enemies(ref: dict):
    """Ensure extra native enemy definitions (sprout_slime, roller, herb_snail, chestnut_slinger)
    have exact native speed & body width in ref for entrance spacing checks."""
    out = copy.deepcopy(ref)
    extras = {
        "sprout_slime": {"speed": 36, "width": 26},
        "roller": {"speed": 42, "width": 28},
        "herb_snail": {"speed": 28, "width": 28},
        "chestnut_slinger": {"speed": 34, "width": 28},
        "brass_beetle": {"speed": 34, "width": 28},
        "shell_thrower": {"speed": 34, "width": 28},
        "burrow_mole": {"speed": 40, "width": 26},
        "frost_moth": {"speed": 36, "width": 26},
        "clover_medic": {"speed": 34, "width": 26},
        "wind_hare": {"speed": 41, "width": 26},
        "shell_slime": {"speed": 28, "width": 28},
        "armadillo": {"speed": 52, "width": 28},
        "slime": {"speed": 36, "width": 26},
    }
    for eid, meta in extras.items():
        if eid not in out["enemies"]:
            out["enemies"][eid] = {"id": eid, "speed": meta["speed"], "width": meta["width"]}
    return out


def build_experimental_waves(candidate: dict, ref: dict):
    """Build controlled differentiated waves for Q09-A, Q12-A, Q14-C, Q21-A with guaranteed
    entrance spacing (same-mouth-tick=0, unforced serious overlap=0) and exact original counts."""
    cid = candidate["id"]
    if cid not in BLUEPRINTS:
        return None
    bp = BLUEPRINTS[cid]
    pp = paths(candidate["route"])
    num_lanes = len(pp)
    ss = [shape(p) for p in pp]
    ext_ref = _ensure_ref_enemies(ref)
    orig_waves = candidate["wave"]["waves"]
    if len(orig_waves) != len(bp["waves"]):
        raise ValueError(f"Wave count mismatch for {cid}")

    new_waves = []
    for wi, (orig_w, spec) in enumerate(zip(orig_waves, bp["waves"])):
        orig_spawns = orig_w["spawns"]
        target_n = len(orig_spawns)
        # Expand enemy list deterministically
        enemy_pool = []
        for eid, cnt in spec["counts"].items():
            enemy_pool.extend([eid] * cnt)
        if len(enemy_pool) != target_n or target_n < 15:
            raise ValueError(f"Count mismatch {cid} W{wi+1}: {len(enemy_pool)} vs {target_n}")

        # Assign lanes respecting lane_roles / lane_bias while keeping balanced port load
        lane_bias = spec.get("lane_bias", {})
        lane_roles = spec.get("lane_roles", {})
        lane_buckets = [[] for _ in range(num_lanes)]
        # Sort so specialized actors get assigned first, then general fillers balance across lanes
        specialized = [e for e in enemy_pool if e in lane_bias or any(e in vs for vs in lane_roles.values())]
        general = [e for e in enemy_pool if e not in specialized]
        rr_idx = 0
        for e in specialized:
            if lane_roles:
                matching = [l for l, vs in sorted(lane_roles.items()) if e in vs and l < num_lanes]
                chosen_l = min(matching, key=lambda l: (len(lane_buckets[l]), l)) if matching else (rr_idx % num_lanes)
            elif e in lane_bias:
                chosen_l = lane_bias[e] % num_lanes
            else:
                chosen_l = rr_idx % num_lanes
            lane_buckets[chosen_l].append(e)
            rr_idx += 1
        for e in general:
            chosen_l = min(range(num_lanes), key=lambda l: (len(lane_buckets[l]), l))
            lane_buckets[chosen_l].append(e)

        # Schedule ticks per physical entrance within original [start_tick .. tail_tick] with 0 severe overlap!
        orig_start = int(orig_spawns[0]["at_tick"])
        orig_tail = int(orig_w.get("effective_tail_tick", orig_spawns[-1]["at_tick"]))
        stagger_list = spec.get("lane_staggers") or [0 if l == 0 else spec.get("stagger_lane1", 12 * l) for l in range(num_lanes)]

        # Group lanes by physical mouth cell
        mouth_to_lanes = {}
        for l in range(num_lanes):
            mc = cell(pp[l][0])
            mouth_to_lanes.setdefault(mc, []).append(l)

        scheduled = []
        for mc, mlanes in sorted(mouth_to_lanes.items()):
            # Interleave enemies across lanes sharing this physical mouth (usually 1 lane per mouth)
            seq = []
            for l in mlanes:
                # Order within lane: front/fast early, ranged/support mid, follow-up swarm late
                order_rank = {
                    "slime": 1, "sprout_slime": 2, "armadillo": 3, "roller": 4, "wind_hare": 5,
                    "shell_slime": 6, "burrow_mole": 7, "shell_thrower": 8, "chestnut_slinger": 9,
                    "brass_beetle": 10, "frost_moth": 11, "clover_medic": 12, "herb_snail": 13,
                }
                items = sorted(lane_buckets[l], key=lambda eid: (order_rank.get(eid, 20), eid))
                # Interleave fast and slow gently to avoid fast follower catching slow leader in first 84px
                # Putting faster enemies EARLIER guarantees zero overtaking overlap in first 84px!
                items.sort(key=lambda eid: (-float(ext_ref["enemies"][eid]["speed"]), order_rank.get(eid, 20), eid))
                for eid in items:
                    seq.append((l, eid))
            if not seq:
                continue
            base_t = orig_start + (stagger_list[mlanes[0]] if mlanes[0] < len(stagger_list) else 0)
            # Spread across [base_t .. orig_tail] with safe minimum tick gaps checked via near()
            avail_span = max(len(seq) * 8, orig_tail - base_t)
            ideal_step = max(6, avail_span // max(1, len(seq)))
            cur_t = base_t
            placed_keys = []
            for idx_i, (l, eid) in enumerate(seq):
                row = {"at_tick": cur_t, "enemy": eid, "lane": l}
                if eid == "shell_thrower":
                    row["throw_damage"] = int(bp["throw_damage"])
                    if bp.get("throw_armor") is not None:
                        row["throw_armor"] = int(bp["throw_armor"])
                kdata = idx_data(ext_ref, l, row, ss)
                # Ensure zero same-tick and zero severe overlap with all prior spawns at this mouth
                while any(
                    cur_t <= pt or near(pk, kdata, cur_t - pt)[0] > 0
                    for pt, pk in placed_keys
                ):
                    cur_t += 1
                row["at_tick"] = cur_t
                placed_keys.append((cur_t, kdata))
                scheduled.append(row)
                cur_t += ideal_step

        # Guarantee wave starts at orig_start (shift earliest spawn back to orig_start if needed and safe)
        scheduled.sort(key=lambda r: (r["at_tick"], r["lane"], r["enemy"]))
        min_t = scheduled[0]["at_tick"]
        if min_t > orig_start:
            shift = min_t - orig_start
            for r in scheduled:
                r["at_tick"] -= shift
        # Verify final capacity strictly using exact production auditor
        w_obj = copy.deepcopy(orig_w)
        w_obj["spawns"] = scheduled
        w_obj["source_order"] = list(range(len(scheduled)))
        w_obj["effective_tail_tick"] = scheduled[-1]["at_tick"]
        cap = _fixed_entrance_capacity(w_obj, pp, ext_ref)
        if not cap["accepted"] or cap["same_tick_pairs"] != 0 or cap["severe_ticks"] != 0:
            raise ValueError(f"EXP_WAVE_OVERLAP {cid} W{wi+1}: {cap['witness']}")
        w_obj["capacity"] = cap
        w_obj["exp_wave_meta"] = {
            "theme": bp["theme"],
            "counts": dict(Counter(r["enemy"] for r in scheduled)),
            "orig_counts": dict(Counter(r["enemy"] for r in orig_spawns)),
            "orig_tail_tick": orig_tail,
            "exp_tail_tick": scheduled[-1]["at_tick"],
        }
        new_waves.append(w_obj)

    return {
        "id": cid,
        "variant": "exp",
        "theme": bp["theme"],
        "intent": bp["intent"],
        "waves": new_waves,
    }


if __name__ == "__main__":
    for cid in WAVE_TRIAL_TARGETS:
        c = json.loads((FROZEN / f"{cid}.json").read_bytes())
        rkey = c["brief"].get("reference", c["qid"])
        ref = json.loads((REFERENCE / f"{rkey}.json").read_bytes())
        res = build_experimental_waves(c, ref)
        print(f"=== {cid} ({res['theme']}) ===")
        for w in res["waves"]:
            m = w["exp_wave_meta"]
            cap = w["capacity"]
            print(
                f"  W{w['wave']}: n={len(w['spawns'])} tail={m['exp_tail_tick']}(orig={m['orig_tail_tick']}) "
                f"same_tick={cap['same_tick_pairs']} severe={cap['severe_ticks']} counts={m['counts']}"
            )
