"""Garden Guard 1-300 ease targets & reproducible source-linked battle audit.

This tool never starts Godot, changes a stage, or awards points for its chapter/number.
Run with python -B tools/audit_s7_campaign_ease.py. Raw trial records provided by the
isolated campaign runner are deliberately required for measured scores. Missing rows
remain unknown; static wave weights are never substituted for gameplay.
"""
from __future__ import annotations
import csv
import hashlib
import json
import math
import statistics as stats
from itertools import pairwise
from pathlib import Path
from probe_s7_campaign_cadence import directory, ROOT, WORLD, pressure, enemy_speeds, lane_lengths

OUT = ROOT / "tmp/checks/campaign-curve-20261220"
BASELINE="baseline-v2"
def formal_replay_label():
    # A final report may use only the independent game's signed current-world report, never a shadow or stale revision.
    final=OUT/"delivery/final-official-300-games.json"
    if not final.is_file():return "await-formal-curve-signature"
    witness=json.loads(final.read_bytes()); current=hashlib.sha256(WORLD.read_bytes()).hexdigest()
    if witness.get("current_world_sha")!=current or witness.get("all_four")!=300 or witness.get("errors") or witness.get("missing"):return "await-formal-curve-signature"
    labels=set()
    for k in witness["changed"]:
        s=witness["rows"][k]
        for v in s["runs"].values():
            pieces=v["batch"].replace(chr(92),"/").split("/")
            assert len(pieces)>=4 and pieces[0].startswith("recheck-v")and pieces[0][9:].isdigit()and pieces[1]=="batches"and v["source_dir"]=="formal-game"
            labels.add(pieces[0])
    if not labels:return "await-formal-curve-signature"
    assert len(labels)==1, "all active modified maps must have matching final-world receipts"
    return labels.pop()
RECHECK=formal_replay_label()
BASELINE_D="baseline-v2-d"
HARNESS="921d976391a0d14d7c87ceb2fb1857d481a80c21cc4a2482d349a802d5a779f7"
ANCHORS = ((1,8.85),(30,8.75),(60,8.5),(100,7.8),(150,7.35),(200,6.9),(240,6.55),(270,6.35),(300,6.15))
def smooth(n):
    for (a,y),(b,z) in pairwise(ANCHORS):
        if n <= b:
            return y + (n-a)*(z-y)/(b-a)
    return ANCHORS[-1][1]
def clamp(x,a=0,b=1): return max(a,min(b,x))
def dig(x): return hashlib.sha256(x).hexdigest()
def dump(p,data): p.write_text(json.dumps(data,ensure_ascii=False,indent=2)+"\n",encoding="utf8")
def write_csv(path,rows):
    keys=list(dict.fromkeys(k for row in rows for k in row))
    with path.open("w",encoding="utf-8-sig",newline="") as f:
        w=csv.DictWriter(f,keys);w.writeheader();w.writerows(rows)
def roles(levels):
    """A rhythm plan, not hidden difficulty multipliers. Tutorial and first exposures are not surprise peaks."""
    firsts={10,15,37,51,101}
    anchors=[int(k[1:]) for k,(_,l,_) in levels.items() if l.get("mechanics",{}).get("boss")]
    fixed=set(anchors)
    # Regular peaks roughly every 5-8 levels, favouring authored advanced/elite
    # layouts; no artificial grind on the eve/aftermath of a milestone.
    options={n for n in range(7,301) if n not in firsts and
             not any(abs(n-a)<=3 for a in fixed) and not levels[f"G{n:03}"][1].get("teach")}
    seq=[2,*sorted(fixed)]
    if seq[-1]!=300:seq+=[301]
    peaks=set(fixed)
    for left,right in pairwise(seq):
        span=right-left
        count=max(0,round(span/6.4)-1)
        last=left
        for i in range(1,count+1):
            center=left+i*span/(count+1)
            combos=[n for n in options if abs(n-center)<=2.9 and n>=last+4 and n<=right-4]
            if not combos: continue
            def rank(n):
                d=levels[f"G{n:03}"][1]
                bonus={"elite":1.5,"advanced":1.1,"standard":0,"easy":-1.5,"boss":1.2}.get(d["difficulty"],0)
                return -abs(center-n)+bonus,-n
            p=max(combos,key=rank);peaks.add(p);last=p
    role={}
    for i in range(1,301):
        role[i]=("tutorial" if i<=3 else "boss_peak" if i in fixed else "peak" if i in peaks
                 else "recovery" if i-1 in peaks else "introduction" if i in firsts else "normal")
    return role
def static_rows(levels,role):
    speeds=enemy_speeds()
    out=[]
    for key,(entry,doc,raw) in levels.items():
        n=int(key[1:]); r=role[n]
        goal=smooth(n)+{"boss_peak":-0.8,"peak":-0.63,"recovery":0.46,"introduction":0.22,"tutorial":0.06}.get(r,0)
        goal=clamp(goal,5.05,9.05)
        paths=lane_lengths(doc)
        w=doc["waves"]
        estimates=[pressure(row['spawns'],paths,speeds)['max_pack'] for row in w]
        out.append(dict(id=key,rev=entry["revision"],sha=dig(raw),mode=doc["goal"],role=r,normal_target=round(goal,2),
                        normal_target_lo=round(max(5.0,goal-.75),2),normal_target_hi=round(min(9.55,goal+.75),2),
                        waves=len(w),foes=sum(len(q["spawns"])for q in w),roads=len(paths),cap=doc["team_cap"],
                        start_food=doc["initial_food"],enemy_hp_multiplier=doc["hp_multiplier"],pack_static_proxy=max(estimates)))
    return out
def won(r): return str(r['phase']).lower() in {'won','win','victory','clear','cleared','success','succeeded','settled_win','complete','completed'}
def score(r):
    """Stage-independent survival margin: weakest vulnerable goal, sustained near-goal threat and roster health.
    Natural zero/normal progression and target data are not inputs. No penalty for using a skill or taking time."""
    phase=str(r["phase"]).lower()
    if not won(r) and phase not in {"lose","loss","failed","defeat","defeated","lost","failure","game_over"}:
        raise ValueError(f"nonterminal phase {phase!r}")
    if not won(r):
        # A failed tested tactic scores zero; stage-level 0 means tested tactics both failed,
        # never a mathematical impossibility claim. Do not promote 90%-complete defeat to 4.9.
        return 0.0
    goal_hp=r.get("goal_hp",[]);goal_max=r.get("goal_hp_max",[])
    if not isinstance(goal_hp,list) or len(goal_hp)!=len(goal_max):raise ValueError("goal denominator mismatch")
    ratios=[clamp(float(r["hp"])/max(1,float(r["hp_max"])))]
    ratios += [clamp(float(x)/max(1,float(y))) for x,y in zip(goal_hp,goal_max)]
    # Include every vulnerable objective; do NOT sum dual basket HP.
    ratio=min(ratios)
    deaths=min(1.0,float(r.get("guard_deaths",0))/3)
    peak=clamp((float(r.get("peak_progress",0))-.64)/.34)
    # Danger duration is a small signal, not decisive: long authored paths can spend
    # more seconds approaching than short ones. Actual objective damage dominates.
    dwell=clamp(float(r.get("danger_ticks",0))/160)
    margin=ratio**.8 * (1 - .26*deaths - .19*peak - .12*dwell)
    return round(5+5*clamp(margin),2)
def id_rows(base,key,styles=('0','1')):
    # Only rows from the verified, correct new-profile fixture; obsolete/dry/in-flight
    # fixtures never count towards a level. Cache the certificates per process.
    if not hasattr(id_rows,"_certs"):id_rows._certs={}
    if base not in id_rows._certs:
        seen={}
        for cert in (base/"batches").glob("*/verified.json"):
            success=json.loads(cert.read_bytes());c=json.loads((cert.parent/'input.json').read_bytes())
            if c.get("harness_sha")!=HARNESS:continue
            for level in success["ids"]:
                for p in c["profiles"].split(","):
                    for s in c["policies"].split(","):seen[level,p,s]=c["level_sha"][level]
        id_rows._certs[base]=seen
    records={}
    for profile in ("A","C","D","E"):
      for trial in styles:
        if (key,profile,trial) not in id_rows._certs[base]:continue
        p=base/"raw"/f"{key}-{profile}-{trial}.json"
        if not p.is_file():continue
        r=json.loads(p.read_bytes())
        prof=str(r["profile"])
        if prof not in {"A","C","D","E"}:continue
        style=str(r["style"])
        if id_rows._certs[base].get((key,prof,style))!=r.get("level_sha"):continue
        if (prof,style) in records:raise ValueError(f"duplicate profile/strategy {p}")
        records[prof,style]=r
    return records
def annotate(source,records):
    dest=dict(source)
    for p in ("C","A","D","E"):
        rows=[r for (prof,_),r in records.items() if prof==p]
        if not rows:continue
        vals=sorted(score(r) for r in rows); wins=sum(won(r) for r in rows)
        dest[p+"_trials"]=len(rows);dest[p+"_wins"]=wins
        # Early unlocks can force nominally distinct policies into the same placements.
        dest[p+"_distinct_lineups"]=len({str([w.get("lineup",[]) for w in r.get("waves",[])]) for r in rows})
        OP=[r['outpost'] for r in rows if r.get('outpost')]
        if OP:dest[p+"_outpost_saved"]=sum(x['hp']>0 for x in OP)
        dest[p+"_guard_attrition"]=round(stats.median(r.get('guard_hp_lost',0)for r in rows),1)
        dest[p+"_danger_seconds"]=round(stats.median(r.get('danger_ticks',0)/20 for r in rows),1)
        dest[p+"_scores"]="/".join(map(str,vals))
        # Do not average defeats into an invented 'scraped a win' score. Separate
        # tactical dependence from ease of the viable solution.
        if len(rows)<2:continue
        dest[p+"_ease"]=round(stats.median([v for v in vals if v>0]),2) if wins else 0
        dest[p+"_sensitivity"]=round(vals[-1]-vals[0],2)
    if "C_ease" in dest:
        c=dest["C_ease"]
        if not dest["C_wins"]:verdict="blocked_both"
        elif dest["C_wins"]==1:verdict="one_tactic_only"
        elif c>source["normal_target_hi"]:verdict="too_easy"
        elif c<source["normal_target_lo"]:verdict="too_hard"
        else:verdict="in_band"
        dest["C_screen"]=verdict
    return dest
def run():
    import argparse
    ap=argparse.ArgumentParser(description=__doc__);ap.add_argument("--pass-name",default="baseline",choices=("baseline","recheck","combined"))
    args=ap.parse_args()
    levels=directory();role=roles(levels);rows=static_rows(levels,role);OUT.mkdir(parents=True,exist_ok=True)
    write_csv(OUT/'curve-targets.csv',rows)
    dump(OUT/'curve-target-policy.json',dict(scope='test design only; not a runtime scaling formula',anchor=list(ANCHORS),world_sha=dig(WORLD.read_bytes()),qualified_harness_sha=HARNESS,peaks=[k for k,v in role.items() if v in ('peak','boss_peak')],recovery=[k for k,v in role.items() if v=="recovery"],stage_count=len(rows),wave_count=sum(r['waves'] for r in rows),profile_A='preceding clearance unlocks, no growth purchases; independent rows are not a natural progression',profile_C='52% of first-clear budget, unlocked purchases via ordinary public interfaces',score_notes='0 = both recorded tactics lost; 5-10 = surviving legal strategy margin; see raw score + wins/tactics separately. Scores are deterministic gameplay proxies, not player opinion or pass probabilities. Static design targets never substitute for observed battle trajectories.'))
    result=[];errors=[]
    for row in rows:
        trialset=id_rows(OUT/(BASELINE if args.pass_name in ("combined","baseline") else RECHECK),row['id'])
        if args.pass_name=='combined':
            trialset.update(id_rows(OUT/RECHECK,row['id']))
        valid={}
        for key,r in trialset.items():
            if r.get('level_sha') and r['level_sha']!=row['sha']:
                errors.append([row['id'],key,'source mismatch']);continue
            try:
                if r.get("error"):raise ValueError(str(r["error"]))
                if r.get("assist"):raise ValueError("assistance forbidden")
                score(r)
            except (ValueError,TypeError,KeyError) as e:
                errors.append([row['id'],key,str(e)]);continue
            valid[key]=r
        result.append(annotate(row,valid))
    write_csv(OUT/f"curve-{args.pass_name}.csv",result)
    summary={}
    for a,b in ((1,60),(61,100),(101,200),(201,240),(241,300)):
        rr=result[a-1:b]; cooked=[r for r in rr if 'C_ease' in r];zero=[r for r in rr if 'A_ease'in r];med=lambda q:round(stats.median(q),2) if q else None
        summary[f"{a:03}-{b:03}"]=dict(coverage=len(cooked),requested=b-a+1,normal_median=med([r['C_ease']for r in cooked]),
          within_target=sum(r["normal_target_lo"]<=r['C_ease']<=r["normal_target_hi"] for r in cooked),
          win_both=sum(r['C_wins']==2 for r in cooked), win_one=sum(r['C_wins']==1 for r in cooked),
          loss_both=sum(r['C_wins']==0 for r in cooked),
          peak_recovery_count=len([r for i,r in enumerate(cooked[:-1]) if "peak" in r["role"] and int(cooked[i+1]["id"][1:])==int(r["id"][1:])+1]),
          peak_recovery_bump=sum(1 for i,r in enumerate(cooked[:-1]) if "peak" in r["role"] and int(cooked[i+1]["id"][1:])==int(r["id"][1:])+1 and cooked[i+1]["C_ease"]>=r["C_ease"]+.3),
          zero_coverage=len(zero),zero_winnable=sum(r['A_wins']>0 for r in zero),zero_unwinnable=sum(r['A_wins']==0 for r in zero),
          hard_median=med([r['C_ease']for r in cooked if 'peak'in r['role']]),recovery_median=med([r['C_ease']for r in cooked if r['role']=='recovery']))
    report=dict(world_sha=dig(WORLD.read_bytes()),pass_name=args.pass_name,windows=summary,invalid_ignored=errors)
    dump(OUT/f"curve-{args.pass_name}-summary.json",report)
    print(json.dumps(report,ensure_ascii=True))
if __name__ == "__main__":run()
