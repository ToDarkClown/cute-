"""Compare the raw M3-C before/after captures. This is not a physics simulator."""
from __future__ import annotations
from pathlib import Path
from statistics import median
import argparse,json,math

def read(p):
    return json.loads(Path(p).read_text(encoding="utf-8-sig"))

def q95(xs):
    return sorted(xs)[max(0,math.ceil(len(xs)*.95)-1)]

def window(folder):
    rec=read(folder/"m32_play.json"); assert rec["complete"] and not rec["failures"]
    marks=[s for s in rec["steps"] if s.get("performance_interval","").startswith("battle-")]
    rows=[r for s in marks for r in s["frames"] if r[1]>0 and r[2]]
    assert len(rows)>=12 and marks
    return {"formation_count":rec["ready"]["deployed"], "combat_guard_counts":sorted(set(s["guards"] for s in marks)), "signature":[rec["ready"][k] for k in ("sample","source","scenery","size","seed_actual","waves","deployed","stress","band","clock")]+[[s.get("check") for s in rec["steps"] if s.get("ok") and s.get("check","").startswith("one real purchase ")]],"gpu":marks[0]["gpu"], "advancing":len(rows),"advance_p95":q95([r[3] for r in rows]),"total_p95":q95([r[3] for s in marks for r in s["frames"] if r[1]]),"fx_peak":max(r[4] for r in rows),"shots_peak":max(r[5] for r in rows)}

def benchmark(folder):
    rec=read(folder/"late-pressure.json"); main=read(folder/"m3_play.json");assert main["complete"] and not main["failures"]
    timing=rec["combat"]; cond=rec["conditions"]
    assert cond["captures_in_timed_window"]==0 and cond["optimized"] and cond["timing"] and timing["tick_advancing_live_frames"]>40
    return {"advance_p95":timing["advance_frame_p95_ms"],"total_p95":timing["p95_ms"],"advancing":timing["tick_advancing_live_frames"],"tick_cpu_p95_us":rec["model_tick"]["p95_us"],"gpu":cond["gpu"],"formation_count":rec["measured_roster"], "signature":[cond["viewport"],cond["gpu"],rec["active_queue_digest"],rec["open_formation"],rec["measured_roster"],rec["style"],timing["wave"]],"m3c_paint":main["ready"].get("m3c_paint",{})}

def delta(a,b):return round((b/a-1)*100,2)
def compare(left,right):
    old,new=Path(left),Path(right)
    check=benchmark if (old/"late-pressure.json").is_file() else window
    a,b=check(old),check(new)
    if a["signature"]!=b["signature"] or a["gpu"]!=b["gpu"]:raise ValueError("incomparable composition, map, queue, or hardware")
    if check==benchmark and not b["m3c_paint"].get("loads",0):raise ValueError("S3 V2 benchmark did not use V2 textures")
    for r in [a,b]:r.pop("signature",None)
    return {"before":a,"after":b,"delta_advance_pct":delta(a["advance_p95"],b["advance_p95"]),"delta_whole_pct":delta(a["total_p95"],b["total_p95"]),"before_raw":str(old),"after_raw":str(new)}
if __name__=="__main__":
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("before");parser.add_argument("after");args=parser.parse_args()
    print(json.dumps(compare(args.before,args.after),indent=2,ensure_ascii=False))
