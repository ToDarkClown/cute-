extends "../T15c/menu.gd"
## Same non-focusable menu-only surface as the previous tone baseline.
class FixedClock:
	extends "res://scripts/garden_guard/s6_focus_session.gd"
	var at_ms := 1234567
	func now_ms() -> int:
		return at_ms

func run() -> void:
	var args:=OS.get_cmdline_user_args()
	if not args.has("--test-user") or DisplayServer.get_name()=="headless":
		quit(2)
		return
	path=args[0].get_base_dir()
	root.unfocusable=true
	root.position=Vector2i(-4096,-4096)
	root.mode=Window.MODE_MINIMIZED
	app=Surface.new()
	root.add_child(app)
	menu=app.s4_menu.pet_menu_ui()
	var session:=FixedClock.new()
	app.desktop_view.focus_session=session
	for large in [false,true]:
		var prefix: String="large-" if large else ""
		app.theme_setup(large)
		app.model.state.mode="pet"
		menu.settings()
		await image_panel(prefix+"pet-settings",["FocusOpen","PetVolumeSlider"])
		var pet_entry: Button=menu.body.find_child("FocusOpen",true,false)
		check(pet_entry.get_parent().get_child(0).get_global_rect().end.x<pet_entry.get_global_rect().position.x,"pet reset unaffected")
		app.model.state.mode="typing"
		menu.settings()
		await image_panel(prefix+"settings",["FocusOpen","Tone_feather","TypingDeskTheme","TypingFeedbackLevel"])
		var entry: Button=menu.body.find_child("FocusOpen",true,false)
		var reset: Button=entry.get_parent().get_child(0)
		check(reset.get_global_rect().end.x<entry.get_global_rect().position.x and reset.visible,"keep existing reset")
		entry.pressed.emit()
		await image_panel(prefix+"idle",["FocusStart15","FocusStart25","FocusStart45","FocusReminder"])
		check(session.start(25),"single timer")
		menu.focus_panel()
		await image_panel(prefix+"active",["FocusRemaining","FocusPause","FocusCancel","FocusReminder"])
		var digits: Label=menu.body.find_child("FocusRemaining",true,false)
		check(digits.text.ends_with("25:00"),"initial digits")
		session.at_ms+=65000
		await create_timer(.65).timeout
		check(digits.text.ends_with("23:55"),"live digits")
		menu.body.find_child("FocusPause",true,false).pressed.emit()
		session.at_ms+=24000000
		await image_panel(prefix+"paused",["FocusRemaining","FocusPause","FocusCancel","FocusReminder"])
		digits=menu.body.find_child("FocusRemaining",true,false)
		check(digits.text.ends_with("23:55"),"paused digits")
		menu.body.find_child("FocusPause",true,false).pressed.emit()
		session.at_ms+=1500000
		await create_timer(.65).timeout
		await image_panel(prefix+"expired",["FocusRemaining","FocusPause","FocusCancel","FocusReminder"])
		check(menu.body.find_child("FocusPause",true,false).disabled and session.active(),"no late pause or panel consumption")
		menu.body.find_child("FocusCancel",true,false).pressed.emit()
		check(not session.active(),"expired timer can be dropped")
	var f:=FileAccess.open(args[0],FileAccess.WRITE)
	f.store_string(JSON.stringify({"assertions":checks,"failures":errors,"panels":panels},"\t"))
	f.close()
	print("X02 menu ",checks," checks, errors ",errors)
	quit(0 if errors.is_empty() else 1)

func image_panel(id: String, controls: Array) -> void:
	for i in 5:
		await process_frame
	await RenderingServer.frame_post_draw
	var w: Window=app.companion_menu
	check(w.unfocusable and not w.has_focus() and app.typing_input.worker==null,"no focus or worker")
	var scroll: ScrollContainer=app.companion_menu_scroll
	var area: Rect2=scroll.get_global_rect() if scroll else app.active_box.get_global_rect()
	var rects: Array[Rect2]=[]
	for key in controls:
		var b: Control=menu.body.find_child(key,true,false)
		var r:=b.get_global_rect()
		check(b.is_visible_in_tree() and area.encloses(r),"fully visible "+id+":"+key)
		for prior in rects:
			check(not prior.intersects(r),"no conflict "+id+":"+key)
		rects.append(r)
	var im:=w.get_texture().get_image()
	check(im.get_size()==w.content_scale_size,"actual size")
	check(im.save_png(path.path_join("menu-"+id+".png"))==OK,"screenshot")
	panels.append({"state":id,"size":str(im.get_size()),"area":str(area),"controls":str(rects)})
