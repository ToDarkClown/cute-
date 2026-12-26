"""One native G003 input test continuing a genuine two-win isolation run.
No formal profile is read or changed. Never launch alongside another engine."""
import argparse,json,os,shutil,time
from pathlib import Path
import play_m67 as player
from m67_effective import write_packet

def main():
    arg=argparse.ArgumentParser();arg.add_argument("--progress",type=Path);q=arg.parse_args()
    root=player.ROOT
    src=(q.progress or next(iter(sorted((root/"tmp/checks").glob("m67-chain-*-G002/progress.json"),reverse=True)),None))
    if src is None:raise ValueError("Run the fresh two-level career test before testing its continuation")
    src=src.resolve()
    assert src.is_relative_to((root/"tmp/checks").resolve()) and src.name=="progress.json"
    progress=player.read(src)
    assert progress["current"]=="G002" and ["G001","G002"]==[g for g in progress["profile"]["cleared"] if g.startswith("G")]
    d=root/"tmp/checks"/("m67-G003-w2-"+str(time.time_ns()));d.mkdir()
    _,_,cs,es=write_packet("G003",d,"live",progress)
    player.rt.GODOT=next((str(v) for v in [player.rt.GODOT,"D:/godot/Godot_v4.7.2-stable_win64_console.exe",shutil.which("godot")] if v and Path(v).is_file()),None)
    if not player.rt.GODOT or not player.play_m3.idle():raise RuntimeError("Godot unavailable or busy")
    os.environ["GARDEN_GUARD_REPORT_DIR"]=str(d)
    flags=player.batch.FLAGSET+["--m67","--m45-v5","--m32-opt","--m32-timing","--m3-wave-floor","--scenery=B2","--candidate-sha="+cs,"--effective-sha="+es]
    try:player.rt.run("m67_third_wave",visible=True,extra=flags,timeout=115)
    finally:
        if not player.play_m3.idle():raise RuntimeError("Godot did not quit")
    report=json.loads((d/"m67_third_wave.json").read_bytes())
    assert report["complete"] and not report["failures"];print(d)
if __name__=="__main__":main()
