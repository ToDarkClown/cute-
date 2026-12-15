extends RefCounted
## 只读取当前正式章节的波表、规则和已登记风景。预览不构造对局，也不消费随机数。
const Mechanics = preload("res://scripts/garden_guard/s7_2_mechanics.gd")
const SceneTheme = preload("res://scripts/garden_guard/s5_scene_theme.gd")
const BossArt = preload("res://scripts/garden_guard/s7_5b_regional_boss.gd")
const FrostRam = preload("res://scripts/garden_guard/s7_5a_frost_ram.gd")
const Palette = {
	"s74_spring_region": "育苗棚旁，梨花开到了田埂边。",
	"s74_summer_region": "溪水绕过柳树，蓝顶小屋就在岸边。",
	"s74_autumn_region": "麦田连着集市，树上的苹果也熟了。",
	"s74_forest_region": "叶瓦小屋藏在幽林深处，林间亮起点点萤火。",
	"s74_snow_region": "雪落在莓树上，山谷里的木屋透着暖意。",
	"s74_ancient_region": "盘根攀上旧石阶，林深处藏着玉色遗迹。",
}

static func public_note(note: String) -> String:
	for marker in ["样板", "评审", "规划", "S7", "G", "调试", "测试"]:
		if marker in note:
			return ""
	return Mechanics.player_briefing(note)

static func quote(model: Object, gate: String) -> Dictionary:
	if gate not in model.campaign.positions or gate in model.campaign.sample_entries:
		return {}
	var level: Dictionary = model.campaign.level(gate)
	if level.is_empty():
		return {}
	var first: Dictionary = model.Economy.battle_quote(gate, true, level.get("economy", {}))
	var repeat: Dictionary = model.Economy.battle_quote(gate, false, level.get("economy", {}))
	return {"base": int(first.base), "chapter": int(first.chapter), "total": int(first.base) + int(first.chapter),
		"replay": int(repeat.replay), "cleared": gate in model.state.profile.cleared}

## 波表里的实际定点生成才可作预告；可选、概率、随机或援军不作保证。
## 这里采用白名单，未来添加分支结构时没有核实的配置宁可不展示。
static func _fixed(spawn: Dictionary) -> bool:
	if not spawn.has("at_tick") or not spawn.has("lane") or not spawn.get("enemy") is String:
		return false
	for field in spawn:
		if field not in ["at_tick", "lane", "enemy", "boss", "throw_damage", "cart_hunter", "ambush_progress"]:
			return false
	return true

static func visitor(model: Object, level: Dictionary) -> Dictionary:
	if not level.get("id", "") in model.campaign.positions:
		return {}
	if level.id in model.campaign.sample_entries or level.id in model.campaign.overrides:
		return {}
	var boss: Dictionary = level.get("mechanics", {}).get("boss", {})
	var found := {}
	for batch in level.get("waves", []):
		if not batch.has("wave") or batch.has("variants") or batch.has("chance") or batch.has("random"):
			continue
		for spawn in batch.get("spawns", []):
			if not spawn is Dictionary or not _fixed(spawn):
				continue
			var actor := str(spawn.enemy)
			if spawn.get("boss", false):
				if boss.get("id", "") not in Mechanics.BOSSES:
					continue
				var spec := Mechanics.boss_spec(boss)
				return {"id": level.id, "wave": batch.wave, "actor": boss.id, "boss": true,
					"title": spec.name, "effect": spec.description}
			if actor in model.Balance.SUPPORT_ENEMIES:
				var skill: Dictionary = model.Balance.support().enemies.get(actor, {})
				if not skill.is_empty():
					found = {"id": level.id, "wave": batch.wave, "actor": actor, "boss": false,
						"title": skill.name, "effect": skill.skill, "support": true}
					if boss.is_empty():
						return found
			elif found.is_empty() and actor in ["armadillo", "slime", "herb_snail", "sprout_slime", "burrow_mole"]:
				var info: Dictionary = model.lookup(model.Balance.config().enemies, actor)
				if not info.is_empty():
					found = {"id": level.id, "wave": batch.wave, "actor": actor, "boss": false,
						"title": info.name, "effect": str(info.role) + "。" + str(info.get("counter", ""))}
	return found

static func chapter_visitor(model: Object, entries: Array) -> Dictionary:
	var chosen := {}
	for entry in entries:
		var row := visitor(model, model.campaign.level(entry.id))
		if row.is_empty():
			continue
		if row.boss:
			return row
		if chosen.is_empty() or row.get("support", false) and not chosen.get("support", false):
			chosen = row
	return chosen

static func portrait(frame: TextureRect, art: RefCounted, row: Dictionary) -> void:
	if not row.boss:
		frame.texture = art.card_portrait(row.actor)
	elif row.id in BossArt.ART and BossArt.PROFILES[row.id][0] == row.actor:
		frame.texture = load(BossArt.ART[row.id].idle)
	elif row.actor == "frost_ram":
		# 这一只由战斗脚本画矢量，不存在 PNG；冻结姿态，不 sample 战斗。
		var still := FrostRam.new()
		still.sprite = AnimatedSprite2D.new()
		still.add_child(still.sprite)
		still.reduced_motion = true
		still.show_bar = false
		still.scale = Vector2(.62, .62)
		still.position = Vector2(frame.custom_minimum_size.x * .5, 68)
		still.process_mode = Node.PROCESS_MODE_DISABLED
		frame.add_child(still)
	else:
		frame.hide()

## 一次只装一幅局部风景，组合该区地面、地貌与现有独立地标，不加载战斗或其他区域。
class Vista extends Control:
	var art: RefCounted
	var style: Dictionary
	var far: bool
	var images := {}
	func setup(library: RefCounted, region: String, distant: bool) -> void:
		name = "CampaignVista"
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(420, 231)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		clip_contents = true
		art = library
		far = distant
		style = SceneTheme.visual_spec_for_region(region)
		if style.is_empty():
			hide()
			return
		var base := str(style.ground.base)
		images.ground = art.texture(base)
		var props: Dictionary = style.get("region_props", {})
		for key in ["trees", "landmarks"]:
			var list: Array = props.get(key, [])
			if not list.is_empty():
				images[key] = art.texture(list[0].alias)
		var stem := base.trim_suffix("_ground")
		images.land = art.texture(stem + "_vista_landform")
		if style.id == "s74_summer_region":
			images.stream = art.texture(stem + "_terrain")
		if not far:
			images.home = art.texture(style.granary)
		queue_redraw()

	func _stamp(key: String, x: float, bottom: float, w: float, h: float, flip := false) -> void:
		var tex: Texture2D = images.get(key)
		if tex == null:
			return
		var extent := tex.get_size() * minf(w / tex.get_width(), h / tex.get_height())
		var pos := Vector2(x - extent.x * .5, bottom - extent.y)
		draw_texture_rect(tex, Rect2(pos, Vector2(-extent.x if flip else extent.x, extent.y)), false)

	func _draw() -> void:
		if not visible or style.is_empty():
			return
		var zoom := 1.55 if far else 1.0
		draw_set_transform(Vector2(-size.x * .15, -size.y * .23) if far else Vector2.ZERO, 0, size / Vector2(960, 400) * zoom)
		for key in ["ground", "stream"]:
			if images.get(key) != null:
				draw_texture_rect(images[key], Rect2(0, -60, 960, 540), false)
		_stamp("trees", 895, 180, 238, 255, true)
		_stamp("trees", 365, 210, 202, 244)
		_stamp("landmarks", 586, 252, 294, 238)
		_stamp("home", 796, 347, 217, 215)
		_stamp("land", 402, 401, 468, 200)
		_stamp("trees", 40, 388, 260, 275, true)
		draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
