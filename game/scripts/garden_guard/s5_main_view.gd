extends Control

# Optional per-instance presenter. Formal and earlier stage views never install it.
var m14_present_policy:Callable
var m14_actor_measure:Callable
# M20 experiment, scoped to a single sync. Never cache mutable loadouts across ticks.
var m20_frame_outfits:=false
var m20_resolved_outfits:=0
var m20_reused_outfits:=0

const FrostRam = preload("res://scripts/garden_guard/s7_5a_frost_ram.gd")
const RegionalBoss = preload("res://scripts/garden_guard/s7_5b_regional_boss.gd")
const GroundArt=preload("res://scripts/garden_guard/s5_ground_art.gd")
const SceneryBounce=preload("res://scripts/garden_guard/s7_4_scenery_bounce.gd")
const RouteSurface=preload("res://scripts/garden_guard/s5_route_surface.gd")
const SceneTheme=preload("res://scripts/garden_guard/s5_scene_theme.gd")
const SluiceRiver=preload("res://scripts/garden_guard/s7_sluice_river.gd")
const OpeningMotion = preload("res://scripts/garden_guard/g001_opening_motion.gd")
const AuthoredVistas = preload("res://scripts/garden_guard/s7_authored_vistas.gd")
const AtmospherePilot=preload("res://scripts/garden_guard/s7_4_atmosphere_pilot.gd")
const SummerVista=preload("res://scripts/garden_guard/s7_4_summer_vista.gd")
const AtmosphereSnow=preload("res://scripts/garden_guard/s7_4_snow_demo.gd")
const Snowbank = preload("res://scripts/garden_guard/s7_g250_snowbank.gd")
const AtmosphereAncient=preload("res://scripts/garden_guard/s7_4_ancient_mist_demo.gd")
const AtmosphereSummer=preload("res://scripts/garden_guard/s7_4_summer_demo.gd")
const AtmosphereSummerLife=preload("res://scripts/garden_guard/s7_4_summer_life.gd")
const AtmosphereAutumn=preload("res://scripts/garden_guard/s7_4_autumn_demo.gd")
const LandmarkHomes=preload("res://scripts/garden_guard/s7_4_landmark_homes.gd")
const Anchor=preload("res://scripts/garden_guard/s5_scene_anchor.gd")
const Routes=preload("res://scripts/garden_guard/s5_routes.gd")
const Actor=preload("res://scripts/garden_guard/actor_view.gd")
const CastOrigins=preload("res://scripts/garden_guard/s7_cast_origins.gd")
const BattleFX=preload("res://scripts/garden_guard/s5_battle_fx.gd")
const ActiveSkillFX=preload("res://scripts/garden_guard/s5_active_skill_fx.gd")
const FunShop18=preload("res://scripts/garden_guard/m18_fun_shop.gd")
const AbstractSkins18=preload("res://scripts/garden_guard/m18_abstract_skins.gd")
const ShaderFinishes18=preload("res://scripts/garden_guard/m18_shader_finishes.gd")
const BattleFlair18=preload("res://scripts/garden_guard/m18_battle_flair.gd")
const MistField=preload("res://scripts/garden_guard/s5_mist_field.gd")
const GoalHealth=preload("res://scripts/garden_guard/s5_goal_health.gd")
const BasketTerminal = preload("res://scripts/garden_guard/s7_basket_terminal.gd")
const Kit=preload("res://scripts/garden_guard/s5_ui_kit.gd")
const ArcadeRegistry=preload("res://scripts/garden_guard/s5_arcade_registry.gd")
const Expectations = preload("res://scripts/garden_guard/s7_campaign_expectations.gd")
const MechanismUI = preload("res://scripts/garden_guard/s7_2_battle_ui.gd")
const ObjectiveHUD = preload("res://scripts/garden_guard/s7_2_objective_hud.gd")
const EscortCart = preload("res://scripts/garden_guard/s7_2_escort_cart.gd")
const PadLocalFadeShader = preload("res://scripts/garden_guard/shaders/pad_local_fade.gdshader")
const MAP_ORIGIN=Vector2(12,90)
const SIDEBAR_WIDTH := 266
const SIDEBAR_GAP := 8
const SIDEBAR_RECT := Rect2(990, 90, 266, 540)
const COMMAND_NOTE_BOUNDS := Rect2(528, 641, 300, 50)
const LEVEL_RECT := Rect2(12, 12, 294, 48)
const FOOD_RECT := Rect2(316, 14, 114, 44)
const COIN_RECT := Rect2(438, 14, 134, 44)
const MODE_STRIP := Rect2(580, 14, 212, 44)
const GROWTH_STRIP := Rect2(800, 14, 194, 44)
const ARCADE_RECT := Rect2(1002, 12, 172, 48)
const GEAR_RECT := Rect2(1184, 17, 38, 38)
const HELP_RECT := Rect2(1228, 17, 38, 38)
const SCENE_TAG_RECT := Rect2(766, 74, 206, 40)
const GOAL_TEXT := {"survive": "守住仓库", "harvest": "收获成熟作物", "escort": "护送运菜车", "dual": "守住两只粮筐"}
const GRANARY_SCALE := 1.5
const GRANARY_FRONT_DEPTH := 40.0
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
signal battle_presented(event: Dictionary)
class RecruitButton extends Button:
	var actor_id=""
	var owner_view: Control
	func _get_drag_data(_position: Vector2) -> Variant:
		if disabled or not owner_view.select_recruit(actor_id):return null
		# Both click-to-place and held dragging use the same mouse-following art.
		var preview=Control.new();preview.mouse_filter=Control.MOUSE_FILTER_IGNORE
		set_drag_preview(preview)
		return {"actor":actor_id}
class RouteUpgradeBadge extends Panel:
	func _get_tooltip(_at_position: Vector2) -> String:
		return ""
class Board extends Control:
	var owner_view: Control
	func _get_tooltip(point: Vector2) -> String:
		if not owner_view.app.aim_tool.is_empty(): return ""
		if owner_view.sealed_pad_at(point) >= 0:
			return "封禁守位 · 备战时双击，花 %d 筹备粮解锁" % owner_view.app.model.GrainPads.COST
		if owner_view.facility_target_at(point)>=0:return "路线设施"
		return owner_view.status_tooltip(point)
	func _can_drop_data(_point: Vector2, data: Variant) -> bool:
		# Let drop_actor validate the placement and explain a rejected drop.
		return data is Dictionary and data.has("actor") and owner_view.selected==data.actor and owner_view.selected_guard_id<0 and not owner_view.app.modal_open
	func _drop_data(p: Vector2, data: Variant) -> void:
		# Dropping a recruit never spends grain to unseal a pad.
		var sealed: int = owner_view.sealed_pad_at(p)
		owner_view.drop_actor(data.actor,sealed if sealed >= 0 else owner_view.nearest_pad(p))
class LevelProgress extends Control:
	const Kit=preload("res://scripts/garden_guard/s5_ui_kit.gd")
	var ratio := 0.0
	func _draw() -> void:
		draw_style_box(Kit.borderless(Color("4a2e19", 0.55), 2), Rect2(Vector2.ZERO, size))
		if ratio > 0.0:
			draw_style_box(Kit.borderless(Color("9fd367"), 2), Rect2(Vector2.ZERO, Vector2(maxf(size.x * clampf(ratio, 0.0, 1.0), 3.0), size.y)))
class StateGlyph extends Control:
	const Kit=preload("res://scripts/garden_guard/s5_ui_kit.gd")
	var kind := ""
	var ink := Kit.INK_SOFT
	var face := Kit.CREAM
	func _draw() -> void:
		var radius := minf(size.x, size.y) * .5
		var center := size * .5
		draw_circle(center, radius, face)
		draw_arc(center, radius - .5, 0, TAU, 20, Color(ink, .35), 1.0, true)
		match kind:
			"lock":
				var body := Rect2(center + Vector2(-3.4, -1.2), Vector2(6.8, 5.4))
				draw_rect(body, ink, true)
				draw_arc(center + Vector2(0, -2.4), 2.2, PI, TAU, 12, ink, 1.4, true)
			"pause":
				draw_rect(Rect2(center + Vector2(-2.4, -2.6), Vector2(1.7, 5.2)), ink, true)
				draw_rect(Rect2(center + Vector2(1.0, -2.6), Vector2(1.7, 5.2)), ink, true)
			"check":
				draw_line(center + Vector2(-3.0, 0.2), center + Vector2(-.7, 2.6), ink, 1.7, true)
				draw_line(center + Vector2(-.7, 2.6), center + Vector2(3.2, -2.8), ink, 1.7, true)
			"short":
				draw_line(center + Vector2(0, -3.2), center + Vector2(0, 1.0), ink, 1.8, true)
				draw_circle(center + Vector2(0, 3.0), 1.1, ink)
class Backdrop extends Control:
	const Kit=preload("res://scripts/garden_guard/s5_ui_kit.gd")
	const ORIGIN := Vector2(12, 90)
	func _draw() -> void:
		# Warm canopy above, quiet shelf below; the battlefield keeps its own frame.
		draw_rect(Rect2(-12, -12, 1304, 744), Color("f8efdc"))
		draw_rect(Rect2(0, 0, 1280, 72), Color("f8efdc"))
		draw_line(Vector2(0, 72), Vector2(1280, 72), Color("e2cfae"), 1.0)
		draw_rect(Rect2(0, 632, 1280, 88), Color("f8efdc"))
		draw_line(Vector2(0, 632), Vector2(1280, 632), Color("e2cfae"), 1.0)
		draw_rect(Rect2(-3, 69, 1286, 5), Color(0.55, 0.42, 0.26, .04))
		draw_rect(Rect2(ORIGIN - Vector2(3, 3), Vector2(966, 546)), Color("d5bf9c"), false, 1.0)
		draw_rect(Rect2(ORIGIN - Vector2(2, 2), Vector2(964, 544)), Color(1, 1, 1, .28), false, 1.0)

var app: Node
var nodes={}
const RaidOverlay=preload("res://scripts/garden_guard/s7_counterraid_overlay.gd")
var raid_overlay: Control
var board: Control
var actor_layer: Node2D
var road_arrow_layer: Node2D
var sluice_river: SluiceRiver
var mechanism_cues: Node2D
var escort_road_mark_layer: Node2D
var escort_road_mark_stamp := Vector4i(-1,-1,-1,-1)
var objective_hud: Control
var escort_cart: Node2D
var cast_origins: Node2D
var battle_fx: Node2D
var ko_overlay: Node2D
var _leaked_enemy_ids: Dictionary = {}
var active_skill_fx: ActiveSkillFX
var mist_field
var mist_signature := ""
var mist_bursts: Array[Dictionary] = []
var battle_tweens: Array[Dictionary] = []
const MAX_TRANSIENTS := 128
var fx_battle: Dictionary={}
var feedback_battle: Dictionary = {}
var feedback_serial := 0
var feedback_phase := ""
var hidden_battle: Dictionary = {}
var hidden_tick := -1
var hidden_wave := -1
var entry_cues: Node2D
var ambient: Node2D
var atmosphere_pilot: Node2D
var atmosphere_snow: Node2D
var snowbank: Snowbank
var atmosphere_ancient: Node2D
var atmosphere_summer: Node2D
var atmosphere_summer_life: Node2D
var summer_light: Node2D
var summer_breeze: Node2D
var atmosphere_autumn: Node2D
var atmosphere_snow_tier := -1
var atmosphere_shade: ColorRect
var scenery_feedback := SceneryBounce.new()
var detail_layer: Node2D
var ambient_clock := 0.0
var ambient_seeds: Array[Vector3] = []
var stage: Control
var hud: Label
var hint: Label
var recruit_form := ""
var command_note: Control
var start: Button
var sluice_buttons: Array[Button] = []
var sluice_status: Label
var restart_button: Button
var speed_button: Button
var food_label: Label
var coin_label: Label
var forecast: Button
var route_surface: Node2D
var crowd_badge: Node2D
var crowd_badge_revision := -1
var crowd_layout = preload("res://scripts/garden_guard/s7_enemy_crowd_layout.gd").new()
var scenery_under_clip: Control
var scenery_under_layer: Node2D
var ground_markers: Node2D
var selected=""
var guard_info: Label
var selected_guard_id=-1
var selected_pad=-1
var dragging=false
var route_key=""
var controls: Control
var plot_buttons=[]
var farm_progress: Label
var farm_order_title: Label
var farm_order_counts: Dictionary = {}
var farm_order_intro_battle := ""
var plot_styles: Dictionary
var tool_buttons=[]
const SKILL_PICK_NEAR := 55.0
var skill_pointer := Vector2.INF
var skill_aim_sample: Dictionary = {}
var skill_ground_layer: Node2D
var skill_cursor_layer: Node2D
var elapsed=0.0
var facility_light_time := 0.0
var hovered_facility := -1
var facility_highlight_slot := -1
var facility_hover_strength := 0.0
var hovered_pad := -1
var pad_highlight_slot := -1
var pad_hover_strength := 0.0
var seal_click_pad := -1
var seal_click_mission := ""
var seal_click_wave := -1
var seal_open_pad := -1
var seal_open_mission := ""
var seal_deploy_after := 0
var entry_battle: Dictionary={}
var entry_wave := -1
var entry_spawn_windows: Dictionary={}
var entry_lanes := PackedInt32Array()
var entry_light_time := 0.0
var effects=[]
var last_strike := ""
var impact_stride := 0
var granary_shake := 0.0
var skill_shake: Dictionary = {}
var skill_cues: Array[Dictionary] = []
var granary_cheer := 0.0
var granary_motes: Array[Dictionary] = []
var throw_preview: Button
var sluice_hud_route: Dictionary = {}
var route_icons: Array[Panel] = []
var route_upgrade_icon: Panel
var route_upgrade_hover: PanelContainer
var shown_route_form := ""
var shown_upgrades: Array = []
var shown_route_history: Array = []
var shown_route_large := false
const ChestnutFX=preload("res://scripts/garden_guard/s7_chestnut_fx.gd")
var chestnut_cues: Node2D
var chestnut_spawns: Array[Dictionary]=[]
var boss_arrivals: Array[Dictionary]=[]
var boss_arrival_plate: StyleBoxFlat
var boss_arrival_time: StyleBoxFlat
const SluiceThreat=preload("res://scripts/garden_guard/s7_sluice_threat_preview.gd")
var sluice_threat_rows:Array=[]
var sluice_threat_stamp:=""
var sluice_threat:Dictionary={}
var throw_spawns: Array[Dictionary]=[]
var goal_health: Dictionary={}
var health_battle: Dictionary={}
var road_samples=[]
var route_directions: Array[PackedVector3Array]=[]
var ground_details: Array[Vector3]=[]
var entry_details: Array[Vector3]=[]
var wetland_points: Array[Vector2]=[]
var decor_nodes: Array[Node2D]=[]
var _perch_owners: Dictionary = {}
var decor_shadows: Array[Dictionary]=[]
var vista_plan: Dictionary = {}
var vista_ground_nodes: Array[Sprite2D] = []
var canopy_nodes: Array[Sprite2D] = []
var occupied_pads := PackedInt32Array()
## 仓库/粮筐占用的地面矩形。装饰不能落进来：树冠压到屋顶会遮住血条，
## 也会让建筑看起来长在灌木里。
var structure_rect := Rect2()

var sample_map := ""
var scene_key := ""
var sample_route: Dictionary={}
var guard_buttons=[]
var recruit_preview: Control
var recruit_sprite: AnimatedSprite2D
var recruit_portrait: TextureRect
var recruit_art_actor := ""
var recruit_art_outfit: Dictionary = {}
var recruit_art_paths: Array = []
var recruit_art_loaded := false
var recruit_pointer := Vector2.ZERO
var preview_actor := ""
var level_chapter: Label
var level_name: Label
var level_progress: Label
var level_bar: LevelProgress
var phase_title: Label
var phase_goal: Label
var phase_dot: Control
var phase_icon: TextureRect
var roster_tag: Label
var recruit_styles := {}
var recruit_glyphs := {}
var recruit_titles := {}
var recruit_details := {}
var guard_previews := {}
var guard_profile_key := -1
var next_guard_id := ""
var start_note: Label
var skill_icons := []
var skill_names := []
var skill_states := []
var speed_note: Label
var last_phase := ""
var start_style_key := ""
var chapter_key := ""
var chapter_data := {"number": 1, "name": "主线", "cleared": 0, "total": 0, "wave": 0}
var arcade_dot: Control
var backdrop: Control
func create_route_surface() -> Node2D:
	return RouteSurface.new()

func setup(controller: Node) -> void:
	app=controller
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if not app.small_mode():rebuild()
func rebuild() -> void:
	close_guard_tip()
	sluice_hud_route = {}
	sluice_buttons.clear()
	sluice_status=null
	scenery_feedback.clear()
	for child in get_children():remove_child(child);child.queue_free()
	battle_tweens.clear()
	effects.clear()
	nodes={};plot_buttons=[];tool_buttons=[];guard_buttons=[]
	preview_actor=""
	recruit_art_actor = ""
	recruit_pointer=get_local_mouse_position()
	sample_route={}
	sample_map=""
	scene_key=""
	_perch_owners.clear()
	decor_nodes.clear()
	decor_shadows.clear()
	canopy_nodes.clear()
	occupied_pads.clear()
	ambient_seeds.clear()
	entry_wave=-1
	mist_signature=""
	mist_bursts.clear()
	entry_lanes=PackedInt32Array()
	hovered_facility=-1
	facility_highlight_slot=-1
	facility_hover_strength=0.0
	hovered_pad=-1
	pad_highlight_slot=-1
	pad_hover_strength=0.0
	recruit_styles={}
	recruit_glyphs={}
	recruit_titles={}
	recruit_details={}
	guard_previews.clear()
	guard_profile_key = -1
	next_guard_id = ""
	skill_icons=[];skill_names=[];skill_states=[]
	start_style_key=""
	chapter_key=""
	Kit.install(app.ui_theme, app.model.state.settings.large_text)
	backdrop=Backdrop.new()
	backdrop.name="MainBackdrop"
	backdrop.mouse_filter=Control.MOUSE_FILTER_IGNORE
	backdrop.z_index=-1
	add_child(backdrop)
	route_surface=create_route_surface()
	route_surface.position=MAP_ORIGIN
	route_surface.show_behind_parent=true
	add_child(route_surface)
	# Draw only on top of terrain. Foreground art is a later sibling so the
	# mill, its wheel, roofs, tree canopies and stones physically occlude water.
	var water_clip := Control.new()
	water_clip.name = "BrookSurfaceUnderScenery"
	water_clip.position = MAP_ORIGIN
	water_clip.size = Vector2(960, 540)
	water_clip.clip_contents = true
	water_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	water_clip.show_behind_parent = true
	add_child(water_clip)
	atmosphere_summer = AtmosphereSummer.new()
	atmosphere_summer.name = "AtmosphereSummer"
	atmosphere_summer.hide()
	water_clip.add_child(atmosphere_summer)
	summer_light = SummerVista.new()
	summer_light.name = "SummerSunAndShadows"
	summer_light.setup_shade_pass()
	summer_light.hide()
	water_clip.add_child(summer_light)
	scenery_under_clip = Control.new()
	scenery_under_clip.name = "SceneryUnderClip"
	scenery_under_clip.position = MAP_ORIGIN
	scenery_under_clip.size = Vector2(960, 540)
	scenery_under_clip.clip_contents = true
	scenery_under_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scenery_under_clip.show_behind_parent = true
	add_child(scenery_under_clip)
	scenery_under_layer = Node2D.new()
	scenery_under_layer.name = "SceneryUnderLayer"
	scenery_under_clip.add_child(scenery_under_layer)
	ground_markers = Node2D.new()
	ground_markers.name = "StaticGroundMarkers"
	ground_markers.show_behind_parent = true
	ground_markers.draw.connect(draw_ground_markers)
	add_child(ground_markers)
	atmosphere_shade = ColorRect.new()
	atmosphere_shade.name = "ForestNightGround"
	atmosphere_shade.position = MAP_ORIGIN
	atmosphere_shade.size = Vector2(960, 540)
	atmosphere_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	atmosphere_shade.show_behind_parent = true
	atmosphere_shade.hide()
	add_child(atmosphere_shade)
	build_global_navigation()
	build_battlefield()
	controls=Control.new();controls.mouse_filter=Control.MOUSE_FILTER_IGNORE;add_child(controls)
	if app.model.state.battle.has("sluice_lane") or app.model.state.battle.has("sluice_auto"):controls.draw.connect(draw_sluice_plaque)
	build_sidebar()
	build_battle_controls()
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
	recruit_portrait = TextureRect.new()
	recruit_portrait.position = Vector2(12, 12)
	recruit_portrait.size = Vector2(72, 72)
	recruit_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	recruit_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	recruit_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	recruit_preview.add_child(recruit_portrait)
	refresh()
	if not app.small_mode():
		update_entry_light(0.0)
		warm_recruit_art()

func warm_recruit_art() -> void:
	var paths: Array = []
	for button in guard_buttons:
		var actor: String = button.actor_id
		if not app.model.can_recruit(actor):
			continue
		paths.append_array(app.art.battle_paths(actor))
		if app.cosmetic_visuals != null:
			var outfit: Dictionary = app.model.cosmetic_shop.outfit(app.model.state.profile, actor)
			paths.append_array(app.cosmetic_visuals.equipped_art_paths(actor, "battle", outfit))
		if actor == "bigmouth":
			paths.append_array(recruit_life_paths(actor))
	app.queue_art(paths)

func warm_scene_art(map_id: String, priority: bool = false, level_id: String = "") -> void:
	var scene := SceneTheme.theme(map_id)
	var ground: Dictionary = scene.get("ground", {})
	var road: Dictionary = scene.get("road", {})
	var pad: Dictionary = scene.get("pad", {})
	var aliases := [ground.get("base", ""), ground.get("tile", ""), ground.get("soil_patch", ""),
		ground.get("moss_patch", ""), ground.get("grass_patch", ""), road.get("texture", ""),
		road.get("gravel", ""), scene.get("granary", ""), pad.get("tuft", ""), pad.get("flower", "")]
	aliases.append_array(road.get("fringe", []))
	for pool in scene.get("decor", {}).values():
		aliases.append_array(pool.get("items", []))
		aliases.append_array(pool.get("yard", []))
	if not level_id.is_empty():
		var region_id := SceneTheme.region_for_level(app.model.campaign if app != null and app.model != null else null, level_id)
		aliases.append_array(SceneTheme.visual_aliases_for_level(level_id, region_id))
		if not region_id.is_empty() and app != null and app.model != null:
			var eq_home := LandmarkHomes.equipped_skin_id(app.model.state.profile, region_id)
			if not eq_home.is_empty():
				aliases.append(eq_home)
			var def_home := LandmarkHomes.default_skin_id(region_id)
			if not def_home.is_empty():
				aliases.append(def_home)
	var paths: Array = []
	for alias in aliases:
		paths.append(app.art.config.textures.get(alias, ""))
	app.queue_art(paths, priority)

func recruit_life_paths(actor: String) -> Array:
	var paths: Array = app.art.life_paths(actor)
	if app.cosmetic_visuals != null:
		var outfit: Dictionary = app.model.cosmetic_shop.outfit(app.model.state.profile, actor)
		paths.append_array(app.cosmetic_visuals.equipped_art_paths(actor, "life", outfit))
	return paths

func recruit_life_ready(actor: String) -> bool:
	return art_paths_ready(recruit_life_paths(actor))

func art_paths_ready(paths: Array) -> bool:
	for path in paths:
		if not path.is_empty() and not ResourceLoader.has_cached(path):
			return false
	return true
func build_global_navigation() -> void:
	build_level_sign()
	var food := build_resource_chip(FOOD_RECT, Kit.Journal.texture("color/satchel"), "筹备粮", Color("eef5df"), Color("8da35f"),
		"筹备粮 · 用于布阵与施放技能，可从战场菜地和关卡补给获得。")
	food_label = food
	food.add_theme_color_override("font_color", Color("334921"))
	var food_caption := food.get_parent().get_node("ResourceCaption") as Label
	food_caption.add_theme_color_override("font_color", Color("4d6334"))
	var coin := build_resource_chip(COIN_RECT, Kit.Journal.texture("color/coin"), "金币", Color("fff8e8"), Color("e2c58b"),
		"金币 · 通过通关、小院收获和小游戏获得，用于天赋升级与装扮。")
	coin_label = coin
	coin_label.add_theme_color_override("font_color", Kit.COIN_INK)
	food_label.tooltip_text = "筹备粮"
	coin_label.tooltip_text = "金币"
	build_mode_strip()
	build_growth_strip()
	build_arcade_entry()
	var settings := Button.new()
	settings.name="SettingsButton"
	settings.position=GEAR_RECT.position
	settings.size=GEAR_RECT.size
	Kit.Journal.round_button(settings, "color/settings", 20)
	settings.focus_mode=Control.FOCUS_ALL
	settings.tooltip_text="设置 · 窗口、音量与辅助选项"
	settings.pressed.connect(app.open_settings)
	add_child(settings)
	var help := Button.new()
	help.name="MainHelpButton"
	help.position=HELP_RECT.position
	help.size=HELP_RECT.size
	Kit.Journal.round_button(help, "color/help", 20)
	help.focus_mode=Control.FOCUS_ALL
	help.tooltip_text="帮助 · 操作说明与成就"
	if app.has_method("m11_handbook_open") and app.m11_handbook_open():
		help.pressed.connect(func():app.s4_menu.guide())
	else:
		help.pressed.connect(app.s4_menu.guide)
	add_child(help)

func build_level_sign() -> void:
	var sign := Button.new()
	sign.name="LevelPlaque"
	sign.text=""
	sign.position=LEVEL_RECT.position
	sign.size=LEVEL_RECT.size
	sign.theme_type_variation="JournalSecondary"
	for state in ["normal", "disabled"]:
		sign.add_theme_stylebox_override(state, Kit.Journal.style("plaque_wood"))
	var plaque_hover := Kit.Journal.style("plaque_wood").duplicate() as StyleBoxTexture
	plaque_hover.modulate_color = Color(1.08, 1.06, 1.02)
	var plaque_pressed := Kit.Journal.style("plaque_wood").duplicate() as StyleBoxTexture
	plaque_pressed.modulate_color = Color(0.91, 0.89, 0.85)
	sign.add_theme_stylebox_override("hover", plaque_hover)
	sign.add_theme_stylebox_override("pressed", plaque_pressed)
	sign.add_theme_stylebox_override("hover_pressed", plaque_pressed)
	sign.add_theme_stylebox_override("focus", Kit.Journal.focus_ring(16))
	sign.focus_mode=Control.FOCUS_ALL
	sign.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	sign.accessibility_name="当前章节与进度"
	sign.pressed.connect(app.show_levels)
	add_child(sign)
	# 大字号会把章节行撑高，两种字号各留一套纵向节奏，牌内文字才不贴上下边
	var tall: bool = app.model.state.settings.large_text
	var chapter_top: float = 3.0 if tall else 5.0
	level_chapter=app.label(sign,"",Vector2(34,chapter_top),9)
	level_chapter.size=Vector2(138,14)
	level_chapter.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	level_chapter.clip_text=true
	level_chapter.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	var chapter_ink := Color("351b0b")
	level_chapter.add_theme_color_override("font_color",chapter_ink)
	level_chapter.add_theme_constant_override("outline_size",0)
	level_chapter.name="LevelChapter"
	level_name=app.label(sign,"",Vector2(34,21 if tall else 19),15)
	level_name.add_theme_font_override("font",Kit.font(app.ui_theme.default_font,.45))
	level_name.size=Vector2(226,20)
	level_name.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	level_name.clip_text=true
	level_name.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	level_name.add_theme_color_override("font_color",Color("fff8e6"))
	level_name.add_theme_color_override("font_outline_color",Color("6b4120"))
	level_name.add_theme_constant_override("outline_size",2)
	level_name.name="LevelName"
	level_bar=LevelProgress.new()
	level_bar.position=Vector2(34,42 if tall else 40)
	level_bar.size=Vector2(226,3)
	level_bar.mouse_filter=Control.MOUSE_FILTER_IGNORE
	sign.add_child(level_bar)
	level_progress=app.label(sign,"",Vector2(174,chapter_top),9)
	level_progress.size=Vector2(86,14)
	level_progress.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	level_progress.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	level_progress.add_theme_color_override("font_color",chapter_ink)
	level_progress.add_theme_constant_override("outline_size",0)
	level_progress.name="LevelProgress"

func build_resource_chip(rect: Rect2, icon: Texture2D, caption: String, _fill: Color, _edge: Color, tip: String) -> Label:
	var panel := Panel.new()
	panel.name="Resource_" + caption
	panel.position=rect.position
	panel.size=rect.size
	panel.mouse_filter=Control.MOUSE_FILTER_STOP
	panel.tooltip_text=tip
	var slot_style := Kit.Journal.style("res_slot").duplicate() as StyleBoxTexture
	slot_style.set_content_margin_all(0)
	panel.add_theme_stylebox_override("panel", slot_style)
	add_child(panel)
	var ring := Kit.Journal.fixed_art("res_icon_ring", Vector2(30, 30))
	ring.position = Vector2(7, 7)
	panel.add_child(ring)
	var art := TextureRect.new()
	art.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.texture=icon
	art.mouse_filter=Control.MOUSE_FILTER_IGNORE
	ring.add_child(art)
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	art.offset_left = 5
	art.offset_right = -5
	art.offset_top = 5
	art.offset_bottom = -5
	var head: Label = app.label(panel,caption,Vector2(42,3),10)
	head.name="ResourceCaption"
	head.size=Vector2(rect.size.x-48,16)
	head.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	head.clip_text=true
	head.add_theme_color_override("font_color",Kit.INK_MUTED)
	var value: Label = app.label(panel,"",Vector2(42,18),16)
	value.add_theme_font_override("font",Kit.font(app.ui_theme.default_font,.45))
	value.size=Vector2(rect.size.x-48,22)
	value.clip_text=true
	value.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	value.add_theme_color_override("font_color",Kit.INK)
	return value

func build_mode_strip() -> void:
	var strip := Panel.new()
	strip.name="ModeStrip"
	strip.position=MODE_STRIP.position
	strip.size=MODE_STRIP.size
	strip.mouse_filter=Control.MOUSE_FILTER_IGNORE
	strip.add_theme_stylebox_override("panel", Kit.Journal.style("seg_track"))
	add_child(strip)
	var entries := [["小院", "GardenModeButton", func():app.switch_mode("garden"), "小院 · 种植、收获与布置"],
		["桌宠", "PetModeButton", func():app.switch_mode("pet"), "桌宠未锁定时可拖动。右键打开菜单，点「返回游戏」回到主线。"],
		["打字", "TypingModeButton", func():app.switch_mode("typing"), "伙伴会跟着敲键和点鼠标。右键可返回游戏，有多位可选时还能更换伙伴。"]]
	for index in range(entries.size()):
		var entry: Array = entries[index]
		var button := Button.new()
		button.name=entry[1]
		button.text=entry[0]
		button.position=MODE_STRIP.position + Vector2(4 + index * 68, 4)
		button.size=Vector2(66, 36)
		button.theme_type_variation="GroupSegment"
		button.focus_mode=Control.FOCUS_ALL
		button.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
		button.tooltip_text=entry[3]
		var seg_hover := Kit.Journal.style("seg_on").duplicate() as StyleBoxTexture
		seg_hover.content_margin_left = 20
		seg_hover.content_margin_right = 4
		seg_hover.content_margin_top = 0
		seg_hover.content_margin_bottom = 0
		var seg_pressed := seg_hover.duplicate() as StyleBoxTexture
		seg_pressed.modulate_color = Color(0.95, 0.92, 0.87)
		var seg_clear := Kit.borderless(Color.TRANSPARENT, 9)
		seg_clear.content_margin_left = 20
		seg_clear.content_margin_right = 4
		button.add_theme_stylebox_override("normal", seg_clear)
		button.add_theme_stylebox_override("disabled", seg_clear)
		button.add_theme_stylebox_override("hover", seg_hover)
		button.add_theme_stylebox_override("pressed", seg_pressed)
		button.add_theme_stylebox_override("hover_pressed", seg_pressed)
		Kit.Journal.attach_centered_icon(button, ["color/house", "color/paw", "color/keyboard"][index], 15, 3)
		button.pressed.connect(entry[2])
		add_child(button)

func build_growth_strip() -> void:
	var shop := Button.new()
	shop.name="CosmeticShopButton"
	shop.text="装扮商城"
	shop.position=Vector2(GROWTH_STRIP.position.x, GROWTH_STRIP.position.y + 1)
	shop.size=Vector2(104, 42)
	shop.theme_type_variation="JournalSecondary"
	shop.add_theme_font_size_override("font_size", 13 + (2 if app.model.state.settings.large_text else 0))
	Kit.Journal.attach_centered_icon(shop, "color/shirt", 16, 4, Color.WHITE, "btn_secondary")
	for st in Kit.Journal.STATES:
		var sb := shop.get_theme_stylebox(st) as StyleBoxTexture
		sb.content_margin_left = 26
		sb.content_margin_right = 6
	shop.focus_mode=Control.FOCUS_ALL
	shop.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	shop.tooltip_text="装扮商城 · 为伙伴和场景换装"
	shop.pressed.connect(app.open_shop)
	add_child(shop)
	var talents := Button.new()
	talents.name="TalentButton"
	talents.text="天赋树"
	talents.position=Vector2(GROWTH_STRIP.position.x + 110, GROWTH_STRIP.position.y + 1)
	talents.size=Vector2(84, 42)
	talents.theme_type_variation="JournalSecondary"
	talents.add_theme_font_size_override("font_size", 13 + (2 if app.model.state.settings.large_text else 0))
	Kit.Journal.attach_centered_icon(talents, "color/skill", 16, 4, Color.WHITE, "btn_secondary")
	for st in Kit.Journal.STATES:
		var sb := talents.get_theme_stylebox(st) as StyleBoxTexture
		sb.content_margin_left = 26
		sb.content_margin_right = 6
	talents.focus_mode=Control.FOCUS_ALL
	talents.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	talents.tooltip_text="天赋树 · 用金币强化守护"
	talents.pressed.connect(func():
		if app.guide_enabled("main") and app.model.state.battle.level == "G003": app.guide_mark("talent.entry")
		app.s4_menu.talents())
	add_child(talents)

func build_arcade_entry() -> void:
	var arcade_button := Button.new()
	arcade_button.name="ArcadeMenuButton"
	arcade_button.text="游乐园"
	arcade_button.position=ARCADE_RECT.position
	arcade_button.size=ARCADE_RECT.size
	arcade_button.theme_type_variation="JournalAccent"
	arcade_button.alignment=HORIZONTAL_ALIGNMENT_CENTER
	arcade_button.add_theme_font_override("font", Kit.font(app.ui_theme.default_font, .45))
	arcade_button.add_theme_font_size_override("font_size", 19 + (2 if app.model.state.settings.large_text else 0))
	for st in Kit.Journal.STATES:
		var sb := Kit.Journal.style("btn_accent_" + st).duplicate() as StyleBoxTexture
		sb.content_margin_left = 44
		sb.content_margin_right = 24
		arcade_button.add_theme_stylebox_override(st, sb)
	arcade_button.add_theme_stylebox_override("hover_pressed", arcade_button.get_theme_stylebox("pressed"))
	arcade_button.focus_mode=Control.FOCUS_ALL
	arcade_button.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	arcade_button.tooltip_text="萝卜游乐园 · 九款小游戏与分数挑战"
	arcade_button.pressed.connect(app.open_arcade_hub)
	add_child(arcade_button)
	var badge := Kit.Journal.fixed_art("res_icon_ring", Vector2(30, 30))
	badge.position = Vector2(12, 8)
	arcade_button.add_child(badge)
	var pad_icon := TextureRect.new()
	pad_icon.texture = Kit.Journal.texture("color/gamepad")
	pad_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pad_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pad_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.add_child(pad_icon)
	pad_icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pad_icon.offset_left = 5
	pad_icon.offset_right = -5
	pad_icon.offset_top = 5
	pad_icon.offset_bottom = -5
	var chevron: Label = app.label(arcade_button,"›",Vector2(144,8),20)
	chevron.size=Vector2(20,30)
	chevron.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	chevron.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	chevron.add_theme_color_override("font_color",Color(1, .96, .86, .82))
	arcade_dot = Kit.Journal.fixed_art("badge_dot", Vector2(14, 14))
	arcade_dot.name = "ArcadePendingDot"
	arcade_dot.position = Vector2(153, 4)
	arcade_dot.tooltip_text = "有一局小游戏尚未结束，进入游乐园可继续"
	arcade_dot.hide()
	arcade_button.add_child(arcade_dot)
	if not app.editor_test_backup.is_empty():
		arcade_button.disabled=true
		arcade_button.tooltip_text="结束关卡验证后可打开小游戏"

func build_battlefield() -> void:
	board=Board.new();board.owner_view=self;board.position=MAP_ORIGIN;board.size=Vector2(960,540);board.mouse_filter=Control.MOUSE_FILTER_STOP;board.clip_contents=true;add_child(board);board.gui_input.connect(board_input)
	GroundArt.art=app.art
	board.mouse_entered.connect(func():
		var local := board.get_local_mouse_position()
		set_facility_hover(facility_target_at(local))
		set_pad_hover(pad_target_at(local)))
	board.mouse_exited.connect(func():
		set_facility_hover(-1)
		set_pad_hover(-1)
		if not app.aim_tool.is_empty():
			skill_pointer=Vector2.INF
			update_skill_reticle())
	ambient=Node2D.new()
	ambient.name="SceneAmbient"
	ambient.draw.connect(draw_ambient)
	board.add_child(ambient)
	detail_layer=Node2D.new()
	detail_layer.name="GroundDetail"
	detail_layer.draw.connect(draw_ground_details)
	board.add_child(detail_layer)
	atmosphere_pilot = AtmospherePilot.new()
	atmosphere_pilot.name = "AtmospherePilot"
	atmosphere_pilot.shade = atmosphere_shade
	atmosphere_pilot.scenery_feedback = scenery_feedback
	atmosphere_pilot.hide()
	board.add_child(atmosphere_pilot)
	atmosphere_snow = AtmosphereSnow.new()
	atmosphere_snow.name = "AtmosphereSnow"
	atmosphere_snow.hide()
	board.add_child(atmosphere_snow)
	atmosphere_ancient = AtmosphereAncient.new()
	atmosphere_ancient.name = "AtmosphereAncient"
	atmosphere_ancient.hide()
	board.add_child(atmosphere_ancient)
	atmosphere_summer_life = AtmosphereSummerLife.new()
	atmosphere_summer_life.name = "AtmosphereSummerLife"
	atmosphere_summer_life.hide()
	board.add_child(atmosphere_summer_life)
	summer_breeze = SummerVista.new()
	summer_breeze.name = "SummerMeadowBreeze"
	summer_breeze.hide()
	board.add_child(summer_breeze)
	atmosphere_autumn = AtmosphereAutumn.new()
	atmosphere_autumn.name = "AtmosphereAutumn"
	atmosphere_autumn.hide()
	board.add_child(atmosphere_autumn)
	atmosphere_snow_tier = -1
	mist_field=MistField.new()
	mist_field.name="GroundMist"
	mist_field.setup(app.art)
	board.add_child(mist_field)
	escort_road_mark_layer = null
	escort_road_mark_stamp = Vector4i(-1,-1,-1,-1)
	if app.model.state.battle.get("mechanics", {}).has("escort"):
		escort_road_mark_layer = Node2D.new()
		escort_road_mark_layer.name = "EscortRoadMarks"
		escort_road_mark_layer.material = MechanismUI.road_paint_material()
		escort_road_mark_layer.draw.connect(draw_escort_road_marks)
		board.add_child(escort_road_mark_layer)
	# Water and road paint sit under gates, chevrons, the wagon and units.
	sluice_river=null
	var model=app.model
	var river_battle: Dictionary=model.state.battle
	if model.Sluice.uses_contiguous_water(river_battle):
		sluice_river=SluiceRiver.new()
		sluice_river.name="ContinuousSluiceWater"
		var biome:=str(model.call("m32_scene_region")) if model.has_method("m32_scene_region") else SceneTheme.region_for_level(model.campaign,river_battle.level)
		sluice_river.prepare(river_battle.route.lanes,model.Sluice.fork_point(river_battle),model.Sluice._pool_center(river_battle),biome)
		board.add_child(sluice_river)
		refresh_sluice_river()
	road_arrow_layer = Node2D.new()
	road_arrow_layer.name = "RoadArrowsUnderActors"
	road_arrow_layer.hide()
	road_arrow_layer.draw.connect(draw_ground_arrows)
	board.add_child(road_arrow_layer)
	skill_ground_layer=Node2D.new()
	skill_ground_layer.name="SkillGroundMark"
	skill_ground_layer.draw.connect(draw_skill_ground)
	board.add_child(skill_ground_layer)
	var cast_ground := Node2D.new()
	cast_ground.name = "ActiveSkillGroundInk"
	board.add_child(cast_ground)
	actor_layer=Node2D.new()
	actor_layer.y_sort_enabled=true
	board.add_child(actor_layer)
	crowd_badge = preload("res://scripts/garden_guard/s7_enemy_crowd_badge.gd").new()
	crowd_badge.font = app.ui_theme.default_font
	crowd_badge.z_index = 1
	board.add_child(crowd_badge)
	crowd_badge_revision = -1
	if app.model.state.battle.has("outpost"):
		var outpost_view:=preload("res://scripts/garden_guard/s7_frontline_outpost_view.gd").new()
		actor_layer.add_child(outpost_view)
		outpost_view.setup(app)
	escort_cart = null
	if app.model.state.battle.get("goal", {}).get("kind", "") == "escort":
		escort_cart = EscortCart.new()
		escort_cart.name = "EscortCart"
		actor_layer.add_child(escort_cart)
		escort_cart.setup(app, _granary_anchor())
	mechanism_cues = null
	if MechanismUI.active(app.model.state.battle.get("mechanics", {})):
		mechanism_cues = Node2D.new()
		mechanism_cues.name = "MechanismCues"
		mechanism_cues.z_index = 3
		mechanism_cues.draw.connect(draw_mechanism_cues)
		board.add_child(mechanism_cues)

	battle_fx=BattleFX.new()
	battle_fx.z_index=2
	board.add_child(battle_fx)
	battle_fx.setup_spore_floor(actor_layer)
	ko_overlay=BattleFlair18.KOOverlay.new()
	ko_overlay.name="M18KOOverlay"
	ko_overlay.z_index=4
	board.add_child(ko_overlay)
	cast_origins=CastOrigins.new()
	cast_origins.font=app.ui_theme.default_font
	cast_origins.actor_nodes=nodes
	cast_origins.crowd_badge=crowd_badge
	cast_origins.z_index=4
	board.add_child(cast_origins)
	active_skill_fx = ActiveSkillFX.new()
	active_skill_fx.name = "ActiveSkillForeground"
	active_skill_fx.z_index = 2
	board.add_child(active_skill_fx)
	active_skill_fx.setup(cast_ground)
	entry_cues=Node2D.new()
	entry_cues.hide()
	entry_cues.draw.connect(draw_entry_cues)
	board.add_child(entry_cues)
	chestnut_cues=Node2D.new()
	chestnut_cues.name="ChestnutThreatCues"
	chestnut_cues.z_index=3
	chestnut_cues.hide()
	chestnut_cues.draw.connect(draw_chestnut_cues)
	board.add_child(chestnut_cues)
	skill_cursor_layer=Node2D.new()
	skill_cursor_layer.name="SkillPointer"
	skill_cursor_layer.z_index=4
	skill_cursor_layer.draw.connect(draw_skill_reticle)
	board.add_child(skill_cursor_layer)
	var escort: bool = app.model.state.battle.get("goal", {}).get("kind", "") == "escort"
	throw_preview=app.button(board,"远投预告",Rect2(398 if escort else 56,10,200,34),func():entry_cues.queue_redraw())
	throw_preview.theme_type_variation="JournalSecondary"
	throw_preview.toggle_mode=true
	throw_preview.tooltip_text="显示或隐藏远投来客能瞄准的守位"
	throw_preview.hide()
	route_icons.clear()
	route_upgrade_icon = make_route_icon()
	route_upgrade_icon.hide()
	route_upgrade_hover = PanelContainer.new()
	route_upgrade_hover.name = "RouteUpgradeHoverCard"
	route_upgrade_hover.position = Vector2(56, 10)
	route_upgrade_hover.z_index = 25
	route_upgrade_hover.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tooltip_base := Kit.Journal.style("panel_tooltip")
	if tooltip_base != null:
		var hover_skin := tooltip_base.duplicate() as StyleBoxTexture
		hover_skin.content_margin_left = 14
		hover_skin.content_margin_right = 14
		hover_skin.content_margin_top = 10
		hover_skin.content_margin_bottom = 10
		route_upgrade_hover.add_theme_stylebox_override("panel", hover_skin)
	else:
		var hover_style := Kit.paper(Kit.PAPER, Kit.BORDER_STRONG, 11, 1, 5)
		hover_style.content_margin_left = 14
		hover_style.content_margin_right = 14
		hover_style.content_margin_top = 10
		hover_style.content_margin_bottom = 10
		route_upgrade_hover.add_theme_stylebox_override("panel", hover_style)
	route_upgrade_hover.hide()
	board.add_child(route_upgrade_hover)
	shown_route_form = ""
	shown_upgrades.clear()
	shown_route_history.clear()
	shown_route_large = not app.model.state.settings.large_text
	refresh_route_upgrades(app.model.state.battle)
	stage=board
	build_scene_tag()

func hide_route_upgrade_hover() -> void:
	if is_instance_valid(route_upgrade_hover):
		route_upgrade_hover.hide()

func make_route_icon() -> Panel:
	var icon := RouteUpgradeBadge.new()
	icon.name="RouteUpgradeIcon" + (str(route_icons.size()) if not route_icons.is_empty() else "")
	icon.size=Vector2(36,36)
	icon.position=Vector2(12,10+40*route_icons.size())
	icon.z_index=4
	icon.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	icon.modulate.a=.9
	var skin := Kit.Journal.style("panel_card").duplicate() as StyleBoxTexture
	skin.set_content_margin_all(0)
	icon.add_theme_stylebox_override("panel",skin)
	board.add_child(icon)
	var glyph := TextureRect.new()
	glyph.position=Vector2(5,5)
	glyph.size=Vector2(26,26)
	glyph.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	glyph.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	glyph.mouse_filter=Control.MOUSE_FILTER_IGNORE
	icon.add_child(glyph)
	route_icons.append(icon)
	icon.mouse_entered.connect(_show_route_choice.bind(icon))
	icon.mouse_exited.connect(func():
		icon.modulate.a=.9
		hide_route_upgrade_hover())
	icon.gui_input.connect(func(event):
		if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
			icon.accept_event()
			hide_route_upgrade_hover()
			if app.modal_open or app.small_mode():return
			if app.guide_enabled("main") and app.guide_seen("route.pick"):app.guide_mark("route.info")
			app.s4_menu.route_upgrades())
	return icon

func _show_route_choice(icon: Panel) -> void:
	if app.modal_open or app.small_mode():return
	if is_instance_valid(app.field_guide) and app.field_guide.current=="route.info":
		app.guide_mark("route.info")
		app.field_guide.fold()
	icon.modulate.a=1
	var label := route_upgrade_hover.get_child(0) as Label if route_upgrade_hover.get_child_count() else null
	if label==null:
		label=Label.new()
		label.mouse_filter=Control.MOUSE_FILTER_IGNORE
		label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		route_upgrade_hover.add_child(label)
	label.custom_minimum_size.x=280
	label.add_theme_font_size_override("font_size",18 if shown_route_large else 16)
	label.text=icon.tooltip_text
	route_upgrade_hover.position=Vector2(56,icon.position.y)
	route_upgrade_hover.show()
	route_upgrade_hover.reset_size()

func refresh_route_upgrades(battle: Dictionary) -> void:
	if app.modal_open or not is_visible_in_tree():hide_route_upgrade_hover()
	var form: String = app.s4_menu.selected_form(battle)
	var upgrades: Array = battle.get("upgrades", [])
	var history: Array = battle.get("reward_history", [])
	var large: bool = app.model.state.settings.large_text
	if form==shown_route_form and upgrades==shown_upgrades and history==shown_route_history and large==shown_route_large:return
	shown_route_form=form
	shown_upgrades=upgrades.duplicate()
	shown_route_history=history.duplicate(true)
	shown_route_large=large
	hide_route_upgrade_hover()
	var entries: Array = app.s4_menu.route_choices(battle)
	while route_icons.size()<entries.size():make_route_icon()
	for i in route_icons.size():
		var icon := route_icons[i]
		icon.visible=i<entries.size()
		icon.tooltip_text=""
		if not icon.visible:continue
		var item: Dictionary=entries[i]
		var info: Dictionary=app.s4_menu.chosen_reward_detail(item.id,item.kind)
		icon.get_child(0).texture=app.s4_menu.result_texture(info)
		icon.tooltip_text=info.title+"\n"+info.effect
		icon.accessibility_name=icon.tooltip_text

func build_scene_tag() -> void:
	objective_hud = null
	var battle: Dictionary = app.model.state.battle
	if battle.get("goal", {}).get("kind", "") == "escort":
		objective_hud = ObjectiveHUD.new()
		objective_hud.position = MAP_ORIGIN + Vector2(56, 10)
		objective_hud.z_index = 4
		add_child(objective_hud)
		objective_hud.setup(app.model, app.ui_theme.default_font)
	var tag := Panel.new()
	tag.name="SceneStatusTag"
	tag.position=SCENE_TAG_RECT.position
	tag.size=SCENE_TAG_RECT.size
	tag.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var hud_skin := Kit.Journal.style("panel_hud")
	if hud_skin != null:
		var tag_skin := hud_skin.duplicate() as StyleBoxTexture
		tag_skin.set_content_margin_all(0)
		tag.add_theme_stylebox_override("panel", tag_skin)
	else:
		var style := Kit.paper(Color(1, .97, .90, .94), Color("ddc8a6"), 10, 1, 2)
		style.content_margin_left = 10
		tag.add_theme_stylebox_override("panel", style)
	add_child(tag)
	phase_dot=StateGlyph.new()
	phase_dot.position=Vector2(10, 12)
	phase_dot.size=Vector2(16, 16)
	phase_dot.mouse_filter=Control.MOUSE_FILTER_IGNORE
	phase_dot.visible = false
	tag.add_child(phase_dot)
	phase_icon = TextureRect.new()
	phase_icon.name = "PhaseIcon"
	phase_icon.position = Vector2(9, 10)
	phase_icon.size = Vector2(18, 18)
	phase_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	phase_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	phase_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tag.add_child(phase_icon)
	phase_title=app.label(tag,"",Vector2(34,3),12)
	phase_title.size=Vector2(162,17)
	phase_title.clip_text=true
	phase_title.add_theme_color_override("font_color",Kit.INK)
	phase_title.name="PhaseTitle"
	phase_goal=app.label(tag,"",Vector2(34,19),10)
	phase_goal.size=Vector2(166,17)
	phase_goal.clip_text=true
	phase_goal.add_theme_color_override("font_color",Kit.INK_MUTED)
	phase_goal.name="PhaseGoal"
func build_battle_controls() -> void:
	var large: bool = app.model.state.settings.large_text
	for i in range(2):
		var slot:=i
		var button:=Button.new()
		button.name="SkillSlot%d" % (i+1)
		button.text=""
		button.position=Vector2(12+188*i, 641)
		button.size=Vector2(178, 50)
		button.theme_type_variation="SkillButton"
		button.add_theme_stylebox_override("normal", Kit.Journal.style("panel_card"))
		button.add_theme_stylebox_override("disabled", Kit.Journal.style("panel_card_locked"))
		button.add_theme_stylebox_override("hover", Kit.Journal.style("panel_card_hover"))
		button.add_theme_stylebox_override("pressed", Kit.Journal.style("panel_card_selected"))
		button.add_theme_stylebox_override("focus", Kit.Journal.focus_ring(12))
		button.focus_mode=Control.FOCUS_ALL
		button.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
		button.pressed.connect(func():
			if app.model.is_s5():app.use_tool_slot(slot)
			else:app.s4_menu.command_targets(["whistle_focus","radish_aid"][slot]))
		controls.add_child(button)
		tool_buttons.append(button)
		var key := Label.new()
		key.text="Q" if i==0 else "W"
		key.position=Vector2(6,6)
		key.size=Vector2(20,20)
		key.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		key.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		key.add_theme_font_size_override("font_size",10+(2 if large else 0))
		var cap := Kit.Journal.style("keycap").duplicate() as StyleBoxTexture
		cap.content_margin_left = 2
		cap.content_margin_right = 2
		cap.content_margin_top = 1
		cap.content_margin_bottom = 3
		key.add_theme_stylebox_override("normal", cap)
		key.add_theme_color_override("font_color",Kit.INK_SOFT)
		key.mouse_filter=Control.MOUSE_FILTER_IGNORE
		button.add_child(key)
		var skill_icon:=TextureRect.new()
		skill_icon.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		skill_icon.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		skill_icon.position=Vector2(30,12)
		skill_icon.size=Vector2(26,26)
		skill_icon.mouse_filter=Control.MOUSE_FILTER_IGNORE
		button.add_child(skill_icon)
		skill_icons.append(skill_icon)
		var title: Label=app.label(button,"",Vector2(62,7),12)
		title.add_theme_font_override("font",Kit.font(app.ui_theme.default_font,.35))
		title.size=Vector2(108,18)
		title.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		title.clip_text=true
		skill_names.append(title)
		var state: Label=app.label(button,"",Vector2(62,26),10)
		state.size=Vector2(108,16)
		state.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		state.clip_text=true
		state.add_theme_color_override("font_color",Kit.INK_MUTED)
		skill_states.append(state)
	var skills := Button.new()
	skills.name="ActiveSkillsButton"
	skills.text="主动技能"
	skills.position=Vector2(380,641)
	skills.size=Vector2(140,50)
	skills.theme_type_variation="JournalSecondary"
	Kit.Journal.attach_centered_icon(skills, "color/tools", 18, 6, Color.WHITE, "btn_secondary")
	skills.focus_mode=Control.FOCUS_ALL
	skills.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	skills.tooltip_text="主动技能 · 查看技能说明与剩余次数"
	skills.pressed.connect(app.s4_menu.tools)
	controls.add_child(skills)
	command_note = Control.new()
	command_note.position = COMMAND_NOTE_BOUNDS.position
	command_note.size = COMMAND_NOTE_BOUNDS.size
	command_note.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(command_note)
	hint = app.label(command_note, "", Vector2.ZERO, 12)
	hint.size = COMMAND_NOTE_BOUNDS.size
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var paper := Kit.Journal.style("panel_well").duplicate() as StyleBoxTexture
	paper.set_content_margin_all(0)
	paper.content_margin_left = 40
	paper.content_margin_right = 10
	hint.add_theme_stylebox_override("normal", paper)
	var leaf := TextureRect.new()
	leaf.texture = Kit.Journal.texture("color/leaf")
	leaf.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	leaf.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	leaf.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint.add_child(leaf)
	leaf.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)
	leaf.offset_left = 12
	leaf.offset_right = 32
	leaf.offset_top = -10
	leaf.offset_bottom = 10
	guard_info = app.label(command_note, "", Vector2(0, 1), 13)
	guard_info.size = COMMAND_NOTE_BOUNDS.size
	guard_info.hide()
	if not app.editor_test_backup.is_empty():
		app.button(controls,"结束验证 · 返回地图编辑器",COMMAND_NOTE_BOUNDS,func():app.open_editor(app.editor_current_id))
		hint.hide()
	# A separate, secondary full restart. Never share the large play/pause hit target.
	restart_button = Button.new()
	restart_button.name = "BattleRestart"
	restart_button.text = "重新开始本关"
	restart_button.theme_type_variation = "JournalSecondary"
	restart_button.add_theme_font_size_override("font_size", 16 if large else 14)
	restart_button.position = Vector2(836, 641)
	restart_button.size = Vector2(132, 50)
	restart_button.focus_mode = Control.FOCUS_ALL
	restart_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	restart_button.tooltip_text = "从第 1 波重新布阵，操作前会再次确认"
	restart_button.pressed.connect(app.confirm_restart)
	restart_button.visible = app.model.is_s5() and app.editor_test_backup.is_empty()
	controls.add_child(restart_button)
	speed_button=Button.new()
	speed_button.name="SpeedButton"
	speed_button.text=""
	speed_button.position=Vector2(976,641)
	speed_button.size=Vector2(80,50)
	speed_button.theme_type_variation="JournalSecondary"
	speed_button.focus_mode=Control.FOCUS_ALL
	speed_button.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	speed_button.pressed.connect(app.cycle_speed)
	controls.add_child(speed_button)
	speed_note=app.label(speed_button,"1×",Vector2(0,4),18)
	speed_note.add_theme_font_override("font", Kit.font(app.ui_theme.default_font, .45))
	speed_note.size=Vector2(speed_button.size.x,26)
	speed_note.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	speed_note.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	speed_note.add_theme_color_override("font_color",Kit.INK)
	var speed_caption: Label=app.label(speed_button,"倍速",Vector2(0,29),10)
	speed_caption.size=Vector2(speed_button.size.x,15)
	speed_caption.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	speed_caption.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	speed_caption.add_theme_color_override("font_color",Kit.INK_MUTED)
	start=Button.new()
	start.name="StartGuardButton"
	start.text="开始守护"
	start.position=Vector2(1064,641)
	start.size=Vector2(192,50)
	start.add_theme_font_size_override("font_size", 17 if large else 16)
	start.theme_type_variation="JournalArcadeCTA"
	Kit.Journal.attach_centered_icon(start, "mono/play", 19, 8, Color("fff9e9"), "btn_cta")
	start.focus_mode=Control.FOCUS_ALL
	start.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	start.pressed.connect(app.start_or_resume)
	controls.add_child(start)
func select_recruit(actor: String) -> bool:
	var m: RefCounted = app.model
	var battle: Dictionary = m.state.battle
	if battle.phase != "prep":
		app.notify_battle_failure("准备期才能部署守卫")
		return false
	if not m.can_recruit(actor) or m.definition(actor).is_empty():
		return false
	if m.roster_limit_reached() and not battle.guardians.any(func(guard): return guard.hp <= 0 and m.is_balance_v2()):
		app.notify_battle_failure(m.guard_capacity_error())
		return false
	var shortfall: int = m.definition(actor).cost - battle.food
	if shortfall > 0:
		app.notify_battle_failure("筹备粮不足，还需 %d 粮" % shortfall)
		return false
	selected=actor;selected_guard_id=-1;selected_pad=-1
	update_recruit_preview()
	if not app.aim_tool.is_empty():
		refresh()
		return true
	refresh_recruit_cards(app.model.state.battle)
	hint.text=placement_hint(actor)
	guard_info.hide()
	hint.visible=app.editor_test_backup.is_empty()
	queue_redraw()
	return true

func placement_hint(actor: String) -> String:
	var m = app.model
	if actor == "bell" and m.is_balance_v2():
		return MechanismUI.bell_hint(m, m.state.battle, true) + "\n点草垫放置 · 右键取消"
	return "点草垫放置 " + m.definition(actor).name + "\n右键取消"

func update_recruit_preview() -> void:
	if not is_instance_valid(recruit_preview):return
	var carrying := not selected.is_empty() and selected_guard_id<0
	if carrying and app.model.state.battle.phase!="prep":
		cancel_drag()
		carrying=false
	recruit_preview.visible=carrying and is_visible_in_tree() and not app.small_mode() and not app.modal_open and app.aim_tool.is_empty()
	if not recruit_preview.visible:return
	recruit_preview.position=recruit_pointer-recruit_preview.size*.5+Vector2(22,-16)
	var outfit: Dictionary = app.model.cosmetic_shop.outfit(app.model.state.profile, selected)
	if recruit_art_actor != selected or recruit_art_outfit != outfit:
		recruit_art_actor = selected
		recruit_art_outfit = outfit
		recruit_art_paths = recruit_life_paths(selected)
		recruit_art_loaded = false
		app.queue_art(recruit_art_paths, true)
	if not recruit_art_loaded:
		recruit_art_loaded = art_paths_ready(recruit_art_paths)
	recruit_sprite.visible = recruit_art_loaded
	recruit_portrait.visible = not recruit_art_loaded
	if not recruit_art_loaded:
		recruit_portrait.texture = app.art.portrait(selected)
		return
	if preview_actor!=selected:
		recruit_sprite.sprite_frames=app.art.life_frames(selected)
		recruit_sprite.scale=Vector2.ONE*.75*app.art.life_render_scale(selected)
		recruit_sprite.play("held")
		preview_actor=selected
	recruit_sprite.speed_scale=0.0 if app.model.state.settings.reduced_motion else 1.0
	recruit_sprite.position=recruit_preview.size*.5
	if app.cosmetic_visuals!=null:
		app.cosmetic_visuals.apply(recruit_sprite,selected,"life",outfit,app.model.state.settings.reduced_motion)

func paper_seal_description(shield: int, form_effect: String = "") -> String:
	var effect := form_effect
	if effect.is_empty():
		effect="结界触发后，令周围 64 范围内最多 3 名来客减速 30%%，持续 2 秒；并为附近 112 范围内最近 2 名伙伴各加 %d 点护盾（持续 6 秒，总盾上限 10）。" % shield
	return "范围内有地面来客时自动布下结界，优先拦截最靠近终点的目标（冷却 6 秒）。"+effect

func guard_combat_description(actor: String, stats: Dictionary) -> String:
	if app.model.state.battle.is_empty() or app.model.is_balance_v2():
		var m=app.model;var form=m.state.battle.get("form","")
		var effect=""
		match actor:
			"bigmouth":effect="最多阻挡 %d 名地面来客，多余来客会继续前进。接战且生命低于 60%% 时减伤 30%%，持续 2 秒（冷却 8 秒）。" % stats.block
			"healer":effect="治疗范围内生命比例最低的伙伴；目标低于 35% 生命时额外多回 3 点（急救冷却 5 秒）。无伤员时不耗冷却，无法复活。"
			"longneck":effect="优先点射最靠近终点的来客。每第 %d 次攻击额外造成 %d 点伤害（本次 %d→%d），计数跨波保留。" % [stats.skill.every_attacks,stats.skill.bonus_damage,stats.damage,stats.damage+stats.skill.bonus_damage]
			"fog":effect="使范围内最多 6 名地面来客常驻减速 %d%%；满 3 名时触发浓雾，令最多 4 名来客减速 40%%，持续 2 秒（冷却 8 秒，多减速取最强）。" % roundi(stats.slow*100)
			"mushroom":effect="对主目标造成 %d 点物理伤害，并波及半径 %d 内最近 %d 名来客，各造成 %d 点伤害。" % [stats.damage,stats.splash_radius,stats.max_targets-1,roundi(stats.damage*.7) + m.growth_bonus("splash_damage")]
			"bell":effect="每 3 秒令最多 %d 名其他伙伴的普攻／治疗间隔缩短 %d%%，持续 %.1f 秒（至少有 2 名伙伴在范围内才触发，不加速技能）。" % [stats.max_targets,roundi((1.0-stats.interval_multiplier)*100),stats.buff_ticks*.05]
			"deepseek":effect="每 7 秒将同路最多 3 名未被阻挡的地面来客后推 %d 像素（精英减半），优先拦截接近终点的目标。" % stats.push
		var form_spec=m.lookup(m.rules.forms,form)
		if actor=="bigmouth" and m.Balance.single_block(m):
			var block_rule := "每次阻挡 1 名地面来客（普通、精英与首领共用名额）。"
			match m.Balance.regional_boss_block_mode(m.state.battle):
				"breakthrough": block_rule = "每次阻挡 1 名地面来客。首领遇阻施技时，第一次会停下，第二次会冲破当前防线。"
				"charge": block_rule = "每次阻挡 1 名地面来客；本关首领仅在冲锋时可被拦下。"
				"pass": block_rule = "每次阻挡 1 名地面来客；本关首领不会被拦停。"
			effect=block_rule + " 其余来客会继续前进。接战且生命低于 60% 时减伤 30%，持续 2 秒（冷却 8 秒）。"
			if form=="bigmouth_counter":effect+="\n"+m.Balance.effect(m,form)
		elif form_spec.get("actor")==actor:effect=m.Balance.effect(m,form)
		if actor=="claude":effect=paper_seal_description(stats.seal_shield,effect)
		return ("治疗%d / 次" % stats.heal if actor=="healer" else "无直接攻击" if actor=="bell" else "%s伤害%d / 次" % ["物理" if stats.damage_type=="physical" else "术式",stats.damage])+"\n"+effect
	var description=""
	var form: String=app.model.state.battle.get("form","")
	match actor:
		"bigmouth":description="近战攻击范围内的一名来客，优先迎击正在接战的来客。"
		"healer":description="不攻击；每次为范围内生命比例最低的守卫回复%d点生命。" % stats.heal
		"longneck":description="远程点射一名来客，优先攻击接近终点的目标。"
		"fog":description="单体攻击，同时使范围内地上来客减速%d%%。" % int(round(stats.slow*100))
		"mushroom":description="投掷蘑菇，对目标周围%d内最多%d名来客各造成一次伤害。" % [stats.splash_radius,stats.max_targets]
		"bell":description="不攻击；周期性为范围内伙伴补充护盾。" if form=="bell_calm" else "不攻击；周期性为范围内最多%d名攻击伙伴缩短攻击间隔。" % stats.max_targets
		"deepseek":description="远程单体攻击；自动在目标附近留下减速球印。" if form=="deepseek_pool" else "远程单体攻击；拍球震退目标同一路上的附近来客。"
		"claude":description="远程单体攻击。自动在道路上布置结界，来客进入时触发减速"+("。" if form=="claude_trap" else "，并为附近守卫提供护盾。")
	return "伤害%d / 次\n%s" % [stats.get("damage",0),description]

func cancel_drag() -> void:
	selected="";selected_guard_id=-1;dragging=false;selected_pad=-1
	if is_instance_valid(recruit_preview):recruit_preview.hide()
	if is_instance_valid(guard_info):guard_info.hide();hint.visible=app.editor_test_backup.is_empty()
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

var guard_tip: PanelContainer
var guard_tip_update: Callable

func close_guard_tip() -> void:
	guard_tip_update=Callable()
	if is_instance_valid(guard_tip):
		guard_tip.hide()
		guard_tip.queue_free()
	guard_tip=null

func _input(event: InputEvent) -> void:
	if is_instance_valid(guard_tip) and event is InputEventMouseButton and event.pressed:
		var local: Vector2 = guard_tip.get_global_transform_with_canvas().affine_inverse()*event.position
		if not Rect2(Vector2.ZERO,guard_tip.size).has_point(local):close_guard_tip()
	if not is_visible_in_tree():return
	if seal_click_pad >= 0 and event is InputEventMouseButton and event.pressed:
		var seal_point: Vector2 = board.get_global_transform_with_canvas().affine_inverse() * event.position
		if app.modal_open or not Rect2(Vector2.ZERO,board.size).has_point(seal_point):
			seal_click_pad = -1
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
				# Opening a confirmation must not clear the deployment on cancel.
				if restart_button.is_visible_in_tree() and Rect2(Vector2.ZERO, restart_button.size).has_point(
						restart_button.get_global_transform_with_canvas().affine_inverse() * event.position):
					return
				# Inspecting a future recruit must not deselect a deployed guardian.
				for preview: Button in guard_previews.values():
					if preview.is_visible_in_tree() and Rect2(Vector2.ZERO, preview.size).has_point(
							preview.get_global_transform_with_canvas().affine_inverse() * event.position):
						return
				cancel_drag()

func nearest_pad(p: Vector2) -> int:
	var result=-1;var distance=34.0
	for i in range(app.model.map_data().pads.size()):
		if app.model.GrainPads.blocked(app.model.state.battle, i):continue
		var d=p.distance_to(app.model.pad_position(i))
		if d<distance:distance=d;result=i
	return result
func sealed_pad_at(p: Vector2) -> int:
	var m = app.model
	var best := 29.0 * 29.0
	var result := -1
	for pad in m.GrainPads.sealed(m.state.battle):
		var d: float = p.distance_squared_to(m.pad_position(pad))
		if d < best:
			best = d
			result = pad
	return result

func click_grain_pad(pad: int, double_click: bool) -> void:
	var m = app.model
	var b: Dictionary = m.state.battle
	var same: bool = seal_click_pad == pad and seal_click_mission == b.id and seal_click_wave == b.wave
	seal_click_pad = pad
	seal_click_mission = b.id
	seal_click_wave = b.wave
	if app.save_failure or app.store.blocked:
		seal_click_pad = -1
		app.notify("请先处理存档问题")
		return
	if b.phase != "prep":
		seal_click_pad = -1
		app.notify("备战时才能解锁守位")
		return
	# Match the OS double-click event AND its first press, not two arbitrary
	# clicks or a second press landing on a neighboring sealed pad.
	if not (double_click and same):
		app.notify_battle_failure("双击花 %d 筹备粮解锁守位" % m.GrainPads.COST, true)
		return
	seal_click_pad = -1
	var problem: String = m.GrainPads.buy(m, pad)
	if problem.is_empty():
		seal_open_pad = pad
		seal_open_mission = b.id
		# Absorb an accidental third press without undoing the player's recruit
		# selection. A later intentional press uses the usual placement path.
		seal_deploy_after = Time.get_ticks_msec() + 240
		var instruction := board.get_node_or_null("BattleFailureFloat") as Control
		if instruction != null and instruction.get_node("Value").text.begins_with("双击花"):
			board.remove_child(instruction)
			instruction.queue_free()
		app.commit("守位已开放")
	else:app.notify_battle_failure(problem, true)

func facility_visual_position(slot: int) -> Vector2:
	var logical: Vector2 = app.model.facility_position(slot)
	if route_surface != null and app.model.is_s5():
		return route_surface.road_point(slot, logical)
	return logical

func facility_socket_at(point: Vector2) -> int:
	var m=app.model
	if not m.is_s5() or not m.facilities_open():return -1
	var slot := -1
	var best := 23.0 * 23.0
	for lane in range(m.map_data().paths.size()):
		var distance := point.distance_squared_to(facility_visual_position(lane))
		if distance < best:
			best=distance
			slot=lane
	return slot

func facility_target_at(point: Vector2) -> int:
	if app.modal_open or not app.aim_tool.is_empty():return -1
	return facility_socket_at(point)

func pad_target_at(point: Vector2) -> int:
	if app.modal_open or not app.aim_tool.is_empty() or selected_guard_id >= 0:return -1
	if not Rect2(Vector2.ZERO, board.size).has_point(point):return -1
	var sealed := sealed_pad_at(point)
	return sealed if sealed >= 0 else nearest_pad(point)

func set_pad_hover(slot: int) -> void:
	if hovered_pad == slot:return
	hovered_pad = slot
	if slot >= 0 and slot != pad_highlight_slot:
		pad_highlight_slot = slot
		pad_hover_strength = 0.0
	queue_redraw()

func set_facility_hover(slot: int) -> void:
	if hovered_facility==slot:return
	hovered_facility=slot
	if slot >= 0 and slot != facility_highlight_slot:
		facility_highlight_slot = slot
		facility_hover_strength = 0.0
	board.mouse_default_cursor_shape=Control.CURSOR_CROSS if not app.aim_tool.is_empty() else Control.CURSOR_POINTING_HAND if slot>=0 else Control.CURSOR_ARROW
	queue_redraw()

func learning_bell(battle: Dictionary) -> bool:
	return battle.level in ["G081", "G082", "G083"] and app.model.can_recruit("bell")

func drop_actor(actor: String, pad: int) -> void:
	if selected_guard_id>=0:
		if app.model.swap_guardian(selected_guard_id,pad):
			if app.guide_enabled("main"): app.guide_mark("shift")
			cancel_drag()
			# The command dock should immediately show the new reach after a move.
			var battle: Dictionary = app.model.state.battle
			var live_note: bool = battle.goal.kind == "dual" or learning_bell(battle)
			app.commit("" if live_note else "守位已调整 · 保留伤势与技能计数")
		else:app.notify_battle_failure("准备期可调整守位；战斗中守位固定")
		return
	if app.model.place(actor,pad):
		var guard_id: int=app.model.state.battle.guardians.back().id
		cancel_drag();app.commit()
		play_recruit_landing(guard_id)
	else:app.notify_battle_failure(app.model.placement_error(actor,pad))

func play_recruit_landing(guard_id: int) -> void:
	sync_actors()
	var view = nodes.get(guard_id)
	if view == null:
		return
	emit_battle_feedback({"kind":"guard_placed", "from":guard_id, "position":[view.position.x, view.position.y]})
	if app.model.state.settings.reduced_motion or not recruit_life_ready(view.actor):
		return
	var landing := AnimatedSprite2D.new()
	landing.name="RecruitLanding"
	landing.sprite_frames=app.art.life_frames(view.actor)
	landing.scale=Vector2.ONE*.68*app.art.life_render_scale(view.actor)
	landing.position=Vector2(0,view.ground_y-48*.68)
	landing.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	view.add_child(landing)
	if app.cosmetic_visuals!=null:
		app.cosmetic_visuals.apply(landing,view.actor,"life",app.model.cosmetic_shop.outfit(app.model.state.profile,view.actor),app.model.state.settings.reduced_motion)
	if view.guard_animation != null:
		view.begin_landing(landing)
	else:
		view.sprite.hide()
		landing.animation_finished.connect(func():view.sprite.show();landing.queue_free())
		landing.play("land")
## Optional test fixture, after game interactions and before decorative scenery.
var trial_click: Callable
# Optional read-only presenter installed only by an isolated trial. No test dependency.
var trial_guard_fx: Callable
var trial_guard_legacy: Callable
var trial_guard_reset: Callable

func board_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		if not app.aim_tool.is_empty():
			if skill_pointer!=event.position: app.aim_error=""
			skill_pointer=event.position
			update_skill_reticle()
		set_facility_hover(facility_target_at(event.position))
		set_pad_hover(pad_target_at(event.position))
		return
	if app.modal_open:return
	if event is InputEventMouseButton and event.pressed:
		if event.button_index==MOUSE_BUTTON_RIGHT:
			seal_click_pad = -1
			if not app.aim_tool.is_empty():
				app.cancel_aim()
				board.accept_event()
				return
			var guard=guard_at(event.position)
			cancel_drag()
			if not guard.is_empty():
				refresh()
				app.s4_menu.guardian(guard)
			board.accept_event()
			return
		if event.button_index!=MOUSE_BUTTON_LEFT:return
		var p=event.position;var m=app.model
		if not app.aim_tool.is_empty():
			seal_click_pad = -1
			skill_pointer=p
			app.aim_consumed_left=true
			board.accept_event()
			app.aim_click(p)
			update_skill_reticle()
			return
		var sealed_pad := sealed_pad_at(p)
		if sealed_pad >= 0:
			click_grain_pad(sealed_pad, event.double_click)
			board.accept_event()
			return
		seal_click_pad = -1
		var pad := nearest_pad(p)
		if pad >= 0 and pad == seal_open_pad and m.state.battle.id == seal_open_mission and Time.get_ticks_msec() < seal_deploy_after:
			board.accept_event()
			return
		seal_open_pad = -1
		if pad >= 0 and not selected.is_empty() and selected_guard_id < 0:
			drop_actor(selected, pad)
			return
		var facility_slot := facility_target_at(p)
		if facility_slot>=0:
			cancel_drag()
			set_facility_hover(-1)
			app.s4_menu.facilities(facility_slot)
			board.accept_event()
			return
		if not selected.is_empty() and selected_guard_id < 0:
			drop_actor(selected, pad)
			return
		var guard=guard_at(p)
		if not guard.is_empty():
			if selected_guard_id>=0 and selected_guard_id!=guard.id and m.is_balance_v2() and m.state.battle.phase=="prep":drop_actor(selected,guard.pad);return
			selected_pad=guard.pad;selected=guard.actor;selected_guard_id=guard.id
			refresh()
			return
		if selected_guard_id>=0 and (not m.is_balance_v2() or m.state.battle.phase!="prep"):
			cancel_drag()
			return
		if pad>=0 and not selected.is_empty():
			drop_actor(selected,pad)
			return
		if selected_guard_id>=0:
			cancel_drag()
		elif pad < 0 and trial_click.is_valid() and trial_click.call(p, event.double_click):
			board.accept_event()
			return
		elif pad < 0 and _scenery_click(p):
			board.accept_event()
			return
	queue_redraw()

func aim_point_on_field(p: Vector2) -> bool:
	if not p.is_finite() or not is_instance_valid(board) or not Rect2(Vector2.ZERO,board.size).has_point(p): return false
	for control in [throw_preview,route_upgrade_hover,guard_tip]+route_icons:
		if is_instance_valid(control) and control.is_visible_in_tree() and control.get_rect().has_point(p): return false
	return true

func skill_actor_anchor(unit: Dictionary) -> Vector2:
	if unit.has("skill_anchor"):return unit.skill_anchor
	var view: Node2D = nodes.get(unit.id)
	if is_same(fx_battle,app.model.state.battle) and is_instance_valid(view) and view.visible:
		return view.position
	return app.model.pad_position(unit.pad) if unit.has("pad") else app.model.enemy_position(unit)

func skill_aim_pick(p: Vector2) -> Dictionary:
	if not app.skill_aim_active() or not aim_point_on_field(p): return {}
	var m: RefCounted = app.model
	var b: Dictionary = m.state.battle
	if not m.active_skill_ready_to_pay(): return {}
	var id: String = app.aim_tool
	var ally := id=="radish_aid"
	var single: bool = ally or (id=="whistle_focus" and not m.new_skill_kit())
	var best_id := -1
	if single:
		var best := SKILL_PICK_NEAR * SKILL_PICK_NEAR
		for unit in b.guardians if ally else b.enemies:
			if ally:
				if unit.hp<=0 or unit.hp>=m.stats(unit.actor).hp: continue
			elif not m.targetable(unit): continue
			var foot := skill_actor_anchor(unit)
			var view = nodes.get(unit.id)
			var body_y := clampf(view.sprite.position.y,-72.0,-19.0) if is_instance_valid(view) else -32.0
			# Match both the visible body and its ground contact, not the path's
			# pre-smoothed point. Equal distances resolve by stable unit ID.
			var hit := Geometry2D.get_closest_point_to_segment(p,foot,foot+Vector2(0,body_y))
			var dist := p.distance_squared_to(hit)
			if dist < best or (dist==best and (best_id<0 or unit.id<best_id)):
				best=dist
				best_id=unit.id
		if best_id<0: return {}
	var targets: Array = m.tool_preview(id,p,best_id)
	if targets.is_empty(): return {}
	return {"id":best_id,"targets":targets}

func start_skill_aim() -> void:
	if not is_instance_valid(board): return
	set_facility_hover(-1)
	set_pad_hover(-1)
	board.mouse_default_cursor_shape=Control.CURSOR_CROSS
	skill_pointer=board.get_local_mouse_position()
	update_skill_reticle()

func end_skill_aim() -> void:
	skill_pointer=Vector2.INF
	skill_aim_sample={}
	if is_instance_valid(board): board.mouse_default_cursor_shape=Control.CURSOR_ARROW
	if is_instance_valid(skill_ground_layer): skill_ground_layer.queue_redraw()
	if is_instance_valid(skill_cursor_layer): skill_cursor_layer.queue_redraw()

func update_skill_reticle() -> void:
	if not is_instance_valid(skill_cursor_layer): return
	skill_aim_sample=skill_aim_pick(skill_pointer)
	skill_ground_layer.queue_redraw()
	skill_cursor_layer.queue_redraw()

func draw_skill_ground() -> void:
	if not app.skill_aim_active() or not aim_point_on_field(skill_pointer): return
	var warm := Color("aa7858")
	var leaf := Color("5f814e")
	var valid := not skill_aim_sample.is_empty()
	var m: RefCounted = app.model
	if m.new_skill_kit() and app.aim_tool=="whistle_focus":
		var reach: float = 174.0+(25.0 if "whistle_duration" in m.state.battle.tree else 0.0)
		var lane: Dictionary = m.CampaignSkills.cart_lane(m,skill_pointer,reach)
		if lane.get("gap",INF)<=43:
			var marks: PackedVector2Array = m.CampaignSkills.lane_span(m,lane.lane,lane.distance,reach)
			skill_ground_layer.draw_polyline(marks,Color("fff3d5",.72),8,true)
			skill_ground_layer.draw_polyline(marks,Color(leaf if valid else warm,.82),4,true)
	elif app.aim_tool not in ["whistle_focus","radish_aid","store_bolt"]:
		var radius: float = app.model.tool_radius(app.aim_tool)
		var ink := leaf if valid else warm
		for i in 12:
			var angle := TAU*i/12.0
			skill_ground_layer.draw_arc(skill_pointer,radius,angle+.04,angle+.40,8,Color(ink,.48),1.6,true)
	if valid:
		for unit in skill_aim_sample.targets:
			var foot := skill_actor_anchor(unit)
			skill_ground_layer.draw_set_transform(foot+Vector2(0,4),0,Vector2(1,.36))
			for angle in [0.0,PI]:
				skill_ground_layer.draw_arc(Vector2.ZERO,27,angle-.48,angle+.48,8,Color("fff3d5"),5,true)
				skill_ground_layer.draw_arc(Vector2.ZERO,27,angle-.48,angle+.48,8,leaf,2.5,true)
		skill_ground_layer.draw_set_transform(Vector2.ZERO)

func draw_skill_reticle() -> void:
	if not app.skill_aim_active() or not aim_point_on_field(skill_pointer): return
	var valid := not skill_aim_sample.is_empty()
	var large: bool = app.model.state.settings.large_text
	var radius := 17.0 if large else 15.0
	var paper := Color("fff1ce")
	var ink := Color("3c593d") if valid else Color("81503d")
	var accent := Color("aabe78") if valid else Color("e3ab75")
	# The actual pointer stays empty around the dot so it doesn't hide
	# the enemy, HP bar, or the underlying range / path preview.
	for i in 4:
		var angle := i*PI*.5 + PI*.25
		var half := .55 if valid else .35
		var edge := skill_pointer + Vector2.from_angle(angle)*(radius + 1.0)
		skill_cursor_layer.draw_arc(skill_pointer+Vector2(0,1.2),radius,angle-half,angle+half,11,Color("493827",.34),5.8,true)
		skill_cursor_layer.draw_arc(skill_pointer,radius,angle-half,angle+half,11,paper,5.4,true)
		skill_cursor_layer.draw_arc(skill_pointer,radius,angle-half,angle+half,11,ink,2.1,true)
		if valid:
			skill_cursor_layer.draw_circle(edge,1.45,accent,true,-1,true)
	# Leaf pair above the ring; turn inwards at the high edge of the board.
	# This moves only the decoration, never the hit anchor.
	var direction := -1.0 if skill_pointer.y > radius+12.0 else 1.0
	var bud := skill_pointer+Vector2(0,direction*(radius-.5))
	if valid:
		draw_reticle_leaf(bud,Vector2(-1,direction),Color("a6b96d"),ink,paper)
		draw_reticle_leaf(bud,Vector2(1.17,direction*1.16),Color("c4cf8b"),ink,paper)
		skill_cursor_layer.draw_circle(skill_pointer,3.15,paper,true,-1,true)
		skill_cursor_layer.draw_circle(skill_pointer,1.60,ink,true,-1,true)
	else:
		# A folded seed plus a short dash distinguish an unavailable cast even
		# in greyscale, without adding a warning box or a large red X.
		draw_reticle_leaf(bud+Vector2(-1,0),Vector2(.67,direction*.68),accent,ink,paper)
		skill_cursor_layer.draw_line(skill_pointer-Vector2(2.45,0),skill_pointer+Vector2(2.45,0),paper,4.2,true)
		skill_cursor_layer.draw_line(skill_pointer-Vector2(2.35,0),skill_pointer+Vector2(2.35,0),ink,1.42,true)

func draw_reticle_leaf(at: Vector2, axis: Vector2, fill: Color, ink: Color, paper: Color) -> void:
	var shape := PackedVector2Array()
	for p: Vector2 in [Vector2(0,0),Vector2(2.0,4.4),Vector2(5.5,7.9),Vector2(10.9,8.7),
			Vector2(11.5,7.2),Vector2(9.1,3.4),Vector2(6.0,.9),Vector2(2.1,-.2)]:
		shape.append(at+p*axis)
	var outline := shape.duplicate()
	outline.append(shape[0])
	skill_cursor_layer.draw_polyline(outline,paper,3.45,true)
	skill_cursor_layer.draw_colored_polygon(shape,fill)
	skill_cursor_layer.draw_polyline(outline,ink,1.25,true)
	skill_cursor_layer.draw_line(at+Vector2(2.5,1.45)*axis,at+Vector2(8.2,5.6)*axis,Color(ink,.77),1.02,true)

func _scenery_click(point: Vector2) -> bool:
	if not app.model.is_s5() or not Rect2(Vector2.ZERO, board.size).has_point(point):
		return false
	# Decorative props do not intercept entities, armed tools or build inputs.
	for enemy: Dictionary in app.model.state.battle.get("enemies", []):
		if int(enemy.get("hp", 0)) > 0:
			var at: Vector2 = app.model.enemy_position(enemy)
			if Rect2(at - Vector2(23, 46), Vector2(46, 55)).has_point(point):
				return false
	var reduced: bool = app.model.state.settings.reduced_motion
	var flat := scenery_feedback.pick_flat(point)
	var accepted := false
	if not flat.is_empty():
		accepted = scenery_feedback.start_flat(flat, reduced)
	else:
		var at: Vector2 = board.get_global_transform() * point
		var sprite := scenery_feedback.pick_sprite(decor_nodes, at)
		if sprite == null:
			sprite = scenery_feedback.pick_ground(vista_ground_nodes, at)
		if sprite != null:
			if not reduced:
				if atmosphere_pilot.visible:
					atmosphere_pilot.disturb(sprite, _perch_owners)
				if atmosphere_summer_life.visible:
					atmosphere_summer_life.disturb(sprite, _perch_owners)
				if is_instance_valid(snowbank):
					snowbank.disturb(sprite)
			accepted = scenery_feedback.start_sprite(sprite, reduced)
		elif not reduced and atmosphere_summer_life.visible and atmosphere_summer_life.disturb_flower(point):
			accepted = true
		else:
			if route_surface.uses_terrain_sprites:
				return false
			var terrain := str(route_surface.theme.get("ground", {}).get("terrain", ""))
			accepted = route_surface.vista_touch.start(terrain, point, scenery_feedback, reduced)
			if not accepted:
				return false
	if accepted:
		app.audio.scenery_pop()
		queue_redraw()
	return true

func build_sidebar() -> void:
	var sidebar := VBoxContainer.new()
	sidebar.name = "BattleSidebar"
	sidebar.position = SIDEBAR_RECT.position
	sidebar.size = SIDEBAR_RECT.size
	sidebar.custom_minimum_size.x = SIDEBAR_WIDTH
	sidebar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m = app.model
	var first_order := show_order_intro()
	# Keep all four sections aligned to the 540px board, including the taller first-order guide.
	var gap: int = 5 if first_order else 7 if m.state.settings.large_text else SIDEBAR_GAP
	sidebar.add_theme_constant_override("separation", gap)
	controls.add_child(sidebar)

	var overview := HBoxContainer.new()
	overview.name = "BattleOverview"
	overview.add_theme_constant_override("separation", 6)
	sidebar.add_child(overview)
	forecast = Button.new()
	forecast.name="WaveForecast"
	forecast.text=""
	forecast.custom_minimum_size.y=38
	forecast.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	forecast.theme_type_variation="JournalSecondary"
	for state in Kit.Journal.STATES:
		var wave_style := Kit.Journal.style("tab_active" if state == "pressed" else "seg_on").duplicate() as StyleBoxTexture
		wave_style.content_margin_left = 8
		wave_style.content_margin_right = 5
		forecast.add_theme_stylebox_override(state, wave_style)
	forecast.add_theme_stylebox_override("focus", Kit.Journal.focus_ring(10))
	forecast.icon=Kit.Journal.texture("color/flag")
	forecast.expand_icon=true
	forecast.add_theme_constant_override("icon_max_width",18)
	forecast.icon_alignment=HORIZONTAL_ALIGNMENT_LEFT
	forecast.alignment=HORIZONTAL_ALIGNMENT_LEFT
	forecast.add_theme_constant_override("h_separation",4)
	forecast.focus_mode=Control.FOCUS_ALL
	forecast.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	forecast.add_theme_font_size_override("font_size",13+(2 if m.state.settings.large_text else 0))
	forecast.pressed.connect(func():
		if app.guide_enabled("main") and app.model.state.battle.level == "G001" and app.model.state.battle.wave == 1: app.guide_mark("wave.info")
		app.s4_menu.wave_details())
	overview.add_child(forecast)

	var info := Button.new()
	info.name = "BattleInfo"
	var special := MechanismUI.active(m.state.battle.get("mechanics", {}))
	info.text = "本关机制" if special else "本局信息"
	info.accessibility_name = info.text
	info.tooltip_text = "查看本关机制、目标进度、本局数据和战斗资料" if special else "查看当前目标、本局数据和战斗资料"
	info.accessibility_description = info.tooltip_text
	info.custom_minimum_size = Vector2(82, 38)
	info.theme_type_variation = "JournalSecondary"
	info.focus_mode = Control.FOCUS_ALL
	info.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	info.add_theme_font_size_override("font_size", 13 + (2 if m.state.settings.large_text else 0))
	for state in Kit.Journal.STATES:
		var skin := Kit.Journal.style("btn_secondary_" + state).duplicate() as StyleBoxTexture
		skin.content_margin_left = 6
		skin.content_margin_right = 6
		skin.content_margin_top = 3
		skin.content_margin_bottom = 5
		info.add_theme_stylebox_override(state, skin)
	info.add_theme_stylebox_override("focus", Kit.Journal.focus_ring(10))
	info.pressed.connect(func(): app.s4_menu.battle_info())
	overview.add_child(info)

	recruit_form = m.state.battle.get("form", "")
	var roster := PanelContainer.new()
	roster.name="GuardRosterPanel"
	roster.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	roster.size_flags_vertical=Control.SIZE_EXPAND_FILL
	roster.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var roster_style := Kit.Journal.style("panel_paper").duplicate() as StyleBoxTexture
	roster_style.content_margin_left = 7
	roster_style.content_margin_right = 7
	roster_style.content_margin_top = 7
	roster_style.content_margin_bottom = 7
	roster.add_theme_stylebox_override("panel", roster_style)
	sidebar.add_child(roster)
	var roster_box := VBoxContainer.new()
	roster_box.mouse_filter=Control.MOUSE_FILTER_IGNORE
	roster_box.add_theme_constant_override("separation",6)
	roster.add_child(roster_box)
	var head := HBoxContainer.new()
	head.name="GuardRosterHeader"
	head.custom_minimum_size.y=22
	head.add_theme_constant_override("separation", 3)
	head.mouse_filter=Control.MOUSE_FILTER_IGNORE
	roster_box.add_child(head)
	var head_title: Label = app.label(head,"守卫营帐",Vector2.ZERO,13)
	head_title.name="GuardRosterTitle"
	head_title.add_theme_font_override("font",Kit.font(app.ui_theme.default_font,.45))
	head_title.add_theme_color_override("font_color",Kit.INK)
	head_title.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	hud=app.label(head,"",Vector2.ZERO,11)
	hud.name="GuardCapacity"
	var count_skin := Kit.Journal.style("pill_muted").duplicate() as StyleBoxTexture
	count_skin.content_margin_left = 4
	count_skin.content_margin_right = 4
	hud.add_theme_stylebox_override("normal", count_skin)
	hud.mouse_filter = Control.MOUSE_FILTER_PASS
	hud.add_theme_color_override("font_color", Kit.INK_SOFT)
	hud.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	hud.tooltip_text="已上场守卫 / 本关守卫上限"
	var head_gap := Control.new()
	head_gap.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	head_gap.mouse_filter=Control.MOUSE_FILTER_IGNORE
	head.add_child(head_gap)
	roster_tag = app.label(head,"",Vector2.ZERO,10)
	roster_tag.name="RosterPhaseTag"
	roster_tag.mouse_filter=Control.MOUSE_FILTER_PASS
	var phase_skin := Kit.Journal.style("pill_leaf").duplicate() as StyleBoxTexture
	phase_skin.content_margin_left = 5
	phase_skin.content_margin_right = 5
	roster_tag.add_theme_stylebox_override("normal", phase_skin)
	roster_tag.add_theme_color_override("font_color",Kit.LEAF_DARK)
	roster_tag.vertical_alignment=VERTICAL_ALIGNMENT_CENTER

	var recruits := sidebar_grid(roster_box, "RecruitRoster")
	recruits.size_flags_vertical=Control.SIZE_EXPAND_FILL
	for actor in m.guardian_ids_by_food():
		var g = m.lookup(m.data.guardians, actor)
		var current_definition = m.definition(g.id)
		var locked=not m.can_recruit(g.id);var unavailable=current_definition.is_empty()
		var output_type: String = GUARD_OUTPUT_TYPES[g.id]
		var btn=RecruitButton.new();btn.actor_id=g.id;btn.owner_view=self
		btn.custom_minimum_size.y=54 if first_order else 62
		btn.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		btn.size_flags_vertical=Control.SIZE_EXPAND_FILL
		btn.clip_contents=true
		btn.focus_mode=Control.FOCUS_ALL
		btn.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
		btn.disabled=locked or unavailable
		btn.accessibility_name = "招募" + str(g.name)
		btn.pressed.connect(func():select_recruit(g.id))
		btn.mouse_entered.connect(func():
			if not btn.disabled and m.state.battle.phase == "prep":
				app.queue_art(recruit_life_paths(g.id), true))
		recruits.add_child(btn);guard_buttons.append(btn)
		var frame:=Panel.new()
		frame.name = "PortraitFrame"
		var portrait_size := 34 if first_order else 38
		var frame_y := 8 if first_order else 10
		frame.position=Vector2(5, frame_y)
		frame.size=Vector2(portrait_size, portrait_size)
		frame.mouse_filter=Control.MOUSE_FILTER_IGNORE
		frame.clip_contents=true
		frame.add_theme_stylebox_override("panel",Kit.paper(Color("f5e9d2"),Color("e0cbaa"),9,1))
		btn.add_child(frame)
		var portrait:=TextureRect.new()
		portrait.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		portrait.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		portrait.name = "Portrait"
		portrait.texture=app.art.portrait(g.id)
		portrait.position=Vector2(2,2)
		portrait.size=Vector2(portrait_size - 4, portrait_size - 4)
		portrait.mouse_filter=Control.MOUSE_FILTER_IGNORE
		frame.add_child(portrait)
		var glyph:=StateGlyph.new()
		glyph.position=Vector2(30, 3)
		glyph.size=Vector2(15, 15)
		glyph.mouse_filter=Control.MOUSE_FILTER_IGNORE
		glyph.hide()
		btn.add_child(glyph)
		recruit_glyphs[g.id]=glyph
		var title: Label=app.label(btn,g.name.split("·")[-1],Vector2(47, 4),11)
		title.add_theme_font_override("font",Kit.font(app.ui_theme.default_font,.45))
		title.size=Vector2(70, 17)
		title.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		title.clip_text=true
		recruit_titles[g.id]=title
		var detail=app.label(btn, output_type, Vector2(47, 20), 10)
		detail.size=Vector2(70, 14)
		detail.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		detail.clip_text=true
		detail.name = "RecruitDetails"
		recruit_details[g.id]=detail
		var cost: Label = app.label(btn, "", Vector2(46, 36 if not first_order else 33), 10)
		cost.name = "RecruitCost"
		cost.size=Vector2(72, 18)
		cost.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		cost.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		cost.clip_text=true
		cost.add_theme_stylebox_override("normal",Kit.Journal.style("pill_leaf"))
		cost.add_theme_color_override("font_color",Kit.LEAF_DARK)

	build_farm(sidebar, m.state.battle.plots.size())
	var actions := sidebar_grid(sidebar, "BattleShortcuts")
	actions.columns=2
	actions.custom_minimum_size.y=30
	for entry in [["战役关卡", "color/map", app.show_levels, "查看关卡、章节进度和最近战报", "BattleLevels"],
			["路线设施", "color/tools", app.s4_menu.facilities, "路线设施与升级", "BattleFacilities"]]:
		var button := Button.new()
		button.text=entry[0]
		button.name = entry[4]
		button.accessibility_name = button.text
		button.accessibility_description = entry[3]
		button.theme_type_variation="JournalSecondary"
		button.custom_minimum_size.y=30
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.focus_mode=Control.FOCUS_ALL
		button.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
		button.tooltip_text=entry[3]
		button.add_theme_font_size_override("font_size",11+(2 if m.state.settings.large_text else 0))
		Kit.Journal.attach_centered_icon(button, entry[1], 13, 3, Color.WHITE, "btn_secondary")
		for st in Kit.Journal.STATES:
			var sb := button.get_theme_stylebox(st) as StyleBoxTexture
			sb.content_margin_left = 18
			sb.content_margin_right = 2
			sb.content_margin_top = 2
			sb.content_margin_bottom = 4
		if entry[4] == "BattleLevels":
			button.pressed.connect(func():
				if app.guide_enabled("main"): app.guide_mark("levels.entry"))
		button.pressed.connect(entry[2])
		actions.add_child(button)

func sidebar_grid(parent: Container, node_name: String) -> GridContainer:
	var grid := GridContainer.new()
	grid.name = node_name
	grid.columns = 2
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	parent.add_child(grid)
	return grid

func show_order_intro() -> bool:
	var battle: Dictionary = app.model.state.battle
	return battle.get("mechanics", {}).has("orders") and (
		farm_order_intro_battle == battle.id or not app.model.state.settings.get("order_intro_seen", false))

func build_farm(parent: Container, plot_count: int) -> void:
	var m: RefCounted = app.model
	var battle: Dictionary = m.state.battle
	var orders: Dictionary = battle.get("mechanics", {}).get("orders", {})
	var with_orders := not orders.is_empty()
	farm_order_counts.clear()
	var show_intro := show_order_intro()
	var farm := Panel.new()
	farm.name = "MainFarm"
	farm.custom_minimum_size.y = 177 if show_intro else 140
	farm.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	farm.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var farm_skin := Kit.Journal.style("panel_paper").duplicate() as StyleBoxTexture
	farm_skin.set_content_margin_all(0)
	farm.add_theme_stylebox_override("panel", farm_skin)
	parent.add_child(farm)
	var title: Label = app.label(farm, "菜地", Vector2(10, 5), 12)
	title.add_theme_color_override("font_color",Kit.INK_SOFT)
	farm_progress = app.label(farm, "", Vector2(70, 6), 10)
	farm_progress.size=Vector2(186,14)
	farm_progress.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	farm_progress.clip_text=true
	farm_progress.add_theme_color_override("font_color",Kit.INK_MUTED)
	farm_order_title = null
	if with_orders:
		farm_order_title = farm_progress
		farm_order_title.name = "FarmOrderStatus"
		farm_order_title.add_theme_font_size_override("font_size", 12 + (2 if m.state.settings.large_text else 0))
		farm_order_title.add_theme_font_override("font", Kit.font(app.ui_theme.default_font, .45))
		var offset := 10.0
		var chip_width := floorf((246.0 - (orders.size() - 1) * 4) / orders.size())
		for crop_id in orders:
			var chip := Panel.new()
			chip.position = Vector2(offset, 25)
			chip.size = Vector2(chip_width, 25)
			chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
			chip.add_theme_stylebox_override("panel", Kit.pill(Color("f2e1b8"), Color("d4b87c"), 7))
			farm.add_child(chip)
			var icon: TextureRect = app.picture(chip, "crop_" + crop_id, Rect2(3, 3, 18, 18))
			icon.tooltip_text = m.crop_name(crop_id)
			if orders.size() > 2:
				var crop_name: Label = app.label(chip, m.crop_name(crop_id), Vector2(24, -1), 9)
				crop_name.add_theme_color_override("font_color", Kit.INK_MUTED)
			var count: Label = app.label(chip, "", Vector2(24, 9 if orders.size() > 2 else 3), 10)
			count.size = Vector2(chip_width - 26, 15)
			count.clip_text = true
			farm_order_counts[crop_id] = count
			offset += chip_width + 4
		if show_intro:
			farm_order_intro_battle = battle.id
			if not m.state.settings.get("order_intro_seen", false) and not battle.get("editor_preview", false):
				m.state.settings.order_intro_seen = true
				app.request_save()
			var intro: Label = app.label(farm, "成熟作物可以收粮，也可以交货。\n完成本关订单后才能获胜。", Vector2(10, 135), 11)
			intro.add_theme_constant_override("line_spacing", 0)
			intro.name = "FarmOrderIntro"
			var dismiss: Button = Kit.Journal.close_button(func():
				farm_order_intro_battle = ""
				intro.hide()
				farm.get_node("DismissOrderIntro").hide()
				farm.custom_minimum_size.y = 140)
			dismiss.name = "DismissOrderIntro"
			dismiss.position = Vector2(228, 141)
			dismiss.custom_minimum_size = Vector2(26, 26)
			dismiss.size = Vector2(26, 26)
			dismiss.tooltip_text = "关闭订单引导"
			dismiss.accessibility_name = "关闭订单引导"
			farm.add_child(dismiss)
	plot_styles = {
		"empty": farm_plot_styles("panel_card", Color.WHITE),
		"growing": farm_plot_styles("panel_card", Color("f7fbe9")),
		"ripe": farm_plot_styles("panel_card_selected", Color("fff6db")),
	}
	var plot_width := floorf((246.0 - (plot_count - 1) * 6) / plot_count)
	for index in range(plot_count):
		var plot: Button = app.button(farm, "", Rect2(10 + index * (plot_width + 6), 54 if with_orders else 30, plot_width, 80 if with_orders else 100), plot_action.bind(index))
		plot.name = "Plot%d" % (index + 1)
		plot_buttons.append(plot)
		plot.gui_input.connect(func(event):
			if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
				if app.model.state.battle.phase == "prep":
					app.choose_seed(index)
					plot.accept_event())
		var title_label: Label = app.label(plot, "", Vector2(0, 2), 10)
		title_label.name = "CropName"
		title_label.size.x = plot_width
		title_label.clip_text=true
		title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var field: TextureRect = app.picture(plot, "planter", Rect2(4, 17, plot_width - 8, 26 if with_orders else 34))
		field.name = "ScenePlotSkin"
		var crop_size := 27 if with_orders else 34
		var crop: TextureRect = app.picture(plot, "sprout_icon", Rect2((plot_width - crop_size) / 2.0, 17, crop_size, crop_size))
		crop.name = "CropArt"
		var action: Label = app.label(plot, "", Vector2(0, 43 if with_orders else 55), 11)
		action.name = "PlotAction"
		action.size.x = plot_width
		action.clip_text=true
		action.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var seed_hint: Label = app.label(plot, "右键换种", Vector2(0, 62 if with_orders else 75), 9)
		seed_hint.name = "SeedHint"
		seed_hint.size.x = plot_width
		seed_hint.clip_text=true
		seed_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		seed_hint.add_theme_color_override("font_color",Kit.INK_MUTED)
		if with_orders:
			var shipment: Button = app.button(plot, "交货", Rect2(4, 59, plot_width - 8, 20), ship_plot.bind(index))
			shipment.name = "ShipCrop"
			shipment.theme_type_variation = "JournalAccent"
			shipment.add_theme_font_size_override("font_size", 11 + (2 if app.model.state.settings.large_text else 0))
			for state in Kit.Journal.STATES:
				var base_btn := Kit.Journal.style("btn_accent_" + state)
				if base_btn != null:
					var copy := base_btn.duplicate() as StyleBoxTexture
					copy.content_margin_left = 2
					copy.content_margin_right = 2
					copy.content_margin_top = 0
					copy.content_margin_bottom = 1
					shipment.add_theme_stylebox_override(state, copy)
			shipment.size = Vector2(plot_width - 8, 20)
			shipment.tooltip_text = "把这株作物交给订单（消耗作物，不会获得筹备粮）"
			shipment.hide()

func farm_plot_styles(card_id: String, tint: Color) -> Dictionary:
	var make_skin := func(id: String, color: Color) -> StyleBox:
		var base := Kit.Journal.style(id)
		if base == null:
			return Kit.paper(color, Kit.BORDER, 9, 1)
		var copy := base.duplicate() as StyleBoxTexture
		copy.set_content_margin_all(0)
		copy.modulate_color = color
		return copy
	return {
		"normal": make_skin.call(card_id, tint),
		"hover": make_skin.call("panel_card_hover", tint),
		"pressed": make_skin.call("panel_card_selected", tint),
		"hover_pressed": make_skin.call("panel_card_selected", tint),
		"disabled": make_skin.call("panel_card_locked", Color.WHITE),
		"focus": Kit.Journal.focus_ring(10),
	}

func refresh_farm(battle: Dictionary) -> void:
	var model = app.model
	var sealed: Array = model.GrainPads.sealed(battle)
	if ground_markers != null and ground_markers.get_meta("grain_sealed_pads", []) != sealed:
		ground_markers.set_meta("grain_sealed_pads", sealed.duplicate())
		ground_markers.queue_redraw()
		queue_redraw()
	var goal: Dictionary = battle.get("goal", {})
	var orders: Dictionary = battle.get("mechanics", {}).get("orders", {})
	var order_pending: bool = not orders.is_empty() and not model.orders_complete()
	if farm_order_title != null:
		var urgent: bool = battle.phase == "goal" and order_pending
		var failed: bool = goal.get("result", "") == "failed_harvest"
		farm_order_title.text = "订单未交齐" if failed else "末波已清 · 请补交" if urgent else "本关订单" if order_pending else "订单已完成 ✓"
		farm_order_title.add_theme_color_override("font_color", Kit.DANGER if failed or urgent else Kit.CLAY_DARK if order_pending else Kit.LEAF_DARK)
		if has_method("m3c_sync_order"):call("m3c_sync_order")
		for crop_id in farm_order_counts:
			var count: Label = farm_order_counts[crop_id]
			var remaining: int = model.order_remaining(crop_id)
			var shipped: int = goal.shipped.get(crop_id, 0)
			count.text = "%d/%d  缺%d" % [shipped, orders[crop_id], remaining] if remaining > 0 else "%d/%d  ✓" % [shipped, orders[crop_id]]
			if orders.size() <= 2:
				count.text = model.crop_name(crop_id) + " " + count.text
			count.add_theme_color_override("font_color", Kit.LEAF_DARK if remaining == 0 else Kit.DANGER if urgent or failed else Kit.INK)
			count.accessibility_name = "%s · %d/%d，剩余 %d 株" % [model.crop_name(crop_id), shipped, orders[crop_id], remaining]
	else:
		farm_progress.text = "已收获 %d / 2 株" % battle.get("harvest_count", 0) if goal.get("kind") == "harvest" else ""
	var can_plant: bool = battle.phase == "prep"
	var can_harvest: bool = can_plant or battle.phase == "goal"
	var profile: Dictionary = model.state.profile
	var field_texture: Texture2D = app.cosmetic_visuals.scene_image(profile, "scene_plot")
	var plot_skin: String = app.cosmetic_visuals.scene_equipped(profile, "scene_plot")
	var seed_skin: String = app.cosmetic_visuals.scene_equipped(profile, "scene_seed")
	var reduced_motion: bool = model.state.settings.reduced_motion
	var plot_neon_mat: ShaderMaterial = ShaderFinishes18.neon_material("default", 1.0, reduced_motion, 1.0) if (plot_skin == "m18_plot_neon" and AbstractSkins18.tube_revision()) else null
	var seed_neon_mat: ShaderMaterial = ShaderFinishes18.neon_material("default", 1.0, reduced_motion, 1.0) if (seed_skin == "m18_seed_neon" and AbstractSkins18.tube_revision()) else null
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
		var plot_skin_node := plot.get_node("ScenePlotSkin") as TextureRect
		plot_skin_node.texture = field_texture
		plot_skin_node.material = plot_neon_mat
		if empty:
			crop_art.texture = app.art.texture("s4_talent_early_sprout") if seed_skin.is_empty() else app.cosmetic_visuals.scene_texture("scene_seed", seed_skin, crop_id)
			crop_art.material = seed_neon_mat
		else:
			crop_art.material = null
			if ripe:
				crop_art.texture = app.art.texture("crop_" + crop_id)
			elif model.Garden.NEW_CROPS.has(crop_id) and battle.plots[index] > 0:
				crop_art.texture = app.art.texture("s5_growth_" + crop_id)
			else:
				crop_art.texture = Kit.Journal.texture("color/sprout")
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
		var growing_field: bool = not empty and not ripe and model.is_s5() and model.campaign.entries.has(battle.level)
		plot.disabled = not (can_plant or (ripe and can_harvest) or (growing_field and battle.phase == "battle"))
		if growing_field and can_plant:
			var count: int = model.HarvestWater.stock(profile)
			plot.get_node("SeedHint").visible = true
			plot.get_node("SeedHint").text = "浇水 ×%d" % count if count > 0 else "点击查看"
		elif growing_field and battle.phase == "battle":
			plot.get_node("SeedHint").visible = true
			plot.get_node("SeedHint").text = "备战可浇水"
		else:
			plot.get_node("SeedHint").text = "右键换种"
		plot.accessibility_name = title + "，" + action
		plot.tooltip_text = "左键播种%s，右键换种" % model.crop_name(crop_id) if empty and can_plant else title + " · " + action
		if growing_field and not can_plant:
			plot.tooltip_text += " · " + model.HarvestWater.PREP_ONLY
		elif growing_field:
			plot.tooltip_text += " · 点击使用 1 份浇水壶，推进一波生长" if model.HarvestWater.stock(profile) > 0 else " · 自然生长无需道具"
		if model.half_leafy_bonus(crop_id):
			plot.tooltip_text += "\n「实穗」与「多装一点」各计半粮，凑满 1 粮时发放。"
			if battle.get("leafy_bonus_remainder", 0) == 1:
				plot.tooltip_text += "已保留半粮。"
		var shipment := plot.get_node_or_null("ShipCrop") as Button
		if shipment != null:
			shipment.visible = order_pending and not empty and battle.phase in ["prep", "goal"]
			shipment.text = "补交" if battle.phase == "goal" and model.can_ship_order(index) else "交货"
			shipment.accessibility_name = "交货 · " + title

func plot_action(index: int) -> void:
	# A wave may already be logically in prep beneath the outro or another modal.
	if app.modal_open or app.wave_outro_active() or is_instance_valid(app.battle_result_effect):return
	if selected_guard_id>=0:cancel_drag()
	var m=app.model
	var was_goal: bool = m.state.battle.phase == "goal"
	if m.state.battle.plots[index] >= 0 and not m.mature(index):
		if not m.is_s5() or not m.campaign.entries.has(m.state.battle.level):
			app.notify_battle_failure(m.crop_maturity_error(index))
			return
		var reason: String = m.HarvestWater.use(m, index)
		if not reason.is_empty():
			app.notify_battle_failure(reason, true)
			return
		app.audio.sound("water")
		refresh_farm(m.state.battle)
		preload("res://scripts/garden_guard/s7_water_drops.gd").new().show_on(plot_buttons[index], m.state.settings.reduced_motion)
		app.notify("浇好啦，已经成熟，可以收获" if m.mature(index) else "浇好啦，提前一波 · " + m.crop_maturity_error(index))
		return
	if m.state.battle.plots[index]==-1:
		var planted: String = m.farm(index,false,m.state.battle.plot_crops[index])
		var follow := false
		if m.state.battle.plots[index] >= 0 and app.guide_enabled("main"):
			app.guide_mark("plant")
			follow = is_instance_valid(app.field_guide) and app.field_guide.has_prep_followup()
		if follow and app.notice_priority == 0: app.clear_notice()
		app.commit("" if follow else planted,"sow")
	else:
		var sound := "harvest" if m.state.battle.plots[index]>=m.crop(m.state.battle.plot_crops[index]).main_waves else "click"
		var harvested: int = m.state.battle.get("harvest_count", 0)
		var message: String = m.farm(index)
		var follow := false
		if m.state.battle.get("harvest_count", 0) > harvested:
			emit_battle_feedback({"kind":"crop_harvested", "plot":index})
			if app.guide_enabled("main"):
				app.guide_mark("harvest")
				follow = not was_goal and is_instance_valid(app.field_guide) and app.field_guide.has_prep_followup()
		if follow and app.notice_priority == 0: app.clear_notice()
		if app.commit("" if follow else message, sound) and was_goal and m.state.battle.phase in ["victory", "defeat"]:
			app.play_battle_result()

func ship_plot(index: int) -> void:
	var m: RefCounted = app.model
	var error: String = m.ship_order_error(index)
	if not error.is_empty():
		app.notify_battle_failure(error)
		return
	if selected_guard_id >= 0:
		cancel_drag()
	var was_goal: bool = m.state.battle.phase == "goal"
	var message: String = m.ship_order(index)
	if app.commit(message, "harvest") and was_goal and m.state.battle.phase in ["victory", "defeat"]:
		app.play_battle_result()

func defeat_focus() -> Vector2:
	var model = app.model
	var battle: Dictionary = model.state.battle
	var goal: Dictionary = battle.get("goal", {})
	match goal.get("result", ""):
		"failed_harvest", "failed_orders":
			var plot: Button = plot_buttons[0]
			return get_global_transform().affine_inverse() * plot.get_global_rect().get_center()
		"cart_lost":
			return board.position + model.enemy_position({"lane": model.escort_lane(), "distance": goal.cart.distance}) - Vector2(0, 15)
		"basket_lost":
			var lane := 0 if goal.hp[0] <= 0 else 1
			return basket_focus(lane)
	return board.position + _granary_entry() + Vector2(36, -24)

func on_sluice_selected(lane: int) -> void:
	if app.modal_open or app.model.state.battle.phase != "prep":return
	if app.model.Sluice.choose(app.model, lane):
		entry_wave = -1
		ground_markers.queue_redraw()
		update_entry_light(0.0)
		road_arrow_layer.queue_redraw()
		refresh()
	else:app.notify_battle_failure(app.model.last_error)

func refresh() -> void:
	if app==null or hud==null:return
	var m=app.model;var b=m.state.battle
	m.Sluice.refresh(self, b)
	if b.has("sluice_auto"):
		refresh_sluice_river()
		if not is_instance_valid(sluice_status):sluice_status=m.Sluice.make_auto_label(self)
		sluice_status.get_parent().show()
		m.Sluice.label_auto(sluice_status,b)
	elif is_instance_valid(sluice_status):sluice_status.get_parent().hide()

	refresh_route_upgrades(b)
	sync_goal_health()
	if selected_guard_id>=0 and not b.guardians.any(func(g):return g.id==selected_guard_id and g.pad==selected_pad):
		cancel_drag()
	refresh_roster_header(b)
	food_label.text="%d" % b.food
	var coin_text: String = m.Economy.format(m.state.profile.coins)
	if coin_label.text != coin_text:
		var font := coin_label.get_theme_font("font")
		var font_size := 15 + (2 if m.state.settings.large_text else 0)
		while font_size > 10 and font.get_string_size(coin_text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > coin_label.size.x:
			font_size -= 1
		coin_label.add_theme_font_size_override("font_size", font_size)
		coin_label.text = coin_text
	refresh_level_sign()
	var wave_count: int=m.level().waves.size()
	var queue: Array = m.wave_queue()
	var enemy_count: int=queue.size()
	forecast.text="第 %d/%d 波 · %d 只 ›" % [mini(b.wave+1,wave_count),wave_count,enemy_count]
	forecast.disabled=enemy_count==0
	forecast.tooltip_text="" if forecast.disabled else "查看波次详情"
	if m.is_balance_v2() and not forecast.disabled:
		var upcoming=[];var lower=b.tick if b.phase=="battle" else 0
		for spawn in queue:
			if spawn.at_tick>=lower and spawn.at_tick<=lower+160:upcoming.append("第%d路 %.2f秒 %s%s" % [spawn.lane+1,(spawn.at_tick-lower)*.05,m.definition(spawn.enemy,false).name," · 精英" if spawn.get("elite",false) else ""])
		forecast.tooltip_text="未来8秒入口预告\n"+"\n".join(upcoming)
		forecast.set_meta(&"tooltip_summary", "未来 8 秒内有 %d 批来客将入场 · 点击查看完整波次与来客属性" % upcoming.size())
	var pressure: Array = b.get("mechanics", {}).get("dual", {}).get("pressure", [])
	if b.wave < pressure.size() and not forecast.disabled:
		forecast.tooltip_text = str(pressure[b.wave]) + "\n" + forecast.tooltip_text
		forecast.set_meta(&"tooltip_summary", str(pressure[b.wave]))
	if speed_note!=null:speed_note.text=str(app.speed)+"×"
	refresh_start(b)
	refresh_farm(b)
	if b.has("counterraid_choice"):
		if not is_instance_valid(raid_overlay) or raid_overlay.get_parent()!=board:
			raid_overlay=RaidOverlay.new();board.add_child(raid_overlay);raid_overlay.setup(self)
		raid_overlay.sync(b)
	elif is_instance_valid(raid_overlay):raid_overlay.hide()
	refresh_skills(b)
	refresh_recruit_cards(b)
	refresh_phase_tag(b)
	fit_automatic_sluice_hud(b)
	var skill_keys := PackedStringArray()
	var equipped_tools: Array = b.get("tools", ["whistle_focus", "radish_aid"])
	for i in range(equipped_tools.size()):
		if not str(equipped_tools[i]).is_empty() and m.tool_open(equipped_tools[i]):
			skill_keys.append("Q" if i == 0 else "W")
	var shortcut := "/".join(skill_keys) + " 瞄准 · 左键释放 · " if not skill_keys.is_empty() else ""
	var aim_note: String = app.aim_error if not app.aim_error.is_empty() else ("战斗已暂停" if app.paused else "瞄准时战斗继续")
	hint.text="左键释放 · 右键 / Esc 取消\n" + aim_note if not app.aim_tool.is_empty() else "已暂停 · 空格或「继续守护」恢复\n右键守卫查看属性" if b.phase=="battle" and app.paused else "右键守卫查看属性 / 移除\n" + shortcut + "空格暂停"
	if not selected.is_empty() and selected_guard_id<0 and app.aim_tool.is_empty():
		hint.text=placement_hint(selected)
	elif selected.is_empty() and app.aim_tool.is_empty() and m.is_balance_v2():
		if b.phase == "prep":
			if b.goal.kind == "dual" and not queue.is_empty():
				hint.text = MechanismUI.basket_forecast(m, b, queue)
			elif b.level == m.GrainPads.LEGACY_LEVEL and b.wave == 0 and not m.GrainPads.sealed(b).is_empty() 					and b.get("campaign_snapshot", {}).get("level", {}).has(m.GrainPads.FIELD):
				hint.text = "叶芽木签 · 双击花 %d 粮开守位\n蓝色草垫可以直接布阵" % m.GrainPads.COST
			elif learning_bell(b):
				hint.text = MechanismUI.bell_hint(m, b, false) + "\n点守卫，再点草垫就能换位"
		elif b.phase == "battle" and b.get("mechanics", {}).has("boss"):
			var focus_hint := MechanismUI.boss_focus_hint(m, b)
			if not focus_hint.is_empty():
				hint.text = focus_hint
	var inspected: Array=b.guardians.filter(func(g):return g.id==selected_guard_id and g.hp>0)
	guard_info.visible=not inspected.is_empty() and app.editor_test_backup.is_empty()
	hint.visible=not guard_info.visible and app.editor_test_backup.is_empty()
	if guard_info.visible:
		var guard: Dictionary=inspected[0]
		var stats=m.guardian_stats(guard) if m.is_s5() else m.stats(guard.actor)
		var action="治疗 %d" % stats.heal if guard.actor=="healer" else "节拍辅助" if guard.actor=="bell" else "伤害 %d" % stats.damage
		guard_info.text=m.definition(guard.actor).name+"\n生命 %d/%d · 范围 %d · %s" % [guard.hp,stats.hp,stats.radius,action]
		var conditions:=BattleFX.statuses(guard,b.tick)
		if not conditions.is_empty():
			guard_info.text+="\n"+" · ".join(conditions.map(func(id):return BattleFX.NAMES[id]))
		elif m.is_balance_v2() and b.phase == "prep":
			guard_info.text = "%s · %d/%d · 范围 %d · %s\n点空草垫移位，点另一位守卫换位" % [m.definition(guard.actor).name, guard.hp, stats.hp, stats.radius, action]
	if arcade_dot!=null:
		arcade_dot.visible=not app.small_mode() and not ArcadeRegistry.session_kind(m.state.camp).is_empty()
	update_recruit_preview()
	sync_scene()
	sync_canopy_occlusion(b.guardians)
	queue_redraw()

func refresh_start(battle: Dictionary) -> void:
	if start==null:return
	start.text={"prep":"开始守护","battle":"继续守护" if app.paused else "暂停","reward":"待领奖 · 选卡","victory":"下一关 / 结算","defeat":"查看失败复盘","goal":"收获成熟作物"}.get(battle.phase,"继续")
	var key: String = "%s:%s" % [battle.phase, str(app.paused and battle.phase == "battle")]
	start.tooltip_text={"prep":"开始本波守护 · 空格","battle":"恢复守护 · 空格" if app.paused else "暂停守护 · 空格","reward":"选择一张改良卡继续","victory":"继续下一关或结算","defeat":"查看失败原因与本局详情，选择如何重打","goal":"收获成熟作物推进目标"}.get(battle.phase,"继续守护")
	if app.model.CounterRaid.awaiting(battle):
		start.text="反攻途中" if battle.has("counterraid_order") else "先派萝卜队"
		start.tooltip_text="队伍抵达窝点后就能开战" if battle.has("counterraid_order") else "在战场上方选择一座窝点"
	if battle.phase == "goal" and battle.get("mechanics", {}).has("orders"):
		start.text = "交付剩余订单"
		start.tooltip_text = "在右侧菜地点击已成熟作物的「交货」"
	if key==start_style_key:return
	start_style_key=key
	var family := "btn_cta"
	var ink := Color("fff9e9")
	var icon_id := "mono/play"
	match battle.phase:
		"battle":
			if not app.paused:
				family = "btn_secondary"
				ink = Kit.INK
				icon_id = "mono/pause"
		"reward":
			family = "btn_accent"
		"victory":
			family = "btn_accent"
		"defeat":
			family = "btn_danger"
			ink = Color("7d3427")
			icon_id = "color/play"
	Kit.Journal.attach_centered_icon(start, icon_id, 19, 8, ink, family)
	start.add_theme_stylebox_override("focus", Kit.Journal.focus_ring(14))
	start.add_theme_color_override("font_color",ink)
	start.add_theme_color_override("font_hover_color",ink)
	start.add_theme_color_override("font_pressed_color",ink)
	start.add_theme_color_override("font_focus_color",ink)

func _start_style(state: String, fill: Color, edge: Color, hover: Color) -> StyleBoxFlat:
	var style: StyleBoxFlat
	match state:
		"hover": style=Kit.paper(hover, edge, 13, 1, 7)
		"pressed": style=Kit.paper(fill.darkened(.10), edge.darkened(.08), 13, 1, 2)
		"disabled": style=Kit.paper(Color("d3cdbd"), Color("bdb5a2"), 13, 1, 0)
		"focus": style=Kit.outline(Color("f4e2ac"), 13, 2)
		_: style=Kit.paper(fill, edge, 13, 1, 5)
	style.content_margin_left=14
	style.content_margin_right=14
	return style

func refresh_level_sign() -> void:
	if level_name==null:return
	var m=app.model
	var level: Dictionary=m.level()
	var id: String=level.get("id","")
	var signature := "%s:%d" % [id, m.state.profile.cleared.size()]
	if chapter_key!=signature:
		chapter_key=signature
		chapter_data={"number":1,"name":"主线","cleared":0,"total":0,"wave":0}
		if level.has("chapter"):
			chapter_data.number=int(level.get("chapter",1))
			chapter_data.name=str(level.get("chapter_name","主线"))
		if m.campaign.positions.has(id) and not m.campaign.sample_entries.has(id):
			var visit: Dictionary = m.campaign.journey_pages[int(m.campaign.visit_index[id])]
			var entries: Array = visit.levels
			if visit.early:
				chapter_data.visit_title = SceneTheme.Journey.title(visit)
			chapter_data.total = entries.size()
			for entry in entries:
				if entry.id in m.state.profile.cleared:
					chapter_data.cleared += 1
	level_chapter.text="第 %d 章 · %s" % [chapter_data.number, chapter_data.name]
	if chapter_data.has("visit_title"):
		level_chapter.text = str(chapter_data.visit_title)
	if m.campaign.sample_entries.has(id) and MechanismUI.active(level.get("mechanics", {})):
		level_chapter.text = "隔离样板 · " + id
	var label_name: String = str(level.get("name",""))
	level_name.text=label_name if not label_name.is_empty() else "主线战场"
	var ratio := 0.0
	if chapter_data.total>0:
		ratio=float(chapter_data.cleared)/float(chapter_data.total)
		level_progress.text="已守 %d / %d" % [chapter_data.cleared, chapter_data.total]
	else:
		var waves: int=maxi(m.level().waves.size(),1)
		ratio=float(mini(m.state.battle.wave,waves))/float(waves)
		level_progress.text="第 %d 波" % mini(m.state.battle.wave+1,waves)
	var sign: Button=level_name.get_parent()
	var detail := "%s\n%s · %s" % [level_chapter.text, level_name.text, level_progress.text]
	if sign.accessibility_description != detail:
		sign.accessibility_description=detail
		sign.tooltip_text="%s\n查看主线关卡" % detail
	level_bar.ratio=ratio
	level_bar.queue_redraw()

func refresh_phase_tag(battle: Dictionary) -> void:
	if phase_title==null:return
	if is_instance_valid(objective_hud):
		objective_hud.refresh()
	var waves: int=app.model.level().waves.size()
	var title := "准备阶段"
	var goal := "目标 · " + str(GOAL_TEXT.get(battle.get("goal",{}).get("kind",""),"守住萝卜田"))
	var tone := Kit.LEAF
	var glyph := "check"
	var icon_id := "color/clock"
	match str(battle.phase):
		"prep":
			title="准备阶段"
			goal="从右侧招募，点草垫布阵"
			icon_id="color/clock"
		"battle":
			if app.paused:
				title="已暂停"
				goal="点「继续守护」恢复战斗"
				tone=Kit.GOLD
				glyph="pause"
				icon_id="mono/pause"
			else:
				title="第 %d / %d 波 · 交战中" % [mini(battle.wave+1,waves),waves]
				tone=Kit.CLAY
				glyph="pause"
				icon_id="color/sword"
		"goal":
			title="收获阶段"
			goal="收下成熟作物推进目标"
			tone=Kit.WHEAT
			icon_id="color/sprout"
		"reward":
			title="选择改良"
			goal="挑一张卡，准备下一波"
			tone=Kit.GOLD
			icon_id="color/star"
		"victory":
			title="守护成功"
			goal="查看战果与奖励"
			tone=Kit.LEAF
			icon_id="color/check"
		"defeat":
			title="守护失败"
			goal="查看本局详情，再试一次"
			tone=Kit.DANGER
			icon_id="color/warning"
	phase_title.text=title
	var progress := MechanismUI.progress_text(app.model, battle)
	phase_goal.text=progress if not progress.is_empty() else goal
	phase_goal.tooltip_text=MechanismUI.progress_text(app.model, battle, false) if not progress.is_empty() else ""
	phase_title.add_theme_color_override("font_color",tone.darkened(.25))
	phase_dot.kind=glyph
	phase_dot.ink=tone.darkened(.25)
	phase_dot.face=tone.lightened(.72)
	phase_dot.queue_redraw()
	if is_instance_valid(phase_icon):
		var tex := Kit.Journal.texture(icon_id)
		phase_icon.texture = tex
		phase_icon.modulate = tone.darkened(.2) if icon_id.begins_with("mono/") else Color.WHITE
		phase_icon.visible = tex != null
		phase_dot.visible = tex == null

func refresh_skills(battle: Dictionary) -> void:
	var m=app.model
	for i in range(tool_buttons.size()):
		var key: String="Q" if i==0 else "W"
		var id: String=battle.tools[i] if m.is_s5() else ["whistle_focus","radish_aid"][i]
		var spec: Dictionary=m.tool_spec(id)
		var display_name: String="哨声集火" if id=="whistle_focus" and not m.is_s5() else str(spec.get("name","未装备" if id.is_empty() else id))
		# Focus outlasts the cast and can remain active after the final charge.
		# Read simulation ticks so pausing and speed changes preserve the duration.
		var focusing := false
		if id == "whistle_focus" and battle.phase == "battle" and battle.get("focus_id", -1) >= 0:
			var remaining: int = battle.focus_until - battle.tick
			if remaining > 0 and battle.enemies.any(func(e): return e.id == battle.focus_id and e.hp > 0):
				display_name = "哨声 · 集火%d秒" % ceili(remaining / 20.0)
				focusing = true
		skill_icons[i].texture=app.art.texture(spec.get("icon","tools_icon")) if not id.is_empty() else null
		skill_names[i].text=display_name
		var left: int=battle.get("commands_left",0)
		var cost: int=m.active_skill_food_cost() if m.is_s5() else 0
		var by_grain: bool=m.is_s5() and m.uses_grain_skills()
		var aiming: bool=not id.is_empty() and app.aim_tool==id
		var enough: bool=not m.is_s5() or battle.food>=cost
		var unlocked: bool=not m.is_s5() or (not id.is_empty() and m.tool_open(id))
		var state := "ready"
		var caption := "剩 %d 次" % left
		var color := Kit.LEAF_DARK
		if id.is_empty():
			state="off"
			caption="点此装备技能" if by_grain and battle.phase=="prep" else "准备时到主动技能装备"
			color=Kit.INK_MUTED
		elif not unlocked:
			state="off"
			var gate: String = spec.get("gate",m.campaign.progression.tools_after.get(id,""))
			var target := Expectations.level_label(m, gate)
			caption = "通关%s后开放" % target if not target.is_empty() else "暂未开放"
			if gate in m.state.profile.cleared:
				caption = "下次出征可用"
			color=Kit.INK_MUTED
		elif aiming:
			state="aim"
			caption="左键确认 · 右键取消"
			color=Kit.CLAY_DARK
		elif battle.phase!="battle":
			state="off"
			caption="本关首放 1 粮" if by_grain and cost==1 and battle.phase=="prep" else "开战后每次 %d 粮" % cost if battle.phase == "prep" and cost > 0 else "开战后可用"
			color=Kit.INK_MUTED
		elif left<=0 and not by_grain:
			state="off"
			caption="本波次数已用完"
			color=Kit.INK_MUTED
		elif not enough:
			state="short"
			caption="筹备粮不足 · 需 %d" % cost
			color=Kit.DANGER
		elif m.is_s5():
			caption=("首放 1 粮" if cost==1 else "每次 2 粮") if by_grain else "剩 %d 次 · %d 粮" % [left,cost]
		skill_states[i].text=caption
		skill_states[i].add_theme_color_override("font_color",color)
		skill_names[i].add_theme_color_override("font_color",Kit.LEAF_DARK if focusing else Kit.INK if state in ["ready","aim"] else Kit.INK_MUTED)
		skill_icons[i].modulate=Color(1,1,1,1) if state in ["ready","aim"] else Color(.78,.75,.70,.8)
		tool_buttons[i].disabled=not (by_grain and battle.phase=="prep") and (not unlocked or battle.phase!="battle" or (not by_grain and left<=0) or not enough)
		var instruction := caption
		if unlocked:
			instruction = "按 %s 瞄准，在战场上左键释放。右键或 Esc 取消。" % key
			if id == "whistle_focus":
				instruction = ("按 %s 瞄准，左键点道路。" if m.new_skill_kit() else "按 %s 瞄准，左键集火瞄准点附近最近的来客。") % key
			elif id == "radish_aid":
				instruction = "按 %s 瞄准，左键救治瞄准点附近最近的受伤守卫。" % key
			instruction += ("\n成功释放消耗 %d 粮；有粮即可再次使用。" if by_grain else "\n消耗 %d 粮和 1 次共享次数。") % cost
		if by_grain and battle.phase=="prep":instruction="点击或按 %s 调整装备；战斗时瞄准释放。" % key
		tool_buttons[i].tooltip_text = instruction if id.is_empty() else m.tool_effect(id) + "\n" + instruction
		tool_buttons[i].accessibility_name=display_name+"，"+caption
		if tool_buttons[i].get_meta("visual_state","")==state:continue
		tool_buttons[i].set_meta("visual_state",state)
		var normal := Kit.Journal.style("panel_card")
		var hover := Kit.Journal.style("panel_card_hover")
		var pressed := Kit.Journal.style("panel_card_selected")
		var disabled_box := Kit.Journal.style("panel_card_locked")
		match state:
			"aim":
				normal = Kit.Journal.style("panel_card_selected")
				hover = normal
				pressed = normal
			"short":
				var short_box := Kit.Journal.style("panel_card_locked").duplicate() as StyleBoxTexture
				short_box.modulate_color = Color("fcebe5")
				normal = short_box
				hover = short_box
				pressed = short_box
				disabled_box = short_box
			"off":
				normal = disabled_box
				hover = disabled_box
				pressed = disabled_box
		tool_buttons[i].add_theme_stylebox_override("normal", normal)
		tool_buttons[i].add_theme_stylebox_override("hover", hover)
		tool_buttons[i].add_theme_stylebox_override("pressed", pressed)
		tool_buttons[i].add_theme_stylebox_override("hover_pressed", pressed)
		tool_buttons[i].add_theme_stylebox_override("disabled", disabled_box)

# The battle snapshot is authoritative for recruitment. The profile is only used
# for explaining why an unlocked partner must wait for the next expedition.
func _guard_condition(actor: String, permissions: Array) -> String:
	var m: RefCounted = app.model
	var profile: Dictionary = m.state.profile
	if actor in permissions:
		return "下次出征可用"
	if m.campaign != null:
		var gate: String = m.campaign.progression.recruit_after.get(actor, "")
		if actor in m.campaign.progression.initial or gate in profile.cleared:
			return "下次出征可用"
		var label := Expectations.level_label(m, gate)
		if not label.is_empty():
			return "通关" + label
	return "暂未开放"

func _make_guard_preview_button(card: RecruitButton, frame: Control) -> Button:
	var preview := Button.new()
	preview.name = "GuardPreview_" + card.actor_id
	preview.text = "预览"
	preview.alignment = HORIZONTAL_ALIGNMENT_LEFT
	preview.focus_mode = Control.FOCUS_ALL
	preview.mouse_filter = Control.MOUSE_FILTER_STOP
	preview.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	preview.add_theme_font_size_override("font_size", 11 if app.model.state.settings.large_text else 10)
	for state in ["normal", "hover", "pressed", "hover_pressed"]:
		var box := Kit.borderless() if state == "normal" else Kit.outline(Kit.LEAF, 10, 1)
		box.content_margin_left = 10
		box.content_margin_top = frame.size.y + 1
		preview.add_theme_stylebox_override(state, box)
		preview.add_theme_color_override("font_color" if state == "normal" else "font_" + state + "_color", Kit.LEAF_DARK)
	preview.add_theme_color_override("font_focus_color", Kit.LEAF_DARK)
	preview.add_theme_stylebox_override("focus", Kit.Journal.focus_ring(10))
	card.add_child(preview)
	preview.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	preview.pressed.connect(show_guard_preview.bind(card.actor_id))
	guard_previews[card.actor_id] = preview
	return preview

func _sync_guard_card(card: RecruitButton, definition: Dictionary, permissions: Array) -> void:
	var m: RefCounted = app.model
	var actor: String = card.actor_id
	var spec: Dictionary = m.lookup(m.data.guardians, actor)
	var frame := card.get_node("PortraitFrame") as Panel
	var portrait := frame.get_node("Portrait") as TextureRect
	var cost := card.get_node("RecruitCost") as Label
	var preview: Button = guard_previews.get(actor)
	if not card.disabled:
		if preview != null:
			preview.hide()
		portrait.modulate = Color.WHITE
		frame.position.y = roundf((card.size.y-frame.size.y)*.5)
		cost.text = "%d粮" % definition.cost
		card.tooltip_text = "%s\n%s · %s\n%s" % [spec.name, cost.text, GUARD_OUTPUT_TYPES[actor], guard_combat_description(actor, m.stats(actor))]
		card.accessibility_description = card.tooltip_text
		return
	var condition := _guard_condition(actor, permissions)
	var pending := condition == "下次出征可用"
	var near := actor == next_guard_id
	portrait.modulate = Color(.94, .93, .92, .91) if near or pending else Color(.43, .41, .40, .67)
	frame.position.y = 3
	cost.text = condition.replace(" ", "")
	var pill := Kit.Journal.style("pill_leaf" if near or pending else "pill_muted").duplicate() as StyleBoxTexture
	pill.set_content_margin_all(0)
	cost.add_theme_stylebox_override("normal", pill)
	cost.add_theme_font_size_override("font_size", 11 if app.model.state.settings.large_text else 10)
	cost.add_theme_color_override("font_color", Kit.LEAF_DARK if near or pending else Kit.INK_SOFT)
	card.accessibility_description = condition if pending else condition + "后开放" if condition.begins_with("通关") else condition
	card.tooltip_text = "%s · %s\n%s" % [spec.name, GUARD_OUTPUT_TYPES[actor], card.accessibility_description]
	if preview == null:
		preview = _make_guard_preview_button(card, frame)
	preview.show()
	preview.tooltip_text = card.tooltip_text + " · 查看守卫预览"
	preview.accessibility_name = "预览" + str(spec.name)
	preview.accessibility_description = card.accessibility_description
	preview.set_meta("next_guard", near)

func _leave_guard_preview(actor: String) -> void:
	app.close_modal()
	update_recruit_preview()
	var preview: Button = guard_previews.get(actor)
	if is_instance_valid(preview) and preview.is_visible_in_tree():
		preview.grab_focus()

func show_guard_preview(actor: String, back: Callable = Callable()) -> void:
	var m: RefCounted = app.model
	var spec: Dictionary = m.lookup(m.data.guardians, actor)
	if spec.is_empty() or not GUARD_OUTPUT_TYPES.has(actor):
		return
	var body: VBoxContainer = app.s4_menu.page("守卫预览", false, false, 600)
	body.name = "GuardPreviewPage"
	app.modal_back = back if back.is_valid() else _leave_guard_preview.bind(actor)
	update_recruit_preview()
	var surface := PanelContainer.new()
	Kit.Journal.apply_surface(surface, "panel_card")
	body.add_child(surface)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	surface.add_child(row)
	var image := TextureRect.new()
	image.name = "GuardPreviewPortrait"
	image.texture = app.art.portrait(actor)
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.custom_minimum_size = Vector2(118, 118)
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(image)
	var copy := VBoxContainer.new()
	copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	copy.alignment = BoxContainer.ALIGNMENT_CENTER
	copy.add_theme_constant_override("separation", 8)
	row.add_child(copy)
	var heading: Label = app.s4_menu.text(copy, "%s · %s" % [spec.name, GUARD_OUTPUT_TYPES[actor]], 19)
	heading.add_theme_font_override("font", Kit.font(app.ui_theme.default_font, .45))
	heading.add_theme_color_override("font_color", Kit.INK)
	var item := Expectations.guard_item(m, actor)
	var ability: String = item.get("effect", spec.get("role", GUARD_OUTPUT_TYPES[actor]))
	if not m.definition(actor).is_empty():
		ability = guard_combat_description(actor, m.stats(actor)).get_slice("\n", 1)
	var effect: Label = app.s4_menu.text(copy, ability, 15)
	effect.name = "GuardPreviewEffect"
	effect.add_theme_color_override("font_color", Kit.INK_SOFT)
	var condition := _guard_condition(actor, m.state.profile.get("campaign_recruits", m.state.profile.unlocked))
	if m.can_recruit(actor) and not m.definition(actor).is_empty():
		condition = "准备阶段可招募"
	elif condition.begins_with("通关"):
		var remaining: int = item.get("remaining", -1)
		condition += "后开放"
		if remaining > 0:
			condition = "再通关 %d 关 · " % remaining + condition
	var gate: Label = app.s4_menu.text(copy, condition, 16)
	gate.name = "GuardPreviewCondition"
	gate.add_theme_color_override("font_color", Kit.LEAF_DARK)

	var close: Button = app.s4_menu.menu_button(app.modal_actions, "返回" if back.is_valid() else "关闭预览", app.back_or_close_modal)
	close.name = "GuardPreviewBack"
	close.focus_mode = Control.FOCUS_ALL
	close.focus_next = close.get_path()
	close.focus_previous = close.get_path()
	close.grab_focus()

# The header is a single 252px row, not a free-width status paragraph.
# Derived campaign views supply their own recruitment rules once; do not apply the
# legacy count/phase strings first, as that would repeatedly invalidate this VBox.
func refresh_roster_header(battle: Dictionary) -> void:
	var cap:int=app.model.team_cap()
	var count:int=battle.guardians.size()
	var prep:bool=battle.phase=="prep"
	set_roster_labels("守卫 %d/%d" % [count,cap], "已上场守卫 / 本关守卫上限",
		Kit.CLAY_DARK if count>=cap else Kit.LEAF_DARK,
		"备战期 · 可招募" if prep else "战斗中不可招募",
		"准备阶段可招募和调整守位。" if prep else "本波结束后才能再次布阵；点击场上伙伴可查看范围。",
		Kit.LEAF_DARK if prep else Kit.CLAY_DARK)

func set_roster_labels(count_text:String,count_tip:String,count_ink:Color,status_text:String,status_tip:String,status_ink:Color)->void:
	if hud.text!=count_text:hud.text=count_text
	if hud.tooltip_text!=count_tip:
		hud.tooltip_text=count_tip;hud.accessibility_description=count_tip
	if hud.get_theme_color("font_color")!=count_ink:hud.add_theme_color_override("font_color",count_ink)
	if roster_tag.text!=status_text:roster_tag.text=status_text
	if roster_tag.tooltip_text!=status_tip:
		roster_tag.tooltip_text=status_tip;roster_tag.accessibility_description=status_tip
	if roster_tag.get_theme_color("font_color")!=status_ink:roster_tag.add_theme_color_override("font_color",status_ink)

func refresh_recruit_cards(battle: Dictionary) -> void:
	if roster_tag==null:return
	var m=app.model
	var prep: bool=battle.phase=="prep"
	var profile: Dictionary = m.state.profile
	var permissions: Array = profile.get("campaign_recruits", profile.unlocked)
	var profile_key := hash([permissions, profile.cleared.size(), profile.coins, profile.get("growth_ranks", {}),
		battle.get("growth_ranks", {})])
	var changed: bool = guard_profile_key != profile_key or recruit_form != battle.get("form", "")
	if changed:
		guard_profile_key = profile_key
		recruit_form = battle.get("form", "")
		next_guard_id = Expectations.next_guard(m).get("target_id", "")
	for btn: RecruitButton in guard_buttons:
		var actor: String = btn.actor_id
		var definition: Dictionary = m.definition(actor)
		var cost: int = definition.get("cost", 0)
		var locked_now: bool = not m.can_recruit(actor) or definition.is_empty()
		if changed or btn.disabled != locked_now or not btn.has_meta("visual_state") or btn.get_meta("recruit_price", -1) != cost:
			btn.set_meta("recruit_price", cost)
			btn.disabled = locked_now
			_sync_guard_card(btn, definition, permissions)
		var state := "ready"
		if locked_now:
			state="locked"
		elif selected==actor and selected_guard_id<0:
			state="selected"
		elif not prep:
			state="battle"
		elif battle.food<cost:
			state="short"
		var glyph: StateGlyph=recruit_glyphs.get(actor)
		if glyph!=null:
			glyph.kind={"selected":"check","short":"short","battle":"pause","locked":"lock"}.get(state,"")
			glyph.visible=not str(glyph.kind).is_empty()
			glyph.ink=Kit.INK_SOFT if state!="short" else Kit.DANGER
			glyph.face=Kit.CREAM if state!="short" else Color("fbe3d8")
			glyph.queue_redraw()
		var title: Label=recruit_titles.get(actor)
		var detail: Label=recruit_details.get(actor)
		if title!=null:
			title.add_theme_color_override("font_color",Kit.INK if state in ["ready","selected"] else Kit.INK_MUTED if state=="short" else Color("86765f"))
		if detail!=null:
			detail.add_theme_color_override("font_color",Kit.LEAF_DARK if state=="selected" else Kit.INK_MUTED)
		if btn.get_meta("visual_state","")!=state:
			btn.set_meta("visual_state",state)
			var normal_id := "panel_card"
			var hover_id := "panel_card_hover"
			var tint := Color.WHITE
			match state:
				"short":
					tint = Color("f7ece4")
				"locked":
					normal_id = "panel_card_locked"
					hover_id = "panel_card_locked"
				"selected":
					normal_id = "panel_card_selected"
					hover_id = "panel_card_selected"
				"battle":
					tint = Color("f4f0e6")
			var normal_box := Kit.Journal.style(normal_id).duplicate() as StyleBoxTexture
			normal_box.set_content_margin_all(0)
			normal_box.modulate_color = tint
			var hover_box := Kit.Journal.style(hover_id).duplicate() as StyleBoxTexture
			hover_box.set_content_margin_all(0)
			hover_box.modulate_color = tint
			var pressed_box := Kit.Journal.style("panel_card_selected").duplicate() as StyleBoxTexture
			pressed_box.set_content_margin_all(0)
			btn.add_theme_stylebox_override("normal", normal_box)
			btn.add_theme_stylebox_override("hover", hover_box)
			btn.add_theme_stylebox_override("pressed", pressed_box)
			btn.add_theme_stylebox_override("hover_pressed", pressed_box)
			btn.add_theme_stylebox_override("disabled", normal_box)
			btn.add_theme_stylebox_override("focus", Kit.Journal.focus_ring(10))
			var cost_label: Label=btn.get_node_or_null("RecruitCost") as Label
			if cost_label!=null and cost_label.visible and not locked_now:
				var pill_id := "pill_leaf"
				var pill_ink := Kit.LEAF_DARK
				match state:
					"short":
						pill_id = "pill_rose"; pill_ink = Kit.DANGER
					"battle":
						pill_id = "pill_muted"; pill_ink = Kit.INK_MUTED
					"selected":
						pill_id = "pill_leaf"; pill_ink = Kit.LEAF_DARK
				cost_label.add_theme_stylebox_override("normal", Kit.Journal.style(pill_id))
				cost_label.add_theme_color_override("font_color", pill_ink)
		btn.modulate = Color.WHITE if state != "locked" or actor == next_guard_id else Color(.94,.92,.88,1)
		btn.accessibility_name="%s，%s" % [title.text if title!=null else actor, btn.accessibility_description if state=="locked" else "可招募" if state=="ready" else "筹备粮不足" if state=="short" else "已选中" if state=="selected" else "战斗中不可招募"]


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
	var m=app.model;var b=m.state.battle;var used := {}
	var awake := battle_presentation_awake()
	if hidden_tick >= 0 and not presentation_hidden():
		if is_same(hidden_battle, b) and (hidden_tick != b.tick or hidden_wave != b.wave):
			clear_battle_transients()
			for actor in nodes.values():
				if actor.guard_animation != null and actor.guard_animation.state not in Actor.GuardAnimation.TERMINAL:
					actor.guard_animation.enter(&"idle", &"idle", 0.0)
					actor.guard_animation.hurt_left = 0.0
					actor.deferred_action = &""
					actor.end_landing()
		hidden_battle = {}
		hidden_tick = -1
	if not is_same(fx_battle,b):
		crowd_layout.clear()
		crowd_badge_revision = -1
		if not fx_battle.is_empty():
			for node in nodes.values():node.queue_free()
			nodes.clear()
			clear_battle_transients()
		fx_battle=b
	if not is_same(feedback_battle, b):
		reset_feedback(b)
	elif feedback_phase != b.phase:
		feedback_phase = b.phase
		emit_battle_feedback({"kind":"battle_phase", "phase":b.phase, "wave":b.wave})
	var paths: Array = m.map_data().paths if not b.enemies.is_empty() else []
	if awake and m.is_s5():
		crowd_layout.update(b, route_surface.actor_routes)
	var guard_max_hp := {}
	var frame_outfits:Dictionary={}
	for e in b.guardians+b.enemies:
		used[e.id] = true
		var guardian: bool = e.has("pad")
		var first_frame: bool=not nodes.has(e.id)
		if first_frame:
			var view = FrostRam.new() if FrostRam.matches(b,e) else (RegionalBoss.new() if RegionalBoss.matches(b,e) else Actor.new())
			view.m14_head_metric=m14_actor_measure
			actor_layer.add_child(view);view.setup(app.art,e.actor if guardian else m.definition(e.actor,false).get("actor",e.actor),1.02 if e.has("boss") else .68,guardian);nodes[e.id]=view
			view.grounded=m.is_s5() and guardian
			view.show_bar = not e.has("boss")
			if view.grounded:
				view.enable_guard_animation()
		var view=nodes[e.id]
		var route: RouteSurface.ActorRoute
		var segment := 0
		if not guardian and int(e.lane) < route_surface.actor_routes.size():
			route = route_surface.actor_routes[int(e.lane)]
			segment = route.segment(e.distance)
		view.armor=0 if guardian else m.enemy_armor(e)
		if view.armor>0 and view.armor_texture==null:view.armor_texture=app.art.texture("armor_icon")
		if not guardian:
			# The directional enemy artwork faces left at its original orientation.
			if e.pose!="support_cast":
				if route != null:
					view.sprite.flip_h = bool(route.facing[segment])
				else:
					view.sprite.flip_h = enemy_faces_right(paths[int(e.lane)], e.distance)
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
			elif e.actor==m.Balance.CHESTNUT and e.pose in ["windup","attack"]:
				var chestnut_target: int=e.get("ember_mark",-1)
				if chestnut_target<0:
					for shot in b.get("ember_shots",[]):
						if shot.from==e.id:
							chestnut_target=shot.to
							break
				if chestnut_target>=0:
					for friend in b.guardians:
						if friend.id==chestnut_target:
							view.sprite.flip_h=m.pad_position(friend.pad).x>m.enemy_position(e).x
							break
		if view.grounded:
			var raised: bool=is_raised_pad(e.pad)
			view.ground_y=-2.0 if raised else 3.0
			view.sprite.self_modulate=Color("ffecd7") if b.map=="M03" else Color("faf3e1")
			view.shadow_color=Color("625840") if raised else Color("536047")
		if app.cosmetic_visuals != null:
			var outfit: Dictionary
			if m20_frame_outfits and frame_outfits.has(e.actor):
				outfit=frame_outfits[e.actor]
				m20_reused_outfits+=1
			else:
				outfit=m.cosmetic_shop.outfit(m.state.profile, e.actor)
				if m20_frame_outfits:
					frame_outfits[e.actor]=outfit
					m20_resolved_outfits+=1
			var reduced: bool = m.state.settings.reduced_motion
			if not view.checked_outfit or outfit != view.applied_outfit or reduced != view.applied_reduced:
				app.cosmetic_visuals.apply(view.sprite, e.actor, "battle", outfit, reduced)
				if m.is_s5(): view.finish_battle_sprite(outfit)
				view.applied_outfit = outfit.duplicate()
				view.applied_reduced = reduced
				view.checked_outfit = true
		# Resolve before passing the fraction to the accessory: the first guardian
		# of a species otherwise always read 100% until it was nearly dead.
		if guardian and not guard_max_hp.has(e.actor):
			guard_max_hp[e.actor] = m.stats(e.actor).hp
		var rig = view.sprite.get_meta("cosmetic_rig", null) if view.sprite.has_meta("cosmetic_rig") else null
		if is_instance_valid(rig):
			rig.m20_skip_empty_pose = m20_frame_outfits
			rig.presentation_paused = not awake
			var compact_fx: bool = bool(m.state.settings.get("battle_cosmetic_fx_compact", false))
			var denom := maxf(1.0, float(e.get("max_hp", 1)))
			var ratio := clampf(float(e.hp) / denom, 0.0, 1.0)
			if guardian and guard_max_hp.has(e.actor):
				ratio = clampf(float(e.hp) / maxf(1.0, float(guard_max_hp[e.actor])), 0.0, 1.0)
			rig.set_m18_combat_context(ratio, true, compact_fx, b.enemies.size() > 14, not guardian and not e.has("boss"))
		view.visible=e.hp>0
		if not guardian and m.is_s5():cast_origins.sync_role(e,int(b.tick),b.has("sluice_auto") and e.get("slow",0.0)>0.0 and e.get("burrow_state","")!="underground")
		var max_hp: float
		if guardian:
			view.position = m.pad_position(e.pad)
			if first_frame and view.guard_animation != null:
				view.face_nearest_entry(m.map_data().paths)
			max_hp = guard_max_hp[e.actor]
		else:
			if awake or first_frame:
				view.position = route.logical_point_at(e.distance, segment) if route != null else m.enemy_position(e)
			max_hp = e.max_hp if e.has("max_hp") else ceil(m.definition(e.actor,false).hp * b.get("hp_multiplier", 1))
		view.hp=float(e.hp)/max_hp;view.shield=e.get("shield",0);view.underground=e.get("burrow_state","")=="underground";view.reduced_motion=m.state.settings.reduced_motion
		if route != null and (awake or first_frame):
			var distance: float=view.rendered_distance(e.distance,b.tick,app.accumulator/m.STEP)
			var adjusted := route.point_at(distance)
			adjusted += crowd_layout.sample(e.id, app.accumulator/m.STEP)
			view.position += (adjusted - view.position).limit_length(RouteSurface.MAX_ACTOR_OFFSET)
		var conditions:=BattleFX.statuses(e,b.tick) if m.is_s5() else [] as Array[String]
		if view.underground:conditions.clear()
		if "frozen" in view.statuses and not "frozen" in conditions and guardian and b.phase == "battle" and hidden_tick < 0 and not presentation_hidden() and not view.reduced_motion:
			battle_fx.cast("thaw", view.position + Vector2(0,view.ground_y), 22, [], .38)
		view.brass_slow_font=app.ui_theme.default_font if guardian and "attack_down" in conditions else null
		view.set_statuses(conditions)
		var frozen: bool="frozen" in conditions
		view.presentation_awake = awake and not frozen
		view.combat_speed=app.speed if view.presentation_awake else 0.0
		if view.support_art and e.pose=="move":
			view.animation_pace=(1.22 if "move_up" in conditions else 1.0)*(1.0-e.get("slow",0.0))
		if view.guard_animation != null:
			sync_guard_animation(view, e, b, first_frame)
		elif not frozen or first_frame:
			var shown_pose:String=e.get("pose","idle")
			# Only isolated R2 targets carry this marker. Do not anticipate a projectile's arrival.
			if view.has_meta("r2_contact_pose") and shown_pose in ["hurt","move","idle"]:
				if view.get_meta("r2_contact_pose")==1:shown_pose="hurt"
				elif shown_pose=="hurt":shown_pose="move"
			view.set_pose(shown_pose)
		if view is FrostRam:
			view.sample(b,e)
			view.clearance = 0.0
			for g in b.guardians:
				var gap: Vector2 = view.position - m.pad_position(g.pad)
				if gap.y > 0 and gap.y < 125:
					view.clearance = maxf(view.clearance,(1.0-smoothstep(94,148,absf(gap.x))) * (gap.y+4))
		if view is RegionalBoss:
			view.sample(b,e)
		if view.support_art and e.pose=="support_windup" and e.cast_at>=b.tick:
			var cast: Dictionary=m.definition(e.actor,false).cast
			var progressed: int=clampi(cast.windup-(e.cast_at-b.tick),0,cast.windup)
			if CastOrigins.support(e.actor):
				cast_origins.restore(e,b,20 if e.actor=="clover_medic" and CastOrigins.pilot(b,e.actor) else int(cast.windup))
			elif not battle_fx.has_warning(e.id):
				battle_fx.cast(cast.effect,view.position,28,[],cast.windup*m.STEP,true,e.id,progressed*m.STEP)
			if first_frame:view.sprite.set_frame_and_progress(progressed*3,0)
	# Resolve after both sides have moved, even when the target ID is unchanged.
	for guard in b.guardians:
		var body: Actor = nodes[guard.id]
		if body.guard_animation == null or guard.hp <= 0 or guard.target < 0: continue
		var aim = nodes.get(guard.target)
		if aim != null and body.presentation_awake:
			body.face_guard_target(aim.position.x)
	for id in nodes.keys():
		if used.has(id):
			continue
		var view = nodes[id]
		if view.guard_animation != null and not view.has_meta("recall_announced"):
			view.set_meta("recall_announced", true)
			emit_battle_feedback({"kind":"guard_recalled", "from":id, "position":[view.position.x, view.position.y]})
		if view.guard_animation != null and view.visible:
			if view.guard_animation.state not in Actor.GuardAnimation.TERMINAL:
				view.guard_animation.finish(&"retire")
				view.end_landing()
			view.presentation_awake = awake
			view.combat_speed = app.speed
			if not view.reduced_motion and view.guard_animation.progress() < 1.0:
				continue
		if view.guard_animation == null and not _leaked_enemy_ids.has(id) and b.phase == "battle" and not presentation_hidden() and is_instance_valid(ko_overlay):
			var ko_skin := FunShop18.global_equipped(m.state.profile, "ko_fx")
			if not ko_skin.is_empty():
				ko_overlay.spawn_ko(ko_skin, view.position, m.state.settings.reduced_motion)
		_leaked_enemy_ids.erase(id)
		view.queue_free()
		nodes.erase(id)
		cast_origins.roles.erase(id);cast_origins.queue_redraw()

	if is_instance_valid(crowd_badge) and crowd_badge_revision != crowd_layout.revision:
		crowd_badge_revision = crowd_layout.revision
		crowd_badge.update(crowd_layout.groups,b.enemies+b.guardians if not crowd_layout.groups.is_empty() else [],nodes)

func battle_presentation_awake() -> bool:
	return not (app.paused or app.modal_open or presentation_hidden())

func presentation_hidden() -> bool:
	return app.arcade_hub_open or app.small_mode() or app.minimized_to_tray

func freeze_hidden_actors() -> void:
	if hidden_tick >= 0 or not presentation_hidden():
		return
	hidden_battle = app.model.state.battle
	hidden_tick = hidden_battle.tick
	hidden_wave = hidden_battle.wave
	for actor in nodes.values():
		actor.presentation_awake = false
		actor.combat_speed = 0.0
		if actor.sprite.has_meta("cosmetic_rig"):
			actor.sprite.get_meta("cosmetic_rig").presentation_paused = true

func capture_enemy_distances() -> void:
	var battle: Dictionary = app.model.state.battle
	if not is_same(fx_battle, battle):
		return
	for entity in battle.enemies:
		var view = nodes.get(entity.id)
		if view != null:
			view.current_distance = entity.distance

func sync_guard_animation(view: Actor, entity: Dictionary, battle: Dictionary, first_frame: bool) -> void:
	var motion := view.guard_animation
	if entity.hp <= 0:
		motion.finish(&"death")
		view.end_landing()
		view.presentation_awake = battle_presentation_awake()
		view.combat_speed = app.speed if view.presentation_awake else 0.0
		if first_frame or view.reduced_motion:
			motion.age = motion.duration
		view.visible = motion.progress() < 1.0
		return
	if not view.presentation_awake:
		return
	# Legacy S5 encounters heal their fallen guardians at the wave boundary.
	if motion.state == &"death":
		motion.enter(&"idle", &"idle", 0.0)
	var result_running := is_instance_valid(app.battle_result_effect)
	view.result_lift = app.battle_result_effect.guardian_lift(entity.id) if result_running else 0.0
	if result_running and battle.phase == "victory":
		if motion.state == &"idle" and view.result_lift > 0.0:
			motion.enter(&"celebrate", &"celebrate", .50)
		return
	var remaining := -1.0
	if battle.phase == "battle" and entity.target >= 0 and entity.cooldown > 0:
		remaining = maxf(0.0, float(entity.cooldown) * app.model.STEP - app.accumulator)
	motion.windup(&"heal" if entity.actor == "healer" else &"attack", remaining)

func present_guard_event(event: Dictionary) -> void:
	var kind: String = event.kind
	if kind not in ["s5_guard_action", "heal", "hit", "s5_throw_hit", "s5_skill"]:
		return
	var b: Dictionary = app.model.state.battle
	var source = nodes.get(event.get("from", -1))
	var target = nodes.get(event.get("to", -1))
	var tick: int = event.get("tick", b.tick - 1)
	var wave: int = event.get("wave", b.wave)
	if kind in ["hit", "s5_throw_hit"] and target != null and target.guard_animation != null:
		if kind == "hit" and event.get("shield_lost",0) > 0:
			battle_fx.cast("shield_hit",target.position + Vector2(0,target.ground_y - 29),37,[],.34)
		if event.get("amount",event.get("hp_lost",1)) > 0:
			target.guard_animation.hurt_left = Actor.GuardAnimation.HURT_SECONDS
			# apply_attack emits one canonical hit for melee and projectiles; a shell's
			# second s5_throw_hit is a presentation receipt, not a second impact.
			if kind == "hit" and int(event.get("t10_receipt", {}).get("hp", event.get("amount", 0))) > 0 and target.sprite.has_meta("cosmetic_rig"):
				var rig = target.sprite.get_meta("cosmetic_rig")
				if is_instance_valid(rig): rig.trigger_hit()
	if source == null or source.guard_animation == null:
		return
	match kind:
		"s5_guard_action":
			if source.release_guard_action(StringName(event.action), wave, tick):
				play_guard_voice(source.actor, StringName(event.action))
		"heal":
			if source.release_guard_action(&"heal", wave, tick):
				play_guard_voice(source.actor, &"heal")
		"s5_skill":
			if event.skill == "brace":
				if source.release_guard_action(&"brace", wave, tick):
					play_guard_voice(source.actor, &"brace")

## One short cue per guardian so an attack can be heard as well as seen. The
## audio service already caps the voice count and drops repeats under 120 ms,
## so a dense wave never turns into a machine gun of overlapping clips.
const GUARD_VOICE := {
	"bigmouth": ["guard", .92], "longneck": ["click", 1.30], "fog": ["root_rustle", .78],
	"mushroom": ["spore_pop", .94], "bell": ["bell_chime", 1.02], "deepseek": ["water", 1.12],
	"claude": ["s5_paper_seal", 1.05], "healer": ["care", 1.04],
}

func play_guard_voice(actor: String, action: StringName) -> void:
	if actor=="mushroom" and action==&"attack" and trial_guard_fx.is_valid():
		app.audio.sound("root_rustle",false,1.17) # pouch rustle here; impact voice at committed landing
		return
	var row: Array = GUARD_VOICE.get(actor, [])
	if row.is_empty():
		return
	var pitch: float = float(row[1])
	if action not in [&"attack", &"heal"]:
		pitch *= 1.10
	app.audio.sound(String(row[0]), false, pitch)

const GUARD_IMPACT := {"bigmouth": "strike", "longneck": "leaf_hit", "fog": "dust",
	"mushroom": "spore", "bell": "chime", "deepseek": "splash", "claude": "seal_hit",
	"healer": "mend"}

func present_combat_polish(event: Dictionary) -> void:
	if not is_instance_valid(battle_fx):
		return
	var source = nodes.get(event.get("from", -1))
	if source == null or source.guard_animation == null:
		return
	var target = nodes.get(event.get("to", -1))
	var reduced: bool = app.model.state.settings.reduced_motion
	match event.kind:
		"mushroom_attack":
			if event.has("splash_tick"):
				var ground := Vector2(event.position[0],event.position[1])
				battle_fx.launch_spore(source.position+Vector2(0,-27), ground,
					source.guard_animation.profile.windup+.04, event.splash_radius, event.from, event.splash_tick)
		"s5_guard_action":
			if source.actor=="mushroom" and app.model.is_balance_v2():return
			var shot: String = BattleFX.SHOT_STYLES.get(source.actor, "")
			if shot.is_empty() or target == null:
				return
			var travel: float = source.guard_animation.profile.windup + .04
			battle_fx.launch(shot, source.position + Vector2(0, -27),
				target.position + Vector2(0, -21), travel)
		"hit":
			if event.has("splash_tick"):
				if event.splash_landed:battle_fx.confirm_spore(event.from,event.splash_tick)
				return
			if target == null:
				return
			var style: String = GUARD_IMPACT.get(source.actor, "")
			if style.is_empty():
				return
			# One attack can settle on several targets in the same tick. The
			# first hit carries the readable impact; the rest keep their damage
			# number only, so a splash never paints the field five times.
			var strike := "%d:%d" % [event.get("from", -1), event.get("tick", -1)]
			if strike == last_strike:
				return
			last_strike = strike
			# Dense waves keep the damage, the hit reaction and the shot trail,
			# but only one in three attacks paints an extra impact burst.
			if app.model.state.battle.enemies.size() > 14:
				impact_stride = (impact_stride + 1) % 3
				if impact_stride != 0:
					return
			var reach := 23.0 if source.actor in ["mushroom", "bell"] else 18.0
			if reduced: reach *= .72
			if target.guard_animation == null and style == "strike":
				battle_fx.cast("enemy_contact", target.position + Vector2(0, -17), reach, [], .27)
			else:
				battle_fx.cast(style, target.position + Vector2(0, -18), reach, [], .42)
		"heal":
			if target == null:
				return
			battle_fx.cast("mend", target.position + Vector2(0, -26), 20.0 if not reduced else 15.0, [], .55)

func present(event: Dictionary) -> void:
	if presentation_hidden():
		return
	if event.kind == "s7_regional_reinforcement":
		var b: Dictionary = app.model.state.battle
		var profile := RegionalBoss.art_profile(b)
		if is_instance_valid(road_arrow_layer) and not RegionalBoss.disabled_for_test \
				and RegionalBoss.PROFILES.has(profile) and event.boss == RegionalBoss.PROFILES[profile][0] \
				and RegionalBoss.art(profile,"idle") != null:
			RegionalBoss.reinforcement_mark(road_arrow_layer,event,profile,app.model.state.settings.reduced_motion,self)
		return
	if not is_same(fx_battle, app.model.state.battle):
		sync_actors()
	present_guard_event(event)
	var replaced=trial_guard_fx.is_valid() and bool(trial_guard_fx.call(event))
	if not replaced:present_combat_polish(event)
	emit_battle_feedback(event)
	if not replaced:present_battle_fx(event)
	if event.kind=="ember_impact" and is_instance_valid(battle_fx):
		battle_fx.cast("enemy_contact",Vector2(event.position[0],event.position[1]-13),17.0,[],.29)
	if event.has("position"):
		var point=Vector2(event.position[0],event.position[1])
		if event.kind=="facility" and event.has("slot"):
			point=facility_visual_position(int(event.slot))
		if event.kind in ["s5_throw_hit","split","burrow","facility"]:effects.append({"p":point,"age":0.0})
		var change: int=event.get("hp_change",0)
		if change!=0 or event.kind=="s5_throw_hit":
			var caption: String="%+d" % change
			if event.kind=="s5_throw_hit":
				var losses: Array[String]=[]
				if event.shield_lost>0:losses.append("护盾 −%d" % event.shield_lost)
				if event.hp_lost>0:losses.append("生命 −%d" % event.hp_lost)
				caption="　".join(losses)
			var width:=156 if event.kind=="s5_throw_hit" else 80
			var label_origin := Vector2(clampf(point.x - width * .5, 0.0, board.size.x - width), maxf(22.0, point.y - 57.0))
			var number=app.label(board,caption,label_origin,16 if event.kind=="s5_throw_hit" else 22)
			number.size.x=width
			number.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
			number.z_index=6
			number.add_theme_color_override("font_color",Color("2f623c") if change>0 else Color("8d302a"))
			number.add_theme_color_override("font_outline_color",Color("fff3db"))
			number.add_theme_constant_override("outline_size",5)
			var tween=battle_tween(number).set_parallel()
			tween.tween_property(number,"modulate:a",0.0,.25).set_delay(.30)
			if not app.model.state.settings.reduced_motion:
				tween.tween_property(number,"position:y",number.position.y-18,.55)
			tween.finished.connect(number.queue_free)
	if event.kind=="leak":
		if event.has("enemy_id"):
			_leaked_enemy_ids[int(event.enemy_id)] = true
		present_last_arrival(event)
		granary_hit(event)
	var id={"s5_tide":"fx_tide_wave","s5_seal":"fx_paper_seal"}.get(event.kind,"")
	if not replaced and not id.is_empty() and app.art.config.effects.has(id) and ResourceLoader.exists(app.art.config.effects[id]):
		var fx=AnimatedSprite2D.new();fx.sprite_frames=app.art.effect_frames(id);fx.position=Vector2(event.position[0],event.position[1]);fx.scale=Vector2.ONE*.85;fx.z_index=2;board.add_child(fx);fx.play("play")
		var lifetime := battle_tween(fx)
		lifetime.tween_interval(.65)
		lifetime.tween_callback(fx.queue_free)

# On a won wave the model has already removed the last enemy. Carry its
# existing sprite the final few pixels instead of letting sync_actors delete
# it at its previous interpolated position. No duplicate body or gameplay ID.
func present_last_arrival(event: Dictionary) -> void:
	var battle: Dictionary = app.model.state.battle
	if battle.phase not in ["reward","prep","goal","victory"] or not event.has("enemy_id") or not event.has("position"):
		return
	var id: int = event.enemy_id
	var actor = nodes.get(id)
	if not is_instance_valid(actor):
		return
	nodes.erase(id)
	actor.show_bar = false
	actor.set_process(false)
	var point := Vector2(event.position[0],event.position[1])
	var tween := battle_tween(actor)
	if app.model.state.settings.reduced_motion:
		actor.position = point
	else:
		tween.tween_property(actor,"position",point,0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(actor,"modulate:a",0.0,0.12)
	tween.tween_callback(actor.queue_free)

func granary_hit(event: Dictionary) -> void:
	# Shield absorption is not structural damage: only real lost life moves the
	# building. A fully absorbed leak still gets a brief wooden knock.
	var lost: int = event.get("amount", 0)
	var absorbed: int = event.get("absorbed", 0)
	granary_shake = .30 if lost > 0 else .14
	var point:=Vector2(event.position[0],event.position[1]) if event.has("position") else Vector2.ZERO
	if point == Vector2.ZERO:
		return
	if app.model.is_s5() and app.model.state.battle.goal.kind != "dual":
		point = _granary_anchor()
	var count := 0 if app.model.state.settings.reduced_motion else (7 if lost > 0 else 3)
	for index in range(count):
		granary_motes.append({"at":point+Vector2((index%4-1.5)*9.0,-24.0-(index%3)*7.0),
			"vx":(index%5-2)*10.0,"vy":-32.0-(index%4)*11.0,"age":0.0})
	while granary_motes.size() > 18:
		granary_motes.pop_front()

func battle_tween(node: CanvasItem) -> Tween:
	if battle_tweens.size() >= MAX_TRANSIENTS:
		var oldest: Dictionary = battle_tweens.pop_front()
		if is_instance_valid(oldest.node):
			oldest.node.queue_free()
	var tween := node.create_tween()
	battle_tweens.append({"node":node, "tween":tween})
	return tween

func clear_battle_transients() -> void:
	if trial_guard_reset.is_valid():trial_guard_reset.call()
	effects.clear()
	battle_fx.bursts.clear()
	battle_fx.redraw_spore_ground()
	battle_fx.shots = battle_fx.shots.filter(func(s):return not s.has("splash_tick"))
	if is_instance_valid(ko_overlay):
		ko_overlay.clear()
	_leaked_enemy_ids.clear()
	if is_instance_valid(cast_origins):cast_origins.reset()
	if is_instance_valid(active_skill_fx): active_skill_fx.clear()
	skill_shake.clear()
	skill_cues.clear()
	position = Vector2.ZERO
	for node in nodes.values():
		if is_instance_valid(node) and node.has_method("clear_skill_push"):
			node.clear_skill_push()
	battle_fx.queue_redraw()
	for transient in battle_tweens:
		if is_instance_valid(transient.node):
			transient.node.queue_free()
	battle_tweens.clear()

func advance_battle_tweens(awake: bool) -> void:
	for i in range(battle_tweens.size() - 1, -1, -1):
		var entry := battle_tweens[i]
		if not is_instance_valid(entry.node) or not entry.tween.is_valid():
			battle_tweens.remove_at(i)
			continue
		if awake:
			if not entry.tween.is_running():
				entry.tween.play()
		else:
			entry.tween.pause()
		if entry.node is AnimatedSprite2D:
			entry.node.speed_scale = minf(app.speed, 2.4) if awake and not app.model.state.settings.reduced_motion else 0.0
		entry.tween.set_speed_scale(minf(app.speed, 2.4))

func reset_feedback(battle: Dictionary) -> void:
	feedback_battle = battle
	feedback_serial = 0
	feedback_phase = battle.phase

func emit_battle_feedback(event: Dictionary) -> void:
	var b: Dictionary = app.model.state.battle
	if not is_same(feedback_battle, b):
		reset_feedback(b)
	feedback_serial += 1
	var payload := event.duplicate(true)
	payload["presentation_id"] = "%s:%d" % [b.id, feedback_serial]
	payload["tick"] = payload.get("tick", b.tick)
	battle_presented.emit(payload)

func granary_feedback() -> Dictionary:
	var b: Dictionary = app.model.state.battle
	var dual: bool = b.goal.kind == "dual"
	return {"hp":b.goal.hp.duplicate() if dual else [b.hp], "maximum":6 if dual else 10,
		"shield":b.shield, "phase":b.phase, "wave":b.wave}

func present_battle_fx(event: Dictionary) -> void:
	if not is_instance_valid(battle_fx) or not app.model.is_s5() or app.small_mode() or app.minimized_to_tray:return
	if event.kind in ["s5_support_interrupt","s5_support_cast","retreat"]:
		battle_fx.end_warning(event.get("from",event.get("id",-1)))
	if event.kind=="retreat" and is_instance_valid(cast_origins):cast_origins.clear_id(int(event.get("id",-1)))
	if event.get("cue_deferred",false):return
	if event.has("source_id") and is_instance_valid(cast_origins) and cast_origins.ingest(event,app.model.state.battle):return
	if not event.has("position"):return
	var point:=Vector2(event.position[0],event.position[1])
	match event.kind:
		"s5_tool","skill_straw_shot":
			if is_instance_valid(active_skill_fx):
				var settings: Dictionary=app.model.state.settings
				active_skill_fx.assets(app.ui_theme.default_font,app.art.texture("heart_icon"),settings.large_text)
				var anchor := repair_badge_origin(point,event.repair_which) if event.has("repair_which") else point
				var payload := event
				if event.kind == "s5_tool" and event.get("tool", "") == "quiet_whistle":
					var hit_boss := false
					for ent in event.get("fx_targets", []):
						var eid := int(ent.get("id", -1))
						for row in app.model.state.battle.enemies:
							if int(row.id) == eid and row.has("boss"):
								hit_boss = true
								break
					if hit_boss:
						payload = event.duplicate(true)
						payload["boss_interrupt"] = true
				active_skill_fx.play_cast(payload,anchor,settings.reduced_motion)
				if event.kind == "skill_straw_shot" or event.get("skill_revision", 0) > 0:
					trigger_skill_feel(payload, settings.reduced_motion)
		"aid":
			if event.get("compact_tick",false) and is_instance_valid(active_skill_fx):
				active_skill_fx.play_cast({"kind":"soup_recovery","heal_amount":event.amount},point,app.model.state.settings.reduced_motion)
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
			if event.skill=="thick_mist":
				start_mist_burst(point)
			elif not style.is_empty():battle_fx.cast(style,point,27)
		"s5_support_warning":
			battle_fx.cast(event.effect,point,28,[],event.duration*.05,true,event.from)
		"s5_support_cast":
			battle_fx.cast(event.effect,point,39,event.targets)
func trigger_skill_feel(event: Dictionary, relax: bool) -> void:
	if not is_instance_valid(active_skill_fx):
		return
	var tool_id: String = event.get("tool", event.kind)
	match tool_id:
		"grass_hedge":
			if relax:
				return
			var push_sum := Vector2.ZERO
			for ent in event.get("fx_targets", []):
				var from_p := Vector2(float(ent.from[0]), float(ent.from[1])) if ent.has("from") else Vector2(float(ent.point[0]), float(ent.point[1]))
				var to_p := Vector2(float(ent.point[0]), float(ent.point[1]))
				var delta := to_p - from_p
				if delta.length_squared() < 4.0:
					continue
				push_sum += delta.normalized()
				var actor_node = nodes.get(ent.get("id", -1))
				if is_instance_valid(actor_node) and actor_node.has_method("trigger_skill_push"):
					var lift := 13.0 if delta.length() > 64.0 else 6.0
					actor_node.trigger_skill_push(from_p, to_p, lift, 0.30, true)
			if push_sum.length_squared() > 0.01:
				skill_shake = {"dir": push_sum.normalized(), "amp": 5.8, "duration": 0.21, "age": 0.0}
		"whistle_focus":
			var path: PackedVector2Array = event.get("skill_path", PackedVector2Array())
			var hits := ActiveSkillFX.cart_hit_schedule(path, event.get("fx_targets", []))
			for h in hits:
				skill_cues.append({
					"kind": "cart_hit",
					"delay": float(h.time),
					"rank": int(h.rank),
					"id": int(h.id),
					"dir": Vector2(h.dir),
					"scale": float(h.scale),
				})
		"radish_aid":
			for ent in event.get("fx_targets", []):
				var gnode = nodes.get(ent.get("id", -1))
				if is_instance_valid(gnode) and gnode.has_method("trigger_skill_boost"):
					gnode.trigger_skill_boost("heal")
		"radish_decoy":
			if not relax:
				skill_cues.append({"kind": "straw_land", "delay": 0.058})
		"skill_straw_shot":
			if not presentation_hidden() and is_instance_valid(app) and is_instance_valid(app.audio):
				app.audio.skill_straw_shot()
			if not relax and event.has("position") and event.has("target"):
				var src := Vector2(float(event.position[0]), float(event.position[1]))
				var dst := Vector2(float(event.target[0]), float(event.target[1]))
				var best_id := -1
				var best_d2 := 36.0 * 36.0
				for e_row in app.model.state.battle.enemies:
					var d2: float = app.model.enemy_position(e_row).distance_squared_to(dst)
					if d2 < best_d2:
						best_d2 = d2
						best_id = int(e_row.id)
				if best_id >= 0:
					skill_cues.append({"kind": "straw_hit", "delay": 0.115, "id": best_id, "dir": (dst - src).normalized()})
		"bean_bomb":
			if relax:
				return
			skill_shake = {"dir": Vector2(0, 1), "amp": 4.2, "duration": 0.13, "age": 0.0}
			skill_cues.append({"kind": "drum_beat2", "delay": 0.155})
			var targets: Array = event.get("fx_targets", [])
			for i in targets.size():
				var g: Dictionary = targets[i]
				var stagger := float(i) * 0.028
				skill_cues.append({"kind": "guard_drum", "delay": stagger, "id": int(g.get("id", -1))})
				var src := Vector2(float(g.from[0]), float(g.from[1]))
				var dst := Vector2(float(g.point[0]), float(g.point[1]))
				if dst.distance_to(src) > 6.0:
					var best_id := -1
					var best_d2 := 38.0 * 38.0
					for e_row in app.model.state.battle.enemies:
						var ep: Vector2 = app.model.enemy_position(e_row)
						var d2 := ep.distance_squared_to(dst)
						if d2 < best_d2:
							best_d2 = d2
							best_id = int(e_row.id)
					if best_id >= 0:
						skill_cues.append({"kind": "volley_hit", "delay": stagger + 0.19, "id": best_id, "dir": (dst - src).normalized()})
		"quiet_whistle":
			if relax:
				return
			var ids: Array[int] = []
			for ent in event.get("fx_targets", []):
				ids.append(int(ent.get("id", -1)))
			if not ids.is_empty():
				skill_cues.append({
					"kind": "quiet_snap",
					"delay": 0.075,
					"ids": ids,
					"boss": bool(event.get("boss_interrupt", false)),
				})
		"store_bolt":
			if not relax:
				skill_shake = {"dir": Vector2(0, -1), "amp": 1.8, "duration": 0.10, "age": 0.0}

func advance_skill_feel(dt: float, relax: bool) -> void:
	var ci := skill_cues.size() - 1
	while ci >= 0:
		var cue: Dictionary = skill_cues[ci]
		cue.delay = float(cue.delay) - dt
		if float(cue.delay) <= 0.0:
			skill_cues.remove_at(ci)
			match String(cue.kind):
				"cart_hit":
					if not presentation_hidden() and is_instance_valid(app) and is_instance_valid(app.audio):
						app.audio.skill_cart_hit(int(cue.rank))
					if not relax:
						var enode = nodes.get(int(cue.id))
						if is_instance_valid(enode) and enode.has_method("trigger_skill_hit"):
							enode.trigger_skill_hit(Vector2(cue.dir), float(cue.scale) * 1.15)
						skill_shake = {"dir": Vector2(cue.dir), "amp": 5.2 * float(cue.scale), "duration": 0.14, "age": 0.0}
				"straw_land":
					if not relax:
						skill_shake = {"dir": Vector2(0, 1), "amp": 3.4, "duration": 0.12, "age": 0.0}
				"straw_hit":
					if not relax:
						var snode = nodes.get(int(cue.id))
						if is_instance_valid(snode) and snode.has_method("trigger_skill_hit"):
							snode.trigger_skill_hit(Vector2(cue.dir), 0.68)
				"drum_beat2":
					if not relax:
						skill_shake = {"dir": Vector2(0, 1), "amp": 5.6, "duration": 0.18, "age": 0.0}
				"guard_drum":
					if not relax:
						var gnode = nodes.get(int(cue.id))
						if is_instance_valid(gnode) and gnode.has_method("trigger_skill_boost"):
							gnode.trigger_skill_boost("drum")
				"volley_hit":
					if not relax:
						var vnode = nodes.get(int(cue.id))
						if is_instance_valid(vnode) and vnode.has_method("trigger_skill_hit"):
							vnode.trigger_skill_hit(Vector2(cue.dir), 0.78)
				"quiet_snap":
					if not relax:
						var is_boss := bool(cue.get("boss", false))
						skill_shake = {"dir": Vector2(1, 0), "amp": 6.0 if is_boss else 3.6, "duration": 0.14 if is_boss else 0.11, "age": 0.0}
						for eid in cue.get("ids", []):
							var qnode = nodes.get(int(eid))
							if is_instance_valid(qnode) and qnode.has_method("trigger_skill_interrupt"):
								qnode.trigger_skill_interrupt()
		ci -= 1
	for node in nodes.values():
		if is_instance_valid(node) and node.has_method("advance_skill_push"):
			node.advance_skill_push(dt, relax)
	if relax or skill_shake.is_empty():
		if not skill_shake.is_empty():
			skill_shake.clear()
		if position != Vector2.ZERO:
			position = Vector2.ZERO
		return
	skill_shake.age = float(skill_shake.age) + dt
	var dur: float = float(skill_shake.duration)
	var u: float = clampf(float(skill_shake.age) / dur, 0.0, 1.0)
	if u >= 1.0:
		skill_shake.clear()
		position = Vector2.ZERO
		return
	var decay := pow(1.0 - u, 1.8)
	var push_dir: Vector2 = skill_shake.dir
	var perp := push_dir.orthogonal()
	# Directional punch along the gust + tiny crisp perpendicular snap
	var kick := sin(u * PI * 3.0) * float(skill_shake.amp) * decay
	var jitter := sin(u * PI * 5.0) * float(skill_shake.amp) * 0.28 * decay
	position = (push_dir * kick + perp * jitter).round()

func start_mist_burst(point: Vector2) -> void:
	if mist_field==null:return
	mist_bursts.append({"at":point+Vector2(0,-8),"reach":132.0,"alpha":.40,
		"born":mist_field.clock,"seconds":1.5,"seed":int(absf(point.x))%5})
	mist_signature=""

func sync_mist(awake: bool) -> void:
	if mist_field==null:return
	var b: Dictionary=app.model.state.battle
	var fog_count := 0
	var stack := PackedInt32Array()
	if app.model.is_s5() and not b.is_empty() and b.phase in ["prep","battle"]:
		for g in b.guardians:
			if g.actor=="fog" and g.hp>0:
				fog_count += 1
				stack.append(g.id)
	var index := mist_bursts.size() - 1
	while index >= 0:
		if mist_field.clock - float(mist_bursts[index].born) >= float(mist_bursts[index].seconds) + .2:
			mist_bursts.remove_at(index)
		index -= 1
	mist_field.reduced=app.model.state.settings.reduced_motion
	mist_field.awake=awake
	mist_field.visible=not (app.small_mode() or app.arcade_hub_open or app.minimized_to_tray)
	var signature := "%s|%d|%d|%d" % [b.get("id",""),fog_count,mist_bursts.size(),int(app.model.state.settings.reduced_motion)]
	if signature==mist_signature:
		return
	var fog: Array[Dictionary]=[]
	for id in stack:
		for g in b.guardians:
			if g.id==id:
				fog.append({"at":app.model.pad_position(g.pad)+Vector2(0,-10),"reach":96.0,
					"alpha":.24,"seed":g.id})
				break
	if true:
		mist_signature=signature
		var sources:=fog.duplicate()
		sources.append_array(mist_bursts)
		mist_field.set_sources(sources)

func _process(dt: float) -> void:
	if is_instance_valid(guard_tip) and guard_tip_update.is_valid():guard_tip_update.call()
	if hud==null:return
	freeze_hidden_actors()
	var awake := battle_presentation_awake()
	advance_battle_tweens(awake)
	# Real presentation time, even if a player casts during a manual pause. A 3x
	# battle does not turn a cast into a two-frame flash. Hidden modes never replay it.
	if is_instance_valid(active_skill_fx):
		if presentation_hidden():
			if not active_skill_fx.casts.is_empty() or not active_skill_fx.straw.is_empty():active_skill_fx.clear()
			advance_skill_feel(0.0, true)
		elif not app.modal_open:
			var skill_state: Dictionary=app.model.state.battle
			var straw: Dictionary=skill_state.get("skill_straw",{}) if skill_state.get("phase")=="battle" else {}
			active_skill_fx.set_straw(straw,skill_state.get("tick",0))
			active_skill_fx.advance(dt,app.model.state.settings.reduced_motion)
			advance_skill_feel(dt,app.model.state.settings.reduced_motion)
	if not app.modal_open and not presentation_hidden() and scenery_feedback.advance(dt):
		queue_redraw()
		if route_surface.vista_touch.feedback != null:
			route_surface.queue_redraw()
		if is_instance_valid(atmosphere_pilot):
			atmosphere_pilot.queue_redraw()
	if app.arcade_hub_open:return
	update_recruit_preview()
	sync_goal_health()
	for bar in goal_health.values():bar.advance(dt,app.model.state.settings.reduced_motion)
	battle_fx.reduced_motion=app.model.state.settings.reduced_motion
	battle_fx.custom_projectile_skin=FunShop18.global_equipped(app.model.state.profile, "projectile_fx")
	sync_mist(awake)
	if awake:
		battle_fx.advance(dt * app.speed)
		if is_instance_valid(ko_overlay):
			ko_overlay.advance(dt * app.speed)
		if is_instance_valid(cast_origins) and (not cast_origins.cues.is_empty() or not cast_origins.roles.is_empty()):
			var battle_now: Dictionary=app.model.state.battle
			var keep_clear: Array[Rect2]=[]
			if battle_now.get("goal",{}).get("kind")=="dual":
				for health_lane in range(mini(2,route_surface.actor_routes.size())):
					var route: RouteSurface.ActorRoute=route_surface.actor_routes[health_lane]
					if route.points.is_empty():continue
					var terminal: Vector2=basket_warning_plate(health_lane,route.points[-1])
					keep_clear.append(Rect2(terminal-Vector2(66,20),Vector2(132,38)))
			else:
				var p_goal:=granary_plate_position(active_granary_layout().visible_rect)-MAP_ORIGIN
				keep_clear.append(Rect2(p_goal-Vector2(81,23),Vector2(162,46)))
			if is_instance_valid(escort_cart) and escort_cart.visible:
				keep_clear.append(Rect2(escort_cart.position+Vector2(-37.,escort_cart._badge_y()-3.),Vector2(74,30)))
			cast_origins.protected=keep_clear
			cast_origins.advance(dt,app.model.state.settings.reduced_motion,int(battle_now.get("tick",0)))
	if app.small_mode():return
	if not app.aim_tool.is_empty(): update_skill_reticle()
	if is_instance_valid(escort_cart):
		escort_cart.update_cart(dt * app.speed, awake)
	if is_instance_valid(mechanism_cues):
		if m14_present_policy.is_valid():m14_present_policy.call(mechanism_cues,"mechanism")
		else:mechanism_cues.queue_redraw()
	if is_instance_valid(escort_road_mark_layer):
		var status: Dictionary = app.model.state.battle
		var cart: Dictionary = status.get("goal", {}).get("cart", {})
		var stamp := Vector4i(int(status.get("phase", "") == "prep"),int(status.get("wave", 0)),int(cart.get("stop_index", 0)),int(cart.get("arrived", false)))
		if stamp != escort_road_mark_stamp:
			escort_road_mark_stamp = stamp
			escort_road_mark_layer.queue_redraw()
	update_entry_light(dt)
	refresh_sluice_river()
	if is_instance_valid(sluice_status) and app.model.state.battle.has("sluice_auto"):app.model.Sluice.label_auto(sluice_status,app.model.state.battle)
	road_arrow_layer.visible=app.model.is_s5()
	if road_arrow_layer.visible:road_arrow_layer.queue_redraw()
	entry_cues.visible=app.model.is_s5() and (not throw_spawns.is_empty() or (not sluice_threat_rows.is_empty() and not chestnut_spawns.is_empty()))
	if m14_present_policy.is_valid():m14_present_policy.call(entry_cues,"throw")
	elif entry_cues.visible:entry_cues.queue_redraw()
	chestnut_cues.visible=app.model.is_s5() and not chestnut_spawns.is_empty()
	if m14_present_policy.is_valid():m14_present_policy.call(chestnut_cues,"chestnut")
	elif chestnut_cues.visible:chestnut_cues.queue_redraw()
	var reduced_motion: bool = app.model.state.settings.reduced_motion
	# Dense waves drop the purely decorative layers first. Guardians, enemies,
	# shots, hit reactions, numbers and warnings are never touched.
	var dense: bool = app.model.is_s5() and app.model.state.battle.get("enemies", []).size() > 16
	if detail_layer != null:
		detail_layer.visible = not dense
	if ambient != null:
		ambient.visible = not dense and atmosphere_pilot.mode.is_empty()
	# A paused campaign preview still has live scenery during preparation.
	var scenery_awake: bool = awake or (app.model.state.battle.get("phase", "") == "prep"
		and str(app.model.state.battle.get("level", "")).begins_with("G")
		and not app.modal_open and not presentation_hidden())
	atmosphere_pilot.advance(dt, scenery_awake, reduced_motion, dense)
	if atmosphere_snow.visible:
		atmosphere_snow.advance(dt, scenery_awake, reduced_motion, dense)
		if is_instance_valid(snowbank):
			snowbank.advance(dt, scenery_awake, reduced_motion, dense)
	if atmosphere_ancient.visible:
		atmosphere_ancient.advance(dt, awake, reduced_motion, dense, app.model.state.battle.get("phase", "") == "battle")
	if atmosphere_summer.visible:
		atmosphere_summer.advance(dt, scenery_awake, reduced_motion, dense)
	if atmosphere_summer_life.visible:
		atmosphere_summer_life.advance(dt, scenery_awake, reduced_motion, dense)
	if summer_light.visible:
		summer_light.advance(dt, scenery_awake, reduced_motion, dense)
		summer_breeze.advance(dt, scenery_awake, reduced_motion, dense)
	if atmosphere_autumn.visible:
		atmosphere_autumn.advance(dt, scenery_awake, reduced_motion, dense)
	if scenery_awake and not reduced_motion:
		ambient_clock=fmod(ambient_clock+dt,3600.0)
		if ambient!=null and atmosphere_pilot.mode.is_empty():ambient.queue_redraw()
	if awake and not reduced_motion:
		elapsed=fmod(elapsed+dt,TAU*8.0)
		facility_light_time=fmod(facility_light_time+dt,FACILITY_PULSE_PERIOD)
	var hover_target := 1.0 if hovered_facility >= 0 else 0.0
	facility_hover_strength = hover_target if reduced_motion else move_toward(facility_hover_strength, hover_target, dt / FACILITY_HOVER_SECONDS)
	var pad_hover_target := 1.0 if hovered_pad >= 0 else 0.0
	pad_hover_strength = pad_hover_target if reduced_motion else move_toward(pad_hover_strength, pad_hover_target, dt / FACILITY_HOVER_SECONDS)
	if awake:
		var effect_index := effects.size() - 1
		while effect_index >= 0:
			effects[effect_index].age += dt
			if effects[effect_index].age >= .5:
				effects.remove_at(effect_index)
			effect_index -= 1
		granary_shake = maxf(0.0, granary_shake - dt)
		for mote in granary_motes:
			mote.age = float(mote.age) + dt
			mote.at = Vector2(mote.at) + Vector2(mote.vx, mote.vy) * dt
			mote.vy = float(mote.vy) + 150.0 * dt
		var mote_index := granary_motes.size() - 1
		while mote_index >= 0:
			if float(granary_motes[mote_index].age) >= .6:
				granary_motes.remove_at(mote_index)
			mote_index -= 1
	var cheering: bool = app.model.is_s5() and app.model.state.battle.phase == "victory"
	granary_cheer = minf(1.0, granary_cheer + dt * 2.0) if cheering and awake else (0.0 if not cheering else granary_cheer)
	queue_redraw()

func fit_automatic_sluice_hud(battle: Dictionary) -> void:
	if not battle.has("sluice_auto"):
		if not sluice_hud_route.is_empty() and is_instance_valid(phase_title):
			phase_title.get_parent().position = SCENE_TAG_RECT.position
			sluice_hud_route = {}
		return
	if not is_instance_valid(sluice_status) or not is_instance_valid(phase_title):return
	if is_same(sluice_hud_route, battle.route):return
	sluice_hud_route = battle.route
	var phase_panel := phase_title.get_parent() as Control
	var phase_box := Rect2(SCENE_TAG_RECT.position-board.position, SCENE_TAG_RECT.size)
	var preview_box := Rect2(628,32,200,44)
	if battle.level == "G292" and int(battle.get("balance_level",{}).get("content_revision",0))>=5:
		preview_box.position = Vector2(430,345)
	var defenders: Array[Rect2] = []
	for i in battle.route.pads.size():
		var anchor: Vector2 = app.model.pad_position(i)
		# Reserve face, body, and life bar even before that pad is occupied.
		defenders.append(Rect2(anchor-Vector2(37,82),Vector2(74,102)))
	var move_phase := hud_rect_blocked(phase_box,defenders)
	var move_preview := hud_rect_blocked(preview_box,defenders)
	if move_phase or move_preview:
		var reserved := defenders.duplicate()
		reserved.append(Rect2(sluice_status.get_parent().position-board.position,Vector2(352,34)).grow(5))
		for icon in route_icons:
			if icon.visible:reserved.append(icon.get_rect().grow(4))
		var home: Rect2 = active_granary_layout().visible_rect
		var home_hp := LandmarkHomes.health_bar_center(home,MAP_ORIGIN,SCENE_TAG_RECT)-MAP_ORIGIN
		reserved.append(home.grow(6))
		reserved.append(Rect2(home_hp-Vector2(64,21),Vector2(128,42)))
		var fork: Vector2 = app.model.Sluice.fork_point(battle)
		reserved.append(Rect2(fork-Vector2(50,38),Vector2(108,76)))
		for index in battle.route.lanes.size():
			var lane: Array = battle.route.lanes[index]
			for i in range(1,lane.size()):
				var a:=Vector2(lane[i-1][0],lane[i-1][1])
				var b:=Vector2(lane[i][0],lane[i][1])
				reserved.append(Rect2(a,(b-a)).abs().grow(33))
			if index<2:
				var entry:=Vector2(lane[0][0],lane[0][1])
				reserved.append(Rect2(entry+Vector2(15 if entry.y<=90 else -25,-50),Vector2(47,24)).grow(4))
		if not move_preview:reserved.append(preview_box.grow(6))
		if move_phase:phase_box.position = free_sluice_hud_position(phase_box, reserved, -16)
		if move_preview:
			reserved.append(phase_box.grow(6))
			preview_box.position = free_sluice_hud_position(preview_box, reserved, 8)
	phase_panel.position = board.position+phase_box.position
	throw_preview.position = preview_box.position

func hud_rect_blocked(box: Rect2, blockers: Array[Rect2]) -> bool:
	for other in blockers:
		if box.intersects(other):return true
	return false

func free_sluice_hud_position(box: Rect2, blockers: Array[Rect2], top: int) -> Vector2:
	var best := box.position
	var best_score := INF
	# Fixed logical coordinates give the same safe result at every window size.
	# Prefer the closest open spot; never use the board title/sidebar as spillover.
	for y in range(top,int(board.size.y-box.size.y),12):
		for x in range(8,int(board.size.x-box.size.x),12):
			var point := Vector2(x,y)
			var score := point.distance_squared_to(box.position)
			if score < best_score and not hud_rect_blocked(Rect2(point,box.size),blockers):
				best = point
				best_score = score
	return best

func update_entry_light(delta: float) -> void:
	var m=app.model
	if not m.is_s5():
		throw_preview.hide()
		throw_spawns.clear()
		chestnut_spawns.clear()
		boss_arrivals.clear()
		return
	var battle: Dictionary=m.state.battle
	if battle.phase!="prep" and battle.phase!="battle":
		throw_preview.hide()
		entry_lanes=PackedInt32Array()
		throw_spawns.clear()
		chestnut_spawns.clear()
		boss_arrivals.clear()
		entry_wave=-1
		return
	var was_showing := not entry_lanes.is_empty()
	if not is_same(entry_battle,battle) or entry_wave!=battle.wave:
		entry_battle=battle
		entry_wave=battle.wave
		entry_spawn_windows.clear()
		throw_spawns.clear()
		chestnut_spawns.clear()
		boss_arrivals.clear()
		throw_preview.set_pressed_no_signal(false)
		sluice_threat_stamp=""
		if throw_preview.has_meta("sluice_key"):throw_preview.remove_meta("sluice_key")
		var queue: Array=m.wave_queue()
		var gate_forecast:bool=m.Sluice.automatic(battle)
		sluice_threat_rows=queue if gate_forecast else []
		# The left inlet markers start at y=38. Keep the gate forecast away from
		# those markers, the center gate-status tag and the upper-right phase tag.
		var escort:bool=battle.get("goal",{}).get("kind","")=="escort"
		if not gate_forecast:throw_preview.position=Vector2(398 if escort else 56,10)
		else:fit_automatic_sluice_hud(battle)
		var enemy_paths: Array = []
		var enemies := {}
		for index in range(queue.size()):
			var lane: int=queue[index].lane
			var window: Vector2i=entry_spawn_windows.get(lane,Vector2i(index,index))
			window.y=index
			entry_spawn_windows[lane]=window
			var spawn: Dictionary=queue[index]
			if spawn.get("boss",false):boss_arrivals.append({"index":index,"tick":int(spawn.at_tick),"lane":lane})
			if spawn.has("throw_damage"):throw_spawns.append(spawn)
			if spawn.enemy==m.Balance.CHESTNUT:chestnut_spawns.append(spawn)
			enemies[spawn.enemy] = true
			if spawn.enemy == "sprout_slime":
				enemies["slimelet"] = true
		for enemy in enemies:
			var renderer: String = m.definition(enemy, false).get("actor", enemy)
			enemy_paths.append(app.art.actor_path(renderer))
			if app.cosmetic_visuals != null:
				var outfit: Dictionary = m.cosmetic_shop.outfit(m.state.profile, enemy)
				enemy_paths.append_array(app.cosmetic_visuals.equipped_art_paths(enemy, "battle", outfit))
		app.queue_art(enemy_paths, true)
		entry_light_time=0.0
		var times: Array[String]=[]
		for spawn in throw_spawns:times.append("%s %.2f 秒" % [throw_lane_name(spawn.lane),spawn.at_tick*.05])
		throw_preview.tooltip_text="%s\n显示或隐藏远投来客能瞄准的守位" % "、".join(times)
	if sluice_threat_rows.is_empty():
		throw_preview.visible=battle.phase=="prep" and not throw_spawns.is_empty()
		if throw_preview.visible:
			var prefix:=throw_lane_name(throw_spawns[0].lane) if throw_spawns.all(func(s):return s.lane==throw_spawns[0].lane) else ""
			throw_preview.text="%s远投 ×%d · %d 物理" % [prefix,throw_spawns.size(),throw_spawns[0].throw_damage]
	else:
		throw_preview.visible=not throw_spawns.is_empty() or not chestnut_spawns.is_empty()
		if throw_preview.visible:
			var next:int=m.Sluice.next_destination(battle)
			var stamp:=Vector3i(entry_wave,next,int(throw_preview.button_pressed))
			if not throw_preview.has_meta("sluice_key") or throw_preview.get_meta("sluice_key")!=stamp:
				throw_preview.set_meta("sluice_key",stamp)
				throw_preview.text="远投预览 ×%d"%(throw_spawns.size()+chestnut_spawns.size())
				if throw_preview.button_pressed:throw_preview.text="实线当前 · 虚线换闸后" if next>=0 else "实线 · 当前威胁守位"
				var roster:PackedStringArray=[]
				for s in throw_spawns:roster.append("%s %.2f秒 · %d物理"%[throw_lane_name(s.lane),s.at_tick*.05,s.throw_damage])
				for s in chestnut_spawns:roster.append("%s %.2f秒 · 烤栗鼠"%[throw_lane_name(s.lane),s.at_tick*.05])
				throw_preview.tooltip_text="、".join(roster)+"\n"+m.Sluice.route_description(battle)+"\n暖色实线提示当前可能受击的守位。"
				if next>=0:throw_preview.tooltip_text+="蓝色虚线提示换闸后的威胁。"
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

func refresh_sluice_river() -> void:
	if not is_instance_valid(sluice_river):return
	var model=app.model
	var b: Dictionary=model.state.battle
	if model.Sluice.uses_contiguous_water(b):
		var clock := 0.0 if model.state.settings.reduced_motion else ambient_clock
		sluice_river.present(model.Sluice.destination(b),clock)

func paint_ground_flow_arrow(c:CanvasItem,p:Vector2,dir:Vector2,scale_:float,opacity:float,progress:float)->void:
	GroundArt.route_entry(c,p,dir,scale_,opacity,progress)

# Isolated renderers may cache immutable geometry without altering the draw commands.
func paint_automatic_sluice_cues(model,_battle:Dictionary,phase:float)->void:
	model.Sluice.paint_auto_cues(road_arrow_layer,model,app.ui_theme.default_font,phase)

func draw_ground_arrows() -> void:
	var m=app.model
	var battle: Dictionary = m.state.battle
	if battle.get("level") == "G250":
		var ram := MechanismUI.lived_boss(battle)
		if FrostRam.matches(battle,ram):
			FrostRam.paint_path(road_arrow_layer,m,battle,ram)
	if battle.has("sluice_auto"):
		var water_time: float = 0.0 if m.state.settings.reduced_motion else ambient_clock
		m.Sluice.paint_auto_water(road_arrow_layer,m,battle,water_time)
		var warning: bool=m.Sluice.upcoming(battle)
		var visual_t: float=m.Sluice.dam_motion_age(battle, m.state.settings.reduced_motion)
		m.Sluice.paint_auto_dam(road_arrow_layer,battle,warning,visual_t)
		paint_automatic_sluice_cues(m,battle,0.0 if m.state.settings.reduced_motion else entry_light_time/ENTRY_CUE_PERIOD)
		return
	if battle.has("sluice_lane"):m.Sluice.paint_gate(road_arrow_layer, battle, 0.0 if m.state.settings.reduced_motion else ambient_clock)
	var progress := 0.0 if m.state.settings.reduced_motion else entry_light_time/ENTRY_CUE_PERIOD
	var drawn_points: Array[Vector2]=[]
	for lane in entry_lanes:
		var entry: Vector2=m.enemy_position({"lane":lane,"distance":0})
		var ahead: Vector2=m.enemy_position({"lane":lane,"distance":16})
		paint_ground_flow_arrow(road_arrow_layer,entry,entry.direction_to(ahead),.5,1.0,progress)
		if lane>=route_directions.size():continue
		for mark in route_directions[lane]:
			var point := Vector2(mark.x,mark.y)
			if drawn_points.any(func(drawn: Vector2):return point.distance_squared_to(drawn)<38.0*38.0):continue
			paint_ground_flow_arrow(road_arrow_layer,point,Vector2.from_angle(mark.z),.5,.65,progress)
			drawn_points.append(point)
	for row in live_escort_ambush_marks():
		MechanismUI.draw_warning_ground(road_arrow_layer,row.point,22.0,row.direction)


func draw_chestnut_cues() -> void:
	if presentation_hidden() or not is_instance_valid(chestnut_cues):
		return
	ChestnutFX.paint(chestnut_cues,app.model,chestnut_spawns,app.ui_theme.default_font,app.model.state.settings.reduced_motion,cast_origins.cues if is_instance_valid(cast_origins) else {})

func draw_entry_cues() -> void:
	if not throw_spawns.is_empty() or (not sluice_threat_rows.is_empty() and not chestnut_spawns.is_empty()):draw_throw_cues()

func draw_boss_arrival(b: Dictionary,font: Font) -> void:
	var arrival:=boss_entry_countdown(b,boss_arrivals)
	if arrival.is_empty():return
	if not boss_arrival_plate:
		boss_arrival_plate=StyleBoxFlat.new()
		boss_arrival_plate.bg_color=Color("654437");boss_arrival_plate.border_color=Color("e7c28b")
		boss_arrival_plate.set_border_width_all(1);boss_arrival_plate.set_corner_radius_all(7)
		boss_arrival_plate.shadow_color=Color("492b2650");boss_arrival_plate.shadow_size=2
		boss_arrival_time=StyleBoxFlat.new();boss_arrival_time.bg_color=Color("ffebbf");boss_arrival_time.set_corner_radius_all(5)
	var entry: Vector2=app.model.enemy_position({"lane":arrival.lane,"distance":0})
	# Keep the notice near the actual lane but above silhouettes (HP, bodies,
	# entrance arrows). No extra line, floating text or overlay at spawn.
	var point:=Vector2(clampf(entry.x+7.,14.,801.),clampf(entry.y-105.,50.,455.)).round()
	var rect:=Rect2(point,Vector2(130,26))
	mechanism_cues.draw_style_box(boss_arrival_plate,rect)
	var crown:=point+Vector2(13,13)
	if not (has_method("m3c_glyph") and call("m3c_glyph",mechanism_cues,"boss_imminent_badge",crown,Vector2(21,21))):
		mechanism_cues.draw_colored_polygon(PackedVector2Array([crown+Vector2(-6,-4),crown+Vector2(-2,-1),crown+Vector2(0,-6),crown+Vector2(3,-1),crown+Vector2(6,-4),crown+Vector2(4,4),crown+Vector2(-4,4)]),Color("f4ca80"))
		mechanism_cues.draw_line(crown+Vector2(-4,6),crown+Vector2(4,6),Color("ffdb9e"),1.2,true)
	var baseline:=roundf(rect.get_center().y+(font.get_ascent(14)-font.get_descent(14))*.5)
	mechanism_cues.draw_string(font,Vector2(point.x+25,baseline),"首领将至",HORIZONTAL_ALIGNMENT_LEFT,-1,14,Color("fff3de"))
	var clock_rect:=Rect2(point+Vector2(88,3),Vector2(38,20))
	mechanism_cues.draw_style_box(boss_arrival_time,clock_rect)
	mechanism_cues.draw_string(font,Vector2(clock_rect.position.x,baseline),"%d秒" % arrival.seconds,HORIZONTAL_ALIGNMENT_CENTER,38,14,Color("70422f"))

static func boss_entry_countdown(b: Dictionary,rows: Array) -> Dictionary:
	if b.get("phase","")!="battle":return {}
	for row in rows:
		if int(row.index)<int(b.get("spawn_cursor",0)):continue
		var remaining:=int(row.tick)-int(b.tick)
		if remaining>0 and remaining<=100:
			return {"lane":int(row.lane),"seconds":ceili(remaining*.05)}
	return {}

func throw_lane_name(lane: int) -> String:
	if app.model.state.battle.has("sluice_auto"):return ["北门","南门"][lane%2]
	return ["上路","下路"][lane] if app.model.map_data().paths.size()==2 else "第%d路" % (lane+1)


const CombatMarks = preload("res://scripts/garden_guard/s7_4_combat_marks.gd")

func draw_throw_cues() -> void:
	var m=app.model
	var b: Dictionary=m.state.battle
	var tint:=Color("a04a33")
	if not sluice_threat_rows.is_empty() and throw_preview.button_pressed:
		var stamp:="%s:%d:%s:%d"%[b.id,b.wave,b.phase,b.tick]
		if sluice_threat_stamp!=stamp:
			sluice_threat_stamp=stamp
			sluice_threat=SluiceThreat.build(b,sluice_threat_rows,m.map_data().pads)
		for row in sluice_threat.now:entry_cues.draw_polyline(row.points,Color(tint,.48),5,true)
		var next_tint:=Color("436f88")
		for row in sluice_threat.next:
			for i in range(1,row.points.size()):
				entry_cues.draw_dashed_line(row.points[i-1],row.points[i],Color(next_tint,.74),3,7,true)
		for slot in sluice_threat.now_pads:
			entry_cues.draw_arc(m.pad_position(slot),24,0,TAU,36,Color(tint,.85),2,true)
		for slot in sluice_threat.next_pads:
			for j in 8:entry_cues.draw_arc(m.pad_position(slot),28,j*TAU/8,(j+.62)*TAU/8,5,next_tint,2,true)
	elif b.phase=="prep" and throw_preview.button_pressed:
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
						CombatMarks.dabs(entry_cues,point,Vector2(27,22),tint,.86,4,.52)
						previewed_pads.append(point)
						break
	if b.phase!="battle":return
	for enemy in b.enemies:
		if not enemy.has("throw_damage") or enemy.hp<=0:continue
		if is_instance_valid(cast_origins) and cast_origins.cues.has(enemy.id):continue
		var origin: Vector2=m.enemy_position(enemy)
		if enemy.throw_at<0:continue
		for guard in b.guardians:
			if guard.id!=enemy.throw_target or guard.hp<=0:continue
			var point: Vector2=m.pad_position(guard.pad)
			entry_cues.draw_dashed_line(origin,point,Color(tint,.7),2,6)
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

## Scene composition: a deterministic, authored-feeling layout per route.
## Trees frame the field, bushes cluster along edges, ground plants only fill
## open space. Every prop keeps clear of roads, pads, sockets and the granary.
func sync_scene() -> void:
	var m=app.model
	var b: Dictionary=m.state.battle
	if not m.is_s5() or b.is_empty():
		return
	var resolved_theme := SceneTheme.resolve_battle_theme(m, b, app.art)
	var visual_id := str(resolved_theme.get("visual_id", ""))
	var key := "%s|%s|%d|%s" % [str(b.route.get("recipe_id","")),str(b.route.get("variant","")),b.route.get("lanes",[]).size(),str(b.map)]
	if not visual_id.is_empty():
		key = "%s|%s|%d|%s|%s" % [str(b.route.get("recipe_id","")),str(b.route.get("variant","")),b.route.get("lanes",[]).size(),visual_id,str(b.map)]
	var pilot_level := str(b.get("level", ""))
	var pilot_mode := AtmospherePilot.mode_for(pilot_level, visual_id)
	var wetland_rule := int("wetland" in m.level().enabled_terrain) if b.route.get("version",1) == 2 else -1
	key += "|wet:%d" % wetland_rule
	var tier: int = app.atmosphere_weather.tier_for(b) if pilot_mode == "snow" else -1
	# Even identical route recipes get level-seeded greenery, light and weather.
	if not pilot_mode.is_empty():
		key += "|" + pilot_level
	if key==scene_key and (is_same(sample_route, b.route) or sample_route == b.route) and atmosphere_pilot.mode == pilot_mode and tier == atmosphere_snow_tier:
		return
	scene_key=key
	sample_route=b.route
	sample_map=b.map
	road_samples.clear()
	# G038 auto sluice composites its grouped wetland texture instead of generic marks.
	route_surface.external_wet_art = b.has("sluice_auto")
	route_surface.setup(b.route,b.map,app.art,resolved_theme,wetland_rule)
	for lane in range(b.route.paths.size()):
		for distance in range(0,int(m.path_length(lane))+1,10):
			road_samples.append(m.enemy_position({"lane":lane,"distance":distance}))
	cache_route_directions()
	build_scene_decor()
	if pilot_mode == "snow":
		snowbank = Snowbank.new()
		snowbank.install(self,pilot_level)
	var summer_vista := pilot_mode == "summer" and SummerVista.matches(pilot_level)
	var summer_crowns: Array[Rect2] = []
	if summer_vista:
		# Replace the artwork before querying opaque pixels for insect perches.
		for node in decor_nodes:
			if node is Sprite2D and node.get_parent() == scenery_under_layer:
				SummerVista.apply_ground_module(node, app.art, pilot_level)
		summer_crowns = _summer_vista_crowns(pilot_level)
	ground_markers.queue_redraw()
	build_ground_details()
	ambient_seeds.clear()
	if ambient != null:
		var amb_count := int(resolved_theme.get("ambient", {}).get("count", 7))
		for i in range(amb_count):
			var rng2 := [Routes.stream(411, scene_key + str(i), "ambient")]
			ambient_seeds.append(Vector3(
				40.0 + float(Routes.uniform(rng2, 880)),
				30.0 + float(Routes.uniform(rng2, 470)),
				float(Routes.uniform(rng2, 100)) / 100.0
			))
		ambient.queue_redraw()
	# Match the resolved official theme, not a map name or a save setting.
	var pilot_roads: Array[Vector2] = []
	var pilot_occupied := PackedVector2Array()
	var pilot_fixtures := PackedVector2Array()
	var spring_prop_keepout := Rect2()
	if not pilot_mode.is_empty():
		pilot_roads.assign(road_samples)
		for i in range(m.map_data().pads.size()):
			pilot_occupied.append(m.pad_position(i))
		if m.facilities_open():
			for lane in range(b.route.paths.size()):
				pilot_occupied.append(m.facility_position(lane))
		for prop in decor_nodes:
			if is_instance_valid(prop) and prop.get_parent() == scenery_under_layer:
				pilot_fixtures.append(prop.position)
				if bool(resolved_theme.get("opening_vista_active", false)) and prop.get_meta("alias", "") == "s74_g001_intro_windmill":
					# Exclude clump roots far enough outside the full sail sweep for swaying tips.
					var mill_rect: Rect2 = prop.get_meta("board_rect", Rect2())
					if mill_rect.has_area():
						spring_prop_keepout = mill_rect.grow(28.0)
	var pilot_goals := _goal_points()
	var reduced: bool = m.state.settings.reduced_motion
	var insect_perches := PackedVector2Array()
	if pilot_mode in ["spring", "forest", "summer"]:
		insect_perches = _scenery_perch_points(pilot_occupied, pilot_goals)
	var spring_ground_keepouts: Array[Rect2] = []
	if pilot_mode == "spring" and pilot_level != "G001":
		spring_ground_keepouts = _atmosphere_prop_footprints()
		spring_ground_keepouts.append_array(_vista_land_footprints())
	atmosphere_pilot.configure(pilot_mode, pilot_roads, pilot_occupied, pilot_goals, pilot_fixtures, pilot_level, insect_perches, spring_prop_keepout, spring_ground_keepouts)
	atmosphere_pilot.advance(0.0, false, reduced, false)
	atmosphere_snow_tier = tier
	atmosphere_snow.visible = tier >= 0
	if atmosphere_snow.visible:
		atmosphere_snow.configure(tier, pilot_occupied, pilot_goals)
		atmosphere_snow.set_road_points(PackedVector2Array(pilot_roads))
		atmosphere_snow.advance(0.0, false, reduced, false)
	atmosphere_ancient.visible = pilot_mode == "ancient"
	if atmosphere_ancient.visible:
		atmosphere_ancient.configure(pilot_roads, pilot_occupied, pilot_goals, pilot_fixtures)
		atmosphere_ancient.advance(0.0, false, reduced, false)
	route_surface.wetland_ripple_draw = Callable()
	atmosphere_summer.visible = pilot_mode == "summer"
	atmosphere_summer_life.visible = atmosphere_summer.visible
	summer_light.visible = summer_vista
	summer_breeze.visible = summer_vista
	if atmosphere_summer.visible:
		var summer_theme := resolved_theme.duplicate()
		var ground_cfg: Dictionary = resolved_theme.get("ground", {})
		var terrain_alias := str(ground_cfg.get("terrain", ""))
		if not terrain_alias.is_empty():
			summer_theme["summer_brook_terrain_texture"] = app.art.texture(terrain_alias)
		summer_theme["atmosphere_level_id"] = pilot_level
		var wet: PackedVector2Array = route_surface.wet_road_marks if route_surface.campaign_wetland >= 0 else PackedVector2Array(route_surface.wetland_cells)
		summer_theme["summer_life_wetland_points"] = wet
		summer_theme["summer_pond_surface_owner"] = route_surface
		var summer_surfaces := _atmosphere_prop_footprints()
		summer_theme["summer_life_prop_rects"] = summer_surfaces
		summer_theme["summer_roam_perches"] = insect_perches
		atmosphere_summer.configure(pilot_roads, pilot_occupied, pilot_goals, pilot_fixtures, summer_theme)
		atmosphere_summer.advance(0.0, false, reduced, false)
		atmosphere_summer_life.configure(pilot_roads, pilot_occupied, pilot_goals, pilot_fixtures, summer_theme)
		atmosphere_summer_life.advance(0.0, false, reduced, false)
		if summer_vista:
			_add_summer_shore_stones(pilot_level, wet, summer_surfaces)
			var wet_points := PackedVector2Array(wet)
			summer_light.configure(pilot_level, pilot_roads, pilot_occupied, pilot_goals, wet_points, summer_surfaces, summer_crowns, atmosphere_summer)
			for stones: Sprite2D in summer_light.make_pond_stones():
				scenery_under_layer.add_child(stones)
				decor_nodes.append(stones)
			for accent: Sprite2D in summer_light.make_glade_accents(app.art):
				scenery_under_layer.add_child(accent)
				decor_nodes.append(accent)
			summer_light.advance(0.0, false, reduced, false)
			if AuthoredVistas.active("region-02") and not visual_id.is_empty():
				# Existing ponds are planned from the original prop set first;
				# a new meadow must never paint on top of its water or bank.
				var summer_keepouts: Array[Rect2] = []
				for pond: Rect2 in summer_light.board_plan().ponds:
					summer_keepouts.append(pond.grow(9.0))
				for point: Vector2 in wet:
					summer_keepouts.append(Rect2(point-Vector2(55,36),Vector2(110,72)))
				if pilot_level == "G100":
					summer_keepouts.append(Rect2(0,0,316,540))
				_install_vista_groups(pilot_level,"region-02",pilot_level=="G100",true,summer_keepouts)
			var breeze_blocked := _atmosphere_prop_footprints()
			breeze_blocked.append_array(_vista_land_footprints())
			summer_breeze.configure(pilot_level, pilot_roads, pilot_occupied, pilot_goals, wet_points, breeze_blocked, summer_crowns, atmosphere_summer, summer_light.board_plan())
			summer_breeze.advance(0.0, false, reduced, false)
	atmosphere_autumn.visible = pilot_mode == "autumn"
	if atmosphere_autumn.visible:
		var autumn_theme := resolved_theme.duplicate()
		autumn_theme["atmosphere_level_id"] = pilot_level
		# The plate can sit well above the lane endpoint, especially on tall homes.
		var plates: Array[Rect2] = []
		for goal in pilot_goals:
			var plate: Vector2 = goal + BasketTerminal.PLATE
			if b.goal.kind != "dual":
				plate = LandmarkHomes.health_bar_center(active_granary_layout().visible_rect, MAP_ORIGIN, SCENE_TAG_RECT) - MAP_ORIGIN
			plates.append(Rect2(plate - Vector2(59, 18), Vector2(118, 36)))
		autumn_theme["autumn_health_rects"] = plates
		autumn_theme["autumn_prop_rects"] = _atmosphere_prop_footprints()
		atmosphere_autumn.configure(pilot_roads, pilot_occupied, pilot_goals, pilot_fixtures, autumn_theme)
		atmosphere_autumn.advance(0.0, false, reduced, false)
	ambient.visible = atmosphere_pilot.mode.is_empty()

func _add_summer_shore_stones(level: String, ponds: Array[Vector2], props: Array[Rect2]) -> void:
	var brook := level == "G100"
	if not brook and ponds.is_empty():
		return
	const ALIAS := "s74_summer_hero_smooth_stone"
	var texture: Texture2D = app.art.texture(ALIAS)
	if texture == null:
		return
	var m = app.model
	var b: Dictionary = m.state.battle
	var pads: Array = m.map_data().pads
	var goals := _goal_points()
	var facilities: Array[Vector2] = []
	var entries: Array[Vector2] = []
	for lane in range(b.route.paths.size()):
		var entry: Array = b.route.lanes[lane][0]
		entries.append(Vector2(float(entry[0]), float(entry[1])))
		if m.facilities_open():
			facilities.append(facility_visual_position(lane))
	var hud: Array[Rect2] = [Rect2(0, 0, 54, 54), Rect2(745, 0, 215, 48)]
	var rng := [Routes.stream(817, level + "|" + str(b.route.get("recipe_id", "")), "s74_shore")]
	var candidates: Array[Vector2] = []
	# Generate irregular candidates around the actual bank, not around every pond
	# in equal increments. Long connected puddles also have a flooded midsection.
	var wet_guards: Array[Vector2] = ponds.duplicate()
	for pond in ponds:
		for delta in [Vector2(56, 0), Vector2(0, 56)]:
			if pond + delta in ponds:
				wet_guards.append(pond + delta * 0.5)
		var phase := float(Routes.uniform(rng, 1000)) * (TAU / 1000.0)
		for i in range(22):
			var angle := phase + TAU * float(i) / 22.0
			var offset := Vector2(cos(angle) * 45.0, sin(angle) * 36.0)
			candidates.append(pond + offset * (1.05 + float(Routes.uniform(rng, 61)) * 0.01))
	if brook:
		# Read the existing painted-water mask, never make a second river shape.
		candidates.clear()
		for y in range(19, 525, 8):
			for x in range(30, 339, 8):
				var p := Vector2(x + int(Routes.uniform(rng, 9)) - 4, y + int(Routes.uniform(rng, 9)) - 4)
				if atmosphere_summer.mask_covers(p):
					continue
				if _shore_brook_near(p):
					candidates.append(p)
	var placed: Array[Vector2] = []
	var target := 4 if brook else mini(1 + ponds.size(), 2 + int(Routes.uniform(rng, 2)))
	while not candidates.is_empty() and placed.size() < target:
		var index := int(Routes.uniform(rng, candidates.size()))
		var p := candidates[index]
		candidates.remove_at(index)
		if AtmospherePilot._near(p, placed, 92.0 if brook else 77.0):
			continue
		var width := float(17 + Routes.uniform(rng, 11))
		var size := Vector2(width, width * (0.67 + float(Routes.uniform(rng, 12)) * 0.01))
		var rect := Rect2(p - size * 0.5, size)
		if not _region_rect_clear(rect, 33.0, 27.0, props, 2.0, pads, facilities, [], entries, goals, hud):
			continue
		var dry := true
		for q in wet_guards:
			if rect.grow(1.0).intersects(Rect2(q - Vector2(25, 13), Vector2(50, 26))):
				dry = false
				break
		if not dry:
			continue
		if brook and not _shore_rock_clear_of_brook(rect):
			continue
		var sprite := Sprite2D.new()
		sprite.texture = texture
		sprite.position = p
		sprite.scale = size / texture.get_size()
		sprite.flip_h = int(Routes.uniform(rng, 2)) == 0
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		sprite.set_meta("alias", ALIAS)
		sprite.set_meta("summer_shore_stone", true)
		scenery_under_layer.add_child(sprite)
		decor_nodes.append(sprite)
		placed.append(p)
		props.append(rect)


func _shore_brook_near(p: Vector2) -> bool:
	for radius in [24.0, 36.0, 49.0]:
		for i in range(8):
			if atmosphere_summer.mask_covers(p + Vector2.from_angle(float(i) * TAU / 8.0) * radius):
				return true
	return false


func _shore_rock_clear_of_brook(rect: Rect2) -> bool:
	for x in [0.0, 0.25, 0.5, 0.75, 1.0]:
		for y in [0.0, 0.33, 0.67, 1.0]:
			if atmosphere_summer.mask_covers(rect.position + rect.size * Vector2(x, y)):
				return false
	return true


func _summer_vista_crowns(pilot_level: String) -> Array[Rect2]:
	var crowns: Array[Rect2] = []
	for prop in decor_nodes:
		var sprite := prop as Sprite2D
		if not is_instance_valid(sprite) or sprite.get_parent() != scenery_under_layer:
			continue
		var alias := str(sprite.get_meta("alias", ""))
		if not ("tree" in alias or "canopy" in alias or "willow" in alias or alias in ["s74_summer_sprite_001","s74_summer_sprite_003","s74_summer_sprite_004","s74_summer_sprite_005","s74_summer_sprite_006","s74_summer_sprite_007","s74_summer_sprite_012","s74_summer_sprite_026","s74_summer_sprite_039","s74_summer_sprite_045","s74_summer_sprite_046","s74_summer_sprite_047","s74_summer_sprite_048","s74_summer_sprite_051","s74_summer_sprite_052"] or str(sprite.get_meta("s74_region_role", "")) == "trees"):
			continue
		var box := sprite.transform * sprite.get_rect()
		if box.size.y < 44.0 and not (str(sprite.get_meta("s74_region_role", "")) == "trees" or "willow" in alias):
			continue
		sprite.set_meta("summer_canopy", true)
		if SummerVista.apply_willow(sprite, alias, box, pilot_level):
			box = sprite.transform * sprite.get_rect()
		# Deeper summer foliage, not a global tint. Scenery feedback keeps its
		# own modulate color; self_modulate persists when the tree is clicked.
		if not sprite.has_meta("summer_willow"):
			sprite.self_modulate = Color(0.88, 0.99, 0.88)
		crowns.append(box)
	crowns.sort_custom(func(a: Rect2,b: Rect2) -> bool:return a.get_area() > b.get_area())
	return crowns

func _vista_land_footprints() -> Array[Rect2]:
	var rectangles: Array[Rect2] = []
	for sprite in vista_ground_nodes:
		if is_instance_valid(sprite) and sprite.visible:
			rectangles.append(sprite.transform * sprite.get_rect())
	return rectangles


func _atmosphere_prop_footprints() -> Array[Rect2]:
	var rectangles: Array[Rect2] = []
	# The hand-painted terminals are not Sprite2Ds. Keep grass and swaying
	# flowers away from their HP plates as well as the wood landing.
	if app.model.state.battle.get("goal", {}).get("kind", "") == "dual":
		for point in _goal_points():
			rectangles.append(Rect2(point + Vector2(-30, -108), Vector2(146, 152)))
	for prop in decor_nodes:
		var sprite := prop as Sprite2D
		if is_instance_valid(sprite) and sprite.get_parent() == scenery_under_layer:
			rectangles.append(sprite.transform * sprite.get_rect())
	return rectangles

func _scenery_perch_points(occupied: PackedVector2Array, goals: Array[Vector2]) -> PackedVector2Array:
	_perch_owners.clear()
	# Derive reusable landing spots from the opaque pixels of placed props,
	# including the painted canopy and roof, not a list of insect patrol pockets.
	var points := PackedVector2Array()
	var safe := Rect2(20, 38, 920, 478)
	for prop in decor_nodes:
		var sprite := prop as Sprite2D
		if not is_instance_valid(sprite) or sprite.get_parent() != scenery_under_layer or sprite.texture == null:
			continue
		var local := sprite.get_rect()
		var footprint: Rect2 = sprite.transform * local
		if minf(footprint.size.x, footprint.size.y) < 10.0:
			continue
		var placements := 0
		for y in [0.30, 0.49, 0.63, 0.75]:
			for x in [0.48, 0.29, 0.68]:
				var pixel := local.position + local.size * Vector2(float(x), float(y))
				if not sprite.is_pixel_opaque(pixel):
					continue
				var point := sprite.transform * pixel
				if not safe.has_point(point) or AtmospherePilot._near(point, occupied, 30.0) or AtmospherePilot._near(point, goals, 64.0):
					continue
				if AtmospherePilot._near(point, road_samples, 21.0) or AtmospherePilot._near(point, points, 18.0):
					continue
				points.append(point)
				_perch_owners[point] = sprite
				placements += 1
				break
			if placements >= 2:
				break
	return points

func clear_decor() -> void:
	if is_instance_valid(snowbank):
		if snowbank.get_parent() != null:
			snowbank.get_parent().remove_child(snowbank)
		snowbank.queue_free()
	snowbank = null
	vista_plan = {}
	for item in vista_ground_nodes:
		if is_instance_valid(item):
			if item.get_parent() != null:
				item.get_parent().remove_child(item)
			item.queue_free()
	vista_ground_nodes.clear()
	scenery_feedback.clear()
	if is_instance_valid(route_surface) and route_surface.vista_touch.feedback != null:
		route_surface.vista_touch.clear()
		route_surface.queue_redraw()
	entry_details.clear()
	for node in decor_nodes:
		if is_instance_valid(node):
			if node.get_parent() != null:
				node.get_parent().remove_child(node)
			node.queue_free()
	_perch_owners.clear()
	decor_nodes.clear()
	decor_shadows.clear()
	canopy_nodes.clear()
	occupied_pads.clear()

func build_scene_decor() -> void:
	clear_decor()
	var m=app.model
	var b: Dictionary=m.state.battle
	var theme: Dictionary=route_surface.theme
	var sample_sprites: Array = theme.get("sample_sprites", [])
	var level_id := str(b.get("level",""))
	var region := SceneTheme.region_for_level(m.campaign,level_id)
	var rollout := not str(theme.get("visual_id","")).is_empty() and AuthoredVistas.active(region)
	if not sample_sprites.is_empty() and scenery_under_layer != null:
		_build_sample_scene_decor(theme, sample_sprites)
		if bool(theme.get("opening_vista_active",false)):
			vista_plan = {"mode":"opening","groups":[]}
		elif bool(theme.get("authored_vista_active",false)):
			var parts: Array[Dictionary] = []
			for item in decor_nodes:
				parts.append({"alias":str(item.get_meta("alias","")),"rect":item.get_meta("board_rect",Rect2())})
			vista_plan = {"mode":"authored","groups":[{"id":"authored","ground_rect":Rect2(),"props":parts}]}
		elif rollout and region != "region-02":
			_install_vista_groups(level_id,region,true)
		else:
			vista_plan = {"mode":"legacy_sample","groups":[]}
		return
	var region_props: Dictionary = theme.get("region_props", {})
	if not region_props.is_empty() and scenery_under_layer != null:
		# Summer water and willow shade use the original scenery footprints.
		# Four-route layouts also keep their reviewed props. Add only safe terrain.
		var keep_native: bool = region == "region-02" or b.route.paths.size() >= 4
		if rollout and not keep_native and _install_vista_groups(level_id,region,false):
			return
		_build_region_scene_decor(theme, region_props)
		if rollout and keep_native and region != "region-02":
			_install_vista_groups(level_id,region,false,true)

		return
	var rng := [m.Routes.stream(733,b.route.recipe_id+"|"+str(theme.get("id",b.map))+"|"+str(b.route.lanes.size()),"decor")]
	var pool := _scene_candidates(rng)
	var placed: Array[Dictionary] = []
	var pads: Array = m.map_data().pads
	var goal_points := _goal_points()
	structure_rect = Rect2()
	if goal_points.size() == 1:
		structure_rect = Rect2(goal_points[0] + Vector2(-42.0, -142.0), Vector2(166.0, 206.0))
	var entries: Array[Vector2] = []
	for lane in range(b.route.lanes.size()):
		entries.append(Vector2(float(b.route.lanes[lane][0][0]),float(b.route.lanes[lane][0][1])))
	var decor: Dictionary=theme.get("decor",{})
	var layout: Dictionary=theme.get("composition",{})
	var trees := _decor_pool(decor,"trees")
	var bushes := _decor_pool(decor,"bushes")
	var props := _decor_pool(decor,"props")
	var plants := _decor_pool(decor,"ground")
	# Authoring rule for the whole map: a few readable groups and a lot of
	# quiet ground. Scattering every prop over a jittered grid was what made
	# the field look seeded at random instead of planted.
	var context := {"rng":rng,"pads":pads,"goals":goal_points,"entries":entries,"placed":placed}
	# 1. Small woodlands: two groves of three to four trunks each.
	var groves := _grove_anchors(pool,context,int(layout.get("groves",3)),62.0)
	for grove in groves:
		var trunks := 3 + int(Routes.uniform(rng,2))
		for index in range(trunks):
			var angle := TAU*float(index)/float(trunks)+float(Routes.uniform(rng,60))/100.0
			var reach := 24.0+float(Routes.uniform(rng,24))
			var point := grove+Vector2.from_angle(angle)*Vector2(reach,reach*.58)
			_place_group_member("trees",_pick_decor(trees,rng),point,_decor_scale(decor,"trees",rng),context)
	# 2. Undergrowth hugs the grove floor, then the map edge.
	for grove in groves:
		var clumps := 2+int(Routes.uniform(rng,2))
		for index in range(clumps):
			var angle := TAU*(float(index)/float(clumps)+.18)
			var point := grove+Vector2.from_angle(angle)*Vector2(52.0+float(Routes.uniform(rng,26)),38.0+float(Routes.uniform(rng,18)))
			_place_group_member("bushes",_pick_decor(bushes,rng),point,_decor_scale(decor,"bushes",rng),context)
	_edge_clumps(pool,context,bushes,decor,int(layout.get("edge_clumps",3)))
	# 3. Props only where a farmhand would leave them: the yard, a grove edge,
	#    and one signpost at a lane mouth.
	for point in _prop_spots(pool,context,groves,int(layout.get("props",2))):
		_place_group_member("props",_pick_decor(props,rng),point,_decor_scale(decor,"props",rng),context)
	# 4. Loose ground plants sit in thin drifts, not an even sprinkle.
	_ground_drifts(pool,context,plants,decor,int(layout.get("ground_drifts",4)))
	if goal_points.size()==1:
		_add_granary_setting(goal_points[0],decor,context)
	for lane in range(entries.size()):
		_add_entry_setting(entries[lane],lane,SceneTheme.detail_style(theme))
	queue_redraw()

func _vista_board(curated: bool) -> Dictionary:
	var m = app.model
	var b: Dictionary = m.state.battle
	var params := {"roads":road_samples, "pads":[], "facilities":[], "entries":[], "goals":_goal_points(),
		"wetlands":[], "occupied":[], "protected":[Rect2(8,6,43,40),Rect2(752,0,208,30)],
		"lanes":b.route.paths.size(), "variant":str(b.route.get("variant","")), "curated":curated}
	for i in range(m.map_data().pads.size()):
		params.pads.append(m.pad_position(i))
	for i in range(b.route.paths.size()):
		params.entries.append(m.enemy_position({"lane":i,"distance":0.0}))
		# Reserve the socket even before the player unlocks facilities.
		params.facilities.append(m.facility_position(i))
	for slot in b.route.get("wetland_cells", []):
		params.wetlands.append(Vector2(60.0 + 56.0*float(slot[0]),88.0 + 56.0*float(slot[1])))
	if structure_rect.has_area():
		params.protected.append(structure_rect)
	if b.get("goal",{}).get("kind","") == "dual":
		for goal: Vector2 in params.goals:
			# Reserve the painted approach, grounded basket and its HP pill.
			params.protected.append(Rect2(goal+Vector2(-30.0,-108.0),Vector2(146.0,152.0)))
	if curated:
		for item in decor_nodes:
			var s := item as Sprite2D
			if s != null and s.texture != null and s.visible:
				var footprint := s.transform * s.get_rect()
				params.occupied.append(footprint.grow(6.0))
	return params

func _vista_sprite(alias: String, rect: Rect2, mirrored := false) -> Sprite2D:
	var tex: Texture2D = app.art.texture(alias)
	if tex == null:
		return null
	var item := Sprite2D.new()
	item.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	item.texture = tex
	item.centered = false
	item.position = rect.position
	item.scale = rect.size/tex.get_size()
	item.flip_h = mirrored
	item.set_meta("alias",alias)
	item.set_meta("board_rect",rect)
	scenery_under_layer.add_child(item)
	return item

func _install_vista_groups(level_id: String, region: String, curated: bool, keep_native := false, extra_keepouts: Array[Rect2] = []) -> bool:
	var land_alias := AuthoredVistas.land_alias(region)
	if not app.art.config.get("textures",{}).has(land_alias) or app.art.texture(land_alias) == null:
		return false
	var goals := _goal_points()
	structure_rect = Rect2()
	if goals.size() == 1:
		structure_rect = Rect2(goals[0]+Vector2(-42.0,-142.0),Vector2(166.0,206.0))
	var fit := _vista_board(curated or keep_native)
	fit.curated = curated
	fit.keep_native = keep_native
	fit.has_native_yard = false
	if keep_native:
		for item in decor_nodes:
			var alias := str(item.get_meta("alias",""))
			if alias.contains("shed") or alias.contains("lodge") or alias.contains("house") or alias.contains("barn"):
				fit.has_native_yard = true
				break
	fit.protected.append_array(extra_keepouts)
	if curated and level_id == "G050":
		# The spring sample paints this creek into the ground texture; it is
		# not represented by route wetlands or a separate obstruction sprite.
		fit.protected.append_array([Rect2(0,391,214,29),Rect2(183,388,186,116),Rect2(321,468,70,72)])
	var plan := AuthoredVistas.plan_for(level_id,region,fit,AuthoredVistas.catalog())
	var groups: Array = plan.get("groups",[])
	if groups.is_empty():
		# Leave the reviewed native scenery intact on a genuinely crowded map.
		vista_plan = plan
		return false
	# Check all required textures before creating any node. Keep the original
	# decor on a missing asset instead of leaving a half-loaded group on screen.
	for row in groups:
		for part in row.props:
			if app.art.texture(str(part.alias)) == null:
				return false
	for row in groups:
		var land: Rect2 = row.ground_rect
		if land.has_area():
			var ground_node := _vista_sprite(land_alias,land,bool(row.get("flip",false)))
			ground_node.set_meta("vista_landform",true)
			ground_node.set_meta("vista_group",str(row.id))
			scenery_under_layer.move_child(ground_node,0)
			vista_ground_nodes.append(ground_node)
		for part in row.props:
			var node := _vista_sprite(str(part.alias),part.rect)
			node.set_meta("vista_group",str(row.id))
			node.set_meta("s74_region_prop",true)
			decor_nodes.append(node)
	vista_plan = plan
	queue_redraw()
	return true


func _build_sample_scene_decor(theme: Dictionary, sample_sprites: Array) -> void:
	var goal_points := _goal_points()
	structure_rect = Rect2()
	if goal_points.size() == 1:
		structure_rect = Rect2(goal_points[0] + Vector2(-42.0, -142.0), Vector2(166.0, 206.0))
	var fade_by_asset: Dictionary = {}
	for mask_row in theme.get("pad_fade_masks", []):
		if mask_row is Dictionary:
			fade_by_asset[str(mask_row.get("asset_id", ""))] = mask_row
	var strip_black := bool(theme.get("strip_buried_black", false))
	var shared_strip_mat: ShaderMaterial = null
	if strip_black:
		shared_strip_mat = ShaderMaterial.new()
		shared_strip_mat.shader = PadLocalFadeShader
		shared_strip_mat.set_shader_parameter("pad_center", Vector2(-9999.0, -9999.0))
		shared_strip_mat.set_shader_parameter("strip_buried_black", true)
	for spec in sample_sprites:
		if not spec is Dictionary:
			continue
		var alias := str(spec.get("alias", spec.get("asset_id", "")))
		var texture: Texture2D = app.art.texture(alias)
		if texture == null:
			continue
		var tex_size := texture.get_size()
		if tex_size.x <= 0.0 or tex_size.y <= 0.0:
			continue
		var draw_arr: Array = spec.get("draw_size_board_px", [tex_size.x, tex_size.y])
		var anchor_arr: Array = spec.get("anchor_board_px", [0.0, 0.0])
		var pivot_arr: Array = spec.get("pivot_px", [0.0, 0.0])
		var draw_size := Vector2(float(draw_arr[0]), float(draw_arr[1]))
		var scale_vec := Vector2(draw_size.x / tex_size.x, draw_size.y / tex_size.y)
		var sprite := Sprite2D.new()
		sprite.texture = texture
		sprite.centered = false
		sprite.scale = scale_vec
		# Single pivot contract: pixel pivot scaled linearly by sprite.scale aligns
		# top-left identically to anchor_board_px - pivot_uv * draw_size_board_px.
		sprite.offset = Vector2(-float(pivot_arr[0]), -float(pivot_arr[1]))
		sprite.position = Vector2(float(anchor_arr[0]), float(anchor_arr[1]))
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		sprite.set_meta("alias", alias)
		sprite.set_meta("s74_sample", true)
		if bool(theme.get("opening_vista_active", false)):
			sprite.set_meta("board_rect", Rect2(sprite.position + sprite.offset * scale_vec, draw_size))
			sprite.set_meta("g001_intro_prop", true)
			sprite.set_meta("s74_region_prop", true) # Keep the existing prop bounce anchored at its foot.
		if bool(theme.get("authored_vista_active", false)):
			sprite.set_meta("board_rect", Rect2(sprite.position + sprite.offset*scale_vec,draw_size))
			sprite.set_meta("s74_region_prop", true)
			sprite.set_meta("vista_group", "authored")
		var asset_id := str(spec.get("asset_id", alias))
		if fade_by_asset.has(asset_id):
			var mask_cfg: Dictionary = fade_by_asset[asset_id]
			var tl_arr: Array = spec.get("top_left_board_px", [sprite.position.x + sprite.offset.x * scale_vec.x, sprite.position.y + sprite.offset.y * scale_vec.y])
			var pad_arr: Array = mask_cfg.get("board_px", [-9999.0, -9999.0])
			var mat := ShaderMaterial.new()
			mat.shader = PadLocalFadeShader
			mat.set_shader_parameter("board_top_left", Vector2(float(tl_arr[0]), float(tl_arr[1])))
			mat.set_shader_parameter("draw_size", draw_size)
			mat.set_shader_parameter("pad_center", Vector2(float(pad_arr[0]), float(pad_arr[1])))
			mat.set_shader_parameter("inner_radius", float(mask_cfg.get("inner_radius", 24.0)))
			mat.set_shader_parameter("outer_radius", float(mask_cfg.get("outer_radius", 44.0)))
			mat.set_shader_parameter("min_alpha", float(mask_cfg.get("min_alpha", 0.12)))
			mat.set_shader_parameter("strip_buried_black", strip_black)
			sprite.material = mat
			sprite.set_meta("pad_fade_mask", mask_cfg)
		elif shared_strip_mat != null:
			sprite.material = shared_strip_mat
		scenery_under_layer.add_child(sprite)
		decor_nodes.append(sprite)
		if bool(theme.get("opening_vista_active", false)) and alias == "s74_g001_intro_windmill":
			OpeningMotion.attach(self, sprite, app.art)
		if alias.begins_with("s5_scene_tree"):
			canopy_nodes.append(sprite)
	queue_redraw()


func _rect_point_dist_sq(rect: Rect2, pt: Vector2) -> float:
	var cx := clampf(pt.x, rect.position.x, rect.end.x)
	var cy := clampf(pt.y, rect.position.y, rect.end.y)
	var dx := cx - pt.x
	var dy := cy - pt.y
	return dx * dx + dy * dy


func _region_rect_clear(rect: Rect2, road_margin: float, pad_margin: float, placed_rects: Array[Rect2], prop_gap: float,
		pads: Array, facilities: Array[Vector2], wetlands: Array[Vector2], entries: Array[Vector2],
		goal_points: Array[Vector2], hud_blocks: Array[Rect2]) -> bool:
	if rect.position.x < 3.0 or rect.position.y < 3.0 or rect.end.x > 957.0 or rect.end.y > 537.0:
		return false
	for hb in hud_blocks:
		if rect.intersects(hb):
			return false
	if goal_points.size() == 1 and structure_rect.size.x > 0.0 and rect.intersects(structure_rect):
		return false
	elif goal_points.size() > 1:
		for gp in goal_points:
			if rect.intersects(Rect2(gp+Vector2(-30.0,-108.0),Vector2(146.0,152.0))) or _rect_point_dist_sq(rect, gp) < 66.0 * 66.0:
				return false
	var road_lim2 := road_margin * road_margin
	for q in road_samples:
		if _rect_point_dist_sq(rect, q) < road_lim2:
			return false
	var pad_lim2 := pad_margin * pad_margin
	for pad in pads:
		if _rect_point_dist_sq(rect, Vector2(float(pad[0]), float(pad[1]))) < pad_lim2:
			return false
	for fac in facilities:
		if _rect_point_dist_sq(rect, fac) < 36.0 * 36.0:
			return false
	for wet in wetlands:
		if _rect_point_dist_sq(rect, wet) < 34.0 * 34.0:
			return false
	for ent in entries:
		if _rect_point_dist_sq(rect, ent) < 52.0 * 52.0:
			return false
	var padded := rect.grow(prop_gap)
	for other in placed_rects:
		if padded.intersects(other):
			return false
	return true


func _build_region_scene_decor(theme: Dictionary, region_props: Dictionary) -> void:
	var m = app.model
	var b: Dictionary = m.state.battle
	var goal_points := _goal_points()
	structure_rect = Rect2()
	if goal_points.size() == 1:
		structure_rect = Rect2(goal_points[0] + Vector2(-42.0, -142.0), Vector2(166.0, 206.0))
	var pads: Array = m.map_data().pads
	var facilities: Array[Vector2] = []
	if m.facilities_open():
		for slot in range(b.route.paths.size()):
			facilities.append(facility_visual_position(slot))
	var wetlands: Array[Vector2] = []
	for cell in b.route.get("wetland_cells", []):
		wetlands.append(Vector2(60.0 + 56.0 * float(cell[0]), 88.0 + 56.0 * float(cell[1])))
	var entries: Array[Vector2] = []
	for lane in range(b.route.lanes.size()):
		entries.append(Vector2(float(b.route.lanes[lane][0][0]), float(b.route.lanes[lane][0][1])))
	var hud_blocks: Array[Rect2] = [
		Rect2(0.0, 0.0, 52.0, 52.0),
		Rect2(746.0, 0.0, 214.0, 44.0),
	]
	var seed_key := "%s|%s|%s|%s" % [str(b.get("level", "")), str(b.route.get("recipe_id", "")), str(b.route.get("variant", "")), str(theme.get("visual_id", ""))]
	var rng := [Routes.stream(817, seed_key, "s74_region")]
	var candidates: Array[Vector2] = []
	for gy in range(22, 522, 26):
		for gx in range(22, 942, 26):
			var jx := float(Routes.uniform(rng, 17)) - 8.0
			var jy := float(Routes.uniform(rng, 17)) - 8.0
			candidates.append(Vector2(clampf(float(gx) + jx, 12.0, 948.0), clampf(float(gy) + jy, 12.0, 528.0)))
	for i in range(candidates.size() - 1, 0, -1):
		var j := int(Routes.uniform(rng, i + 1))
		var tmp := candidates[i]
		candidates[i] = candidates[j]
		candidates[j] = tmp

	var placed_rects: Array[Rect2] = []
	var placements: Array[Dictionary] = []
	var counts: Dictionary = region_props.get("counts", {})

	var pass_specs: Array[Dictionary] = [
		{"key": "landmarks", "target": int(counts.get("landmarks", 2)), "road_m": 36.0, "pad_m": 34.0, "gap": 10.0, "same_dist": 230.0, "unique": true},
		{"key": "trees", "target": int(counts.get("trees", 7)), "road_m": 33.0, "pad_m": 30.0, "gap": 6.0, "same_dist": 74.0, "unique": false},
		{"key": "accents", "target": int(counts.get("accents", 5)), "road_m": 33.0, "pad_m": 30.0, "gap": 8.0, "same_dist": 94.0, "unique": false},
	]
	for pspec in pass_specs:
		var raw_pool: Array = region_props.get(str(pspec.key), [])
		var target := int(pspec.target)
		if raw_pool.is_empty() or target <= 0:
			continue
		var pool: Array = raw_pool.duplicate()
		for pi in range(pool.size() - 1, 0, -1):
			var pj := int(Routes.uniform(rng, pi + 1))
			var ptmp: Variant = pool[pi]
			pool[pi] = pool[pj]
			pool[pj] = ptmp
		var unique_pick := bool(pspec.get("unique", false))
		if unique_pick:
			target = mini(target, pool.size())
		var same_centers: Array[Vector2] = []
		var same_lim2 := float(pspec.same_dist) * float(pspec.same_dist)
		var placed_n := 0
		for center in candidates:
			if placed_n >= target:
				break
			var too_close := false
			for sc in same_centers:
				if center.distance_squared_to(sc) < same_lim2:
					too_close = true
					break
			if too_close:
				continue
			var item: Dictionary = pool[placed_n] if unique_pick else pool[(placed_n + int(Routes.uniform(rng, pool.size()))) % pool.size()]
			var sr: Array = item.get("scale_range", [0.85, 1.0])
			var sc_f := lerpf(float(sr[0]), float(sr[1]), float(Routes.uniform(rng, 100)) / 100.0)
			var base_ds: Array = item.get("draw_size_board_px", [64.0, 64.0])
			var draw_size := Vector2(float(base_ds[0]) * sc_f, float(base_ds[1]) * sc_f)
			var rect := Rect2(center - draw_size * 0.5, draw_size)
			if not _region_rect_clear(rect, float(pspec.road_m), float(pspec.pad_m), placed_rects, float(pspec.gap),
					pads, facilities, wetlands, entries, goal_points, hud_blocks):
				continue
			var flip := bool(item.get("flip_ok", false)) and Routes.uniform(rng, 2) == 0
			placed_rects.append(rect)
			same_centers.append(center)
			placements.append({
				"alias": str(item.get("alias", item.get("asset_id", ""))),
				"rect": rect,
				"flip": flip,
				"sort_y": rect.end.y,
				"role": str(pspec.key),
			})
			placed_n += 1

	placements.sort_custom(func(a: Dictionary, b2: Dictionary) -> bool: return float(a.sort_y) < float(b2.sort_y))
	var strip_black := bool(theme.get("strip_buried_black", false))
	var shared_strip_mat: ShaderMaterial = null
	if strip_black:
		shared_strip_mat = ShaderMaterial.new()
		shared_strip_mat.shader = PadLocalFadeShader
		shared_strip_mat.set_shader_parameter("pad_center", Vector2(-9999.0, -9999.0))
		shared_strip_mat.set_shader_parameter("strip_buried_black", true)
	var tree_count := 0
	for entry_p in placements:
		var alias := str(entry_p.alias)
		var texture: Texture2D = app.art.texture(alias)
		if texture == null:
			continue
		var tex_size := texture.get_size()
		if tex_size.x <= 0.0 or tex_size.y <= 0.0:
			continue
		var rect: Rect2 = entry_p.rect
		var sprite := Sprite2D.new()
		sprite.texture = texture
		sprite.centered = false
		sprite.flip_h = bool(entry_p.flip)
		if entry_p.role == "trees":
			# Fit a sapling, a tall crown and a squat crown inside the approved
			# footprint. Never shift the trunk base or consume placement RNG.
			var variant := tree_count % 4
			tree_count += 1
			var factor: Vector2 = [Vector2.ONE,Vector2(.82,.94),Vector2(.82,.78),Vector2(.98,.87)][variant]
			var inset := rect.size * (Vector2.ONE - factor)
			rect = Rect2(rect.position + inset * Vector2(.5,1),rect.size - inset)
			sprite.self_modulate = [Color.WHITE,Color("f2fcf5"),Color("fff7e8"),Color("fff1ef")][variant]
		sprite.position = rect.position
		sprite.scale = Vector2(rect.size.x / tex_size.x, rect.size.y / tex_size.y)
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		sprite.set_meta("alias", alias)
		sprite.set_meta("s74_region_prop", true)
		sprite.set_meta("s74_region_role", str(entry_p.role))
		sprite.set_meta("board_rect", rect)
		if shared_strip_mat != null:
			sprite.material = shared_strip_mat
		scenery_under_layer.add_child(sprite)
		decor_nodes.append(sprite)
	queue_redraw()


func _decor_pool(decor: Dictionary, category: String) -> Array:
	var items: Array = decor.get(category,{}).get("items",[])
	return items

func _decor_scale(decor: Dictionary, category: String, rng: Array) -> float:
	var span: Array = decor.get(category,{}).get("scale",[.44,.6])
	return lerpf(float(span[0]),float(span[1]),float(Routes.uniform(rng,100))/100.0)

func _pick_decor(items: Array, rng: Array) -> String:
	if items.is_empty():return ""
	return String(items[Routes.uniform(rng,items.size())])

## Groves are chosen from open ground, kept far from each other and from the
## road, so a map never ends up with one lonely tree in a corner.
func _grove_anchors(pool: Array[Dictionary], context: Dictionary, wanted: int, clearance: float) -> Array[Vector2]:
	var groves: Array[Vector2] = []
	for candidate in pool:
		if groves.size()>=wanted:break
		var point: Vector2=candidate.p
		if candidate.road<clearance:continue
		# A grove needs headroom above its foot or the canopy is clipped by the
		# board edge, which reads as a tree growing out of the frame.
		if point.y<126.0 or point.y>468.0:continue
		if not _open_ground(point,context,30.0):continue
		var too_close := false
		for grove in groves:
			if grove.distance_to(point)<180.0:
				too_close=true
				break
		if too_close:continue
		groves.append(point)
	return groves

func _open_ground(point: Vector2, context: Dictionary, radius: float) -> bool:
	if point.x<34.0 or point.x>926.0 or point.y<30.0 or point.y>516.0:return false
	for pad in context.pads:
		if point.distance_to(Vector2(pad[0],pad[1]))<radius+56.0:return false
	for goal in context.goals:
		if point.distance_to(goal)<128.0:return false
	for entry in context.entries:
		if point.distance_to(entry)<66.0:return false
	for item in context.placed:
		if point.distance_to(item.at)<radius+float(item.radius)*.3:return false
	return true

func _place_group_member(category: String, alias: String, point: Vector2, scale: float, context: Dictionary) -> bool:
	if alias.is_empty():return false
	var crown := _decor_radius(alias,scale,category)
	if not _decor_spot_free(category,point,_road_distance(point),context.pads,context.goals,context.entries,context.placed,crown):
		return false
	_spawn_decor(alias,point,scale,_decor_height(alias,scale))
	context.placed.append({"at":point,"radius":crown,"category":category})
	return true

## A short run of undergrowth along the outer edge of the field. It stops the
## canvas border from reading as a hard cut without covering playable ground.
func _edge_clumps(pool: Array[Dictionary], context: Dictionary, bushes: Array, decor: Dictionary, wanted: int) -> void:
	var made := 0
	var rng: Array=context.rng
	for candidate in pool:
		if made>=wanted:break
		var point: Vector2=candidate.p
		var edge := minf(minf(point.x,960.0-point.x),minf(point.y,540.0-point.y))
		if edge>92.0:continue
		if candidate.road<34.0:continue
		var anchor_ok := _open_ground(point,context,18.0)
		if not anchor_ok:continue
		for index in range(3):
			var offset := Vector2(float(index-1)*16.0,float(index%2)*9.0)
			_place_group_member("bushes",_pick_decor(bushes,rng),point+offset,_decor_scale(decor,"bushes",rng)*.88,context)
		made+=1

## Props belong to a place: crates and barrels near the yard, a stump at a
## woodland edge, a signpost where a lane begins.
func _prop_spots(pool: Array[Dictionary], context: Dictionary, groves: Array[Vector2], wanted: int) -> Array[Vector2]:
	var spots: Array[Vector2] = []
	for grove in groves:
		for angle in [2.1,4.4]:
			var point := grove+Vector2.from_angle(angle)*Vector2(56.0,42.0)
			if _open_ground(point,context,8.0):
				spots.append(point)
				break
		if spots.size()>=wanted:break
	if spots.size()<wanted:
		for candidate in pool:
			if candidate.road<40.0:continue
			if not _open_ground(candidate.p,context,8.0):continue
			spots.append(candidate.p)
			if spots.size()>=wanted:break
	return spots

## Ground plants in loose drifts of three to five, only along the road shoulder
## and the grove floor. This replaces the evenly repeated round weed patches.
func _ground_drifts(pool: Array[Dictionary], context: Dictionary, plants: Array, decor: Dictionary, limit: int) -> void:
	if plants.is_empty():return
	var rng: Array=context.rng
	var drifts := 0
	for candidate in pool:
		if drifts>=limit:break
		var point: Vector2=candidate.p
		if candidate.road<30.0:continue
		if not _open_ground(point,context,12.0):continue
		var size := 3+int(Routes.uniform(rng,3))
		for index in range(size):
			var offset := Vector2(float(Routes.uniform(rng,36))-18.0,float(Routes.uniform(rng,22))-11.0)
			_place_group_member("ground",_pick_decor(plants,rng),point+offset,_decor_scale(decor,"ground",rng),context)
		drifts+=1

func _scene_candidates(rng: Array) -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	for row in range(10):
		for column in range(14):
			var p := Vector2(24.0+column*68.0+float(Routes.uniform(rng,46)),20.0+row*52.0+float(Routes.uniform(rng,40)))
			list.append({"p":p,"road":_road_distance(p)})
	for i in range(list.size()-1,0,-1):
		var j: int=Routes.uniform(rng,i+1)
		var swap=list[i];list[i]=list[j];list[j]=swap
	return list

func _road_distance(point: Vector2) -> float:
	var best := 9999.0
	for lane in route_surface.lanes:
		for i in range(lane.size()-1):
			var closest := Geometry2D.get_closest_point_to_segment(point,lane[i],lane[i+1])
			best=minf(best,closest.distance_to(point))
	return best

func _goal_points() -> Array[Vector2]:
	var m=app.model
	var b: Dictionary=m.state.battle
	var points: Array[Vector2] = []
	if b.goal.kind=="dual":
		for lane in range(2):
			points.append(m.enemy_position({"lane":lane,"distance":m.path_length(lane)}))
		return points
	points.append(_granary_anchor())
	return points

func _granary_entry() -> Vector2:
	var model = app.model
	var lane: int = model.escort_lane() if model.state.battle.get("goal", {}).get("kind") == "escort" else 0
	return model.enemy_position({"lane": lane, "distance": model.path_length(lane)})

func _granary_anchor() -> Vector2:
	return _granary_entry()

func active_granary_spec() -> Dictionary:
	var m = app.model
	var theme: Dictionary = route_surface.theme if route_surface != null else {}
	return LandmarkHomes.resolve_battle_skin(m, m.state.battle, m.state.profile, app.art, theme)

func granary_plate_position(visible_home: Rect2) -> Vector2:
	return LandmarkHomes.health_bar_center(visible_home, MAP_ORIGIN, SCENE_TAG_RECT)

func granary_paint_layout(spec: Dictionary, entry: Vector2) -> Dictionary:
	return LandmarkHomes.layout_rect(spec, entry)

func active_granary_layout() -> Dictionary:
	return granary_paint_layout(active_granary_spec(), _granary_entry())

func _decor_height(alias: String, scale: float) -> float:
	var texture: Texture2D=app.art.texture(alias)
	if texture==null:return 0.0
	var row := Anchor.entry(alias)
	var visible: Array = row.get("visible", [])
	var height: float = float(visible[1]) if visible.size() == 2 else float(texture.get_height())
	return height*scale

func _decor_radius(alias: String, scale: float, category: String) -> float:
	var texture: Texture2D=app.art.texture(alias)
	if texture==null:return 0.0
	var row := Anchor.entry(alias)
	var visible: Array = row.get("visible", [])
	var width: float = (float(visible[0]) if visible.size() == 2 else float(texture.get_width())) * scale
	if category=="trees":return width*.42
	return width*.34

func _decor_spot_free(category: String, point: Vector2, road: float, pads: Array, goal_points: Array[Vector2], entries: Array[Vector2], placed: Array[Dictionary], crown: float) -> bool:
	# The clearance includes the real canopy, not only the trunk anchor.
	var clearance := 24.0
	var pad_clear := 42.0
	match category:
		"trees": clearance=26.0+crown*.55; pad_clear=48.0+crown*.55
		"bushes": clearance=30.0+crown*.55; pad_clear=56.0+crown*.4
		"props": clearance=30.0; pad_clear=58.0
		"farm": clearance=32.0; pad_clear=60.0
		"ground": clearance=26.0; pad_clear=54.0
	if road < clearance:return false
	if point.x<20.0 or point.x>940.0 or point.y<14.0 or point.y>526.0:return false
	if category=="farm":
		var edge := minf(minf(point.x,960.0-point.x),minf(point.y,540.0-point.y))
		if edge>190.0 and road>86.0:return false
	if structure_rect.has_area():
		# Grow by half the crown so a trunk parked just outside still cannot
		# hang its leaves over the roof.
		if structure_rect.grow(crown*.45).has_point(point):return false
	for pad in pads:
		var d := point.distance_to(Vector2(pad[0],pad[1]))
		if d<pad_clear:return false
	for goal in goal_points:
		if point.distance_to(goal)<128.0+crown*.6:return false
	if category=="trees":
		# Never let a canopy stand in front of a guardian's body.
		for pad2 in pads:
			var base := Vector2(pad2[0],pad2[1])
			if absf(point.x-base.x)<52.0+crown*.4 and point.y>base.y-132.0-crown*.4 and point.y<base.y+48.0:return false
	for entry in entries:
		if point.distance_to(entry)<64.0+crown*.5:return false
	for item in placed:
		var need: float = 40.0 if category=="trees" else 30.0 if category=="bushes" else 28.0 if category=="props" else 24.0
		if point.distance_to(item.at)<need+ (crown+float(item.radius))*.25:return false
	return true

func _spawn_decor(alias: String, point: Vector2, scale: float, height: float) -> void:
	var texture: Texture2D=app.art.texture(alias)
	if texture==null:return
	# Position by the measured foot point, never by the texture rectangle: the
	# painted sheets carry between 4 and 26 px of empty margin at the base, and
	# that margin is exactly what made the props float.
	var foot := Anchor.foot(alias)
	var sprite := Sprite2D.new()
	sprite.texture=texture
	sprite.centered=false
	sprite.scale=Vector2.ONE*scale
	sprite.offset=Vector2(-texture.get_width()*foot.x,-texture.get_height()*foot.y)
	sprite.position=point
	sprite.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	sprite.set_meta("alias",alias)
	actor_layer.add_child(sprite)
	decor_nodes.append(sprite)
	if alias.begins_with("s5_scene_tree"):
		canopy_nodes.append(sprite)
	decor_shadows.append({
		"at":point,
		"alias":alias,
		"scale":scale,
		"size":texture.get_size(),
		"foot":foot,
		"contact":Anchor.shadow_box(alias,texture.get_size(),scale,"contact"),
		"cast":Anchor.shadow_box(alias,texture.get_size(),scale,"cast"),
	})

func draw_decor_shadows(canvas: CanvasItem) -> void:
	var contact := Anchor.contact_shadow()
	var ink := Color(.20,.19,.13)
	# The cast shadow is the prop's own silhouette, flattened and pushed away
	# from the light. A plain ellipse reads as a painted disc lying on the
	# meadow; the silhouette keeps the canopy shape, which is what the eye reads
	# as a tree's shadow. One pass for all casts, then one for all contacts, so
	# a cluster never doubles up its own darkness.
	for shadow in decor_shadows:
		var cast: Dictionary=shadow.get("cast",{})
		var alpha := float(cast.get("alpha",0.0))
		if alpha<=.004:continue
		var texture: Texture2D=app.art.texture(String(shadow.get("alias","")))
		if texture==null:continue
		var size: Vector2=Vector2(shadow.size)*float(shadow.scale)
		var foot: Vector2=shadow.foot
		var at: Vector2=MAP_ORIGIN+shadow.at+Vector2(size.x*.09,size.y*.012)
		# Two passes: a wide soft halo under a slightly tighter silhouette. The
		# halo does the blurring that a flat texture pass cannot, so the shadow
		# never reads as a second tree lying on the grass.
		canvas.draw_set_transform(at,0.0,Vector2(1.06,.50))
		canvas.draw_texture_rect(texture,Rect2(-size.x*foot.x,-size.y*foot.y,size.x,size.y),false,Color(ink,alpha*.5))
		canvas.draw_set_transform(at,0.0,Vector2(.96,.44))
		canvas.draw_texture_rect(texture,Rect2(-size.x*foot.x,-size.y*foot.y,size.x,size.y),false,Color(ink,alpha*.55))
		canvas.draw_set_transform(Vector2.ZERO)
	for shadow in decor_shadows:
		var shade: Dictionary=shadow.get("contact",{})
		if shade.is_empty() or float(shade.alpha)<=.004:continue
		var at2: Vector2=MAP_ORIGIN+shadow.at+shade.offset
		var box2: Vector2=shade.size
		canvas.draw_texture_rect(contact,Rect2(at2-box2*.5,box2),false,Color(ink,shade.alpha))

func sync_canopy_occlusion(guardians: Array) -> void:
	var pads := PackedInt32Array()
	for guardian in guardians:
		if guardian.hp > 0:
			pads.append(guardian.pad)
	if pads == occupied_pads:
		return
	occupied_pads = pads
	for sprite in canopy_nodes:
		var crown := _canopy_rect(sprite)
		var overlap := false
		for index in pads:
			var anchor: Vector2 = app.model.pad_position(index)
			if sprite.position.y > anchor.y and crown.intersects(Rect2(anchor - Vector2(30, 74), Vector2(60, 72))):
				overlap = true
				break
		_fade_canopy(sprite, .58 if overlap else 1.0)

## The crown is the painted silhouette, not the texture rectangle: a tall tree
## keeps a narrow trunk and a wide canopy, and the fade has to follow the leaves.
func _canopy_rect(sprite: Sprite2D) -> Rect2:
	var size := sprite.texture.get_size() * sprite.scale
	var foot := Anchor.foot(String(sprite.get_meta("alias", "")))
	var row := Anchor.entry(String(sprite.get_meta("alias", "")))
	var bbox: Array = row.get("bbox", [0.0, 0.0, 1.0, 1.0])
	var top_left := sprite.position - size * foot
	return Rect2(top_left + Vector2(size.x * float(bbox[0]), size.y * float(bbox[1])),
		Vector2(size.x * (float(bbox[2]) - float(bbox[0])), size.y * (float(bbox[3]) - float(bbox[1])) * .74))

## Fade instead of snapping: a canopy that jumps between two opacities reads as
## a flicker, especially while a guardian is walking behind it.
func _fade_canopy(sprite: Sprite2D, target: float) -> void:
	if absf(sprite.modulate.a - target) < .01:
		return
	var previous: Variant = sprite.get_meta("occlusion_tween") if sprite.has_meta("occlusion_tween") else null
	if previous is Tween and previous.is_valid():
		previous.kill()
	var tween := sprite.create_tween()
	sprite.set_meta("occlusion_tween", tween)
	tween.tween_property(sprite, "modulate:a", target, .24).set_trans(Tween.TRANS_SINE)

## The barn gets a working yard instead of two loose fence pieces: a fence run
## on each side, then the crates, barrels and hay that belong to a storehouse.
## Everything here checks the road and the pads, so the yard never narrows a
## lane or covers a deployable spot.
func _add_granary_setting(anchor: Vector2, decor: Dictionary, context: Dictionary) -> void:
	if anchor.x>=9999.0:return
	var fence := "s5_scene_prop_fence"
	for alias in _decor_pool(decor,"farm"):
		if "fence" in alias:fence=String(alias);break
	var items: Array = decor.get("farm", {}).get("yard", [])
	var yard := [
		[fence,Vector2(-116,18),.60],
		[fence,Vector2(108,22),.60],
		["s5_scene_prop_crate",Vector2(-62,54),.46],
		["s5_scene_prop_barrel",Vector2(-104,62),.42],
		["s5_scene_prop_bucket",Vector2(44,62),.36],
		["s5_scene_prop_haystack",Vector2(98,58),.44],
	]
	var placed: Array[Dictionary]=context.placed
	for index in range(yard.size()):
		var row: Array = yard[index]
		var alias: String=row[0]
		if index >= 2 and index - 2 < items.size():
			alias = String(items[index - 2])
		var point: Vector2=anchor+row[1]
		var scale: float=row[2]
		if point.x<26.0 or point.x>934.0 or point.y<20.0 or point.y>522.0:continue
		if _road_distance(point)<30.0:continue
		var height := _decor_height(alias,scale)
		if alias==fence and _road_distance(point-Vector2(0,height))<30.0:continue
		var blocked := false
		for pad in context.pads:
			if point.distance_to(Vector2(pad[0],pad[1]))<52.0:
				blocked=true
				break
		if blocked:continue
		if app.art.texture(alias)==null:continue
		_spawn_decor(alias,point,scale,height)
		placed.append({"at":point,"radius":_decor_radius(alias,scale,"farm"),"category":"farm"})

## Every lane entrance gets a matching frame so the road reads as an opening
## in the countryside instead of a strip that starts at the canvas edge. The
## pieces are the theme's own props, so no new style enters the map.
func _add_entry_setting(entry: Vector2, lane: int, kind: float) -> void:
	var m=app.model
	var ahead: Vector2=m.enemy_position({"lane":lane,"distance":26.0})
	var direction := (ahead-entry)
	if direction.length() < 1.0: direction = Vector2.RIGHT
	direction = direction.normalized()
	# The mouth is dressed on the ground layer: small stones, grass and reeds
	# along the shoulder. A prop standing here would sit on the roadway, hide
	# the direction chevrons or be clipped by the map edge, so the opening
	# itself stays clear and the lane keeps its full width.
	for index in range(4):
		var angle := direction.angle() + PI * .5 * float(1 if index % 2 == 0 else -1)
		var spread := 27.0 + float(index % 3) * 7.0
		var along := 6.0 + float(index / 2) * 13.0
		var point: Vector2 = entry + direction*along + Vector2.from_angle(angle)*spread
		if point.x<6.0 or point.x>954.0 or point.y<6.0 or point.y>534.0:continue
		if _road_distance(point)<21.0:continue
		entry_details.append(Vector3(point.x,point.y,3.0 if index % 3 == 0 else kind))

## Sparse ground detail that only the wide maps need: stubble rows in the wheat,
## reed tufts in the wetland, clover in the meadow. Cached on the scene layer so
## it never redraws per frame.
func build_ground_details() -> void:
	ground_details.clear()
	var m=app.model
	var b: Dictionary=m.state.battle
	var detail: Dictionary=route_surface.theme.get("detail",{})
	var kind := SceneTheme.detail_style(route_surface.theme)
	var target := int(detail.get("count",14))
	var rng := [m.Routes.stream(977, b.route.recipe_id+"|"+str(b.map)+"|detail","ground_detail")]
	var pads: Array = m.map_data().pads
	var made := 0
	for candidate in _scene_candidates(rng):
		if made>=target:break
		var point: Vector2=candidate.p
		if candidate.road<38.0:continue
		var blocked := false
		for pad in pads:
			if point.distance_to(Vector2(pad[0],pad[1]))<40.0:
				blocked=true;break
		if blocked:continue
		ground_details.append(Vector3(point.x,point.y,kind))
		made+=1
	if detail_layer!=null:
		detail_layer.queue_redraw()

func draw_ground_details() -> void:
	if detail_layer==null or not app.model.is_s5():
		return
	var marks: Array[Vector3] = []
	marks.append_array(ground_details)
	marks.append_array(entry_details)
	for entry in marks:
		var point := Vector2(entry.x,entry.y)
		var seed := int(absf(entry.x))*13 + int(absf(entry.y))*7
		var angle := float(posmod(seed,63))*0.017 - .53
		detail_layer.draw_set_transform(point,angle,Vector2.ONE)
		match int(entry.z):
			1:
				# Cut wheat stubble: three short golden stalks per clump.
				for index in range(2):
					var x := (index-.5)*5.4
					var tall := 5.0 + float(posmod(seed+index*7,5))
					detail_layer.draw_line(Vector2(x,2.0),Vector2(x-1.4,-tall),Color("c6a45f",.34),1.3,true)
			2:
				# Wetland rushes with a hint of standing water underneath.
				detail_layer.draw_arc(Vector2(0,2),7.0,.4,2.7,10,Color("8fb3b6",.22),1.2,true)
				for index in range(2):
					var x2 := (index-.5)*4.6
					var tall2 := 6.0 + float(posmod(seed+index*5,6))
					detail_layer.draw_line(Vector2(x2,2.0),Vector2(x2+1.2,-tall2),Color("718b57",.36),1.2,true)
			3:
				# Flat field stones seat the lane mouth without narrowing it.
				detail_layer.draw_set_transform(point+Vector2(0,1.0),0.0,Vector2(1.0,.62))
				for index2 in range(2):
					var offset2 := Vector2((index2-1)*5.6,float(index2%2)*2.6)
					detail_layer.draw_circle(offset2+Vector2(.6,1.0),3.9,Color(.24,.22,.15,.18),true,-1,true)
					detail_layer.draw_circle(offset2,3.4,Color("9c9280",.92),true,-1,true)
					detail_layer.draw_circle(offset2+Vector2(-.9,-.7),1.7,Color("d6cdb8",.42),true,-1,true)
				detail_layer.draw_set_transform(Vector2.ZERO)
			_:
				detail_layer.draw_circle(Vector2(0,0),1.6,Color("8fa971",.30),true,-1,true)
				detail_layer.draw_circle(Vector2(3.4,1.6),1.1,Color("8fa971",.24),true,-1,true)
	detail_layer.draw_set_transform(Vector2.ZERO)

func cache_route_directions() -> void:
	route_directions.clear()
	var m=app.model
	var sockets: Array[Vector2]=[]
	var lane_count: int=m.map_data().paths.size()
	if m.facilities_open():
		for lane in range(lane_count):sockets.append(facility_visual_position(lane))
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

func draw_ambient() -> void:
	# A handful of drifting leaves (or fireflies/snow motes on S7-4 themes); deliberately sparse.
	if ambient_seeds.is_empty():return
	var reduced: bool=app.model.state.settings.reduced_motion
	var amb_kind := str(route_surface.theme.get("ambient", {}).get("kind", ""))
	if amb_kind == "firefly":
		for i in range(ambient_seeds.size()):
			var seed: Vector3 = ambient_seeds[i]
			var t := 0.0 if reduced else ambient_clock
			var x := fposmod(seed.x + sin(t * (.35 + seed.z * .25) + float(i) * 1.9) * 18.0, 930.0)
			var y := fposmod(seed.y + cos(t * (.28 + seed.z * .20) + float(i) * 2.3) * 14.0, 510.0)
			var pulse := 0.65 if reduced else (0.45 + 0.55 * (0.5 + 0.5 * sin(t * (1.4 + seed.z * 1.2) + float(i) * 1.7)))
			ambient.draw_circle(Vector2(x, y), 6.2, Color("ffdd88", .14 * pulse), true, -1, true)
			ambient.draw_circle(Vector2(x, y), 2.1, Color("fff3c4", .58 * pulse), true, -1, true)
		return
	if amb_kind == "snow":
		for i in range(ambient_seeds.size()):
			var seed: Vector3 = ambient_seeds[i]
			var speed := 8.0 + seed.z * 10.0
			var t := 0.0 if reduced else ambient_clock
			var x := fposmod(seed.x + t * speed * .28 + sin(t * .45 + seed.z * 5.0) * 16.0, 940.0)
			var y := fposmod(seed.y + t * speed * .52, 520.0)
			var r := 1.4 + seed.z * 1.3
			ambient.draw_circle(Vector2(x, y), r, Color("ffffff", .34), true, -1, true)
		return
	if amb_kind == "petal":
		for i in range(ambient_seeds.size()):
			var seed: Vector3 = ambient_seeds[i]
			var speed := 6.5 + seed.z * 7.5
			var t := 0.0 if reduced else ambient_clock
			var x := fposmod(seed.x + t * speed * .52 + sin(t * .65 + seed.z * 6.0) * 18.0, 935.0)
			var y := fposmod(seed.y + t * speed * .40, 520.0)
			var rot := sin(t * .8 + seed.z * 4.5) * .65
			ambient.draw_set_transform(Vector2(x, y), rot, Vector2.ONE)
			var tint := Color("fff5f3", .55) if i % 2 == 0 else Color("f6cfd7", .45)
			ambient.draw_colored_polygon(PackedVector2Array([Vector2(-3.2, 0.0), Vector2(-0.6, -1.9), Vector2(3.1, -0.5), Vector2(2.4, 1.6), Vector2(-1.4, 1.9)]), tint)
		ambient.draw_set_transform(Vector2.ZERO)
		return
	if amb_kind == "sunmote":
		for i in range(ambient_seeds.size()):
			var seed: Vector3 = ambient_seeds[i]
			var t := 0.0 if reduced else ambient_clock
			var x := fposmod(seed.x + sin(t * (.26 + seed.z * .20) + float(i) * 1.6) * 14.0, 935.0)
			var y := fposmod(seed.y + cos(t * (.22 + seed.z * .18) + float(i) * 2.1) * 11.0, 515.0)
			var pulse := 0.65 if reduced else (0.45 + 0.55 * (0.5 + 0.5 * sin(t * (1.1 + seed.z * .9) + float(i) * 1.4)))
			ambient.draw_circle(Vector2(x, y), 5.2, Color("fff0b8", .12 * pulse), true, -1, true)
			ambient.draw_circle(Vector2(x, y), 1.8, Color("fffbe0", .44 * pulse), true, -1, true)
		return
	if amb_kind == "autumn_leaf":
		for i in range(ambient_seeds.size()):
			var seed: Vector3 = ambient_seeds[i]
			var speed := 7.0 + seed.z * 8.5
			var t := 0.0 if reduced else ambient_clock
			var x := fposmod(seed.x + t * speed * .58 + sin(t * .58 + seed.z * 5.5) * 20.0, 935.0)
			var y := fposmod(seed.y + t * speed * .36, 520.0)
			var drift := sin(t * .85 + seed.z * 4.0) * .55
			ambient.draw_set_transform(Vector2(x, y), drift, Vector2.ONE)
			var tint := Color("d67633", .48) if i % 2 == 0 else Color("e3a142", .44)
			ambient.draw_colored_polygon(PackedVector2Array([Vector2(-3.8, 0.0), Vector2(-0.8, -2.3), Vector2(3.8, -0.8), Vector2(4.2, 1.5), Vector2(0.0, 2.4), Vector2(-3.8, 1.5)]), tint)
		ambient.draw_set_transform(Vector2.ZERO)
		return
	for i in range(ambient_seeds.size()):
		var seed: Vector3=ambient_seeds[i]
		var speed := 7.0 + seed.z * 9.0
		var t := 0.0 if reduced else ambient_clock
		var x := fposmod(seed.x + t * speed * .62 + sin(t * .55 + seed.z * 6.0) * 22.0, 930.0)
		var y := fposmod(seed.y + t * speed * .38, 520.0)
		var drift := sin(t * .9 + seed.z * 4.0) * .5
		ambient.draw_set_transform(Vector2(x, y), drift, Vector2.ONE)
		var tint := Color(0.78, 0.62, 0.30, .55) if i % 3 == 0 else Color(0.55, 0.66, 0.34, .42)
		ambient.draw_colored_polygon(PackedVector2Array([Vector2(-4, 0), Vector2(-1, -2.4), Vector2(4, -1), Vector2(4.6, 1.6), Vector2(0, 2.6), Vector2(-4.2, 1.8)]), tint)
	ambient.draw_set_transform(Vector2.ZERO)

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

# Hooks keep original right-bank baskets unchanged; experimental routes may
# keep the terminal artwork in a separate, explicitly occupied map cell.
var _neon_baskets: Dictionary = {}

func _hide_neon_baskets() -> void:
	for k in _neon_baskets:
		var node: TextureRect = _neon_baskets[k]
		if is_instance_valid(node):
			node.visible = false

func show_neon_basket(lane: int, tex: Texture2D, seat: Rect2, tint: Color) -> void:
	var node: TextureRect = _neon_baskets.get(lane)
	if not is_instance_valid(node):
		node = TextureRect.new()
		node.name = "NeonBasket%d" % lane
		node.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		node.stretch_mode = TextureRect.STRETCH_SCALE
		node.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		node.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(node)
		if is_instance_valid(board):
			move_child(node, board.get_index())
		_neon_baskets[lane] = node
	node.texture = tex
	node.position = seat.position
	node.size = seat.size
	node.self_modulate = tint
	node.material = ShaderFinishes18.neon_material("default", 1.0, app.model.state.settings.reduced_motion, 1.0)
	node.visible = true

func draw_basket_target(origin:Vector2, entry:Vector2, lane:int, hp:int)->void:
	BasketTerminal.draw(self,origin,entry,lane,hp<=2)
	draw_goal_health(entry+BasketTerminal.PLATE,hp,6,lane)

func basket_warning_plate(lane:int, entry:Vector2)->Vector2:
	return entry+BasketTerminal.PLATE

func basket_focus(lane: int) -> Vector2:
	var model = app.model
	var entry: Vector2 = model.enemy_position({"lane": lane, "distance": model.path_length(lane)})
	return board.position + entry + BasketTerminal.FOCUS

func draw_sluice_plaque() -> void:
	var b: Dictionary = app.model.state.battle
	if not b.has("sluice_lane") and not b.has("sluice_auto"):return
	var center := LandmarkHomes.health_bar_center(active_granary_layout().visible_rect, MAP_ORIGIN, SCENE_TAG_RECT)
	draw_goal_health(center, b.hp, 10, 0, controls)

func draw_goal_health(center: Vector2, hp: int, maximum: int, index: int = 0, canvas: CanvasItem = null) -> void:
	if not goal_health.has(index):return
	var has_shield: bool=app.model.state.battle.shield>0
	var icon: Texture2D = Kit.Journal.texture("color/shield" if has_shield else "color/heart")
	if icon == null:
		icon = app.art.texture("shield_icon" if has_shield else "heart_icon")
	var title: String=("上筐" if index==0 else "下筐") if maximum==6 else "仓库"
	var dual: Dictionary = app.model.state.battle.get("mechanics", {}).get("dual", {})
	if not dual.is_empty():
		title = dual.names[index]
	goal_health[index].draw_bar(self if canvas == null else canvas,center,app.ui_theme.default_font,icon,title,app.model.state.settings.large_text)

func _escort_road_mark_position(lane: int, distance: float, placed: Array[Rect2], ambush: bool) -> Vector2:
	var model: RefCounted = app.model
	var length: float = model.path_length(lane)
	var preferred: Vector2 = model.enemy_position({"lane":lane, "distance":clampf(distance,0.0,length)})
	var safe := Rect2(28, 13, 904, 514)
	var side := 1.0 if ambush else -1.0
	for delta in [0.0, -20.0, 20.0, -36.0, 36.0, -52.0, 52.0]:
		var along := clampf(distance + delta, 20.0, maxf(20.0, length - 20.0))
		var base: Vector2 = model.enemy_position({"lane":lane,"distance":along})
		var before: Vector2 = model.enemy_position({"lane":lane,"distance":maxf(0.0,along - 3.0)})
		var after: Vector2 = model.enemy_position({"lane":lane,"distance":minf(length,along + 3.0)})
		var soft_side := side * absf(before.direction_to(after).x)
		for shift in [13.0, 0.0, -13.0]:
			var p := (base + Vector2(0,soft_side * shift)).round()
			if not safe.has_point(p):
				continue
			var rect := MechanismUI.road_mark_rect(p)
			var free := true
			for other in placed:
				if rect.grow(2.0).intersects(other):
					free = false
					break
			if free:
				placed.append(rect)
				return p
	# Crowded junctions may have multiple spawns on the same few pixels.
	# Do not overprint another word there; the live warning still fires.
	if ambush:
		return Vector2.INF
	var fitted := preferred.clamp(safe.position,safe.end - Vector2.ONE).round()
	placed.append(MechanismUI.road_mark_rect(fitted))
	return fitted


func escort_road_marks() -> Array[Dictionary]:
	var markers: Array[Dictionary] = []
	var model: RefCounted = app.model
	var battle: Dictionary = model.state.battle
	var escort: Dictionary = battle.get("mechanics", {}).get("escort", {})
	if escort.is_empty():
		return markers
	var placed: Array[Rect2] = []
	var reached: int = battle.goal.cart.get("stop_index",0)
	var lane: int = escort.lane
	var length: float = model.path_length(lane)
	for i in escort.stops.size():
		var end: bool = i == escort.stops.size() - 1
		var distance := float(escort.stops[i].progress) * length
		# Paint the unloading station on the approach, not underneath the barn.
		if end:
			distance = minf(distance, length - 53.0)
		var point := _escort_road_mark_position(lane,distance,placed,false)
		markers.append({"point":point,"tag":MechanismUI.escort_station_label(i,escort.stops.size()),
			"tone":"done" if i < reached else "current" if i == reached else "later"})
	if battle.phase == "prep" and not battle.goal.cart.arrived and battle.wave < model.level().waves.size():
		var entries: Array[Vector2] = []
		for spawn in model.level().waves[battle.wave].spawns:
			if not spawn.has("ambush_progress"):
				continue
			var distance: float = float(spawn.ambush_progress) * model.path_length(spawn.lane)
			var original: Vector2 = model.enemy_position({"lane":spawn.lane,"distance":distance})
			if AtmospherePilot._near(original,entries,22.0):
				continue
			entries.append(original)
			var mark := _escort_road_mark_position(spawn.lane,distance,placed,true)
			if mark != Vector2.INF:
				markers.append({"point":mark,"tag":"伏击","tone":"ambush"})
	return markers


func draw_escort_road_marks() -> void:
	var theme_id := str(route_surface.theme.get("visual_id", ""))
	for row in escort_road_marks():
		MechanismUI.draw_road_mark(escort_road_mark_layer,row.point,app.ui_theme.default_font,row.tag,row.tone,theme_id,app.model.state.settings.large_text)
		if row.tone in ["current","ambush"] and has_method("m3c_glyph"):
			call("m3c_glyph",escort_road_mark_layer,"escort_next_stop_beacon" if row.tone=="current" else "escort_ambush_warn",row.point+Vector2(-21,-7),Vector2(21,20))


func live_escort_ambush_marks() -> Array[Dictionary]:
	var model: RefCounted = app.model
	var battle: Dictionary = model.state.battle
	var rows: Array[Dictionary] = []
	if not battle.get("mechanics", {}).has("escort") or battle.goal.cart.arrived or battle.phase != "battle" or battle.wave >= model.level().waves.size():
		return rows
	for spawn in model.level().waves[battle.wave].spawns:
		if not spawn.has("ambush_progress") or battle.tick < spawn.at_tick - 60 or battle.tick >= spawn.at_tick:
			continue
		var distance: float = model.path_length(spawn.lane) * spawn.ambush_progress
		var point: Vector2 = model.enemy_position({"lane": spawn.lane, "distance": distance})
		var lead: Vector2 = model.enemy_position({"lane": spawn.lane, "distance": distance + 9.0})
		var trail: Vector2 = model.enemy_position({"lane": spawn.lane, "distance": maxf(0.0,distance - 9.0)})
		rows.append({"point":point,"direction":trail.direction_to(lead),"caption":"伏击 %.1f 秒" % ((spawn.at_tick - battle.tick) * .05)})
	return rows


func draw_mechanism_cues() -> void:
	var model: RefCounted = app.model
	var battle: Dictionary = model.state.battle
	var config: Dictionary = battle.get("mechanics", {})
	var font: Font = app.ui_theme.default_font
	for row in live_escort_ambush_marks():
		MechanismUI.draw_warning_label(mechanism_cues,row.point,font,row.caption,22.0)
	if not config.has("boss"):
		return
	draw_boss_arrival(battle,font)
	var enemy := MechanismUI.lived_boss(battle)
	if not enemy.is_empty():
		var actor_view: Actor = nodes.get(enemy.id)
		var point: Vector2 = actor_view.position if is_instance_valid(actor_view) else model.enemy_position(enemy)
		var head := actor_view.head_anchor() if is_instance_valid(actor_view) else point - Vector2(0, 96)
		MechanismUI.draw_boss(mechanism_cues, font, point, head, board.size, model, battle, enemy)

func draw_ground_markers() -> void:
	var m = app.model
	if not m.is_s5():
		return
	draw_decor_shadows(ground_markers)
	if m.state.battle.has("sluice_lane"):m.Sluice.paint_ground(ground_markers, m, MAP_ORIGIN)
	if m.state.battle.has("sluice_auto"):m.Sluice.paint_pool(ground_markers,m.state.battle,MAP_ORIGIN)
	var material: Dictionary = route_surface.theme.get("pad", {})
	for index in range(m.map_data().pads.size()):
		var point: Vector2 = MAP_ORIGIN + m.pad_position(index)
		if m.GrainPads.blocked(m.state.battle,index):
			GroundArt.sealed_pad_floor(ground_markers,point,is_raised_pad(index))
		else:
			GroundArt.pad_ground(ground_markers,point,is_raised_pad(index),material)

## Isolated deployment views can replace pad hints without replacing roads or objectives.
func fixed_pad_art() -> bool:
	return true

func _draw() -> void:
	if route_surface==null:return
	var m=app.model;var b=m.state.battle;var origin: Vector2=MAP_ORIGIN
	route_surface.visible=m.is_s5()
	if scenery_under_clip != null:
		scenery_under_clip.visible = m.is_s5()
	if not m.is_s5():
		var aliases={"M01":["scene_garden_01","road_overlay_01"],"M02":["scene_garden_02","road_overlay_02"],"M03":["scene_garden_03","road_overlay_03"]}[b.map]
		for alias in aliases:draw_texture_rect(app.art.texture(alias),Rect2(origin,Vector2(960,540)),false)
	# Hovering a spot before choosing a guardian is the only place the pad may
	# advertise itself; once a guardian is selected the range preview takes over.
	var reduced_pads: bool = app.model.state.settings.reduced_motion
	var fallback_pad := -1
	var pointed_pad := hovered_pad if reduced_pads else pad_highlight_slot
	if app.modal_open or not app.aim_tool.is_empty() or selected_guard_id >= 0:
		pointed_pad = -1
	elif hovered_pad < 0 and pad_hover_strength <= 0.001 and board != null:
		var local := board.get_local_mouse_position()
		if Rect2(Vector2.ZERO, board.size).has_point(local):
			fallback_pad = pad_target_at(local)
			pointed_pad = fallback_pad
	var deployable := true
	if not selected.is_empty() and selected_guard_id < 0:
		var probe := hovered_pad if hovered_pad >= 0 else (nearest_pad(board.get_local_mouse_position()) if board != null else -1)
		if probe >= 0:
			deployable = app.model.placement_error(selected, probe).is_empty()
	var crowded: bool = b.get("enemies", []).size() > 14
	# Occupied spots keep the trodden ground but lose the deploy hint, so a free
	# spot and a taken one never look the same during the same prep phase.
	var taken := PackedInt32Array()
	for guardian in b.get("guardians", []):
		if int(guardian.hp) > 0:
			taken.append(int(guardian.pad))
	for i in range(m.map_data().pads.size() if fixed_pad_art() else 0):
		var p: Vector2=origin+m.pad_position(i)
		var hover := (1.0 if reduced_pads or fallback_pad >= 0 else pad_hover_strength) if i == pointed_pad else 0.0
		if m.GrainPads.blocked(b,i):
			if hover > .001 and b.phase == "prep":
				GroundArt.sealed_pad_hover(self, p, hover)
			GroundArt.sealed_pad_sign(self,p)
			continue
		var pulse := -1.0 if reduced_pads else fposmod(facility_light_time/FACILITY_PULSE_PERIOD+float(i)*.13,1.0)
		var can_show: bool = not crowded and String(b.phase) == "prep" and not i in taken
		if not m.is_s5():
			GroundArt.pad_ground(self, p, is_raised_pad(i))
		GroundArt.pad_hint(self,p,i==selected_pad,hover if can_show else 0.0,pulse if can_show else -1.0,not deployable,can_show)
	if m.is_s5() and m.facilities_open():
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
			var point: Vector2=origin+facility_visual_position(slot)
			var pulse := -1.0 if reduced else fposmod(facility_light_time/FACILITY_PULSE_PERIOD+slot*.17,1.0)
			var hover := (1.0 if reduced else facility_hover_strength) if slot == highlight_slot else 0.0
			GroundArt.facility_marker(self,point,texture,hover,pulse)
	var preview_pad=selected_pad
	if not selected.is_empty() and selected_guard_id<0 and board!=null:
		var hover_pad=nearest_pad(board.get_local_mouse_position())
		if hover_pad>=0:preview_pad=hover_pad
	if fixed_pad_art() and not selected.is_empty() and preview_pad>=0:
		var d=m.stats(selected)
		if m.is_s5():d=m.guardian_stats({"actor":selected,"pad":preview_pad})
		var p=origin+m.pad_position(preview_pad)
		var radius: float = d.get("radius",90)
		draw_circle(p,radius,Color(.26,.4,.32,.08))
		draw_arc(p,radius,0,TAU,72,Color(.26,.4,.32,.8),2,true)
		for q in road_samples:
			if q.distance_to(p-origin)<=d.get("radius",90):draw_circle(q+origin,3,Color(.35,.57,.4,.7))
	if m.is_s5():
		if b.route.recipe_id in ["R04","R08","R12"]:
			var bridge=app.art.texture("s5_bridge");var p=m.enemy_position({"lane":0,"distance":m.path_length(0)*.65})+origin
			if bridge:draw_texture_rect(bridge,Rect2(p-Vector2(28,28),Vector2(56,56)),false)
		for s in b.seals:
			var stamp := origin+Vector2(s.x,s.y)
			CombatMarks.wash(self,stamp,Vector2(64,64),Color("c6a15b"),.38)
			CombatMarks.dabs(self,stamp,Vector2(64,64),Color("aa8650"),.70,6,.2)
		for zone in b.zones:
			var center := origin+Vector2(zone.x,zone.y)
			var reach := Vector2.ONE * float(zone.radius)
			CombatMarks.wash(self,center,reach,Color("8ebcb6"),.54)
			CombatMarks.dabs(self,center,reach,Color("729893"),.60,6,.35)
		_hide_neon_baskets()
		if b.goal.kind=="dual":
			for lane in range(2):
				var p=m.enemy_position({"lane":lane,"distance":m.path_length(lane)})+origin
				draw_basket_target(origin,p,lane,b.goal.hp[lane])
		else:
			var logic_entry := _granary_entry()
			var home_spec := active_granary_spec()
			var home_layout := granary_paint_layout(home_spec, logic_entry)
			var home_alias := str(home_spec.get("battle_alias", home_spec.get("skin_id", "")))
			var damage := clampf(1.0 - float(b.hp) / 10.0, 0.0, 1.0)
			var home_tex: Texture2D
			if bool(home_spec.get("m18_global", false)):
				home_tex = AbstractSkins18.scene_texture(home_alias, "damaged" if damage >= 0.5 else "default")
			else:
				home_tex = home_layout.get("tex",app.art.texture(home_alias))
			var wobble := Vector2.ZERO
			if granary_shake > 0.0 and not m.state.settings.reduced_motion:
				var strength: float = 3.4 * (granary_shake / .30)
				wobble = Vector2(sin(granary_shake * 96.0) * strength, cos(granary_shake * 71.0) * strength * .34)
			var painted: Dictionary = home_layout
			var scale_now := scenery_feedback.flat_scale("granary")
			if scale_now != Vector2.ONE:
				painted = home_layout.duplicate()
				var vis: Rect2 = home_layout.visible_rect
				var foot := vis.position + vis.size * Vector2(0.54, 0.86)
				painted.visible_rect = SceneryBounce.anchored_rect(vis, foot, scale_now)
				painted.draw_rect = SceneryBounce.anchored_rect(home_layout.draw_rect, foot, scale_now)
			var body: Rect2 = painted.draw_rect
			scenery_feedback.register_flat("granary", home_tex, Rect2(body.position + wobble, body.size))
			GroundArt.granary_landmark(self, origin, painted, home_tex, damage, wobble, granary_cheer, scenery_feedback.flat_brightness("granary"))
			var bar_center := granary_plate_position(home_layout.visible_rect)
			if b.has("sluice_lane") or b.has("sluice_auto"):controls.queue_redraw()
			else:draw_goal_health(bar_center, b.hp, 10)
	for effect in effects:
		var size := 14.0+float(effect.age)*70.0
		var alpha := clampf(1.0-float(effect.age)*2.0,0.0,1.0)
		var at: Vector2 = origin+effect.p
		CombatMarks.wash(self,at,Vector2(size,size*.50),Color("d4ab6e"),alpha*.41)
		CombatMarks.dabs(self,at,Vector2(size,size*.50),Color("d4ab6e"),alpha*.85,5,.3)
	for mote in granary_motes:
		var fade: float = 1.0 - float(mote.age) / .6
		draw_circle(origin+mote.at, 1.9, Color("8a6c48", .55*fade), true, -1, true)

func repair_badge_origin(point: Vector2, which: int) -> Vector2:
	if which==-1 and is_instance_valid(escort_cart):
		return escort_cart.position+Vector2(0,escort_cart._badge_y()-14)
	if app.model.state.battle.goal.kind=="dual":
		return point+BasketTerminal.PLATE-Vector2(0,34)
	var home := active_granary_layout()
	return granary_plate_position(home.visible_rect)-MAP_ORIGIN-Vector2(0,34)
