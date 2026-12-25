extends RefCounted
## Actual P03 first-wave input and scout contacts; no granted food or injected enemies.
const Scout=preload("res://scripts/garden_guard/s7_frontline_outpost.gd")
const G=preload("res://tests/m1_g134_gallery.gd")
const Placement=preload("res://tests/m3_play_gallery.gd")
const Cells=preload("res://tests/m1_g134_layout.gd")
static func capture(t,label:String)->void:
	var view=t.app.main_view
	view.refresh();view.sync_actors()
	await t.frames(3)
	if DisplayServer.get_name()!="headless":await t.shot(label)

static func run(t)->void:
	var app=t.app;var m=app.model;var v=app.main_view
	var b:Dictionary=m.state.battle
	var lay:Dictionary=m.m1_layout();var s:Dictionary=b.outpost
	var current:bool=lay.has("trial_outpost_progress")
	var legacy_b2:bool=m.m32_scenery=="B2" and not current
	t.verify(m.m3_sample=="P03" and b.wave==0 and b.phase=="prep","P03 real fresh first-wave prep")
	var corners:Array=lay.paths[int(s.lane)]
	t.verify(corners.slice(0,4)==[[14,1],[13,1],[13,5],[10,5]],"actual east approach runs down then left across three cells")
	var right:=Cells.center(13+15*5)
	var straight_start:=Cells.center(8+15*5);var straight_end:=Cells.center(5+15*5)
	var mid:=straight_start.lerp(straight_end,.5)
	var p:=Scout.point(m)
	var up:Vector2=m.enemy_position({"lane":s.lane,"distance":s.at-12})
	var scout=v.actor_layer.get_node("FrontlineScout")
	t.verify(is_instance_valid(scout) and scout.attack!=null and scout.death!=null,"real battle actor, attack and death strips present")
	t.verify(p.distance_to(mid if current else (Vector2(704,368) if legacy_b2 else right))<.51,"B2 true straight midpoint; B1 true elbow retained")
	t.verify(int(s.face)==(1 if m.m32_scenery=="B2" else -1),"fresh idle uses actual intended facing")
	t.verify(scout.position.distance_to(p+scout.FOOT_OFFSET)<.51,"actor foot and own HP handoff follow model anchor")
	if current:
		var progress:float=float(s.at)/m.path_length(int(s.lane))
		t.verify(progress>=.45 and progress<=.55 and corners.slice(6,8)==[[8,5],[5,5]],"middle of full traveled lane, not the old first short straight")
		t.verify(up.x>p.x and absf(up.y-p.y)<.51,"actual upstream point is right of the scout")
		t.verify(m.wave_queue().size()>=15,"current quantity floor unchanged")
		t.verify(lay.initial_free==m.m3_free_cells(),"no legal placement lost to new road contact")
		var flank:=0;var approach:=0
		for key in [66,67,96,97]:
			if m.m1_cell_state(key)=="free":flank+=1
		for key in [8,9,22,37,39,44,52,54,59,69,71,72,89]:
			if m.m1_cell_state(key)=="free":approach+=1
		t.verify(flank>0 and approach>0,"real clickable defense exists both beside and well before the scout")
		t.observations.append({"free_approach_feet":approach,"free_flank_feet":flank,"route_progress":progress})
	t.observations.append({"scenery":m.m32_scenery,"approach":corners.slice(0,4),"contact":str(p),"upstream12":str(up),"sprite_foot":str(scout.position),"mid":str(mid),"right_elbow":str(right),"free":m.m3_free_cells(),"units":m.wave_queue().size(),"at":s.at,"lane_length":m.path_length(int(s.lane)),"initial_face":s.face})
	await capture(t,"01-prep")
	if not current:return
	var ids:Array=Placement.free_ids(m)
	ids.sort_custom(func(a,b_):return Cells.center(a).distance_squared_to(p)>Cells.center(b_).distance_squared_to(p))
	t.verify(not ids.is_empty() and await G.select_guard(t,"bigmouth"),"choose real melee guard away from right-side probe")
	if ids.is_empty():return
	await G.tap(t,ids[0])
	t.verify(b.guardians.size()==1 and b.guardians[0].actor=="bigmouth" and Cells.center(ids[0]).distance_to(p)>300,"only player guard is melee and over 300px away")
	await t.click_control(v.start)
	t.verify(b.phase=="battle","normal player starts W1")
	if b.phase!="battle":return
	app.set_process(false)
	var hold_id:=-1;var hit:=false;var h0:=0;var f0:=-1;var holding_tick:=-1
	for k in 1900:
		if b.phase!="battle":break
		var old:int=s.landed
		m.events.clear();m.tick()
		if hold_id<0:
			for e:Dictionary in b.enemies:
				if e.get("outpost_held",false):
					hold_id=e.id;h0=e.hp;f0=s.face;holding_tick=b.tick
					var at:Vector2=m.enemy_position(e)
					t.verify(at.x>p.x and absf(at.y-p.y)<.51 and absf(at.x-p.x)<=28,"first real target stopped on right, on same straight")
					t.verify(s.face==1 and s.swings>0,"first swing faces incoming target")
					t.observations.append({"held":hold_id,"kind":e.actor,"hp_before":h0,"enemy_at":str(at),"contact_tick":b.tick,"face":s.face})
					await capture(t,"02-block")
					break
		if hold_id>=0 and s.landed>old:
			var after:=0
			for e:Dictionary in b.enemies:
				if e.id==hold_id:after=e.hp;break
			t.verify(after<h0 and s.face==1 and (b.tick-holding_tick)==Scout.HIT_FRAME,"real slash on designated hit frame reduced actual target HP facing right")
			t.observations.append({"resolved":hold_id,"hp_after":after,"landed":s.landed,"actor_frame":scout.frame(s),"hit_tick":b.tick,"face":s.face})
			await capture(t,"03-impact");hit=true;break
	t.verify(hold_id>=0 and f0==1 and hit,"interception and real damage confirmed on W1")
	t.verify(m.restart_campaign() and m.state.battle.outpost.face==1 and Scout.point(m).distance_to(mid)<.51,"new attempt restores corrected contact and idle facing")
