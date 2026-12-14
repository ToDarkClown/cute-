extends SceneTree
## Build the project's actual menu without booting desktop services.
## Normal app boot, button callbacks and persistence run in logic.gd.
class Surface:
	extends "res://scripts/garden_guard/s5_app.gd"

	func _ready() -> void:
		set_process(false)
		set_process_input(false)
		preview=true
		model.state=model.fresh()
		model.state.mode="typing"
		desktop_view=Companion5.new()
		desktop_view.process_mode=Node.PROCESS_MODE_DISABLED
		add_child(desktop_view)
		toast=Label.new()
		toast.hide()
		add_child(toast)
		companion_menu=Window.new()
		companion_menu.visible=false
		companion_menu.force_native=true
		companion_menu.transient=false
		companion_menu.unfocusable=true
		companion_menu.borderless=true
		companion_menu.transparent=true
		companion_menu.transparent_bg=true
		companion_menu.content_scale_mode=Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
		add_child(companion_menu)
		companion_menu.position=Vector2i(-4096,-4096)
		companion_menu.size=Vector2i(364,632)
		companion_menu.content_scale_size=companion_menu.size
		companion_menu.unfocusable=true
		companion_menu.visible=true
		modal=Control.new()
		companion_menu.add_child(modal)
		modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		modal_open=true
		s4_menu=Menus5.new(self)
		add_child(tooltip_style)
		# The additional full-screen option is visible on a working desktop.
		# Exercise this tallest layout without starting the actual service.
		boss_key.ready=true
		theme_setup(false)

	func theme_setup(large: bool) -> void:
		model.state.settings.large_text=large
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
		companion_menu.theme=ui_theme
		modal.theme=ui_theme

	func place_companion_menu() -> void:
		companion_menu.size=Vector2i(menu_width,menu_height)
		companion_menu.content_scale_size=companion_menu.size

	func commit(_message: String="",_sound_name: String="click",_refresh_ui: bool=true) -> bool:
		return true

	func _exit_tree() -> void:
		pass

var app: Node
var checks:=0
var errors:=[]
var panels:=[]
var path: String
var menu: RefCounted

func _initialize() -> void:
	root.unfocusable=true
	run.call_deferred()

func check(ok: bool,label: String) -> void:
	checks+=1
	if not ok:
		errors.append(label)

func run() -> void:
	var args:=OS.get_cmdline_user_args()
	if not args.has("--test-user") or DisplayServer.get_name()=="headless":
		quit(2)
		return
	path=args[0]
	root.unfocusable=true
	root.position=Vector2i(-4096,-4096)
	root.mode=Window.MODE_MINIMIZED
	app=Surface.new()
	root.add_child(app)
	menu=app.s4_menu.pet_menu_ui()
	menu.settings()
	await screen("off")
	for tone in ["keyboard","paw","bubble","feather"]:
		choose(tone)
		await screen(tone)
	app.theme_setup(true)
	menu.settings()
	await screen("large")
	var f:=FileAccess.open(path.path_join("result.json"),FileAccess.WRITE)
	f.store_string(JSON.stringify({"assertions":checks,"failures":errors,"panels":panels},"\t"))
	f.close()
	print("T15c menu ",checks," checks, errors ",errors)
	quit(0 if errors.is_empty() else 1)

func choose(id: String) -> void:
	var b: Button=menu.body.find_child("Tone_"+id,true,false)
	for down in [true,false]:
		var m:=InputEventMouseButton.new()
		m.button_index=MOUSE_BUTTON_LEFT
		m.button_mask=MOUSE_BUTTON_MASK_LEFT if down else 0
		m.pressed=down
		m.position=b.get_global_rect().get_center()
		m.global_position=m.position
		app.companion_menu.push_input(m,true)
	check(app.model.state.settings.typing_tone==id,"chosen "+id)

func screen(id: String) -> void:
	for i in 5:
		await process_frame
	await RenderingServer.frame_post_draw
	var w: Window=app.companion_menu
	check(w.unfocusable and not w.has_focus() and app.typing_input.worker==null,"no focus or worker")
	var scroll: ScrollContainer=app.companion_menu_scroll
	var previous:=0.0
	for name in ["off","keyboard","paw","bubble","feather"]:
		var b: Button=menu.body.find_child("Tone_"+name,true,false)
		var r:=b.get_global_rect()
		check(r.position.x>previous and r.size.x>45 and r.size.y>=30,"separate buttons")
		check(scroll.get_global_rect().encloses(r),"fully visible "+id+":"+name)
		check(b.accessibility_name.ends_with("已选")== (name==app.model.state.settings.typing_tone),"selection")
		previous=r.end.x
	check(scroll.get_global_rect().encloses(menu.body.find_child("TypingFeedbackLevel",true,false).get_global_rect()),"previous row")
	check(scroll.get_global_rect().encloses(menu.body.find_child("TypingDeskTheme",true,false).get_global_rect()),"desk row")
	check(app.model.state.settings.typing_feedback_level=="standard" and app.model.state.settings.typing_desk_theme=="wood" and app.model.state.settings.typing_mute,"independent")
	var im:=w.get_texture().get_image()
	check(im.get_size()==w.content_scale_size,"actual size")
	check(im.save_png(path.path_join("menu-"+id+".png"))==OK,"screenshot")
	panels.append({"state":id,"size":str(im.get_size()),"scroll":str(scroll.get_global_rect()),"row":str(menu.body.find_child("TypingTone",true,false).get_global_rect())})
