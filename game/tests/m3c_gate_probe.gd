extends RefCounted
## Runs through the normal M3 B2 view + native viewport event route. Momentary
## low-grain state is an explicitly labelled isolated rejection fixture.
const Gate=preload("res://tests/m3c_gate_ink.gd")
const Art=preload("res://tests/m3c_art.gd")
const G=preload("res://tests/m1_g134_gallery.gd")
static func snap(t,label:String)->void:
	if DisplayServer.get_name()!="headless":await t.shot(label)
static func run(t)->void:
	var v=t.app.main_view;var m=t.app.model;var b:Dictionary=m.state.battle;var lay:Dictionary=m.m1_layout()
	t.verify(v.m3c_enabled(),"M3-C isolated renderer active")
	var ports:Array=Gate.geometry(lay,v.m3c_region());var geometry:Array=[];var cells:Dictionary={}
	for port:Dictionary in ports:
		var p:Vector2=port.point;var lanes:Array=port.lanes;var first:int=lanes[0]
		var actual:Vector2=m.enemy_position({"lane":first,"distance":0.})
		var next:Vector2=m.enemy_position({"lane":first,"distance":12.})
		t.verify(Art.tex(port.art)!=null and Art.tex(port.idle)!=null,"theme-specific active/dormant body "+str(port.number))
		t.verify(p.distance_to(actual)<1. and p.direction_to(next).dot(port.dir)>.998,"arrow equals real first movement "+str(port.number))
		t.verify(not cells.has(port.cell),"physical mouth painted once")
		cells[port.cell]=true
		if not port.mouth:
			var shoulder:Vector2=port.body.position+Vector2(.5,.86)*port.body.size
			t.verify(absf((shoulder-p).dot(Vector2(port.dir).orthogonal()))>=27. or p.distance_to(shoulder)>32.,"edge sign foot on shoulder, not at spawn")
		t.verify(not port.plate.has_point(p) and v.m3_base_marks.get_index()<v.actor_layer.get_index() and v.road_arrow_layer.get_index()<v.actor_layer.get_index(),"number offset; art and ripples below actors")
		geometry.append({"number":port.number,"lanes":lanes,"physical_start":str(port.cell),"direction":str(port.dir),"kind":"internal" if port.mouth else "edge","art":port.art,"badge":str(port.plate)})
	if lay.sample=="P06":
		t.verify(ports.size()==2 and lay.lane_meta.size()==4,"P06 projects four real lanes to exactly two mouths")
		for r:Dictionary in ports:
			var p:Vector2=r.point
			var status_rect:=Rect2(p+Vector2(15 if p.y<=90. else -25,-50),Vector2(47,24))
			t.verify(not status_rect.intersects(r.plate) and not status_rect.intersects(r.body),"new sign and actual fixed north/south status plaque do not overlap")
	if lay.sample=="P07":t.verify(ports.all(func(r):return r.mouth),"P07 uses both true internal caves")
	t.opening["m3c_spawn_ports"]=geometry
	await snap(t,"gate-00-preparation")
	if not lay.seals.is_empty():
		var cell:int=lay.seals[0];var pad:int=lay.cell_to_pad[cell]
		var food:int=b.food;var cost:int=m.GrainPads.COST;var wallet:int=m.state.profile.coins;var free0:int=m.m3_free_cells()
		var has_cash:bool=b.food>=cost
		await G.over(t,cell);await G.tap(t,cell)
		t.verify(m.GrainPads.blocked(b,pad) and b.food==food and v.seal_click_pad==pad,"single viewport click confirms visually without paying")
		await snap(t,"seal-01-confirm")
		# One controlled balance fault; do not call the transaction from the fixture.
		b.food=cost-1;v.refresh();await t.frames(2);await G.tap(t,cell);await G.tail(t,cell)
		t.verify(m.GrainPads.blocked(b,pad) and b.food==cost-1 and m.m3_free_cells()==free0,"native double click with insufficient grain fails without freeing or charging")
		await snap(t,"seal-02-insufficient")
		b.food=food;v.refresh();await t.frames(2)
		if has_cash:
			await G.tap(t,cell);await G.tail(t,cell)
			t.verify(m.m1_cell_state(cell)=="free" and b.food==food-cost and m.m3_free_cells()==free0+1 and int(m.state.profile.coins)==wallet,"native double click buys once, wallet unaffected, immediate released grid")
			await snap(t,"seal-03-open-a");await t.create_timer(.16).timeout;await snap(t,"seal-04-open-b")
			await G.tail(t,cell)
			t.verify(m.m1_cell_state(cell)=="free" and b.food==food-cost,"third click cannot issue a second purchase")
			await t.create_timer(.76).timeout
			t.verify(v.m1_ink.get_node_or_null("M3CSealFeedback")==null and v.sealed_pad_at(G.p(cell))<0,"last animation node gone and no remaining seal input")
			await snap(t,"seal-05-cleared")
			await G.select_guard(t,"bigmouth");await G.tap(t,cell)
			t.verify(m.m1_cell_state(cell)=="occupied" and not m.fallen_guard_on_pad(pad).size(),"actual recruit on newly opened foot")
	else:t.observations.append({"seal":"no configured seal on this map"})
	if b.guardians.is_empty():
		for cell in 120:
			if m.m1_cell_state(cell)=="free":
				await G.select_guard(t,"bigmouth");await G.tap(t,cell)
				if not b.guardians.is_empty():break
	if b.guardians.is_empty():t.verify(false,"probe could not afford a natural guardian");return
	await t.click_control(v.start)
	t.verify(b.phase=="battle","natural wave started through battle control")
	if b.phase!="battle":return
	var rows:Array=[];var begin:=Time.get_ticks_msec();var saved:=0
	var checked:=0;var errors:=0;var old_tick:=-1
	while b.phase=="battle" and Time.get_ticks_msec()-begin<8200 and saved<3:
		await t.process_frame
		var tick:int=b.tick
		if tick==old_tick:continue
		old_tick=tick
		v.update_entry_light(0.)
		for port:Dictionary in ports:
			var due:=999999
			for i in port.lanes:due=mini(due,int(v.m3_next_ticks.get(i,999999)))
			var want:bool=due<=tick+80
			if Gate.live_port(port,v.entry_lanes)!=want:errors+=1
			checked+=1
		var recent_actor:=false
		for port:Dictionary in ports:
			if Gate.recent(v,port)>=0:recent_actor=true;break
		if (saved==0 and tick>=3) or (saved==1 and recent_actor) or (saved==2 and tick>=int(rows[-1].tick)+5):
			rows.append({"tick":tick,"cursor":b.spawn_cursor,"physical_port_count":ports.size(),"live_lanes":Array(v.entry_lanes),"actors":b.enemies.size(),"recent_actor":recent_actor})
			await snap(t,"gate-1%d-live"%saved);saved+=1
	t.verify(checked>0 and errors==0,"actual encounter: all measured physical warnings respect next 80 ticks")
	t.verify(saved>=2,"observed first real actor and active-flow window")
	t.opening["m3c_spawn_frames"]=rows;t.opening["m3c_spawn_window_samples"]=checked
