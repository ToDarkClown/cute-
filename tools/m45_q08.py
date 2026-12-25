"""Q08: G200/P12 native lantern warden encounter and lane-aware review overlay.
No custom enemy, stage mutation, invented damage, or alternate battle simulator.
"""
from __future__ import annotations

import copy
import json
from collections import Counter
from pathlib import Path

from m45_contract import REFERENCE, cell
from m45_wave_capacity import compile_waves as native_compile, common_merge, paths


def reject(code, message):
    raise ValueError(f"Q08_{code}: {message}")


def reference_boss(base):
    spec = base.get("mechanic_spec", {})
    rules = spec.get("mechanics", {})
    cfg = rules.get("boss", {})
    if base.get("source") != "G200" or base.get("sample") != "P12" or spec.get("goal") != "survive":
        reject("REFERENCE", "P12/G200, real survive source required")
    if "low_fog" not in rules.get("rules", []) or cfg.get("id") != "lantern_warden" or cfg.get("hp") != 590 or cfg.get("tactics_revision") != 1:
        reject("REFERENCE", "original boss/fog definition missing")
    waves = base["waves"]
    found = [(i + 1, s) for i, w in enumerate(waves) for s in w["spawns"] if s.get("boss")]
    if len(waves) != 7 or len(found) != 1 or found[0][0] != 6 or found[0][1]["enemy"] != "shell_slime":
        reject("REFERENCE", "expected exactly one lantern warden in wave 6 and ordinary wave 7")
    if any(len(w["spawns"]) < 15 for w in waves):
        reject("REFERENCE", "reference has not been produced using native 15-floor")
    return copy.deepcopy(cfg), found[0][1]


def special_for(route, base):
    cfg, boss = reference_boss(base)
    count = len(route["expanded"])
    lane = int(boss["lane"]) % count
    boss_cell = cell(route["expanded"][lane][0])
    lens = route["lengths"]
    merges = common_merge(paths(route))
    common = min(L - i for L, i in zip(lens, merges))
    share = sum((L - i) / L for L, i in zip(lens, merges)) / len(lens)
    # Classify by actual topology, not backdrop or arbitrary candidate letter.
    # Two-/three-mouth geometries are still selected by the shared tactical scorer.
    if share >= .60:
        tactic = "集中火力"
    elif count == 3 and share < .32:
        tactic = "多路夹击"
    else:
        tactic = "支路补防"
    marks = [
        {"id": "boss-arrival", "type": "boss_entry", "cell": boss_cell, "lane": lane,
         "wave": 6, "state": "scheduled", "label": "第6波 萤灯伏壳"},
        {"id": "boss-cleanup", "type": "boss_cleanup", "cell": route["terminal_cell"],
         "wave": 7, "state": "required", "label": "第7波 清扫余敌"},
    ]
    marked_paths = [
        {"id": f"boss-lane-{j}", "type": "boss_path" if j == lane else "support_path", "lane": j,
         "cells": [cell(p) for p in path], "label": "首领来路" if j == lane else "伴随怪潮"}
        for j, path in enumerate(route["expanded"])
    ]
    events = [
        {"id": "boss-arrives-w6", "type": "boss_entry", "wave": 6, "lane": lane, "tick": int(boss["at_tick"]),
         "marker_id": "boss-arrival", "state": "scheduled", "label": "原版首领预警后入场"},
        {"id": "clean-up-w7", "type": "cleanup_wave", "wave": 7, "tick": int(base["waves"][6]["start_tick"]),
         "marker_id": "boss-cleanup", "state": "required", "label": "击败首领后仍需完成第7波"},
    ]
    return {"kind": "boss", "boss": cfg, "enemy": boss["enemy"], "boss_lane": lane,
            "boss_wave": 6, "cleanup_wave": 7, "rules": ["low_fog"], "reserved_cells": [],
            "markers": marks, "paths": marked_paths, "events": events,
            "tactic": tactic, "shared_tail_steps": common, "shared_tail_fraction": round(share, 4),
            "lane_lengths": lens.copy()}


def generate(brief, seed, budget=24):
    from m45_routes import generate as generic
    base = json.loads((REFERENCE / "Q08.json").read_text(encoding="utf-8-sig"))
    reference_boss(base)
    # The reviewed A4.1 layout generator already enforces genuinely joining lanes,
    # separated physical mouths, terminal direction, land budget and mouth runway.
    # Reuse its topology; never copy P12 positions or pretend a reskin is a new road.
    generic_brief = dict(brief, goal_kind="multilane")
    result = generic(generic_brief, seed, budget)
    for route in result["routes"]:
        route["special"] = special_for(route, base)
    return result


def compile_waves(brief, route, base):
    reference_boss(base)
    return native_compile(brief, route, base)


def _inventory(rows):
    return Counter(json.dumps({k: v for k, v in r.items() if k not in ("lane", "at_tick")},
                              sort_keys=True, ensure_ascii=False, separators=(",", ":")) for r in rows)


def validate(brief, route, scene, goal, wave, base):
    """Hard gate applied during generation and local edits, not a simulation of wins."""
    cfg, boss = reference_boss(base)
    special = route.get("special", {})
    if special != special_for(route, base) or goal.get("special") != special or special["boss"] != cfg:
        reject("SPECIAL", "plot, actual mapped lane and authored/locked time must agree")
    ports = [m["cell"] for m in route["mouths"]]
    if not 2 <= len(ports) <= 3 or len(set(ports)) != len(ports):
        reject("MOUTHS", "expect two or three truly distinct physical entries")
    if not any(len(f) == 4 for f in goal.get("box_footprints", {}).values()):
        reject("LARGE_TREASURE", "one real free 2x2 recoverable cache required for this sample")
    if scene.get("region") != brief["region"] or scene.get("home", {}).get("skin_fits") is None:
        reject("SCENE", "real B2 regional scene and four-direction homes required")
    if len(wave["waves"]) != len(base["waves"]):
        reject("WAVES", "seven-wave encounter required")
    for i, (src, row) in enumerate(zip(base["waves"], wave["waves"])):
        spawns = row["spawns"]
        if len(spawns) < 15 or _inventory(spawns) != _inventory(src["spawns"]):
            reject("INVENTORY", f"W{i + 1} source payload changed")
        if row["wave"] != i + 1 or min(s["at_tick"] for s in spawns) != src["start_tick"] or max(s["at_tick"] for s in spawns) != src["effective_tail_tick"]:
            reject("WINDOW", f"W{i + 1} authored window changed")
        cap = row.get("capacity", {})
        if not cap.get("accepted") or cap.get("same_tick_pairs") or cap.get("severe_pairs"):
            reject("CAPACITY", f"W{i + 1} nominal entrance cadence failed")
        lock_idx = {f["source_index"]: f for f in cap["fixed_warning_ticks"]}
        for sidx, original in enumerate(src["spawns"]):
            if original.get("boss") or original["enemy"] in ("shell_thrower", "chestnut_slinger"):
                if sidx not in lock_idx or lock_idx[sidx]["tick"] != original["at_tick"]:
                    reject("TIMING", f"W{i + 1} original dedicated warning tick changed")
                if row.get("source_order") is None or sidx not in row["source_order"]:
                    reject("TIMING", "no source-order receipt")
                actual = spawns[row["source_order"].index(sidx)]
                if actual["at_tick"] != original["at_tick"]:
                    reject("TIMING", "receipt differs from real scheduled row")
        actual_boss = [s for s in spawns if s.get("boss")]
        if i == 5:
            expected = dict(boss, lane=special["boss_lane"])
            if actual_boss != [expected]:
                reject("BOSS", "changed W6 boss identity, payload, lane or time")
        elif actual_boss:
            reject("BOSS", "boss appeared outside W6")
    if special["markers"][0]["cell"] != ports[special["boss_lane"]]:
        reject("MARKER", "marker not placed on actual boss mouth")

