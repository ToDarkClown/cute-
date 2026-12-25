"""Q13 diagnosed repeat; stdout defines baseline/instrumented and clean fixed runs.
Requires the QA suite to have yielded its engine turn before this diagnostic.
"""
from pathlib import Path
import os,sys,time,subprocess,json
from run_m45_v5_qa import ROOT,BASE,play_m3,save
from run_m45_v5_native import one
def main():
    signal=BASE/"desktop-reservations"/"q13-profile.ready"
    for i in range(300):
        if signal.exists():break
        time.sleep(1)
    if not signal.is_file() or not play_m3.idle():raise RuntimeError("QA turn not yielded")
    # Enabled counters are for diagnostics, never for production threshold pass.
    os.environ["M45_LEGACY_CAST"]="1";one("Q13-A","pressure18",instrumented=True)
    one("Q13-A","pressure18",instrumented=True,v4=True)
    os.environ.pop("M45_LEGACY_CAST",None)
    one("Q13-A","special")
    one("Q13-A","pressure18",instrumented=True)
    one("Q13-A","pressure18");one("Q13-A","pressure24")
if __name__=="__main__":main()
