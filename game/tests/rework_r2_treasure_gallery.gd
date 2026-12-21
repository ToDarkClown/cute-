extends RefCounted
## All eight distinct box styles recorded on the actual G134 board. Each sample
## is spawned from one paid cooldown / one durability receipt, never a combat hit.
const Camera=preload("res://tests/rework_r2_frame_clock.gd")
static func run(t):
	var app=t.app;var m=app.model;var report=[]
	if not ("t10_r2_hunt" in m and m.t10_r2_hunt):return
	var speed:=Engine.time_scale;Engine.time_scale=.52
	for actor in ["bigmouth","healer","fog","bell","longneck","mushroom","deepseek","claude"]:
		if not m.start_mission(false,"G134"):t.verify(false,"start chest gallery "+actor);continue
		var b=m.state.battle
		var key="";var pad=-1;var best:=INF
		for k in m.points:
			for i in m.map_data().pads.size():
				if m.placement_error(actor,i)!="" or not m.covers({"hp":1,"actor":actor,"pad":i},k):continue
				var score:=absf(m.pad_position(i).distance_to(m.points[k])-(54. if actor=="bigmouth" else 92.))
				if score<best:key=k;pad=i;best=score
		if pad<0:t.verify(false,"legal chest range "+actor);continue
		b.food=100 # staging the comparison; no natural economy claims
		if not m.place(actor,pad):t.verify(false,"legal chest placement "+actor);continue
		var g:Dictionary=b.guardians.back()
		if actor in ["healer","bell"]:
			# The formal start button requires an offensive guardian. Keep this legal
			# escort outside box contact range; it cannot forge the support receipt.
			var companion=-1
			for i in m.map_data().pads.size():
				if m.placement_error("bigmouth",i)=="" and not m.covers({"actor":"bigmouth","pad":i,"hp":1},key):
					companion=i;break
			if companion<0 or not m.place("bigmouth",companion):t.verify(false,"legal support escort "+actor);continue
		if not m.start_wave():t.verify(false,"legal chest wave "+actor);continue
		app.paused=false;app.speed=1;app.main_view.rebuild();app.get_node("ReworkPresentation").sync()
		app.main_view.refresh();app.main_view.sync_actors();await t.frames(2)
		var layer=app.get_node("ReworkPresentation").guardian_fx
		if not is_instance_valid(layer):t.verify(false,"treasure renderer");continue
		var before:int=m.left[key]
		var issued:bool=m.command_box(b.id,b.wave,key)
		for step in 100:
			if not issued or b.phase!="battle" or int(m.left[key])<before:break
			m.tick()
		layer.read_chips();app.main_view.sync_actors()
		var chips:Array=layer.active.filter(func(fx):return fx.kind=="box" and fx.source==g.id and fx.has("chip_style"))
		t.verify(chips.size()==1 and int(m.left[key])==before-1,"one genuine "+actor+" treasure action")
		if chips.is_empty():continue
		var fx:Dictionary=chips[0]
		t.verify(fx.chip_style==m.HUNT_ACTION[actor] and fx.b==m.points[key],"individual box action and target "+actor)
		t.verify(not layer.active.any(func(item):return item.kind=="number"),"no invented damage/heal number "+actor)
		var cues=[]
		for f in [.10,.39,.66,.84]:cues.append({"when":.41*f,"name":"hunt-%s-%d.png"%[actor,cues.size()],"label":"treasure action"})
		var ms:Vector2=fx.a.lerp(fx.b,.5)-Vector2(0,12)
		var shots:Array=await Camera.capture(t,layer,cues,"chest "+actor,Camera.native_rect(t,ms,Vector2i(360,190)))
		report.append({"actor":actor,"style":fx.chip_style,"receipt":m.history.filter(func(row):return row.size()>8 and row[2]=="hit" and row[3]==g.id),"durability":[before,int(m.left[key])],"frames":shots})
	Engine.time_scale=speed
	var file=FileAccess.open(t.report_path.get_base_dir().path_join("eight-treasure-native.json"),FileAccess.WRITE)
	if file:file.store_string(JSON.stringify(report,"\t"));file.close()
	t.verify(report.size()==8,"eight actual native treasure actions")
