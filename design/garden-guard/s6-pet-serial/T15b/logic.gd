extends SceneTree
## Unmodified app scene. Inputs are synthetic; no desktop capture service.
const App := preload("res://scenes/garden_guard/app.tscn")
const View := preload("res://scripts/garden_guard/s5_typing_view.gd")
const CENTER := Vector2(135,90)
const IDS := ["claude","fog","deepseek"]
const LEVEL := "typing_desk_theme"
const LEVELS := ["wood","cloud","sport"]
var app: Node
var view: Control
var menu: RefCounted
var checks := 0
var errors := []
var traces := []

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool,label: String) -> void:
	checks+=1
	if not ok and errors.size()<30:
		errors.append(label)

func run() -> void:
	var args:=OS.get_cmdline_user_args()
	if not args.has("--test-user") or DisplayServer.get_name()!="headless" or not "S6-T15b-" in ProjectSettings.globalize_path("user://"):
		quit(2)
		return
	app=App.instantiate()
	root.add_child(app)
	while app.startup_restoring:
		await process_frame
	if app.store.blocked:
		push_error("Isolated fixture blocked: "+app.store.error)
		quit(1)
		return
	var mode: String=args[1]
	check(app.typing_input.worker==null and app.store.folder=="user://test_garden_guard_s5","isolated, no worker")
	if mode=="write":
		check(app.model.state.settings.get(LEVEL)=="wood","fresh wood")
		app.switch_mode("typing")
	else:
		check(app.typing_mode(),"restored mode")
	view=app.desktop_view.typing_view
	menu=app.s4_menu.pet_menu_ui()
	if mode=="write":
		check(view.desk_theme=="wood" and view.key_feedback,"fresh view")
		await settle()
		test_migration()
		await menu_path()
		await settle()
		check(not app.model.state.settings.typing_key_feedback,"anonymous remains off")
		app.close_modal()
		await settle()
		var original_actor: String=view.actor_id
		var original_state: Dictionary=app.model.state.duplicate(true)
		var style_info: Dictionary={}
		for actor in IDS:
			check(view.set_actor(app.art,actor),"actor")
			check(view.desk_theme=="sport","unchanged selection")
			for level in ["simple","standard","rich"]:
				view.set_feedback_level(level)
				for exact in [true,false]:
					view.set_key_feedback(exact)
					view.reset()
					tick(.35)
					if exact:
						view.feed([14])
					else:
						view.feed_rhythm(1)
					tick(.0561)
					var tip: Vector2=view.rendered_paw_tip(0,view.live_body_transform())
					var stamp: float=view.clock
					var poses: PackedVector2Array=view.contacts.duplicate()
					var strikes: Array=view.strikes.duplicate(true)
					var held: Dictionary=view.held_keycaps.duplicate(true)
					var cursor: Vector2=view.last_cursor
					var acc: float=view.accent_at
					for id in LEVELS:
						view.set_desk_theme(id)
						check(view.desk_theme==id and view.feedback_level==level and view.key_feedback==exact,"independent")
						check(poses==view.contacts and strikes==view.strikes and held==view.held_keycaps and acc==view.accent_at,"hands")
						check(view.clock==stamp and view.last_cursor==cursor and tip==view.rendered_paw_tip(0,view.live_body_transform()),"clock")
						check(not view.bubbles.size() if not exact or level=="simple" else view.bubbles.size()==1,"privacy")
						if not style_info.has(id):
							var values: Dictionary={}
							for code in ["key","mod","active","accent"]:
								var fg: Color=view.desk.ink
								var bg: Color=view.desk[code]
								var contrast: float=(bg.srgb_to_linear().get_luminance()+.05)/(fg.srgb_to_linear().get_luminance()+.05)
								values[code]=contrast
								check(id=="wood" or contrast>=4.5,"key ink")
							style_info[id]=values
					check(view.desk_theme=="sport","cycle")
					view.set_desk_theme("bad")
					check(view.desk_theme=="sport","invalid ignored")
					traces.append([actor,level,exact])
		view.set_key_feedback(false)
		view.set_actor(app.art,original_actor)
		view.set_feedback_level("rich")
		view.set_desk_theme("sport")
		check(app.model.state==original_state and app.pending_save.is_empty() and app.save_thread==null,"no incidental saves")
		var disk=app.store.load_state()
		check(disk is Dictionary and disk.settings.get(LEVEL)=="sport" and not disk.settings.typing_key_feedback and disk.settings.typing_feedback_level=="rich","disk sport")
		traces.append(style_info)
	else:
		var expected: String=mode if mode!="legacy" else "wood"
		var config: Dictionary=app.model.state.settings
		check(config.get(LEVEL)==expected and is_instance_valid(view) and view.desk_theme==expected,"actual process restart "+mode)
		check(not config.typing_key_feedback and not view.key_feedback and config.typing_mute and config.typing_feedback_level=="rich" and view.feedback_level=="rich","permission & mute independent")
		menu.settings()
		await process_frame
		verify_segments(expected)
		if mode=="sport":
			press_level("cloud")
			await settle()
			var disk=app.store.load_state()
			check(disk.settings.get(LEVEL)=="cloud" and not disk.settings.typing_key_feedback,"cloud on disk")
		app.close_modal()
	await settle()
	check(not app.save_failure and not app.store.blocked and app.typing_input.worker==null,"clean exit")
	var f:=FileAccess.open(args[0].path_join("result.json"),FileAccess.WRITE)
	f.store_string(JSON.stringify({"assertions":checks,"failures":errors,"phase":mode,"traces":traces},"\t"))
	f.close()
	print("T15b ",mode," ",checks," traces ",traces.size()," errors ",errors)
	quit(0 if errors.is_empty() else 1)

func settle() -> void:
	for i in 200:
		app.poll_save()
		if app.save_thread==null and app.pending_save.is_empty():
			break
		await create_timer(.01).timeout
	check(app.save_thread==null and app.pending_save.is_empty() and not app.save_failure,"save complete")

func test_migration() -> void:
	var old=app.store.get_script().new()
	old.folder="user://t15a_generated_legacy"
	DirAccess.make_dir_recursive_absolute(old.folder)
	var original: Dictionary=app.model.state.duplicate(true)
	original.settings.typing_key_feedback=false
	original.settings.typing_locked=true
	original.settings.typing_mute=false
	original.settings.typing_volume=.43
	original.settings.pet_range="fixed"
	original.settings.pet_low_power=true
	original.settings.typing_companion_id="claude"
	for mode in ["main","pet","garden","typing"]:
		var sample: Dictionary=original.duplicate(true)
		sample.mode=mode
		sample.settings.erase(LEVEL)
		var file:=FileAccess.open(old.folder+"/save.json",FileAccess.WRITE)
		file.store_string(JSON.stringify(sample,"\t",true,true))
		file.close()
		var before: Dictionary=old.read_file(old.folder+"/save.json")
		check(old.valid(before),"legacy valid before migration "+mode)
		var loaded=old.load_state()
		check(loaded is Dictionary and loaded.settings.get(LEVEL)=="wood","legacy default "+mode)
		if loaded is Dictionary:
			var expected: Dictionary=before.duplicate(true)
			expected.settings[LEVEL]="wood"
			check(loaded==app.model.migrate(expected),"only new preference "+mode)
			check(not loaded.settings.typing_key_feedback and loaded.settings.typing_locked and not loaded.settings.typing_mute and loaded.settings.pet_range=="fixed","legacy preferences")
		check(not old.read_file(old.folder+"/save.json").settings.has(LEVEL),"read-only fixture")
	for invalid in ["","RICH","other",false,1,[],{},null]:
		original.settings[LEVEL]=invalid
		check(not old.valid(original),"invalid level rejected")
	for good in LEVELS:
		original.settings[LEVEL]=good
		check(old.valid(original),"allowed level")
	original.settings.erase(LEVEL)
	original.settings.erase("typing_key_feedback")
	original.settings.erase("typing_feedback_level")
	check(old.valid(original) and app.model.migrate(original).settings[LEVEL]=="wood" and app.model.migrate(original).settings.typing_key_feedback,"prior to both options")

func press_level(id: String) -> void:
	var node: Button=menu.body.find_child("Desk_"+id,true,false)
	check(node!=null,"segment exists "+id)
	if node!=null:
		node.pressed.emit()

func verify_segments(id: String) -> void:
	for name in LEVELS:
		var b: Button=menu.body.find_child("Desk_"+name,true,false)
		check(b!=null and b.accessibility_name.ends_with("已选")== (name==id),"selected "+name)
	check(app.model.state.settings.get(LEVEL)==id and view.desk_theme==id,"live preference "+id)

func menu_path() -> void:
	menu.show_typing()
	await process_frame
	var entry: Button
	for button in menu.body.find_children("*","Button",true,false):
		if button.text=="桌宠设置":
			entry=button
	check(entry!=null,"typing context entry")
	if entry==null:
		return
	entry.pressed.emit()
	await process_frame
	verify_segments("wood")
	app.remember_window()
	var before: Dictionary=app.model.state.settings.duplicate(true)
	var camp: Dictionary=app.model.state.camp.duplicate(true)
	var profile: Dictionary=app.model.state.profile.duplicate(true)
	for id in ["cloud","sport","wood","cloud"]:
		press_level(id)
		verify_segments(id)
		var expected: Dictionary=before.duplicate(true)
		expected[LEVEL]=id
		check(app.model.state.settings==expected,"no permissions/audio drift")
	check(app.model.state.profile==profile and app.model.state.camp==camp,"no life or wallet change")
	await settle()
	var seq: int=app.model.state.save_sequence
	press_level("cloud")
	check(not app.set_typing_desk_theme("other") and app.model.state.save_sequence==seq and app.save_thread==null and app.pending_save.is_empty(),"no save on repeated or invalid")
	var key: Button
	for b in menu.body.find_children("*","Button",true,false):
		if b.text=="键位反馈":
			key=b
	check(key!=null,"existing permission control")
	if key!=null:
		key.pressed.emit()
	check(not view.key_feedback and view.desk_theme=="cloud","independent permission")
	var rich: Button=menu.body.find_child("Feedback_rich",true,false)
	rich.pressed.emit()
	check(view.feedback_level=="rich" and view.desk_theme=="cloud","level not coupled")
	press_level("sport")
	verify_segments("sport")
	check(view.feedback_level=="rich" and app.model.state.settings.typing_feedback_level=="rich","desk not coupled")
	check(not view.key_feedback,"privacy off")
	app.close_modal()
	app.switch_mode("pet")
	menu.settings()
	check(menu.body.find_child("TypingDeskTheme",true,false)==null and not app.set_typing_desk_theme("cloud"),"not in pet")
	app.close_modal()
	app.switch_mode("typing")
	view=app.desktop_view.typing_view
	check(view.desk_theme=="sport" and not view.key_feedback,"mode re-entry")
	menu.settings()
	await process_frame
	verify_segments("sport")

func tick(span: float,low:=false) -> void:
	var n:=maxi(1,ceili(span/.02))
	for i in n:
		view.advance(span/n,CENTER,low)
