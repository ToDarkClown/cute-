extends RefCounted
# Identical signed switching wave, real placement and tick loop. No edits to HP or queue.
static func run(t)->void:
	var m=t.app.model
	var b:Dictionary=m.state.battle
	var v=t.app.main_view
	t.app.paused=true
	preload("res://tests/m45_qualification.gd").selected_wave_boundary(m,1)
	var cells:Array=preload("res://tests/m3_play_gallery.gd").free_ids(m)
	for pair in [["bigmouth",64],["fog",50],["bigmouth",67]]:
		cells.sort_custom(func(x,y):return Vector2(x%15,x/15).distance_squared_to(Vector2(pair[1]%15,pair[1]/15))<Vector2(y%15,y/15).distance_squared_to(Vector2(pair[1]%15,pair[1]/15)))
		if b.food>=m.definition(pair[0]).cost:m.place(pair[0],m.m1_layout().cell_to_pad[cells.pop_front()])
	t.verify(m.start_wave(),"start actual W2")
	v.rebuild()
	var stats:={"ticks":0,"close":0,"pairs":0,"merge":0,"slow":0,"held":0,"nearest":[],"guards":str(b.guardians)}
	while b.phase=="battle" and stats.ticks<2400:
		m.tick()
		stats.ticks+=1
		var points:Array=[]
		for e in b.enemies:
			var p:Vector2=m.enemy_position(e)
			var nearest:=INF
			for other in points:
				var d:=p.distance_to(other[0])
				nearest=minf(nearest,d)
				if d<50:
					stats.pairs+=1
					if d<14:stats.close+=1
					if e.lane!=other[1]:stats.merge+=1
					if e.slow>0 or other[2]>0:stats.slow+=1
					if e.target>=0 or other[3]>=0:stats.held+=1
			if nearest<100:stats.nearest.append(snappedf(nearest,.1))
			points.append([p,e.lane,e.slow,e.target])
		if stats.ticks in [200,260,320,380,440,500,560,620,680,740,800]:
			v.sync_actors()
			await t.frames(3)
			await t.shot("crowd-%04d"%stats.ticks)
	stats.phase=b.phase
	stats.hp=b.hp
	t.opening.spacing=stats
	t.verify(b.phase!="battle","wave finished")
