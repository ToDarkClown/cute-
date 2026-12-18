extends SceneTree
## Compare outcome fingerprints of official waves, independent of presentation-only events.
const Model=preload("res://scripts/garden_guard/s5_model.gd")
const Store=preload("res://scripts/garden_guard/s5_save_store.gd")
const Scene=preload("res://scenes/garden_guard/app.tscn")
var results: Dictionary={}
var failures: Array=[]
var checks:=0
var baseline:=false
var app

func _initialize() -> void:run.call_deferred()

func check(ok: bool,name: String) -> void:
	checks+=1
	if not ok:failures.append(name)

func guard_near(m,lane: int, progress: float, actor: String) -> void:
	var order: Array=[]
	var p: Vector2=m.enemy_position({"lane":lane,"distance":m.path_length(lane)*progress})
	for i in m.map_data().pads.size():
		order.append({"idx":i,"d":p.distance_squared_to(m.pad_position(i))})
	order.sort_custom(func(a,b):return a.d<b.d if a.d!=b.d else a.idx<b.idx)
	for row in order:
		if m.place(actor,row.idx):return
	check(false,"legal " + actor)

func signature(m) -> Array:
	var b: Dictionary=m.state.battle
	var units: Array=[]
	for e: Dictionary in b.enemies:
		units.append([e.id,e.actor,e.hp,e.lane,e.distance,e.target,e.burrow_state,e.get("throw_at",-1),e.get("cast_at",-1),e.get("move_up_until",0),e.get("ember_at",-1)])
	var guards: Array=[]
	for g: Dictionary in b.guardians:
		guards.append([g.id,g.actor,g.hp,g.shield,g.cooldown,g.get("attack_slow_until",0),g.get("freeze_until",0),g.get("ember_until",0)])
	return [b.tick,b.phase,b.hp,b.food,b.kills,b.leaks,b.spawn_cursor,units,guards,b.get("seed_projectiles",[]),b.get("ember_shots",[]),b.get("pending",[])]

func classify(evt: Dictionary) -> String:
	if evt.kind=="enemy_skill_cue":return evt.phase
	if evt.has("cue_phase"):return evt.cue_phase
	match evt.kind:
		"s5_support_warning":return "warn"
		"s5_support_cast":return "cast"
		"s5_support_interrupt":return "cancel"
	return ""

func verify_actual(m, e: Dictionary, key: String, locked: Dictionary) -> void:
	var phase:=classify(e)
	if phase.is_empty() or not e.has("source_id"):return
	var ident:=int(e.source_id)
	var ids: Array=e.get("target_ids",[])
	var points: Array=e.get("targets",[])
	check(ident>0 and ident==e.get("from",ident) and e.position.size()==2,key+" stable source/position")
	check(ids.size()==points.size(),"one coordinate per real entity")
	if phase=="warn":locked[ident]=ids.duplicate()
	if phase=="flight" and e.actor in ["shell_thrower","chestnut_slinger"]:
		check(ids.size()==1 and locked.has(ident) and locked[ident]==ids,key+" same target on launch")
	if phase=="cancel":
		check(ids.is_empty() and points.is_empty(),key+" cancel draws no effect")
		locked.erase(ident)
	if phase=="cast":
		if e.effect in ["heal","frozen","attack_down","move_up","burn","throw","charge"] and not ids.is_empty():
			check(locked.has(ident) and ids.all(func(id):return id in locked[ident] or e.actor=="roller"),key+" settles only real target")
		for id in ids:
			var target: Dictionary={}
			for unit: Dictionary in m.state.battle.enemies+m.state.battle.guardians:
				if unit.id==id:target=unit;break
			var point:=Vector2(points[ids.find(id)][0],points[ids.find(id)][1])
			if not target.is_empty():
				var actual: Vector2=m.pad_position(target.pad) if target.has("pad") else m.enemy_position(target)
				check(actual.distance_to(point)<=.05*float(m.combat.speed(target))+.25 if not target.has("pad") else actual.distance_to(point)<.01,key+" real geometry")
				match e.effect:
					"frozen":check(target.freeze_until>=m.state.battle.tick,key+" actual freeze")
					"move_up":check(target.move_up_until>=m.state.battle.tick,key+" actual enemy haste")
					"attack_down":check(target.attack_slow_until>=m.state.battle.tick,key+" actual guardian slow")
					"burn":check(target.ember_source==ident and target.ember_until>=m.state.battle.tick,key+" actual burn")
		if e.effect=="heal" and e.has("healed_amounts"):
			check(not ids.is_empty() and e.healed_amounts.size()==ids.size() and e.healed_amounts.all(func(n):return n>0),key+" actual health only")
		if e.actor=="sprout_slime":
			check(ids.is_empty() and e.target_points.size()==2 and m.state.battle.pending.size()>=2,"split uses actual child points not invented ids")
		if e.actor=="burrow_mole":
			check(e.target_points.size()==1 and e.position==e.target_points[0],key+" actual emergence")

func sample(id: String,wave: int,lineup: Array,key_actor: String, wanted: Array) -> void:
	var m=app.model
	m.state.settings.tutorial=false
	m.state.profile.cleared.assign(m.campaign.predecessors(id));m.install_campaign_recruits(m.state.profile)
	app.new_mission(false,id);app.close_modal();app.clear_notice();app.dismiss_resource_floats()
	app.set_process(false);app.preview=true;app.focused=true
	var b: Dictionary=m.state.battle
	b.wave=wave;b.grown_waves=range(wave)
	if m.mature(0):m.farm(0)
	for pick in lineup:
		if pick.size()==2:check(m.place(pick[0],pick[1]),"legal " + id + str(pick))
		else:guard_near(m,pick[1],pick[2],pick[0])
	app.refresh_active_views()
	app.main_view.start.pressed.emit()
	check(b.phase=="battle" and not app.paused,"normal start button " + id)
	app.set_process(false)
	var trace:=HashingContext.new();trace.start(HashingContext.HASH_SHA256)
	var tallies:= {};var legacy:= {};var locked:={}
	var all_events:= {}
	var resumed:=false
	for i in 1310:
		if m.state.battle.phase!="battle":break
		m.tick()
		var tick_events: Array=m.events.duplicate(true)
		var sig:=JSON.stringify(signature(m))
		trace.update(sig.to_utf8_buffer())
		for e: Dictionary in tick_events:
			if e.kind in ["s5_throw_hit","ember_impact","s5_charge_warning","split","burrow","s5_heal_warning","heal","hit"]:legacy[e.kind]=legacy.get(e.kind,0)+1
			if not e.has("source_id"):continue
			var phase:=classify(e)
			if phase.is_empty():continue
			var a: String=e.actor
			all_events[a+" "+phase]=all_events.get(a+" "+phase,0)+1
			if a==key_actor:
				tallies[phase]=tallies.get(phase,0)+1
				if not baseline:verify_actual(m,e,id+"W"+str(wave+1)+" "+a,locked)
		# Read-only save validator at the moment the first real warning exists.
		if not resumed and tallies.get("warn",0)>0:
			var block: Dictionary=m.state.duplicate(true)
			var store:=Store.new()
			check(store.valid(block),id+" warning save accepted "+store.error)
			resumed=true
	if not baseline:
		for phase in wanted:check(tallies.has(phase),id+"W"+str(wave+1)+" "+key_actor+" actual "+phase+" "+str(tallies))
	var report_key:=id+" W"+str(wave+1)
	results[report_key]={"state_sha256":trace.finish().hex_encode(),"legacy_counts":legacy,"source_phases":all_events,"end":signature(m).slice(0,7),"sample_actor":key_actor}

func run() -> void:
	var args:=OS.get_cmdline_user_args()
	if not "--test-user" in args:quit(2);return
	baseline="baseline" in args
	app=Scene.instantiate();root.add_child(app)
	for i in 7:await process_frame
	app.set_process(false);app.preview=true
	sample("G006",1,[["bigmouth",5]],"shell_thrower",["warn","flight","cast"])
	sample("G008",2,[["bigmouth",2],["bigmouth",5],["longneck",4]],"wind_hare",["warn","cast"])
	sample("G015",0,[["bigmouth",1,.40],["healer",1,.45]],"roller",["warn","flight","cast"])
	sample("G015",1,[["bigmouth",1,.23],["longneck",1,.25],["healer",1,.33]],"sprout_slime",["cast"])
	sample("G021",1,[["bigmouth",1,.32],["healer",1,.36]],"chestnut_slinger",["warn","flight","cast"])
	sample("G023",0,[["healer",1,.38],["bigmouth",1,.42]],"brass_beetle",["warn","cast"])
	sample("G041",1,[["bigmouth",0],["bigmouth",1],["bigmouth",6],["healer",9]],"herb_snail",["warn","cast"])
	sample("G042",1,[["bigmouth",1,.28],["healer",1,.34]],"clover_medic",["warn","cast"])
	sample("G046",0,[["bigmouth",2,.15]],"burrow_mole",["warn","flight","cast"])
	sample("G053",1,[["bigmouth",2,.28],["healer",2,.34]],"frost_moth",["warn","cast"])
	var r:=FileAccess.open(args[0],FileAccess.WRITE)
	r.store_string(JSON.stringify({"checks":checks,"failures":failures,"samples":results},"	"));r.close()
	app.queue_free();quit(0 if failures.is_empty() else 1)
