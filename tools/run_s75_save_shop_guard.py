"""Repeatable isolated main app restart probes; launch from project root."""
import os
import shutil
import time
from run_s5_runtime import run, ROOT

def main():
    base = ROOT / "tmp/checks" / ("public_save_" + str(time.time_ns()))
    print(base, flush=True)
    for mode in ("shop", "new", "resume", "original", "bad_recovery"):
        out = base / mode
        out.mkdir(parents=True)
        if mode in ("resume", "original", "bad_recovery"):
            shutil.copytree(base / "new" / "synthetic", out / "synthetic")
        os.environ["GARDEN_GUARD_REPORT_DIR"] = str(out)
        run("s75_save_shop_guard_test", extra=[mode], timeout=90)

if __name__ == "__main__":
    main()
