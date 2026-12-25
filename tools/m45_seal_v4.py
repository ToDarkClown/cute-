"""M4/M5 Trial v4 general seal-cell selection & 90-map legacy seal audit.
Evaluates candidate cells under the new 60% non-melee attack radius using real path sampling,
separating melee & ranged value, multi-pass inner bends, multi-entrance independent coverage,
and marginal unlock gain relative to the best same-side free substitute.
"""
from __future__ import annotations

import json
import math
from pathlib import Path

from m45_capacity import intervals
from m45_contract import FROZEN, REFERENCE, ROOT, box_cells, cell, d2, frozen_index, site_info, xy
from m45_wave_capacity import TILE, common_merge, paths

RULES_V4_PATH = ROOT / "game/tests/m45_trial_v4_rules.json"


def load_v4_rules():
    return json.loads(RULES_V4_PATH.read_bytes())


def half_up(n: float) -> int:
    return math.floor(n + 0.5)


def v4_actor_radii(ref: dict, range_mode: str = "trial_60") -> dict:
    rules = load_v4_rules()
    p90, q90 = rules["legacy_90_scale"]
    p60, q60 = rules["ranged_attack_scale"]
    ranged_attack = set(rules["ranged_attack_actors"])
    out = {}
    for actor in rules["actors"]:
        a = ref["actors"][actor]
        orig = int(a.get("original_radius", a["radius"]))
        orig_high = int(a.get("original_high_radius", a["high_radius"]))
        hdiff = orig_high - orig
        r90 = half_up(orig * p90 / q90)
        if range_mode == "original":
            base = orig
        elif range_mode == "legacy_90":
            base = r90
        elif range_mode == "trial_60":
            base = half_up(r90 * p60 / q60) if actor in ranged_attack else r90
        else:
            raise ValueError(f"Unknown range_mode: {range_mode}")
        out[actor] = {
            "original_radius": orig,
            "original_high_radius": orig_high,
            "legacy_90_radius": r90,
            "legacy_90_high_radius": r90 + hdiff,
            "radius": base,
            "high_radius": base + hdiff,
            "unlocked": bool(a["unlocked"]),
            "cost": int(a["cost"]),
            "role": rules["actor_range_roles"][actor],
        }
    return out


def _interval_overlap_px(ivs_a, ivs_b) -> float:
    total = 0.0
    for a0, a1 in ivs_a:
        for b0, b1 in ivs_b:
            lo = max(a0, b0)
            hi = min(a1, b1)
            if hi > lo:
                total += hi - lo
    return total


def _segment_coverage_metrics(pp, k: int, radius: float, merge_steps, mean_speed: float):
    ivs = [intervals(p, k, radius) for p in pp]
    lane_px = [sum(b - a for a, b in segs) for segs in ivs]
    total_px = sum(lane_px)
    passes = max((len(segs) for segs in ivs), default=0)
    multi_pass_lanes = sum(1 for segs in ivs if len(segs) >= 2)
    # Effective engagement duration in seconds along covered paths (unique road segments weighted)
    engage_s = total_px / max(1.0, mean_speed)
    # Multi-entrance independent coverage before merge point
    indep_px = []
    for segs, mstep in zip(ivs, merge_steps):
        limit = mstep * TILE
        indep_px.append(sum(max(0.0, min(b, limit) - a) for a, b in segs))
    indep_lanes_covered = sum(1 for px in indep_px if px >= 56.0)
    # Inner bend bonus: how many distinct turns/corners of the road lie inside the circle
    corners = set()
    for p in pp:
        for i in range(1, len(p) - 1):
            if (p[i][0] - p[i - 1][0], p[i][1] - p[i - 1][1]) != (p[i + 1][0] - p[i][0], p[i + 1][1] - p[i][1]):
                corners.add(cell(p[i]))
    kx, ky = xy(k)
    corners_in = sum(1 for ck in corners if ((xy(ck)[0] - kx) ** 2 + (xy(ck)[1] - ky) ** 2) * TILE * TILE <= radius * radius)
    # Road adjacency count (inner bend cells typically have 2-4 orthogonal road neighbors)
    road_cells = {cell(pt) for p in pp for pt in p}
    ortho_roads = sum(
        1
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))
        if 0 <= kx + dx < 15 and 0 <= ky + dy < 8 and ((ky + dy) * 15 + (kx + dx)) in road_cells
    )
    return {
        "ivs": ivs,
        "lane_px": [round(x, 1) for x in lane_px],
        "total_px": round(total_px, 1),
        "engage_s": round(engage_s, 2),
        "passes": passes,
        "multi_pass_lanes": multi_pass_lanes,
        "indep_px": [round(x, 1) for x in indep_px],
        "indep_lanes": indep_lanes_covered,
        "corners_in": corners_in,
        "ortho_roads": ortho_roads,
    }


def evaluate_seal_candidates(candidate: dict, ref: dict, range_mode: str = "trial_60", exclude=None):
    """Score every eligible cell for seal placement under the given range mode.

    Returns a detailed dictionary with:
    - ranked: sorted eligible candidates with melee/ranged metrics and marginal gain vs free substitutes
    - recommended_seals: selected cells using the general algorithm
    - protected_free: cells reserved as free openings / golden free seats
    - rejected: cells excluded with explicit reason codes
    - current_seals_audit: evaluation of the candidate's existing seals
    """
    route = candidate["route"]
    scene = candidate["scene"]
    goal = candidate["goal"]
    brief = candidate["brief"]
    want = int(brief.get("seal_count", len(goal.get("seals", []))))
    pp = paths(route)
    merge_steps = common_merge(pp)
    actors = v4_actor_radii(ref, range_mode)

    visible, _ = site_info(route, scene)
    high = int(goal["high_cell"])
    loot = box_cells(goal)
    outpost_feet = set(goal.get("outpost", {}).get("guard_feet", []))
    extra_ex = set(exclude or ())
    eligible = sorted(visible - {high} - loot - outpost_feet - extra_ex)

    # Estimate representative enemy speed for engagement duration
    speeds = [float(e.get("speed", 38)) for e in ref.get("enemies", {}).values() if e.get("speed")]
    mean_speed = sum(speeds) / max(1, len(speeds))

    # Unlocked ranged reference (prefer mushroom/longneck) & melee reference (bigmouth)
    ranged_ids = [a for a in ("mushroom", "deepseek", "claude", "longneck") if actors[a]["unlocked"]]
    if not ranged_ids:
        ranged_ids = ["longneck"]
    ranged_r = sum(actors[a]["radius"] for a in ranged_ids) / len(ranged_ids)
    longneck_r = actors["longneck"]["radius"]
    melee_r = actors["bigmouth"]["radius"]

    all_free_space = sorted(visible - loot)
    metrics = {}
    for k in all_free_space:
        m_ranged = _segment_coverage_metrics(pp, k, ranged_r, merge_steps, mean_speed)
        m_long = _segment_coverage_metrics(pp, k, longneck_r, merge_steps, mean_speed)
        m_melee = _segment_coverage_metrics(pp, k, melee_r, merge_steps, mean_speed)

        # Normalize path coverage across lanes
        lane_lens = [max(1.0, (len(p) - 1) * TILE) for p in pp]
        ranged_frac = sum(px / L for px, L in zip(m_ranged["lane_px"], lane_lens)) / len(pp)
        melee_frac = sum(px / L for px, L in zip(m_melee["lane_px"], lane_lens)) / len(pp)
        inner_bend_bonus = (
            min(1.0, m_ranged["ortho_roads"] / 3.0) * 0.45
            + min(1.0, m_ranged["corners_in"] / 3.0) * 0.35
            + min(1.0, max(0, m_ranged["passes"] - 1)) * 0.20
        )
        indep_bonus = 1.0 if m_ranged["indep_lanes"] >= 2 else (0.35 if m_ranged["indep_lanes"] == 1 else 0.0)
        # Combined intrinsic value (0..100 scale)
        ranged_score = 100.0 * (
            0.42 * min(1.0, m_ranged["total_px"] / 380.0)
            + 0.22 * min(1.0, ranged_frac / 0.32)
            + 0.20 * inner_bend_bonus
            + 0.16 * indep_bonus
        )
        melee_score = 100.0 * (
            0.52 * min(1.0, m_melee["total_px"] / 240.0)
            + 0.26 * min(1.0, m_melee["ortho_roads"] / 3.0)
            + 0.22 * min(1.0, melee_frac / 0.20)
        )
        # Inner-bend pocket synergy: strong for BOTH ranged multi-pass & melee intercept
        intrinsic = 0.68 * ranged_score + 0.32 * melee_score
        if m_ranged["ortho_roads"] >= 3:
            intrinsic += 8.0
        elif m_ranged["ortho_roads"] == 2 and m_ranged["corners_in"] >= 1:
            intrinsic += 4.5
        if m_ranged["passes"] >= 2:
            intrinsic += 5.0
        metrics[k] = {
            "cell": k,
            "xy": list(xy(k)),
            "intrinsic": round(intrinsic, 2),
            "ranged_score": round(ranged_score, 2),
            "melee_score": round(melee_score, 2),
            "ranged": m_ranged,
            "longneck": m_long,
            "melee": m_melee,
        }

    # Step 1: Protect essential free opening anchors for each entrance/lane AND at least one top free golden cell
    protected = {}
    if high in metrics:
        protected[high] = "HIGHGROUND_FREE"

    # Protect at least one strong free opening per distinct entrance/mouth.
    # If highground already provides strong coverage (>= 180px) on a mouth, that mouth already has a free golden anchor.
    # Otherwise, protect the highest-value free cell on that mouth so the player always has a great free opening,
    # leaving inner U-pockets and secondary choke bends eligible to be paid seals.
    mouth_lanes = {}
    for m in route.get("mouths", []):
        mouth_lanes[int(m["cell"])] = list(m["lanes"])
    for mcell, lanes in sorted(mouth_lanes.items()):
        high_cov = sum(metrics[high]["ranged"]["lane_px"][li] for li in lanes) if high in metrics else 0.0
        if high_cov >= 180.0:
            continue
        cands = []
        for k in eligible:
            if k in protected:
                continue
            cov_lanes = sum(metrics[k]["ranged"]["lane_px"][li] for li in lanes)
            if cov_lanes >= 112.0:
                cands.append((metrics[k]["intrinsic"], cov_lanes, -k, k))
        if cands:
            cands.sort(reverse=True)
            protected[cands[0][3]] = f"ESSENTIAL_MOUTH_OPENING_{mcell}"

    # Ensure at least ONE top-tier non-highground free golden cell stays free
    top_eligible = sorted(eligible, key=lambda k: (-metrics[k]["intrinsic"], k))
    if top_eligible and not any(k in protected and k != high for k in top_eligible[:3]):
        golden_free = next((k for k in top_eligible if k not in protected), top_eligible[0])
        protected[golden_free] = "GUARANTEED_FREE_GOLDEN"

    # Step 2: Compute unlock marginal gain relative to best adjacent/same-side FREE substitute cell
    ranked = []
    rejected = []
    free_pool = set(eligible) - set()  # updated dynamically when picking seals

    def substitute_stats(k: int, current_seals: set):
        m = metrics[k]
        r_tot = max(1.0, m["ranged"]["total_px"])
        best_sub = None
        best_sub_score = -1.0
        best_sub_overlap = 0.0
        for other in all_free_space:
            if other == k or other in current_seals:
                continue
            dist2 = d2(k, other)
            if dist2 > 5:  # within ~2.2 tiles (adjacent / same-side pocket)
                continue
            om = metrics[other]
            ov_px = sum(
                _interval_overlap_px(a, b)
                for a, b in zip(m["ranged"]["ivs"], om["ranged"]["ivs"])
            )
            ov_ratio = ov_px / r_tot
            if ov_ratio >= 0.55 or dist2 <= 2:
                if om["intrinsic"] > best_sub_score:
                    best_sub_score = om["intrinsic"]
                    best_sub = other
                    best_sub_overlap = ov_ratio
        gain = m["intrinsic"] - max(0.0, best_sub_score)
        return best_sub, round(best_sub_score, 2), round(best_sub_overlap, 3), round(gain, 2)

    for k in eligible:
        m = metrics[k]
        sub_cell, sub_score, sub_ov, gain = substitute_stats(k, set())
        reasons = []
        if m["ranged"]["total_px"] < 140.0 and m["melee"]["total_px"] < 112.0:
            reasons.append("LOW_ROAD_CONTACT")
        if m["ranged"]["ortho_roads"] == 0 and m["ranged"]["passes"] < 2 and m["ranged"]["indep_lanes"] < 2:
            reasons.append("OUTER_PERIPHERY_GRAZE")
        if sub_cell is not None and sub_ov >= 0.85 and gain < 2.0:
            reasons.append(f"SUBSTITUTED_BY_FREE_NEIGHBOR({sub_cell})")
        if k in protected:
            reasons.append(f"PROTECTED_FREE({protected[k]})")

        # Worthiness score combines intrinsic bend/coverage value + positive marginal unlock gain over free substitute
        worthiness = round(m["intrinsic"] + max(-10.0, gain * 1.15) + (6.0 if m["ranged"]["ortho_roads"] >= 2 else 0.0), 2)
        entry = {
            "cell": k,
            "xy": m["xy"],
            "worthiness": worthiness,
            "intrinsic": m["intrinsic"],
            "ranged_score": m["ranged_score"],
            "melee_score": m["melee_score"],
            "ranged_px": m["ranged"]["total_px"],
            "engage_s": m["ranged"]["engage_s"],
            "melee_px": m["melee"]["total_px"],
            "passes": m["ranged"]["passes"],
            "ortho_roads": m["ranged"]["ortho_roads"],
            "corners_in": m["ranged"]["corners_in"],
            "indep_lanes": m["ranged"]["indep_lanes"],
            "best_free_substitute": sub_cell,
            "substitute_intrinsic": sub_score,
            "substitute_overlap": sub_ov,
            "unlock_gain": gain,
            "reject_reasons": reasons,
        }
        if reasons:
            rejected.append(entry)
        else:
            ranked.append(entry)

    ranked.sort(key=lambda x: (-x["worthiness"], -x["unlock_gain"], x["cell"]))

    # Step 3: Pick `want` well-spaced seals from ranked, keeping at least 1 strong free alternative in top 5
    selected = []
    for cand in ranked:
        if len(selected) >= want:
            break
        k = cand["cell"]
        if any(d2(k, s) < 4 for s in selected):
            cand["reject_reasons"].append("TOO_CLOSE_TO_SELECTED_SEAL")
            continue
        selected.append(k)

    # Fallback if strict filtering left fewer than `want` (relax neighbor substitution before touching protected)
    if len(selected) < want:
        fallback_pool = sorted(
            [e for e in rejected if not any(r.startswith("PROTECTED_FREE") or r == "LOW_ROAD_CONTACT" for r in e["reject_reasons"])],
            key=lambda x: (-x["worthiness"], x["cell"]),
        )
        for cand in fallback_pool:
            if len(selected) >= want:
                break
            k = cand["cell"]
            if k not in selected and all(d2(k, s) >= 4 for s in selected):
                selected.append(k)

    # Audit current seals in the candidate
    current_seals = list(goal.get("seals", []))
    by_cell = {e["cell"]: e for e in ranked + rejected}
    current_audit = []
    for sk in current_seals:
        info = by_cell.get(sk)
        if info is None:
            current_audit.append({"cell": sk, "xy": list(xy(sk)), "status": "NOT_IN_ELIGIBLE", "worthiness": 0.0})
        else:
            rank_idx = next((i + 1 for i, e in enumerate(ranked) if e["cell"] == sk), None)
            top_w = ranked[0]["worthiness"] if ranked else (metrics[sk]["intrinsic"] if sk in metrics else 0.0)
            weak = (
                info["ranged_px"] < 140.0
                or info["unlock_gain"] < -3.0
                or (top_w > 0 and info["worthiness"] < top_w * 0.72)
            )
            current_audit.append({
                **info,
                "rank_in_eligible": rank_idx,
                "top_worthiness": top_w,
                "flag": "WEAK_OR_LOW_VALUE" if weak else "ACCEPTABLE",
            })

    return {
        "id": candidate["id"],
        "qid": candidate["qid"],
        "range_mode": range_mode,
        "want": want,
        "current_seals": current_seals,
        "recommended_seals": selected,
        "protected_free": protected,
        "current_seals_audit": current_audit,
        "top_candidates": ranked[:10],
        "rejected_sample": sorted(rejected, key=lambda x: (-x["intrinsic"], x["cell"]))[:12],
        "all_evaluated": by_cell,
    }


def audit_all_90_seals(range_mode: str = "trial_60") -> dict:
    """Audit legacy seal quality across all 90 frozen maps without modifying frozen files."""
    idx = frozen_index(FROZEN)
    ref_cache = {}
    rows = []
    flagged = []
    for cid, fname in sorted(idx["files"].items()):
        c = json.loads((FROZEN / fname).read_bytes())
        rkey = c["brief"].get("reference", c["qid"])
        if rkey not in ref_cache:
            ref_cache[rkey] = json.loads((REFERENCE / f"{rkey}.json").read_bytes())
        res = evaluate_seal_candidates(c, ref_cache[rkey], range_mode=range_mode)
        weak_seals = [s for s in res["current_seals_audit"] if s.get("flag") == "WEAK_OR_LOW_VALUE"]
        summary = {
            "id": cid,
            "region": c["brief"]["region"],
            "kind": c["goal"]["kind"],
            "current_seals": res["current_seals"],
            "recommended_seals": res["recommended_seals"],
            "weak_count": len(weak_seals),
            "weak_seals": [
                {
                    "cell": s["cell"],
                    "xy": s["xy"],
                    "worthiness": s["worthiness"],
                    "top_worthiness": s.get("top_worthiness"),
                    "ranged_px": s.get("ranged_px"),
                    "unlock_gain": s.get("unlock_gain"),
                    "reasons": s.get("reject_reasons", []),
                }
                for s in weak_seals
            ],
        }
        rows.append(summary)
        if weak_seals:
            flagged.append(summary)
    return {
        "range_mode": range_mode,
        "total_maps": len(rows),
        "flagged_maps": len(flagged),
        "flagged": flagged,
        "rows": rows,
    }


if __name__ == "__main__":
    q09 = json.loads((FROZEN / "Q09-A.json").read_bytes())
    ref = json.loads((REFERENCE / "Q01.json").read_bytes())
    res = evaluate_seal_candidates(q09, ref, "trial_60")
    print("Q09-A general algorithm recommended seals:", res["recommended_seals"], [xy(k) for k in res["recommended_seals"]])
    print("Q09-A protected free:", {k: (xy(k), v) for k, v in res["protected_free"].items()})
    print("Q09-A top 8 candidates:")
    for e in res["top_candidates"][:8]:
        print(" ", e["cell"], e["xy"], f"worth={e['worthiness']} intr={e['intrinsic']} rpx={e['ranged_px']} mpx={e['melee_px']} ortho={e['ortho_roads']} pass={e['passes']} sub={e['best_free_substitute']} gain={e['unlock_gain']}")
    print("Q09-A specific cells 39, 78, 69, 86:")
    for k in (39, 78, 69, 86):
        e = res["all_evaluated"].get(k)
        print(" ", k, e["xy"], f"worth={e['worthiness']} intr={e['intrinsic']} rpx={e['ranged_px']} mpx={e['melee_px']} ortho={e['ortho_roads']} sub={e['best_free_substitute']} gain={e['unlock_gain']} rej={e['reject_reasons']}")
    audit = audit_all_90_seals("trial_60")
    print(f"\n90-map legacy seal audit (trial_60): {audit['flagged_maps']}/{audit['total_maps']} maps have >=1 weak/low-value legacy seal")
