"""M6/M7 deterministic, geometry-aware native spawn queues. No gameplay roster input."""
from copy import deepcopy
from collections import Counter
from random import Random
from math import ceil
from statistics import median
from m67_reference import original,reference_for,number,boss_for
from m45_contract import digest
from m45_wave_capacity import paths, shape, cell, idx_data, near, TILE
from m45_effective import _fixed_entrance_capacity
FAMILIES={
 "swarm":("清群爽潮",["slime","slime","slime","sprout_slime","sprout_slime","wind_hare"]),
 "rush":("高速突破",["slime","armadillo","armadillo","roller","wind_hare"]),
 "shell_fire":("果壳远投",["slime","armadillo","shell_slime","shell_thrower"]),
 "ember_fire":("火栗错峰",["slime","armadillo","sprout_slime","chestnut_slinger"]),
 "burrow":("掘地绕后",["slime","armadillo","burrow_mole","burrow_mole","wind_hare"]),
 "armor":("重甲慢推",["slime","armadillo","shell_slime","shell_slime","brass_beetle"]),
 "aid":("支援混编",["slime","armadillo","shell_slime","clover_medic","herb_snail","wind_hare"]),
 "lanes":("多口轮攻",["slime","armadillo","roller","wind_hare","shell_slime"]),
 "cross":("交错怪潮",["slime","armadillo","sprout_slime","shell_slime","burrow_mole","shell_thrower","chestnut_slinger"]),
 "mission":("目标护卫",["slime","armadillo","wind_hare","roller","clover_medic"]),
 "boss_phase":("首领阶段",["slime","armadillo","shell_slime","clover_medic","sprout_slime"]),
 "cleanup":("决战清尾",["slime","sprout_slime","armadillo","roller","wind_hare"]),
}
FIRST={"slime":1,"armadillo":2,"wind_hare":4,"shell_thrower":5,"roller":12,"sprout_slime":16,"clover_medic":16,"shell_slime":11,"burrow_mole":22,"herb_snail":27,"frost_moth":35,"brass_beetle":44,"chestnut_slinger":14}
def stage(n):return "early" if n<=80 else "mid" if n<=180 else "late"
def difficulty(n,kind="normal",source=None):
    if n<=3:return "teaching"
    if kind=="boss":return "boss"
    if source in ("Q20-A","Q20-B","Q20-C","Q17-C","Q30-A"):return "manual_challenge"
    # Variable peak slot within each five-stage segment; never adjacent across boundary.
    slot=(n-1)%5; peak=(2,3,1,3,2,1)[((n-1)//5)%6]
    return "challenge" if slot==peak else "relief" if slot==(peak+1)%5 else "tactical" if (slot+1)%5==peak else "normal"
def wave_count(n,kind,orig):
    if n<=3:return len(orig)
    if kind=="escort":return 7
    if kind=="boss":return 7 if n>=100 else 6
    if kind=="sluice":return max(4,min(8,len(orig)))
    # Preserve larger authored wave structures within the stage recommendations,
    # except early tutorial/special modes whose event schedules are explicit.
    if n<=30:return max(3,min(4,len(orig)))
    if n<=100:return max(4,min(5,len(orig)))
    if n<=200:return max(5,min(6,len(orig)))
    return max(6,min(8,len(orig)+int(n>=245 and n%3==0)))
def allowed(n,kind):
    return [a for a,x in FIRST.items() if n>=x and not(kind in ("sluice","dual") and a=="burrow_mole" and kind=="sluice")]
def family(n,wi,wn,kind,peak):
    if kind=="boss" and wi==wn-1:return "boss_phase"
    if kind=="boss" and wi==wn:return "cleanup"
    if kind=="escort" and wi in (2,4,6):return "mission"
    if kind in ("counterraid","dual","sluice") and wi==2:return "lanes"
    pool=["swarm","rush","lanes"] if n<14 else ["swarm","rush","shell_fire","ember_fire","armor","aid","lanes"] if n<25 else ["swarm","rush","shell_fire","ember_fire","burrow","armor","aid","lanes","cross"]
    if peak=="relief" and wi in (1,wn):return "swarm"
    return pool[(n*7 + (n//7)*3 + (wi-1)*(2+n%3))%len(pool)]
def _pick_composition(n,wi,wn,total,fam,kind,rng):
    permitted=set(allowed(n,kind))
    p=[a for a in FAMILIES[fam][1] if a in permitted]
    if not p:p=["slime"]
    # Modest ranged density on early first waves; no all-remote pressure. Dedicated
    # ranged waves become meaningfully different in mid/late game.
    forced=[]
    if n>=5 and (wi>=2 or n>=24):
        if fam=="shell_fire":forced=["shell_thrower"]*(1+int(n>=85)+int(n>=201 and wi>=3))
        elif fam=="ember_fire" and n>=14:forced=["chestnut_slinger"]*(1+int(n>=120 and wi>=3))
        elif fam in ("cross","boss_phase") and n>=30:
            forced=["shell_thrower"]+["chestnut_slinger"]*(1+int(n>=180 and wi>=3))
        elif wi==wn and fam!="swarm":forced=["shell_thrower" if (n+wi)%2 or n<14 else "chestnut_slinger"]
    if fam=="burrow" and n>=22:forced+=["burrow_mole"]*(1+int(n>=110 and wi>2))
    if fam=="aid" and n>=16:forced+=["clover_medic"]
    if fam=="armor" and n>=11:forced+=["shell_slime"]*(1+int(n>=120))
    maxremote=1 if n<55 else 2 if wi<=2 or n<120 else 3 if n<220 else 4
    maxburrow=1 if n<45 else 2 if n<130 else 3
    nonremote=[a for a in p if a not in ("shell_thrower","chestnut_slinger")]
    rows=list(forced[:total]);ct=Counter(rows)
    while len(rows)<total:
        options=[a for a in nonremote if not(a=="burrow_mole" and ct[a]>=maxburrow) and not(a=="clover_medic" and ct[a]>=2) and not(n<=30 and a=="shell_slime" and ct[a]>=2)]
        # First month is approachable even without talents/early gun: mostly ordinary,
        # staggered groups instead of a huge wall of armor/heal.
        if n<=30 and len(rows)<total*.6:options+=["slime"]*4
        a=rng.choice(options or ["slime"]);rows.append(a);ct[a]+=1
    assert sum(ct[a] for a in ("shell_thrower","chestnut_slinger"))<=max(maxremote,len(forced))
    # Start with a visible leading cohort; distribute forced support into later windows.
    rng.shuffle(rows)
    lead=next((i for i,a in enumerate(rows) if a=="slime"),0);rows[0],rows[lead]=rows[lead],rows[0]
    return rows
def shell_loadouts(orig,wi):
    # Use the nearest authored wave of the same G for the mandatory native throw
    # attack and its optional armor affix. Never import a generic Q late-game gun.
    for oi in sorted(range(len(orig)),key=lambda i:(abs(i+1-wi),i)):
        active=[{k:r[k] for k in ("throw_damage","throw_armor") if k in r} for r in orig[oi]["spawns"] if r["enemy"]=="shell_thrower"]
        if active:
            if not all(1<=r.get("throw_damage",0)<=40 and 0<=r.get("throw_armor",0)<=50 for r in active):raise ValueError("M67_SOURCE_THROW_CONFIG")
            return active
    raise ValueError("M67_NO_LEGAL_SHELL_LOADOUT")

def _spaced(rows,pp,ref,n,wi,kind):
    ss=[shape(l) for l in pp];seen={};actual=[]
    for k,row in enumerate(rows):
        r=dict(row);lane=int(r["lane"]);port=cell(pp[lane][0]);at=int(r.get("at_tick",0))
        if "ambush_progress" in r:actual.append(r);continue
        # Explicit per-mouth spacing, independent of unit count; allow different
        # mouths simultaneously. Use exact observed actor speeds/foot widths.
        s=idx_data(ref,lane,r,ss)
        earlier=seen.setdefault(port,[])
        gap=46 if n<=3 else 32 if n<=10 else 22 if n<=30 else 16 if n<=100 else 13
        if r["enemy"] in ("shell_thrower","chestnut_slinger"):gap=max(gap,30)
        if earlier:at=max(at,earlier[-1][0]+gap)
        # Preserve same-mouth order and the role beat, not an obsolete Q timetable.
        while any(at==tick or near(lead,s,at-tick)[0] for tick,old,lead in earlier):
            at+=1
        r["at_tick"]=at;earlier.append((at,r,s));actual.append(r)
    actual.sort(key=lambda r:r["at_tick"])
    return actual
def _gate_schedule(sp,ws,pp,ref):
    lens=sp["prime_inlet_lengths"]; schedule=[];audit=[]
    for w in ws:
        i=w["wave"]; opened=(i-1)%2; row={"open":opened}
        if i>=2 and i%2==0:
            arrivals=sorted(r["at_tick"]+ceil(lens[r["lane"]]*TILE/(ref["enemies"][r["enemy"]]["speed"]*ref["step"])) for r in w["spawns"])
            t=int(median(arrivals))
            if 100<=t<=1600 and sum(v<t for v in arrivals)>=3 and sum(v>=t for v in arrivals)>=3:
                row.update(switch_tick=t,then=1-opened);audit.append({"wave":i,"switch_tick":t,"nominal_crossings_before":sum(v<t for v in arrivals),"nominal_crossings_after":sum(v>=t for v in arrivals)})
        schedule.append(row)
    if not audit:raise ValueError("M67_GATE_SWITCH_NO_WINDOW")
    sp["schedule"]=schedule;sp["switch_audit"]=audit
    sp["events"]=[dict(id="gate-wave-"+str(i+1),type="auto_sluice",label="自动水闸",wave=i+1,tick=0,**r) for i,r in enumerate(schedule)]
def compose(candidate,ref=None):
    """Mutates candidate.goal.special event schedule in-place; returns standard M45 wave packet."""
    b=candidate["brief"];n=number(candidate["id"]);o=original(n)
    g=candidate["goal"];sp=g.get("special",{});kind=sp.get("kind",g["kind"]);kind=kind if kind!="guard" else "normal"
    ref=ref or reference_for(n,goal=kind);pp=paths(candidate["route"]); lanes=list(range(len(pp))) if kind!="sluice" else [0,1]
    orig=o["waves"];wn=wave_count(n,kind,orig);peak=b.get("difficulty",difficulty(n,kind,b.get("q_source")))
    if peak not in ("teaching","boss","manual_challenge","challenge","relief","tactical","normal"):peak=difficulty(n,kind,b.get("q_source"))
    b["difficulty"]=peak;b["growth_stage"]=stage(n)
    if kind=="boss":
        boss=boss_for(n)
        if boss is None:raise ValueError("M67 missing boss identity")
        possible=[i for i,l in enumerate(pp) if 33<=len(l)-1<=37]
        if not possible:raise ValueError("M67 boss no 33-37 main lane")
        boss_lane=min(possible,key=lambda x:(abs(len(pp[x])-1-35),x))
        sp["boss"]={k:v for k,v in boss.items() if k not in ("enemy","origin")}
        sp.update(enemy=boss["enemy"],boss_wave=wn-1,cleanup_wave=wn,boss_lane=boss_lane)
    if kind=="counterraid":
        markers=[m for m in sp["markers"] if m["type"]=="counterraid_nest"]
        assert len(markers)==2
        for i,m in enumerate(markers):
            enemy=("shell_thrower","burrow_mole","chestnut_slinger")[(n+i)%3]
            # Distinct actors on real physical mouths.
            m["enemy"]=enemy;m["wave"]=2
            m["label"]=["1号窝","2号窝"][i]+" · "+{"shell_thrower":"果壳投手","chestnut_slinger":"烤栗鼠","burrow_mole":"掘地小鼹鼠"}[enemy]+"×2"
    ws=[]
    for wi in range(1,wn+1):
        rng=Random(n*91037+wi*719+int(candidate.get("seeds",{}).get("master",n))%1009 if isinstance(candidate.get("seeds",{}).get("master",n),int) else n*91037+wi*719)
        fam=family(n,wi,wn,kind,peak)
        raw=orig[min(wi-1,len(orig)-1)]["spawns"]
        # Last authored wave is preserved in magnitude if wave structure is shorter.
        lo=len(raw)
        if wi==wn and wn<len(orig):lo=max(lo,*[len(r["spawns"]) for r in orig[wi-1:]])
        if n<=3:total=[[2,4],[5,7],[8,10]][n-1][wi-1]
        else:
            base=15+(0 if n<=80 else (n-81)//65+1)
            rise=max(0,(wi-2)//2)+(1 if wi==wn and n>=80 else 0)
            challenge=(2 if wi>=3 and peak in ("challenge","manual_challenge") else 0)
            total=max(lo,15,base+rise+challenge+(0 if peak=="relief" else (n+wi)%3 if n>30 else 0))
        if kind=="counterraid" and wi==2:total=max(total,17,lo)
        special_rows=[]
        if kind=="boss" and wi==wn-1:
            special_rows=[{"enemy":sp["enemy"],"lane":sp["boss_lane"],"boss":True}]
        if kind=="counterraid" and wi==2:
            special_rows=[{"enemy":m["enemy"],"lane":m["lane"],"counterraid_group":m["id"]} for m in markers for _ in range(2)]
        if kind=="escort":
            # Preserve native internal ambush pattern, as separately remapped to the
            # four-section actual geometry by the V4/M67 projection; not ordinary entry.
            for event in sp.get("events",[]):
                if event.get("kind")=="ambush" and int(event.get("wave",0))==wi:
                    special_rows.append({"enemy":event.get("enemy","slime"),"lane":0,"at_tick":int(event.get("tick",60)),"cart_hunter":True,"ambush_progress":float(event["progress"])})
            # Authentic active cart-hunter rider in early/movement waves.
            if wi in (1,3,5,7):special_rows.append({"enemy":"armadillo" if wi>1 else "slime","lane":0,"cart_hunter":True})
        normal=_pick_composition(n,wi,wn,total-len(special_rows),fam,kind,rng)
        if n==1:normal=["slime"]*len(normal)
        elif n<=3:normal=["armadillo" if i in (3,7) and n>=2 else "slime" for i in range(len(normal))]
        lead=(n+wi)%len(lanes); ordered=lanes[lead:]+lanes[:lead]
        rows=[];normal_n=len(normal)
        for i,a in enumerate(normal):
            # Leave every entrance a real role; multi-mouth main pressure alternates.
            lane=ordered[i%len(ordered)]
            if wi>1 and i>=len(ordered) and fam in ("lanes","rush","cross") and i%5==0:lane=ordered[0]
            rows.append({"enemy":a,"lane":lane,"at_tick":(0 if i<len(ordered) else (i//len(ordered))*5)})
        # Weave high-threat escorts among existing direct arrivals (not after normal clear).
        for j,entry in enumerate(special_rows):
            if "ambush_progress" in entry:
                rows.append(entry)
            else:
                k=min(len(rows),max(1,(len(rows)*(j+2))//(len(special_rows)+3)))
                rows.insert(k,{**entry,"at_tick":min(120,30+j*18)})
        shots=[r for r in rows if r["enemy"]=="shell_thrower"]
        if shots:
            affixes=shell_loadouts(orig,wi)
            for k,r in enumerate(shots):r.update(affixes[k%len(affixes)])
        actual=_spaced(rows,pp,ref,n,wi,kind)
        w={"wave":wi,"name":FAMILIES[fam][0],"family":fam,"spawns":actual,"source_order":list(range(len(actual))),"effective_tail_tick":max(r["at_tick"] for r in actual),"source_floor":lo}
        w["capacity"]=_fixed_entrance_capacity(w,pp,ref)
        if not w["capacity"]["accepted"]:raise ValueError("M67_MOUTH_CONFLICT "+candidate["id"]+" W"+str(wi))
        if state:=next((x for x in actual if x.get("boss")),None):
            sp["events"]=[dict(id="boss-arrival",type="boss_entry",wave=wi,tick=state["at_tick"],lane=state["lane"],label="首领进场"),dict(id="boss-cleanup",type="cleanup_wave",wave=wn,tick=0,label="继续守护")]
            for marker in sp.get("markers",[]):
                if marker.get("type")=="boss_arrival" or marker.get("id")=="boss-arrival":
                    marker.update(cell=cell(pp[state["lane"]][0]),lane=state["lane"],wave=wi)
                if marker.get("id")=="boss-cleanup":marker["wave"]=wn
        if kind=="counterraid" and wi==2:
            w["branches"]={};w["branch_receipts"]={}
            for m in markers:
                branch=[r for r in actual if r.get("counterraid_group")!=m["id"]]
                cap=_fixed_entrance_capacity({"spawns":branch,"source_order":list(range(len(branch)))},pp,ref)
                assert len(branch)>=15 and len(actual)-len(branch)==2 and cap["accepted"]
                w["branches"][m["id"]]=deepcopy(branch)
                w["branch_receipts"][m["id"]]={"direct":len(branch),"ports":{str(p["cell"]):p["counts"] for p in cap["ports"]},"same_mouth_tick_pairs":cap["same_tick_pairs"],"unforced_serious_frames":cap["severe_ticks"]}
            sp["events"]=[{"id":"counterraid_decision","before":"start_wave","type":"choose_one_nest","wave":2,"direct_after":total-2,"direct_before":total,"removed":2,"targets":[m["id"] for m in markers]}]
        ws.append(w)
    if kind=="sluice":_gate_schedule(sp,ws,pp,ref)
    if kind=="dual":
        sp["pressure"]=[("双路接战" if w["wave"]==1 else "重点：" + str((n+w["wave"])%len(lanes)+1)+"号路") for w in ws]
    return {"source":candidate["id"],"sample":candidate["id"],"source_digest":digest(o["waves"]),"family":ws[-1]["family"],"waves":ws,"accepted":True,"roster_scaled":False,
            "scope":"native direct arrivals; nominal spacing checked, real battles require QA","revision":"m67.wave/1.1"}
