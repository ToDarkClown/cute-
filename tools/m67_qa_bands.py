"""Read an exact model/packet aggregate, no simulation or claims of human difficulty.
Emits profile, same-policy paired sweeps and naturally observed spending by band."""
import argparse,collections,json,statistics
from pathlib import Path
from run_m67_qa import BASE,read
def summarize(d):
    out={}
    for title,low,high in (("G001-010",1,10),("G011-050",11,50),("G051-100",51,100),("G101-150",101,150),("G151-200",151,200),("G201-250",201,250),("G251-300",251,300)):
        bounds=list(range(low,high+1));stage=[(f"G{i:03d}",d.get("levels",{}).get(f"G{i:03d}",{}).get("profiles",{})) for i in bounds]
        metrics={}
        def primary(rows):
            # One primary policy per growth level; supplementary attempts are NOT
            # improvement of an identical policy and must not be used in pairs.
            for a in rows.get("attempts",[]):
                if not a.get("errors") and not str(a.get("profile","")).startswith("supplement") and a.get("outcome") in ("victory","defeat"):return a
        for p in ("A","C","D"):
            attempts=[(g,primary(row.get(p,{}))) for g,row in stage];real=[(g,a) for g,a in attempts if a];w=[z for g,z in real if z["outcome"]=="victory"]
            def med(k,rows=w):
                vals=[x[k] for x in rows if isinstance(x.get(k), (int,float)) and x[k]>=0]
                return statistics.median(vals) if vals else None
            metrics[p]={"required_maps":len(bounds),"primary_maps":len(real),"primary_victories":len(w),"primary_defeats":len(real)-len(w),"not_visited":len(bounds)-len(real),"winning_hp_median":med("hp"),
                     "primary_winning_ticks_median":med("battle_ticks"),"all_runs_with_paid_E1":sum(int(x.get("e1_count") or 0)>0 for _,x in real),"all_runs_with_paid_E2":sum(int(x.get("e2_count") or 0)>0 for _,x in real),"first_E1_wave_median_when_seen":med("e1_first_wave",[x for _,x in real if int(x.get("e1_count") or 0)>0]),"first_E2_wave_median_when_seen":med("e2_first_wave",[x for _,x in real if int(x.get("e2_count") or 0)>0])}
        paired=collections.Counter();discordance=[]
        for g,row in stage:
            rs=[primary(row.get(p,{})) for p in ("A","C","D")]
            if not all(rs) or len({x["profile"] for x in rs})!=1:continue
            bits="".join("W" if x["outcome"]=="victory" else "L" for x in rs);paired[bits]+=1
            if bits in ("WLW","WLL","WWL","LWL"):discordance.append(g)
        # A/D comparison does not require a C terminal and so cannot be hidden
        # by an independently retained mixed normal-budget case. "Same" means
        # same decision policy, not identical actions or money after progression.
        ad=collections.Counter();ad_inverse=[];ad_spells={}
        for g,row in stage:
            a,dhi=primary(row.get("A",{})),primary(row.get("D",{}))
            if not a or not dhi or a["profile"]!=dhi["profile"]:continue
            key="".join("W" if x["outcome"]=="victory" else "L" for x in (a,dhi))
            ad[key]+=1
            if key=="WL":
                ad_inverse.append(g);ad_spells[g]={"policy":a["profile"],"A":{k:a.get(k) for k in ("hp","waves_cleared","proof")},"D":{k:dhi.get(k) for k in ("hp","waves_cleared","proof")}}
        out[title]={"same_policy_ACD_paired_maps":sum(paired.values()),"paired_outcome_A_C_D":dict(paired),"nonmonotone_same_policy_maps":discordance,"profiles":metrics,"same_policy_AD_paired_maps":sum(ad.values()),"paired_outcome_A_D":dict(ad),"AD_zero_won_high_lost":ad_inverse,"AD_counterexamples":ad_spells}
    return {"schema":"m67.qa-bands/1","model_build":d["model_build"],"scope":"same-policy automated C/A/D. Not a player pass rate, not an intrinsic difficulty score. Later legal alternatives and human play separate. Never lower a level because just one policy loses.","bands":out}
def main():
    a=argparse.ArgumentParser();a.add_argument("aggregate",nargs="?",type=Path);a.add_argument("--out",action="store_true");opt=a.parse_args()
    f=opt.aggregate or max(BASE.glob("actual-summary-*.json"),key=lambda p:p.stat().st_mtime_ns);r=summarize(read(f));r["input"]=str(f.relative_to(BASE.parent) if f.is_relative_to(BASE.parent) else f)
    if opt.out:
        target=BASE/f.name.replace("actual-summary-","growth-bands-");target.write_text(json.dumps(r,ensure_ascii=False,indent=1),"utf8");print(target)
    else:print(json.dumps(r,ensure_ascii=False,indent=1))
if __name__=="__main__":main()