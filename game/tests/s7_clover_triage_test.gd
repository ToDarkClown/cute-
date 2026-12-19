extends SceneTree
const Model=preload("res://scripts/garden_guard/s5_model.gd")
const Store=preload("res://scripts/garden_guard/s5_save_store.gd")
const Clover=preload("res://scripts/garden_guard/s7_clover_triage.gd")
const Scene=preload("res://scenes/garden_guard/app.tscn")

class NoKeys extends "res://scripts/garden_guard/s5_boss_key.gd":
	func start(_binding: Array, _window: Window) -> void: pass
class NoTyping extends "res://scripts/garden_guard/s5_typing_input.gd":
	func supported() -> bool: return false

var total:=0
var failures: Array[String]=[]
var samples:={}

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, msg: String) -> void:
	total+=1
	if not ok:
		failures.append(msg)
		push_error(msg)

func stage(id: String="G041",wave: int=1) -> RefCounted:
	var m:=Model.new()
	m.state.profile.cleared.assign(m.campaign.predecessors(id))
	m.install_campaign_recruits(m.state.profile)
	check(m.start_mission(false,id),"real mission opens "+id)
	var b: Dictionary=m.state.battle
	b.wave=wave
	b.grown_waves=range(wave)
	return m

func draft(m: RefCounted,tank_pad: int=6) -> Dictionary:
	var b: Dictionary=m.state.battle
	b.tools=["quiet_whistle","grass_hedge"]
	check(m.place("bigmouth",0),"top bigmouth")
	check(m.place("bigmouth",1),"mid bigmouth")
	check(m.place("bigmouth",tank_pad),"bottom bigmouth")
	check(m.place("healer",9),"adjacent healer")
	var before: int=b.food
	check(m.mature(0),"G041 naturally offers the opening harvest before this wave")
	m.farm(0)
	check(b.food>=before+2 and b.food>=m.ACTIVE_SKILL_FOOD_COST,"actual harvest pays for the command rather than altering health or position")
	m._remember_wave_start()
	return m.state.duplicate(true)

func alone() -> Dictionary:
	var m:=stage()
	var b: Dictionary=m.state.battle
	draft(m)
	check(m.start_wave(),"direct case starts official G041 W2")
	b.spawn_cursor=m.wave_queue().size()
	var e:=unit(m,Clover.ID,105.0)
	var a:=unit(m,"slime",132.0)
	var z:=unit(m,"shell_slime",145.0)
	var other:=unit(m,"slime",122.0,0)
	a.hp=3
	z.hp=8
	z.target=b.guardians[2].id
	other.hp=2
	b.tick=e.cast_ready
	return {"m":m,"b":b,"medic":e,"a":a,"z":z,"other":other}

func unit(m: RefCounted,actor: String,distance: float,lane: int=2) -> Dictionary:
	m.combat.spawn({"enemy":actor,"lane":lane,"distance":distance})
	return m.state.battle.enemies[-1]

func cast(m: RefCounted) -> void:
	var heals:=[]
	m.combat.support_casts(heals)
	m.combat.settle_heals(heals)

func direct_cases() -> void:
	var f:=alone()
	var m: RefCounted=f.m
	var b: Dictionary=f.b
	var e: Dictionary=f.medic
	var a: Dictionary=f.a
	var z: Dictionary=f.z
	var other: Dictionary=f.other
	cast(m)
	check(e.cast_targets==[z.id] and e.clover_spent and e.pose=="support_windup","one critically wounded same-lane blocker gets the emergency; other lane and less urgent target excluded")
	check(m.events.any(func(ev):return ev.kind=="s5_support_warning" and ev.get("source_id",-1)==e.id and ev.get("target_ids",[])==[z.id]),"warning names real source and target")
	var store:=Store.new()
	store.folder="user://s7_clover_windup"
	check(store.valid(m.state),"new windup passes main save validator: "+store.error)
	check(store.save(m.state),"new windup real isolated write: "+store.error)
	var loaded: Variant=store.load_state()
	check(loaded is Dictionary and not loaded.is_empty(),"new windup true disk reload: "+store.error)
	if loaded is Dictionary and not loaded.is_empty():
		var resumed:=Model.new()
		resumed.state=resumed.migrate(loaded)
		resumed.state.battle.tick=e.cast_at
		cast(resumed)
		var healed: Dictionary=resumed.state.battle.enemies[2]
		check(healed.id==z.id and healed.hp==18 and resumed.events.any(func(ev):return ev.kind=="clover_triage_applied" and ev.amount==10),"restored windup applies same single exact dose")
	b.tick=e.cast_at
	cast(m)
	check(z.hp==18 and a.hp==3 and other.hp==2 and e.cast_at==-1,"confirmed emergency max +10; only chosen living target benefited")
	b.tick+=200
	z.hp=2
	cast(m)
	check(z.hp==2 and e.cast_at==-1,"no repeating sustain, even when ally becomes critically wounded again")
	var own:=alone()
	var caster: Dictionary=own.medic
	own.a.hp=own.a.max_hp
	own.z.hp=own.z.max_hp
	caster.hp=2
	caster.target=own.b.guardians[2].id
	cast(own.m)
	check(caster.cast_targets==[caster.id] and caster.clover_spent,"blocked G041 triage can lock itself, still spends one attempt")
	own.b.tick=caster.cast_at
	cast(own.m)
	check(caster.hp==12 and caster.target==own.b.guardians[2].id and own.m.events.any(func(ev):return ev.kind=="clover_triage_applied" and ev.from==caster.id and ev.to==caster.id and ev.amount==10),"G041 emergency restores 10 to its own real HP under the same hold")
	var malformed:=m.state.duplicate(true) as Dictionary
	malformed.battle.enemies[0].clover_spent="yes"
	check(not store.valid(malformed),"reject malformed spent state")
	malformed=m.state.duplicate(true)
	malformed.battle.clover_triage_revision="1"
	check(not store.valid(malformed),"reject malformed revision rather than throwing a script error")

	for id in ["quiet_whistle","grass_hedge"]:
		f=alone()
		m=f.m
		b=f.b
		e=f.medic
		cast(m)
		check(e.cast_at>=b.tick and m.use_tool(id,m.enemy_position(e)),"real "+id+" can hit visible prep")
		check(e.cast_at==-1 and e.clover_spent and e.pose=="support_interrupt","one attempt is consumed and visibly interrupted")
		b.tick+=120
		cast(m)
		check(f.z.hp==8 and f.a.hp==3 and e.cast_at==-1,"interrupted cast never heals or loops")
	f=alone()
	m=f.m
	b=f.b
	e=f.medic
	cast(m)
	b.tick=e.cast_at
	m.events=[]
	var same_tick: Array=[{"from":f.other.id,"to":f.z.id,"amount":100,"snail":true}]
	m.combat.support_casts(same_tick)
	m.combat.settle_heals(same_tick)
	check(f.z.hp==f.z.max_hp and not m.events.any(func(ev):return ev.kind=="clover_triage_applied" or ev.kind=="s5_support_cast"),
		"another same-tick heal filling the target does not show a phantom emergency")
	check(m.events.any(func(ev):return ev.kind=="s5_support_interrupt" and ev.get("source_id",-1)==e.id),
		"failed settlement clears the original source telegraph")
	f=alone()
	m=f.m
	b=f.b
	e=f.medic
	cast(m)
	f.z.hp=0
	b.tick=e.cast_at
	cast(m)
	check(f.a.hp==3 and e.cast_at==-1,"focused kill prevents healing; cast does not redirect")
	b.hp=0
	m.tick()
	check(m.can_retry_wave() and m.retry_wave() and m.state.battle.enemies.is_empty() and Clover.active(m.state.battle),
		"rewind to original previous-wave boundary; no spent entity or duplicate heal is carried")
	f=alone()
	m=f.m
	b=f.b
	b.erase("clover_triage_revision")
	cast(m)
	e=f.medic
	check(e.cast_targets.size()==2 and not e.has("clover_spent"),"active legacy G041 without marker keeps old two-target opportunistic heal")
	b.tick=e.cast_at
	cast(m)
	check(f.a.hp==7 and f.z.hp==12,"active legacy G041 restores old +4/+4 exact")
	m=stage("G042",1)
	check(not m.state.battle.has("clover_triage_revision"),"no scope creep to other levels")
	m=stage("G041",0)
	check(not Clover.active(m.state.battle),"no scope creep to earlier G041 wave")

func run_wave(snapshot: Dictionary,mode: String) -> Dictionary:
	var m:=Model.new()
	m.state=snapshot.duplicate(true)
	var b: Dictionary=m.state.battle
	if mode=="old": b.erase("clover_triage_revision")
	check(m.start_wave(),"start G041 real authored queue: "+mode)
	var phases:={"warnings":0,"casts":0,"actual_hp":0,"snail_hp":0,"counter":0,
		"healed_hp_gaps":[],"healed_target_outcome":[],"phase":"","leaks":0,"tick":0,"base_hp":0}
	var medic_id:=-1
	var snail_id:=-1
	var healed_targets:={}
	for t in 1150:
		if b.phase!="battle":break
		m.tick()
		for e in b.enemies:
			if e.actor==Clover.ID:medic_id=e.id
			if e.actor=="herb_snail":snail_id=e.id
		for event in m.events:
			if event.kind=="s5_support_warning" and event.from==medic_id:
				phases.warnings+=1
				if mode=="quiet" and phases.counter==0:
					if m.use_tool("quiet_whistle",Vector2(event.position[0],event.position[1])):
						phases.counter=1
			if event.kind=="s5_support_cast" and event.from==medic_id and not event.targets.is_empty():
				phases.casts+=1
			if event.kind=="heal":
				if event.from==medic_id:
					phases.actual_hp+=event.amount
					healed_targets[event.to]=true
				elif event.from==snail_id:
					phases.snail_hp+=event.amount
			if event.kind=="clover_triage_applied":
				phases.healed_hp_gaps.append([event.hp_before,event.hp_after])
			if event.kind in ["retreat","leak"] and healed_targets.has(event.get("id",event.get("enemy_id",-1))):
				phases.healed_target_outcome.append([event.kind,t])
	phases.phase=b.phase
	phases.leaks=b.leaks
	phases.tick=b.tick
	phases.base_hp=b.hp
	return phases

func ab_cases() -> void:
	for pad in [6,2]:
		var m:=stage()
		var snapshot:=draft(m,pad)
		var old:=run_wave(snapshot,"old")
		var newer:=run_wave(snapshot,"new")
		var stopped:=run_wave(snapshot,"quiet")
		samples["pad "+str(pad)]={"old":old,"new":newer,"quiet":stopped}
		check(old.phase!="battle" and newer.phase!="battle" and stopped.phase!="battle","all three authored runs finish at pad "+str(pad))
		check(newer.snail_hp==old.snail_hp,"other lane snail treatment unchanged at pad "+str(pad))
		check(newer.casts<=1,"at most one emergency cast on authored wave")
		if newer.actual_hp>0:
			check(stopped.counter==1 and stopped.actual_hp==0,"real aimed cast answers the emergency on stock G041")

func has_text(node: Node,value: String) -> bool:
	if node is Label and value in node.text:
		return true
	for child in node.get_children():
		if has_text(child,value):
			return true
	return false

func click_at(pos: Vector2) -> void:
	var move:=InputEventMouseMotion.new()
	move.position=pos
	root.push_input(move,true)
	for down in [true,false]:
		var press:=InputEventMouseButton.new()
		press.button_index=MOUSE_BUTTON_LEFT
		press.pressed=down
		press.position=pos
		root.push_input(press,true)
	for n in 4:await process_frame

func click_node(control: Control) -> void:
	if control==null:
		check(false,"player button exists")
		return
	await click_at(control.get_global_transform_with_canvas()*(control.size*.5))

func capture(name: String) -> void:
	if DisplayServer.get_name()=="headless":return
	for i in 3:await process_frame
	await RenderingServer.frame_post_draw
	var frame:=root.get_texture().get_image()
	if frame==null or frame.is_empty():return
	var path:=OS.get_cmdline_user_args()[0].get_base_dir().path_join(name+".png")
	if frame.save_png(path)==OK:
		if not samples.has("images"):samples.images=[]
		samples.images.append(path)

func player_case() -> void:
	var app: Node=Scene.instantiate()
	app.boss_key=NoKeys.new()
	app.typing_input=NoTyping.new()
	root.add_child(app)
	for i in 14:await process_frame
	app.set_process(false)
	var m: RefCounted=app.model
	check(app.store.folder=="user://test_garden_guard_s5","real app uses isolated profile")
	m.state.settings.tutorial=false
	m.state.settings.reduced_motion=true
	m.state.profile.cleared.assign(m.campaign.predecessors("G041"))
	m.install_campaign_recruits(m.state.profile)
	app.new_mission(false,"G041")
	var b: Dictionary=m.state.battle
	b.wave=1
	b.grown_waves=[0]
	draft(m)
	app.refresh_active_views()
	for i in 5:await process_frame
	await click_node(app.main_view.find_child("WaveForecast",true,false))
	check(app.modal_open and has_text(app.modal,Clover.text_for("wave")),"actual wave preview explains the special single-target emergency")
	app.close_modal()
	var warnings: Array[Dictionary]=[]
	var interrupts: Array[Dictionary]=[]
	var heals: Array[Dictionary]=[]
	app.main_view.battle_presented.connect(func(ev):
		if ev.kind=="s5_support_warning" and ev.get("actor","")==Clover.ID:warnings.append(ev)
		elif ev.kind=="s5_support_interrupt" and ev.get("actor","")==Clover.ID:interrupts.append(ev)
		elif ev.kind=="clover_triage_applied":heals.append(ev))
	await click_node(app.main_view.start)
	check(b.phase=="battle","actual Start Guarding button opens unchanged G041 W2")
	for i in 400:
		if b.phase!="battle" or not app.combat_step() or not warnings.is_empty():
			break
	check(not warnings.is_empty() and m.state.settings.reduced_motion and warnings[0].target_ids.size()==1,
		"actual encounter emits one attacker and one rescue target in reduced-motion mode")
	if not warnings.is_empty():
		app.main_view.sync_actors()
		await capture("g041-triage-warning")
		var before_food: int=b.food
		var before_commands: int=b.commands_left
		await click_node(app.main_view.tool_buttons[0])
		check(app.aim_tool=="quiet_whistle","actual equipped skill button enters quiet-whistle aim")
		var p:=Vector2(warnings[0].position[0],warnings[0].position[1])
		await click_at(app.main_view.board.get_global_transform_with_canvas()*p)
		check(b.food==before_food-2 and b.commands_left==before_commands-1,"aimed click spends exact cost once")
		for i in 65:
			if b.phase!="battle" or not app.combat_step():break
		check(not interrupts.is_empty() and heals.is_empty(),"real app interrupts the attempted rescue with no ghost heal")
		samples.player={"reduced_motion":true,"target":warnings[0].target_ids[0],"heals_after_interrupt":heals.size(),
			"food_spent":before_food-b.food,"commands_spent":before_commands-b.commands_left}
	if DisplayServer.get_name()!="headless" and not warnings.is_empty():
		app.new_mission(false,"G041")
		b=m.state.battle
		b.wave=1
		b.grown_waves=[0]
		draft(m)
		app.refresh_active_views()
		for i in 4:await process_frame
		heals.clear()
		await click_node(app.main_view.start)
		for i in 370:
			if b.phase!="battle" or not app.combat_step() or not heals.is_empty():
				break
		check(heals.size()==1 and heals[0].amount==10,"second natural player run lands a single 10 HP treatment in reduced motion")
		if not heals.is_empty():
			app.main_view.sync_actors()
			await capture("g041-triage-hit")
	app.audio.stop_all()
	app.queue_free()
	for i in 4:await process_frame

func run() -> void:
	var args:=OS.get_cmdline_user_args()
	if not args.has("--test-user") or args.size()<2:
		quit(2)
		return
	direct_cases()
	ab_cases()
	if args.has("with-player"):
		await player_case()
	var report:={"complete":true,"assertions":total,"failures":failures,"samples":samples}
	var file:=FileAccess.open(args[0],FileAccess.WRITE)
	file.store_string(JSON.stringify(report,"  "))
	file.close()
	print(JSON.stringify(report))
	quit(int(not failures.is_empty()))
