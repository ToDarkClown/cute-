extends SceneTree
## Production battle resolver, with official G006/G046 and deterministic geometry edge cases.
const Model = preload("res://scripts/garden_guard/s5_model.gd")
const Store = preload("res://scripts/garden_guard/s5_save_store.gd")

class NoKeys extends "res://scripts/garden_guard/s5_boss_key.gd":
	func start(_binding: Array, _window: Window) -> void: pass

class NoTyping extends "res://scripts/garden_guard/s5_typing_input.gd":
	func supported() -> bool: return false

var assertions := 0
var failures: Array[String] = []
var cases := {}
var baseline := false
var max_json_distance_drift := 0.0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	assertions += 1
	if not ok:
		failures.append(label)
		push_error(label)

func mission(level_id: String, wave: int = 0) -> RefCounted:
	var m := Model.new()
	m.state.profile.cleared.assign(m.campaign.predecessors(level_id))
	m.install_campaign_recruits(m.state.profile)
	check(m.start_mission(false, level_id), level_id + " starts through campaign model")
	m.state.battle.wave = wave
	return m

func guard(m: RefCounted, actor: String, slot: int) -> Dictionary:
	m.state.battle.food = 100
	var placed: bool = m.place(actor,slot)
	check(placed, "place %s in slot %d" % [actor,slot])
	return m.state.battle.guardians[-1] if placed else {}

func thrower_case(rear: bool, near: bool = false) -> void:
	var m := mission("G006",1)
	var b: Dictionary = m.state.battle
	var tank := guard(m,"bigmouth",5)
	var healer := guard(m,"healer",1 if near else 10) if rear else {}
	check(m.start_wave(), "G006 starts official second wave")
	var first_aim := -1
	var first_hit := -1
	var tick_aim := -1
	var tick_hit := -1
	var lost := 0
	var in_range := false
	for i in 730:
		if b.phase != "battle": break
		m.tick()
		for e in b.enemies:
			if e.actor != "shell_thrower": continue
			if m.enemy_position(e).distance_to(m.pad_position(tank.pad)) <= m.Balance.SHELL_THROW_RANGE:
				in_range = true
			if first_aim < 0 and e.throw_at >= 0:
				first_aim = e.throw_target
				tick_aim = i
		for event in m.events:
			if first_hit < 0 and event.kind == "s5_throw_hit":
				first_hit = event.to
				tick_hit = i
				lost = event.hp_lost
		if first_hit >= 0: break
	var label := "backline in range" if near else ("backline further away" if rear else "bigmouth alone")
	cases[label] = {"aim":first_aim,"hit":first_hit,"tank":tank.id,"healer":healer.get("id",-1),
		"aim_tick":tick_aim,"hit_tick":tick_hit,"hp_lost":lost}
	check(in_range, label + ": front defender entered range")
	if not baseline:
		check(first_aim == (healer.id if near else tank.id), label + ": first telegraph chooses the expected live target")
		check(first_hit == first_aim and lost > 0, label + ": first projectile reaches its locked target and costs HP")
		check(tick_hit - tick_aim == m.Balance.THROW_WINDUP + m.Balance.THROW_FLIGHT, label + ": real windup and flight")
	elif not rear:
		check(first_hit == tank.id and lost > 0, label + ": unchanged build can already hit the sole defender in this fixture")
	elif not near:
		check(first_aim != tank.id and first_hit != tank.id, label + ": reproduce the old skip-the-front behavior")

func mole_case() -> void:
	var m := mission("G046")
	var b: Dictionary = m.state.battle
	var p: Vector2 = m.enemy_position({"lane":2,"distance":0.0})
	var best := INF
	var slot := -1
	for i in m.map_data().pads.size():
		var d: Vector2 = m.pad_position(i)
		var near: Dictionary = m.CampaignSkills.lane_at(m,d,2)
		var closest: Dictionary = m.CampaignSkills.lane_at(m,d)
		if near.gap <= closest.gap + 2.0 and near.distance < m.path_length(2) * .30 and d.distance_to(p) < best:
			slot = i
			best = d.distance_to(p)
	check(slot >= 0,"G046 early third-lane intercept position")
	if slot < 0: return
	var tank := guard(m,"bigmouth",slot)
	check(m.start_wave(),"G046 starts official first wave")
	var mole: Dictionary = {}
	var warning := -1
	var underground := -1
	var emerged := -1
	var surface := -1
	var blocked := -1
	var entry := -1.0
	var exit := -1.0
	var saved_warning := {}
	var saved_underground := {}
	for i in 1400:
		if b.phase != "battle": break
		m.tick()
		if mole.is_empty():
			for e in b.enemies:
				if e.actor == "burrow_mole": mole = e; break
		if mole.is_empty(): continue
		if not b.enemies.has(mole): break
		if blocked < 0 and mole.target == tank.id: blocked = i
		if warning < 0 and mole.burrow_state == "warning":
			warning = i
			entry = mole.distance
			if not baseline: saved_warning = m.state.duplicate(true)
		if underground < 0 and mole.burrow_state == "underground":
			underground = i
			if not baseline: saved_underground = m.state.duplicate(true)
		if emerged < 0 and mole.burrow_state == "emerging": emerged = i; exit = mole.distance
		if emerged >= 0 and mole.burrow_state == "ground": surface = i; break
	cases["G046 real mole"] = {"warning":warning,"underground":underground,"emerged":emerged,
		"ground":surface,"blocked":blocked,"entry":entry,"exit":exit,"pad":slot,"id":mole.get("id",-1),
		"first_quarter":m.path_length(2)*.35}
	if baseline:
		check(blocked >= 0 and warning < 0, "unchanged build captures G046 mole before its scripted 35% dive")
	else:
		check(warning >= 0 and entry > 0 and entry < m.path_length(2)*.35, "G046 reacts to the real front defender instead of the old 35% trigger")
		check(underground > warning and emerged > underground and surface > emerged and blocked < 0, "G046 dives, gets past the blocker and fully resurfaces")
		check(mole.get("burrow_done",false), "G046 has spent this mole's one dive")
		if emerged >= 0:
			var point: Vector2 = m.enemy_position({"lane":2,"distance":exit})
			check(point.distance_to(m.pad_position(slot)) > m.guardian_stats(tank).radius,"G046 emergence clears the blocker")
		if not saved_warning.is_empty() and not saved_underground.is_empty():
			check_resume(saved_warning,"warning",mole.id)
			check_resume(saved_underground,"underground",mole.id)
		var seed: int = b.seed
		b.hp = 0
		m.tick()
		check(m.retry_wave() and m.state.battle.phase == "prep" and m.state.battle.enemies.is_empty(),"official checkpoint retry removes spent per-instance state")
		if m.state.battle.phase == "prep":
			b = m.state.battle
			check(b.seed == seed and b.wave == 0,"retry reuses the same wave and seed")
			# First-wave checkpoints are taken before the player deploys.
			guard(m,"bigmouth",slot)
			check(m.start_wave(),"replay starts after repeating the original deployment")
			var retried_warning := -1
			for i in 650:
				if b.phase != "battle":break
				m.tick()
				if b.enemies.any(func(e):return e.actor=="burrow_mole" and e.burrow_state=="warning"):
					retried_warning=i
					break
			check(retried_warning == warning,"retry spawns a fresh mole that dives on the same tick")

func check_resume(snapshot: Dictionary, expected: String, mole_id: int) -> void:
	var store := Store.new()
	check(store.valid(snapshot),expected + " valid roundtrip shape: " + store.error)
	var malformed := snapshot.duplicate(true)
	for e in malformed.battle.enemies:
		if e.id==mole_id:
			e.mole_exit=1e12
			break
	check(not store.valid(malformed),expected + " rejects nonlocal tunnel exit")
	var original := Model.new()
	var resumed := Model.new()
	original.state=snapshot.duplicate(true)
	# Use the real writer's full-precision JSON, not the default lossy
	# debug stringify, and exercise the actual isolated primary file.
	store.folder="user://s7_ranged_mole_" + expected
	check(store.save(snapshot),"save G046 " + expected + " through the real writer: " + store.error)
	var loaded: Variant = store.load_state()
	check(loaded is Dictionary and not loaded.is_empty(),"read G046 primary file: " + store.error)
	if not loaded is Dictionary or loaded.is_empty():return
	resumed.state=resumed.migrate(loaded)
	var difference := ""
	max_json_distance_drift = 0.0
	for i in 66:
		original.tick()
		resumed.tick()
		difference=first_diff(Model.normalize(original.state.battle.enemies),Model.normalize(resumed.state.battle.enemies))
		if difference.is_empty(): difference=first_diff(Model.normalize(original.events),Model.normalize(resumed.events))
		if not difference.is_empty():
			difference="tick %d: %s" % [i,difference]
			break
	cases["resume " + expected]={"first_difference":difference,"max_json_distance_drift_px":max_json_distance_drift}
	check(difference.is_empty(),"resume from " + expected + ": unchanged battle states, clocks and events " + difference)
	if expected == "underground":
		for e in snapshot.battle.enemies:
			if e.id==mole_id:
				e.erase("mole_exit")
				e.burrow_done=false
				break
		check(store.valid(snapshot),"old in-flight 35% tunnel remains loadable without new fields: " + store.error)
		resumed=Model.new()
		resumed.state=resumed.migrate(snapshot)
		for i in 310: resumed.tick()
		check(resumed.state.battle.enemies.all(func(e):return e.id!=mole_id or e.burrow_state!="underground"),"legacy in-flight tunnel still resurfaces")

func first_diff(left: Variant, right: Variant, where := "root") -> String:
	if left == right:return ""
	# The real Godot JSON parser can move a binary float by 1 ULP even
	# with precise writing. Only subpixel distances may differ at all;
	# states/HP/action clocks/targets and emitted events stay exact.
	if where.ends_with(".distance") and left is float and right is float:
		var delta: float=absf(left-right)
		max_json_distance_drift=maxf(max_json_distance_drift,delta)
		if delta <= 1e-10:return ""
	if left is Array and right is Array and left.size() == right.size():
		for j in left.size():
			var found := first_diff(left[j],right[j],where+"."+str(j))
			if not found.is_empty():return found
		return ""
	elif left is Dictionary and right is Dictionary and left.size() == right.size():
		for key in left:
			if not right.has(key):return where+" missing key "+str(key)
			var found := first_diff(left[key],right[key],where+"."+str(key))
			if not found.is_empty():return found
		return ""
	return "%s: %s <> %s" % [where,JSON.stringify(left,"",true,true),JSON.stringify(right,"",true,true)]

func sandbox() -> RefCounted:
	var m := mission("G046")
	var b: Dictionary = m.state.battle
	b.route = b.route.duplicate(true)
	b.route.lanes = [[[0,80],[350,80],[350,105],[800,105]],[[0,146],[350,146],[350,171],[800,171]]]
	b.route.paths = b.route.lanes.duplicate(true)
	b.route.pads = [[120,103],[405,104],[120,149],[145,65],[120,80]]
	return m

func start_sandbox(m: RefCounted) -> void:
	check(m.start_wave(),"sandbox starts through same production resolver")
	m.state.battle.spawn_cursor=m.wave_queue().size()

func custom_spawn(m: RefCounted, actor: String, progress: float) -> Dictionary:
	var spawn := {"enemy":actor,"lane":0,"distance":progress}
	if actor == "shell_thrower": spawn.throw_damage=8
	m.combat.spawn(spawn)
	return m.state.battle.enemies[-1]

func edge_cases() -> void:
	var m := sandbox()
	var tank := guard(m,"bigmouth",0)
	var rear := guard(m,"healer",3)
	start_sandbox(m)
	var enemy := custom_spawn(m,"shell_thrower",5)
	m.tick()
	check(enemy.throw_target == rear.id and enemy.throw_at >= 0, "both in range: prioritize rear over a nearer bigmouth")
	rear.hp=0
	m.tick()
	check(enemy.throw_at == m.Balance.THROW_INTERRUPTED,"dead locked target interrupts without ghost shots")
	for i in 76: m.tick()
	check(tank.hp < m.stats("bigmouth").hp,"after interruption, rearm and hit the sole legal tank")

	m=sandbox()
	tank=guard(m,"bigmouth",0)
	start_sandbox(m)
	enemy=custom_spawn(m,"shell_thrower",120)
	var held_at := float(enemy.distance)
	var hit_held := false
	for i in 60:
		m.tick()
		if m.events.any(func(ev):return ev.kind=="s5_throw_hit" and ev.from==enemy.id and ev.to==tank.id and ev.hp_lost>0):
			hit_held=enemy.target==tank.id
	check(hit_held and enemy.distance==held_at,"caught thrower fires and hits the blocker without advancing")
	check(tank.hp < m.stats("bigmouth").hp,"damage from a real held throw is applied")

	m=sandbox()
	guard(m,"bigmouth",2)
	start_sandbox(m)
	enemy=custom_spawn(m,"burrow_mole",65)
	for i in 20: m.tick()
	check(enemy.burrow_state=="ground" and not enemy.burrow_done,"geometrically close guard belonging to a parallel lane does not trigger a dive")

	m=sandbox()
	tank=guard(m,"bigmouth",0)
	start_sandbox(m)
	tank.cooldown=999
	var occupied := custom_spawn(m,"armadillo",115)
	m.tick()
	check(occupied.target==tank.id,"fixture actually occupies the single block slot")
	enemy=custom_spawn(m,"burrow_mole",82)
	for i in 8: m.tick()
	check(not enemy.burrow_done and enemy.distance > 82,"a full bigmouth does not force a dive")

	m=sandbox()
	guard(m,"longneck",2)
	start_sandbox(m)
	enemy=custom_spawn(m,"burrow_mole",290)
	for i in 32: m.tick()
	check(enemy.burrow_state=="ground" and not enemy.burrow_done and enemy.distance>290,"passes old 35% marker without a blocker or a dive")

	m=sandbox()
	tank=guard(m,"bigmouth",0)
	start_sandbox(m)
	enemy=custom_spawn(m,"burrow_mole",75)
	m.tick()
	check(enemy.burrow_state=="warning" and m.targetable(enemy),"the visible dive warning is still targetable")
	tank.hp=0
	m.tick()
	check(enemy.burrow_state=="ground" and enemy.burrow_done and not enemy.has("mole_exit"),"lost blocker cancels the one attempt and clears tunnel state")

	m=sandbox()
	tank=guard(m,"bigmouth",0)
	var other := guard(m,"bigmouth",1)
	start_sandbox(m)
	tank.cooldown=999
	other.cooldown=999
	enemy=custom_spawn(m,"burrow_mole",70)
	for i in 22: m.tick()
	check(enemy.burrow_state=="underground" and not m.targetable(enemy),"tunnel suppresses targeting only once fully underground")
	enemy.freeze_until=m.state.battle.tick+1000
	var emerged := false
	var escaped_at := 0.0
	for i in 90:
		m.tick()
		if enemy.burrow_state=="emerging":
			emerged=true
			escaped_at=enemy.distance
			break
	check(emerged and m.targetable(enemy) and escaped_at > 120,"no permanent immunity under a stale freeze timer; targetable on emergence")
	enemy.erase("freeze_until")
	for i in 240:
		m.tick()
		if enemy.target == other.id: break
	check(enemy.burrow_state=="ground" and enemy.burrow_done and enemy.target==other.id,"second bigmouth catches the same mole; no repeat tunnel")

	m=sandbox()
	tank=guard(m,"bigmouth",0)
	start_sandbox(m)
	var b: Dictionary = m.state.battle
	b.tools=["grass_hedge"]
	enemy=custom_spawn(m,"burrow_mole",70)
	m.tick()
	var point: Vector2=m.enemy_position(enemy)
	check(m.use_tool("grass_hedge",point),"a real sweep can interrupt an above-ground dive")
	for i in 3: m.tick()
	check(enemy.burrow_done and enemy.burrow_state=="ground" and not enemy.has("mole_exit"),"sweep consumes one attempt without immunity")

	m=sandbox()
	guard(m,"bigmouth",4)
	start_sandbox(m)
	enemy=custom_spawn(m,"burrow_mole",25)
	for i in 24: m.tick()
	m.state.battle.tools=["grass_hedge"]
	point=m.enemy_position(enemy)
	check(enemy.burrow_state=="underground" and not m.use_tool("grass_hedge",point),"sweep cannot hit a fully underground mole")

func settle_ui(frames := 4) -> void:
	for i in frames: await process_frame

func press_at(p: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position=p
	root.push_input(motion,true)
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.position=p
		event.button_index=MOUSE_BUTTON_LEFT
		event.pressed=down
		root.push_input(event,true)
	await settle_ui()

func player_guard(app: Node, actor: String, slot: int) -> void:
	for button in app.main_view.guard_buttons:
		if button.actor_id != actor:continue
		await press_at(button.get_global_transform_with_canvas()*(button.size*.5))
		await press_at(app.main_view.board.get_global_transform_with_canvas()*app.model.pad_position(slot))
		return
	check(false,"player cannot find recruit card "+actor)

func player_case() -> void:
	var app: Node=load("res://scenes/garden_guard/app.tscn").instantiate()
	app.boss_key=NoKeys.new()
	app.typing_input=NoTyping.new()
	root.add_child(app)
	await settle_ui(14)
	app.set_process(false)
	var m: RefCounted=app.model
	check(app.store.folder=="user://test_garden_guard_s5" and not app.store.blocked,"regular app uses isolated profile")
	m.state.settings.tutorial=false
	m.state.profile.cleared.assign(m.campaign.predecessors("G006"))
	m.install_campaign_recruits(m.state.profile)
	app.new_mission(false,"G006")
	var b: Dictionary=m.state.battle
	b.wave=1
	b.food=18
	app.refresh_active_views()
	await settle_ui(7)
	check(b.level=="G006" and b.phase=="prep","normal campaign view ready for G006 second wave fixture")
	await player_guard(app,"bigmouth",5)
	await player_guard(app,"healer",10)
	check(b.guardians.size()==2,"real recruit clicks and battle pads deployed both guardians")
	if b.guardians.size()==2:
		var tank: Dictionary=b.guardians[0]
		var start: Button=app.main_view.start
		await press_at(start.get_global_transform_with_canvas()*(start.size*.5))
		check(b.phase=="battle","real Start Guarding button starts G006")
		var hit_tick := -1
		var lost := 0
		for i in 290:
			if b.phase!="battle":break
			# The normal app consumes effect events during dispatch. Observe
			# the locked incoming projectile and the real HP change instead.
			var landing: bool = b.get("seed_projectiles",[]).any(func(s):return s.to==tank.id and s.land==b.tick)
			var before: int = tank.hp
			if not app.combat_step():break
			if landing and tank.hp < before:
				hit_tick=i
				lost=before-tank.hp
				break
		check(hit_tick>=0 and lost>0,"normal campaign app dispatches the near bigmouth projectile hit")
		cases["normal player scene"]={"hit_tick":hit_tick,"hp_lost":lost}
	app.audio.stop_all()
	app.queue_free()
	await settle_ui()

func blocked_support_and_medic() -> void:
	for species in ["clover_medic","wind_hare","brass_beetle","frost_moth"]:
		var m:=sandbox()
		var tank:=guard(m,"bigmouth",0)
		start_sandbox(m)
		var e:=custom_spawn(m,species,120)
		var ally:=custom_spawn(m,"slime",61) if species=="wind_hare" else {}
		e.cast_ready=0
		tank.cooldown=200
		e.hp-=8 if species=="clover_medic" else 0
		var hp_before:=int(e.hp)
		var started:=false
		var healed:=0
		var changed:=false
		for i in 28:
			m.tick()
			if e.cast_at>=0 and e.target==tank.id:started=true
			for ev in m.events:
				if ev.kind=="heal" and ev.from==e.id and ev.to==e.id:healed+=int(ev.amount)
			match species:
				"clover_medic": changed=changed or (e.target==tank.id and e.hp>hp_before and m.events.any(func(ev):return ev.kind=="heal" and ev.from==e.id and ev.to==e.id))
				"wind_hare": changed=changed or (e.target==tank.id and ally.get("move_up_until",0)>m.state.battle.tick)
				"brass_beetle": changed=changed or (e.target==tank.id and tank.get("attack_slow_until",0)>m.state.battle.tick)
				"frost_moth": changed=changed or (e.target==tank.id and tank.get("freeze_until",0)>m.state.battle.tick)
		cases["held "+species]={"started":started,"effect":changed,"self_heal":healed,"foe":e.id,"pre":hp_before,"post":e.hp,"position":e.distance,"caught_by":e.target,"guard":tank.id,"pose":e.pose}
		check(started and changed and e.distance==120.0,"stationary "+species+" starts and lands its actual skill while intercepted")
	var m:=sandbox()
	var medic:=guard(m,"healer",0)
	var tank:=guard(m,"bigmouth",3)
	start_sandbox(m)
	custom_spawn(m,"slime",1)
	medic.hp=4
	medic.cooldown=0
	m.tick()
	check(medic.hp==4 and medic.cooldown==0 and medic.target==-1,"guard medic alone wounded: no self-cast and cooldown not spent")
	tank.hp-=10
	var wounded:=int(tank.hp)
	m.tick()
	check(medic.hp==4 and tank.hp>wounded and m.events.any(func(ev):return ev.kind=="heal" and ev.from==medic.id and ev.to==tank.id),"wounded medic prioritizes real ally over its own lower health")

func run() -> void:
	if "--test-user" not in OS.get_cmdline_user_args() or OS.get_cmdline_user_args().size() < 2:
		quit(2)
		return
	baseline = OS.get_cmdline_user_args().has("baseline")
	thrower_case(false)
	thrower_case(true)
	mole_case()
	if not baseline:
		edge_cases()
		blocked_support_and_medic()
		if OS.get_cmdline_user_args().has("with-player"):
			await player_case()
	var report := {"complete":true,"assertions":assertions,"failures":failures,"baseline":baseline,"cases":cases}
	var file := FileAccess.open(OS.get_cmdline_user_args()[0],FileAccess.WRITE)
	file.store_string(JSON.stringify(report,"  "))
	file.close()
	print(JSON.stringify(report))
	quit(0 if failures.is_empty() else 1)
