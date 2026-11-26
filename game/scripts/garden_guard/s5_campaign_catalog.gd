extends RefCounted
## Editable authored maps, validation and atomic local overrides; no art registration changes.
const Routes=preload("res://scripts/garden_guard/s5_routes.gd")
const Balance=preload("res://scripts/garden_guard/s5_balance.gd")
const OVERRIDES="user://garden_guard_campaign/maps.json"
const ENEMIES=["slime","armadillo","shell_slime","roller","sprout_slime","herb_snail","burrow_mole"]
const CLEAR_UNLOCKS=["longneck","fog","leafy","edamame","third_plot","camp_decor_01","camp_decor_02","camp_decor_03","camp_decor_04","camp_decor_05","camp_decor_06","camp_decor_07","camp_decor_08"]
var shipped: Dictionary={}
var ordered_ids: Array=[]
var cached_levels: Dictionary={}
var overrides: Dictionary={}
var levels: Dictionary:
	get:
		var all_levels := {}
		for id in ids():all_levels[id]=level(id)
		return all_levels
var error=""

func _init() -> void:
	if FileAccess.file_exists(OVERRIDES):
		var saved=norm(JSON.parse_string(FileAccess.get_file_as_string(OVERRIDES)))
		if saved is Dictionary and saved.get("version")==1 and saved.get("maps") is Dictionary:
			for id in saved.maps:
				if is_campaign(id) and saved.maps[id] is Dictionary and saved.maps[id].get("id")==id and validate(saved.maps[id]).is_empty():
					overrides[id]=saved.maps[id]
				else:error="部分自定义关卡无效，已使用对应内置关卡。原文件保留，可在编辑器重新导入修正。"
		else:error="自定义关卡文件无法读取，已使用内置100关，原文件保留。"

func ids() -> Array:
	if ordered_ids.is_empty():
		var index=JSON.parse_string(FileAccess.get_file_as_string("res://data/campaign100/index.json"))
		ordered_ids=index.ids
	return ordered_ids

func is_campaign(id: String) -> bool:return id in ids()

func shipped_level(id: String) -> Dictionary:
	if not shipped.has(id):
		var item:=base_level(id)
		Balance.WaveTuning.apply(item,Balance.tuning())
		shipped[id]=item
	return shipped[id]

func base_level(id: String) -> Dictionary:
	var item: Dictionary=norm(JSON.parse_string(FileAccess.get_file_as_string("res://data/campaign100/"+id.to_lower()+".json")))
	item.team_cap=mini(item.recipe.pad_cells.size(),Balance.campaign_team_cap(Balance.campaign_number(id)))
	item.initial_food+=3*maxi(0,item.team_cap-6)
	return item

func level(id: String) -> Dictionary:
	if not cached_levels.has(id):
		cached_levels[id]=overrides[id] if overrides.has(id) else shipped_level(id)
	return cached_levels[id]

func chapter_number(id: String) -> int:
	if overrides.has(id):return overrides[id].chapter
	return ceili(id.substr(1).to_int()/10.0)

func install(m: RefCounted) -> void:
	m.data.levels=m.data.levels.filter(func(l):return not l.id.begins_with("G"))
	for id in ids():m.data.levels.append({"id":id})

static func norm(value: Variant) -> Variant:
	if value is float and is_finite(value) and value==floor(value):return int(value)
	if value is Array:return value.map(norm)
	if value is Dictionary:
		var result={}
		for key in value:result[key]=norm(value[key])
		return result
	return value
static func integer(value: Variant, low: int, high: int) -> bool:
	return (value is int or value is float) and is_finite(value) and value==floor(value) and value>=low and value<=high
static func cell(value: Variant) -> bool:return value is Array and value.size()==2 and integer(value[0],0,14) and integer(value[1],0,7)
static func validate(l: Variant) -> String:
	if not l is Dictionary:return "关卡必须为JSON对象"
	l=norm(l)
	if l.has("balance_revision") or l.has("schedule_revision"):
		if l.get("balance_revision")!="S5-2" or l.get("schedule_revision")!="authored_v2":return "未知战斗或出怪版本"
	if l.has("tuning_revision") and (l.tuning_revision!=Balance.TUNING_REVISION or l.get("balance_revision")!=Balance.REVISION):return "未知数值版本"
	if not l.get("id") is String or not l.id.begins_with("G") or not integer(l.id.substr(1).to_int(),1,100) or l.id!="G%03d" % l.id.substr(1).to_int():return "关卡编号须为G001至G100"
	if not l.get("name") is String or l.name.strip_edges().is_empty() or l.name.length()>48:return "关卡名需要1至48个字符"
	if not l.get("map") in ["M01","M02","M03"] or not l.get("goal") in ["survive","harvest","escort","dual"]:return "场景或目标无效"
	if not integer(l.get("initial_food"),4,40) or not integer(l.get("team_cap"),4,12) or l.get("granary_hp")!=10:return "初粮须4至40、人数4至12、仓库生命10"
	if not (l.get("hp_multiplier") is int or l.get("hp_multiplier") is float) or not is_finite(l.hp_multiplier) or l.hp_multiplier<.6 or l.hp_multiplier>3:return "生命倍率须0.6至3"
	if not integer(l.get("chapter"),1,10) or not l.get("chapter_name") is String:return "章节信息无效"
	if l.get("unlock_after")!=(null if l.id=="G001" else "G%03d" % (l.id.substr(1).to_int()-1)):return "前置关卡须为上一关"
	var number=l.id.substr(1).to_int()
	if l.get("legacy_milestone")!=("L%02d" % number if number<=9 else ""):return "首通里程碑与关卡编号不符"
	if not l.get("enabled_terrain") is Array:return "地形列表无效"
	for terrain in l.enabled_terrain:
		if not terrain in ["highground","wetland","fertile"]:return "未知地形"
	if not l.get("first_clear_unlocks") is Array or not l.get("recipe") is Dictionary:return "缺少解锁或道路数据"
	for id in l.first_clear_unlocks:
		if not id is String or not id in CLEAR_UNLOCKS:return "未知首通奖励"
	var r=l.recipe
	if not r.get("name") is String or r.name.strip_edges().is_empty() or r.name.length()>48:return "道路名称需要1至48个字符"
	if r.get("id")!=l.id+"_map" or r.get("campaign")!=true or l.get("route_pool")!=[r.id]:return "地图编号不匹配"
	if not r.get("variants") is Array or r.variants.size()!=1 or not r.variants[0] is Dictionary or r.variants[0].get("id")!="A":return "每关只保留一个固定路网"
	var paths=r.variants[0].get("paths")
	if not paths is Array or paths.size()<2 or paths.size()>4:return "需要2至4条路线"
	var entries=[]
	for lane in range(paths.size()):
		var path=paths[lane]
		if not path is Array or path.size()<2 or path.size()>40:return "每条路需要2至40个折点"
		for p in path:
			if not cell(p):return "道路坐标超出15×8网格"
		for i in range(1,path.size()):
			if path[i]==path[i-1] or (path[i][0]!=path[i-1][0] and path[i][1]!=path[i-1][1]):return "道路须沿横向或纵向连接，不可重复折点"
		if path[0][0]!=0 or path[-1][0]!=14 or path[0] in entries:return "路线须从左侧独立入口到右侧基地"
		entries.append(path[0])
		if l.goal=="dual" and path[-1]!=[14,2 if lane%2==0 else 5]:return "双筐路线须交替通向右侧第3/6行粮筐"
		if l.goal!="dual" and path[-1]!=paths[0][-1]:return "同仓路线须到达同一个基地"
	if not r.get("pad_cells") is Array or r.pad_cells.size()<8 or r.pad_cells.size()>16:return "需要8至16个守位"
	if l.team_cap>r.pad_cells.size():return "上场人数不能超过实际守位"
	var pads=[]
	for p in r.pad_cells:
		if not cell(p) or p in pads:return "守位越界或重复"
		pads.append(p)
	if not integer(r.get("highground_pad"),0,pads.size()-1) or not integer(r.get("fertile_plot"),0,2) or not r.get("wetland_cells") is Array:return "地形位置无效"
	for p in r.wetland_cells:
		if not cell(p):return "湿地越界"
	var geometry=Routes.resolve(r,"A",l.goal=="dual");var problem=Routes.validate(geometry)
	if not problem.is_empty():return problem
	if r.has("facility_cells"):
		if not r.facility_cells is Array or r.facility_cells.size()!=paths.size():return "每条路线需要一个设施槽"
		for lane in range(paths.size()):
			var slot=r.facility_cells[lane]
			if not cell(slot) or not slot in geometry.cells[lane]:return "设施槽须放在对应路线内"
			if slot==paths[lane][0] or slot==paths[lane][-1] or slot in r.wetland_cells:return "设施槽须避开入口、目标和湿地"
			for i in range(lane):
				var other=r.facility_cells[i]
				if Vector2(slot[0]-other[0],slot[1]-other[1]).length_squared()<9:return "设施槽之间至少相隔三格"
	if not l.get("waves") is Array or l.waves.size()<3 or l.waves.size()>8:return "需要3至8波"
	for w in range(l.waves.size()):
		var wave=l.waves[w]
		if not wave is Dictionary or wave.get("wave")!=w+1 or not wave.get("spawns") is Array or wave.spawns.is_empty() or wave.spawns.size()>80:return "波次或来敌数量无效"
		var previous=-1
		for s in wave.spawns:
			if not s is Dictionary or not s.get("enemy") in ENEMIES+[Balance.SHELL_THROWER]+Balance.SUPPORT_ENEMIES or not integer(s.get("lane"),0,paths.size()-1) or not integer(s.get("at_tick"),0,3600):return "来敌类型、路线或出场时间无效"
			if s.enemy in Balance.SUPPORT_ENEMIES and l.get("balance_revision")!=Balance.REVISION:return "支援来敌需要S5-2战斗规则"
			if s.at_tick<previous:return "来敌须按出场时间排序"
			previous=s.at_tick
			if s.has("elite") and (not s.elite is bool or (s.elite and s.enemy in ["herb_snail","burrow_mole"]+Balance.SUPPORT_ENEMIES)):return "精英标志或类型无效"
			if s.has("throw_damage") or s.has("throw_armor") or s.enemy==Balance.SHELL_THROWER:
				if l.get("balance_revision")!=Balance.REVISION or not Balance.valid_throw_spawn(l,w+1,s):return "远投伤害或护甲不符"
		if wave.spawns[0].at_tick!=0:return "每波至少一名来敌须在0帧出场"
		if l.get("balance_revision","")=="S5-2":
			if wave.spawns.size()+2*wave.spawns.filter(func(s):return s.enemy=="sprout_slime").size()>56:return "含分裂子体的潜在实体超过56，请分散为多个波次"
			if wave.spawns.filter(func(s):return s.get("elite",false)).size()>1:return "每波最多一名精英"
	return ""
func save_override(level: Dictionary) -> bool:
	error=validate(level)
	if not error.is_empty():return false
	var maps={}
	for id in cached_levels:
		if cached_levels[id]!=shipped_level(id):maps[id]=cached_levels[id]
	for id in overrides:
		if not cached_levels.has(id) and overrides[id]!=shipped_level(id):maps[id]=overrides[id]
	maps[level.id]=level
	var folder=OVERRIDES.get_base_dir();DirAccess.make_dir_recursive_absolute(folder)
	var temporary=OVERRIDES+".tmp";var file=FileAccess.open(temporary,FileAccess.WRITE)
	if file==null:error="无法写入自定义关卡目录";return false
	file.store_string(JSON.stringify({"version":1,"maps":maps},"\t"));file.close()
	var checked=norm(JSON.parse_string(FileAccess.get_file_as_string(temporary)))
	if not checked is Dictionary or checked.get("maps")!=maps:error="写入回读失败，原文件保留";return false
	if FileAccess.file_exists(OVERRIDES):
		if DirAccess.copy_absolute(OVERRIDES,OVERRIDES+".bak")!=OK:error="备份失败，原文件保留";return false
	if DirAccess.rename_absolute(temporary,OVERRIDES)!=OK:error="替换失败，原文件保留";return false
	overrides=maps
	cached_levels[level.id]=level.duplicate(true)
	overrides[level.id]=cached_levels[level.id]
	return true

static func convert_balance_v2(level: Dictionary) -> Dictionary:
	var converted=level.duplicate(true)
	converted.balance_revision="S5-2";converted.schedule_revision="authored_v2"
	return converted

static func sort_spawns(spawns: Array) -> void:
	for i in range(spawns.size()):spawns[i].editor_order=i
	spawns.sort_custom(func(a,b):return a.at_tick<b.at_tick if a.at_tick!=b.at_tick else a.lane<b.lane if a.lane!=b.lane else a.editor_order<b.editor_order)
	for spawn in spawns:spawn.erase("editor_order")
