"""Canonical, isolated M6/M7 launch/QA/reviewer packet. G identity never changes."""
from copy import deepcopy
from hashlib import sha256
from pathlib import Path
import json,re
from m45_contract import ROOT, canonical, digest, box_cells
from m45_trial_v4 import effective_base_v4,v4_actor_radii
from m45_target_words import basket_names
from m67_reference import reference_for,original
from m45_capacity import tactics
from m45_wave_capacity import paths
from m45_effective import POLICY_PATH,POLICY
from m45_trial_v5 import SOURCES,BASE
from m45_trial_v4 import RULES_V4_PATH
FROZEN=ROOT/"game/tests/m67_frozen"

# Stage-specific overlay. Frozen enemy, spawn and map records stay byte-identical.
PATTERNS = {
    "G025": ["pulse","震地·远程避开近圈",112],
    "G050": ["heal","回春·蓄力时集火",0],
    "G075": ["rush","鼓舞·优先清援军",175],
    "G100": ["back","飞石·保护远端",42],
    "G125": ["guard","护幕·清除近卫",175],
    "G150": ["chorus","汲取·先清小怪",175],
    "G156": ["cluster","落岩·分散站位",90],
    "G178": ["frost","冰震·远程接应",124],
    "G200": ["ring","外环·贴身避开",172],
    "G225": ["cross","十字·错行布阵",26],
    "G250": ["silence","寒域·分开输出",114],
    "G266": ["escort","疾行·控住领队",175],
    "G285": ["bloom","共生·清怪断疗",175],
    "G300": ["storm","雷暴·分散或集火",108],
}

def prepare(candidate,profile="C",progress=None):
    c=deepcopy(candidate);gid=c["id"];g=c["goal"];r=c["route"];sc=c["scene"];s=deepcopy(g.get("special",{}))
    if not re.fullmatch(r"G(?:00[1-9]|0[1-9]\d|[12]\d\d|300)",gid) or c["qid"]!=gid or c["brief"]["source"]!=gid:raise ValueError("invalid G identity")
    if profile not in ("A","C","D","live"):raise ValueError("unknown isolated growth profile")
    ws=c["wave"]["waves"];ref=reference_for(gid,goal=g);effective_ref=effective_base_v4(ref,c["brief"])
    src={};hashes={}
    for k,n in SOURCES.items():
        b=(BASE/n).read_bytes();src[k]=json.loads(b);hashes[n]=sha256(b).hexdigest()
    pads=sorted(set(range(120))-set(r["road_cells"])-set(sc["solid"])-set(r.get("reserved_cells",[]))-set(s.get("reserved_cells",[]))-set(s.get("home_cells",[g["home_cell"]])))
    loot=sorted(box_cells(g));seals=sorted(g["seals"]);free=sorted(set(pads)-set(loot)-set(seals))
    if set(loot+seals)-set(pads) or set(loot)&set(seals):raise ValueError("invalid G treasure/seal occupancy")
    actors=v4_actor_radii(ref)
    if profile=="live" and progress is not None:
        if progress.get("schema")!="m67.isolated-profile/1":raise ValueError("not an isolated profile")
        prof=progress["profile"];recruits=prof.get("campaign_recruits",prof["unlocked"])
        for key,actor in actors.items():actor["unlocked"]=key in recruits
    for wave in ws:
        for unit in wave["spawns"]:
            if unit["enemy"]=="shell_thrower" and not unit.get("boss",False) and int(unit.get("throw_damage",0))<=0:raise ValueError(f"{gid} projectile payload absent in W{wave['wave']}")
    stages={}
    for k,a in actors.items():
        rad=a["radius"];high=a["high_radius"]-rad
        spans=[rad+d for d in src["growth"]["melee_range_delta"]] if k=="bigmouth" else [(rad*m+50)//100 for m in src["growth"]["range_pct"]]
        stages[k]={"range":spans,"high_range":[v+high for v in spans]}
    # Retain native target label semantics and actual mechanism projections.
    tv4={"wave_variant":{"variant":"m67","theme":c.get("wave",{}).get("theme")},"seals":{"seals":seals},"boss":None,"escort":None,"outpost":None}
    raids=[]
    if g["kind"]=="counterraid":
        for t in s["markers"]:
            if t.get("type")=="counterraid_nest":
                tag=t["id"];matches=[(i+1,e) for i,w in enumerate(ws) for e in w["spawns"] if e.get("counterraid_group")==tag]
                if len(matches)!=2 or len({x[0] for x in matches})!=1:raise ValueError("invalid raid signed squad")
                raids.append({"id":tag,"cell":t["cell"],"enemy":matches[0][1]["enemy"],"count":2,"lane":t["lane"],"wave":matches[0][0]})
    if g["kind"]=="boss":
        b=s["boss"];sp_enemy=s.get("enemy",b.get("enemy","shell_slime"));boss_names={"iron_shell":"厚壳石犰","furrow_ram":"犁沟滚团","bramble_caller":"荆篱召集者","lantern_warden":"萤灯伏壳","frost_ram":"冻原碾角","root_caller":"古根召集者"};tv4["boss"]={"id":b["id"],"trial_active":True,"effective_hp":b["hp"],"original_hp":b.get("original_hp",b["hp"]),"speed_multiplier":b.get("speed_multiplier",1.),"effective_speed":ref["enemies"][sp_enemy]["speed"]*b.get("speed_multiplier",1.),"boss_wave":s["boss_wave"],"cleanup_wave":s["cleanup_wave"],"boss_id":b["id"],"boss_name":boss_names[b["id"]],"boss_lane":s["boss_lane"],"entrance_number":int(s["boss_lane"])+1,"alerts_enabled":True}
    if g["kind"]=="outpost":tv4["outpost"]={"reward_coins":src["rewards"]["outpost"]["survive_and_win"],"condition":"保护前哨并通关","claim_key":"frontline_scout_"+gid.lower()}
    if g["kind"]=="escort":tv4["escort"]={"mode":s.get("schedule_mode"),"stations":s["stations"],"wave_plan":s["wave_plan"],"ambushes":s.get("ambushes",[])}
    native={"pad_cells":pads,"free_cells":free,"treasure_cells":loot,"seals":seals,"actors":actors,"high_cell":g["high_cell"],"entrances":r["mouths"],"counterraid":raids,"ambushes":s.get("ambushes",[]),"wave_spawns":[w["spawns"] for w in ws]}
    v5={"source_id":gid,"source_candidate_id":c["candidate_id"],"source_digest":digest(c),"source_sha256":hashes,"map":{"original_candidate_id":c["candidate_id"],"slot":gid,"seals":seals},"growth":src["growth"],"rewards":src["rewards"],"appearance":src["appearance"],"wave_counts":[len(w["spawns"]) for w in ws],"actor_stages":stages}
    # A/C/D are actual replay policies applied by Godot. Live run carries only a signed isolated checkpoint.
    growth_file=BASE/"m67_growth.json"
    growth=json.loads(growth_file.read_bytes())
    reference_growth=growth["maps"][gid]["levels"].get(profile,{})
    m={"schema":"m67.campaign/1","identity":gid,"region":c["brief"]["region"],"region_no":c["brief"]["region_no"],"growth_profile":profile,"prior_count":int(gid[1:])-1,"progress":progress,"growth_hash":digest({"profile":profile,"progress":progress,"reference":reference_growth,"prior":int(gid[1:])-1}),"growth_plan":reference_growth,"growth_source_sha256":sha256(growth_file.read_bytes()).hexdigest(),
       "runtime_rules_sha256":sha256(Path(__file__).read_bytes()).hexdigest()}
    m.update(revision="field-2",boss_pattern=PATTERNS.get(gid,[]),
             combat_sha256=sha256((BASE/"m67_combat.gd").read_bytes()).hexdigest())
    out={"schema":"m45.trial-v5/5.0","base_schema":"m45.trial-v4/4.0","profile":"m67","range_mode":"trial_60","source_candidate_digest":digest(c),"candidate_id":c["candidate_id"],"qid":gid,"id":gid,"native":native,"goal":{"special":s},"wave":{"waves":ws},"scene":{"free_cells":pads},"trial_v4":tv4,"trial_v5":v5,"m67":m,"rules_sha256":sha256(POLICY_PATH.read_bytes()).hexdigest(),"v4_rules_sha256":sha256(RULES_V4_PATH.read_bytes()).hexdigest(),"report":c.get("report",{})}
    out["effective_id"]=digest(out)
    return c,out

def load(gid,profile="C"):
    if not re.fullmatch(r"G\d{3}",gid):raise ValueError("unsafe G ID")
    with (FROZEN/(gid+".json")).open("rb") as f:c=json.load(f)
    return prepare(c,profile)

def write_packet(gid,evidence,profile="C",progress=None,candidate=None):
    c,p=prepare(candidate if candidate is not None else json.loads((FROZEN/(gid+".json")).read_bytes()),profile,progress)
    if c["id"]!=gid:raise ValueError("candidate G mismatch")
    cb,eb=canonical(c),canonical(p)
    for name,b in [("candidate.json",cb),("effective.json",eb)]:
        with (Path(evidence)/name).open("xb") as f:f.write(b)
    return c,p,sha256(cb).hexdigest(),sha256(eb).hexdigest()
