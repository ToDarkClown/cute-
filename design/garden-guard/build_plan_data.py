"""Build proposed design data and asset appendices; never edits the live game."""
from pathlib import Path
from collections import Counter
import hashlib
import json

ROOT = Path(__file__).resolve().parent
WORK = ROOT.parents[1]
OLD = WORK / "research/brown-bunny/legacy-baseline"
INVENTORY = json.loads((WORK / "research/brown-bunny/review/inventory.json").read_text(encoding="utf8"))
FILES = {e["path"]: e for e in INVENTORY["files"]}
OLD_CATALOG = json.loads((OLD / "asset_catalog.json").read_text(encoding="utf8"))
OLD_ROWS = {e["source_path"]: e for e in OLD_CATALOG["files"]}
rows, actors = {}, []


def source(path, alias, stage, use):
    if path in rows:
        assert rows[path]["alias"] == alias
        return alias
    e, old = FILES[path], OLD_ROWS[path]
    assert e["decoded_frames"] == 1
    rows[path] = {"asset_id":old["asset_id"], "alias":alias, "source_path":path,
        "target":"res://assets/brown_bunny/"+path, "stage":stage,
        "width":e["width"],"height":e["height"],"sha256":e["sha256"],
        "old_status":old["status"],"proposed_use":use,"approval":"proposed_for_this_profile_only"}
    return alias


base = {
 "BunnySprite.png":("bunny_portrait","兔群头像和摸摸目标"),
 "BunnySprite_Shock.png":("bunny_shock","漏菜的一次惊讶反馈，不表现死亡"),
 "Farming/bambooPlanter.png":("planter","主场与桌边小田的槽底"),
 "Farming/leafy.png":("crop_leafy","叶菜成熟态、种子选择和库存"),
 "Farming/daikon.png":("crop_daikon","白萝卜成熟态、拖动喂食与库存"),
 "Farming/edamame.png":("crop_edamame","毛豆成熟态、种子选择和库存"),
 "Farming/WateringCan_Animation1.png":("watering_frame_1","桌边浇水反馈第一帧"),
 "Farming/WateringCan_Animation2.png":("watering_frame_2","桌边浇水反馈第二帧"),
 "Flower.png":("flower_decoration","小院与桌边岛上的固定花朵"),
 "Tree.png":("tree_decoration","场地与桌边营地固定树木"),
 "UI/UI_Icon0.png":("sprout_icon","未成熟作物和播种操作"),
 "UI/UI_Icon2.png":("water_icon","桌边一次加速浇水"),
 "UI/UI_Icon3.png":("harvest_icon","成熟田收获入口"),
 "UI/UI_PopupBox.png":("popup_background","短说明与设置弹窗"),
 "UI/sprite_22.png":("speech_bubble","兔子愿望气泡，配图形与短词"),
 "UI/UI_Restart.png":("restart_button","重试当前关卡，须确认"),
 "UI/UI_RoundButton (1).png":("play_button","开始守护或返回主模式"),
 "UI/UI_RoundButton (2).png":("settings_button","设置入口"),
 "UI/UI_RoundButton (3).png":("sound_on_button","声音开启状态"),
 "UI/UI_RoundButton (4).png":("sound_off_button","静音状态"),
 "UI/UI_RoundButton (5).png":("confirm_button","确认准备或选择"),
 "UI/UI_RoundButton (6).png":("cancel_button","取消与关闭"),
 "UI/UI_RoundButton (7).png":("next_button","下一准备阶段"),
 "UI/UI_RoundButton (8).png":("pause_button","暂停与桌边切换"),
}
for p,(a,u) in base.items(): source(p,a,"S2" if a in ("crop_leafy","crop_edamame") else "S1",u)


def actor(identifier, label, stage, folder, clips, cell=(128,128)):
    result = {"id":identifier,"name":label,"stage":stage,
              "resource":f"res://assets/animations/garden_guard/{identifier}.tres","cell":list(cell),"clips":[]}
    for clip, filename, fps, loop in clips:
        path = folder+filename
        alias = source(path,f"gg_{identifier}_{clip}",stage,f"{label} / {clip}；只播放表现，命中由固定逻辑时钟结算")
        e = FILES[path]
        assert e["width"]%cell[0]==0 and e["height"]==cell[1]
        result["clips"].append({"name":clip,"source_alias":alias,"frames":e["width"]//cell[0],
            "cell":list(cell),"fps":fps,"loop":loop,"frame_order":"left_to_right","margin":[0,0,0,0]})
    actors.append(result)


actor("bunny","营地团子兔","S1","Bunny Animation/",[("idle","Bunny_Idle.png",4,True),("sleep","Bunny_Sleep.png",4,True)],(128,64))
actor("bigmouth","大嘴守卫","S1","Creatures Animated/Big Mouth/",[("idle","BigMouth_idle.png",4,True),("move","BigMouth_move.png",6,True),("attack","BigMouth_atk.png",6,False),("hurt","BigMouth_hurt.png",4,False)])
actor("healer","叶帽医师","S1","Creatures Animated/Healer/",[("idle","Healer_Idle.png",4,True),("move","Healer_move.png",6,True),("attack","Healer_Atk.png",6,False),("hurt","Healer_hurt.png",4,False),("heal","Healer_special.png",8,False)])
source("Creatures Animated/Healer/Healer particle.png","gg_heal_particle","S1","治疗绿十字，限定为治疗表现")
actor("slime","史莱姆来客","S1","Creatures Animated/Slime/",[("idle","slime_idle.png",4,True),("move","slime_move.png",6,True),("attack","slime_atk.png",8,False),("hurt","slime_hurt.png",6,False)])
actor("armadillo","犰狳来客","S1","Creatures Animated/Armadillo/",[("idle","Armadillo_idle.png",4,True),("move","Armadillo_move.png",8,True),("attack","Armadillo_atk.png",8,False),("hurt","Armadillo_hurt.png",4,False),("curl","Armadillo_Special.png",8,False),("curled","Armadilloed_idle.png",4,True)])
actor("longneck","长颈哨兵","S2","Creatures Animated/Long neck/",[("idle","LongNeck_idle.png",4,True),("move","LongNeck_move.png",6,True),("attack","LongNeck_atk.png",4,False),("hurt","LongNeck_hurt.png",4,False)])
actor("fog","雾团守护","S2","Creatures Animated/Fog/",[("idle","Fog_idle.png",4,True),("attack","Fog_atk.png",6,False),("hurt","Fog_hurt.png",4,False),("aura","Fog_special.png",4,True)])

generated = []
def svg(identifier,stage,size,brief):
    generated.append({"id":identifier,"stage":stage,"target":f"res://assets/garden_guard/{identifier}.svg",
        "format":"SVG","canvas":size,"brief":brief,"status":"required_not_created","sha256":None})

for ident, size, brief in [
 ("scene_garden_01",[960,540],"完整暖色菜园场景；土面、篱笆、草丛、远景；不能画入可点按钮或固定文字"),
 ("road_overlay_01",[960,540],"M01两条真实路径的透明道路图层，与数据折线完全对齐"),
 ("granary",[128,128],"圆润萝卜仓，终点与受守护目标，能辨认入口"),
 ("guard_pad",[96,64],"可落位的守护草垫；以不同程序描边表达有效和无效"),
 ("desktop_island",[480,240],"透明边缘小营地，放得下兔子、一田和一个守护位"),
 ("food_bowl",[96,64],"有辨识度的食物碗，不是英文骰袋或金币框"),
 ("rest_mat",[128,64],"兔子睡垫，静态不暗示额外数值"),
 ("hand_icon",[32,32],"摸摸操作手形"),("heart_icon",[32,32],"陪伴与开心反应"),
 ("shield_icon",[32,32],"萝卜仓保护与一次桌边护盾"),("attack_icon",[32,32],"伤害与攻击角色标识"),
 ("heal_icon",[32,32],"治疗角色与回复标识，不替代文字数量"),
 ("supply_satchel",[64,64],"营地补给小袋，与骰袋和货币明确区分"),
 ("retreat_icon",[32,32],"退出当前出征的入口，须确认")]:svg(ident,"S1",size,brief)
for n in (2,3):
    svg(f"scene_garden_0{n}","S2",[960,540],f"M0{n}完整场地，延续M01色彩与视角，不预画道路")
    svg(f"road_overlay_0{n}","S2",[960,540],f"M0{n}真实折线道路透明层，跟随同一坐标变换")
for ident,size,brief in [("slow_icon",[32,32],"减速状态"),("range_icon",[32,32],"远程与攻击范围"),("armor_icon",[32,32],"硬壳史莱姆的护甲徽记"),("rapid_icon",[32,32],"卷球来客的加速状态"),("leaf_projectile",[32,16],"长颈哨兵的叶片投射表现")]:svg(ident,"S2",size,brief)
for n, name in enumerate(["小花盆","蘑菇灯","矮木牌","小风车","圆坐垫","篱笆花环","挂旗","菜园奖杯"],1):
    svg(f"camp_decor_{n:02}","S2",[128,128],f"{name}；纯外观，可点触播放摆动；不增加战力")

maps = [
 {"id":"M01","name":"双岔小院","paths":[[[20,130],[420,130],[680,220],[900,270]],[[20,410],[420,410],[680,320],[900,270]]],"pads":[[430,155],[430,385],[630,270],[760,270]]},
 {"id":"M02","name":"竹篱弯道","paths":[[[20,100],[300,100],[300,250],[690,250],[900,270]],[[20,440],[540,440],[540,300],[900,270]]],"pads":[[280,145],[370,220],[525,385],[590,300],[720,270],[850,270]]},
 {"id":"M03","name":"合流萝卜仓","paths":[[[20,120],[650,120],[650,270],[900,270]],[[20,420],[650,420],[650,270],[900,270]]],"pads":[[420,150],[420,390],[620,200],[620,340],[760,250],[860,290]]},
]
guardians = [
 {"id":"bigmouth","name":"大嘴守卫","stage":"S1","cost":3,"hp":30,"damage":5,"interval_ticks":20,"radius":72,"block":1,"role":"近战拦截"},
 {"id":"healer","name":"叶帽医师","stage":"S1","cost":2,"hp":18,"heal":2,"interval_ticks":30,"radius":250,"block":0,"role":"回复范围内伤势比例最高的守卫，不攻击"},
 {"id":"longneck","name":"长颈哨兵","stage":"S2","cost":4,"hp":20,"damage":4,"interval_ticks":22,"radius":270,"block":0,"role":"远程点射"},
 {"id":"fog","name":"雾团守护","stage":"S2","cost":3,"hp":18,"damage":1,"interval_ticks":40,"radius":180,"block":0,"slow":0.30,"role":"范围减速，弱单体攻击"},
]
enemies = [
 {"id":"slime","name":"慢悠悠史莱姆","actor":"slime","stage":"S1","hp":12,"speed":34,"damage":2,"interval_ticks":20,"leak":1,"armor":0},
 {"id":"armadillo","name":"犰狳侦察员","actor":"armadillo","stage":"S1","hp":18,"speed":46,"damage":3,"interval_ticks":24,"leak":2,"armor":0},
 {"id":"shell_slime","name":"硬壳史莱姆","actor":"slime","stage":"S2","hp":24,"speed":28,"damage":2,"interval_ticks":20,"leak":1,"armor":1,"badge":"armor_icon"},
 {"id":"roller","name":"卷球来客","actor":"armadillo","stage":"S2","hp":16,"speed":46,"charge_speed":64,"charge_after_ticks":60,"damage":3,"interval_ticks":24,"leak":2,"armor":0,"badge":"rapid_icon"},
]
upgrades = [
 ("bite","锋利小牙","S1","bigmouth","damage",1), ("herbs","充足药草","S1","healer","heal",1), ("repair","修补萝卜仓","S2","granary","repair",2),
 ("double_block","并肩拦截","S2","bigmouth","block",1),("thick_hide","结实肚皮","S2","bigmouth","hp",8),
 ("wide_heal","远送药香","S2","healer","radius",30),("leaf_edge","锋利叶片","S2","longneck","damage",1),
 ("quick_leaf","轻快投叶","S2","longneck","cooldown_multiplier",0.9),("thick_fog","浓雾慢行","S2","fog","slow",0.1),
 ("wide_fog","扩散雾团","S2","fog","radius",25),("harvest_bonus","多装一点","S2","farm","yield",1),("food_bonus","即时补粮","S1","prep","food",2),
]
levels=[]
names=["第一夜的小院","错开的来客","远处的守望","竹篱弯道","先收哪畦菜","两路都要顾","合流前的选择","硬壳与快脚","守住最后一夜"]
counts=[3,4,5,4,5,6,5,6,7]
for index,nwaves in enumerate(counts,1):
    waves=[]
    for w in range(1,nwaves+1):
        if index==1:
            specs=[[("slime",0,0),("slime",0,6)],[("slime",0,0),("slime",1,5),("armadillo",0,10)],[("armadillo",1,0),("slime",0,4),("slime",1,8),("armadillo",0,12),("armadillo",0,16)]][w-1]
        else:
            available=["slime","armadillo"]+(["shell_slime"] if index>=3 else [])+(["roller"] if index>=5 else [])
            total=min(4+index//2+w,12)
            gap=max(2.5,5-index*0.2-w*0.1)
            specs=[(available[(k+w+index)%len(available)], (k+index+w)%2, round(k*gap,2)) for k in range(total)]
        waves.append({"wave":w,"spawns":[{"enemy":e,"lane":lane,"at_tick":round(t*20)} for e,lane,t in specs]})
    levels.append({"id":f"L{index:02}","name":names[index-1],"stage":"S1" if index==1 else "S2","map":f"M{(index-1)//3+1:02}","initial_food":4,"granary_hp":10,"waves":waves,"unlock_after":None if index==1 else f"L{index-1:02}","first_clear_unlocks":(["longneck","leafy"] if index==1 else (["edamame","third_plot"] if index==2 else (["fog"] if index==3 else [])))+([f"camp_decor_{index-1:02}"] if index>=2 else [])})

plan={"version":"GG1.0.0","balance_revision":"S1-20261109-1","status":"proposed_not_implemented","engine":"Godot 4.7.2 Standard / GDScript / Compatibility","simulation_hz":20,
 "stages":{"S1":{"levels":["L01"],"guardians":["bigmouth","healer"],"enemies":["slime","armadillo"],"main_crops":["daikon"],"main_plots":2,"desktop_plots":1},"S2":{"levels":[l["id"] for l in levels],"guardians":[g["id"] for g in guardians],"enemies":[e["id"] for e in enemies],"main_crops":["leafy","daikon","edamame"],"main_plots":3,"desktop_plots":1}},
 "guardians":guardians,"enemies":enemies,"maps":maps,"levels":levels,
 "crops":[{"id":"leafy","stage":"S2","main_waves":1,"main_food":2,"desktop_seconds":120},{"id":"daikon","stage":"S1","main_waves":2,"main_food":5,"desktop_seconds":180},{"id":"edamame","stage":"S2","main_waves":3,"main_food":8,"desktop_seconds":240}],
 "upgrades":[dict(zip(["id","name","stage","target","stat","amount"],u)) for u in upgrades],
 "desktop":{"supply_cap":3,"harvest_supply":1,"water_boost_seconds":15,"water_per_cycle":1,"raid_interval_seconds":120,"raid_presentation_seconds":8,"raid_supply_reward":0,"pet_care_cooldown_seconds":20,"offline_progress":False,"progress_only_in_desktop_mode":True,"minimum_window":[480,300]},
 "mission_assist":{"cost_supply":1,"shield":1,"limit_per_mission":1,"refund":False,"main_clear_supply":1}}
assets={"profile":"garden_guard","version":"GG-ART1.0","status":"proposed_not_imported","source_archive_sha256":OLD_CATALOG["source_archive_sha256"],"source_root":"research/brown-bunny/assets/BunnyPopulationSprites","files":list(rows.values()),"actors":actors,"generated_assets":generated,
 "old_catalog":"research/brown-bunny/legacy-baseline/asset_catalog.json","old_policy":"tools/asset_policy.json","font":{"source":"research/shared-assets/fonts/noto_sans_cjk_sc_regular.otf","license_source":"research/shared-assets/fonts/OFL.txt","path":"res://assets/fonts/noto_sans_cjk_sc_regular.otf","license":"res://assets/fonts/OFL.txt"},"audio":{"source_folder":"research/shared-assets/audio/","generator":"tools/prepare_audio.py","existing_folder":"res://assets/audio/","new_required":["battle_loop.wav"],"method":"original procedural composition; no external copyrighted samples"}}
for name,data in [("content_plan.json",plan),("asset_plan.json",assets)]:
    (ROOT/name).write_text(json.dumps(data,ensure_ascii=False,indent=2)+"\n",encoding="utf8")

source_lines=["### A.1 原包图片逐项调用清单","","所有路径相对于 research/brown-bunny/assets/BunnyPopulationSprites/。目标路径统一为 res://assets/brown_bunny/ 加本列源路径。S1 项自动包含在 S2 中；旧状态只表示旧菜园的登记，不代表本方案已经实际导入。","","| 素材别名 | 原始相对路径 | 尺寸 / 旧状态 | 阶段与用途 |","| --- | --- | --- | --- |"]
for e in rows.values(): source_lines.append(f"| {e['alias']} | {e['source_path']} | {e['width']}×{e['height']} / {e['old_status']} | {e['stage']}；{e['proposed_use']} |")
source_lines += ["","### A.2 新制图形逐项交付清单","","本节全部是实施阶段必须制作的最终美术，不是已有文件。本轮文档没有生成这些图。SVG 是可直接渲染的正式二维素材；要求匹配原包轮廓、配色和视觉质感，不接受纯色矩形、文字牌或 TODO 占位。若采用生成的 PNG 替代，保持 ID、画布、用途不变并同步清单、许可与哈希。","","| 新素材 ID | 交付目标 | 画布 | 阶段与画面要求 |","| --- | --- | --- | --- |"]
for e in generated: source_lines.append(f"| {e['id']} | {e['target']} | {e['canvas'][0]}×{e['canvas'][1]} | {e['stage']}；{e['brief']} |")
source_lines += ["","### A.3 SpriteFrames 逐动画调用清单","","所有帧条按从左到右切片，margin 为零。单格姿势不能伪称多帧动作；帧率为首轮制作参数，业务命中时机独立。", "", "资源目录统一为 res://assets/animations/garden_guard/，文件名严格为角色ID加.tres。七个文件分别是 bunny.tres、bigmouth.tres、healer.tres、slime.tres、armadillo.tres、longneck.tres、fog.tres。例如医师完整路径为 res://assets/animations/garden_guard/healer.tres。", ""]
source_lines += ["","| 角色 / 动画 | 来源别名 | 帧格与格数 | 播放规则 |","| --- | --- | --- | --- |"]
for a in actors:
    for c in a["clips"]:source_lines.append(f"| {a['id']} / {c['name']} | {c['source_alias']} | {c['cell'][0]}×{c['cell'][1]}；{c['frames']} 格 | {c['fps']} FPS；{'循环' if c['loop'] else '单次'} |")
(ROOT/"asset_appendix.generated.md").write_text("\n".join(source_lines)+"\n",encoding="utf8")

level_lines=["### B.1 关卡与精确波次表","","以下为冻结的初始出怪数据，与 content_plan.json 同源。括号格式为敌人 ID、路号、出现秒数；路号为 0 或 1，时间相对本波开始。时间进度由 20 Hz 模型管理。初始粮食均为 4，仓库生命均为 10；进入关卡另有一格已成熟白萝卜可收。","","| 关卡与场地 | 波次 | 出场队列 |","| --- | --- | --- |"]
for l in levels:
    for w in l["waves"]:
        seq="；".join(f"{s['enemy']}/路{s['lane']}/{s['at_tick']/20:g}s" for s in w["spawns"])
        level_lines.append(f"| {l['id']} / {l['map']} | {w['wave']} | {seq} |")
(ROOT/"level_appendix.generated.md").write_text("\n".join(level_lines)+"\n",encoding="utf8")
print(json.dumps({"source_files":len(rows),"source_S1":sum(e["stage"]=="S1" for e in rows.values()),"actors":len(actors),"clips":sum(len(a["clips"]) for a in actors),"new_art":len(generated),"new_art_S1":sum(e["stage"]=="S1" for e in generated),"levels":len(levels),"waves":sum(len(l["waves"]) for l in levels)},ensure_ascii=False))
