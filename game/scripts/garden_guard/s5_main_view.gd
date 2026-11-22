extends Control
const GroundArt=preload("res://scripts/garden_guard/s5_ground_art.gd")
const RouteSurface=preload("res://scripts/garden_guard/s5_route_surface.gd")
const Actor=preload("res://scripts/garden_guard/actor_view.gd")
const GoalHealth=preload("res://scripts/garden_guard/s5_goal_health.gd")
const MAP_ORIGIN=Vector2(12,90)
const SIDEBAR_WIDTH := 266
const SIDEBAR_GAP := 8
const GRANARY_SCALE := 1.5
const ENTRY_FADE_TIME := .45
const GUARD_ANIMATION_PACE={
	"bigmouth":.58,"healer":.62,"longneck":.60,"fog":.64,
	"mushroom":.58,"bell":.60,"deepseek":.50,"claude":.50
}
const GUARD_FOOT={"bigmouth":62,"healer":61,"longneck":61,"fog":47,"mushroom":52,"bell":52,"deepseek":48,"claude":48}
const CROP_ART={"daikon":"crop_daikon","leafy":"crop_leafy","edamame":"crop_edamame"}
class RecruitButton extends Button:
	var actor_id=""
	var owner_view: Control
	func _get_drag_data(_position: Vector2) -> Variant:
		if disabled or not owner_view.select_recruit(actor_id):return null
		# Both click-to-place and held dragging use the same mouse-following art.
		var preview=Control.new();preview.mouse_filter=Control.MOUSE_FILTER_IGNORE
		set_drag_preview(preview)
		return {"actor":actor_id}
class Board extends Control:
	var owner_view: Control
	func _get_tooltip(point: Vector2) -> String:
		return "路线设施" if owner_view.facility_socket_at(point)>=0 else ""
	func _can_drop_data(p: Vector2, data: Variant) -> bool:
		return data is Dictionary and data.has("actor") and owner_view.selected==data.actor and owner_view.selected_guard_id<0 and owner_view.nearest_pad(p)>=0 and owner_view.app.model.placement_error(data.actor,owner_view.nearest_pad(p)).is_empty()
	func _drop_data(p: Vector2, data: Variant) -> void:owner_view.drop_actor(data.actor,owner_view.nearest_pad(p))
var app: Node
var nodes={}
var board: Control
var actor_layer: Node2D
var stage: Control
var hud: Label
var hint: Label
var start: Button
var speed_button: Button
var food_label: Label
var coin_label: Label
var forecast: Button
var route_surface: Node2D
var editor_return: Button
var selected=""
var guard_info: Label
var selected_guard_id=-1
var selected_pad=-1
var dragging=false
var route_key=""
var controls: Control
var plot_buttons=[]
var farm_progress: Label
var plot_styles: Dictionary
var tool_buttons=[]
var elapsed=0.0
var entry_wave_key := ""
var entry_lanes := PackedInt32Array()
var entry_light_time := 0.0
var entry_fade := 0.0
var effects=[]
var goal_health: Dictionary={}
var health_battle: Dictionary={}
var road_samples=[]
var route_directions: Array[Vector3]=[]
var ground_details: Array[Vector3]=[]
var wetland_points: Array[Vector2]=[]
var sample_map := ""
var sample_route: Dictionary={}
var guard_buttons=[]
var recruit_preview: Control
var recruit_sprite: AnimatedSprite2D
var recruit_pointer := Vector2.ZERO
var preview_actor := ""
func setup(controller: Node) -> void:app=controller;set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);rebuild()
func rebuild() -> void:
	for child in get_children():remove_child(child);child.queue_free()
	nodes={};plot_buttons=[];tool_buttons=[];guard_buttons=[]
	preview_actor=""
	recruit_pointer=get_local_mouse_position()
	sample_route={}
	sample_map=""
	entry_wave_key=""
	entry_lanes.clear()
	entry_fade=0.0
	route_surface=RouteSurface.new()
	route_surface.position=MAP_ORIGIN
	route_surface.show_behind_parent=true
	add_child(route_surface)
	hud=app.label(self,"",Vector2(18,14),23)
	hud.size.x=634
	hud.clip_text=true
	var shop_button: Button=app.button(self,"装扮商城",Rect2(664,12,120,44),app.open_shop,"supply_satchel")
	shop_button.name="CosmeticShopButton"
	shop_button.add_theme_constant_override("icon_max_width",18)
	app.button(self,"天赋树",Rect2(790,12,90,44),app.s4_menu.talents)
	app.button(self,"小院",Rect2(886,12,82,44),func():app.switch_mode("garden"),"s5_mode_garden")
	app.button(self,"桌宠",Rect2(974,12,82,44),func():app.switch_mode("pet"),"s5_mode_pet")
	var arcade_button: Button=app.button(self,"小游戏",Rect2(1062,12,94,44),app.s4_menu.play_menu,"s5_camp_ball")
	arcade_button.name="ArcadeMenuButton"
	arcade_button.add_theme_constant_override("icon_max_width",16)
	arcade_button.add_theme_constant_override("h_separation",2)
	var settings: Button=app.button(self,"",Rect2(1162,12,44,44),app.open_settings,"settings_button")
	settings.icon_alignment=HORIZONTAL_ALIGNMENT_CENTER
	settings.tooltip_text="设置"
	var help: Button=app.button(self,"?",Rect2(1212,12,44,44),app.s4_menu.guide)
	help.name="MainHelpButton"
	help.tooltip_text="帮助 · 操作说明与成就"
	if not app.editor_test_backup.is_empty():
		arcade_button.disabled=true
		arcade_button.tooltip_text="结束关卡验证后可打开小游戏"
	board=Board.new();board.owner_view=self;board.position=MAP_ORIGIN;board.size=Vector2(960,540);board.mouse_filter=Control.MOUSE_FILTER_STOP;add_child(board);board.gui_input.connect(board_input)
	actor_layer=Node2D.new()
	actor_layer.y_sort_enabled=true
	board.add_child(actor_layer)
	stage=board
	controls=Control.new();controls.mouse_filter=Control.MOUSE_FILTER_IGNORE;add_child(controls)
	build_sidebar()
	start=app.button(controls,"开始守护",Rect2(1010,641,246,50),app.start_or_resume,"play_button")
	speed_button=app.button(controls,"",Rect2(900,641,100,50),app.cycle_speed)
	for i in range(2):
		var slot=i;tool_buttons.append(app.button(controls,"",Rect2(12+188*i,641,178,50),func():
			if app.model.is_s5():app.use_tool_slot(slot)
			else:app.s4_menu.command_targets(["whistle_focus","radish_aid"][slot])))
	app.button(controls,"主动技能",Rect2(388,641,150,50),app.s4_menu.tools)
	hint=app.label(self,"",Vector2(550,644),14);hint.size=Vector2(335,48);hint.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	guard_info=app.label(self,"",Vector2(550,642),14);guard_info.size=Vector2(335,50);guard_info.hide()
	editor_return=app.button(controls,"结束验证 · 返回地图编辑器",Rect2(550,641,335,50),func():app.open_editor(app.editor_current_id));editor_return.visible=not app.editor_test_backup.is_empty();hint.visible=not editor_return.visible
	recruit_preview=Control.new()
	recruit_preview.name="RecruitPreview"
	recruit_preview.size=Vector2(96,96)
	recruit_preview.mouse_filter=Control.MOUSE_FILTER_IGNORE
	recruit_preview.modulate.a=.88
	recruit_preview.z_index=100
	recruit_preview.hide()
	add_child(recruit_preview)
	recruit_sprite=AnimatedSprite2D.new()
	recruit_sprite.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	recruit_preview.add_child(recruit_sprite)
	refresh()
func select_recruit(actor: String) -> bool:
	if app.model.state.battle.phase!="prep":
		app.notify("战斗中点击场上伙伴查看范围；过波后可布阵")
		return false
	selected=actor;selected_guard_id=-1;selected_pad=-1
	refresh()
	return true

func update_recruit_preview() -> void:
	if not is_instance_valid(recruit_preview):return
	var carrying := not selected.is_empty() and selected!="seal" and selected_guard_id<0
	if carrying and app.model.state.battle.phase!="prep":
		cancel_drag()
		carrying=false
	recruit_preview.visible=carrying and is_visible_in_tree() and not app.small_mode() and not app.modal_open and app.aim_tool.is_empty()
	if not recruit_preview.visible:return
	if preview_actor!=selected:
		recruit_sprite.sprite_frames=app.art.life_frames(selected)
		recruit_sprite.scale=Vector2.ONE*.75*app.art.life_render_scale(selected)
		recruit_sprite.play("held")
		preview_actor=selected
	recruit_sprite.speed_scale=0.0 if app.model.state.settings.reduced_motion else 1.0
	recruit_sprite.position=recruit_preview.size*.5
	recruit_preview.position=recruit_pointer-recruit_preview.size*.5+Vector2(22,-16)

func guard_combat_description(actor: String, stats: Dictionary) -> String:
	if app.model.state.battle.is_empty() or app.model.is_balance_v2():
		var m=app.model;var form=m.state.battle.get("form","")
		var effect=""
		match actor:
			"bigmouth":effect="阻挡最多%d名地上敌人，溢出者继续前进。接战且生命低于60%%时减伤30%%、持续2秒，冷却8秒。" % stats.block
			"healer":effect="治疗范围内生命比例最低的伙伴；目标低于35%生命时额外回复3，急救冷却5秒。无伤员不耗冷却，不复活。"
			"longneck":effect="优先点杀预计最早抵达出口的敌人；每第4次有效攻击额外4伤害，本次%d→%d，跨波保留计数。" % [stats.damage,stats.damage+4]
			"fog":effect="范围内最多6名地上敌人常驻减速%d%%；至少3名时触发浓雾，使最多4名减速40%%、持续2秒，冷却8秒。减速取最强值。" % roundi(stats.slow*100)
			"mushroom":effect="主目标%d物理伤害；爆心%d像素内最近%d名次目标各%d伤害。主目标始终受击。" % [stats.damage,stats.splash_radius,stats.max_targets-1,roundi(stats.damage*.7)]
			"bell":effect="每3秒给最多%d名其他伙伴普通攻击／治疗间隔缩短%d%%，持续%.1f秒；至少2名可受益伙伴才触发，不加速技能。" % [stats.max_targets,roundi((1.0-stats.interval_multiplier)*100),stats.buff_ticks*.05]
			"deepseek":effect="每7秒推退同一路最多3名未被阻挡的地上敌人%d像素，精英减半；优先救急出口前的目标。" % stats.push
			"claude":effect="路面结界存在5秒，地上敌人进入64像素内触发：最多3名减速30%%、持续2秒；附近112像素内最近2名伙伴各得%d盾。护盾6秒到期、总上限10；结界触发或到期后冷却6秒。" % stats.seal_shield
		var form_spec=m.lookup(m.rules.forms,form)
		if form_spec.get("actor")==actor:effect=m.Balance.effect(m,form)
		return ("治疗%d / 次" % stats.heal if actor=="healer" else "无直接攻击" if actor=="bell" else "%s伤害%d / 次" % ["物理" if stats.damage_type=="physical" else "术式",stats.damage])+"\n"+effect
	var description=""
	var form: String=app.model.state.battle.get("form","")
	match actor:
		"bigmouth":description="近战攻击范围内的一名敌人，优先迎击正在接战的敌人。"
		"healer":description="不攻击；每次为范围内生命比例最低的守卫回复%d点生命。" % stats.heal
		"longneck":description="远程点射一名敌人，优先攻击接近终点的目标。"
		"fog":description="单体攻击，同时使范围内地上敌人减速%d%%。" % int(round(stats.slow*100))
		"mushroom":description="投掷蘑菇，对目标周围%d像素内最多%d名敌人各造成一次伤害。" % [stats.splash_radius,stats.max_targets]
		"bell":description="不攻击；周期性为范围内伙伴补充护盾。" if form=="bell_calm" else "不攻击；周期性为范围内最多%d名攻击伙伴缩短攻击间隔。" % stats.max_targets
		"deepseek":description="远程单体攻击；自动在目标附近留下减速潮池。" if form=="deepseek_pool" else "远程单体攻击；自动施放潮汐，将目标同路附近的敌人后推。"
		"claude":description="远程单体攻击；在指定道路位置布置结界，敌人进入时触发减速"+("。" if form=="claude_trap" else "，并为附近守卫提供护盾。")
	return "伤害%d / 次\n%s" % [stats.get("damage",0),description]

func cancel_drag() -> void:
	selected="";selected_guard_id=-1;dragging=false;selected_pad=-1
	if is_instance_valid(recruit_preview):recruit_preview.hide()
	if is_instance_valid(guard_info):guard_info.hide();hint.visible=not editor_return.visible
	queue_redraw()

func guard_at(point: Vector2) -> Dictionary:
	var m=app.model
	var pad=nearest_pad(point)
	for guard in m.state.battle.guardians:
		if guard.hp>0 and guard.pad==pad:return guard
	for guard in m.state.battle.guardians:
		var offset=point-m.pad_position(guard.pad)
		if guard.hp>0 and absf(offset.x)<33 and offset.y>=-75 and offset.y<6:return guard
	return {}

func _input(event: InputEvent) -> void:
	if event is InputEventMouse:
		recruit_pointer=get_global_transform_with_canvas().affine_inverse()*event.position
		update_recruit_preview()
	if visible and not app.small_mode() and not app.modal_open and not selected.is_empty() and selected!="seal" and selected_guard_id<0:
		if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_RIGHT:
			cancel_drag();refresh();get_viewport().set_input_as_handled();return
	if visible and not app.small_mode() and not app.modal_open and selected_guard_id>=0 and selected!="seal":
		if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
			var point=board.get_global_transform_with_canvas().affine_inverse()*event.position
			if not Rect2(Vector2.ZERO,board.size).has_point(point):
				cancel_drag()

func nearest_pad(p: Vector2) -> int:
	var result=-1;var distance=34.0
	for i in range(app.model.map_data().pads.size()):
		var d=p.distance_to(app.model.pad_position(i))
		if d<distance:distance=d;result=i
	return result
func facility_socket_at(point: Vector2) -> int:
	var m=app.model
	if not m.is_s5():return -1
	var slot := -1
	var best := 23.0 * 23.0
	for lane in range(m.map_data().paths.size()):
		var distance := point.distance_squared_to(m.facility_position(lane))
		if distance < best:
			best=distance
			slot=lane
	return slot
func drop_actor(actor: String, pad: int) -> void:
	if selected_guard_id>=0:
		if app.model.swap_guardian(selected_guard_id,pad):cancel_drag();app.commit("守位已调整 · 保留伤势与技能计数")
		else:app.notify("准备期可调整守位；战斗中守位固定")
		return
	if app.model.place(actor,pad):
		var guard_id: int=app.model.state.battle.guardians.back().id
		cancel_drag();app.commit()
		play_recruit_landing(guard_id)
	else:app.notify(app.model.placement_error(actor,pad))

func play_recruit_landing(guard_id: int) -> void:
	if app.model.state.settings.reduced_motion:return
	sync_actors()
	var view: Node2D=nodes[guard_id]
	var landing := AnimatedSprite2D.new()
	landing.name="RecruitLanding"
	landing.sprite_frames=app.art.life_frames(view.actor)
	landing.scale=Vector2.ONE*.68*app.art.life_render_scale(view.actor)
	landing.position=Vector2(0,view.ground_y-48*.68)
	landing.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	view.add_child(landing)
	view.sprite.hide()
	landing.animation_finished.connect(func():view.sprite.show();landing.queue_free())
	landing.play("land")
func board_input(event: InputEvent) -> void:
	if app.modal_open:return
	if event is InputEventMouseButton and event.pressed:
		if event.button_index==MOUSE_BUTTON_RIGHT:
			if not app.aim_tool.is_empty():app.cancel_aim();cancel_drag();return
			var guard=guard_at(event.position)
			cancel_drag()
			if not guard.is_empty():
				selected_pad=guard.pad;selected=guard.actor;selected_guard_id=guard.id
				refresh()
				app.s4_menu.guardian(guard)
			board.accept_event()
			return
		if event.button_index!=MOUSE_BUTTON_LEFT:return
		var p=event.position;var m=app.model
		if not app.aim_tool.is_empty():
			var target=-1;var radius=38.0
			for entity in m.state.battle.guardians if app.aim_tool=="radish_aid" else m.state.battle.enemies:
				var q=m.pad_position(entity.pad) if entity.has("pad") else m.enemy_position(entity);var d=p.distance_to(q)
				if d<radius:radius=d;target=entity.id
			app.confirm_aim(p,target);return
		if selected=="seal":
			if m.set_seal(selected_guard_id,p):app.commit("结界点已保存");cancel_drag()
			else:app.notify("点射程内道路设置结界")
			return
		var guard=guard_at(p)
		if not guard.is_empty():
			if selected_guard_id>=0 and selected_guard_id!=guard.id and m.is_balance_v2() and m.state.battle.phase=="prep":drop_actor(selected,guard.pad);return
			selected_pad=guard.pad;selected=guard.actor;selected_guard_id=guard.id
			refresh()
			return
		if selected_guard_id>=0 and (not m.is_balance_v2() or m.state.battle.phase!="prep"):cancel_drag()
		var facility_slot := facility_socket_at(p)
		if facility_slot>=0:
			cancel_drag()
			app.s4_menu.facilities(facility_slot)
			board.accept_event()
			return
		var pad=nearest_pad(p)
		if pad>=0 and not selected.is_empty():
			drop_actor(selected,pad)
			return
		if selected_guard_id>=0:cancel_drag()
	queue_redraw()
func build_sidebar() -> void:
	var sidebar := VBoxContainer.new()
	sidebar.name = "BattleSidebar"
	sidebar.position = Vector2(990, MAP_ORIGIN.y)
	sidebar.custom_minimum_size.x = SIDEBAR_WIDTH
	sidebar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sidebar.add_theme_constant_override("separation", SIDEBAR_GAP)
	controls.add_child(sidebar)

	var m = app.model
	forecast = app.button(sidebar, "", Rect2(), app.s4_menu.wave_details)
	forecast.name = "WaveForecast"
	forecast.custom_minimum_size.y = 40
	forecast.add_theme_font_size_override("font_size", 15 + (2 if m.state.settings.large_text else 0))
	build_farm(sidebar, m.state.battle.plots.size())

	var recruits := sidebar_grid(sidebar, "RecruitRoster")
	for g in m.data.guardians:
		var current_definition = m.definition(g.id)
		var display_stats = m.stats(g.id) if not current_definition.is_empty() else g
		var locked=not g.id in m.state.profile.unlocked;var unavailable=current_definition.is_empty()
		var btn=RecruitButton.new();btn.actor_id=g.id;btn.owner_view=self;btn.custom_minimum_size.y=54;btn.size_flags_horizontal=Control.SIZE_EXPAND_FILL;btn.disabled=locked or unavailable
		btn.tooltip_text=g.name+"\n"+(m.guard_unlock_hint(g.id) if locked else "旧阶段现场保留原规则，新出征可用" if unavailable else guard_combat_description(g.id,display_stats)+"\n费用%d粮 · 范围%d像素" % [display_stats.cost,display_stats.radius]);btn.pressed.connect(func():
			select_recruit(g.id));recruits.add_child(btn);guard_buttons.append(btn)
		# Fixed card contents prevent long locked descriptions from expanding
		# Button's minimum size into the neighbouring column.
		var portrait=app.picture(btn,"heart_icon",Rect2(5,8,31,37));portrait.texture=app.art.portrait(g.id);portrait.modulate.a=.45 if btn.disabled else 1.0
		var title=app.label(btn,g.name.split("·")[-1],Vector2(39,5),12);title.size=Vector2(87,23)
		var detail=app.label(btn,m.guard_unlock_hint(g.id) if locked else "新出征可用" if unavailable else "%d粮 · 范围%d" % [display_stats.cost,display_stats.radius],Vector2(39,29),11);detail.size=Vector2(87,21)
		if btn.disabled:title.modulate=Color("887b6d");detail.modulate=Color("887b6d")

	var actions := sidebar_grid(sidebar, "BattleShortcuts")
	for entry in [["关卡", app.show_levels], ["战报", app.s4_menu.reports],
			["设施", app.s4_menu.facilities], ["图鉴", app.show_codex]]:
		var button: Button = app.button(actions, entry[0], Rect2(), entry[1])
		button.custom_minimum_size.y = 36
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL

func sidebar_grid(parent: Container, node_name: String) -> GridContainer:
	var grid := GridContainer.new()
	grid.name = node_name
	grid.columns = 2
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grid.add_theme_constant_override("h_separation", SIDEBAR_GAP)
	grid.add_theme_constant_override("v_separation", SIDEBAR_GAP)
	parent.add_child(grid)
	return grid

func build_farm(parent: Container, plot_count: int) -> void:
	var farm := Panel.new()
	farm.name = "MainFarm"
	farm.custom_minimum_size.y = 156
	farm.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var panel_style: StyleBoxFlat = app.ui_theme.get_stylebox("normal", "Button").duplicate()
	panel_style.bg_color = Color("faf0d8")
	panel_style.border_color = Color("9c754e")
	farm.add_theme_stylebox_override("panel", panel_style)
	parent.add_child(farm)
	app.label(farm, "主线菜地", Vector2(9, 5), 20)
	farm_progress = app.label(farm, "", Vector2(10, 31), 11)
	app.picture(farm, "supply_satchel", Rect2(135, 8, 19, 19))
	food_label = app.label(farm, "", Vector2(157, 5), 15)
	coin_label = app.label(farm, "", Vector2(133, 28), 11)
	for label in [food_label, coin_label]:
		label.size.x = 257 - label.position.x
		label.clip_text = true
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		label.mouse_filter = Control.MOUSE_FILTER_STOP
	food_label.tooltip_text = "收获主线作物得筹备粮。"
	coin_label.tooltip_text = "通关、小院收获、小游戏得金币。"
	plot_styles = {
		"empty": farm_plot_styles(Color("f7eee0"), Color("bea084")),
		"growing": farm_plot_styles(Color("eaf0d8"), Color("9ca87c")),
		"ripe": farm_plot_styles(Color("f9e6ad"), Color("bc823b")),
	}
	var plot_width := floorf((248.0 - (plot_count - 1) * 6) / plot_count)
	for index in range(plot_count):
		var plot: Button = app.button(farm, "", Rect2(9 + index * (plot_width + 6), 50, plot_width, 101), plot_action.bind(index))
		plot.name = "Plot%d" % (index + 1)
		plot_buttons.append(plot)
		plot.gui_input.connect(func(event):
			if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
				if app.model.state.battle.phase == "prep":
					app.choose_seed(index)
					plot.accept_event())
		var title: Label = app.label(plot, "", Vector2(0, 2), 11)
		title.name = "CropName"
		title.size.x = plot_width
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var field: TextureRect = app.picture(plot, "planter", Rect2(4, 31, plot_width - 8, 34))
		field.name = "ScenePlotSkin"
		var crop: TextureRect = app.picture(plot, "sprout_icon", Rect2((plot_width - 38) / 2, 18, 38, 41))
		crop.name = "CropArt"
		var action: Label = app.label(plot, "", Vector2(0, 60), 13)
		action.name = "PlotAction"
		action.size.x = plot_width
		action.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var change: Button = app.button(plot, "换种", Rect2((plot_width - 48) / 2, 77, 48, 21), app.choose_seed.bind(index))
		change.name = "ChangeSeed"
		change.flat = true
		change.add_theme_font_size_override("font_size", 11 + (2 if app.model.state.settings.large_text else 0))
		change.size = Vector2(48, 21)
		change.tooltip_text = "为这块田换种并播种"

func farm_plot_styles(fill: Color, border: Color) -> Dictionary:
	var styles := {}
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var style: StyleBoxFlat = app.ui_theme.get_stylebox(state, "Button").duplicate()
		style.bg_color = fill.darkened(.08) if state in ["pressed", "hover_pressed"] else fill.lightened(.12) if state == "hover" else fill
		style.border_color = border
		styles[state] = style
	return styles

func refresh_farm(battle: Dictionary) -> void:
	var model = app.model
	var goal: Dictionary = battle.get("goal", {})
	farm_progress.text = "已收获 %d / 2 株" % battle.get("harvest_count", 0) if goal.get("kind") == "harvest" else ""
	var can_plant: bool = battle.phase == "prep"
	var can_harvest: bool = can_plant or battle.phase == "goal"
	var profile: Dictionary = model.state.profile
	var field_texture: Texture2D = app.cosmetic_visuals.scene_image(profile, "scene_plot")
	var seed_skin: String = app.cosmetic_visuals.scene_equipped(profile, "scene_seed")
	for index in range(plot_buttons.size()):
		var plot: Button = plot_buttons[index]
		var crop_id: String = battle.plot_crops[index]
		var empty: bool = battle.plots[index] < 0
		var ripe: bool = model.mature(index)
		var state := "empty" if empty else "ripe" if ripe else "growing"
		var prior: String = plot.get_meta("crop_state", "")
		var crop_art := plot.get_node("CropArt") as TextureRect
		if state != prior:
			for style in plot_styles[state]:
				plot.add_theme_stylebox_override(style, plot_styles[state][style])
			plot.set_meta("crop_state", state)
			if prior == "growing" and ripe and not model.state.settings.reduced_motion:
				crop_art.self_modulate = Color("ffeea0")
				crop_art.create_tween().tween_property(crop_art, "self_modulate", Color.WHITE, .45)
		plot.get_node("ScenePlotSkin").texture = field_texture
		if empty:
			crop_art.texture = app.art.texture("s4_talent_early_sprout") if seed_skin.is_empty() else app.cosmetic_visuals.scene_texture("scene_seed", seed_skin, crop_id)
		else:
			crop_art.texture = app.art.texture(CROP_ART[crop_id] if ripe else "sprout_icon")
		var title: String = "空田" if empty else model.crop_name(crop_id)
		if model.is_fertile_plot(index):
			title += " · 沃土"
		plot.get_node("CropName").text = title
		var action: String
		if ripe:
			action = "收获 +%d粮" % model.plot_harvest_food(index) if can_harvest else "已成熟"
		elif empty:
			action = "播种" if can_plant else "等待布阵"
		else:
			action = "还 %d 波" % (model.crop(crop_id).main_waves - battle.plots[index])
		plot.get_node("PlotAction").text = action
		plot.get_node("ChangeSeed").visible = empty and can_plant
		plot.disabled = not ((empty and can_plant) or (ripe and can_harvest))
		plot.accessibility_name = title + "，" + action
		plot.tooltip_text = "播种%s，也可右键换种" % model.crop_name(crop_id) if empty and can_plant else title + " · " + action

func plot_action(index: int) -> void:
	if selected_guard_id>=0:cancel_drag()
	var m=app.model
	if m.state.battle.plots[index]==-1:app.commit(m.farm(index,false,m.state.battle.plot_crops[index]),"sow")
	else:app.commit(m.farm(index),"harvest" if m.state.battle.plots[index]>=m.crop(m.state.battle.plot_crops[index]).main_waves else "click")
func refresh() -> void:
	if app==null or hud==null:return
	var m=app.model;var b=m.state.battle
	sync_goal_health()
	if selected_guard_id>=0 and not b.guardians.any(func(g):return g.id==selected_guard_id and g.pad==selected_pad):
		if selected!="seal":cancel_drag()
	hud.text="%s　伙伴 %d/%d" % [m.level().name,b.guardians.size(),m.team_cap()]
	food_label.text="筹备粮 %d" % b.food
	coin_label.text="金币 %d" % m.state.profile.coins
	var wave_count: int=m.level().waves.size()
	var enemy_count: int=m.wave_queue().size()
	forecast.text="第 %d/%d 波   ·   %d 只   ›" % [mini(b.wave+1,wave_count),wave_count,enemy_count]
	forecast.disabled=enemy_count==0
	forecast.tooltip_text="" if forecast.disabled else "查看波次详情"
	if m.is_balance_v2() and not forecast.disabled:
		var upcoming=[];var lower=b.tick if b.phase=="battle" else 0
		for spawn in m.wave_queue():
			if spawn.at_tick>=lower and spawn.at_tick<=lower+160:upcoming.append("第%d路 %.2f秒 %s%s" % [spawn.lane+1,(spawn.at_tick-lower)*.05,m.definition(spawn.enemy,false).name," · 精英" if spawn.get("elite",false) else ""])
		forecast.tooltip_text="未来8秒入口预告\n"+"\n".join(upcoming)
	speed_button.text=str(app.speed)+"×"
	start.text={"prep":"开始守护","battle":"继续守护" if app.paused else "暂停","reward":"待领奖 · 选卡","victory":"下一关 / 结算","defeat":"重试 / 结算","goal":"收获成熟作物"}.get(b.phase,"继续")
	refresh_farm(b)
	for i in range(tool_buttons.size()):
		var key="Q" if i==0 else "W"
		var id=b.tools[i] if m.is_s5() else ["whistle_focus","radish_aid"][i]
		var spec=m.lookup(m.s5.tools,id)
		tool_buttons[i].text=key+" "+("哨声集火" if id=="whistle_focus" and not m.is_s5() else spec.name)+" · %d" % b.get("commands_left",0)
		tool_buttons[i].icon=app.art.texture(spec.icon)
		tool_buttons[i].expand_icon=true
		tool_buttons[i].add_theme_constant_override("icon_max_width",28)
		tool_buttons[i].disabled=b.phase!="battle" or b.get("commands_left",0)<=0
		if m.is_s5():
			tool_buttons[i].disabled=tool_buttons[i].disabled or b.food<m.ACTIVE_SKILL_FOOD_COST
			tool_buttons[i].tooltip_text=m.tool_effect(id)+"\n按 %s 立即施放，消耗 %d 粮和 1 次共享次数。" % [key,m.ACTIVE_SKILL_FOOD_COST]
	hint.text="左键施放 · 右键取消\n瞄准时战斗继续" if not app.aim_tool.is_empty() else "右键守卫查看属性 / 移除\nQ/W 快速施放 · 空格暂停"
	if selected=="seal":hint.text="左键点射程内道路，设置结界\n右键取消"
	elif not selected.is_empty() and selected_guard_id<0 and app.aim_tool.is_empty():hint.text="点草垫放置 "+m.definition(selected).name+"\n右键取消"
	var inspected: Array=b.guardians.filter(func(g):return g.id==selected_guard_id and g.hp>0)
	guard_info.visible=not inspected.is_empty() and selected!="seal" and not editor_return.visible
	hint.visible=not guard_info.visible and not editor_return.visible
	if guard_info.visible:
		var guard: Dictionary=inspected[0]
		var stats=m.guardian_stats(guard) if m.is_s5() else m.stats(guard.actor)
		var action="治疗 %d" % stats.heal if guard.actor=="healer" else "节拍辅助" if guard.actor=="bell" else "伤害 %d" % stats.damage
		guard_info.text=m.definition(guard.actor).name+"\n生命 %d/%d · 范围 %d · %s" % [guard.hp,stats.hp,stats.radius,action]
	update_recruit_preview()
	queue_redraw()

func enemy_faces_right(path: Array, distance: float) -> bool:
	var horizontal := 0.0
	for i in range(1, path.size()):
		var step := Vector2(path[i][0]-path[i-1][0], path[i][1]-path[i-1][1])
		if not is_zero_approx(step.x):
			horizontal = step.x
		distance -= step.length()
		# On a vertical stretch, keep the incoming facing. If the route starts
		# vertically, use the first horizontal stretch ahead.
		if distance < 0.0 and not is_zero_approx(horizontal):
			break
	return horizontal >= 0.0

func sync_actors() -> void:
	if app==null:return
	var m=app.model;var b=m.state.battle;var used=[]
	var paths: Array = m.map_data().paths if not b.enemies.is_empty() else []
	for e in b.guardians+b.enemies:
		used.append(e.id)
		var guardian: bool = e.has("pad")
		if not nodes.has(e.id):
			var view=Actor.new();actor_layer.add_child(view);view.setup(app.art,e.actor if guardian else m.definition(e.actor,false).get("actor",e.actor),.68);nodes[e.id]=view
		var view=nodes[e.id]
		view.armor=0 if guardian else m.enemy_armor(e)
		if view.armor>0 and view.armor_texture==null:view.armor_texture=app.art.texture("armor_icon")
		if not guardian:
			# The directional enemy artwork faces left at its original orientation.
			view.sprite.flip_h = enemy_faces_right(paths[int(e.lane)], e.distance)
		view.grounded=m.is_s5() and guardian
		if view.grounded:
			var raised: bool=is_raised_pad(e.pad)
			view.ground_y=-2.0 if raised else 3.0
			view.foot_offset=GUARD_FOOT.get(e.actor,62)
			view.sprite.self_modulate=Color("ffecd7") if b.map=="M03" else Color("faf3e1")
			view.shadow_color=Color("625840") if raised else Color("536047")
		view.animation_pace=GUARD_ANIMATION_PACE.get(e.actor,1.0) if view.grounded else 1.0
		if app.cosmetic_visuals!=null:app.cosmetic_visuals.apply(view.sprite,e.actor,"battle",app.model.cosmetic_shop.outfit(m.state.profile,e.actor),m.state.settings.reduced_motion)
		view.visible=e.hp>0;view.position=m.pad_position(e.pad) if guardian else m.enemy_position(e);view.hp=float(e.hp)/(m.stats(e.actor).hp if guardian else e.get("max_hp",ceil(m.definition(e.actor,false).hp*b.get("hp_multiplier",1))));view.shield=e.get("shield",0);view.underground=e.get("burrow_state","")=="underground";view.reduced_motion=m.state.settings.reduced_motion;view.combat_speed=(1.0 if view.grounded else app.speed) if not app.paused else 0;view.set_pose(e.get("pose","idle"))
	for id in nodes.keys():
		if not id in used:nodes[id].queue_free();nodes.erase(id)
func present(event: Dictionary) -> void:
	if event.has("position"):
		var point=Vector2(event.position[0],event.position[1])
		effects.append({"p":point,"age":0.0})
		var change: int=event.get("hp_change",0)
		if change!=0:
			var number=app.label(board,"%+d" % change,point+Vector2(-40,-57),22)
			number.size.x=80
			number.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
			number.z_index=6
			number.add_theme_color_override("font_color",Color("2f623c") if change>0 else Color("8d302a"))
			number.add_theme_color_override("font_outline_color",Color("fff3db"))
			number.add_theme_constant_override("outline_size",5)
			var tween=number.create_tween().set_parallel()
			tween.tween_property(number,"modulate:a",0.0,.25).set_delay(.30)
			if not app.model.state.settings.reduced_motion:
				tween.tween_property(number,"position:y",number.position.y-18,.55)
			tween.finished.connect(number.queue_free)
	var id={"s5_tide":"fx_tide_wave","s5_seal":"fx_paper_seal"}.get(event.kind,"")
	if event.kind=="s5_tool":id={"whistle_focus":"fx_bean_burst","bean_bomb":"fx_bean_burst","radish_decoy":"fx_decoy_leaf","grass_hedge":"fx_hedge_grow"}.get(event.tool,"")
	if not id.is_empty() and app.art.config.effects.has(id) and ResourceLoader.exists(app.art.config.effects[id]):
		var fx=AnimatedSprite2D.new();fx.sprite_frames=app.art.effect_frames(id);fx.position=Vector2(event.position[0],event.position[1]);fx.scale=Vector2.ONE*.85;board.add_child(fx);fx.play("play");fx.animation_finished.connect(fx.queue_free)
func _process(dt: float) -> void:
	if app==null:return
	update_recruit_preview()
	sync_goal_health()
	for bar in goal_health.values():bar.advance(dt,app.model.state.settings.reduced_motion)
	if app.small_mode():return
	update_entry_light(dt)
	if not app.paused and not app.modal_open and not app.model.state.settings.reduced_motion:elapsed=fmod(elapsed+dt,TAU*8.0)
	for effect in effects:effect.age+=dt
	effects=effects.filter(func(e):return e.age<.5);queue_redraw()

func update_entry_light(delta: float) -> void:
	var m=app.model
	if not m.is_s5():return
	var battle: Dictionary=m.state.battle
	var key := "%s/%d" % [battle.id,battle.wave]
	var reduced: bool=m.state.settings.reduced_motion
	if battle.phase=="prep":
		if key!=entry_wave_key:
			entry_wave_key=key
			entry_lanes.clear()
			for spawn in m.wave_queue():
				if not spawn.lane in entry_lanes:entry_lanes.append(spawn.lane)
			entry_light_time=0.0
		elif not app.modal_open:
			entry_light_time=minf(entry_light_time+delta,.65)
		entry_fade=1.0
	elif battle.phase=="battle" and key==entry_wave_key and not reduced:
		entry_fade=maxf(entry_fade-delta/ENTRY_FADE_TIME,0.0)
	else:
		entry_wave_key=""
		entry_fade=0.0
# Ground and decorative objects are layered separately, as in Quiver’s Outpost Assault map.
func cache_ground_details() -> void:
	ground_details.clear()
	wetland_points.clear()
	var m=app.model
	var route: Dictionary=m.state.battle.route
	var rng=[m.Routes.stream(325,route.recipe_id,route.variant)]
	var pads: Array=m.map_data().pads
	if "wetland" in m.level().enabled_terrain:
		for cell in route.wetland_cells:wetland_points.append(MAP_ORIGIN+Vector2(60+56*cell[0],88+56*cell[1]))
	# A few separated clusters occupy the clearings, with room around paths and pads.
	for row in range(5):
		var placed := 0
		for column in range(8):
			var p := Vector2(47+column*113+m.Routes.uniform(rng,65),25+row*102+m.Routes.uniform(rng,68))
			if road_samples.any(func(sample):return p.distance_squared_to(sample)<56*56):continue
			if pads.any(func(pad):return p.distance_squared_to(Vector2(pad[0],pad[1]))<55*55):continue
			if ground_details.any(func(detail):return p.distance_squared_to(Vector2(detail.x,detail.y))<106*106):continue
			ground_details.append(Vector3(p.x,p.y,m.Routes.uniform(rng,3)))
			placed+=1
			if placed==3:break

func cache_route_directions() -> void:
	route_directions.clear()
	var m=app.model
	var sockets: Array[Vector2]=[]
	var lane_count: int=m.map_data().paths.size()
	for lane in range(lane_count):sockets.append(m.facility_position(lane))
	for lane in range(lane_count):
		for fraction in [.2,.45,.7]:
			var distance: float=m.path_length(lane)*fraction
			var point: Vector2=m.enemy_position({"lane":lane,"distance":distance})
			if sockets.any(func(socket):return point.distance_squared_to(socket)<28.0*28.0):continue
			if route_directions.any(func(mark):return point.distance_squared_to(Vector2(mark.x,mark.y))<38.0*38.0):continue
			var ahead: Vector2=m.enemy_position({"lane":lane,"distance":distance+9.0})
			var behind: Vector2=m.enemy_position({"lane":lane,"distance":distance-9.0})
			if not (ahead.x==behind.x or ahead.y==behind.y):continue
			route_directions.append(Vector3(point.x,point.y,behind.angle_to_point(ahead)))

func is_raised_pad(index: int) -> bool:
	var m=app.model
	return m.is_s5() and index==m.state.battle.route.highground_pad and "highground" in m.level().enabled_terrain

func sync_goal_health() -> void:
	var b: Dictionary=app.model.state.battle
	if not app.model.is_s5() or b.is_empty():return
	if not is_same(health_battle,b):health_battle=b;goal_health.clear()
	var dual: bool=b.goal.kind=="dual"
	for index in range(2 if dual else 1):
		if not goal_health.has(index):goal_health[index]=GoalHealth.new()
		goal_health[index].set_value(b.goal.hp[index] if dual else b.hp,6 if dual else 10,app.model.state.settings.reduced_motion)

func draw_scene_item(profile: Dictionary, target: String, rect: Rect2, damaged: bool) -> void:
	var id: String = app.cosmetic_visuals.scene_equipped(profile, target)
	var image: Texture2D = app.cosmetic_visuals.scene_texture(target, id, "damaged" if damaged else "default")
	if image == null: return
	draw_texture_rect(image, rect, false, app.cosmetic_visuals.scene_tint(id, damaged))
	if damaged and not id.is_empty():
		var mark = rect.position + Vector2(rect.size.x * .78, rect.size.y * .44)
		draw_circle(mark, 7, Color("fff0ca"), true, -1, true)
		draw_arc(mark, 7, 0, TAU, 20, Color("994d41"), 1.5, true)
		draw_line(mark-Vector2(0,4), mark, Color("994d41"), 2, true)
		draw_circle(mark+Vector2(0,3), 1, Color("994d41"))

func draw_goal_health(center: Vector2, hp: int, maximum: int, index: int = 0) -> void:
	if not goal_health.has(index):return
	var has_shield: bool=app.model.state.battle.shield>0
	var icon: Texture2D=app.art.texture("shield_icon" if has_shield else "heart_icon")
	var title: String=("上筐" if index==0 else "下筐") if maximum==6 else "仓库"
	goal_health[index].draw_bar(self,center,app.ui_theme.default_font,icon,title,app.model.state.settings.large_text)

func _draw() -> void:
	if app==null:return
	var m=app.model;var b=m.state.battle;var origin: Vector2=MAP_ORIGIN
	route_surface.visible=m.is_s5()
	if m.is_s5() and (not is_same(sample_route,b.route) or sample_map!=b.map):
		sample_route=b.route;sample_map=b.map;road_samples=[]
		route_surface.setup(b.route,b.map)
		for lane in range(b.route.paths.size()):
			for distance in range(0,int(m.path_length(lane))+1,10):road_samples.append(m.enemy_position({"lane":lane,"distance":distance}))
		cache_ground_details()
		cache_route_directions()
	if m.is_s5():
		for detail in ground_details:GroundArt.verge(self,origin+Vector2(detail.x,detail.y),int(detail.z),route_surface.palette[0])
		if b.phase=="prep":
			for mark in route_directions:
				var point: Vector2 = origin+Vector2(mark.x,mark.y)
				var direction := Vector2.from_angle(mark.z)
				var side := direction.orthogonal()
				draw_line(point,point-direction*9+side*5,Color("a18460"),2,true)
				draw_line(point,point-direction*9-side*5,Color("a18460"),2,true)
		GroundArt.wetland(self,wetland_points,0.0 if m.state.settings.reduced_motion else elapsed)
	else:
		var aliases={"M01":["scene_garden_01","road_overlay_01"],"M02":["scene_garden_02","road_overlay_02"],"M03":["scene_garden_03","road_overlay_03"]}[b.map]
		for alias in aliases:draw_texture_rect(app.art.texture(alias),Rect2(origin,Vector2(960,540)),false)
	for i in range(m.map_data().pads.size()):
		var p=origin+m.pad_position(i)
		GroundArt.pad(self,p,is_raised_pad(i),i==selected_pad)
	if m.is_s5():
		for slot in range(b.route.paths.size()):
			var alias="s3_facility_socket"
			for facility in b.facilities:
				if facility.slot_id==slot:alias=("s3_root_" if facility.facility_id=="root_trap" else "s3_pod_")+("ready" if facility.state=="armed" else "used")
			var texture=app.art.texture(alias);var p=origin+m.facility_position(slot)
			if texture:draw_texture_rect(texture,Rect2(p-Vector2(22,22),Vector2(44,44)),false)
	var preview_pad=selected_pad
	if not selected.is_empty() and selected_guard_id<0 and board!=null:
		var hover_pad=nearest_pad(board.get_local_mouse_position())
		if hover_pad>=0:preview_pad=hover_pad
	if not selected.is_empty() and preview_pad>=0 and selected!="seal":
		var d=m.stats(selected)
		if m.is_s5():d=m.guardian_stats({"actor":selected,"pad":preview_pad})
		var p=origin+m.pad_position(preview_pad);draw_circle(p,d.get("radius",90),Color(.26,.4,.32,.08));draw_arc(p,d.get("radius",90),0,TAU,72,Color(.26,.4,.32,.8),2,true)
		for q in road_samples:
			if q.distance_to(p-origin)<=d.get("radius",90):draw_circle(q+origin,3,Color(.35,.57,.4,.7))
	if m.is_s5():
		if b.route.recipe_id in ["R04","R08","R12"]:
			var bridge=app.art.texture("s5_bridge");var p=m.enemy_position({"lane":0,"distance":m.path_length(0)*.65})+origin
			if bridge:draw_texture_rect(bridge,Rect2(p-Vector2(28,28),Vector2(56,56)),false)
		for s in b.seals:draw_arc(origin+Vector2(s.x,s.y),64,0,TAU,48,Color("c5ae79"),2,true)
		for zone in b.zones:draw_circle(origin+Vector2(zone.x,zone.y),zone.radius,Color(.5,.7,.7,.2))
		for lane in range(b.route.paths.size()):
			var entry: Vector2=m.enemy_position({"lane":lane,"distance":0})+origin
			var ahead: Vector2=m.enemy_position({"lane":lane,"distance":16})+origin
			var pulse := sin(PI*entry_light_time/.65) if not m.state.settings.reduced_motion and b.phase=="prep" else 0.0
			var strength := (.77+.23*pulse)*entry_fade if lane in entry_lanes else 0.0
			GroundArt.route_entry(self, entry, entry.direction_to(ahead), strength)
		if b.goal.kind=="escort" and b.goal.cart.spawned:
			var p=m.enemy_position({"lane":1,"distance":b.goal.cart.distance})+origin
			draw_scene_item(m.state.profile,"scene_cart",Rect2(p-Vector2(30,43),Vector2(60,60)),b.goal.cart.hp<=0)
		if b.goal.kind=="dual":
			for lane in range(2):
				var p=m.enemy_position({"lane":lane,"distance":m.path_length(lane)})+origin
				draw_scene_item(m.state.profile,"scene_basket",Rect2(p-Vector2(32,48),Vector2(64,64)),b.goal.hp[lane]<=2)
				draw_goal_health(p+Vector2(0,-59), b.goal.hp[lane], 6,lane)
		else:
			var end: Vector2=m.enemy_position({"lane":0,"distance":m.path_length(0)})+origin
			var structure_anchor := Vector2(end.x,maxf(end.y,origin.y+106.0))
			if app.cosmetic_visuals.scene_equipped(m.state.profile,"scene_home").is_empty():
				GroundArt.granary(self, structure_anchor, route_surface.palette[0], route_surface.palette[1], GRANARY_SCALE)
			else:
				draw_scene_item(m.state.profile,"scene_home",Rect2(structure_anchor-Vector2(70,91),Vector2(140,105)),b.hp<=3)
			var bar_offset := -119.0 if end.y >= origin.y + 138.0 else 38.0
			draw_goal_health(structure_anchor+Vector2(0,bar_offset), b.hp, 10)
	if not app.aim_tool.is_empty() and board!=null:
		var p=board.get_local_mouse_position()
		if Rect2(Vector2.ZERO,board.size).has_point(p):
			var tool=m.lookup(m.s5.tools,app.aim_tool)
			var targets=m.tool_preview(app.aim_tool,p)
			var tint=Color("486d54") if not targets.is_empty() else Color("bd715a")
			var radius: float=m.tool_radius(app.aim_tool)
			draw_arc(origin+p,radius,0,TAU,64,tint,3,true)
			draw_circle(origin+p,radius,Color(tint,.12))
			if tool.target in ["ground","road"]:
				for target in targets:draw_arc(origin+m.enemy_position(target),21,0,TAU,32,tint,3,true)
	for effect in effects:
		draw_arc(origin+effect.p,14+effect.age*70,0,TAU,32,Color(.8,.65,.35,1-effect.age*2),3,true)
