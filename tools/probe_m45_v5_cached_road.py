"""Run optional road-cache geometry and exact pixel tests before considering performance."""
import argparse,os,time
from run_m45_v5_qa import ROOT,BASE,play_m3,read
from run_m45_v5_native import one
def main():
    parser=argparse.ArgumentParser();parser.add_argument("--reservation",default="q13-static");opts=parser.parse_args()
    ready=BASE/"desktop-reservations"/(opts.reservation+".ready")
    for _i in range(1200):
        if ready.is_file():break
        time.sleep(1)
    if not ready.is_file() or not play_m3.idle():raise RuntimeError("QA turn not yielded for road parity")
    os.environ["M45_CACHE_ROAD"]="1"
    before=set(BASE.glob("native-Q13-A-special-*/run.json"))
    one("Q13-A","special")
    new=set(BASE.glob("native-Q13-A-special-*/run.json"))-before
    if len(new)!=1:raise RuntimeError("Missing individual parity receipt")
    r=read(new.pop());j=read(ROOT/r["evidence"]/"m45_play.json")
    rows=[z.get("q_ground_pixel_parity",{}) for z in j["steps"] if "q_ground_pixel_parity" in z]
    if not any(z.get("exact") is True for z in rows):raise RuntimeError("No exact pixel match; stop before benchmarking")
    one("Q13-A","pressure18");one("Q13-A","pressure24")
if __name__=="__main__":main()
