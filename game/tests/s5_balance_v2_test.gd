extends SceneTree
const Model=preload("res://scripts/garden_guard/model.gd")
const Store=preload("res://scripts/garden_guard/save_store.gd")
const Balance=preload("res://scripts/garden_guard/s5_balance.gd")
const V1=preload("res://scripts/garden_guard/s5_combat_v1.gd")
var assertions=0
var failures=[]
func check(ok: bool,message: String) -> void:
	assertions+=1
	if not ok:
		failures.append(message)
		if failures.size()<12:push_error(message)
func _initialize() -> void:call_deferred("run")
func fresh(id: String = "G001", legacy_numbers: bool = false) -> RefCounted:
	var m=Model.new()
	for l in m.data.levels:
		if l.id!=id and not l.id in m.state.profile.cleared:m.state.profile.cleared.append(l.id)
	m.state.profile.unlocked=m.s5.companions.duplicate();m.state.profile.tools=m.s5.tools.map(func(t):return t.id)
	m.state.profile.supply=0;m.state.profile.tree=[];m.state.profile.talent_equipped=[]
	if legacy_numbers:m.campaign.overrides[id]=m.campaign.base_level(id)
	check(m.start_mission(false,id),"mission "+id)
	return m
func guard(m: RefCounted,actor: String,pad: int = 0) -> Dictionary:
	m.state.battle.food=100
	check(m.place(actor,pad),"place "+actor)
	return m.state.battle.guardians[-1]
func unit(m: RefCounted,actor: String,distance: float = 200,lane: int = 0,elite: bool = false) -> Dictionary:
	m.combat.spawn({"enemy":actor,"lane":lane,"distance":distance,"elite":elite})
	return m.state.battle.enemies[-1]
func sandbox(m: RefCounted) -> void:
	check(m.start_wave(),"start sandbox")
	m.state.battle.spawn_cursor=m.wave_queue().size()
func validate(m: RefCounted,label: String) -> void:
	var store=Store.new();var ok=store.valid(m.state)
	check(ok,label+" "+store.error)
func run() -> void:
	var m=fresh();var b=m.state.battle
	check(m.is_balance_v2() and b.schedule_revision=="authored_v2","versioned new mission")
	check(m.stats("bigmouth").hp==78 and m.stats("bigmouth").block==2,"new tank stats")
	check(m.definition("shell_slime",false).physical_resist_pct==50,"percent armor")
	check(m.wave_queue()[1].at_tick==100,"authored stagger preserved")
	validate(m,"new prep validates")
	var waves=0
	for id in m.campaign.levels:
		var level=m.campaign.levels[id]
		check(m.Campaign.validate(level).is_empty(),"catalog "+id)
		for wave in level.waves:
			waves+=1
			check(wave.spawns[0].at_tick==0,"first spawn "+id)
	check(waves==519,"519 installed mainline waves")
	var depleted = fresh()
	var defeated_guard = guard(depleted, "bigmouth")
	defeated_guard.hp = 0
	check(not depleted.can_start() and not depleted.start_wave(), "a fallen defender cannot authorize a new wave")
	check(depleted.state.battle.phase == "prep", "rejected start preserves preparation")
	check(depleted.recall(defeated_guard.id) and depleted.place("bigmouth", 0), "replace a fallen defender in preparation")
	check(depleted.can_start() and depleted.start_wave(), "a living replacement can start the wave")
	# Discrete breakpoints and two damage types use a single settlement entry.
	# Use runtime definitions instead of a res:// path outside the project.
	for actor in ["bigmouth","longneck","fog","mushroom","deepseek","claude"]:
		for enemy in Balance.config().enemies:
			var d=m.stats(actor);var hp=enemy.hp;var count=0
			while hp>0:
				count+=1;var raw=d.damage+(4 if actor=="longneck" and count%4==0 else 0)
				hp-=Balance.damage(raw,enemy[d.damage_type+"_resist_pct"])
			check(count>0 and count<100,"breakpoint "+actor+enemy.id)
	check(Balance.damage(8,60)==3 and Balance.damage(6,0)==6,"damage rounding")
	# Real blocking stops displacement; third enemy overflows capacity.
	var tank=guard(m,"bigmouth")
	sandbox(m)
	var path_point=m.pad_position(tank.pad);var nearest=0.0;var best=INF
	for distance in range(0,int(m.path_length(0)),2):
		var delta=m.enemy_position({"lane":0,"distance":distance}).distance_to(path_point)
		if delta<best:best=delta;nearest=distance
	var a=unit(m,"slime",nearest);var c=unit(m,"slime",nearest+2);var overflow=unit(m,"slime",nearest+4)
	m.combat.rebuild_values();m.combat.block_enemies()
	check(b.enemies.filter(func(e):return e.target==tank.id).size()==2,"two real blockers")
	var blocked=b.enemies.filter(func(e):return e.target==tank.id)[0];var before=blocked.distance
	m.combat.move_enemies();check(blocked.distance==before,"blocked position stationary")
	check(b.enemies.any(func(e):return e.target==-1 and e.distance>nearest),"overflow proceeds")
	validate(m,"blocking save")
	# Replay from a full JSON roundtrip, including clocks, pending and shields.
	var copy=Model.new();copy.state=copy.migrate(Model.normalize(JSON.parse_string(JSON.stringify(m.state))))
	for tick in range(220):
		m.tick();copy.tick()
		check(Model.normalize(m.state)==Model.normalize(copy.state) and Model.normalize(m.events)==Model.normalize(copy.events),"resume deterministic tick "+str(tick))
	validate(m,"resumed save")
	# Shield cap, same-source refresh, expiry and actual damage consumption.
	m=fresh();tank=guard(m,"bigmouth");sandbox(m);b=m.state.battle
	m.combat.grant_shield(tank,7,"seal");m.combat.grant_shield(tank,7,"seal")
	check(tank.shield==7,"same shield not additive")
	m.combat.grant_shield(tank,7,"calm");check(tank.shield==10,"shield total cap")
	m.combat.apply_attack(m.combat.action(500,tank.id,20,"slime","enemy"),{})
	check(tank.shield==0 and tank.hp==71,"resistance once then shield")
	m.combat.grant_shield(tank,5,"seal");b.tick=120;m.combat.expire_shield(tank);check(tank.shield==0,"shield expiry")
	# Split children inherit the resolved multiplier exactly once.
	var parent=unit(m,"sprout_slime",500,0,true);parent.hp=0
	m.combat.departures();check(b.pending.size()==2,"one split creates two")
	var pending=b.pending.duplicate(true);b.pending=[]
	for child in pending:m.combat.spawn(child)
	check(b.enemies.all(func(e):return e.actor=="slimelet" and e.max_hp==19 and not e.elite),"elite child multiplier once")
	b.enemies[0].hp=0;m.combat.departures();check(b.pending.is_empty(),"child never resplits")
	# Shared control limits and elite duration; invalid use never spends charges.
	m=fresh();guard(m,"longneck");sandbox(m);b=m.state.battle
	b.tools=["grass_hedge","radish_decoy"]
	var e=unit(m,"roller",100,0,true);var point=m.enemy_position(e)
	check(m.use_tool("grass_hedge",point),"first control")
	check(e.control_until==b.tick+40,"elite receives half of the four-second duration")
	var charges=b.commands_left
	check(not m.use_tool("radish_decoy",point) and b.commands_left==charges,"shared hard-control lock")
	b.tick=40;check(m.combat.can_control(e),"control available after lock")
	m.combat.reserve_control(e,false);b.tick=80;check(not m.combat.can_control(e),"two hard controls per six seconds")
	# Every talent is mapped, capped, snapshot-bound; every form is evaluable.
	m=fresh("G100");b=m.state.battle
	check(Balance.config().talent_mapping.size()==m.Progress.NODES.size(),"all talent nodes mapped")
	b.tree=m.Progress.NODES.keys();b.upgrades=m.data.upgrades.map(func(u):return u.id)
	for form in [""]+m.rules.forms.map(func(f):return f.id):
		b.form=form
		for actor in m.s5.companions:
			var d=m.stats(actor)
			check(d.hp>0 and d.radius>0 and d.block<=3 and d.interval_ticks>0,"form/talent "+form+actor)
	var actor_guard=guard(m,"deepseek");actor_guard.buff_until=500;actor_guard.buff_multiplier=.7
	check(m.effective_interval(actor_guard)>=roundi(24*.7),"stacked attack speed cap")
	var hp=m.stats("deepseek").hp;m.state.profile.tree=[];check(m.stats("deepseek").hp==hp,"mission tree frozen")
	# Old S5 battles stay v1 and match the preserved resolver event for event.
	m=fresh();b=m.state.battle
	for key in ["balance_snapshot","balance_level","schedule_revision"]:b.erase(key)
	b.balance_revision="S5-1";b.lane_rules="simultaneous_v1";b.armor_revision=1
	check(not m.is_balance_v2() and m.stats("bigmouth").hp==30,"old numeric rules retained")
	var legacy_guard = guard(m,"bigmouth")
	legacy_guard.erase("paid")
	var food_before_recall: int = b.food
	check(m.recall_refund(legacy_guard) == 3 and m.recall(legacy_guard.id)
		and b.food == food_before_recall + 3, "old saves display and grant the same three grain refund")
	guard(m,"bigmouth");m.start_wave()
	copy=Model.new();copy.state=copy.migrate(m.state.duplicate(true));copy.combat=V1.new(copy)
	for tick in range(300):m.tick();copy.tick();check(Model.normalize(m.state)==Model.normalize(copy.state) and Model.normalize(m.events)==Model.normalize(copy.events),"v1 exact replay "+str(tick))
	validate(m,"legacy S5 validates")
	# Bad snapshots/clocks cannot replace valid player state.
	m=fresh();var store=Store.new()
	for key in ["balance_snapshot","balance_level"]:
		var bad=m.state.duplicate(true);bad.battle[key]=[];check(not store.valid(bad),"reject malformed "+key)
	var bad=m.state.duplicate(true);bad.battle.balance_snapshot.guardians[0].damage=999;check(not store.valid(bad),"reject mutated attribute snapshot")
	bad=m.state.duplicate(true);bad.battle.route=[];check(not store.valid(bad),"malformed route rejects without script errors")
	guard(m,"claude");sandbox(m);unit(m,"herb_snail",100)
	bad=m.state.duplicate(true);bad.battle.guardians[0].skill_in=-1;check(not store.valid(bad),"reject negative skill clock")
	bad=m.state.duplicate(true);bad.battle.enemies[0].heal_warning=21;check(not store.valid(bad),"reject overlong healing warning")
	bad=m.state.duplicate(true);bad.battle.enemies[0].push_at=null;check(not store.valid(bad),"reject missing push clock")
	var splitter=unit(m,"sprout_slime",200);splitter.hp=0;m.combat.departures();validate(m,"pending child validates")
	bad=m.state.duplicate(true);bad.battle.pending[0].erase("lane");check(not store.valid(bad),"reject malformed pending split position")
	var report={"complete":true,"assertions":assertions,"failures":failures,"method":"production Godot v2 mechanics, snapshot roundtrip and exact legacy replay; isolated user data"}
	var file=FileAccess.open(OS.get_cmdline_user_args()[0],FileAccess.WRITE);file.store_string(JSON.stringify(report,"\t"));file.close()
	print(JSON.stringify(report));quit(0 if failures.is_empty() else 1)
