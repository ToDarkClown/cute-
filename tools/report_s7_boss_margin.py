"""Supplementary actual boss progress. Does not backfit 0-10 scores or call a full warehouse easy."""
from audit_s7_campaign_ease import *
def make():
    headings=[];lines=[]
    for key,(_,z,source)in directory().items():
        if not (z.get('mechanics')or{}).get('boss'):continue
        trace=id_rows(OUT/'boss-trace-v2',key); base=id_rows(OUT/BASELINE,key)
        for k,b in trace.items():
            if k not in base or b['level_sha']!=base[k]['level_sha']or b['phase']!=base[k]['phase']or b['combat_ticks']!=base[k]['combat_ticks']or b['growth']['purchases']!=base[k]['growth']['purchases']:continue
            risk=b['survival_detail']; boss=next(iter(b['boss_trace']),None); obs={} if not boss else boss
            lines.append(dict(stage=key,profile=k[0],tactic=k[1],won=b['phase']=='victory',warehouse=b['hp'],original_source=base[k]['level_sha'],boss_outcome=obs.get('outcome','not reached'),
                  boss_hp_at_arrival=obs.get('end_hp'),boss_reached=round(obs.get('max_progress',0),3),final_block_seconds=round(obs.get('blocked_ticks',0)/20,2),
                  last_quarter_seconds=round(obs.get('time_past_75_ticks',0)/20,2),remaining_possible_blockers=','.join(str(p) for p in obs.get('remaining_reachable_live_blockers',[])),
                  min_guard_fraction=round(risk['min_alive_guard_fraction'],3),guards_below_quarter=len(risk['guard_ids_below_quarter']),aid_casts=risk['aid_casts']))
    folder=OUT/'delivery';folder.mkdir(exist_ok=True);write_csv(folder/'boss-actual-margin.csv',lines)
    print(str(len(lines))+' matched whole-level boss traces distinguish actual defeat point, blocker reserve and fragile roster.')
if __name__=='__main__':make()
