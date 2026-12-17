extends "res://tests/s5_balance_v2_test.gd"
const SK=preload("res://scripts/garden_guard/s5_campaign_skills.gd")

func scene(id: String, spells: Array) -> RefCounted:
	var m=Model.new()
	check(m.start_campaign_preview(id),"open official "+id)
	check(m.start_mission(false,id),"normal source mission "+id)
	check(m.new_skill_kit(),"active revision "+id)
	check(m.equip_tools(spells),"equip dual slots "+id+" "+str(spells))
	check(guard(m,"bigmouth",0).hp>0,"place legal guard")
	return m

func finish_cast(m: RefCounted,id: String,p: Vector2,target: int=-1) -> void:
	var b: Dictionary=m.state.battle
	var before: Array=[b.food,b.commands_left,b.tool_events.size()]
	check(not m.tool_preview(id,p,target).is_empty(),"predict "+id)
	check(m.use_tool(id,p,target),"cast "+id)
	check([b.food,b.commands_left,b.tool_events.size()]==[before[0]-2,before[1]-1,before[2]+1],id+" single food/charge/receipt")
	check(not m.events.is_empty() and m.events.count(m.events.back())==1 and m.events.back().kind=="s5_tool","one cast event "+id)

func early() -> void:
	var m=Model.new()
	m.state.settings.s5_tutorials.append("guide1.skill.manual")
	check(m.start_mission(false,"G001"),"fresh official G001")
	check(m.state.battle.tools==["",""] and not m.tool_open("whistle_focus"),"fresh starts empty and G001 remains locked")
	for row in [["G003",1],["G004",2],["G007",3],["G010",4],["G013",5],["G019",6],["G026",7]]:
		check(m.start_campaign_preview(row[0]),"open "+row[0])
		check(SK.ORDER.filter(m.tool_open).size()==row[1],"staged unlock "+row[0])
	check(m.start_campaign_preview("G003"),"replay food budget G003")
	check(m.state.battle.food==6,"new G003 starts with 6")
	check(m.place("bigmouth",0) and m.place("healer",1) and m.state.battle.food==2,"two guards leave affordable free lesson")
	var p: Dictionary=m.state.profile
	p.supply=2000
	m.grant_tree_node("bomb")
	check("bomb" in p.tree,"legacy paid recipe exists")
	check(m.start_mission(false,"G003","",false,true) and m.tool_open("bean_bomb"),"paid recipe persists into a fresh sortie and opens drum")

func cart_and_rewind() -> void:
	var m=scene("G026",["whistle_focus","grass_hedge"])
	sandbox(m)
	var b: Dictionary=m.state.battle
	var a: Dictionary=unit(m,"slime",140)
	var c: Dictionary=unit(m,"slime",171)
	var z: Dictionary=unit(m,"slime",195)
	var back: Dictionary=unit(m,"slime",83)
	var off: Dictionary=unit(m,"slime",155,1)
	for e in [a,c,z,back,off]:e.hp=70
	var pt: Vector2=m.enemy_position({"lane":0,"distance":136.0})
	check(not m.use_tool("whistle_focus",Vector2(500,-1)) and b.tool_events.is_empty(),"empty cart aim is free")
	finish_cast(m,"whistle_focus",pt)
	check(a.hp<c.hp and c.hp<z.hp and back.hp==70 and off.hp==70,"bean cart first 3 falling damage, only its lane")
	check(b.focus_id==-1 and b.report.commands.back().targets==[a.id,c.id,z.id],"new cart never invents old focus")
	var before: Array=[a.distance,c.distance,z.distance,off.distance]
	finish_cast(m,"grass_hedge",pt)
	check(a.distance<before[0] and c.distance<before[1] and z.distance<before[2],"rake pushes along own route")
	check(a.lane==0 and off.lane==1 and a.hp<c.hp and a.control_history.size()==1,"rake no lane swaps or HP loss; uses control budget")
	check(m.tool_preview("grass_hedge",pt).is_empty(),"no charges keeps tools off")
	var waves_report: Array=b.report.commands.duplicate(true)
	b.phase="defeat"
	check(m.retry_wave(),"restart previous preparation checkpoint")
	b=m.state.battle
	check(m.new_skill_kit() and b.skill_straw.is_empty() and not b.has("skill_bolt") and b.report.commands.is_empty() and b.tool_events.is_empty(),"retry restores skills and removes transient effects/reports")
	check(waves_report.size()==2 and b.food>0,"no paid result or lost charges in retry")

func soup_and_drum() -> void:
	var m=scene("G026",["radish_aid","bean_bomb"])
	var b: Dictionary=m.state.battle
	var a: Dictionary=b.guardians[0]
	var near := 1
	for i in range(1,m.map_data().pads.size()):
		if m.pad_position(i).distance_to(m.pad_position(a.pad))<m.pad_position(near).distance_to(m.pad_position(a.pad)):near=i
	var other: Dictionary=guard(m,"healer",near)
	sandbox(m)
	var full: int=a.hp
	check(not m.use_tool("radish_aid",m.pad_position(a.pad),a.id) and b.food==98,"full guard does not consume a cast")
	a.hp=24;other.hp=8
	finish_cast(m,"radish_aid",m.pad_position(a.pad),a.id)
	var first: int=a.hp
	check(first>24 and other.hp==8 and a.soup_left==3 and not other.has("soup_left"),"only selected wounded guard heals")
	b.tick+=20;SK.tick_effects(m.combat)
	check(a.hp==first+3 and other.hp==8 and a.hp<full,"soup periodic recovery remains single target")
	var aim: Vector2=m.pad_position(a.pad)
	var lane: Dictionary=SK.lane_at(m,aim)
	var target: Dictionary=unit(m,"slime",lane.distance,lane.lane)
	target.target=a.id
	var real: int=target.hp
	var old: int=m.effective_interval(a)
	var counter: int=a.attack_count
	finish_cast(m,"bean_bomb",aim)
	check(target.hp<real and not other.has("drum_until"),"immediate attack; excludes doctor")
	check(m.effective_interval(a)<old and a.attack_count==counter,"drum does not grant empowered attack counts")
	b.tick=a.drum_until
	check(m.effective_interval(a)==old,"tempo returns after expiration")

func straw_and_quiet() -> void:
	var m=scene("G026",["radish_decoy","quiet_whistle"])
	sandbox(m)
	var p:=Vector2.ZERO
	for y in range(100,490,14):
		for x in range(210,730,14):
			if not m.tool_preview("radish_decoy",Vector2(x,y)).is_empty():
				p=Vector2(x,y)
				break
		if p!=Vector2.ZERO:break
	var lane: Dictionary=SK.lane_at(m,p)
	var b: Dictionary=m.state.battle
	var guard_count: int=b.guardians.size()
	var t: Dictionary=unit(m,"shell_thrower",lane.distance,lane.lane)
	t.throw_damage=8
	t.throw_at=b.tick+12
	t.throw_target=b.guardians[0].id
	t.hp=64
	finish_cast(m,"radish_decoy",p)
	check(t.hp<64 and b.guardians.size()==guard_count and b.skill_straw.lane==lane.lane,"straw attacks chosen lane instantly without guardian slot")
	check(m.tool_preview("radish_decoy",p).is_empty(),"no second straw stack")
	finish_cast(m,"quiet_whistle",m.enemy_position(t))
	check(t.throw_at==Balance.THROW_INTERRUPTED and t.quiet_until>b.tick,"quiet cancels windup without retroactive projectile deletion")
	m.combat.lock_throws()
	check(t.throw_at<0,"quiet keeps next throw from starting")
	b.tick=b.skill_straw.until
	SK.tick_effects(m.combat)
	check(b.skill_straw.is_empty(),"straw lifetime expires")

func repair_and_boss() -> void:
	for id in ["G026","G030","G067","G075","G100"]:
		var m=scene(id,["store_bolt","quiet_whistle"])
		var b: Dictionary=m.state.battle
		sandbox(m)
		var intended: int=-1 if id=="G067" else 1 if b.goal.kind=="dual" else 0
		var aim: Vector2=SK.objective_feedback(m,intended)
		var before: Array=[b.food,b.commands_left]
		check(not m.use_tool("store_bolt",aim) and [b.food,b.commands_left]==before,id+" full target is free")
		if intended==-1:b.goal.cart.hp=b.goal.cart.max_hp-1
		elif b.goal.kind=="dual":b.goal.hp=[4,5]
		else:b.hp=9
		# Simulate a previously issued wood-latch already stored in this save.
		b.skill_bolt=intended
		var before_goal: Dictionary=b.goal.duplicate(true)
		finish_cast(m,"store_bolt",aim)
		check(m.events.back().repair_amount==1 and m.events.back().repair_which==intended,"exact feedback "+id)
		before=[b.food,b.commands_left]
		check(not m.use_tool("store_bolt",aim) and [b.food,b.commands_left]==before,id+" capped with no waste")
		if id=="G067":
			check(b.goal.cart.hp==b.goal.cart.max_hp and b.hp==10 and b.goal.cart.stop_index==before_goal.cart.stop_index,"cart alone gains one; route unchanged")
			var row := {"enemy":"armadillo","lane":m.escort_lane(),"distance":b.goal.cart.distance,"cart_hunter":true}
			m.combat.spawn(row);b.enemies.back().cooldown=0
			var hp: int=b.goal.cart.hp
			m.combat.tick_cart(b,b.mechanics.escort)
			check(b.goal.cart.hp==hp-2,"stored old cart latch cannot protect it")
			b.hp=9
			finish_cast(m,"store_bolt",SK.objective_feedback(m,0))
			check(b.hp==10 and b.goal.cart.hp==hp-2,"escort warehouse specifically repaired, not cart")
		elif id=="G100":
			check(b.hp==10 and b.goal==before_goal,"boss map warehouse gains exactly one")
			m.combat.spawn({"enemy":"roller","lane":0,"distance":250.0,"boss":true})
			var boss: Dictionary=b.enemies.back()
			boss.boss.warning_until=b.tick+10
			finish_cast(m,"quiet_whistle",m.enemy_position(boss))
			check(boss.boss.warning_until==-1 and boss.boss.quiet_phase==boss.boss.phase,"charge interrupted once per phase")
			boss.boss.warning_until=b.tick+10
			check(not SK.silence_eligible(m.combat,boss),"no second boss interrupt this phase")
			boss.distance=m.path_length(boss.lane)
			m.combat.departures()
			check(b.hp==0 and b.goal.result=="boss_escaped","repair never overrides boss breakthrough")
		else:
			check(b.goal.hp==[4,6] if id=="G030" else b.hp==10,"only selected goal gains +1")
			var previous: int=b.goal.hp[intended] if id=="G030" else b.hp
			unit(m,"slime",m.path_length(intended),intended)
			m.combat.departures()
			check((b.goal.hp[intended] if id=="G030" else b.hp)==previous-m.definition("slime",false).leak,"old latch cannot block contact "+id)
			if id=="G075":check(b.goal.shipped==before_goal.shipped,"repair never fulfills order")
			if id=="G030":
				finish_cast(m,"store_bolt",SK.objective_feedback(m,0))
				check(b.goal.hp[0]==5,"other basket remains independently repairable")

func disk_restore() -> void:
	var m=scene("G026",["radish_aid","radish_decoy"])
	var b: Dictionary=m.state.battle
	check(m.start_wave(),"start untouched authored wave for disk")
	m.tick()
	var lead: Dictionary=b.guardians[0]
	lead.hp-=29
	finish_cast(m,"radish_aid",m.pad_position(lead.pad),lead.id)
	var p:=Vector2.ZERO
	for y in range(100,490,14):
		for x in range(210,730,14):
			if not m.tool_preview("radish_decoy",Vector2(x,y)).is_empty():
				p=Vector2(x,y)
				break
		if p!=Vector2.ZERO:break
	finish_cast(m,"radish_decoy",p)
	var store=Store.new()
	store.folder="user://campaign_skills_disk_test"
	check(store.save(m.state),"write legitimate mid-wave isolated save "+store.error)
	var recovered: Variant=store.load_state()
	check(recovered is Dictionary,"reopen isolated mid-wave save "+store.error)
	if not recovered is Dictionary:return
	var new_b: Dictionary=recovered.battle
	check(new_b.skill_revision==b.skill_revision and new_b.tools==b.tools and new_b.skill_locks==b.skill_locks,"revision, slots and locks persist")
	check(new_b.skill_straw==m.normalize(b.skill_straw) and new_b.guardians[0].soup_at==lead.soup_at and new_b.guardians[0].soup_left==3,"straw and one-unit soup restore")
	check(new_b.food==b.food and new_b.commands_left==b.commands_left and new_b.tool_events==b.tool_events,"no duplicate spending after reload")
	b.skill_bolt=0
	check(store.save(m.state),"previous wooden latch save still accepted "+store.error)
	var older: Variant=store.load_state()
	check(older is Dictionary and older.battle.get("skill_bolt")==0,"previous latch snapshot restores without rejection")
	if older is Dictionary:
		m.state=older
		var hp: int=m.state.battle.hp
		unit(m,"slime",m.path_length(0),0)
		m.combat.departures()
		check(m.state.battle.hp==hp-m.definition("slime",false).leak,"loaded unused latch does not block damage")

func old_snapshot() -> void:
	var m=scene("G026",["whistle_focus","radish_aid"])
	var b: Dictionary=m.state.battle
	for k in ["skill_revision","skill_locks","skill_straw","skill_bolt"]:b.erase(k)
	sandbox(m)
	var a: Dictionary=unit(m,"slime",160)
	var other: Dictionary=unit(m,"slime",190)
	a.hp=70;other.hp=70
	check(not m.new_skill_kit() and m.skill_specs().size()==5,"missing revision keeps historical five")
	check(m.use_tool("whistle_focus",m.enemy_position(a),a.id),"old save still casts")
	check(b.focus_id==a.id and other.hp==70 and m.events.back().get("skill_revision",0)==0,"legacy direct focus behavior unchanged")
	check(m.start_mission(false,"G026","",false,true) and m.new_skill_kit() and m.state.battle.tools==["whistle_focus","radish_aid"],"full restart upgrades semantics, keeps equipped slots")

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if not "--test-user" in args:quit(2);return
	early()
	cart_and_rewind()
	soup_and_drum()
	straw_and_quiet()
	repair_and_boss()
	disk_restore()
	old_snapshot()
	var report := FileAccess.open(args[0],FileAccess.WRITE)
	report.store_string(JSON.stringify({"assertions":assertions,"failures":failures},"\t"))
	report.close()
	print("Campaign skill kit: %d assertions; %d failures." % [assertions,failures.size()])
	quit(0 if failures.is_empty() else 1)
