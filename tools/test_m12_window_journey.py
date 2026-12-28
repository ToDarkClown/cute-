"""Signed M12 new-slot GUI course, G001 -> G004, normal food. Serial ONLY.
Use the actual play_m9 launcher, overriding only the slot destination and actor
which physically clicks controls. The QA driver never supplies an inventory or clear.
"""
import json
import os
import runpy
import shutil
import sys
import time
from pathlib import Path

import play_m67 as player


def main():
    m10=True
    if not player.play_m3.idle():
        raise SystemExit("Godot already running; nothing launched")
    root = player.ROOT
    work = root / "tmp/checks" / (("m12-live-course-" if m10 else "m9-live-course-") + str(time.time_ns()))
    work.mkdir()
    slot = work / "isolated-progress.json"
    runs = []
    launch0, slot0, args0 = player.rt.run, player.new_slot, sys.argv[:]
    current0 = player.current
    env0 = os.environ.get("GARDEN_GUARD_REPORT_DIR")

    def drive(name, visible, extra, timeout):
        n = len(runs) + 1
        assert name == "m67_play" and visible and n <= (5 if m10 else 4) and "--m9" in extra
        if m10: assert "--m10" in extra and "--m11" in extra and "--m12" in extra
        directory = Path(os.environ["GARDEN_GUARD_REPORT_DIR"])
        assert directory.resolve().parent == (root / "tmp/checks").resolve()
        try:
            launch0("m67_journey", visible=True, extra=extra + ["--journey=" + ("m11-resume" if m10 and n == 5 else "m11-course" if m10 else "m9-course")], timeout=210)
        finally:
            if not player.play_m3.idle():
                raise RuntimeError("Godot did not exit; stop before the next case")
        receipt = player.read(directory / "m67_journey.json")
        runs.append({"stage": f"G{min(n,4):03}", "folder": str(directory.relative_to(root)),
                     "checks": receipt.get("checks"), "failures": receipt.get("failures"), "ready": receipt.get("ready")})
        assert receipt.get("complete") and not receipt.get("failures"), runs[-1]
        # Real launcher owns travel to the NEXT process, verified below.
        shutil.copyfile(directory / "m67_journey.json", directory / "m67_play.json")

    try:
        player.new_slot = lambda: slot
        player.rt.run = drive
        entry = "play_m12" if m10 else "play_m9"
        sys.argv = [entry + ".py", "--new"]
        runpy.run_module(entry, run_name="__main__")
        assert len(runs) == 4
        if m10:
            # Invoke the REAL --continue launcher using the same isolated
            # slot produced by the preceding genuine G001-003 game.
            player.current = lambda: slot
            sys.argv = [entry + ".py", "--continue"]
            runpy.run_module(entry, run_name="__main__")
            assert len(runs) == 5 and runs[-1]["ready"].get("resumed")
            assert runs[-1]["ready"]["wallet"] == runs[-2]["ready"]["wallet"]
        for i, r in enumerate(runs):
            ready = r["ready"]
            assert ready["id"] == r["stage"]
            if i < 3:
                assert ready["next_sample"] == runs[i + 1]["stage"]
                assert ready["settled_coins"] == runs[i + 1]["ready"]["wallet"]
        if m10:
            assert runs[2]["ready"]["first_bigmouth"]["cell"] == 53
            assert runs[2]["ready"]["m11_talent_provenance"]["continued"] and runs[2]["ready"]["m11_talent"]["rank_after"]>runs[2]["ready"]["m11_talent"]["rank_before"]
        course = runs[2]["ready"]["m9_teaching"]
        assert course["actual_post_E1_hp"]
        assert {1, 2} <= {r["tier_after"] for r in course["payments"]}
        print("G001 -> G004 actual native input, evolution and settlement verified.")
    finally:
        sys.argv = args0
        player.rt.run, player.new_slot = launch0, slot0
        player.current = current0
        if env0 is None:
            os.environ.pop("GARDEN_GUARD_REPORT_DIR", None)
        else:
            os.environ["GARDEN_GUARD_REPORT_DIR"] = env0
        (work / "journey.json").write_text(json.dumps(runs, ensure_ascii=False, indent=2), encoding="utf8")
        print(work)


if __name__ == "__main__":
    main()
