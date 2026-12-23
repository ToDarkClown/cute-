extends RefCounted
## Discovery and display metadata. Wallet transactions stay with the game handlers.
const Arcade = preload("res://scripts/garden_guard/s5_arcade.gd")
const SkyProgress = preload("res://scripts/garden_guard/sky_progress.gd")
const Packs = preload("res://scripts/garden_guard/s5_card_collection.gd")
const SlotView = preload("res://scripts/garden_guard/s5_slot_view.gd")
const SkyArt = preload("res://scripts/garden_guard/sky_art.gd")

const CABINET := "机台娱乐"
const CHALLENGE := "分数挑战"
const ACTIVITY_CANVAS := Vector2i(480, 400)
const LEGACY_CANVAS := Vector2i(320, 240)
const GAMES := {
	Arcade.Slots.REELS: {"title": Arcade.Slots.NAMES[Arcade.Slots.REELS], "description": "投入金币拉动摇杆，按中奖连线数派彩。",
		"category": CABINET, "order": 10, "cover": ["arcade", ""], "economy": "coin_wager", "window": SlotView.CANVAS,
		"start_label": "进入机台", "resume": "saved_round", "stats": []},
	Arcade.Slots.FRUIT: {"title": Arcade.Slots.NAMES[Arcade.Slots.FRUIT], "description": "选好角色投入金币，跑灯停格后按对应倍率派彩。",
		"category": CABINET, "order": 20, "cover": ["arcade", ""], "economy": "coin_wager", "window": SlotView.FRUIT_CANVAS,
		"start_label": "进入机台", "resume": "saved_round", "stats": []},
	"play_pack": {"title": Packs.NAME, "description": "每包五张闪卡，每张卡按星级折算金币。",
		"category": CABINET, "order": 30, "cover": ["arcade", ""], "economy": "purchase",
		"handler": "open_card_cabinet", "window": Vector2i(1280, 720), "resume": "pending_purchase",
		"start_label": "进入撕卡包", "stats": []},
	"play_pea": {"title": Arcade.NAMES.play_pea, "description": "120 秒内移动竹篮接住同色种子，左键切换颜色；金色种子和连击都能多拿分（提前退出不结算奖励）。",
		"category": CHALLENGE, "order": 40, "cover": ["arcade", ""], "stats": ["score"]},
	"play_bubble": {"title": Arcade.NAMES.play_bubble, "description": "匹配三颗同色泡泡，利用悬空掉落消除更多泡泡。空格发射，X 换色，P 暂停。",
		"category": CHALLENGE, "order": 50, "cover": ["arcade", ""], "levels": true,
		"resume": "checkpoint", "stats": ["bubble_score", "bubble_stage"]},
	"play_marble": {"title": Arcade.NAMES.play_marble, "description": "瞄准珠链发射，同色三连即消。清空本关全部波次，别让珠链进树洞。",
		"category": CHALLENGE, "order": 60, "cover": ["arcade", ""], "levels": true, "stats": ["score", "marble_level"]},
	"play_ball": {"title": Arcade.NAMES.play_ball, "description": "操控挡板反弹破砖。前 5 关为特色砖阵，通关后继续挑战随机关卡。",
		"category": CHALLENGE, "order": 70, "cover": ["arcade", ""], "levels": true,
		"resume": "checkpoint", "stats": ["score", "breakout_stage"]},
	"play_pinball": {"title": Arcade.NAMES.play_pinball, "description": "Enter 发球，A / D 或长按左右半场控制挡板。完成田园任务可加分并提升倍率（最高 ×5）。",
		"category": CHALLENGE, "order": 80, "cover": ["arcade", ""], "stats": ["score"]},
	SkyProgress.KIND: {"title": SkyProgress.TITLE, "description": "驾驶萝卜战机强化火力，迎战航线首领（前 5 关为特色航线）。",
		"category": CHALLENGE, "order": 90, "cover": ["arcade", ""], "levels": true, "resume": "saved_route",
		"window": SkyProgress.CANVAS, "start_label": "选择航线", "resume_label": "继续航线", "stats": ["sky_score", "sky_cleared"]},
}

static func game(id: String) -> Dictionary:
	if not GAMES.has(id):
		return {}
	var entry := {"id": id, "handler": "launch_arcade_activity", "window": ACTIVITY_CANVAS, "levels": false,
		"resume": "saved_round", "entry_fee": false, "economy": "score_reward",
		"unlock_after": "", "available": true}
	entry.merge(GAMES[id], true)
	entry["high_score"] = entry.stats.any(func(stat): return stat in ["score", "bubble_score", "sky_score"])
	return entry

static func entries(category: String = "") -> Array[Dictionary]:
	var ordered: Array[Dictionary] = []
	for id in GAMES:
		var entry := game(id)
		if category.is_empty() or entry.category == category:
			ordered.append(entry)
	ordered.sort_custom(func(a, b): return a.order < b.order or (a.order == b.order and a.id < b.id))
	return ordered

static func categories() -> Array[String]:
	var result: Array[String] = []
	for entry in entries():
		if not entry.category in result:
			result.append(entry.category)
	return result

static func enabled(entry: Dictionary, model: Object) -> bool:
	var level: String = entry.unlock_after
	return entry.available and (level.is_empty() or level in model.state.profile.cleared)

static func session_kind(camp: Dictionary) -> String:
	return camp.activity.get("kind", camp.get("activity_result", {}).get("kind", ""))

static func action_label(entry: Dictionary, model: Object, resuming: bool) -> String:
	if entry.resume == "pending_purchase" and not model.state.profile.get("card_pack_pending", {}).is_empty():
		return TranslationServer.translate("继续开包")
	if resuming:
		return TranslationServer.translate(entry.get("resume_label", "继续本局"))
	return TranslationServer.translate(entry.get("start_label", "开始"))

static func cover(entry: Dictionary, art: Object) -> Texture2D:
	match entry.cover[0]:
		"arcade": return art.texture("s5_arcade_cover_" + entry.id)
		"portrait": return art.portrait(entry.cover[1])
		"sky": return SkyArt.texture(entry.cover[1])
	return art.texture(entry.cover[1])

static func canvas_for(activity: Dictionary, result: Dictionary) -> Vector2i:
	var entry := game(activity.get("kind", result.get("kind", "")))
	if not entry.is_empty() and (Arcade.is_modern(activity) or not result.is_empty() or entry.window != ACTIVITY_CANVAS):
		return entry.window
	return LEGACY_CANVAS

static func statistics(entry: Dictionary, model: Object) -> String:
	var camp: Dictionary = model.state.camp
	var fields := PackedStringArray()
	for stat in entry.stats:
		match stat:
			"score":
				var best: int = camp.get("arcade_best", {}).get(entry.id, 0)
				fields.append("最高 %d 分" % best if best > 0 else "暂无分数纪录")
			"bubble_score":
				var best: int = camp.get("bubble_best", 0)
				fields.append("最高 %d 分" % best if best > 0 else "暂无分数纪录")
			"bubble_stage":
				var record: Dictionary = model.camp_goals.bubble_stage_record()
				if record.reached > 0:
					fields.append("到达第 %d 关 · 通关 %d" % [record.reached, record.cleared])
			"marble_level":
				var record: Dictionary = model.camp_goals.Levels.progress(camp, entry.id)
				fields.append("当前第 %d 关" % int(record.get("level", 1)))
			"breakout_stage":
				var stage: int = model.camp_goals.breakout_best().stage
				if stage > 0:
					fields.append("最高第 %d 关" % stage)
			"sky_score":
				fields.append("最高 %d 分" % int(SkyProgress.record(camp).best_score))
			"sky_cleared":
				fields.append("通关 %d" % int(SkyProgress.record(camp).cleared))
	return " · ".join(fields)
