"""Aggregate and print exact Trial v4 campaign metrics for verification and handover report."""
from __future__ import annotations

import json
from collections import Counter, defaultdict
from pathlib import Path

from m45_contract import FROZEN, ROOT, frozen_index
from m45_seal_v4 import audit_all_90_seals

CAMPAIGNS_INDEX = ROOT / "tmp/checks/m45-v4-campaigns/latest_campaigns.json"
OUT_JSON = ROOT / "tmp/checks/m45-v4-campaigns/v4_analysis_summary.json"


def load_all_results() -> dict[str, list[dict]]:
    idx = json.loads(CAMPAIGNS_INDEX.read_bytes())
    suites = {}
    for name, info in idx.get("runs", {}).items():
        p = Path(info["report_file"])
        if p.is_file():
            suites[name] = json.loads(p.read_bytes()).get("results", [])
    return suites


def main():
    suites = load_all_results()
    summary = {}

    # Combine all chunks flexibly
    mech = suites.get("mechanics_core", []) + suites.get("q13_outpost", []) + suites.get("boss_ab", []) + suites.get("escort", [])
    wr = suites.get("waves_roster", []) + suites.get("waves_ab", []) + suites.get("roster_cross", [])
    all90 = suites.get("all90_p1", []) + suites.get("all90_p2", []) + suites.get("all90_q01_q10", []) + suites.get("all90_q11_q20", []) + suites.get("all90_q21_q30", []) + suites.get("all90_q21_q25", []) + suites.get("all90_q26_q30", [])
    q13_rows = {r["tag"]: r.get("audit") for r in mech if r["mode"] == "q13_audit"}
    summary["q13_audit"] = q13_rows
    print("=== 1. Q13-A 90% vs 60% REAL COMBAT ===")
    for tag, aud in sorted(q13_rows.items()):
        print(f"  [{tag}]")
        for s in (aud or {}).get("single_point", []):
            print(f"    {s['actor']:8s} cell={s['cell']:2d} HG={str(s['highground']):5s} r={s['actual_radius']:5.1f} N_hit={s['hits_north']:2d}@{s['first_hit_north']:4d} S_hit={s['hits_south']:2d}@{s['first_hit_south']:4d} both={s['covers_both_entrances_in_combat']} hp={s['hp_after_w1']}")
        for sp in (aud or {}).get("split_defense", []):
            print(f"    SPLIT {sp['name']}: leaks={sp['w1_leaks']} hp={sp['hp_after_w1']} food={sp['food_after_w1']}")

    # 2. Outpost protect/giveup/dedup
    outpost_rows = {r["id"]: r.get("audit") for r in mech if r["mode"] == "outpost_audit"}
    summary["outpost_audit"] = outpost_rows
    print("\n=== 2. OUTPOST PROTECT / GIVEUP / DEDUP ===")
    for cid, aud in sorted(outpost_rows.items()):
        pr = aud.get("protect_run", {})
        dc = aud.get("duplicate_claim_check", {})
        gr = aud.get("giveup_run", {})
        print(f"  {cid}: protect={pr.get('phase')} hp={pr.get('hp')} settled={pr.get('settled')} award={pr.get('after_settle',{}).get('settled_award')} dedup_ok={dc.get('no_duplicate_claim')} | giveup={gr.get('phase')} hp={gr.get('hp')} alive={gr.get('status',{}).get('alive')} award={gr.get('status',{}).get('settled_award')}")

    # 3. Boss A/B
    boss_rows = [r for r in mech if r["tag"].startswith("boss_")]
    boss_tbl = []
    print("\n=== 3. BOSS A/B (Trial v4 HP944/spd0.55 vs Legacy HP590/spd1.0) ===")
    for r in boss_rows:
        for run in r.get("runs", []):
            bt = run.get("special_goal", {}).get("boss", {})
            rec = {
                "tag": r["tag"], "id": r["id"], "legacy_boss": r["legacy_boss"], "profile": run["profile"],
                "phase": run["phase"], "hp": run["hp"], **bt,
            }
            boss_tbl.append(rec)
    summary["boss_ab"] = boss_tbl
    for cid in ("Q08-A", "Q08-B", "Q08-C", "Q30-A", "Q30-B", "Q30-C"):
        for leg in (False, True):
            sub = [x for x in boss_tbl if x["id"] == cid and x["legacy_boss"] == leg]
            if not sub:
                continue
            wins = sum(1 for x in sub if x["phase"] == "victory")
            avg_prog = round(sum(x.get("max_progress_pct", 0) for x in sub) / len(sub), 1)
            avg_idle = round(sum(x.get("idle_tail_ticks", 0) for x in sub) / len(sub), 1)
            p2s = [x.get("phase2_tick", -1) for x in sub if x.get("phase2_tick", -1) >= 0]
            kills = [x.get("kill_tick", -1) for x in sub if x.get("kill_tick", -1) >= 0]
            print(f"  {cid} {'LEG' if leg else 'V4 ':3s}: {wins}/{len(sub)} wins | max_prog={avg_prog:5.1f}% | p2={p2s} | kill={kills} | idle_tail={avg_idle}t")

    # 4. Escort 4-segment & Q18-A-LONG
    esc_rows = [r for r in mech if r["tag"].startswith("escort_")]
    esc_summary = []
    print("\n=== 4. ESCORT 4-SEGMENT & Q18-A-LONG ===")
    for r in esc_rows:
        runs = r.get("runs", [])
        wins = sum(1 for x in runs if x["phase"] == "victory")
        min_world = 9999.0
        min_road = 9999.0
        min_hit = 9999.0
        amb_count = 0
        for run in runs:
            for ew in run.get("special_goal", {}).get("escort", {}).get("waves", []):
                for a in ew.get("ambushes", []):
                    amb_count += 1
                    if a.get("world_dist_px", -1) >= 0:
                        min_world = min(min_world, a["world_dist_px"])
                    if a.get("road_gap_px", -1) >= 0:
                        min_road = min(min_road, a["road_gap_px"])
                    if a.get("time_to_hit_s") is not None:
                        min_hit = min(min_hit, a["time_to_hit_s"])
        rec = {
            "tag": r["tag"], "id": r["id"], "legacy_escort": r["legacy_escort"],
            "wins": wins, "total": len(runs),
            "cart_hps": [x.get("special_goal", {}).get("escort", {}).get("cart", {}).get("hp") for x in runs],
            "min_road_gap_px": None if min_road == 9999.0 else round(min_road, 1),
            "min_world_dist_px": None if min_world == 9999.0 else round(min_world, 1),
            "min_time_to_hit_s": None if min_hit == 9999.0 else round(min_hit, 2),
            "retry_check": r.get("retry_check"),
        }
        esc_summary.append(rec)
        print(f"  {r['tag']:22s}: {wins}/{len(runs)} wins | cart_hps={rec['cart_hps']} | min_road={rec['min_road_gap_px']}px | min_world={rec['min_world_dist_px']}px | min_hit={rec['min_time_to_hit_s']}s | retry={rec['retry_check']}")
    summary["escort"] = esc_summary

    # 5. Differentiated Waves A/B (orig vs exp) & 8-Guardian / 16-Branch Matrix
    print("\n=== 5. DIFFERENTIATED WAVES A/B (orig vs exp) ===")
    wave_ab = {}
    for cid in ("Q09-A", "Q12-A", "Q14-C", "Q21-A"):
        wave_ab[cid] = {}
        for var in ("orig", "exp"):
            row = next((x for x in wr if x["tag"] == f"wave_{var}_{cid}"), None)
            if not row:
                continue
            runs = row["runs"]
            wins = sum(1 for x in runs if x["phase"] == "victory")
            avg_hp = round(sum(x["hp"] for x in runs) / max(1, len(runs)), 2)
            ranged_hits = sum(x.get("enemy_threats", {}).get("shell_thrower", {}).get("ranged_hits", 0) for x in runs)
            ember_hits = sum(x.get("enemy_threats", {}).get("chestnut_slinger", {}).get("ember_hits", 0) for x in runs)
            burrows = sum(x.get("enemy_threats", {}).get("burrow_mole", {}).get("burrows", 0) for x in runs)
            leaks_sum = sum(x.get("leaks_total", 0) for x in runs)
            wave_ab[cid][var] = {
                "wins": wins, "total": len(runs), "avg_hp": avg_hp,
                "shell_thrower_hits": ranged_hits, "chestnut_ember_hits": ember_hits,
                "burrow_mole_burrows": burrows, "leaks_total": leaks_sum,
            }
            print(f"  {cid} {var:4s}: {wins}/{len(runs)} wins | avg_hp={avg_hp} | throw_hits={ranged_hits} | ember_hits={ember_hits} | burrows={burrows} | leaks={leaks_sum}")
    summary["wave_ab"] = wave_ab

    # 6. 8-Guardian & 16-Evolution-Branch Aggregate Matrix
    guard_agg = defaultdict(lambda: {"runs_used": 0, "wins": 0, "placements": 0, "damage": 0, "hits": 0, "blocks": 0, "heals": 0, "shields": 0, "slows": 0, "pushes": 0, "e1": 0, "e2": 0})
    route_agg = Counter()
    all_roster_runs = [run for r in wr if r["mode"] == "roster_full" for run in r.get("runs", [])]
    all_roster_runs += [run for r in mech if r["mode"] in ("roster_full", "escort_retry") for run in r.get("runs", [])]
    for run in all_roster_runs:
        won = run.get("phase") == "victory"
        used_actors = set()
        for pl in run.get("placements", []):
            a = pl[1]
            used_actors.add(a)
            guard_agg[a]["placements"] += 1
        for a in used_actors:
            guard_agg[a]["runs_used"] += 1
            if won:
                guard_agg[a]["wins"] += 1
        for a, gm in (run.get("guardian_metrics") or {}).items():
            for k in ("damage", "hits", "blocks", "heals", "shields", "slows", "pushes"):
                guard_agg[a][k] += int(gm.get(k, 0))
        for ev in run.get("evolutions", []):
            a, route, tier = ev[1], ev[2], int(ev[3])
            route_agg[route] += 1
            if tier == 1:
                guard_agg[a]["e1"] += 1
            elif tier == 2:
                guard_agg[a]["e2"] += 1
    summary["guardian_matrix"] = dict(guard_agg)
    summary["evolution_routes_tested"] = dict(route_agg)
    print("\n=== 6. 8-GUARDIAN & 16-EVOLUTION MATRIX ===")
    for a in ("bigmouth", "healer", "fog", "bell", "deepseek", "claude", "longneck", "mushroom"):
        g = guard_agg[a]
        print(f"  {a:9s}: runs={g['runs_used']:3d} wins={g['wins']:3d} placed={g['placements']:4d} dmg={g['damage']:7d} blk={g['blocks']:4d} heal={g['heals']:5d} shd={g['shields']:4d} e1={g['e1']:3d} e2={g['e2']:3d}")
    print(f"  Distinct evolution routes exercised ({len(route_agg)}/16):", sorted(route_agg.items()))

    # 7. Range-tier A/B comparison (legacy_90 vs range_only_60 vs trial_v4)
    print("\n=== 7. RANGE TIER A/B COMPARISON ===")
    by_id_90 = {r["id"]: r for r in all90}
    range_ab = {}
    for cid in ("Q09-A", "Q13-A", "Q25-C", "Q30-A", "Q18-A"):
        range_ab[cid] = {}
        for key, row in [
            ("legacy_90", next((x for x in wr if x["tag"] == f"cmp_leg90_{cid}"), None)),
            ("range_only_60", next((x for x in wr if x["tag"] == f"cmp_r60only_{cid}"), None)),
            ("trial_v4", by_id_90.get(cid)),
        ]:
            if not row:
                continue
            act = [x for x in row["runs"] if not x.get("intentional_fail")]
            wins = sum(1 for x in act if x["phase"] == "victory")
            range_ab[cid][key] = {"wins": wins, "total": len(act), "hps": [x["hp"] for x in act]}
        print(f"  {cid}:", range_ab[cid])
    summary["range_ab"] = range_ab

    # 8. All 90 Frozen Maps Trial v4 Normal-Food Pass/Fail Summary
    print("\n=== 8. ALL 90 FROZEN MAPS (TRIAL v4 60% RANGE, NORMAL FOOD) ===")
    total_maps = len(all90)
    solvable_maps = 0
    zero_win_maps = []
    active_runs_tot = 0
    active_wins_tot = 0
    unatt_tot = 0
    unatt_loss = 0
    unseal_runs = 0
    e1_tot = 0
    e2_tot = 0
    for r in all90:
        act = [x for x in r["runs"] if not x.get("intentional_fail")]
        unatt = [x for x in r["runs"] if x.get("intentional_fail")]
        wins = sum(1 for x in act if x["phase"] == "victory")
        active_runs_tot += len(act)
        active_wins_tot += wins
        unatt_tot += len(unatt)
        unatt_loss += sum(1 for x in unatt if x["phase"] == "defeat")
        for x in act:
            if x.get("unseals"):
                unseal_runs += 1
            e1_tot += x.get("e1_count", 0)
            e2_tot += x.get("e2_count", 0)
        if wins > 0:
            solvable_maps += 1
        else:
            zero_win_maps.append({"id": r["id"], "qid": r["qid"], "profiles_tried": [(x["profile"], x["phase"], x["hp"], x["waves_cleared"]) for x in act]})
    summary["all90"] = {
        "total_maps": total_maps,
        "solvable_maps": solvable_maps,
        "zero_win_maps": zero_win_maps,
        "active_runs": active_runs_tot,
        "active_wins": active_wins_tot,
        "active_losses": active_runs_tot - active_wins_tot,
        "intentional_fail_runs": unatt_tot,
        "intentional_fail_losses": unatt_loss,
        "runs_with_unseals": unseal_runs,
        "total_e1": e1_tot,
        "total_e2": e2_tot,
    }
    print(f"  Maps verified: {total_maps}/90 | Solvable (≥1 active win): {solvable_maps}/{total_maps} | Zero-win maps: {len(zero_win_maps)}")
    print(f"  Active runs: {active_wins_tot}/{active_runs_tot} wins ({round(active_wins_tot/max(1,active_runs_tot)*100,1)}%) | Intentional unattended fails: {unatt_loss}/{unatt_tot} losses")
    print(f"  Active runs with unseals: {unseal_runs} | Total E1={e1_tot}, E2={e2_tot}")
    if zero_win_maps:
        print("  ZERO-WIN MAPS UNDER 60% RANGE:")
        for z in zero_win_maps:
            print("   ", z)

    # 9. 90-map legacy seal audit
    seal_audit = audit_all_90_seals()
    summary["seal_audit_90"] = {
        "total_maps": seal_audit["total_maps"],
        "maps_with_weak_seal": seal_audit["flagged_maps"],
        "weak_map_ids": [x["id"] for x in seal_audit["flagged"]],
    }
    print(f"\n=== 9. 90-MAP LEGACY SEAL AUDIT ===")
    print(f"  Maps with ≥1 weak seal under 60% range: {summary['seal_audit_90']['maps_with_weak_seal']}/90")

    OUT_JSON.write_text(json.dumps(summary, ensure_ascii=False, indent=2), encoding="utf-8")
    print("\nWrote full analysis ->", OUT_JSON)


if __name__ == "__main__":
    main()
