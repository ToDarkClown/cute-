extends Control
const Kit = preload("res://scripts/garden_guard/s5_ui_kit.gd")
const Journal = Kit.Journal
const CompanionToy = preload("res://scripts/garden_guard/s5_companion_toy.gd")
const LandmarkHomes = preload("res://scripts/garden_guard/s7_4_landmark_homes.gd")
const BasketTerminal = preload("res://scripts/garden_guard/s7_basket_terminal.gd")
const Wardrobe16=preload("res://scripts/garden_guard/m16_wardrobe.gd")
const COIN_SOURCE_HINT = "通关或在小院收菜可获得金币。"
const STILL_ACTION := ""
# Minimum seconds per authored cycle, local to the fitting room. A two-frame
# contact and a 42-frame walk must not be slowed by the same fixed FPS cap.
const PREVIEW_SECONDS := {
	"idle": 1.65, "walk": 1.10, "move": 0.96, "celebrate": 1.10,
	"walk_no_ball": 1.10, "eat_no_ball": 1.36,
	"play": 1.32, "eat": 1.36, "wake": 1.10, "held": 1.10, "land": 0.66,
	"pet_start": 0.68, "pet_loop": 1.15, "pet_end": 0.68,
	"sleep_start": 0.90, "sleep_loop": 1.90, "sleep": 1.90, "drowsy": 1.65,
	"attack": 0.95, "skill": 1.20, "hurt": 0.62, "windup": 1.30,
	"support_windup": 1.42, "support_cast": 0.95, "support_interrupt": 0.76,
	"interrupt": 0.76, "curl": 1.10, "curled": 1.15, "aura": 1.25,
}
const PREVIEW_SETTLE := 0.18
## 货架展台按品类换一层柔和布色：浅色的光效装扮不再糊进米白卡片。
const STAGE_TINTS := {
	"hat": Color("f6e5bf"), "hair": Color("f6dcd0"), "aura": Color("b4cdc6"),
	"color": Color("e1ebcb"), "skin": Color("e1ebcb"),
}
const STAGE_DEFAULT := Color("efe1c4")
## 这些光效的图标只有四角的小颗粒，单独摆放几乎看不见，所以围着角色一起展示。
const RING_EFFECTS := ["dew_charms", "seed_sparks", "petal_drift"]
## 裁掉图标透明边需要读一次像素，按帧分摊，打开商城时不会卡住。
const TRIM_BUDGET_USEC := 4000
const BUNTING := [Color("e8b5a8"), Color("f1d28c"), Color("bcd39b"), Color("aed0d2")]
## Browse products and preview a draft before saving an outfit.
var app: Node
var target = "bigmouth"
var category = "all"
var home_region = "all"
var scope = "guardian"
var drafts: Dictionary = {}
var selected: Dictionary = {}
var grid: GridContainer
var scroll: ScrollContainer
var wallet: Label
var detail: Label
var shortage_help: PanelContainer
var transaction_notice := ""
var buy_button: Button
var action_button: Button
var default_button: Button
var observed_exchange_stock := -1
var apply_button: Button
var targets: OptionButton
var preview_panel: PanelContainer
var preview_area: Control
var preview_sprite: AnimatedSprite2D
var slots: HBoxContainer
var compare_button: Button
var reset_button: Button
var fitting_status: Label
var active = true
var preview_action := STILL_ACTION
var motion_sprite: AnimatedSprite2D
var preview_cycles_left := 0
var preview_hold := 0.0
var preview_actor_key := ""
var live_preview_sprite_id := 0
var small = false
var comparing = false
var preview_dragging = false
var preview_drag_start = Vector2.ZERO
var preview_origin = Vector2.ZERO
var clip_picker: OptionButton
var scope_buttons: Dictionary = {}
var category_picker: OptionButton
var scene_preview: TextureRect
var scene_variant = "default"
var previously_previewed_scene = false
var filters: HBoxContainer
var small_fitting: PanelContainer
var embedded := false
var fitting_backdrop: Panel
var stage_styles: Dictionary = {}
var pending_art: Array = []

func box(color: Color, border: Color = Color("d7c7a9")) -> StyleBoxFlat:
	var style = StyleBoxFlat.new()
	style.bg_color = color
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(10)
	style.set_content_margin_all(12)
	return style

func surface(control: Control, id: String) -> void:
	Journal.apply_surface(control, id)

func dress_tile(tile: Button, selected: bool) -> void:
	var normal := "panel_card_selected" if selected else "panel_card"
	for state in ["normal", "disabled"]:
		tile.add_theme_stylebox_override(state, Journal.style(normal))
	tile.add_theme_stylebox_override("hover", Journal.style("panel_card_hover"))
	for state in ["pressed", "hover_pressed", "focus"]:
		tile.add_theme_stylebox_override(state, Journal.style("panel_card_selected"))
	tile.add_theme_color_override("font_color", Kit.INK)

func column(parent: Node) -> VBoxContainer:
	var node = VBoxContainer.new()
	node.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	node.add_theme_constant_override("separation", 10)
	parent.add_child(node)
	return node

func row(parent: Node) -> HBoxContainer:
	var node = HBoxContainer.new()
	node.add_theme_constant_override("separation", 6 if embedded else 10)
	parent.add_child(node)
	return node

func label(parent: Node, value: String, font_size: int = 18) -> Label:
	var node = Label.new()
	node.text = value
	node.add_theme_font_size_override("font_size", font_size + (2 if app != null and app.model.state.settings.large_text else 0))
	parent.add_child(node)
	return node

func button(parent: Node, value: String, action: Callable, primary: bool = false) -> Button:
	var node = Button.new()
	node.text = value
	node.custom_minimum_size.y = 40
	node.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	node.theme_type_variation = "JournalPrimaryAction" if primary else "JournalSecondary"
	node.focus_mode = Control.FOCUS_NONE
	node.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	node.pressed.connect(action)
	parent.add_child(node)
	return node

func setup(controller: Node) -> void:
	app = controller
	small = app.small_mode() and not embedded
	target = app.model.state.camp.selected_companion_id
	if not target in app.model.cosmetic_shop.targets or not app.model.cosmetic_shop.target_visible(target):
		target = "bigmouth"
	add_theme_color_override("font_color", Color("513c30"))
	add_theme_color_override("font_hover_color", Color("314625"))
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var margin = MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]: margin.add_theme_constant_override("margin_" + side, 0 if embedded else 16 if small else 24)
	add_child(margin)
	var content = row(margin)
	if not small: build_preview(content)
	var panel = PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	surface(panel, "panel_paper")
	panel.draw.connect(draw_awning.bind(panel))
	content.add_child(panel)
	var shop = column(panel)
	shop.add_theme_constant_override("separation", 7 if small else 8)
	if not embedded:
		var heading = row(shop)
		heading.add_child(sign_icon("color/shop", 28))
		var title = label(heading, "装扮商城", 26)
		title.add_theme_font_override("font", bold(.5))
		if small: app.enable_window_drag(title)
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var purse := PanelContainer.new()
		var purse_style := Journal.style("res_slot").duplicate() as StyleBoxTexture
		purse_style.content_margin_left = 12
		purse_style.content_margin_right = 16
		purse_style.content_margin_top = 3
		purse_style.content_margin_bottom = 4
		purse.add_theme_stylebox_override("panel", purse_style)
		purse.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		heading.add_child(purse)
		var purse_row := row(purse)
		purse_row.add_theme_constant_override("separation", 6)
		purse_row.add_child(sign_icon("color/coin", 22))
		wallet = label(purse_row, "", 20)
		wallet.add_theme_color_override("font_color", Kit.COIN_INK)
		var close_button := Journal.close_button(app.close_modal)
		close_button.size_flags_horizontal = Control.SIZE_SHRINK_END
		close_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		heading.add_child(close_button)
	var tabs = row(shop)
	for entry in [["守卫", "guardian"], ["来客", "monster"], ["场景装扮", "scene"], ["玩具道具", "toys"], ["已拥有", "owned"]]:
		var tab = button(tabs, entry[0], change_scope.bind(entry[1]))
		tab.theme_type_variation = "JournalTab"
		if embedded:
			# Reserve the preview column without clipping the five category labels.
			for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
				var style: StyleBox = tab.get_theme_stylebox(state).duplicate()
				style.content_margin_left = 7
				style.content_margin_right = 7
				tab.add_theme_stylebox_override(state, style)
		tab.toggle_mode = true
		scope_buttons[entry[1]] = tab
	var filter_row = row(shop)
	filters = filter_row
	targets = OptionButton.new()
	targets.clip_text = true
	targets.fit_to_longest_item = false
	targets.custom_minimum_size.x = 105 if embedded else 150
	targets.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	filter_row.add_child(targets)
	targets.item_selected.connect(func(index):
		target = targets.get_item_metadata(index)
		selected = {}
		scene_variant = "default"
		home_region = "all"
		comparing = false
		clear_transaction_notice()
		sync_category_picker()
		refresh())
	var categories = OptionButton.new()
	category_picker = categories
	categories.tooltip_text = "装扮分类"
	if embedded:
		categories.clip_text = true
		categories.fit_to_longest_item = false
		categories.custom_minimum_size.x = 100
	categories.item_selected.connect(func(index):
		var value: String = str(categories.get_item_metadata(index))
		if target == "scene_home" and scope == "scene":
			home_region = value
			selected = {}
		else:
			category = value
		refresh())
	filter_row.add_child(categories)
	sync_category_picker()
	var sort = OptionButton.new()
	if small: sort.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if embedded:
		sort.clip_text = true
		sort.fit_to_longest_item = false
		sort.custom_minimum_size.x = 108
	sort.add_item("推荐")
	sort.add_item("低价优先")
	sort.add_item("已拥有优先")
	sort.item_selected.connect(func(index): set_meta("sort", index); refresh())
	filter_row.add_child(sort)
	if small:
		var fitting_panel = PanelContainer.new()
		small_fitting = fitting_panel
		surface(fitting_panel, "panel_well")
		shop.add_child(fitting_panel)
		build_fitting_controls(column(fitting_panel))
	scroll = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	Journal.dress_scroll(scroll)
	shop.add_child(scroll)
	grid = GridContainer.new()
	grid.columns = 2 if small or embedded else 3
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	scroll.add_child(grid)
	var shop_rule := Journal.fixed_art("rule_dashed", Vector2(1, Journal.visible_size("rule_dashed").y))
	shop_rule.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	shop.add_child(shop_rule)
	# 小院商城把说明和按钮并成一行，省下的高度全部留给货架。
	var transaction_row := HBoxContainer.new()
	transaction_row.add_theme_constant_override("separation", 6 if embedded else 10)
	transaction_row.custom_minimum_size.y = 40
	shop.add_child(transaction_row)
	shortage_help = PanelContainer.new()
	shortage_help.custom_minimum_size = Vector2(26, 26)
	shortage_help.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	shortage_help.mouse_default_cursor_shape = Control.CURSOR_HELP
	var help_style = Journal.style("res_icon_ring").duplicate() as StyleBoxTexture
	help_style.set_content_margin_all(4)
	shortage_help.add_theme_stylebox_override("panel", help_style)
	transaction_row.add_child(shortage_help)
	var help_icon := TextureRect.new()
	help_icon.texture = Journal.texture("color/help")
	help_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	help_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	help_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shortage_help.add_child(help_icon)
	set_shortage_help("")
	var message = column(transaction_row)
	message.alignment = BoxContainer.ALIGNMENT_CENTER
	detail = label(message, "选择一件装扮试穿", 14 if embedded else 17)
	detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if embedded:
		detail.max_lines_visible = 2
		detail.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	default_button = button(transaction_row, "恢复默认", restore_default)
	default_button.custom_minimum_size = Vector2(76 if embedded else 96, 38)
	default_button.size_flags_horizontal = Control.SIZE_SHRINK_END
	default_button.add_theme_font_size_override("font_size", 13 + (2 if app.model.state.settings.large_text else 0))
	for state in Journal.STATES:
		var skin := Journal.style("btn_secondary_" + state)
		if skin != null:
			var copy := skin.duplicate() as StyleBoxTexture
			copy.content_margin_left = 8
			copy.content_margin_right = 8
			copy.content_margin_top = 4
			copy.content_margin_bottom = 5
			default_button.add_theme_stylebox_override(state, copy)
	default_button.tooltip_text = "卸下当前装扮，恢复默认外观（免费）"
	default_button.visible = false
	action_button = button(transaction_row, "选择一件装扮", primary_action, true)
	action_button.custom_minimum_size = Vector2(132 if embedded else 224, 40)
	if embedded:
		action_button.add_theme_font_size_override("font_size", 15 + (2 if app.model.state.settings.large_text else 0))
	action_button.size_flags_horizontal = Control.SIZE_SHRINK_END
	action_button.disabled = true
	buy_button = action_button
	apply_button = action_button
	populate_targets()
	tree_exiting.connect(restore_live_view)
	refresh()

func build_preview(parent: Node) -> void:
	var dock_width := 196.0 if embedded else 310.0
	var dock = Control.new()
	dock.custom_minimum_size.x = dock_width
	dock.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(dock)
	preview_panel = PanelContainer.new()
	preview_panel.custom_minimum_size.x = dock_width
	surface(preview_panel, "panel_paper_stitch")
	dock.add_child(preview_panel)
	preview_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var body = column(preview_panel)
	var title_row := row(body)
	title_row.add_theme_constant_override("separation", 7)
	title_row.add_child(sign_icon("color/shirt", 22 if embedded else 25))
	var title = label(title_row, "试衣间", 20 if embedded else 23)
	title.add_theme_font_override("font", bold(.45))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if not embedded:
		title.tooltip_text = "拖动标题可移动试衣间"
		title.mouse_filter = Control.MOUSE_FILTER_STOP
		title.gui_input.connect(drag_preview)
	preview_area = Control.new()
	preview_area.custom_minimum_size.y = 175 if embedded else 280
	preview_area.size_flags_vertical = Control.SIZE_EXPAND_FILL
	preview_area.mouse_filter = Control.MOUSE_FILTER_STOP
	preview_area.tooltip_text = "点击角色切换随机动作"
	preview_area.gui_input.connect(func(event):
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			random_action())
	preview_area.clip_contents = true
	body.add_child(preview_area)
	var backdrop = Panel.new()
	surface(backdrop, "panel_well")
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	backdrop.draw.connect(draw_fitting_room.bind(backdrop))
	fitting_backdrop = backdrop
	preview_area.add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	preview_sprite = AnimatedSprite2D.new()
	preview_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	preview_area.add_child(preview_sprite)
	scene_preview = make_scene_preview(preview_area)
	scene_preview.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	preview_area.resized.connect(func(): preview_sprite.position = preview_area.size * 0.5)
	build_fitting_controls(body)

func build_fitting_controls(body: VBoxContainer) -> void:
	var status_row = row(body)
	fitting_status = label(status_row, "", 15)
	fitting_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fitting_status.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var tools = row(body) if not embedded else body
	if not embedded:
		tools.add_theme_constant_override("separation", 6)
	clip_picker = OptionButton.new()
	clip_picker.clip_text = true
	clip_picker.fit_to_longest_item = false
	clip_picker.custom_minimum_size.x = 100 if embedded else 148
	clip_picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	clip_picker.add_theme_font_size_override("font_size", 14 + (2 if app.model.state.settings.large_text else 0))
	clip_picker.tooltip_text = "预览角色动作"
	tools.add_child(clip_picker)
	clip_picker.item_selected.connect(func(index):
		var value: String = clip_picker.get_item_metadata(index)
		if is_scene_target():
			scene_variant = value
			refresh_preview()
		else:
			show_action(value))
	var compare_row = row(body) if embedded else tools
	compare_button = button(compare_row, "对比", func():
		comparing = compare_button.button_pressed
		refresh())
	compare_button.toggle_mode = true
	compare_button.tooltip_text = "在正式搭配与试穿效果之间切换"
	reset_button = button(compare_row, "还原", reset_preview)
	reset_button.tooltip_text = "撤销本次试穿，恢复正式搭配"
	for control in [clip_picker, compare_button, reset_button]:
		control.custom_minimum_size.y = 36
	for control in [compare_button, reset_button]:
		control.size_flags_horizontal = Control.SIZE_EXPAND_FILL if embedded else Control.SIZE_SHRINK_BEGIN
		control.add_theme_font_size_override("font_size", 14 + (2 if app.model.state.settings.large_text else 0))
		for state in Journal.STATES:
			var skin := Journal.style("btn_secondary_" + state)
			if skin != null:
				var copy := skin.duplicate() as StyleBoxTexture
				copy.content_margin_left = 6
				copy.content_margin_right = 6
				copy.content_margin_top = 4
				copy.content_margin_bottom = 5
				control.add_theme_stylebox_override(state, copy)
		if control.has_theme_stylebox_override("pressed"):
			control.add_theme_stylebox_override("hover_pressed", control.get_theme_stylebox("pressed"))
	var active_compare := Journal.style("btn_primary_normal")
	if active_compare != null:
		var pressed_copy := active_compare.duplicate() as StyleBoxTexture
		pressed_copy.content_margin_left = 6
		pressed_copy.content_margin_right = 6
		pressed_copy.content_margin_top = 4
		pressed_copy.content_margin_bottom = 5
		compare_button.add_theme_stylebox_override("pressed", pressed_copy)
		compare_button.add_theme_stylebox_override("hover_pressed", pressed_copy)
		compare_button.add_theme_color_override("font_pressed_color", Color("fff9e9"))
		compare_button.add_theme_color_override("font_hover_pressed_color", Color("fff9e9"))
	slots = row(body)
	slots.add_theme_constant_override("separation", 5)

func drag_preview(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		preview_dragging = event.pressed
		preview_drag_start = get_global_mouse_position()
		preview_origin = preview_panel.global_position
	if event is InputEventMouseMotion and preview_dragging:
		var point = preview_origin + get_global_mouse_position() - preview_drag_start
		point.x = clampf(point.x, 0, maxf(0, size.x - preview_panel.size.x))
		point.y = clampf(point.y, 0, maxf(0, size.y - preview_panel.size.y))
		preview_panel.global_position = point

func target_name(id: String) -> String:
	# Only the signed M12 isolated client renames the existing wardrobe target.
	# Its metadata, ownership, purchase and equip keys remain bigmouth.
	if id=="bigmouth" and app.model.has_method("m12_active") and app.model.m12_active():return "菜叶柯基"
	if id==app.model.Balance.CHESTNUT:return app.model.Balance.chestnut().enemy.name
	if id==app.model.Balance.SHELL_THROWER:return app.model.Balance.shell_thrower().enemy.name
	if id in app.model.Balance.SUPPORT_ENEMIES:return app.model.Balance.support().enemies[id].name
	var scenes: Dictionary = app.model.cosmetic_shop.scene_targets
	if scenes.has(id): return scenes[id].name
	var guardian: bool = id in app.model.cosmetic_shop.guardians
	var entry: Dictionary = app.model.lookup(app.model.data.guardians,id) if guardian else app.model.definition(id,false)
	return {"bigmouth": "大嘴守卫", "slime": "慢悠悠史莱姆", "armadillo": "犰狳侦察员"}.get(id, entry.get("name", id))

func sync_category_picker() -> void:
	if category_picker == null:
		return
	category_picker.clear()
	if scope == "scene" and target == "scene_home":
		category_picker.tooltip_text = "按大区筛选粮仓外观"
		category_picker.add_item("全区" if embedded else "全部大区")
		category_picker.set_item_metadata(0, "all")
		for reg in LandmarkHomes.REGION_ORDER:
			category_picker.add_item(LandmarkHomes.region_name(reg))
			category_picker.set_item_metadata(category_picker.item_count - 1, reg)
		for i in range(category_picker.item_count):
			if str(category_picker.get_item_metadata(i)) == home_region:
				category_picker.select(i)
				break
		category_picker.visible = true
		return
	category_picker.tooltip_text = "装扮分类"
	var hide_hat:bool=Wardrobe16.active() and target not in Wardrobe16.HAT_WEARERS
	if hide_hat and category=="hat":category="all"
	for entry in [["全部" if embedded else "全部分类", "all"], ["帽子", "hat"], ["发饰", "hair"], ["光环", "aura"], ["配色", "color"], ["服装", "skin"]]:
		if hide_hat and entry[1]=="hat":continue
		category_picker.add_item(entry[0])
		category_picker.set_item_metadata(category_picker.item_count - 1, entry[1])
	for i in range(category_picker.item_count):
		if str(category_picker.get_item_metadata(i)) == category:
			category_picker.select(i)
			break
	category_picker.visible = scope != "scene"

func change_scope(value: String) -> void:
	scope = value
	selected = {}
	scene_variant = "default"
	category = "all"
	home_region = "all"
	comparing = false
	clear_transaction_notice()
	if scope == "guardian" and not target in app.model.cosmetic_shop.guardians: target = "bigmouth"
	if scope == "monster" and (target in app.model.cosmetic_shop.guardians or is_scene_target()): target = "slime"
	if scope == "scene" and not is_scene_target(): target = "scene_plot"
	sync_category_picker()
	filters.visible = scope != "toys"
	if small:
		small_fitting.visible = scope != "toys"
	else:
		preview_panel.get_parent().visible = scope != "toys"
	if scope == "toys":
		clear_preview_motion()
		preview_action = STILL_ACTION
		preview_actor_key = ""
		if small:
			app.desktop_view.layout_key = ""
			app.desktop_view.refresh()
		else:
			preview_sprite.pause()
	previously_previewed_scene = false
	populate_targets()
	refresh()

func populate_targets() -> void:
	targets.clear()
	var shop = app.model.cosmetic_shop
	var ids: Array = app.model.guardian_ids_by_food().filter(func(id): return id in shop.guardians)
	ids.append_array(shop.targets.filter(func(id): return id not in shop.guardians))
	ids.append_array(shop.scene_targets.keys())
	for id in ids:
		if not shop.target_visible(id):continue
		var scene: bool = shop.scene_targets.has(id)
		if scope == "guardian" and id not in shop.guardians: continue
		if scope == "monster" and (scene or id in shop.guardians): continue
		if scope == "scene" and not scene: continue
		targets.add_item(target_name(id))
		targets.set_item_metadata(targets.item_count - 1, id)
		if id == target: targets.select(targets.item_count - 1)

func draft() -> Dictionary:
	if not drafts.has(target): drafts[target] = app.model.cosmetic_shop.outfit(app.model.state.profile, target)
	return drafts[target]

func refresh() -> void:
	for id in scope_buttons: scope_buttons[id].set_pressed_no_signal(id == scope)
	var profile = app.model.state.profile
	var owned = profile.cosmetics.owned
	if wallet != null:
		wallet.text = "%s 金币" % app.model.Economy.format(profile.coins)
	var old_scroll = scroll.scroll_vertical
	pending_art.clear()
	for child in grid.get_children(): grid.remove_child(child); child.queue_free()
	grid.columns = 2 if small or embedded else 3
	if scope == "toys":
		refresh_toys(profile)
		return
	if not app.model.cosmetic_shop.target_visible(target):
		target = "slime" if scope == "monster" else "bigmouth"
		selected = {}
		populate_targets()
	var visible_items = app.model.cosmetic_shop.items.filter(func(item):
		if not (target in item.targets): return false
		if scope == "owned" and not (item.id in owned): return false
		if target == "scene_home" and scope == "scene":
			return home_region == "all" or str(item.get("region_id", "")) == home_region
		return category == "all" or item.kind == category)
	if get_meta("sort", 0) == 1:
		visible_items.sort_custom(func(a, b):
			if a.has("token") != b.has("token"):
				return not a.has("token")
			if a.has("token"):
				return app.model.Cosmetics.ARCADE_TOKENS[a.token].cost < app.model.Cosmetics.ARCADE_TOKENS[b.token].cost
			if a.has("exchange") != b.has("exchange"):
				return not a.has("exchange")
			return a.exchange.amount < b.exchange.amount if a.has("exchange") else a.price < b.price)
	if get_meta("sort", 0) == 2: visible_items.sort_custom(func(a,b): return (a.id in owned) and not (b.id in owned))
	var formal = app.model.cosmetic_shop.outfit(profile, target)
	for item in visible_items: build_tile(item, owned, formal, visible_items.size() < grid.columns)
	if visible_items.is_empty():
		show_empty_shelf()
	refresh_fitting_controls(formal, owned)
	refresh_purchase(profile, owned)
	scroll.set_deferred("scroll_vertical", old_scroll)
	refresh_preview()
	populate_clips()

func refresh_toys(profile: Dictionary) -> void:
	var goals = app.model.camp_goals
	var owned: Array = app.model.state.camp.companion_affection.toys
	var water = app.model.HarvestWater
	for id in [water.ID] + goals.TOYS.keys():
		var is_water: bool = id == water.ID
		var item: Dictionary = {"name":"田园浇水壶", "price":water.PRICE, "description":"备战时点一块生长中的主线菜田，生长进度提前一波。"} if is_water else goals.TOYS[id].merged({"price":app.model.Economy.shop_price(goals.TOYS[id].price)}, true)
		var tile := Button.new()
		tile.name = "Product_" + id
		tile.custom_minimum_size = Vector2(150, 225 if small else 238)
		tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var highlighted: bool = selected.get("id") == id
		dress_tile(tile, highlighted)
		tile.accessibility_name = item.name
		grid.add_child(tile)
		var content := column(tile)
		content.add_theme_constant_override("separation", 6)
		content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		content.offset_left = 9
		content.offset_right = -9
		content.offset_top = 9
		content.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var stage := product_stage(content, "hat" if is_water else "color", Vector2(0, 70 if small else 80 if embedded else 98))
		stage.size_flags_vertical = Control.SIZE_FILL
		var icon: Control
		if is_water:
			icon = preload("res://scripts/garden_guard/s7_water_can_icon.gd").new()
		else:
			var toy := CompanionToy.new()
			toy.kind = id
			icon = toy
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		stage.add_child(icon)
		icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		icon.offset_top = 11
		icon.offset_bottom = -11
		var toy_name := label(content, item.name, 18)
		toy_name.add_theme_font_override("font", bold(.35))
		toy_name.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var description := label(content, item.description, 15)
		description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		description.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var price := label(content, "已拥有 · 永久" if id in owned else "%s 金币 · 永久" % app.model.Economy.format(item.price), 15)
		if is_water:
			price.text = "6,000 金币 · 单次 · 持有 %d 份" % water.stock(profile)
		if id not in owned:
			price.add_theme_color_override("font_color", Kit.COIN_INK)
		price.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if is_water:
			tile.pressed.connect(func():
				selected = {"id":water.ID, "name":item.name, "price":water.PRICE}
				clear_transaction_notice()
				refresh())
		else:tile.pressed.connect(select_toy.bind(id))
	detail.text = "仅限备战时使用。每次浇一块田，成熟后手动收获。" if selected.get("id") == water.ID else "选购主线浇水道具，或永久的陪玩玩具。"
	set_shortage_help("")
	refresh_toy_action(profile, owned)

func select_toy(id: String) -> void:
	var toy: Dictionary = app.model.camp_goals.TOYS[id]
	selected = toy.merged({"id": id, "price":app.model.Economy.shop_price(toy.price)}, true)
	clear_transaction_notice()
	refresh()

func refresh_fitting_controls(formal: Dictionary, owned: Array) -> void:
	var outfit = draft()
	var changed = outfit != formal
	if not changed:
		comparing = false
	compare_button.disabled = not changed
	compare_button.set_pressed_no_signal(comparing)
	reset_button.disabled = not changed
	for child in slots.get_children(): slots.remove_child(child); child.queue_free()
	var shown_outfit = formal if comparing else outfit
	slots.visible = not shown_outfit.is_empty()
	for slot in app.model.cosmetic_shop.slots_for(target):
		var id = shown_outfit.get(slot, "")
		if id.is_empty(): continue
		var item_data: Dictionary = app.model.cosmetic_shop.by_id[id]
		var item_name: String = item_data.name
		var btn = button(slots, "", func():
			draft().erase(slot)
			if selected.get("id") == id:
				selected = {}
				clear_transaction_notice()
			refresh())
		btn.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		btn.custom_minimum_size = Vector2(36 if embedded else 50, 36)
		btn.disabled = comparing
		# JournalSecondary reserves text padding. Fit the art separately inside
		# the raised face; the original button still owns input and tooltips.
		var icon := TextureRect.new()
		icon.name = "FittingIcon"
		icon.texture = app.cosmetic_visuals.fitting_icon(id)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon.focus_mode = Control.FOCUS_NONE
		if comparing:
			icon.self_modulate.a = 0.65
		btn.add_child(icon)
		icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		icon.offset_left = 5
		icon.offset_right = -5
		icon.offset_top = 4
		icon.offset_bottom = -7
		var reg_prefix := (str(item_data.get("region_name", "")) + " · ") if target == "scene_home" and not str(item_data.get("region_name", "")).is_empty() else ""
		btn.tooltip_text = reg_prefix + (item_name if comparing else "移除「%s」" % item_name)
		btn.accessibility_name = btn.tooltip_text
	var unowned = outfit.values().filter(func(id): return not id in owned)
	fitting_status.text = "正式搭配" if comparing or not changed else "试穿中" if unowned.is_empty() else "试穿中 · 含未购装扮"
	if small and not is_scene_target(): fitting_status.text = "桌边预览 · " + fitting_status.text
	fitting_status.tooltip_text = fitting_status.text

func refresh_purchase(profile: Dictionary, owned: Array) -> void:
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		action_button.remove_theme_color_override(state)
	action_button.add_theme_color_override("font_color", Color("fff9ed"))
	observed_exchange_stock = -1
	set_shortage_help("")
	if default_button != null:
		var formal_look: Dictionary = app.model.cosmetic_shop.outfit(profile, target)
		default_button.visible = scope != "toys" and (not is_scene_target() or target == "scene_home") and not formal_look.is_empty()
	detail.text = "选择一件装扮试穿"
	if selected.is_empty():
		action_button.visible = false
		action_button.disabled = true
		return
	action_button.visible = true
	action_button.disabled = app.save_failure or app.store.blocked
	detail.text = selected.name
	if target == "scene_home" and not str(selected.get("region_name", "")).is_empty():
		detail.text += "（%s）" % str(selected.region_name)
	if scope == "toys":
		refresh_toy_action(profile, owned)
		return
	var shop = app.model.cosmetic_shop
	var formal: Dictionary = shop.outfit(profile, target)
	var materials: Dictionary = app.model.state.camp.materials
	var slot: String = str(selected.get("slot", "skin"))
	if String(formal.get(slot, "")) == String(selected.id):
		action_button.text = "使用中"
		action_button.disabled = true
		detail.text += " · 正在使用"
		return
	if selected.id in owned:
		action_button.text = "应用装扮"
		detail.text += " · 已拥有"
		return
	action_button.text = ("兑换并应用 · " if selected.has("exchange") or selected.has("token") else "购买并应用 · ") + shop.price_text(selected)
	if action_button.text.ends_with("金币"):
		style_coin_action()
	action_button.tooltip_text = action_button.text
	if selected.has("token"):
		observed_exchange_stock = profile.get("arcade_tokens", {}).get(selected.token, 0)
		detail.text += " · 库存 %d 枚" % observed_exchange_stock
		set_shortage_help(shop.token_source(selected.token))
	elif selected.has("exchange"):
		var material: String = shop.Garden.material(selected.exchange.crop)
		observed_exchange_stock = materials.get(material, 0)
		detail.text += " · 库存 %d 份" % observed_exchange_stock
	if selected.targets.all(func(id): return id in shop.guardians and not id in profile.unlocked):
		action_button.text = "需先解锁守卫"
		action_button.disabled = true
		return
	var shortage: String = shop.cost_problem(profile, selected, materials)
	if shortage.is_empty():
		return
	action_button.disabled = true
	if selected.has("token"):
		action_button.text = "徽章不足"
	elif selected.has("exchange"):
		action_button.text = "材料不足"
	else:
		action_button.text = "金币不足"
	action_button.tooltip_text = "需要 " + shop.price_text(selected)
	detail.text += " · " + shortage
	if selected.has("exchange"):
		set_shortage_help("去小院种植%s，成熟后收获。" % shop.Garden.crop_name(selected.exchange.crop))
	elif not selected.has("token"):
		set_shortage_help(COIN_SOURCE_HINT)

## Toys are not equipment: they keep the plain unlock flow.
func refresh_toy_action(profile: Dictionary, owned: Array) -> void:
	if selected.is_empty():
		action_button.visible = false
		action_button.disabled = true
		return
	action_button.visible = true
	action_button.disabled = app.save_failure or app.store.blocked
	if selected.id in owned:
		action_button.text = "已拥有"
		action_button.disabled = true
		return
	action_button.text = "购买 · %s 金币" % app.model.Economy.format(selected.price)
	style_coin_action()
	if profile.coins < selected.price:
		action_button.disabled = true
		detail.text = "还差 %s 金币" % app.model.Economy.format(selected.price - profile.coins)
		set_shortage_help(COIN_SOURCE_HINT)

func style_coin_action() -> void:
	action_button.add_theme_color_override("font_color", Color("fff6d2"))
	for state in ["font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		action_button.add_theme_color_override(state, Color("fffbe8"))

func set_shortage_help(hint: String) -> void:
	shortage_help.tooltip_text = hint
	shortage_help.accessibility_name = hint
	shortage_help.visible = not hint.is_empty()

func populate_clips() -> void:
	if clip_picker == null: return
	clip_picker.clear()
	if is_scene_target():
		if small:
			clip_picker.hide()
			return
		var variants = {"scene_seed":{"daikon":"萝卜种子","leafy":"叶菜种子","edamame":"毛豆种子"},
			"scene_home":{"default":"完好","damaged":"受损"},
			"scene_cart":{"default":"完好","damaged":"损坏"},
			"scene_basket":{"default":"完好","damaged":"受损"}}.get(target, {})
		for variant in variants:
			clip_picker.add_item(variants[variant])
			clip_picker.set_item_metadata(clip_picker.item_count-1, variant)
			if variant == scene_variant: clip_picker.select(clip_picker.item_count-1)
		clip_picker.visible = not variants.is_empty()
		stretch_compare_buttons(not clip_picker.visible)
		clip_picker.tooltip_text = "预览物件状态"
		return
	clip_picker.show()
	stretch_compare_buttons(false)
	clip_picker.tooltip_text = "预览角色动作"
	var sprite = preview_actor_sprite()
	if not is_instance_valid(sprite) or sprite.sprite_frames == null: return
	var frames = sprite.sprite_frames
	clip_picker.add_item("动作 · 原地不动")
	clip_picker.set_item_metadata(0, STILL_ACTION)
	var names = {"idle":"待机", "walk":"小步", "move":"移动", "celebrate":"庆祝", "play":"陪玩", "wake":"醒来", "pet_start":"摸摸开始", "pet_loop":"摸摸", "pet_end":"摸摸结束", "eat":"吃东西", "held":"被提起", "land":"落地", "drowsy":"犯困", "sleep_start":"入睡", "sleep_loop":"熟睡", "attack":"攻击", "hurt":"受击", "skill":"技能", "retreat":"后退", "curl":"卷球", "curled":"蜷缩"}
	for clip in frames.get_animation_names():
		var name: String={"windup":"蓄力","interrupt":"被打断","support_windup":"技能蓄力",
			"support_cast":"施放技能","support_interrupt":"施法被打断"}.get(str(clip),names.get(str(clip),str(clip)))
		if target==app.model.Balance.SHELL_THROWER and clip=="attack":name="投掷"
		clip_picker.add_item("动作 · " + name)
		clip_picker.set_item_metadata(clip_picker.item_count - 1, str(clip))
	sync_clip_label()

## 主线商城是竖排陈列卡；小院货架矮，改成左图右文的横排卡，同屏能多看两行。
func build_tile(item: Dictionary, owned: Array, formal: Dictionary, sparse := false) -> void:
	var tile = Button.new()
	tile.name = "Product_" + item.id
	tile.custom_minimum_size = Vector2(145 if embedded else 150 if small else 175, 94 if embedded else 190)
	tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if sparse:
		# 只有一两件时保持正常卡片宽度，不把一张卡拉成整行。
		tile.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		tile.custom_minimum_size.x = 196 if embedded or small else 250
	var focused_item = selected.get("id") == item.id
	dress_tile(tile, focused_item)
	grid.add_child(tile)
	var content: BoxContainer = row(tile) if embedded else column(tile)
	content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	content.offset_left = 8 if embedded else 9
	content.offset_top = 8 if embedded else 9
	content.offset_right = -6 if embedded else -9
	content.offset_bottom = -9 if embedded else -10
	content.add_theme_constant_override("separation", 7 if embedded else 4)
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var stage := product_stage(content, str(item.get("kind", "")), Vector2(76, 0) if embedded else Vector2(0, 100))
	if item.id in RING_EFFECTS:
		var model_frames: SpriteFrames = app.cosmetic_visuals.frames(target, preview_context(), {})
		if model_frames != null and model_frames.has_animation("idle"):
			var wearer := stage_picture(stage, 17 if embedded else 20)
			set_trimmed_art(wearer, model_frames.get_frame_texture("idle", 0))
		stage_picture(stage, 4).texture = app.cosmetic_visuals.item_texture(item.id)
	else:
		set_trimmed_art(stage_picture(stage, 5 if embedded and is_scene_target() else 9), app.cosmetic_visuals.item_texture(item.id))
	var copy: VBoxContainer = column(content) if embedded else content
	if embedded:
		copy.alignment = BoxContainer.ALIGNMENT_CENTER
		copy.add_theme_constant_override("separation", 3)
		copy.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var name_label = label(copy, item.name, 16 if embedded else 17)
	name_label.add_theme_font_override("font", bold(.35))
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var is_owned: bool = item.id in owned
	var coin_price: bool = not is_owned and not item.has("exchange") and not item.has("token")
	var price_text: String = "已拥有" if is_owned else app.model.cosmetic_shop.price_text(item)
	if target == "scene_home" and not str(item.get("region_name", "")).is_empty():
		price_text = str(item.region_name) + " · " + price_text
	var price_row := row(copy)
	price_row.add_theme_constant_override("separation", 5)
	price_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if is_owned or (coin_price and not embedded):
		price_row.add_child(sign_icon("badge_check" if is_owned else "color/coin", 17))
	var price = label(price_row, price_text, 14 if embedded else 15)
	price.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	price.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if coin_price:
		price.add_theme_color_override("font_color", Kit.COIN_INK)
	elif is_owned:
		price.add_theme_color_override("font_color", Kit.LEAF_DARK)
	price.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var state_text := ""
	var shown_outfit = formal if comparing else draft()
	if shown_outfit.get(item.slot) == item.id:
		state_text = "已搭配" if formal.get(item.slot) == item.id else "试穿中"
		var pill := state_pill(state_text, "pill_leaf" if state_text == "已搭配" else "pill_wheat")
		if embedded:
			copy.add_child(pill)
		else:
			pill.position = Vector2(4, 4)
			stage.add_child(pill)
	tile.accessibility_name = "%s，%s%s" % [item.name, price_text, "，" + state_text if not state_text.is_empty() else ""]
	tile.pressed.connect(func():
		selected = item
		comparing = false
		clear_transaction_notice()
		draft()[item.slot] = item.id
		refresh())

func show_empty_shelf() -> void:
	grid.columns = 1
	var note := column(grid)
	note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	note.add_theme_constant_override("separation", 8)
	var gap := Control.new()
	gap.custom_minimum_size.y = 24 if embedded or small else 96
	note.add_child(gap)
	var hanger := sign_icon("color/shirt", 56)
	hanger.modulate = Color(1, 1, 1, .55)
	note.add_child(hanger)
	var words := label(note, "没有符合筛选条件的装扮", 17)
	words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	words.add_theme_color_override("font_color", Kit.INK_SOFT)

func bold(weight: float) -> Font:
	return Kit.font(app.ui_theme.default_font, weight)

func sign_icon(id: String, px: int) -> TextureRect:
	var icon := TextureRect.new()
	icon.texture = Journal.texture(id)
	icon.custom_minimum_size = Vector2(px, px)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return icon

func product_stage(parent: Node, kind: String, extent: Vector2) -> Panel:
	if not stage_styles.has(kind):
		var tint: Color = STAGE_TINTS.get(kind, STAGE_DEFAULT)
		var cloth := StyleBoxFlat.new()
		cloth.bg_color = tint
		cloth.border_color = tint.darkened(.13)
		cloth.set_border_width_all(1)
		cloth.set_corner_radius_all(9)
		stage_styles[kind] = cloth
	var stage := Panel.new()
	stage.name = "Stage"
	stage.custom_minimum_size = extent
	stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_theme_stylebox_override("panel", stage_styles[kind])
	stage.draw.connect(draw_stage_floor.bind(stage))
	parent.add_child(stage)
	return stage

## 展台中间一圈柔光加一道落影，让小图标有落脚点。
func draw_stage_floor(stage: Panel) -> void:
	var extent := stage.size
	var glow := minf(extent.x, extent.y) * .46
	stage.draw_circle(extent * .5, glow, Color(1.0, .99, .94, .30), true, -1, true)
	stage.draw_set_transform(Vector2(extent.x * .5, extent.y - 11.0), 0.0, Vector2(1.0, .17))
	stage.draw_circle(Vector2.ZERO, glow * .92, Color(.36, .24, .13, .13), true, -1, true)
	stage.draw_set_transform(Vector2.ZERO)

func stage_picture(stage: Panel, inset: int) -> TextureRect:
	var picture := TextureRect.new()
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(picture)
	picture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	picture.offset_left = inset
	picture.offset_top = inset
	picture.offset_right = -inset
	picture.offset_bottom = -inset
	return picture

## 先按原图显示，再在随后几帧换成裁掉透明边的版本；裁好的图由装扮库缓存。
func set_trimmed_art(picture: TextureRect, source: Texture2D) -> void:
	picture.texture = source
	if source == null:
		return
	var ready_icons: Dictionary = app.cosmetic_visuals.fitting_icons
	if ready_icons.has(source):
		picture.texture = ready_icons[source]
	else:
		pending_art.append([picture, source])

func trim_pending_art() -> void:
	var started := Time.get_ticks_usec()
	while not pending_art.is_empty():
		var job: Array = pending_art.pop_front()
		if is_instance_valid(job[0]):
			job[0].texture = app.cosmetic_visuals.trimmed_icon(job[1])
		if Time.get_ticks_usec() - started > TRIM_BUDGET_USEC:
			return

func state_pill(text: String, skin: String) -> Label:
	var pill := Label.new()
	pill.name = "StatePill"
	pill.text = text
	pill.add_theme_font_size_override("font_size", 12 + (2 if app.model.state.settings.large_text else 0))
	pill.add_theme_color_override("font_color", Kit.INK)
	pill.add_theme_stylebox_override("normal", Journal.style(skin))
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	return pill

func stretch_compare_buttons(alone: bool) -> void:
	for control in [compare_button, reset_button]:
		control.size_flags_horizontal = Control.SIZE_EXPAND_FILL if embedded or alone else Control.SIZE_SHRINK_BEGIN

## 商城面板顶上的小摊布棚，画在面板边缘的留白里，不占排版高度。
func draw_awning(canvas: Control) -> void:
	var depth := 11.0 if embedded or small else 14.0
	var left := 15.0
	var width := canvas.size.x - left * 2.0
	if width < 120.0:
		return
	var count := maxi(5, roundi(width / 30.0))
	if count % 2 == 0:
		count += 1
	var step := width / count
	var top := 3.0
	var fold := top + depth * .42
	for i in range(count):
		var center := Vector2(left + step * (i + .5), fold)
		var hem := PackedVector2Array()
		for k in range(11):
			var angle := PI * k / 10.0
			hem.append(center + Vector2(cos(angle) * step * .5, sin(angle) * depth * .58))
		var cloth := PackedVector2Array([Vector2(center.x - step * .5, top), Vector2(center.x + step * .5, top)])
		cloth.append_array(hem)
		canvas.draw_colored_polygon(cloth, Color("bad294") if i % 2 == 0 else Color("fffaf0"))
		canvas.draw_polyline(hem, Color("a8845b"), 1.2, true)
	canvas.draw_line(Vector2(left - 2.0, top), Vector2(left + width + 2.0, top), Color("9a7650"), 2.6, true)

## 试衣间：木地板、一块圆毯和一串小旗，角色不再悬在空白底板上。
func draw_fitting_room(canvas: Panel) -> void:
	var extent := canvas.size
	var ratio := .66 if embedded else 1.0
	var middle := extent * .5
	var floor_top := roundf(middle.y + 40.0 * ratio)
	if floor_top < extent.y - 12.0:
		var boards := StyleBoxFlat.new()
		boards.bg_color = Color("e6cfa4")
		boards.border_color = Color("c9a979")
		boards.border_width_top = 2
		boards.corner_radius_bottom_left = 11
		boards.corner_radius_bottom_right = 11
		canvas.draw_style_box(boards, Rect2(2, floor_top, extent.x - 4, extent.y - floor_top - 2))
		for i in range(1, 5):
			var seam := floor_top + (extent.y - floor_top) * pow(i / 5.0, 1.35)
			canvas.draw_line(Vector2(6, seam), Vector2(extent.x - 6, seam), Color("cfb183", .55), 1.0, true)
	if not is_scene_target():
		var rug := minf(106.0 * ratio, extent.x * .43)
		canvas.draw_set_transform(Vector2(middle.x, middle.y + 90.0 * ratio), 0.0, Vector2(1.0, .25))
		canvas.draw_circle(Vector2.ZERO, rug, Color("8aa86d"), true, -1, true)
		canvas.draw_circle(Vector2.ZERO, rug * .94, Color("c4d9a6"), true, -1, true)
		canvas.draw_circle(Vector2.ZERO, rug * .74, Color("f4edd2"), true, -1, true)
		canvas.draw_circle(Vector2.ZERO, rug * .68, Color("d6e5bd"), true, -1, true)
		canvas.draw_set_transform(Vector2.ZERO)
	var flags := 5 if embedded else 7
	var cord := PackedVector2Array()
	for i in range(25):
		var along := i / 24.0
		cord.append(Vector2(lerpf(4.0, extent.x - 4.0, along), 9.0 + 17.0 * ratio * 4.0 * along * (1.0 - along)))
	canvas.draw_polyline(cord, Color("9a7650"), 1.4, true)
	for i in range(flags):
		var at := (i + .5) / flags
		var knot := Vector2(lerpf(4.0, extent.x - 4.0, at), 9.0 + 17.0 * ratio * 4.0 * at * (1.0 - at))
		var half := 9.5 * ratio + 1.0
		var flag := PackedVector2Array([knot + Vector2(-half, 0), knot + Vector2(half, 0), knot + Vector2(0, half * 2.0)])
		canvas.draw_colored_polygon(flag, BUNTING[i % BUNTING.size()])
		flag.append(flag[0])
		canvas.draw_polyline(flag, Color("9a7650"), 1.2, true)

func preview_context() -> String:
	return "life" if target in app.model.cosmetic_shop.guardians else "battle"

func preview_actor_sprite() -> AnimatedSprite2D:
	if is_scene_target() or scope == "toys": return null
	return app.desktop_view.sprite if small else preview_sprite

func is_scene_target() -> bool:
	return app.model.cosmetic_shop.scene_targets.has(target)

func make_scene_preview(parent: Node) -> TextureRect:
	var image = TextureRect.new()
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	image.hide()
	parent.add_child(image)
	return image

func refresh_preview() -> void:
	var scene = is_scene_target()
	if is_instance_valid(fitting_backdrop):
		fitting_backdrop.queue_redraw()
	var live: bool = small
	if not live:
		scene_preview.visible = scene
		preview_sprite.visible = not scene
	if scene:
		clear_preview_motion()
		preview_action = STILL_ACTION
		if live and not previously_previewed_scene:
			app.desktop_view.layout_key = ""
			app.desktop_view.refresh()
		previously_previewed_scene = true
		preview_actor_key = ""
		if live: return
		preview_sprite.pause()
		var loadout = app.model.cosmetic_shop.outfit(app.model.state.profile, target) if comparing else draft()
		if target == "scene_home":
			var preview_region := str(selected.get("region_id", ""))
			if preview_region.is_empty():
				preview_region = home_region if home_region != "all" else LandmarkHomes.resolve_region_id(app.model, app.model.state.battle)
			if preview_region.is_empty():
				preview_region = "region-01"
			var hid := str(loadout.get(preview_region, ""))
			scene_preview.texture = app.cosmetic_visuals.home_preview_texture(preview_region, hid)
			scene_preview.modulate = app.cosmetic_visuals.scene_tint(hid if not hid.is_empty() else "s74_landmark_home_", scene_variant == "damaged")
			return
		var id: String = loadout.get("skin", "")
		if target == "scene_basket" and id.is_empty():
			var snow := LandmarkHomes.resolve_region_id(app.model, app.model.state.battle) == "region-05"
			var basket: Texture2D = app.art.texture(BasketTerminal.base_alias(snow, false))
			if basket != null:
				scene_preview.texture = basket
				scene_preview.modulate = BasketTerminal.basket_tint(scene_variant == "damaged")
				return
		var variant = "daikon" if target == "scene_seed" and scene_variant == "default" else scene_variant
		scene_preview.texture = app.cosmetic_visuals.garden_scene_texture(target, id, variant) if embedded else app.cosmetic_visuals.scene_texture(target, id, variant)
		scene_preview.modulate = app.cosmetic_visuals.scene_tint(id, variant == "damaged")
		return
	previously_previewed_scene = false
	var sprite = preview_actor_sprite()
	if not is_instance_valid(sprite): return
	var sprite_changed: bool = live_preview_sprite_id != sprite.get_instance_id()
	live_preview_sprite_id = sprite.get_instance_id()
	var context = preview_context()
	var outfit = app.model.cosmetic_shop.outfit(app.model.state.profile, target) if comparing else draft()
	var actor_changed: bool = preview_actor_key != target + "/" + context
	var old_frames: SpriteFrames = sprite.sprite_frames
	if actor_changed or sprite_changed:
		clear_preview_motion()
		preview_actor_key = target + "/" + context
		preview_action = STILL_ACTION
		sprite.sprite_frames = app.cosmetic_visuals.frames(target, context, outfit)
	var factor = 1.32 if embedded else 2.0
	if small:
		factor = 0.9 if app.model.state.mode == "garden" else 1.0
	else:
		sprite.position = preview_area.size * 0.5
	sprite.flip_h = false
	if target in app.model.Balance.SUPPORT_ENEMIES:factor*=128.0/192.0
	sprite.scale = Vector2.ONE * factor * (app.art.life_render_scale(target) if context == "life" else 1.0)
	app.cosmetic_visuals.apply(sprite, target, context, outfit, app.model.state.settings.reduced_motion)
	if preview_action != STILL_ACTION and not sprite.sprite_frames.has_animation(preview_action):
		preview_action = STILL_ACTION
	if actor_changed or sprite_changed or preview_action == STILL_ACTION:
		play_preview_action(sprite)
	elif sprite.sprite_frames != old_frames:
		# Keep the try-on's current frame, progress and play/pause state.
		sprite.speed_scale = preview_speed(sprite.sprite_frames, preview_action)

func random_action() -> void:
	var sprite = preview_actor_sprite()
	if not is_instance_valid(sprite) or sprite.sprite_frames == null: return
	var pool = ["walk", "celebrate", "play", "wake", "pet_start"] if preview_context() == "life" else ["move", "attack", "curl"]
	if target in app.model.Balance.SUPPORT_ENEMIES:pool.append("support_windup")
	pool = pool.filter(func(clip): return sprite.sprite_frames.has_animation(clip) and clip != preview_action)
	if not pool.is_empty(): show_action(pool.pick_random())

func show_action(clip: String) -> void:
	if not active: return
	var sprite = preview_actor_sprite()
	if not is_instance_valid(sprite) or sprite.sprite_frames == null: return
	if clip != STILL_ACTION and not sprite.sprite_frames.has_animation(clip): return
	# Re-selecting a running clip must not make its opening frame stutter.
	if clip != STILL_ACTION and clip == preview_action and sprite == motion_sprite: return
	preview_action = clip
	play_preview_action(sprite)
	sync_clip_label()

func preview_speed(frames: SpriteFrames, clip: String) -> float:
	var units := 0.0
	for i in frames.get_frame_count(clip):
		units += frames.get_frame_duration(clip, i)
	var source_seconds := units / maxf(0.001, frames.get_animation_speed(clip))
	var target_seconds: float = PREVIEW_SECONDS.get(clip, 1.0)
	return clampf(source_seconds / target_seconds, 0.001, 1.0)

func clear_preview_motion() -> void:
	# The small shop borrows the live pet sprite. Never leave it with a timer,
	# custom speed or callback after leaving the actor tab or closing the shop.
	if is_instance_valid(motion_sprite):
		if motion_sprite.animation_finished.is_connected(preview_cycle_done):
			motion_sprite.animation_finished.disconnect(preview_cycle_done)
		if motion_sprite.animation_looped.is_connected(preview_cycle_done):
			motion_sprite.animation_looped.disconnect(preview_cycle_done)
		motion_sprite.pause()
		motion_sprite.speed_scale = 1.0
	motion_sprite = null
	preview_cycles_left = 0
	preview_hold = 0.0

func play_preview_action(sprite: AnimatedSprite2D) -> void:
	clear_preview_motion()
	if preview_action == STILL_ACTION:
		sprite.pause()
		sprite.speed_scale = 1.0
		sprite.animation = &"idle"
	else:
		motion_sprite = sprite
		preview_cycles_left = 1
		if sprite.sprite_frames.get_animation_loop(preview_action) and preview_action in ["walk", "walk_no_ball", "move"] and not app.model.state.settings.reduced_motion:
			preview_cycles_left = 2
		# A try-on can replace SpriteFrames without replacing the node.
		sprite.animation_finished.connect(preview_cycle_done)
		sprite.animation_looped.connect(preview_cycle_done)
		sprite.speed_scale = preview_speed(sprite.sprite_frames, preview_action)
		sprite.play(preview_action)
	sprite.set_frame_and_progress(0, 0.0)

func preview_cycle_done() -> void:
	if not active or preview_cycles_left <= 0 or not is_instance_valid(motion_sprite): return
	if motion_sprite != preview_actor_sprite() or motion_sprite.animation != preview_action: return
	preview_cycles_left -= 1
	if preview_cycles_left > 0 and not app.model.state.settings.reduced_motion: return
	preview_cycles_left = 0
	motion_sprite.pause()
	preview_hold = PREVIEW_SETTLE

func sync_clip_label() -> void:
	if clip_picker == null: return
	for i in range(clip_picker.item_count):
		if clip_picker.get_item_metadata(i) == preview_action: clip_picker.select(i); return

func _process(delta: float) -> void:
	if not active: return
	trim_pending_art()
	if preview_hold > 0.0:
		preview_hold = maxf(0.0, preview_hold - minf(delta, 0.05))
		if preview_hold == 0.0:
			show_action(STILL_ACTION)
	if observed_exchange_stock >= 0:
		var profile: Dictionary = app.model.state.profile
		var stock: int
		if selected.has("token"):
			stock = profile.arcade_tokens.get(selected.token, 0)
		else:
			stock = app.model.state.camp.materials.get(app.model.Garden.material(selected.exchange.crop), 0)
		if stock != observed_exchange_stock:
			refresh_purchase(profile, profile.cosmetics.owned)
	if small:
		var live_sprite = preview_actor_sprite()
		if is_instance_valid(live_sprite) and live_sprite.get_instance_id() != live_preview_sprite_id:
			refresh_preview()
			populate_clips()

func show_transaction_notice(message: String) -> void:
	transaction_notice = message
	if embedded:
		detail.tooltip_text = message
	app.notify(message)

func clear_transaction_notice() -> void:
	if not transaction_notice.is_empty() and app.toast.text == transaction_notice:
		app.clear_notice()
	transaction_notice = ""

func persist(message: String) -> bool:
	if app.preview: show_transaction_notice(message); return true
	var snapshot = app.model.state.duplicate(true)
	if not app.store.save(snapshot):
		app.save_failure = true
		app.paused = true
		show_transaction_notice("保存失败，请先在提示界面重试保存（本次操作尚未生效）。")
		app.if_storage_error()
		return false
	app.model.state.save_sequence = maxi(app.model.state.save_sequence, snapshot.save_sequence)
	show_transaction_notice(message)
	return true

func buy_selected() -> void:
	if selected.is_empty() or app.save_failure or app.store.blocked: return
	if not app.flush_save(): show_transaction_notice("保存尚未完成，请先处理保存问题。"); return
	var problem: String
	if scope == "toys":
		problem = app.model.HarvestWater.buy(app.model) if selected.id == app.model.HarvestWater.ID else app.model.camp_goals.buy_toy(selected.id)
	else:
		problem = app.model.buy_cosmetic(selected.id)
	if not problem.is_empty(): show_transaction_notice(problem); return
	show_transaction_notice(("已兑换 " if selected.has("exchange") or selected.has("token") else "已购买 ") + selected.name)
	if selected.id == app.model.HarvestWater.ID:
		selected = {} # A double-click cannot buy a second consumable.
	refresh()

## One button for the whole flow: buy-and-wear, wear, or nothing when the item
## is already on. The dressing room keeps its preview, but never saves on its own.
func primary_action() -> void:
	if selected.is_empty() or app.save_failure or app.store.blocked:
		return
	if scope == "toys":
		buy_selected()
		return
	var owned: Array = app.model.state.profile.cosmetics.owned
	if selected.id in owned:
		apply_current()
	else:
		buy_and_apply()

## Only owned pieces (plus the one being bought) ever reach the saved outfit;
## anything else on the mannequin stays a preview.
func _outfit_for_apply() -> Dictionary:
	var owned: Array = app.model.state.profile.cosmetics.owned
	var formal: Dictionary = app.model.cosmetic_shop.outfit(app.model.state.profile, target)
	# Region filters do not clear the trial mannequin. Confirming one granary
	# must not change another region, even when its trial was already owned.
	if target == "scene_home":
		formal[selected.slot] = selected.id
		return formal
	var result: Dictionary = {}
	for slot in app.model.cosmetic_shop.slots_for(target):
		var id := String(draft().get(slot, ""))
		if id.is_empty():
			continue
		if id in owned or id == selected.id:
			result[slot] = id
		elif formal.has(slot):
			# An unrelated unpaid preview does not mean "take off the old item".
			result[slot] = formal[slot]
	return result

func refresh_live_scene() -> void:
	if is_instance_valid(app.main_view):
		app.main_view.refresh()
	if embedded and is_instance_valid(app.desktop_view):
		app.desktop_view.refresh()

func buy_and_apply() -> void:
	if app.save_failure or app.store.blocked:
		return
	if not app.flush_save():
		show_transaction_notice("保存尚未完成，请先处理保存问题。")
		return
	var outfit := _outfit_for_apply()
	var problem: String = app.model.buy_and_equip_cosmetic(selected.id, target, outfit)
	if not problem.is_empty():
		show_transaction_notice(problem)
		refresh()
		return
	drafts.erase(target)
	show_transaction_notice(("已兑换并换上 " if selected.has("exchange") or selected.has("token") else "已购买并换上 ") + selected.name)
	refresh_live_scene()
	refresh()

func apply_current() -> void:
	if app.save_failure or app.store.blocked:
		return
	if not app.flush_save():
		show_transaction_notice("保存尚未完成，请先处理保存问题。")
		return
	var problem: String = app.model.cosmetic_shop.apply_outfit(app.model.state.profile, target, _outfit_for_apply())
	if not problem.is_empty():
		show_transaction_notice(problem)
		return
	if not persist("已换上 " + selected.name):
		return
	drafts.erase(target)
	refresh_live_scene()
	refresh()

func restore_default() -> void:
	if app.save_failure or app.store.blocked:
		return
	if not app.flush_save():
		show_transaction_notice("保存尚未完成，请先处理保存问题。")
		return
	var next_outfit: Dictionary = {}
	if target == "scene_home":
		var reg := str(selected.get("region_id", ""))
		if reg.is_empty() and home_region != "all":
			reg = home_region
		if not reg.is_empty():
			next_outfit = app.model.cosmetic_shop.outfit(app.model.state.profile, target)
			next_outfit.erase(reg)
	var problem: String = app.model.cosmetic_shop.apply_outfit(app.model.state.profile, target, next_outfit)
	if not problem.is_empty():
		show_transaction_notice(problem)
		return
	if not persist("已恢复默认外观"):
		return
	drafts.erase(target)
	refresh_live_scene()
	refresh()

func apply_outfit() -> void:
	if app.save_failure or app.store.blocked: return
	if not app.flush_save(): show_transaction_notice("请先处理保存问题。"); return
	var problem = app.model.cosmetic_shop.apply_outfit(app.model.state.profile, target, draft())
	if not problem.is_empty(): show_transaction_notice(problem); return
	if not persist("搭配已保存"): return
	refresh_live_scene()
	refresh()

func reset_preview() -> void:
	drafts[target] = app.model.cosmetic_shop.outfit(app.model.state.profile, target)
	selected = {}
	comparing = false
	clear_transaction_notice()
	refresh()

func _input(event: InputEvent) -> void:
	if active and not embedded and event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		app.close_modal()

func restore_live_view() -> void:
	active = false
	clear_preview_motion()
	preview_action = STILL_ACTION
	# Closing the shop drops every unconfirmed try-on; only the saved outfit
	# survives, so the battlefield can never inherit a preview.
	drafts.clear()
	clear_transaction_notice()
	if app.shop_view == self: app.shop_view = null
	if small and is_instance_valid(app.desktop_view):
		app.desktop_view.layout_key = ""
		app.desktop_view.refresh()
