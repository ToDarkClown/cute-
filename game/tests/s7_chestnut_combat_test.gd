extends SceneTree
const Model=preload("res://scripts/garden_guard/s5_model.gd")
const Store=preload("res://scripts/garden_guard/s5_save_store.gd")
const Ember=preload("res://scripts/garden_guard/s7_chestnut_slinger.gd")

var assertions:=0
var failures: Array[String]=[]
var samples:={}
var preferred_pad:=5

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	assertions+=1
	if not ok:
		failures.append(label)
		push_error(label)

func campaign_fixture(m: RefCounted) -> void:
	m.state.profile.cleared.assign(m.campaign.predecessors("G021"))
	m.install_campaign_recruits(m.state.profile)
	check(m.start_mission(false,"G021"),"start actual G021")
	var b: Dictionary=m.state.battle
	b.wave=1
	b.grown_waves=[0]
	# The release schedule may not be written yet. The isolated fixture
	# replaces exactly the same one W2 thrower, never writing campaign files.
	for state_level in [b.balance_level,b.campaign_snapshot.level]:
		for spawn in state_level.waves[1].spawns:
			if spawn.enemy=="shell_thrower":
				spawn.enemy=Ember.ID
				spawn.erase("throw_damage")
				spawn.erase("throw_armor")
				break
	b.food=45
	m._remember_wave_start()

func place(m: RefCounted,actor: String,slot: int) -> Dictionary:
	check(m.place(actor,slot),"place %s on G021 pad %d" % [actor,slot])
	return m.state.battle.guardians[-1]

func spawn_sandbox(m: RefCounted,actor: String,distance: float,lane:=1) -> Dictionary:
	m.combat.spawn({"enemy":actor,"lane":lane,"distance":distance})
	return m.state.battle.enemies[-1]

func fixture() -> Dictionary:
	var m:=Model.new()
	campaign_fixture(m)
	var b: Dictionary=m.state.battle
	var tank:=place(m,"bigmouth",preferred_pad)
	m._remember_wave_start()
	check(m.start_wave(),"real G021 W2 start")
	b.spawn_cursor=m.wave_queue().size()
	tank.cooldown=999
	var pad: Vector2=m.pad_position(tank.pad)
	var radius: float=m.guardian_stats(tank).radius
	var visible_at := -1.0
	var contact_at := -1.0
	for d in range(0,500,2):
		var gap: float = m.enemy_position({"lane":1,"distance":d}).distance_to(pad)
		if visible_at<0 and gap<=Ember.RADIUS-3 and gap>radius+10:visible_at=d
		if contact_at<0 and gap<radius-3:contact_at=d
	check(visible_at>=0 and contact_at>=0,"fixture has both ranged and block positions")
	var e:=spawn_sandbox(m,Ember.ID,maxf(0,visible_at))
	spawn_sandbox(m,"slime",0,0)
	return {"m":m,"b":b,"g":tank,"e":e,"contact":contact_at}

func ticks(m: RefCounted,n: int) -> void:
	for i in n:m.tick()

func saved(m: RefCounted,label: String) -> RefCounted:
	var store:=Store.new()
	store.folder="user://s7_chestnut_"+label
	check(store.valid(m.state),label+" real snapshot validates: "+store.error)
	check(store.save(m.state),label+" real isolated write: "+store.error)
	var restored: Variant=store.load_state()
	check(restored is Dictionary and not restored.is_empty(),label+" real isolated read: "+store.error)
	var copy:=Model.new()
	copy.state=copy.migrate(restored) if restored is Dictionary and not restored.is_empty() else m.state.duplicate(true)
	return copy

func timings() -> void:
	var f:=fixture()
	var m: RefCounted=f.m
	var b: Dictionary=f.b
	var g: Dictionary=f.g
	var e: Dictionary=f.e
	var start_hp: int=g.hp
	m.tick()
	check(e.get("ember_mark",-1)==g.id and e.get("ember_at",-1)==Ember.WINDUP and e.pose=="windup","aim only in range, actual 20-tick windup")
	var warning_copy:=saved(m,"windup")
	ticks(m,Ember.WINDUP)
	ticks(warning_copy,Ember.WINDUP)
	check(b.ember_shots.size()==1 and warning_copy.state.battle.get("ember_shots",[])==b.ember_shots and g.hp==start_hp,"restored windup releases exactly one shot; no direct HP loss")
	check(b.ember_shots[0].land==Ember.WINDUP+Ember.FLIGHT,"nine-tick projectile flight")
	var bad_state: Dictionary=m.state.duplicate(true)
	bad_state.battle.ember_shots[0].land=1e9
	var validator:=Store.new()
	check(not validator.valid(bad_state),"refuse malformed projectile clock rather than hanging the wave")
	var flight_copy:=saved(m,"in_flight")
	ticks(m,Ember.FLIGHT)
	ticks(flight_copy,Ember.FLIGHT)
	check(g.get("ember_until",-1)==Ember.WINDUP+Ember.FLIGHT+Ember.DURATION and g.hp==start_hp,"impact applies status and not immediate damage")
	check(flight_copy.state.battle.guardians[0].get("ember_until",-1)==g.ember_until,"in-flight save resumes impact at the same tick")
	var burn_copy:=saved(m,"burn")
	m.combat.grant_shield(g,3,"seal")
	burn_copy.combat.grant_shield(burn_copy.state.battle.guardians[0],3,"seal")
	e.ember_ready=999
	burn_copy.state.battle.enemies[0].ember_ready=999
	var hits: Array[int]=[]
	for i in Ember.DURATION:
		m.tick()
		burn_copy.tick()
		var after: Dictionary=burn_copy.state.battle.guardians[0]
		var matched: bool = g.hp==after.hp and g.shield==after.shield and g.get("ember_next",-1)==after.get("ember_next",-1)
		if not matched:check(false,"mid-burn resume follows same HP, shield and phase clocks "+str(i))
		if m.events.any(func(event):return event.kind=="hit" and event.get("to",-1)==g.id):
			hits.append(b.tick-1)
	check(hits==[49,69,89] and g.hp==start_hp-3 and g.shield==0 and not g.has("ember_until"),"exactly three ticks; shield pays first; status ends cleanly")
	samples["ticks"]=hits
	samples["hp_loss_with_shield"]=start_hp-g.hp
	check(m.state.profile.coins==burn_copy.state.profile.coins and m.state.profile.coins==6000,"combat does not touch permanent wallet")

func counters_and_refresh() -> void:
	var f:=fixture()
	var m: RefCounted=f.m
	var b: Dictionary=f.b
	var g: Dictionary=f.g
	var e: Dictionary=f.e
	e.distance=f.contact
	m.tick()
	check(e.target==g.id,"fixture is actually blocked by bigmouth")
	var burning_while_held:=false
	var held_hp:=int(g.hp)
	for i in 96:
		m.tick()
		if e.target==g.id and g.get("ember_source",-1)==e.id and g.hp<held_hp:burning_while_held=true
	check(e.target==g.id and e.distance==f.contact and burning_while_held,"held chestnut completes aim, flight and damaging burn without moving")

	for id in ["grass_hedge","quiet_whistle","whistle_focus"]:
		f=fixture()
		m=f.m
		b=f.b
		e=f.e
		b.tools=[id]
		m.tick()
		var point: Vector2=m.enemy_position(e)
		check(e.get("ember_at",-1)>=0,"active windup exists before skill "+id)
		check(m.use_tool(id,point,e.id),"actual campaign skill casts "+id)
		check(e.get("ember_at",-2)==-1 and e.pose=="interrupt","real cast immediately interrupts "+id)
		ticks(m,20)
		check(b.get("ember_shots",[]).is_empty(),"no ghost projectile after "+id)

	f=fixture()
	m=f.m
	b=f.b
	g=f.g
	e=f.e
	m.tick()
	g.hp=0
	m.tick()
	check(e.get("ember_at",-2)==-1 and b.get("ember_shots",[]).is_empty(),"dead target cancels windup")

	f=fixture()
	m=f.m
	b=f.b
	g=f.g
	e=f.e
	m.tick()
	ticks(m,Ember.WINDUP+Ember.FLIGHT)
	e.ember_ready=999
	var next_tick: int=g.ember_next
	var old_end: int=g.ember_until
	var hp: int=g.hp
	b.ember_shots=[{"from":e.id,"to":g.id,"land":b.tick,"xy":[120,400]}]
	m.tick()
	check(g.ember_next==next_tick and g.ember_until>old_end and g.hp==hp,"second hit refreshes end but not tick phase, dose or initial HP")
	b.enemies.clear()
	m.tick()
	check(b.phase!="battle" and not g.has("ember_until") and not b.has("ember_shots"),"clear before reward, prep, checkpoint")
	var checkpoint:=Store.new()
	check(checkpoint.valid(m.state),"finished wave is saveable without stale statuses: "+checkpoint.error)

	f=fixture()
	m=f.m
	b=f.b
	g=f.g
	e=f.e
	m.tick()
	ticks(m,Ember.WINDUP)
	b.hp=0
	m.tick()
	check(b.phase=="defeat" and not b.has("ember_shots") and not g.has("ember_until"),"defeat clears outgoing hit and status")
	check(m.retry_wave() and m.state.battle.wave==1 and m.state.battle.enemies.is_empty()
		and not m.state.battle.has("ember_shots") and not m.state.battle.guardians[0].has("ember_until"),"wave retry starts from boundary without ghost burn")

func run() -> void:
	var args:=OS.get_cmdline_user_args()
	if "--test-user" not in args or args.size()<2:
		quit(2)
		return
	timings()
	counters_and_refresh()
	var report:={"complete":true,"assertions":assertions,"failures":failures,"samples":samples}
	var file:=FileAccess.open(args[0],FileAccess.WRITE)
	file.store_string(JSON.stringify(report,"  "))
	file.close()
	print(JSON.stringify(report))
	quit(int(not failures.is_empty()))
