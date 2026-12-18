extends SceneTree
## Shipped G008 entry and complete legal waves; no seeded foes, HP, food, timers or progress within the level.
const App := preload("res://scenes/garden_guard/app.tscn")
var failures:Array[String]=[]
var assertions:=0

func _initialize() -> void:
	run.call_deferred()

func check(ok:bool,label:String) -> void:
	assertions+=1
	if not ok:failures.append(label)

func journey(app:Node,old:bool,counter:bool) -> Dictionary:
	var m=app.model
	m.campaign.overrides.erase("G008")
	if old:m.campaign.overrides.G008=m.campaign.base_level("G008",6)
	m.start_campaign_preview("G007")
	m.state.profile.cleared.append("G007")
	m.unlock_clear("G007")
	m.state.mission_counter=7 # Same first-visit counter in all three runs.
	app.mission_prompt("G008") # Player-facing level-selection action; previous progress is the only fixture.
	var b:Dictionary=m.state.battle
	var row={"old":old,"counter":counter,"seed":b.seed,"revision":b.get("campaign_snapshot",{}).get("level",{}).get("content_revision",-1),"events":[],"skills":[],"formation":[],"first_hit":-1,"first_block":-1,"at96":-1,"at175":-1,"same_fire_ticks":0,"first_shared_fire_tick":-1,"attacks_on_pair":[],"haste_steps":0,"max_real_speed":0.0,"placements":[],"outcome":"","end_hp":-1}
	check(b.level=="G008" and b.wave==0 and not b.assist_used,"shipped G008 opens at W1 without assistance")
	if b.level!="G008":return row
	check(m.equip_tools(["grass_hedge","whistle_focus"]),"G008 can legally equip sweep and bean cart at entry")
	var step:=0
	var third_started:=false
	var enemy_id:=-1
	var used:=false
	while step<12000:
		step+=1
		match b.phase:
			"prep":
				for i in b.plots.size():
					if m.mature(i):m.farm(i)
					if b.plots[i]==-1:m.farm(i)
				if not b.started:
					for pair in [["bigmouth",2],["bigmouth",5],["longneck",4]]:
						if m.place(pair[0],pair[1]):row.placements.append(pair)
				if b.wave==2:
					third_started=true
					row.formation=m.wave_queue().duplicate(true)
				if not m.start_wave():break
			"reward":
				if b.reward_queue.is_empty():break
				m.decline_balance_reward(b.reward_queue[0].source)
			"battle":
				var prev:=-1.0
				if b.wave==2:
					for e in b.enemies:
						if e.actor=="armadillo":
							prev=e.distance
							enemy_id=e.id
						if e.actor=="wind_hare" and b.tick<e.cast_at and not used and counter:
							var point:Vector2=m.enemy_position(e)
							var before:int=b.food
							used=m.use_tool("grass_hedge",point)
							if used:
								row.skills.append({"tick":b.tick,"food_spent":before-b.food,"at":[point.x,point.y]})
								for ev in m.events:
									if ev.kind=="s5_support_interrupt" and ev.from==e.id:row.events.append({"kind":ev.kind,"tick":b.tick})
				var wave:int=b.wave
				m.tick()
				if wave!=2:continue
				for e in b.enemies:
					if e.actor!="armadillo":continue
					enemy_id=e.id
					if e.distance>=96 and row.at96<0:row.at96=b.tick
					if e.distance>=175 and row.at175<0:row.at175=b.tick
					if prev>=0 and e.get("move_up_until",0)>b.tick:
						row.haste_steps+=1
						row.max_real_speed=maxf(row.max_real_speed,(e.distance-prev)*20.0)
				var paired:=false
				var foes: Array=b.enemies.filter(func(e):return e.actor in ["armadillo","wind_hare"] and e.hp>0)
				if foes.size()==2:
					for g in b.guardians:
						if g.actor!="longneck" or g.hp<=0:continue
						var radius:float=m.stats(g.actor).radius
						var gp:Vector2=m.pad_position(g.pad)
						if gp.distance_to(m.enemy_position(foes[0]))<=radius and gp.distance_to(m.enemy_position(foes[1]))<=radius:
							paired=true
				if paired:
					row.same_fire_ticks+=1
					if row.first_shared_fire_tick<0:row.first_shared_fire_tick=b.tick
				for ev in m.events:
					if ev.kind=="hit" and foes.any(func(e):return e.id==ev.to):row.attacks_on_pair.append([b.tick,ev.from,ev.to])
					if ev.kind in ["s5_support_cast","s5_support_warning"] and ev.get("effect")=="move_up":
						row.events.append({"kind":ev.kind,"tick":b.tick,"actor":ev.get("actor",""),"from":ev.from,"target_ids":ev.get("target_ids",[]),"target_positions":ev.get("targets",[]),"label":ev.get("cast_label","")})
					if ev.kind=="hit" and ev.to==enemy_id and row.first_hit<0:row.first_hit=b.tick
					if ev.kind=="s5_block" and ev.to==enemy_id and row.first_block<0:row.first_block=b.tick
			_:break
	row.outcome=b.phase
	row.end_hp=b.hp
	row.target=enemy_id
	check(third_started and row.outcome=="victory","same early zero-growth lineup plays all four real waves")
	return row

func run() -> void:
	var args:=OS.get_cmdline_user_args()
	if not "--test-user" in args:quit(2);return
	var app:=App.instantiate()
	root.add_child(app)
	await process_frame
	var rows:Array=[]
	for mode in [[true,false],[false,false],[false,true]]:
		rows.append(journey(app,mode[0],mode[1]))
	var old:Dictionary=rows[0];var normal:Dictionary=rows[1];var sweep:Dictionary=rows[2]
	check(old.seed==normal.seed and normal.seed==sweep.seed,"matched natural seed")
	check(old.revision==6 and normal.revision==7 and sweep.revision==7,"archive and live index pinned")
	check(old.events.is_empty(),"old cross-lane W3 genuinely has no whistle target")
	check(normal.events.any(func(v):return v.kind=="s5_support_cast" and v.target_ids==[normal.target] and v.actor=="wind_hare"),"real armadillo receives the cast from the deployed hare")
	check(normal.same_fire_ticks>0,"same archer can actually cover the pair on their shared lane")
	check(normal.haste_steps>0 and normal.max_real_speed>55,"fast ally physically accelerates")
	check(not sweep.skills.is_empty() and sweep.events.any(func(v):return v.kind=="s5_support_interrupt"),"first-visit legal sweep interrupts only actual warning")
	check(sweep.at96>normal.at96 and normal.at96>0,"counter changes leading unit arrival")
	var out:=FileAccess.open(args[0],FileAccess.WRITE)
	out.store_string(JSON.stringify({"complete":true,"assertions":assertions,"failures":failures,"rows":rows},"  "))
	out.close()
	app.queue_free()
	await process_frame
	quit(0 if failures.is_empty() else 1)
