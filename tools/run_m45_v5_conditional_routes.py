"""Real Q production model with controlled event preconditions; never index as a natural run."""
import os,time
from run_m45_v5_qa import ROOT,rt,batch,COMMON,play_m3,FROZEN,read
from m45_live_v5 import write_play_packet
def main():
    if not play_m3.idle():raise RuntimeError("Busy, no launch")
    d=ROOT/"tmp/checks"/("m45-v5-conditional-"+str(time.time_ns()));d.mkdir()
    _,_,sha,es=write_play_packet(read(FROZEN/"Q09-A.json"),d)
    os.environ["GARDEN_GUARD_REPORT_DIR"]=str(d)
    rt.GODOT="D:/godot/Godot_v4.7.2-stable_win64_console.exe"
    try:rt.run("m45_v5_conditional_routes",extra=batch.FLAGSET+COMMON+["--m45-v5","--candidate-sha="+sha,"--effective-sha="+es],timeout=90)
    finally:
        if not play_m3.idle():raise RuntimeError("Did not exit")
    print(d,flush=True)
if __name__=="__main__":main()
