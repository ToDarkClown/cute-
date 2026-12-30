extends "res://scripts/garden_guard/s4_app_base.gd"
const SHOP_VIEW = "res://scripts/garden_guard/s5_shop_view.gd"
const CosmeticVisuals=preload("res://scripts/garden_guard/s5_cosmetic_visuals.gd")
const FunShop18=preload("res://scripts/garden_guard/m18_fun_shop.gd")
const BattleFlair18=preload("res://scripts/garden_guard/m18_battle_flair.gd")
var shop_view: Control
const MODERN_ARCADE_VIEW := "res://scripts/garden_guard/s5_arcade_view.gd"
var _startup_arcade_loader: Thread
var _modern_arcade_view: Script
var interface_scripts: Dictionary = {}
var interface_queue: Array[String] = []
var interface_loader: Thread
var interface_loading := ""
var interface_request := 0
var mode_warm_paths: Array[String] = []
var mode_warm_path := ""
var warmed_mode_assets: Array[Resource] = []
var arcade_cover_requests: Dictionary = {}
const ArcadeLobby = preload("res://scripts/garden_guard/s7_arcade_lobby.gd")
var cosmetic_visuals: RefCounted
var m18_cursor_layer: CanvasLayer
var m18_cursor_overlay: Control
const ArcadeRegistry=preload("res://scripts/garden_guard/s5_arcade_registry.gd")
const ArcadeHub=preload("res://scripts/garden_guard/s5_arcade_hub.gd")
const Main5=preload("res://scripts/garden_guard/s5_main_view.gd")
const Companion5=preload("res://scripts/garden_guard/s5_companion_view.gd")
const Menus5=preload("res://scripts/garden_guard/s5_menus.gd")
const MAP_EDITOR = "res://tests/s5_map_editor.gd"
const CampaignView=preload("res://scripts/garden_guard/s5_campaign_view.gd")
const ResourceFloat=preload("res://scripts/garden_guard/s5_resource_float.gd")
const CoinCount=preload("res://scripts/garden_guard/s5_coin_count.gd")
const ResultSummary = preload("res://scripts/garden_guard/s7_campaign_result.gd")
const BattleResultEffect=preload("res://scripts/garden_guard/s5_battle_result_effect.gd")
const NoticeStyle=preload("res://scripts/garden_guard/s5_notice_style.gd")
const UiKit=preload("res://scripts/garden_guard/s5_ui_kit.gd")
const TooltipStyle=preload("res://scripts/garden_guard/s5_tooltip.gd")
const CardCollection=preload("res://scripts/garden_guard/s5_card_collection.gd")
const CARD_OPENING = "res://scripts/card_pack/card_pack_opening.gd"
const MAIN_CANVAS := Vector2i(1280, 720)
const MAIN_MIN_SIZE := Vector2i(960, 540)
var automatic_main_extent := Vector2i.ZERO
const DeskSpace = preload("res://scripts/garden_guard/s6_desktop_space.gd")
const DeskFurniture = preload("res://scripts/garden_guard/s6_desktop_furniture.gd")
var desk_furniture := DeskFurniture.new(self)
var pet_anchor: Variant
var desk_geometry_wait := 0.0
var overlay_hidden := false
var fullscreen_samples := 0
var fullscreen_subscription := ""
var auto_hidden_position := Vector2i.ZERO
var parked_overlay_rendering := false
var companion_geometry_key := ""
var overlay_work_area := Rect2i()
var campaign_view: RefCounted
var editor_layer: Control
var editor_test_backup: Dictionary={}
var editor_current_id="G001"
var editor_growth_profile := "C"
var companion_window: Window
var companion_root: Control
var companion_menu: Window
var manage_window: Window
var manage_center: Control
var manage_script: Script
var menu_height := 600
var menu_fitted_height := 0
var content_layout: VBoxContainer
var content_scroll: ScrollContainer
var content_body: VBoxContainer
var modal_actions: HBoxContainer
var menu_dismissible := true
var menu_moved := false
var window_drag_handle: Control
var window_drag_origin := Vector2i.ZERO
var window_drag_mouse_offset := Vector2i.ZERO
var companion_menu_layout: VBoxContainer
var companion_menu_body: VBoxContainer
var companion_menu_scroll: ScrollContainer
## S6 桌宠浮层：宽度和高度按内容定制，主菜单不放滚动条。
var menu_width := 548
var compact_menu := false
const MENU_PANEL_INSET := 10
var aim_tool=""
var aim_battle: Dictionary = {}
var aim_error := ""
var aim_consumed_left := false
var aim_consumed_right := false
var reward_ready_at=0
var reward_focus=0
var reward_buttons=[]
var active_box: Panel
var autosave_error=false
var pending_food=""
var window_check_timer=0.0
var companion_minimized=false
var passthrough_queued=false
var applying_window=false
var arcade_geometry_wait=0.0
var save_thread: Thread
var pending_save: Dictionary={}
var saving_snapshot: Dictionary={}
var save_failure=false
const BossKey = preload("res://scripts/garden_guard/s5_boss_key.gd")
var boss_key := BossKey.new()
const TypingInput = preload("res://scripts/garden_guard/s5_typing_input.gd")
const TYPING_STARTUP_TIMEOUT_MS := 1200
const TypingTones = preload("res://scripts/garden_guard/s6_typing_tones.gd")
var typing_voice: TypingTones
var typing_input := TypingInput.new()
var typing_listening := false
var typing_rhythm_held: Dictionary = {}
var typing_window_wait_until := 0

var boss_key_capture: Button
var settings_return_focus := false
var native_root_hidden := false
var tray: StatusIndicator
var tray_menu=RID()
var minimized_to_tray=false
var hidden_audio_previous_mute: Variant = null
var notice_layer: CanvasLayer
var toast_back: Panel
var field_notice_icon: TextureRect
var center_modal_on_board := false
var modal_back: Callable = Callable()
var growth_retry_after := 0
var growth_toast := {}
var modal_fit_queued := false
var notice_priority := 0
var interrupted_achievement := ""
var startup_restoring=true
var resource_badges: Control
var slot_stake_badge: Control
var slot_prize_badge: Control
# Short, unscaled field-side beat before player-facing wave decisions. Never saved.
const WAVE_TAIL_SECONDS := 0.38
const WAVE_NOTICE_SECONDS := 0.86
var wave_outro_battle: Dictionary = {}
var wave_outro_index := -1
var wave_outro_phase := ""
var wave_outro_age := 0.0
var wave_outro_chip: Label
var battle_result_effect: BattleResultEffect
var played_ending: Dictionary = {}
var skip_release_key := KEY_NONE
var skip_release_click := false
var observed_battle: Dictionary={}
var observed_profile: Dictionary={}
var observed_food := 0
var observed_coins := 0
var arcade_gain_pending := false
var arcade_hub: Control
var arcade_hub_open := false
var arcade_source := ""
var card_cabinet_loading := false
var arcade_opening_position: Variant
var hidden_arcade_position: Variant
var arcade_resize_grip: Control
var arcade_grip_hover := false
var arcade_grip_pressed := false
var arcade_resize_origin := Vector2i.ZERO
var arcade_resize_initial_size := Vector2i.ZERO
var last_main_window_size := Vector2i.ZERO
var last_main_window_position := Vector2i.ZERO
var main_aspect_guarding := false
var main_aspect_dirty := false
var main_aspect_wait := 0.0
var main_aspect_frames := 0
var main_was_moving_or_sizing := false
var arcade_aspect_queued := false
var card_stage := false
var card_opening: Control
var tooltip_style := TooltipStyle.new()
signal audio_settings_changed

const WINDOW_VOLUME_KEYS := {"main": "volume", "garden": "garden_volume", "pet": "pet_volume", "typing": "typing_volume"}
const WINDOW_MUTE_KEYS := {"garden": "camp_mute", "pet": "pet_mute", "typing": "typing_mute"}

func typing_mode() -> bool:
	return model.state.mode == "typing"

func select_typing_companion(id: String) -> bool:
	var view: Control = desktop_view.typing_view
	if not typing_mode() or not is_instance_valid(view) or not view.Actors.selectable(model.state, id):
		return false
	var settings: Dictionary = model.state.settings
	# A locked or unsupported preference can resolve to the fallback cat.
	# Explicitly picking that cat must also replace the stale preference.
	if id == view.actor_id and id == settings.get(view.Actors.SAVE_KEY, view.Actors.DEFAULT):
		return true
	# Reject an already blocked profile before replacing the live rig.
	if not preview and (store.blocked or save_failure or model.terminal_payment_pending):
		if_storage_error()
		return false
	var canvas: Vector2i = view.canvas
	var unavailable := "伙伴素材加载失败，请重新导入资源后重试" if OS.has_feature("editor") else "伙伴素材加载失败，请检查游戏文件"
	if id != view.actor_id and not view.set_actor(art, id, false):
		notify(unavailable)
		return false
	if toast.visible and toast.text == unavailable:
		clear_notice()
	typing_rhythm_held.clear()
	settings[view.Actors.SAVE_KEY] = id
	if view.canvas != canvas:
		apply_mode()
	update_passthrough()
	return commit("", "")

func set_typing_feedback_level(level: String) -> bool:
	if not typing_mode() or level not in Model.TYPING_FEEDBACK_LEVELS:
		return false
	var settings: Dictionary = model.state.settings
	var previous: String = settings.get("typing_feedback_level", "standard")
	if level == previous:
		return false
	settings.typing_feedback_level = level
	if not commit("", "", false):
		settings.typing_feedback_level = previous
		return false
	if is_instance_valid(desktop_view.typing_view):
		desktop_view.typing_view.set_feedback_level(level)
	return true
func set_typing_desk_theme(theme_id: String) -> bool:
	if not typing_mode() or theme_id not in Model.TYPING_DESK_THEMES:
		return false
	var settings: Dictionary = model.state.settings
	var previous: String = settings.get("typing_desk_theme", "wood")
	if theme_id == previous:
		return false
	settings.typing_desk_theme = theme_id
	if not commit("", "", false):
		settings.typing_desk_theme = previous
		return false
	if is_instance_valid(desktop_view.typing_view):
		desktop_view.typing_view.set_desk_theme(theme_id)
	return true

func set_typing_tone(tone: String) -> bool:
	if not typing_mode() or tone not in Model.TYPING_TONES:
		return false
	var settings: Dictionary = model.state.settings
	var previous: String = settings.get("typing_tone", "keyboard")
	if tone == previous:
		return false
	settings.typing_tone = tone
	if not commit("", "", false):
		settings.typing_tone = previous
		return false
	stop_typing_tone()
	return true

func stop_typing_tone() -> void:
	if is_instance_valid(typing_voice) and typing_voice.playing:
		typing_voice.stop()

func play_typing_tone() -> void:
	# One anonymous beat at most per input batch. No key or chord reaches the voice.
	var tone: String = model.state.settings.get("typing_tone", "keyboard")
	if tone == "off" or not typing_mode() or not typing_listening or modal_open or minimized_to_tray or overlay_hidden:
		return
	if not is_instance_valid(audio) or audio.window_scope != "typing":
		return
	if audio.arcade_active or audio.playback_muted() or effective_volume("typing") <= 0.0:
		return
	if not is_instance_valid(typing_voice):
		typing_voice = TypingTones.new()
		add_child(typing_voice)
	typing_voice.tap(tone, audio.window_bus())

func set_typing_key_feedback(enabled: bool) -> void:
	model.state.settings.typing_key_feedback = enabled
	typing_rhythm_held.clear()
	if is_instance_valid(desktop_view.typing_view):
		desktop_view.typing_view.set_key_feedback(enabled)
	commit()

func dispatch_typing_events(events: PackedInt32Array) -> void:
	var view: Control = desktop_view.typing_view
	if not is_instance_valid(view) or events.is_empty():
		return
	var keys := PackedInt32Array()
	var taps := 0
	var feedback: bool = model.state.settings.typing_key_feedback
	for packet in events:
		if (packet & TypingInput.MOUSE_PACKET) != 0:
			view.feed_mouse(packet & (TypingInput.MOUSE_PACKET - 1))
			continue
		if feedback:
			keys.append(packet)
			continue
		var scan: int = packet & (view.RELEASE - 1)
		if (packet & view.RELEASE) != 0:
			typing_rhythm_held.erase(scan)
		elif not typing_rhythm_held.has(scan):
			typing_rhythm_held[scan] = true
			taps += 1
	if feedback and not keys.is_empty():
		var previous: int = view.strike_sequence
		view.feed(keys)
		if view.strike_sequence != previous:
			play_typing_tone()
	elif not feedback:
		view.set_anonymous_hold(not typing_rhythm_held.is_empty())
		if taps > 0:
			view.feed_rhythm(taps)
			play_typing_tone()

func typing_keeps_plain_keys() -> bool:
	var binding := boss_binding()
	var key: int = binding[0]
	var shown_on_keyboard := (key >= KEY_A and key <= KEY_Z) or (key >= KEY_0 and key <= KEY_9)
	return typing_mode() and not minimized_to_tray and not modal_open and binding[1] == 0 and shown_on_keyboard

func sync_typing_input(active: bool) -> void:
	if active == typing_listening:
		return
	typing_listening = active
	typing_input.set_active(active)
	if not active:
		clear_typing_feedback()

func clear_typing_feedback() -> void:
	stop_typing_tone()
	typing_rhythm_held.clear()
	if is_instance_valid(desktop_view.typing_view):
		desktop_view.typing_view.reset()

func small_mode() -> bool:
	if card_stage:
		return false
	# An activity launched from the main window borrows the companion window for this session.
	return model.state.mode != "main" or (arcade_source in ["hub", "main_menu"] and desktop_view.activity_open())
func current_window() -> Window:return companion_window if small_mode() else get_window()
const EconomyDev := preload("res://scripts/garden_guard/economy/dev_statistics.gd")
var economy_dev: RefCounted
var atmosphere_weather := preload("res://scripts/garden_guard/s7_4_atmosphere_weather.gd").new()
var economy_production_frame := 0.0

const FieldGuide = preload("res://scripts/garden_guard/s5_field_guide.gd")
var field_guide: FieldGuide
var guide_flags := {}

func create_field_guide() -> FieldGuide:
	return FieldGuide.new()

func guide_open_profile(created: bool) -> void:
	guide_flags = {}
	if preview or economy_dev != null or store.blocked or save_failure: return
	# Only the real creation branches may set this marker. Neither fresh()
	# (also used to validate saves) nor migration can prove a new user.
	if created and not FileAccess.file_exists(store.folder+"/save.json") and not FileAccess.file_exists(store.folder+"/save.bak.json"):
		model.state.settings.s5_tutorials = ["guide1.new","guide1.skill.manual"]
	guide_flags = FieldGuide.Rules.resume(model.state.settings.get("s5_tutorials",[]))

func guide_enabled(chapter: String) -> bool:
	return guide_flags.has("new") and model.state.settings.tutorial and not guide_seen("skip."+chapter) \
		and (chapter != "sky" or not guide_seen("sky.done"))

func guide_seen(key: String) -> bool:
	return guide_flags.has(key)

func guide_mark(key: String) -> void:
	if guide_seen(key) or not guide_seen("new") or not model.state.settings.tutorial: return
	if save_failure or store.blocked or model.terminal_payment_pending or not editor_test_backup.is_empty(): return
	if not key in FieldGuide.Rules.KEYS: return
	guide_flags[key] = true
	if not preview and "guide1.new" in model.state.settings.s5_tutorials:
		model.state.settings.s5_tutorials.append("guide1."+key)

# For actions whose successful transaction already detached its own snapshot.
# No saves from drawing, skill tracking or passive hover.
func guide_checkpoint(key: String) -> void:
	if guide_seen(key): return
	guide_mark(key)
	if not preview and guide_seen(key): request_save()

func guide_skip(chapter: String) -> void:
	guide_checkpoint("skip."+chapter)

func guide_observe() -> void:
	if guide_enabled("arcade") and not model.state.camp.activity.is_empty(): guide_mark("arcade")
	if not guide_enabled("main") or not model.is_balance_v2() or not editor_test_backup.is_empty(): return
	var b: Dictionary = model.state.battle
	for command in b.report.get("commands",[]):
		if command.id in ["whistle_focus","radish_aid"]: guide_mark(command.id)
	for g in b.guardians:
		guide_mark("heal" if g.actor == "healer" else g.actor)
	if b.get("harvest_count",0)>0: guide_mark("harvest")
	if "leafy" in b.get("plot_crops",[]): guide_mark("leafy")
	if model.state.settings.main_speed_index > 0: guide_mark("speed")
	if is_instance_valid(field_guide): field_guide.logged(b)
	if b.phase == "battle":
		if b.level=="G001" and b.wave==0: guide_mark("M04")
		if guide_seen("heal"): guide_mark("heal.start")
		if b.level=="G002": guide_mark("lanes")
		if b.level=="G006" and b.wave==1: guide_mark("thrower")


func _ready() -> void:
	# Overlap the non-main gameplay view with ordinary window setup. The
	# join below still completes before input is possible on the main view.
	_startup_arcade_loader = Thread.new()
	if _startup_arcade_loader.start(load_interface_script.bind(MODERN_ARCADE_VIEW)) != OK:
		_startup_arcade_loader = null
	# TypingInput.set_active(true) launches on demand. A non-typing boot
	# needs no waiting capture worker.
	cosmetic_visuals=CosmeticVisuals.new(art)
	get_tree().auto_accept_quit=false;get_window().title="守住萝卜田";get_window().min_size=main_minimum_extent()
	var args=OS.get_cmdline_user_args();preview="--preview" in args
	if "--test-user" in args:store.folder="user://test_garden_guard_s5"
	model.allow_campaign_defeat_rewards = not (preview or "--test-user" in args)
	var campaign_options := {}
	for arg in args:
		var key: String = arg.get_slice("=", 0)
		if key in ["--campaign-level", "--campaign-sample", "--campaign-recruits", "--campaign-talents", "--campaign-growth"]:
			campaign_options[key] = arg.trim_prefix(key + "=") if arg.contains("=") else ""
	var campaign_id: String = campaign_options.get("--campaign-level", campaign_options.get("--campaign-sample", "")).to_upper()
	var campaign_recruits: String = campaign_options.get("--campaign-recruits", "natural")
	var campaign_talents: String = campaign_options.get("--campaign-talents", "zero")
	var campaign_growth: String = campaign_options.get("--campaign-growth", "")
	if not campaign_options.is_empty():
		if not preview or "--test-user" not in args:
			push_error("主线试玩需要 --preview 与 --test-user")
			get_tree().quit(2)
			return
		if campaign_id.is_empty() or campaign_recruits not in ["natural", "all"] or campaign_talents not in ["zero", "full"]:
			push_error("主线试玩关卡、守卫解锁或天赋选项无效")
			get_tree().quit(2)
			return
		if not campaign_growth.is_empty() and not campaign_growth in preload("res://scripts/garden_guard/s7_growth_profiles.gd").PROFILES:
			push_error("未知主线成长档案 " + campaign_growth)
			get_tree().quit(2)
			return
		if not campaign_growth.is_empty():
			editor_growth_profile = campaign_growth
	if "--economy-dev" in args and OS.has_feature("editor"):
		economy_dev = EconomyDev.from_args(args)
		if economy_dev == null or preview:
			push_error("Economy dev mode requires a valid profile and a persistent test run")
			get_tree().quit(2)
			return
		store.folder = economy_dev.folder
	var loaded=store.load_state() if not preview and store.lock_profile() else null
	if economy_dev != null and loaded == null and not store.blocked:
		economy_dev.seed(model)
		if not store.save(model.state):
			push_error(store.error)
			get_tree().quit(2)
			return
	if economy_dev != null:
		model.economy_dev = economy_dev
		model.Wallet.dev_rejected = func(profile, reason):
			if is_same(profile, model.state.profile):economy_dev.reject(reason)
		model.camp_goals.Registry.dev_settled = func(profile, detail):
			if is_same(profile, model.state.profile):economy_dev.pending_arcade = detail
		print("Economy developer profile: ", ProjectSettings.globalize_path(store.folder))
	model.economy_persist = persist_economy
	if loaded!=null:
		model.state=loaded
		atmosphere_weather.restore(model.state.battle)
		if not store.persist_migration(model.state):save_failure=true
	guide_open_profile(loaded == null and store.error.is_empty())
	var legacy_position: Dictionary = model.state.settings.companion_window
	for key in ["pet_window", "typing_window"]:
		if not model.state.settings.has(key) and legacy_position.has("position"):
			model.state.settings[key] = legacy_position.duplicate(true)
	if preview and "--qa-large-text" in args:model.state.settings.large_text=true
	model.state.camp.pet_held=false
	if model.state.mode=="desktop":model.state.mode="garden"
	if preview and "--camp" in args:model.state.mode="garden"
	if preview and "--pet" in args:model.state.mode="pet"
	if model.state.camp.activity.is_empty() and not model.state.camp.sleep and model.state.camp.life_clip in ["walk", "play", "drowsy", "held"]:
		model.camp_goals.animate("idle")
	if not campaign_id.is_empty() and not model.start_campaign_preview(campaign_id, campaign_recruits == "all", campaign_talents == "full", campaign_growth):
		push_error("无法进入主线试玩关 " + campaign_id)
		get_tree().quit(2)
		return
	if model.state.battle.is_empty():model.start_mission(false, model.campaign.ids().front())
	model.update_achievements()
	paused=model.state.battle.phase=="battle"
	ui_theme=Theme.new();ui_theme.default_font=load("res://assets/fonts/noto_sans_cjk_sc_regular.otf");ui_theme.default_font_size=20 if model.state.settings.large_text else 18
	for type in ["Label","Button","CheckBox","TooltipLabel"]:ui_theme.set_color("font_color",type,Color("493126"));ui_theme.set_font("font",type,ui_theme.default_font)
	for kind in ["font_hover_color","font_pressed_color","font_focus_color","font_hover_pressed_color"]:ui_theme.set_color(kind,"Button",Color("493126"))
	ui_theme.set_color("font_disabled_color","Button",Color("887b6d"))
	ui_theme.set_color("icon_disabled_color","Button",Color(.78,.73,.65,.65))
	for kind in ["normal","hover","pressed","focus","disabled"]:
		var style=StyleBoxFlat.new();style.bg_color=Color("fff3db") if kind=="normal" else Color("e6d4ae") if kind in ["hover","pressed"] else Color("e5dfd0") if kind=="disabled" else Color(0,0,0,0);style.border_color=Color("795247");style.set_border_width_all(3 if kind=="focus" else 2);style.set_corner_radius_all(10);style.content_margin_left=8;style.content_margin_right=8;ui_theme.set_stylebox(kind,"Button",style)
		var menu_style := style.duplicate() as StyleBoxFlat
		menu_style.bg_color=Color("f5ebd8") if kind=="normal" else Color("e5eddb") if kind in ["hover","pressed"] else Color("f2eee5") if kind=="disabled" else Color.TRANSPARENT
		menu_style.border_color=Color("547045") if kind=="focus" else Color("a3b493") if kind=="pressed" else Color("dacbb5")
		menu_style.set_border_width_all(2 if kind=="focus" else 1)
		menu_style.set_content_margin_all(12)
		menu_style.content_margin_top=7
		menu_style.content_margin_bottom=7
		ui_theme.set_stylebox(kind,"CompanionMenuButton",menu_style)
		ui_theme.set_stylebox(kind,"CompanionMenuCheck",menu_style)
	ui_theme.set_type_variation("CompanionMenuButton","Button")
	ui_theme.set_type_variation("CompanionMenuCheck","CheckBox")
	ui_theme.set_font_size("font_size","CompanionMenuButton",21 if model.state.settings.large_text else 19)
	ui_theme.set_constant("h_separation","CompanionMenuButton",10)
	ui_theme.set_constant("h_separation","CompanionMenuCheck",10)
	ui_theme.set_type_variation("CompanionMenuSlider","HSlider")
	for key in ["slider","grabber_area","grabber_area_highlight"]:
		var track := StyleBoxFlat.new()
		track.bg_color=Color("e2d7c2") if key=="slider" else Color("91a77e")
		track.set_corner_radius_all(4)
		track.content_margin_top=4
		track.content_margin_bottom=4
		ui_theme.set_stylebox(key,"CompanionMenuSlider",track)
	style_scrollbars()
	style_form_controls()
	UiKit.install(ui_theme, model.state.settings.large_text)
	root=Control.new()
	root.custom_minimum_size=Vector2(MAIN_CANVAS)
	root.grow_horizontal=Control.GROW_DIRECTION_BOTH
	root.grow_vertical=Control.GROW_DIRECTION_BOTH
	root.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	root.theme=ui_theme
	add_child(root)
	companion_window=Window.new();companion_window.visible=false;companion_window.title="陪伴团子桌宠";companion_window.force_native=true;companion_window.borderless=true;companion_window.transient=false;add_child(companion_window)
	tooltip_style.setup(ui_theme)
	add_child(tooltip_style)
	tooltip_style.watch(get_window())
	tooltip_style.watch(companion_window)
	m18_cursor_layer = CanvasLayer.new()
	m18_cursor_layer.name = "M18CursorLayer"
	m18_cursor_layer.layer = 120
	add_child(m18_cursor_layer)
	m18_cursor_overlay = BattleFlair18.CursorOverlay.new()
	m18_cursor_overlay.name = "M18CursorOverlay"
	m18_cursor_layer.add_child(m18_cursor_overlay)
	sync_m18_global_flair()
	companion_root=Control.new();companion_root.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT);companion_root.theme=ui_theme;companion_window.add_child(companion_root)
	companion_menu=Window.new()
	companion_menu.name="CompanionMenu"
	companion_menu.hide()
	companion_menu.force_native=true
	companion_menu.borderless=true
	companion_menu.unresizable=true
	companion_menu.minimize_disabled=true
	companion_menu.maximize_disabled=true
	# Keep the menu above the companion when narrow screens force them to overlap.
	# Windows disallows topmost transient windows.
	var windows := OS.get_name()=="Windows"
	companion_menu.transient=not windows
	companion_menu.always_on_top=windows
	companion_menu.gui_embed_subwindows=true
	# 菜单是一块浮在桌面上的圆角纸片：留出 8 px 让投影落在透明区。
	companion_menu.transparent = true
	companion_menu.transparent_bg = true
	companion_menu.content_scale_mode=Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	companion_menu.theme=ui_theme
	companion_window.add_child(companion_menu)
	tooltip_style.watch(companion_menu)
	companion_menu.window_input.connect(on_menu_input)
	companion_menu.close_requested.connect(dismiss_companion_menu)
	companion_menu.focus_exited.connect(func():call_deferred("dismiss_unfocused_menu"))
	companion_menu.visibility_changed.connect(func():
		if not companion_menu.visible:
			menu_moved = false)
	audio=Audio.new();add_child(audio);s4_menu=Menus5.new(self)
	audio.load_main_story_music()
	campaign_view=CampaignView.new(self)
	main_view=model.m1_create_main_view() if model.has_method("m1_create_main_view") else Main5.new()
	root.add_child(main_view);main_view.setup(self)
	arcade_hub = ArcadeHub.new()
	arcade_hub.name = "ArcadeHub"
	arcade_hub.hide()
	root.add_child(arcade_hub)
	arcade_hub.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	arcade_hub.back_requested.connect(close_arcade_hub)
	arcade_hub.game_requested.connect(start_arcade_game)
	arcade_hub.easy_mode_requested.connect(toggle_hub_easy_mode)
	desktop_view=Companion5.new();companion_root.add_child(desktop_view);desktop_view.setup(self)
	setup_arcade_resize_grip()
	companion_window.window_input.connect(func(event):
		if handle_economy_export(event) or (event is InputEventKey and handle_boss_key(event)):
			companion_window.set_input_as_handled())
	companion_window.size_changed.connect(remember_arcade_size)
	companion_window.focus_exited.connect(desktop_view.cancel_furniture_drag)
	modal=Control.new();modal.z_index=50;modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);modal.visible=false;root.add_child(modal)
	field_guide = create_field_guide()
	root.add_child(field_guide)
	field_guide.setup(self)
	notice_layer=CanvasLayer.new()
	notice_layer.name="Notifications"
	notice_layer.layer=10
	add_child(notice_layer)
	root.item_rect_changed.connect(func():
		if notice_layer.get_parent()==self:
			notice_layer.offset=root.position
		queue_modal_fit())
	companion_root.item_rect_changed.connect(func():
		if notice_layer.get_parent()==companion_window:
			notice_layer.offset=companion_root.position)
	toast_back=Panel.new();toast_back.name="NotificationBackground";toast_back.theme=ui_theme
	toast_back.mouse_filter=Control.MOUSE_FILTER_IGNORE;toast_back.hide();notice_layer.add_child(toast_back)
	toast=label(toast_back,"",Vector2.ZERO,17)
	toast.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	toast.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	toast.hide()
	field_notice_icon = TextureRect.new()
	field_notice_icon.texture = UiKit.Journal.texture("color/sprout")
	field_notice_icon.position = Vector2(13, 0)
	field_notice_icon.size = Vector2(22, 22)
	field_notice_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	field_notice_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	field_notice_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast_back.add_child(field_notice_icon)
	toast_back.visibility_changed.connect(func():
		if not toast_back.visible and is_instance_valid(main_view.command_note):
			main_view.command_note.show())
	resource_badges=Control.new()
	resource_badges.name="ResourceChanges"
	resource_badges.z_index=110
	resource_badges.mouse_filter=Control.MOUSE_FILTER_IGNORE
	root.add_child(resource_badges)
	setup_tray()
	boss_key.start(boss_binding(), get_window())
	for win in [get_window(),companion_window]:
		win.focus_exited.connect(func():
			if win==current_window():on_focus_exited())
		win.focus_entered.connect(func():
			if win==current_window():focused=true)
		win.size_changed.connect(update_passthrough)
		win.dpi_changed.connect(clamp_window)
		if win == companion_window:
			win.close_requested.connect(close_companion_window)
		else:
			win.size_changed.connect(on_main_window_resized)
			win.close_requested.connect(quit_game)
	initialize_window_preferences()
	if preview and "--qa-all" in args:
		model.state.profile.unlocked=model.s5.companions.duplicate();model.state.profile.crops=model.data.crops.map(func(spec):return spec.id);model.state.profile.third_plot=true
		for l in model.data.levels:
			if not l.id in model.state.profile.cleared:model.state.profile.cleared.append(l.id)
			model.unlock_clear(l.id)
	if preview and "--qa-level" in args:model.start_mission(false,args[args.find("--qa-level")+1])
	if preview and "--qa-size" in args:
		var d=args[args.find("--qa-size")+1].split("x");main_size=Vector2i(int(d[0]),int(d[1]))
	modern_arcade_view_script()
	show_resource_changes()
	apply_mode()
	if not model.campaign.error.is_empty():notify(model.campaign.error)
	call_deferred("finish_startup")
	if not store.error.is_empty():show_storage_problem()
	elif model.state.battle.phase=="reward" and not small_mode():show_reward()
	elif model.defeat_pending() and not small_mode():show_result()
	var editor_arg := args.find("--qa-editor")
	if preview and _editor_qa_allowed() and editor_arg >= 0 and editor_arg + 1 < args.size():
		var level_id: String = args[editor_arg + 1]
		if model.campaign.is_campaign(level_id):
			open_editor(level_id)
	elif not campaign_id.is_empty() and model.state.battle.get("mechanics", {}).get("version") == 1:
		campaign_view.show_mechanics(model.level(), close_modal, "进入布阵", false)
	if "--smoke-test" in args:await get_tree().create_timer(2).timeout;quit_game()
func finish_startup() -> void:
	# The first native ShowWindow may inherit a launcher's minimized state.
	# Restore the saved gameplay mode after Windows has created both HWNDs;
	# only later user input should minimize this session.
	await get_tree().process_frame
	minimized_to_tray=false;companion_minimized=false;apply_mode()
	startup_restoring=false
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
	if not small_mode() and model.is_s5():
		for map_id in ["M01", "M02", "M03"]:
			if map_id != model.state.battle.map:
				main_view.warm_scene_art(map_id)
	for path in [SHOP_VIEW, CARD_OPENING]:
		queue_interface(path)
	if DisplayServer.get_name() != "headless":
		queue_mode_art()
		# Queue decoding only after the initial window has rendered.
		prewarm_arcade_covers()
		if model.state.mode == "main" and not small_mode() and model.state.battle.phase == "prep":
			# Share the existing one-at-a-time texture queue. Do not block on
			# this optional warmup or construct the lobby view before it is opened.
			var lobby_paths := ArcadeLobby.first_draw_texture_paths()
			# Priority pushes to the front; reverse input to load background first.
			lobby_paths.reverse()
			queue_art(lobby_paths, true)

func queue_mode_art() -> void:
	# The first alternative mode can reuse imported textures; its scene tree is built only on entry.
	var aliases := ["desktop_island", "planter", "crop_daikon", "s5_mode_pet", "supply_satchel"]
	var camp: Dictionary = model.state.camp
	aliases.append(camp.theme)
	aliases.append_array(camp.decor_slots.values())
	aliases.append("crop_" + camp.crop_id)
	for alias in art.config.textures:
		if alias.begins_with("s5_typing_"):aliases.append(alias)
	var actor: String = camp.selected_companion_id
	var paths := [art.config.life.get(actor, "")]
	paths.append_array(art.config.get("life_hd", {}).get(actor, {}).values())
	if small_mode():
		aliases.append_array(["heart_icon", "s5_mode_garden", "s5_camp_ball", "settings_button", "play_button",
			"s4_talent_early_sprout", "s3_mushroom_portrait", "s3_bell_portrait", "s5_portrait_deepseek", "s5_portrait_claude"])
		for id in ["bigmouth", "healer", "longneck", "fog"]:
			paths.append(art.config.actors.get(id, ""))
	for alias in aliases:paths.append(art.config.textures.get(alias, ""))
	paths.append_array(initial_shop_paths())
	queue_art(paths)

func initial_shop_paths() -> Array:
	var shop = model.cosmetic_shop
	var actor: String = model.state.camp.selected_companion_id
	var target: String = actor if actor in shop.targets else "bigmouth"
	var paths: Array = [art.config.life.get(target, "")]
	paths.append_array(art.config.get("life_hd", {}).get(target, {}).values())
	paths.append_array(cosmetic_visuals.shop_preview_paths(shop.items, target))
	return paths

func queue_art(paths: Array, priority: bool = false) -> void:
	for path in paths:
		if path.is_empty() or path==mode_warm_path or ResourceLoader.has_cached(path):
			continue
		if priority:
			mode_warm_paths.erase(path)
			mode_warm_paths.push_front(path)
		elif not path in mode_warm_paths:
			mode_warm_paths.append(path)

func wait_for_feature_art(paths: Array) -> bool:
	var request := interface_request
	queue_art(paths, true)
	var started := Time.get_ticks_msec()
	var loading_message := false
	while paths.any(func(path):return not path.is_empty() and (path==mode_warm_path or path in mode_warm_paths)):
		poll_mode_art()
		await get_tree().process_frame
		if request!=interface_request:return false
		if not loading_message and Time.get_ticks_msec()-started>=100:
			notify("正在打开界面…")
			loading_message = true
	if loading_message and toast.text=="正在打开界面…":clear_notice()
	return true

func poll_mode_art() -> void:
	if not mode_warm_path.is_empty():
		var status := ResourceLoader.load_threaded_get_status(mode_warm_path)
		if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:return
		if status == ResourceLoader.THREAD_LOAD_LOADED:
			warmed_mode_assets.append(ResourceLoader.load_threaded_get(mode_warm_path))
		mode_warm_path = ""
	while not mode_warm_paths.is_empty():
		var path: String = mode_warm_paths.pop_front()
		var cached := ResourceLoader.get_cached_ref(path)
		if cached != null:
			warmed_mode_assets.append(cached)
		elif ResourceLoader.load_threaded_request(path) == OK:
			mode_warm_path = path
			break

func queue_interface(path: String, priority: bool = false) -> void:
	if interface_scripts.has(path) or interface_loading == path:
		return
	if priority:
		interface_queue.erase(path)
		interface_queue.push_front(path)
	elif not path in interface_queue:
		interface_queue.append(path)

func poll_interfaces() -> void:
	if interface_loader != null:
		if interface_loader.is_alive():
			return
		var script: Script = interface_loader.wait_to_finish()
		interface_scripts[interface_loading] = script
		if interface_loading==CARD_OPENING and script!=null:
			queue_art(script.opening_texture_paths())
		interface_loader = null
		interface_loading = ""
	if not interface_queue.is_empty():
		interface_loading = interface_queue.pop_front()
		interface_loader = Thread.new()
		# Use one loader for scripts. Godot 4.7.2's pooled script loader retains
		# discarded compiler objects at shutdown, unlike load() on a joined Thread.
		if interface_loader.start(load_interface_script.bind(interface_loading), Thread.PRIORITY_LOW) != OK:
			interface_scripts[interface_loading] = null
			interface_loader = null
			interface_loading = ""

static func load_interface_script(path: String) -> Script:
	return load(path) as Script

func request_interface(path: String) -> Script:
	interface_request += 1
	var request := interface_request
	queue_interface(path, true)
	var started := Time.get_ticks_msec()
	var loading_message := false
	while not interface_scripts.has(path):
		poll_interfaces()
		if interface_scripts.has(path):
			break
		await get_tree().process_frame
		if request != interface_request:
			return null
		if not loading_message and Time.get_ticks_msec() - started >= 100:
			notify("正在打开界面…")
			loading_message = true
	if loading_message and toast.text == "正在打开界面…":
		clear_notice()
	var script: Script = interface_scripts.get(path)
	if script == null:
		interface_scripts.erase(path)
		notify("界面加载失败，请重试。")
	return script

func commit(message: String = "", sound_name: String = "click", refresh_ui: bool = true) -> bool:
	remember_window()
	if not preview:
		if model.terminal_payment_pending:save_failure=true
		if store.blocked or save_failure:paused=true;if_storage_error();return false
		guide_observe()
		request_save()
	if not message.is_empty():notify(message)
	update_audio_mix()
	if not sound_name.is_empty():audio.sound(sound_name)
	if refresh_ui:refresh_active_views()
	show_resource_changes()
	return true

func garden_fps() -> int:
	return int(model.state.settings.get("garden_fps", 30))

func set_garden_fps(fps: int) -> void:
	if fps not in [30, 60]:
		return
	model.state.settings.garden_fps = fps
	update_garden_presentation()
	request_save()

var previous_frame_cap := -1

func garden_idle() -> bool:
	return model.state.mode == "garden" and not desktop_view.activity_open() and arcade_source.is_empty()

func garden_surface_visible() -> bool:
	return not minimized_to_tray and companion_window.visible and companion_window.mode != Window.MODE_MINIMIZED

func update_garden_presentation() -> void:
	if garden_idle():
		tooltip_style.native_host = companion_window
		if previous_frame_cap < 0:
			previous_frame_cap = Engine.max_fps
		var show_garden := garden_surface_visible()
		# Keep model ticks and tray input alive while the native viewport sleeps.
		var cap := 60 if manage_open() and manage_window.mode != Window.MODE_MINIMIZED else garden_fps() if show_garden else 15
		if Engine.max_fps != cap:
			Engine.max_fps = cap
		var visual_mode := Node.PROCESS_MODE_INHERIT if show_garden else Node.PROCESS_MODE_DISABLED
		if desktop_view.process_mode != visual_mode:
			desktop_view.process_mode = visual_mode
	elif desktop_overlay():
		tooltip_style.native_host = null
		desktop_view.process_mode = Node.PROCESS_MODE_INHERIT
		if previous_frame_cap < 0:
			previous_frame_cap = Engine.max_fps
		var pet: Node2D = desktop_view.pet_life
		var moving: bool = is_instance_valid(pet) and (not pet.state in ["idle", "sleep", "rest", "desk_sleep"] or pet.motion.falling or pet.effect_time > 0)
		var typist: Control = desktop_view.typing_view
		var typing_active: bool = is_instance_valid(typist) and typist.input_animating()
		var busy: bool = not model.state.settings.get("pet_low_power", true) or typing_active or modal_open or moving or desktop_view.pressed or not desk_furniture.grabbed.is_empty() or not desk_furniture.rolled.is_empty()
		var cap := (60 if busy else 30) if garden_surface_visible() else 15
		cap = mini(previous_frame_cap, cap) if previous_frame_cap > 0 else cap
		if Engine.max_fps != cap:
			Engine.max_fps = cap
	elif previous_frame_cap >= 0:
		tooltip_style.native_host = null
		Engine.max_fps = previous_frame_cap
		previous_frame_cap = -1
		desktop_view.process_mode = Node.PROCESS_MODE_INHERIT

func refresh_active_views() -> void:
	if manage_open():
		manage_center.refresh()
	if minimized_to_tray:
		return
	if small_mode():
		if companion_window.visible and (not garden_idle() or garden_surface_visible()):
			desktop_view.refresh()
	elif main_view.is_visible_in_tree() and not card_stage:
		main_view.refresh()
	elif arcade_hub.is_visible_in_tree():
		arcade_hub.refresh_header(model.Economy.format(model.state.profile.coins), model.state.settings.easy_play)

func show_resource_changes() -> void:
	var b: Dictionary=model.state.battle
	var p: Dictionary=model.state.profile
	var food: int=b.get("food",0)
	var coins: int=p.get("coins",0)
	# Loading or replacing a battle/profile establishes a new balance.
	var food_delta := food-observed_food if is_same(observed_battle,b) else 0
	var coin_delta := coins-observed_coins if is_same(observed_profile,p) else 0
	observed_battle=b
	observed_profile=p
	observed_food=food
	observed_coins=coins
	var animate_arcade_gain := arcade_gain_pending and coin_delta > 0
	arcade_gain_pending = false
	if is_instance_valid(card_opening):card_opening.set_coin_balance(coins)
	var slot_open: bool = small_mode() and model.camp_goals.Arcade.Slots.is_slot(model.state.camp.activity)
	var quiet_pet: bool = model.state.mode == "pet" and not desktop_view.activity_open() and model.state.camp.pet_life.mode != "free" and desktop_purchase_window() == null
	resource_badges.visible=not quiet_pet and not card_stage and not is_instance_valid(battle_result_effect) and (not slot_open or is_instance_valid(slot_stake_badge) or is_instance_valid(slot_prize_badge))
	if not resource_badges.visible or slot_open:return
	if not small_mode() and food_delta!=0:resource_badge("粮",food_delta)
	# Skip can finish the animation before the first wallet observation. The campaign
	# sheet already shows the posted amount; the baseline above still advances.
	if coin_delta > 0 and not small_mode() and modal_open and is_instance_valid(content_body) and content_body.has_node("ResultDetails"):
		return
	# 结算页自己有一套金币演出，结算纸面上不再叠浮动数字。
	# Talent purchases have an inline debit next to their live balance.
	if coin_delta < 0 and not small_mode() and modal_open and is_instance_valid(content_body) and content_body.has_node("TalentTree"):
		return
	var result_page: bool = bool(desktop_view.get("result_page_open")) and not model.state.camp.get("activity_result", {}).is_empty()
	if coin_delta!=0 and not result_page and not (small_mode() and not model.state.camp.get("activity_result", {}).is_empty()):
		resource_badge("金币",coin_delta,animate_arcade_gain)

## 结算纸面出现时收掉还在飘的金币数字：纸面上有自己的金币演出。
func dismiss_resource_floats() -> void:
	if resource_badges == null:
		return
	for child in resource_badges.get_children():
		resource_badges.remove_child(child)
		child.queue_free()
	slot_stake_badge = null
	slot_prize_badge = null

## Windows clips the transparent pet window to its input polygon. A shop debit
## belongs on the native storefront, not behind it on the pet silhouette. The
## Window survives rebuilding the wardrobe's scrollable page after purchase.
func desktop_purchase_window() -> Window:
	if not small_mode() or desktop_view.activity_open():
		return null
	if manage_open() and manage_center.page_id == "shop":
		return manage_window
	if not modal_open or not companion_menu.visible or modal.get_parent() != companion_menu:
		return null
	if shop_open() or (is_instance_valid(companion_menu_body) and companion_menu_body.has_meta("pet_wardrobe")):
		return companion_menu
	return null

func resource_badge(currency: String, amount: int, animate_gain: bool = false, slot_area: Rect2 = Rect2(), cabinet_prize: bool = false) -> void:
	var in_companion := small_mode()
	var host: Node = companion_root if in_companion else root
	if in_companion and amount < 0 and not slot_area.has_area():
		var purchase_window := desktop_purchase_window()
		if purchase_window != null:
			host = purchase_window
	if resource_badges.get_parent()!=host:
		for child in resource_badges.get_children():
			resource_badges.remove_child(child)
			child.queue_free()
		resource_badges.reparent(host,false)
	# 主线商城开着时，金币飘字改到标题栏的钱袋旁，不再盖住货架上的商品名。
	var storefront: Control = shop_view.wallet if not in_companion and shop_open() and is_instance_valid(shop_view.wallet) else null
	var limit := 1 if in_companion or storefront != null else 3
	while resource_badges.get_child_count()>=limit:
		var oldest := resource_badges.get_child(0)
		resource_badges.remove_child(oldest)
		oldest.queue_free()
	resource_badges.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bounds := slot_area
	if not in_companion and storefront == null:
		bounds = root.get_global_transform().affine_inverse() * main_view.board.get_global_rect()
	if bounds.has_area():
		resource_badges.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
		resource_badges.position = bounds.position
		resource_badges.size = bounds.size
	var reduced_motion: bool=model.state.settings.reduced_motion
	for child in resource_badges.get_children():child.lift_for_next(reduced_motion)
	var value := ResourceFloat.new()
	resource_badges.show()
	resource_badges.add_child(value)
	if slot_area.has_area():
		slot_stake_badge = value
	elif cabinet_prize:
		slot_prize_badge = value
	value.setup(ui_theme.default_font,currency,amount,in_companion or storefront != null,model.state.settings.large_text,reduced_motion,slot_area.has_area())
	if currency == "粮" and not in_companion and bounds.has_area():
		var chip := main_view.food_label.get_parent() as Control
		var center := resource_badges.get_global_transform().affine_inverse() * chip.get_global_rect().get_center()
		value.anchor_ratio = Vector2(center.x / bounds.size.x, 0.0)
	elif storefront != null:
		var purse := resource_badges.get_global_transform().affine_inverse() * storefront.get_global_rect()
		value.anchor_ratio = Vector2(purse.position.x - 58.0 - value.text_extent.x * .5, purse.get_center().y + 18.0) / resource_badges.size
	elif host == manage_window and is_instance_valid(manage_center.shop_host) and is_instance_valid(manage_center.shop_host.preview_area):
		# 小院商城的扣款飘字落在试衣间上方，货架保持可读。
		var room := resource_badges.get_global_transform().affine_inverse() * (manage_center.shop_host.preview_area as Control).get_global_rect()
		if room.has_area() and manage_center.shop_host.preview_area.is_visible_in_tree():
			value.anchor_ratio = Vector2(maxf(room.get_center().x, value.text_extent.x * .5 + 22.0), room.position.y + room.size.y * .36) / resource_badges.size
	if animate_gain:
		var label := value.get_node("Value") as Label
		CoinCount.animate(label, amount, reduced_motion, func(shown: int, _previous: int) -> void:
			label.text = "获得金币 +" + model.Economy.format(shown)
		, desktop_view.play_arcade_coin_tick)
func persist_economy() -> bool:
	if preview or not editor_test_backup.is_empty():
		return true
	if model.terminal_payment_pending and not model.state.battle.get("report_saved", false) \
			and not model.state.battle.id in model.state.profile.settled:
		return false
	if store.blocked or not flush_save():
		return false
	if store.save(model.state):
		return true
	notify("交易保存失败 · "+store.error)
	return false

func request_save() -> void:
	if preview or not editor_test_backup.is_empty():return
	if model.terminal_payment_pending:
		save_failure=true
		paused=true
		if_storage_error()
		return
	pending_save=model.state.duplicate(true)
	poll_save()
func poll_save() -> void:
	if save_thread!=null:
		if save_thread.is_alive():return
		var ok=save_thread.wait_to_finish();save_thread=null
		if not ok:save_failure=true;pending_save={};paused=true;notify("保存失败 · "+store.error);if_storage_error();return
		model.state.save_sequence=maxi(model.state.save_sequence,saving_snapshot.save_sequence)
		saving_snapshot={}
	if not pending_save.is_empty() and not store.blocked and not save_failure:
		saving_snapshot=pending_save;pending_save={};saving_snapshot.save_sequence=model.state.save_sequence
		save_thread=Thread.new()
		var result=save_thread.start(store.save.bind(saving_snapshot))
		if result!=OK:save_thread=null;save_failure=true;store.error="无法启动保存线程";paused=true;if_storage_error()
func flush_save() -> bool:
	# Called before exit/recovery. Only a detached snapshot is touched by the
	# worker; the live model and scene tree always remain on the main thread.
	if save_thread!=null:
		var ok=save_thread.wait_to_finish();save_thread=null
		if not ok:save_failure=true;return false
		model.state.save_sequence=maxi(model.state.save_sequence,saving_snapshot.save_sequence);saving_snapshot={}
	pending_save={};return not save_failure
func modern_arcade_view_script() -> Script:
	if _startup_arcade_loader != null:
		_modern_arcade_view = _startup_arcade_loader.wait_to_finish() as Script
		_startup_arcade_loader = null
	if _modern_arcade_view == null:
		_modern_arcade_view = load_interface_script(MODERN_ARCADE_VIEW)
	return _modern_arcade_view


func _exit_tree() -> void:
	if _startup_arcade_loader != null:
		_startup_arcade_loader.wait_to_finish()
		_startup_arcade_loader = null
	if previous_frame_cap >= 0:
		Engine.max_fps = previous_frame_cap
	if economy_dev != null:
		economy_dev.finish_export()
		model.Wallet.dev_rejected = Callable()
		model.camp_goals.Registry.dev_settled = Callable()
	# Finish requests before Godot starts destroying their dependencies.
	if interface_loader != null:
		interface_loader.wait_to_finish()
		interface_loader = null
	if not mode_warm_path.is_empty():
		ResourceLoader.load_threaded_get(mode_warm_path)
		mode_warm_path = ""
	for path in arcade_cover_requests.values():
		ResourceLoader.load_threaded_get(path)
	arcade_cover_requests.clear()
	typing_input.stop()
	boss_key.stop()
	set_hidden_audio(false)
	if save_thread!=null:save_thread.wait_to_finish();save_thread=null
	if tray_menu.is_valid():NativeMenu.free_menu(tray_menu);tray_menu=RID()
func setup_tray() -> void:
	if not DisplayServer.has_feature(DisplayServer.FEATURE_STATUS_INDICATOR):return
	tray = StatusIndicator.new()
	tray.name = "GardenGuardTray"
	tray.icon = art.texture("crop_daikon")
	tray.tooltip = "守住萝卜田 · 左键恢复，右键打开菜单"
	tray.visible = false
	add_child(tray)
	tray_menu=NativeMenu.create_menu()
	for entry in [["恢复当前窗口","restore"],["主战场","main"],["小院","garden"],["桌宠","pet"],["打字模式","typing"],["当前窗口大小…","size"],["退出并保存","quit"]]:
		NativeMenu.add_item(tray_menu,entry[0],func(action):call_deferred("tray_action",action),Callable(),entry[1])
	tray.pressed.connect(func(mouse_button,mouse_position):
		if mouse_button==MOUSE_BUTTON_LEFT:call_deferred("restore_from_tray")
		elif mouse_button==MOUSE_BUTTON_RIGHT:NativeMenu.popup(tray_menu,mouse_position))
func tray_action(action: String) -> void:
	if action=="quit":quit_game();return
	if action in ["main","garden","pet","typing"]:
		if action==model.state.mode:restore_from_tray()
		else:switch_mode(action)
	elif action=="size":restore_from_tray();open_settings()
	else:restore_from_tray()
func boss_binding() -> Array:
	return model.state.settings.get("boss_key", BossKey.DEFAULT)

func matches_boss_key(event: InputEventKey) -> bool:
	return BossKey.from_event(event) == boss_binding()

func toggle_boss_key() -> void:
	if minimized_to_tray or (tray == null and current_window().mode == Window.MODE_MINIMIZED):
		restore_from_tray()
	else:
		minimize_to_tray()

func handle_boss_key(event: InputEventKey) -> bool:
	if not event.pressed:
		return false
	if is_instance_valid(boss_key_capture):
		if event.echo:
			return true
		var binding := BossKey.from_event(event)
		if binding == BossKey.LEGACY_DEFAULT:
			boss_key_capture.text="老板键 · "+BossKey.label(boss_binding())
			apply_boss_key_skin(boss_key_capture, false)
			boss_key_capture=null
			boss_key.configure(boss_binding())
			return true
		if BossKey.valid(binding):
			model.state.settings.boss_key=binding
			boss_key_capture.text="老板键 · "+BossKey.label(binding)
			apply_boss_key_skin(boss_key_capture, false)
			boss_key_capture=null
			boss_key.configure(binding)
			commit()
		return true
	if typing_keeps_plain_keys() or not matches_boss_key(event):
		return false
	if not event.echo and not boss_key.ready:
		toggle_boss_key.call_deferred()
	return true

func park_main_window() -> void:
	# Godot's root Window cannot be hidden. Keep it minimized and unfocusable,
	# and suppress its contents even if Windows attempts to restore it.
	root.visible=false
	if not get_window().unfocusable:get_window().unfocusable=true
	var needs_minimize := get_window().mode != Window.MODE_MINIMIZED
	if needs_minimize:get_window().mode=Window.MODE_MINIMIZED
	if boss_key.ready and (needs_minimize or not native_root_hidden):
		boss_key.command("hide")
		native_root_hidden=true

func set_hidden_audio(hidden: bool) -> void:
	if hidden == (hidden_audio_previous_mute != null):
		return
	# Master also covers the players owned by individual minigames and pets.
	var master := AudioServer.get_bus_index("Master")
	if hidden:
		hidden_audio_previous_mute = AudioServer.is_bus_mute(master)
		AudioServer.set_bus_mute(master, true)
	else:
		AudioServer.set_bus_mute(master, hidden_audio_previous_mute)
		hidden_audio_previous_mute = null

func minimize_to_tray() -> void:
	if minimized_to_tray:return
	if tray != null and small_mode() and desktop_view.activity_open() and companion_window.mode == Window.MODE_WINDOWED:
		# Main and hub arcade sessions borrow the companion HWND without saving its position.
		hidden_arcade_position = companion_window.position
	sync_typing_input(false)
	if manage_open():close_manage_center()
	if not small_mode() and not card_stage and get_window().mode != Window.MODE_MINIMIZED:
		main_size=get_window().size;main_position=get_window().position
	desktop_view.cancel_character_gesture()
	desktop_view.cancel_furniture_drag()
	remember_window();cancel_aim();main_view.cancel_drag();model.camp_goals.end_pet()
	close_modal()
	set_hidden_audio(true)
	if tray==null:
		desk_furniture.sync(false)
		minimize_window(current_window())
		return
	minimized_to_tray = true
	companion_minimized = true
	apply_mode()
	commit()
func restore_from_tray() -> void:
	var opening_position: Variant = hidden_arcade_position
	# A paused desktop walk resumes where it stopped, not at the saved home.
	var pet: Node2D = desktop_view.pet_life
	if opening_position == null and model.state.mode == "pet" and is_instance_valid(pet) and pet.suspended and pet.state == "desk_travel":
		opening_position = pet_position_for(pet.desk_position)
	hidden_arcade_position = null
	minimized_to_tray=false;companion_minimized=false;apply_mode(opening_position)
	if not small_mode():get_window().grab_focus()
func initialize_window_preferences() -> void:
	var settings: Dictionary = model.state.settings
	var revision: int = int(settings.get("window_size_revision", 0))
	var saved: Dictionary = settings.get("main_window", {})
	var extent := DeskSpace.read_point(saved.get("size"), Vector2i.ZERO)
	if saved.has("position") and DisplayServer.get_name() != "headless":
		var previous_at := DeskSpace.read_point(saved.position, get_window().position)
		var monitor := DeskSpace.screen_for(previous_at)
		if get_window().current_screen != monitor:get_window().current_screen=monitor
		get_window().min_size=main_minimum_extent()
	var stock_main := extent == Vector2i(1600, 900)
	if revision < 2:
		# V1 wrote literal defaults even without user input. Only recognizable
		# defaults become adaptive; preserve every other custom slider/drag.
		if revision == 0:
			if not settings.has("pet_scale") and bool(settings.get("pet_large",false)):settings.pet_scale=1.5
			if not settings.has("garden_scale") and not is_equal_approx(float(settings.get("desktop_scale",1.0)),1.0):settings.garden_scale=settings.desktop_scale
		if not settings.has("typing_scale") and settings.has("pet_scale"):
			settings.typing_scale = settings.pet_scale
		for mode in ["pet", "typing", "garden"]:
			var key: String = mode + "_scale"
			if is_equal_approx(float(settings.get(key, 2.0)), 2.0):
				settings.erase(key)
		var prior_window: Dictionary = settings.get("companion_window", {})
		var prior_area: Array = prior_window.get("screen", [])
		var old_work := Vector2i(int(prior_area[2]), int(prior_area[3])) if prior_area.size() == 4 else Vector2i.ZERO
		var sizes: Dictionary = settings.get("arcade_window_sizes", {})
		if not bool(settings.get("arcade_scale_manual", false)) and is_equal_approx(float(settings.get("arcade_scale", 1.5)), 1.5):
			for key in sizes.keys():
				var parts := str(key).trim_prefix("(").trim_suffix(")").split(",")
				if parts.size() != 2:continue
				var canvas := Vector2i(int(parts[0]),int(parts[1]))
				if canvas.x <= 0 or canvas.y <= 0:continue
				var old := 2.0 if canvas == ArcadeRegistry.ACTIVITY_CANVAS else 1.5
				if old_work.x > 0 and old_work.y > 0:
					if canvas == ArcadeRegistry.ACTIVITY_CANVAS:
						old = clampf(arcade_scale_for(old_work-Vector2i(32,32),canvas),1.5,2.0)
					old = minf(old,arcade_scale_for(old_work,canvas))
				if DeskSpace.read_point(sizes[key],Vector2i.ZERO) == Vector2i((Vector2(canvas)*old).round()):
					sizes.erase(key)
		settings.window_size_revision = 2
	if extent == Vector2i.ZERO or (revision < 2 and stock_main) or bool(saved.get("auto_size", false)):
		automatic_main_extent = main_window_extent(DeskSpace.initial_window_scale("main", MAIN_CANVAS, main_window_limit()))
		main_size = automatic_main_extent
		# Persist the auto/custom distinction even when the next save happens
		# from a parked main window (pet or typing startup).
		if not saved.is_empty():saved.auto_size=true
		var area := DisplayServer.screen_get_usable_rect(get_window().current_screen)
		main_position = DeskSpace.read_point(saved.get("position"), area.get_center()-automatic_main_extent/2)
	else:
		automatic_main_extent = Vector2i.ZERO
		main_size = extent
		main_position = DeskSpace.read_point(saved.get("position"), main_position)

func companion_scale(mode: String, area: Vector2i = Vector2i.ZERO, logical: Vector2i = Vector2i.ZERO) -> float:
	if not mode in ["garden", "pet", "typing"]:return 1.0
	var key := mode + "_scale"
	if model.state.settings.has(key):return float(model.state.settings[key])
	if area.x <= 0 or area.y <= 0:
		var screen := companion_window.current_screen if is_instance_valid(companion_window) and companion_window.visible else get_window().current_screen
		area = DisplayServer.screen_get_usable_rect(screen).size
	if logical.x <= 0 or logical.y <= 0:
		logical = Vector2i(480,300) if mode == "garden" else desktop_view.PetLife.CANVAS if mode == "pet" else desktop_view.TypingView.CANVAS
		if mode=="typing" and is_instance_valid(desktop_view.typing_view):logical = desktop_view.typing_view.canvas
	return DeskSpace.initial_window_scale(mode,logical,area)

func set_companion_scale(mode: String, value: float) -> void:
	if not mode in ["garden","pet","typing"] or not is_finite(value):return
	var next := snappedf(clampf(value,.75 if mode=="garden" else .5,16.0),.05)
	var key := mode + "_scale"
	if model.state.settings.has(key) and is_equal_approx(next,float(model.state.settings[key])):return
	model.state.settings[key]=next
	if model.state.mode==mode and not minimized_to_tray and not desktop_view.activity_open():resize_companion()
	commit("", "")

func reset_window_size(mode: String) -> void:
	if mode=="main":
		automatic_main_extent = main_window_extent(DeskSpace.initial_window_scale("main", MAIN_CANVAS, main_window_limit()))
		set_main_window_scale(main_window_scale(automatic_main_extent), true)
		remember_window()
		request_save()
	elif mode in ["garden","pet","typing"]:
		model.state.settings.erase(mode+"_scale")
		if model.state.mode==mode and not minimized_to_tray and not desktop_view.activity_open():resize_companion()
		commit("", "")

func main_window_chrome() -> Vector2i:
	var chrome := Vector2i(16, 40)
	if DisplayServer.get_name() == "headless":
		return chrome
	var main := get_window()
	if main.mode == Window.MODE_WINDOWED and main.visible:
		var diff := DisplayServer.window_get_size_with_decorations(main.get_window_id()) - main.size
		if diff.x >= 0 and diff.y >= 0 and diff.x < 120 and diff.y < 160:
			chrome = Vector2i(diff.x, diff.y if diff.y > 0 else 40)
	return chrome

func main_window_limit() -> Vector2i:
	var area := DisplayServer.screen_get_usable_rect(get_window().current_screen)
	if not area.has_area():return Vector2i(1600,900)
	return (area.size - main_window_chrome()).clamp(Vector2i.ONE, Vector2i(16384,16384))

func main_minimum_extent() -> Vector2i:
	return Vector2i((Vector2(MAIN_CANVAS)*minf(.75,main_window_scale(main_window_limit()))).floor()).max(Vector2i.ONE)

func main_window_scale(extent: Vector2i) -> float:
	return minf(extent.x/float(MAIN_CANVAS.x),extent.y/float(MAIN_CANVAS.y))

func main_window_extent(factor: float) -> Vector2i:
	var limit := main_window_limit()
	var min_factor := minf(.75,main_window_scale(limit))
	var max_factor := maxf(min_factor, main_window_scale(limit))
	return Vector2i((Vector2(MAIN_CANVAS) * clampf(factor, min_factor, max_factor)).round())

func main_window_is_proportional(extent: Vector2i) -> bool:
	var limit := main_window_limit()
	var floor_size := Vector2i((Vector2(MAIN_CANVAS)*minf(.75,main_window_scale(limit))).floor()).max(Vector2i.ONE)
	if extent.x < floor_size.x or extent.y < floor_size.y or extent.x > limit.x or extent.y > limit.y:
		return false
	var want := float(MAIN_CANVAS.x) / float(MAIN_CANVAS.y)
	return absf(float(extent.x) - float(extent.y) * want) <= 1.5

func main_aspect_extent(extent: Vector2i, previous: Vector2i) -> Vector2i:
	var logical := Vector2(MAIN_CANVAS)
	var dx := absi(extent.x - previous.x)
	var dy := absi(extent.y - previous.y)
	var factor: float
	if previous == Vector2i.ZERO or (dx > 0 and dy > 0):
		factor = Vector2(extent).dot(logical) / logical.length_squared()
	elif dx >= dy:
		factor = float(extent.x) / logical.x
	else:
		factor = float(extent.y) / logical.y
	return main_window_extent(factor)

func clamp_main_window_to_screen(main: Window) -> void:
	if main == null or main.mode != Window.MODE_WINDOWED or not main.visible or DisplayServer.get_name() == "headless":
		return
	var screen := clampi(main.current_screen, 0, DisplayServer.get_screen_count() - 1)
	var area := DisplayServer.screen_get_usable_rect(screen)
	if not area.has_area():
		return
	var outer_pos := DisplayServer.window_get_position_with_decorations(main.get_window_id())
	var outer_size := DisplayServer.window_get_size_with_decorations(main.get_window_id())
	var top_left_pad := main.position - outer_pos
	var bottom_right_pad := (outer_pos + outer_size) - (main.position + main.size)
	if top_left_pad.x < 0 or top_left_pad.y < 0 or top_left_pad.x > 64 or top_left_pad.y > 128:
		top_left_pad = Vector2i(8, 31)
	if bottom_right_pad.x < 0 or bottom_right_pad.y < 0 or bottom_right_pad.x > 64 or bottom_right_pad.y > 64:
		bottom_right_pad = Vector2i(8, 8)
	var min_pos := area.position + top_left_pad
	var max_pos := Vector2i(
		maxi(min_pos.x, area.end.x - main.size.x - bottom_right_pad.x),
		maxi(min_pos.y, area.end.y - main.size.y - bottom_right_pad.y))
	var clamped := Vector2i(
		clampi(main.position.x, min_pos.x, max_pos.x),
		clampi(main.position.y, min_pos.y, max_pos.y))
	if main.position != clamped:
		main.position = clamped

func on_main_window_resized() -> void:
	if applying_window or main_aspect_guarding or small_mode() or minimized_to_tray or DisplayServer.get_name() == "headless":
		return
	var main := get_window()
	if main.mode != Window.MODE_WINDOWED or not main.visible:
		main_aspect_dirty = false
		main_aspect_frames = 0
		main_aspect_wait = 0.0
		return
	var current := main.size
	if current.x <= 0 or current.y <= 0:
		return
	if main_window_is_proportional(current):
		last_main_window_size = current
		last_main_window_position = main.position
		main_size = current
		main_position = main.position
		main_aspect_dirty = false
		main_aspect_frames = 0
		main_aspect_wait = 0.0
		return
	# Never call main.size = ... synchronously inside size_changed (WM_SIZE):
	# on Windows gl_compatibility, re-entrant MoveWindow lets the outer WM_SIZE
	# overwrite the OpenGL context size back to the stale wide rect, producing a
	# black top bar, vertical squashing and right-edge clipping.
	main_aspect_dirty = true
	main_aspect_wait = 0.0
	main_aspect_frames = 0

func apply_main_aspect() -> void:
	if applying_window or main_aspect_guarding or small_mode() or minimized_to_tray or DisplayServer.get_name() == "headless":
		return
	var main := get_window()
	if main.mode != Window.MODE_WINDOWED or not main.visible:
		main_aspect_dirty = false
		main_aspect_frames = 0
		main_aspect_wait = 0.0
		return
	var current := main.size
	if current.x <= 0 or current.y <= 0:
		return
	var target := main_aspect_extent(current, last_main_window_size)
	var anchored_position := main.position
	if last_main_window_size != Vector2i.ZERO:
		var prev_end := last_main_window_position + last_main_window_size
		var cur_end := main.position + current
		if absi(cur_end.x - prev_end.x) <= 2 and absi(main.position.x - last_main_window_position.x) > 2:
			anchored_position.x = cur_end.x - target.x
		if absi(cur_end.y - prev_end.y) <= 2 and absi(main.position.y - last_main_window_position.y) > 2:
			anchored_position.y = cur_end.y - target.y
	main_aspect_dirty = false
	main_aspect_frames = 0
	main_aspect_wait = 0.0
	if absi(current.x - target.x) <= 1 and absi(current.y - target.y) <= 1 and main_window_is_proportional(current):
		last_main_window_size = current
		last_main_window_position = main.position
		main_size = current
		main_position = main.position
		return
	main_aspect_guarding = true
	main.size = target
	if main.position != anchored_position:
		main.position = anchored_position
	clamp_main_window_to_screen(main)
	last_main_window_size = main.size
	last_main_window_position = main.position
	main_size = main.size
	main_position = main.position
	main_aspect_guarding = false

func guard_main_geometry(dt: float) -> void:
	if applying_window or main_aspect_guarding or small_mode() or minimized_to_tray or DisplayServer.get_name() == "headless":
		main_was_moving_or_sizing = false
		return
	var main := get_window()
	if main.mode != Window.MODE_WINDOWED or not main.visible:
		main_aspect_dirty = false
		main_aspect_frames = 0
		main_aspect_wait = 0.0
		main_was_moving_or_sizing = false
		return
	if boss_key.ready and boss_key.in_move_size:
		main_was_moving_or_sizing = true
		main_aspect_wait = 0.0
		main_aspect_frames = 0
		return
	var just_finished_drag := main_was_moving_or_sizing
	main_was_moving_or_sizing = false
	if not main_aspect_dirty:
		if main_window_is_proportional(main.size):
			last_main_window_size = main.size
			last_main_window_position = main.position
			main_size = main.size
			main_position = main.position
			return
		main_aspect_dirty = true
		main_aspect_wait = 0.0
		main_aspect_frames = 0
	if not just_finished_drag and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		main_aspect_wait = 0.0
		main_aspect_frames = 0
		return
	main_aspect_frames += 1
	main_aspect_wait += dt
	if not just_finished_drag:
		if boss_key.ready:
			if main_aspect_frames < 2:
				return
		elif main_aspect_wait < 0.08:
			return
	apply_main_aspect()

func set_main_window_scale(value: float, automatic: bool = false) -> void:
	if not automatic:automatic_main_extent = Vector2i.ZERO
	var main := get_window()
	var extent := main_window_extent(value)
	if main.mode==Window.MODE_WINDOWED and main.size==extent:return
	main_aspect_guarding = true
	main_aspect_dirty = false
	main_aspect_frames = 0
	main_aspect_wait = 0.0
	main.mode=Window.MODE_WINDOWED
	main.size=extent
	clamp_main_window_to_screen(main)
	clamp_window()
	main_size=main.size
	last_main_window_size=main.size
	main_position=main.position
	last_main_window_position=main.position
	main_aspect_guarding = false
	commit("", "")
func arcade_scale() -> float:
	return clampf(float(model.state.settings.get("arcade_scale",1.5)),.6,16.0)
func adjust_arcade_scale(amount: float) -> void:
	if not small_mode() or not desktop_view.activity_open():return
	var current := arcade_scale_for(companion_window.size, companion_window.content_scale_size)
	var next := snappedf(clampf(current + amount, .6, 16.0), .05)
	if is_equal_approx(next, current):return
	model.state.settings.arcade_scale=next
	model.state.settings.arcade_scale_manual=true
	model.state.settings.arcade_window_sizes={}
	apply_mode()
	commit()

func arcade_scale_for(extent: Vector2i, logical: Vector2i) -> float:
	return minf(extent.x / float(logical.x), extent.y / float(logical.y))

func arcade_extent(logical: Vector2i, factor: float, screen_size: Vector2i) -> Vector2i:
	var limit := minf(16.0, arcade_scale_for(screen_size, logical)) if screen_size.x > 0 and screen_size.y > 0 else 16.0
	return Vector2i((Vector2(logical) * clampf(factor, minf(.6, limit), limit)).round())

# 目标窗口尺寸：优先沿用上次拖动结果，比例对不上时退回等比尺寸。
func arcade_target_extent(logical: Vector2i, area: Vector2i) -> Vector2i:
	var factor := arcade_scale()
	if not bool(model.state.settings.get("arcade_scale_manual", false)) and is_equal_approx(factor, 1.5):
		factor = DeskSpace.initial_window_scale("arcade",logical,area)
	var extent := arcade_extent(logical, factor, area)
	var saved_extent: Array = model.state.settings.get("arcade_window_sizes", {}).get(str(logical), [])
	# 存档里若留了 0×0 / 极小尺寸（比如窗口最小化时被记下），直接忽略，避免把窗口缩没。
	if saved_extent.size() == 2 and int(saved_extent[0]) > 100 and int(saved_extent[1]) > 100:
		var saved_size := Vector2i(saved_extent[0], saved_extent[1])
		extent = arcade_extent(logical, arcade_scale_for(saved_size, logical), area)
		# Preserve rounding from a previous drag. Older wide windows are fitted to the cabinet.
		if (extent - saved_size).abs().length_squared() <= 1:
			extent = saved_size.clamp(companion_window.min_size, arcade_extent(logical, 16.0, area))
	return extent

# 画布锚点与偏移一次性写死，不依赖容器预设：
# arcade 打开时画布按逻辑尺寸居中，其余模式贴左上角。
func anchor_canvas(control: Control, logical: Vector2i, centered: bool) -> void:
	if control == null or not is_instance_valid(control):
		return
	var anchor := .5 if centered else 0.0
	if not is_equal_approx(control.anchor_left, anchor) or not is_equal_approx(control.anchor_top, anchor):
		control.anchor_left = anchor
		control.anchor_top = anchor
		control.anchor_right = anchor
		control.anchor_bottom = anchor
	control.offset_left = -float(logical.x) * .5 if centered else 0.0
	control.offset_top = -float(logical.y) * .5 if centered else 0.0
	control.offset_right = float(logical.x) * .5 if centered else float(logical.x)
	control.offset_bottom = float(logical.y) * .5 if centered else float(logical.y)

# 窗口比例被系统吸附、拖拽或 DPI 切换改坏时，画布会被裁或纵向拉伸。
# 低频纠一次比例，等比窗口不受影响。
func guard_arcade_geometry(dt: float) -> void:
	if not small_mode() or minimized_to_tray or not is_instance_valid(desktop_view) or not desktop_view.activity_open():
		arcade_geometry_wait = 0.0
		return
	var win := companion_window
	if win == null or not win.visible or win.mode == Window.MODE_MINIMIZED:
		return
	arcade_geometry_wait += dt
	if arcade_geometry_wait < .4:
		return
	arcade_geometry_wait = 0.0
	place_arcade_resize_grip(true)
	var logical := ArcadeRegistry.canvas_for(model.state.camp.activity, model.state.camp.get("activity_result", {}))
	var want := float(logical.x) / float(logical.y)
	var wrong_ratio := absf(win.size.x - win.size.y * want) > 1.5
	# 先把坏状态记下来再纠正，否则改完 aspect 就比不出原来的比例了。
	var broken: bool = wrong_ratio or win.content_scale_aspect != Window.CONTENT_SCALE_ASPECT_EXPAND
	if win.content_scale_aspect != Window.CONTENT_SCALE_ASPECT_EXPAND:
		win.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	if win.content_scale_size != logical:
		win.content_scale_size = logical
		anchor_canvas(companion_root, logical, true)
		anchor_canvas(desktop_view, logical, true)
	if not broken:
		return
	var area := DisplayServer.screen_get_usable_rect(win.current_screen)
	var extent := arcade_target_extent(logical, area.size)
	if win.size != extent:
		win.size = extent

func remember_arcade_size() -> void:
	if applying_window or not is_instance_valid(desktop_view) or not desktop_view.activity_open() or not small_mode():return
	var logical := companion_window.content_scale_size
	var extent := companion_window.size
	if logical.x > 0 and logical.y > 0 and absf(extent.x - extent.y * float(logical.x) / float(logical.y)) > 1.5:
		if not arcade_aspect_queued:
			arcade_aspect_queued = true
			call_deferred("apply_arcade_aspect")
		return
	# Applying an automatically chosen size is not a manual drag.
	if arcade_resize_initial_size == Vector2i.ZERO and not model.state.settings.get("arcade_window_sizes",{}).has(str(logical)):
		var work := DisplayServer.screen_get_usable_rect(companion_window.current_screen).size
		if extent == arcade_target_extent(logical, work):return
	var sizes: Dictionary=model.state.settings.get("arcade_window_sizes",{})
	sizes[str(logical)]=[extent.x,extent.y]
	model.state.settings.arcade_window_sizes=sizes

func apply_arcade_aspect() -> void:
	arcade_aspect_queued = false
	if applying_window or not is_instance_valid(desktop_view) or not desktop_view.activity_open() or not small_mode():return
	var logical := companion_window.content_scale_size
	var extent := companion_window.size
	if logical.x > 0 and logical.y > 0 and absf(extent.x - extent.y * float(logical.x) / float(logical.y)) > 1.5:
		var area := DisplayServer.screen_get_usable_rect(companion_window.current_screen)
		var logical_vec := Vector2(logical)
		var factor := Vector2(extent).dot(logical_vec) / logical_vec.length_squared()
		var snapped := arcade_extent(logical, factor, area.size)
		if snapped != extent:
			companion_window.size = snapped

func setup_arcade_resize_grip() -> void:
	var grip := Control.new()
	grip.name = "ArcadeResizeGrip"
	grip.z_index = 21
	grip.tooltip_text = "拖动缩放窗口"
	grip.accessibility_name = grip.tooltip_text
	companion_root.add_child(grip)
	grip.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	place_grip_rect(grip, "default")
	if DisplayServer.get_name() != "headless":
		grip.mouse_default_cursor_shape = Control.CURSOR_FDIAGSIZE
	grip.draw.connect(draw_arcade_resize_grip.bind(grip))
	grip.gui_input.connect(arcade_resize_input)
	grip.mouse_entered.connect(func():
		arcade_grip_hover = true
		grip.queue_redraw())
	grip.mouse_exited.connect(func():
		arcade_grip_hover = false
		grip.queue_redraw())
	companion_window.focus_exited.connect(finish_arcade_resize)
	grip.hide()
	arcade_resize_grip = grip

## 手柄的矩形：弹珠台与泡泡龙各用右下角独立的 26×26 角位，其余小游戏保持原位置。
## 这里的四个数字必须与 s5_pinball_cabinet.gd / s5_bubble_cabinet.gd 的 GRIP_PAD 对应。
func place_grip_rect(grip: Control, mode: String) -> void:
	# 只在数值真的变化时写 offset：每帧重复写会让控件反复重排/重绘。
	var left := -34.0
	var top := -30.0
	var right := -10.0
	var bottom := -8.0
	if mode == "pinball":
		left = -38.0
		top = -42.0
		right = -12.0
		bottom = -16.0
	elif mode == "bubble":
		left = -36.0
		top = -34.0
		right = -10.0
		bottom = -8.0
	elif mode == "reels":
		# 新摇杆机台外壳右下角为大圆角黄铜边，手柄落在底角红漆弯边正中，避开螺钉与外透明角。
		left = -43.0
		top = -41.0
		right = -19.0
		bottom = -19.0
	if is_equal_approx(grip.offset_left, left) and is_equal_approx(grip.offset_top, top) \
			and is_equal_approx(grip.offset_right, right) and is_equal_approx(grip.offset_bottom, bottom):
		return
	grip.offset_left = left
	grip.offset_top = top
	grip.offset_right = right
	grip.offset_bottom = bottom

func grip_mode(arcade_open: bool) -> String:
	if not arcade_open:
		return "default"
	var activity: Dictionary = model.state.camp.activity
	if String(activity.get("kind", "")) == "play_pinball":
		return "pinball"
	if String(activity.get("kind", "")) == "play_slots":
		return "reels"
	# 只有现代泡泡龙机柜在右下角留了角垫；旧版泡泡龙保持原手柄位置。
	if activity.has("bubble"):
		return "bubble"
	return "default"

func place_arcade_resize_grip(arcade_open: bool) -> void:
	if arcade_resize_grip == null or not is_instance_valid(arcade_resize_grip):
		return
	place_grip_rect(arcade_resize_grip, grip_mode(arcade_open))

func draw_arcade_resize_grip(grip: Control) -> void:
	var size := grip.size
	if grip_mode(desktop_view != null and desktop_view.activity_open()) == "pinball":
		var id := "scene/pinball/pin_grip_pressed" if arcade_grip_pressed else (
			"scene/pinball/pin_grip_hover" if arcade_grip_hover else "scene/pinball/pin_grip_normal")
		var tex := UiKit.Journal.texture(id)
		if tex != null:
			grip.draw_texture_rect(tex, Rect2(Vector2.ZERO, size), false)
			return
	var pad := minf(size.x, size.y) - 8.0
	if pad <= 2.0:
		return
	var x1 := size.x - 4.5
	var y1 := size.y - 4.5
	var dark := Color("4b382b")
	var light := Color("f2ce96")
	if arcade_grip_pressed:
		dark = Color("2d2018")
		light = Color("d8b47a")
	elif arcade_grip_hover:
		dark = Color("5d4534")
		light = Color("ffe6b6")
	for i in range(3):
		var d := pad * i / 3.0
		var start := Vector2(x1 - pad + d, y1)
		var end := Vector2(x1, y1 - pad + d)
		grip.draw_line(start, end, dark, 3, true)
		grip.draw_line(start, end, light, 1, true)

func arcade_resize_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		arcade_resize_grip.accept_event()
		if event.pressed:
			arcade_grip_pressed = true
			arcade_resize_grip.queue_redraw()
			arcade_resize_origin = DisplayServer.mouse_get_position()
			arcade_resize_initial_size = companion_window.size
		else:
			arcade_grip_pressed = false
			arcade_resize_grip.queue_redraw()
			finish_arcade_resize()
	elif event is InputEventMouseMotion and arcade_resize_initial_size != Vector2i.ZERO:
		if not event.button_mask & MOUSE_BUTTON_MASK_LEFT:
			finish_arcade_resize()
			return
		arcade_resize_grip.accept_event()
		var window := companion_window
		var logical := Vector2(window.content_scale_size)
		# Project the pointer movement onto the cabinet diagonal to preserve its aspect ratio.
		var delta := Vector2(DisplayServer.mouse_get_position() - arcade_resize_origin)
		var factor := (Vector2(arcade_resize_initial_size) + delta).dot(logical) / logical.length_squared()
		var area := DisplayServer.screen_get_usable_rect(window.current_screen)
		var extent := arcade_extent(window.content_scale_size, factor, area.size)
		if extent != window.size:
			window.size = extent

func finish_arcade_resize() -> void:
	arcade_grip_pressed = false
	if arcade_resize_grip != null and is_instance_valid(arcade_resize_grip):
		arcade_resize_grip.queue_redraw()
	if arcade_resize_initial_size == Vector2i.ZERO:
		return
	var changed := companion_window.size != arcade_resize_initial_size
	arcade_resize_initial_size = Vector2i.ZERO
	if changed:
		clamp_window()
		remember_arcade_size()
		request_save()

func remember_window() -> void:
	if companion_window==null or card_stage or minimized_to_tray or arcade_source in ["hub", "main_menu"] and small_mode():return
	if typing_window_wait_until > 0:
		return
	var win=current_window()
	if not win.visible or win.mode==Window.MODE_MINIMIZED:return
	var area=DisplayServer.screen_get_usable_rect(win.current_screen)
	var recorded_size: Vector2i = win.size
	if not small_mode() and win.mode == Window.MODE_WINDOWED and not main_window_is_proportional(recorded_size):
		recorded_size = main_aspect_extent(recorded_size, last_main_window_size)
	var record={"size":[recorded_size.x,recorded_size.y],"position":[win.position.x,win.position.y],"dpi":DisplayServer.screen_get_dpi(win.current_screen),"screen":[area.position.x,area.position.y,area.size.x,area.size.y],"margins":[area.end.x-win.position.x-recorded_size.x,area.end.y-win.position.y-recorded_size.y]}
	if desktop_overlay():
		var key: String = model.state.mode + "_window"
		if model.state.mode == "pet" and pet_anchor != null:
			# Save one consistent home geometry, never the transient furniture stop.
			var home_at := Vector2i(Vector2(pet_anchor) - desktop_view.foot_position() * desktop_view.window_factor())
			record.position = DeskSpace.write_point(home_at)
			record.margins = DeskSpace.write_point(area.end - home_at - recorded_size)
		model.state.settings[key] = record
		return
	if not small_mode():record.auto_size = automatic_main_extent != Vector2i.ZERO and (automatic_main_extent-recorded_size).abs().length_squared() <= 1
	model.state.settings["companion_window" if small_mode() else "main_window"]=record

func desktop_overlay() -> bool:
	return model.state.mode in ["pet", "typing"] and not desktop_view.activity_open() and not card_stage

func position_locked() -> bool:
	return desktop_overlay() and model.state.settings.get(model.state.mode + "_locked", false)

func pet_home() -> Vector2:
	return pet_anchor if pet_anchor != null else desktop_foot()

func desktop_foot() -> Vector2:
	return DeskSpace.to_desktop(desktop_view.foot_position(), companion_window.position, desktop_view.window_factor())

func update_pet_home() -> void:
	pet_anchor = desktop_foot()
	desk_furniture.sync(companion_window.visible and not minimized_to_tray and not overlay_hidden)

func position_range() -> String:
	return model.state.settings.get("pet_range", "nearby")

func pet_can_roam() -> bool:
	return not position_locked() and position_range() != "fixed" and not model.state.settings.reduced_motion

func pet_position_for(point: Vector2) -> Vector2i:
	var foot_offset: Vector2 = desktop_view.foot_position() * desktop_view.window_factor()
	var origin := Vector2i((point - foot_offset).round())
	var area: Rect2i = desk_furniture.area
	return DeskSpace.clamp_window(origin, companion_window.size, area) if area.has_area() else origin

func pet_can_reach(point: Vector2) -> bool:
	if position_range() == "nearby" and point.distance_to(pet_home()) > 155.0 * desktop_view.window_factor():
		return false
	return pet_can_land(point)

func pet_can_land(point: Vector2) -> bool:
	if not pet_can_roam() or not desk_furniture.area.has_area():
		return false
	var foot_offset: Vector2 = desktop_view.foot_position() * desktop_view.window_factor()
	return point.distance_to(Vector2(pet_position_for(point)) + foot_offset) < 2.0

func update_overlay_environment() -> void:
	if not overlay_hidden and companion_window.mode != Window.MODE_MINIMIZED and not desktop_view.dragging and window_drag_handle == null:
		var before := companion_window.position
		var work := DeskSpace.work_area(before)
		if work.has_area() and work != overlay_work_area:
			overlay_work_area = work
			var logical := companion_window.content_scale_size
			var scale_factor := minf(companion_scale(model.state.mode,work.size,logical), arcade_scale_for(work.size, logical))
			if companion_window.size != Vector2i(Vector2(logical) * scale_factor):
				resize_companion()
		clamp_window()
		var pet_needs_anchor: bool = model.state.mode == "pet" and pet_anchor == null
		if before != companion_window.position or pet_needs_anchor:
			if model.state.mode == "pet":
				pet_anchor = desktop_foot()
			remember_window()
			request_save()
	if model.state.mode == "pet" and not overlay_hidden:
		desk_furniture.sync(companion_window.visible and companion_window.mode != Window.MODE_MINIMIZED)

func poll_overlay_fullscreen() -> void:
	var enabled: bool = boss_key.ready and desktop_overlay() and not minimized_to_tray and model.state.settings.get("pet_fullscreen_hide", false)
	if enabled and not fullscreen_subscription.begins_with("fullscreen "):
		subscribe_fullscreen()
	elif not enabled and fullscreen_subscription != "fullscreen":
		boss_key.command("fullscreen")
		fullscreen_subscription = "fullscreen"
	var sample := boss_key.fullscreen_sample
	boss_key.fullscreen_sample = -1
	if not enabled:
		fullscreen_samples = 0
		if overlay_hidden and not minimized_to_tray:
			overlay_hidden = false
			apply_mode(auto_hidden_position)
		return
	if sample < 0:
		return
	var hide_overlay := sample == 1
	if hide_overlay == overlay_hidden:
		fullscreen_samples = 0
		return
	fullscreen_samples += 1
	if fullscreen_samples < 2:
		return
	fullscreen_samples = 0
	if hide_overlay:
		if companion_window.mode == Window.MODE_MINIMIZED:
			return
		auto_hidden_position = companion_window.position
		desktop_view.cancel_character_gesture()
		close_modal()
	overlay_hidden = hide_overlay
	apply_mode(null if hide_overlay else auto_hidden_position)

func subscribe_fullscreen() -> void:
	var point := auto_hidden_position if overlay_hidden else companion_window.position
	var area := DeskSpace.work_area(point)
	var monitor_point := area.get_center() if area.has_area() else point
	var command := "fullscreen %d %d" % [monitor_point.x, monitor_point.y]
	if command != fullscreen_subscription:
		boss_key.command(command)
		fullscreen_subscription = command
func quit_game() -> void:
	if model.terminal_payment_pending:
		show_storage_problem()
		return
	var run: RefCounted = model.camp_goals.sky_run
	if run != null and run.phase in ["death", "exit_fly", "won", "lost"] and model.state.camp.activity.get("phase") == "flight":
		if not model.camp_goals.SkyProgress.settle(model,run.phase != "lost",run.score,run.loadout(),
				run.economy_credit,int(run.economy_seconds*1000.0),run.boss_cleared):
			return
		if run.cards!=null and guide_enabled("sky"): guide_mark("sky.done")
	if not model.camp_goals.checkpoint_activity():
		return
	if not editor_test_backup.is_empty():model.state=editor_test_backup;editor_test_backup={}
	if manage_open():close_manage_center()
	remember_window()
	if not flush_save():paused=true;show_storage_problem();return
	super.quit_game()
# Keep test profiles out of the normal recovery list. Normal builds retain the
# historic numeric suffix so independent profiles from earlier builds are found.
func _independent_prefix() -> String:
	if economy_dev != null:
		return economy_dev.folder + "/recovery_"
	return "user://garden_guard_recovery_test_" if "--test-user" in OS.get_cmdline_user_args() else "user://garden_guard_recovery_"

func _latest_independent() -> String:
	if not store.blocked or preview:
		return ""
	var prefix := _independent_prefix()
	var parent := DirAccess.open(prefix.get_base_dir())
	if parent == null:
		return ""
	var latest := 0
	for name in parent.get_directories():
		if not name.begins_with(prefix.get_file()) or parent.is_link(name):
			continue
		var suffix := name.trim_prefix(prefix.get_file())
		if suffix.is_valid_int() and suffix == str(suffix.to_int()) and suffix.to_int() > latest:
			latest = suffix.to_int()
	return prefix + str(latest) if latest > 0 else ""

func _resume_independent(path: String) -> void:
	# Never silently select an older/partially readable save. An explicit click
	# chooses only the latest independent profile and never writes to the primary.
	if path.is_empty() or path != _latest_independent():
		return
	var candidate := Store.new()
	candidate.folder = path
	var loaded: Variant = candidate.load_state() if candidate.lock_profile() else null
	if not loaded is Dictionary or candidate.blocked or not candidate.error.is_empty():
		notify("无法读取独立新档，已保留原存档文件。")
		return
	if not candidate.persist_migration(loaded):
		notify("独立新档迁移未完成，已保留原存档文件。")
		return
	store = candidate
	save_failure = false
	autosave_error = false
	pending_save = {}
	model.terminal_payment_pending = false
	model.camp_goals.auto_retry_after.clear()
	model.state = loaded
	guide_open_profile(false)
	atmosphere_weather.restore(model.state.battle)
	model.state.camp.pet_held = false
	if model.state.mode == "desktop":
		model.state.mode = "garden"
	if model.state.battle.is_empty():
		model.start_mission(false, model.campaign.ids().front())
	close_modal()
	paused = model.state.battle.phase == "battle"
	accumulator = 0.0
	refresh_text_size()
	update_audio_mix()
	apply_mode()
	if not small_mode():
		if model.state.battle.phase == "reward":
			show_reward()
		elif model.state.battle.phase in ["defeat", "victory"]:
			show_result()
	notify("已继续使用独立新档，原存档未改动")

func show_storage_problem() -> void:
	paused=true
	if card_stage:close_modal()
	if minimized_to_tray:restore_from_tray()
	if save_thread!=null:flush_save()
	var body=s4_menu.page("存档需要处理",false,false)
	var issue=s4_menu.info_card(body,"保存遇到问题",store.error,UiKit.Journal.texture("color/warning"))
	s4_menu.choice(issue,"重试保存",func():
		if store.blocked:
			show_storage_problem()
			return
		var battle: Dictionary = model.state.battle
		save_failure = false
		var ok := false
		if battle.get("phase") == "victory" and battle.id not in model.state.profile.settled:
			ok = model.settle()
		elif battle.get("phase") == "defeat" and not battle.get("report_saved", false) and not model.defeat_pending():
			model.archive_report()
			ok = battle.get("report_saved", false) and store.save(model.state)
		else:
			ok = store.save(model.state)
		if ok:
			autosave_error=false
			close_modal()
			# A successful retry resolves the priority-2 autosave alert. Other
			# critical notices (e.g. unsettled arcade rewards) keep their priority.
			if toast != null and toast.text.begins_with("保存失败 · "):
				clear_notice()
			notify("保存成功")
			if battle.get("phase") in ["victory", "defeat"]:show_result()
		else:
			save_failure = true
			show_storage_problem())
	var previous := _latest_independent()
	if not previous.is_empty():
		s4_menu.choice(issue,"继续上次独立新档",_resume_independent.bind(previous))
	var recovery=s4_menu.info_card(body,"使用独立新档","保留原存档文件，另开一份全新进度。")
	s4_menu.choice(recovery,"保留原档，使用独立新档",func():
		var prefix := _independent_prefix()
		var stamp := int(Time.get_unix_time_from_system())
		while DirAccess.dir_exists_absolute(prefix + str(stamp)):
			stamp += 1
		var next_store := Store.new()
		next_store.folder = prefix + str(stamp)
		if not next_store.lock_profile():
			notify(next_store.error)
			return
		store = next_store
		save_failure=false;autosave_error=false;pending_save={}
		model.terminal_payment_pending = false
		model.camp_goals.auto_retry_after.clear()
		model.state = model.fresh()
		guide_open_profile(true)
		# Use the same official starting mission as a normal new profile.
		model.start_mission(false, model.campaign.ids().front())
		close_modal()
		paused = false
		accumulator = 0.0
		main_view.rebuild()
		commit("原文件保留，新档另存")
		apply_mode())
func if_storage_error() -> void:
	if not autosave_error:autosave_error=true;call_deferred("show_storage_problem")
func notify_battle_failure(message: String, screen_center: bool = false) -> void:
	if message.is_empty():
		return
	if not modal_open and is_instance_valid(main_view) and main_view.is_visible_in_tree() and is_instance_valid(main_view.board):
		var previous := main_view.board.get_node_or_null("BattleFailureFloat") as Control
		if previous != null:
			if previous.get_node("Value").text == message:
				return
			main_view.board.remove_child(previous)
			previous.queue_free()
		var feedback := ResourceFloat.new()
		main_view.board.add_child(feedback)
		var anchor := Vector2(.5, .67)
		if screen_center:
			var field: Control = main_view.board
			anchor = (field.get_global_transform_with_canvas().affine_inverse() * field.get_viewport_rect().get_center()) / field.size
		feedback.setup_battle_failure(ui_theme.default_font, message, model.state.settings.large_text, model.state.settings.reduced_motion, anchor, screen_center)
		return
	if toast == null or (toast_time > 0 and notice_priority == 2):
		return
	if toast_time > 0 and toast.text == message and toast.has_meta("battle_failure"):
		toast_time = 1.3
		return
	show_notice(message, true)

func notify(message: String) -> void:
	show_notice(message, false)

func show_notice(message: String, battle_failure: bool) -> void:
	if toast==null:return
	var failed := "失败" in message
	var important := "保存失败" in message or message.begins_with("小游戏结算失败") or message.begins_with("存档需要")
	var achievement := message.begins_with("成就达成") or (Engine.has_meta("garden_guard_player") and message.begins_with("荣誉手记"))
	var priority := 2 if important else 1 if achievement else 0
	if desktop_view!=null and desktop_view.activity_open() and not failed and not important and not (achievement and arcade_achievement_slot()):
		return
	if toast_time > 0:
		if (toast.text == message and not battle_failure) or (notice_priority == 2 and not important):
			return
		if notice_priority == 1:
			interrupted_achievement = toast.text
	notice_priority = priority
	growth_toast = {}
	toast.text=message
	if battle_failure:
		toast.set_meta("battle_failure", true)
	else:
		toast.remove_meta("battle_failure")
	toast_time=1.3 if battle_failure else clampf(2.5+message.length()*.08,3.5,15)
	toast.visible=true
	layout_notice()
	update_passthrough()

func clear_notice() -> void:
	growth_toast = {}
	toast_time=0
	notice_priority=0
	toast.text=""
	toast.hide()
	toast_back.hide()
	update_passthrough()

func arcade_achievement_slot() -> bool:
	return small_mode() and not model.state.camp.get("activity_result", {}).is_empty()

func layout_notice() -> void:
	var host := current_window()
	var small := small_mode()
	var field := not small and not card_stage
	var canvas := Vector2(companion_window.content_scale_size) if small else root.size
	var arcade_open: bool = small and desktop_view.activity_open()
	var arcade_result := arcade_achievement_slot()
	var bubble_result: bool = arcade_result and model.state.camp.activity_result.get("kind") == "play_bubble"
	var pet: bool = small and not arcade_open and model.state.mode == "pet"
	var journal := uses_journal_notice(arcade_result, small, pet)
	var show_icon := field or journal
	var icon_px := 18.0 if small else 22.0
	var font_size := (12 if pet else 13 if small else 17)+(2 if model.state.settings.large_text else 0)
	var padding := Vector2(9,5) if pet else Vector2(12,6) if small else Vector2(14,8) if field else Vector2(16,8)
	var leading_space := (icon_px + 8.0) if show_icon else 0.0
	var dock := Rect2()
	var achievement := notice_priority == 1
	if field and not achievement and not modal_open and main_view.visible and is_instance_valid(main_view.command_note) and editor_test_backup.is_empty():
		dock = main_view.command_note.get_rect()
	var docked := dock.has_area()
	var max_width := minf(canvas.x-16, 206.0 if bubble_result else 242.0 if arcade_result else 406.0 if small else 640.0)
	if docked:
		font_size = (16 if toast.has_meta("battle_failure") else 14) + (2 if model.state.settings.large_text else 0)
		padding.y = 4
	var extent := measure_notice(dock.size.x if docked else max_width,
		dock.size.y if docked else canvas.y-16, font_size, padding, leading_space, docked)
	if journal and not docked:
		extent.y = maxf(extent.y, 40.0)
	var center_x := canvas.x * .5
	var bottom := canvas.y - 16
	if field and not modal_open and not docked and main_view.visible:
		bottom = main_view.start.position.y - 12 if is_instance_valid(main_view.start) else canvas.y - 91
		center_x = main_view.board.get_rect().get_center().x if is_instance_valid(main_view.board) else center_x
	var position_value := Vector2(center_x-extent.x*.5, bottom-extent.y)
	if docked:
		extent = dock.size
		position_value = dock.position
	elif achievement and not small:
		# The battle area, not the whole UI (and not the command dock).
		var area := Rect2(Vector2.ZERO, canvas)
		if field and not modal_open and main_view.is_visible_in_tree() and is_instance_valid(main_view.board):
			area = (root.get_global_transform_with_canvas().affine_inverse() * main_view.board.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, main_view.board.size)).intersection(area)
		position_value = Vector2(area.get_center().x - extent.x * .5, area.position.y + 12)
	elif arcade_hub_open and not modal_open and not small:
		position_value = Vector2(center_x - extent.x * .5, 74.0)
	elif card_stage:
		position_value.y = 135.0
	elif small:
		# 成就沿用结算页右上角位置，避开泡泡龙第二行的警戒线与关卡说明。
		if bubble_result and notice_priority != 1:
			position_value = Vector2(canvas.x-24-extent.x, 38-extent.y*.5)
		elif arcade_result:
			position_value = Vector2(canvas.x-16-extent.x, 12)
		elif arcade_open or achievement:
			position_value.y = 12
		elif typing_mode():
			position_value.y = 184
		else:
			position_value.y = 51 if model.state.mode=="garden" else 8
		if manage_open():
			host = manage_window
			canvas = Vector2(host.content_scale_size)
			extent = measure_notice(410.0, 120.0, font_size, padding, leading_space)
			if journal:
				extent.y = maxf(extent.y, 40.0)
			position_value = Vector2(canvas.x - extent.x - 24, 12 if achievement else 60)
		elif companion_menu.visible:
			# Keep feedback beside the floating menu when the companion remains visible.
			var on_screen := host.get_stretch_transform() * Rect2(companion_root.position + position_value, extent)
			on_screen.position += Vector2(host.position)
			if on_screen.intersects(Rect2(companion_menu.position,companion_menu.size)):
				host=companion_menu
				canvas=Vector2(host.content_scale_size)
				extent=measure_notice(canvas.x-24,canvas.y-32,font_size,padding,leading_space)
				if journal:
					extent.y = maxf(extent.y, 40.0)
				position_value=Vector2(canvas.x-extent.x-12,8)
	elif modal_open and is_instance_valid(active_box):
		var bounds := notice_around_modal(Rect2(position_value,extent),canvas,font_size,padding,leading_space)
		position_value=bounds.position
		extent=bounds.size
	var failed := "失败" in toast.text or toast.has_meta("battle_failure")
	var style: StyleBoxFlat
	if field:
		style = NoticeStyle.field_note(Color("ffe4ce") if failed else Color("fff0c4"),
			Color("a65e44") if failed else Color("a77546"))
		style.shadow_color = Color("79524732")
	elif pet or typing_mode():
		style = NoticeStyle.field_note(Color("ffe8dc") if failed else Color("fff8e9"),
			Color("b85d44") if failed else Color("b68b59"))
		style.shadow_color = Color("5e402828")
	else:
		var colors := [Color("172d2a"), Color("dab677")]
		if arcade_open:
			var activity: Dictionary = model.state.camp.activity_result if arcade_result else model.state.camp.activity
			colors = NoticeStyle.arcade_colors(activity.get("kind", ""))
		elif small:
			colors = [Color("34412b"), Color("bfd096")] if model.state.mode == "garden" else [Color("2a3a39"), Color("b5d5c3")]
		if failed:
			colors = [Color("522c26"), Color("eda78d")]
		style = NoticeStyle.plate(colors[0], colors[1], 9)
		style.shadow_color = Color(0, 0, 0, .28)
	style.shadow_size = 3
	style.shadow_offset = Vector2(0, 2)
	toast_back.add_theme_stylebox_override("panel", UiKit.Journal.style("panel_toast") if journal else style)
	var light_surface := journal or field or pet or typing_mode()
	var ink := Color("9a3d28") if failed and light_surface else (UiKit.INK if light_surface else Color("fff6e3"))
	if "获得金币 +" in toast.text or (toast.text.begins_with("还差 ") and toast.text.ends_with(" 金币")):
		ink = UiKit.COIN_INK if light_surface else UiKit.COIN_LIGHT
	toast.add_theme_color_override("font_color", ink)
	var layer_parent: Node = self if host==get_window() else host
	if notice_layer.get_parent()!=layer_parent:
		notice_layer.reparent(layer_parent,false)
	notice_layer.offset=root.position if host==get_window() else companion_root.position if host==companion_window else Vector2.ZERO
	toast_back.position=position_value.clamp(Vector2(8, 8), canvas-extent-Vector2(8, 8)).round()
	toast_back.size=extent
	toast_back.visible=toast.visible
	toast.position=Vector2(padding.x+leading_space,(extent.y-toast.size.y)*.5).round()
	var icon_id := "color/warning" if failed else "color/trophy" if achievement else "color/coin" if "金币" in toast.text else "color/sprout" if field else "color/bell"
	field_notice_icon.texture = UiKit.Journal.texture(icon_id)
	field_notice_icon.size = Vector2(icon_px, icon_px)
	field_notice_icon.position = Vector2(padding.x, roundf((extent.y - icon_px) * .5))
	field_notice_icon.visible = show_icon and field_notice_icon.texture != null
	if is_instance_valid(main_view.command_note):
		main_view.command_note.visible=not docked or not toast.visible

func uses_journal_notice(arcade_result: bool, small: bool = false, pet: bool = false) -> bool:
	if pet or (small and typing_mode()):
		return false
	if is_instance_valid(active_box) and active_box.has_meta(&"journal_surface"):
		return true
	if arcade_result:
		var result_panel: Node = desktop_view.get_node_or_null("ArcadeResultPanel")
		if result_panel != null and result_panel.has_meta(&"journal_surface"):
			return true
	return UiKit.Journal.style("panel_toast") != null

func measure_notice(max_width: float, max_height: float, font_size: int, padding: Vector2,
		leading_space: float = 0.0, stretch: bool = false) -> Vector2:
	var font := toast.get_theme_font("font")
	var natural_width := 0.0
	for line in toast.text.split("\n"):
		natural_width=maxf(natural_width,font.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x)
	var width_limit := max_width-padding.x*2-leading_space
	var width := maxf(1,ceilf(width_limit if stretch else minf(natural_width,width_limit)))
	toast.add_theme_font_size_override("font_size",font_size)
	toast.max_lines_visible=-1
	toast.text_overrun_behavior=TextServer.OVERRUN_NO_TRIMMING
	toast.size=Vector2(width,0)
	var text_height := ceilf(toast.get_minimum_size().y)
	if text_height+padding.y*2>max_height:
		var line_spacing := toast.get_theme_constant("line_spacing")
		toast.max_lines_visible=maxi(1,floori((max_height-padding.y*2+line_spacing)/(toast.get_line_height()+line_spacing)))
		toast.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		text_height=ceilf(toast.get_minimum_size().y)
	toast.size=Vector2(width,text_height)
	return toast.size+padding*2+Vector2(leading_space,0)

func notice_around_modal(footer: Rect2, canvas: Vector2, font_size: int, padding: Vector2, leading_space: float) -> Rect2:
	var box := active_box.get_rect()
	if not footer.intersects(box):
		return footer
	var above := Vector2(footer.position.x,box.position.y-footer.size.y-8)
	if above.y>=8:
		return Rect2(above,footer.size)
	var right_gap := canvas.x-box.end.x
	var side_width := maxf(right_gap,box.position.x)-16
	if side_width>=144:
		var side := measure_notice(side_width,minf(224, canvas.y-32),font_size,padding,leading_space)
		if toast.max_lines_visible<0:
			var left := canvas.x-side.x-8 if right_gap>=box.position.x else 8.0
			return Rect2(Vector2(left,8),side)
	measure_notice(footer.size.x,canvas.y-32,font_size,padding,leading_space)
	# On a dialog that fills the window, keep the bottom actions clear.
	return Rect2(Vector2(footer.position.x,8),footer.size)
func prewarm_arcade_covers() -> void:
	for id in ArcadeRegistry.GAMES:
		var alias := ArcadeLobby.cover_alias(str(id))
		var path: String = art.config.textures.get(alias, "")
		if path.is_empty() or arcade_cover_requests.has(id) or art.textures.has(alias):
			continue
		var cached := ResourceLoader.get_cached_ref(path) as Texture2D
		if cached != null:
			art.textures[alias] = cached
		elif ResourceLoader.load_threaded_request(path) == OK:
			arcade_cover_requests[id] = path

func poll_arcade_covers(require_ready: bool = false) -> void:
	for id in arcade_cover_requests.keys():
		var path: String = arcade_cover_requests[id]
		var status := ResourceLoader.load_threaded_get_status(path)
		if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS and not require_ready:
			continue
		arcade_cover_requests.erase(id)
		var texture := ResourceLoader.load_threaded_get(path) as Texture2D
		if texture != null:
			art.textures[ArcadeLobby.cover_alias(str(id))] = texture
		else:
			# Let the existing art library retry once if a background request failed.
			texture = ArcadeLobby.cover(str(id), art)
		arcade_hub.cover_ready(id, texture)

func open_arcade_hub() -> void:
	if arcade_hub_open or small_mode() or modal_open or card_stage or card_cabinet_loading:
		return
	if not editor_test_backup.is_empty() or (is_instance_valid(editor_layer) and editor_layer.visible) or is_instance_valid(battle_result_effect):
		return
	cancel_aim()
	main_view.cancel_drag()
	pause_for_arcade()
	tooltip_style.dismiss()
	arcade_hub_open = true
	audio.lobby_open = true
	main_view.hide()
	prewarm_arcade_covers()
	poll_arcade_covers(true)
	arcade_hub.enter(model, art)

func close_arcade_hub() -> void:
	if not arcade_hub_open or small_mode() or card_stage or modal_open:
		return
	close_modal()
	arcade_hub.leave()
	arcade_hub_open = false
	audio.lobby_open = false
	main_view.show()
	main_view.refresh()
	var launch: Control = main_view.get_node_or_null("ArcadeMenuButton")
	if launch != null:
		launch.grab_focus()
	match model.state.battle.phase:
		"reward": show_reward()
		"victory", "defeat": show_result()

func pause_for_arcade() -> void:
	if model.state.battle.phase == "battle":
		paused = true
		accumulator = 0.0
		battle_clock.reset()

func toggle_hub_easy_mode() -> void:
	if not arcade_hub_open or small_mode() or modal_open or card_cabinet_loading:
		return
	model.state.settings.easy_play = not model.state.settings.easy_play
	arcade_hub.refresh_header(model.Economy.format(model.state.profile.coins), model.state.settings.easy_play)
	commit("辅助选项已保存")

func start_arcade_game(id: String, stage: int = 1) -> void:
	if not editor_test_backup.is_empty() or typing_mode() or card_stage or card_cabinet_loading or not arcade_source.is_empty():
		return
	if is_instance_valid(editor_layer) and editor_layer.visible:
		return
	var entry := ArcadeRegistry.game(id)
	if entry.is_empty() or not ArcadeRegistry.enabled(entry, model):
		return
	var source: String = "hub" if arcade_hub_open else ("main_menu" if model.state.mode == "main" else model.state.mode)
	call(entry.handler, entry, stage, source)

func launch_arcade_activity(entry: Dictionary, stage: int, source: String) -> void:
	var active := ArcadeRegistry.session_kind(model.state.camp)
	var opening_position: Vector2i = current_window().position
	if not active.is_empty():
		if active != entry.id or entry.resume.is_empty() or stage != 1 or small_mode():
			return
	elif not model.camp_goals.start_activity(entry.id, model.state.settings.easy_play, stage):
		return
	if manage_open():
		close_manage_center()
	pause_for_arcade()
	remember_window()
	if model.state.mode == "main":
		main_size = get_window().size
		main_position = get_window().position
	close_modal()
	arcade_source = source
	if source == "hub":
		arcade_hub.leave(entry.id)
	apply_mode(opening_position)
	commit("", "click", false)
	if not companion_window.has_focus():companion_window.grab_focus()

func return_from_arcade(message: String) -> void:
	var source := arcade_source
	arcade_source = ""
	if toast.text.begins_with("小游戏结算失败"):clear_notice()
	apply_mode()
	commit(message, "click", false)
	if source == "hub":
		arcade_hub.enter(model, art, true)
	if not small_mode() and not get_window().has_focus():
		get_window().grab_focus()

func close_companion_window() -> void:
	if desktop_view.activity_open() and small_mode():
		desktop_view.exit_activity()
	else:
		quit_game()

func arcade_audio_kind() -> String:
	if card_stage:
		return "play_pack"
	return ArcadeRegistry.session_kind(model.state.camp) if small_mode() and desktop_view.activity_open() else ""

func arcade_volume(kind: String) -> float:
	return float(model.state.settings.get("arcade_volumes", {}).get(kind, 1.0))

func audio_controls_muted(scope: String) -> bool:
	var settings: Dictionary = model.state.settings
	return settings.get("global_mute", false) or settings.get(WINDOW_MUTE_KEYS.get(scope, ""), false)

func effective_volume(scope: String) -> float:
	if audio_controls_muted(scope):
		return 0.0
	var key: String = WINDOW_VOLUME_KEYS.get(scope, "")
	return arcade_volume(scope) if key.is_empty() else float(model.state.settings.get(key, .65))

func set_audio_volume(scope: String, gain: float) -> void:
	gain = clampf(gain, 0.0, 1.0)
	var settings: Dictionary = model.state.settings
	if WINDOW_VOLUME_KEYS.has(scope):
		settings[WINDOW_VOLUME_KEYS[scope]] = gain
	else:
		var volumes: Dictionary = settings.get("arcade_volumes", {})
		volumes[scope] = gain
		settings.arcade_volumes = volumes
	update_audio_mix()
	audio_settings_changed.emit()
	request_save()

func bind_volume_slider(slider: HSlider, caption: Label, scope: String, title: String) -> void:
	slider.max_value = 1.0
	slider.step = .01
	slider.accessibility_name = title
	var refresh := func() -> void:
		var gain := effective_volume(scope)
		slider.set_value_no_signal(gain)
		slider.editable = not audio_controls_muted(scope)
		caption.text = "%d%%" % roundi(gain * 100.0) if title.is_empty() else "%s · %d%%" % [title, roundi(gain * 100.0)]
	refresh.call()
	audio_settings_changed.connect(refresh)
	slider.tree_exiting.connect(func(): audio_settings_changed.disconnect(refresh), CONNECT_ONE_SHOT)
	slider.value_changed.connect(func(gain: float) -> void:
		if audio_controls_muted(scope):
			refresh.call()
		else:
			set_audio_volume(scope, gain))

func set_audio_mute(key: String, muted: bool) -> void:
	model.state.settings[key] = muted
	update_audio_mix()
	audio_settings_changed.emit()
	request_save()

func update_audio_mix() -> void:
	var kind := arcade_audio_kind()
	var scope: String = model.state.mode
	var is_arcade := not kind.is_empty()
	var native_minimized := DisplayServer.get_name() != "headless" and current_window().mode == Window.MODE_MINIMIZED
	audio.set_window_mix(scope, effective_volume(scope), model.state.settings.get("global_mute", false))
	audio.set_arcade_mix(is_arcade, effective_volume(kind), minimized_to_tray or native_minimized)
	# The arcade slider starts at 100% of the cabinet's authored mix.
	audio.volume = .65 if is_arcade else 1.0
	audio.desktop = scope != "main" and not is_arcade
	audio.desktop_mute = scope == "pet" and model.state.camp.pet_life.mode != "free"
	audio.main_story_active = scope == "main" and not is_arcade
	if is_instance_valid(typing_voice) and (scope != "typing" or is_arcade or audio.playback_muted() or minimized_to_tray or overlay_hidden or native_minimized or modal_open):
		stop_typing_tone()

func minimize_arcade_window() -> void:
	if not arcade_audio_kind().is_empty():
		minimize_window(current_window())
		update_audio_mix()

func minimize_window(window: Window) -> void:
	if not window.visible or window.mode == Window.MODE_MINIMIZED:
		return
	tooltip_style.dismiss()
	if OS.get_name() == "Windows" and boss_key.ready and window != get_window():
		# Godot's mode setter rewrites the styles of borderless child windows.
		boss_key.window_command("minimize", window)
	else:
		window.mode = Window.MODE_MINIMIZED

func switch_mode(mode: String, opening_position: Variant = null) -> void:
	if model.terminal_payment_pending:
		if_storage_error()
		return
	if arcade_hub_open or not arcade_source.is_empty() or card_cabinet_loading:
		return
	if not editor_test_backup.is_empty():notify("关卡验证不会写入进度，请先返回编辑器结束验证。");return
	if mode=="desktop":mode="garden"
	if not mode in ["main","garden","pet","typing"] or mode==model.state.mode:return
	# Hiding or opening a menu only suspends the subscription. A real
	# mode change must also dispose the old worker, even from a menu.
	if typing_mode() and not typing_listening:
		clear_typing_feedback()
	sync_typing_input(false)
	if typing_mode():
		typing_input.stop()
	desktop_view.cancel_character_gesture()
	desktop_view.cancel_furniture_drag()
	cancel_aim();pending_food="";main_view.cancel_drag();model.camp_goals.end_pet()
	if mode not in ["pet","typing"]:
		desktop_view.focus_session.cancel()
	if mode=="typing" and model.state.battle.phase=="battle":paused=true
	if manage_open():close_manage_center()
	if not small_mode() and not card_stage and not minimized_to_tray and get_window().mode!=Window.MODE_MINIMIZED:
		main_size=get_window().size;main_position=get_window().position
	remember_window()
	close_modal()
	overlay_hidden = false
	fullscreen_samples = 0
	pet_anchor = null
	minimized_to_tray=false;companion_minimized=false;model.state.mode=mode;apply_mode(opening_position);commit("", "click", false)
	if mode=="main" and model.state.battle.phase=="reward":show_reward()
	elif mode=="main" and model.state.battle.phase in ["victory","defeat"]:show_result()
func apply_mode(opening_position: Variant = null) -> void:
	if applying_window:return
	applying_window=true
	tooltip_style.dismiss()
	if tray != null:
		tray.visible = minimized_to_tray
	var small := small_mode()
	var win := companion_window
	var overlay := desktop_overlay()
	if overlay != parked_overlay_rendering:
		parked_overlay_rendering = overlay
		RenderingServer.viewport_set_update_mode(get_window().get_viewport_rid(),
				RenderingServer.VIEWPORT_UPDATE_DISABLED if overlay else RenderingServer.VIEWPORT_UPDATE_WHEN_VISIBLE)
	if not overlay:
		overlay_hidden = false
		fullscreen_samples = 0
	if minimized_to_tray or overlay_hidden or model.state.mode != "pet" or not overlay:
		desk_furniture.sync(false)
	if opening_position != null:
		arcade_opening_position = opening_position
	elif not card_stage and not (small and desktop_view.activity_open()):
		arcade_opening_position = null
	if minimized_to_tray or (overlay and overlay_hidden):
		typing_window_wait_until=0
		sync_typing_input(false)
		if is_instance_valid(desktop_view.pet_life):
			desktop_view.pet_life.advance(0.0, false, true)
		companion_window.hide()
		park_main_window()
		applying_window=false
		update_garden_presentation()
		return
	var capture_typing := typing_mode() and not modal_open
	sync_typing_input(capture_typing)
	# The old pet can still be in a visit or holding an environment lease.
	# Rebuild it away before waiting for the new input subscription.
	if capture_typing and win.visible and is_instance_valid(desktop_view.pet_life) and typing_input.supported() and not typing_input.ready:
		win.hide()
	var typing_prepared := capture_typing and not win.visible
	if typing_prepared:desktop_view.refresh()
	if capture_typing and typing_input.supported() and not typing_input.ready and not typing_input.failed:
		if typing_window_wait_until == 0:
			typing_window_wait_until = Time.get_ticks_msec() + TYPING_STARTUP_TIMEOUT_MS
		if Time.get_ticks_msec() < typing_window_wait_until:
			park_main_window()
			# Publish the prepared typing surface only once ready or timed out.
			applying_window=false
			return
	typing_window_wait_until=0
	if capture_typing and not typing_prepared:
		desktop_view.refresh()
		typing_prepared = true
	if desktop_view.activity_open() and notice_priority < 2:
		if toast_time > 0 and notice_priority == 1:
			interrupted_achievement = toast.text
		clear_notice()
	if small:
		# Layout changes do not need to reapply the main window's native flags.
		park_main_window();companion_root.visible=true
		var arcade_open: bool=desktop_view.activity_open()
		# 小游戏窗口按普通窗口参与层叠：只有桌宠/小院模式才沿用「小窗置顶」设置。
		# 机台与分数挑战都借这个 HWND，玩的时候必须能被其他窗口压到下面。
		var topmost: bool = bool(model.state.settings.topmost) and not arcade_open
		# A Windows flag change can make Godot's borderless HWND temporarily invisible.
		var restore_hwnd := not win.visible
		if win.always_on_top!=topmost:
			win.always_on_top=topmost
			restore_hwnd=true
		if win.unfocusable==arcade_open:
			win.unfocusable=not arcade_open
			restore_hwnd=true
		arcade_resize_grip.visible = arcade_open
		place_arcade_resize_grip(arcade_open)
		if not arcade_open:
			arcade_resize_initial_size=Vector2i.ZERO
			arcade_grip_pressed=false
		if not win.borderless:
			win.borderless=true
			restore_hwnd=true
		if not win.unresizable:
			win.unresizable=true
			restore_hwnd=true
		if not win.transparent:
			win.transparent=true
			restore_hwnd=true
		# Each arcade panel draws its own rounded shell over the clear viewport.
		var transparent_background: bool = arcade_open or not model.state.settings.compatibility
		if win.transparent_bg!=transparent_background:
			win.transparent_bg=transparent_background
			restore_hwnd=true
		var logical=Vector2i(480,300) if model.state.mode=="garden" else desktop_view.PetLife.CANVAS
		var geometry_key: String = "arcade" if arcade_open else model.state.mode
		if typing_mode():
			var typing_view: Control = desktop_view.typing_view
			logical = typing_view.canvas if is_instance_valid(typing_view) else desktop_view.TypingView.CANVAS
		if arcade_open:
			logical = ArcadeRegistry.canvas_for(model.state.camp.activity, model.state.camp.get("activity_result", {}))
		if win.content_scale_mode!=Window.CONTENT_SCALE_MODE_CANVAS_ITEMS:
			win.content_scale_mode=Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
		# Let the transparent canvas extend into resize margins instead of adding opaque bars.
		var aspect := Window.CONTENT_SCALE_ASPECT_EXPAND if arcade_open else Window.CONTENT_SCALE_ASPECT_KEEP
		if win.content_scale_aspect!=aspect:win.content_scale_aspect=aspect
		if win.content_scale_size!=logical:win.content_scale_size=logical
		# content_scale 改动要下一帧才更新可视矩形，居中锚点必须每次按逻辑尺寸硬设。
		# 只按 anchor_left 判断会在“窗口先变大、画布后居中”的连续切换里留下旧偏移量，
		# 画布就会偏出窗口、内容被裁。
		anchor_canvas(companion_root, logical, arcade_open)
		anchor_canvas(desktop_view, logical, arcade_open)
		if opening_position != null and win.position != opening_position:
			win.position = opening_position
		var saved: Dictionary = model.state.settings.get(model.state.mode + "_window", model.state.settings.companion_window) if overlay else model.state.settings.companion_window
		var restore_position := opening_position == null and (not win.visible or (not arcade_open and geometry_key != companion_geometry_key))
		var saved_position := DeskSpace.read_point(saved.get("position"), win.position)
		var area := DeskSpace.work_area(Vector2i(opening_position) if opening_position != null else saved_position if restore_position else win.position)
		var minimum := arcade_extent(logical, .6, area.size) if arcade_open else Vector2i.ZERO
		if win.min_size!=minimum:win.min_size=minimum
		if arcade_open:
			var extent := arcade_target_extent(logical, area.size)
			if win.size!=extent:win.size=extent
		else:
			var factor := companion_scale(model.state.mode,area.size,logical)
			if area.has_area():
				factor = minf(factor, arcade_scale_for(area.size, logical))
			var extent := Vector2i(Vector2(logical) * factor)
			if win.size!=extent:win.size=extent
		if restore_position:
			var target := DeskSpace.read_point(saved.get("position"), area.end-win.size-Vector2i(24,32))
			if win.position!=target:win.position=target
		companion_geometry_key = geometry_key
		if overlay:
			overlay_work_area = area
		if win.mode!=Window.MODE_WINDOWED:win.mode=Window.MODE_WINDOWED
		if not typing_prepared:desktop_view.refresh()
		if not win.visible:win.show()
		if restore_hwnd:restore_companion_visibility()
		if OS.get_name() == "Windows" and DisplayServer.get_name() != "headless":
			var vsync := DisplayServer.VSYNC_DISABLED if overlay else int(ProjectSettings.get_setting("display/window/vsync/vsync_mode", DisplayServer.VSYNC_ENABLED))
			if DisplayServer.window_get_vsync_mode(win.get_window_id()) != vsync:
				DisplayServer.window_set_vsync_mode(vsync, win.get_window_id())
		if opening_position != null and win.position != opening_position:
			win.position = opening_position
	else:
		companion_geometry_key = ""
		var main := get_window()
		var restoring := startup_restoring or not root.visible or main.mode == Window.MODE_MINIMIZED
		if win.visible:win.hide()
		if model.state.mode=="main" and desktop_view.get_child_count()>0:
			desktop_view.refresh()
		if not root.visible:root.show()
		if main.unfocusable:main.unfocusable=false
		if main_view.board==null:main_view.rebuild()
		if native_root_hidden:
			boss_key.command("show")
			native_root_hidden=false
		if restoring:
			if main.mode!=Window.MODE_WINDOWED:main.mode=Window.MODE_WINDOWED
			if main.content_scale_size!=MAIN_CANVAS:main.content_scale_size=MAIN_CANVAS
			var extent := main_window_extent(main_window_scale(main_size))
			if main.size!=extent:main.size=extent
			last_main_window_size = main.size
			main_aspect_dirty = false
			main_aspect_frames = 0
			main_aspect_wait = 0.0
		if opening_position != null and main.position!=opening_position:
			main.position = opening_position
		elif opening_position == null and restoring and main.position!=main_position:
			main.position = main_position
		focused=true
		if main_view.visible and not card_stage:main_view.refresh()
	clamp_window()
	if not small:
		var main_after := get_window()
		if main_after.mode == Window.MODE_WINDOWED and main_after.visible and main_window_is_proportional(main_after.size):
			last_main_window_size = main_after.size
			last_main_window_position = main_after.position
	if overlay and model.state.mode == "pet":
		if pet_anchor == null:
			pet_anchor = desktop_foot()
		desk_furniture.sync(not overlay_hidden and win.visible)
	else:
		pet_anchor = null
	if toast.visible:layout_notice()
	applying_window=false;update_passthrough()
	update_audio_mix()
	update_garden_presentation()
	set_hidden_audio(false)
func resize_companion(opening_position: Variant = null) -> void:
	if desktop_view.activity_open():
		apply_mode(opening_position)
		return
	var factor=desktop_view.window_factor();var foot=Vector2(companion_window.position)+desktop_view.foot_position()*factor
	desktop_view.cancel_furniture_drag()
	if is_instance_valid(desktop_view.pet_life):
		desktop_view.pet_life.interrupt()
	if not garden_idle() and not is_instance_valid(desktop_view.pet_life):
		desktop_view.layout_key=""
	apply_mode()
	companion_window.position=Vector2i(foot-desktop_view.foot_position()*desktop_view.window_factor());clamp_window();update_passthrough()
func clamp_window() -> void:
	if companion_window==null:return
	if minimized_to_tray:return
	if desktop_view.dragging:return
	if is_instance_valid(window_drag_handle) and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):return
	var win=current_window();var screen=clampi(win.current_screen,0,DisplayServer.get_screen_count()-1);var area=DisplayServer.screen_get_usable_rect(screen)
	if not area.has_area():return
	if win.mode==Window.MODE_MINIMIZED:return
	if not small_mode():
		var floor_size := main_minimum_extent()
		if win.min_size != floor_size:win.min_size = floor_size
		clamp_main_window_to_screen(win)
		return
	# Keep the arcade resize grip on screen even when opening from a pet near the edge.
	var fits := area.encloses(Rect2i(win.position, win.size)) if small_mode() and (desktop_view.activity_open() or desktop_overlay()) else area.has_point(win.position)
	if arcade_opening_position != win.position or not fits:
		arcade_opening_position = null
		var target=Vector2i(clampi(win.position.x,area.position.x,maxi(area.position.x,area.end.x-win.size.x)),clampi(win.position.y,area.position.y,maxi(area.position.y,area.end.y-win.size.y)))
		if win.position!=target:win.position=target
	if companion_menu.visible:place_companion_menu()
	if manage_open() and manage_window.mode != Window.MODE_MINIMIZED:
		place_manage_window()

func enable_window_drag(handle: Control, show_hint: bool = true) -> void:
	handle.mouse_filter = Control.MOUSE_FILTER_STOP
	# 无头运行时 root window 尺寸为 0，get_global_transform() 不可逆，
	# 设光标形状会刷 "Condition det == 0"，并且拖慢无头测试。
	if DisplayServer.get_name() != "headless":
		handle.mouse_default_cursor_shape = Control.CURSOR_MOVE
	if show_hint:
		handle.tooltip_text = "按住左键拖动窗口"
	handle.gui_input.connect(window_drag_input.bind(handle))
	handle.tree_exiting.connect(func():
		if window_drag_handle == handle:
			window_drag_handle = null)

func window_drag_input(event: InputEvent, handle: Control) -> void:
	var window := handle.get_window()
	if window == companion_window and typing_mode() and not modal_open and is_instance_valid(desktop_view.typing_view):
		if desktop_view.typing_view.head_pointer(event, handle.position, desktop_view.window_factor()):
			handle.accept_event()
			return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		if window == companion_window and typing_mode() and position_locked():
			return
		window_drag_handle = handle
		window_drag_origin = window.position
		window_drag_mouse_offset = DisplayServer.mouse_get_position() - window.position
		handle.accept_event()
		return
	if window_drag_handle != handle:
		return
	if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		# Screen coordinates stay stable while the no-focus window moves underneath the pointer.
		var position := DisplayServer.mouse_get_position() - window_drag_mouse_offset
		if window.position != position:
			if window == companion_menu:
				menu_moved = true
			window.position = position
		handle.accept_event()
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		handle.accept_event()
	elif not event is InputEventMouseMotion:
		return
	window_drag_handle = null
	clamp_window()
	if window == companion_window and window.position != window_drag_origin:
		remember_window()
		request_save()

func update_passthrough() -> void:
	if passthrough_queued:return
	passthrough_queued=true;call_deferred("flush_passthrough")
func restore_companion_visibility() -> void:
	if companion_window==null or not companion_window.visible or companion_window.mode==Window.MODE_MINIMIZED:return
	# Godot 4.7.2's Windows style refresh clears WS_VISIBLE for borderless /
	# no-focus windows. Reapplying BORDERLESS uses SW_SHOWNOACTIVATE and
	# restores the same HWND without stealing keyboard focus or recreating it.
	if OS.get_name()=="Windows" and companion_window.borderless:DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS,true,companion_window.get_window_id())
	if boss_key.ready and companion_window.unfocusable:boss_key.window_command("taskbar", companion_window)
func flush_passthrough() -> void:
	passthrough_queued=false
	if companion_window==null or desktop_view==null:return
	if not small_mode() or not garden_surface_visible() or typing_window_wait_until>0:return
	# Leave the native region intact while the pet moves underneath the pointer.
	if desktop_view.dragging:return
	# Transparent arcade shells use the full client area, including the resize grip.
	# Windows uses this polygon for drawing as well as mouse hit testing.
	# Use the full client during capture so nothing follows the moving prop.
	if desktop_view.furniture_captured() or desktop_view.activity_open() or model.state.settings.compatibility:
		if not companion_window.mouse_passthrough_polygon.is_empty():
			companion_window.mouse_passthrough_polygon=PackedVector2Array()
		return
	var polygon=desktop_view.input_polygon()
	if companion_window.mouse_passthrough_polygon!=polygon:companion_window.mouse_passthrough_polygon=polygon
func on_focus_exited() -> void:
	focused=false
	cancel_aim()
func use_tool_slot(slot: int) -> void:
	var slots: Array = model.state.battle.get("tools",[])
	if slot >= 0 and slot < slots.size():
		if model.uses_grain_skills() and model.state.battle.phase=="prep" and not (modal_open or small_mode() or arcade_hub_open or card_stage or minimized_to_tray or save_failure or store.blocked):
			s4_menu.tool_slot_selected=slot
			s4_menu.tools()
			return
		if slots == ["",""] and model.is_balance_v2() and model.state.battle.level == "G003" and not modal_open and not small_mode():
			if model.state.battle.phase == "battle" and model.state.battle.wave == 0:
				notify("这个槽还没装技能。守住本波后，可补装顺垄豆车。")
			elif model.state.battle.phase == "prep":
				s4_menu.tools()
			return
		begin_aim(slots[slot])

func skill_aim_available(id: String) -> bool:
	var b: Dictionary = model.state.battle
	return not id.is_empty() and model.is_s5() and b.get("phase")=="battle" and id in b.get("tools",[]) and model.tool_open(id) \
		and not (small_mode() or arcade_hub_open or card_stage or modal_open or minimized_to_tray or save_failure or store.blocked) \
		and not (is_instance_valid(editor_layer) and editor_layer.visible) and not is_instance_valid(battle_result_effect)

func begin_aim(id: String) -> void:
	if not skill_aim_available(id): return
	if aim_tool==id:
		cancel_aim()
		return
	var b: Dictionary = model.state.battle
	if not model.active_skill_charges_available():
		notify("主动技能次数用完了，守住本波后恢复 1 次")
		return
	if b.food<model.active_skill_food_cost():
		notify("施放主动技能需要 %d 粮" % model.active_skill_food_cost())
		return
	cancel_aim()
	main_view.cancel_drag()
	aim_tool=id
	aim_battle=b
	main_view.start_skill_aim()
	main_view.refresh()

func skill_aim_active() -> bool:
	return not aim_tool.is_empty() and is_same(aim_battle,model.state.battle) and skill_aim_available(aim_tool)

func cancel_aim() -> void:
	if aim_tool.is_empty(): return
	aim_tool=""
	aim_battle={}
	aim_error=""
	if is_instance_valid(main_view):
		main_view.end_skill_aim()

func aim_click(point: Vector2) -> void:
	if not skill_aim_active(): return
	var selected: Dictionary = main_view.skill_aim_pick(point)
	if selected.is_empty():
		var b: Dictionary = model.state.battle
		aim_error = "筹备粮不足" if b.food < model.active_skill_food_cost() else "本波次数已用完" if not model.active_skill_charges_available() else "附近没有受伤守卫" if aim_tool=="radish_aid" else "这里没有可用目标"
		if model.new_skill_kit() and model.active_skill_ready_to_pay():
			aim_error={"whistle_focus":"点有来客的那条路","radish_decoy":"点路旁空地，每次只留一个稻草人","store_bolt":"点受损的仓库、护筐或菜车","quiet_whistle":"附近没有可拦下的招式","grass_hedge":"附近没有可推回的小怪","bean_bomb":"附近没有能加速的攻击守卫"}.get(aim_tool,aim_error)
			if aim_tool=="store_bolt":
				var goal: Dictionary=model.CampaignSkills.aim_objective(model,point)
				if not goal.is_empty() and goal.hp>=goal.maximum:aim_error="耐久已满，不消耗技能"
		main_view.refresh()
		return
	confirm_aim(point,selected.id)

func confirm_aim(p: Vector2, target: int) -> void:
	if not skill_aim_active(): return
	if model.use_tool(aim_tool,p,target):
		var id=aim_tool
		cancel_aim()
		present_events()
		var clip: String = "" if model.new_skill_kit() else {"whistle_focus":"s5_bean_burst","radish_aid":"aid_pop","bean_bomb":"s5_bean_burst","radish_decoy":"s5_decoy","grass_hedge":"s5_hedge","store_bolt":"aid_pop"}.get(id,"click")
		if commit("",clip) and is_instance_valid(field_guide):
			field_guide.finish_skill_practice(true)
	else:
		aim_error="没有有效目标 · 未扣粮" if model.uses_grain_skills() else "没有有效目标 · 筹备粮与次数未消耗"
		main_view.refresh()
func economy_activity_seconds() -> float:
	return float(model.state.camp.activity.get("economy_ms", 0.0)) / 1000.0

func export_economy_statistics() -> void:
	var path: String = economy_dev.export_report(model.state.profile.coins)
	if path.is_empty():
		notify("经济统计目录无法写入")
	else:
		print("Economy report: ", path)
		notify("经济统计已开始导出")

# If a dialog or another toast interrupts this frame, keep its ID unread.
func dispatch_growth_toast() -> void:
	var item: Dictionary = model.pending_growth_notices([], true)
	if item.is_empty():
		growth_retry_after = Time.get_ticks_msec() + 3000
		return
	notify(item.message)
	if toast.visible and toast.text == item.message:
		growth_toast = item
		growth_toast.frame = Engine.get_process_frames()

func confirm_growth_toast() -> void:
	if growth_toast.is_empty() or Engine.get_process_frames() <= int(growth_toast.frame):
		return
	if toast.is_visible_in_tree() and toast.text == growth_toast.message and toast.size.y > 0:
		if model.take_growth_notices(growth_toast.ids).is_empty():
			growth_retry_after = Time.get_ticks_msec() + 3000
	growth_toast = {}

# Only the notification dispatcher may acknowledge a fully visible, committed result.
# Reading, laying out, expanding, and returning to the sheet are all side-effect free.
func dispatch_result_notices() -> void:
	var b: Dictionary = model.state.battle
	if b.get("phase") != "victory" or b.id not in model.state.profile.settled \
			or not is_instance_valid(content_body) or not is_instance_valid(content_scroll):
		return
	var summary := content_body.get_node_or_null("ResultOpened") as Label
	if summary == null or not summary.is_visible_in_tree() or summary.get_meta("mission_id") != b.id:
		return
	var rows: Array[Label] = [summary]
	var details := content_body.get_node_or_null("ResultDetails") as VBoxContainer
	if details != null and details.is_visible_in_tree():
		for row in details.get_children():
			if row is Label and row.has_meta("notice_ids"):
				rows.append(row)
	var shown: Array = []
	for row in rows:
		if Engine.get_process_frames() > int(row.get_meta("created_frame")) and row.size.y > 0 \
				and row.is_visible_in_tree() and content_scroll.get_global_rect().grow(1).encloses(row.get_global_rect()):
			shown.append_array(row.get_meta("notice_ids"))
	if shown.is_empty() or not shown.any(func(id): return id in model.state.profile.growth_notices):
		return
	# A failed read acknowledgement rolls back the queue, not the already paid battle.
	if model.take_growth_notices(shown).is_empty():
		growth_retry_after = Time.get_ticks_msec() + 3000

func _process(dt: float) -> void:
	if main_view==null:return
	update_garden_presentation()
	advance_wave_outro(dt)
	economy_production_frame = 0.0
	if interface_loader != null or not interface_queue.is_empty():poll_interfaces()
	poll_mode_art()
	if not arcade_cover_requests.is_empty():poll_arcade_covers()
	var input_was_ready := typing_input.ready
	var typing_events := typing_input.poll()
	if input_was_ready and typing_input.failed:
		clear_typing_feedback()
	if typing_window_wait_until > 0 and (typing_input.ready or typing_input.failed or Time.get_ticks_msec() >= typing_window_wait_until):
		apply_mode()
	if not aim_tool.is_empty() and not skill_aim_active():cancel_aim()
	poll_save()
	var bridge_was_ready := boss_key.ready
	var presses := boss_key.poll()
	if not bridge_was_ready and boss_key.ready:
		if companion_window.visible and companion_window.unfocusable:
			boss_key.window_command("taskbar", companion_window)
			if desktop_overlay() and not desk_furniture.windows.is_empty() and not companion_menu.visible:
				boss_key.window_command("raise", companion_window)
	if not is_instance_valid(boss_key_capture) and not typing_keeps_plain_keys():
		for _press in range(presses):
			toggle_boss_key()
	poll_overlay_fullscreen()
	if not applying_window:
		guard_main_geometry(dt)
		guard_arcade_geometry(dt)
		if small_mode() or minimized_to_tray:park_main_window()
		if desktop_overlay() and not minimized_to_tray:
			desk_geometry_wait -= dt
			if desk_geometry_wait <= 0.0:
				desk_geometry_wait = .75
				update_overlay_environment()
				if fullscreen_subscription.begins_with("fullscreen "):
					subscribe_fullscreen()
			if model.state.mode == "pet" and not overlay_hidden:
				desk_furniture.advance(minf(dt, .1))
	var win := current_window()
	var visible := win.visible and win.mode != Window.MODE_MINIMIZED
	visible=visible and not minimized_to_tray
	var native_minimized := DisplayServer.get_name() != "headless" and win.mode == Window.MODE_MINIMIZED
	set_hidden_audio(minimized_to_tray or overlay_hidden or (native_minimized and arcade_audio_kind().is_empty()
		and (not manage_open() or manage_window.mode == Window.MODE_MINIMIZED)))
	update_audio_mix()
	sync_typing_input(typing_mode() and not modal_open and (visible or typing_window_wait_until > 0))
	if typing_listening and visible and typing_input.ready:
		dispatch_typing_events(typing_events)
	audio.current="battle" if not small_mode() and not paused and model.state.battle.phase=="battle" else "garden"
	if not played_ending.is_empty() and not is_same(played_ending, model.state.battle):
		# Replaying a wave reuses the mission ID, but not its visual or musical tail.
		played_ending = {}
		clear_battle_result(true)
		audio.stop_outcome()
	if is_instance_valid(battle_result_effect):audio.current="result"
	if audio.main_story_active and not model.state.battle.is_empty():
		audio.select_campaign_music(model)
	if dt>2:accumulator=0;battle_clock.reset()
	else:
		if economy_dev != null and visible:
			if card_stage and is_instance_valid(card_opening):
				economy_dev.tick("card_pack", dt, 0.0)
			elif typing_mode() and not modal_open:
				economy_dev.tick("typing", dt, 0.0)
		if editor_test_backup.is_empty() and not typing_mode():
			var activity_running: bool = not model.state.camp.activity.is_empty()
			var previous_online := 0.0
			var previous_time := 0.0
			var previous_kind := ""
			if economy_dev != null:
				previous_online = float(model.state.camp.online)
				previous_kind = model.state.camp.activity.get("kind", "")
				previous_time = economy_activity_seconds()
				if model.state.battle.phase == "battle" and not paused and not modal_open and not small_mode() and not arcade_hub_open:
					previous_kind = "campaign/first" if model.state.battle.level not in model.state.profile.cleared else "campaign/replay"
			var harvests: int = model.state.profile.garden_harvests
			var camp: Dictionary = model.state.camp
			var crop_cycle: int = camp.cycle
			var watered: bool = camp.watered
			var paid_before: int = int(camp.activity.get("economy_checkpoint", {}).get("paid", 0)) if activity_running else 0
			if small_mode() or not activity_running:
				model.camp_tick(dt,visible and not modal_open)
			var activity_finished: bool = activity_running and not model.state.camp.activity_result.is_empty()
			if economy_dev != null:
				var production := maxf(0.0, float(model.state.camp.online) - previous_online)
				var seconds := maxf(0.0, economy_activity_seconds() - previous_time)
				economy_production_frame = production
				if previous_kind.begins_with("campaign/"):
					seconds = dt if visible else 0.0
				elif activity_finished:
					seconds = maxf(0.0, float(model.state.camp.activity_result.get("economy_elapsed_ms", 0)) / 1000.0 - previous_time)
				if not visible or modal_open:seconds = 0.0
				elif activity_running and model.camp_goals.Arcade.Slots.is_slot(model.state.camp.activity):
					seconds = dt
				economy_dev.tick(previous_kind, seconds, production)
			if activity_finished or harvests != model.state.profile.garden_harvests or crop_cycle != camp.cycle or watered != camp.watered:
				request_save()
			if activity_finished:
				desktop_view.pending_arcade_coins = maxi(0, int(camp.activity_result.get("coins", 0)) - paid_before)
		var activity_window_open: bool = small_mode() and desktop_view.activity_open()
		var editor_open: bool = is_instance_valid(editor_layer) and editor_layer.visible
		if is_instance_valid(field_guide):field_guide.check_encounter()
		if model.state.battle.phase == "battle" and not (paused or arcade_hub_open or modal_open or activity_window_open or editor_open):
			battle_clock.accumulator = accumulator
			battle_clock.advance(dt, speed, combat_step)
			accumulator = battle_clock.accumulator
	show_resource_changes()
	refresh_timer+=dt;save_timer+=dt;toast_time-=dt;toast.visible=toast_time>0;toast_back.visible=toast.visible
	var growth_ready: bool = visible and not small_mode() and not minimized_to_tray and not arcade_hub_open \
		and not preview and not store.blocked and not save_failure and not model.terminal_payment_pending \
		and not model.state.profile.growth_notices.is_empty() and model.trial_level.is_empty() \
		and main_view.is_visible_in_tree() and not (is_instance_valid(editor_layer) and editor_layer.visible) \
		and not model.state.battle.get("growth_preview", false) and not model.state.battle.get("editor_preview", false) \
		and not model.campaign.sample_entries.has(model.state.battle.get("level", "")) and Time.get_ticks_msec() >= growth_retry_after \
		and editor_test_backup.is_empty() and not is_instance_valid(battle_result_effect)
	if growth_ready and modal_open:
		dispatch_result_notices()
	elif growth_ready and not growth_toast.is_empty():
		confirm_growth_toast()
	var tips: Array=model.state.profile.achievement_tips
	if visible and not is_instance_valid(battle_result_effect) and not typing_mode() and editor_test_backup.is_empty() and toast_time<=0 and (not desktop_view.activity_open() or arcade_achievement_slot()):
		if not interrupted_achievement.is_empty():
			notify(interrupted_achievement)
			interrupted_achievement = ""
		elif not tips.is_empty():
			var id=tips.pop_front()
			for entry in model.Progress.ACHIEVEMENTS:
				if entry[0]==id:notify("成就达成 · "+entry[1]);break
			request_save()
		elif growth_ready and not modal_open and model.state.battle.get("phase") != "battle":
			dispatch_growth_toast()
	window_check_timer+=dt
	if window_check_timer>=1:window_check_timer=0;clamp_window()
	if refresh_timer>=.1:refresh_timer=0;refresh_active_views();update_passthrough();sync_m18_global_flair()
	if visible and not small_mode() and not arcade_hub_open and not card_stage:main_view.sync_actors()
	if wave_outro_battle.is_empty() and (guide_flags.has("new") or field_guide.visible or field_guide.owns_encounter_pause() or field_guide.encounter_blocker.visible or field_guide.wants_mechanic_hint()): field_guide.update_guide(dt)
	if save_timer >= 5:
		save_timer = 0
		# Typing advances no persistent simulation. Mode, settings, selection and
		# position changes save at their own entry points.
		if not typing_mode():
			request_save()
func combat_step() -> bool:
	if model.state.battle.phase!="battle" or (is_instance_valid(field_guide) and field_guide.owns_encounter_pause()):return false
	if not small_mode() and not minimized_to_tray:
		main_view.capture_enemy_distances()
	var previous_wave: int = model.state.battle.wave
	var dispatched_tick: int = model.state.battle.tick
	var previous_spawn: int = model.state.battle.spawn_cursor
	var watch_encounters: bool=is_instance_valid(field_guide) and field_guide.wants_encounter_spawn()
	if watch_encounters:model.combat.spawn_observer=field_guide.encounter_spawn
	model.tick()
	if watch_encounters:model.combat.spawn_observer=Callable()
	dispatch_battle_events(previous_wave, dispatched_tick)
	if is_instance_valid(field_guide):
		if field_guide.try_skill_practice(previous_spawn):return false
		if watch_encounters and field_guide.check_encounter():return false
	if model.state.battle.phase!="battle":
		cancel_aim()
		var terminal: bool = model.state.battle.phase in ["victory", "defeat"]
		if economy_dev != null and model.state.battle.phase == "defeat":
			economy_dev.bucket("campaign").failed_rounds += 1
		if model.state.battle.phase == "victory" and not battle_result_is_available(model.state.battle):
			paused=true
			if model.terminal_payment_pending:
				save_failure = true
				if_storage_error()
			return false
		if model.terminal_payment_pending:
			paused = true
			save_failure = true
			if_storage_error()
			return false
		var present_wave: bool = model.is_s5() and int(model.state.battle.wave) > previous_wave and model.state.battle.phase != "defeat" and can_present_battle_result() and not arcade_hub_open
		if not commit("" if terminal or present_wave else model.state.battle.get("feedback","守住了这一波"), "" if terminal or present_wave else "order"):return false
		if present_wave:
			wave_outro_battle = model.state.battle
			wave_outro_index = int(wave_outro_battle.wave)
			wave_outro_phase = str(wave_outro_battle.phase)
			wave_outro_age = 0.0
			return true
		if not small_mode():
			if model.state.battle.phase=="reward":show_reward()
			elif terminal:play_battle_result()
	return true

func present_events() -> void:
	dispatch_battle_events()

func show_enemy_recovery(event: Dictionary) -> void:
	var target = main_view.nodes.get(event.to)
	if is_instance_valid(target):
		var at: Vector2 = target.position
		var gain := label(main_view.stage, "+%d" % event.amount, at - Vector2(13, 58), 17)
		gain.add_theme_color_override("font_color", Color("e3ffb6"))
		gain.add_theme_color_override("font_outline_color", Color("366439"))
		gain.add_theme_constant_override("outline_size", 4)
		gain.z_index = 8
		fade_node(gain)
		target.flash_recovery()
		audio.sound("heal_blossom", false)
	audio.sound("care", false)

func dispatch_battle_events(wave: int = -1, tick: int = -1) -> void:
	var whistle_has_damage_label := false
	var enemy_recovery := false
	var absorbed_hit := false
	for event in model.events:
		if event.kind=="s5_tide":audio.sound("s5_tide",false)
		elif event.kind=="s5_seal":audio.sound("s5_paper_seal",false)
		elif event.kind=="ember_impact" and not main_view.presentation_hidden():
			audio.sound("s5_hedge",false)
		elif event.kind=="s5_support_cast" and event.effect!="heal" and (not event.has("target_ids") or not event.target_ids.is_empty()):
			audio.sound({"move_up":"root_rustle","attack_down":"bell_chime","frozen":"s5_paper_seal"}[event.effect],false)
		elif event.kind == "s7_mechanic_notice" and event.get("mechanic", "") not in ["cart_hit", "boss_warning", "boss_phase", "boss_interrupt"] and not small_mode():
			notify(event.text)
		if wave >= 0 and not event.has("wave"):
			event["wave"] = wave
		if tick >= 0 and not event.has("tick"):
			event["tick"] = tick
		if event.kind=="s5_tool" and event.get("skill_revision",0)>0 and not main_view.presentation_hidden():
			audio.skill_contact(event.tool)
		main_view.present(event)
		if event.kind == "heal" and event.get("snail", false) and model.is_s5() and not main_view.presentation_hidden():
			show_enemy_recovery(event)
			enemy_recovery = true
		if event.kind == "hit" and event.get("shield_lost",0) > 0 and event.amount == 0 and not main_view.presentation_hidden():
			absorbed_hit = true
			audio.sound("guard",false)
		if event.kind == "s5_tool" and event.get("skill_revision",0)==0 and event.tool == "whistle_focus" and event.get("hp_change", 0) < 0:
			whistle_has_damage_label = true
	if not (small_mode() or arcade_hub_open or minimized_to_tray):
		# Keep all gameplay/feedback receipts. Only the inherited duplicate presentation batch is filtered.
		if main_view.trial_guard_legacy.is_valid():
			model.events=model.events.filter(func(event):return not main_view.trial_guard_legacy.call(event))
		if absorbed_hit:
			model.events = model.events.filter(func(event): return event.kind != "hit" or event.get("shield_lost",0) == 0 or event.amount > 0)
		# S5 has already shown the actual gain. Skip the legacy full-size leaf and beam.
		if enemy_recovery:
			model.events = model.events.filter(func(event): return event.kind != "heal" or not event.get("snail", false))
		# The whistle event draws the actual HP loss. Skip the legacy tool hit number.
		if whistle_has_damage_label:
			model.events = model.events.filter(func(event): return event.kind != "hit" or event.get("from", 0) != -99)
		# The active skill view supplies its own compact soup effect and gain.
		# The inherited large rescue-leaf sprite would otherwise draw on top.
		if model.is_s5():model.events=model.events.filter(func(event):return event.kind!="aid")
		super.present_events()
	model.events=[]

func battle_tween(node: CanvasItem) -> Tween:
	return main_view.battle_tween(node)
func open_modal(title: String, body: String = "") -> Panel:
	reset_modal(root)
	var dim=ColorRect.new();dim.color=Color(.2,.12,.07,.35);dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);modal.add_child(dim)
	active_box=panel(modal,Rect2(80,35,1120,650),Color("fff3db"));active_box.mouse_filter=Control.MOUSE_FILTER_STOP
	label(active_box,title,Vector2(18,12),25)
	if not body.is_empty():var line=label(active_box,body,Vector2(18,56),18);line.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;line.size=Vector2(1084,160)
	get_window().unfocusable=false
	return active_box

func open_content_modal(title: String, dismiss: bool, width: float, fixed_height: float = 0.0, journal: bool = false) -> VBoxContainer:
	reset_modal(root)
	var dim=ColorRect.new()
	dim.color=Color(.2,.12,.07,.35)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	modal.add_child(dim)
	active_box=panel(modal,Rect2(0,0,width,0),Color("fff3db"))
	active_box.mouse_filter=Control.MOUSE_FILTER_STOP
	if journal:
		active_box.set_meta(&"journal_surface", true)
		UiKit.Journal.apply_surface(active_box, "panel_paper")
	if fixed_height > 0.0:
		active_box.custom_minimum_size.y = fixed_height
	content_layout=VBoxContainer.new()
	content_layout.position=Vector2(20,15)
	content_layout.size.x=width-40
	content_layout.add_theme_constant_override("separation",12)
	active_box.add_child(content_layout)
	build_content_heading(title, dismiss, journal)
	content_scroll=ScrollContainer.new()
	content_scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	content_scroll.follow_focus=true
	content_layout.add_child(content_scroll)
	if journal:
		UiKit.Journal.dress_scroll(content_scroll)
		UiKit.Journal.apply_surface(content_scroll, "panel_well")
	content_body=VBoxContainer.new()
	content_body.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	if fixed_height > 0.0:
		content_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content_body.add_theme_constant_override("separation",10)
	content_scroll.add_child(content_body)
	modal_actions=HBoxContainer.new()
	modal_actions.add_theme_constant_override("separation",10)
	content_layout.add_child(modal_actions)
	if dismiss:
		modal_actions.alignment=BoxContainer.ALIGNMENT_END
		var close_button=button(modal_actions,"关闭",Rect2(),back_or_close_modal)
		close_button.custom_minimum_size=Vector2(128,42)
		if journal:
			close_button.theme_type_variation = "JournalSecondary"
	if toast.visible:layout_notice()
	content_body.minimum_size_changed.connect(queue_modal_fit)
	modal_actions.minimum_size_changed.connect(queue_modal_fit)
	queue_modal_fit()
	return content_body

func build_content_heading(title: String, dismiss: bool, journal: bool) -> void:
	if not journal:
		label(content_layout, title, Vector2.ZERO, 25)
		return
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	content_layout.add_child(row)
	var left_pad := Control.new()
	left_pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if dismiss:
		left_pad.custom_minimum_size.x = UiKit.Journal.visible_size("btn_close_normal").x
	row.add_child(left_pad)
	var plaque := PanelContainer.new()
	plaque.custom_minimum_size = Vector2(200, UiKit.Journal.visible_size("plaque_wood").y)
	plaque.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	UiKit.Journal.apply_surface(plaque, "plaque_wood")
	row.add_child(plaque)
	var heading: Label = label(plaque, title, Vector2.ZERO, 20)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	heading.add_theme_font_override("font", UiKit.font(ui_theme.default_font, .45))
	heading.add_theme_color_override("font_color", Color("fff8e6"))
	heading.add_theme_color_override("font_outline_color", Color("6b4120"))
	heading.add_theme_constant_override("outline_size", 2)
	var right_pad := Control.new()
	right_pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(right_pad)
	if dismiss:
		var close := UiKit.Journal.close_button(back_or_close_modal)
		close.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(close)

func fixed_content_height() -> float:
	return active_box.custom_minimum_size.y if is_instance_valid(content_layout) else 0.0

func queue_modal_fit() -> void:
	if modal_fit_queued or not is_instance_valid(content_layout):
		return
	modal_fit_queued = true
	fit_content_modal.call_deferred()

func fit_content_modal() -> void:
	modal_fit_queued = false
	if not is_instance_valid(content_layout):return
	var previous_bounds := active_box.get_rect()
	var chrome := 30.0
	for child in content_layout.get_children():
		if child != content_scroll and child.visible:
			chrome += child.get_combined_minimum_size().y + content_layout.get_theme_constant("separation")
	var scroll_style := content_scroll.get_theme_stylebox("panel")
	var scroll_pad := ceilf(scroll_style.get_minimum_size().y) + 2.0 if scroll_style != null else 0.0
	var fixed_height := fixed_content_height()
	var max_height: float = main_view.board.size.y - 18.0 if center_modal_on_board else 680.0
	var body_height := maxf(44.0, fixed_height - chrome) if fixed_height > 0.0 else minf(content_body.get_combined_minimum_size().y + scroll_pad, maxf(44.0, max_height - chrome))
	var height := chrome + body_height
	content_scroll.custom_minimum_size.y=body_height
	content_layout.size.y=height-30.0
	active_box.size.y=height
	var center := modal.size * .5
	if center_modal_on_board and is_instance_valid(main_view.board):
		var board_center: Vector2 = main_view.board.get_global_rect().get_center()
		center = modal.get_global_transform().affine_inverse() * board_center
	active_box.position=(center-active_box.size*.5).round()
	if toast.visible and active_box.get_rect()!=previous_bounds:
		layout_notice()

func confirm(message: String, action: Callable, cancel: Callable = Callable()) -> void:
	var body=s4_menu.page("确认",false,false,460)
	if cancel.is_valid():
		modal_back = cancel
	s4_menu.info_card(body,"请确认操作",message)
	var row=modal_actions
	var ok_btn: Button = s4_menu.menu_button(row,"确认",func():close_modal();action.call(),"color/check")
	ok_btn.theme_type_variation = "JournalPrimaryAction"
	ok_btn.add_theme_constant_override("icon_max_width", 18)
	var cancel_btn: Button = s4_menu.menu_button(row,"取消",back_or_close_modal,"color/close")
	cancel_btn.add_theme_constant_override("icon_max_width", 18)

func open_companion_menu(title: String, dismiss: bool, height: int, show_quit: bool = false, show_close_button: bool = true) -> VBoxContainer:
	reset_modal(companion_menu)
	menu_width = 548
	compact_menu = false
	menu_height=height
	menu_dismissible=dismiss
	companion_menu.title=title
	if not companion_menu.visible:
		place_companion_menu()
	active_box=Panel.new()
	var surface := StyleBoxFlat.new()
	surface.bg_color=Color("fff9ed")
	active_box.add_theme_stylebox_override("panel",surface)
	modal.add_child(active_box)
	active_box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var margin := MarginContainer.new()
	active_box.add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for edge in ["left","right"]:margin.add_theme_constant_override("margin_"+edge,24)
	for edge in ["top","bottom"]:margin.add_theme_constant_override("margin_"+edge,20)
	var layout := VBoxContainer.new()
	companion_menu_layout=layout
	layout.add_theme_constant_override("separation",12)
	margin.add_child(layout)
	var heading := label(layout,title,Vector2.ZERO,27)
	heading.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	enable_window_drag(heading)
	layout.add_child(UiKit.Journal.rule("rule_dotted"))
	var scroll := ScrollContainer.new()
	companion_menu_scroll=scroll
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
	scroll.follow_focus=true
	layout.add_child(scroll)
	var list := VBoxContainer.new()
	companion_menu_body=list
	list.add_theme_constant_override("separation",10)
	list.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	modal_actions=HBoxContainer.new()
	modal_actions.alignment=BoxContainer.ALIGNMENT_END
	modal_actions.add_theme_constant_override("separation",10)
	layout.add_child(modal_actions)
	if dismiss:
		if show_quit:
			var quit_button := button(modal_actions, "退出游戏", Rect2(), quit_game)
			quit_button.name = "QuitGameButton"
			quit_button.tooltip_text = "保存进度并退出游戏"
			quit_button.custom_minimum_size = Vector2(104, 38) if typing_mode() else Vector2(140, 44)
			quit_button.theme_type_variation = "CompanionMenuButton"
		if show_close_button:
			var close_button := button(modal_actions,"返回游戏",Rect2(),close_modal)
			close_button.custom_minimum_size=Vector2(140,44)
			close_button.theme_type_variation="CompanionMenuButton"
	fit_companion_menu.call_deferred(list)
	return list

func fit_companion_menu(body: VBoxContainer) -> void:
	# Wait for the containers to assign text widths before measuring wrapped labels.
	await get_tree().process_frame
	if not is_instance_valid(body) or body != companion_menu_body:
		return
	var scroll_height := companion_menu_scroll.get_combined_minimum_size().y if is_instance_valid(companion_menu_scroll) else 0.0
	var chrome := companion_menu_layout.get_combined_minimum_size().y - scroll_height + 40
	menu_fitted_height = clampi(ceili(chrome + body.get_combined_minimum_size().y), 170, menu_height)
	place_companion_menu()
	if not companion_menu.visible:
		companion_menu.show()
		companion_menu.grab_focus()
	if toast.visible:
		layout_notice()

## S6 桌宠浮层：一块干净的圆角纸面，尺寸由调用方给定。
## scrollable 只留给二级选择面板；主菜单必须一屏放下，不出现滚动条。
func open_compact_menu(width: int, height: int, scrollable: bool = false, journal: bool = false) -> VBoxContainer:
	reset_modal(companion_menu)
	var inset := 18 if journal else MENU_PANEL_INSET
	menu_width = width + inset * 2
	menu_height = height + inset * 2
	menu_fitted_height = height
	compact_menu = true
	menu_dismissible = true
	companion_menu.title = "桌宠菜单"
	if not companion_menu.visible:
		place_companion_menu()
	active_box = Panel.new()
	active_box.name = "PetMenuSurface"
	active_box.mouse_filter = Control.MOUSE_FILTER_STOP
	var surface := UiKit.paper(Color("fdf6e7"), Color("dcc7a5"), 15, 1, MENU_PANEL_INSET - 3)
	surface.shadow_color = Color(0.30, 0.20, 0.12, 0.18)
	surface.shadow_offset = Vector2(0, 3)
	active_box.add_theme_stylebox_override("panel", surface)
	if journal:
		UiKit.Journal.apply_surface(active_box, "panel_paper")
		active_box.set_meta(&"journal_surface", true)
	modal.add_child(active_box)
	active_box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	active_box.offset_left = inset
	active_box.offset_top = inset
	active_box.offset_right = -inset
	active_box.offset_bottom = -inset
	var margin := MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for edge in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + edge, 14)
	for edge in ["top", "bottom"]:
		margin.add_theme_constant_override("margin_" + edge, 12)
	active_box.add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 0)
	margin.add_child(layout)
	companion_menu_layout = layout
	var list := VBoxContainer.new()
	list.name = "PetMenuBody"
	list.add_theme_constant_override("separation", 8)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if scrollable:
		var scroll := ScrollContainer.new()
		scroll.name = "PetMenuScroll"
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
		scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
		scroll.follow_focus = true
		layout.add_child(scroll)
		scroll.add_child(list)
		if journal:
			UiKit.Journal.dress_scroll(scroll)
		companion_menu_scroll = scroll
	else:
		layout.add_child(list)
		companion_menu_scroll = null
	companion_menu_body = list
	modal_actions = HBoxContainer.new()
	modal_actions.visible = false
	modal_actions.alignment = BoxContainer.ALIGNMENT_END
	modal_actions.add_theme_constant_override("separation", 8)
	layout.add_child(modal_actions)
	if toast.visible:
		layout_notice()
	return list

func fit_compact_menu(body: VBoxContainer, keep_height: bool = false) -> void:
	# 一帧后再量，等容器把换行文本的宽度分配好。
	await get_tree().process_frame
	if not is_instance_valid(body) or body != companion_menu_body:
		return
	if not keep_height:
		menu_height = maxi(96, ceili(body.get_combined_minimum_size().y + 24 + active_box.offset_top - active_box.offset_bottom))
	menu_fitted_height = menu_height
	place_companion_menu()
	if not companion_menu.visible:
		companion_menu.show()
		companion_menu.grab_focus()
	if toast.visible:
		layout_notice()

func place_companion_menu() -> void:
	var screen := companion_menu.current_screen if menu_moved else companion_window.current_screen
	var area := DisplayServer.screen_get_usable_rect(screen)
	if area.size.x<=0 or area.size.y<=0:
		area=Rect2i(0,0,1280,720)
	var owner_scale := arcade_scale_for(companion_window.size,companion_window.content_scale_size) if companion_window.content_scale_size.x > 0 and companion_window.content_scale_size.y > 0 else 1.0
	var scale := DeskSpace.menu_owner_scale(owner_scale,area.size,menu_width)
	var desired_height := mini(menu_fitted_height, menu_height) if menu_fitted_height > 0 else menu_height
	if compact_menu and not is_instance_valid(companion_menu_scroll):
		scale = minf(scale, area.size.y / float(desired_height))
	var logical := Vector2i(mini(menu_width,floori(area.size.x/scale)),mini(desired_height,floori(area.size.y/scale)))
	var extent := Vector2i((Vector2(logical)*scale).floor())
	var location := companion_menu.position
	if not menu_moved:
		var owner := Rect2i(companion_window.position,companion_window.size)
		if compact_menu and owner.intersects(area):
			# If neither side has room at the normal size, preserve the gap by
			# reducing the panel just enough to fit the nearest free side.
			var side_fit := maxi(area.end.x - owner.end.x, owner.position.x - area.position.x) / float(logical.x + 12)
			var vertical_fit := maxi(area.end.y - owner.end.y, owner.position.y - area.position.y) / float(logical.y + 12)
			var available := maxf(side_fit, vertical_fit)
			if available >= .7 and available < scale:
				scale = available
				extent = Vector2i((Vector2(logical) * scale).floor())
		var gap := roundi(12*scale)
		location = Vector2i(owner.end.x+gap,owner.get_center().y-floori(extent.y*.5))
		if location.x+extent.x>area.end.x:
			location.x=owner.position.x-gap-extent.x
			if location.x<area.position.x:
				location.x=owner.get_center().x-floori(extent.x*.5)
				var below := area.end.y-owner.end.y
				var above := owner.position.y-area.position.y
				location.y=owner.end.y+gap if below>=above else owner.position.y-gap-extent.y
	location=location.clamp(area.position,area.end-extent)
	if companion_menu.content_scale_size!=logical:
		companion_menu.content_scale_size=logical
	if companion_menu.size!=extent:companion_menu.size=extent
	if companion_menu.position!=location:companion_menu.position=location
	if toast.visible and companion_menu.visible:
		layout_notice()
		update_passthrough()

func on_menu_input(event: InputEvent) -> void:
	if handle_economy_export(event) or (event is InputEventKey and handle_boss_key(event)):
		companion_menu.set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_ESCAPE:
		if Engine.has_meta("garden_guard_player") and modal_back.is_valid() and (modal.find_child("M19HonorBook",true,false)!=null or modal.find_child("CardDexBook",true,false)!=null):
			companion_menu.set_input_as_handled()
			call_deferred("back_or_close_modal")
		else:
			call_deferred("dismiss_companion_menu")

func dismiss_companion_menu() -> void:
	if companion_menu.visible and menu_dismissible:close_modal()

func dismiss_unfocused_menu() -> void:
	if shop_open():return
	if not companion_menu.has_focus():dismiss_companion_menu()

func reset_modal(host: Node) -> void:
	if manage_open():
		close_manage_center()
	tooltip_style.dismiss()
	if is_instance_valid(main_view): main_view.hide_route_upgrade_hover()
	cancel_aim()
	if not modal_open and notice_priority == 0:
		clear_notice()
	reward_buttons=[]
	clear_modal_contents()
	if host!=companion_menu:companion_menu.hide()
	if modal.get_parent()!=host:modal.reparent(host,false)
	modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	modal_open=true
	sync_typing_input(false)
	modal.show()

# A child page opts in after opening; all other dialogs keep their original close behavior.
func back_or_close_modal() -> void:
	var back := modal_back
	modal_back = Callable()
	if back.is_valid():
		back.call()
	else:
		close_modal()

func clear_modal_contents() -> void:
	# The previous surface can still own a clickable "Skip" at this moment,
	# including when processing is paused. Release it before replacing targets.
	if is_instance_valid(field_guide) and field_guide.visible: field_guide.clear()
	modal_back = Callable()
	interface_request += 1
	clear_battle_result()
	card_opening=null
	if is_instance_valid(boss_key_capture):
		boss_key_capture=null
		boss_key.configure(boss_binding())
	modal_open=false
	settings_return_focus = false
	for child in modal.get_children():
		modal.remove_child(child)
		child.queue_free()
	active_box=null
	center_modal_on_board = false
	content_layout=null;content_scroll=null;content_body=null;modal_actions=null
	companion_menu_layout=null;companion_menu_body=null;companion_menu_scroll=null

func close_modal() -> void:
	if modal==null:return
	var b: Dictionary = model.state.battle
	if b.get("level")=="G002" and b.get("phase")=="prep" and guide_enabled("main") and not guide_seen("recall") and is_instance_valid(modal_actions) and modal_actions.has_node("RecallGuardian"):
		guide_checkpoint("recall")
		main_view.cancel_drag() # The next two-lane cue belongs to the battlefield, not a selected guard.
	var restore_settings_focus := settings_return_focus
	tooltip_style.dismiss()
	clear_modal_contents()
	modal.hide()
	companion_menu.hide()
	if card_stage:
		var source := arcade_source
		card_stage=false
		arcade_source = ""
		apply_mode()
		if source == "hub":
			arcade_hub.enter(model, art, true)
		elif small_mode():
			companion_window.grab_focus()
	if toast.visible:layout_notice()
	update_passthrough()
	if restore_settings_focus and not small_mode() and main_view.is_visible_in_tree():
		var settings := main_view.get_node_or_null("SettingsButton") as Button
		if settings != null:
			settings.grab_focus()

func open_card_cabinet(_entry: Dictionary, _stage: int, source: String) -> void:
	if desktop_view.activity_open():
		return
	card_cabinet_loading = true
	await show_card_pack_shop(source)
	card_cabinet_loading = false

func show_card_pack_shop(source: String = "") -> void:
	var opening_position: Vector2i = current_window().position
	var script: Script = await request_interface(CARD_OPENING)
	if script == null or not await wait_for_feature_art(script.opening_texture_paths()):
		return
	remember_window()
	for badge in resource_badges.get_children():
		resource_badges.remove_child(badge)
		badge.queue_free()
	resource_badges.hide()
	reset_modal(root)
	var items: Array=[]
	var styles: Array = CardCollection.PACKS.keys()
	styles.sort_custom(func(a, b): return CardCollection.pack_price(str(a)) < CardCollection.pack_price(str(b)))
	for style in styles:
		items.append(CardCollection.stand_item(style, model.state.profile.card_pity[style]))
	var opening: Control = script.new()
	opening.reduced_motion=model.state.settings.reduced_motion
	opening.buy_hook=func(style):return purchase_card_pack(style)
	opening.settle_hook=settle_card_pack
	opening.set_coin_balance(model.state.profile.coins)
	opening.set_dex_context(func(): return model.state.profile, art.card_portrait, model.state.settings.large_text, art, mark_card_dex_seen)
	opening.guardian_order = model.guardian_ids_by_food()
	opening.dex_pages_viewed.connect(mark_card_dex_pages_viewed)
	modal.add_child(opening)
	var pending: Dictionary = model.state.profile.get("card_pack_pending", {})
	var opened: bool = opening.open_stand(items) if pending.is_empty() else opening.open_pack(CardCollection.restore_pending(pending, art))
	if not opened:
		opening.free()
		close_modal()
		if not arcade_hub_open:
			s4_menu.play_menu()
		notify("开包暂不可用")
		return
	# 先登记再切窗：apply_mode() 会刷新伙伴窗，晚一步登记会被下一次进台顶掉。
	card_opening=opening
	if guide_enabled("arcade"): guide_mark("arcade")
	if not card_stage:
		pause_for_arcade()
		arcade_source = source
		card_stage=true
		if arcade_hub_open:
			arcade_hub.leave("play_pack")
		apply_mode(opening_position)
		if not get_window().has_focus():get_window().grab_focus()
	active_box=null
	content_layout=null
	content_scroll=null
	content_body=null
	modal_actions=null
	opening.sound_hook=card_pack_sound
	opening.cabinet_sound_hook=audio.cabinet_sound
	desktop_view.add_arcade_toolbar(modal, MAIN_CANVAS.x - 178, 23, 36, [], false)
	opening.dex_requested.connect(mark_card_dex_seen)
	opening.opening_closed.connect(func():
		finish_card_opening.call_deferred(opening))
	opening.replay_requested.connect(func(_style):opening.set_meta("return_to_shop",true))

func mark_card_dex_seen(visible_cells: Array = []) -> void:
	var profile: Dictionary = model.state.profile
	var fresh: Array = profile.card_dex_new
	if bool(Engine.get_meta("garden_guard_player",false)):
		# Opening a cover is not seeing a collectible. Legacy first-actor flags
		# and new exact stars are acknowledged only on a real visible owned tile.
		if visible_cells.is_empty() or preview or not editor_test_backup.is_empty() or store.blocked or save_failure: return
		var key: String = preload("res://scripts/garden_guard/m19/album_marks.gd").KEY
		var had_key := profile.has(key)
		var old: Variant = profile.get(key)
		var old_fresh := fresh.duplicate()
		var changed: bool = preload("res://scripts/garden_guard/m19/album_marks.gd").acknowledge(profile, visible_cells)
		for cell in visible_cells:
			if cell is Dictionary and cell.get("id") is String and cell.get("star") is int and cell.star>=1 and cell.star<=5 and cell.id in fresh:
				if CardCollection.has_cell(profile.card_dex,cell.id,cell.star):
					fresh.erase(cell.id)
					changed=true
		if changed and not flush_save():
			if had_key: profile[key] = old
			else: profile.erase(key)
			fresh.assign(old_fresh)
		return
	if visible_cells.is_empty() and not fresh.is_empty():
		fresh.clear()
		request_save()

func mark_card_dex_pages_viewed(indices: Array[int]) -> void:
	if not editor_test_backup.is_empty():
		return
	var profile: Dictionary = model.state.profile
	var seen: Array = profile.card_dex_completed_seen
	var pages := CardCollection.dex_pages()
	var newly_seen: Array[int] = []
	var reward := 0
	for index in indices:
		if index < 0 or index >= pages.size() or index in seen or index in newly_seen:
			continue
		if CardCollection.page_complete(pages[index], profile.card_dex):
			newly_seen.append(index)
			reward += CardCollection.page_reward() * int(pages[index][0].star)
	if newly_seen.is_empty():
		return
	if not preview and (store.blocked or not flush_save()):
		notify("图鉴奖励尚未保存 · 重新打开图鉴后可重试")
		return
	var before: Dictionary = model.state.duplicate(true)
	var earned: Dictionary = model.Wallet.credit(profile, reward, "card_page", "card_page/"+str(newly_seen))
	if not earned.ok:return
	seen.append_array(newly_seen)
	if not model.commit_economy(before):
		notify("图鉴奖励尚未保存 · 重新打开图鉴后可重试")
		return
	main_view.refresh()
	show_resource_changes()
	if is_instance_valid(card_opening):
		card_opening.show_coin_reward(earned.applied)

func purchase_card_pack(style: String) -> Dictionary:
	var profile: Dictionary = model.state.profile
	if not card_stage or not CardCollection.PACKS.has(style):return {"error":"开包暂不可用"}
	if not profile.get("card_pack_pending", {}).is_empty():return {"error":"请先翻完已购买的卡包"}
	var price := CardCollection.pack_price(style)
	if profile.coins<price:
		model.report_economy_rejection("funds")
		return {"error":"还差 %s 金币" % model.Economy.format(price-profile.coins)}
	if not preview and (store.blocked or save_failure or not flush_save()):return {"error":"存档暂时无法写入，请先处理保存问题"}
	var before: Dictionary = model.state.duplicate(true)
	var serial := int(profile.get("card_pack_counter", 0)) + 1
	var id := "v3_pack_%d" % serial
	if not model.Wallet.spend(profile, price, "card_buy", id, "card_buy", serial).ok:
		return {"error":"购买未完成"}
	profile.card_pack_counter = serial
	var payload := CardCollection.collect(model,art,style,StringName(id))
	profile.card_pack_pending = CardCollection.pending_record(payload)
	if Engine.has_meta("garden_guard_player") and not preview and editor_test_backup.is_empty():
		preload("res://scripts/garden_guard/m19/album_marks.gd").record_purchase(profile, payload)
	if not model.commit_economy(before):
		return {"error":"保存失败，购买已撤销"}
	main_view.refresh()
	show_resource_changes()
	return {"payload":payload}

func settle_card_pack(payload: Resource) -> int:
	var profile: Dictionary = model.state.profile
	var pending: Dictionary = profile.get("card_pack_pending", {})
	if pending.get("id") != String(payload.pack_id) or not card_stage:
		if card_stage and pending.is_empty():model.report_economy_rejection("duplicate")
		return -1
	var before: Dictionary = model.state.duplicate(true)
	var earned: Dictionary = model.Wallet.credit(profile, CardCollection.pending_total(pending),
		"card_return", String(pending.id))
	if not earned.ok:return -1
	profile.erase("card_pack_pending")
	model.update_achievements()
	if not model.commit_economy(before):
		return -1
	main_view.refresh()
	show_resource_changes()
	return earned.applied

func finish_card_opening(opening: Control) -> void:
	if card_opening!=opening:return
	card_opening=null
	if opening.has_meta("return_to_shop"):
		show_card_pack_shop()
		return
	close_modal()
	if not arcade_hub_open:
		s4_menu.play_menu()

func card_pack_sound(alias: String) -> void:
	# Tactile pack/card cues are synthesized by PackAudio via cabinet_sound_hook;
	# only keep non-overlapping results fallback here so mismatched farm SFX never double-trigger.
	if alias == "results":
		audio.sound("s5_cook_done")
func wave_outro_active() -> bool:
	return not wave_outro_battle.is_empty() and is_same(wave_outro_battle,model.state.battle) and int(model.state.battle.wave) == wave_outro_index and str(model.state.battle.phase) == wave_outro_phase

func clear_wave_outro() -> void:
	if is_instance_valid(wave_outro_chip):
		wave_outro_chip.hide()
		wave_outro_chip.queue_free()
		wave_outro_chip = null
	wave_outro_battle = {}
	wave_outro_index = -1
	wave_outro_phase = ""
	wave_outro_age = 0.0

func advance_wave_outro(dt: float) -> void:
	if wave_outro_battle.is_empty():
		return
	if not wave_outro_active() or save_failure or store.blocked or model.terminal_payment_pending:
		clear_wave_outro()
		return
	if arcade_hub_open or not can_present_battle_result():
		return
	# Sleep, minimization or a slow first draw cannot eat an entire cue in one frame.
	wave_outro_age += clampf(dt,0.0,0.10)
	if wave_outro_age < WAVE_TAIL_SECONDS:
		return
	if wave_outro_phase == "victory":
		clear_wave_outro()
		play_battle_result()
		return
	if not is_instance_valid(wave_outro_chip):
		var chip := Label.new()
		wave_outro_chip = chip
		chip.name = "WaveHeldBanner"
		chip.text = "第 %d 波  ·  守住了" % wave_outro_index
		chip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		chip.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		chip.add_theme_color_override("font_color",Color("42592d"))
		chip.add_theme_font_size_override("font_size",23 if model.state.settings.large_text else 20)
		chip.add_theme_stylebox_override("normal",UiKit.paper(Color("fff6dd"),Color("ad9874"),14,2,2))
		chip.z_index = 20
		main_view.board.add_child(chip)
		chip.size = Vector2(238,46) if model.state.settings.large_text else Vector2(216,40)
		chip.position = Vector2(roundf((main_view.board.size.x-chip.size.x)*0.5),20)
		audio.sound("order")
	if wave_outro_age < WAVE_TAIL_SECONDS + WAVE_NOTICE_SECONDS:
		return
	var phase := wave_outro_phase
	clear_wave_outro()
	if phase == "reward":
		show_reward()

func show_reward() -> void:
	if not wave_outro_active():s4_menu.reward()
func battle_result_is_available(battle: Dictionary) -> bool:
	return battle.get("editor_preview", false) or model.campaign.sample_entries.has(battle.level) or battle.id in model.state.profile.settled

func cycle_speed() -> void:
	if guide_enabled("main"): guide_mark("speed")
	super.cycle_speed()

func start_or_resume() -> void:
	if wave_outro_active() or (is_instance_valid(field_guide) and field_guide.owns_encounter_pause()):return
	if modal_open or arcade_hub_open or (small_mode() and desktop_view.activity_open()):return
	if not model.is_s5():super.start_or_resume();return
	var b=model.state.battle
	if b.phase=="goal":
		model.complete_goal()
		if b.phase=="goal":
			notify("请在菜地对已成熟的订单作物点击「交货」" if b.get("mechanics", {}).has("orders") else "请收获成熟作物（当前阶段作物不再继续生长）")
		elif commit("", ""):
			play_battle_result()
		return
	if b.phase=="reward":show_reward();return
	if b.phase in ["victory","defeat"]:
		if b.phase == "victory" and not battle_result_is_available(b) and not model.settle():
			return
		show_result()
		return
	if b.phase=="prep":
		if model.CounterRaid.awaiting(b):
			notify("萝卜队正沿路反攻，马上回来" if b.has("counterraid_order") else "先选一座窝，派萝卜队反攻")
			return
		if not model.start_wave():notify_battle_failure("先在草垫上放置至少一位能攻击的伙伴，再开始守护");return
		var active_lanes := {}
		var boss_wave := false
		for spawn in model.wave_queue():
			active_lanes[spawn.lane]=true
			boss_wave = boss_wave or spawn.get("boss", false)
			if spawn.enemy in model.rules.enemy_families_added and not spawn.enemy in model.state.settings.seen_enemies:model.state.settings.seen_enemies.append(spawn.enemy)
		# At 3× the opening banner would cover the first boss warning in the command dock.
		paused=false;accumulator=0
		var explain: bool = guide_enabled("main") and b.level == "G001" and b.wave == 0 and not guide_seen("M04") and "G001" not in model.state.profile.cleared
		var offer_speed: bool = guide_enabled("main") and b.level == "G001" and "G001" not in model.state.profile.cleared and not guide_seen("speed") and (not is_instance_valid(field_guide) or not field_guide.collapsed.has("speed")) and model.state.settings.main_speed_index == 0
		if commit("" if boss_wave or explain or offer_speed else "第%d波开始 · %d路来客" % [b.wave+1,active_lanes.size()],"night") and guide_enabled("main"):
			field_guide.started(explain, offer_speed)
	elif b.phase=="battle":
		cancel_aim()
		if is_instance_valid(field_guide) and field_guide.owns_skill_pause():
			field_guide.finish_skill_practice(false)
		else: paused=not paused;accumulator=0;commit()

# Track the live terminal snapshot, not a permanent mission ID: a wave retry can reuse its ID.
func play_battle_result() -> void:
	if wave_outro_active():return
	var battle: Dictionary = model.state.battle
	if not can_present_battle_result() or is_instance_valid(battle_result_effect) or battle.phase not in ["victory", "defeat"]:
		return
	if model.terminal_payment_pending or (not preview and (save_failure or store.blocked)):
		return
	var won: bool = battle.phase == "victory"
	if won and not battle_result_is_available(battle):
		return
	if is_same(played_ending, battle):
		return
	played_ending = battle
	cancel_aim()
	main_view.cancel_drag()
	clear_notice()
	resource_badges.hide()
	dismiss_resource_floats()
	var effect := BattleResultEffect.new()
	battle_result_effect = effect
	effect.name = "BattleResultEffect"
	root.add_child(effect)
	var guards := PackedVector2Array()
	if won:
		for guardian in battle.guardians:
			if guardian.hp > 0:
				guards.append(main_view.board.position + model.pad_position(guardian.pad) - Vector2(0, 25))
	var detail := outcome_caption(battle, won)
	effect.play(won, detail, main_view.board.get_rect(), outcome_targets(battle, won), guards,
			model.state.settings.reduced_motion, model.state.settings.large_text,
			"" if won else ResultSummary.field_evidence(battle), ResultSummary.field_tips(model, battle))
	effect.finished.connect(finish_battle_result.bind(battle, battle.phase, effect), CONNECT_ONE_SHOT)
	audio.current = "result"
	audio.battle_outcome(won)

func outcome_caption(b: Dictionary, won: bool) -> String:
	if not won:
		return defeat_reason(b)
	if b.get("mechanics", {}).has("orders"):
		return "订单已交齐"
	match b.get("goal", {}).get("kind", ""):
		"dual": return "两只粮筐都守住了"
		"escort": return "运菜车顺利抵达"
		"harvest": return "收获目标达成"
	return "守住全部 %d 波" % model.level().waves.size()

func outcome_targets(b: Dictionary, won: bool) -> PackedVector2Array:
	var points := PackedVector2Array()
	var goal: Dictionary = b.get("goal", {})
	var cause: String = goal.get("result", "")
	var origin: Vector2 = main_view.board.position
	if not won and cause in ["failed_harvest", "failed_orders"]:
		# Missing cargo is global to the order, not the fault of an arbitrary first plot.
		return points
	if not won and cause == "cart_lost":
		var cart: Dictionary = goal.get("cart", {})
		if cart.has("distance") and cart.get("hp", -1) == 0:
			points.append(main_view.defeat_focus())
	elif cause == "basket_lost" or (won and goal.get("kind") == "dual"):
		var hp: Array = goal.get("hp", [])
		if hp.size() == 2 and b.get("route", {}).get("paths", []).size() >= 2:
			for lane in 2:
				if won or hp[lane] == 0:
					points.append(main_view.basket_focus(lane))
	elif won or (b.get("hp", -1) == 0 and goal.get("kind") != "dual"):
		var home: Rect2 = main_view.active_granary_layout().visible_rect
		points.append(origin + home.get_center())
	return points

func can_present_battle_result() -> bool:
	return not (small_mode() or minimized_to_tray or modal_open) and get_window().mode != Window.MODE_MINIMIZED and main_view.is_visible_in_tree()

func clear_battle_result(allow_tail := false) -> void:
	if not is_instance_valid(battle_result_effect):
		return
	if not allow_tail:
		audio.stop_outcome(battle_result_effect.skipped)
	battle_result_effect.set_process(false)
	battle_result_effect.hide()
	battle_result_effect.queue_free()
	battle_result_effect = null

func finish_battle_result(battle: Dictionary, phase: String, source: Control) -> void:
	if not is_instance_valid(source) or source != battle_result_effect:
		return
	var same: bool = is_same(battle, model.state.battle) and battle.phase == phase
	clear_battle_result(same and not battle_result_effect.skipped)
	if same and can_present_battle_result():
		show_result()

func defeat_reason(battle: Dictionary) -> String:
	return ResultSummary.failure(model, battle).title

func result_coins(battle: Dictionary) -> int:
	var original: int = battle.get("coins_earned", model.Progress.CLEAR_COINS if model.state.profile.last_coin_mission == battle.id else 0)
	return original if battle.get("economy_version") == model.Economy.VERSION else original * int(model.Economy.config().legacy_multiplier)

func show_result() -> void:
	if wave_outro_active():return
	var battle: Dictionary = model.state.battle
	if battle.get("phase") not in ["victory", "defeat"]:
		return
	if not preview and (save_failure or store.blocked or model.terminal_payment_pending):
		show_storage_problem()
		return
	var won: bool = battle.phase == "victory"
	if won and not battle_result_is_available(battle):
		return
	# Also retire any already-spawned float when reopening from growth or a briefing.
	if not small_mode():
		dismiss_resource_floats()
	var body: VBoxContainer = s4_menu.page("守护胜利" if won else "守护未完成", false, false, 670, true)
	center_modal_on_board = true
	modal_actions.alignment = BoxContainer.ALIGNMENT_END
	# Decode the checkpoint once for this sheet. The action validates it again.
	var retry_number: int = 0 if won else model.retry_wave_number()
	build_battle_result_content(body, battle, won, retry_number)
	build_battle_result_actions(won, retry_number)

func build_battle_result_content(body: VBoxContainer, b: Dictionary, won: bool, retry_number: int) -> void:
	var report: Dictionary = b.get("report", {})
	var failure := {} if won else ResultSummary.failure(model, b, s4_menu.report_loss(report))
	var formal: bool = model.campaign.positions.has(b.level) and not b.get("editor_preview", false) \
		and not b.get("growth_preview", false) and model.trial_level.is_empty()
	# Only victories have a payout. A historical defeat may still contain its old receipt.
	var paid: bool = won and b.id in model.state.profile.settled
	var funds: Dictionary = ResultSummary.funds(model, b, result_coins(b)) if paid else {}
	var heading: String = funds.amount if won and paid else ("守护成功" if won else failure.title)
	var card: VBoxContainer = s4_menu.info_card(body, heading, "", UiKit.Journal.texture("color/trophy" if won else "color/warning"),
		Color("fff8dc") if won else Color("fff1e6"), 9, UiKit.INK_SOFT, "panel_paper_stitch")
	card.name = "ResultSummary"
	var headline: Label = card.get_child(0).get_child(-1)
	headline.add_theme_font_override("font", UiKit.font(ui_theme.default_font, .55))
	headline.add_theme_color_override("font_color", UiKit.COIN_INK if won else Color("89352a"))
	if paid:
		var balance := Label.new()
		balance.text = funds.balance
		balance.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		balance.add_theme_font_size_override("font_size", 16 + (2 if model.state.settings.large_text else 0))
		balance.add_theme_color_override("font_color", UiKit.COIN_INK)
		card.get_child(0).add_child(balance)
		if not funds.parts.is_empty():
			s4_menu.text(card, funds.parts, 15).add_theme_color_override("font_color", UiKit.COIN_INK)
	if not won and not failure.fact.is_empty():
		s4_menu.text(card, failure.fact, 17).name = "ResultObservation"
	s4_menu.text(card, ResultSummary.stats(model, b), 15).add_theme_color_override("font_color", UiKit.INK_SOFT)
	if not won and not failure.tip.is_empty():
		var tip: Label = s4_menu.text(body, failure.tip, 17)
		tip.name = "ResultAdvice"
		tip.add_theme_color_override("font_color", UiKit.LEAF_DARK)
	var opened: Array[Dictionary] = []
	if won and paid and formal:
		opened = ResultSummary.Goals.opened_items(model, b)
		if not opened.is_empty():
			var first: String = "这次开放    " + ResultSummary.opening(opened[0])
			if opened.size() > 1:
				first += "（另有 %d 项）" % (opened.size() - 1)
			var unlocked: Label = s4_menu.text(body, first, 16)
			unlocked.name = "ResultOpened"
			unlocked.add_theme_color_override("font_color", UiKit.LEAF_DARK)
			# Reading the row is not an acknowledgement. Dispatch only after a visible frame.
			unlocked.set_meta("notice_ids", opened[0].notice_ids)
			unlocked.set_meta("mission_id", b.id)
			unlocked.set_meta("created_frame", Engine.get_process_frames())
		var next := ResultSummary.next_line(model)
		if not next.is_empty():
			s4_menu.text(body, "接下来       " + next, 16).name = "ResultUpcoming"
	var feedback: String = b.get("feedback", "")
	if retry_number > 0:
		var boundary := "第 %d 波结束时" % (retry_number - 1) if retry_number > 1 else "首次布阵前"
		var hint := "重打会回到%s的准备状态，不会自动开波；选择「结束本局」后就无法再重打本波。" % boundary
		s4_menu.text(body, hint, 15).name = "ResultRetryHint"
	# feedback describes the last completed wave, not the wave that just failed.
	if won and not feedback.is_empty():
		s4_menu.text(body, feedback, 15).add_theme_color_override("font_color", UiKit.INK_SOFT)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	body.add_child(row)
	var fold: Button = s4_menu.menu_button(row, "本局详情", toggle_result_details)
	fold.name = "ResultDetailToggle"
	fold.accessibility_name = "展开本局详情"
	if won and formal:
		result_growth_button(row)
	var details := VBoxContainer.new()
	details.name = "ResultDetails"
	details.set_meta("opened", opened)
	details.hide()
	body.add_child(details)

func toggle_result_details() -> void:
	var details := content_body.get_node("ResultDetails") as VBoxContainer
	var trigger := content_body.find_child("ResultDetailToggle", true, false) as Button
	if details.get_child_count() == 0:
		var b: Dictionary = model.state.battle
		for item in details.get_meta("opened"):
			var detail := ResultSummary.opening(item)
			if not item.effect.is_empty():
				detail += "  ·  " + str(item.effect)
			var row: Label = s4_menu.text(details, detail, 15)
			row.set_meta("notice_ids", item.notice_ids)
			row.set_meta("created_frame", Engine.get_process_frames())
		s4_menu.report_body(details, b.get("report", {}), b.get("goal", {}), b)
	details.visible = not details.visible
	trigger.text = "收起详情" if details.visible else "本局详情"
	trigger.tooltip_text = trigger.text
	trigger.accessibility_name = "收起本局详情" if details.visible else "展开本局详情"
	modal_back = toggle_result_details if details.visible else Callable()
	trigger.grab_focus()
	queue_modal_fit()

func result_growth_button(row: Container) -> void:
	var growth: Button = s4_menu.menu_button(row, "查看成长", func():
		var expanded: bool = content_body.get_node("ResultDetails").visible
		s4_menu.talents(return_to_result.bind(model.state.battle, expanded), "返回结算"))
	growth.name = "ResultGrowth"

func return_to_result(battle: Dictionary, expanded: bool, source: String = "ResultGrowth") -> void:
	if not is_same(model.state.battle, battle) or battle.phase not in ["victory", "defeat"]:
		return
	show_result()
	if not is_instance_valid(content_body) or not content_body.has_node("ResultDetails"):
		return
	if expanded:
		toggle_result_details()
	var origin := active_box.find_child(source, true, false) as Button
	if origin != null:
		focus_result_action.call_deferred(origin)

func build_battle_result_actions(won: bool, retry_number: int) -> void:
	var primary: Button
	if won:
		var next := next_level_id()
		var replay: Button = s4_menu.menu_button(modal_actions, "重新挑战", _restart_from_result)
		replay.name = "ResultRestart"
		s4_menu.menu_button(modal_actions, "返回选关", show_levels).name = "ResultLevels"
		if not next.is_empty():
			primary = s4_menu.menu_button(modal_actions, "下一关", mission_prompt.bind(next))
			primary.name = "ResultContinue"
		else:
			primary = s4_menu.menu_button(modal_actions, "返回战场", close_modal)
	else:
		var pending: bool = model.defeat_pending()
		var finish: Button = s4_menu.menu_button(modal_actions, "结束本局" if pending else "返回选关", _finish_defeat)
		finish.name = "ResultFinish"
		if pending:
			finish.tooltip_text = "保存战报并返回选关" + ("，之后无法重打本波" if retry_number > 0 else "")
		result_growth_button(modal_actions)
		primary = s4_menu.menu_button(modal_actions, "重新开始本关", _restart_from_result)
		primary.name = "ResultRestart"
		primary.tooltip_text = "放弃本关当前进度，从第 1 波重新布阵（点击后会再次确认）。"
		if retry_number > 0:
			primary = s4_menu.menu_button(modal_actions, "重打第 %d 波" % retry_number, _retry_failed_wave)
			primary.name = "ResultRetryWave"
			primary.tooltip_text = "回到本波开战前的守卫、筹备粮和目标状态，准备好后再开波"
	primary.theme_type_variation = "JournalPrimaryAction"
	focus_result_action.call_deferred(primary)

func focus_result_action(button: Button) -> void:
	if is_instance_valid(button) and button.is_inside_tree() and button.is_visible_in_tree():
		button.grab_focus()

func _restart_from_result() -> void:
	var expanded: bool = content_body.get_node("ResultDetails").visible
	confirm_restart(return_to_result.bind(model.state.battle, expanded, "ResultRestart"))

func campaign_change_needs_confirmation() -> bool:
	var b: Dictionary = model.state.battle
	if b.phase in ["victory", "defeat"]:
		return model.defeat_pending()
	return b.phase != "prep" or b.wave > 0 or b.get("started", false) or b.get("assist_used", false) \
		or not b.guardians.is_empty() or not b.get("facilities", []).is_empty() or b.get("harvest_count", 0) > 0 \
		or not b.get("goal", {}).get("shipped", {}).is_empty()

func confirm_restart(back: Callable = Callable()) -> void:
	if is_instance_valid(battle_result_effect):
		return
	var cancel := func():
		close_modal()
		focus_result_action(main_view.restart_button)
	var b: Dictionary = model.state.battle
	var prefix := ""
	if model.Balance.upgrades_boss_block(b):
		prefix = "重开后将使用新版首领破阵规则。\n"
	confirm_campaign_change("重新开始本关？", retry_current_mission, back if back.is_valid() else cancel, prefix, true)

func confirm_campaign_change(title: String, action: Callable, back: Callable, prefix: String = "", primary_confirm: bool = false) -> void:
	var b: Dictionary = model.state.battle
	var message := prefix + "确认后将清空本关布阵与波次进度，从第 1 波重新开始（全局成长不受影响）。"
	if model.defeat_pending():
		message += "\n本局失败会记入战报，之后不能再重打这一波。"
	if b.get("assist_used", false):
		message += "\n已用补给不退还。"
	var body: VBoxContainer = s4_menu.page(title, false, false, 528, true)
	modal_back = back
	s4_menu.info_card(body, "确认后重新布阵", message, UiKit.Journal.texture("color/warning"), Color("fff1e6"))
	var yes: Button = s4_menu.menu_button(modal_actions, "确认", action)
	yes.name = "RestartConfirm"
	var no: Button = s4_menu.menu_button(modal_actions, "取消", back_or_close_modal)
	no.name = "RestartCancel"
	if primary_confirm:
		modal_actions.move_child(yes, -1)
		yes.theme_type_variation = "JournalPrimaryAction"
		no.theme_type_variation = "JournalSecondary"
	else:
		no.theme_type_variation = "JournalPrimaryAction"
	focus_result_action.call_deferred(yes if primary_confirm else no)

func _finish_defeat() -> void:
	if model.state.battle.phase != "defeat":
		return
	if model.defeat_pending() and not model.finish_defeat():
		notify(model.last_error if not model.last_error.is_empty() else "战报保存失败，可重试")
		return
	show_levels()

func _retry_failed_wave() -> void:
	var wave: int = model.retry_wave_number()
	if wave <= 0:
		return
	if not model.retry_wave():
		notify(model.last_error if not model.last_error.is_empty() else "未能恢复波次，请重试")
		return
	_return_to_deployment("重打第 %d 波 · 准备好再开始守护" % wave)

func retry_current_mission() -> void:
	if not model.restart_campaign():
		notify(model.last_error if not model.last_error.is_empty() else "当前关卡无法重玩")
		return
	_return_to_deployment("第 1 波 · 重新布阵")

func _return_to_deployment(message: String) -> void:
	# The model has durably committed the transition. Rebind UI only after success.
	close_modal()
	paused = false
	accumulator = 0.0
	battle_clock.reset()
	cancel_aim()
	main_view.cancel_drag()
	dismiss_resource_floats()
	main_view.rebuild()
	show_resource_changes()
	update_audio_mix()
	if model.state.battle.phase == "reward":
		show_reward()
	else:
		notify(message)

func new_mission(assist: bool, level_id: String = "") -> void:
	if level_id.is_empty():level_id=model.state.battle.level
	# Regular entry never consumes an unsubmitted advanced-menu draft.
	_enter_mission(assist, level_id, "", false)

func start_configured_mission(assist: bool, level_id: String, modifier: String, elite: bool) -> void:
	# Advanced departures can replace the same level as well as a different one.
	if campaign_change_needs_confirmation():
		var scroll: int = content_scroll.scroll_vertical if is_instance_valid(content_scroll) else 0
		var back := func():
			s4_menu.mission(level_id, scroll)
			focus_result_action.call_deferred(modal_actions.get_child(1 if assist else 0))
		confirm_campaign_change("确认重新出征？", _enter_mission.bind(assist, level_id, modifier, elite), back, "", level_id != model.state.battle.level)
		return
	_enter_mission(assist, level_id, modifier, elite)

func _enter_mission(assist: bool, level_id: String, modifier: String, elite: bool) -> void:
	var pending: bool = model.defeat_pending()
	var ok: bool = model.replace_campaign(level_id, assist, modifier, elite) if pending \
		else model.start_mission(assist, level_id, modifier, elite)
	if not ok:
		notify(model.last_error if not model.last_error.is_empty() else "关卡或补给条件不满足")
		return
	paused=false
	accumulator=0
	battle_clock.reset()
	close_modal()
	main_view.cancel_drag()
	main_view.rebuild()
	apply_mode()
	if pending:
		show_resource_changes()
		update_audio_mix()
		notify("收获成熟萝卜，再选择伙伴和草垫布阵")
	else:
		commit("收获成熟萝卜，再选择伙伴和草垫布阵")

func hide_desktop() -> void:
	if small_mode() and companion_menu.visible:
		close_modal()
	minimize_window(current_window())
func add_window_size_control(body: VBoxContainer) -> void:
	build_window_size_control(body, model.state.mode)

func build_window_size_control(body: Container, mode: String, title_size: int = 18, journal: bool = false) -> void:
	var title: String = {"main":"主线大小","garden":"小院大小","pet":"桌宠大小","typing":"打字模式大小"}[mode]
	var value_label: Label = s4_menu.text(body, title, title_size)
	# 这是一行固定短句；自动换行会让窄面板按最小宽度算成多行高。
	value_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	value_label.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	var slider := HSlider.new()
	slider.name = mode+"_scale_slider"
	slider.accessibility_name = title
	slider.min_value = .75 if mode in ["main","garden"] else .5
	var mode_canvas: Vector2i = Vector2i(480,300) if mode=="garden" else desktop_view.TypingView.CANVAS if mode=="typing" else desktop_view.PetLife.CANVAS
	if mode=="typing" and is_instance_valid(desktop_view.typing_view):mode_canvas=desktop_view.typing_view.canvas
	var work := DisplayServer.screen_get_usable_rect(current_window().current_screen).size
	slider.max_value = main_window_scale(main_window_limit()) if mode=="main" else minf(16.0,arcade_scale_for(work,mode_canvas)) if work.x>0 and work.y>0 else 4.0
	slider.step = .05
	var current_extent: Vector2i = get_window().size if get_window().mode==Window.MODE_WINDOWED else main_size
	slider.set_value_no_signal(main_window_scale(current_extent) if mode=="main" else companion_scale(mode))
	value_label.text = title+" · %d%%" % roundi(slider.value*100)
	slider.custom_minimum_size.y = 32
	if small_mode():slider.theme_type_variation="CompanionMenuSlider"
	if journal:
		UiKit.Journal.dress_slider(slider)
	body.add_child(slider)
	var apply_size := func():
		if not is_instance_valid(slider) or not slider.is_inside_tree() or model.state.mode!=mode:return
		if mode=="main":set_main_window_scale(slider.value)
		else:set_companion_scale(mode,slider.value)
	# Resizing can move the control under the pointer. Apply the final value on release.
	var drag := {"active": false}
	slider.drag_started.connect(func():drag.active=true)
	slider.value_changed.connect(func(value):
		value_label.text=title+" · %d%%" % roundi(value*100)
		var apply_if_idle := func():
			if not drag.active:apply_size.call()
		apply_if_idle.call_deferred())
	slider.drag_ended.connect(func(changed):
		drag.active=false
		if changed:apply_size.call_deferred())
func settings_toggle(parent: Container, title: String, key: String, description: String, icon: String = "", tile: String = "", show_rule: bool = true) -> void:
	var card: Container
	if icon.is_empty():
		card = s4_menu.info_card(parent, title, description)
	else:
		card = UiKit.Journal.settings_row(parent, title, description, icon, tile, false, show_rule)
	var check=CheckBox.new()
	check.name="Setting_"+key
	check.text="已开启" if model.state.settings[key] else "已关闭"
	check.button_pressed=model.state.settings[key]
	check.custom_minimum_size.y=36
	if small_mode():check.theme_type_variation="CompanionMenuCheck"
	check.accessibility_name = title
	if not icon.is_empty():
		UiKit.Journal.dress_toggle(check)
		check.accessibility_description = description
	card.add_child(check)
	check.toggled.connect(func(on):
		check.text="已开启" if on else "已关闭"
		if key == "global_mute" or key in WINDOW_MUTE_KEYS.values():
			set_audio_mute(key, on)
			notify("设置已更新")
			return
		model.state.settings[key]=on
		if key=="tutorial" and not on: field_guide.clear()
		commit("设置已更新")
		if key=="large_text":
			var scroll: ScrollContainer=companion_menu_scroll if small_mode() else content_scroll
			var offset=scroll.scroll_vertical
			refresh_text_size()
			open_settings(offset, check.name)
		elif key in ["topmost","compatibility"]:
			if is_instance_valid(manage_window):manage_window.always_on_top=model.state.settings.topmost
			apply_mode())

func open_settings(scroll_offset: int = 0, focus_name: StringName = &"") -> void:
	var journal := not small_mode()
	var body: VBoxContainer = s4_menu.page("设置", false, true, 880 if journal else 800, journal)
	settings_return_focus = journal
	build_settings_content(body, journal)
	var scroll: ScrollContainer = companion_menu_scroll if small_mode() else content_scroll
	if focus_name != &"" or scroll_offset > 0:
		restore_settings_position.call_deferred(body, scroll, scroll_offset, focus_name)

func restore_settings_position(body: Control, scroll: ScrollContainer, offset: int, focus_name: StringName) -> void:
	await get_tree().process_frame
	if not is_instance_valid(body) or not body.is_inside_tree():
		return
	var target := body.find_child(focus_name, true, false) as Control if focus_name != &"" else null
	if target != null:
		target.grab_focus()
	scroll.scroll_vertical = offset

func apply_boss_key_skin(control: Button, recording: bool) -> void:
	if control.theme_type_variation != &"JournalKeycap":
		return
	for state in ["normal", "hover", "pressed", "hover_pressed"]:
		UiKit.Journal.apply_surface(control, "keycap_recording" if recording else "keycap", state)

func build_settings_content(body: VBoxContainer, journal: bool) -> void:
	const SHORTCUT_HELP := "随时一键收起或恢复游戏窗口"
	if not journal:
		var shortcut: Container = s4_menu.info_card(body, "老板键", SHORTCUT_HELP, UiKit.Journal.texture("color/settings"), Menus5.FEATURE_TINT)
		var hotkey=Button.new()
		hotkey.name="BossKey"
		hotkey.text="老板键 · "+BossKey.label(boss_binding())
		hotkey.custom_minimum_size.y=48
		hotkey.add_theme_font_size_override("font_size",24 if model.state.settings.large_text else 22)
		hotkey.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		hotkey.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		hotkey.theme_type_variation="CompanionMenuButton"
		shortcut.add_child(hotkey)
		hotkey.pressed.connect(func():
			boss_key_capture=hotkey
			boss_key.command("0 0")
			boss_key_capture.text="按下新快捷键 · Esc 取消"
			boss_key_capture.grab_focus())
		s4_menu.choice(shortcut,"恢复默认 · "+BossKey.label(BossKey.DEFAULT),func():
			model.state.settings.boss_key=BossKey.DEFAULT.duplicate()
			boss_key.configure(boss_binding())
			commit()
			open_settings())
		var windows=s4_menu.card_section(body,"显示与窗口")
		var sizes: Container = s4_menu.info_card(windows, "窗口大小", "")
		build_window_size_control(sizes, model.state.mode, 18, false)
		s4_menu.choice(sizes,"恢复默认大小",func():
			var mode: String = model.state.mode
			reset_window_size(mode)
			open_settings())
		var display: Container = s4_menu.card_grid(windows, 2)
		settings_toggle(display,"大字号","large_text","放大界面文字，长内容可滚动查看。")
		settings_toggle(display,"小窗置顶","topmost","让小院与桌宠窗口保持在其他窗口上方。")
		settings_toggle(display,"窗口防闪烁底板","compatibility","当透明窗口显示异常时，开启防闪烁底板。")
		var audio_settings=s4_menu.card_section(body,"声音")
		var scope: String = model.state.mode
		var title: String = {"main": "主线音量", "garden": "小院音量", "pet": "桌宠音量", "typing": "打字模式音量"}.get(scope, "音量")
		var sound: Container = s4_menu.info_card(audio_settings, title, "")
		var volume_label=s4_menu.text(sound,"")
		var volume=HSlider.new()
		volume.name="VolumeSlider"
		volume.custom_minimum_size=Vector2(200,32)
		sound.add_child(volume)
		bind_volume_slider(volume, volume_label, scope, "音量")
		volume.theme_type_variation="CompanionMenuSlider"
		if WINDOW_MUTE_KEYS.has(scope):
			settings_toggle(audio_settings,"静音",WINDOW_MUTE_KEYS[scope],"关闭当前模式的声音。")
		preload("res://scripts/garden_guard/audio_terms.gd").settings_link(audio_settings)
		var assist: VBoxContainer = s4_menu.card_section(body, "辅助与引导")
		var options: Container = s4_menu.card_grid(assist, 2)
		for entry in [
			["减少动作","reduced_motion","减少装饰动画与界面动效。"],
			["轻松模式","easy_play","新开小游戏时启用更宽松的辅助规则。"],
			["新规则引导","tutorial","遇到新机制时弹出操作提示。"],
		]:settings_toggle(options,entry[0],entry[1],entry[2])
		var management=s4_menu.card_section(body,"帮助与游戏管理")
		var help=s4_menu.info_card(management,"操作说明与工具","")
		s4_menu.choice(help,"重看新手引导",s4_menu.guide)
		var session=s4_menu.info_card(management,"窗口与退出","最小化后可从任务栏恢复，按老板键可一键收进系统托盘。")
		s4_menu.choice(session,"最小化到任务栏",func():hide_desktop.call_deferred())
		s4_menu.choice(session,"退出并保存",quit_game)
		return

	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 16)
	columns.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(columns)
	var left_col := VBoxContainer.new()
	left_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_col.add_theme_constant_override("separation", 8)
	columns.add_child(left_col)
	var right_col := VBoxContainer.new()
	right_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_col.add_theme_constant_override("separation", 8)
	columns.add_child(right_col)

	var windows: VBoxContainer = s4_menu.card_section(left_col, "显示与窗口")
	var windows_card := UiKit.Journal.card_panel(windows, 12, 6)
	var sizes: Container = UiKit.Journal.settings_row(windows_card, "窗口大小", "默认 125%，拖动后松手生效", "mono/window", "tile_sky", true)
	var size_holder := VBoxContainer.new()
	size_holder.add_theme_constant_override("separation", 0)
	sizes.add_child(size_holder)
	build_window_size_control(size_holder, model.state.mode, 15, true)
	var size_label: Label = size_holder.get_child(0)
	var size_slider: HSlider = size_holder.get_child(1)
	size_holder.remove_child(size_label)
	size_holder.remove_child(size_slider)
	var size_inline := HBoxContainer.new()
	size_inline.add_theme_constant_override("separation", 8)
	size_holder.add_child(size_inline)
	size_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_inline.add_child(size_slider)
	size_label.custom_minimum_size.x = 48
	size_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	size_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	size_label.text = "%d%%" % roundi(size_slider.value * 100)
	size_slider.value_changed.connect(func(v: float) -> void: size_label.text = "%d%%" % roundi(v * 100))
	size_inline.add_child(size_label)
	var reset_size := Button.new()
	reset_size.text = "恢复默认大小"
	reset_size.theme_type_variation = "JournalSecondary"
	reset_size.custom_minimum_size = Vector2(0, 30)
	reset_size.size_flags_horizontal = Control.SIZE_SHRINK_END
	reset_size.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	reset_size.add_theme_font_size_override("font_size", 13 + (2 if model.state.settings.large_text else 0))
	reset_size.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	reset_size.pressed.connect(func():
		var mode: String = model.state.mode
		reset_window_size(mode)
		open_settings())
	size_inline.add_child(reset_size)
	settings_toggle(windows_card, "大字号", "large_text", "放大界面文字，长内容可滚动查看。", "mono/textsize", "tile_wheat", true)
	settings_toggle(windows_card, "小窗置顶", "topmost", "让小院与桌宠窗口保持在其他窗口上方。", "mono/pin", "tile_rose", true)
	settings_toggle(windows_card, "窗口防闪烁底板", "compatibility", "当透明窗口显示异常时，开启防闪烁底板。", "color/eye", "tile_leaf", false)

	var audio_settings: VBoxContainer = s4_menu.card_section(left_col, "声音")
	var audio_card := UiKit.Journal.card_panel(audio_settings, 12, 6)
	var scope: String = model.state.mode
	var title: String = {"main": "主线音量", "garden": "小院音量", "pet": "桌宠音量", "typing": "打字模式音量"}.get(scope, "音量")
	var sound: Container = UiKit.Journal.settings_row(audio_card, title, "战斗与界面音效", "mono/sound", "tile_wheat", true)
	var vol_inline := HBoxContainer.new()
	vol_inline.add_theme_constant_override("separation", 8)
	sound.add_child(vol_inline)
	var volume := HSlider.new()
	volume.name = "VolumeSlider"
	volume.custom_minimum_size = Vector2(160, 28)
	volume.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vol_inline.add_child(volume)
	var volume_label := Label.new()
	volume_label.theme_type_variation = "Meta"
	volume_label.custom_minimum_size.x = 68
	volume_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	volume_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	vol_inline.add_child(volume_label)
	bind_volume_slider(volume, volume_label, scope, "")
	UiKit.Journal.dress_slider(volume)
	if scope == "main":
		settings_toggle(audio_card, "全局静音", "global_mute", "静音所有游戏窗口的声音。", "mono/mute", "tile_rose", false)
	elif WINDOW_MUTE_KEYS.has(scope):
		settings_toggle(audio_card, "静音", WINDOW_MUTE_KEYS[scope], "关闭当前模式的声音。", "mono/mute", "tile_rose", false)

	preload("res://scripts/garden_guard/audio_terms.gd").settings_link(audio_card)
	var shortcut_section: VBoxContainer = s4_menu.card_section(right_col, "老板键")
	var shortcut_card := UiKit.Journal.card_panel(shortcut_section, 12, 8)
	var shortcut: Container = UiKit.Journal.settings_row(shortcut_card, "隐藏 / 恢复窗口", SHORTCUT_HELP, "mono/keyboard", "tile_leaf", true, false)
	var key_row := HBoxContainer.new()
	key_row.add_theme_constant_override("separation", 6)
	shortcut.add_child(key_row)
	var hotkey := Button.new()
	hotkey.name = "BossKey"
	hotkey.text = BossKey.label(boss_binding())
	hotkey.custom_minimum_size = Vector2(118, 34)
	hotkey.add_theme_font_size_override("font_size", 15 if model.state.settings.large_text else 14)
	hotkey.theme_type_variation = "JournalKeycap"
	hotkey.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	apply_boss_key_skin(hotkey, false)
	key_row.add_child(hotkey)
	hotkey.pressed.connect(func():
		boss_key_capture=hotkey
		boss_key.command("0 0")
		boss_key_capture.text="按下新快捷键 · Esc 取消"
		apply_boss_key_skin(hotkey, true)
		boss_key_capture.grab_focus())
	var reset_key := Button.new()
	reset_key.text = "恢复默认"
	reset_key.theme_type_variation = "JournalSecondary"
	reset_key.custom_minimum_size = Vector2(86, 34)
	reset_key.add_theme_font_size_override("font_size", 13 + (2 if model.state.settings.large_text else 0))
	reset_key.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	reset_key.pressed.connect(func():
		model.state.settings.boss_key=BossKey.DEFAULT.duplicate()
		boss_key.configure(boss_binding())
		commit()
		open_settings())
	key_row.add_child(reset_key)

	var assist: VBoxContainer = s4_menu.card_section(right_col, "辅助与引导")
	var assist_card := UiKit.Journal.card_panel(assist, 12, 8)
	settings_toggle(assist_card, "减少动作", "reduced_motion", "减少装饰动画与镜头晃动。", "mono/motion", "tile_sky", true)
	if FunShop18.active():
		settings_toggle(assist_card, "战场装扮清爽模式", "battle_cosmetic_fx_compact", "战斗中收敛动态飘落与背板面积，突出血条与来客。", "mono/motion", "tile_leaf", true)
	settings_toggle(assist_card, "轻松模式", "easy_play", "小游戏启用更宽松的辅助规则。", "mono/gamepad", "tile_rose", true)
	settings_toggle(assist_card, "新规则引导", "tutorial", "遇到新机制时弹出操作提示。", "mono/help", "tile_wheat", false)

	var tip_card := UiKit.Journal.card_panel(right_col, 12, 10)
	var tip_row := HBoxContainer.new()
	tip_row.add_theme_constant_override("separation", 10)
	tip_card.add_child(tip_row)
	var mascot := TextureRect.new()
	mascot.texture = art.portrait(model.state.camp.selected_companion_id)
	mascot.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mascot.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	mascot.custom_minimum_size = Vector2(44, 44)
	mascot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mascot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tip_row.add_child(mascot)
	var tip_copy := VBoxContainer.new()
	tip_copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tip_copy.add_theme_constant_override("separation", 2)
	tip_row.add_child(tip_copy)
	var tip_title := Label.new()
	tip_title.text = "小提示"
	tip_title.theme_type_variation = "SectionTitle"
	tip_copy.add_child(tip_title)
	var tip_body := Label.new()
	tip_body.text = "觉得窗口太小可以在这里调整，小院和桌宠各自保存独立大小。"
	tip_body.theme_type_variation = "Meta"
	tip_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tip_copy.add_child(tip_body)

	# Bottom footer actions matching 04-screens/main/settings.png
	modal_actions.alignment = BoxContainer.ALIGNMENT_BEGIN
	var existing_close: Control = modal_actions.get_child(0) if modal_actions.get_child_count() > 0 else null
	var guide_btn := Button.new()
	guide_btn.text = "重看新手引导"
	guide_btn.theme_type_variation = "GhostButton"
	guide_btn.custom_minimum_size = Vector2(118, 38)
	guide_btn.add_theme_font_size_override("font_size", 13 + (2 if model.state.settings.large_text else 0))
	guide_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	UiKit.Journal.attach_centered_icon(guide_btn, "color/book", 16, 5)
	for spec in [["normal", Color.TRANSPARENT], ["disabled", Color.TRANSPARENT], ["hover", Color("f3e7d1")], ["pressed", Color("ead9ba")]]:
		var sb := UiKit.borderless(spec[1], 8)
		sb.content_margin_left = 24
		sb.content_margin_right = 6
		guide_btn.add_theme_stylebox_override(spec[0], sb)
	guide_btn.pressed.connect(s4_menu.guide)
	modal_actions.add_child(guide_btn)
	var footer_spacer := Control.new()
	footer_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	modal_actions.add_child(footer_spacer)
	var min_btn := Button.new()
	min_btn.text = "最小化到任务栏"
	min_btn.theme_type_variation = "JournalSecondary"
	min_btn.custom_minimum_size = Vector2(142, 40)
	min_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	UiKit.Journal.attach_centered_icon(min_btn, "color/minimize", 16, 6, Color.WHITE, "btn_secondary")
	min_btn.pressed.connect(func(): hide_desktop.call_deferred())
	modal_actions.add_child(min_btn)
	var quit_btn := Button.new()
	quit_btn.text = "退出并保存"
	quit_btn.theme_type_variation = "JournalDanger"
	quit_btn.custom_minimum_size = Vector2(124, 40)
	quit_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	UiKit.Journal.attach_centered_icon(quit_btn, "color/exit", 16, 6, Color("7d3427"), "btn_danger")
	quit_btn.pressed.connect(quit_game)
	modal_actions.add_child(quit_btn)
	if existing_close != null:
		modal_actions.move_child(existing_close, modal_actions.get_child_count() - 1)

func show_codex() -> void:
	var body: VBoxContainer = s4_menu.page("伙伴与来客图鉴", false, true, 800)
	build_codex_content(body)
	if garden_idle():
		var back: Button = modal_actions.get_child(0)
		back.text = "返回图鉴与成就"
		back.pressed.disconnect(close_modal)
		back.pressed.connect(open_manage_center.bind("codex"))
		return
	s4_menu.menu_button(modal_actions,"查看下一波来客",s4_menu.encounter)
	s4_menu.menu_button(modal_actions,"卡牌图鉴",s4_menu.card_dex)

func build_codex_content(body: VBoxContainer) -> void:
	var guard_cards=s4_menu.card_grid(s4_menu.card_section(body,"守卫"),2)
	for actor in model.guardian_ids_by_food():
		var g = model.lookup(model.data.guardians, actor)
		var definition=model.definition(g.id)
		var stats=model.stats(g.id) if not definition.is_empty() else g
		var detail="%d粮 · 生命%d · 范围%d" % [stats.cost,stats.hp,stats.radius]
		var role=definition.get("role",g.get("role",""))
		if state_v2_codex():
			role+="\n"+(main_view.paper_seal_description(definition.skill.shield) if g.id=="claude" else model.Balance.codex_guardian_skill(g.id, definition, stats))
		if not model.can_recruit(g.id):role+=" · "+model.guard_unlock_hint(g.id)
		var card: VBoxContainer = s4_menu.info_card(guard_cards,g.name,detail+"\n"+role,art.portrait(g.id),Color("fff9eb"),12,Color("665447"),"panel_card")
		if garden_idle():s4_menu.PartnerStars.new().add_detail(card, model, actor, false, 15 if model.state.settings.large_text else 13)
	var enemy_cards=s4_menu.card_grid(s4_menu.card_section(body,"来客"),2)
	for original in model.data.enemies:
		var enemy=model.definition(original.id,false) if state_v2_codex() else original
		var detail=enemy.get("rule",enemy.get("role","沿所在线路向基地行进"))
		if state_v2_codex():detail="生命%d · 移速%d · %d物理伤害 / %.2f秒\n物抗%d%% / 术抗%d%% · 漏防%d\n%s\n应对：%s" % [enemy.hp,enemy.speed,enemy.damage,enemy.interval_ticks*.05,enemy.physical_resist_pct,enemy.arcane_resist_pct,enemy.leak,model.Balance.codex_enemy_skill(original.id, enemy.skill),model.Balance.codex_enemy_counter(original.id, enemy.counter,model)]
		if original.id==model.S5Combat.Clover.ID:detail=model.S5Combat.Clover.text_for("skilled")+"\n"+model.Balance.codex_enemy_counter(original.id, enemy.counter,model)
		s4_menu.info_card(enemy_cards,enemy.name,detail,art.portrait(enemy.get("actor",enemy.id)),Color("fff9eb"),12,Color("665447"),"panel_card")
	if model.lookup(model.data.enemies,model.S5Combat.Clover.ID).is_empty():
		var clover: Dictionary=model.Balance.tuned_config().special_enemies[model.S5Combat.Clover.ID]
		s4_menu.info_card(enemy_cards,clover.name,model.S5Combat.Clover.text_for("skilled")+"\n"+model.Balance.codex_enemy_counter(clover.id,clover.counter,model),art.portrait(clover.actor),Color("fff9eb"),12,Color("665447"),"panel_card")
	if model.Balance.chestnut_art_ready():
		var ember: Dictionary=model.Balance.chestnut().enemy
		s4_menu.info_card(enemy_cards,ember.name,"灼烧投手\n"+ember.skill+"\n应对："+model.Balance.codex_enemy_counter(ember.id,ember.counter,model),art.portrait(ember.actor),Color("fff9eb"),12,Color("665447"),"panel_card")
	var thrower: Dictionary=model.Balance.shell_thrower().enemy
	s4_menu.info_card(enemy_cards,thrower.name,"远程投掷\n"+model.Balance.codex_enemy_skill(thrower.id,thrower.skill)+"\n应对："+model.Balance.codex_enemy_counter(thrower.id,thrower.counter,model),art.portrait(thrower.actor),Color("fff9eb"),12,Color("665447"),"panel_card")

func refresh_text_size() -> void:
	ui_theme.default_font_size=20 if model.state.settings.large_text else 18;main_view.rebuild();desktop_view.refresh()
	UiKit.install(ui_theme, model.state.settings.large_text)
	queue_modal_fit()
	ui_theme.set_font_size("font_size","CompanionMenuButton",21 if model.state.settings.large_text else 19)
	if toast.visible:layout_notice();update_passthrough()
func handle_economy_export(event: InputEvent) -> bool:
	if economy_dev == null or not event is InputEventKey or not event.pressed or event.echo or event.keycode != KEY_F8:
		return false
	export_economy_statistics()
	return true

func _input(event: InputEvent) -> void:
	if handle_economy_export(event):
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and handle_boss_key(event):
		get_viewport().set_input_as_handled()
		return
	if is_instance_valid(field_guide) and field_guide.encounter_input(event):
		get_viewport().set_input_as_handled()
		return
	# A held key or mouse release which ends the animation must not press a sheet action.
	if event is InputEventKey and skip_release_key != KEY_NONE and event.keycode == skip_release_key:
		if not event.pressed or event.echo:
			if not event.pressed:
				skip_release_key = KEY_NONE
			get_viewport().set_input_as_handled()
			return
		skip_release_key = KEY_NONE
	if event is InputEventMouseButton and skip_release_click and event.button_index == MOUSE_BUTTON_LEFT:
		skip_release_click = false
		if not event.pressed:
			get_viewport().set_input_as_handled()
			return
	if is_instance_valid(battle_result_effect) and (event is InputEventKey or event is InputEventJoypadButton or event is InputEventMouseButton):
		get_viewport().set_input_as_handled()
		if event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_SPACE, KEY_ENTER, KEY_ESCAPE]:
			skip_release_key = event.keycode
			battle_result_effect.complete(true)
		elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			skip_release_click = true
			battle_result_effect.skip_click()
		return
	if event is InputEventMouseButton:
		if event.button_index==MOUSE_BUTTON_LEFT and aim_consumed_left:
			aim_consumed_left=false
			if not event.pressed:
				get_viewport().set_input_as_handled()
				return
		if event.button_index==MOUSE_BUTTON_RIGHT:
			if aim_consumed_right:
				aim_consumed_right=false
				if not event.pressed:
					get_viewport().set_input_as_handled()
					return
			if event.pressed and not aim_tool.is_empty():
				aim_consumed_right=true
				cancel_aim()
				get_viewport().set_input_as_handled()
				return
	if editor_layer!=null and editor_layer.visible and not modal_open:return
	if event is InputEventKey and event.pressed and not event.echo:
		var focus=current_window().gui_get_focus_owner()
		if focus is LineEdit or focus is TextEdit:return
		if small_mode() and desktop_view.activity_open() and not modal_open:
			return
		if arcade_hub_open and not small_mode() and not modal_open:
			if event.keycode == KEY_ESCAPE:
				if arcade_hub == null or not arcade_hub.consume_escape():
					close_arcade_hub()
				get_viewport().set_input_as_handled()
			return
		if event.keycode==KEY_ESCAPE:
			if not aim_tool.is_empty():cancel_aim()
			elif modal_open:
				if small_mode():dismiss_companion_menu()
				elif is_instance_valid(card_opening):
					if not card_opening.close_pack_odds() and not card_opening.close_dex():card_opening.close_opening()
				else:back_or_close_modal()
			elif not main_view.selected.is_empty():main_view.cancel_drag()
			elif not small_mode():
				if is_instance_valid(field_guide) and field_guide.owns_skill_pause():field_guide.finish_skill_practice(false)
				else:paused=not paused;main_view.refresh()
			get_viewport().set_input_as_handled();return
		if modal_open and not reward_buttons.is_empty() and model.state.battle.phase=="reward" and not small_mode():s4_menu.reward_key(event);return
		if not modal_open and not small_mode():
			if event.keycode==KEY_SPACE:start_or_resume()
			if event.keycode in [KEY_Q,KEY_W] and model.is_s5():use_tool_slot(0 if event.keycode==KEY_Q else 1)
			if event.keycode in [KEY_SPACE,KEY_Q,KEY_W]:get_viewport().set_input_as_handled()
func show_levels() -> void:campaign_view.show_levels()
func choose_seed(index: int=0,desktop: bool=false) -> void:
	if (desktop and model.state.camp.crop) or (not desktop and model.state.battle.plots[index]>=0):notify("这块田已有作物，收获后再换种子");return
	var body=s4_menu.page("更换种子 · 之后左键默认种这一种",false,true,760)
	var current: String=model.state.camp.crop_id if desktop else model.state.battle.plot_crops[index]
	s4_menu.info_card(body,"选择作物","点下方按钮即可播种，之后左键空田会自动沿用这种种子。"+("小院可见在线时才会生长。" if desktop else "每守住一波推进生长。"),UiKit.Journal.texture("color/sprout"))
	var seeds=s4_menu.card_grid(body,3)
	for id in model.state.profile.crops:
		if not desktop and not model.battle_crop_open(id):continue
		if not desktop and not model.is_s5() and model.Garden.NEW_CROPS.has(id):
			continue
		var crop_id=id;var spec=model.crop(id)
		var detail: String
		if desktop:
			detail = "%d 秒成熟" % spec.desktop_seconds
		else:
			var terrain_bonus: int = model.crop_terrain_bonus(index, crop_id)
			detail = "%d 波成熟 · 收获 %d 粮" % [spec.main_waves, spec.main_food + terrain_bonus]
			if terrain_bonus > 0:
				detail += "\n含沃土 +%d 粮" % terrain_bonus
			if model.half_leafy_bonus(crop_id):
				detail += "\n「实穗」与「多装一点」各计半粮，凑满 1 粮时发放。"
			var remaining: int = model.order_remaining(crop_id)
			if remaining > 0:
				detail += "\n订单还需 %d 株" % remaining
		if crop_id==current:detail+="\n当前沿用的种子"
		var packet = art.texture("crop_" + id) if model.Garden.NEW_CROPS.has(id) else cosmetic_visuals.scene_image(model.state.profile, "scene_seed", id)
		var card=s4_menu.info_card(seeds,model.crop_name(id),detail,packet,Color("e7edce") if crop_id==current else Color("fff9eb"))
		s4_menu.choice(card,"播种"+model.crop_name(id),func():
			if desktop and model.state.camp.crop:
				notify("这块田已有作物，收获后再换种子")
				return
			var result=model.camp_farm(crop_id) if desktop else model.farm(index,false,crop_id)
			var follow := false
			if not desktop and model.state.battle.plots[index] >= 0 and guide_enabled("main"):
				guide_mark("plant")
				if crop_id == "leafy": guide_mark("leafy")
				follow = is_instance_valid(field_guide) and field_guide.has_prep_followup()
			close_modal()
			if follow and notice_priority == 0: clear_notice()
			if commit("" if follow else result,"sow") and desktop and model.state.camp.crop: guide_checkpoint("garden.sow"))
func next_level_id() -> String:
	var id=model.state.battle.get("level","")
	if model.campaign.is_campaign(id):
		var next: String = model.campaign.next_id(id)
		return next if not next.is_empty() and model.available_level(next) else ""
	return super.next_level_id()
func mission_prompt(level_id: String="") -> void:
	if level_id.is_empty():level_id=model.state.battle.level
	if not model.available_level(level_id):notify("先守住上一关");return
	var return_to := Callable()
	if model.state.battle.phase == "victory" and is_instance_valid(content_body) \
			and content_body.has_node("ResultDetails") and level_id == next_level_id():
		return_to = return_to_result.bind(model.state.battle, content_body.get_node("ResultDetails").visible, "ResultContinue")
	campaign_view.enter(level_id, return_to)
# The authoring tool lives in tests/*, outside player builds. Its only launch
# paths are source-only, isolated QA fixtures or a QA preview command.
func _editor_qa_allowed() -> bool:
	return OS.has_feature("editor") and "--test-user" in OS.get_cmdline_user_args() and (preview or "--script" in OS.get_cmdline_args())

func open_editor(id: String="") -> void:
	if not _editor_qa_allowed(): return
	if id.is_empty():
		id = model.campaign.ids().front()
	if arcade_hub_open or not arcade_source.is_empty() or card_cabinet_loading:
		return
	var script: Script = await request_interface(MAP_EDITOR)
	if script == null:
		return
	close_modal()
	toast_time=0;toast.visible=false;toast_back.visible=false
	if not editor_test_backup.is_empty():model.state=editor_test_backup;editor_test_backup={};main_view.rebuild()
	if small_mode():switch_mode("main")
	if editor_layer!=null:
		editor_layer.show();main_view.hide();return
	editor_current_id=id;editor_layer=script.new();root.add_child(editor_layer);editor_layer.setup(self,id);main_view.hide()
func close_editor() -> void:
	close_modal()
	if editor_layer!=null:editor_layer.queue_free();editor_layer=null
	main_view.show();main_view.refresh();show_levels()
func start_editor_test(draft: Dictionary) -> void:
	if not _editor_qa_allowed() or not is_instance_valid(editor_layer): return
	var issue=model.Campaign.validate(draft)
	if not issue.is_empty():notify(issue);return
	var sample: bool = model.campaign.sample_entries.has(draft.id)
	if not model.campaign.positions.has(draft.id) and not sample:
		notify("请先在目录中登记关卡")
		return
	if not flush_save():show_storage_problem();return
	editor_test_backup=model.state.duplicate(true);editor_current_id=draft.id
	model.campaign.cached_levels[draft.id]=draft.duplicate(true)
	var ok: bool
	if sample:
		ok = model.start_campaign_preview(draft.id, false, false, editor_growth_profile)
	else:
		model.state=model.state.duplicate(true)
		for id in model.campaign.predecessors(draft.id):
			if not id in model.state.profile.cleared:model.state.profile.cleared.append(id);model.unlock_clear(id)
		ok = model.start_mission(false,draft.id)
	model.campaign.cached_levels.erase(draft.id)
	if not ok:model.state=editor_test_backup;editor_test_backup={};notify("无法开始验证");return
	model.state.battle.editor_preview = true
	editor_layer.hide();close_modal();main_view.show();main_view.rebuild();paused=false;notify("关卡验证 · 不写入玩家进度，底部可返回编辑器")
## 滚动条以前是引擎默认的深灰，和纸质界面完全不是一套语言。
## 这里只在 ui_theme 上登记一次，所有 ScrollContainer 共用。
func style_scrollbars() -> void:
	for orientation in ["VScrollBar", "HScrollBar"]:
		var track := StyleBoxFlat.new()
		track.bg_color = Color(.38, .28, .17, .05)
		track.set_corner_radius_all(4)
		track.content_margin_left = 3
		track.content_margin_right = 3
		track.content_margin_top = 3
		track.content_margin_bottom = 3
		ui_theme.set_stylebox("scroll", orientation, track)
		var grabber := StyleBoxFlat.new()
		grabber.bg_color = Color("c6a67c")
		grabber.set_corner_radius_all(4)
		ui_theme.set_stylebox("grabber", orientation, grabber)
		var highlight := grabber.duplicate() as StyleBoxFlat
		highlight.bg_color = Color("b08b60")
		ui_theme.set_stylebox("grabber_highlight", orientation, highlight)
		var pressed := grabber.duplicate() as StyleBoxFlat
		pressed.bg_color = Color("9a7648")
		ui_theme.set_stylebox("grabber_pressed", orientation, pressed)

func style_form_controls() -> void:
	for type in ["LineEdit","TextEdit","OptionButton","SpinBox","TabBar","PopupMenu"]:
		ui_theme.set_font("font",type,ui_theme.default_font)
		for color in ["font_color","font_hover_color","font_pressed_color","font_focus_color","font_selected_color"]:ui_theme.set_color(color,type,Color("493126"))
		ui_theme.set_color("font_disabled_color",type,Color("887b6d"))
	for type in ["LineEdit","TextEdit","TabContainer","PopupMenu"]:
		for kind in (["normal","read_only","focus"] if type in ["LineEdit","TextEdit"] else ["panel"]):
			var style=StyleBoxFlat.new();style.bg_color=Color("fff8e9");style.border_color=Color("bba78a");style.set_border_width_all(1);style.set_corner_radius_all(6);style.set_content_margin_all(8);ui_theme.set_stylebox(kind,type,style)
	ui_theme.set_color("caret_color","LineEdit",Color("493126"));ui_theme.set_color("font_placeholder_color","LineEdit",Color("887b6d"))
	for direction in ["up","down"]:
		for state_name in ["","_hover","_pressed","_disabled"]:ui_theme.set_color(direction+state_name+"_icon_modulate","SpinBox",Color("887b6d") if state_name=="_disabled" else Color("795247"))
	for state_name in ["normal","hover","pressed"]:ui_theme.set_color("icon_"+state_name+"_color","OptionButton",Color("795247"))
	for type in ["TabBar","TabContainer"]:
		for kind in ["font_selected_color","font_unselected_color","font_hovered_color"]:ui_theme.set_color(kind,type,Color("493126"))
		for kind in ["tab_selected","tab_unselected","tab_hovered","tab_disabled"]:
			var style=StyleBoxFlat.new();style.bg_color=Color("fff8e9") if kind=="tab_selected" else Color("e8ddc4");style.set_content_margin_all(10);ui_theme.set_stylebox(kind,type,style)

func state_v2_codex() -> bool:
	return model.state.battle.is_empty() or model.is_balance_v2()

func shop_open() -> bool:
	return is_instance_valid(shop_view) and not shop_view.is_queued_for_deletion() and shop_view.active

func manage_open() -> bool:
	return is_instance_valid(manage_window) and manage_window.visible

func ensure_manage_window() -> bool:
	if is_instance_valid(manage_window) and is_instance_valid(manage_center):
		return true
	if manage_script == null:
		manage_script = load("res://scripts/garden_guard/s6_manage_center.gd")
	manage_window = Window.new()
	manage_window.name = "GardenManage"
	manage_window.title = "萝卜小院 · 管理中心"
	manage_window.hide()
	manage_window.force_native = true
	manage_window.borderless = true
	manage_window.unresizable = true
	manage_window.maximize_disabled = true
	manage_window.transient = OS.get_name() != "Windows"
	manage_window.always_on_top = model.state.settings.topmost
	manage_window.gui_embed_subwindows = true
	manage_window.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	manage_window.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	manage_window.content_scale_size = Vector2i(900, 640)
	manage_window.theme = ui_theme
	add_child(manage_window)
	manage_center = manage_script.new()
	manage_window.add_child(manage_center)
	manage_center.setup(self, manage_window)
	manage_window.close_requested.connect(close_manage_center)
	manage_window.window_input.connect(manage_input)
	manage_window.focus_exited.connect(func() -> void:
		if is_instance_valid(manage_center):
			manage_center.refresh())
	tooltip_style.watch(manage_window)
	return is_instance_valid(manage_center)

func open_manage_center(page: String = "overview", plot_index: int = -1) -> void:
	if not garden_idle() or minimized_to_tray or arcade_hub_open or card_cabinet_loading:
		return
	if not ensure_manage_window():
		return
	if modal_open:
		close_modal()
	manage_center.open_page(page, plot_index)
	manage_window.always_on_top = model.state.settings.topmost
	place_manage_window()
	if manage_window.mode == Window.MODE_MINIMIZED:
		manage_window.mode = Window.MODE_WINDOWED
	if not manage_window.visible:
		manage_window.show()
	manage_window.grab_focus()
	update_garden_presentation()
	manage_center.refresh()

func place_manage_window() -> void:
	if not is_instance_valid(manage_window) or not is_instance_valid(companion_window):
		return
	var screen := companion_window.current_screen
	var area := DisplayServer.screen_get_usable_rect(screen)
	if area.size.x <= 0 or area.size.y <= 0:
		area = Rect2i(0, 0, 1280, 720)
	# Preserve the 900×640 design while fitting the owner monitor work area.
	var factor := DeskSpace.initial_window_scale("manage",Vector2i(900,640),area.size)
	var extent := Vector2i((Vector2(900, 640) * factor).floor())
	if manage_window.content_scale_size != Vector2i(900, 640):
		manage_window.content_scale_size = Vector2i(900, 640)
	if manage_window.size != extent:
		manage_window.size = extent
	var owner := Rect2i(companion_window.position, companion_window.size)
	var location := owner.get_center() - extent / 2
	location = location.clamp(area.position, area.end - extent)
	if manage_window.position != location:
		manage_window.position = location

func close_manage_center() -> void:
	if not manage_open():
		return
	tooltip_style.dismiss()
	if is_instance_valid(boss_key_capture) and manage_center.is_ancestor_of(boss_key_capture):
		boss_key_capture = null
		boss_key.configure(boss_binding())
	if is_instance_valid(manage_center):
		manage_center.close_center()
	manage_window.hide()
	if toast.visible:
		layout_notice()
	update_garden_presentation()
	if model.state.mode == "garden" and companion_window.visible and not minimized_to_tray:
		companion_window.grab_focus()

func manage_input(event: InputEvent) -> void:
	if handle_economy_export(event) or (event is InputEventKey and handle_boss_key(event)):
		manage_window.set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		if is_instance_valid(boss_key_capture):
			return
		manage_window.set_input_as_handled()
		call_deferred("close_manage_center")

func sync_m18_global_flair() -> void:
	if model == null or model.state.is_empty():
		return
	var profile: Dictionary = model.state.get("profile", {})
	if audio != null:
		audio.active_sfx_pack = FunShop18.global_equipped(profile, "sfx_pack")
	if is_instance_valid(m18_cursor_overlay):
		var c_id := FunShop18.global_equipped(profile, "cursor_fx")
		m18_cursor_overlay.configure(c_id, not small_mode(), bool(model.state.get("settings", {}).get("reduced_motion", false)))

func open_shop() -> void:
	if garden_idle():
		open_manage_center("shop")
		return
	if not cosmetic_visuals.ready():
		notify("商城正在筹备中，暂未开放购买。")
		return
	if not model.state.camp.activity.is_empty():return
	var script: Script = await request_interface(SHOP_VIEW)
	if script == null or not await wait_for_feature_art(initial_shop_paths()):
		return
	main_view.cancel_drag()
	reset_modal(companion_menu if small_mode() else root)
	build_shop_modal(script)

func build_shop_modal(script: Script) -> void:
	if small_mode():
		# 桌宠浮层可能是紧凑宽度；整间小铺要恢复 548 的设计宽度。
		menu_width=548;compact_menu=false
		menu_height=760;menu_fitted_height=0;menu_dismissible=true;companion_menu.title="装扮商城";place_companion_menu();companion_menu.show()
	else:
		var dim=ColorRect.new();dim.color=Color(.2,.12,.07,.3);dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);modal.add_child(dim)
	shop_view=script.new();shop_view.theme=ui_theme;modal.add_child(shop_view);shop_view.setup(self)
