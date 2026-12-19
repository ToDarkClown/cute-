extends RefCounted
## Editable authored maps, validation and atomic local overrides; no art registration changes.
const CounterRaid = preload("res://scripts/garden_guard/s7_counterraid.gd")
const Sluice = preload("res://scripts/garden_guard/s7_sluice.gd")
const Routes=preload("res://scripts/garden_guard/s5_routes.gd")
const Balance=preload("res://scripts/garden_guard/s5_balance.gd")
const Journey := preload("res://scripts/garden_guard/s7_region_journey.gd")
const GrainPads := preload("res://scripts/garden_guard/s7_grain_pads.gd")
const WORLD := "res://data/campaign_s7/world.json"
const ORIGINAL_INDEX := "res://data/campaign100/index.json"
const PROGRESSION := "res://data/campaign_s7/progression.json"
const SAMPLE_DIR := "res://data/campaign_s7/samples/"
const S7_2_SAMPLE_DIR := "res://data/campaign_s7/s7_2/"
const Mechanics := preload("res://scripts/garden_guard/s7_2_mechanics.gd")
const FrontlineOutpost := preload("res://scripts/garden_guard/s7_frontline_outpost.gd")
const SceneTheme := preload("res://scripts/garden_guard/s5_scene_theme.gd")
const CACHE_LIMIT := 24
const OVERRIDES="user://garden_guard_campaign/maps.json"
const ENEMIES=["slime","armadillo","shell_slime","roller","sprout_slime","herb_snail","burrow_mole"]
const CLEAR_UNLOCKS=["longneck","fog","leafy","edamame","third_plot","camp_decor_01","camp_decor_02","camp_decor_03","camp_decor_04","camp_decor_05","camp_decor_06","camp_decor_07","camp_decor_08"]
var shipped: Dictionary={}
var chapter_rows: Array = []
var journey_pages: Array = []
var visit_index: Dictionary = {}
var entries: Dictionary = {}
var positions: Dictionary = {}
var sample_entries: Dictionary = {}
var sample_revisions: Dictionary = {}
var progression: Dictionary = {}
var original_ids: Array = []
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
	load_index()
	progression = read_json(PROGRESSION)
	original_ids = read_json(ORIGINAL_INDEX).get("ids", [])
	if FileAccess.file_exists(OVERRIDES):
		var saved=norm(JSON.parse_string(FileAccess.get_file_as_string(OVERRIDES)))
		if saved is Dictionary and saved.get("version")==1 and saved.get("maps") is Dictionary:
			for id in saved.maps:
				if is_campaign(id) and saved.maps[id] is Dictionary and saved.maps[id].get("id")==id and validate(saved.maps[id]).is_empty():
					overrides[id]=saved.maps[id]
				else:error="部分自定义关卡无效，已使用对应内置关卡。原文件保留，可在编辑器重新导入修正。"
		else:error="自定义关卡文件无法读取，已使用内置关卡，原文件保留。"

func load_index() -> void:
	var world = read_json(WORLD)
	if world.get("version") != 1:
		push_error("主线关卡目录版本无效")
		return
	sample_revisions = world.get("sample_revisions", {})
	for region in world.regions:
		for chapter in region.chapters:
			var chapter_index := chapter_rows.size()
			chapter_rows.append({"id":chapter.id, "number":chapter.number, "name":chapter.name,
				"region":region.id, "region_name":region.name, "pack_version":region.version, "levels":[]})
			for entry in chapter.levels:
				if not valid_id(entry.id) or entries.has(entry.id) or (entry.unlock_after != null and not entries.has(entry.unlock_after)):
					push_error("主线目录编号或前置无效：" + str(entry.id))
					continue
				positions[entry.id] = ordered_ids.size()
				ordered_ids.append(entry.id)
				entries[entry.id] = entry
				chapter_rows[chapter_index].levels.append(entry)
				entries[entry.id]["chapter_index"] = chapter_index
	journey_pages = Journey.pages(chapter_rows)
	for i in journey_pages.size():
		for entry in journey_pages[i].levels:
			visit_index[entry.id] = i

static func read_json(path: String) -> Dictionary:
	var value = norm(JSON.parse_string(FileAccess.get_file_as_string(path)))
	return value if value is Dictionary else {}

func ids() -> Array:
	return ordered_ids.duplicate()

func next_id(id: String) -> String:
	var index: int = -1 if sample_entries.has(id) else positions.get(id, -1)
	return ordered_ids[index + 1] if index >= 0 and index + 1 < ordered_ids.size() else ""

func predecessors(id: String) -> Array:
	var result := []
	var gate = entries.get(id, {}).get("unlock_after")
	while gate != null:
		result.push_front(gate)
		gate = entries[gate].unlock_after
	return result

func is_campaign(id: String) -> bool:
	return entries.has(id) or sample_entries.has(id)

func sample_ids() -> Array:
	var result := []
	for path in DirAccess.get_files_at(SAMPLE_DIR):
		var id := path.get_basename().to_upper()
		if path.ends_with(".json") and valid_id(id):
			result.append(id)
	result.sort()
	return result

func enable_samples() -> void:
	for id in sample_ids():
		sample_entries[id] = sample_revisions.get(id, {"path":SAMPLE_DIR + id.to_lower() + ".json", "revision":1})
		shipped.erase(id)
	for id in s7_2_sample_ids():
		sample_entries[id] = {"path": S7_2_SAMPLE_DIR + id.to_lower() + ".json", "revision": 1}
		shipped.erase(id)

func s7_2_sample_ids() -> Array:
	var result := []
	for path in DirAccess.get_files_at(S7_2_SAMPLE_DIR):
		var id := path.get_basename().to_upper()
		if path.ends_with(".json") and valid_sample_id(id):
			result.append(id)
	result.sort()
	return result

func shipped_level(id: String) -> Dictionary:
	if not shipped.has(id):
		var item := base_level(id)
		if item.is_empty():
			return item
		if item.get("campaign_rules", 1) == 1:
			Balance.WaveTuning.apply(item, Balance.tuning())
		if shipped.size() >= CACHE_LIMIT:
			shipped.erase(shipped.keys().front())
		shipped[id] = item
	return shipped[id]

func base_level(id: String, revision: int = -1) -> Dictionary:
	var entry: Dictionary = sample_entries.get(id, entries.get(id, {}))
	if entry.is_empty():
		return {}
	var source := entry
	if revision > 0 and revision != entry.revision:
		var history: Array = entry.get("history", [])
		var match_index := history.find_custom(func(old): return old.revision == revision)
		if match_index < 0:
			return {}
		source = history[match_index]
	var item := read_json(source.path)
	if item.get("id") != id:
		push_error("无法读取主线关卡：" + id)
		return {}
	if not id in original_ids and item.get("campaign_rules", 1) != 2:
		push_error("新增关卡需要明确的新版战斗规则：" + id)
		return {}
	if source.revision > 1 or item.has("content_revision"):
		item.content_revision = source.revision
	if entries.has(id) and not sample_entries.has(id):
		item.unlock_after = entry.unlock_after
		item.chapter = chapter_rows[entry.chapter_index].number
		item.chapter_name = chapter_rows[entry.chapter_index].name
		item.map = entry.get("theme", item.map)
	if item.get("campaign_rules", 1) == 1:
		item.team_cap = mini(item.recipe.pad_cells.size(), Balance.campaign_team_cap(Balance.campaign_number(id)))
		item.initial_food += 3 * maxi(0, item.team_cap - 6)
	return item

func level(id: String) -> Dictionary:
	if cached_levels.has(id):
		return cached_levels[id]
	if overrides.has(id) and not sample_entries.has(id):
		return overrides[id]
	return shipped_level(id)

func chapter_index(id: String) -> int:
	return entries.get(id, {}).get("chapter_index", 0)

func chapter_number(id: String) -> int:
	if overrides.has(id):
		return overrides[id].chapter
	return chapter_rows[chapter_index(id)].number

func install(m: RefCounted) -> void:
	m.data.levels = m.data.levels.filter(func(l): return not l.id.begins_with("G") and not valid_sample_id(l.id))
	for id in ordered_ids:
		m.data.levels.append({"id":id})
	for id in sample_entries:
		if not entries.has(id):
			m.data.levels.append({"id":id})

static func valid_id(id: Variant) -> bool:
	if not id is String or not id.begins_with("G"):
		return false
	var digits: String = id.substr(1)
	return digits.is_valid_int() and digits.to_int() > 0 and id == "G%03d" % digits.to_int()

static func valid_sample_id(id: Variant) -> bool:
	return id is String and id.begins_with("S7M") and id.substr(3).is_valid_int() \
		and id.substr(3).to_int() in range(1, 100) and id == "S7M%02d" % id.substr(3).to_int()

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
	if not valid_id(l.get("id")) and not valid_sample_id(l.get("id")):return "关卡编号须为正式 G 编号或隔离 S7M 编号"
	if valid_sample_id(l.id) and (not integer(l.get("sample_after"), 0, 299) or not l.has("mechanics") \
			or l.get("unlock_after") != null or l.get("economy", {}) != {} or l.get("first_clear_unlocks") != []):
		return "S7M 样板需要隔离成长进度，不能设置正式奖励或前置"
	if not l.get("campaign_rules", 1) in [1, 2] or not integer(l.get("content_revision", 1), 1, 1e9):return "关卡版本无效"
	if l.get("campaign_rules", 1) == 2 and (l.get("balance_revision") != Balance.REVISION or l.has("tuning_revision")):return "新版关卡需要独立的编队快照"
	if l.has("formation_revision") and (l.formation_revision != 1 or l.get("campaign_rules") != 2):return "未知编队版本"
	if l.has("stat_revision") and (l.get("campaign_rules", 1) != 2 or not l.stat_revision is String or Balance.authored_config(l.stat_revision).is_empty()):return "未知关卡属性版本"
	if l.has("farm_revision") and (l.get("campaign_rules", 1) != 2 or l.farm_revision != Balance.CAMPAIGN_S7_1B):return "未知关卡田地版本"
	if not l.get("name") is String or l.name.strip_edges().is_empty() or l.name.length()>48:return "关卡名需要1至48个字符"
	if not SceneTheme.registered(l.get("map")) or not l.get("goal") in ["survive","harvest","escort","dual"]:return "场景或目标无效"
	if not integer(l.get("initial_food"),4,40) or not integer(l.get("team_cap"),4,12) or l.get("granary_hp")!=10:return "初粮须4至40、人数4至12、仓库生命10"
	if not (l.get("hp_multiplier") is int or l.get("hp_multiplier") is float) or not is_finite(l.hp_multiplier) or l.hp_multiplier<.6 or l.hp_multiplier>3:return "生命倍率须0.6至3"
	if not integer(l.get("chapter"),1,1e9) or not l.get("chapter_name") is String:return "章节信息无效"
	if not l.has("unlock_after") or (l.unlock_after != null and (not valid_id(l.unlock_after) or l.unlock_after == l.id)):
		return "前置关卡编号无效"
	if l.has("economy"):
		if not l.economy is Dictionary: return "首通经济配置无效"
		for key in ["first", "chapter_end", "replay"]:
			if not integer(l.economy.get(key, 0), 0, 1e9): return "首通经济配置无效"
		if l.economy.get("first", 0) + l.economy.get("chapter_end", 0) > 1e9:
			return "合计首通奖励超过钱包上限"
	var number=l.id.substr(1).to_int() if valid_id(l.id) else 0
	if l.get("legacy_milestone","")!=("L%02d" % number if number in range(1,10) else ""):return "首通里程碑与关卡编号不符"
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
	if not paths is Array or paths.is_empty() or paths.size()>4:return "需要1至4条路线"
	if l.goal == "dual" and paths.size() < 2:return "双筐至少需要两条路线"
	var auto_sluice: bool = l.get("sluice_revision",0)==2 and Sluice.valid_level(l, paths)
	if l.get("sluice_revision",0)==2 and not auto_sluice:return "双入口自动开闸路线或波表无效"
	var entries=[]
	for lane in range(paths.size()):
		var path=paths[lane]
		if not path is Array or path.size()<2 or path.size()>40:return "每条路需要2至40个折点"
		for p in path:
			if not cell(p):return "道路坐标超出15×8网格"
		for i in range(1,path.size()):
			if path[i]==path[i-1] or (path[i][0]!=path[i-1][0] and path[i][1]!=path[i-1][1]):return "道路须沿横向或纵向连接，不可重复折点"
		# Only the authored twin sluice shares inlet -> fork; normal stages still require independent entrances.
		var sluice_fork: bool = l.id == "G038" and l.get("sluice_revision",0)==1 and l.get("content_revision",0)>=4 and l.goal=="survive" and paths.size()==2 and lane==1 and paths[0].size()>=3 and path.size()>=3 and path[0]==paths[0][0] and path[1]==paths[0][1] and path[1]==r.get("sluice_fork",[]) and path[2]!=paths[0][2]
		if path[0][0]!=0 or path[-1][0]!=14 or (path[0] in entries and not sluice_fork and not auto_sluice):return "路线须从左侧独立入口到右侧基地"
		entries.append(path[0])
		if l.goal=="dual" and path[-1]!=[14,2 if lane%2==0 else 5]:return "双筐路线须交替通向右侧第3/6行粮筐"
		if l.goal!="dual" and path[-1]!=paths[0][-1]:return "同仓路线须到达同一个基地"
	if not r.get("pad_cells") is Array or r.pad_cells.size()<4 or r.pad_cells.size()>16:return "需要4至16个守位"
	if l.team_cap>r.pad_cells.size():return "上场人数不能超过实际守位"
	if not GrainPads.valid_level(l):return "封禁守位须为1至3个有效索引，不能减少免费阵容人数"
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
	if l.has("intro_course") and (l.intro_course != true or number not in [1,2,3] or l.get("campaign_rules") != 2):
		return "开场教学仅适用于第1至3关"
	var minimum_waves := 2 if l.get("intro_course",false) else 3
	if not l.get("waves") is Array or l.waves.size()<minimum_waves or l.waves.size()>8:return "需要%d至8波" % minimum_waves
	for w in range(l.waves.size()):
		var wave=l.waves[w]
		if not wave is Dictionary or wave.get("wave")!=w+1 or not wave.get("spawns") is Array or wave.spawns.is_empty() or wave.spawns.size()>80:return "波次或来敌数量无效"
		if l.has("formation_revision") and not Mechanics.FORMATIONS.has(wave.get("formation")):return "波次缺少有效编队类型"
		var previous=-1
		for s in wave.spawns:
			if not s is Dictionary or not s.get("enemy") in ENEMIES+[Balance.SHELL_THROWER,Balance.CHESTNUT]+Balance.SUPPORT_ENEMIES or not integer(s.get("lane"),0,paths.size()-1) or not integer(s.get("at_tick"),0,3600):return "来敌类型、路线或出场时间无效"
			if s.enemy==Balance.CHESTNUT and (number<21 or l.get("balance_revision")!=Balance.REVISION or s.get("elite",false)):
				return "烤栗鼠只在第21关起的新主线以普通来敌出场"
			if s.enemy in Balance.SUPPORT_ENEMIES and l.get("balance_revision")!=Balance.REVISION:return "支援来敌需要S5-2战斗规则"
			if s.has("counterraid_group") and not l.has("counterraid"):return "反攻增援缺少窝点配置"
			if s.at_tick<previous:return "来敌须按出场时间排序"
			previous=s.at_tick
			if s.has("elite") and (not s.elite is bool or (s.elite and s.enemy in ["herb_snail","burrow_mole"]+Balance.SUPPORT_ENEMIES)):return "精英标志或类型无效"
			if s.has("throw_damage") or s.has("throw_armor") or s.enemy==Balance.SHELL_THROWER:
				if l.get("balance_revision")!=Balance.REVISION or not Balance.valid_throw_spawn(l,w+1,s):return "远投伤害或护甲不符"
		if wave.spawns[0].at_tick!=0:return "每波至少一名来敌须在0帧出场"
		if l.get("balance_revision","")=="S5-2":
			if wave.spawns.size()+2*wave.spawns.filter(func(s):return s.enemy=="sprout_slime").size()>56:return "含分裂子体的潜在实体超过56，请分散为多个波次"
			if wave.spawns.filter(func(s):return s.get("elite",false)).size()>1:return "每波最多一名精英"
	var raid_error:=CounterRaid.check_level(l)
	if not raid_error.is_empty():return raid_error
	if not FrontlineOutpost.authored_valid(l):return "前哨配置无效"
	if not preload("res://scripts/garden_guard/s7_wave_pressure.gd").valid_level(l, paths.size()):
		return "轮路提示与实际入场队列不匹配"
	return Mechanics.validate(l)
func save_override(level: Dictionary) -> bool:
	error=validate(level)
	if not error.is_empty():return false
	if not entries.has(level.id) or level.get("unlock_after") != entries[level.id].unlock_after:
		error = "自定义关卡需要使用正式目录中的编号和前置关卡"
		return false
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
	cached_levels.erase(level.id)
	overrides[level.id]=level.duplicate(true)
	return true

static func convert_balance_v2(level: Dictionary) -> Dictionary:
	var converted=level.duplicate(true)
	converted.balance_revision="S5-2";converted.schedule_revision="authored_v2"
	return converted

static func sort_spawns(spawns: Array) -> void:
	for i in range(spawns.size()):spawns[i].editor_order=i
	spawns.sort_custom(func(a,b):return a.at_tick<b.at_tick if a.at_tick!=b.at_tick else a.lane<b.lane if a.lane!=b.lane else a.editor_order<b.editor_order)
	for spawn in spawns:spawn.erase("editor_order")
