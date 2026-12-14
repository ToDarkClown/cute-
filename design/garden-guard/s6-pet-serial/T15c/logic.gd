extends SceneTree
## Unmodified app scene. Inputs are synthetic; no desktop capture service.
const App := preload("res://scenes/garden_guard/app.tscn")
const View := preload("res://scripts/garden_guard/s5_typing_view.gd")
const CENTER := Vector2(135,90)
const IDS := ["claude","fog","deepseek"]
const LEVEL := "typing_tone"
const LEVELS := ["off","keyboard","paw","bubble","feather"]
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
	if not args.has("--test-user") or DisplayServer.get_name()!="headless" or not "S6-T15c-" in ProjectSettings.globalize_path("user://"):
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
		check(app.model.state.settings.get(LEVEL)=="off","fresh off")
		app.switch_mode("typing")
	else:
		check(app.typing_mode(),"restored mode")
	view=app.desktop_view.typing_view
	menu=app.s4_menu.pet_menu_ui()
	if mode=="write":
		check(view.desk_theme=="wood" and view.key_feedback and app.model.state.settings.typing_mute,"fresh view")
		await settle()
		test_migration()
		await menu_path()
		await settle()
		var disk=app.store.load_state()
		check(disk.settings.get(LEVEL)=="feather" and not disk.settings.typing_key_feedback and disk.settings.typing_feedback_level=="rich" and disk.settings.typing_desk_theme=="sport","disk")
		app.close_modal()
	else:
		var expected: String=mode if mode!="legacy" else "off"
		var config: Dictionary=app.model.state.settings
		check(config.get(LEVEL)==expected and is_instance_valid(view),"restart "+mode)
		check(not config.typing_key_feedback and not view.key_feedback and not config.typing_mute and is_equal_approx(config.typing_volume,.37) and config.typing_feedback_level=="rich" and view.feedback_level=="rich" and view.desk_theme=="sport","independent")
		check(not is_instance_valid(app.typing_voice),"no preview on load")
		menu.settings()
		await process_frame
		verify_segments(expected)
		if mode=="feather":
			press_level("paw")
			await settle()
			var disk=app.store.load_state()
			check(disk.settings.get(LEVEL)=="paw" and not disk.settings.typing_key_feedback,"paw on disk")
		app.close_modal()
	await settle()
	check(not app.save_failure and not app.store.blocked and app.typing_input.worker==null,"clean exit")
	var f:=FileAccess.open(args[0].path_join("result.json"),FileAccess.WRITE)
	f.store_string(JSON.stringify({"assertions":checks,"failures":errors,"phase":mode,"traces":traces},"\t"))
	f.close()
	print("T15c ",mode," ",checks," traces ",traces.size()," errors ",errors)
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
	old.folder="user://t15c_generated_legacy"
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
		check(loaded is Dictionary and loaded.settings.get(LEVEL)=="off","legacy default "+mode)
		if loaded is Dictionary:
			var expected: Dictionary=before.duplicate(true)
			expected.settings[LEVEL]="off"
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
	original.settings.erase("typing_desk_theme")
	check(old.valid(original) and app.model.migrate(original).settings[LEVEL]=="off" and app.model.migrate(original).settings.typing_key_feedback,"prior to both options")

func press_level(id: String) -> void:
	var node: Button=menu.body.find_child("Tone_"+id,true,false)
	check(node!=null,"segment exists "+id)
	if node!=null:
		node.pressed.emit()

func verify_segments(id: String) -> void:
	for name in LEVELS:
		var b: Button=menu.body.find_child("Tone_"+name,true,false)
		check(b!=null and b.accessibility_name.ends_with("已选")== (name==id),"selected "+name)
	check(app.model.state.settings.get(LEVEL)==id,"live preference "+id)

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
	verify_segments("off")
	app.remember_window()
	var before: Dictionary=app.model.state.settings.duplicate(true)
	var camp: Dictionary=app.model.state.camp.duplicate(true)
	var profile: Dictionary=app.model.state.profile.duplicate(true)
	for id in ["keyboard","paw","bubble","feather","off","keyboard"]:
		press_level(id)
		verify_segments(id)
		var expected: Dictionary=before.duplicate(true)
		expected[LEVEL]=id
		check(app.model.state.settings==expected,"no permission, volume, feedback or desk change")
		check(not is_instance_valid(app.typing_voice),"no sample")
		traces.append(id)
	check(app.model.state.profile==profile and app.model.state.camp==camp,"no pet/wallet change")
	await settle()
	var seq: int=app.model.state.save_sequence
	press_level("keyboard")
	check(not app.set_typing_tone("other") and app.model.state.save_sequence==seq and app.save_thread==null and app.pending_save.is_empty(),"no save on repeated or invalid")
	for title in ["键位反馈","静音"]:
		var key: Button
		for b in menu.body.find_children("*","Button",true,false):
			if b.text==title:
				key=b
		check(key!=null,"setting "+title)
		if key!=null:
			key.pressed.emit()
	check(not view.key_feedback and not app.model.state.settings.typing_mute,"permission independent")
	var slider: HSlider=menu.body.find_child("PetVolumeSlider",true,false)
	check(slider!=null and slider.editable,"volume slider")
	slider.value=.37
	for control in ["Feedback_rich","Desk_sport"]:
		var b: Button=menu.body.find_child(control,true,false)
		b.pressed.emit()
	verify_segments("keyboard")
	press_level("feather")
	verify_segments("feather")
	check(view.feedback_level=="rich" and view.desk_theme=="sport" and is_equal_approx(app.effective_volume("typing"),.37),"theme and level independent")
	check(not view.key_feedback and not is_instance_valid(app.typing_voice),"no preview or authorization")
	app.close_modal()
	app.switch_mode("pet")
	menu.settings()
	check(menu.body.find_child("TypingTone",true,false)==null and not app.set_typing_tone("bubble"),"not in pet")
	app.close_modal()
	app.switch_mode("typing")
	view=app.desktop_view.typing_view
	check(view.desk_theme=="sport" and view.feedback_level=="rich" and not view.key_feedback,"mode re-entry")
	menu.settings()
	await process_frame
	verify_segments("feather")
