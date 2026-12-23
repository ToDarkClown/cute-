extends Control
## 游乐园「挑战与收藏」面板：展示 9 款小游戏的三档挑战星级、专属藏品徽章与 9 项游乐园成就。

signal close_requested
signal play_requested(id: String, stage: int)

const Kit = preload("res://scripts/garden_guard/s5_ui_kit.gd")
const Journal = preload("res://scripts/garden_guard/s8_journal_ui.gd")
const Milestones = preload("res://scripts/garden_guard/s5_arcade_milestones.gd")
const Registry = preload("res://scripts/garden_guard/s5_arcade_registry.gd")

const MODAL_RECT := Rect2(96, 32, 1088, 656)

var backdrop: ColorRect
var card: Panel
var summary_label: Label
var close_button: Button
var grid: GridContainer
var ach_grid: GridContainer
var large_text := false
var model: Object

func _ready() -> void:
	name = "ArcadeCollectionModal"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	z_index = 220
	mouse_filter = Control.MOUSE_FILTER_STOP
	hide()
	_build_shell()

func _build_shell() -> void:
	backdrop = ColorRect.new()
	backdrop.color = Color(0.16, 0.12, 0.09, 0.56)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	backdrop.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			close_requested.emit())
	add_child(backdrop)

	card = Panel.new()
	card.name = "CollectionPaper"
	card.position = MODAL_RECT.position
	card.size = MODAL_RECT.size
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	card.add_theme_stylebox_override("panel", Kit.paper(Color("fbf4e3"), Color("c4a073"), 16, 2, 8))
	add_child(card)

	var header := Panel.new()
	header.position = Vector2(18, 14)
	header.size = Vector2(MODAL_RECT.size.x - 36, 54)
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header.add_theme_stylebox_override("panel", Kit.paper(Color("f3e5c7"), Color("d3b488"), 12, 1))
	card.add_child(header)

	var title := Label.new()
	title.name = "CollectionTitle"
	title.text = "游乐园挑战与专属收藏"
	title.position = Vector2(18, 10)
	title.size = Vector2(280, 34)
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.theme_type_variation = "HeroTitle"
	title.add_theme_font_size_override("font_size", 21)
	title.add_theme_color_override("font_color", Journal.INK)
	header.add_child(title)

	summary_label = Label.new()
	summary_label.name = "CollectionSummary"
	summary_label.text = ""
	summary_label.position = Vector2(304, 12)
	summary_label.size = Vector2(620, 30)
	summary_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	summary_label.add_theme_font_size_override("font_size", 13)
	summary_label.add_theme_color_override("font_color", Color("6f5236"))
	header.add_child(summary_label)

	close_button = Button.new()
	close_button.name = "ArcadeCollectionClose"
	close_button.text = "关闭"
	close_button.position = Vector2(header.size.x - 94, 10)
	close_button.size = Vector2(80, 34)
	close_button.focus_mode = Control.FOCUS_ALL
	close_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	close_button.add_theme_stylebox_override("normal", Kit.paper(Color("eed8b2"), Color("b79161"), 9, 1))
	close_button.add_theme_stylebox_override("hover", Kit.paper(Color("f6e4c4"), Color("c89d65"), 9, 1))
	close_button.add_theme_stylebox_override("pressed", Kit.paper(Color("dfc498"), Color("a47c4b"), 9, 1))
	close_button.add_theme_stylebox_override("focus", Journal.focus_ring(9))
	for slot in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		close_button.add_theme_color_override(slot, Journal.INK)
	close_button.add_theme_font_size_override("font_size", 13)
	close_button.pressed.connect(func(): close_requested.emit())
	header.add_child(close_button)

	var sec_a := Label.new()
	sec_a.text = "九款项目 · 三档挑战与专属藏品"
	sec_a.position = Vector2(22, 76)
	sec_a.size = Vector2(400, 22)
	sec_a.add_theme_font_size_override("font_size", 13)
	sec_a.add_theme_color_override("font_color", Color("6d5239"))
	card.add_child(sec_a)

	grid = GridContainer.new()
	grid.name = "MilestoneGrid"
	grid.columns = 3
	grid.position = Vector2(18, 102)
	grid.size = Vector2(1052, 412)
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 12)
	card.add_child(grid)

	var sec_b := Label.new()
	sec_b.text = "游乐园专属成就徽章"
	sec_b.position = Vector2(22, 520)
	sec_b.size = Vector2(360, 22)
	sec_b.add_theme_font_size_override("font_size", 13)
	sec_b.add_theme_color_override("font_color", Color("6d5239"))
	card.add_child(sec_b)

	ach_grid = GridContainer.new()
	ach_grid.name = "ArcadeAchievementsGrid"
	ach_grid.columns = 3
	ach_grid.position = Vector2(18, 546)
	ach_grid.size = Vector2(1052, 98)
	ach_grid.add_theme_constant_override("h_separation", 12)
	ach_grid.add_theme_constant_override("v_separation", 8)
	card.add_child(ach_grid)

func open_for(source: Object, use_large: bool) -> void:
	model = source
	large_text = use_large
	refresh()
	show()
	close_button.grab_focus()

func refresh() -> void:
	if model == null:
		return
	for child in grid.get_children():
		child.queue_free()
	for child in ach_grid.get_children():
		child.queue_free()
	var data := Milestones.summary(model.state)
	var earned_ach := _count_arcade_achievements()
	summary_label.text = "挑战星级 %d / %d   ·   黄金藏品 %d / %d   ·   游乐园成就 %d / %d" % [
		int(data.earned), int(data.total), int(data.crests), int(data.games),
		earned_ach, Milestones.ARCADE_ACHIEVEMENT_IDS.size()]
	var active := Registry.session_kind(model.state.camp)
	for row in data.rows:
		grid.add_child(_make_milestone_card(row, active))
	var unlocked_list: Array = model.state.profile.get("achievements", [])
	var progress: Dictionary = model.achievement_progress()
	for entry in model.Progress.ACHIEVEMENTS:
		if str(entry[0]) in Milestones.ARCADE_ACHIEVEMENT_IDS:
			ach_grid.add_child(_make_achievement_pill(entry, entry[0] in unlocked_list, progress))

func _count_arcade_achievements() -> int:
	var unlocked: Array = model.state.profile.get("achievements", [])
	var count := 0
	for id in Milestones.ARCADE_ACHIEVEMENT_IDS:
		if id in unlocked:
			count += 1
	return count

func _make_milestone_card(row: Dictionary, active_kind: String) -> Control:
	var id := str(row.id)
	var stars := int(row.stars)
	var max_stars := int(row.max_stars)
	var gold := stars >= max_stars
	var accent: Color = row.accent
	var tile := Panel.new()
	tile.name = "Milestone_" + id
	tile.custom_minimum_size = Vector2(340, 128)
	tile.size = Vector2(340, 128)
	var bg := Color("fff8e2") if gold else Color("fdf8eb")
	var border := Color("cf9b3a") if gold else Color("d8c19e")
	tile.add_theme_stylebox_override("panel", Kit.paper(bg, border, 11, 2 if gold else 1, 2))

	var bar := Panel.new()
	bar.position = Vector2(10, 14)
	bar.size = Vector2(4, 100)
	bar.add_theme_stylebox_override("panel", Kit.borderless(accent, 2))
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tile.add_child(bar)

	var name_lbl := Label.new()
	name_lbl.text = str(row.title)
	name_lbl.position = Vector2(22, 10)
	name_lbl.size = Vector2(128, 24)
	name_lbl.add_theme_font_size_override("font_size", 16 if large_text else 15)
	name_lbl.add_theme_color_override("font_color", Journal.INK)
	tile.add_child(name_lbl)

	var crest := Panel.new()
	crest.position = Vector2(148, 12)
	crest.size = Vector2(88, 21)
	crest.add_theme_stylebox_override("panel", Kit.paper(
		Color("f8dfa0") if gold else (Color("ede2cc") if stars > 0 else Color("ece6d8")),
		Color("c69236") if gold else Color("cbb797"), 8, 1))
	crest.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tile.add_child(crest)
	var crest_lbl := Label.new()
	crest_lbl.text = str(row.crest)
	crest_lbl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	crest_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	crest_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	crest_lbl.add_theme_font_size_override("font_size", 10)
	crest_lbl.add_theme_color_override("font_color", Color("6f480e") if gold else Color("6c5844"))
	crest.add_child(crest_lbl)

	var star_lbl := Label.new()
	star_lbl.text = "★".repeat(stars) + "☆".repeat(max_stars - stars)
	star_lbl.position = Vector2(244, 10)
	star_lbl.size = Vector2(84, 24)
	star_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	star_lbl.add_theme_font_size_override("font_size", 15)
	star_lbl.add_theme_color_override("font_color", Color("cf8a18") if stars > 0 else Color("bfb19a"))
	tile.add_child(star_lbl)

	var track := Panel.new()
	track.position = Vector2(22, 46)
	track.size = Vector2(198, 10)
	track.add_theme_stylebox_override("panel", Kit.borderless(Color("e6dac2"), 5))
	tile.add_child(track)
	var fill_w := int(round(198.0 * float(row.ratio)))
	if fill_w > 0:
		var fill := Panel.new()
		fill.position = Vector2.ZERO
		fill.size = Vector2(maxi(8, fill_w), 10)
		fill.add_theme_stylebox_override("panel", Kit.borderless(Color("d99a2e") if gold else accent, 5))
		track.add_child(fill)

	var num_lbl := Label.new()
	num_lbl.text = "%d / %d %s" % [int(row.current), int(row.next_target), str(row.unit)]
	num_lbl.position = Vector2(224, 40)
	num_lbl.size = Vector2(104, 20)
	num_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	num_lbl.clip_text = true
	num_lbl.add_theme_font_size_override("font_size", 11)
	num_lbl.add_theme_color_override("font_color", Color("5f4a36"))
	tile.add_child(num_lbl)

	var tier_lbl := Label.new()
	tier_lbl.text = "%s · %s" % [str(row.tier_name), str(row.next_label)]
	tier_lbl.position = Vector2(22, 64)
	tier_lbl.size = Vector2(306, 20)
	tier_lbl.clip_text = true
	tier_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	tier_lbl.add_theme_font_size_override("font_size", 12 if large_text else 11)
	tier_lbl.add_theme_color_override("font_color", Color("7a5315") if gold else Color("6c5743"))
	tile.add_child(tier_lbl)

	var tiers: Array = row.tiers
	var tier_hint := Label.new()
	tier_hint.text = "铜 %d · 银 %d · 金 %d %s" % [int(tiers[0]), int(tiers[1]), int(tiers[2]), str(row.unit)]
	tier_hint.position = Vector2(22, 92)
	tier_hint.size = Vector2(204, 20)
	tier_hint.add_theme_font_size_override("font_size", 10)
	tier_hint.add_theme_color_override("font_color", Color("8a7660"))
	tile.add_child(tier_hint)

	var entry := Registry.game(id)
	var locked := entry.is_empty() or not Registry.enabled(entry, model)
	var resuming: bool = active_kind == id and not str(entry.get("resume", "")).is_empty()
	var busy := not active_kind.is_empty() and not resuming
	var go := Button.new()
	go.name = "MilestoneGo_" + id
	go.text = "继续 ›" if resuming else ("未解锁" if locked else ("进行中" if busy else "去挑战 ›"))
	go.position = Vector2(236, 88)
	go.size = Vector2(92, 28)
	go.disabled = locked or busy
	go.focus_mode = Control.FOCUS_ALL if not go.disabled else Control.FOCUS_NONE
	go.mouse_default_cursor_shape = Control.CURSOR_ARROW if go.disabled else Control.CURSOR_POINTING_HAND
	go.add_theme_stylebox_override("normal", Kit.paper(Color("f3dfb7"), Color("bf9660"), 8, 1))
	go.add_theme_stylebox_override("hover", Kit.paper(Color("f8e8c8"), Color("d2a467"), 8, 1))
	go.add_theme_stylebox_override("pressed", Kit.paper(Color("e4c794"), Color("ab824e"), 8, 1))
	go.add_theme_stylebox_override("disabled", Kit.paper(Color("ece5d7"), Color("cfc4b2"), 8, 1))
	go.add_theme_stylebox_override("focus", Journal.focus_ring(8))
	for slot in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		go.add_theme_color_override(slot, Journal.INK)
	go.add_theme_color_override("font_disabled_color", Color("958775"))
	go.add_theme_font_size_override("font_size", 11)
	var stage := 1
	if entry.get("resume", "") == "checkpoint" and active_kind.is_empty():
		stage = maxi(1, int(model.camp_goals.checkpoint_for(id)))
	go.pressed.connect(func():
		close_requested.emit()
		play_requested.emit(id, stage))
	tile.add_child(go)
	return tile

func _make_achievement_pill(entry: Array, done: bool, progress: Dictionary) -> Control:
	var pill := Panel.new()
	pill.name = "ArcadeAch_" + str(entry[0])
	pill.custom_minimum_size = Vector2(342, 26)
	pill.size = Vector2(342, 26)
	var bg := Color("f7e4b6") if done else Color("f3ecdc")
	var border := Color("c99238") if done else Color("d8cab2")
	pill.add_theme_stylebox_override("panel", Kit.paper(bg, border, 7, 1))
	var current := int(progress.get(entry[3], 0))
	var target := int(entry[4])
	pill.tooltip_text = "%s：%s（%d/%d）" % [str(entry[1]), str(entry[2]), mini(current, target), target]

	var text := Label.new()
	text.text = "%s %s · %s" % ["★" if done else "☆", str(entry[1]), str(entry[2])]
	text.position = Vector2(9, 2)
	text.size = Vector2(276, 22)
	text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	text.clip_text = true
	text.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	text.add_theme_font_size_override("font_size", 11)
	text.add_theme_color_override("font_color", Color("5f3e12") if done else Color("6f5d49"))
	pill.add_child(text)

	var stat := Label.new()
	stat.text = "已达成" if done else "%d/%d" % [mini(current, target), target]
	stat.position = Vector2(286, 2)
	stat.size = Vector2(48, 22)
	stat.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	stat.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	stat.add_theme_font_size_override("font_size", 10)
	stat.add_theme_color_override("font_color", Color("9a6510") if done else Color("8b7a64"))
	pill.add_child(stat)
	return pill
