extends RefCounted
## Runs only when the same player launcher is invoked with --probe --m1-gallery.
## Board interaction is delivered through the viewport; no fake mouse events are sent to the Windows desktop.
class Tape extends RefCounted:
	var tree
	var directory:=""
	var last_ms:=-1000
	var start_ms:=0
	var rows:Array=[]
	func record(t):
		tree=t;directory=t.report_path.get_base_dir().path_join("film")
		if DisplayServer.get_name()=="headless":return
		DirAccess.make_dir_recursive_absolute(directory)
		start_ms=Time.get_ticks_msec()
		RenderingServer.frame_post_draw.connect(picture)
	func picture():
		var now:=Time.get_ticks_msec()
		if now-last_ms<130 or rows.size()>=120:return
		var image=tree.root.get_texture().get_image()
		if not image or image.is_empty():return
		image.resize(800,450,Image.INTERPOLATE_LANCZOS)
		var name="f%04d.png" % rows.size()
		if image.save_png(directory.path_join(name))==OK:rows.append({"file":name,"ms":now-start_ms})
		last_ms=now
	func stop_recording():
		if DisplayServer.get_name()=="headless":return
		if RenderingServer.frame_post_draw.is_connected(picture):RenderingServer.frame_post_draw.disconnect(picture)
		var f=FileAccess.open(directory.path_join("timeline.json"),FileAccess.WRITE)
		if f:f.store_string(JSON.stringify(rows));f.close()
static func p(c:int)->Vector2:return Vector2(60+56*(c%15),88+56*floori(c/15.0))
static func at(t,board_pos:Vector2)->Vector2:return t.app.main_view.board.get_global_transform_with_canvas()*board_pos
static func tap(t,c:int,button=MOUSE_BUTTON_LEFT):await t.click_point(at(t,p(c)),button)
static func select_guard(t,kind:String)->bool:
	for btn in t.app.main_view.guard_buttons:
		if btn.actor_id==kind:
			await t.click_control(btn)
			return true
	return false
static func tail(t,c:int):
	for down in [true,false]:
		var e=InputEventMouseButton.new();e.position=at(t,p(c));e.global_position=e.position
		e.button_index=MOUSE_BUTTON_LEFT;e.pressed=down;e.double_click=down
		t.root.push_input(e,true);await t.frames(1)
	await t.frames(4)
static func escape(t):
	for down in [true,false]:
		var e=InputEventKey.new();e.keycode=KEY_ESCAPE;e.pressed=down;t.root.push_input(e,true);await t.frames(1)
	await t.frames(3)
static func over(t,c:int):
	var motion=InputEventMouseMotion.new();motion.position=at(t,p(c));motion.global_position=motion.position
	t.root.push_input(motion,true);await t.frames(3)
static func run(t):
	var m=t.app.model;var view=t.app.main_view;var b=m.state.battle
	var native:=DisplayServer.get_name()!="headless"
	if native:t.root.size=Vector2i(1280,720);await t.frames(8)
	await t.shot("01-ready")
	t.opening["m1_mode"]=m.m1_mode if m.has_method("m1_layout") else "r2"
	t.opening["map_pads"]=m.map_data().pads.size()
	t.opening["waves_sha"]=JSON.stringify(m.level().waves).sha256_text()
	t.opening["snapshot_resolution"]=str(t.root.size)
	check_road_surface(t)
	if not m.has_method("m1_layout"):
		t.verify(m.map_data().pads.size()==10 and not view.has_method("m1_grid_visible"),"A: unaltered fixed R2 map")
		await select_guard(t,"bigmouth");await t.shot("02-old-selection");return
	var l:Dictionary=m.m1_layout()
	if not view.has_method("m1_grid_visible"):
		t.verify(false,"actual player UI hook loaded");return
	if "--m1-dense" in OS.get_cmdline_user_args():
		await dense_check(t,l,native);return
	if l.revision.ends_with("C2"):
		t.verify(l.props.size()==9 and view.vista_ground_nodes.size()==4,"C2 nine true-footprint props and four visible ground decorations")
		t.verify(m.m1_cell_state(36)=="prop" and m.m1_cell_state(70)=="sealed" and m.m1_cell_state(69)=="free","one strong grass position blocked and one sealed, old sealed grass stays open")
		t.verify(m.m1_cell_state(1)=="free" and m.m1_cell_state(106)=="free","two furrows can be deployed on, not hidden obstacles")
	var tape=Tape.new();tape.record(t)
	await exercise(t,l,native)
	await warehouse_check(t,l,native)
	await dense_check(t,l,native)
	tape.stop_recording()
	if native:t.verify(tape.rows.size()>3,"genuine timed viewport frame sequence "+str(tape.rows.size()))
static func exercise(t,l:Dictionary,native:bool):
	var m=t.app.model;var view=t.app.main_view;var b=m.state.battle
	t.verify(not view.m1_grid_visible(),"idle board hides grid")
	var seal:int=l.seals[0];var sc:int=l.boxes.box;var free:Array=[]
	for i in range(120):
		if m.m1_cell_state(i)=="free":free.append(i)
	t.verify(free.size()>9,"ordinary grass extends well beyond team size")
	for i in b.plots.size():
		if m.mature(i):await t.click_control(view.plot_buttons[i])
	await select_guard(t,"bigmouth");await t.frames(3)
	t.verify(view.m1_grid_visible(),"roster picker shows deployment grid")
	var rec:Array=view.m1_recommendations()
	t.verify(not rec.is_empty(),"at least one recommendation visible on selected attacker")
	var seen=rec.map(func(r):return r.cell_id)
	var primary:=-1;var second:=-1
	var closest:=INF
	for c in free:
		if c in seen:continue
		for v in [c-1,c+1,c-15,c+15]:
			if v not in free or p(c).distance_to(p(v))>57:continue
			var score:float=p(c).distance_to(m.points.box)
			if score<closest:
				closest=score;primary=c;second=v
	if primary<0:
		t.verify(false,"contiguous off-recommendation grass for true clicks");return
	await over(t,primary);await t.shot("02-free-grid")
	var count:int=b.guardians.size();var before:int=b.food
	await tap(t,primary)
	t.verify(b.guardians.size()==count+1 and m.m1_cell_state(primary)=="occupied","ignore recommendation and buy at true cell")
	if b.guardians.size()==count:return
	var a_id:int=b.guardians.back().id
	await select_guard(t,"mushroom");await tap(t,second)
	t.verify(b.guardians.size()==count+2 and m.m1_cell_state(second)=="occupied","side-adjacent mushroom buys on its own cell")
	if b.guardians.size()!=count+2:return
	var b_id:int=b.guardians.back().id
	await t.shot("03-adjacent")
	await tap(t,primary);await t.frames(3)
	if m.m2_enabled:
		t.verify(not view.m1_grid_visible() and is_instance_valid(view.guard_tip),"M2 own guard opens inspection without editing")
		await tap(t,second);await tap(t,second)
		t.verify(m.unit(a_id).pad==l.cell_to_pad[primary] and m.unit(b_id).pad==l.cell_to_pad[second] and b.guardians.size()==count+2,"M2 adjacent feet do not exchange or recruit")
		await escape(t)
	else:
		t.verify(view.m1_grid_visible(),"legacy click own guard enters swap mode")
		await tap(t,second)
		t.verify(m.unit(a_id).pad==l.cell_to_pad[second] and m.unit(b_id).pad==l.cell_to_pad[primary],"legacy occupied feet exchange IDs instead of repurchase")
	await select_guard(t,"healer");await over(t,seal)
	var bank:int=b.food;var team:int=b.guardians.size()
	await tap(t,seal)
	t.verify(b.food==bank and m.m1_cell_state(seal)=="sealed","single click only explains")
	await t.shot("04-seal")
	await tail(t,seal)
	t.verify(b.food==bank-2 and m.m1_cell_state(seal)=="free" and b.guardians.size()==team,"same-cell double-tail pays two and does not recruit")
	t.verify(view.m1_grid_visible(),"actor remains selected after unlocking")
	# A deliberate new placement is outside the production accidental-third-press window.
	# Headless frames can finish well before this wall-clock deadline. Do not reset it.
	while Time.get_ticks_msec() <= view.seal_deploy_after:await t.process_frame
	await tap(t,seal)
	t.verify(b.guardians.size()==team+1 and m.m1_cell_state(seal)=="occupied" and b.guardians.back().actor=="healer","next explicit click buys a healer")
	await select_guard(t,"bigmouth");await escape(t)
	t.verify(not view.m1_grid_visible(),"Esc hides grid without committing")
	await tap(t,primary,MOUSE_BUTTON_RIGHT);await t.frames(2)
	var tip=view.guard_tip
	t.verify(is_instance_valid(tip),"right click uses adjacent guardian physical cell")
	if is_instance_valid(tip):
		var n:int=b.guardians.size();var bal:int=b.food
		var pixel=tip.get_global_transform_with_canvas()*Vector2(9,9)
		await t.click_point(pixel)
		t.verify(b.guardians.size()==n and b.food==bal,"floating card click does not recruit through it")
		await t.shot("05-adjacent-card")
		await t.click_point(at(t,Vector2(25,40)))
	if native:
		t.root.size=Vector2i(960,540);await t.frames(8)
		m.state.settings.large_text=true
		await select_guard(t,"bigmouth");await over(t,primary);await t.shot("06-960-grid");await escape(t)
		m.state.settings.large_text=false
	t.app.paused=false
	await t.click_control(view.start)
	t.verify(b.phase=="battle" and not view.m1_grid_visible(),"fight via real start button hides grid")
	if b.phase!="battle":return
	var roster=b.guardians.size();bank=b.food
	await tap(t,sc)
	t.observations.append({"chest_command":m.order,"contact_guard_cells":[primary,second],"seal":seal,"recommendations":seen})
	t.verify(b.guardians.size()==roster and b.food==bank,"battle board click cannot recruit")
	if native:
		await t.create_timer(.7).timeout
		await t.shot("07-wave");await t.frames(6)

static func warehouse_check(t,l:Dictionary,native:bool):
	var m=t.app.model;var v=t.app.main_view
	if not m.restart_campaign():
		t.verify(false,"fresh warehouse-edge input fixture");return
	t.app.paused=false
	v.rebuild();await t.frames(6)
	var b=m.state.battle
	if native:t.root.size=Vector2i(1280,720);await t.frames(6)
	var plaque=v.find_child("LevelPlaque",true,false)
	await t.click_control(plaque)
	var card=t.app.content_body.find_child("CampaignLevel_G134",true,false) if is_instance_valid(t.app.content_body) else null
	var thumb=card.get_node_or_null("CampaignMap") if is_instance_valid(card) else null
	t.verify(t.app.modal_open and is_instance_valid(thumb) and thumb.get_meta("m1_revision","")==l.revision,"stage picker shows genuinely matching editable map revision")
	if is_instance_valid(card):
		await t.shot("08-map-picker");await t.click_control(card)
		t.verify(not t.app.modal_open,"select current map resumes same fresh attempt")
	for c in range(120):
		t.verify(v.nearest_pad(p(c))==m.m1_pad_at(p(c)),"viewport geometry cell "+str(c))
	var anchor:Vector2=v.m1_warehouse_plate_center()-v.MAP_ORIGIN
	var plate:=Rect2(anchor-Vector2(59,18),Vector2(118,36))
	t.verify(not plate.intersects(Rect2(32,60,840,448)),"functional health HUD cannot obscure any playable cell")
	for i in b.plots.size():
		if m.mature(i):await t.click_control(v.plot_buttons[i])
	var checked:Array=[]
	for c in [29,43,73,74,119]:
		if m.m1_cell_state(c)!="free":continue
		await select_guard(t,"bigmouth");await tap(t,c)
		t.verify(m.m1_cell_state(c)=="occupied","natural purchase and visible guardian at warehouse rim or edge "+str(c))
		checked.append(c)
	t.verify(29 in checked and 119 in checked,"real input includes formerly obstructed free square and last cell")
	await t.shot("09-warehouse-feet")
	t.observations.append({"warehouse_free_purchases":checked,"hud_center_board_local":str(anchor)})

static func dense_check(t,l:Dictionary,native:bool):
	var m=t.app.model;var v=t.app.main_view
	if not m.restart_campaign():t.verify(false,"fresh dense input fixture");return
	v.rebuild();await t.frames(5)
	var b=m.state.battle;var block:Array=[]
	for span in [3,2]:
		for c in range(120):
			if c%15+span>15 or floori(c/15.0)+span>8:continue
			var cells:Array=[]
			for y in range(span):
				for x in range(span):
					var at_id:int=c+15*y+x
					if m.m1_cell_state(at_id)=="free":cells.append(at_id)
			if cells.size()==span*span:block=cells;break
		if not block.is_empty():break
	t.verify(block.size()>=4,"board supports a contiguous company")
	if block.size()<4:return
	# This is a dedicated readability stress fixture, not an economy/difficulty run.
	b.food=90
	var kinds=["longneck","mushroom","bigmouth","healer","deepseek","bell","fog","claude","longneck"]
	var i:=0;var first_id:=-1
	for c in block:
		await select_guard(t,kinds[i]);await tap(t,c)
		t.verify(m.m1_cell_state(c)=="occupied","native overlapping-formation foot selects cell "+str(c))
		if i==0 and not b.guardians.is_empty():first_id=b.guardians.back().id
		i+=1
	await tap(t,block[0]);await t.frames(3)
	if m.m2_enabled:
		t.verify(first_id>=0 and not v.m1_grid_visible() and is_instance_valid(v.guard_tip) and v.guard_tip.get_meta("m2_guard_id",-1)==first_id,"M2 inspect precise high-front actor without editing")
	else:t.verify(first_id>=0 and v.m1_grid_visible(),"legacy select high-front actor through dense art")
	await t.shot("10-dense-companions")
	t.observations.append({"dense_native_foot_cells":block,"paid_via_real_actions":true,"stress_only_food":90})

static func check_road_surface(t):
	var m=t.app.model;var surface=t.app.main_view.route_surface
	var active_c:bool=m.get("m1_mode")=="new-road"
	var own:bool=surface.get_script().resource_path.ends_with("m1_g134_road_surface.gd")
	t.verify(own==active_c,"visual-only join renderer activates for C only")
	var weights:Array=[]
	var untouched:=true
	if surface.actor_routes.size()!=m.map_data().paths.size():untouched=false
	else:
		for i in range(surface.actor_routes.size()):
			var r=surface.actor_routes[i];var expected:=PackedVector2Array()
			for p in m.map_data().paths[i]:expected.append(Vector2(p[0],p[1]))
			untouched=untouched and r.points==expected
			weights.append(r.distances[-1])
	t.verify(untouched,"actor path remains exactly the logical campaign path")
	if own:
		var join:Vector2=surface.join_point
		var paint:Array=surface.paint_paths
		var complete:bool=paint.size()==2 and join==Vector2(676,256) and join in paint[0] and paint[1][0]==join
		t.verify(complete,"C T-junction draws one through ribbon plus one real branch")
		t.observations.append({"join":str(join),"drawn_paths":paint.size(),"actor_path_lengths":weights})
