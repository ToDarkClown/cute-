extends "res://scripts/garden_guard/s3_frozen/save_store.gd"
const Wallet=preload("res://scripts/garden_guard/economy/wallet.gd")
const Cosmetics=preload("res://scripts/garden_guard/s5_cosmetics.gd")
const FunShop18=preload("res://scripts/garden_guard/m18_fun_shop.gd")
const BalanceSave=preload("res://scripts/garden_guard/s5_balance_save.gd")
const Model5=preload("res://scripts/garden_guard/model.gd")
const Store4=preload("res://scripts/garden_guard/s4_frozen/s4_save_store.gd")
const Routes=preload("res://scripts/garden_guard/s5_routes.gd")
const BossKey=preload("res://scripts/garden_guard/s5_boss_key.gd")
const Arcade=preload("res://scripts/garden_guard/s5_arcade.gd")
const SkyProgress=preload("res://scripts/garden_guard/sky_progress.gd")
const Garden=preload("res://scripts/garden_guard/s5_garden.gd")
const RouteUpgrades=preload("res://scripts/garden_guard/s5_route_upgrades.gd")
const DeskSpace = preload("res://scripts/garden_guard/s6_desktop_space.gd")
var validation_model: RefCounted
var validation_defaults: Dictionary
var inherited_wishes: Array=[]
var io_mutex=Mutex.new()
static var profile_locks: Dictionary = {}

func lock_profile() -> bool:
	var path := ProjectSettings.globalize_path(folder).simplify_path().to_lower()
	if profile_locks.has(path):
		return true
	# The OS releases the exclusive listener even after a process crash.
	var listener := TCPServer.new()
	var port := 49152 + posmod(path.hash(), 16384)
	if listener.listen(port, "127.0.0.1") != OK:
		blocked = true
		return reject("已有另一个游戏窗口正在使用此存档，原文件已保留。")
	profile_locks[path] = listener
	return true
func reject(message: String) -> bool:error=message;return false
func ids(items: Array) -> Array:return items.map(func(x):return x.id)
func unique(items: Variant, allowed: Array) -> bool:
	if not items is Array:return false
	var seen=[]
	for id in items:
		if not id in allowed or id in seen:return false
		seen.append(id)
	return true
func valid_pet_life(life: Variant, unlocked: Array, toys: Array) -> bool:
	if not life is Dictionary or not life.get("actors") is Dictionary:
		return false
	var profiles = Model5.Companion.PetProfiles
	if not profiles.ACTIVITY.has(life.get("activity", "natural")):
		return false
	var allowed_furniture: Array = profiles.FURNITURE.keys()
	if FunShop18.active():
		allowed_furniture.append_array(FunShop18.EXTRA_FURNITURE.keys())
	if not profiles.MODES.has(life.get("mode")) or not unique(life.get("furniture"), allowed_furniture):
		return false
	if not life.get("placed") in [""] + life.furniture or not life.get("toy") in [""] + toys:
		return false
	if not number(life.get("toy_x"), 0, 1) or not number(life.get("furniture_x"), 0, 1):
		return false
	if life.has("desktop_furniture"):
		if not life.desktop_furniture is Dictionary:
			return false
		for id in life.desktop_furniture:
			var placement: Variant = life.desktop_furniture[id]
			if id not in life.furniture or not placement is Dictionary or not placement.get("placed") is bool:
				return false
			# Disconnected monitors and invalid coordinates are recovered at placement time.
	for actor in life.actors:
		var entry: Variant = life.actors[actor]
		if not actor in unlocked or not profiles.ACTORS.has(actor) or not entry is Dictionary:
			return false
		if not number(entry.get("bond"), 0, 100, true) or not unique(entry.get("seen"), profiles.EVENTS.keys()):
			return false
		for need in ["mood", "fullness", "energy"]:
			if not number(entry.get(need), 0, 100):
				return false
	return true

func project4(s: Dictionary) -> Dictionary:
	var p=s.duplicate(true);p.schema_version=4;p.content_version="GG1.2.0-s4";p.mode="desktop" if s.mode!="main" else "main"
	p.profile.erase("card_dex")
	p.profile.erase("card_dex_new")
	p.profile.erase("card_dex_completed_seen")
	p.profile.unlocked=p.profile.unlocked.filter(func(id):return not id in ["deepseek","claude"])
	p.profile.crops = p.profile.crops.filter(func(id): return not Garden.NEW_CROPS.has(id))
	if Garden.NEW_CROPS.has(p.camp.crop_id):
		p.camp.crop_id = "daikon"
		p.camp.remaining = 0
	if Garden.NEW_CROPS.has(p.camp.auto_seed):
		p.camp.auto_seed = "daikon"
	for id in Garden.NEW_CROPS:
		p.camp.materials.erase(id)
	# The frozen S4 validator only sees this copy. S5 validates the actual stock separately.
	for material in Garden.CROP_MATERIALS.values():
		if p.camp.materials.has(material):
			p.camp.materials[material] = mini(p.camp.materials[material], 3)
	if inherited_wishes.is_empty():inherited_wishes=Store4.S4Model.new().rules.wishes
	var wishes=inherited_wishes;var wish_ids=ids(wishes);var aliases=wishes.map(func(w):return w.reward_alias)
	p.camp.claimed=p.camp.claimed.filter(func(id):return id in wish_ids);p.camp.collections=p.camp.collections.filter(func(id):return id in aliases)
	for id in p.camp.wishes.keys():
		if not id in wish_ids:p.camp.wishes.erase(id)
	if not p.camp.active_wish in wish_ids:p.camp.active_wish=""
	if not p.camp.guardian in p.profile.unlocked:p.camp.guardian="bigmouth"
	if not p.camp.theme in aliases:p.camp.theme=""
	p.profile.decor=p.profile.decor.filter(func(id):return not id.begins_with("s5_"))
	for slot in ["A","B","C"]:
		if not p.camp.decor_slots[slot] in p.profile.decor:p.camp.decor_slots[slot]=""
	p.camp.decor=p.camp.decor_slots.A
	for i in range(p.profile.presets.size()):
		if p.profile.presets[i].has("route_recipe_id"):p.profile.presets[i]={}
		elif p.profile.presets[i].get("crops") is Array:
			var crops: Array = p.profile.presets[i].crops
			p.profile.presets[i].crops = crops.map(func(id): return "daikon" if Garden.NEW_CROPS.has(id) else id)
	p.profile.reports=p.profile.reports.filter(func(r):return not r.has("route"))
	p.profile.cleared=p.profile.cleared.filter(func(id):return not id.begins_with("G"))
	p.profile.modifier_marks=p.profile.modifier_marks.filter(func(id):return not id.begins_with("G"))
	if p.battle.get("ruleset")=="S5":p.battle={}
	return p
func valid(value: Variant) -> bool:
	io_mutex.lock()
	var result=valid_serial(value)
	io_mutex.unlock()
	return result
func valid_serial(value: Variant) -> bool:
	if not value is Dictionary:return reject("存档不是对象")
	var s=Model5.normalize(value)
	var version = s.get("schema_version")
	if not version is int:return reject("存档版本无效")
	if version<5:
		var old=Store4.new();var ok=old.valid(s);error=old.error;return ok
	if version!=5 or s.get("content_version")!="GG1.3.0-s5":return reject("存档版本不支持")
	for key in ["profile","camp","battle","settings"]:
		if not s.get(key) is Dictionary:return reject("缺少"+key)
	if not s.get("mode") in ["main","desktop","garden","pet","typing"]:return reject("未知窗口模式")
	if validation_model==null:
		validation_model=Model5.new()
		validation_defaults=validation_model.fresh()
		# Validate before migrate_settings fills optional typing preferences.
		# Explicit values still go through type and range checks below.
		validation_defaults.settings.erase("typing_volume")
		validation_defaults.settings.erase("typing_mute")
		validation_defaults.settings.erase("typing_key_feedback")
		validation_defaults.settings.erase("typing_feedback_level")
		validation_defaults.settings.erase("typing_desk_theme")
		validation_defaults.settings.erase("typing_tone")
		validation_defaults.settings.erase("typing_click_defaults_applied")
		validation_defaults.settings.erase("s5_tutorials")
		validation_defaults.settings.erase("s5_enemy_encounters")
	if not preload("res://scripts/garden_guard/s5_onboarding.gd").valid_list(s.settings.get("s5_tutorials",[])):
		return reject("新手引导记录无效")
	if not preload("res://scripts/garden_guard/s7_enemy_encounter_guide.gd").valid_list(s.settings.get("s5_enemy_encounters",[])):
		return reject("来客初见记录无效")
	if not preload("res://scripts/garden_guard/s7_mechanic_guide.gd").valid_list(s.settings.get("s5_mechanic_tutorials",[])):
		return reject("关卡机制引导记录无效")
	var model=validation_model;model.state=s;var defaults=validation_defaults
	var p=s.profile;var c=s.camp
	if not Model5.HarvestWater.valid(p, s.battle):return reject("浇水道具记录无效")
	if not Model5.GrainPads.valid(s.battle):return reject("守位封禁记录无效")
	for key in ["settled","point_events"]:
		if not p.get(key) is Array:return reject("进度列表类型错误："+key)
	if not c.get("harvested") is Array or not c.get("activity_done") is Array:return reject("生活记录无效")
	var progress_rules=Model5.Progress
	if p.has("economy") and not p.has("economy_version"):
		return reject("已有钱包流水但缺少经济版本，无法安全换算余额")
	if p.has("economy_version"):
		if p.economy_version != Wallet.Rules.VERSION or not p.get("economy") is Dictionary:
			return reject("经济版本无效")
		var book: Dictionary = p.economy
		if not book.get("recent") is Array or book.recent.size() > Wallet.HISTORY or not book.get("totals") is Dictionary or not book.get("watermarks") is Dictionary:
			return reject("经济流水无效")
		for entry in book.recent:
			if not entry is Dictionary or not entry.get("tx_id") is String or entry.tx_id.is_empty():
				return reject("经济交易标识无效")
		for key in book.watermarks:
			if key not in ["campaign", "arcade", "card_buy", "garden/1", "garden/2", "garden/3", "garden/4",
					"cabinet_stake", "cabinet_return"] or not number(book.watermarks[key], 1, Wallet.MAX_STAT, true):
				return reject("经济去重水位无效")
		for source in book.totals:
			if source not in Wallet.SOURCES or not book.totals[source] is Dictionary:
				return reject("经济来源无效")
			for field in ["income", "spend", "refund", "net", "count", "active_ms"]:
				if not number(book.totals[source].get(field), -Wallet.MAX_STAT if field == "net" else 0, Wallet.MAX_STAT, true):
					return reject("经济统计无效")
	if not p.has("coins") and progress_rules.PROFILE_KEYS.any(func(key):return p.has(key)):
		return reject("金币进度缺失")
	progress_rules.install(s)
	if not progress_rules.Cards.valid(p,number):return reject("卡牌图鉴数据无效")
	var cosmetic_problem = model.cosmetic_shop.validate(p)
	if not cosmetic_problem.is_empty():return reject(cosmetic_problem)
	Cosmetics.install(p)
	Model5.Companion.install_affection(c)
	var plots: Variant = c.get("production_plots", [])
	if not plots is Array or plots.size() > 3:
		return reject("小院地块无效")
	for plot in plots:
		if not plot is Dictionary or plot.get("crop_id") not in [""] + p.crops:
			return reject("小院地块作物无效")
		if not number(plot.get("remaining"), 0, 240) or not number(plot.get("cycle"), 0, 1e12, true) or not number(plot.get("harvested"), 0, plot.cycle, true):
			return reject("小院生产进度无效")
		if not plot.get("auto") is bool or not plot.get("watered") is bool:
			return reject("小院托管配置无效")
	for section in ["profile","camp","settings"]:
		for key in defaults[section]:
			if key in ["economy_version", "economy", "production_plots", "campaign_recruits", "growth_ranks", "growth_seen", "growth_notices", "guardian_gate_carry_v1"]:continue
			if not s[section].has(key):return reject("缺少字段"+section+"/"+key)
	if not p.last_coin_mission is String or (not p.last_coin_mission.is_empty() and not p.last_coin_mission in p.settled):return reject("金币结算记录无效")
	var growth := Model5.Growth
	var items: Dictionary = growth.items()
	var talent_ids := items.keys().filter(func(id): return items[id].kind == "talents")
	if not unique(p.tree,talent_ids):return reject("天赋树节点无效")
	if not growth.valid_ranks(p.get("growth_ranks", {}), p.tree):return reject("永久成长等级无效")
	for key in ["growth_seen", "growth_notices"]:
		var marks: Variant = p.get(key, [])
		if not marks is Array or marks.size() > 2048 or marks.any(func(id): return not id is String or id.length() > 80):
			return reject("成长通知记录无效")
	for bed in [c] + plots:
		if not number(bed.get("reserve_ripe", 0), 0, growth.rank(p, "storage"), true) or not number(bed.get("reserve_elapsed", 0), 0, 240):
			return reject("小院储藏进度无效")
		if not bed.get("legacy_automation", false) is bool or not number(bed.get("auto_credit", 0), 0, 10):
			return reject("小院托管额度无效")
	for key in ["coins","garden_harvests","arcade_completed"]:
		if not number(p[key],0,1000000000,true):return reject("金币或进度数值无效")
	for id in p.tree:
		var node: Dictionary=items[id]
		if not node.parent.is_empty() and not node.parent in p.tree:return reject("天赋树前置缺失")
		if not node.legacy and not p.get("growth_ranks", {}).has(id):return reject("新天赋缺少等级")
		if node.legacy and node.has("actor") and (not p.get("unlocked") is Array or not node.actor in p.unlocked):return reject("天赋守卫缺失")
		if node.legacy and node.has("tool") and (not p.get("tools") is Array or not node.tool in p.tools):return reject("天赋技能缺失")
	var achievement_ids=progress_rules.ACHIEVEMENTS.map(func(entry):return entry[0])
	if not unique(p.achievements,achievement_ids) or not unique(p.achievement_tips,p.achievements):return reject("成就记录无效")
	for key in ["materials","wishes","friendship","decor_slots","meals","cooking","activity"]:
		if not c[key] is Dictionary:return reject("生活对象类型错误："+key)
	for key in ["decor", "modifier_marks"]:
		if not p[key] is Array or p[key].any(func(id): return not id is String):
			return reject("进度列表类型错误："+key)
	for slot in ["A","B","C"]:
		if not c.decor_slots.get(slot) is String:return reject("装饰槽数据无效")
	var crop_ids := ids(model.data.crops)
	if not unique(p.crops, crop_ids) or not c.crop_id in p.crops or not c.auto_seed in crop_ids:
		return reject("作物或种子选择无效")
	if not number(c.remaining, 0, model.crop(c.crop_id).desktop_seconds):
		return reject("作物生长时间无效")
	for id in c.materials:
		if not id in Garden.CROP_MATERIALS.values() + Garden.NEW_CROPS.keys() or not number(c.materials[id], 0, Garden.CAPACITY, true):
			return reject("蔬菜库存无效")
	for key in ["claimed","collections","tastes","activity_done","activity_records","cooked","harvested","visitor_seen","visitor_gifted"]:
		if not c[key] is Array:return reject("生活列表类型错误："+key)
	for key in ["presets","reports","s5_events","route_history"]:
		if not p[key] is Array:return reject("进度列表类型错误："+key)
	if p.presets.size()!=3 or p.reports.size()>3:return reject("草案或战报容量错误")
	if not unique(p.cleared,ids(model.data.levels)):return reject("未知或重复的通关关卡")
	for item in p.presets+p.reports:
		if not item is Dictionary:return reject("草案或战报类型错误")
	for preset in p.presets:
		if preset.has("crops") and (not preset.crops is Array or preset.crops.any(func(id): return not id in crop_ids)):
			return reject("草案种子无效")
	if not unique(p.unlocked,ids(model.data.guardians)) or not unique(p.tools,ids(model.s5.tools)):return reject("未知伙伴或工具")
	if p.has("campaign_recruits") and not unique(p.campaign_recruits, p.unlocked):
		return reject("主线招募进度无效")
	if not growth.valid_carry(p):return reject("守卫培养资格无效")
	if p.has("campaign_legacy_systems"):
		var prior = p.campaign_legacy_systems
		if not prior is Dictionary or not prior.get("third_plot") is bool or not unique(prior.get("tools"), p.tools) or not unique(prior.get("crops"), p.crops):
			return reject("旧档主线系统权限无效")
	if not c.selected_companion_id in p.unlocked or c.guardian!=c.selected_companion_id:return reject("生活伙伴不同步")
	if not c.meals is Dictionary or c.meals.size()!=4 or not c.tastes is Array:return reject("料理记录无效")
	var total=0;var taste_ids=[]
	for r in model.s5.recipes:
		if not number(c.meals.get(r.id),0,6,true):return reject("料理库存越界")
		total+=c.meals[r.id]
		for actor in model.s5.companions:taste_ids.append(actor+"|"+r.id)
	if total>6 or not unique(c.tastes,taste_ids):return reject("料理容量或口味无效")
	var affection = c.companion_affection
	var companions: Array = model.s5.companions
	if not affection is Dictionary or not affection.get("experiences") is Dictionary:
		return reject("伙伴好感度记录无效")
	var allowed_toys: Array = Model5.Companion.TOYS.keys()
	if FunShop18.active():
		allowed_toys.append_array(FunShop18.EXTRA_TOYS.keys())
	if not unique(affection.get("photos"), companions) or not unique(affection.get("toys"), allowed_toys):
		return reject("合照或玩具记录无效")
	if not valid_pet_life(c.pet_life, p.unlocked, affection.toys):
		return reject("桌宠生活记录无效")
	var experiences: Array = ["pet", "snack", "leaf", "play_pea", "play_ball"] + Arcade.KINDS
	for actor in affection.experiences:
		if actor not in companions or actor not in p.unlocked or not unique(affection.experiences[actor], experiences):
			return reject("伙伴互动经历无效")
	for actor in affection.photos:
		if actor not in p.unlocked or model.camp_goals.affection(actor) < Model5.Companion.AFFECTION_MAX:
			return reject("合照解锁条件不满足")
	if not unique(c.claimed,ids(model.rules.wishes)) or not unique(c.collections,model.rules.wishes.map(func(w):return w.reward_alias)):return reject("收藏ID无效")
	if not c.active_wish in [""]+ids(model.rules.wishes):return reject("心愿ID无效")
	for id in c.wishes:
		var w=model.lookup(model.rules.wishes,id);var progress=c.wishes[id]
		if w.is_empty() or not progress is Dictionary or not progress.get("delivered") is Dictionary or not progress.get("action") is bool:return reject("心愿进度无效")
		for material in ["leaf","root","bean"]:
			if not number(progress.delivered.get(material),0,w.materials.get(material,0),true):return reject("交付越界")
	for w in model.rules.wishes:
		if w.id in c.claimed:
			if not w.reward_alias in c.collections or not c.wishes.has(w.id) or not c.wishes[w.id].action or (w.parent!=null and not w.parent in c.claimed):return reject("未完成心愿领奖")
			for material in w.materials:
				if c.wishes[w.id].delivered[material]!=w.materials[material]:return reject("心愿材料不足")
	for actor in model.s5.companions:
		if not number(c.friendship.get(actor),0,3,true):return reject("亲密越界")
	if not c.cooking is Dictionary or not c.cooking.get("recipe") in [""]+ids(model.s5.recipes) or not number(c.cooking.get("steps"),0,3,true):return reject("料理制作阶段无效")
	for key in ["activity_counter","cooking_counter"]:
		if not number(c.get(key),0,1e12,true):return reject("活动计数无效")
	if not c.activity is Dictionary:return reject("陪玩状态无效")
	var checkpoint: Variant = c.activity.get("economy_checkpoint", {})
	if not checkpoint is Dictionary or not number(c.activity.get("economy_ms", 0), 0, 1e12) \
			or not number(c.activity.get("economy_credit", 0), 0, 999999999, true):
		return reject("小游戏经济时钟无效")
	if not checkpoint.is_empty():
		if not checkpoint.get("marker") is String or checkpoint.marker.length() > 80:
			return reject("小游戏检查点标记无效")
		for spec in [["sequence",1e12],["credit",999999999],["elapsed_ms",1e12],["paid",Wallet.MAX_STAT]]:
			if not number(checkpoint.get(spec[0]), 0, spec[1], true):
				return reject("小游戏检查点数值无效")
	if c.has("sky_progress") and not SkyProgress.valid_record(c.sky_progress):return reject("萝卜空战纪录无效")
	if not number(c.get("breakout_checkpoint", 1), 1, Arcade.Deluxe.Breakout.Data.MAX_STAGE, true):return reject("弹球关卡进度无效")
	# Optional: the endless ladder's best reached stage and best combo.
	if c.has("breakout_best"):
		var peak: Variant = c.breakout_best
		if not peak is Dictionary or not number(peak.get("stage"), 0, Arcade.Deluxe.Breakout.Data.MAX_STAGE, true) \
				or not number(peak.get("combo"), 0, Arcade.Limits.COUNTER, true) \
				or not number(peak.get("cleared", 0), 0, Arcade.Limits.STAGE, true):return reject("弹球最高纪录无效")
	if c.has("fruit_v4") and not Arcade.Slots.Fruit.valid_history(c.fruit_v4):
		return reject("跑灯水果机记录无效")
	if c.has("slot_stats"):
		var ss: Variant = c.slot_stats
		if not ss is Dictionary or not number(ss.get("spins"), 0, 1_000_000_000, true) \
				or not number(ss.get("wins"), 0, int(ss.get("spins", 0)), true) \
				or not number(ss.get("best_lines"), 0, Arcade.Slots.LINES.size(), true):
			return reject("摇杆老虎机统计无效")
	if c.activity.get("kind") == SkyProgress.KIND:
		if not SkyProgress.valid(c.activity,c,p.unlocked,progress_rules.ARCADE_COINS):return reject("萝卜空战存档无效")
	elif not c.activity.is_empty() and Arcade.Slots.is_slot(c.activity):
		var a=c.activity
		if not Arcade.Slots.valid(a) or not a.get("actor") in p.unlocked or not number(a.get("id"),1,c.activity_counter,true) or a.id in c.activity_done:return reject("机台状态无效")
		if a.kind == Arcade.Slots.FRUIT and a.get("version") == Arcade.Slots.FRUIT_VERSION and a.spun:
			if not c.has("fruit_v4") or c.fruit_v4.pool != a.fruit_result.pool_after:
				return reject("跑灯水果机彩金与上轮结果不一致")
	elif not c.activity.is_empty() and Arcade.is_modern(c.activity):
		var a=c.activity
		if not Arcade.valid(a) or not a.get("actor") in p.unlocked or not number(a.get("id"),1,c.activity_counter,true) or a.id in c.activity_done:return reject("新小游戏状态无效")
	elif not c.activity.is_empty():
		var a=c.activity
		if not a.get("kind") in ["play_pea","play_ball"] or not a.get("actor") in p.unlocked or not number(a.get("elapsed"),0,Arcade.Limits.ELAPSED if a.get("kind")=="play_ball" and a.get("version",1)==2 else (30 if a.get("version",1)==2 else 15)) or not number(a.get("id"),1,c.activity_counter,true) or not a.get("paused") is bool or not a.get("easy") is bool:return reject("陪玩数据无效")
		if a.id in c.activity_done:return reject("已完成活动仍活跃")
		for key in ["score","spawn","rng"]:
			if not number(a.get(key),0,4294967295,true):return reject("陪玩计数错误")
		if a.spawn>(100 if a.get("version",1)==2 else 7) or a.score>1000 or not number(a.get("bowl_x"),24,296) or not number(a.get("pet_x"),0,320):return reject("陪玩位置或计分错误")
		if not a.get("ball") is Array or a.ball.size()!=2 or not a.get("pea") is Dictionary:return reject("玩具状态错误")
		for coordinate in a.ball:
			if not number(coordinate,0,320):return reject("球位置错误")
		if not a.pea.is_empty() and (not number(a.pea.get("x"),0,320) or not number(a.pea.get("y"),0,200)):return reject("豆豆位置错误")
		if a.get("version",1)==2:
			if (a.get("duration")!=30 and (a.kind!="play_ball" or a.get("duration")!=0)) or not number(a.get("lives"),0,3,true) or not number(a.get("feedback_for"),0,1) or not a.get("feedback") is String or not number(a.get("spawn_in"),-30,1):return reject("小游戏时钟错误")
			if not a.get("velocity") is Array or a.velocity.size()!=2 or not a.get("bricks") is Array or a.bricks.size()!=(12 if a.kind=="play_ball" else 0):return reject("弹球场地错误")
			for v in a.velocity:
				if not number(v,-500,500):return reject("弹球速度错误")
			for i in range(a.bricks.size()):
				var brick=a.bricks[i]
				if not brick is Dictionary or brick.get("x")!=24+(i%4)*70 or brick.get("y")!=59+int(i/4)*19 or not number(brick.get("hp"),0,1,true):return reject("砖块状态错误")
	var reward_ids=[]
	for kind in Arcade.GOALS:
		for threshold in Arcade.GOALS[kind]:reward_ids.append(kind+"_"+str(threshold))
	if not unique(c.get("play_rewards",[]),reward_ids):return reject("陪玩奖励记录错误")
	var best=c.get("arcade_best",{})
	if not best is Dictionary:return reject("最高分记录错误")
	for kind in best:
		if not kind in Arcade.NAMES or not number(best[kind],0,10000 if kind=="play_pea" else Arcade.Limits.SCORE,true):return reject("最高分范围错误")
	if not number(c.get("bubble_best", 0), 0, Arcade.Limits.SCORE, true):return reject("泡泡龙最高分错误")
	# Optional: the endless ladder's best reached and best cleared level.
	if c.has("bubble_stage"):
		var run: Variant = c.bubble_stage
		if not run is Dictionary or not number(run.get("reached"), 0, Arcade.Deluxe.Bubble.MAX_STAGE, true) \
				or not number(run.get("cleared"), 0, Arcade.Deluxe.Bubble.MAX_STAGE, true):return reject("泡泡龙关卡纪录无效")
	var result=c.get("activity_result",{})
	if not result is Dictionary:return reject("陪玩结算类型错误")
	if not result.is_empty():
		if result.get("kind") == "play_ball" or (result.get("kind") == "play_bubble" and result.has("bubble")):
			if not number(result.get("coins", 0), 0, Wallet.MAX_STAT if result.get("economy_version") == Wallet.Rules.VERSION else progress_rules.ARCADE_COINS[-1], true):return reject("弹球金币无效")
		elif not number(result.get("coins",0),0,Wallet.MAX_STAT if result.get("economy_version") == Wallet.Rules.VERSION else progress_rules.ARCADE_COINS[-1],true):return reject("小游戏金币无效")
		if not result.get("id") in c.activity_done or not result.get("kind") in Arcade.NAMES or not result.get("actor") in p.unlocked or not number(result.get("score"),-1000 if result.kind=="play_pea" else 0,10000 if result.kind=="play_pea" else Arcade.Limits.SCORE,true) or not number(result.get("reward"),0,2,true) or not result.get("full") is bool or not c.activity.is_empty():return reject("陪玩结算错误")
		if result.get("version")==4 and (not result.get("won") is bool or not number(result.get("stage"),1,Arcade.Deluxe.Breakout.Data.MAX_STAGE if result.kind=="play_ball" else (Arcade.Deluxe.Bubble.MAX_STAGE if result.kind=="play_bubble" else 100),true) or not number(result.get("best_combo"),0,Arcade.Limits.COUNTER,true)):return reject("小游戏结算数据错误")
		if result.has("cleared_count") and not number(result.cleared_count, 0, Arcade.Limits.STAGE, true):
			return reject("本局完成关卡数错误")
		if result.has("level"):
			if result.kind != "play_marble" or not number(result.level, 1, Arcade.Limits.STAGE, true) \
					or not number(result.get("waves"), 0, 4, true) or not number(result.get("wave"), 1, result.waves if result.waves > 0 else 4, true) \
					or not result.get("level_done") is bool:
				return reject("连珠小径结算纪录无效")
		if result.has("breakout"):
			var peak: Variant = result.breakout
			if result.kind != "play_ball" or not peak is Dictionary:return reject("弹球结算记录无效")
			for spec in [["stage", Arcade.Deluxe.Breakout.Data.MAX_STAGE], ["best_stage", Arcade.Deluxe.Breakout.Data.MAX_STAGE], ["best_cleared", Arcade.Deluxe.Breakout.Data.MAX_STAGE], ["combo", Arcade.Limits.COUNTER], ["best_combo", Arcade.Limits.COUNTER]]:
				if not number(peak.get(spec[0], 0 if spec[0] == "best_cleared" else null), 0, spec[1], true):return reject("弹球结算纪录越界")
			if not peak.get("record") is bool:return reject("弹球结算纪录类型错误")
		if result.has("catches") or result.has("goldens") or result.has("harvests"):
			if result.kind != "play_pea" or result.get("version") != 4:return reject("接种子统计不属于接种子")
			if not number(result.catches,0,5000,true) or not number(result.goldens,0,2000,true) or not number(result.harvests,0,500,true):return reject("接种子统计越界")
		if result.has("bubble"):
			var bubble: Variant = result.bubble
			if result.kind != "play_bubble" or result.get("version") != 4 or not bubble is Dictionary:return reject("泡泡龙结算类型错误")
			for spec in [["max_pop", 100], ["max_fall", 100], ["credit", 999999999], ["best", Arcade.Limits.SCORE],
					["stage", Arcade.Deluxe.Bubble.MAX_STAGE], ["cleared", Arcade.Deluxe.Bubble.MAX_STAGE],
					["best_stage", Arcade.Deluxe.Bubble.MAX_STAGE], ["best_cleared", Arcade.Deluxe.Bubble.MAX_STAGE]]:
				if not number(bubble.get(spec[0]), 0, spec[1], true):return reject("泡泡龙结算范围错误")
			if bubble.has("fresh") and not bubble.fresh is bool:return reject("泡泡龙纪录标记无效")
			if not bubble.get("record") is bool or not bubble.get("reason") is String or bubble.reason.length() > 160:return reject("泡泡龙结算数据错误")
		if result.has("token_earned") and (not result.token_earned is bool or not result.token_earned or result.get("version") != 4 or not Cosmetics.ARCADE_TOKENS.has(result.kind) or result.score < Cosmetics.ARCADE_TOKENS[result.kind].score):return reject("小游戏兑换物结算无效")
		if result.has("missions") and (result.kind != "play_pinball" or not number(result.missions,0,Arcade.Limits.COUNTER,true)):return reject("弹珠台任务结算数据错误")
	if c.activity_done.size()>128 or c.cooked.size()>128 or c.activity_records.size()>16:return reject("活动历史未限长")
	if not number(c.cooking.get("id"),0,c.cooking_counter,true) or (not c.cooking.recipe.is_empty() and c.cooking.id in c.cooked):return reject("料理事件错误")
	if not c.life_clip in model.s5.life_clips.map(func(clip):return clip.name) or not number(c.life_elapsed,0,1e12):return reject("生活动作无效")
	for key in ["auto_aim_pause","easy_play","pet_large"]:
		if not s.settings[key] is bool:return reject("设置类型错误")
	for key in ["garden_scale","pet_scale","typing_scale"]:
		if s.settings.has(key) and not number(s.settings[key],.75 if key=="garden_scale" else .5,16.0):return reject("窗口缩放越界")
	if s.settings.has("garden_fps") and not (number(s.settings.garden_fps, 30, 60) and s.settings.garden_fps in [30, 60]):
		return reject("小院帧率设置无效")
	if s.settings.has("typing_actor") and s.settings.typing_actor not in ["deepseek", "claude"]:return reject("旧打字角色设置无效")
	if s.settings.has("typing_companion_id") and (not s.settings.typing_companion_id is String or s.settings.typing_companion_id.length() > 64):
		return reject("打字伙伴设置无效")
	if s.settings.has("typing_feedback_level") and (not s.settings.typing_feedback_level is String or s.settings.typing_feedback_level not in Model5.TYPING_FEEDBACK_LEVELS):
		return reject("打字反馈程度无效")
	if s.settings.has("typing_desk_theme") and (not s.settings.typing_desk_theme is String or s.settings.typing_desk_theme not in Model5.TYPING_DESK_THEMES):
		return reject("打字桌面主题无效")
	if s.settings.has("typing_tone") and (not s.settings.typing_tone is String or s.settings.typing_tone not in Model5.TYPING_TONES):
		return reject("敲键音色无效")
	if s.settings.has("typing_click_defaults_applied") and not s.settings.typing_click_defaults_applied is bool:return reject("Invalid typing audio preference version")
	if s.settings.has("typing_key_feedback") and not s.settings.typing_key_feedback is bool:return reject("打字键位反馈设置无效")
	if s.settings.has("battle_cosmetic_fx_compact") and not s.settings.battle_cosmetic_fx_compact is bool:
		return reject("战场特效清爽开关无效")
	if s.settings.has("order_intro_seen") and not s.settings.order_intro_seen is bool:return reject("订单引导设置无效")
	for key in ["pet_locked", "typing_locked", "pet_low_power", "pet_fullscreen_hide", "focus_reminder"]:
		if s.settings.has(key) and not s.settings[key] is bool:
			return reject("桌宠设置无效")
	if s.settings.get("pet_range", "nearby") not in DeskSpace.RANGES:
		return reject("桌宠活动范围无效")
	for key in ["pet_window", "typing_window"]:
		if s.settings.has(key) and not s.settings[key] is Dictionary:
			return reject("桌宠窗口设置无效")
	if s.settings.has("boss_key") and not BossKey.valid(s.settings.boss_key):return reject("老板键设置无效")
	if s.settings.has("arcade_scale") and not number(s.settings.arcade_scale,.6,16.0):return reject("小游戏窗口缩放越界")
	for key in ["garden_volume", "pet_volume", "typing_volume"]:
		if s.settings.has(key) and not number(s.settings[key], 0.0, 1.0):
			return reject("窗口音量越界")
	for key in ["pet_mute", "typing_mute", "global_mute"]:
		if s.settings.has(key) and not s.settings[key] is bool:
			return reject("静音设置无效")
	if s.settings.has("arcade_volumes"):
		if not s.settings.arcade_volumes is Dictionary:
			return reject("小游戏音量设置无效")
		for gain in s.settings.arcade_volumes.values():
			if not number(gain, 0.0, 1.0):
				return reject("小游戏音量越界")
	if not Model5.Sluice.valid_auto(s.battle):return reject("自动开闸记录或来客路线无效")
	if not Model5.Sluice.valid(s.battle):return reject("双闸记录无效")
	if not Model5.S5Combat.Outpost.valid(s.battle,p):return reject("前哨守田记录无效")
	var old=Store4.new()
	if not old.valid(project4(s)):return reject("继承状态："+old.error)
	var b=s.battle
	if b.is_empty() or b.get("ruleset")!="S5":return true
	if b.has("tree") and not unique(b.tree,p.tree):return reject("出征天赋快照无效")
	if b.has("growth_ranks"):
		if not b.has("tree") or not growth.valid_ranks(b.growth_ranks, b.tree, true):return reject("出征成长快照无效")
		for id in b.growth_ranks:
			if b.growth_ranks[id] > growth.rank(p, id):return reject("出征成长等级超出已购等级")
	if not b.get("growth_preview", false) is bool:return reject("出征预览标记无效")
	if not b.get("editor_preview", false) is bool:return reject("编辑器试玩标记无效")
	if not number(b.get("tactics_revision", 0), 0, 1, true) or not number(b.get("leafy_bonus_remainder", 0), 0, 1, true):
		return reject("战术规则或叶菜收获累计无效")
	if b.get("tactics_revision", 0) == 1 and (not b.get("report") is Dictionary or not b.report.get("facility_events") is Array):
		return reject("缺少路线设施战报")
	if b.has("defeat_reward") and (b.phase != "defeat" or not number(b.defeat_reward, 1, Wallet.MAX_BALANCE, true) \
			or b.get("coins_earned", -1) > b.defeat_reward or not b.has("coins_earned") or b.id in p.settled or not b.get("report_saved", false)):
		return reject("战败结算快照无效")
	if b.has("coins_earned"):
		var maximum: int = Wallet.MAX_BALANCE if b.get("economy_version") == Wallet.Rules.VERSION else progress_rules.CLEAR_COINS
		if not number(b.coins_earned, 0, maximum, true):return reject("出征金币无效")
	if not b.get("level") is String:return reject("关卡编号类型错误")
	for key in ["food","hp","shield","wave","tick","spawn_cursor","next_id","kills","leaks","commands_left","focus_until","harvest_count"]:
		if not number(b.get(key),0,1e12,true):return reject("战斗计数无效"+key)
	if b.level.begins_with("G") or model.Campaign.valid_sample_id(b.level):
		if not b.get("campaign_snapshot") is Dictionary:return reject("缺少关卡快照")
		var problem=model.Campaign.validate(b.campaign_snapshot.get("level"))
		if not problem.is_empty():return reject("关卡快照："+problem)
	if b.has("campaign_recruits") and not unique(b.campaign_recruits, p.get("campaign_recruits", p.unlocked)):
		return reject("战斗招募快照无效")
	if b.has("campaign_systems"):
		var systems = b.campaign_systems
		if not systems is Dictionary or not systems.get("facilities") is bool or not unique(systems.get("locked_tools"), model.campaign.progression.tools_after.keys()):
			return reject("战斗开放系统快照无效")
		if systems.has("third_plot") and not systems.third_plot is bool:
			return reject("战斗田格开放快照无效")
		if systems.has("locked_crops") and not unique(systems.locked_crops, model.campaign.progression.crops_after.keys()):
			return reject("战斗种子开放快照无效")
	var balance_v2=b.get("balance_revision")=="S5-2"
	if balance_v2:
		var balance_issue=BalanceSave.validate(model,b)
		if not balance_issue.is_empty():return reject(balance_issue)
	if not Model5.CounterRaid.valid(b):return reject("萝卜队反攻记录无效")
	if not b.get("balance_revision") in ["S5-1","S5-2"] or model.level().is_empty() or b.get("map")!=model.level().map or not b.get("phase") in ["prep","battle","reward","goal","victory","defeat"]:return reject("S5战斗版本无效")
	if b.has("lane_rules") and b.lane_rules!=("authored_v2" if balance_v2 else "simultaneous_v1"):return reject("出怪规则版本无效")
	if b.has("armor_revision") and not number(b.armor_revision,2 if balance_v2 else 1,2 if balance_v2 else 1,true):return reject("护甲规则版本无效")
	if not b.get("route") is Dictionary:return reject("缺少路网")
	if not b.route.get("recipe_id") is String or not b.route.get("variant") in ["A","B"]:return reject("路网ID类型错误")
	var recipe=model.lookup(model.s5.routes,b.route.get("recipe_id",""))
	if b.level.begins_with("G") or model.Campaign.valid_sample_id(b.level):
		if not b.get("campaign_snapshot") is Dictionary:return reject("缺少关卡快照")
		var issue=model.Campaign.validate(b.campaign_snapshot.get("level"))
		if not issue.is_empty():return reject("关卡快照："+issue)
		if b.campaign_snapshot.level.id!=b.level:return reject("关卡快照编号不符")
		recipe=b.campaign_snapshot.level.recipe
	if recipe.is_empty() or not recipe.id in model.level().route_pool:return reject("路网未获本关许可")
	var expected=Routes.resolve(recipe,b.route.get("variant",""),model.level().goal=="dual")
	if b.route!=expected or not Routes.validate(b.route).is_empty():return reject("路线几何被改写")
	if b.hp>10 or b.shield>1 or b.food>1000 or not b.get("tool_capacity") in [2,3] or b.commands_left>b.tool_capacity or b.wave>model.level().waves.size():return reject("战斗数值越界")
	var tool_slots: Variant = b.get("tools")
	if not tool_slots is Array or tool_slots.size()!=2 or not unique(tool_slots.filter(func(id):return id!=""),p.tools) or not unique(b.get("upgrades"),ids(model.data.upgrades)):return reject("战斗工具或改良无效")
	if b.has("skill_revision"):
		var new_kit: Variant = b.get("skill_straw")
		# Old snapshots may contain a pending wooden latch. Keep the save valid,
		# but combat no longer reads that field or applies damage immunity.
		var bolt: Variant = b.get("skill_bolt",-2)
		var valid_bolts: Array = [-2,-1] if b.goal.kind=="escort" else [-2,0,1] if b.goal.kind=="dual" else [-2,0]
		if not balance_v2 or b.skill_revision!=model.CampaignSkills.REVISION or not unique(b.get("skill_locks"),model.CampaignSkills.ORDER) or not bolt in valid_bolts or not new_kit is Dictionary:
			return reject("主动技能快照无效")
		if not new_kit.is_empty() and (not number(new_kit.get("x"),22,938) or not number(new_kit.get("y"),28,514)
				or not number(new_kit.get("lane"),0,b.route.paths.size()-1,true) or not number(new_kit.get("until"),0,b.tick+150,true)
				or not number(new_kit.get("next"),0,b.tick+25,true)):
			return reject("弹弓稻草人状态无效")
	var route_ids := ["field_rations"] + ids(model.rules.forms)
	if balance_v2:route_ids.append_array(RouteUpgrades.CARDS.keys())
	if b.get("form") != "" and not b.get("form") in route_ids:return reject("未知改造")
	if b.has("reward_history"):
		var history: Variant = b.reward_history
		if not history is Array or history.size() > 32:return reject("波次改造记录无效")
		var ordinary_ids := ["field_rations"] + ids(model.data.upgrades)
		for entry in history:
			if not entry is Dictionary or not number(entry.get("wave"), 0, model.level().waves.size(), true):return reject("波次改造记录波次无效")
			var kind: Variant = entry.get("kind")
			var source: Variant = entry.get("source")
			var id: Variant = entry.get("id")
			if not kind in ["form", "ordinary"] or not source is String or source.length() > 120 or not id is String:return reject("波次改造记录内容无效")
			var allowed_ids: Array = [""] + (route_ids if kind == "form" else ordinary_ids)
			if not id in allowed_ids:return reject("波次改造记录卡片无效")
	for key in ["guardians","enemies","plots","plot_crops","facilities","pending","followups","zones","seals","reward_queue","candidates"]:
		if not b.get(key) is Array:return reject("缺少战斗数组"+key)
	if b.plots.size() not in [2,3] or b.plot_crops.size() != b.plots.size():
		return reject("战斗田格数量无效")
	for i in b.plots.size():
		var id = b.plot_crops[i]
		if not id in p.crops or not number(b.plots[i], -1, model.crop(id).main_waves, true):
			return reject("战斗田格或种子无效")
	var facility_slots=[]
	for f in b.facilities:
		if not f is Dictionary or not number(f.get("slot_id"),0,b.route.paths.size()-1,true) or f.slot_id in facility_slots or model.lookup(model.data.facilities,f.get("facility_id","")).is_empty() or not number(f.get("paid"),0,20,true) or not f.get("state") in ["armed","used"]:return reject("设施位置或状态无效")
		if b.get("tactics_revision", 0) == 1:
			if not number(f.get("installed_wave"), 0, b.wave, true) or f.get("wave_id") != b.wave or not f.get("trigger_event") is String:
				return reject("路线设施波次无效")
			if (f.state == "used") == f.trigger_event.is_empty():
				return reject("路线设施触发记录无效")
		facility_slots.append(f.slot_id)
	if b.guardians.size()>model.team_cap() or b.enemies.size()>100 or b.pending.size()>100 or b.seals.size()>model.team_cap():return reject("实体容量越界")
	var entity_ids=[];var pads=[]
	for g in b.guardians:
		if not g is Dictionary or not model.can_recruit(g.get("actor", "")) or not number(g.get("pad"),0,b.route.pads.size()-1,true) or g.pad in pads or not number(g.get("hp"),0,model.stats(g.actor).hp) or not number(g.get("shield"),0,10 if balance_v2 else 6,true):return reject("守卫状态无效")
		if b.has("skill_revision"):
			if not number(g.get("soup_left",0),0,3,true) or not number(g.get("soup_at",0),0,b.tick+20,true) or not number(g.get("drum_until",0),0,b.tick+115,true):
				return reject("守卫主动技能状态无效")
		pads.append(g.pad)
		if g.has("paid"):
			var base_cost: int = model.Balance.definition(model,g.actor).cost if balance_v2 else model.definition(g.actor).cost
			var minimum: int = model.definition(g.actor).cost
			# Old in-progress campaign snapshots can contain a purchase at either side
			# of the price change. Keep its actual paid amount (and refund) intact.
			if balance_v2 and g.actor == "mushroom" and model.campaign.positions.has(b.level) and base_cost < model.Balance.CAMPAIGN_MUSHROOM_COST:
				minimum = mini(minimum,maxi(1,base_cost - (1 if b.get("form","") == "route_recruit" else 0)))
				base_cost = model.Balance.CAMPAIGN_MUSHROOM_COST
			if not number(g.paid,minimum,3 if g.actor=="bigmouth" else base_cost,true):return reject("守卫招募费用无效")
		if not number(g.get("skill_in"),0,160 if balance_v2 else 120,true) or not g.get("seal_point") is Array or not g.seal_point.size() in [0,2]:return reject("技能状态无效")
	for e in b.enemies:
		if not e is Dictionary or model.definition(e.get("actor",""),false).is_empty() or not number(e.get("lane"),0,b.route.paths.size()-1,true):return reject("来客ID或道路无效")
		if not number(e.get("armor_bonus",0),0,2,true):return reject("来客护甲无效")
		if not number(e.get("hp"),0,e.get("max_hp",0)) or not number(e.get("distance"),0,model.path_length(e.lane)+4) or not e.get("cart_contact") is bool:return reject("来客状态无效")
		if not e.get("burrow_state") in ["ground","warning","underground","emerging"] or not number(e.get("control_until"),0,1e12,true) or not number(e.get("push_distance"),0,80):return reject("来客控制无效")
		# New tunnels carry only their finite route exit and, during the
		# warning, the original blocker id. Legacy saves need neither.
		if e.has("mole_exit") or e.has("mole_guard"):
			if e.actor != "burrow_mole" or e.get("burrow_done") != true \
					or not number(e.get("mole_exit"),e.distance,model.path_length(e.lane)) \
					or not number(e.get("stage_ticks"),0,20,true) \
					or (e.burrow_state == "warning" and not number(e.get("mole_guard"),1,b.next_id-1,true)) \
					or (e.burrow_state == "underground" and e.has("mole_guard")) \
					or not e.burrow_state in ["warning","underground"]:
				return reject("Invalid mole tunnel")
	for e in b.guardians+b.enemies:
		if not number(e.get("id"),1,b.next_id-1,true) or e.id in entity_ids or not number(e.get("cooldown"),0,1000,true) or not number(e.get("target"),-1,b.next_id-1,true):return reject("实体ID或时钟无效")
		entity_ids.append(e.id)
	for e in b.guardians+b.enemies:
		if e.target!=-1 and not e.target in entity_ids:return reject("悬空目标")
	if not b.get("goal") is Dictionary or b.goal.get("kind")!=model.level().goal:return reject("关卡目标不符")
	if b.goal.kind=="dual":
		if not b.goal.get("hp") is Array or b.goal.hp.size()!=2:return reject("双筐缺失")
		for hp in b.goal.hp:
			if not number(hp,0,6,true):return reject("粮筐生命越界")
	var mechanics: Dictionary = b.get("mechanics", {}) if balance_v2 else {}
	var escort: Dictionary = mechanics.get("escort", {})
	if not b.goal.get("cart") is Dictionary or not number(b.goal.cart.get("hp"),0,escort.get("hp", 6),true) \
			or not number(b.goal.cart.get("distance"),0,model.path_length(model.escort_lane())):return reject("运菜车无效")
	if b.goal.cart.has("arrival_tick") or b.goal.cart.has("arrival_wave"):
		var arrival: Dictionary = b.goal.cart
		if b.goal.kind != "escort" or arrival.get("arrived") != true or arrival.hp <= 0 \
				or not number(arrival.get("arrival_wave"), 0, b.wave, true) \
				or not number(arrival.get("arrival_tick"), 0, 1e12, true) \
				or (arrival.arrival_wave == b.wave and arrival.arrival_tick > b.tick):
			return reject("运菜车入仓记录无效")
	if not mechanics.is_empty() and (not b.get("report") is Dictionary or not b.report.get("mechanics") is Array):
		return reject("关卡机制战报缺失")
	if not escort.is_empty():
		var cart: Dictionary = b.goal.cart
		if cart.get("max_hp") != escort.hp or not cart.get("spawned") is bool or not cart.get("arrived") is bool \
				or not cart.get("segment_done") is bool or not number(cart.get("stop_index"),0,escort.stops.size(),true) \
				or not number(cart.get("wait_left"),-1,200,true):
			return reject("运菜车站点状态无效")
		if cart.arrived != (cart.stop_index == escort.stops.size()) or (cart.arrived and not cart.segment_done):
			return reject("运菜车抵达状态不同步")
		if b.phase == "battle" and (not cart.spawned or cart.stop_index != b.wave + int(cart.segment_done)):
			return reject("护送波次和站点不同步")
		if b.phase == "victory" and (not cart.arrived or cart.hp <= 0):
			return reject("护送胜利需要存活并抵达")
	if mechanics.has("orders"):
		if not b.goal.get("shipped") is Dictionary:
			return reject("订单状态缺失")
		for crop_id in b.goal.shipped:
			if not mechanics.orders.has(crop_id) or not number(b.goal.shipped[crop_id],1,mechanics.orders[crop_id],true):
				return reject("订单交货数量无效")
		if b.phase == "victory" and b.goal.shipped != mechanics.orders:
			return reject("订单胜利需要交齐货物")
	if mechanics.has("boss") and (not b.goal.get("boss_defeated") is bool or (b.phase == "victory" and not b.goal.boss_defeated)):
		return reject("首领结果无效")
	for reward in b.reward_queue:
		if not reward is Dictionary or not reward.get("source") is String or not reward.get("kind") in ["form","ordinary"] or not reward.get("candidates") is Array or reward.candidates.size()!=3:return reject("候选无效")
		var allowed: Array = route_ids if reward.kind == "form" else ["field_rations"] + ids(model.data.upgrades)
		for id in reward.candidates:
			if not id in allowed:return reject("未知候选ID")
	if b.phase=="reward" and (b.reward_queue.is_empty() or b.candidates!=b.reward_queue[0].candidates or b.get("reward_kind")!=b.reward_queue[0].kind):return reject("领奖队列不同步")
	return true
func load_state() -> Variant:
	io_mutex.lock()
	var result=load_serial()
	io_mutex.unlock()
	return result
func load_serial() -> Variant:
	error="";var path=folder+"/save.json";var s=read_file(path)
	if s is Dictionary and s.get("profile") is Dictionary:
		if s.profile.has("economy") and not s.profile.has("economy_version"):
			blocked = true
			error = "存档缺少经济版本信息，已保留原文件，未改动余额。"
			return null
		if number(s.profile.get("economy_version"), Wallet.Rules.VERSION + 1, 1e12, true):
			blocked=true;error="这是更新版本的经济存档，已保留原文件。";return null
		var cosmetics = s.profile.get("cosmetics",{})
		if cosmetics is Dictionary and typeof(cosmetics.get("version",1)) in [TYPE_INT,TYPE_FLOAT] and cosmetics.get("version",1)>1:
			blocked=true;error="这是更新版本的外观存档，已保留原文件。";return null
	if s is Dictionary and number(s.get("schema_version"),6,1e12,true):blocked=true;error="这是更新版本的存档，已保留原文件。";return null
	if valid(s):
		error=""
		var migrated := migrate_economy(s)
		return migrated if not migrated.is_empty() else null

	var backup=read_file(folder+"/save.bak.json")
	if valid(backup):
		var recovered: Dictionary = migrate_economy(backup)
		if not recovered.is_empty():error="主存档已损坏，已恢复上一份备份。"
		return recovered if not recovered.is_empty() else null
	if FileAccess.file_exists(path) or FileAccess.file_exists(folder+"/save.bak.json"):blocked=true;error="存档和备份均无法读取，已保留原文件。"
	else:error=""
	return null
func persist_migration(state: Dictionary) -> bool:
	var notice: String = error
	var disk: Variant = read_file(folder+"/save.json")
	if disk is Dictionary and valid(disk) and disk.profile.has("economy_version") and disk.profile.has("campaign_recruits") \
			and disk.profile.has("guardian_gate_carry_v1"):
		error = notice
		return true
	if not save(state):
		return false
	error = notice
	return true

func migrate_economy(old: Dictionary) -> Dictionary:
	var migrated: Dictionary = Model5.new().migrate(old)
	if migrated.is_empty():
		blocked = true
		error = "旧档余额超过安全换算范围，原文件已保留。"
	# The boundary is optional. Validate a decoded battle with the same
	# gameplay checks as a live save, only on load (not on every autosave).
	# A stale/damaged boundary must not reject a healthy wallet or fall back
	# to an older profile. Its absence simply leaves whole-level restart.
	if not migrated.is_empty() and migrated.battle.has("wave_checkpoint"):
		var notice: String = error
		var candidate := migrated.duplicate()
		candidate.battle = Model5.WaveCheckpoint.decode(validation_model, migrated.battle)
		if candidate.battle.is_empty() or not valid_serial(candidate):
			migrated.battle.erase("wave_checkpoint")
		error = notice
	return migrated

func save(s: Dictionary) -> bool:
	io_mutex.lock()
	var result=save_serial(s)
	io_mutex.unlock()
	return result
func save_serial(s: Dictionary) -> bool:
	if blocked or not valid(s):return false
	if DirAccess.make_dir_recursive_absolute(folder)!=OK:return reject("无法创建存档目录")
	var dest=folder+"/save.json";var old=read_file(dest)
	var original_valid := old is Dictionary and valid(old)
	if original_valid and int(old.save_sequence) > int(s.save_sequence):
		return reject("当前存档状态已过期，已保留更新的存档。")
	if s.profile.has("economy_version"):
		var original: String = folder+"/save.economy-original.json"
		if not FileAccess.file_exists(original):
			var candidate_path: String = dest if original_valid else folder+"/save.bak.json"
			var candidate: Variant = old if original_valid else read_file(candidate_path)
			if (original_valid or valid(candidate)) and not candidate.profile.has("economy_version"):
				if DirAccess.copy_absolute(candidate_path, original) != OK:
					return reject("保留经济迁移原档失败")
	if original_valid and s.profile.has("campaign_recruits") and not old.profile.has("campaign_recruits"):
		var backup: String = folder + "/save.campaign-original.json"
		if not FileAccess.file_exists(backup) and DirAccess.copy_absolute(dest, backup) != OK:
			return reject("主线进度迁移备份失败，原档保留")
	if original_valid and number(old.get("schema_version"),1,4,true):
		for stage in [3,4]:
			var backup=folder+"/save.s%d-original.json" % stage
			if old.schema_version<=stage and not FileAccess.file_exists(backup):
				if DirAccess.copy_absolute(dest,backup)!=OK:return reject("原阶段存档备份失败")
	return super.save(s)
