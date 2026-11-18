"""Author S5 documents and proposed data only; never writes game/, tools/ or approval records."""
from pathlib import Path
import argparse
import hashlib
import json
import math
import os
import re

ROOT = Path(__file__).resolve().parent
WORK = ROOT.parents[1]
DOC = ROOT / "S5-完整设计与开发文档.md"
MANUAL = ROOT / "S5-素材制作与调用手册.md"
PLAN = ROOT / "s5_plan.json"
ASSETS = ROOT / "s5_asset_plan.json"
SNAPSHOT = ROOT / "s5_s4_snapshot.json"
DATE = "2026-11-16"
ACTORS = ["bigmouth", "healer", "longneck", "fog", "mushroom", "bell", "deepseek", "claude"]
NAMES = ["大嘴守卫", "叶帽医师", "长颈哨兵", "雾团守护", "蘑菇投手", "铃铛团子", "DeepSeek·潮汐引路员", "Claude·纸叶结界师"]
LIFE = [
    ("idle",4,4,True,"待机眨眼与呼吸；不代表任务完成"),
    ("walk",6,8,True,"主动漫步或追玩具；不改变战斗位置"),
    ("pet_start",2,8,False,"摸头开始，低头迎接手势"),
    ("pet_loop",4,6,True,"持续摸头的满足反应"),
    ("pet_end",2,8,False,"手离开后恢复；业务摸摸已在有效开始时记一次"),
    ("eat",6,8,False,"拿起点心、咀嚼、吞咽；食物在事务成功后展示"),
    ("play",6,8,True,"追球或接豆豆的专属动作；结算不靠动画结束"),
    ("held",2,4,True,"被提起时四肢轻摆；暂停漫步和当前游戏"),
    ("land",2,8,False,"轻柔落地；不得触发伤害或补发奖励"),
    ("drowsy",4,4,True,"困倦待机；只表达状态，无离线惩罚"),
    ("sleep_start",2,6,False,"趴下或坐下准备睡觉"),
    ("sleep_loop",4,4,True,"睡眠呼吸循环；不等于暂停在线农田"),
    ("wake",4,8,False,"伸展和醒来；不重置农田或照料冷却"),
    ("celebrate",4,8,False,"心愿领取或首次口味记录成功后的庆祝"),
]
BATTLE = [("idle",4,4,True),("move",6,8,True),("attack",4,8,False),("hurt",2,8,False),("skill",6,8,False),("retreat",4,8,False)]


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def dump(path, obj):
    path.write_text(json.dumps(obj, ensure_ascii=False, indent=2) + "\n", encoding="utf8")


def inherited_use(alias,target):
    if alias.startswith(('scene_garden_','road_overlay_')):return '冻结S4场景专用；S5改用模块道路和新底景'
    if alias.startswith('crop_'):return '主田/小院成熟作物及材料需求图；不能表示免费点心'
    if alias.startswith(('gg_bunny_','bunny_')):return '原营地兔与冻结场景；S5守卫互动用独立life资源'
    if alias.startswith(('s4_photo_','s4_hanging_','s4_theme_','camp_decor_')):return '已解锁相册/挂饰/配色/摆饰，保留原收藏ID'
    if alias.startswith(('s4_talent_','s4_form_')):return '原天赋或互斥改造图标，按原效果ID调用'
    if alias.startswith('s4_seedling_'):return '第3波可选任务幼苗，不与主田或主目标物混淆'
    if 'portrait' in alias:return '对应原角色头像，图鉴/来客预告/卡片按身份调用'
    if '/actors/' in target or alias.startswith('gg_'):return '原战斗动作或效果；切格仍遵守S4登记，不作新生活动作'
    if '/fx/' in target or 'particle' in alias:return '原模型事件的表现，不能执行伤害或奖励'
    if alias.startswith('s4_command_'):return '原集火/救援工具图标，S5直接选目标复用'
    return '按S4原别名含义复用的界面/场景物件；不改写业务用途'


def protected_hashes():
    files = []
    for folder in (WORK / "game", WORK / "tools"):
        for parent, dirs, names in os.walk(folder):
            dirs[:] = [d for d in dirs if d not in (".godot", "__pycache__")]
            files += [Path(parent) / n for n in names if not n.endswith((".import", ".pyc"))]
    files += list((WORK / "research/garden-guard").glob("*.json"))
    files += [f for f in ROOT.iterdir() if f.is_file() and re.match(r"(?:S[1-4][-·]|s[1-4]_)", f.name)]
    for f in (WORK / "builds").glob("garden_guard_s4*"):
        if f.is_file(): files.append(f)
        elif f.is_dir(): files += [x for x in f.rglob("*") if x.is_file()]
    return {f.relative_to(WORK).as_posix(): sha(f) for f in sorted(set(files))}


def expand(points):
    out = [tuple(points[0])]
    for end in points[1:]:
        x,y = out[-1]; ex,ey = end
        assert x == ex or y == ey
        dx = (ex>x)-(ex<x); dy=(ey>y)-(ey<y)
        while (x,y)!=(ex,ey):
            x+=dx; y+=dy; out.append((x,y))
    return out


def dual_path(points, lane):
    return points[:-1] + [[13,4],[13,2 if lane==0 else 5],[14,2 if lane==0 else 5]]


def route_specs():
    templates = [
        ("汇合口", [[0,1],[4,1],[4,3],[10,3],[10,4],[14,4]], [[0,6],[4,6],[4,5],[10,5],[10,4],[14,4]]),
        ("长短岔", [[0,1],[7,1],[7,3],[11,3],[11,4],[14,4]], [[0,6],[3,6],[3,5],[9,5],[9,4],[14,4]]),
        ("回折田", [[0,1],[2,1],[2,3],[6,3],[6,1],[11,1],[11,4],[14,4]], [[0,6],[5,6],[5,5],[10,5],[10,4],[14,4]]),
        ("桥头路", [[0,1],[5,1],[5,2],[9,2],[9,4],[14,4]], [[0,6],[2,6],[2,4],[7,4],[7,5],[11,5],[11,4],[14,4]]),
    ]
    specs=[]
    for world in range(3):
        for motif,(name,up,down) in enumerate(templates):
            paths=[]
            for lane, points in enumerate((up,down)):
                points=[[x+world if 0<x<11 else x,y] for x,y in points]
                paths.append(points)
            outer=[]
            for lane,points in enumerate(paths):
                x,y=points[1]
                outer.append([points[0],[1,points[0][1]],[1,0 if lane==0 else 7],[x,0 if lane==0 else 7]]+points[1:])
            variants=[{"id":"A","paths":paths},{"id":"B","paths":outer}]
            union=set()
            cases=[]
            for variant in variants:
                for lane,path in enumerate(variant["paths"]):
                    normal=expand(path); dual=expand(dual_path(path,lane))
                    union.update(normal);union.update(dual);cases.append(set(normal))
            candidates=[(x,y) for x in range(1,13) for y in range(8) if (x,y) not in union]
            coverage=lambda pad:{i for i,road in enumerate(cases) if any(abs(pad[0]-x)+abs(pad[1]-y)==1 for x,y in road)}
            picked=[];uncovered=set(range(4))
            while uncovered:
                best=max(candidates,key=lambda p:(len(coverage(p)&uncovered),-p[0],-p[1]))
                assert coverage(best)&uncovered
                picked.append(best);candidates.remove(best);uncovered-=coverage(best)
            count=(6,8,10)[world]
            while len(picked)<count:
                near=[p for p in candidates if coverage(p)]
                best=max(near,key=lambda p:(min(math.dist(p,q) for q in picked),len(coverage(p)),-p[0],-p[1]))
                picked.append(best);candidates.remove(best)
            common=set.intersection(*cases)
            wet=sorted([p for p in common if 4<=p[0]<=13],key=lambda p:(p[0],p[1]))
            specs.append({"id":f"R{world*4+motif+1:02d}","world":f"M0{world+1}","name":["小院","竹篱","萝卜仓"][world]+"·"+name,
                          "variants":variants,"pad_cells":[list(p) for p in picked],"team_cap":(4,5,5)[world],
                          "highground_pad":len(picked)-1,"wetland_cells":[list(p) for p in wet[:2]],"fertile_plot":world%3})
    return specs


def init():
    if any(f.exists() for f in (PLAN,ASSETS,SNAPSHOT)):
        raise SystemExit("S5 design inputs already exist; refusing to overwrite an established snapshot or plan.")
    content=json.loads((WORK/"game/data/content.json").read_text(encoding="utf8"))
    rules=json.loads((WORK/"game/data/s4_rules.json").read_text(encoding="utf8"))
    library=json.loads((WORK/"game/data/art_library.json").read_text(encoding="utf8"))
    assert content["status"]=="implemented_s4" and len(library["textures"])==188
    snap={"kind":"frozen_design_input_not_approval","date":DATE,"source":"actual S4 working tree, including uncommitted implementation and feedback fixes",
          "content":content,"rules":rules,"library":library,"protected_files":protected_hashes()}
    dump(SNAPSHOT,snap)
    npcs=[
        {"id":"deepseek","name":NAMES[6],"unlock_after":"L03","cost":4,"hp":22,"damage":3,"interval_ticks":26,"radius":230,"block":0,
         "skill_interval_ticks":120,"skill":"同路进度最高的射程内可选目标为中心，路径距离96内最多3名未阻挡的地上敌人后推48像素；最早下一帧生效。",
         "design":"原创两头身蓝白鲸帽拟人，圆润短披肩、鲸尾小挂件，棕色线条与奶油高光；中性友善外形，不照搬网络同人图。"},
        {"id":"claude","name":NAMES[7],"unlock_after":"L06","cost":4,"hp":20,"damage":2,"interval_ticks":32,"radius":220,"block":0,
         "skill_interval_ticks":120,"skill":"准备期指定射程内路面结界点；开波就绪，其后每120帧可布一枚，存在80帧。首名地上敌人进入半径64触发：最多3敌减速30%持续40帧，并给结界附近最近3名存活守卫3盾。",
         "design":"原创两头身暖杏色星芒发饰拟人，纸叶围巾和小册子，棕色线条；与现有团子伙伴同等简洁比例，不使用写实人脸或复杂金属服装。"},
    ]
    forms=[
        {"id":"deepseek_fan","actor":"deepseek","name":"分流潮线","effect":"潮汐目标上限3→5，后推48→32；普通攻击保持。"},
        {"id":"deepseek_pool","actor":"deepseek","name":"停泊泡湾","effect":"取消后推；技能在目标处生成半径96、持续60帧、减速30%的地面区，每位引路员只留最新一处。"},
        {"id":"claude_fold","actor":"claude","name":"折页护角","effect":"结界护盾3→4，守卫目标3→2，触发半径64→48；减速保持。"},
        {"id":"claude_trap","actor":"claude","name":"纸叶绊脚","effect":"结界不再授盾；敌人上限3→4、减速30%→40%、持续40→60帧，半径64→80。"},
    ]
    tools=[
        {"id":"whistle_focus","name":"哨声集火","unlock_after":None,"target":"enemy","icon":"s4_command_focus","effect":"沿用S4：选一名可选敌人，标记60帧；射程限制及近战既有阻挡优先。"},
        {"id":"radish_aid","name":"救急萝卜","unlock_after":None,"target":"guardian","icon":"s4_command_aid","effect":"沿用S4：回复受伤存活守卫6生命，不复活、不治疗仓库或目标物。"},
        {"id":"bean_bomb","name":"爆豆荚","unlock_after":"L04","target":"ground","icon":"s5_tool_bomb","radius":96,"effect":"半径96内可选地上敌人受12普通伤害，计护甲，按稳定ID同帧结算。"},
        {"id":"radish_decoy","name":"萝卜诱饵","unlock_after":"L02","target":"road","icon":"s5_tool_decoy","radius":80,"effect":"半径80内最多3名未被守卫阻挡的地上敌人停留30帧；不改变路线与任务越线记录。"},
        {"id":"grass_hedge","name":"临时草篱","unlock_after":"L05","target":"road","icon":"s5_tool_hedge","radius":72,"effect":"半径72内最多3名未被守卫阻挡的地上敌人定身40帧；仅施放瞬间选取，草篱不封死导航。"},
    ]
    upgrades=[
        ("tidal_power","潮音叶刃","uncommon","引路员普通伤害+1"),
        ("tidal_push","回潮余力","rare","存在后推时距离+16，最多80；停泊泡湾形态时不进入候选"),
        ("paper_range","展开书页","common","结界师攻击与结界点可设置范围+30"),
        ("paper_shield","叠纸护身","rare","结界授盾+1，最终盾总上限6；纸叶绊脚形态时不进入候选"),
        ("harvest_guard","丰收共鸣","epic","每次真实主田收获，使当前存活守卫的普通攻击/治疗/节拍剩余冷却减10帧，最低0；不降低技能冷却"),
        ("last_basket","最后一筐","epic","每波仓库首次真实损血后，下一帧给仍存活守卫各3盾；不由目标物损血或营地盾吸收触发"),
    ]
    common={"bite","herbs","repair","thick_hide","wide_heal","food_bonus","leaf_edge","wide_fog","s3_bell_range"}
    rare={"double_block","harvest_bonus"}
    rarity={u["id"]:("common" if u["id"] in common else "rare" if u["id"] in rare else "uncommon") for u in content["upgrades"]}
    rarity.update({i:r for i,_,r,_ in upgrades})
    recipes=[
        {"id":"leaf_roll","name":"叶叶卷","materials":{"leaf":1}},
        {"id":"root_bun","name":"萝卜小包","materials":{"root":1}},
        {"id":"bean_cookie","name":"豆豆饼","materials":{"bean":1}},
        {"id":"garden_plate","name":"小院拼盘","materials":{"leaf":1,"root":1,"bean":1}},
    ]
    wish_specs=[
        ("deepseek",1,"第一道小浪花",{"root":1},"pet","想收下一颗萝卜，再轻轻摸摸鲸帽。","它把萝卜摆成一艘小船，指给你看今天第一朵浪花。"),
        ("deepseek",2,"接住一颗豆豆",{"leaf":1,"bean":1},"play_pea","带上叶菜和豆粒，陪它接一次豆豆。","鲸帽晃了晃，豆豆稳稳落进小碗，它把最圆的一颗留给你。"),
        ("deepseek",3,"潮声里的点心",{"root":1,"bean":1},"meal","收下两种菜，再分享一份亲手做的料理。","小院没有海，它却说今晚的风有海边点心摊的味道。"),
        ("claude",1,"纸页上的露珠",{"leaf":1},"water","给叶菜浇一次水，留一片叶子作书签。","它没有擦掉纸上的水印，而是把那一圈露珠画成了太阳。"),
        ("claude",2,"滚回来的小球",{"root":1,"bean":1},"play_ball","准备两份蔬菜，陪它玩一次滚球。","球滚回来时多带了一片小叶子，它认真把这次接球记进小册子。"),
        ("claude",3,"一起完成的小菜谱",{"leaf":1,"bean":1},"meal","把叶菜和毛豆收好，再分享一份料理。","小册子多了一页菜谱，最后一行只写着：下次也一起。"),
    ]
    wishes=[]
    for actor,tier,title,mats,action,request,story in wish_specs:
        kind=("photo","hanging","theme")[tier-1]
        wishes.append({"id":f"wish_{actor}_{tier}","actor":actor,"tier":tier,"title":title,"materials":mats,"action":action,"request":request,"story":story,
                       "parent":None if tier==1 else f"wish_{actor}_{tier-1}","reward_kind":kind,"reward_alias":f"s5_{kind}_{actor}"})
    routes=route_specs()
    level_specs=[
        ("L01","survive",["R01","R02"],[],"首次固定R01/A，演示成熟萝卜、布阵与第一张奖励卡"),
        ("L02","survive",["R01","R02","R03"],["gate","decoy"],"首次在第1波后演示免费切岔路；后续切换按普通费用"),
        ("L03","survive",["R01","R02","R03","R04"],["highground"],"保留第3波幼苗可选目标；首通解锁DeepSeek"),
        ("L04","survive",["R05","R06","R07"],["wetland","bomb"],"地形与爆豆荚各有暂停图示，之后组合"),
        ("L05","harvest",["R05","R06","R08"],["fertile","hedge"],"最终波守住且真实收获至少2株；初始成熟萝卜计1"),
        ("L06","escort",["R05","R06","R07","R08"],["cart"],"第2波起护送运菜车；幼苗可选目标保留；首通解锁Claude"),
        ("L07","survive",["R09","R10","R11"],["seal"],"复习地形与结界定位，史诗改良进入普通候选池"),
        ("L08","dual",["R09","R10","R12"],["dual_granary"],"上、下路线分别抵达粮筐A/B，每筐6血，任一归零失败"),
        ("L09","dual",["R09","R10","R11","R12"],[],"双粮筐、地形和岔路组合；保留幼苗奖励，不再加护送与收获硬目标"),
        ("C01","survive",["R01","R02","R03","R04"],[],"保留分裂来客挑战与S4波次"),
        ("C02","escort",["R05","R06","R07","R08"],[],"运菜车与分流组合"),
        ("C03","dual",["R09","R10","R11","R12"],[],"仍为4守卫上限，考验四席分配"),
    ]
    levels=[]
    for id,goal,pool,teach,note in level_specs:
        old=next(l for l in content["levels"] if l["id"]==id)
        terrains=[] if id in ('L01','L02') else ['highground'] if id=='L03' else ['highground','wetland'] if id=='L04' else ['highground','wetland','fertile']
        levels.append({"id":id,"name":old["name"],"route_pool":pool,"goal":goal,"teach":teach,"note":note,"enabled_terrain":terrains,"allow_gate_switch":id!='L01',"team_cap":old["team_cap"],
                       "waves":old["waves"],"initial_food":old["initial_food"],"hp_multiplier":old["hp_multiplier"],
                       "elite_offer":old.get("elite_offer",False),"seedling_objective":old.get("seedling_objective",False)})
    p={"version":"S5-PLAN-1.0","date":DATE,"status":"proposed_document_only","content_version":"GG1.3.0-s5","schema":5,
       "snapshot_file":SNAPSHOT.name,"snapshot_sha256":sha(SNAPSHOT),"scope":"Complete S5; no prototype delivery or further user gate for internal iterations; this turn documents only",
       "modes":{"main":{"minimum":[1280,720],"combat_multiplier":[1,1.5,2,3],"life_clock":False},"garden":{"sizes":[[480,300],[720,450]],"combat_paused":True,"life_clock":True},"pet":{"size":[160,192],"large_size":[240,288],"menu_size":[280,320],"combat_paused":True,"life_clock":True}},
       "clock":{"simulation_hz":20,"one_authority":True,"offline_progress":False,"hidden_progress":False,"max_steps_per_render":12,"real_dt_pause_threshold":2},
       "companions":ACTORS,"npc_added":npcs,"forms_added":forms,"tools":tools,"tool_system":{"equipped":2,"baseline_capacity":2,"talent_capacity":3,"restore_per_wave":1},
       "upgrades_added":[{"id":i,"name":n,"rarity":r,"effect":e} for i,n,r,e in upgrades],"rarity_by_upgrade":rarity,
       "rarities":[{"id":"common","name":"普通","weight":55,"color":"#f4ebdb","unlock_after":None},{"id":"uncommon","name":"精良","weight":28,"color":"#cbdfea","unlock_after":None},{"id":"rare","name":"稀有","weight":14,"color":"#ddd1ed","unlock_after":"L03"},{"id":"epic","name":"史诗","weight":3,"color":"#ecd494","unlock_after":"L06"}],
       "route_system":{"grid":[15,8],"cell":56,"offset":[60,88],"gate_change_cost":2,"gate_changes_per_preparation":1,"initial_choice_cost":0,"history_exclude":2,"seed_algorithm":"FNV-1a32(UTF8 S5|unsigned_seed_decimal|level_id|stream), xorshift32(13,17,5); mask each step, zero seed uses 0x6d2b79f5; store resolved geometry","frozen_retry":True},"routes":routes,"levels":levels,
       "terrain":{"highground":{"attack_radius_add":32,"interval_multiplier":1.1,"roles":["longneck","mushroom","deepseek","claude"]},"wetland":{"slow":0.15,"maximum_slow":0.5,"affects_underground":False},"fertile":{"food_per_harvest_add":1}},
       "goals":{"harvest":{"count":2,"initial_mature_counts":True},"escort":{"hp":6,"spawn_wave":2,"speed":24,"contact_radius":28,"hit_per_enemy":1,"completion_required":True},"dual":{"hp_each":6,"any_zero_fails":True,"repair":2,"total_food_cost":2}},
       "camp":{"plots":1,"material_caps":{"leaf":3,"root":3,"bean":3},"supply_cap":3,"meal_total_cap":6,"free_snack":True,"friendship_max":3,"wish_total":24,"visitor_total":6,"cooking_steps":3,"minigame_seconds":15,"minigame_ids":["play_pea","play_ball"],"taste_records":32,"auto_care_default":False,"actor_match_required":True},
       "recipes":recipes,"wishes_added":wishes,"favorite_meals":dict(zip(ACTORS,["root_bun","leaf_roll","leaf_roll","bean_cookie","garden_plate","bean_cookie","bean_cookie","leaf_roll"])),
       "life_clips":[{"name":n,"frames":f,"fps":fps,"loop":loop,"use":use} for n,f,fps,loop,use in LIFE],
       "battle_clips":[{"name":n,"frames":f,"fps":fps,"loop":loop} for n,f,fps,loop in BATTLE]}
    dump(PLAN,p)
    images=[];resources=[]
    def add(id,tail,canvas,kind,use,frames=1):
        images.append({"id":id,"target":"res://assets/garden_guard_s5/"+tail,"canvas":canvas,"kind":kind,"method":"imagegen" if tail.endswith(".png") else "native_svg","frames":frames,"use":use,"status":"required_not_created","sha256":None})
    for actor,name in zip(ACTORS,NAMES):
        clips=[]
        for n,f,fps,loop,use in LIFE:
            alias=f"s5_life_{actor}_{n}";add(alias,f"life/{actor}/{n}.png",[128*f,128],"life",name+"："+use,f)
            clips.append({"name":n,"source_alias":alias,"frames":f,"fps":fps,"loop":loop,"cell":[128,128]})
        resources.append({"id":f"life_{actor}","actor":actor,"context":"life","target":f"res://assets/animations/garden_guard/s5/life/{actor}.tres","clips":clips})
    for npc in npcs:
        clips=[];actor=npc["id"]
        for n,f,fps,loop in BATTLE:
            alias=f"s5_battle_{actor}_{n}";add(alias,f"battle/{actor}/{n}.png",[128*f,128],"battle",npc["name"]+"战斗动作 "+n+"；技能、伤害和退场由模型先提交",f)
            clips.append({"name":n,"source_alias":alias,"frames":f,"fps":fps,"loop":loop,"cell":[128,128]})
        resources.append({"id":actor,"actor":actor,"context":"battle","target":f"res://assets/animations/garden_guard/s5/battle/{actor}.tres","clips":clips})
        add(f"s5_portrait_{actor}",f"portraits/{actor}.png",[128,128],"portrait",npc["name"]+"头像：卡片、图鉴、解锁与心愿共用")
        add(f"s5_photo_{actor}",f"album/{actor}.png",[384,256],"collection",npc["name"]+"第一阶段伙伴照片，原画不烘焙文字")
    for id,use in [("bean_burst","爆豆荚范围爆散"),("decoy_leaf","诱饵聚拢提示"),("hedge_grow","草篱定身起效"),("tide_wave","DeepSeek潮线推进方向，首格亦可作停泊泡湾静态标记"),("paper_seal","Claude结界首格为待机纸叶标记，触发后播放四格"),("catch_spark","小游戏接住玩具的反馈")]:
        alias="s5_fx_"+id;add(alias,f"fx/{id}.png",[512,128],"fx",use+"，仅表现已成功业务事件",4)
        resources.append({"id":"fx_"+id,"context":"fx","target":f"res://assets/animations/garden_guard/s5/fx_{id}.tres","clips":[{"name":"play","source_alias":alias,"frames":4,"fps":12,"loop":False,"cell":[128,128]}]})
    for crop,name in [("leafy","叶菜"),("daikon","萝卜"),("edamame","毛豆")]:add("s5_growth_"+crop,f"crops/{crop}_middle.png",[64,64],"growth",name+"中期生长；前期复用sprout_icon，成熟复用原作物图")
    for skin,name in [("yard","小院"),("bamboo","竹篱"),("storehouse","萝卜仓")]:
        add("s5_backdrop_"+skin,f"routes/{skin}/backdrop.svg",[960,540],"route",name+"不含道路、守位或烘焙文字的底景")
        for tile,meaning in [("straight","直路"),("corner","转弯"),("tee","三通"),("cross","十字"),("entry","入口"),("exit","终点")]:
            add(f"s5_road_{skin}_{tile}",f"routes/{skin}/{tile}.svg",[128,128],"route",name+meaning+"；按路网连接掩码旋转/拼接，运行时显示56×56")
    simple=[
        ("highground","terrain",128,128,"高台守位，标出远程射程增益和节奏代价"),("wetland","terrain",128,128,"湿地路面，地上移动减速"),("fertile","terrain",128,128,"沃土田格，每次主田收获额外1粮"),
        ("gate_open","terrain",128,128,"当前开放岔路"),("gate_closed","terrain",128,128,"关闭岔路及可切换把手"),("bridge","terrain",128,128,"桥头路面，规则同普通道路"),
        ("cart_ok","objectives",128,128,"运菜车正常状态，生命条由UI绘制"),("cart_broken","objectives",128,128,"运菜车目标失败，柔和散落蔬菜"),
        ("basket_ok","objectives",128,128,"双粮筐的正常状态，A/B文字由UI绘制"),("basket_hurt","objectives",128,128,"粮筐受损提示，A/B与血量由UI绘制"),("goal_flag","objectives",48,48,"本关硬目标标记"),
    ]
    for id,folder,w,h,use in simple:add("s5_"+id,f"{folder}/{id}.svg",[w,h],folder,use)
    for id in ["common","uncommon","rare","epic","form"]:add("s5_card_"+id,f"ui/card_{id}.svg",[320,440],"card","不透明"+id+"卡框；12像素九宫格边距，等级文字、图标和数字由UI绘制")
    for id in ["bomb","decoy","hedge"]:add("s5_tool_"+id,f"ui/tool_{id}.svg",[48,48],"tool",next(t["name"] for t in tools if t["icon"]=="s5_tool_"+id)+"快捷栏与卡片图标")
    for f in forms:add("s5_form_"+f["id"],f"ui/form_{f['id']}.svg",[48,48],"form",f["name"]+"互斥改造图标")
    for u in p["upgrades_added"]:add("s5_upgrade_"+u["id"],f"ui/upgrade_{u['id']}.svg",[48,48],"upgrade",u["name"]+"普通改良图标")
    for r in recipes:add("s5_meal_"+r["id"],f"camp/meal_{r['id']}.svg",[64,64],"meal",r["name"]+"；制作选择、食物栏、投喂与口味记录共用")
    for id,use in [("snack","免费小点心，与材料萝卜区分"),("ball","滚球玩具"),("pea","接豆豆玩具，与可消耗豆粒区分"),("affection","摸头反应气泡"),("sleep","睡意气泡"),("goal_slot","材料需求格，不烘焙数量"),("wish_done","心愿已满足状态"),("inventory_full","材料或料理已满状态")]:add("s5_camp_"+id,f"camp/{id}.svg",[48,48],"camp",use)
    for actor in ["deepseek","claude"]:
        add("s5_hanging_"+actor,f"camp/hanging_{actor}.svg",[64,64],"collection",actor+"第二阶段挂饰，使用原三槽")
        add("s5_theme_"+actor,f"camp/island_{actor}.svg",[480,240],"collection",actor+"第三阶段营地配色，保持原岛形与交互布局")
    for id,use in [("main","返回主战斗"),("garden","进入小院"),("pet","进入最小桌宠")]:add("s5_mode_"+id,f"ui/mode_{id}.svg",[48,48],"mode",use)
    for id,use in [("route_preview","查看下波路线与地形"),("relocate","准备期搬动已有守卫"),("meal_menu","打开做饭与食物栏"),("play_menu","选择接豆豆或滚球")]:add("s5_"+id,f"ui/{id}.svg",[48,48],"ui",use)
    add("s5_cooking_board","camp/cooking_board.svg",[128,96],"camp","料理材料操作台，数量和确认由UI绘制")
    add("s5_cook_pot","camp/cook_pot.svg",[96,96],"camp","三次搅拌的锅具，手势由程序显示")
    audio=[{"id":"s5_"+id,"target":f"res://assets/audio/s5/{id}.wav","use":use,"format":"44100Hz / PCM16 / mono / <=2s","status":"required_not_created","sha256":None} for id,use in [
        ("route_gate","岔路切换成功"),("bean_burst","爆豆荚命中"),("decoy","诱饵施放"),("hedge","草篱施放"),("tide","潮线起效"),("paper_seal","结界触发"),("cook_done","料理事务完成"),("pet_eat","有效投喂反馈"),("pet_play","接住玩具"),("pet_sleep","睡觉切换"),("new_friend","新伙伴解锁"),("card_flip","奖励卡片出现，不抢占连续奖励")]]
    inherited=[{"id":id,"target":target,"sha256":sha(WORK/"game"/target.removeprefix("res://")),"status":"inherited_s4_read_only","use":inherited_use(id,target)} for id,target in library["textures"].items()]
    a={"version":"S5-ASSET-PLAN-1.0","date":DATE,"status":"proposed_not_approval","snapshot_sha256":sha(SNAPSHOT),"inherited_images":inherited,
       "new_images":images,"new_resources":resources,"new_audio":audio,
       "excluded_concept_art":[{"id":"s5_design_deepseek","canvas":[1024,1024],"use":"角色定稿与配色参考，不直接进运行库"},{"id":"s5_design_claude","canvas":[1024,1024],"use":"角色定稿与配色参考，不直接进运行库"}]}
    a["expected"]={"new_images":len(images),"new_png":sum(x["target"].endswith('.png') for x in images),"new_svg":sum(x["target"].endswith('.svg') for x in images),
                   "total_images":188+len(images),"total_png":99+sum(x["target"].endswith('.png') for x in images),"total_svg":89+sum(x["target"].endswith('.svg') for x in images),
                   "total_resources":19+len(resources),"total_clips":61+sum(len(x["clips"]) for x in resources),"total_frames":197+sum(c["frames"] for r in resources for c in r["clips"]),"total_wav":22+len(audio)}
    dump(ASSETS,a)
    print(json.dumps(a["expected"],ensure_ascii=False))


def validate(p,a):
    snap=json.loads(SNAPSHOT.read_text(encoding="utf8"));checks=[]
    def check(name,good):
        checks.append({"check":name,"passed":bool(good)})
        if not good:raise ValueError(name)
    check("documents-only state and immutable input hash",p["status"]=="proposed_document_only" and a["status"]=="proposed_not_approval" and p["snapshot_sha256"]==a["snapshot_sha256"]==sha(SNAPSHOT))
    check("actual input is implemented S4",snap["content"]["status"]=="implemented_s4" and len(snap["library"]["textures"])==188)
    check("three modes, one clock and no offline catch-up",set(p["modes"])=={"main","garden","pet"} and p["clock"]["one_authority"] and not p["clock"]["offline_progress"])
    check("speed cycle unchanged",p["modes"]["main"]["combat_multiplier"]==[1,1.5,2,3])
    check("eight companions and two complete new NPCs",len(p["companions"])==8 and {n["id"] for n in p["npc_added"]}=={"deepseek","claude"})
    check("ten forms and twenty-two ordinary upgrades",len(snap["rules"]["forms"])+len(p["forms_added"])==10 and len(snap["content"]["upgrades"])+len(p["upgrades_added"])==22)
    check("rarity data closes over all ordinary upgrades",set(p["rarity_by_upgrade"])=={u["id"] for u in snap["content"]["upgrades"]+p["upgrades_added"]} and set(p["rarity_by_upgrade"].values())=={r["id"] for r in p["rarities"]})
    check("five tools and two equipped slots",len(p["tools"])==5 and p["tool_system"]["equipped"]==2)
    check("twelve road recipes and two gates each",len(p["routes"])==12 and all(len(r["variants"])==2 for r in p["routes"]))
    geometry_cases=0
    for r in p["routes"]:
        pads={tuple(x) for x in r["pad_cells"]}
        check_name=r["id"]+" geometry"
        for v in r["variants"]:
            for dual in (False,True):
                roads=[]
                for lane,points in enumerate(v["paths"]):
                    path=dual_path(points,lane) if dual else points
                    cells=expand(path);geometry_cases+=1;roads.append(cells)
                    assert cells[0]==(0,1 if lane==0 else 6)
                    assert cells[-1]==((14,2 if lane==0 else 5) if dual else (14,4))
                    assert len(cells)==len(set(cells)),check_name+" self-overlap"
                    assert all(0<=x<15 and 0<=y<8 for x,y in cells)
                    assert not set(cells)&pads
                    assert sum(any(abs(px-x)+abs(py-y)==1 for x,y in cells) for px,py in pads)>=1
                assert roads[0] and roads[1]
        assert len(pads)=={"M01":6,"M02":8,"M03":10}[r["world"]]
    check("96 lane geometries continuous, bounded, acyclic and have melee coverage",geometry_cases==96)
    check("12 missions / 57 preserved S4 waves",len(p["levels"])==12 and sum(len(l["waves"]) for l in p["levels"])==57)
    check("82 baseline mission/recipe/gate combinations",sum(len(l["route_pool"])*2 for l in p["levels"])==82)
    check("four rarity counts match the 22 ordinary upgrades",{r:sum(v==r for v in p["rarity_by_upgrade"].values()) for r in ('common','uncommon','rare','epic')}=={'common':10,'uncommon':6,'rare':4,'epic':2})
    check("road sprites and actor heads have board margins",p['route_system']['cell']==56 and p['route_system']['offset']==[60,88] and 88+7*56<=480)
    check("terrain introductions are explicit per mission",all('enabled_terrain' in l and 'allow_gate_switch' in l for l in p['levels']) and p['levels'][0]['enabled_terrain']==[])
    check("every recipe has two visible wetland cells",all(len(r['wetland_cells'])==2 for r in p['routes']))
    route_ids={r["id"] for r in p["routes"]}
    for l in p["levels"]:
        old=next(x for x in snap["content"]["levels"] if x["id"]==l["id"])
        assert l["waves"]==old["waves"] and set(l["route_pool"])<=route_ids and l["route_pool"]
    check("exact queues and route-pool references",True)
    check("four explicit objective types and C03 four-unit cap",{l["goal"] for l in p["levels"]}=={"survive","harvest","escort","dual"} and p["levels"][-1]["team_cap"]==4)
    check("four recipes and capped material quantities",len(p["recipes"])==4 and all(set(r["materials"])<=set(p["camp"]["material_caps"]) for r in p["recipes"]))
    check("24 wishes and eight actors",len(snap["rules"]["wishes"])+len(p["wishes_added"])==24 and all(sum(w["actor"]==id for w in p["wishes_added"])==3 for id in ("deepseek","claude")))
    check("14 life clips /52 frames per companion",len(p["life_clips"])==14 and sum(c["frames"] for c in p["life_clips"])==52)
    check("32 tasting records, 2 games and 6 meal cap",p["camp"]["taste_records"]==len(p["companions"])*len(p["recipes"]) and len(p["camp"]["minigame_ids"])==2 and p["camp"]["meal_total_cap"]==6)
    images=a["new_images"];aliases={x["id"] for x in images};inherited={x["id"] for x in a["inherited_images"]}
    check("212 new images:137 PNG and75 SVG",len(images)==212 and sum(x["target"].endswith('.png') for x in images)==137 and sum(x["target"].endswith('.svg') for x in images)==75)
    check("new aliases and paths unique, isolated from inherited files",len(aliases)==len({x["target"] for x in images})==len(images) and not aliases&inherited and all(x["target"].startswith('res://assets/garden_guard_s5/') for x in images))
    check("new art and sounds not represented as already produced",all(x["status"]=="required_not_created" and x["sha256"] is None for x in images+a["new_audio"]))
    check("112 complete life clip files",sum(x["kind"]=="life" for x in images)==112 and len([r for r in a["new_resources"] if r["context"]=="life"])==8)
    by_alias={x["id"]:x for x in images}
    for r in a["new_resources"]:
        for c in r["clips"]:
            source=by_alias[c["source_alias"]]
            assert source["canvas"]==[c["frames"]*128,128] and c["cell"]==[128,128] and c["fps"]>0
    check("every animation binds a declared source, exact grid, FPS and loop",True)
    check("all wish rewards and tool icons have sources",all(w["reward_alias"] in aliases for w in p["wishes_added"]) and all(t["icon"] in aliases|inherited for t in p["tools"]))
    check("complete output totals",a["expected"]=={"new_images":212,"new_png":137,"new_svg":75,"total_images":400,"total_png":236,"total_svg":164,"total_resources":35,"total_clips":191,"total_frames":689,"total_wav":34})
    check("inherited image bytes still match",all(sha(WORK/"game"/x["target"].removeprefix('res://'))==x["sha256"] for x in a["inherited_images"]))
    check("S4 runtime, policies, documents and packages unchanged",protected_hashes()==snap["protected_files"])
    if DOC.exists() and MANUAL.exists():
        manual=MANUAL.read_text(encoding='utf8');doc=DOC.read_text(encoding='utf8')
        check("every new and inherited image target appears in manual",all(x["target"] in manual for x in images+a["inherited_images"]))
        check("every new resource and sound target appears in manual",all(x["target"] in manual for x in a["new_resources"]+a["new_audio"]))
        check("full scope, migration and no prototype gate documented",all(s in doc for s in ("不设置小试玩版","schema5","DeepSeek","Claude","单一权威时钟","212","完整S5")))
    report={"version":p["version"],"date":DATE,"passed":len(checks),"failed":0,"checks":checks,"geometry_lane_cases":geometry_cases,"s4_protected_files_unchanged":True,
            "scope":"Proposed document/data consistency and inherited bytes only; not S5 art, gameplay, balance, native windows, migration runtime or release acceptance."}
    (ROOT/'validation').mkdir(exist_ok=True);dump(ROOT/'validation/s5_plan_checks.json',report)
    print(json.dumps({k:report[k] for k in ('passed','failed','geometry_lane_cases','s4_protected_files_unchanged')}))


def manual_text(p,a):
    out=["# S5 素材制作与调用手册","",f"版本 S5-ASSET-PLAN-1.0　日期 {DATE}　状态 完整制作合同，未制作、未导入、未批准","",
         "本手册由s5_asset_plan.json展开，随S5完整设计一起使用。计划不是活动登记或导入许可。本轮没有生成任何S5图像、声音或Godot资源。S4原188图、22音效和19动画资源保持实际哈希。","",
         "## 1 分类与用途","",
         "life：八位伙伴生活动作，供小院和最小桌宠共用；battle：两位新守卫的战斗动作，仅主战场使用；portrait：解锁、卡片、心愿与图鉴；collection：照片、挂饰与营地配色；growth：三作物中期状态；route与terrain：路网拼接、背景、地形和岔路；objectives：目标物；card、tool、form、upgrade、meal、mode、ui、camp：原生SVG界面和物件；fx：一次成功模型事件的表现。","",
         "先根据业务状态选稳定ID，再由集中素材库查路径。主战斗使用battle资源；小院/桌宠使用life资源，不能把攻击动作当作吃饭。文字、数量、等级、冷却和血条由Godot UI绘制。","",
         "## 2 统一制作合同","",
         "角色源格128×128，脚底锚点(64,112)，横条由左至右、零margin。PNG有真实alpha，无烘焙文字、网格线、水印或预览拼图。生活动作中食物/手/玩具若需随动作位移，使用独立道具节点；角色图不夹带不可控指针。","",
         "以现有六守卫成品和S4新角色的线条、奶油高光为参考。先定稿DeepSeek和Claude两张研究设定板，再按角色逐动作生成；它们是本作原创品牌意象拟人设定，造型与玩法不宣称来自官方角色设定。设定板不进入运行库、不计212图。","",
         "PNG按内置image_gen工作流制作，生成前实际查看参考图；逐动作保持同一参考与锚点，先验侧向姿态和动作连续性，再整理横条。不能把换色、缩放或单张平移当作新的完整生活动作。SVG沿用项目现有矢量体系，WAV原创合成并做峰值与听感复核。","",
         "每项保存提示词、工具和参数、原输出、候选、定稿、处理记录、画布、帧格、SHA-256及来源许可。研究资料放research/garden-guard/s5/；运行文件只能放本手册目标res路径。工具不可用时报告缺口并保留成果，不静默调用外部API或替换未经授权的来源。","",
         "## 3 八位伙伴生活动作","",
         "八位角色ID："+"、".join(p['companions'])+"。每位14动作、52帧；共112条动作、416帧。摸头采用start→loop→end，睡觉采用sleep_start→sleep_loop→wake，拖起使用held→land；生活idle/walk独立于战斗版本。"]
    for c in p['life_clips']:out += ["",f"- {c['name']}：{c['frames']}格，{c['fps']} FPS，{'循环' if c['loop'] else '单次'}。{c['use']}。"]
    out += ["","## 4 两位新NPC战斗动作",""]
    for c in p['battle_clips']:out += [f"- {c['name']}：{c['frames']}格，{c['fps']} FPS，{'循环' if c['loop'] else '单次'}；两位角色各一条。"]
    out += ["","## 5 新增212图逐项清单","","全部required_not_created，SHA暂为空；成品批准后另建S5实际登记，不把本计划变为自动刷新的policy。"]
    for x in a['new_images']:
        out += ["",f"- {x['id']} · {x['kind']} · {x['canvas'][0]}×{x['canvas'][1]} · {x['method']} · {x['frames']}帧。{x['use']}。",f"目标：{x['target']}"]
    out += ["","## 6 十六份新增SpriteFrames调用",""]
    for r in a['new_resources']:
        out += ["",f"### {r['id']} · {r['context']}","",f"目标：{r['target']}"]
        for c in r['clips']:out += [f"- {c['name']} → {c['source_alias']}，{c['frames']}×128横条，{c['fps']} FPS，{'循环' if c['loop'] else '单次'}。"]
    out += ["","## 7 十二项新增音效",""]
    for x in a['new_audio']:out += [f"- {x['id']}：{x['use']}；{x['format']}。目标：{x['target']}"]
    out += ["","## 8 S4原188图只读继承","","以下为实际集中素材库别名与目标路径；SHA在s5_asset_plan.json逐项保存。场景继承原用法。主战斗旧六守卫、所有旧来客、原作物成熟图、原12天赋/6改造/16普通改良图标、旧照片/装饰和音效都不覆盖。原三张整幅道路图仅供冻结S4现场，新S5路网使用模块素材。"]
    for x in a['inherited_images']:out += [f"- {x['id']} · {x.get('use','S4原用途只读继承')} → {x['target']}"]
    out += ["","## 9 调用与验收边界","",
            "主田/小院：剩余时间或过波成长不足1/3显示原sprout_icon，1/3至成熟前用s5_growth_<crop>，成熟用原对应作物图。倒计时、产物和是否可收以模型为准。八位生活actor的素材通过selected_companion_id与life context定位；三种窗口切换不更换身份或新建第二份生产状态。","",
            "稀有卡框用s5_card_<rarity>；路线改造统一s5_card_form。动态卡面从候选ID查角色/图标及当前→选择后的实际数值，颜色之外必须显示等级字样。图标不承载内部字段或模糊金币含义。","",
            "地形底图从已解析格子与道路连接掩码选择；入口、出口、目标物、守位是独立层。旧整幅道路图不与S5道路重复叠加。静态桥不意味着有桥梁耐久机制。","",
            "结界等待期间显示paper_seal横条第0格与原生范围轮廓，触发再播放四格；停泊泡湾使用tide_wave首格为静态中央标记、原生半透明范围与剩余时限。实际范围/时限由模型给出，不能把图标拉伸当作地形。摸头/投喂/陪玩/拖起/睡觉均从life动作按状态调用，烹饪锅具仅做程序搅拌表现。","",
            "动画/粒子/音效只消费已提交的事件ID。reduced_motion跳过动作、快速保存、关闭面板或窗口切换均不得再次发奖、扣材料、投喂、伤害或推进计时。","",
            "最终400图（236 PNG/164 SVG）、35资源、191动画689帧、34 WAV。16份新增资源包含8生活、2战斗和6特效。设定板、预览和研究输出不计数。实施时新增独立catalog/generated-art/audio/policy_s5并保留原S1-S4事实；严格资源检查、真实Windows和玩家理解测试分别报告。"]
    return '\n'.join(out)+'\n'


def appendix(p,a):
    out=["## 附录 A 十二套路线与十二关配置","","坐标为15×8网格中的格子；像素位置=(60+56x,88+56y)。保留头顶与场景边缘空间。A/B两组完整折点明确存于s5_plan.json。箭头连接仅为行走轨迹，玩家不能任意放墙封路。"]
    for r in p['routes']:
        out += ["",f"### {r['id']} {r['name']}","",f"守位{len(r['pad_cells'])}，人数{r['team_cap']}；高台守位序号{r['highground_pad']}（从0起），沃土田格{r['fertile_plot']}。"]
        for v in r['variants']:
            paths=['→'.join(f"({x},{y})" for x,y in path) for path in v['paths']]
            out += [f"- {v['id']}上路：{paths[0]}。",f"- {v['id']}下路：{paths[1]}。"]
        out += ["守位格："+'、'.join(f"({x},{y})" for x,y in r['pad_cells'])+"；湿地格："+'、'.join(f"({x},{y})" for x,y in r['wetland_cells'])+"。"]
    out += ["","### A.1 关卡与57波","","每关完整逐只队列在s5_plan.json的levels中；本次先保留S4的57波实际出场与倍率，用新空间/目标改变决策，实施时须实战校准并记录balance_revision。"]
    for l in p['levels']:out += ["",f"- {l['id']} {l['name']}：{len(l['waves'])}波，{l['team_cap']}人，初粮{l['initial_food']}，生命倍率{l['hp_multiplier']}；目标{l['goal']}，路线池{'/'.join(l['route_pool'])}。{l['note']}。"]
    out += ["","## 附录 B 完整角色动作合同","","生活资源命名res://assets/animations/garden_guard/s5/life/<actor>.tres，八个actor分别为bigmouth、healer、longneck、fog、mushroom、bell、deepseek、claude。源图路径res://assets/garden_guard_s5/life/<actor>/<clip>.png，别名s5_life_<actor>_<clip>。每格128×128，脚底(64,112)，零margin，横向从左至右。"]
    for c in p['life_clips']:out += ["",f"- {c['name']}：{c['frames']}格，{c['fps']} FPS，{'循环' if c['loop'] else '单次'}；{c['use']}。"]
    out += ["","两位新NPC战斗资源res://assets/animations/garden_guard/s5/battle/<actor>.tres，源图res://assets/garden_guard_s5/battle/<actor>/<clip>.png，别名s5_battle_<actor>_<clip>。"]
    for c in p['battle_clips']:out += [f"- {c['name']}：{c['frames']}格，{c['fps']} FPS，{'循环' if c['loop'] else '单次'}。"]
    out += ["","## 附录 C 新改造、改良与六条心愿",""]
    for f in p['forms_added']:out += [f"- {f['id']}／{f['name']}（{f['actor']}）：{f['effect']}"]
    for u in p['upgrades_added']:out += [f"- {u['id']}／{u['name']}／{u['rarity']}：{u['effect']}。"]
    for w in p['wishes_added']:
        out += ["",f"### {w['id']} {w['title']}","",f"前置{w['parent'] or '无'}；材料"+'、'.join(f"{k}×{v}" for k,v in w['materials'].items())+f"；互动{w['action']}。奖励{w['reward_alias']}。",w['request'],w['story']]
    out += ["","## 附录 D 非生活动作素材与调用索引","","全部required_not_created；不代表已生成。112条生活源图按附录B的完整actor×clip笛卡尔积制作，另外100图如下。逐项SHA、全部188图继承路径和212项新图的展开清单见随附素材手册与s5_asset_plan.json。"]
    for x in a['new_images']:
        if x['kind']=='life':continue
        relative=x['target'].removeprefix('res://assets/garden_guard_s5/')
        out += ["",f"- {x['id']}：{x['canvas'][0]}×{x['canvas'][1]}；{x['use']}。路径：{relative}"]
    out += ["","### D.1 六个特效资源与十二项声音","","特效源图每条512×128四格，play单次12 FPS；资源路径res://assets/animations/garden_guard/s5/fx_<id>.tres。特效ID：bean_burst、decoy_leaf、hedge_grow、tide_wave、paper_seal、catch_spark。"]
    for x in a['new_audio']:out += [f"- {x['target']}：{x['use']}；44100Hz/PCM16/mono，最长2秒，无削波，桌边遵从静音。"]
    return '\n'.join(out)+'\n'


def render(p):
    import build_documents as base
    from reportlab.platypus import Paragraph,Preformatted,Flowable,KeepTogether
    from reportlab.lib import colors
    class Sketch(Flowable):
        def __init__(self,kind):
            super().__init__();self.kind=kind;self.width=base.WIDTH;self.height={'windows':125,'routes':175,'cards':160}[kind]
        def draw(self):
            c=self.canv
            if self.kind=='windows':
                labels=[('主战场','路线 · 布阵 · 战术',145,95),('桌边小院','一格田 · 料理 · 心愿',145,75),('最小桌宠','摸头 · 投喂 · 陪玩',110,62)]
                for i,(title,detail,w,h) in enumerate(labels):
                    x=[0,176,365][i];c.setFillColor(colors.HexColor('#f4e8d0'));c.roundRect(x,25,w,h,6,fill=1,stroke=0)
                    c.setFillColor(colors.HexColor('#6c4c3b'));c.setFont('GGBold',11);c.drawCentredString(x+w/2,25+h-22,title);c.setFont('GGBody',8);c.drawCentredString(x+w/2,25+h-40,detail)
                c.setFont('GGBody',8);c.drawString(0,7,'三个外观互斥；同一伙伴、同一存档、单一权威时钟。设计示意，非S5实机。')
            elif self.kind=='routes':
                r=p['routes'][1]
                for i,v in enumerate(r['variants']):
                    x0=i*260;scale=16
                    c.setFont('GGBold',10);c.setFillColor(colors.HexColor('#6c4c3b'));c.drawString(x0,159,'岔路 '+v['id'])
                    for lane,path in enumerate(v['paths']):
                        c.setStrokeColor(colors.HexColor('#93a77c' if lane==0 else '#c89566'));c.setLineWidth(4)
                        for start,end in zip(path,path[1:]):c.line(x0+start[0]*scale,140-start[1]*scale,x0+end[0]*scale,140-end[1]*scale)
                    c.setFillColor(colors.HexColor('#6c4c3b'))
                    for x,y in r['pad_cells']:c.circle(x0+x*scale,140-y*scale,3,fill=1,stroke=0)
                c.setFont('GGBody',8);c.drawString(0,8,'示例R02：外侧绕行增加路程与覆盖差异；准备期预览后切换，开战后不暗改。')
            else:
                for i,(name,tag,effect,detail,color) in enumerate([('展开书页','普通 · 强化','范围 +30','结界设置范围同步增加','#f0e8da'),('回潮余力','稀有 · 强化','后推 +16','停泊形态不进入候选','#e4d7ef'),('最后一筐','史诗 · 战术','危急时全员 +3盾','每波首次仓库真实损血','#edd9ab')]):
                    x=i*173;c.setFillColor(colors.HexColor(color));c.roundRect(x,22,160,132,6,fill=1,stroke=0)
                    c.setFillColor(colors.HexColor('#604534'));c.setFont('GGBody',8);c.drawString(x+10,134,tag);c.setFont('GGBold',12);c.drawString(x+10,110,name);c.setFont('GGBold',11);c.drawString(x+10,78,effect);c.setFont('GGBody',8);c.drawString(x+10,52,detail);c.drawString(x+10,33,str(i+1)+' · 整张可选')
                c.setFont('GGBody',8);c.drawString(0,5,'卡片结构示意；实际候选按池与种子生成，颜色同时配等级字样。')
    flow=[];lines=DOC.read_text(encoding='utf8').splitlines();i=0
    while i<len(lines):
        line=lines[i].strip();i+=1
        if not line or line.startswith('<!--'):continue
        if line.startswith('# '):flow.append(Paragraph(base.inline(line[2:]),base.S['title']));continue
        if line.startswith('版本 '):flow.append(Paragraph(base.inline(line),base.S['meta']));continue
        if line.startswith('## '):
            flow.append(Paragraph(base.inline(line[3:]),base.S['h1']))
            for prefix,kind in [('## 3 三个窗口','windows'),('## 5 路线','routes'),('## 11 奖励','cards')]:
                if line.startswith(prefix):flow.append(Sketch(kind))
            continue
        if line.startswith('### '):flow.append(Paragraph(base.inline(line[4:]),base.S['h2']));continue
        if line.startswith('```'):
            block=[]
            while i<len(lines) and not lines[i].strip().startswith('```'):block.append(lines[i]);i+=1
            i+=1;flow.append(Preformatted('\n'.join(block),base.S['code']));continue
        if line.startswith('- '):flow.append(Paragraph(base.inline('• '+line[2:]),base.S['bullet']));continue
        flow.append(Paragraph(base.inline(line),base.S['body']))
    output=DOC.with_suffix('.pdf');base.PDF(output,'S5 完整设计与开发  S5-PLAN-1.0').build(flow);print(output.name,output.stat().st_size)


if __name__=='__main__':
    cli=argparse.ArgumentParser(description=__doc__);cli.add_argument('--init',action='store_true');cli.add_argument('--check',action='store_true');args=cli.parse_args()
    if args.init:init()
    else:
        p=json.loads(PLAN.read_text(encoding='utf8'));a=json.loads(ASSETS.read_text(encoding='utf8'))
        if not args.check:
            import build_documents as base
            MANUAL.write_text(manual_text(p,a),encoding='utf8')
            fragment=ROOT/'s5_appendix.generated.md';fragment.write_text(appendix(p,a),encoding='utf8');base.inject(DOC,'S5_APPENDIX',fragment)
        validate(p,a)
        if not args.check:render(p)
