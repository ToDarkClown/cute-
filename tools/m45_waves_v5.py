"""V5 controlled Q14-C experiment: preserve every direct spawn and wave window.
Swap complete actor payloads across existing physical slots; only accept a
spacing-checked queue. All other wave types retain their own V4 blueprint.
"""
from copy import deepcopy
from itertools import combinations, permutations
from m45_effective import _fixed_entrance_capacity
from m45_waves_v4 import _ensure_ref_enemies
from m45_wave_capacity import paths

HOT = "chestnut_slinger"
def space_burners(candidate, waves, reference):
    pp = paths(candidate["route"])
    ref = _ensure_ref_enemies(reference)
    proof = []
    for w in waves:
        rows = w["spawns"]
        ids = [i for i,r in enumerate(rows) if r["enemy"] == HOT]
        if len(ids) < 2: continue
        if len(ids) != 2: raise ValueError("Q14-C burner blueprint changed; review spacing")
        def score(a,b):
            left,right = sorted([rows[a],rows[b]],key=lambda z:z["at_tick"])
            start,tail = rows[0]["at_tick"],rows[-1]["at_tick"]
            # Leave at least the first quarter of the wave for a normal response.
            before = left["at_tick"]-start
            delta = right["at_tick"]-left["at_tick"]
            return (min(1,before/max(1,(tail-start)*.20)), int(left["lane"]!=right["lane"]),delta,
                    int(right["at_tick"]>start+.78*(tail-start)),before)
        initial=score(*ids); chosen=None
        pairs=sorted(combinations(range(len(rows)),2),key=lambda ab:score(*ab),reverse=True)
        for ab in pairs:
            if score(*ab)<=initial: break
            old=[i for i in ids if i not in ab]; new=[i for i in ab if i not in ids]
            for dest in permutations(new):
                rr=deepcopy(rows)
                for a,b in zip(old,dest):
                    ta,la=rr[a]["at_tick"],rr[a]["lane"];tb,lb=rr[b]["at_tick"],rr[b]["lane"]
                    rr[a],rr[b]=rr[b],rr[a]
                    rr[a].update(at_tick=ta,lane=la);rr[b].update(at_tick=tb,lane=lb)
                trial={**w,"spawns":rr}
                cap=_fixed_entrance_capacity(trial,pp,ref)
                if cap["accepted"] and not cap["same_tick_pairs"] and not cap["severe_ticks"]:
                    chosen=(rr,cap,ab);break
            if chosen: break
        if not chosen: raise ValueError("Q14-C no improved legal burn separation W"+str(w["wave"]))
        rr,cap,ab=chosen
        w.update(spawns=rr,capacity=cap)
        stamp=lambda r:[r["lane"],r["at_tick"]]
        proof.append({"wave":w["wave"],"old":[stamp(rows[i]) for i in ids],"new":[stamp(rr[i]) for i in ab],
                      "tick_gap_before":initial[2],"tick_gap_after":score(*ab)[2],
                      "count":len(rr),"wave_tail_unchanged":rows[-1]["at_tick"]==rr[-1]["at_tick"]})
    return proof
