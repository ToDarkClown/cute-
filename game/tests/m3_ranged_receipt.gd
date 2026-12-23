extends RefCounted
## Stage real R queues through legally bought defenders, record actual enemy cue and target.
const G=preload("res://tests/m1_g134_gallery.gd")
const H=preload("res://tests/t10_pressure_gallery.gd")
static func run(t):
	var app=t.app;var m=app.model;var b:Dictionary=m.state.battle
	app.set_process(false);app.paused=false
	var acquired:Dictionary={};var casts:Dictionary={};var live:Dictionary={};var log:Array=[]
	var need:Array=["shell_thrower","chestnut_slinger"] if m.m3_lane_mix=="mixed" else (["shell_thrower"] if m.m3_lane_mix=="shell" else ["chestnut_slinger"])
	for wave in m.level().waves.size():
		if b.phase!="prep":break
		for i in b.plots.size():
			if m.mature(i):m.farm(i,false)
			if b.plots[i]<0:m.farm(i,false,"leafy" if m.battle_crop_open("leafy") else "daikon")
		var spots:Array
		if m.m3_sample=="S1":spots=[83,82,70,81,68,85]
		else:spots=[68,82,81,53,54,51]
		var roster:=["bigmouth","mushroom","healer","longneck","mushroom","bigmouth","healer"]
		for idx in range(b.guardians.size(),mini(roster.size(),3+wave)):
			var actor:String=roster[idx]
			var pad:=-1;var best:=INF
			for c:int in m.m1_layout().pad_to_cell:
				var p:int=m.m1_layout().cell_to_pad[c]
				if not m.placement_error(actor,p).is_empty():continue
				var delta:=G.p(c).distance_squared_to(G.p(spots[idx%spots.size()]))
				if delta<best:best=delta;pad=p
			if pad>=0:m.place(actor,pad)
		app.main_view.rebuild()
		if not m.start_wave():break
		app.main_view.refresh();app.main_view.sync_actors()
		for step in 4500:
			if b.phase!="battle":break
			var stamp:int=b.tick;m.events.clear();m.tick()
			var show:Array=[]
			for ev:Dictionary in m.events:
				if ev.kind!="enemy_skill_cue" or ev.get("actor","") not in need:continue
				var a:String=ev.actor;var source:int=ev.source_id;var phase:String=ev.phase
				var key:="%s/%s"%[a,source]
				if casts.has(a):continue
				if phase=="cancel":
					live.erase(key);continue
				if ev.target_ids.is_empty() or ev.targets.is_empty():continue
				if phase=="warn":live[key]={"target":ev.target_ids[0],"steps":[]}
				if not live.has(key) or live[key].target!=ev.target_ids[0]:continue
				var n:int=live[key].steps.size()
				if n<3 and ["warn","flight","cast"][n]==phase:show.append(ev.duplicate(true))
			if not show.is_empty():
				app.main_view.refresh();app.main_view.sync_actors();app.dispatch_battle_events(wave,stamp)
				for ev:Dictionary in show:
					var key:="%s/%s"%[ev.actor,ev.source_id]
					if not live.has(key) or casts.has(ev.actor):continue
					var name_:="R-%s-w%02d-t%03d-%s-%s"%[ev.actor,wave+1,stamp,ev.source_id,ev.phase]
					var row:Dictionary=await H.capture(t,ev,name_,wave+1,stamp)
					live[key].steps.append(row);acquired[ev.actor]=true;log.append(row)
					if ev.phase=="cast":casts[ev.actor]=live[key].duplicate(true)
			elif step%100==0:await t.frames(1)
			if casts.size()==need.size():break
		if casts.size()==need.size():break
		live.clear()
		for j in 8:
			if b.phase!="reward" or b.reward_queue.is_empty():break
			var choices:Array=m.current_route_options()
			if choices.is_empty():choices=b.candidates
			if choices.is_empty() or not m.choose_upgrade(choices[0],b.reward_queue[0].source):break
		if b.phase=="goal":m.complete_goal()
	t.opening.ranged_capture={"expected":need,"observed":casts,"all_cue_frames":log,"source":"actual R queue; no spawned, teleported, or damaged enemies; legal harvest/recruits, model time accelerated between receipts"}
	t.verify(casts.size()==need.size(),"complete natural ranged warning / flight / hit for both expected attackers")
