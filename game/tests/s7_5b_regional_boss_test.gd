extends "res://tests/s7_4a_battle_capture.gd"
## Real combat events in isolated official level fixtures; the test never writes gameplay changes.
const RegionalBoss = preload("res://scripts/garden_guard/s7_5b_regional_boss.gd")
const FrostRam = preload("res://scripts/garden_guard/s7_5a_frost_ram.gd")
const TARGETS := ["G050","G100","G150","G200","G300"]
var outcomes := {}
var baseline := false

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if not "--test-user" in args:
		quit(2)
		return
	baseline = "--before" in args
	RegionalBoss.disabled_for_test = baseline
	evidence_dir = args[0].get_base_dir()
	app = AppScene.instantiate()
	root.add_child(app)
	await frames(14)
	setup_profile_c()
	app.model.state.profile.cleared = app.model.campaign.ids().slice(0,299)
	await set_window_extent(Vector2i(1280,720))
	for id in TARGETS:
		await scenario(id,false,1)
		await scenario(id,true,3)
	var f := FileAccess.open(args[0],FileAccess.WRITE)
	f.store_string(JSON.stringify({"assertions":assertions,"failures":failures,"outcomes":outcomes,"observations":observations},"\t"))
	f.close()
	app.audio.stop_all()
	quit(int(not failures.is_empty()))

func scenario(id: String, quiet: bool, batch: int) -> void:
	var key := id + ("_reduced" if quiet else "_full")
	await set_accessibility(quiet,quiet)
	var b := await enter_official(id,key)
	var m = app.model
	check(b.level == id,key+" requested official level")
	if b.level != id: return
	var appearance := MechanismUI.boss_appearance(m.level())
	check(not appearance.is_empty(),key+" has boss config")
	if appearance.is_empty(): return
	b.wave = appearance.wave-1
	b.food = 80
	check(m.place("bigmouth", int(b.route.pads.size())-1),key+" real guard placement")
	check(m.start_wave(),key+" model starts official wave")
	app.paused = true
	check(b.phase == "battle",key+" real wave start")
	var queue: Array = m.wave_queue()
	b.spawn_cursor = queue.size()
	var bosses := queue.filter(func(row): return row.get("boss",false))
	check(bosses.size() == 1,key+" official queue has one boss")
	if bosses.is_empty(): return
	m.combat.spawn(bosses[0])
	var e: Dictionary = b.enemies.back()
	var state: Dictionary = e.boss
	var spec := MechanismUI.Mechanics.boss_spec(b.mechanics.boss)
	var log: Array = b.report.mechanics
	e.distance = 63.0
	var intact := b.duplicate(true)
	sync_view_now()
	check(is_same(b,m.state.battle) and b.tick == intact.tick and e.hp == intact.enemies.back().hp,key+" sync did not mutate battle tick or enemy HP")
	var view = app.main_view.nodes.get(e.id)
	check(is_instance_valid(view),key+" boss visible")
	if not is_instance_valid(view): return
	if not baseline:
		check(view is RegionalBoss and not FrostRam.matches(b,e), key+" scoped visual selected")
		if not view is RegionalBoss: return
		check(not view.sprite.visible and view.idle_art != null,key+" dedicated transparent texture loaded")
		check(view.idle_art.get_size() == Vector2(512,384), key+" engine pose canvas")
		check(view.reduced_motion == quiet,key+" accessibility applied")
		check(view.pulse("boss_enter") > 0.0,key+" new entrance sampled")
	await capture_png(key+"_entry.png")
	var seen := {}
	var cursor := log.size()
	var forced_phase := false
	for step in range(420):
		if b.phase != "battle" or e.hp <= 0:
			break
		for _n in batch:
			if b.phase != "battle": break
			m.tick()
		sync_view_now()
		while cursor < log.size():
			var event: Dictionary = log[cursor]
			cursor += 1
			if event.get("boss","") != state.id: continue
			var kind: String = event.kind
			if not seen.has(kind):
				seen[kind] = event.tick
				if not baseline and kind in ["boss_phase","boss_cast","boss_summon"]:
					check(view.pulse(kind) > 0.0,key+" sampled "+kind)
				var rect := MechanismUI.boss_bar_rect(view.head_anchor(),app.main_view.board.size,quiet)
				check(Rect2(Vector2.ZERO,app.main_view.board.size).encloses(rect),key+" HUD bounds "+kind)
				if not quiet and kind in ["boss_warning", "boss_cast", "boss_phase"]:
					await capture_png(key+"_"+kind+".png",{"phase":state.phase,"skill":state.skill,"boss_status":MechanismUI.boss_status(b,e)})
		if not forced_phase and seen.has("boss_cast") and b.tick > seen.boss_cast + 5:
			# Force only the threshold fixture; victory, attacks and state transitions remain real.
			e.hp = maxi(1,floori(e.max_hp*spec.threshold*.01))
			forced_phase = true
		if forced_phase and state.phase == 2 and log.filter(func(row): return row.kind == "boss_cast").size() >= 2:
			if quiet: await capture_png(key+"_phase2.png",{"phase":state.phase,"skill":state.skill})
			break
	check(seen.has("boss_warning") and seen.has("boss_cast") and state.phase == 2,key+" real warning / cast / phase")
	check(log.filter(func(row): return row.kind == "boss_cast").size() >= 2,key+" both phase cast fixtures fired")
	if state.skill == "summon":
		check(seen.has("boss_summon") and state.summoned > 0 and state.summoned <= spec.budget,key+" real reinforcement event and budget")
	if not baseline:
		var old_view = view
		var id_key: int = e.id
		app.main_view.nodes.erase(id_key)
		old_view.queue_free()
		sync_view_now()
		view = app.main_view.nodes.get(id_key)
		check(view is RegionalBoss and view.recoil.is_empty(),key+" reconstruction does not replay historical combat events")
	var canonical: Array = []
	for row in log:
		canonical.append(row.duplicate(true))
	outcomes[key] = {"events":canonical,"hp":e.hp,"tick":b.tick,"phase":state.phase,"summoned":state.summoned,"distance":e.distance}
	print("S7-5B ",key," tick=",b.tick," spec=",state.id," paused sampled batch=",batch)

