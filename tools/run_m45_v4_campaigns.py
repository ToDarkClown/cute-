"""Run all M4/M5 Trial v4 headless verification campaigns in fast, cleanly chunked isolated Godot sessions.

Every chunk runs ~6-30 maps (~60-180s) in a single isolated headless Godot process, prints per-job
timing, verifies Godot exits after each chunk, and persists chunk receipts into latest_campaigns.json.
"""
from __future__ import annotations

import argparse
import json
import os
import shutil
import time
from pathlib import Path

from m45_contract import FROZEN, ROOT, frozen_index
from m45_trial_v4 import write_trial_snapshot
import play_m3
import play_m3_batch2 as batch
import run_s5_runtime as rt

DERIVED = ROOT / "game/tests/m45_derived"
OUT_ROOT = ROOT / "tmp/checks/m45-v4-campaigns"


def _prep_job(
    work_dir: Path,
    tag: str,
    candidate_path: Path,
    *,
    mode: str,
    profile: str = "trial_v4",
    legacy_boss: bool = False,
    legacy_escort: bool = False,
    wave_variant: str = "orig",
    with_unattended: bool = False,
    profiles: list[str] | None = None,
) -> dict:
    job_dir = work_dir / tag
    job_dir.mkdir(parents=True, exist_ok=True)
    doc = json.loads(candidate_path.read_bytes())
    write_trial_snapshot(
        doc,
        job_dir,
        profile=profile,
        legacy_boss=legacy_boss,
        legacy_escort=legacy_escort,
        wave_variant=wave_variant,
    )
    eff = json.loads((job_dir / "effective.json").read_bytes())
    range_mode = eff.get("range_mode") or ("original" if eff.get("original_range") else "legacy_90")
    row = {
        "tag": tag,
        "id": doc["id"],
        "qid": doc["qid"],
        "mode": mode,
        "profile": profile,
        "range_mode": range_mode,
        "wave_variant": wave_variant,
        "legacy_boss": legacy_boss,
        "legacy_escort": legacy_escort,
        "with_unattended": with_unattended,
        "candidate_path": str(candidate_path).replace("\\", "/"),
        "effective_path": str(job_dir / "effective.json").replace("\\", "/"),
    }
    if profiles:
        row["profiles"] = profiles
    return row


def _run_godot_batch(name: str, jobs: list[dict], timeout: int = 380) -> dict:
    if not play_m3.idle():
        raise RuntimeError("已有 Godot 实例正在运行，拒绝启动批量无头验证")
    rt.GODOT = next(
        (str(x) for x in (rt.GODOT, "D:/godot/Godot_v4.7.2-stable_win64_console.exe", shutil.which("godot")) if x and Path(x).is_file()),
        None,
    )
    if not rt.GODOT:
        raise RuntimeError("未找到 Godot 可执行文件")
    run_dir = OUT_ROOT / f"{name}-{int(time.time())}"
    run_dir.mkdir(parents=True, exist_ok=True)
    manifest_path = run_dir / "manifest.json"
    manifest_path.write_text(json.dumps({"name": name, "jobs": jobs}, ensure_ascii=False, indent=2), encoding="utf-8")
    os_env_prev = os.environ.get("GARDEN_GUARD_REPORT_DIR")
    os.environ["GARDEN_GUARD_REPORT_DIR"] = str(run_dir)
    extra = batch.FLAGSET + [
        "--m32-opt",
        "--m32-timing",
        "--m3-wave-floor",
        "--scenery=B2",
        "--seed=13402",
        "--manifest=" + str(manifest_path).replace("\\", "/"),
    ]
    print(f"[{name}] Launching headless Godot batch ({len(jobs)} jobs) -> {run_dir}", flush=True)
    t0 = time.time()
    try:
        rt.run("m45_batch_v4_runner", visible=False, extra=extra, timeout=timeout)
    finally:
        if os_env_prev is None:
            os.environ.pop("GARDEN_GUARD_REPORT_DIR", None)
        else:
            os.environ["GARDEN_GUARD_REPORT_DIR"] = os_env_prev
        if not play_m3.idle():
            raise RuntimeError("Godot 进程未退出，终止后续批量运行")
    out_file = run_dir / "m45_batch_v4_runner.json"
    data = json.loads(out_file.read_bytes())
    print(f"[{name}] Completed {data['jobs_done']}/{data['jobs_total']} jobs in {time.time() - t0:.1f}s (failures={len(data['failures'])})", flush=True)
    return {"run_dir": str(run_dir), "report_file": str(out_file), "data": data}


def build_q13_outpost_jobs(work_dir: Path) -> list[dict]:
    idx = frozen_index(FROZEN)
    q13 = FROZEN / idx["files"]["Q13-A"]
    jobs = [
        _prep_job(work_dir, "q13a_audit_legacy90", q13, mode="q13_audit", profile="legacy_90"),
        _prep_job(work_dir, "q13a_audit_trial60", q13, mode="q13_audit", profile="trial_v4"),
    ]
    for cid in ("Q25-A", "Q25-B", "Q25-C", "Q02-A"):
        jobs.append(_prep_job(work_dir, f"outpost_{cid}", FROZEN / idx["files"][cid], mode="outpost_audit", profile="trial_v4"))
    return jobs


def build_boss_ab_jobs(work_dir: Path) -> list[dict]:
    idx = frozen_index(FROZEN)
    jobs = []
    for cid in ("Q08-A", "Q08-B", "Q08-C", "Q30-A", "Q30-B", "Q30-C"):
        p = FROZEN / idx["files"][cid]
        profs = ["classic_dps_a", "deepseek_bounce_a", "claude_trap_b"] if cid.endswith("-A") else ["classic_dps_a", "claude_trap_b"]
        jobs.append(_prep_job(work_dir, f"boss_v4_{cid}", p, mode="roster_full", profile="trial_v4", profiles=profs))
        jobs.append(_prep_job(work_dir, f"boss_leg_{cid}", p, mode="roster_full", profile="trial_v4", legacy_boss=True, profiles=profs))
    return jobs


def build_escort_jobs(work_dir: Path) -> list[dict]:
    idx = frozen_index(FROZEN)
    jobs = []
    for cid in ("Q18-A", "Q18-B", "Q18-C", "Q07-A", "Q07-B", "Q07-C"):
        profs = ["classic_dps_a", "fog_control_a", "claude_trap_b"] if cid.endswith("-A") else ["classic_dps_a", "fog_control_a"]
        jobs.append(_prep_job(work_dir, f"escort_v4_{cid}", FROZEN / idx["files"][cid], mode="escort_retry", profile="trial_v4", profiles=profs))
    jobs.append(_prep_job(work_dir, "escort_v4_Q18-A-LONG", DERIVED / "Q18-A-long.json", mode="escort_retry", profile="trial_v4", profiles=["classic_dps_a", "fog_control_a", "claude_trap_b"]))
    jobs.append(_prep_job(work_dir, "escort_leg_Q18-A", FROZEN / idx["files"]["Q18-A"], mode="roster_full", profile="trial_v4", legacy_escort=True, profiles=["classic_dps_a", "fog_control_a"]))
    return jobs


def build_waves_ab_jobs(work_dir: Path) -> list[dict]:
    idx = frozen_index(FROZEN)
    jobs = []
    # Full 7-profile (all 8 guardians & all 16 evolution branches) on 4 exp-wave comparison maps (orig vs exp)
    for cid in ("Q09-A", "Q12-A", "Q14-C", "Q21-A"):
        p = FROZEN / idx["files"][cid]
        jobs.append(_prep_job(work_dir, f"wave_orig_{cid}", p, mode="roster_full", profile="trial_v4", wave_variant="orig"))
        jobs.append(_prep_job(work_dir, f"wave_exp_{cid}", p, mode="roster_full", profile="trial_v4", wave_variant="exp"))
    return jobs


def build_roster_cross_jobs(work_dir: Path) -> list[dict]:
    idx = frozen_index(FROZEN)
    jobs = []
    cross_profs = ["classic_dps_a", "fog_control_a", "bell_buff_b", "deepseek_bounce_a", "claude_trap_b", "claude_fold_bell"]
    for cid in ("Q03-A", "Q04-A", "Q06-A", "Q13-A", "Q22-A", "Q27-A"):
        jobs.append(_prep_job(work_dir, f"roster_{cid}", FROZEN / idx["files"][cid], mode="roster_full", profile="trial_v4", profiles=cross_profs))
    for cid in ("Q09-A", "Q13-A", "Q25-C", "Q30-A", "Q18-A"):
        p = FROZEN / idx["files"][cid]
        jobs.append(_prep_job(work_dir, f"cmp_leg90_{cid}", p, mode="natural90", profile="legacy_90"))
        jobs.append(_prep_job(work_dir, f"cmp_r60only_{cid}", p, mode="natural90", profile="range_only_60"))
    return jobs


def build_all90_slice_jobs(work_dir: Path, q_lo: int, q_hi: int) -> list[dict]:
    idx = frozen_index(FROZEN)
    jobs = []
    for cid, fname in sorted(idx["files"].items()):
        q = cid.split("-")[0]
        qn = int(q[1:])
        if not (q_lo <= qn <= q_hi):
            continue
        is_rec = idx["briefs"][q]["recommended"] == cid
        jobs.append(
            _prep_job(
                work_dir,
                f"all90_{cid}",
                FROZEN / fname,
                mode="natural90",
                profile="trial_v4",
                with_unattended=is_rec,
            )
        )
    return jobs


def build_solvability_jobs(work_dir: Path) -> list[dict]:
    idx = frozen_index(FROZEN)
    jobs = []
    for cid in ("Q06-A", "Q20-A", "Q20-B", "Q20-C"):
        jobs.append(_prep_job(work_dir, f"solve_{cid}", FROZEN / idx["files"][cid], mode="roster_full", profile="trial_v4", profiles=["dual_balanced"]))
    jobs.append(_prep_job(work_dir, "solve_Q17-C", FROZEN / idx["files"]["Q17-C"], mode="roster_full", profile="trial_v4", profiles=["dual_balanced", "boss_lane_focus"]))
    jobs.append(_prep_job(work_dir, "solve_Q30-A_v4", FROZEN / idx["files"]["Q30-A"], mode="roster_full", profile="trial_v4", profiles=["boss_lane_focus"]))
    jobs.append(_prep_job(work_dir, "solve_Q30-A_legboss", FROZEN / idx["files"]["Q30-A"], mode="roster_full", profile="trial_v4", legacy_boss=True, profiles=["boss_lane_focus"]))
    jobs.append(_prep_job(work_dir, "solve_Q14-C_exp", FROZEN / idx["files"]["Q14-C"], mode="roster_full", profile="trial_v4", wave_variant="exp", profiles=["dual_balanced", "boss_lane_focus"]))
    return jobs


CHUNKS = [
    ("q13_outpost", build_q13_outpost_jobs),
    ("boss_ab", build_boss_ab_jobs),
    ("escort", build_escort_jobs),
    ("waves_ab", build_waves_ab_jobs),
    ("roster_cross", build_roster_cross_jobs),
    ("all90_q01_q10", lambda wd: build_all90_slice_jobs(wd, 1, 10)),
    ("all90_q11_q20", lambda wd: build_all90_slice_jobs(wd, 11, 20)),
    ("all90_q21_q25", lambda wd: build_all90_slice_jobs(wd, 21, 25)),
    ("all90_q26_q30", lambda wd: build_all90_slice_jobs(wd, 26, 30)),
    ("solvability", build_solvability_jobs),
]


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--chunks", nargs="+", default=["all"], help="Chunk names or 'all', 'mech', 'roster', 'all90'")
    a = ap.parse_args(argv)
    want = set()
    for c in a.chunks:
        if c == "all":
            want.update(k for k, _ in CHUNKS)
        elif c == "mech":
            want.update(["q13_outpost", "boss_ab", "escort"])
        elif c == "roster":
            want.update(["waves_ab", "roster_cross"])
        elif c == "all90":
            want.update(["all90_q01_q10", "all90_q11_q20", "all90_q21_q25", "all90_q26_q30"])
        else:
            want.add(c)

    OUT_ROOT.mkdir(parents=True, exist_ok=True)
    idx_out = OUT_ROOT / "latest_campaigns.json"
    summary = json.loads(idx_out.read_bytes()) if idx_out.is_file() else {"timestamp": int(time.time()), "runs": {}}
    ts = int(time.time())
    summary["timestamp"] = ts

    for sname, builder in CHUNKS:
        if sname not in want:
            continue
        wdir = OUT_ROOT / f"work-{sname}-{ts}"
        jobs = builder(wdir)
        res = _run_godot_batch(sname, jobs, timeout=420)
        summary["runs"][sname] = {"report_file": res["report_file"], "jobs_done": res["data"]["jobs_done"], "failures": res["data"]["failures"]}
        idx_out.write_text(json.dumps(summary, ensure_ascii=False, indent=2), encoding="utf-8")
    print("Saved campaign index ->", idx_out, flush=True)


if __name__ == "__main__":
    main()
