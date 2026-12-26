"""Optional independent support C-budget run; only QA may actually launch Godot."""
import argparse
import hashlib
import os
from pathlib import Path
import shutil
import time
import run_m67_qa as qa
from m67_qa_build import model_build

PLANS = {
    "G227": ("fog_runner_cover", "fog_corridor_bend", "duet_mycelium"),
    "G291": ("healer_relay_cluster", "healer_leaf_crossing", "bell_watch_line"),
}
FILES = (
    "game/tests/m67_support_counterstrategy.gd",
    "game/tests/m67_generic_counterstrategy.gd",
    "game/tests/m67_counterstrategy.gd",
    "tools/run_m67_support_counterstrategy.py",
)


def supplemental_hashes():
    return [hashlib.sha256((qa.ROOT / f).read_bytes()).hexdigest() for f in FILES]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("level", choices=PLANS)
    parser.add_argument("--variants", nargs="+", help="optional subset of the selected level's three layouts")
    parser.add_argument("--plan-only", action="store_true", help="inspect names without launching engine or writing proof")
    args = parser.parse_args()
    variants = args.variants or list(PLANS[args.level])
    if len(set(variants)) != len(variants) or not set(variants).issubset(PLANS[args.level]):
        parser.error(f"{args.level} accepts only {', '.join(PLANS[args.level])}")
    if args.plan_only:
        print(args.level, variants, "C budget, independent supplemental receipt")
        return
    if not qa.play_m3.idle():
        raise RuntimeError("Godot already active")
    gid = args.level
    d = qa.ROOT / "tmp/checks" / ("m67-specialized-" + gid + "-" + str(time.time_ns()))
    d.mkdir()
    c, e, cs, es = qa.write_packet(gid, d, "C")
    identity = qa.stamp(gid, "C", c, e)
    identity.update({"candidate_sha": cs, "effective_sha": es, "tag": gid+"-C",
                     "group": "support-natural", "variants": variants})
    qa.write(d/"identity.json", identity)
    initial = model_build()
    own = supplemental_hashes()
    qa.write(d/"model-build.json", {"start": initial, "finish": None,
                                    "supplement_start": own, "supplement_finish": None})
    qa.rt.GODOT = next((str(x) for x in (
        qa.rt.GODOT, "D:/godot/Godot_v4.7.2-stable_win64_console.exe",
        shutil.which("godot")) if x and Path(x).is_file()), None)
    if not qa.rt.GODOT:
        raise RuntimeError("Godot unavailable")
    old = os.environ.get("GARDEN_GUARD_REPORT_DIR")
    os.environ["GARDEN_GUARD_REPORT_DIR"] = str(d)
    try:
        qa.rt.run("m67_support_counterstrategy",
                  extra=qa.FLAGS + ["--candidate-sha="+cs, "--effective-sha="+es],
                  timeout=180)
    finally:
        final = model_build()
        end = supplemental_hashes()
        qa.write(d / "model-build.json", {"start": initial, "finish": final,
                                         "supplement_start": own, "supplement_finish": end})
        if old is None:
            os.environ.pop("GARDEN_GUARD_REPORT_DIR", None)
        else:
            os.environ["GARDEN_GUARD_REPORT_DIR"] = old
        if not qa.play_m3.idle():
            raise RuntimeError("Godot still present; no automatic retry")
        if initial != final or own != end:
            raise RuntimeError("Source changed during attempt; retain historical evidence only")
    receipt = qa.read(d/"m67_support_counterstrategy.json")
    assert receipt["complete"] and receipt["technical_pass"]
    assert all(receipt[k] == v for k, v in identity.items())
    assert len(receipt["runs"]) == len(variants)
    assert not qa.engine_errors((d/"m67_support_counterstrategy.engine.log").read_text("utf8"))[0]
    for r in receipt["runs"]:
        paid = r.get("evolution_contributions", {}).get("effects", {})
        print(r["profile"], r["outcome"], r["hp"],
              [(w["wave"], w["hp_after"], w["closing"], w["evolutions"]) for w in r["waves"]],
              "paid-effects", {k: v["events"] for k,v in paid.items() if v["is_paid_effect"]},
              flush=True)
    print(d, flush=True)


if __name__ == "__main__":
    main()
