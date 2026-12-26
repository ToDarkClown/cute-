"""Summarize current accepted M67 C-budget natural-run evolution receipts.

No Godot, no modification of native data. Pass the just-computed
m67_qa_summary.summary() to evolution_summary() to share its acceptance gate.
The controlled Q bench, pressure, intentional defeat, A/D and live trials
are never added. A conditional effect's quantity already includes its
master_extra_same_unit; the latter is only a labeled subset.
"""
from collections import Counter, defaultdict
from pathlib import Path
from functools import lru_cache
import argparse
import json

from m45_contract import ROOT

BASE = ROOT / "tmp/checks/m67-qa"
ROUTES = (
    "bigmouth_bump", "bigmouth_cover", "healer_relay", "healer_leaf",
    "longneck_pierce", "longneck_snipe", "fog_corridor", "fog_runner",
    "mushroom_burst", "mushroom_mat", "deepseek_rebound", "deepseek_pool",
    "claude_fold", "claude_trap", "bell_duet", "bell_watch",
)
ACTOR = {r: r.split("_", 1)[0] for r in ROUTES}
PROOFS = ("realized", "marker_applied", "state_grant", "scheduled",
          "preparation", "primary_not_extra")
GROUPS = ("ordinary", "specialized")


def _load(path):
    return json.loads(Path(path).read_bytes())


def _packet_rows(summary, *, root=ROOT):
    """Reopen only the accepted summary's raw run references (not historical scans)."""
    base = root / "tmp/checks/m67-qa"
    checks = base.parent.resolve()
    cache = lru_cache(maxsize=16)(_load)
    rows = {}
    diagnostics = Counter()

    def fetch(g, ref, group):
        if ref.get("outcome") not in ("victory", "defeat"):
            return
        errors = ref.get("errors" if group == "ordinary" else "gate_failures")
        if errors:
            diagnostics["excluded_gate_failure"] += 1
            return
        proof = ref.get("proof")
        strategy = ref.get("profile" if group == "ordinary" else "strategy")
        try:
            p = ((base / proof / "m67_qa_runner.json") if group == "ordinary"
                 else root / proof).resolve()
            if not p.is_relative_to(checks):
                raise ValueError("outside QA evidence root")
            d = cache(p)
            raw = (run for row in d["results"] if row.get("level") == g
                   and row.get("growth_profile") == "C"
                   for run in row.get("runs", [])) if group == "ordinary" else iter(d["runs"])
            category = ("normal-grain-model" if group == "ordinary"
                        else "specialized-legal-C-model")
            # Match exact accepted result. The ordinary runner includes the same
            # material summary identity, the specialist result has signed proof.
            candidates = [run for run in raw
                          if run.get("profile") == strategy
                          and run.get("growth_profile") == "C"
                          and run.get("category") == category
                          and run.get("outcome") == ref["outcome"]
                          and run.get("hp") == ref.get("hp")
                          and not run.get("gate_failures")]
            if not candidates:
                raise ValueError("accepted reference has no matching raw run")
            if len(candidates) > 1:
                # A single packet should normally have exactly one row per
                # strategy. Refuse to guess if truly ambiguous.
                if any(candidates[0] != x for x in candidates[1:]):
                    raise ValueError("ambiguous accepted strategy")
            run = candidates[0]
            k = (g, "C", strategy)
            prev = rows.get(k)
            if prev:
                diagnostics["deduplicated_same_map_profile_strategy"] += 1
                # Routine takes precedence if an identically named specialist
                # happens to exist. Otherwise newest accepted packet wins.
                if prev[0] == "ordinary" and group != "ordinary":
                    return
                if prev[0] == group and prev[1] >= p.as_posix():
                    return
            rows[k] = (group, p.as_posix(), run)
        except (OSError, TypeError, ValueError, KeyError):
            diagnostics["unreadable_accepted_reference"] += 1

    for g, level in summary.get("levels", {}).items():
        for ref in level.get("profiles", {}).get("C", {}).get("attempts", []):
            if ref.get("category") == "normal-grain-model":
                fetch(g, ref, "ordinary")
    for g, src in summary.get("specialist_separate", {}).items():
        for ref in src.get("current", []):
            fetch(g, ref, "specialized")
    return [(k[0], group, Path(p).relative_to(root).as_posix(), run)
            for k, (group, p, run) in sorted(rows.items())], diagnostics


def _route_stats():
    return {"selected": 0, "selected_runs": 0, "e1": 0, "e2": 0,
            "e1_runs": 0, "e2_runs": 0, "effect_runs": 0, "paid_effect_runs": 0,
            "paid": {p: 0 for p in PROOFS}, "base": {p: 0 for p in PROOFS},
            "paid_by_observed_tier": {str(t): {p: 0 for p in PROOFS} for t in (1, 2)},
            "effects": {}, "first": {}}


def aggregate(rows, diagnostics=None):
    """Pure receipt aggregation; ordinary and specialized C are never merged."""
    groups = {g: {"runs": 0, "maps": 0, "outcomes": Counter(), "with_evidence": 0,
                  "without_evidence": 0,
                  "routes": {r: _route_stats() for r in ROUTES}} for g in GROUPS}
    maps = defaultdict(set)
    notes = Counter(diagnostics or {})

    for level, group, proof, run in rows:
        bucket = groups[group]
        hints = {"map": level, "profile": "C", "strategy": run["profile"],
                 "outcome": run["outcome"], "proof": proof}
        bucket["runs"] += 1
        bucket["outcomes"][run["outcome"]] += 1
        maps[group].add(level)
        picked, upgrades = set(), {1: set(), 2: set()}
        actor_routes = {}
        seen_cards = set()
        waves = sorted(run.get("waves", []), key=lambda w: w["wave"])

        def selection(route, source, wave):
            if (source, route) in seen_cards:
                return
            seen_cards.add((source, route))
            picked.add(route)
            actor_routes[ACTOR[route]] = route
            row = bucket["routes"][route]
            row["selected"] += 1
            row["first"].setdefault("selected", {**hints, "wave": wave, "source": source})

        def upgrade(route, tier, cost, wave, info):
            if route not in ROUTES or tier not in (1, 2) or cost != 4:
                notes["unattributed_or_non_four_grain_purchase"] += 1
                return
            row = bucket["routes"][route]
            upgrades[tier].add(route)
            row[f"e{tier}"] += 1
            row["first"].setdefault(f"E{tier}", {**hints, "wave": wave,
                                                "cost": cost, **info})

        for wave in waves:
            # Specialist transactions occur during this prep; cards are only
            # picked AFTER that wave. Attribute by the actor's prior choice,
            # never infer qualification from a combat cue.
            if group == "specialized":
                for actor, uid, tier, cost in wave.get("evolutions", []):
                    upgrade(actor_routes.get(actor), tier, cost, wave["wave"], {"unit_id": uid})
            for source, choice, ok in wave.get("rewards", []):
                if ok is True and choice in ROUTES:
                    selection(choice, source, wave["wave"])

        if group == "ordinary":
            # Explicit ordinary transaction format: wave, actor, route, tier,
            # actual food deduction, remaining food. Unlike specialist this
            # format already includes the route.
            for wave, actor, route, tier, cost, remaining in run.get("evolutions", []):
                upgrade(route if ACTOR.get(route) == actor else None, tier, cost, wave,
                        {"remaining_food": remaining})
        for route in picked:
            bucket["routes"][route]["selected_runs"] += 1
        for tier, rset in upgrades.items():
            for route in rset:
                bucket["routes"][route][f"e{tier}_runs"] += 1

        # The actual signed choice receipts, not end-of-defeat restored state or
        # presentation labels, determine selection. Missing records remain gaps.
        for route in run.get("chosen_routes", {}).values():
            if route in ROUTES and route not in picked:
                notes["snapshot_without_matching_successful_card"] += 1

        ec = run.get("evolution_contributions") or {}
        if ec.get("schema") != "m67.evolution-evidence/1" or ec.get("violations"):
            bucket["without_evidence"] += 1
            continue
        bucket["with_evidence"] += 1
        witnessed, paid_witnessed = set(), set()
        for effect_key, rec in sorted(ec.get("effects", {}).items()):
            route = effect_key.split("/", 1)[0]
            if route not in ROUTES:
                notes["unknown_route_effect"] += 1
                continue
            required, observed = rec["required_tier"], rec["observed_tier"]
            proof_type = rec["proof"]
            paid = required > 0
            count, qty = rec["events"], rec["quantity"]
            extra = rec.get("master_extra_same_unit", 0)
            if (rec["is_paid_effect"] != paid or required > observed
                or observed not in (0, 1, 2) or proof_type not in PROOFS
                or count < 0 or qty < 0 or extra < 0 or extra > qty + 1e-6
                or (extra and observed != 2)):
                notes["invalid_effect_receipt"] += 1
                continue
            row = bucket["routes"][route]
            # Keep events separated from amounts, and amounts separated by unit
            # and actual tier. Do not combine unrelated units as a score.
            entry = row["effects"].setdefault(effect_key, {
                "effect": rec["effect"], "proof": proof_type,
                "required_tier": required, "observed_tier": observed,
                "unit": rec["unit"], "events": 0, "quantity": 0.0,
                "master_extra_same_unit_subset": 0.0,
                "runs": 0, "first": None,
            })
            entry["runs"] += 1
            entry["events"] += count
            entry["quantity"] += qty
            entry["master_extra_same_unit_subset"] += extra
            row["paid" if paid else "base"][proof_type] += count
            if paid:
                row["paid_by_observed_tier"][str(observed)][proof_type] += count
            if qty <= 0:
                notes["zero_quantity_effect_row"] += 1
                continue
            witnessed.add(route)
            if paid:
                paid_witnessed.add(route)
            example = next((x for x in ec.get("witnesses", {}).get(effect_key, [])
                            if x.get("evidence", {}).get("value", 0) > 0), None)
            evidence = {**hints, "effect_key": effect_key,
                        "events_in_run": count, "quantity_in_run": qty,
                        "witness": example}
            # Deterministic first map/strategy in the accepted set, not a claim
            # about wall-clock chronology between distinct test matches.
            if entry["first"] is None:
                entry["first"] = evidence
            row["first"].setdefault(("paid_" if paid else "base_") + proof_type, evidence)
        for route in witnessed:
            bucket["routes"][route]["effect_runs"] += 1
        for route in paid_witnessed:
            bucket["routes"][route]["paid_effect_runs"] += 1

    for group, bucket in groups.items():
        bucket["maps"] = len(maps[group])
        bucket["outcomes"] = dict(bucket["outcomes"])
        for route, r in bucket["routes"].items():
            r["status"] = (
                "paid_realized_observed" if "paid_realized" in r["first"] else
                "paid_marker_state_or_schedule_only" if r["paid_effect_runs"] else
                "paid_purchase_no_observed_paid_effect" if r["e1"] or r["e2"] else
                "base_effect_observed_no_paid_sample" if r["effect_runs"] else
                "chosen_no_effect_observed" if r["selected"] else
                "no_natural_sample")
    focus = {}
    for route in ("healer_leaf", "fog_runner", "mushroom_mat"):
        focus[route] = {}
        for group in GROUPS:
            r = groups[group]["routes"][route]
            focus[route][group] = {k: r[k] for k in (
                "status", "selected", "e1", "e2", "base", "paid", "first")}
    return {"schema": "m67.natural-evolution-aggregate/1",
            "scope": "Accepted terminal C-budget automated legal model strategies only, not player QA, causal DPS uplift, controlled Q fixtures, live checkpoint, artificial pressure, deliberate neglect or A/D growth.",
            "first_rule": "first deterministic map/strategy receipt, not globally chronological time",
            "quantity_rule": "master_extra_same_unit_subset is INCLUDED in quantity; never add it again. Effect quantities grouped by unit and observed stage. Preparation, state, marker and scheduled are not realized.",
            "counts": groups, "focus": focus, "diagnostics": dict(notes)}


def evolution_summary(accepted_summary):
    rows, diagnostics = _packet_rows(accepted_summary)
    return aggregate(rows, diagnostics)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--out", type=Path, help="optional full JSON output, without changing native receipts")
    args = parser.parse_args()
    from m67_qa_summary import summary
    result = evolution_summary(summary())
    if args.out:
        # Intended for independently named report outputs. Never replace an
        # existing artifact or signed proof.
        with args.out.open("x", encoding="utf8") as file:
            json.dump(result, file, ensure_ascii=False, indent=1)
    for group, bucket in result["counts"].items():
        print(group, bucket["maps"], "maps", bucket["runs"], "runs",
              bucket["with_evidence"], "with effect ledger")
        for route, row in bucket["routes"].items():
            print(route, "pick", row["selected"], "E1", row["e1"],
                  "E2", row["e2"], "paid", row["paid"], row["status"])
    print("diagnostics", result["diagnostics"])


if __name__ == "__main__":
    main()
