"""Read back final M67 packets, compare to deterministic re-production and authentic
G identities; offline audit only. Never labels a win, touches a save or starts Godot."""
from collections import Counter
from hashlib import sha256
from pathlib import Path
import argparse, json
from m45_contract import canonical,digest,ROOT
from m67_freeze import read,OUT,MID,EVIDENCE,freeze,verify_m67,replace_new
from m67_growth import produce,registry
from m67_reference import original,recruits,boss_for

def audit(redo=True):
    fn=lambda n:f"G{n:03d}"
    packets=read(OUT/"index.json")
    assert sorted(packets["files"])==[fn(n) for n in range(1,301)] and packets["size"]==300
    ledger=read(ROOT/"game/tests/m67_growth.json")
    if redo:assert ledger==produce(), "growth re-production differs"
    reg=registry();payouts=ledger["payouts"]
    allrows=[];types=Counter();stages=Counter();peractor=Counter();wavefamilies=Counter()
    waves=total=eligible=raid_n=escort_n=shots=repeatids=direct_min=0
    min_direct=1000000;max_direct=0;countsigs=set();sigs=set();authored_boss=derived_boss=0
    amber=[];nodes=[];parts=[];rad=[]
    for n in range(1,301):
        g=fn(n);p=OUT/packets["files"][g];c=read(p);verify_m67(c)
        assert c["id"]==g and c["candidate_id"]==packets["briefs"][g]["candidate_id"]
        if redo:assert canonical(freeze(MID/p.name))==p.read_bytes(),g+" readback != regenerated"
        base=original(g);ws=c["wave"]["waves"];kind=c["goal"]["kind"];special=c["goal"].get("special",{});types[kind]+=1;stages[c['brief']['difficulty']]+=1
        assert c["wave"]["source_digest"]==digest(base["waves"]) and not c["wave"]["roster_scaled"]
        steps=c["route"]["lengths"];counts=[];composition=[];after_nest=[];formed=[]
        if n<=3:assert len(ws)==2
        elif kind not in ("escort","boss","sluice"):
            lo,hi=(3,4) if n<=30 else (4,5) if n<=100 else (5,6) if n<=200 else (6,8)
            assert lo<=len(ws)<=hi,(g,"wave count")
        early_lo=(2,5,8)[n-1] if n<=3 else 15
        early_hi=(5,8,12)[n-1] if n<=3 else 999999
        for wi,w in enumerate(ws):
            rows=w["spawns"];cap=w["capacity"];k=len(rows)
            assert early_lo<=k<=early_hi and w["wave"]==wi+1 and w["effective_tail_tick"]==max(r["at_tick"] for r in rows)
            original_floor=len(base["waves"][min(wi,len(base["waves"])-1)]["spawns"])
            if n>3:assert k>=original_floor,(g,wi,k,original_floor)
            assert cap["same_tick_pairs"]==0 and cap["severe_ticks"]==0 and cap["accepted"],(g,wi,"capacity")
            mouths=set(); m=lambda r:c["route"]["expanded"][r["lane"]][0]
            shots_template={tuple(sorted((k,r[k]) for k in ("throw_damage","throw_armor") if k in r)) for ow in base["waves"] for r in ow["spawns"] if r["enemy"]=="shell_thrower"}
            for r in rows:
                assert 0<=r["lane"]<len(steps)
                if "ambush_progress" not in r:
                    v=(tuple(m(r)),r["at_tick"]);assert v not in mouths,(g,wi,v);mouths.add(v)
                if r["enemy"]=="shell_thrower":
                    assert 1<=r["throw_damage"]<=40 and tuple(sorted((k,r[k]) for k in ("throw_damage","throw_armor") if k in r)) in shots_template;shots+=1
            if kind=="counterraid" and wi==1:
                assert len(w["branches"])==2
                for marker,br in w["branches"].items():
                    assert br==[r for r in rows if r.get("counterraid_group")!=marker] and len(br)==k-2 and len(br)>=15
                    after_nest.append(len(br));raid_n+=1
            if k and n>=4:min_direct=min(min_direct,k);max_direct=max(max_direct,k)
            counts.append(k);comp=Counter(r["enemy"] for r in rows);peractor.update(comp);composition.append(sorted(comp.items()));wavefamilies[w["family"]]+=1
            waves+=1;total+=k
        countsigs.add(digest(counts));sigs.add(digest(composition))
        if kind=="boss":
            a=[(wi+1,r) for wi,w in enumerate(ws) for r in w["spawns"] if r.get("boss")]
            assert len(a)==1;wi,r=a[0];b=special["boss"];orig=boss_for(g)
            from m67_boss_spacing import effective_native_boss_config
            expected_b=effective_native_boss_config(g,orig)
            assert orig["id"]==b["id"] and expected_b["hp"]==b["hp"] and orig["enemy"]==r["enemy"]
            assert wi==special["boss_wave"]<special["cleanup_wave"]==len(ws) and 33<=steps[r["lane"]]<=37
            from m67_boss_spacing import witness
            from m67_reference import reference_for
            from m45_wave_capacity import paths
            bcap=witness(ws[wi-1],special,reference_for(g,goal="boss"),paths(c["route"]))
            assert bcap["accepted"] and bcap["same_tick_pairs"]==bcap["severe_ticks"]==0
            assert any(e.get("type")=="boss_entry" and e["wave"]==wi and e["tick"]==r["at_tick"] and e["lane"]==r["lane"] for e in special["events"])
            if b["id"]=="lantern_warden":assert b["hp"]==944 and b["speed_multiplier"]==.6
            if orig["origin"]=="formal_identity":authored_boss+=1
            else:derived_boss+=1
            nodes.append([g,b["id"],b["hp"],b["speed_multiplier"],steps[r["lane"]],wi,len(ws),orig["origin"]])
        if kind=="escort":
            assert len(ws)==7 and 32<=steps[0]<=40 and len(special["stations"])==4
            assert [b["mode"] for b in special["wave_plan"]]==["drive","hold","drive","hold","drive","hold","drive"]
            for a in special["ambushes"]:
                rr=ws[a["wave"]-1]["spawns"][a["spawn_index"]]
                assert rr["cart_hunter"] and rr["at_tick"]==a["at_tick"] and rr["ambush_progress"]==a["progress"]
                assert a["tier"]==0 and a["at_tick"]-a["warning_tick"]==60 and 224<=a["clearance_px"]<=336 and a["world_clearance_min_warn_window_px"]>=168 and a["unintervened_hit_seconds"]>=2 and a["defender_feet_between"],(g,a)
                escort_n+=1;rad.append([g,a["wave"],a["world_clearance_min_warn_window_px"],a["unintervened_hit_seconds"]])
        gr=ledger["maps"][g];assert gr["unlocked"]==c["brief"]["unlocked"]==recruits(g)
        assert gr["base_food"]==base["initial_food"] and gr["prior_clear_count"]==n-1
        hashes={}
        for mode,share in (("A",0),("C",52),("D",80)):
            r=gr["levels"][mode]; assert r["income"]==sum(payouts[:n-1]) and r["budget"]==(ledger["opening"]+r["income"])*share//100
            assert r["spent"]==sum(s["cost"] for s in r["purchases"])<=r["budget"] and r["remaining"]==ledger["opening"]+r["income"]-r["spent"] and (mode!="A" or not r["ranks"])
            assert r["growth_id"]==digest({k:v for k,v in r.items() if k!="growth_id"})
            ranks={};spend=0
            for it in r["purchases"]:
                node=reg[it["id"]];rank=it["rank"];step=node["levels"][rank-1];prev=it["after"]
                assert ranks.get(it["id"],0)==rank-1 and it["cost"]==step["cost"] and prev<n
                assert not it["gate"] or int(it["gate"][1:])<=prev
                assert not node["parent"] or node["parent"] in ranks
                spend+=it["cost"];assert spend<=(ledger["opening"]+sum(payouts[:prev]))*share//100
                ranks[it["id"]]=rank
            assert r["ranks"]==ranks;hashes[mode]=r["growth_id"]
        parts.append({"gid":g,"cid":c["candidate_id"],"wave_signature":digest(c["wave"]),"growth":hashes,"actual_counts":counts,"minimum_after_raid":min(after_nest,default=None),"composition_signature":digest(composition),"native_test":"not asserted by this offline tool"})
    assert (authored_boss,derived_boss)==(8,6)
    return {"schema":"m67.wave-ledger-audit/1.1","scope":"offline signed packets; no Godot or user-play success inferred","frozen_count":len(parts),"reproduced_all_in_memory":redo,"growth_receipts_checked":3*len(parts),"waves":waves,"direct":total,"min_direct_from_G004":min_direct,"max_direct":max_direct,"distinct_composition_sequences":len(sigs),"distinct_count_sequences":len(countsigs),"counterraid_choice_rows":raid_n,"escort_ambushes_strict":escort_n,"min_escort_world_clearance":min(x[2] for x in rad),"min_escort_contact_seconds":min(x[3] for x in rad),"native_shell_loadouts":shots,"enemies":dict(peractor),"families":dict(wavefamilies),"mechanisms":dict(types),"difficulty_intent":dict(stages),"bosses":nodes,"maps":parts}
if __name__=="__main__":
    p=argparse.ArgumentParser();p.add_argument("--readback-only",action="store_true");a=p.parse_args()
    d=audit(not a.readback_only);EVIDENCE.mkdir(exist_ok=True,parents=True)
    out=EVIDENCE/("full-final-audit.json" if not a.readback_only else "check-final-audit.json")
    blob=canonical(d)
    if out.is_file() and out.read_bytes()!=blob:
        history=EVIDENCE/"audit-history";history.mkdir(exist_ok=True)
        previous=out.read_bytes();old=history/(out.stem+"-"+sha256(previous).hexdigest()[:18]+".json")
        if not old.exists():old.write_bytes(previous)
    replace_new(out,blob);print(json.dumps({k:v for k,v in d.items() if k not in ("maps","bosses","enemies")},ensure_ascii=False))
