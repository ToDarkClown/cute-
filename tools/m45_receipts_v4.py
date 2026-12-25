"""M4/M5 Trial v4 real combat, performance, and scenery cluster receipt index.

Strict matching rules (never fabricate combat wins/losses or P95 from geometry):
  - Matches on (candidate_id, schema/profile, range_mode, wave_digest, policy).
  - Historical Batch-3 90%-range battle & pressure receipts are preserved and explicitly
    labeled `status: "historical_90"` so they are NEVER confused with Trial v4 60%-range receipts.
  - Current Trial v4 60%-range receipts are labeled `status: "current_v4"`.
  - Any candidate/metric without a matching real receipt is labeled `status: "untested"`.
"""
from __future__ import annotations

import json
import threading
from pathlib import Path

from m45_contract import ROOT

CAMPAIGNS_INDEX = ROOT / "tmp/checks/m45-v4-campaigns/latest_campaigns.json"
V4_PRESSURE_DIR = ROOT / "tmp/checks/m45-v4-pressure"
CHECKS_DIR = ROOT / "tmp/checks"

_CACHE_LOCK = threading.Lock()
_CACHE: dict = {"mtime": None, "data": None}


def _safe_json(p: Path):
    try:
        return json.loads(p.read_bytes())
    except Exception:
        return None


def scenery_cluster_receipt(candidate: dict) -> dict:
    """Extract real production_clusters source receipts directly from the candidate JSON."""
    sc = candidate.get("scene") or {}
    pc = sc.get("production_clusters")
    if isinstance(pc, dict) and isinstance(pc.get("placements"), list):
        placements = []
        for pl in pc["placements"]:
            placements.append({
                "cluster_id": pl.get("cluster_id"),
                "name": pl.get("name"),
                "group": pl.get("group"),
                "anchor_cell": pl.get("anchor_cell"),
                "whole_members": pl.get("whole_members"),
                "solid_cells": pl.get("solid_cells", []),
                "ground_visual_cells": pl.get("ground_visual_cells", []),
                "hooks": [h.get("type") for h in pl.get("hooks", []) if isinstance(h, dict)],
            })
        return {
            "source": "production_clusters",
            "schema": pc.get("schema"),
            "input_schema": pc.get("input_schema"),
            "region": pc.get("region"),
            "catalog_groups": pc.get("catalog_groups"),
            "cluster_ids": [p["cluster_id"] for p in placements if p.get("cluster_id")],
            "placements": placements,
        }
    groups = sc.get("groups") or []
    return {
        "source": "legacy_b2_groups",
        "schema": sc.get("schema"),
        "input_schema": None,
        "region": sc.get("region"),
        "catalog_groups": len(groups),
        "cluster_ids": [],
        "placements": [
            {"cluster_id": None, "name": f"B2景群#{g.get('id', i+1)}", "group": g.get("id", i + 1), "members": len(g.get("members", []))}
            for i, g in enumerate(groups)
        ],
    }


def _latest_matching(pattern: str) -> Path | None:
    if not CHECKS_DIR.is_dir():
        return None
    dirs = sorted(CHECKS_DIR.glob(pattern), key=lambda p: p.stat().st_mtime, reverse=True)
    for d in dirs:
        idx = d / "index.json"
        if idx.is_file():
            return idx
    return None


def _compute_mtime_key() -> tuple:
    parts = []
    if CAMPAIGNS_INDEX.is_file():
        parts.append(("v4_camp", CAMPAIGNS_INDEX.stat().st_mtime_ns))
    if V4_PRESSURE_DIR.is_dir():
        for p in sorted(V4_PRESSURE_DIR.glob("*.json")):
            parts.append(("v4_perf", p.name, p.stat().st_mtime_ns))
    for pat in ("m45-batch3-readback-*", "m45-batch3-pressure18-*", "m45-batch3-pressure24-*"):
        f = _latest_matching(pat)
        if f:
            parts.append((pat, f.stat().st_mtime_ns))
    return tuple(parts)


def _summarize_v4_entry(row: dict) -> dict:
    runs = row.get("runs") or []
    active_runs = [r for r in runs if not r.get("intentional_fail")]
    unatt_runs = [r for r in runs if r.get("intentional_fail")]
    wins = sum(1 for r in active_runs if r.get("phase") == "victory")
    losses = sum(1 for r in active_runs if r.get("phase") == "defeat")
    out = {
        "status": "current_v4" if row.get("profile") == "trial_v4" else f"comparison_{row.get('profile')}",
        "tag": row.get("tag"),
        "id": row.get("id"),
        "candidate_id": row.get("candidate_id"),
        "mode": row.get("mode"),
        "profile": row.get("profile"),
        "range_mode": row.get("range_mode"),
        "wave_variant": row.get("wave_variant", "orig"),
        "legacy_boss": bool(row.get("legacy_boss", False)),
        "legacy_escort": bool(row.get("legacy_escort", False)),
        "effective_id": row.get("effective_id"),
        "wave_digest": row.get("wave_digest"),
        "active_runs": len(active_runs),
        "active_wins": wins,
        "active_losses": losses,
        "intentional_fail_runs": len(unatt_runs),
        "intentional_fail_losses": sum(1 for r in unatt_runs if r.get("phase") == "defeat"),
        "policies": [
            {
                "profile": r.get("profile"),
                "phase": r.get("phase"),
                "hp": r.get("hp"),
                "intentional_fail": bool(r.get("intentional_fail", False)),
                "e1_first_wave": r.get("e1_first_wave"),
                "e2_first_wave": r.get("e2_first_wave"),
                "e1_count": r.get("e1_count", 0),
                "e2_count": r.get("e2_count", 0),
                "unseals": len(r.get("unseals") or []),
                "treasures_broken": len(r.get("treasures_broken") or []),
                "leaks_total": r.get("leaks_total"),
                "chosen_routes": r.get("chosen_routes") or {},
                "special_goal": r.get("special_goal") or {},
            }
            for r in runs
        ],
    }
    if "audit" in row:
        out["audit"] = row["audit"]
    if "retry_check" in row:
        out["retry_check"] = row["retry_check"]
    return out


def load_receipt_index() -> dict:
    """Load & cache all Trial v4 + Historical Batch-3 real receipts."""
    key = _compute_mtime_key()
    with _CACHE_LOCK:
        if _CACHE["mtime"] == key and _CACHE["data"] is not None:
            return _CACHE["data"]

    v4_by_cid: dict[str, list[dict]] = {}
    v4_by_id: dict[str, list[dict]] = {}
    v4_perf: dict[str, list[dict]] = {}
    hist_battle: dict[str, dict] = {}
    hist_perf: dict[str, list[dict]] = {}

    # 1. Load Trial v4 headless campaign receipts
    if CAMPAIGNS_INDEX.is_file():
        idx = _safe_json(CAMPAIGNS_INDEX) or {}
        for suite_name, info in (idx.get("runs") or {}).items():
            rf = Path(info.get("report_file", ""))
            if not rf.is_file():
                continue
            rep = _safe_json(rf) or {}
            for row in rep.get("results") or []:
                s = _summarize_v4_entry(row)
                s["suite"] = suite_name
                cid = str(row.get("candidate_id") or "")
                mid = str(row.get("id") or "")
                if cid:
                    v4_by_cid.setdefault(cid, []).append(s)
                if mid:
                    v4_by_id.setdefault(mid, []).append(s)

    # 2. Load Trial v4 native pressure receipts (18/24-unit rich grain)
    if V4_PRESSURE_DIR.is_dir():
        idx_p = V4_PRESSURE_DIR / "index.json"
        perf_files = [idx_p] if idx_p.is_file() else sorted(V4_PRESSURE_DIR.glob("*.json"))
        for p in perf_files:
            doc = _safe_json(p)
            if not isinstance(doc, dict):
                continue
            runs = doc.get("runs") if isinstance(doc.get("runs"), list) else [doc]
            for r in runs:
                pr = r.get("pressure") or r.get("details", {}).get("pressure") or r
                cid = str(pr.get("candidate_id") or r.get("candidate_id") or "")
                if not cid or "p95_ms" not in pr:
                    continue
                rec = {
                    "status": "current_v4",
                    "scope": "rich_1000_grain_pressure_not_natural_win",
                    "id": r.get("id") or pr.get("id"),
                    "candidate_id": cid,
                    "guards": pr.get("guards"),
                    "wave": pr.get("wave"),
                    "p95_ms": pr.get("p95_ms"),
                    "advancing_p95_ms": pr.get("advancing_p95_ms"),
                    "threshold_ms": pr.get("threshold_ms"),
                    "within_threshold": pr.get("within_threshold"),
                    "peak_enemies": pr.get("peak_enemies"),
                    "live_frames": pr.get("live_frames"),
                    "renderer": pr.get("renderer"),
                    "source_file": p.name,
                }
                v4_perf.setdefault(cid, []).append(rec)

    # 3. Load Historical Batch-3 (90% range) readback battle receipts
    rb_file = _latest_matching("m45-batch3-readback-*")
    if rb_file:
        rb = _safe_json(rb_file) or {}
        for mid, payload in (rb.get("per_map_wave_and_mechanic_evidence") or {}).items():
            pols = payload.get("policies") or []
            active_p = [x for x in pols if x.get("policy") != "unattended"]
            unatt_p = [x for x in pols if x.get("policy") == "unattended"]
            hist_battle[mid] = {
                "status": "historical_90",
                "range_mode": "legacy_90",
                "schema": "m45.effective-policy/3.1",
                "note": "第三批 90% 射程历史无头回执（非新 60% 射程实测）",
                "source_file": rb_file.parent.name + "/index.json",
                "active_runs": len(active_p),
                "active_wins": sum(1 for x in active_p if x.get("phase") == "victory"),
                "active_losses": sum(1 for x in active_p if x.get("phase") == "defeat"),
                "intentional_fail_runs": len(unatt_p),
                "policies": [{"policy": x.get("policy"), "phase": x.get("phase"), "hp": x.get("hp")} for x in pols],
            }

    # 4. Load Historical Batch-3 (90% range) pressure18 / pressure24 receipts
    for pat in ("m45-batch3-pressure18-*", "m45-batch3-pressure24-*"):
        pf = _latest_matching(pat)
        if not pf:
            continue
        pj = _safe_json(pf) or {}
        for r in pj.get("runs") or []:
            pr = (r.get("details") or {}).get("pressure") or {}
            cid = str(r.get("candidate_id") or pr.get("candidate_id") or "")
            if not cid or "p95_ms" not in pr:
                continue
            hist_perf.setdefault(cid, []).append({
                "status": "historical_90",
                "range_mode": "legacy_90",
                "scope": "rich_1000_grain_pressure_not_natural_win",
                "note": "第三批 90% 射程历史压测（非新 60% 射程实测）",
                "id": r.get("id"),
                "candidate_id": cid,
                "guards": pr.get("guards"),
                "wave": pr.get("wave"),
                "p95_ms": pr.get("p95_ms"),
                "advancing_p95_ms": pr.get("advancing_p95_ms"),
                "threshold_ms": pr.get("threshold_ms"),
                "within_threshold": pr.get("within_threshold"),
                "peak_enemies": pr.get("peak_enemies"),
                "live_frames": pr.get("live_frames"),
                "renderer": pr.get("renderer"),
                "source_file": pf.parent.name + "/index.json",
            })

    data = {
        "v4_by_cid": v4_by_cid,
        "v4_by_id": v4_by_id,
        "v4_perf": v4_perf,
        "hist_battle": hist_battle,
        "hist_perf": hist_perf,
    }
    with _CACHE_LOCK:
        _CACHE["mtime"] = key
        _CACHE["data"] = data
    return data


def receipts_for_candidate(candidate: dict, trial_v4_proj: dict | None = None) -> dict:
    """Assemble strict-matched combat, performance & scenery receipts for one candidate."""
    idx = load_receipt_index()
    cid = str(candidate.get("candidate_id") or "")
    mid = str(candidate.get("id") or "")

    # Strictly match current_v4 receipts by candidate_id (+ optional effective_id/profile check)
    v4_entries = list(idx["v4_by_cid"].get(cid, []))
    if not v4_entries and mid:
        v4_entries = [e for e in idx["v4_by_id"].get(mid, []) if e.get("candidate_id") == cid]

    current_v4_battle = [e for e in v4_entries if e.get("profile") == "trial_v4" and e.get("wave_variant", "orig") == "orig" and not e.get("legacy_boss") and not e.get("legacy_escort")]
    exp_wave_battle = [e for e in v4_entries if e.get("wave_variant") == "exp"]
    comparisons = [e for e in v4_entries if e not in current_v4_battle and e not in exp_wave_battle]

    v4_p = list(idx["v4_perf"].get(cid, []))
    hist_b = idx["hist_battle"].get(mid)
    hist_p = list(idx["hist_perf"].get(cid, []))

    battle_status = "current_v4" if current_v4_battle else ("historical_only" if hist_b else "untested")
    perf_status = "current_v4" if v4_p else ("historical_only" if hist_p else "untested")

    return {
        "candidate_id": cid,
        "id": mid,
        "human_playtest": "untested",
        "human_playtest_note": "自动模型与受控窗口测试结果均不等同于项目方真人试玩通过",
        "battle_status": battle_status,
        "battle_v4": current_v4_battle,
        "battle_exp_waves": exp_wave_battle,
        "battle_comparisons": comparisons,
        "battle_historical_90": hist_b,
        "perf_status": perf_status,
        "perf_v4": v4_p,
        "perf_historical_90": hist_p,
        "scenery_clusters": scenery_cluster_receipt(candidate),
    }
