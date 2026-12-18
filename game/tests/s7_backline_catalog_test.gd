extends "res://tests/s7_ranged_catalog_history_test.gd"
## Protect the prior revision of each changed level, including old active battles.
const CHANGED := [104,112,118,125,129,134,139,147,154,165,172,181,186,190,206,214,219,222,229,238,246,256,262,271,275,281,285,289,296]

func run() -> void:
	# Keep the earlier 112-stage acceptance intact when its pre-pressure catalog is mounted.
	# On today's catalog use the replacement contract for all 300 stages, with archive loads.
	var probe := Model.new()
	if probe.campaign.level("G005").get("ranged_schedule_revision", "") == PRESSURE_TAG:
		run_pressure_schedule_catalog()
		return
	var args := OS.get_cmdline_user_args()
	if args.size()<2 or not "--test-user" in args:
		quit(2)
		return
	var player := Model.new()
	var c := player.campaign
	var opens := []
	var cleared := []
	var counts: Array = [0,0,0,0,0,0]
	var total := 0
	var post := 0
	var seen := 0
	var total_mobs := 0
	for id in c.ids():
		var n := str(id).substr(1).to_int()
		var level: Dictionary = c.level(id)
		check(Model.Campaign.validate(level).is_empty(), id + " valid formal level")
		# Seed progress only. Resolve the actual current revision, not an override.
		player.state = player.fresh()
		player.state.profile.cleared = cleared.duplicate()
		player.state.mission_counter = cleared.size()
		var started: bool = player.start_mission(false,id) and player.place("bigmouth",0) and player.start_wave()
		check(started,id+" official deployment")
		if started:
			player.tick()
			var battle: Dictionary = player.state.battle
			check(battle.level==id and battle.campaign_snapshot.level.content_revision==level.content_revision and battle.route.recipe_id==level.recipe.id and Model.Routes.validate(battle.route).is_empty(),id+" official identity, revision and route")
			check(battle.spawn_cursor>0 and not battle.enemies.is_empty() and battle.enemies[0].actor==level.waves[0].spawns[0].enemy,id+" authored first spawn")
			opens.append([id,level.content_revision,battle.route.recipe_id,battle.spawn_cursor])
		cleared.append(id)
		var count := 0
		for wave in level.waves:
			total += 1
			if n > 100:
				post += 1
			var ranged: Array = wave.spawns.filter(func(s):return s.enemy=="shell_thrower")
			if not ranged.is_empty():
				count += 1
				if n > 100:
					seen += 1
					total_mobs += ranged.size()
		if count > 0:
			counts[floori((n-1)/50.0)] += 1
		if not n in CHANGED:
			continue
		var previous: Dictionary = c.base_level(id,level.content_revision-1)
		check(not previous.is_empty() and Model.Campaign.validate(previous).is_empty(),id+" accessible archive")
		if previous.is_empty():continue
		check(count==1 and not level.mechanics.has("boss") and previous.recipe==level.recipe and previous.mechanics==level.mechanics and previous.economy==level.economy and previous.waves.size()==level.waves.size(), id+" one pressure wave; rules/route/rewards identical")
		var diff := 0
		for index in level.waves.size():
			var old: Array = previous.waves[index].spawns
			var current: Array = level.waves[index].spawns
			check(old.size()==current.size(),id+" unchanged formation count")
			for k in mini(old.size(),current.size()):
				if old[k]==current[k]:continue
				diff+=1
				check(index>0 and old[k].enemy=="slime" and current[k].enemy=="shell_thrower" and old[k].lane==current[k].lane and abs(old[k].at_tick-current[k].at_tick)<=12 and not current.any(func(s):return s.enemy=="frost_moth"),id+" substitution only")
		check(diff==1,id+" exactly one change")
	for id in ["G112","G281"]:
		var latest: Dictionary = c.level(id)
		for historic in [true,false]:
			var revision: int = latest.content_revision - int(historic)
			var m := Model.new()
			if historic:
				m.campaign.overrides[id]=m.campaign.base_level(id,revision)
			for prev in m.campaign.ids().slice(0,m.campaign.ids().find(id)):
				m.state.profile.cleared.append(prev)
				m.unlock_clear(prev)
			check(m.start_mission(false,id) and m.place("bigmouth",0) and m.start_wave(),id+" deploy real wave")
			for index in 24:m.tick()
			var b: Dictionary = m.state.battle
			var schedule: Array = b.balance_level.waves.duplicate(true)
			var found := schedule.any(func(w):return w.spawns.any(func(s):return s.enemy=="shell_thrower"))
			check(found != historic and b.campaign_snapshot.level.content_revision==revision,id+" snapshot anchored")
			var loaded := roundtrip(m,"%s_r%d"%[id,revision])
			check(loaded.state.battle.balance_level.waves==schedule and loaded.state.battle.tick==b.tick and loaded.state.battle.seed==b.seed,id+" save/reload")
			check(loaded.start_mission(false,id,"",false,true) and loaded.state.battle.balance_level.waves==schedule,id+" retry keeps revision")
			check(loaded.start_mission(false,id) and loaded.state.battle.campaign_snapshot.level.content_revision==latest.content_revision,id+" new expedition gets latest")
	check(opens.size()==300,"all formal missions deployed")
	check(counts==[31,45,8,10,10,8] and post==812 and seen==36 and total_mobs==37, "regional distribution")
	var output:=FileAccess.open(args[0],FileAccess.WRITE)
	output.store_string(JSON.stringify({"openings":opens,"assertions":assertions,"failures":failures,"regions":counts,"waves":total,"post":post,"ranged_waves":seen,"ranged_mobs":total_mobs},"  "))
	output.close()
	print("S7 backline ",assertions," ",counts," ",failures)
	quit(int(not failures.is_empty()))
