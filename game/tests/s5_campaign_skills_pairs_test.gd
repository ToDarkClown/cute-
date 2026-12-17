extends "res://tests/campaign_s7_strategy_test.gd"

const MAPS := {"G003":["whistle_focus",""],"G006":["whistle_focus","radish_aid"],"G013":["grass_hedge","radish_decoy"],"G026":["bean_bomb","radish_aid"],"G067":["store_bolt","quiet_whistle"]}
var comparison: Array = []

func try_cast(m: RefCounted, id: String) -> bool:
	var b: Dictionary=m.state.battle
	if id=="radish_aid":
		for g in b.guardians:
			if g.hp>0 and g.hp<=m.stats(g.actor).hp*.62 and m.use_tool(id,m.pad_position(g.pad),g.id):return true
	elif id=="store_bolt":
		if b.enemies.any(func(e):return e.get("cart_hunter",false)) and m.use_tool(id,m.CampaignSkills.objective_feedback(m,-1)):return true
	elif id=="bean_bomb":
		for g in b.guardians:
			if g.hp>0 and g.actor!="healer" and m.combat.valid_enemies(g).size()>0 and m.use_tool(id,m.pad_position(g.pad)):return true
	else:
		for e in b.enemies:
			if e.hp<=0:continue
			var p: Vector2=m.enemy_position(e)
			if id=="radish_decoy":
				if e.distance<190:continue
				for delta in [Vector2(0,-52),Vector2(0,52),Vector2(-52,0),Vector2(52,0)]:
					if m.use_tool(id,p+delta):return true
			elif id=="grass_hedge":
				if e.distance>m.path_length(e.lane)*.36 and m.tool_preview(id,p).size()>=2 and m.use_tool(id,p):return true
			elif id=="quiet_whistle":
				if m.use_tool(id,p):return true
			elif e.distance>90 and m.use_tool(id,m.enemy_position({"distance":maxf(e.distance-10,0),"lane":e.lane})):return true
	return false

func play_level(level: String, cast: bool) -> Dictionary:
	var m := Model.new()
	check(m.start_campaign_preview(level),"authored preview "+level)
	var b: Dictionary=m.state.battle
	var slots: Array=MAPS[level] if cast else ["",""]
	check(m.equip_tools(slots),"normal loadout "+level)
	var roster: Array=["bigmouth","healer","bigmouth","bigmouth"] if level=="G003" else ["bigmouth","longneck","healer","bigmouth","longneck","healer"]
	var history: Array=[]
	var actions: Array=[]
	var old_wallet: int=m.state.profile.coins
	var old_progress: Array=m.state.profile.cleared.duplicate()
	var wave_calls := 0
	var steps := 0
	while b.phase=="prep" and wave_calls<10:
		var reserve: int=mini(2,b.food)
		b.food-=reserve
		tactics_spend(m,"mixed",roster,history,false)
		b.food+=reserve
		if not m.start_wave():break
		wave_calls+=1
		var last_cast := -200
		while b.phase=="battle" and b.tick<2650:
			if cast and b.tick%12==0 and b.tick-last_cast>=85 and b.food>=2 and b.commands_left>0:
				for spell: String in slots:
					if spell.is_empty():continue
					var initial: int=b.food
					if not try_cast(m,spell):continue
					actions.append({"id":spell,"wave":b.wave+1,"tick":b.tick,"food":initial-b.food})
					last_cast=b.tick
					break
			m.tick()
			steps+=1
		if b.phase=="battle":break
		for i in 7:
			if b.phase!="reward" or b.reward_queue.is_empty():break
			var candidate: String="field_rations" if "field_rations" in b.candidates else upgrade(m)
			if not m.choose_upgrade(candidate,b.reward_queue[0].source):break
	check(not m.economy_persist.is_valid() and old_progress.all(func(id):return id in m.state.profile.cleared),level+" detached model, prior profile kept")
	if b.phase=="victory":
		check(level in m.state.profile.cleared and m.state.profile.coins-old_wallet==b.get("coins_earned",0),level+" isolated wallet delta matches actual settlement")
	else:
		check(m.state.profile.coins==old_wallet,level+" no victory money")
	check(actions.all(func(a):return a.food==2) and b.food>=0,level+" actual charges never create grain")
	var finished: bool = b.phase in ["victory","defeat","goal"]
	check(finished,level+" ordinary waves reach endpoint")
	return {"level":level,"using_skills":cast,"tools":slots,"outcome":b.phase,"steps":steps,"hp":b.hp,"cart":b.goal.cart.hp,"leaks":b.leaks,"commands":actions,"food_end":b.food,"waves":wave_calls}

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if not "--test-user" in args:quit(2);return
	for level: String in MAPS:
		for active in [false,true]:
			comparison.append(play_level(level,active))
			print(JSON.stringify(comparison.back()))
	var out:=FileAccess.open(args[0],FileAccess.WRITE)
	out.store_string(JSON.stringify({"assertions":assertions,"failures":failures,"comparisons":comparison},"\t"))
	out.close()
	print("Campaign skill pair comparison: %d assertions; %d failures" % [assertions,failures.size()])
	quit(0 if failures.is_empty() else 1)
