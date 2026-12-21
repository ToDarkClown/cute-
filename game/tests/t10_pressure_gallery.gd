extends RefCounted
## G134 pressure shots from untouched natural queue, with legal play. A viewport
## receipt differs from a full real-time playthrough: skip idle ticks when recording.
static func farm_and_place(m,b)->void:
	for i in b.plots.size():
		if m.mature(i):m.farm(i,false)
		if b.plots[i]<0:m.farm(i,false,"leafy" if m.battle_crop_open("leafy") else "daikon")
	for pair in [["bigmouth",7],["mushroom",5],["fog",4],["healer",3],["bigmouth",0],["bell",2],["longneck",6],["deepseek",1]]:
		if m.placement_error(pair[0],pair[1])=="":m.place(pair[0],pair[1])

static func xy(v:Array)->Vector2:return Vector2(v[0],v[1])
static func capture(t,cue:Dictionary,name_:String,wave:int,stamp:int)->Dictionary:
	var app=t.app
	var m=app.model
	var view=app.main_view
	var cam=view.board.get_global_transform_with_canvas()
	view.refresh();view.sync_actors()
	await t.frames(4 if cue.phase=="flight" else 2)
	await t.shot(name_)
	var q:Vector2=cam*xy(cue.position)
	var p:Vector2=cam*xy(cue.targets[0])
	return {"phase":cue.phase,"actor":cue.actor,"source":cue.source_id,"target":cue.target_ids[0],"wave":wave,"event_tick":stamp,
		"file":name_+".png","effect":cue.effect,"label":cue.cast_label,"hp_lost":cue.get("hp_lost",0),"shield_lost":cue.get("shield_lost",0),
		"screen_from":[q.x,q.y],"screen_target":[p.x,p.y],"seed":m.state.battle.seed,"width":t.root.size.x,"height":t.root.size.y}

static func run(t)->void:
	var app=t.app;var m=app.model
	app.set_process(false);app.paused=false;app.speed=1
	t.root.size=Vector2i(1280,720)
	await t.frames(4)
	var b=m.state.battle
	var pending:Dictionary={};var done:Dictionary={};var seen:Dictionary={}
	var prep:Array=[]
	for w in m.level().waves.size():
		b=m.state.battle
		if b.phase!="prep":break
		farm_and_place(m,b)
		var team:Array=[]
		for g in b.guardians:team.append([g.actor,g.pad])
		prep.append({"wave":w+1,"lineup":team,"food":b.food})
		app.main_view.rebuild()
		t.verify(m.start_wave(),"pressure: legal wave "+str(w+1))
		b=m.state.battle
		app.main_view.refresh();app.main_view.sync_actors()
		for k in 4000:
			if b.phase!="battle":break
			var stamp:int=b.tick
			m.events.clear();m.tick()
			b=m.state.battle
			var notices:Array=[]
			for ev in m.events:
				if ev.kind!="enemy_skill_cue" or ev.get("actor","") not in ["shell_thrower","chestnut_slinger"] or done.has(ev.actor):continue
				var actor:String=ev.actor
				seen[actor+"/"+str(ev.phase)]=int(seen.get(actor+"/"+str(ev.phase),0))+1
				if ev.phase=="cancel":
					if pending.has(actor) and pending[actor].source==ev.source_id:pending.erase(actor)
					continue
				if ev.target_ids.is_empty() or ev.targets.is_empty():continue
				var target=int(ev.target_ids[0])
				if ev.phase=="warn" and not pending.has(actor):
					pending[actor]={"source":ev.source_id,"target":target,"frames":[]}
				if not pending.has(actor):continue
				var match_:Dictionary=pending[actor]
				if match_.source!=ev.source_id or match_.target!=target:continue
				var order:Array=["warn","flight","cast"]
				if match_.frames.size()>=order.size() or order[match_.frames.size()]!=ev.phase:continue
				notices.append(ev.duplicate(true))
			if not notices.is_empty():
				if app.modal_open:app.close_modal()
				app.main_view.refresh();app.main_view.sync_actors()
				app.dispatch_battle_events(w,stamp)
				for cue in notices:
					var actor:String=cue.actor
					if not pending.has(actor):continue
					var name_:="C-%s-w%02d-t%03d-%s-%s"%[actor,w+1,stamp,cue.source_id,cue.phase]
					var rec=await capture(t,cue,name_,w+1,stamp)
					pending[actor].frames.append(rec)
					if cue.phase=="cast":
						done[actor]=pending[actor].duplicate(true);pending.erase(actor)
			elif k%100==0:await t.frames(1)
			if done.size()==2:break
		if done.size()==2:break
		pending.clear()
		for j in 8:
			b=m.state.battle
			if b.phase!="reward" or b.reward_queue.is_empty():break
			var choices:Array=m.current_route_options()
			if choices.is_empty():choices=b.candidates
			if choices.is_empty() or not m.choose_upgrade(choices[0],b.reward_queue[0].source):break
		b=m.state.battle
		if b.phase=="goal":m.complete_goal()
	t.verify(done.size()==2,"both naturally spawned attackers have same-source and same-target windup / flight / hit")
	t.observations.append({"pressure_gallery":true,"seed":m.t10_seed,"ranged":m.t10_ranged,"lineups":prep,"naturally_observed":seen,
		"captures":done,"scope":"real G134 queue and exact native viewport; fixed player placements, idle ticks accelerated, no injected spawns, cash, wounds or altered trajectories"})
