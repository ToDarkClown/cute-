extends SceneTree

var app: Node
var failures: Array[String]=[]
var assertions := 0

func _initialize() -> void:
	if DisplayServer.get_name()=="headless":
		push_error("Guardian context input checks require --visible")
		quit(1)
		return
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	assertions+=1
	if not ok:
		failures.append(message)
		push_error(message)

func frames() -> void:
	for i in range(8):await process_frame

func click(point: Vector2, button: MouseButton=MOUSE_BUTTON_LEFT) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position=point
	root.push_input(motion,true)
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.position=point;event.button_index=button;event.pressed=down
		root.push_input(event,true)
	await frames()

func find_text(node: Node, value: String) -> Control:
	if node==null:return null
	if (node is Label or node is Button) and value in node.text:return node
	for child in node.get_children():
		var found=find_text(child,value)
		if found!=null:return found
	return null

func has_metric(caption: String, value: String) -> bool:
	var label := find_text(app.content_body, caption)
	return label != null and find_text(label.get_parent(), value) != null

func capture(suffix: String) -> void:
	if DisplayServer.get_name()=="headless":return
	# Let recruitment/refund feedback finish before recording the property card.
	await create_timer(2.1).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0].get_base_dir().path_join("guardian_context_"+suffix+".png"))

func run() -> void:
	app=load("res://scenes/garden_guard/app.tscn").instantiate()
	app.store.folder="user://guardian_context_isolated"
	root.add_child(app)
	await frames()
	app.model.state.settings.tutorial=false
	app.model.state.settings.reduced_motion=true
	app.new_mission(false,"G001")
	var m=app.model
	for definition in m.data.guardians:
		if not definition.id in m.state.profile.unlocked:m.state.profile.unlocked.append(definition.id)
	app.main_view.rebuild()
	await frames()
	var view=app.main_view
	var b: Dictionary=m.state.battle
	b.food=100
	for large in [false,true]:
		m.state.settings.large_text=large
		app.refresh_text_size()
		for definition in m.data.guardians:
			check(m.place(definition.id,0),"recruit "+definition.id)
			var g: Dictionary=b.guardians.back()
			g.hp-=1;m.combat.grant_shield(g,2,"seal")
			var before: Dictionary=b.duplicate(true)
			# Click the body above the pad, using the same hit area as left click.
			var point: Vector2=view.MAP_ORIGIN+m.pad_position(g.pad)-Vector2(0,48)
			await click(point,MOUSE_BUTTON_RIGHT)
			check(app.modal_open and find_text(app.content_body,definition.name)!=null,"right click opens "+definition.id)
			check(b==before,"inspection does not change combat state")
			var d: Dictionary=m.guardian_stats(g)
			check(has_metric("生命", "%d / %d" % [g.hp,d.hp]),"shows current and maximum life")
			check(find_text(app.content_body,"护盾 2")!=null,"shows current shield")
			check(has_metric("范围", "%d 像素" % d.radius),"shows actual range")
			check(find_text(app.content_body,"行动间隔")!=null,"shows action interval")
			var action: String = "治疗量" if g.actor=="healer" else "支援效果" if g.actor=="bell" else "伤害"
			var amount: String = "加快行动" if g.actor=="bell" else "%d / 次" % d.get("heal" if g.actor=="healer" else "damage",0)
			check(has_metric(action, amount),"shows damage, healing or support")
			check((find_text(app.content_body,"指定结界点")!=null)==(g.actor=="claude"),"seal action belongs to Claude")
			check(app.content_body.size.x<=app.content_scroll.size.x+1,"content fits width")
			check(app.active_box.size.y<=660 and app.modal_actions.get_global_rect().end.y<=app.active_box.get_global_rect().end.y,"dialog and footer fit viewport")
			if g.actor in ["bigmouth","claude"]:await capture(g.actor+("_large" if large else ""))
			var remove: Button=find_text(app.modal_actions,"移除守卫")
			check(remove!=null and not remove.disabled,"preparation enables remove")
			var back: Button=find_text(app.modal_actions,"返回游戏")
			check(back!=null and remove.get_global_rect().position.y==back.get_global_rect().position.y
				and remove.get_global_rect().end.x<=back.get_global_rect().position.x,"remove and return share one row")
			await click(back.get_global_rect().get_center())
			check(not app.modal_open and b==before,"return closes without modifying the guardian")
			await click(point,MOUSE_BUTTON_RIGHT)
			remove=find_text(app.modal_actions,"移除守卫")
			var food: int=b.food
			var paid: int=g.paid
			await click(remove.get_global_rect().get_center())
			check(b.guardians.is_empty() and b.food==food+paid and not app.modal_open,"remove refunds once and closes")
			check(view.selected_guard_id==-1,"remove clears selection and range")

	check(m.place("claude",0),"recruit Claude for seal check")
	var g: Dictionary=b.guardians.back()
	var point: Vector2=view.MAP_ORIGIN+m.pad_position(0)
	await click(point,MOUSE_BUTTON_RIGHT)
	var seal: Button=find_text(app.content_body,"指定结界点")
	await click(seal.get_global_rect().get_center())
	check(not app.modal_open and view.selected=="seal" and view.selected_guard_id==g.id,"seal targeting is preserved")
	await click(view.MAP_ORIGIN+m.road_nearest(m.pad_position(0)))
	check(not g.seal_point.is_empty() and view.selected.is_empty(),"seal point can still be committed")
	# Carrying keeps right-click cancellation; the next click opens inspection.
	view.select_recruit("bigmouth")
	await click(point,MOUSE_BUTTON_RIGHT)
	check(not app.modal_open and view.selected.is_empty() and not view.recruit_preview.visible,"right click cancels carrying first")
	await click(point,MOUSE_BUTTON_RIGHT)
	check(app.modal_open and view.selected_guard_id==g.id,"next right click inspects the placed guardian")
	app.close_modal()
	g.paid=7
	await click(point,MOUSE_BUTTON_RIGHT)
	var food: int=b.food
	await click(find_text(app.modal_actions,"移除守卫").get_global_rect().get_center())
	check(b.food==food+7,"refund uses actual paid food")
	check(not m.recall(g.id) and b.food==food+7,"repeated removal cannot refund twice")

	check(m.place("claude",0) and m.start_wave(),"start combat")
	app.paused=true
	g=b.guardians.back()
	g.buff_until=b.tick+100;g.buff_multiplier=.5
	var before: Dictionary=b.duplicate(true)
	await click(point,MOUSE_BUTTON_RIGHT)
	check(app.modal_open and has_metric("行动间隔", "%.2f 秒" % (m.effective_interval(g)*m.STEP)),"combat inspection uses buffed interval")
	var remove: Button=find_text(app.modal_actions,"移除守卫")
	seal=find_text(app.content_body,"指定结界点")
	check(remove.disabled and seal.disabled,"combat disables removal and seal editing")
	await click(remove.get_global_rect().get_center())
	check(app.modal_open and b==before,"disabled removal preserves food and guardian")
	await capture("combat_large")
	app.close_modal()
	await click(Vector2(850,604),MOUSE_BUTTON_RIGHT)
	check(not app.modal_open and view.selected.is_empty(),"empty ground clears selection without opening a menu")
	# Aiming retains right-click cancellation before inspection.
	app.aim_tool="radish_aid"
	await click(point,MOUSE_BUTTON_RIGHT)
	check(app.aim_tool.is_empty() and not app.modal_open,"right click first cancels tool aiming")
	for level_id in ["L01","L02","L03"]:
		if not level_id in m.state.profile.cleared:m.state.profile.cleared.append(level_id)
	app.new_mission(false,"L04")
	b=m.state.battle
	b.food=100
	var elevated: int=b.route.highground_pad
	check(m.place("claude",elevated),"recruit on high ground")
	g=b.guardians.back()
	point=view.MAP_ORIGIN+m.pad_position(elevated)
	await click(point,MOUSE_BUTTON_RIGHT)
	check(m.guardian_stats(g).radius==m.stats("claude").radius+32,"high ground grants actual range bonus")
	check(has_metric("范围", "%d 像素" % m.guardian_stats(g).radius),"card includes high ground range")
	var fold: FoldableContainer = app.content_body.find_children("*", "FoldableContainer", false, false)[0]
	var seal_range := find_text(fold,"结界点范围 %d 像素" % m.stats("claude").radius)
	var collapsed_height: float = app.active_box.size.y
	check(fold.folded and seal_range != null and not seal_range.is_visible_in_tree(),"skill details start folded")
	await click(fold.get_global_rect().get_center())
	check(not fold.folded and seal_range.is_visible_in_tree() and app.active_box.size.y > collapsed_height,"expanding details reveals the separate seal range and fits the panel")
	await capture("expanded_large")
	app.close_modal()
	check(m.place("bell",0 if elevated!=0 else 1),"recruit bell for form checks")
	g=b.guardians.back()
	for form in ["bell_calm","bell_resonance"]:
		b.form=form
		await click(view.MAP_ORIGIN+m.pad_position(g.pad),MOUSE_BUTTON_RIGHT)
		var interval: int=80 if form=="bell_calm" else m.stats("bell").pulse_ticks
		check(has_metric("行动间隔", "%.2f 秒" % (interval*m.STEP)),"bell uses its pulse interval: "+form)
		check(has_metric("支援效果", "补护盾" if form=="bell_calm" else "加快行动"),"bell summarizes current form: "+form)
		app.close_modal()
	app.audio.stop_all()
	var report=FileAccess.open(OS.get_cmdline_user_args()[0],FileAccess.WRITE)
	report.store_string(JSON.stringify({"assertions":assertions,"failures":failures}))
	report.close()
	quit(0 if failures.is_empty() else 1)
