"""Dedicated verifiable three-window journey, coordinated with the serial QA.
Uses real launcher menu and its file/travel loop; never replaces its real slot.
Only substitutes the QA script for a purely interactive user and feeds menu choices."""
import builtins,json,os,shutil,sys,time
from pathlib import Path
import play_m67 as player

def main():
    extended="--extended" in sys.argv
    course=extended or "--course" in sys.argv
    runs=[];opts=iter(["1","0"] if course else ["1","2","0"])
    work=player.ROOT/"tmp/checks"/("m67-window-journey-"+str(time.time_ns()));work.mkdir()
    player.PROFILES=work/"temporary-career";player.POINTER=player.PROFILES/"current.json"
    original=player.rt.run;read=builtins.input;args=sys.argv[:]
    def menu(prompt):
        v=next(opts);print(prompt,v,flush=True);return v
    def launch(name,visible,extra,timeout):
        assert name=="m67_play" and visible and len(runs)<(4 if course else 3)
        which=("extended" if extended else "course") if course else ["first","arrived","resumed"][len(runs)]
        d=Path(os.environ["GARDEN_GUARD_REPORT_DIR"]);assert d.parent==player.ROOT/"tmp/checks"
        try:
            original("m67_journey",visible=True,extra=extra+["--journey="+which],timeout=120)
        finally:
            if not player.play_m3.idle():raise RuntimeError("Godot did not quit")
        report=player.read(d/"m67_journey.json");assert report["complete"] and not report["failures"]
        shutil.copyfile(d/"m67_journey.json",d/"m67_play.json")
        runs.append({"which":which,"evidence":str(d.relative_to(player.ROOT)),"ready":report["ready"]})
    try:
        builtins.input=menu;player.rt.run=launch;sys.argv=["play_m67.py"];player.main()
        if course:
            assert [r["ready"]["id"] for r in runs]==["G001","G002","G003","G004"]
            assert all(runs[i]["ready"]["settled_coins"]==runs[i+1]["ready"]["wallet"] for i in range(3))
            print(work,flush=True)
            return
        assert [r["ready"].get("next_sample") for r in runs]==["G002","MENU","MENU"]
        assert runs[0]["ready"]["settled_coins"]==runs[1]["ready"]["wallet"]==runs[2]["ready"]["wallet"]
        assert runs[1]["ready"]["counter"]+1==runs[2]["ready"]["counter"]
    finally:
        builtins.input=read;player.rt.run=original;sys.argv=args
        (work/"journey.json").write_text(json.dumps(runs,ensure_ascii=False,indent=1),encoding="utf8")
    print(work,flush=True)
if __name__=="__main__":main()
