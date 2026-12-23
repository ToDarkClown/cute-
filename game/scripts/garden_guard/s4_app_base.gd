extends Node
const Model = preload("res://scripts/garden_guard/s5_model.gd")
const Store = preload("res://scripts/garden_guard/save_store.gd")
const Art = preload("res://scripts/garden_guard/art_library.gd")
const MAIN_VIEW_PATH = "res://scripts/garden_guard/main_view.gd"
const DESKTOP_VIEW_PATH = "res://scripts/garden_guard/desktop_view.gd"
const Audio = preload("res://scripts/garden_guard/audio_service.gd")
const Menus = preload("res://scripts/garden_guard/s4_menus.gd")
const Clock = preload("res://scripts/garden_guard/battle_clock.gd")
var s4_menu: RefCounted
var battle_clock=Clock.new()
var model = Model.new()
var store = Store.new()
var art = Art.new()
var audio: Node
var root: Control
var main_view: Control
var desktop_view: Control
var modal: Control
var modal_open = false
var toast: Label
var toast_time = 0.0
var paused = false
var focused = true
var accumulator = 0.0
var save_timer = 0.0
var refresh_timer = 0.0
var main_size = Vector2i(1280,720)
var main_position = Vector2i(80,80)
var desktop_position = Vector2i(-1,-1)
var speed: float:
	get:return [1.0,1.5,2.0,3.0][model.state.settings.main_speed_index]
var ui_theme: Theme
var preview = false
var quitting = false
var decor_slot="A"

func _ready() -> void:
	get_tree().auto_accept_quit = false
	get_window().title="守住萝卜田"
	s4_menu=Menus.new(self)
	var args = OS.get_cmdline_user_args()
	preview = "--preview" in args
	if preview and "--qa-size" in args:
		var dimensions = args[args.find("--qa-size")+1].split("x")
		main_size = Vector2i(int(dimensions[0]),int(dimensions[1]))
	if preview and "--qa-large-text" in args: model.state.settings.large_text = true
	if "--test-user" in args: store.folder = "user://test_garden_guard"
	if preview and "--qa-all" in args:
		model.state.profile.unlocked=["bigmouth","healer","longneck","fog","mushroom","bell"];model.state.profile.crops=["daikon","leafy","edamame"];model.state.profile.third_plot=true
		for l in model.data.levels:model.state.profile.cleared.append(l.id);model.unlock_clear(l.id)
	if preview and "--qa-level" in args:model.start_mission(false,args[args.find("--qa-level")+1])
	var loaded = store.load_state() if not preview else null
	if loaded != null: model.state = loaded
	if model.state.settings.has("main_window"):
		var saved = model.state.settings.main_window
		main_size = Vector2i(saved.size[0],saved.size[1]); main_position = Vector2i(saved.position[0],saved.position[1])
	if model.state.settings.has("desktop_position"):
		var saved = model.state.settings.desktop_position; desktop_position = Vector2i(saved[0],saved[1])
	if model.state.battle.is_empty(): model.start_mission()
	paused = model.state.battle.phase == "battle"
	ui_theme = Theme.new(); ui_theme.default_font = load("res://assets/fonts/noto_sans_cjk_sc_regular.otf"); ui_theme.default_font_size = 20 if model.state.settings.large_text else 18
	for type in ["Label","Button","CheckBox"]: ui_theme.set_color("font_color",type,Color("795247"))
	for type in ["font_hover_color","font_pressed_color","font_focus_color","font_hover_pressed_color"]: ui_theme.set_color(type,"Button",Color("795247"))
	ui_theme.set_color("font_disabled_color","Button",Color("a68d76"))
	# Tooltips use their own panel/label theme; the default dark popup made the
	# inherited brown text almost invisible and could lose the Chinese font.
	ui_theme.set_font("font","TooltipLabel",ui_theme.default_font)
	ui_theme.set_font_size("font_size","TooltipLabel",ui_theme.default_font_size)
	ui_theme.set_color("font_color","TooltipLabel",Color("493126"))
	ui_theme.set_color("font_shadow_color","TooltipLabel",Color(0,0,0,0))
	var tooltip_style=StyleBoxFlat.new();tooltip_style.bg_color=Color("fff3db");tooltip_style.border_color=Color("795247")
	tooltip_style.set_border_width_all(2);tooltip_style.set_corner_radius_all(8)
	tooltip_style.content_margin_left=12;tooltip_style.content_margin_right=12;tooltip_style.content_margin_top=8;tooltip_style.content_margin_bottom=8
	ui_theme.set_stylebox("panel","TooltipPanel",tooltip_style)
	for type in ["normal","hover","pressed","focus","disabled"]:
		var style = StyleBoxFlat.new(); style.bg_color = Color("f5dfb8") if type == "normal" else Color("e6c493") if type == "hover" else Color("d6b18a") if type == "pressed" else Color("ecdfcb") if type == "disabled" else Color(0,0,0,0)
		style.border_color = Color("ab8267") if type != "focus" else Color("759968"); style.set_border_width_all(2); style.set_corner_radius_all(14); style.content_margin_left = 10; style.content_margin_right = 10
		ui_theme.set_stylebox(type,"Button",style)
	root = Control.new(); root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); root.theme = ui_theme; add_child(root)
	audio = Audio.new(); add_child(audio)
	main_view = load(MAIN_VIEW_PATH).new(); root.add_child(main_view); main_view.setup(self)
	desktop_view = load(DESKTOP_VIEW_PATH).new(); root.add_child(desktop_view); desktop_view.setup(self)
	modal = Control.new(); modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); modal.visible = false; root.add_child(modal)
	toast = label(root,"",Vector2(300,600),17); toast.add_theme_color_override("font_color",Color("fff5dc")); toast.add_theme_color_override("font_shadow_color",Color("795247")); toast.add_theme_constant_override("shadow_offset_x",2); toast.add_theme_constant_override("shadow_offset_y",2); toast.z_index = 50
	get_window().focus_exited.connect(on_focus_exited)
	get_window().focus_entered.connect(func(): focused = true)
	get_window().size_changed.connect(update_passthrough)
	if preview and "--camp" in args:
		model.state.mode = "desktop"; model.state.camp.crop = true; model.state.camp.remaining = 0.0
		for item in [["--qa-duty","guardian",model.state.profile.unlocked],["--qa-decor","decor",model.state.profile.decor],["--qa-crop","crop_id",model.state.profile.crops]]:
			if item[0] in args:
				var value=args[args.find(item[0])+1]
				if value in item[2]:model.state.camp[item[1]]=value
	if preview and "--qa-decor" in args:model.set_decor("A",model.state.camp.decor)
	apply_mode()
	if not store.error.is_empty(): show_storage_problem()
	elif model.state.battle.phase == "reward" and model.state.mode == "main": show_reward()
	if preview and "--reward" in args:
		model.state.battle.phase = "reward"; model.state.battle.wave = 1; model.state.battle.candidates = ["bite","herbs","food_bonus"]; show_reward()
	if preview and "--battle" in args:
		model.farm(0)
		if "--qa-all" in args:
			model.state.battle.food=12
			var pads={"M01":[0,2,3,1],"M02":[1,3,0,2],"M03":[2,4,5,3]}[model.state.battle.map]
			for i in range(4):model.place(["bigmouth","healer","longneck","fog"][i],pads[i])
		else:model.place("bigmouth",0);model.place("bigmouth",1);model.place("healer",2)
		model.start_wave()
		for i in range(400 if "--qa-all" in args else 225): model.tick()
		paused = true
	if preview and "--levels" in args:show_levels()
	if preview and "--ending" in args:model.state.battle.phase="victory";model.state.battle.wave=model.level().waves.size();show_result()
	if preview and "--seeds" in args:choose_seed(0,model.state.mode=="desktop")
	main_view.refresh();desktop_view.refresh();main_view.sync_actors()
	if "--capture" in args:
		await get_tree().process_frame
		await get_tree().process_frame
		var at = args.find("--capture")
		get_viewport().get_texture().get_image().save_png(args[at+1])
		audio.stop_all()
		await get_tree().create_timer(.12).timeout
		get_tree().quit()
	if "--smoke-test" in args:
		await get_tree().create_timer(6.0).timeout
		quit_game()

func panel(parent: Node, rect: Rect2, color: Color) -> Panel:
	var node = Panel.new(); node.position = rect.position; node.size = rect.size; node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style = StyleBoxFlat.new(); style.bg_color = color; style.border_color = Color("d8b895"); style.set_border_width_all(2); style.set_corner_radius_all(20); style.shadow_color = Color(.35,.2,.12,.07); style.shadow_size = 5
	node.add_theme_stylebox_override("panel",style); parent.add_child(node); return node

func label(parent: Node, text: String, pos: Vector2, font_size: int = 18) -> Label:
	var node = Label.new(); node.text = text; node.position = pos; node.add_theme_font_size_override("font_size",font_size+(2 if model.state.settings.large_text else 0)); node.mouse_filter = Control.MOUSE_FILTER_IGNORE; parent.add_child(node); return node

func picture(parent: Node, alias: String, rect: Rect2) -> TextureRect:
	var node = TextureRect.new(); node.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; node.texture = art.texture(alias); node.position = rect.position; node.size = rect.size; node.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED; node.mouse_filter = Control.MOUSE_FILTER_IGNORE; parent.add_child(node); return node

func button(parent: Node, text: String, rect: Rect2, action: Callable, alias: String = "") -> Button:
	var node = Button.new(); node.text = text; node.position = rect.position; node.size = rect.size; node.focus_mode = Control.FOCUS_ALL; node.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	if not alias.is_empty(): node.icon = art.texture(alias); node.expand_icon = true; node.add_theme_constant_override("icon_max_width",28)
	node.pressed.connect(action); parent.add_child(node); return node

func commit(message: String = "", sound_name: String = "click") -> bool:
	if not preview and not store.save(model.state):
		paused = true; notify("保存失败 · "+store.error); show_storage_problem(); return false
	if not message.is_empty(): notify(message)
	audio.sound(sound_name)
	main_view.refresh(); desktop_view.refresh()
	return true

func notify(message: String) -> void:
	if toast == null: return
	toast.text = message; toast_time = 3.5
	toast.position = Vector2(40,270) if model.state.mode == "desktop" else Vector2(320,600)
	toast.add_theme_font_size_override("font_size",13 if model.state.mode == "desktop" else 17)
	toast.visible = true

func on_focus_exited() -> void:
	focused = false
	if model.state.mode == "main" and model.state.battle.phase == "battle":
		paused = true; accumulator = 0; commit("窗口失焦 · 已暂停")

func switch_mode(mode: String) -> void:
	if mode == model.state.mode: return
	main_view.cancel_drag(); paused = true; accumulator = 0
	if model.state.mode == "main":
		main_size = get_window().size; main_position = get_window().position
		model.state.settings.main_window = {"size":[main_size.x,main_size.y],"position":[main_position.x,main_position.y]}
	else:
		desktop_position = get_window().position; model.state.settings.desktop_position = [desktop_position.x,desktop_position.y]
	model.state.mode = mode
	if not commit(): return
	close_modal(); apply_mode()
	if mode == "main" and model.state.battle.phase == "reward": show_reward()
	elif mode == "main": notify("现场已保留 · 点继续守护" if model.state.battle.phase == "battle" else "回到小院了")
	elif mode=="desktop" and not model.state.camp.guide_seen:s4_menu.guide();commit()

func apply_mode() -> void:
	var desktop = model.state.mode == "desktop"
	main_view.visible = not desktop; desktop_view.visible = desktop
	var win = get_window()
	win.mode = Window.MODE_WINDOWED
	win.borderless = desktop
	win.always_on_top = desktop and model.state.settings.topmost
	win.unfocusable = desktop and not modal_open
	win.transparent_bg = desktop and not model.state.settings.compatibility
	win.transparent = desktop and not model.state.settings.compatibility
	if desktop:
		get_tree().root.content_scale_size = Vector2i(480,300)
		win.size = Vector2i(Vector2(480,300)*model.state.settings.desktop_scale)
		if desktop_position.x < 0:
			var area = DisplayServer.screen_get_usable_rect(); desktop_position = area.end-win.size-Vector2i(20,30)
		win.position = desktop_position
		RenderingServer.set_default_clear_color(Color(0,0,0,0) if not model.state.settings.compatibility else Color("f7edda"))
	else:
		get_tree().root.content_scale_size = Vector2i(1280,720); win.size = main_size; win.position = main_position
		if model.state.settings.get("fullscreen",false): win.mode = Window.MODE_FULLSCREEN
		RenderingServer.set_default_clear_color(Color("f7edda"))
	clamp_window()
	update_passthrough()
	main_view.refresh(); desktop_view.refresh()

func clamp_window() -> void:
	var win = get_window(); var area = DisplayServer.screen_get_usable_rect(win.current_screen)
	win.position = Vector2i(clampi(win.position.x,area.position.x, maxi(area.position.x,area.end.x-win.size.x)),clampi(win.position.y,area.position.y,maxi(area.position.y,area.end.y-win.size.y)))

func update_passthrough() -> void:
	if model.state.mode != "desktop" or modal_open or model.state.settings.compatibility:
		DisplayServer.window_set_mouse_passthrough(PackedVector2Array()); return
	var factor = minf(get_window().size.x/480.0,get_window().size.y/300.0)
	var letterbox = (Vector2(get_window().size)-Vector2(480,300)*factor)/2
	var polygon = PackedVector2Array()
	for p in [Vector2(8,178),Vector2(18,65),Vector2(96,65),Vector2(128,28),Vector2(428,28),Vector2(458,98),Vector2(478,142),Vector2(478,246),Vector2(458,270),Vector2(290,279),Vector2(36,258)]: polygon.append(p*factor+letterbox)
	DisplayServer.window_set_mouse_passthrough(polygon)

func hide_desktop() -> void:
	commit("已最小化 · 桌边计时暂停")
	get_window().mode = Window.MODE_MINIMIZED

func start_or_resume() -> void:
	if modal_open: return
	var b = model.state.battle
	if b.phase=="reward":show_reward();return
	if b.phase=="victory":
		var next=next_level_id()
		if next.is_empty():show_result()
		else:mission_prompt(next)
		return
	if b.phase=="defeat":show_result();return
	if b.phase == "prep":
		if model.is_s4() and model.state.settings.tutorial:
			for spawn in model.wave_queue():
				if spawn.enemy in model.rules.enemy_families_added and not spawn.enemy in model.state.settings.seen_enemies:
					model.state.settings.seen_enemies.append(spawn.enemy);commit()
					var spec=model.definition(spawn.enemy,false)
					var box=open_modal("新来客 · "+spec.name,spec.rule)
					var image=picture(box,"heart_icon",Rect2(300,190,110,110));image.texture=art.portrait(spec.actor)
					button(box,"知道了 · 开始本波",Rect2(480,340,230,44),func():close_modal();start_or_resume(),"play_button");return
		if model.start_wave(): paused = false; accumulator = 0; commit("守护开始", "night")
		else: notify("至少放一位能攻击的伙伴")
	elif b.phase == "battle":
		paused = not paused; accumulator = 0; commit("已暂停" if paused else "继续守护")

func _process(dt: float) -> void:
	if main_view == null: return
	audio.volume = model.state.settings.volume; audio.desktop_mute = model.state.settings.camp_mute; audio.desktop = model.state.mode == "desktop"
	audio.current = "battle" if model.state.battle.phase == "battle" and model.state.mode == "main" and not paused else "garden"
	var hidden = get_window().mode == Window.MODE_MINIMIZED or not get_window().visible
	if dt > 2:
		accumulator = 0
		if model.state.mode == "main" and model.state.battle.phase == "battle": paused = true; notify("长时间中断 · 点继续守护")
	else:
		model.camp_tick(dt,not hidden)
		if model.state.mode == "main" and focused and not hidden and not paused and not modal_open and model.state.battle.phase == "battle":
			battle_clock.accumulator=accumulator
			battle_clock.advance(dt,speed,combat_step)
			accumulator=battle_clock.accumulator
			if battle_clock.interrupted:paused=true;accumulator=0;commit("检测到画面卡顿 · 已自动暂停，点击即可继续")
	if hidden and model.state.mode == "main": paused = true
	save_timer += dt; refresh_timer += dt
	if save_timer >= 5:
		save_timer = 0
		if not preview and not store.blocked and not store.save(model.state): paused = true; show_storage_problem()
	if refresh_timer >= .25:
		refresh_timer = 0; main_view.refresh(); desktop_view.refresh()
	main_view.sync_actors()
	toast_time -= dt; toast.visible = toast_time > 0

func present_events() -> void:
	for event in model.events:
		if event.kind in ["split","burrow","shield","aid","objective"]:
			var p=Vector2(event.position[0],event.position[1]) if event.has("position") else main_view.nodes.get(event.get("to",event.get("id",-1))).position if main_view.nodes.has(event.get("to",event.get("id",-1))) else Vector2(500,270)
			if event.kind=="objective":notify("任务幼苗 -1 · 来客 #%d 越线" % event.from)
			else:play_s3_fx({"split":"fx_split_pop","burrow":"fx_burrow_dust","shield":"fx_shield_glint","aid":"fx_rescue_leaf"}[event.kind],p,{"split":"split_soft","burrow":"dig_soft","shield":"","aid":"aid_pop"}[event.kind],false)
		if event.kind in ["mushroom_attack","bell_pulse","facility"]:
			var p=Vector2(event.position[0],event.position[1])
			if event.kind=="mushroom_attack":
				play_s3_fx("fx_spore_burst",p,"spore_pop",false)
				var source=main_view.nodes.get(event.from)
				if source:
					var spore=picture(main_view.stage,"s3_spore_projectile",Rect2(source.position-Vector2(16,50),Vector2(32,32)))
					if model.state.settings.reduced_motion:spore.position=p-Vector2(16,50);fade_node(spore)
					else:
						var tween=battle_tween(spore);tween.tween_property(spore,"position",p-Vector2(16,50),.18);tween.tween_callback(spore.queue_free)
			elif event.kind=="bell_pulse":play_s3_fx("fx_bell_wave",p,"bell_chime",false)
			else:
				audio.sound("root_rustle" if event.facility=="root_trap" else "pod_snap",false)
				var fx_pos: Vector2 = main_view.facility_visual_position(int(event.slot)) if event.has("slot") and main_view.has_method("facility_visual_position") else p
				if event.facility=="pod_trap":play_s3_fx("fx_spore_burst",fx_pos,"",false)
		if event.kind == "leak":
			var lane_text:String="上路" if event.lane==0 else "下路"
			var shock:=Rect2(850,320,35,43)
			if main_view.has_method("trial_leak_feedback"):
				var visual:Dictionary=main_view.call("trial_leak_feedback",event)
				lane_text=visual.get("lane",lane_text);shock=visual.get("rect",shock)
			audio.sound("raid",false); notify("%s漏防 · 仓库 -%d" % [lane_text,event.amount])
			var img = picture(main_view.stage,"bunny_shock",shock); fade_node(img)
		elif event.kind in ["hit","heal"]:
			if event.kind=="heal" and event.get("snail",false):
				var snail_target=main_view.nodes.get(event.to)
				if snail_target:play_s3_fx("fx_heal_leaf",snail_target.position,"heal_blossom",false)
			var target = main_view.nodes.get(event.to)
			if target:
				var p = target.position
				var text = label(main_view.stage,("+" if event.kind == "heal" else "−")+str(event.amount),p-Vector2(8,65),18)
				if event.kind == "heal":
					text.modulate = Color("719b6c"); var img = picture(main_view.stage,"gg_heal_particle",Rect2(p-Vector2(34,62),Vector2(68,68))); fade_node(img)
					var healer = main_view.nodes.get(event.from)
					if healer:
						var beam = Line2D.new(); beam.points = PackedVector2Array([healer.position-Vector2(0,32),p-Vector2(0,30)]); beam.width = 3; beam.default_color = Color("9bb27a"); main_view.stage.add_child(beam); fade_node(beam)
				fade_node(text)
				var source=main_view.nodes.get(event.from)
				if event.kind=="hit" and source and source.actor=="longneck":
					var leaf=picture(main_view.stage,"leaf_projectile",Rect2(source.position-Vector2(16,35),Vector2(32,16)))
					if model.state.settings.reduced_motion:leaf.position=p-Vector2(16,35);fade_node(leaf)
					else:
						var flight=battle_tween(leaf);flight.tween_property(leaf,"position",p-Vector2(16,35),.18);flight.tween_callback(leaf.queue_free)
			audio.sound("care" if event.kind == "heal" else "guard",false)
		elif event.kind == "retreat":
			if main_view.has_method("sync_guard_animation") and main_view.nodes.has(event.id) and main_view.nodes[event.id].guard_animation != null:
				continue
			var actor=event.actor if not model.definition(event.actor,false).has("actor") else model.definition(event.actor,false).actor
			var node = preload("res://scripts/garden_guard/actor_view.gd").new(); node.setup(art,actor,.85); node.show_bar = false; node.position = Vector2(event.position[0],event.position[1]); node.set_pose("hurt"); main_view.stage.add_child(node); fade_node(node)

func battle_tween(node: CanvasItem) -> Tween:
	return node.create_tween()

func fade_node(node: CanvasItem) -> void:
	var tween = battle_tween(node).set_parallel(true)
	tween.tween_property(node,"modulate:a",0,.65)
	if not model.state.settings.reduced_motion: tween.tween_property(node,"position:y",node.position.y-20,.65)
	tween.chain().tween_callback(node.queue_free)

func open_modal(title: String, body: String = "") -> Panel:
	close_modal(); modal_open = true; modal.visible = true
	var desktop = model.state.mode == "desktop"
	var dim = ColorRect.new(); dim.color = Color(.25,.16,.1,.25); dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); modal.add_child(dim)
	var rect = Rect2(270,150,740,420) if not desktop else Rect2(18,10,444,280)
	var box = panel(modal,rect,Color("fff3db")); box.mouse_filter = Control.MOUSE_FILTER_STOP
	# Original popup texture retained as a soft ornamental backdrop.
	var image = picture(box,"popup_background",Rect2(Vector2.ZERO,rect.size)); image.modulate.a = .16
	label(box,title,Vector2(24,14),24 if not desktop else 19)
	if not body.is_empty():
		# Configure wrapping before entering the tree: an unwrapped Label caches
		# its long single-line minimum width and cannot shrink in the same frame.
		var text = Label.new()
		text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		text.position = Vector2(24,60); text.size = Vector2(rect.size.x-48,150)
		text.add_theme_font_size_override("font_size",(14 if desktop else 18)+(2 if model.state.settings.large_text else 0))
		text.mouse_filter = Control.MOUSE_FILTER_IGNORE; text.text = body; box.add_child(text)
	get_window().unfocusable = false; update_passthrough()
	return box

func close_modal() -> void:
	if modal == null: return
	for child in modal.get_children(): child.queue_free()
	modal.visible = false; modal_open = false
	get_window().unfocusable = model.state.mode == "desktop"
	update_passthrough()

func confirm(text: String, action: Callable) -> void:
	var box = open_modal("确认",text)
	var desktop = model.state.mode == "desktop"
	button(box,"确认",Rect2(30,210 if desktop else 330,170,42),func(): close_modal(); action.call(),"confirm_button")
	button(box,"取消",Rect2(225 if desktop else 520,210 if desktop else 330,170,42),close_modal,"cancel_button")

func show_reward() -> void:
	if model.is_s4():s4_menu.reward();return
	var box = open_modal("守住第%d波 · 选一项改良" % model.state.battle.wave,"这次出征有效，选择后可以换阵。")
	var ids = model.state.battle.candidates
	var effects={"bite":"大嘴伤害 +1","herbs":"医师回复 +1","repair":"仓库回复 2","double_block":"大嘴阻挡 +1（最多2）","thick_hide":"大嘴生命 +8并回复8","wide_heal":"医师范围 +30","leaf_edge":"长颈伤害 +1","quick_leaf":"长颈攻击间隔 ×0.9","thick_fog":"减速 +10%（最多50%）","wide_fog":"雾团范围 +25","harvest_bonus":"每格作物产粮 +1","food_bonus":"立刻获得 2粮","s3_spore_power":"孢子伤害 +1","s3_spore_area":"爆散半径 +18","s3_bell_range":"铃铛范围 +30","s3_bell_group":"受益人数 +1（最多4）"}
	var icons={"bite":"attack_icon","herbs":"heal_icon","repair":"shield_icon","double_block":"shield_icon","thick_hide":"heart_icon","wide_heal":"range_icon","leaf_edge":"range_icon","quick_leaf":"rapid_icon","thick_fog":"slow_icon","wide_fog":"slow_icon","harvest_bonus":"harvest_icon","food_bonus":"supply_satchel","s3_spore_power":"attack_icon","s3_spore_area":"s3_splash_icon","s3_bell_range":"range_icon","s3_bell_group":"s3_haste_icon"}
	for i in range(3):
		var id = ids[i]
		var spec=model.lookup(model.data.upgrades,id)
		var card=button(box,spec.name+"\n"+effects[id],Rect2(28+i*230,150,220,150),func():
			if model.choose_upgrade(id): close_modal(); commit("改良已收下", "order"),icons[id])
		card.add_theme_font_size_override("font_size",16)
	button(box,"缩到桌边",Rect2(475,336,235,44),func(): switch_mode("desktop"),"pause_button")

func show_result() -> void:
	var won = model.state.battle.phase == "victory"
	var final=won and model.state.battle.level=="L09"
	var message="营地补给 +1（最多3份）。"
	if won and model.state.battle.get("first_clear",false):message+=" 首次守住，已解锁："+", ".join(model.level().get("first_clear_unlocks",[])).replace("longneck","长颈哨兵").replace("leafy","叶菜").replace("edamame","毛豆").replace("third_plot","第三田").replace("fog","雾团守护").replace("camp_decor_","桌边摆件")
	if won and model.state.battle.level.begins_with("C"):message="营地补给 +1（最多3份）。"+(" 首通纪念章已收下，无战力加成。" if model.state.battle.get("first_clear",false) else " 已有纪念章保留，可随时重试。")
	if final:message="三处小院，九夜守望。大家围着萝卜仓安静坐下，最后一夜也平安过去了。八件小摆件与所有关卡都可以回来看。"
	var box = open_modal("大家都安心回家了" if final else "今夜，萝卜田守住了" if won else "换个阵型，再来一次", "仓库还剩 %d 点耐久 · 赶走 %d 位来客\n%s" % [model.state.battle.hp,model.state.battle.kills,message if won else "可收回伙伴重新配队；长颈覆盖远路，雾团延缓来客，医师照顾前排。"])
	button(box,"同种子重试 · 复用布阵",Rect2(25,270,260,44),func():
		var previous=model.state.battle.duplicate(true)
		if model.start_mission(false,previous.level,previous.get("modifier",""),previous.get("elite",false),true):
			for g in previous.guardians:
				if not model.place(g.actor,g.pad):model.state.battle.ghosts.append({"actor":g.actor,"pad":g.pad})
			paused=false;accumulator=0;close_modal();refresh_text_size();apply_mode();commit("同种子重试 · 缺粮的伙伴保留为预设"),"restart_button")
	picture(box,"bunny_portrait",Rect2(300,190,132,96))
	if won and model.state.battle.level.begins_with("C"):picture(box,model.level().badge,Rect2(440,190,80,80))
	if final:picture(box,"camp_decor_08",Rect2(440,190,100,100))
	var next=next_level_id()
	if won and not next.is_empty():
		button(box,"下一夜",Rect2(25,330,200,48),func():mission_prompt(next),"next_button")
	else:button(box,"回到小院",Rect2(25,330,200,48),close_modal,"next_button")
	button(box,"关卡与重玩",Rect2(265,330,200,48),show_levels,"restart_button")
	button(box,"去桌边",Rect2(505,330,200,48),func(): switch_mode("desktop"),"play_button")

func next_level_id() -> String:
	var current=model.state.battle.get("level","")
	# Challenges are independent branches and must not become the next story night.
	if not current.begins_with("L"):return ""
	for level in model.data.levels:
		if level.id.begins_with("L") and level.get("unlock_after")==current and model.available_level(level.id):return level.id
	return ""

func mission_prompt(level_id: String = "") -> void:
	if level_id.is_empty():level_id=model.state.battle.level
	if not model.available_level(level_id):notify("先守住上一关");return
	s4_menu.mission(level_id);return

func new_mission(assist: bool, level_id: String = "") -> void:
	if level_id.is_empty():level_id=model.state.battle.get("level","L01")
	var configured=s4_menu.pending_level==level_id
	if model.start_mission(assist,level_id,s4_menu.pending_modifier if configured else "",s4_menu.pending_elite if configured else false):
		paused = false; accumulator = 0; close_modal(); refresh_text_size();apply_mode();commit("新一夜，从收下萝卜开始")
	else:notify("暂时无法出征，请检查关卡解锁与补给")

func show_levels() -> void:
	paused=true;accumulator=0
	var box=open_modal("九夜守望与三项挑战")
	for i in range(model.data.levels.size()):
		var l=model.data.levels[i];var unlocked=model.available_level(l.id)
		var state_text="已守住" if l.id in model.state.profile.cleared else "可出征" if unlocked else "待通"+str(l.unlock_after)
		var card=button(box,l.id+" "+l.name+"\n%d波 / %d位 · %s" % [l.waves.size(),l.team_cap,state_text],Rect2(28+(i%3)*230,59+int(i/3)*74,220,68),func():mission_prompt(l.id),"")
		card.disabled=not unlocked;card.add_theme_font_size_override("font_size",16 if model.state.settings.large_text else 14)
		if l.get("badge","") in model.state.profile.badges:picture(card,l.badge,Rect2(2,2,24,24))
	button(box,"继续当前现场",Rect2(475,365,235,40),close_modal,"cancel_button")

func choose_seed(index: int = 0, desktop: bool = false) -> void:
	var choices=model.state.profile.crops
	if choices.size()==1:
		commit(model.camp_farm(choices[0]) if desktop else model.farm(index,false,choices[0]),"sow");return
	var box=open_modal("种下一点期待 · 选种子")
	for i in range(choices.size()):
		var id=choices[i];var spec=model.crop(id)
		var text=model.crop_name(id)+("\n%d秒 · 1份补给" % spec.desktop_seconds if desktop else "\n%d波 · %d粮" % [spec.main_waves,spec.main_food])
		var rect=Rect2(18+i*136,75,130,128) if desktop else Rect2(28+i*230,130,220,160)
		var pick=button(box,"" if desktop else text,rect,func():close_modal();commit(model.camp_farm(id) if desktop else model.farm(index,false,id),"sow"),"" if desktop else main_view.CROP_ART[id]);pick.add_theme_font_size_override("font_size",14 if desktop else 18)
		if desktop:
			picture(pick,main_view.CROP_ART[id],Rect2(45,8,40,43))
			var caption=label(pick,text,Vector2(0,58),14);caption.size=Vector2(130,55);caption.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	button(box,"取消",Rect2(300,230,116,36) if desktop else Rect2(550,340,160,42),close_modal,"cancel_button")

func camp_customization() -> void:
	var box=open_modal("值班伙伴与三槽布置")
	for i in range(model.state.profile.unlocked.size()):
		var id=model.state.profile.unlocked[i]
		var pick=button(box,model.lookup(model.data.guardians,id).name,Rect2(18+(i%3)*137,48+int(i/3)*38,132,34),func():model.state.camp.guardian=id;commit("值班伙伴已换好"),"")
		pick.icon=art.portrait(id);pick.expand_icon=true;pick.add_theme_constant_override("icon_max_width",28);pick.add_theme_font_size_override("font_size",13)
	for i in range(3):
		var slot=["A","B","C"][i];var item=model.state.camp.decor_slots[slot]
		var pick=button(box,slot+(" · 空" if item.is_empty() else " · 已摆")+(" ✓" if slot==decor_slot else ""),Rect2(18+i*137,126,132,32),func():decor_slot=slot;camp_customization(),"")
		pick.add_theme_font_size_override("font_size",13)
	for i in range(8):
		var id="camp_decor_%02d" % (i+1)
		var pick=button(box,"",Rect2(18+(i%4)*104,164+int(i/4)*38,98,34),func():
			if model.set_decor(decor_slot,id):commit("摆件已搬到"+decor_slot+"槽");camp_customization(),id)
		pick.disabled=not id in model.state.profile.decor;pick.tooltip_text="通关 L%02d 后获得 · 同件自动搬移" % (i+2)
	button(box,"清空所选槽",Rect2(24,244,145,30),func():model.set_decor(decor_slot,"");commit("该槽已清空");camp_customization(),"retreat_icon")
	button(box,"完成",Rect2(300,244,116,30),func():close_modal();commit("布置已保存"),"confirm_button")

func show_codex() -> void:
	var box=open_modal("小院伙伴图鉴")
	var tips={"bigmouth":"前排聚拢，配合蘑菇爆散","healer":"靠近前排，让伙伴恢复","longneck":"覆盖长路，持续点射","fog":"减慢来客，为攻击争取时间","mushroom":"搭配拦截，成群来客更合适","bell":"覆盖攻击伙伴，同类不叠乘"}
	for i in range(model.data.guardians.size()):
		var g=model.data.guardians[i];var unlocked=g.id in model.state.profile.unlocked
		var card=panel(box,Rect2(22+(i%2)*354,62+int(i/2)*94,342,88),Color("f3e1c0"))
		var face=picture(card,"heart_icon",Rect2(7,9,62,62));face.texture=art.portrait(g.id);face.modulate.a=1 if unlocked else .35
		label(card,g.name+" · %d粮 / 范围%d" % [g.cost,g.radius],Vector2(78,6),16)
		label(card,g.get("role","").left(10),Vector2(78,30),14)
		label(card,tips[g.id] if unlocked else "通关"+model.unlock_requirement(g.id)+"后解锁",Vector2(78,56),14)
	button(box,"返回布阵",Rect2(550,365,160,40),close_modal,"cancel_button")

func play_s3_fx(id: String, p: Vector2, sound: String, desktop: bool) -> void:
	if not sound.is_empty():audio.sound(sound,false)
	var fx=AnimatedSprite2D.new();fx.sprite_frames=art.effect_frames(id);fx.position=p-Vector2(0,28)
	(main_view.stage if not desktop else desktop_view).add_child(fx)
	if model.state.settings.reduced_motion:fx.frame=2;fx.speed_scale=0
	else:fx.play("play")
	if desktop:
		get_tree().create_timer(.4).timeout.connect(fx.queue_free)
	else:
		var lifetime := battle_tween(fx)
		lifetime.tween_interval(.4)
		lifetime.tween_callback(fx.queue_free)

func open_settings() -> void:
	if model.state.mode == "main" and model.state.battle.phase == "battle": paused = true; accumulator = 0
	var desktop = model.state.mode == "desktop"
	var box = open_modal("设置 · 守住萝卜田")
	var left = 24.0; var y = 62.0
	label(box,"音量",Vector2(left,y),16)
	var slider = HSlider.new(); slider.position = Vector2(84,y+3); slider.size = Vector2(200,22); slider.min_value = 0; slider.max_value = 1; slider.step = .05; slider.value = model.state.settings.volume; box.add_child(slider)
	slider.value_changed.connect(func(v): model.state.settings.volume = v)
	button(box,"",Rect2(300,y-5,38,34),func(): model.state.settings.volume = 0 if model.state.settings.volume > 0 else .65; close_modal(); open_settings(),"sound_on_button" if model.state.settings.volume > 0 else "sound_off_button")
	y += 39
	var options = [["桌边静音","camp_mute"],["减少动作","reduced_motion"],["大字号","large_text"],["桌边置顶","topmost"]]
	for i in range(options.size()):
		var item = options[i]; var check = CheckBox.new(); check.text = item[0]; check.button_pressed = model.state.settings[item[1]]; check.position = Vector2(left+(i%2)*195,y+int(i/2)*34); check.add_theme_font_size_override("font_size",16); box.add_child(check)
		check.toggled.connect(func(value): model.state.settings[item[1]] = value)
	y += 78
	if desktop:
		button(box,"尺寸",Rect2(22,y,85,34),func(): model.state.settings.desktop_scale = 1.5 if model.state.settings.desktop_scale == 1.0 else 1.0; apply_mode(),"")
		button(box,"透明/兼容",Rect2(115,y,128,34),func(): model.state.settings.compatibility = not model.state.settings.compatibility; apply_mode(),"")
		button(box,"伙伴/摆件",Rect2(250,y,164,34),camp_customization,"")
		button(box,"完成",Rect2(304,230,112,36),func(): close_modal(); commit("设置已保存"); apply_mode(),"confirm_button")
	else:
		label(box,"倍速请点主界面速度按钮",Vector2(24,235),14)
		button(box,"窗口 / 全屏",Rect2(193,225,190,42),func(): model.state.settings.fullscreen = not model.state.settings.get("fullscreen",false); get_window().mode = Window.MODE_FULLSCREEN if model.state.settings.fullscreen else Window.MODE_WINDOWED,"")
		button(box,"重试本关",Rect2(398,225,155,42),func(): close_modal(); mission_prompt(),"restart_button")
		button(box,"放弃出征",Rect2(565,225,150,42),func(): confirm("放弃当前守护并重新准备？已用补给不退还。",func(): new_mission(false)),"retreat_icon")
		label(box,"空格 暂停/继续 · B/H/L/F 选伙伴 · 1—9/0 守位 · Esc 取消\n桌边可见时按在线时间长大；最小化、退出与休眠不计时。\nBrown Bunny art assets by Haiyoooo · haiyoooo.itch.io\n原创 SVG/音频：Codex · 字体：Noto CJK / OFL",Vector2(24,285),14)
		button(box,"完成",Rect2(550,365,160,40),func(): close_modal(); commit("设置已保存"); refresh_text_size(); apply_mode(),"confirm_button")

func refresh_text_size() -> void:
	# Rebuild views so every label adopts the saved text-size preference.
	ui_theme.default_font_size = 20 if model.state.settings.large_text else 18
	ui_theme.set_font_size("font_size","TooltipLabel",ui_theme.default_font_size)
	main_view.queue_free(); desktop_view.queue_free()
	main_view = load(MAIN_VIEW_PATH).new(); root.add_child(main_view); root.move_child(main_view,0); main_view.setup(self)
	desktop_view = load(DESKTOP_VIEW_PATH).new(); root.add_child(desktop_view); root.move_child(desktop_view,1); desktop_view.setup(self)

func show_storage_problem() -> void:
	var box = open_modal("存档需要处理",store.error)
	var desktop = model.state.mode == "desktop"
	button(box,"重试保存",Rect2(24,210 if desktop else 300,170,42),func():
		if not store.blocked and store.save(model.state): close_modal(); notify("保存成功")
		else: show_storage_problem(),"confirm_button")
	button(box,"独立新档",Rect2(215 if desktop else 240,210 if desktop else 300,170,42),func():
		store.folder = "user://garden_guard_recovery_%d" % Time.get_unix_time_from_system(); store.blocked = false; model.state = model.fresh(); model.start_mission(); close_modal(); commit("原文件保留 · 新档另存"); apply_mode(),"supply_satchel")

func quit_game() -> void:
	if quitting: return
	main_view.cancel_drag()
	if preview or store.save(model.state):
		quitting = true; paused = true; set_process(false); audio.stop_all()
		# Let the audio thread release queued playback before engine shutdown.
		await get_tree().create_timer(.12).timeout
		get_tree().quit()
	else: paused = true; show_storage_problem()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and main_view != null: quit_game()

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode==KEY_ESCAPE and modal_open:close_modal();return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F12:
		capture_evidence()

func cycle_speed() -> void:
	model.state.settings.main_speed_index=(model.state.settings.main_speed_index+1)%4
	commit("当前倍速 %s×" % str(speed));main_view.refresh()

func combat_step() -> bool:
	if model.state.battle.phase!="battle":return false
	model.tick();present_events()
	if model.state.battle.phase!="battle":
		if not commit(model.state.battle.get("feedback","守住了这一波"),"order"):return false
		if model.state.battle.phase=="reward":show_reward()
		elif model.state.battle.phase in ["victory","defeat"]:show_result()
	return true

func capture_evidence() -> void:
	var directory = "user://screenshots"
	var args = OS.get_cmdline_user_args()
	if "--evidence-dir" in args:
		var index = args.find("--evidence-dir")
		if index+1 < args.size(): directory = args[index+1]
	DirAccess.make_dir_recursive_absolute(directory)
	await RenderingServer.frame_post_draw
	var name = "%s_%s_%d.png" % [model.state.mode,model.state.battle.phase,Time.get_ticks_msec()]
	var result = get_viewport().get_texture().get_image().save_png(directory+"/"+name)
	notify("截图已保存" if result == OK else "截图保存失败")
