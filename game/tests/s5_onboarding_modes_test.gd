extends "res://tests/s75_arcade_volume_test.gd"
## Same app entry, isolated native windows. Only send events to our own viewport.
var report: String
var large := false

func photo(name: String) -> void:
	await frames(9)
	if DisplayServer.get_name()=="headless": return
	await RenderingServer.frame_post_draw
	var image:=win.get_texture().get_image()
	check(image.save_png(report.get_base_dir().path_join(name+".png"))==OK,"capture "+name)
	samples[name]={"window":str(image.get_size()),"large":large}

func arcade() -> void:
	app.model.state.settings.arcade_scale=.8
	win=root
	click(at(app.main_view.get_node("ArcadeMenuButton")))
	await frames(10)
	check(app.arcade_hub.is_visible_in_tree() and app.arcade_hub.stalls.size()==9,"all nine appear")
	check(app.field_guide.current=="arcade" and not app.field_guide.bubble.visible,"one outline, no additional floating layer")
	await photo("lobby")
	for game in Registry.entries():
		id=game.id
		for n in 2:
			if not await launch(): return
			await frames(5)
			check(not app.field_guide.visible and app.guide_seen("arcade"),"successful entry, no lingering guide")
			check(app.desktop_view.get_node_or_null("FieldGuide")==null,"no duplicate in game")
			if id == "play_bubble" and n == 0:
				var active: Dictionary = app.model.state.camp.activity
				var deadline := Time.get_ticks_msec() + 4500
				while active.ready_for > 0.0 and Time.get_ticks_msec() < deadline:
					await process_frame
				check(host.garden_bubble_view.plate_text() == "左键发射", "ready plate teaches first shot")
				await photo(id)
				click(at(host, Vector2(193, 175)))
				check(not active.shot.is_empty() and host.garden_bubble_view.plate_text() == "飞行中", "one real shot replaces idle instruction")
			elif n == 0: await photo(id)
			await leave()
			check(not app.field_guide.visible and app.arcade_hub.visible,"restart from original lobby without prompt")
		samples["twice."+id]=true
	win=root
	click(at(app.arcade_hub.back))
	await frames(9)
	check(not app.arcade_hub_open and app.main_view.visible,"clean return to battle")
	for n in 8:
		if app.toast_time<=0: break
		check(not app.field_guide.visible,"exit notices and achievements preempt hints")
		app.clear_notice()
		await frames()
	check(app.field_guide.current=="M01","real battle state recomputed after games: "+app.field_guide.current+" "+app.toast.text)

func clear_feedback() -> void:
	# Real first harvest can also unlock an achievement. Only dismiss real
	# notifications after checking they preempt ordinary suggestions.
	for i in 8:
		await frames()
		if app.toast_time<=0: break
		check(not app.desktop_view.garden_guide.visible,"notice preempts yard")
		app.clear_notice()
	if app.resource_badges.get_child_count()>0:
		check(not app.desktop_view.garden_guide.visible,"real reward has priority")
		await create_timer(2.15).timeout
		await frames()

func yard() -> void:
	id="garden"
	win=root
	var v: Control=app.desktop_view
	var m: RefCounted=app.model
	check("拖动" in app.main_view.get_node("PetModeButton").tooltip_text and "返回游戏" in app.main_view.get_node("TypingModeButton").tooltip_text,"desktop controls available at entry")
	click(at(app.main_view.get_node("GardenModeButton")))
	await frames(10)
	win=app.companion_window
	if win.is_embedded(): win.position=Vector2i.ZERO
	app.clear_notice()
	await frames(5)
	var guide: Control=v.get_node_or_null("FieldGuide")
	check(app.garden_idle() and guide!=null and not app.field_guide.visible,"one compact surface")
	if guide==null:return
	var c: Dictionary=m.state.camp
	var bed: Control=v.garden_scene.beds[0]
	check(c.crop and c.remaining<=0,"real new save starts with ripe gift daikon")
	await clear_feedback()
	check(guide.current=="garden.pick","first ready crop: "+guide.current+" "+app.toast.text)
	await photo("pick")
	var money: int=m.state.profile.coins
	click(at(bed))
	await frames(6)
	check(not c.crop and app.guide_seen("garden.pick") and m.state.profile.coins>=money,"real harvest committed")
	await clear_feedback()
	check(guide.current=="garden.sow","real empty plot: "+guide.current+" "+app.toast.text)
	check(not guide.bubble.get_rect().intersects(guide.anchor),"plot clear")
	await photo("sow")
	click(at(bed))
	await frames(5)
	check(c.crop and c.remaining>0 and app.guide_seen("garden.sow"),"successful planting")
	app.clear_notice()
	await frames(5)
	check(guide.current!="garden.pick","immature crop is never harvestable")
	await photo("growing")
	app.switch_mode("main")
	await frames(5)
	check(not app.small_mode() and not is_instance_valid(guide),"free to leave during growth")
	app.switch_mode("garden")
	await frames(8)
	win=app.companion_window
	if win.is_embedded(): win.position=Vector2i.ZERO
	guide=v.get_node_or_null("FieldGuide")
	await clear_feedback()
	check(guide.current=="garden.pet" and not guide.bubble.get_rect().intersects(guide.anchor),"next offer is real character")
	await photo("pet")
	click(at(v.character,Vector2(72,91)))
	await frames()
	check(app.guide_seen("garden.pet") and not guide.visible,"successful care retires the hint")
	app.switch_mode("main")
	win=root
	await frames(8)
	app.clear_notice()
	await frames()
	check(app.field_guide.current=="M01","main guide returns intact: "+app.field_guide.current+" "+app.toast.text)

func growth() -> void:
	id="growth"
	win=root
	var m: RefCounted=app.model
	if large:m.state.profile.coins=0
	var money: int=m.state.profile.coins
	var notices: Array=m.state.profile.growth_notices.duplicate()
	var ranks: Dictionary=m.state.profile.growth_ranks.duplicate(true)
	app.s4_menu.talents()
	await frames(12)
	var tree:=app.modal.find_child("TalentTree",true,false) as Control
	check(tree!=null and not app.field_guide.visible,"single existing talent tooltip")
	if tree==null:return
	var node: String=tree.first_inspection
	check(node!="" and tree.tip.visible and tree.selected.is_empty(),"actual first offered talent, no auto selection")
	if node!="":
		var offer: Dictionary=m.growth_offer(node)
		check(offer.gate_open and offer.has_parent and not offer.maxed,"only an open, non-maxed node")
		check(("小院" in tree.tip.ladder_caption.text)==(not offer.can_afford),"source tip only when short")
		await photo("growth")
		click(at(tree.buttons[node]))
		await frames()
		check(app.guide_seen("growth") and tree.first_inspection.is_empty(),"real inspection clears tutorial")
	check(m.state.profile.coins==money and m.state.profile.growth_ranks==ranks and m.state.profile.growth_notices==notices,"no spending and no mass read")
	app.close_modal()
	app.s4_menu.talents()
	await frames(6)
	tree=app.modal.find_child("TalentTree",true,false)
	check(tree!=null and tree.first_inspection.is_empty(),"no duplicate on repeat entry")
	app.close_modal()

func run() -> void:
	var args:=OS.get_cmdline_user_args()
	if "--test-user" not in args or "--preview" in args or args.size()<3 or DirAccess.dir_exists_absolute("user://test_garden_guard_s5"):
		quit(2)
		return
	report=args[0]
	large="large" in args
	app=AppScene.instantiate()
	app.boss_key=NoKeys.new()
	app.typing_input=NoTyping.new()
	root.add_child(app)
	await frames(12)
	if large:
		app.model.state.settings.large_text=true
		app.model.state.settings.reduced_motion=true
		app.main_size=Vector2i(960,540)
		root.size=app.main_size
		app.refresh_text_size()
		await frames(8)
	if args[1]=="arcade":
		await arcade()
	elif args[1]=="garden":
		await yard()
	elif args[1]=="growth":
		await growth()
	else: check(false,"invalid test mode")
	check(app.flush_save(),"worker stopped")
	var file:=FileAccess.open(report,FileAccess.WRITE)
	file.store_string(JSON.stringify({"assertions":checks,"samples":samples,"failures":failures},"  "))
	file.close()
	print("GUIDE_MODES ",args[1]," ",checks," checks ",failures)
	quit(int(not failures.is_empty()))
