extends RefCounted
const Journey := preload("res://scripts/garden_guard/s7_region_journey.gd")
const Kit = preload("res://scripts/garden_guard/s5_ui_kit.gd")
const Journal = Kit.Journal
const MechanismUI = preload("res://scripts/garden_guard/s7_2_battle_ui.gd")

const Expectations = preload("res://scripts/garden_guard/s7_campaign_expectations.gd")
const Discovery = preload("res://scripts/garden_guard/s7_campaign_discovery.gd")

class Thumbnail extends Control:
	# 小小的田园地图：道路、入口、终点与草垫都按本关实际格子绘制。
	const THEMES := {
		"region-01": ["dceac1", "tree_round", "bush_flower"],
		"region-02": ["c8e6d7", "tree_tall", "fern"],
		"region-03": ["f3dfae", "tree_fruit", "prop_haystack"],
		"region-04": ["bbd7c7", "tree_old", "bush_round"],
		"region-05": ["d9e9ee", "tree_tall", "prop_stones"],
		"region-06": ["d5dfc1", "tree_old", "prop_boulder"],
	}
	const INSET := Vector2(11, 10)
	var level: Dictionary

	func _point(cell: Vector2) -> Vector2:
		return INSET + cell * (size - 2.0 * INSET) / Vector2(14, 7)

	func _road(path: Array, occupied: Dictionary) -> PackedVector2Array:
		var points := PackedVector2Array()
		for i in path.size():
			var p := Vector2(path[i][0], path[i][1])
			var at := _point(p)
			if i == 0:
				points.append(at)
				continue
			var previous := Vector2(path[i - 1][0], path[i - 1][1])
			var steps := maxi(1, ceili(p.distance_to(previous)))
			for step in steps + 1:
				occupied[Vector2i(previous.lerp(p, float(step) / steps).round())] = true
			if i == path.size() - 1:
				points.append(at)
				continue
			var after := _point(Vector2(path[i + 1][0], path[i + 1][1]))
			var start := at.move_toward(_point(previous), 4.5)
			var finish := at.move_toward(after, 4.5)
			points.append(start)
			for t in [.25, .5, .75]:
				points.append(start.lerp(at, t).lerp(at.lerp(finish, t), t))
			points.append(finish)
		return points

	func _stamp(id: String, center: Vector2, extent: Vector2) -> void:
		var icon := Journal.texture(id)
		if icon != null:
			draw_texture_rect(icon, Rect2(center - extent * .5, extent), false)

	func _landmarks(occupied: Dictionary, palette: Array) -> void:
		# 在不含路线和草垫的 2×2 小块内点景。遍历顺序由关卡确定，不占用战斗随机数。
		var spots: Array[Vector2i] = []
		var seed_index := str(level.id).to_int() * 17
		for i in 84:
			var index := (seed_index + 37 * i) % 84
			var cell := Vector2i(1 + index % 12, floori(index / 12.0))
			if cell in occupied or cell + Vector2i.RIGHT in occupied or cell + Vector2i.DOWN in occupied or cell + Vector2i.ONE in occupied:
				continue
			if spots.any(func(other: Vector2i): return other.distance_squared_to(cell) < 16):
				continue
			var at := _point(Vector2(cell) + Vector2(.5, .5))
			if spots.is_empty():
				_stamp("scene/garden/" + palette[1], at - Vector2(2, 1), Vector2(20, 20))
				_stamp("scene/garden/" + palette[2], at + Vector2(5, 5), Vector2(11, 9))
			elif spots.size() == 1:
				_stamp("scene/garden/" + palette[2], at, Vector2(16, 12))
			else:
				_stamp("scene/garden/flower_patch", at, Vector2(12, 8))
				break
			spots.append(cell)

	func _draw() -> void:
		var palette: Array = THEMES.get(level.get("region_id", ""), THEMES["region-01"])
		var ground := Color(palette[0])
		draw_style_box(Kit.paper(ground, ground.darkened(.15), 9, 1), Rect2(Vector2.ZERO, size))
		var occupied := {}
		var roads: Array[PackedVector2Array] = []
		var goals := {}
		for path in level.recipe.variants[0].paths:
			if path.size() >= 2:
				var line := _road(path, occupied)
				roads.append(line)
				goals[line[-1]] = true
		for p in level.recipe.pad_cells:
			occupied[Vector2i(p[0], p[1])] = true
		_landmarks(occupied, palette)
		# 先画全部路缘，再铺浅色土路；两路汇合时没有横挡的深色接缝。
		for road in roads:
			draw_polyline(road, Color("af825b"), 7.0, true)
		for road in roads:
			draw_polyline(road, Color("ffe5b2"), 4.8, true)
		for road in roads:
			draw_circle(road[0], 5.3, Color("fff5df"), true, -1.0, true)
			_stamp("color/paw", road[0], Vector2(12, 12))
		for p in level.recipe.pad_cells:
			var at := _point(Vector2(p[0], p[1]))
			draw_circle(at, 4.7, Color("fff9e5"), true, -1.0, true)
			_stamp("color/sprout", at, Vector2(11, 11))
		for at in goals:
			_stamp("color/house", at, Vector2(18, 18))

var app: Node
var chapter=0 # Canonical chapter for save/reward APIs.
# Selection is a five-level visit, while chapter is the enclosing ten-level sheet.
# Keep this purely in the open modal: browsing must never write player progress.
var page_index := 0
const REGION_MARKS := {
	"region-01":"scene/garden/bush_flower", "region-02":"scene/garden/fern",
	"region-03":"scene/garden/prop_haystack", "region-04":"color/moon",
	"region-05":"scene/garden/tree_tall", "region-06":"scene/garden/tree_old",
}

func _range_label(row: Dictionary) -> String:
	return "第 %d–%d 关" % [str(row.levels.front().id).substr(1).to_int(), str(row.levels.back().id).substr(1).to_int()]

func _picker(row: Container, key: String, width: int, tip: String) -> OptionButton:
	var box := OptionButton.new()
	box.name = key
	box.custom_minimum_size = Vector2(width, 39)
	box.fit_to_longest_item = false
	box.clip_text = true
	box.tooltip_text = tip
	box.accessibility_name = tip
	box.add_theme_font_size_override("font_size", 17 if app.model.state.settings.large_text else 15)
	box.get_popup().add_theme_font_size_override("font_size", 19 if app.model.state.settings.large_text else 17)
	row.add_child(box)
	return box

func _pickers(header: Container, visits: Array, section: Dictionary) -> void:
	# Group actual visits by id; never infer an unbroken range from min/max.
	var groups := {}
	for i in visits.size():
		var group_id: String = visits[i].region
		groups.get_or_add(group_id, []).append(i)
	var regions := _picker(header, "CampaignChapterSelector", 164, "选择区域")
	var ranges := _picker(header, "CampaignVisitSelector", 150, "选择该区域的关卡段")
	var current_group: Array = groups[section.region]
	var occurrence := current_group.find(page_index)
	var index := 0
	for region in groups:
		var first: Dictionary = visits[groups[region][0]]
		regions.add_item(first.region_name)
		regions.set_item_metadata(index, region)
		if region == section.region:
			regions.select(index)
		index += 1
	for visit in current_group:
		ranges.add_item(_range_label(visits[visit]), int(visit))
	ranges.select(occurrence)
	# Keep the equivalent tour when a player switches season late in the game.
	regions.item_selected.connect(func(n: int):
		var matches: Array = groups[regions.get_item_metadata(n)]
		_select_chapter(matches[clampi(occurrence, 0, matches.size()-1)]))
	ranges.item_selected.connect(func(n: int): _select_chapter(ranges.get_item_id(n)))

func _init(controller: Node) -> void:app=controller
func show_levels() -> void:
	_show_page(int(app.model.campaign.visit_index.get(app.model.state.battle.get("level", ""), 0)))

# Compatibility entry point for callers holding an original chapter index.
func show_chapter(index: int, focus_name: String = "") -> void:
	var rows: Array = app.model.campaign.chapter_rows
	if not rows.is_empty():
		var first: String = rows[clampi(index, 0, rows.size()-1)].levels.front().id
		_show_page(int(app.model.campaign.visit_index[first]), focus_name)

func _show_page(index: int, focus_name: String = "") -> void:
	var m = app.model
	var chapters: Array = m.campaign.journey_pages
	if chapters.is_empty():
		return
	page_index = clampi(index, 0, chapters.size() - 1)
	app.dismiss_resource_floats()
	var section: Dictionary = chapters[page_index]
	chapter = int(section.chapter_index)
	var sheet: Dictionary = m.campaign.chapter_rows[chapter]
	var levels: Array = sheet.levels
	var body: VBoxContainer = app.s4_menu.page("百夜守田 · %d关" % m.campaign.ordered_ids.size(), false, false, 1152, true)
	body.add_theme_constant_override("separation", 8)
	# 选章只切换这一页；期待始终以整个档案为准，不以当前战斗或浏览页推算。
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 9)
	body.add_child(header)
	_pickers(header, chapters, section)
	var cleared: Array = m.state.profile.cleared
	var complete := _cleared(levels)
	_caption(header, "%d / %d 已守" % [complete, levels.size()], 14, Kit.INK_SOFT)
	var region_back := _show_page.bind(page_index, "CampaignRegion")
	_small_action(header, "区域画册", _region.bind(section.region, region_back), "CampaignRegion", "map")
	if not levels.is_empty():
		var gate := str(levels.back().id)
		var preview := Discovery.quote(m, gate)
		var end_label := "第 %d 关奖励" % gate.substr(1).to_int()
		var title := end_label + (" · 已首通" if gate in cleared else " · 额外 %s" % m.Economy.format(preview.chapter) if preview.chapter > 0 else "挑战")
		var back := _show_page.bind(page_index, "CampaignChapterEnd")
		_small_action(header, title, _chapter_end.bind(chapter, back), "CampaignChapterEnd", "check" if gate in cleared else "flag")
	_small_action(header, "最近战报", _reports.bind(page_index), "CampaignRecentReports", "report")
	var nodes := Expectations.next_nodes(m, 3)
	_promises(body, nodes)
	var blocks := VBoxContainer.new()
	blocks.name = "CampaignGrid"
	blocks.add_theme_constant_override("separation", 6)
	body.add_child(blocks)
	var shown := {}
	for entry in levels:
		var visit: int = m.campaign.visit_index[entry.id]
		if visit not in shown:
			shown[visit] = true
			_block(blocks, chapters[visit], visit, str(levels.back().id))
	var actions: Container = app.modal_actions
	var prev: Button = app.s4_menu.menu_button(actions, "上一页", _flip.bind(-1))
	prev.name = "CampaignPrevious"
	prev.disabled = chapter == 0
	var next: Button = app.s4_menu.menu_button(actions, "下一页", _flip.bind(1))
	next.name = "CampaignNext"
	next.disabled = chapter == m.campaign.chapter_rows.size() - 1
	var replay: Button = app.s4_menu.menu_button(actions, "重玩本关",
		app.confirm_restart.bind(_show_page.bind(page_index, "CampaignRestart")))
	replay.name = "CampaignRestart"
	replay.tooltip_text = "重新开始当前守护的关卡，操作前会再次确认"
	var advanced: Button = app.s4_menu.menu_button(actions, "挑战重打", func(): app.s4_menu.mission(m.state.battle.level))
	advanced.name = "CampaignAdvanced"
	advanced.tooltip_text = "自选条件重打当前关。可带补给换护盾，通关后可选挑战词条。"
	app.s4_menu.menu_button(actions, "返回战场", app.close_modal)
	if not focus_name.is_empty():
		var fallback := "CampaignGoal_" + str(nodes[0].gate) if focus_name.begins_with("CampaignGoal_") and not nodes.is_empty() else "CampaignChapterSelector"
		_focus(focus_name, fallback)

func _block(host: VBoxContainer, group: Dictionary, visit: int, gate: String) -> void:
	var chosen := visit == page_index
	var column := VBoxContainer.new()
	column.name = "CampaignBlock_" + str(group.levels.front().id)
	column.set_meta("region", group.region)
	column.set_meta("selected", chosen)
	column.add_theme_constant_override("separation", 2)
	host.add_child(column)
	var band := HBoxContainer.new()
	band.add_theme_constant_override("separation", 8)
	column.add_child(band)
	var tab := Button.new()
	tab.name = "CampaignTab_" + str(group.levels.front().id)
	tab.text = "  %s   ·   %s  " % [group.region_name, _range_label(group)]
	tab.icon = Journal.texture(REGION_MARKS.get(group.region, "color/map"))
	tab.add_theme_constant_override("icon_max_width", 22)
	tab.add_theme_font_size_override("font_size", 16 if app.model.state.settings.large_text else 14)
	tab.add_theme_color_override("font_color", Color("395333") if chosen else Color("6a5640"))
	var tone := Color(Thumbnail.THEMES.get(group.region, Thumbnail.THEMES["region-01"])[0])
	for state in ["normal", "hover", "pressed"]:
		var skin := Kit.paper(tone if chosen else tone.lightened(.45), Color("728759") if chosen else tone.darkened(.2), 8, 2 if chosen else 1)
		for side in [SIDE_TOP, SIDE_BOTTOM]:
			skin.set_content_margin(side, 1)
		tab.add_theme_stylebox_override(state, skin)
	tab.add_theme_stylebox_override("focus", Journal.focus_ring(8))
	band.add_child(tab)
	tab.accessibility_name = tab.text + ("，当前浏览" if chosen else "，切换到这段")
	tab.pressed.connect(_select_chapter.bind(visit))
	var rule := HSeparator.new()
	rule.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	band.add_child(rule)
	_caption(band, "已守 %d / %d" % [_cleared(group.levels), group.levels.size()], 13, Kit.INK_SOFT)
	var grid: GridContainer = app.s4_menu.card_grid(column, 5)
	for entry in group.levels:
		_level_card(grid, entry.id, entry.id == gate)

func _select_chapter(index: int) -> void:
	var row: Dictionary = app.model.campaign.journey_pages[index]
	_show_page(index, "CampaignTab_" + str(row.levels.front().id))

func _flip(direction: int) -> void:
	show_chapter(chapter + direction, "CampaignPrevious" if direction < 0 else "CampaignNext")

func _reports(index: int) -> void:
	app.s4_menu.reports(_show_page.bind(index, "CampaignRecentReports"))

func _focus(key: String, fallback: String = "CampaignBack") -> void:
	var node := app.modal.find_child(key, true, false) as BaseButton
	if node == null or node.disabled:
		node = app.modal.find_child(fallback, true, false) as BaseButton
	if node != null and not node.disabled:
		_restore_focus.call_deferred(node)

func _restore_focus(node: BaseButton) -> void:
	if is_instance_valid(node) and node.is_inside_tree() and node.is_visible_in_tree() and not node.disabled:
		node.grab_focus()

func _cleared(levels: Array) -> int:
	var count := 0
	for entry in levels:
		if entry.id in app.model.state.profile.cleared:
			count += 1
	return count

func _caption(parent: Container, value: String, px: int, ink: Color, bold := false, wrap := false) -> Label:
	# 先设换行再入树。否则父 VBox 会按整串文字的自然宽度伸展，挤出底部操作区。
	var caption := Label.new()
	caption.text = value
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caption.add_theme_font_size_override("font_size", px + (2 if app.model.state.settings.large_text else 0))
	caption.add_theme_color_override("font_color", ink)
	caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if bold:
		caption.add_theme_font_override("font", Kit.font(app.ui_theme.default_font, .5))
	if wrap:
		caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(caption)
	return caption

func _small_action(parent: Container, label: String, callback: Callable, key: String, icon: String = "") -> Button:
	var btn: Button = app.s4_menu.menu_button(parent, label, callback)
	btn.name = key
	btn.size_flags_horizontal = Control.SIZE_SHRINK_END
	btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	btn.autowrap_mode = TextServer.AUTOWRAP_OFF
	btn.add_theme_font_size_override("font_size", 15 + (2 if app.model.state.settings.large_text else 0))
	btn.theme_type_variation = "JournalSecondary"
	if not icon.is_empty():
		btn.icon = Journal.texture("color/" + icon)
		btn.add_theme_constant_override("icon_max_width", 19)
	return btn

func _level_card(grid: GridContainer, id: String, terminal: bool) -> void:
	var m = app.model
	var level: Dictionary = m.campaign.level(id)
	var page: Dictionary = m.campaign.journey_pages[int(m.campaign.visit_index[id])]
	var available: bool = m.available_level(id)
	var won: bool = id in m.state.profile.cleared
	var card := Button.new()
	card.name = "CampaignLevel_" + id
	card.custom_minimum_size = Vector2(202, 154)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.disabled = not available
	for state in ["normal", "disabled"]:
		card.add_theme_stylebox_override(state, Journal.style("panel_card" if available else "panel_card_locked"))
	card.add_theme_stylebox_override("hover", Journal.style("panel_card_hover"))
	card.add_theme_stylebox_override("pressed", Journal.style("panel_card_selected"))
	card.add_theme_stylebox_override("focus", Journal.focus_ring(14))
	grid.add_child(card)
	var pre := str(level.get("unlock_after", ""))
	var gate := "先通关 " + Expectations.level_label(m, pre) if pre in m.campaign.positions else "尚未解锁"
	var lanes: int = level.recipe.variants[0].paths.size()
	var pending: bool = id == m.state.battle.get("level") and m.defeat_pending()
	var condition := "已通关，可重玩" if won else "点选进入布阵" if available else gate
	if pending:
		condition = "回到失败复盘，选择重打或结束本局"
	card.tooltip_text = "%s\n%d个入口 · %d波 · 初粮%d · 最多%d人\n%s" % [level.name, lanes, level.waves.size(), level.initial_food, level.team_cap, condition]
	var note := Discovery.public_note(str(level.get("note", "")))
	if not note.is_empty():
		card.tooltip_text += "\n" + note
	card.accessibility_name = "%s，%s" % [level.name, condition]
	var label: Label = app.label(card, level.name, Vector2(11, 6), 14)
	label.clip_text = true
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	# 先解除标题的自然最小宽度，再为右侧的锁 / 旗标让出固定空间。
	label.set_anchors_preset(Control.PRESET_TOP_WIDE)
	label.offset_left = 11
	label.offset_top = 6
	label.offset_right = -36
	label.offset_bottom = 31
	label.add_theme_color_override("font_color", Kit.INK)
	var thumb := Thumbnail.new()
	thumb.name = "CampaignMap"
	thumb.level = level.duplicate()
	thumb.level.region_id = page.region
	thumb.position = Vector2(10, 33)
	thumb.size = Vector2(185, 96)
	thumb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(thumb)
	thumb.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	thumb.offset_left = 10
	thumb.offset_right = -10
	thumb.offset_top = 33
	thumb.offset_bottom = 119
	if not available:
		thumb.modulate.a = .55
	var goal: String = {"survive":"守仓","harvest":"收获","escort":"护送","dual":"双筐"}.get(level.goal, "守护")
	var state_text := "待复盘" if pending else "已通关" if won else "布阵" if available else "锁定"
	var info: Label = app.label(card, "%s · %d路 / %d波 · %s" % [state_text, lanes, level.waves.size(), goal], Vector2(11, 121), 13)
	info.size = Vector2(181, 25)
	info.add_theme_color_override("font_color", Kit.INK_SOFT)
	var mark := _picture(card, Journal.texture("color/check" if won else "color/lock" if not available else "color/flag"), 20)
	mark.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	mark.offset_left = -32
	mark.offset_top = 9
	mark.offset_right = -12
	mark.offset_bottom = 29
	if terminal:
		card.tooltip_text += "\n里程碑奖励 · 从上方查看详情" if page.early else "\n本章终点 · 从上方章末按钮查看详情"
		var stamp := PanelContainer.new()
		stamp.name = "ChapterSeal"
		stamp.mouse_filter = Control.MOUSE_FILTER_IGNORE
		stamp.position = Vector2(9, 121)
		var seal_skin := Journal.style("pill_leaf" if won else "pill_wheat")
		stamp.add_theme_stylebox_override("panel", seal_skin if seal_skin != null else Kit.paper(Color("e1efd8") if won else Color("ffe0ab"), Color("c89859"), 7, 1))
		card.add_child(stamp)
		_caption(stamp, ("奖励·%s" if page.early else "章末·%s") % ("待选" if pending else "已过" if won else state_text), 12, Color("496630") if won else Color("6b4a1e"), true)
		info.set_anchors_preset(Control.PRESET_TOP_WIDE)
		info.offset_left = stamp.position.x + stamp.get_combined_minimum_size().x + 5
		info.offset_right = -7
		info.clip_text = true
		info.text = "%d路/%d波 · %s" % [lanes, level.waves.size(), goal]
	card.pressed.connect(enter.bind(id, _show_page.bind(int(m.campaign.visit_index[id]), str(card.name))))
	if available:
		app.main_view.warm_scene_art(level.map, true, id)

func _picture(parent: Control, texture: Texture2D, side: float) -> TextureRect:
	var picture := TextureRect.new()
	picture.texture = texture
	picture.custom_minimum_size = Vector2(side, side)
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	parent.add_child(picture)
	return picture

func _promises(body: VBoxContainer, nodes: Array) -> void:
	if nodes.is_empty():
		if app.model.campaign.ordered_ids.all(func(id):return id in app.model.state.profile.cleared):
			_caption(body, "主线已全部通关 · 可在下方任选关卡重玩", 16, Color("426c3c"), true)
		return
	var strip := HBoxContainer.new()
	strip.name = "CampaignGoals"
	strip.add_theme_constant_override("separation", 8)
	body.add_child(strip)
	_caption(strip, "主线接下来", 15, Color("715336"), true)
	for index in nodes.size():
		var node: Dictionary = nodes[index]
		var item: Dictionary = node.items[0]
		var first := index == 0
		var card := Button.new()
		card.name = "CampaignGoal_" + str(node.gate)
		card.set_meta("gate", node.gate)
		card.set_meta("remaining", node.remaining)
		card.set_meta("item_count", node.items.size())
		card.custom_minimum_size = Vector2(0, 67)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.size_flags_stretch_ratio = 1.24 if first else 1.0
		card.add_theme_stylebox_override("normal", Journal.style("panel_card_selected" if first else "panel_card"))
		card.add_theme_stylebox_override("hover", Journal.style("panel_card_hover"))
		card.add_theme_stylebox_override("pressed", Journal.style("panel_card_selected"))
		card.add_theme_stylebox_override("focus", Journal.focus_ring(13))
		strip.add_child(card)
		var group := HBoxContainer.new()
		group.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(group)
		group.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 7)
		group.add_theme_constant_override("separation", 9)
		_picture(group, _badge(item), 48 if item.kind == "guard" else 33 if first else 29)
		var info := VBoxContainer.new()
		info.mouse_filter = Control.MOUSE_FILTER_IGNORE
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.alignment = BoxContainer.ALIGNMENT_CENTER
		info.add_theme_constant_override("separation", 0)
		group.add_child(info)
		var level := Expectations.level_label(app.model, node.gate)
		var title := "章末奖励" if item.kind == "chapter_reward" else str(item.title)
		var distance := _distance(node)
		var extra := "  +%d" % (node.items.size() - 1) if node.items.size() > 1 else ""
		var heading_text := level + " · " + title + extra
		var subtitle := distance
		# A full name + specialty + stars overflows the two narrower goal cards.
		# Keep the gate and the partner together; put the tier by the distance.
		if item.kind == "partner" and not item.levels.is_empty():
			heading_text = level + " · " + title.get_slice("专精", 0) + extra
			subtitle = "%d 星专精 · %s" % [item.levels[0].level, distance]
		var heading := _caption(info, heading_text, 16 if first else 15, Kit.INK, true)
		heading.name = "CampaignGoalTitle"
		heading.clip_text = true
		heading.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		_caption(info, subtitle, 14, Color("3b6933") if first else Kit.INK_SOFT, first).name = "CampaignGoalDistance"
		card.tooltip_text = "%s · %s%s\n%s · %s" % [level, title, extra, distance, item.timing]
		card.accessibility_name = card.tooltip_text + "，查看同关内容"
		card.pressed.connect(_details.bind(node.gate))
		if index + 1 != nodes.size():
			_caption(strip, "›", 20, Color("947959"))

func _distance(node: Dictionary) -> String:
	if int(node.remaining) < 0:
		return "通关%s后开放" % Expectations.level_label(app.model, node.gate)
	return "再通关 %d 关" % node.remaining

func _badge(item: Dictionary) -> Texture2D:
	if item.kind == "guard" and not str(item.get("target_id", "")).is_empty():
		return app.art.card_portrait(item.target_id)
	var key: String = {
		"region":"map", "partner":"paw", "tool":"skill", "feature":"fence", "crop":"sprout",
		"garden":"house", "chapter_reward":"trophy", "chapter":"flag", "talent":"star"
	}.get(item.kind, "leaf")
	if item.id == "battle_plot":
		key = "sprout"
	return Journal.texture("color/" + key)

func _sheet(title: String, width: int, back: Callable, label: String = "返回选关") -> VBoxContainer:
	app.dismiss_resource_floats()
	var body: VBoxContainer = app.s4_menu.page(title, false, false, width, true)
	app.modal_back = back
	app.modal_actions.alignment = BoxContainer.ALIGNMENT_END
	_small_action(app.modal_actions, label, back, "CampaignBack")
	# 详情行的标题/专精说明可以很长；按钮固定在滚动区外。
	_set_width.call_deferred(app.content_layout, width - 40)
	return body

func _set_width(layout: VBoxContainer, width: int) -> void:
	if is_instance_valid(layout) and layout == app.content_layout:
		layout.size.x = width
		app.queue_modal_fit()

func _details(gate: String, restore: String = "") -> void:
	var choices := Expectations.next_nodes(app.model, 3)
	var index := choices.find_custom(func(node):return node.gate == gate)
	var origin := "CampaignGoal_" + gate
	if index < 0:
		_show_page(page_index, origin)
		return
	var node: Dictionary = choices[index]
	var back := _show_page.bind(page_index, origin)
	var body := _sheet(Expectations.level_label(app.model, gate) + " · 首通之后", 844, back)
	body.name = "CampaignGoalDetail"
	_caption(body, _distance(node) + " · 本关首通后开放以下内容", 16, Color("45613b"), true)
	for item in node.items:
		_item_detail(body, item, gate)
	_focus(restore if not restore.is_empty() else "CampaignBack")

func _item_detail(body: VBoxContainer, item: Dictionary, gate: String) -> void:
	var panel := PanelContainer.new()
	Journal.apply_surface(panel, "panel_card")
	body.add_child(panel)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	panel.add_child(row)
	_picture(row, _badge(item), 68 if item.kind == "guard" else 40)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(info)
	_caption(info, item.title, 18, Kit.INK, true, true)
	var timing := str(item.timing)
	var effect := str(item.effect)
	var details := PackedStringArray()
	if item.kind in ["chapter_reward", "chapter"]:
		if Journey.override_for(gate).is_empty():
			timing = "第 %d 章 · %s" % [int(item.chapter_number), timing]
	if not timing.is_empty() and not timing in effect:
		details.append(timing)
	if not effect.is_empty() and (item.levels.is_empty() or item.kind == "garden"):
		details.append(effect)
	if not details.is_empty():
		_caption(info, " · ".join(details), 15, Kit.INK_SOFT, false, true)
	if item.kind in ["talent", "partner"]:
		for part in item.levels:
			var line := HBoxContainer.new()
			line.add_theme_constant_override("separation", 10)
			info.add_child(line)
			var key := "CampaignGrowth_" + str(part.id)
			var change := "%s · 第 %d 级  %s" % [part.name, part.level, part.effect]
			if item.kind == "partner":
				var actor: Dictionary = app.model.lookup(app.model.data.guardians, part.actor)
				change = "%s · %s · %d 星  %s" % [actor.get("name", "伙伴"), part.name, part.level, part.effect]
			_caption(line, change, 15, Kit.INK, false, true)
			var caption := "查看专精" if item.preview_target == "partners" else "查看天赋"
			_small_action(line, caption, _growth.bind(gate, part.id, key), key)
	elif item.kind == "guard":
		var key := "CampaignGuard_" + str(item.target_id)
		_small_action(row, "查看守卫", _guard.bind(gate, item.target_id, key), key)
	elif item.preview_target == "garden":
		if app.s4_menu.can_open_growth_garden():
			_small_action(row, "前往小院", app.s4_menu.open_growth_garden, "CampaignGarden")
		else:
			_caption(info, "正在守护中，暂仅预览；回小院后可查看建设条件。", 14, Kit.INK_SOFT, false, true)
	elif item.kind in ["chapter_reward", "chapter"]:
		var back := _details.bind(gate, "CampaignViewChapter")
		_small_action(row, "里程碑详情" if not Journey.override_for(gate).is_empty() else "章末详情", _chapter_end.bind(app.model.campaign.chapter_index(gate), back, "返回目标"), "CampaignViewChapter")
	elif item.kind == "region":
		var back := _details.bind(gate, "CampaignViewRegion")
		_small_action(row, "看看风景", _region.bind(item.target_id, back, "返回目标"), "CampaignViewRegion")

func _guard(gate: String, id: String, key: String) -> void:
	app.main_view.show_guard_preview(id, _details.bind(gate, key))

func _growth(gate: String, id: String, key: String) -> void:
	app.s4_menu.talents(_details.bind(gate, key), "返回目标", id, true)

func _chapter_end(index: int, back: Callable, back_title: String = "返回选关") -> void:
	var m = app.model
	var section: Dictionary = m.campaign.chapter_rows[index]
	var gate := str(section.levels.back().id)
	var q := Discovery.quote(m, gate)
	if q.is_empty():
		back.call()
		return
	var early := not Journey.override_for(gate).is_empty()
	var body := _sheet("第 %d 关 · 里程碑" % int(gate.substr(1)) if early else "第 %d 章 · %s" % [int(section.number), section.name], 800, back, back_title)
	body.name = "CampaignEndDetail"
	var heading := Expectations.level_label(m, gate)
	var target: Dictionary = m.campaign.level(gate)
	var status := "已首通" if q.cleared else "可出征" if m.available_level(gate) else "尚未开放"
	_caption(body, "%s · %s" % [heading, status] if early else "%s · %s     本章已守 %d / %d" % [heading, status, _cleared(section.levels), section.levels.size()], 17, Kit.INK, true)
	var description := ""
	if not q.cleared:
		description = "首通奖励 %s" % m.Economy.format(q.base)
		if q.chapter > 0:
			description += ("  +  里程碑额外 %s" if early else "  +  章末额外 %s") % m.Economy.format(q.chapter)
		description += "  ·  重打奖励 %s" % m.Economy.format(q.replay)
	else:
		description = "首通已完成，重打不再发放首通奖励。"
	var price := "重打可得 %s 金币" % m.Economy.format(q.replay) if q.cleared else "首通合计 %s 金币" % m.Economy.format(q.total)
	var coin_art := Journal.texture("color/coin")
	var rewards: VBoxContainer = app.s4_menu.info_card(body, price, description, coin_art if coin_art != null else Kit.coin_icon(64), Color("fffbef"))
	rewards.name = "CampaignEndQuote"
	_caption(rewards, "实际到账以结算为准（受金币上限限制）。", 14, Kit.INK_SOFT, false, true)
	var note := Discovery.public_note(str(target.get("mechanics", {}).get("briefing", target.get("note", ""))))
	if not note.is_empty():
		_caption(body, ("本关提示 · " if early else "章末提示 · ") + note, 16, Kit.INK, false, true)
	var row := Discovery.chapter_visitor(m, section.levels)
	if not row.is_empty():
		var card := PanelContainer.new()
		card.name = "CampaignVisitor"
		Journal.apply_surface(card, "panel_card")
		body.add_child(card)
		var contents := HBoxContainer.new()
		card.add_child(contents)
		var portrait := _picture(contents, null, 88)
		portrait.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		Discovery.portrait(portrait, app.art, row)
		var copy := VBoxContainer.new()
		copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		copy.alignment = BoxContainer.ALIGNMENT_CENTER
		contents.add_child(copy)
		_caption(copy, "%s · %s" % ["区域首领" if row.boss else "本章来客", row.title], 18, Kit.INK, true, true)
		_caption(copy, "%s 第 %d 波登场 · %s" % [Expectations.level_label(m, row.id), row.wave, row.effect], 15, Kit.INK_SOFT, false, true)
	_focus("CampaignBack")

func _region(region: String, back: Callable, back_title: String = "返回选关") -> void:
	var m = app.model
	var regions := {}
	var rows: Array = m.campaign.journey_pages
	for i in rows.size():
		var section: Dictionary = rows[i]
		if not section.levels.is_empty():
			regions.get_or_add(section.region, []).append(i)
	if region not in regions:
		back.call()
		return
	var group: Array = regions[region]
	var first: Dictionary = rows[group[0]].levels[0]
	var prerequisite := str(first.get("unlock_after", ""))
	var opened: bool = m.available_level(first.id)
	var condition := "起始区域，已开放" if not first.get("unlock_after") else "通关%s后进入" % Expectations.level_label(m, prerequisite)
	if opened and first.get("unlock_after"):
		condition = "已开放 · " + condition
	var body := _sheet("区域画册", 1024, back, back_title)
	var choices := HBoxContainer.new()
	body.add_child(choices)
	for key in regions:
		var mark: Button = app.s4_menu.menu_button(choices, rows[regions[key][0]].region_name, _region.bind(key, back, back_title))
		mark.name = "CampaignRegion_" + key
		mark.theme_type_variation = "JournalPrimaryAction" if key == region else "JournalSecondary"
		mark.add_theme_font_size_override("font_size", 15 + (2 if m.state.settings.large_text else 0))
	var pages := HBoxContainer.new()
	pages.add_theme_constant_override("separation", 15)
	body.add_child(pages)
	var pane := VBoxContainer.new()
	pane.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pane.size_flags_stretch_ratio = 1.3
	pages.add_child(pane)
	var view := Discovery.Vista.new()
	pane.add_child(view)
	var far := not opened
	if far and prerequisite in m.campaign.positions:
		var previous: int = m.campaign.visit_index[prerequisite]
		var prior: Array = regions.get(rows[previous].region, [])
		far = prior.is_empty() or not m.available_level(rows[prior[0]].levels[0].id)
	view.setup(app.art, region, far)
	var caption: String = Discovery.Palette.get(view.style.get("id", ""), "")
	_caption(pane, rows[group[0]].region_name + (" · 一角" if far else ""), 19, Kit.INK, true)
	if not caption.is_empty():
		_caption(pane, caption, 15, Kit.INK_SOFT, false, true)
	var list := VBoxContainer.new()
	list.name = "CampaignRegionChapters"
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 7)
	pages.add_child(list)
	_caption(list, condition, 16, Color("436b38"), true, true).name = "CampaignRegionCondition"
	for i in group:
		var row: Dictionary = rows[i]
		var count := _cleared(row.levels)
		var title := "%s    %d / %d" % [_range_label(row), count, row.levels.size()]
		var entry: Button = app.s4_menu.menu_button(list, title, _select_chapter.bind(i))
		entry.name = "CampaignRegionChapter_" + str(row.id)
		entry.tooltip_text = "浏览关卡 · " + title
	_caption(list, "点选仅用于浏览，不会立刻开战。", 14, Kit.INK_SOFT)
	_focus("CampaignRegion_" + region)

func enter(id: String, return_to: Callable = Callable()) -> void:
	var b=app.model.state.battle
	var level: Dictionary = app.model.level(id)
	app.main_view.warm_scene_art(level.get("map", "M01"), true, id)
	# Choosing this level again resumes the decision, never discards its checkpoint.
	if b.get("level") == id and app.model.defeat_pending():
		app.show_result()
		return
	if b.get("level")==id and b.phase not in ["victory","defeat"]:
		var current: Dictionary=app.model.level()
		if app.model.campaign.is_campaign(id) and (current.get("recipe", {}) != level.get("recipe", {})
				or current.get("content_revision", 1) != level.get("content_revision", 1)):
			app.confirm_campaign_change("按新版关卡重新布阵？", app.new_mission.bind(false, id), return_to, "当前战局使用的是旧版关卡布局。")
		else:app.close_modal()
		return
	var begin := func():
		if app.campaign_change_needs_confirmation():
			app.confirm_campaign_change("进入新关卡布阵？", app.new_mission.bind(false, id), return_to)
		else:
			app.new_mission(false, id)
	if level.goal != "survive" or MechanismUI.active(level.get("mechanics", {})):
		show_mechanics(level, begin, "进入布阵", true, return_to)
	else:
		begin.call()

func show_mechanics(level: Dictionary, begin: Callable = Callable(), action_text: String = "进入布阵", can_return: bool = true, return_to: Callable = Callable()) -> void:
	var body: VBoxContainer = app.s4_menu.page("关卡说明", false, not begin.is_valid(), 820, true)
	MechanismUI.add_deployment_briefing(app.s4_menu, body, app.model, level)
	if begin.is_valid():
		app.modal_actions.alignment = BoxContainer.ALIGNMENT_END
		if can_return:
			if return_to.is_valid():
				app.modal_back = return_to
			var back: Button = app.s4_menu.menu_button(app.modal_actions, "返回", return_to if return_to.is_valid() else app.close_modal)
			back.size_flags_horizontal = Control.SIZE_SHRINK_END
			back.custom_minimum_size = Vector2(108, 46)
		var button: Button = app.s4_menu.menu_button(app.modal_actions, action_text, begin)
		button.name = "S72BeginDeployment"
		button.theme_type_variation = "JournalPrimaryAction"
		button.remove_theme_font_size_override("font_size")
		button.size_flags_horizontal = Control.SIZE_SHRINK_END
		button.custom_minimum_size = Vector2(184, 46)
func legacy_levels() -> void:
	var m=app.model;var body=app.s4_menu.page("经典 12 关 · 保留原有目标与进度",false,true,900,true)
	var grid=app.s4_menu.card_grid(body,3)
	for l in m.s5.levels:
		var id=l.id;var available=m.available_level(id);var won=id in m.state.profile.cleared
		var status="已通关 · 可重玩" if won else "可以出征" if available else "未解锁 · 先通关 "+str(m.level(id).unlock_after)
		var goal: String={"survive":"守住仓库","harvest":"收获2株","escort":"护送运菜车","dual":"守住双筐"}[l.goal]
		var card=app.s4_menu.info_card(grid,id+" · "+l.name,status+"\n%d 波 · 最多 %d 位守卫 · %s" % [l.waves.size(),l.team_cap,goal],null,Color("e7edce") if won else Color("fff9eb"))
		app.s4_menu.choice(card,"重玩" if won else "进入布阵" if available else "未解锁",func():enter(id),"",not available)
