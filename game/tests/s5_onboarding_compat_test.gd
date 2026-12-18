extends "res://tests/s5_onboarding_ui_test.gd"
## Only run with fresh independent APPDATA, LOCALAPPDATA, TEMP and TMP.
const A := PROFILE + "/save.json"
const B := PROFILE + "/save.bak.json"

func button(node: Node, label: String) -> Button:
	if node is Button and node.text == label: return node
	for child in node.get_children():
		var found := button(child,label)
		if found != null: return found
	return null

func show_review(small := false, manager := false) -> void:
	var m: RefCounted = app.model
	var b: Dictionary = m.state.battle
	var before := [b.id,b.phase,b.wave,b.food,b.guardians.duplicate(true),m.state.profile.coins,
		m.state.profile.cleared.duplicate(),m.state.profile.settled.duplicate(),
		m.state.profile.growth_notices.duplicate(),m.state.profile.growth_seen.duplicate(),
		m.state.camp.intro_seen,m.state.settings.get("order_intro_seen",false)]
	if manager: app.open_manage_center("settings")
	else: app.open_settings()
	await frames(8)
	var host: Node = app.manage_window if manager else app.companion_menu if small else app.modal
	var help := button(host,"重看新手引导")
	check(help!=null,"settings review action reachable")
	if help == null: return
	var parent: Node = help.get_parent()
	while parent!=null:
		if parent is ScrollContainer:
			parent.ensure_control_visible(help)
			break
		parent = parent.get_parent()
	await frames()
	await click(screen(help),MOUSE_BUTTON_LEFT,help.get_window())
	var win: Window = app.companion_menu if small else root
	await frames(10)
	check(win.find_child("GuideReview",true,false)!=null and app.modal_open,"same guide page opens from settings")
	check(not app.field_guide.visible,"no guide behind help")
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		var tag := "manager" if manager else "compact" if small else "normal"
		check(win.get_texture().get_image().save_png(report.get_base_dir().path_join(tag+".png"))==OK,tag+" review image")
	var after := [b.id,b.phase,b.wave,b.food,b.guardians,m.state.profile.coins,m.state.profile.cleared,m.state.profile.settled,
		m.state.profile.growth_notices,m.state.profile.growth_seen,m.state.camp.intro_seen,m.state.settings.get("order_intro_seen",false)]
	check(before==after,"review does not change payout, growth reads, placement, wave, camp or order")
	app.close_modal()
	if app.manage_open(): app.close_manage_center()
	await frames()

func settings_flow() -> void:
	await expected("M01","enabled")
	app.open_settings()
	await frames()
	var toggle: CheckBox=app.modal.find_child("Setting_tutorial",true,false)
	check(toggle!=null and toggle.button_pressed,"standard toggle defaults on")
	if toggle==null:return
	var scroll: ScrollContainer=app.content_scroll
	scroll.ensure_control_visible(toggle)
	await frames()
	await click(screen(toggle))
	check(not app.model.state.settings.tutorial and not app.field_guide.visible,"toggle off via input")
	app.close_modal()
	app.clear_notice()
	await expected("","disabled")
	await show_review()
	app.switch_mode("garden")
	await frames()
	app.open_settings()
	await frames()
	toggle=app.companion_menu.find_child("Setting_tutorial",true,false)
	check(toggle!=null and not toggle.button_pressed,"compact toggle follows normal")
	if toggle==null:return
	app.companion_menu_scroll.ensure_control_visible(toggle)
	await frames()
	await click(screen(toggle),MOUSE_BUTTON_LEFT,app.companion_menu)
	check(app.model.state.settings.tutorial,"compact on via input")
	app.close_modal()
	await show_review(true)
	await show_review(true,true)
	app.switch_mode("main")
	app.clear_notice()
	await expected("M01","enabled_again")

func failure_and_retry() -> void:
	var m: RefCounted = app.model
	check(app.flush_save() and app.store.save(m.state),"establish committed baseline")
	var seq: int=m.state.save_sequence
	var previous := FileAccess.get_sha256(A)
	var backup := FileAccess.get_sha256(B)
	m.state.save_sequence=0
	app.guide_skip("main")
	for i in 300:
		await process_frame
		if app.save_failure and app.modal_open:break
	check(app.save_failure and app.modal_open and not app.field_guide.visible,"stale write shows storage dialog without tutorial")
	check(FileAccess.get_sha256(A)==previous and FileAccess.get_sha256(B)==backup,"rejected save changes neither file")
	app.guide_mark("S02")
	check(not app.guide_seen("S02"),"no new event accepted behind save error")
	var retry := button(app.modal,"重试保存")
	check(retry!=null,"retry is present")
	if retry==null:return
	m.state.save_sequence=seq
	await click(screen(retry))
	app.clear_notice()
	await frames()
	check(not app.save_failure and not app.modal_open and not app.field_guide.visible,"retry saved and main chapter skipped")
	var read: Variant=app.store.load_state()
	check(read is Dictionary and "guide1.skip.main" in read.settings.s5_tutorials and "guide1.S02" not in read.settings.s5_tutorials,"only accepted steps recovered")

func commit_flightless() -> void:
	var m: RefCounted=app.model
	check(m.place("bigmouth",0),"real place")
	app.commit("","")
	app.start_or_resume()
	check(m.state.battle.phase=="battle" and app.guide_seen("M04"), "first wave launched")
	app.paused=true
	app.guide_mark("bigmouth")
	app.guide_mark("invalid")
	app.guide_skip("garden")
	check(app.flush_save() and app.store.save(m.state),"prepared quit")
	var flags: Array=m.state.settings.s5_tutorials
	check(flags.count("guide1.bigmouth")==1 and not "guide1.invalid" in flags,"unique whitelisted events")
	check("guide1.M04" in flags and "guide1.skip.garden" in flags,"wave and garden persisted")
	evidence.profile=[m.state.battle.id,m.state.profile.coins,m.state.battle.food,flags.duplicate()]

func reopen() -> void:
	var m: RefCounted=app.model
	var b: Dictionary=m.state.battle
	check(app.paused and b.phase=="battle" and b.wave==0 and b.guardians.size()==1,"real in-flight save resumes paused")
	check(app.guide_seen("M04") and app.guide_seen("bigmouth") and app.guide_enabled("main") and not app.guide_enabled("garden"), "main preserved and garden skipped")
	if app.modal_open:
		var retry:=button(app.modal,"重试保存")
		check(retry!=null and not app.field_guide.visible,"backup notice owns input")
		if retry==null: return
		await click(screen(retry))
		check(not app.modal_open,"acknowledged backup re-save")
		app.clear_notice()
	app.start_or_resume()
	await frames()
	check(not app.paused and app.field_guide.current.is_empty(),"no opening replay on resume")
	app.paused=true
	evidence.profile=[b.id,m.state.profile.coins,b.food,m.state.settings.s5_tutorials.duplicate()]

func conflicts() -> void:
	var m: RefCounted=app.model
	m.state.profile.cleared.append_array(["G001","G002"])
	app.new_mission(false,"G003")
	var b: Dictionary=m.state.battle
	b.phase="victory"
	check(m.settle(),"controlled G003 result paid; genuine longneck and skill unlock")
	var before: int=m.state.profile.coins
	app.show_result()
	var row: Label=app.modal.find_child("ResultOpened",true,false)
	check(row!=null and not m.state.profile.growth_notices.is_empty(),"actual unlock row awaiting display")
	await frames(12)
	check(not app.field_guide.visible,"unlocks remain sole feedback")
	check(before==m.state.profile.coins and not m.settle() and before==m.state.profile.coins,"re-entry cannot pay twice")
	await capture("unlock")
	app.close_modal()
	for i in range(4,75): m.state.profile.cleared.append("G%03d"%i)
	app.new_mission(false,"G075")
	app.clear_notice()
	await frames()
	check(app.main_view.show_order_intro() and not app.field_guide.visible,"existing order explanation takes priority")
	await capture("order")

func run() -> void:
	var args:=OS.get_cmdline_user_args()
	if "--test-user" not in args or "--preview" in args or args.size()<3:
		quit(2)
		return
	report=args[0]
	var mode: String=args[1]
	var dir:=OS.get_user_data_dir().replace("\\","/").to_lower()
	if not ("/s5_s5_onboarding_compat_test_" in dir or "/guide_compat_" in dir):
		quit(3)
		return
	if mode in ["resume","backup"]:
		if not FileAccess.file_exists(A) or not FileAccess.file_exists(B):
			quit(4)
			return
		if mode=="backup":
			var primary:=FileAccess.open(A,FileAccess.WRITE)
			primary.store_string("[]")
			primary.close()
	elif DirAccess.dir_exists_absolute(PROFILE):
		quit(5)
		return
	if mode in ["missing","zero","foreign","legacy"]:
		var old: Dictionary=Model.new().state.duplicate(true)
		if mode=="missing":old.settings.erase("s5_tutorials")
		if mode=="foreign":old.settings.s5_tutorials=["historical"]
		var store:=Store.new()
		store.folder=PROFILE
		if mode=="legacy":
			old=Store.Store4.S4Model.new().state.duplicate(true)
		check(store.save(old),"prepare "+mode+": "+store.error)
	await boot()
	check(not app.store.blocked and not app.save_failure,"open profile")
	if mode in ["missing","zero","foreign","legacy"]:
		check(not app.guide_enabled("main") and not app.field_guide.visible,"legacy profile stays quiet")
		var flags: Array=app.model.state.settings.s5_tutorials
		check(flags==(["historical"] if mode=="foreign" else []),"don't mark empty/old profile")
		await show_review()
	elif mode in ["resume","backup"]:
		await reopen()
	elif mode=="settings":
		await settings_flow()
		await failure_and_retry()
	elif mode=="conflict": await conflicts()
	elif mode=="begin": await commit_flightless()
	else: check(false,"unknown test mode")
	check(app.flush_save(),"save worker joined")
	evidence.mode=mode
	var out:=FileAccess.open(report,FileAccess.WRITE)
	out.store_string(JSON.stringify({"assertions":checks,"failures":failures,"evidence":evidence},"  "))
	out.close()
	print("GUIDE_COMPAT ",mode," ",checks," checks ",failures.size()," failures")
	if failures.is_empty() and mode in ["begin","resume","backup"]: app.quit_game()
	else: quit(int(not failures.is_empty()))
