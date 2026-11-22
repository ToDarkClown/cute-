extends "res://scripts/garden_guard/s4_app_base.gd"
const ShopView=preload("res://scripts/garden_guard/s5_shop_view.gd")
const CosmeticVisuals=preload("res://scripts/garden_guard/s5_cosmetic_visuals.gd")
var shop_view: Control
var cosmetic_visuals: RefCounted
const Main5=preload("res://scripts/garden_guard/s5_main_view.gd")
const Companion5=preload("res://scripts/garden_guard/s5_companion_view.gd")
const Menus5=preload("res://scripts/garden_guard/s5_menus.gd")
const MapEditor=preload("res://scripts/garden_guard/s5_map_editor.gd")
const CampaignView=preload("res://scripts/garden_guard/s5_campaign_view.gd")
const ResourceFloat=preload("res://scripts/garden_guard/s5_resource_float.gd")
var campaign_view: RefCounted
var editor_layer: Control
var editor_test_backup: Dictionary={}
var editor_current_id="G001"
var companion_window: Window
var companion_root: Control
var companion_menu: Window
var menu_notice_slot: Control
var menu_height := 600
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
var aim_tool=""
var aim_was_paused=false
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
var save_thread: Thread
var pending_save: Dictionary={}
var saving_snapshot: Dictionary={}
var save_failure=false
const BossKey = preload("res://scripts/garden_guard/s5_boss_key.gd")
var boss_key := BossKey.new()
const TypingInput = preload("res://scripts/garden_guard/s5_typing_input.gd")
var typing_input := TypingInput.new()
var typing_listening := false

var boss_key_capture: Button
var native_root_hidden := false
var tray: StatusIndicator
var tray_menu=RID()
var minimized_to_tray=false
var toast_back: Panel
var startup_restoring=true
var resource_badges: Control
var observed_battle: Dictionary={}
var observed_profile: Dictionary={}
var observed_food := 0
var observed_coins := 0
var arcade_return_to_main := false
func typing_mode() -> bool:
	return model.state.mode == "typing"

func typing_actor() -> String:
	return model.state.settings.get("typing_actor", "deepseek")

func select_typing_actor(id: String) -> void:
	if not typing_mode() or id not in ["deepseek", "claude"]:
		return
	model.state.settings.typing_actor = id
	if is_instance_valid(desktop_view.typing_view):
		desktop_view.typing_view.select_actor(id)
	close_modal()
	commit()

func typing_keeps_plain_keys() -> bool:
	return typing_mode() and not minimized_to_tray and not modal_open and boss_binding()[1] == 0

func sync_typing_input(active: bool) -> void:
	if active == typing_listening:
		return
	typing_listening = active
	if active:
		typing_input.start()
	else:
		typing_input.stop()
		if is_instance_valid(desktop_view.typing_view):
			desktop_view.typing_view.reset()

func small_mode() -> bool:return model.state.mode!="main"
func current_window() -> Window:return companion_window if small_mode() else get_window()
func _ready() -> void:
	cosmetic_visuals=CosmeticVisuals.new(art)
	get_tree().auto_accept_quit=false;get_window().title="守住萝卜田 · S5";get_window().min_size=Vector2i(1280,720)
	var args=OS.get_cmdline_user_args();preview="--preview" in args
	if "--test-user" in args:store.folder="user://test_garden_guard_s5"
	var loaded=store.load_state() if not preview else null
	if loaded!=null:model.state=loaded
	if preview and "--qa-large-text" in args:model.state.settings.large_text=true
	model.state.camp.pet_held=false
	if model.state.mode=="desktop":model.state.mode="garden"
	if model.state.camp.activity.is_empty() and not model.state.camp.sleep and model.state.camp.life_clip in ["walk","play","drowsy"]:model.camp_goals.animate("idle")
	if model.state.battle.is_empty():model.start_mission(false,"G001")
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
	var tip=StyleBoxFlat.new();tip.bg_color=Color("fff3db");tip.border_color=Color("795247");tip.set_border_width_all(2);tip.set_corner_radius_all(10);tip.set_content_margin_all(10);ui_theme.set_stylebox("panel","TooltipPanel",tip)
	style_form_controls()
	root=Control.new();root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);root.theme=ui_theme;add_child(root)
	companion_window=Window.new();companion_window.visible=false;companion_window.title="桌边团子伙伴 · S5";companion_window.force_native=true;companion_window.borderless=true;companion_window.transient=false;add_child(companion_window)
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
	companion_menu.content_scale_mode=Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	companion_menu.theme=ui_theme
	companion_window.add_child(companion_menu)
	companion_menu.window_input.connect(on_menu_input)
	companion_menu.close_requested.connect(dismiss_companion_menu)
	companion_menu.focus_exited.connect(func():call_deferred("dismiss_unfocused_menu"))
	companion_menu.visibility_changed.connect(func():
		if not companion_menu.visible:
			menu_moved = false)
	audio=Audio.new();add_child(audio);s4_menu=Menus5.new(self)
	campaign_view=CampaignView.new(self)
	main_view=Main5.new();root.add_child(main_view);main_view.setup(self)
	desktop_view=Companion5.new();companion_root.add_child(desktop_view);desktop_view.setup(self)
	companion_window.window_input.connect(func(event):
		if event is InputEventKey and handle_boss_key(event):
			companion_window.set_input_as_handled())
	companion_window.size_changed.connect(remember_arcade_size)
	modal=Control.new();modal.z_index=50;modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);modal.visible=false;root.add_child(modal)
	toast=label(root,"",Vector2(300,684),17);toast.z_index=100
	toast_back=panel(root,Rect2(),Color("fff3db"));toast_back.name="NotificationBackground";toast_back.z_index=99;toast_back.visible=false
	var notice_style=toast_back.get_theme_stylebox("panel").duplicate() as StyleBoxFlat
	notice_style.border_color=Color("795247");notice_style.set_corner_radius_all(12);notice_style.shadow_color=Color(.35,.2,.12,.12);notice_style.shadow_size=3
	toast_back.add_theme_stylebox_override("panel",notice_style)
	toast.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;toast.add_theme_color_override("font_color",Color("493126"));toast.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;toast.vertical_alignment=VERTICAL_ALIGNMENT_CENTER;toast.visible=false
	resource_badges=Control.new()
	resource_badges.name="ResourceChanges"
	resource_badges.z_index=110
	resource_badges.mouse_filter=Control.MOUSE_FILTER_IGNORE
	root.add_child(resource_badges)
	setup_tray()
	if tray != null:boss_key.start(boss_binding(), get_window())
	for win in [get_window(),companion_window]:
		win.focus_exited.connect(func():
			if win==current_window():on_focus_exited())
		win.focus_entered.connect(func():
			if win==current_window():focused=true)
		win.size_changed.connect(update_passthrough)
		win.dpi_changed.connect(clamp_window)
		win.close_requested.connect(quit_game)
	if model.state.settings.has("main_window"):
		var w=model.state.settings.main_window;main_size=Vector2i(w.size[0],w.size[1]);main_position=Vector2i(w.position[0],w.position[1])
	# Upgrade the old tiny defaults once; later user sizes remain saved.
	if model.state.settings.get("window_size_revision",0)<1:
		main_size=Vector2i(1600,900)
		model.state.settings.garden_scale=2.0
		model.state.settings.pet_scale=2.0
		model.state.settings.arcade_scale=1.5
		model.state.settings.window_size_revision=1
	if preview and "--qa-all" in args:
		model.state.profile.unlocked=model.s5.companions.duplicate();model.state.profile.crops=["daikon","leafy","edamame"];model.state.profile.third_plot=true
		for l in model.data.levels:
			if not l.id in model.state.profile.cleared:model.state.profile.cleared.append(l.id)
			model.unlock_clear(l.id)
	if preview and "--qa-level" in args:model.start_mission(false,args[args.find("--qa-level")+1])
	if preview and "--qa-size" in args:
		var d=args[args.find("--qa-size")+1].split("x");main_size=Vector2i(int(d[0]),int(d[1]))
	if preview and "--camp" in args:model.state.mode="garden"
	if preview and "--pet" in args:model.state.mode="pet"
	show_resource_changes()
	apply_mode()
	if not model.campaign.error.is_empty():notify(model.campaign.error)
	call_deferred("finish_startup")
	if not store.error.is_empty():show_storage_problem()
	elif model.state.battle.phase=="reward" and not small_mode():show_reward()
	var editor_arg := args.find("--qa-editor")
	if preview and editor_arg >= 0 and editor_arg + 1 < args.size():
		var level_id: String = args[editor_arg + 1]
		if model.campaign.is_campaign(level_id):
			open_editor(level_id)
	if "--smoke-test" in args:await get_tree().create_timer(2).timeout;quit_game()
func finish_startup() -> void:
	# The first native ShowWindow may inherit a launcher's minimized state.
	# Restore the saved gameplay mode after Windows has created both HWNDs;
	# only a later explicit minimize action should send this session to tray.
	await get_tree().process_frame
	minimized_to_tray=false;companion_minimized=false;apply_mode()
	startup_restoring=false
func commit(message: String = "", sound_name: String = "click") -> bool:
	remember_window()
	if not preview:
		if store.blocked or save_failure:paused=true;if_storage_error();return false
		request_save()
	if not message.is_empty():notify(message)
	if not sound_name.is_empty():audio.sound(sound_name)
	main_view.refresh();desktop_view.refresh()
	show_resource_changes()
	return true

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
	resource_badges.visible=not (small_mode() and model.camp_goals.Arcade.Slots.is_slot(model.state.camp.activity))
	if not small_mode() and food_delta!=0:resource_badge("粮",food_delta)
	if coin_delta!=0 and resource_badges.visible:resource_badge("金币",coin_delta)

func resource_badge(currency: String, amount: int) -> void:
	var in_companion := small_mode()
	var host: Control=companion_root if in_companion else root
	if resource_badges.get_parent()!=host:
		for child in resource_badges.get_children():
			resource_badges.remove_child(child)
			child.queue_free()
		resource_badges.reparent(host,false)
	var limit := 1 if in_companion else 3
	while resource_badges.get_child_count()>=limit:
		var oldest := resource_badges.get_child(0)
		resource_badges.remove_child(oldest)
		oldest.queue_free()
	resource_badges.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if not in_companion:
		var battle_rect: Rect2=root.get_global_transform().affine_inverse()*main_view.board.get_global_rect()
		resource_badges.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
		resource_badges.position=battle_rect.position
		resource_badges.size=battle_rect.size
	var reduced_motion: bool=model.state.settings.reduced_motion
	for child in resource_badges.get_children():child.lift_for_next(reduced_motion)
	var value := ResourceFloat.new()
	resource_badges.add_child(value)
	value.setup(ui_theme.default_font,currency,amount,in_companion,model.state.settings.large_text,reduced_motion)
func request_save() -> void:
	if preview or not editor_test_backup.is_empty():return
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
func _exit_tree() -> void:
	typing_input.stop()
	boss_key.stop()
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
	for entry in [["恢复当前窗口","restore"],["主战场","main"],["小院","garden"],["桌宠","pet"],["打字模式","typing"],["窗口与桌宠大小…","size"],["隐藏到托盘","hide"],["退出并保存","quit"]]:
		NativeMenu.add_item(tray_menu,entry[0],func(action):call_deferred("tray_action",action),Callable(),entry[1])
	tray.pressed.connect(func(mouse_button,mouse_position):
		if mouse_button==MOUSE_BUTTON_LEFT:call_deferred("restore_from_tray")
		elif mouse_button==MOUSE_BUTTON_RIGHT:NativeMenu.popup(tray_menu,mouse_position))
func tray_action(action: String) -> void:
	if action=="quit":quit_game();return
	if action=="hide":minimize_to_tray();return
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
	if minimized_to_tray or current_window().mode == Window.MODE_MINIMIZED:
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
		if BossKey.valid(binding):
			model.state.settings.boss_key=binding
			boss_key_capture.text="老板键 · "+BossKey.label(binding)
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
func minimize_to_tray() -> void:
	if minimized_to_tray:return
	if not small_mode():main_size=get_window().size;main_position=get_window().position
	remember_window();cancel_aim();main_view.cancel_drag();model.camp_goals.end_pet()
	close_modal()
	if tray==null:
		current_window().unfocusable=false;current_window().mode=Window.MODE_MINIMIZED;return
	minimized_to_tray = true
	companion_minimized = true
	apply_mode()
	commit()
func restore_from_tray() -> void:
	minimized_to_tray=false;companion_minimized=false;apply_mode()
	if not small_mode():get_window().grab_focus()
func companion_scale(mode: String) -> float:
	var settings=model.state.settings
	return float(settings.get("pet_scale",1.5 if settings.pet_large else 1.0)) if mode=="pet" else float(settings.get("garden_scale",settings.desktop_scale))
func set_companion_scale(mode: String, value: float) -> void:
	if not mode in ["garden","pet"] or not is_finite(value):return
	model.state.settings["pet_scale" if mode=="pet" else "garden_scale"]=snappedf(clampf(value,.5 if mode=="pet" else .75,3 if mode=="pet" else 2),.05)
	if (model.state.mode==mode or (typing_mode() and mode=="pet")) and not minimized_to_tray:resize_companion()
	commit()
func arcade_scale() -> float:
	return clampf(float(model.state.settings.get("arcade_scale",1.5)),.6,2.5)
func adjust_arcade_scale(amount: float) -> void:
	if not small_mode() or not desktop_view.activity_open():return
	var next:=snappedf(clampf(arcade_scale()+amount,.6,2.5),.05)
	if is_equal_approx(next,arcade_scale()):return
	model.state.settings.arcade_scale=next
	model.state.settings.arcade_window_sizes={}
	apply_mode()
	commit()
func remember_arcade_size() -> void:
	if applying_window or not is_instance_valid(desktop_view) or not desktop_view.activity_open() or not small_mode():return
	var sizes: Dictionary=model.state.settings.get("arcade_window_sizes",{})
	sizes[str(companion_window.content_scale_size)]=[companion_window.size.x,companion_window.size.y]
	model.state.settings.arcade_window_sizes=sizes
func remember_window() -> void:
	if companion_window==null:return
	var win=current_window()
	if win.mode==Window.MODE_MINIMIZED:return
	var area=DisplayServer.screen_get_usable_rect(win.current_screen)
	var record={"size":[win.size.x,win.size.y],"position":[win.position.x,win.position.y],"dpi":DisplayServer.screen_get_dpi(win.current_screen),"screen":[area.position.x,area.position.y,area.size.x,area.size.y],"margins":[area.end.x-win.position.x-win.size.x,area.end.y-win.position.y-win.size.y]}
	model.state.settings["companion_window" if small_mode() else "main_window"]=record
func quit_game() -> void:
	if not editor_test_backup.is_empty():model.state=editor_test_backup;editor_test_backup={}
	if not flush_save():paused=true;show_storage_problem();return
	remember_window();super.quit_game()
func show_storage_problem() -> void:
	paused=true
	if minimized_to_tray:restore_from_tray()
	if save_thread!=null:flush_save()
	var body=s4_menu.page("存档需要处理",false,false)
	var issue=s4_menu.info_card(body,"保存遇到问题",store.error,art.texture("settings_button"))
	s4_menu.choice(issue,"重试保存",func():
		if not store.blocked and store.save(model.state):save_failure=false;autosave_error=false;close_modal();notify("保存成功")
		else:show_storage_problem())
	var recovery=s4_menu.info_card(body,"使用独立新档","保留原存档文件，另开一份全新进度。")
	s4_menu.choice(recovery,"保留原档，使用独立新档",func():
		store.folder="user://garden_guard_recovery_%d" % Time.get_unix_time_from_system();store.blocked=false;save_failure=false;autosave_error=false;pending_save={};model.state=model.fresh();model.start_mission();close_modal();commit("原文件保留，新档另存");apply_mode())
func if_storage_error() -> void:
	if not autosave_error:autosave_error=true;call_deferred("show_storage_problem")
func notify(message: String) -> void:
	if toast==null:return
	if desktop_view!=null and desktop_view.activity_open() and not "失败" in message and not (message.begins_with("成就达成") and arcade_achievement_slot()):toast_time=0;toast.visible=false;toast_back.visible=false;return
	toast.text=message
	toast_time=clampf(2.5+message.length()*.08,3.5,15)
	toast.visible=true
	layout_notice()
	update_passthrough()
func arcade_achievement_slot() -> bool:
	return small_mode() and model.state.camp.get("activity_result",{}).get("version")==4

func layout_notice() -> void:
	var in_menu=is_instance_valid(menu_notice_slot) and modal_open
	var host=menu_notice_slot if in_menu else companion_root if small_mode() else root
	if toast.get_parent()!=host:toast.reparent(host)
	if toast_back.get_parent()!=host:toast_back.reparent(host)
	var canvas=Vector2(menu_notice_slot.size.x,0) if in_menu and not small_mode() else Vector2(companion_menu.content_scale_size)-Vector2(48,0) if in_menu else Vector2(companion_window.content_scale_size) if small_mode() else Vector2(1280,720)
	var compact=model.state.mode=="pet" and not desktop_view.activity_open()
	var font_size=(17 if in_menu else 14 if not small_mode() else 12)+(2 if model.state.settings.large_text else 0)
	var footer=not in_menu and not small_mode()
	var garden_notice=not in_menu and model.state.mode=="garden" and not desktop_view.activity_open()
	if in_menu and canvas.x<100:canvas.x=active_box.size.x-40
	var padding=Vector2(12,1) if footer else Vector2(10,7) if small_mode() else Vector2(18,8)
	toast.autowrap_mode=TextServer.AUTOWRAP_OFF if footer else TextServer.AUTOWRAP_WORD_SMART
	toast.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS if footer else TextServer.OVERRUN_NO_TRIMMING
	var arcade_tip=arcade_achievement_slot() and toast.text.begins_with("成就达成")
	var max_width=166.0 if arcade_tip else canvas.x if in_menu else canvas.x-12 if compact else minf(canvas.x-24,420 if small_mode() else 1160)
	var font=toast.get_theme_font("font");var natural_width=0.0
	for line in toast.text.split("\n"):natural_width=maxf(natural_width,font.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x)
	var width=ceilf(minf(natural_width,max_width-padding.x*2))
	toast.add_theme_font_size_override("font_size",font_size)
	# Shape at the new width before measuring height. Label also includes the
	# theme's line spacing, and its previous width may have been much narrower.
	toast.size=Vector2(width,0)
	var text_height=ceilf(toast.get_minimum_size().y)
	toast.size=Vector2(width,text_height)
	var extent=Vector2(width,text_height)+padding*2
	var position_value=Vector2((canvas.x-extent.x)*.5,canvas.y-extent.y-1 if footer else canvas.y-extent.y-2)
	if in_menu:
		position_value.y=0
		menu_notice_slot.custom_minimum_size.y=extent.y
		menu_notice_slot.visible=toast.visible
	else:
		if small_mode():position_value.y=343 if arcade_tip else 4 if compact else 50 if garden_notice else 184
		if not footer:position_value.y=clampf(position_value.y,4,maxf(4,canvas.y-extent.y-4))
	toast_back.position=position_value.round();toast_back.size=extent;toast_back.visible=toast.visible
	if in_menu:
		if companion_menu.visible:place_companion_menu.call_deferred()
		else:fit_content_modal()
	toast.position=toast_back.position+padding
func switch_mode(mode: String) -> void:
	if not editor_test_backup.is_empty():notify("关卡验证不会写入进度，请先返回编辑器结束验证。");return
	if mode=="desktop":mode="garden"
	if not mode in ["main","garden","pet","typing"] or mode==model.state.mode:return
	sync_typing_input(false)
	if mode=="typing":
		desktop_view.pressed=false
		desktop_view.dragging=false
	cancel_aim();pending_food="";main_view.cancel_drag();model.camp_goals.end_pet()
	if mode=="typing" and model.state.battle.phase=="battle":paused=true
	var win=current_window();model.state.settings["main_window" if not small_mode() else "companion_window"]={"size":[win.size.x,win.size.y],"position":[win.position.x,win.position.y],"dpi":DisplayServer.screen_get_dpi(win.current_screen)}
	if not small_mode():main_size=win.size;main_position=win.position
	close_modal();minimized_to_tray=false;companion_minimized=false;model.state.mode=mode;apply_mode();commit()
	if mode=="main" and model.state.battle.phase=="reward":show_reward()
	elif mode=="main" and model.state.battle.phase in ["victory","defeat"]:show_result()
func apply_mode() -> void:
	if applying_window:return
	applying_window=true
	if tray != null:
		tray.visible = minimized_to_tray
	var small=small_mode();var win=companion_window
	if minimized_to_tray:
		sync_typing_input(false)
		companion_window.hide()
		park_main_window()
		applying_window=false
		return
	if desktop_view.activity_open() and not "失败" in toast.text:toast_time=0;toast.visible=false;toast_back.visible=false
	desktop_view.refresh()
	if small:
		# Layout changes do not need to reapply the main window's native flags.
		park_main_window();companion_root.visible=true
		if win.always_on_top!=model.state.settings.topmost:win.always_on_top=model.state.settings.topmost
		set_companion_unfocusable(not desktop_view.activity_open())
		var arcade_open: bool=desktop_view.activity_open()
		win.borderless=not arcade_open
		win.unresizable=not arcade_open
		win.transparent=not arcade_open
		win.transparent_bg=not arcade_open and not model.state.settings.compatibility
		var logical=Vector2i(480,300) if model.state.mode=="garden" else Vector2i(160,192)
		if typing_mode():logical=desktop_view.TypingView.CANVAS
		if arcade_open:logical=Vector2i(320,240)
		if arcade_open and (model.camp_goals.Arcade.is_modern(model.state.camp.activity) or model.state.camp.get("activity_result",{}).get("version")==4):logical=Vector2i(480,400)
		if arcade_open and model.camp_goals.Arcade.Slots.is_slot(model.state.camp.activity):logical=desktop_view.SlotView.CANVAS
		win.content_scale_mode=Window.CONTENT_SCALE_MODE_CANVAS_ITEMS;win.content_scale_aspect=Window.CONTENT_SCALE_ASPECT_KEEP
		win.content_scale_size=logical;companion_root.size=Vector2(logical);desktop_view.size=Vector2(logical)
		win.min_size=logical if arcade_open else Vector2i.ZERO
		var area=DisplayServer.screen_get_usable_rect(win.current_screen)
		var preferred:=arcade_scale() if desktop_view.activity_open() else companion_scale("pet" if typing_mode() else model.state.mode)
		var factor=minf(preferred,minf(area.size.x/float(logical.x),area.size.y/float(logical.y)))
		win.size=Vector2i(Vector2(logical)*factor)
		if arcade_open:
			var saved_extent: Array=model.state.settings.get("arcade_window_sizes",{}).get(str(logical),[])
			if saved_extent.size()==2:win.size=Vector2i(saved_extent[0],saved_extent[1]).min(area.size-Vector2i(0,40)).max(logical)
		var saved=model.state.settings.companion_window
		if not win.visible:
			win.position=Vector2i(saved.position[0],saved.position[1]) if saved.has("position") else DisplayServer.screen_get_usable_rect().end-win.size-Vector2i(24,32)
		if win.mode!=Window.MODE_WINDOWED:win.mode=Window.MODE_WINDOWED
		win.show();restore_companion_visibility()
	else:
		var main := get_window()
		var restoring := startup_restoring or not root.visible or main.mode == Window.MODE_MINIMIZED
		win.hide();root.show();main.unfocusable=false
		if native_root_hidden:
			boss_key.command("show")
			native_root_hidden=false
		if restoring:
			main.mode = Window.MODE_WINDOWED
			main.content_scale_size = Vector2i(1280,720)
			var area := DisplayServer.screen_get_usable_rect(main.current_screen)
			main.size = main_size.min(area.size-Vector2i(0,40)).max(Vector2i(1280,720))
			main.position = main_position
		focused=true
	clamp_window();desktop_view.refresh();main_view.refresh()
	if toast.visible:layout_notice()
	applying_window=false;update_passthrough()
func resize_companion() -> void:
	var factor=desktop_view.window_factor();var foot=Vector2(companion_window.position)+desktop_view.foot_position()*factor
	desktop_view.layout_key=""
	apply_mode()
	companion_window.position=Vector2i(foot-desktop_view.foot_position()*desktop_view.window_factor());clamp_window();update_passthrough()
func clamp_window() -> void:
	if companion_window==null:return
	if minimized_to_tray:return
	if is_instance_valid(window_drag_handle) and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):return
	var win=current_window();var screen=clampi(win.current_screen,0,DisplayServer.get_screen_count()-1);var area=DisplayServer.screen_get_usable_rect(screen)
	if win.mode==Window.MODE_MINIMIZED:return
	var target=Vector2i(clampi(win.position.x,area.position.x,maxi(area.position.x,area.end.x-win.size.x)),clampi(win.position.y,area.position.y,maxi(area.position.y,area.end.y-win.size.y)))
	if win.position!=target:win.position=target
	if companion_menu.visible:place_companion_menu()

func enable_window_drag(handle: Control, show_hint: bool = true) -> void:
	handle.mouse_filter = Control.MOUSE_FILTER_STOP
	handle.mouse_default_cursor_shape = Control.CURSOR_MOVE
	if show_hint:
		handle.tooltip_text = "按住左键拖动窗口"
	handle.gui_input.connect(window_drag_input.bind(handle))
	handle.tree_exiting.connect(func():
		if window_drag_handle == handle:
			window_drag_handle = null)

func window_drag_input(event: InputEvent, handle: Control) -> void:
	var window := handle.get_window()
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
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
func set_companion_unfocusable(value: bool) -> void:
	if companion_window==null or companion_window.unfocusable==value:return
	companion_window.unfocusable=value;restore_companion_visibility()
func flush_passthrough() -> void:
	passthrough_queued=false
	if companion_window==null or desktop_view==null:return
	if not small_mode():return
	if model.state.settings.compatibility or desktop_view.dragging:companion_window.mouse_passthrough_polygon=PackedVector2Array();return
	var polygon=desktop_view.input_polygon()
	if companion_window.mouse_passthrough_polygon!=polygon:companion_window.mouse_passthrough_polygon=polygon
func on_focus_exited() -> void:
	focused=false
func use_tool_slot(slot: int, quick: bool = false) -> void:
	if small_mode() or not model.is_s5() or model.state.battle.phase!="battle" or modal_open:return
	if model.state.battle.commands_left<=0:
		notify("主动技能次数用完了，守住本波后恢复 1 次")
		return
	if model.state.battle.food<model.ACTIVE_SKILL_FOOD_COST:
		notify("施放主动技能需要 %d 粮" % model.ACTIVE_SKILL_FOOD_COST)
		return
	var id: String=model.state.battle.tools[slot]
	if not quick and id not in ["whistle_focus","radish_aid"]:
		begin_aim(id)
		return
	var cursor=main_view.board.get_local_mouse_position()
	if not Rect2(Vector2.ZERO,main_view.board.size).has_point(cursor):cursor=Vector2.INF
	var target=model.quick_tool_target(id,cursor)
	cancel_aim()
	if target.is_empty():
		notify("还没有受伤的守卫" if id=="radish_aid" else "还没有可打击的敌人")
		return
	aim_tool=id
	confirm_aim(target.point,target.id)
	cancel_aim()

func begin_aim(id: String) -> void:
	if small_mode() or model.state.battle.phase!="battle" or modal_open or model.state.battle.get("commands_left",0)<=0:return
	if aim_tool==id:cancel_aim();return
	cancel_aim();aim_was_paused=paused;aim_tool=id
	main_view.queue_redraw()
func cancel_aim() -> void:
	if aim_tool.is_empty():return
	aim_tool=""
func confirm_aim(p: Vector2, target: int) -> void:
	if model.use_tool(aim_tool,p,target):
		var id=aim_tool;cancel_aim();present_events();commit("",{"whistle_focus":"s5_bean_burst","radish_aid":"aid_pop","bean_bomb":"s5_bean_burst","radish_decoy":"s5_decoy","grass_hedge":"s5_hedge"}.get(id,"click"))
	elif model.state.battle.food<model.ACTIVE_SKILL_FOOD_COST:notify("施放主动技能需要 %d 粮" % model.ACTIVE_SKILL_FOOD_COST)
	else:notify("没有有效目标 · 粮和次数保留")
func _process(dt: float) -> void:
	if main_view==null:return
	if not aim_tool.is_empty() and model.state.battle.phase!="battle":cancel_aim()
	poll_save()
	var presses := boss_key.poll()
	if not is_instance_valid(boss_key_capture) and not typing_keeps_plain_keys():
		for _press in range(presses):
			toggle_boss_key()
	if not applying_window:
		if small_mode() or minimized_to_tray:park_main_window()
		if not startup_restoring and not minimized_to_tray and current_window().mode==Window.MODE_MINIMIZED:call_deferred("minimize_to_tray")
	var win=current_window();var visible=win.visible and win.mode!=Window.MODE_MINIMIZED
	visible=visible and not minimized_to_tray
	sync_typing_input(typing_mode() and visible)
	audio.volume=model.state.settings.volume;audio.desktop_mute=model.state.settings.camp_mute or typing_mode();audio.desktop=small_mode();audio.current="battle" if not small_mode() and not paused and model.state.battle.phase=="battle" else "garden"
	if dt>2:accumulator=0;battle_clock.reset()
	else:
		if editor_test_backup.is_empty() and not typing_mode():
			var activity_running: bool = not model.state.camp.activity.is_empty()
			model.camp_tick(dt,visible)
			if activity_running and not model.state.camp.activity_result.is_empty():request_save()
		if not paused and not modal_open and (editor_layer==null or not editor_layer.visible) and model.state.battle.phase=="battle":battle_clock.accumulator=accumulator;battle_clock.advance(dt,speed,combat_step);accumulator=battle_clock.accumulator
	show_resource_changes()
	refresh_timer+=dt;save_timer+=dt;toast_time-=dt;toast.visible=toast_time>0;toast_back.visible=toast.visible
	if is_instance_valid(menu_notice_slot) and menu_notice_slot.visible!=toast.visible:
		menu_notice_slot.visible=toast.visible
		if companion_menu.visible:place_companion_menu.call_deferred()
	fit_content_modal()
	var tips: Array=model.state.profile.achievement_tips
	if visible and not typing_mode() and editor_test_backup.is_empty() and toast_time<=0 and not tips.is_empty() and (not desktop_view.activity_open() or arcade_achievement_slot()):
		var id=tips.pop_front()
		for entry in model.Progress.ACHIEVEMENTS:
			if entry[0]==id:notify("成就达成 · "+entry[1]);break
		request_save()
	window_check_timer+=dt
	if window_check_timer>=1:window_check_timer=0;clamp_window()
	if refresh_timer>=.1:refresh_timer=0;main_view.refresh();desktop_view.refresh();update_passthrough()
	if not small_mode():main_view.sync_actors()
	if save_timer>=5:save_timer=0;request_save()
func combat_step() -> bool:
	if model.state.battle.phase!="battle":return false
	model.tick();present_events()
	if model.state.battle.phase!="battle":
		if not commit(model.state.battle.get("feedback","守住了这一波"),"order"):return false
		if not small_mode():
			if model.state.battle.phase=="reward":show_reward()
			elif model.state.battle.phase in ["victory","defeat"]:show_result()
	return true

func present_events() -> void:
	for event in model.events:
		if event.kind=="s5_tide":audio.sound("s5_tide",false)
		elif event.kind=="s5_seal":audio.sound("s5_paper_seal",false)
		main_view.present(event)
	super.present_events()
	model.events=[]
func open_modal(title: String, body: String = "") -> Panel:
	reset_modal(root)
	var dim=ColorRect.new();dim.color=Color(.2,.12,.07,.35);dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);modal.add_child(dim)
	active_box=panel(modal,Rect2(80,35,1120,650),Color("fff3db"));active_box.mouse_filter=Control.MOUSE_FILTER_STOP
	label(active_box,title,Vector2(18,12),25)
	if not body.is_empty():var line=label(active_box,body,Vector2(18,56),18);line.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;line.size=Vector2(1084,160)
	get_window().unfocusable=false
	return active_box

func open_content_modal(title: String, dismiss: bool, width: float) -> VBoxContainer:
	reset_modal(root)
	var dim=ColorRect.new()
	dim.color=Color(.2,.12,.07,.35)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	modal.add_child(dim)
	active_box=panel(modal,Rect2(0,0,width,0),Color("fff3db"))
	active_box.mouse_filter=Control.MOUSE_FILTER_STOP
	content_layout=VBoxContainer.new()
	content_layout.position=Vector2(20,15)
	content_layout.size.x=width-40
	content_layout.add_theme_constant_override("separation",12)
	active_box.add_child(content_layout)
	label(content_layout,title,Vector2.ZERO,25)
	content_scroll=ScrollContainer.new()
	content_scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	content_scroll.follow_focus=true
	content_layout.add_child(content_scroll)
	content_body=VBoxContainer.new()
	content_body.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	content_body.add_theme_constant_override("separation",10)
	content_scroll.add_child(content_body)
	menu_notice_slot=Control.new()
	menu_notice_slot.mouse_filter=Control.MOUSE_FILTER_IGNORE
	menu_notice_slot.hide()
	content_layout.add_child(menu_notice_slot)
	modal_actions=HBoxContainer.new()
	modal_actions.add_theme_constant_override("separation",10)
	content_layout.add_child(modal_actions)
	if dismiss:
		modal_actions.alignment=BoxContainer.ALIGNMENT_END
		var close_button=button(modal_actions,"返回游戏",Rect2(),close_modal)
		close_button.custom_minimum_size=Vector2(128,42)
	if toast.visible:layout_notice()
	fit_content_modal.call_deferred()
	return content_body

func fit_content_modal() -> void:
	if not is_instance_valid(content_layout):return
	var notice_height=menu_notice_slot.custom_minimum_size.y+12 if menu_notice_slot.visible else 0.0
	var header_height=content_layout.get_child(0).get_combined_minimum_size().y
	var action_height=modal_actions.get_combined_minimum_size().y
	var chrome=30.0+24.0+notice_height+header_height+action_height
	var body_height=minf(content_body.get_combined_minimum_size().y,maxf(44.0,660.0-chrome))
	var height=chrome+body_height
	content_scroll.custom_minimum_size.y=body_height
	content_layout.size.y=height-30.0
	active_box.size.y=height
	active_box.position=((modal.size-active_box.size)*.5).round()

func confirm(message: String, action: Callable) -> void:
	var body=s4_menu.page("确认",false,false,460)
	s4_menu.info_card(body,"请确认操作",message)
	var row=modal_actions
	s4_menu.menu_button(row,"确认",func():close_modal();action.call(),"confirm_button")
	s4_menu.menu_button(row,"取消",close_modal,"cancel_button")

func open_companion_menu(title: String, dismiss: bool, height: int, show_quit: bool = false) -> VBoxContainer:
	reset_modal(companion_menu)
	menu_height=height
	menu_dismissible=dismiss
	companion_menu.title=title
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
	layout.add_child(HSeparator.new())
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
	menu_notice_slot=Control.new()
	menu_notice_slot.hide()
	menu_notice_slot.mouse_filter=Control.MOUSE_FILTER_IGNORE
	layout.add_child(menu_notice_slot)
	modal_actions=HBoxContainer.new()
	modal_actions.alignment=BoxContainer.ALIGNMENT_END
	modal_actions.add_theme_constant_override("separation",10)
	layout.add_child(modal_actions)
	if dismiss:
		if show_quit:
			var quit_button := button(modal_actions, "退出游戏", Rect2(), quit_game)
			quit_button.name = "QuitGameButton"
			quit_button.tooltip_text = "保存进度并退出游戏"
			quit_button.custom_minimum_size = Vector2(140, 44)
			quit_button.theme_type_variation = "CompanionMenuButton"
		var close_button := button(modal_actions,"返回游戏",Rect2(),close_modal)
		close_button.custom_minimum_size=Vector2(140,44)
		close_button.theme_type_variation="CompanionMenuButton"
	if not companion_menu.visible:
		companion_menu.show()
		companion_menu.grab_focus()
	if toast.visible:layout_notice()
	place_companion_menu.call_deferred()
	return list

func place_companion_menu() -> void:
	var screen := companion_menu.current_screen if menu_moved else companion_window.current_screen
	var area := DisplayServer.screen_get_usable_rect(screen)
	if area.size.x<=0 or area.size.y<=0:
		area=Rect2i(0,0,1280,720)
	var scale := minf(1.25,minf(area.size.x/548.0,area.size.y/360.0))
	var desired_height=menu_height
	if is_instance_valid(companion_menu_body):
		var chrome=companion_menu_layout.get_combined_minimum_size().y-companion_menu_scroll.get_combined_minimum_size().y+40
		desired_height=clampi(ceili(chrome+companion_menu_body.get_combined_minimum_size().y),170,menu_height)
	var logical := Vector2i(mini(548,floori(area.size.x/scale)),mini(desired_height,floori(area.size.y/scale)))
	var extent := Vector2i((Vector2(logical)*scale).floor())
	var location := companion_menu.position
	if not menu_moved:
		var owner := Rect2i(companion_window.position,companion_window.size)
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
		if toast.visible and is_instance_valid(menu_notice_slot):layout_notice()
	if companion_menu.size!=extent:companion_menu.size=extent
	if companion_menu.position!=location:companion_menu.position=location

func on_menu_input(event: InputEvent) -> void:
	if event is InputEventKey and handle_boss_key(event):
		companion_menu.set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_ESCAPE:
		call_deferred("dismiss_companion_menu")

func dismiss_companion_menu() -> void:
	if companion_menu.visible and menu_dismissible:close_modal()

func dismiss_unfocused_menu() -> void:
	if shop_open():return
	if not companion_menu.has_focus():dismiss_companion_menu()

func reset_modal(host: Node) -> void:
	cancel_aim()
	if not modal_open:
		toast_time=0
		toast.hide()
		toast_back.hide()
	reward_buttons=[]
	clear_modal_contents()
	if host!=companion_menu:companion_menu.hide()
	if modal.get_parent()!=host:modal.reparent(host,false)
	modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	modal_open=true
	modal.show()

func clear_modal_contents() -> void:
	if is_instance_valid(boss_key_capture):
		boss_key_capture=null
		boss_key.configure(boss_binding())
	modal_open=false
	if is_instance_valid(menu_notice_slot):
		if toast.get_parent()==menu_notice_slot:layout_notice()
		menu_notice_slot=null
	for child in modal.get_children():
		modal.remove_child(child)
		child.queue_free()
	active_box=null
	content_layout=null;content_scroll=null;content_body=null;modal_actions=null
	companion_menu_layout=null;companion_menu_body=null;companion_menu_scroll=null

func close_modal() -> void:
	if modal==null:return
	clear_modal_contents()
	modal.hide()
	companion_menu.hide()
	update_passthrough()
func show_reward() -> void:s4_menu.reward()
func start_or_resume() -> void:
	if modal_open:return
	if not model.is_s5():super.start_or_resume();return
	var b=model.state.battle
	if b.phase=="goal":model.complete_goal();notify("请收获成熟作物，目标不再推进生长" if b.phase=="goal" else "目标已结算");return
	if b.phase=="reward":show_reward();return
	if b.phase in ["victory","defeat"]:show_result();return
	if b.phase=="prep":
		if not model.start_wave():notify("先在草垫上放置至少一位能攻击的伙伴，再开始守护");return
		var active_lanes := {}
		for spawn in model.wave_queue():
			active_lanes[spawn.lane]=true
			if spawn.enemy in model.rules.enemy_families_added and not spawn.enemy in model.state.settings.seen_enemies:model.state.settings.seen_enemies.append(spawn.enemy)
		paused=false;accumulator=0;commit("第%d波开始 · %d路来敌" % [b.wave+1,active_lanes.size()],"night")
	elif b.phase=="battle":paused=not paused;accumulator=0;commit()
func show_result() -> void:
	var b=model.state.battle;var won=b.phase=="victory";var body=s4_menu.page("今夜守住了" if won else "调整布阵，再来一次",false,false,650)
	var summary=s4_menu.info_card(body,model.level().name,"路线 %s · 赶走 %d 位 · 漏菜 %d 位" % [b.get("route",{}).get("recipe_id","原阶段"),b.kills,b.leaks],art.texture("s4_report"),Color("e7edce") if won else Color("f9e8de"))
	if model.is_s5():s4_menu.text(summary,{"survive":"仓库生命 %d/10" % b.hp,"harvest":"真实收获 %d/2株" % b.harvest_count,"escort":"运菜车 %d/6" % b.goal.cart.hp,"dual":"上下路粮筐 "+str(b.goal.hp)}[b.goal.kind],20)
	var feedback: String=b.get("feedback","")
	if won and (b.has("coins_earned") or model.state.profile.last_coin_mission==b.id):
		s4_menu.text(summary,"通关金币 +%d  ·  余额 %d" % [model.Progress.CLEAR_COINS,model.state.profile.coins],21)
	if not feedback.is_empty():s4_menu.text(summary,feedback)
	if not won and model.is_s5() and b.goal.result=="failed_harvest":s4_menu.info_card(body,"下次出征的生产准备","初始萝卜后仍须播种；最终清场不会再推进生长。")
	s4_menu.menu_button(modal_actions,"原路重试",func():
		var previous=b.duplicate(true)
		if model.start_mission(false,previous.level,previous.get("modifier",""),previous.get("elite",false),true):close_modal();paused=false;main_view.rebuild();commit("原路重试，重新布阵"))
	s4_menu.menu_button(modal_actions,"关卡与重玩",show_levels)
	var next=next_level_id()
	if won and not next.is_empty():s4_menu.menu_button(modal_actions,"下一关",func():mission_prompt(next))
	s4_menu.menu_button(modal_actions,"回小院",func():switch_mode("garden"))
func new_mission(assist: bool, level_id: String = "") -> void:
	if level_id.is_empty():level_id=model.state.battle.level
	var configured=s4_menu.pending_level==level_id
	if model.start_mission(assist,level_id,s4_menu.pending_modifier if configured else "",s4_menu.pending_elite if configured else false):paused=false;accumulator=0;close_modal();main_view.rebuild();apply_mode();commit("收获成熟萝卜，再选择伙伴和草垫布阵")
	else:notify(model.last_error if not model.last_error.is_empty() else "关卡或补给条件不满足")
func hide_desktop() -> void:
	call_deferred("minimize_to_tray")
func scale_slider(body: VBoxContainer, title: String, mode: String, minimum: float, maximum: float) -> void:
	var value_label=s4_menu.text(body,title+" · %d%%" % roundi(companion_scale(mode)*100),14 if small_mode() else 18)
	var slider=HSlider.new();slider.name=mode+"_scale_slider";slider.min_value=minimum;slider.max_value=maximum;slider.step=.05;slider.value=companion_scale(mode);slider.custom_minimum_size=Vector2(190,32);body.add_child(slider)
	if small_mode():slider.theme_type_variation="CompanionMenuSlider"
	slider.value_changed.connect(func(value):value_label.text=title+" · %d%%" % roundi(value*100);set_companion_scale(mode,value))
func settings_toggle(parent: Container, title: String, key: String, description: String) -> void:
	var card=s4_menu.info_card(parent,title,description)
	var check=CheckBox.new()
	check.name="Setting_"+key
	check.text="已开启" if model.state.settings[key] else "已关闭"
	check.button_pressed=model.state.settings[key]
	check.custom_minimum_size.y=42
	if small_mode():check.theme_type_variation="CompanionMenuCheck"
	card.add_child(check)
	check.toggled.connect(func(on):
		model.state.settings[key]=on
		check.text="已开启" if on else "已关闭"
		commit("设置已更新")
		if key=="large_text":
			var scroll: ScrollContainer=companion_menu_scroll if small_mode() else content_scroll
			var offset=scroll.scroll_vertical
			refresh_text_size()
			open_settings(offset)
		elif key in ["topmost","compatibility"]:apply_mode())

func open_settings(scroll_offset: int = 0) -> void:
	var body=s4_menu.page("设置 · 三个模式共用",false,true,800)
	var shortcut=s4_menu.info_card(body,"老板键","按下快捷键可隐藏或恢复游戏窗口。",art.texture("settings_button"))
	var hotkey=Button.new()
	hotkey.name="BossKey"
	hotkey.text="老板键 · "+BossKey.label(boss_binding())
	hotkey.custom_minimum_size.y=42
	hotkey.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	hotkey.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	if small_mode():hotkey.theme_type_variation="CompanionMenuButton"
	shortcut.add_child(hotkey)
	hotkey.pressed.connect(func():
		boss_key_capture=hotkey
		boss_key.command("0 0")
		boss_key_capture.text="按下新的老板键 · 可组合 Ctrl、Alt、Shift、Win"
		boss_key_capture.grab_focus())
	s4_menu.choice(shortcut,"恢复老板键为 Esc",func():
		model.state.settings.boss_key=BossKey.DEFAULT.duplicate()
		boss_key.configure(boss_binding())
		commit()
		open_settings())
	var sizes=s4_menu.info_card(body,"窗口大小","小窗中可用 Ctrl＋滚轮调大小；两种模式分别保存。",art.texture("s5_mode_garden"))
	scale_slider(sizes,"小院大小","garden",.75,2.0)
	scale_slider(sizes,"桌宠大小","pet",.5,3.0)
	s4_menu.choice(sizes,"恢复默认大小",func():set_companion_scale("garden",2);set_companion_scale("pet",2);open_settings())
	var sound=s4_menu.info_card(body,"声音","调整游戏总音量；环境静音只作用于桌边模式。")
	var volume_label=s4_menu.text(sound,"音量 · %d%%" % roundi(model.state.settings.volume*100))
	var volume=HSlider.new()
	volume.name="VolumeSlider"
	volume.min_value=0;volume.max_value=1;volume.step=.05;volume.value=model.state.settings.volume
	volume.custom_minimum_size=Vector2(200,32)
	sound.add_child(volume)
	volume.value_changed.connect(func(v):model.state.settings.volume=v;volume_label.text="音量 · %d%%" % roundi(v*100))
	volume.drag_ended.connect(func(_changed):commit("音量已保存"))
	if small_mode():volume.theme_type_variation="CompanionMenuSlider"
	settings_toggle(body,"桌边环境静音","camp_mute","在小院与桌宠模式中关闭环境声音。")
	var options=s4_menu.card_grid(body,2)
	for entry in [
		["减少动作","reduced_motion","减少装饰动作与表现。"],
		["大字号","large_text","放大界面文字，长内容可滚动查看。"],
		["小窗置顶","topmost","让小院与桌宠窗口保持在其他窗口上方。"],
		["轻松陪玩","easy_play","新开小游戏时使用更轻松的辅助规则。"],
		["新规则引导","tutorial","开启新规则的操作提示。"],
		["透明兼容底板","compatibility","为透明窗口显示兼容底板。"]
	]:settings_toggle(options,entry[0],entry[1],entry[2])
	var help=s4_menu.info_card(body,"帮助与工具","重看小院和桌宠操作说明，或编辑百夜守田关卡。")
	s4_menu.choice(help,"重看生活引导",s4_menu.guide)
	if not small_mode():s4_menu.choice(help,"地图编辑器 · 100关",func():open_editor())
	var session=s4_menu.info_card(body,"托盘与退出","隐藏后可从系统托盘恢复；退出时保存进度。")
	s4_menu.choice(session,"隐藏到托盘",func():call_deferred("minimize_to_tray"))
	s4_menu.choice(session,"退出并保存",quit_game)
	if scroll_offset>0:
		var scroll: ScrollContainer=companion_menu_scroll if small_mode() else content_scroll
		scroll.set_deferred("scroll_vertical",scroll_offset)

func show_codex() -> void:
	var body=s4_menu.page("伙伴与来客图鉴",false,true,800)
	s4_menu.text(body,"守卫",20)
	var guard_cards=s4_menu.card_grid(body,2)
	for g in model.data.guardians:
		var definition=model.definition(g.id)
		var stats=model.stats(g.id) if not definition.is_empty() else g
		var detail="%d粮 · 生命%d · 范围%d" % [stats.cost,stats.hp,stats.radius]
		var role=definition.get("role",g.get("role",""))
		if state_v2_codex():role+="\n"+definition.skill.trigger
		if not g.id in model.state.profile.unlocked:role+=" · "+model.guard_unlock_hint(g.id)
		s4_menu.info_card(guard_cards,g.name,detail+"\n"+role,art.portrait(g.id))
	s4_menu.text(body,"来客",20)
	var enemy_cards=s4_menu.card_grid(body,2)
	for original in model.data.enemies:
		var enemy=model.definition(original.id,false) if state_v2_codex() else original
		var detail=enemy.get("rule",enemy.get("role","沿所在线路向基地行进"))
		if state_v2_codex():detail="生命%d · 移速%d · %d物理伤害 / %.2f秒\n物抗%d%% / 术抗%d%% · 漏怪%d\n%s\n应对：%s" % [enemy.hp,enemy.speed,enemy.damage,enemy.interval_ticks*.05,enemy.physical_resist_pct,enemy.arcane_resist_pct,enemy.leak,enemy.skill,enemy.counter]
		s4_menu.info_card(enemy_cards,enemy.name,detail,art.portrait(enemy.get("actor",enemy.id)))
	s4_menu.choice(body,"查看下一波来客",s4_menu.encounter)

func refresh_text_size() -> void:
	ui_theme.default_font_size=20 if model.state.settings.large_text else 18;main_view.rebuild();desktop_view.refresh()
	ui_theme.set_font_size("font_size","CompanionMenuButton",21 if model.state.settings.large_text else 19)
	if toast.visible:layout_notice();update_passthrough()
func _input(event: InputEvent) -> void:
	if event is InputEventKey and handle_boss_key(event):
		get_viewport().set_input_as_handled()
		return
	if editor_layer!=null and editor_layer.visible and not modal_open:return
	if event is InputEventKey and event.pressed and not event.echo:
		var focus=current_window().gui_get_focus_owner()
		if focus is LineEdit or focus is TextEdit:return
		if small_mode() and desktop_view.activity_open() and not modal_open:
			return
		if event.keycode==KEY_ESCAPE:
			if not aim_tool.is_empty():cancel_aim()
			elif modal_open:
				if small_mode():dismiss_companion_menu()
				else:close_modal()
			elif not main_view.selected.is_empty():main_view.cancel_drag()
			elif not small_mode():paused=not paused;main_view.refresh()
			get_viewport().set_input_as_handled();return
		if modal_open and not reward_buttons.is_empty() and model.state.battle.phase=="reward" and not small_mode():s4_menu.reward_key(event);return
		if not modal_open and not small_mode():
			if event.keycode==KEY_SPACE:start_or_resume()
			if event.keycode in [KEY_Q,KEY_W] and model.is_s5():use_tool_slot(0 if event.keycode==KEY_Q else 1,true)
			if event.keycode in [KEY_SPACE,KEY_Q,KEY_W]:get_viewport().set_input_as_handled()
func show_levels() -> void:campaign_view.show_levels()
func choose_seed(index: int=0,desktop: bool=false) -> void:
	if (desktop and model.state.camp.crop) or (not desktop and model.state.battle.plots[index]>=0):notify("这块田已有作物，收获后再换种子");return
	var body=s4_menu.page("换种并播种 · 之后左键沿用此种子",false,true,760)
	var current: String=model.state.camp.crop_id if desktop else model.state.battle.plot_crops[index]
	s4_menu.info_card(body,"选择作物","点卡片内的按钮立即播种；之后左键空田会沿用所选种子。"+("小院可见在线时才会生长。" if desktop else "每守住一波推进生长。"),art.texture("sprout_icon"))
	var seeds=s4_menu.card_grid(body,3)
	for id in model.state.profile.crops:
		var crop_id=id;var spec=model.crop(id)
		var detail="%d 秒成熟" % spec.desktop_seconds if desktop else "%d 波成熟 · 收获 %d 粮" % [spec.main_waves,spec.main_food]
		if crop_id==current:detail+="\n当前沿用的种子"
		var packet = cosmetic_visuals.scene_image(model.state.profile, "scene_seed", id)
		var card=s4_menu.info_card(seeds,model.crop_name(id),detail,packet,Color("e7edce") if crop_id==current else Color("fff9eb"))
		s4_menu.choice(card,"播种"+model.crop_name(id),func():
			var result=model.camp_farm(crop_id) if desktop else model.farm(index,false,crop_id)
			close_modal();commit(result,"sow"))
func next_level_id() -> String:
	var id=model.state.battle.get("level","")
	if id.begins_with("G"):
		var next="G%03d" % (id.substr(1).to_int()+1)
		return next if model.campaign.is_campaign(next) and model.available_level(next) else ""
	return super.next_level_id()
func mission_prompt(level_id: String="") -> void:
	if level_id.is_empty():level_id=model.state.battle.level
	if not model.available_level(level_id):notify("先守住上一关");return
	campaign_view.enter(level_id)
func open_editor(id: String="G001") -> void:
	close_modal()
	toast_time=0;toast.visible=false;toast_back.visible=false
	if not editor_test_backup.is_empty():model.state=editor_test_backup;editor_test_backup={};main_view.rebuild()
	if small_mode():switch_mode("main")
	if editor_layer!=null:
		editor_layer.show();main_view.hide();return
	editor_current_id=id;editor_layer=MapEditor.new();root.add_child(editor_layer);editor_layer.setup(self,id);main_view.hide()
func close_editor() -> void:
	close_modal()
	if editor_layer!=null:editor_layer.queue_free();editor_layer=null
	main_view.show();main_view.refresh();show_levels()
func start_editor_test(draft: Dictionary) -> void:
	var issue=model.Campaign.validate(draft)
	if not issue.is_empty():notify(issue);return
	if not flush_save():show_storage_problem();return
	editor_test_backup=model.state.duplicate(true);editor_current_id=draft.id
	var old=model.campaign.levels[draft.id];model.campaign.levels[draft.id]=draft.duplicate(true);model.campaign.install(model)
	model.state=model.state.duplicate(true)
	for number in range(1,draft.id.substr(1).to_int()):
		var id="G%03d" % number
		if not id in model.state.profile.cleared:model.state.profile.cleared.append(id);model.unlock_clear(id)
	var ok=model.start_mission(false,draft.id)
	model.campaign.levels[draft.id]=old;model.campaign.install(model)
	if not ok:model.state=editor_test_backup;editor_test_backup={};notify("无法开始验证");return
	editor_layer.hide();close_modal();main_view.show();main_view.rebuild();paused=false;notify("关卡验证 · 不写入玩家进度，底部可返回编辑器")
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

func open_shop() -> void:
	if not cosmetic_visuals.ready():
		notify("商城素材正在制作，当前未开放购买。")
		return
	if not model.state.camp.activity.is_empty():return
	main_view.cancel_drag()
	reset_modal(companion_menu if small_mode() else root)
	if small_mode():
		menu_height=760;menu_dismissible=true;companion_menu.title="萝卜小铺";place_companion_menu();companion_menu.show()
	else:
		var dim=ColorRect.new();dim.color=Color(.2,.12,.07,.3);dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);modal.add_child(dim)
	shop_view=ShopView.new();shop_view.theme=ui_theme;modal.add_child(shop_view);shop_view.setup(self)
