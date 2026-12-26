"""Schedule only missing identities, using real card choices, grain and combat. No forced event."""
from __future__ import annotations
import subprocess,sys
from run_m45_v5_qa import ROOT,play_m3
def main():
    suites=[
      (["Q11-B","Q12-C","Q10-A","Q16-A","Q14-C","Q22-A"],["healer_leaf:forward","healer_leaf:spread"]),
      (["Q12-A","Q21-A","Q22-A"],["fog_runner:forward","fog_runner:spread"]),
      (["Q03-A","Q12-A","Q15-A","Q18-A"],["mushroom_mat:spread","mushroom_mat:forward"]),
      (["Q28-B","Q08-C","Q12-A"],["bell_watch:forward","bell_duet:spread","claude_fold:forward"]),
    ]
    for ids,branches in suites:
        if not play_m3.idle():raise RuntimeError("Godot still running")
        p=subprocess.run([sys.executable,"-B","-X","utf8","tools/run_m45_v5_qa.py","focus","--chunk","1","--ids",*ids,"--branch",*branches],cwd=ROOT)
        if p.returncode:raise RuntimeError("Natural focus qualification failed; left the evidence")
if __name__=="__main__":main()
