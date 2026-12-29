extends SceneTree
## Developer-only native geometry test. First launch uses the actual default; designated
## late levels use its test-only subclass and fresh, separate four-directory profiles.
var records:Array=[]
var errs:Array=[]
var inputs:Array=[]
var host
var app
var v
var output:String
var before:=false
var gid:String
func frames(n:int)->void:
	for i in n:await process_frame
func _initialize()->void:
	output=OS.get_environment("GG_M15_LAYOUT_EVIDENCE")
	gid=OS.get_environment("GG_M15_LAYOUT_LEVEL")
	before="--m15-sidebar-before" in OS.get_cmdline_user_args()
	var names:Array=[]
	var dirs:Dictionary={}
	for k in ["APPDATA","LOCALAPPDATA","TEMP","TMP"]:
		var p:=OS.get_environment(k).replace("\\","/").simplify_path()
		if p.get_file().to_upper()!=k or not DirAccess.dir_exists_absolute(p):quit(2);return
		names.append(p.to_lower());dirs[p.get_base_dir().to_lower()]=true
	if dirs.size()!=1 or not dirs.has(output.replace("\\","/").simplify_path().to_lower()) or not output.get_file().begins_with("m15-sidebar-"):quit(2);return
	if "--test-user" not in OS.get_cmdline_user_args() or gid not in ["G001","G003","G143","G291"] or not output.is_absolute_path() or not DirAccess.dir_exists_absolute(output):quit(2);return
	call_deferred("run")
func r4(r:Rect2)->Array:return [r.position.x,r.position.y,r.size.x,r.size.y]
func sz(w:Vector2)->Array:return [w.x,w.y]
func input_point(pos:Vector2,button:=MOUSE_BUTTON_LEFT)->void:
	var move:=InputEventMouseMotion.new();move.position=pos;move.global_position=pos;root.push_input(move,true)
	for down in [true,false]:
		var e:=InputEventMouseButton.new()
		e.position=pos;e.global_position=pos;e.button_index=button;e.pressed=down
		root.push_input(e,true);await frames(1)
	await frames(4)
func hit(c:Control)->void:await input_point(c.get_global_transform_with_canvas()*(c.size/2.))
func capture(label_:String,picture:bool,request_size:Vector2i=Vector2i.ZERO)->void:
	await frames(8)
	var bar:Control=v.find_child("BattleSidebar",true,false)
	var nodes:Dictionary={}
	var checks:Array=[]
	var allowed:=Rect2(990,90,266,540)
	var transform_v:Transform2D=v.get_global_transform_with_canvas().affine_inverse()
	var physical:=Rect2(Vector2.ZERO,Vector2(root.size))
	var primary:Array=[bar,v.board,v.hud,v.roster_tag,v.find_child("GuardRosterPanel",true,false),v.find_child("GuardRosterHeader",true,false),v.forecast,v.find_child("BattleInfo",true,false),v.find_child("MainFarm",true,false),v.find_child("BattleFacilities",true,false)]
	var title:Control=v.find_child("GuardRosterTitle",true,false)
	if title!=null:primary.append(title)
	for c:Control in primary+v.guard_buttons+v.plot_buttons:
		var local_box:=Rect2(Vector2.ZERO,c.size)
		var xf:Transform2D=c.get_global_transform_with_canvas()
		var rr:Rect2=transform_v*xf*local_box
		var px:Rect2=root.get_stretch_transform()*xf*local_box
		var inf:Dictionary={"rect":r4(rr),"client_px":r4(px),"min":sz(c.get_combined_minimum_size())}
		if c is Label or c is Button:inf["text"]=c.text
		var name_:String="board" if c==v.board else ("recruit_"+str(c.actor_id) if c in v.guard_buttons else str(c.name))
		nodes[name_]=inf
		if not c.is_visible_in_tree():checks.append(name_+" hidden")
		if c!=v.board and not allowed.grow(.1).encloses(rr):checks.append(name_+" outside sidebar")
		if not physical.grow(1).encloses(px):checks.append(name_+" outside window")
		if (c is Label or c is Button) and not c.text.is_empty() and c.get_combined_minimum_size().x>c.size.x+.5:checks.append(name_+" minimum width")
	if not v.board.get_rect().is_equal_approx(Rect2(12,90,960,540)):checks.append("board moved")
	if not bar.get_rect().is_equal_approx(allowed):checks.append("sidebar changed")
	if not before:
		var count:int=app.model.state.battle.guardians.size()
		var fallen:int=app.model.state.battle.guardians.filter(func(g):return g.hp<=0).size()
		if v.hud.text!="在场%d · 空地%d"%[count,app.model.m3_free_cells()]:checks.append("wrong live capacity")
		if (fallen>0 and v.roster_tag.text!="倒地%d"%fallen) or (fallen==0 and ("倒地" in v.hud.text or "倒地" in v.roster_tag.text)):checks.append("wrong casualty status")
		if title==null or title.get_global_rect().intersects(v.hud.get_global_rect()) or v.hud.get_global_rect().intersects(v.roster_tag.get_global_rect()):checks.append("header overlap")
		if not checks.is_empty():errs.append([label_,checks])
	if picture and DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		var shot:=root.get_texture().get_image()
		if shot==null or shot.save_png(output.path_join(label_+".png"))!=OK:errs.append("screenshot "+label_)
	records.append({"case":label_,"raw_request_px":sz(request_size),"window":sz(root.size),"window_mode":root.mode,"viewport":r4(root.get_visible_rect()),"dpi":DisplayServer.screen_get_dpi(),"nodes":nodes,"violations":checks,"phase":app.model.state.battle.phase,"army":app.model.state.battle.guardians.size(),"large_text":app.model.state.settings.large_text})
func finish()->void:
	var f:=FileAccess.open(output.path_join("layout.json"),FileAccess.WRITE)
	if f:f.store_string(JSON.stringify({"schema":"m15.control-geometry/2","before":before,"gid":gid,"records":records,"errors":errs,"input_checks":inputs},"  "))
	if is_instance_valid(host):host.queue_free()
	await frames(3)
	quit(0 if errs.is_empty() else 1)
func font_size_(big:bool)->void:
	if app.model.state.settings.large_text!=big:
		app.model.state.settings.large_text=big;app.refresh_text_size();await frames(7);v=app.main_view
func sizes()->void:
	for item:Vector2i in [Vector2i(1280,720),Vector2i(1366,768),Vector2i(1600,900),Vector2i(1920,1080),Vector2i(2560,1440),Vector2i(1011,730),Vector2i(960,540)]:
		root.size=item;await frames(12)
		await capture("size-%d-%d"%[item.x,item.y],item in [Vector2i(1366,768),Vector2i(2560,1440),Vector2i(1011,730)],item)
	for mode in [Window.MODE_MAXIMIZED,Window.MODE_FULLSCREEN,Window.MODE_WINDOWED]:
		root.mode=mode;await frames(12)
		await capture("window-mode-"+str(mode),true)
	root.size=Vector2i(1280,720);await frames(7)
func input_test(m,b:Dictionary)->void:
	var g:Dictionary=b.guardians[0]
	var center:Vector2=m.pad_position(g.pad)
	var pos:Vector2=v.board.get_global_transform_with_canvas()*center
	await input_point(pos)
	var expected:float=float(m.guardian_stats(g).radius)
	var range_ok:bool=(v.m3_inspect_id==int(g.id) and v.m3_inspect_center.is_equal_approx(center) and is_equal_approx(expected,v.m3_inspect_radius))
	inputs.append({"test":"left foot actual circle","foot":sz(center),"actual_id":v.m3_inspect_id,"expected_id":g.id,"actual":v.m3_inspect_radius,"expected":expected,"ok":range_ok})
	if not range_ok:errs.append("left foot actual range")
	await input_point(pos,MOUSE_BUTTON_RIGHT)
	var tip:bool=is_instance_valid(v.guard_tip) and v.guard_tip.is_visible_in_tree()
	inputs.append({"test":"right foot opens properties","ok":tip})
	if not tip:errs.append("right foot properties")
	v.close_guard_tip();await frames(2)
func recruitment(tall:bool)->void:
	var m=app.model;var b:Dictionary=m.state.battle
	var ids:Array=[]
	for c in 120:
		if m.m1_cell_state(c)=="free":ids.append(c)
	var max_n:=24 if tall else 3
	if ids.size()<max_n:errs.append("insufficient legal grid for planned test");return
	var types:Array=["bigmouth","longneck","healer","mushroom","deepseek","claude","fog","bell"].filter(func(k):return m.can_recruit(k))
	if types.is_empty():errs.append("no legal recruits");return
	if tall:b.food=250 # artificial crowd ONLY; separate from economy/natural progress
	for i in max_n:
		var actor:String=types[i%types.size()] if tall else "bigmouth"
		if not tall and b.food<int(m.definition(actor).cost):break
		var pad:int=m.m1_layout().cell_to_pad[ids[i]]
		var cost:int=m.definition(actor).cost
		var start:int=b.food
		if not m.place(actor,pad) or b.food!=start-cost:errs.append("legal placement "+str(i));return
		if i+1 in [1,3,10,18,24]:
			v.sync_actors();v.refresh()
			await capture("prep-"+str(i+1),i+1 in [18,24])
	if not b.guardians.is_empty():await input_test(m,b)
	if tall and b.guardians.size()==24:
		await font_size_(true)
		# Test the rare warning using a disposable local combat snapshot. Not a loss or a pressure benchmark.
		var snapshots:Array=[]
		for i in 12:
			snapshots.append(b.guardians[i].hp);b.guardians[i].hp=0
		v.sync_actors();v.refresh();await capture("large-24-including-12-fallen",true)
		for i in snapshots.size():b.guardians[i].hp=snapshots[i]
		v.rebuild();v.sync_actors();v.refresh();await frames(5)
		await hit(v.start)
		var until:=Time.get_ticks_msec()+7500
		while b.phase=="battle" and b.enemies.is_empty() and Time.get_ticks_msec()<until:await frames(3)
		if b.phase!="battle" or b.enemies.is_empty():errs.append("crowd wave did not start")
		await capture("live-enemies-and-24-large",true)
func run()->void:
	root.size=Vector2i(1280,720)
	var entry:String=ProjectSettings.get_setting("application/run/main_scene")
	if before:entry="res://scenes/garden_guard/m14_candidate.tscn"
	elif entry!="res://scenes/garden_guard/campaign.tscn":errs.append("formal default not installed");await finish();return
	elif gid!="G001":entry="res://tests/campaign_level_host.tscn"
	host=load(entry).instantiate();root.add_child(host);current_scene=host
	var start:=Time.get_ticks_msec()
	while not host.blocked and (host.loading or not is_instance_valid(host.app) or not is_instance_valid(host.app.main_view)) and Time.get_ticks_msec()-start<22000:await frames(2)
	if host.blocked or not is_instance_valid(host.app) or not is_instance_valid(host.app.main_view):
		errs.append("player failed to start");await finish();return
	app=host.app;v=app.main_view
	if host.current!=gid:errs.append("wrong actual map");await finish();return
	await capture(gid+"-normal",true)
	await font_size_(true);await capture(gid+"-large",true)
	if not before:
		if gid=="G001":await sizes()
		if gid in ["G143","G291"]:
			await font_size_(false);await recruitment(gid=="G143")
	await finish()
