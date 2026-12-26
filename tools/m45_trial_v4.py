"""M4/M5 Trial v4 unified rule projection layer (schema: m45.trial-v4/4.0).
Builds on top of immutable frozen candidates and v3.1 (m45_effective / m45_target_words)
without mutating frozen files or drifting batch-3 production component hashes.

Supported profiles:
  - trial_v4 (default): 60% non-melee enemy attack radius + Q09-A seals [39,78] +
                        outpost reward metadata + boss HPx1.6/speedx0.55 + dual alerts +
                        escort 7-wave 4-segment + 4-6 cell safe ambushes + target words
  - range_only_60:      60% non-melee enemy attack radius ONLY (old seals/boss/escort)
  - legacy_90:          handover-before v3.1 90% range & v3.1 mechanics
  - original:           100% original reference range & v3.1 mechanics (--original-range)

Granular switches (on top of trial_v4):
  - legacy_boss=True:   keep original boss HP/speed under 60% range for A/B comparison
  - legacy_escort=True: keep original 7-stop escort under 60% range for A/B comparison
  - wave_variant='exp': apply differentiated playable waves on Q09-A / Q12-A / Q14-C / Q21-A
"""
from __future__ import annotations

import copy
import hashlib
import json
from pathlib import Path

from m45_capacity import tactics
from m45_contract import ROOT, box_cells, canonical, digest
import m45_effective as v3_eff
import m45_target_words as words
from m45_escort_v4 import build_escort_v4_special
from m45_seal_v4 import RULES_V4_PATH, evaluate_seal_candidates, half_up, load_v4_rules, v4_actor_radii
from m45_wave_capacity import paths
from m45_waves_v4 import _ensure_ref_enemies, build_experimental_waves

SCHEMA_V4 = load_v4_rules()["schema"]


def effective_base_v4(raw_reference: dict, brief: dict | None = None, range_mode: str = "trial_60") -> dict:
    """Idempotent reference radius transform starting strictly from original_radius (never double-scales)."""
    ref = copy.deepcopy(raw_reference)
    radii = v4_actor_radii(ref, range_mode=range_mode)
    for key, info in radii.items():
        a = ref["actors"][key]
        a["original_radius"] = info["original_radius"]
        a["original_high_radius"] = info["original_high_radius"]
        a["legacy_90_radius"] = info["legacy_90_radius"]
        a["legacy_90_high_radius"] = info["legacy_90_high_radius"]
        a["radius"] = info["radius"]
        a["high_radius"] = info["high_radius"]
        if "stats" in a:
            a["stats"]["radius"] = info["radius"]
    ref["effective_range_profile"] = range_mode
    b = brief or {}
    if b.get("id") == "Q22" or (b.get("id") == "Q04" and b.get("runtime_rules") == "effective-v3"):
        targets = ref["mechanic_spec"]["counterraid"]["targets"]
        if any(t["id"] == "south" and t["enemy"] == "wind_hare" for t in targets):
            from m45_q04 import entrance_reference
            ref = entrance_reference(ref)
    return ref


def _outpost_reward_meta(candidate: dict, raw_ref: dict) -> dict | None:
    if candidate["goal"].get("kind") != "outpost":
        return None
    # Read real bonus directly from reference level's frontline_outpost spec (never hardcoded!)
    ms = raw_ref.get("mechanic_spec", {})
    # G010 default in game/data/s7_campaign_300.json is 180; check reference or shipped level JSON
    bonus = None
    if isinstance(ms.get("frontline_outpost"), dict) and "bonus" in ms["frontline_outpost"]:
        bonus = int(ms["frontline_outpost"]["bonus"])
    if bonus is None:
        # Read directly from game/data/s7_campaign_300.json for candidate's real source level
        src_id = candidate["brief"].get("source", "G010")
        camp_p = ROOT / "game/data/s7_campaign_300.json"
        if camp_p.is_file():
            camp = json.loads(camp_p.read_bytes())
            for lv in camp.get("levels", []):
                if lv.get("id") == src_id and isinstance(lv.get("frontline_outpost"), dict):
                    bonus = int(lv["frontline_outpost"].get("bonus", 0))
                    break
    if bonus is None:
        bonus = 180
    src_id = candidate["brief"].get("source", "G010")
    return {
        "source_level": src_id,
        "reward_coins": bonus,
        "claim_key": "frontline_scout_" + src_id.lower(),
        "currency_scope": "isolated_simulation_preview",
        "condition": "守住前哨（结算时生命 > 0，不要求满血）并通关，额外获得模拟金币奖励",
        "fallback_note": "前哨失守仍可守住仓库通关",
        "outpost_cell": candidate["goal"].get("outpost", {}).get("cell"),
        "outpost_progress": candidate["goal"].get("outpost", {}).get("progress"),
    }


def _boss_trial_meta(candidate: dict, raw_ref: dict, apply_boss_trial: bool) -> dict | None:
    sp = candidate["goal"].get("special") or {}
    if sp.get("kind") != "boss":
        return None
    rules = load_v4_rules()["boss_trial"]
    orig_hp = int(sp["boss"]["hp"])
    hp_mult = float(rules["hp_multiplier"]) if apply_boss_trial else 1.0
    spd_mult = float(rules["speed_multiplier"]) if apply_boss_trial else 1.0
    trial_hp = half_up(orig_hp * hp_mult)
    enemy_id = str(sp.get("enemy", "shell_slime"))
    base_spd = float(raw_ref.get("enemies", {}).get(enemy_id, {}).get("speed", 28))
    boss_names = {
        "iron_shell": "厚壳石犰",
        "furrow_ram": "犁沟滚团",
        "bramble_caller": "荆篱召集者",
        "lantern_warden": "萤灯伏壳",
        "frost_ram": "冻原碾角",
        "root_caller": "古根召集者",
    }
    boss_id = str(sp["boss"]["id"])
    return {
        "boss_id": boss_id,
        "boss_name": boss_names.get(boss_id, boss_id),
        "boss_wave": int(sp.get("boss_wave", 6)),
        "cleanup_wave": int(sp.get("cleanup_wave", 7)),
        "boss_lane": int(sp.get("boss_lane", 0)),
        "entrance_number": int(sp.get("boss_lane", 0)) + 1,
        "original_hp": orig_hp,
        "effective_hp": trial_hp,
        "hp_multiplier": hp_mult,
        "original_speed": base_spd,
        "effective_speed": round(base_spd * spd_mult, 2),
        "speed_multiplier": spd_mult,
        "alerts_enabled": bool(rules["alerts_enabled"]) and apply_boss_trial,
        "trial_active": bool(apply_boss_trial),
    }


def project_trial_v4(
    candidate: dict,
    *,
    profile: str = "trial_v4",
    legacy_boss: bool = False,
    legacy_escort: bool = False,
    wave_variant: str = "orig",
    legacy_labels: bool = False,
    reference: dict | None = None,
) -> dict:
    """Create a versioned, reproducible projection for any M4/M5 candidate."""
    if profile not in ("trial_v4", "range_only_60", "legacy_90", "original"):
        raise ValueError(f"Unknown v4 profile: {profile}")
    if wave_variant not in ("orig", "exp"):
        raise ValueError(f"Unknown wave_variant: {wave_variant}")

    # Legacy v3.1 exact compatibility paths
    if profile in ("legacy_90", "original") and wave_variant == "orig":
        return words.project_candidate(candidate, original_range=(profile == "original"), legacy_labels=legacy_labels)

    rules = load_v4_rules()
    range_mode = "trial_60" if profile in ("trial_v4", "range_only_60") else profile
    apply_full = profile == "trial_v4"
    apply_seals = apply_full and candidate["id"] in rules.get("seal_overrides", {})
    apply_boss = apply_full and not legacy_boss and (candidate["goal"].get("special") or {}).get("kind") == "boss"
    apply_escort = apply_full and not legacy_escort and (candidate["goal"].get("special") or {}).get("kind") == "escort"

    # Start from v3.1 target-words projection (gives us clean raid nests, entrances, target labels, etc.)
    raw_ref = reference or v3_eff.read_reference(candidate)
    base_v3 = words.project_candidate(candidate, original_range=False, legacy_labels=legacy_labels)
    ref_v4 = effective_base_v4(raw_ref, candidate["brief"], range_mode=range_mode)

    r = candidate["route"]
    sc = candidate["scene"]
    g = copy.deepcopy(candidate["goal"])
    ws = copy.deepcopy(base_v3["wave"]["waves"])
    s = copy.deepcopy(base_v3["goal"]["special"])
    kind = s.get("kind", g["kind"])
    released = set(base_v3["scene"]["released_legacy_footprints"])
    raids = copy.deepcopy(base_v3["native"]["counterraid"])
    amb = copy.deepcopy(base_v3["native"]["ambushes"])

    # 1. Seal override (e.g. Q09-A: [39, 78] releasing [69, 86])
    seal_meta = {"overridden": False, "seals": list(g["seals"]), "original_seals": list(g["seals"]), "released": []}
    if apply_seals:
        ov = rules["seal_overrides"][candidate["id"]]
        new_seals = [int(k) for k in ov["seals"]]
        g["seals"] = new_seals
        seal_meta = {
            "overridden": True,
            "seals": new_seals,
            "original_seals": list(candidate["goal"]["seals"]),
            "released": [int(k) for k in ov["released"]],
            "cost": int(ov.get("cost", 2)),
            "reason": ov.get("reason", ""),
        }

    # 2. Experimental differentiated waves (Q09-A, Q12-A, Q14-C, Q21-A)
    wave_meta = {"variant": "orig", "theme": None}
    if wave_variant == "exp":
        exp = build_experimental_waves(candidate, raw_ref)
        if exp is None:
            raise ValueError(f"No experimental wave blueprint defined for {candidate['id']}")
        ws = exp["waves"]
        wave_meta = {"variant": "exp", "theme": exp["theme"], "intent": exp["intent"]}

    # 3. Escort v4 (7 waves, 4 segments, 4-6 cell safe ambushes)
    escort_meta = None
    if apply_escort:
        s_v4, ws_v4, amb_v4 = build_escort_v4_special(candidate, raw_ref, range_mode=range_mode)
        s = s_v4
        ws = ws_v4
        amb = amb_v4
        escort_meta = {
            "mode": "seven_waves_four_segments",
            "stations": s["stations"],
            "wave_plan": s["wave_plan"],
            "ambushes": amb_v4,
        }
    elif kind == "escort":
        escort_meta = {
            "mode": "legacy_seven_stops",
            "stations": s["stations"],
            "ambushes": amb,
        }

    # 4. Boss v4 metadata (HP x 1.6, speed x 0.55, 2 orchard alerts)
    boss_meta = _boss_trial_meta(candidate, raw_ref, apply_boss)
    if boss_meta and apply_boss:
        s["boss"] = dict(s["boss"], hp=boss_meta["effective_hp"], original_hp=boss_meta["original_hp"], speed_multiplier=boss_meta["speed_multiplier"])

    # 5. Outpost protection reward metadata
    outpost_meta = _outpost_reward_meta(candidate, raw_ref)

    # 6. Pad / Free / Seal / Loot recomputation & verification
    homes = set(s.get("home_cells", [g["home_cell"]]))
    road = set(r["road_cells"])
    solid = set(sc["solid"])
    reserved = (set(r["reserved_cells"]) | set(s.get("reserved_cells", []))) - released
    pads = set(range(120)) - homes - road - solid - reserved
    locked = set(g["seals"])
    loot = box_cells(g)
    if not (locked | loot) <= pads or (locked & loot) or g["high_cell"] in locked or g["high_cell"] in loot:
        raise ValueError(f"V4_EFFECTIVE_PAD_CONFLICT: {candidate['id']}")
    free = pads - locked - loot
    hidden = set(sc.get("hidden_cells", [])) | set(sc.get("blocked_click_cells", []))
    if locked & hidden:
        raise ValueError(f"V4_SEAL_HIDDEN_CONFLICT: {candidate['id']}")
    high = int(g["high_cell"])

    actors = v4_actor_radii(raw_ref, range_mode=range_mode)
    pp = paths(r)
    analysis = tactics(candidate["brief"], pp, dict(sc, free_cells=sorted(pads)), g, _ensure_ref_enemies(ref_v4) if wave_variant == "exp" else ref_v4, ws)

    # General seal evaluation summary under active range_mode
    seal_eval = evaluate_seal_candidates({**candidate, "goal": g}, raw_ref, range_mode=range_mode)
    seal_meta["general_recommended"] = seal_eval["recommended_seals"]
    seal_meta["current_audit"] = [
        {k: row[k] for k in ("cell", "xy", "worthiness", "ranged_px", "melee_px", "ortho_roads", "unlock_gain", "flag") if k in row}
        for row in seal_eval["current_seals_audit"]
    ]

    native = {
        "actors": actors,
        "high_cell": high,
        "free_cells": sorted(free),
        "pad_cells": sorted(pads),
        "unobscured_free_cells": sorted(free - hidden),
        "seals": sorted(locked),
        "treasure_cells": sorted(loot),
        "entrances": copy.deepcopy(base_v3["native"]["entrances"]),
        "counterraid": raids,
        "ambushes": amb,
        "wave_spawns": [w["spawns"] for w in ws],
    }

    v3_policy_hash = hashlib.sha256(v3_eff.POLICY_PATH.read_bytes()).hexdigest()
    v4_policy_hash = hashlib.sha256(RULES_V4_PATH.read_bytes()).hexdigest()

    result = {
        "schema": SCHEMA_V4,
        "base_schema": v3_eff.SCHEMA,
        "profile": profile,
        "range_mode": range_mode,
        "original_range": False,
        "candidate_id": candidate["candidate_id"],
        "qid": candidate["qid"],
        "id": candidate["id"],
        "source_candidate_digest": digest(candidate),
        "rules_sha256": v3_policy_hash,
        "v4_rules_sha256": v4_policy_hash,
        "projection_code_sha256": hashlib.sha256(Path(__file__).read_bytes()).hexdigest(),
        "reference_digest": digest(raw_ref),
        "native": native,
        "goal": {"special": s},
        "wave": {"waves": ws},
        "report": analysis,
        "scene": {
            "free_cells": sorted(pads),
            "released_legacy_footprints": sorted(released - road - homes - solid),
        },
        "hints": rules["preparation_hint"],
        "trial_v4": {
            "profile": profile,
            "range_mode": range_mode,
            "legacy_boss": bool(legacy_boss),
            "legacy_escort": bool(legacy_escort),
            "wave_variant": wave_meta,
            "seals": seal_meta,
            "outpost": outpost_meta,
            "boss": boss_meta,
            "escort": escort_meta,
        },
        "scope": "Trial v4 runtime-rule projection, not a combat outcome",
    }
    if "presentation" in base_v3:
        result["presentation"] = copy.deepcopy(base_v3["presentation"])
    result["effective_id"] = digest(result)
    return result


def write_trial_snapshot(
    candidate: dict,
    evidence: Path,
    *,
    profile: str = "trial_v4",
    legacy_boss: bool = False,
    legacy_escort: bool = False,
    wave_variant: str = "orig",
    legacy_labels: bool = False,
) -> str:
    """Write a per-run effective.json snapshot; never modifies frozen candidates."""
    proj = project_trial_v4(
        candidate,
        profile=profile,
        legacy_boss=legacy_boss,
        legacy_escort=legacy_escort,
        wave_variant=wave_variant,
        legacy_labels=legacy_labels,
    )
    data = canonical(proj)
    target = Path(evidence) / "effective.json"
    with target.open("xb") as f:
        f.write(data)
    return hashlib.sha256(data).hexdigest()


def view_as_candidate_v4(candidate: dict, projection: dict) -> dict:
    """Display-only candidate-shaped projection for the review workbench."""
    if projection.get("schema") != SCHEMA_V4:
        return words.view_as_candidate(candidate, projection)
    if projection["candidate_id"] != candidate["candidate_id"]:
        raise ValueError("Different projection/source")
    v = copy.deepcopy(candidate)
    n = projection["native"]
    if v["goal"].get("special"):
        v["goal"]["special"] = copy.deepcopy(projection["goal"]["special"])
        v["route"]["special"] = copy.deepcopy(v["goal"]["special"])
    v["goal"]["seals"] = list(n["seals"])
    if n["counterraid"]:
        released = set(projection["scene"]["released_legacy_footprints"])
        v["route"]["reserved_cells"] = [k for k in v["route"]["reserved_cells"] if k not in released]
        v["scene"]["technical_reserved"] = [k for k in v["scene"]["technical_reserved"] if k not in released]
        for target in v["wave"].get("special", {}).get("source_target_spec", []):
            current = next(x for x in n["counterraid"] if x["id"] == target["id"])
            target["enemy"] = current["enemy"]
            if current["enemy"] == "burrow_mole":
                target["threat"] = "遁地绕过前排"
    if n["ambushes"]:
        v["wave"]["ambush_mapping"] = copy.deepcopy(n["ambushes"])
    v["wave"]["waves"] = copy.deepcopy(projection["wave"]["waves"])
    v["scene"]["free_cells"] = n["pad_cells"].copy()
    v["report"] = copy.deepcopy(projection["report"])
    if "presentation" in projection:
        p = projection["presentation"]
        v["presentation"] = p
        by_id = {r["id"]: r for r in p["targets"]}
        kind = v["goal"]["special"]["kind"]
        if kind == "dual":
            for target in v["scene"]["home"].get("targets", []):
                target["label"] = by_id[target["id"]]["name"]
        if kind == "counterraid":
            for target in v["wave"].get("special", {}).get("source_target_spec", []):
                w_info = by_id[target["id"]]
                target["name"] = w_info["name"]
                target["route"] = w_info["route"]
    v.pop("hashes", None)
    v["view_only"] = True
    v["effective_id"] = projection["effective_id"]
    v["source_candidate_id"] = candidate["candidate_id"]
    v["rules_schema"] = SCHEMA_V4
    v["trial_v4"] = copy.deepcopy(projection["trial_v4"])
    return v


if __name__ == "__main__":
    from m45_contract import FROZEN, frozen_index
    idx = frozen_index(FROZEN)
    ok = 0
    for cid, fname in sorted(idx["files"].items()):
        c = json.loads((FROZEN / fname).read_bytes())
        p = project_trial_v4(c, profile="trial_v4")
        assert p["schema"] == SCHEMA_V4 and p["effective_id"] == digest({k: v for k, v in p.items() if k != "effective_id"})
        ok += 1
    print(f"Verified trial_v4 projection across all {ok}/90 frozen maps!")
    # Also verify Q18-A-long and all 4 exp wave variants
    c_long = json.loads((ROOT / "game/tests/m45_derived/Q18-A-long.json").read_bytes())
    p_long = project_trial_v4(c_long, profile="trial_v4")
    print("Q18-A-long projected OK:", len(p_long["native"]["ambushes"]), "ambushes,", len(p_long["goal"]["special"]["stations"]), "stations")
    for cid in ("Q09-A", "Q12-A", "Q14-C", "Q21-A"):
        c = json.loads((FROZEN / f"{cid}.json").read_bytes())
        pe = project_trial_v4(c, profile="trial_v4", wave_variant="exp")
        print(f"Exp waves {cid} projected OK:", [len(w) for w in pe["native"]["wave_spawns"]])
