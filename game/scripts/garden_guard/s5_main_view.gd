extends Control
const GroundArt=preload("res://scripts/garden_guard/s5_ground_art.gd")
const RouteSurface=preload("res://scripts/garden_guard/s5_route_surface.gd")
const Actor=preload("res://scripts/garden_guard/actor_view.gd")
const BattleFX=preload("res://scripts/garden_guard/s5_battle_fx.gd")
const GoalHealth=preload("res://scripts/garden_guard/s5_goal_health.gd")
const NoticeStyle=preload("res://scripts/garden_guard/s5_notice_style.gd")
const MAP_ORIGIN=Vector2(12,90)
const SIDEBAR_WIDTH := 266
const SIDEBAR_GAP := 8
const COMMAND_NOTE_BOUNDS := Rect2(550, 641, 335, 50)
const GRANARY_SCALE := 1.5
const ENTRY_CUE_PERIOD := 1.45
const FACILITY_PULSE_PERIOD := 3.2
const FACILITY_HOVER_SECONDS := .14
const GUARD_OUTPUT_TYPES := {
	"bigmouth": "近战拦截",
	"healer": "单体治疗",
	"longneck": "远程单体",
	"fog": "范围减速",
	"mushroom": "范围伤害",
	"bell": "群体辅助",
	"deepseek": "远程控场",
	"claude": "结界控场",
}
const GUARD_ANIMATION_PACE={
	"bigmouth":.58,"healer":.62,"longneck":.60,"fog":.64,
	"mushroom":.58,"bell":.60,"deepseek":.50,"claude":.50
}
const GUARD_FOOT={"bigmouth":62,"healer":61,"longneck":61,"fog":47,"mushroom":52,"bell":52,"deepseek":48,"claude":48}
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
		var status: String=owner_view.status_tooltip(point)
		if not status.is_empty():return status
		return "路线设施" if owner_view.facility_target_at(point)>=0 else ""
	func _can_drop_data(p: Vector2, data: Variant) -> bool:
		return data is Dictionary and data.has("actor") and owner_view.selected==data.actor and owner_view.selected_guard_id<0 and owner_view.nearest_pad(p)>=0 and owner_view.app.model.placement_error(data.actor,owner_view.nearest_pad(p)).is_empty()
	func _drop_data(p: Vector2, data: Variant) -> void:owner_view.drop_actor(data.actor,owner_view.nearest_pad(p))
var app: Node
var nodes={}
var board: Control
var actor_layer: Node2D
var battle_fx: Node2D
var fx_battle: Dictionary={}
var entry_cues: Node2D
var stage: Control
var hud: Label
var hint: Label
var recruit_form := ""
var command_note: Control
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
var facility_light_time := 0.0
var hovered_facility := -1
var facility_highlight_slot := -1
var facility_hover_strength := 0.0
var entry_battle: Dictionary={}
var entry_wave := -1
var entry_spawn_windows: Dictionary={}
var entry_lanes := PackedInt32Array()
var entry_light_time := 0.0
var effects=[]
var throw_preview: Button
var throw_spawns: Array[Dictionary]=[]
var goal_health: Dictionary={}
var health_battle: Dictionary={}
var road_samples=[]
var route_directions: Array[PackedVector3Array]=[]
var ground_details: Array[Vector3]=[]
var wetland_points: Array[Vector2]=[]
var sample_map := ""
var sample_route: Dictionary={}
var guard_buttons=[]
var recruit_preview: Control
var recruit_sprite: AnimatedSprite2D
var recruit_pointer := Vector2.ZERO
var preview_actor := ""
func setup(controller: Node) -> void:
	app=controller
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if not app.small_mode():rebuild()
func rebuild() -> void:
	for child in get_children():remove_child(child);child.queue_free()
	nodes={};plot_buttons=[];tool_buttons=[];guard_buttons=[]
	preview_actor=""
	recruit_pointer=get_local_mouse_position()
	sample_route={}
	sample_map=""
	entry_wave=-1
	entry_lanes=PackedInt32Array()
	hovered_facility=-1
	facility_highlight_slot=-1
	facility_hover_strength=0.0
	route_surface=RouteSurface.new()
	route_surface.position=MAP_ORIGIN
	route_surface.show_behind_parent=true
	add_child(route_surface)
	hud=app.label(self,"",Vector2(18,14),23)
	hud.size.x=528
	hud.clip_text=true
	var shop_button: Button=app.button(self,"装扮商城",Rect2(558,12,120,44),app.open_shop,"supply_satchel")
	shop_button.name="CosmeticShopButton"
	shop_button.add_theme_constant_override("icon_max_width",18)
	app.button(self,"天赋树",Rect2(684,12,90,44),app.s4_menu.talents)
	app.button(self,"小院",Rect2(780,12,82,44),func():app.switch_mode("garden"),"s5_mode_garden")
	app.button(self,"桌宠",Rect2(868,12,82,44),func():app.switch_mode("pet"),"s5_mode_pet")
	var typing_button: Button=app.button(self,"打字模式",Rect2(956,12,100,44),func():app.switch_mode("typing"))
	typing_button.name="TypingModeButton"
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
	board.mouse_entered.connect(func():set_facility_hover(facility_target_at(board.get_local_mouse_position())))
	board.mouse_exited.connect(set_facility_hover.bind(-1))
	actor_layer=Node2D.new()
	actor_layer.y_sort_enabled=true
	board.add_child(actor_layer)
	battle_fx=BattleFX.new()
	battle_fx.z_index=2
	board.add_child(battle_fx)
	entry_cues=Node2D.new()
	entry_cues.hide()
	entry_cues.draw.connect(draw_entry_cues)
	board.add_child(entry_cues)
	throw_preview=app.button(board,"远投预告",Rect2(12,10,200,34),func():entry_cues.queue_redraw())
	throw_preview.toggle_mode=true
	throw_preview.tooltip_text="显示或隐藏远投怪能瞄准的守位"
	throw_preview.hide()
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
	command_note = Control.new()
	command_note.position = COMMAND_NOTE_BOUNDS.position
	command_note.size = COMMAND_NOTE_BOUNDS.size
	command_note.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(command_note)
	hint = app.label(command_note, "", Vector2.ZERO, 14)
	hint.size = COMMAND_NOTE_BOUNDS.size
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var paper := NoticeStyle.field_note(Color("f8ebd0"), Color("c9aa82"))
	paper.set_content_margin_all(0)
	paper.content_margin_left = 46
	paper.content_margin_right = 10
	hint.add_theme_stylebox_override("normal", paper)
	var leaf: TextureRect = app.picture(hint, "leaf_projectile", Rect2())
	leaf.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)
	leaf.offset_left = 13
	leaf.offset_right = 37
	leaf.offset_top = -10
	leaf.offset_bottom = 10
	guard_info = app.label(command_note, "", Vector2(0, 1), 14)
	guard_info.size = COMMAND_NOTE_BOUNDS.size
	guard_info.hide()
	editor_return=app.button(controls,"结束验证 · 返回地图编辑器",COMMAND_NOTE_BOUNDS,func():app.open_editor(app.editor_current_id));editor_return.visible=not app.editor_test_backup.is_empty();hint.visible=not editor_return.visible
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
	var carrying := not selected.is_empty() and selected_guard_id<0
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
	if app.cosmetic_visuals!=null:
		app.cosmetic_visuals.apply(recruit_sprite,selected,"life",app.model.cosmetic_shop.outfit(app.model.state.profile,selected),app.model.state.settings.reduced_motion)

func paper_seal_description(shield: int, form_effect: String = "") -> String:
	var effect := form_effect
	if effect.is_empty():
		effect="结界使落点周围64内最多3名敌人减速30%%，持续2秒。附近112内最近2名伙伴各得%d盾，护盾6秒到期、总上限10。" % shield
	return "范围内有地上敌人时自动施放结界，优先拦截预计最早抵达出口的敌人。施放后冷却6秒。"+effect

func guard_combat_description(actor: String, stats: Dictionary) -> String:
	if app.model.state.battle.is_empty() or app.model.is_balance_v2():
		var m=app.model;var form=m.state.battle.get("form","")
		var effect=""
		match actor:
			"bigmouth":effect="阻挡最多%d名地上敌人，溢出者继续前进。接战且生命低于60%%时减伤30%%、持续2秒，冷却8秒。" % stats.block
			"healer":effect="治疗范围内生命比例最低的伙伴；目标低于35%生命时额外回复3，急救冷却5秒。无伤员不耗冷却，不复活。"
			"longneck":effect="优先点杀预计最早抵达出口的敌人；每第4次有效攻击额外4伤害，本次%d→%d，跨波保留计数。" % [stats.damage,stats.damage+4]
			"fog":effect="范围内最多6名地上敌人常驻减速%d%%；至少3名时触发浓雾，使最多4名减速40%%、持续2秒，冷却8秒。减速取最强值。" % roundi(stats.slow*100)
			"mushroom":effect="主目标%d物理伤害；爆心%d内最近%d名次目标各%d伤害。主目标始终受击。" % [stats.damage,stats.splash_radius,stats.max_targets-1,roundi(stats.damage*.7)]
			"bell":effect="每3秒给最多%d名其他伙伴普通攻击／治疗间隔缩短%d%%，持续%.1f秒；至少2名可受益伙伴才触发，不加速技能。" % [stats.max_targets,roundi((1.0-stats.interval_multiplier)*100),stats.buff_ticks*.05]
			"deepseek":effect="每7秒推退同一路最多3名未被阻挡的地上敌人%d，精英减半；优先救急出口前的目标。" % stats.push
		var form_spec=m.lookup(m.rules.forms,form)
		if form_spec.get("actor")==actor:effect=m.Balance.effect(m,form)
		if actor=="claude":effect=paper_seal_description(stats.seal_shield,effect)
		return ("治疗%d / 次" % stats.heal if actor=="healer" else "无直接攻击" if actor=="bell" else "%s伤害%d / 次" % ["物理" if stats.damage_type=="physical" else "术式",stats.damage])+"\n"+effect
	var description=""
	var form: String=app.model.state.battle.get("form","")
	match actor:
		"bigmouth":description="近战攻击范围内的一名敌人，优先迎击正在接战的敌人。"
		"healer":description="不攻击；每次为范围内生命比例最低的守卫回复%d点生命。" % stats.heal
		"longneck":description="远程点射一名敌人，优先攻击接近终点的目标。"
		"fog":description="单体攻击，同时使范围内地上敌人减速%d%%。" % int(round(stats.slow*100))
		"mushroom":description="投掷蘑菇，对目标周围%d内最多%d名敌人各造成一次伤害。" % [stats.splash_radius,stats.max_targets]
		"bell":description="不攻击；周期性为范围内伙伴补充护盾。" if form=="bell_calm" else "不攻击；周期性为范围内最多%d名攻击伙伴缩短攻击间隔。" % stats.max_targets
		"deepseek":description="远程单体攻击；自动在目标附近留下减速球印。" if form=="deepseek_pool" else "远程单体攻击；拍球震退目标同一路上的附近敌人。"
		"claude":description="远程单体攻击。自动在道路上布置结界，敌人进入时触发减速"+("。" if form=="claude_trap" else "，并为附近守卫提供护盾。")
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
	if visible and not app.small_mode() and not app.modal_open and not selected.is_empty() and selected_guard_id<0:
		if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_RIGHT:
			cancel_drag();refresh();get_viewport().set_input_as_handled();return
	if visible and not app.small_mode() and not app.modal_open and selected_guard_id>=0:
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

func facility_target_at(point: Vector2) -> int:
	if app.modal_open or not app.aim_tool.is_empty():return -1
	var slot := facility_socket_at(point)
	return slot if slot>=0 and guard_at(point).is_empty() else -1

func set_facility_hover(slot: int) -> void:
	if hovered_facility==slot:return
	hovered_facility=slot
	if slot >= 0 and slot != facility_highlight_slot:
		facility_highlight_slot = slot
		facility_hover_strength = 0.0
	board.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND if slot>=0 else Control.CURSOR_ARROW
	queue_redraw()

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
	if app.cosmetic_visuals!=null:
		app.cosmetic_visuals.apply(landing,view.actor,"life",app.model.cosmetic_shop.outfit(app.model.state.profile,view.actor),app.model.state.settings.reduced_motion)
func board_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		set_facility_hover(facility_target_at(event.position))
		return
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
			set_facility_hover(-1)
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

	recruit_form = m.state.battle.get("form", "")
	var recruits := sidebar_grid(sidebar, "RecruitRoster")
	for actor in m.guardian_ids_by_food():
		var g = m.lookup(m.data.guardians, actor)
		var current_definition = m.definition(g.id)
		var display_stats = m.stats(g.id) if not current_definition.is_empty() else g
		var locked=not g.id in m.state.profile.unlocked;var unavailable=current_definition.is_empty()
		var cost_text := "%d粮" % current_definition.get("cost", g.cost)
		var output_type: String = GUARD_OUTPUT_TYPES[g.id]
		var btn=RecruitButton.new();btn.actor_id=g.id;btn.owner_view=self;btn.custom_minimum_size.y=54;btn.size_flags_horizontal=Control.SIZE_EXPAND_FILL;btn.disabled=locked or unavailable
		btn.tooltip_text=g.name+"\n"+(m.guard_unlock_hint(g.id) if locked else "旧阶段现场保留原规则，新出征可用" if unavailable else cost_text+" · "+output_type+"\n"+guard_combat_description(g.id,display_stats));btn.pressed.connect(func():
			select_recruit(g.id));recruits.add_child(btn);guard_buttons.append(btn)
		# Fixed card contents prevent long locked descriptions from expanding
		# Button's minimum size into the neighbouring column.
		var portrait=app.picture(btn,"heart_icon",Rect2(5,8,31,37));portrait.texture=app.art.portrait(g.id);portrait.modulate.a=.45 if btn.disabled else 1.0
		var title=app.label(btn,g.name.split("·")[-1],Vector2(39,5),12);title.size=Vector2(87,23)
		var detail=app.label(btn,m.guard_unlock_hint(g.id) if locked else "新出征可用" if unavailable else output_type,Vector2(39,29),11);detail.size=Vector2(87,21)
		detail.name = "RecruitDetails"
		if btn.disabled:
			title.modulate=Color("887b6d");detail.modulate=Color("887b6d")
		else:
			var cost: Label = app.label(btn, cost_text, Vector2.ZERO, 11)
			cost.name = "RecruitCost"
			cost.set_anchors_preset(Control.PRESET_TOP_RIGHT)
			cost.offset_left = -30
			cost.offset_right = -7
			cost.offset_top = 5
			cost.offset_bottom = 28
			cost.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

	var actions := sidebar_grid(sidebar, "BattleShortcuts")
	for entry in [["关卡", app.show_levels], ["战报", app.s4_menu.reports],
			["设施", app.s4_menu.facilities], ["图鉴", app.s4_menu.card_dex]]:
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
		var seed_hint: Label = app.label(plot, "右键换种", Vector2(0, 78), 11)
		seed_hint.name = "SeedHint"
		seed_hint.size.x = plot_width
		seed_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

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
			var growing_alias := "sprout_icon"
			if model.Garden.NEW_CROPS.has(crop_id) and battle.plots[index] > 0:
				growing_alias = "s5_growth_" + crop_id
			crop_art.texture = app.art.texture("crop_" + crop_id if ripe else growing_alias)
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
		plot.get_node("SeedHint").visible = empty and can_plant
		plot.disabled = not ((empty and can_plant) or (ripe and can_harvest))
		plot.accessibility_name = title + "，" + action
		plot.tooltip_text = "左键播种%s，右键换种" % model.crop_name(crop_id) if empty and can_plant else title + " · " + action

func plot_action(index: int) -> void:
	if selected_guard_id>=0:cancel_drag()
	var m=app.model
	var was_goal: bool = m.state.battle.phase == "goal"
	if m.state.battle.plots[index]==-1:app.commit(m.farm(index,false,m.state.battle.plot_crops[index]),"sow")
	else:
		var sound := "harvest" if m.state.battle.plots[index]>=m.crop(m.state.battle.plot_crops[index]).main_waves else "click"
		if app.commit(m.farm(index), sound) and was_goal and m.state.battle.phase in ["victory", "defeat"]:
			app.play_battle_result()

func defeat_focus() -> Vector2:
	var model = app.model
	var battle: Dictionary = model.state.battle
	var goal: Dictionary = battle.get("goal", {})
	match goal.get("result", ""):
		"failed_harvest":
			var plot: Button = plot_buttons[0]
			return get_global_transform().affine_inverse() * plot.get_global_rect().get_center()
		"cart_lost":
			return board.position + model.enemy_position({"lane": 1, "distance": goal.cart.distance}) - Vector2(0, 15)
		"basket_lost":
			var lane := 0 if goal.hp[0] <= 0 else 1
			return board.position + model.enemy_position({"lane": lane, "distance": model.path_length(lane)}) - Vector2(0, 15)
	var end: Vector2 = model.enemy_position({"lane": 0, "distance": model.path_length(0)})
	return board.position + Vector2(end.x, maxf(end.y, 106.0) - 30.0)

func refresh() -> void:
	if app==null or hud==null:return
	var m=app.model;var b=m.state.battle
	sync_goal_health()
	if recruit_form != b.get("form", ""):
		recruit_form = b.get("form", "")
		for recruit in guard_buttons:
			var cost := recruit.get_node_or_null("RecruitCost") as Label
			if cost == null:
				continue
			var actor: String = recruit.actor_id
			var stats: Dictionary = m.stats(actor)
			cost.text = "%d粮" % m.definition(actor).cost
			recruit.tooltip_text = "%s\n%s · %s\n%s" % [stats.name, cost.text, GUARD_OUTPUT_TYPES[actor], guard_combat_description(actor, stats)]
	if selected_guard_id>=0 and not b.guardians.any(func(g):return g.id==selected_guard_id and g.pad==selected_pad):
		cancel_drag()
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
	if not selected.is_empty() and selected_guard_id<0 and app.aim_tool.is_empty():hint.text="点草垫放置 "+m.definition(selected).name+"\n右键取消"
	var inspected: Array=b.guardians.filter(func(g):return g.id==selected_guard_id and g.hp>0)
	guard_info.visible=not inspected.is_empty() and not editor_return.visible
	hint.visible=not guard_info.visible and not editor_return.visible
	if guard_info.visible:
		var guard: Dictionary=inspected[0]
		var stats=m.guardian_stats(guard) if m.is_s5() else m.stats(guard.actor)
		var action="治疗 %d" % stats.heal if guard.actor=="healer" else "节拍辅助" if guard.actor=="bell" else "伤害 %d" % stats.damage
		guard_info.text=m.definition(guard.actor).name+"\n生命 %d/%d · 范围 %d · %s" % [guard.hp,stats.hp,stats.radius,action]
		var conditions:=BattleFX.statuses(guard,b.tick)
		if not conditions.is_empty():
			guard_info.text+="\n"+" · ".join(conditions.map(func(id):return BattleFX.NAMES[id]))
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

func status_tooltip(point: Vector2) -> String:
	var m=app.model
	var b: Dictionary=m.state.battle
	var best:=INF
	var caption:=""
	for entity in b.guardians+b.enemies:
		var view=nodes.get(entity.id)
		if view==null or not view.visible or view.statuses.is_empty():continue
		var distance: float=point.distance_squared_to(view.position-Vector2(0,37))
		var badge_delta: Vector2=point-(view.position+Vector2(0,view.badge_height()))
		if absf(badge_delta.y)<12 and absf(badge_delta.x)<11*view.statuses.size():distance=badge_delta.length_squared()*.15
		if distance>46*46 or distance>=best:continue
		var details: Array[String]=[]
		for status in view.statuses:
			var key: String={"attack_up":"buff_until","attack_down":"attack_slow_until","move_up":"move_up_until",
				"held":"control_until","frozen":"freeze_until","brace":"brace_until"}.get(status,"")
			var detail: String=BattleFX.NAMES[status]
			if entity.has(key):detail+=" %.1f 秒" % (maxi(0,entity[key]-b.tick)*m.STEP)
			details.append(detail)
		caption=m.definition(entity.actor,entity.has("pad")).name+"\n"+" · ".join(details)
		best=distance
	return caption

func sync_actors() -> void:
	if app==null:return
	var m=app.model;var b=m.state.battle;var used=[]
	if not is_same(fx_battle,b):
		if not fx_battle.is_empty():
			for node in nodes.values():node.queue_free()
			nodes.clear()
			effects.clear()
			battle_fx.bursts.clear()
			battle_fx.queue_redraw()
		fx_battle=b
	var paths: Array = m.map_data().paths if not b.enemies.is_empty() else []
	for e in b.guardians+b.enemies:
		used.append(e.id)
		var guardian: bool = e.has("pad")
		var first_frame: bool=not nodes.has(e.id)
		if first_frame:
			var view=Actor.new();actor_layer.add_child(view);view.setup(app.art,e.actor if guardian else m.definition(e.actor,false).get("actor",e.actor),.68);nodes[e.id]=view
		var view=nodes[e.id]
		view.armor=0 if guardian else m.enemy_armor(e)
		if view.armor>0 and view.armor_texture==null:view.armor_texture=app.art.texture("armor_icon")
		if not guardian:
			# The directional enemy artwork faces left at its original orientation.
			if e.pose!="support_cast":view.sprite.flip_h = enemy_faces_right(paths[int(e.lane)], e.distance)
			if e.pose=="support_windup" and not e.cast_targets.is_empty():
				for target in b.guardians+b.enemies:
					if target.id==e.cast_targets[0]:
						var aim: Vector2=m.pad_position(target.pad) if target.has("pad") else m.enemy_position(target)
						view.sprite.flip_h=aim.x>m.enemy_position(e).x
						break
			if e.actor==m.Balance.SHELL_THROWER and e.pose in ["windup","attack"]:
				for friend in b.guardians:
					if friend.id==e.throw_target:
						view.sprite.flip_h=m.pad_position(friend.pad).x>m.enemy_position(e).x
						break
		view.grounded=m.is_s5() and guardian
		if view.grounded:
			var raised: bool=is_raised_pad(e.pad)
			view.ground_y=-2.0 if raised else 3.0
			view.foot_offset=GUARD_FOOT.get(e.actor,62)
			view.sprite.self_modulate=Color("ffecd7") if b.map=="M03" else Color("faf3e1")
			view.shadow_color=Color("625840") if raised else Color("536047")
		view.animation_pace=GUARD_ANIMATION_PACE.get(e.actor,1.0) if view.grounded else 1.0
		if app.cosmetic_visuals!=null:app.cosmetic_visuals.apply(view.sprite,e.actor,"battle",app.model.cosmetic_shop.outfit(m.state.profile,e.actor),m.state.settings.reduced_motion)
		view.visible=e.hp>0;view.position=m.pad_position(e.pad) if guardian else m.enemy_position(e);view.hp=float(e.hp)/(m.stats(e.actor).hp if guardian else e.get("max_hp",ceil(m.definition(e.actor,false).hp*b.get("hp_multiplier",1))));view.shield=e.get("shield",0);view.underground=e.get("burrow_state","")=="underground";view.reduced_motion=m.state.settings.reduced_motion
		if view.support_art and not view.reduced_motion:
			var distance: float=view.rendered_distance(e.distance,b.tick,app.accumulator/m.STEP)
			view.position=m.enemy_position({"distance":distance,"lane":e.lane})
		var conditions:=BattleFX.statuses(e,b.tick) if m.is_s5() else [] as Array[String]
		if view.underground:conditions.clear()
		view.set_statuses(conditions)
		var frozen: bool="frozen" in conditions
		view.combat_speed=(1.0 if view.grounded else app.speed) if not app.paused and not app.modal_open and not frozen else 0
		if view.support_art and e.pose=="move":
			view.animation_pace=(1.22 if "move_up" in conditions else 1.0)*(1.0-e.get("slow",0.0))
		if not frozen or first_frame:view.set_pose(e.get("pose","idle"))
		if view.support_art and e.pose=="support_windup" and e.cast_at>=b.tick:
			var cast: Dictionary=m.definition(e.actor,false).cast
			var progressed: int=clampi(cast.windup-(e.cast_at-b.tick),0,cast.windup)
			if not battle_fx.has_warning(e.id):
				battle_fx.cast(cast.effect,view.position,28,[],cast.windup*m.STEP,true,e.id,progressed*m.STEP)
			if first_frame:view.sprite.set_frame_and_progress(progressed*3,0)
		if guardian and is_instance_valid(app.battle_result_effect):
			view.position.y -= app.battle_result_effect.guardian_lift(e.id)
	for id in nodes.keys():
		if not id in used:nodes[id].queue_free();nodes.erase(id)
func present(event: Dictionary) -> void:
	present_battle_fx(event)
	if event.has("position"):
		var point=Vector2(event.position[0],event.position[1])
		if event.kind in ["s5_throw_hit","s5_tool","split","burrow","facility"]:effects.append({"p":point,"age":0.0})
		var change: int=event.get("hp_change",0)
		if change!=0 or event.kind=="s5_throw_hit":
			var caption: String="%+d" % change
			if event.kind=="s5_throw_hit":
				var losses: Array[String]=[]
				if event.shield_lost>0:losses.append("护盾 −%d" % event.shield_lost)
				if event.hp_lost>0:losses.append("生命 −%d" % event.hp_lost)
				caption="　".join(losses)
			var width:=156 if event.kind=="s5_throw_hit" else 80
			var number=app.label(board,caption,point+Vector2(-width*.5,-57),16 if event.kind=="s5_throw_hit" else 22)
			number.size.x=width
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
		var fx=AnimatedSprite2D.new();fx.sprite_frames=app.art.effect_frames(id);fx.position=Vector2(event.position[0],event.position[1]);fx.scale=Vector2.ONE*.85;fx.z_index=2;board.add_child(fx);fx.play("play");fx.animation_finished.connect(fx.queue_free)

func present_battle_fx(event: Dictionary) -> void:
	if not is_instance_valid(battle_fx) or not app.model.is_s5() or app.small_mode() or app.minimized_to_tray:return
	if event.kind in ["s5_support_interrupt","s5_support_cast","retreat"]:
		battle_fx.end_warning(event.get("from",event.get("id",-1)))
	if not event.has("position"):return
	var point:=Vector2(event.position[0],event.position[1])
	match event.kind:
		"bell_pulse":
			var points=[]
			for g in app.model.state.battle.guardians:
				if g.id in event.targets:
					var at: Vector2=app.model.pad_position(g.pad)
					points.append([at.x,at.y])
			battle_fx.cast(event.get("effect","attack_up"),point,49,points)
		"s5_seal":
			battle_fx.cast("seal",point,event.get("radius",64),[],.88)
		"s5_tide":
			battle_fx.cast("tidal",point,73)
		"s5_shield_gain":
			battle_fx.cast("shield",point,37)
		"s5_guard_impact":
			battle_fx.cast(event.effect,point-Vector2(0,17),21,[],.45)
		"s5_skill":
			var style: String={"brace":"brace","triage":"heal","thick_mist":"mist","seal":"seal","tidal":"tidal"}.get(event.skill,"")
			if not style.is_empty():battle_fx.cast(style,point,41 if style=="mist" else 27)
		"s5_support_warning":
			battle_fx.cast(event.effect,point,28,[],event.duration*.05,true,event.from)
		"s5_support_cast":
			battle_fx.cast(event.effect,point,39,event.targets)
func _process(dt: float) -> void:
	if hud==null:return
	update_recruit_preview()
	sync_goal_health()
	for bar in goal_health.values():bar.advance(dt,app.model.state.settings.reduced_motion)
	battle_fx.reduced_motion=app.model.state.settings.reduced_motion
	if not app.paused and not app.modal_open:
		battle_fx.advance(dt * app.speed)
	if app.small_mode():return
	update_entry_light(dt)
	entry_cues.visible=app.model.is_s5() and (not entry_lanes.is_empty() or not throw_spawns.is_empty())
	if entry_cues.visible:entry_cues.queue_redraw()
	var reduced_motion: bool = app.model.state.settings.reduced_motion
	if not app.paused and not app.modal_open and not reduced_motion:
		elapsed=fmod(elapsed+dt,TAU*8.0)
		facility_light_time=fmod(facility_light_time+dt,FACILITY_PULSE_PERIOD)
	var hover_target := 1.0 if hovered_facility >= 0 else 0.0
	facility_hover_strength = hover_target if reduced_motion else move_toward(facility_hover_strength, hover_target, dt / FACILITY_HOVER_SECONDS)
	for effect in effects:effect.age+=dt
	effects=effects.filter(func(e):return e.age<.5);queue_redraw()

func update_entry_light(delta: float) -> void:
	var m=app.model
	if not m.is_s5():
		throw_preview.hide()
		throw_spawns.clear()
		return
	var battle: Dictionary=m.state.battle
	if battle.phase!="prep" and battle.phase!="battle":
		throw_preview.hide()
		entry_lanes=PackedInt32Array()
		throw_spawns.clear()
		entry_wave=-1
		return
	var was_showing := not entry_lanes.is_empty()
	if not is_same(entry_battle,battle) or entry_wave!=battle.wave:
		entry_battle=battle
		entry_wave=battle.wave
		entry_spawn_windows.clear()
		throw_spawns.clear()
		throw_preview.set_pressed_no_signal(false)
		var queue: Array=m.wave_queue()
		var support_paths: Array=[]
		for index in range(queue.size()):
			var lane: int=queue[index].lane
			var window: Vector2i=entry_spawn_windows.get(lane,Vector2i(index,index))
			window.y=index
			entry_spawn_windows[lane]=window
			var spawn: Dictionary=queue[index]
			if spawn.has("throw_damage"):throw_spawns.append(spawn)
			if spawn.enemy in m.Balance.SUPPORT_ENEMIES:
				var outfit: Dictionary=m.cosmetic_shop.outfit(m.state.profile,spawn.enemy)
				var base: Variant=m.Balance.support().frames[spawn.enemy+"/default/battle"]
				var look: String=spawn.enemy+"/"+outfit.get("skin","default")+"/battle"
				for path in [base,m.Balance.support().frames.get(look,base)]:
					if not path in support_paths:support_paths.append(path)
		app.queue_art(support_paths,true)
		entry_light_time=0.0
		var times: Array[String]=[]
		for spawn in throw_spawns:times.append("%s %.2f 秒" % [throw_lane_name(spawn.lane),spawn.at_tick*.05])
		throw_preview.tooltip_text="%s\n显示或隐藏远投怪能瞄准的守位" % "、".join(times)
	throw_preview.visible=battle.phase=="prep" and not throw_spawns.is_empty()
	if throw_preview.visible:
		var prefix:=throw_lane_name(throw_spawns[0].lane) if throw_spawns.all(func(s):return s.lane==throw_spawns[0].lane) else ""
		throw_preview.text="%s远投 ×%d · %d 物理" % [prefix,throw_spawns.size(),throw_spawns[0].throw_damage]
	entry_lanes=PackedInt32Array()
	for lane in entry_spawn_windows:
		var window: Vector2i=entry_spawn_windows[lane]
		# The cursor points to the next unspawned enemy. Stay visible through gaps.
		if battle.phase=="prep" or (battle.spawn_cursor>window.x and battle.spawn_cursor<=window.y):
			entry_lanes.append(lane)
	if not entry_lanes.is_empty() and not m.state.settings.reduced_motion and not app.modal_open and (battle.phase=="prep" or not app.paused):
		if not was_showing:entry_light_time=0.0
		var pace: float=app.speed if battle.phase=="battle" else 1.0
		entry_light_time=fmod(entry_light_time+delta*pace,ENTRY_CUE_PERIOD)

func draw_entry_cues() -> void:
	var m=app.model
	var progress := 0.0 if m.state.settings.reduced_motion else entry_light_time/ENTRY_CUE_PERIOD
	var drawn_points: Array[Vector2]=[]
	for lane in entry_lanes:
		var entry: Vector2=m.enemy_position({"lane":lane,"distance":0})
		var ahead: Vector2=m.enemy_position({"lane":lane,"distance":16})
		GroundArt.route_entry(entry_cues,entry,entry.direction_to(ahead),.5,1.0,progress)
		if lane>=route_directions.size():continue
		for mark in route_directions[lane]:
			var point := Vector2(mark.x,mark.y)
			if drawn_points.any(func(drawn: Vector2):return point.distance_squared_to(drawn)<38.0*38.0):continue
			GroundArt.route_entry(entry_cues,point,Vector2.from_angle(mark.z),.5,.65,progress)
			drawn_points.append(point)
	if not throw_spawns.is_empty():draw_throw_cues()

func throw_lane_name(lane: int) -> String:
	return ["上路","下路"][lane] if app.model.map_data().paths.size()==2 else "第%d路" % (lane+1)

func draw_throw_cues() -> void:
	var m=app.model
	var b: Dictionary=m.state.battle
	var tint:=Color("a04a33")
	var font: Font=app.ui_theme.default_font
	if b.phase=="prep" and throw_preview.button_pressed:
		var previewed_lanes: Array[int]=[]
		var previewed_pads: Array[Vector2]=[]
		for spawn in throw_spawns:
			var lane: int=spawn.lane
			if lane in previewed_lanes:continue
			previewed_lanes.append(lane)
			var new_thrower: bool=spawn.enemy==m.Balance.SHELL_THROWER
			var points:=PackedVector2Array([m.enemy_position({"lane":lane,"distance":0})])
			if new_thrower:
				for point in m.map_data().paths[lane].slice(1):points.append(Vector2(point[0],point[1]))
			else:points.append(m.enemy_position({"lane":lane,"distance":m.Balance.THROW_SEGMENT}))
			entry_cues.draw_polyline(points,Color(tint,.23),8,true)
			var radius: float=m.Balance.SHELL_THROW_RANGE if new_thrower else m.Balance.THROW_RANGE
			for values in m.map_data().pads:
				var point:=Vector2(values[0],values[1])
				if point in previewed_pads:continue
				for i in range(1,points.size()):
					var nearest:=Geometry2D.get_closest_point_to_segment(point,points[i-1],points[i])
					if nearest.distance_to(point)<=radius:
						entry_cues.draw_arc(point,27,0,TAU,32,tint,2,true)
						previewed_pads.append(point)
						break
	if b.phase!="battle":return
	var warned_lanes: Array[int]=[]
	for spawn in throw_spawns:
		var remaining: int=spawn.at_tick-b.tick
		if remaining<0 or remaining>160 or spawn.lane in warned_lanes:continue
		warned_lanes.append(spawn.lane)
		var entry: Vector2=m.enemy_position({"lane":spawn.lane,"distance":0})
		var position:=entry+Vector2(-35,-27)
		var caption:="远投 %.1f秒 · %d" % [remaining*.05,spawn.throw_damage]
		entry_cues.draw_string_outline(font,position,caption,HORIZONTAL_ALIGNMENT_LEFT,-1,15,4,Color("fff3db"))
		entry_cues.draw_string(font,position,caption,HORIZONTAL_ALIGNMENT_LEFT,-1,15,tint)
	for enemy in b.enemies:
		if not enemy.has("throw_damage") or enemy.hp<=0:continue
		var origin: Vector2=m.enemy_position(enemy)
		var marker:=origin+Vector2(-15,-88 if enemy.actor==m.Balance.SHELL_THROWER else -34)
		entry_cues.draw_string_outline(font,marker,"远程",HORIZONTAL_ALIGNMENT_LEFT,-1,15,4,Color("fff3db"))
		entry_cues.draw_string(font,marker,"远程",HORIZONTAL_ALIGNMENT_LEFT,-1,15,tint)
		if enemy.throw_at<0:continue
		for guard in b.guardians:
			if guard.id!=enemy.throw_target or guard.hp<=0:continue
			var point: Vector2=m.pad_position(guard.pad)
			var seconds: float=maxi(0,enemy.throw_at-b.tick)*.05
			entry_cues.draw_dashed_line(origin,point,Color(tint,.7),2,6)
			var caption:="远投 %.1f秒" % seconds
			entry_cues.draw_string_outline(font,point+Vector2(-32,-42),caption,HORIZONTAL_ALIGNMENT_LEFT,-1,15,4,Color("fff3db"))
			entry_cues.draw_string(font,point+Vector2(-32,-42),caption,HORIZONTAL_ALIGNMENT_LEFT,-1,15,tint)
			break
	for seed in b.get("seed_projectiles",[]):
		for guard in b.guardians:
			if guard.id!=seed.to or guard.hp<=0:continue
			var start_point:=Vector2(seed.origin[0],seed.origin[1])-Vector2(0,35)
			var end_point: Vector2=m.pad_position(guard.pad)-Vector2(0,16)
			var progress:=clampf(1.0-float(seed.land-b.tick+1)/m.Balance.THROW_FLIGHT,0,1)
			var trail:=PackedVector2Array()
			for i in range(7):
				var t:=lerpf(maxf(0,progress-.46),progress,i/6.0)
				trail.append(start_point.lerp(end_point,t)-Vector2(0,140*t*(1-t)))
			var point:=trail[-1]
			if progress>0:
				entry_cues.draw_polyline(trail,Color("a96e36"),5,true)
				entry_cues.draw_polyline(trail,Color("ffd991"),2.5,true)
			entry_cues.draw_set_transform(point,start_point.angle_to_point(end_point),Vector2(1.5,1))
			entry_cues.draw_circle(Vector2.ZERO,9,Color("fff1ce"),true,-1,true)
			entry_cues.draw_circle(Vector2.ZERO,7.4,Color("765039"),true,-1,true)
			entry_cues.draw_circle(Vector2.ZERO,5.8,Color("f0be62"),true,-1,true)
			entry_cues.draw_line(Vector2(-2,-1),Vector2(2,-1),Color("fff1be"),1.5,true)
			entry_cues.draw_set_transform(Vector2.ZERO)
			break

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
		var marks := PackedVector3Array()
		for fraction in [.2,.45,.7]:
			var distance: float=m.path_length(lane)*fraction
			var point: Vector2=m.enemy_position({"lane":lane,"distance":distance})
			if sockets.any(func(socket):return point.distance_squared_to(socket)<34.0*34.0):continue
			var ahead: Vector2=m.enemy_position({"lane":lane,"distance":distance+9.0})
			var behind: Vector2=m.enemy_position({"lane":lane,"distance":distance-9.0})
			if not (ahead.x==behind.x or ahead.y==behind.y):continue
			marks.append(Vector3(point.x,point.y,behind.angle_to_point(ahead)))
		route_directions.append(marks)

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
	if route_surface==null:return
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
		GroundArt.wetland(self,wetland_points,0.0 if m.state.settings.reduced_motion else elapsed)
	else:
		var aliases={"M01":["scene_garden_01","road_overlay_01"],"M02":["scene_garden_02","road_overlay_02"],"M03":["scene_garden_03","road_overlay_03"]}[b.map]
		for alias in aliases:draw_texture_rect(app.art.texture(alias),Rect2(origin,Vector2(960,540)),false)
	for i in range(m.map_data().pads.size()):
		var p=origin+m.pad_position(i)
		GroundArt.pad(self,p,is_raised_pad(i),i==selected_pad)
	if m.is_s5():
		var reduced: bool=m.state.settings.reduced_motion
		var highlight_slot := hovered_facility if reduced else facility_highlight_slot
		if app.modal_open or not app.aim_tool.is_empty():highlight_slot=-1
		for slot in range(b.route.paths.size()):
			var texture: Texture2D
			for facility in b.facilities:
				if facility.slot_id==slot:
					var alias := ("s3_root_" if facility.facility_id=="root_trap" else "s3_pod_")+("ready" if facility.state=="armed" else "used")
					texture=app.art.texture(alias)
					break
			var point: Vector2=origin+m.facility_position(slot)
			var pulse := -1.0 if reduced else fposmod(facility_light_time/FACILITY_PULSE_PERIOD+slot*.17,1.0)
			var hover := (1.0 if reduced else facility_hover_strength) if slot == highlight_slot else 0.0
			GroundArt.facility_marker(self,point,texture,hover,pulse)
	var preview_pad=selected_pad
	if not selected.is_empty() and selected_guard_id<0 and board!=null:
		var hover_pad=nearest_pad(board.get_local_mouse_position())
		if hover_pad>=0:preview_pad=hover_pad
	if not selected.is_empty() and preview_pad>=0:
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
