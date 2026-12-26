"""Run controlled 16-route evidence probe through the normal fresh isolated runner."""
import os,time
from run_m45_v5_qa import ROOT,rt,batch,COMMON,play_m3,FROZEN,read
from m45_live_v5 import write_play_packet

def main():
    if not play_m3.idle(): raise RuntimeError("Godot is busy; no launch")
    d=ROOT/"tmp/checks"/("m45-m67-evidence-"+str(time.time_ns()))
    d.mkdir()
    _,_,sha,es=write_play_packet(read(FROZEN/"Q09-A.json"),d)
    os.environ["GARDEN_GUARD_REPORT_DIR"]=str(d)
    rt.GODOT="D:/godot/Godot_v4.7.2-stable_win64_console.exe"
    print(d,flush=True)
    try: rt.run("m67_evolution_bench",extra=batch.FLAGSET+COMMON+["--m45-v5","--m67-evolution-evidence","--candidate-sha="+sha,"--effective-sha="+es],timeout=90)
    finally:
        if not play_m3.idle(): raise RuntimeError("Godot did not exit")

if __name__=="__main__":main()
