extends RefCounted
## For --battle on B2 only. Controlled leak receipts are separated from the
## full no-grant/no-injection playthroughs in m32_battle.json.
const K=preload("res://tests/m32_layout.gd")
const Terminal=preload("res://tests/m32_terminal_art.gd")
static func run(t,sample:String)->Array:
	var rows:Array=[]
	for lane in K.row(sample).P.size():
		var m=t.model_for(sample,"N")
		t.verify(m!=null,sample+" controlled bay model")
		if m==null:return rows
		var lay:Dictionary=m.m1_layout();var b:Dictionary=m.state.battle
		var end:Vector2=Terminal.point(lay.goal_cells[0])
		var join:Vector2=Terminal.point(lay.home_junction)
		var pad:=-1;var far:=0.
		for q in m.map_data().pads.size():
			var r:float=m.pad_position(q).distance_to(end)
			if r>far and m.placement_error("bigmouth",q)=="":far=r;pad=q
		var ok:bool=pad>=0 and m.place("bigmouth",pad) and m.start_wave()
		var tag:="%s L%d: "%[sample,lane+1]
		t.verify(ok,tag+"real preparation -> wave")
		if not ok:continue
		b.spawn_cursor=m.wave_queue().size()
		m.combat.spawn({"enemy":"slimelet","lane":lane,"distance":0.})
		var e:Dictionary=b.enemies.back()
		var hp:int=b.hp;var leaks:int=b.leaks;var n:float=m.path_length(lane)
		var travel:Array=[]
		for part:float in [0.,.25,.5,.75,.995]:
			e.distance=n-56.+56.*part
			var xy:Vector2=m.enemy_position(e)
			m.combat.departures()
			t.verify(xy.is_equal_approx(join.lerp(end,part)) and b.hp==hp and b.leaks==leaks and b.enemies.size()==1,tag+"physical spur/no early loss "+str(part))
			travel.append([xy.x,xy.y])
		e.distance=n-.1;m.tick()
		var receipts:Array=m.events.filter(func(evt):return evt.get("kind","")=="leak")
		t.verify(receipts.size()==1 and b.hp<hp and b.leaks==leaks+1 and b.enemies.is_empty(),tag+"single real leak")
		if receipts.is_empty():continue
		var ev:Dictionary=receipts.front();var at:=Vector2(ev.position[0],ev.position[1])
		t.verify(at.is_equal_approx(end) and ev.lane==lane and ev.amount==hp-b.hp,tag+"correct destination/amount")
		var after:int=b.hp;m.tick()
		t.verify(after==b.hp and b.leaks==leaks+1,tag+"next tick no second charge")
		rows.append({"lane":lane,"sample":sample,"origin":str(join),"door_endpoint":str(end),"samples":travel,"receipt":ev,"hp":[hp,after]})
	return rows
