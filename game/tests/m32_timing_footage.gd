extends RefCounted
## Real-window evidence by actual rendered frame/tick, never fake positions or HP.
const G=preload("res://tests/m1_g134_gallery.gd")
static func run(t)->void:
	var m=t.app.model;var v=t.app.main_view;var b:Dictionary=m.state.battle
	if DisplayServer.get_name()=="headless":t.verify(false,"visible renderer required");return
	var mode:String=t.option("--m32-footage=","normal")
	if mode=="fast":
		for i in 6:
			if is_equal_approx(t.app.speed,3.0):break
			await t.click_control(v.speed_button)
	var previous:int=Engine.max_fps
	if mode=="slow-render":Engine.max_fps=8
	for i in b.plots.size():
		if m.mature(i):await t.click_control(v.plot_buttons[i])
	# Guard away from W1 west entrance so natural action stays visible.
	var mark:int=-1;var best:=INF
	for c:int in m.m1_layout().pad_to_cell:
		if m.m1_cell_state(c)!="free":continue
		var d:float=G.p(c).distance_squared_to(G.p(81))
		if d<best:mark=c;best=d
	if mark>=0:await preload("res://tests/m3_play_gallery.gd").buy(t,"bigmouth",mark)
	await t.click_control(v.start)
	var records:Array=[];var frames:Array=[];var last:=-4;var end:int=Time.get_ticks_msec()+11000
	var dir:String=t.report_path.get_base_dir();var ix:=0
	while Time.get_ticks_msec()<end and b.phase=="battle" and b.tick<=100:
		await RenderingServer.frame_post_draw
		var enemies:Array=[]
		for e:Dictionary in b.enemies:
			var xy:Vector2=m.enemy_position(e)
			enemies.append([e.id,e.actor,e.lane,snappedf(e.distance,.01),snappedf(xy.x,.01),snappedf(xy.y,.01),e.pose])
		records.append([Engine.get_frames_drawn(),Time.get_ticks_msec(),b.tick,enemies])
		if not enemies.is_empty() and int(b.tick)-last>=4 and ix<16:
			var pic:Image=t.root.get_texture().get_image()
			var start:Vector2=G.at(t,m.enemy_position({"lane":0,"distance":0.0}))
			var x:int=clampi(int(start.x)-48,0,pic.get_width()-260)
			var y:int=clampi(int(start.y)-85,0,pic.get_height()-164)
			var id:="%02d-t%03d"%[ix,int(b.tick)]
			t.verify(pic.save_png(dir.path_join("field-"+id+".png"))==OK,"full field "+id)
			t.verify(pic.get_region(Rect2i(x,y,260,164)).save_png(dir.path_join("gate-"+id+".png"))==OK,"1:1 entrance crop "+id)
			frames.append([id,b.tick]);last=b.tick;ix+=1
	Engine.max_fps=previous
	t.app.paused=true
	t.opening.entrance_footage={"mode":mode,"normal_speed":t.app.speed,"controlled_max_fps":8 if mode=="slow-render" else previous,"frames":frames,"render_samples":records}
	t.verify(frames.size()>=5,"actual native entrance film")

