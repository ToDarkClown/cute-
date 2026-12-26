"""M4/M5 phase 1 data contracts. Candidate generation is offline and writes no campaign data."""
from __future__ import annotations

import copy
import hashlib
import json
import math
import random
from pathlib import Path

ROOT=Path(__file__).resolve().parents[1]
FROZEN=ROOT/"game/tests/m45_frozen"
REFERENCE=ROOT/"game/tests/m45_reference"
SCHEMA="garden-q/1.0"
REGIONS={"spring":1,"summer":2,"autumn":3,"forest":4,"snow":5,"ancient":6}
BRIEFS={
    "Q01":{"source":"G105","region":"spring","title":"春芽萝卜田","goal_kind":"warehouse","mouth_range":[1,2],"seed":450105,"seal_count":2,"intent":"长距离非对称折返，入口抢攻、双程火力和守仓补漏有取舍。"},
    "Q02":{"source":"G010","region":"summer","title":"盛夏溪谷","goal_kind":"outpost","mouth_range":[1,2],"seed":450010,"seal_count":1,"intent":"折返点需要保护的前哨与后方保底防线，两端争用真实早期备粮。"},
    "Q03":{"source":"G134","region":"ancient","title":"远古萝卜之森","goal_kind":"multilane","mouth_range":[2,3],"seed":450134,"seal_count":2,"intent":"不同长度的多口进攻，前置拦截与合流区防守有机会成本。"},
    "Q04":{"source":"G051","region":"snow","title":"雪径反攻","goal_kind":"counterraid","mouth_range":[2,2],"seed":450051,"seal_count":2,"intent":"两处有实战取舍的怪物老窝；拆除一处仍有至少15只敌人。"},
    "Q05":{"source":"G124","region":"summer","title":"双岸自动水闸","goal_kind":"sluice","mouth_range":[2,2],"seed":450124,"seal_count":2,"intent":"同两口通往两种岸路，换闸迫使重新关注防区。"},
    "Q06":{"source":"G278","region":"spring","title":"花田双筐","goal_kind":"dual","mouth_range":[2,2],"seed":450278,"seal_count":2,"intent":"两条独立守护路线与两个分别承伤的终点。"},
    "Q07":{"source":"G201","region":"autumn","title":"秋野七站护送","goal_kind":"escort","mouth_range":[2,2],"seed":450201,"seal_count":2,"intent":"按真实路径弧长安排七站，固定守卫保护运输车。"},
    "Q08":{"source":"G200","region":"forest","title":"灯林首领战","goal_kind":"boss","mouth_range":[2,3],"seed":450200,"seal_count":2,"intent":"保留真实首领及雾林，兼顾集火和支路补防。"},
}
HISTORICAL_BRIEFS=frozenset(BRIEFS)
BATCH3_REGISTRY=ROOT/"game/tests/m45_batch3_briefs.json"
BRIEFS.update(json.loads(BATCH3_REGISTRY.read_text(encoding="utf-8")))
def reference_id(qid):
    return BRIEFS[qid].get("reference",qid)
SPECIAL_MODULES={"Q04":"m45_q04","Q05":"m45_q05_gate","Q06":"m45_q06","Q07":"m45_q07","Q08":"m45_q08"}

SPECIAL_MODULES.update({q:SPECIAL_MODULES[reference_id(q)] for q in BRIEFS if q not in HISTORICAL_BRIEFS and reference_id(q) in SPECIAL_MODULES})

def frozen_index(folder=None):
    folder=Path(folder or FROZEN)
    raw=json.loads((folder/'index.json').read_bytes())
    edition=folder/'index-v3.json'
    if edition.is_file():
        latest=json.loads(edition.read_bytes())
        if latest.get('version')!=SCHEMA or set(latest['files']) & set(raw['files']) or set(latest['briefs']) & set(raw['briefs']):
            raise ValueError('新版注册表有重复路径或版本不符')
        for name in ('files','briefs'):raw[name].update(latest[name])
    return raw

def special_module(qid):
    import importlib
    return importlib.import_module(SPECIAL_MODULES[qid]) if qid in SPECIAL_MODULES else None

def canonical(value):
    return json.dumps(value,ensure_ascii=False,sort_keys=True,separators=(",",":"),allow_nan=False).encode("utf-8")
def digest(value):
    return hashlib.sha256(canonical(value)).hexdigest()
def stream(master,*names):
    """Independent, publicly replayable streams. Never use Python hash() or a shared RNG."""
    return int.from_bytes(hashlib.sha256(canonical([SCHEMA,int(master),*names])).digest()[:4],"big")
def brief_for(qid,seed=None,region=None):
    if qid not in BRIEFS:raise ValueError("未知或未经授权的地图编号")
    b=copy.deepcopy(BRIEFS[qid]);native=b["region"];region=region or native
    if region not in REGIONS:raise ValueError("未知区域："+str(region))
    if seed is not None and (type(seed) is not int or not 0<=seed<=4294967295):raise ValueError("种子必须是0到4294967295的整数")
    b.update(id=qid,region=region,region_no=REGIONS[region],seed=b["seed"] if seed is None else seed,
             runtime_rules="effective-v3",default_region=native,exploratory=(region!=native),grid=[15,8],wave_minimum=15,route_budget=24,scene_budget=6)
    return b
def cell(xy):
    return int(xy[1])*15+int(xy[0])
def xy(k):return (k%15,k//15)
def d2(a,b):
    x,y=xy(int(a));u,v=xy(int(b));return (x-u)**2+(y-v)**2
def checked_cells(items,label):
    result=set()
    for value in items:
        if type(value) is not int or not 0<=value<120:raise ValueError(f"{label}: 非法格号 {value!r}")
        if value in result:raise ValueError(f"{label}: 重复格 {value}")
        result.add(value)
    return result
def site_info(route,scene):
    ground=checked_cells(scene["free_cells"],"free_cells")
    solid=checked_cells(scene["solid"],"solid")
    road=set(route["road_cells"])
    if ground & (solid|road|{route["home_cell"]}|set(route.get("reserved_cells",[]))|set(route.get("special",{}).get("reserved_cells",[]))):raise ValueError("OCC: 草地与道路/实体仓体占格重叠")
    touch={cell(pos) for lane in route["expanded"] for pos in lane}
    if road!=touch:raise ValueError("ROUTE: 展开有向道路与占格不符")
    blocked=set(scene.get("blocked_click_cells",[]))|set(scene.get("hidden_cells",[]))
    visible=ground-blocked
    # This is an independent cheap positional prior. Full actor-specific range/treasure
    # tests and reject reasons are produced exclusively by m45_capacity.evaluate.
    coverage={k:sum(1/(1+.19*d2(k,r)) for r in road if d2(k,r)<=11) for k in visible}
    return visible,coverage
def facilities(route):
    v=[int(x) for x in route["facility_cells"]]
    if len(v)!=len(route["expanded"]):raise ValueError("FAC: 缺少每路设施位")
    for i,k in enumerate(v):
        if k not in {cell(pos) for pos in route["expanded"][i][1:-1]}:raise ValueError("FAC: 设施不在对应路的中段")
    return v
def pick_boxes(route,scene,seed,exclude=()):
    visible,weight=site_info(route,scene)
    safe=sorted(visible-set(exclude))
    if len(safe)<4:raise ValueError("TREASURE: 可点击草地不足")
    rng=random.Random(seed); chosen=[]
    for i in range(3):
        scored=[]
        for k in safe:
            if k in chosen:continue
            # Insist on at least one legal candidate shooting tile beside this crate;
            # the actual initially affordable actor/range is checked separately.
            if not any(0<d2(k,other)<=5 for other in visible if other not in chosen):continue
            spread=1 if not chosen else min(1,min(d2(k,p) for p in chosen)/13)
            if chosen and spread<.14:continue
            # Don't spend the three best firing positions on scenery; vary exposure.
            target=(3.0,5.0,1.8)[i]
            meter=1/(1+abs(weight.get(k,0)-target)*.18)
            separation=min(1,d2(k,route["home_cell"])/13)
            scored.append((.62*spread+.33*meter+.18*separation+rng.random()*.85,k))
        if not scored:raise ValueError("TREASURE: 三种宝物无法留出合法的互补位置")
        chosen.append(max(scored)[1])
    return dict(zip(("box","hay","vault"),chosen))
def box_cells(goal):
    return {k for name,anchor in goal['boxes'].items() for k in goal.get('box_footprints',{}).get(name,[anchor])}

def install_footprints(goal,route,scene,seed):
    """One recoverable square, never four drop rolls. Tight boards keep three small objects."""
    boxes=goal['boxes'];visible,weights=site_info(route,scene)
    protected={goal['high_cell'],*goal['seals'],*scene.get('home',{}).get('avoid_cells',[]),
               *goal.get('outpost',{}).get('guard_feet',[])}
    protected.update(sorted(visible,key=lambda k:(-weights[k],k))[:2])
    protected.update(row[1] for row in scene.get('low',[]))
    available=visible-protected
    rng=random.Random(stream(seed,'large-treasure-v1'))
    names=sorted(boxes);rng.shuffle(names)
    goal['box_footprints']={k:[pos] for k,pos in boxes.items()}
    for kind in names:
        possible=[]
        old=boxes[kind];allowed=available-{p for k,p in boxes.items() if k!=kind}
        for k in sorted(allowed):
            sq=[k,k+1,k+15,k+16]
            if k%15>=14 or k//15>=7 or not set(sq)<=allowed:continue
            if not any(any(d2(s,t)==1 for t in sq) for s in allowed-set(sq)):continue
            score=(int(old in sq),-min(d2(old,p) for p in sq),rng.random())
            possible.append((score,sq))
        if possible:
            foot=max(possible)[1]
            boxes[kind]=foot[0];goal['box_footprints'][kind]=foot
            break
    return goal

def pick_seals(brief,route,scene,seed,exclude=()):
    visible,weights=site_info(route,scene)
    open_sites=sorted(visible-set(exclude),key=lambda k:(-weights[k],k))
    want=int(brief["seal_count"])
    if len(open_sites)<want+4:raise ValueError("SEAL: 无法保留多个免费防守位")
    rng=random.Random(seed)
    protected=set(open_sites[:2]); out=[]
    for j in range(want):
        pool=[p for p in open_sites if p not in protected and p not in out and (not out or min(d2(p,q) for q in out)>=4)]
        if not pool:raise ValueError("SEAL: 无法保留分散封格和免费阵地")
        rank={k:i for i,k in enumerate(pool)}
        out.append(max(pool,key=lambda k:(rng.random()-.026*rank[k],-k)))
    return out
def goal_for(brief,route,scene,seeds):
    visible,w=site_info(route,scene)
    if not visible:raise ValueError("OCC: 无有效防区")
    high=max(visible,key=lambda k:(w[k],-k))
    f=facilities(route)
    goal={"kind":brief["goal_kind"],"home_cell":int(route["home_cell"]),"terminal_cell":int(route["terminal_cell"]),
          "home_facing":route["home_facing"],"facility_cells":f,"high_cell":high}
    if route.get("special"):
        goal["special"]=copy.deepcopy(route["special"])
    if brief["goal_kind"]=="outpost":
        if not route.get("outpost"):raise ValueError("GOAL: 无可用的前哨折返点")
        goal["outpost"]=copy.deepcopy(route["outpost"])
    goal["boxes"]=pick_boxes(route,scene,seeds["treasure"],[high])
    goal["seals"]=pick_seals(brief,route,scene,seeds["seal"],[high,*goal["boxes"].values()])
    return install_footprints(goal,route,scene,seeds['treasure'])
def validate_goal(goal,route,scene):
    free,_=site_info(route,scene)
    special=goal.get("special")
    if special!=route.get("special"):raise ValueError("SPECIAL: goal projection differs from locked route")
    if special is not None:
        if special.get("kind")!=goal.get("kind") or not all(isinstance(special.get(k),list) for k in ("markers","paths","events")):raise ValueError("SPECIAL: missing or incorrect mechanism projection")
        ids=set()
        for row in special["markers"]:
            if not isinstance(row,dict) or not isinstance(row.get("id"),str) or row["id"] in ids or not isinstance(row.get("type"),str) or type(row.get("cell")) is not int or not 0<=row["cell"]<120 or not isinstance(row.get("label"),str):raise ValueError("SPECIAL: invalid marker")
            ids.add(row["id"])
        checked_cells(special.get("reserved_cells",[]),"SPECIAL")
    if set(goal["boxes"])!={"box","hay","vault"}:raise ValueError("TREASURE: 三类宝物不全")
    footprints=goal.get("box_footprints",{k:[v] for k,v in goal["boxes"].items()})
    if set(footprints)!=set(goal["boxes"]):raise ValueError("TREASURE: incomplete footprints")
    for name,foot in footprints.items():
        a=goal["boxes"][name]
        if foot!=[a] and (a%15==14 or a>=105 or foot!=[a,a+1,a+15,a+16]):raise ValueError("TREASURE: invalid square")
    capture=[*(k for foot in footprints.values() for k in foot),*goal["seals"],goal["high_cell"]]
    used=checked_cells(capture,"GOAL")
    if not used.issubset(free):raise ValueError("OCC: 已锁定目标或高地被新景遮挡 "+str(sorted(used-free)))
    if len(free-used)<6:raise ValueError("OCC: 无足够免费可部署草地")
def data_hashes(c):
    return {k:digest(c[k]) for k in ("brief","route","scene","goal","wave","report","seeds","versions")}
def _require_string_keys(v):
    if isinstance(v,dict):
        for k,item in v.items():
            if not isinstance(k,str):raise ValueError("CONTRACT_JSON_KEY: non-string object key "+repr(k))
            _require_string_keys(item)
    elif isinstance(v,(list,tuple)):
        for item in v:_require_string_keys(item)

def seal(c):
    _require_string_keys(c)
    c["hashes"]=data_hashes(c)
    c["candidate_id"]=c["qid"]+"-"+digest(c["hashes"])[:18]
    return c
def verify(c):
    if c.get("schema")!=SCHEMA or c.get("hashes")!=data_hashes(c) or c.get("candidate_id")!=c.get("qid","")+"-"+digest(c["hashes"])[:18]:raise ValueError("冻结候选哈希或数据契约不匹配")
    validate_goal(c["goal"],c["route"],c["scene"])
    return True
