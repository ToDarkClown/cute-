extends SceneTree
const AppScene = preload("res://scenes/garden_guard/app.tscn")
class NoKeys extends "res://scripts/garden_guard/s5_boss_key.gd":
	func start(_binding: Array, _window: Window) -> void:
		pass
class NoTyping extends "res://scripts/garden_guard/s5_typing_input.gd":
	func supported() -> bool:
		return false
var app
var out_dir := ""
var shots: Array[String] = []
var failures: Array[String] = []
var checks := 0

func _initialize() -> void:
	call_deferred("run")

func ck(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures.append(what)

func image(label: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await process_frame
	await RenderingServer.frame_post_draw
	var shot := root.get_texture().get_image()
	var target := out_dir.path_join(label+".png")
	ck(shot.save_png(target) == OK,label)
	shots.append(label+".png")

func enter(id: String) -> void:
	app.close_modal()
	app.new_mission(false,id)
	app.paused = true
	app.close_modal()
	app.clear_notice()
	app.dismiss_resource_floats()
	await process_frame
	await process_frame
	ck(app.model.state.battle.level==id and app.model.state.battle.phase=="prep",id+" real preparation")

func capacity() -> Dictionary:
	var m = app.model
	var budget := {}
	var sample := ["G001","G002","G003","G006","G008","G010","G011","G015","G020","G037","G041","G050","G051"]
	var ids: Array = m.campaign.ids()
	for id in sample:
		m.state.profile.cleared = ids.slice(0,ids.find(id))
		await enter(id)
		var b: Dictionary = m.state.battle
		budget[id] = {"pads":b.route.pads.size(),"food":b.food,"cap":m.team_cap(),"recruits":b.campaign_recruits.duplicate(),"goal":b.goal.kind}
		if id != "G002":
			continue
		ck(b.guardians.is_empty() and b.food==6 and m.team_cap()==4 and b.route.pads.size()==12,"real opening 0/4; 6 food; 12 pads")
		ck(not m.can_recruit("longneck") and m.definition("bigmouth").cost==2 and m.definition("healer").cost==2,"fresh unlocks and cost")
		ck(m.place("bigmouth",0) and m.place("bigmouth",1) and m.place("healer",2),"six food places three guards")
		var food_error: String = m.placement_error("healer",3)
		ck(b.food==0 and not app.main_view.select_recruit("healer") and "2" in food_error,"fourth guard first blocked by two food")
		ck(m.mature(0),"opening daikon is ripe")
		m.farm(0)
		ck(b.food==4 and app.main_view.select_recruit("healer") and m.place("healer",3),"normal harvest pays for fourth")
		var cap_error: String = m.placement_error("healer",4)
		ck(b.food==2 and b.guardians.size()==4 and "4/4" in cap_error and not app.main_view.select_recruit("healer") and not m.place("healer",4),"fifth guard blocked by capacity with food left")
		ck(m.swap_guardian(b.guardians[0].id,4) and b.guardians.size()==4 and b.food==2,"move uses another candidate pad without charging")
		budget[id].fresh = {"food_error":food_error,"cap_error":cap_error,"food_after_four":b.food}
		await image("G002-roster")
	return budget

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or not "--test-user" in args:
		quit(2)
		return
	out_dir = args[0].get_base_dir()
	app = AppScene.instantiate()
	app.boss_key = NoKeys.new()
	app.typing_input = NoTyping.new()
	root.add_child(app)
	await process_frame
	await process_frame
	if app.main_view == null:
		quit(2)
		return
	var budget := {}
	if not "--all" in args:
		budget = await capacity()
	var levels: Array = app.model.campaign.ids()
	app.model.state.profile.cleared = levels.duplicate()
	var rows := {}
	var selected := ["G002","G003","G006","G021","G067","G099","G100","G105","G134","G166","G212","G226","G250","G266","G300"]
	var origins := {"off":0,"active":0,"empty":0}
	for id in (levels if "--all" in args else selected):
		await enter(id)
		var v = app.main_view
		var s = v.route_surface
		var b: Dictionary = app.model.state.battle
		var canonical: Array = b.route.lanes
		var live: Array = Array(s.lanes).map(func(a): return Array(a).map(func(p):return [p.x,p.y]))
		var expect_wet: bool = "wetland" in app.model.level().enabled_terrain
		var same: bool = live.size()==canonical.size() and s.actor_routes.size()==canonical.size()
		for i in canonical.size():
			var points := PackedVector2Array()
			for p in canonical[i]:
				points.append(Vector2(float(p[0]),float(p[1])))
			same = same and s.lanes[i]==points and s.actor_routes[i].points==points
		ck(same,id+" untouched real lanes")
		ck(s.campaign_wetland==int(expect_wet) and s.wetland_cells.size()==b.route.wetland_cells.size(),id+" visibility follows enabled terrain; data untouched")
		ck(s.wet_road_marks.size()==(s.wetland_cells.size() if expect_wet else 0),id+" only active cells painted on road")
		for i in s.wet_road_marks.size():
			ck(s.wet_road_marks[i].distance_to(s.wetland_cells[i])<=29.0,id+" damp mark remains within its slowdown cell")
		origins["empty" if s.wetland_cells.is_empty() else "active" if expect_wet else "off"] += 1
		rows[id] = {"lanes":live,"scene_origin":[v.board.position.x,v.board.position.y],"scene_size":[v.board.size.x,v.board.size.y],"window_size":[root.size.x,root.size.y],"theme":s.visual_theme_id,"wetland_enabled":expect_wet,"cells":b.route.wetland_cells.duplicate(),"marks":Array(s.wet_road_marks).map(func(p):return [p.x,p.y])}
		await image(id)
		if id == "G002" and "--isolate" in args:
			var nodes := {}
			for child in v.get_children():
				if child is CanvasItem and child != s:
					nodes[child] = child.visible
					child.hide()
			var road: ArrayMesh = s.road_mesh
			var shoulder: ArrayMesh = s.shoulder_mesh
			var detail: ArrayMesh = s.road_detail_mesh
			var lines: Array[PackedVector2Array] = s.road_edge_lines.duplicate()
			s.road_mesh=null
			s.shoulder_mesh=null
			s.road_detail_mesh=null
			s.road_edge_lines.clear()
			s.queue_redraw()
			await image(id+"-surface-no-road")
			s.road_mesh=road
			s.shoulder_mesh=shoulder
			s.road_detail_mesh=detail
			s.road_edge_lines.assign(lines)
			s.queue_redraw()
			for child in nodes:
				child.visible=nodes[child]
	app.audio.stop_all()
	ck(app.flush_save(),"isolated save")
	var f := FileAccess.open(args[0],FileAccess.WRITE)
	f.store_string(JSON.stringify({"checks":checks,"failures":failures,"screens":shots,"routes":rows,"budgets":budget,"wetland_levels":origins}))
	f.close()
	print("ROAD FRAME CHECK ",checks," failures ",failures," levels ",origins)
	quit(int(not failures.is_empty()))
