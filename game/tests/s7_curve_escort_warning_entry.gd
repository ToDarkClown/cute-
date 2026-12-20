extends "res://tests/s7_curve_player_entry_smoke.gd"
## Exact native route labels through the real picker, actual wave spawns and dedicated viewport (not an OS automation hook).
func _initialize()->void:
	if DisplayServer.get_name()!="headless":
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS,true)
		DisplayServer.window_set_position(Vector2i(-6000,-6000))
	super._initialize()
func sample(rec:Dictionary)->void:
	await super.sample(rec)
	var m=app.model
	if m.state.battle.level!=rec.id:return
	check(m.start_mission(false,rec.id),"same official mission, normal player restart")
	var rows=JSON.parse_string(FileAccess.get_file_as_string(str(rec.lineup)))
	app.close_modal();app.paused=false;app.main_view.rebuild()
	var saved:Dictionary={}
	var counts:Dictionary={}
	var found_labels:Dictionary={}
	var diagnostics:Array=[]
	var expected_count:=0
	for w in m.level().waves:
		for s in w.spawns:
			if s.has("ambush_progress"):expected_count+=1
	for iw in range(m.level().waves.size()):
		var b:Dictionary=m.state.battle
		if b.phase!="prep":break
		for i in b.plots.size():
			if m.mature(i):m.farm(i)
		for i in b.plots.size():
			if b.plots[i]==-1:m.farm(i,false,"leafy" if m.battle_crop_open("leafy") else "daikon")
		for p in rows.waves[iw].lineup:
			m.place(str(p[0]),int(p[1]))
		if b.guardians.is_empty():m.place("bigmouth",0)
		if not m.start_wave():check(false,"legitimate start of W"+str(iw+1));return
		var wave_spawns:Array=m.level().waves[iw].spawns
		var any_ambush:=false
		for s in wave_spawns:
			if s.has("ambush_progress"):any_ambush=true
		for it in 5200:
			if b.phase!="battle":break
			if any_ambush:
				var cues:Array=app.main_view.live_escort_ambush_marks()
				var pre:Dictionary={}
				for s in wave_spawns:
					if not s.has("ambush_progress"):continue
					var key:String="%d-%d"%[iw+1,int(s.at_tick)]
					var delta:int=int(s.at_tick)-int(b.tick)
					var center:Vector2=m.enemy_position({"lane":s.lane,"distance":m.path_length(s.lane)*s.ambush_progress})
					if delta>0 and delta<=60:
						var matching:Array=cues.filter(func(c):return c.point.distance_to(center)<.1)
						if matching.size()==1:
							counts[key]=int(counts.get(key,0))+1;found_labels[key]=matching[0].caption
						if delta==59 or (cues.size()>1 and not saved.has("multi"+key)):
							var name:String="%s-W%d-T%d"%[rec.id,iw+1,b.tick]
							if not saved.has(name):
								app.main_view.refresh();app.main_view.mechanism_cues.queue_redraw()
								await frames(5)
								var origin:Vector2=app.main_view.mechanism_cues.get_global_transform_with_canvas()*center
								var vrect:Rect2=app.get_viewport().get_visible_rect()
								var on:bool=vrect.grow(-36).has_point(origin)
								check(on,"actual cue center in safe viewport "+name)
								var coordinates:Array=[]
								var font:Font=app.ui_theme.default_font
								for c in cues:
									var w:float=font.get_string_size(c.caption,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x+8.0
									var rect:=Rect2(c.point+Vector2(-w*.5,-47),Vector2(w,23))
									coordinates.append({"caption":c.caption,"xy":[c.point.x,c.point.y],"ink":[rect.position.x,rect.position.y,rect.size.x,rect.size.y]})
								var overlap:=0.0
								if coordinates.size()>1:
									var a:Array=coordinates[0].ink;var z:Array=coordinates[1].ink
									var ra:=Rect2(a[0],a[1],a[2],a[3]);overlap=ra.intersection(Rect2(z[0],z[1],z[2],z[3])).get_area()
								diagnostics.append({"capture":name,"tick":b.tick,"canvas_xy":[origin.x,origin.y],"labels":coordinates,"simultaneous_ink_intersection_px2":overlap})
								if DisplayServer.get_name()!="headless":
									await RenderingServer.frame_post_draw
									var im:=app.get_viewport().get_texture().get_image()
									check(im!=null and not im.is_empty() and im.save_png(str(rec.out).path_join(name+".png"))==OK,"pixel image saved "+name)
								saved[name]=true
							if cues.size()>1:saved["multi"+key]=true
			m.tick()
		for unused in 8:
			if b.phase!="reward":break
			if b.candidates.is_empty() or not m.choose_upgrade(b.candidates[0],b.reward_queue[0].source):break
		if counts.size()==expected_count:
			var complete:=true
			for n in counts.values():complete=complete and int(n)==60
			if complete:break
	check(counts.size()==expected_count and expected_count>0,rec.id+" checked every actual ambush")
	for key in counts:check(int(counts[key])==60,rec.id+" full 60 tick warning "+key)
	evidence.append({"level":rec.id,"ticks_per_cue":counts,"captures":diagnostics,"reported_by_shipped_draw_method":true})
