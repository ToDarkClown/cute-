"""Read-only 300-level census and two *unapplied* density sketches; never writes a level."""
from collections import Counter
from pathlib import Path
import json
from math import floor
import argparse
import datetime

ROOT = Path(__file__).resolve().parents[1]
THROW = "shell_thrower"
EMBER = "chestnut_slinger"
def census(levels):
    group = []
    for decade in range(30):
        rows = levels[10*decade:10*decade+10]
        totals = {}
        waves = [w for row in rows for w in row["waves"]]
        for kind in [THROW, EMBER]:
            values = [w.count(kind) for w in waves]
            totals[kind] = {"total":sum(values),"waves":sum(v>0 for v in values),
                "levels":sum(any(kind in w for w in r["waves"]) for r in rows),
                "multiple":sum(v>1 for v in values),"per_wave":round(sum(values)/len(waves),3)}
        totals.update({"range":f'{rows[0]["id"]}–{rows[-1]["id"]}',"all_waves":len(waves),
                       "quiet":sum(not set(w) & {THROW, EMBER} for w in waves)})
        group.append(totals)
    return group

def ranked_options(rows, kind):
    options=[]
    for r in rows:
        n=int(r["id"][1:]);waves=r["waves"];defs=r["source"]["waves"]
        if n <= (21 if kind==EMBER else 4):continue
        for i,(wave,w) in enumerate(zip(waves,defs)):
            if i==0 or i==r["rest"] or w.get("profile")=="recovery" or w.get("counterraid"):continue
            if any(s.get("boss") or s.get("elite") or s.get("counterraid_group") or s.get("ambush_progress") is not None for s in w["spawns"]):continue
            if len(wave)<3 or wave.count(kind)>=2 or not any(t in ["slime","armadillo","shell_slime"] for t in wave):continue
            # Prefer a second thrower in an already telegraphed encounter or a
            # separate ember lesson. Never generate 3 ranged units into one wave.
            if sum(t in (THROW,EMBER) for t in wave)>=2:continue
            desired=int(wave.count(kind)==1) if kind==THROW else int(THROW not in wave and EMBER not in wave)
            score=(desired,int(r["source"].get("goal")=="survive"),int(w.get("formation") in ["armor","support"]),int(4<=len(wave)<=15))
            options.append((score,n,i))
    return sorted(options,key=lambda o:(tuple(-v for v in o[0]),o[1],o[2]))

def propose(source, fraction):
    import copy
    rows=copy.deepcopy(source);moves=[]
    orig=sum(ws.count(THROW) for r in rows for ws in r["waves"])
    target=floor(orig*fraction+.5)
    for d in range(2,30):
        sub=rows[10*d:10*d+10]
        existing={r["id"] for r in sub if any(EMBER in w for w in r["waves"])}
        # Pulse between 3 and 5 sightings per ten rather than identical density.
        want=[3,4,5,4][(d-2)%4]
        for _,n,i in ranked_options(sub,EMBER):
            r=rows[n-1];id_=r["id"]
            if len(existing)>=want:break
            if id_ in existing:continue
            r["waves"][i].append(EMBER);existing.add(id_);moves.append([id_,i+1,EMBER])
    # Stratify thrower additions over 10-map blocks proportional to native encounters;
    # don't spend the entire global target in the first eligible chapters.
    options=[ranked_options(rows[10*d:10*d+10],THROW) for d in range(30)]
    used=Counter();use_lvl=Counter();used_wave=set()
    native=[sum(w.count(THROW) for r in source[10*d:10*d+10] for w in r["waves"]) for d in range(30)]
    for _ in range(target):
        best=None
        for d,opts in enumerate(options):
            if not opts or not native[d]:continue
            valid=[o for o in opts if (o[1],o[2]) not in used_wave and use_lvl[o[1]]<2]
            if not valid:continue
            o=min(valid,key=lambda x:(use_lvl[x[1]],tuple(-v for v in x[0]),x[1],x[2]))
            score=(used[d]/native[d],use_lvl[o[1]],tuple(-v for v in o[0]),d)
            if best is None or score<best[0]:best=(score,d,o)
        if best is None:break
        _,d,(_,n,i)=best
        rows[n-1]["waves"][i].append(THROW);used[d]+=1;use_lvl[n]+=1;used_wave.add((n,i));moves.append([rows[n-1]["id"],i+1,THROW])
    return {"requested_shell_increment":target,"actual_shell_increment":sum(used.values()),"per_decade":census(rows),
            "placement_sketch":moves,"note":"IDs and waves are proposal slots, not new authored spawns. Lane, release time and equal-count replacements require playtest."}

def main():
    ap=argparse.ArgumentParser();ap.add_argument("--save-evidence",action="store_true");args=ap.parse_args()
    index=json.loads((ROOT/"game/data/campaign_s7/world.json").read_bytes())
    levels=[]
    for region in index["regions"]:
        for c in region["chapters"]:
            for e in c["levels"]:
                p=ROOT/"game"/e["path"].removeprefix("res://")
                data=json.loads(p.read_bytes())
                waves=[[s["enemy"] for s in w["spawns"]] for w in data["waves"]]
                rest=min(range(1,len(waves)),key=lambda i:(bool(set(waves[i])&{THROW,EMBER}),len(waves[i]),i))
                levels.append({"id":e["id"],"waves":waves,"source":data,"rest":rest})
    assert len(levels)==300 and len({r["id"] for r in levels})==300
    result={"applied":False,"native":census(levels),"plus50":propose(levels,.5),"plus80":propose(levels,.8)}
    # Orthogonal sensitivity: one later wave gets a second chestnut in some
    # already-covered stages. Keep the 112-unit low-dose comparison untouched.
    import copy
    two=copy.deepcopy(levels)
    for id_,w,kind in result["plus50"]["placement_sketch"]:
        two[int(id_[1:])-1]["waves"][w-1].append(kind)
    extra=[]
    for d in range(10,30,2):
        sub=two[10*d:10*d+10]
        for _,n,i in ranked_options(sub,EMBER):
            w=two[n-1]["waves"][i]
            if w.count(EMBER)==1 and THROW not in w:
                w.append(EMBER);extra.append([two[n-1]["id"],i+1,EMBER]);break
    result["optional_ember_pair"]={"requires_prior":"plus50","placement_sketch":extra,"per_decade":census(two),
                                   "note":"Separate downstream dose test; same stages, two timed opponents rather than silent simultaneous targeting."}
    for key in ["native","plus50","plus80","optional_ember_pair"]:
        grid=result[key] if key=="native" else result[key]["per_decade"]
        print(key,{k:sum(d[k]["total"] for d in grid) for k in [THROW,EMBER]},"quiet waves",sum(d["quiet"] for d in grid))
    if args.save_evidence:
        out=ROOT/"tmp/checks"/("t10-ranged-proposal-"+datetime.datetime.now().strftime("%Y%m%d-%H%M%S-%f"))
        out.mkdir(parents=True)
        (out/"decade-comparison.json").write_text(json.dumps(result,ensure_ascii=False,indent=1),encoding="utf-8")
        print(out)
if __name__=="__main__":main()
