"""Coordinator only: isolated signed G291; one Godot, no other sample in parallel.
No profile injection outside the disposable runner, no packaging and no live save.
"""
import json
import os
import shutil
import time
from pathlib import Path
import run_m67_qa as qa
from m11_effective import write_packet
from m67_qa_build import model_build
from check_assets import engine_errors


def main():
    if not qa.play_m3.idle():
        raise RuntimeError("Godot already active")
    script = "m11_skill_contract_probe"
    dest = qa.ROOT / "tmp/checks" / ("m67-m11-skill-contract-" + str(time.time_ns()))
    dest.mkdir(parents=True, exist_ok=False)
    c, packet, csha, esha = write_packet("G291", dest, "C")
    before = model_build("tests/" + script + ".gd")
    os.environ["GARDEN_GUARD_REPORT_DIR"] = str(dest)
    qa.rt.GODOT = next((str(p) for p in (qa.rt.GODOT, "D:/godot/Godot_v4.7.2-stable_win64_console.exe", shutil.which("godot")) if p and Path(p).is_file()), None)
    if not qa.rt.GODOT:
        raise RuntimeError("Godot unavailable")
    try:
        qa.rt.run(script, extra=qa.FLAGS + ["--m8", "--m9", "--m10", "--m11", "--m11-skill-probe", "--candidate-sha=" + csha, "--effective-sha=" + esha], timeout=100)
    finally:
        after = model_build("tests/" + script + ".gd")
        qa.write(dest / "model-build.json", {"start": before, "finish": after, "effective_id": packet["effective_id"]})
        if before != after or not qa.play_m3.idle():
            raise RuntimeError("changed source or non-exiting process")
    result = json.loads((dest / (script + ".json")).read_bytes())
    errors = engine_errors((dest / (script + ".engine.log")).read_text("utf8", errors="replace"))[0]
    if errors or result["failures"]:
        raise AssertionError((dest, errors, result["failures"]))
    print(dest, len(result["checks"]), "assertions")


if __name__ == "__main__":
    main()

