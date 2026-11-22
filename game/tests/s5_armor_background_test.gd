extends SceneTree
const Model=preload("res://scripts/garden_guard/model.gd")
const Store=preload("res://scripts/garden_guard/save_store.gd")
const Health=preload("res://scripts/garden_guard/s5_goal_health.gd")
var assertions := 0
var failures: Array=[]
var progression: Array=[]
var app: Node

func check(ok: bool, message: String) -> void:
	assertions+=1
	if not ok:failures.append(message);push_error(message)

func _initialize() -> void:call_deferred("run")

func unlock(m: RefCounted) -> void:
	for level in m.data.levels:
		if not level.id in m.state.profile.cleared:m.state.profile.cleared.append(level.id)
		m.unlock_clear(level.id)

func model_checks() -> void:
	var m=Model.new();unlock(m)
	var last_rate := 0
	for number in range(1,101):
		check(m.start_mission(false,"G%03d" % number),"campaign entry %d" % number)
		pin_v1(m)
		var b: Dictionary=m.state.battle
		var count := 0
		var total := 0
		check(m.armor_percent()>=last_rate,"armor rate never decreases %d" % number)
		last_rate=m.armor_percent()
		for wave in range(m.level().waves.size()):
			b.wave=wave
			var queue: Array=m.wave_queue()
			check(queue==m.wave_queue(),"preview is deterministic %d/%d" % [number,wave])
			check(queue.size()==m.level().waves[wave].spawns.size(),"armor preserves enemy count %d/%d" % [number,wave])
			var actual: int=queue.filter(func(s):return s.get("armor_bonus",0)>0).size()
			check(actual==ceili(queue.size()*m.armor_percent()/100.0),"armor quota %d/%d" % [number,wave])
			count+=actual;total+=queue.size()
			for spawn in queue:
				check(spawn.armor_bonus>=0 and spawn.armor_bonus<=2,"bounded per-instance armor")
		if number<3:check(count==0,"first two stages introduce no extra armor")
		else:check(count>0,"armored enemies present %d" % number)
		progression.append({"level":number,"total":total,"armored":count,"percent":m.armor_percent()})
	check(progression[2].armored<progression[29].armored and progression[29].armored<progression[99].armored,"armor count grows across campaign milestones")
	for id in ["L03","L09","C01","C02","C03"]:
		m.start_mission(false,id);pin_v1(m)
		check(m.armor_percent()>0 and m.wave_queue().any(func(s):return s.armor_bonus>0),"classic armor progression "+id)
	m.start_mission(false,"G031");pin_v1(m)
	var b: Dictionary=m.state.battle
	m.farm(0);m.place("bigmouth",0);m.start_wave()
	b.food=8
	for species in ["slime","shell_slime"]:
		b.enemies=[]
		m.combat.spawn({"enemy":species,"lane":0,"armor_bonus":2})
		var e: Dictionary=b.enemies[0]
		var species_armor: int=m.definition(species,false).get("armor",0)
		check(m.enemy_armor(e)==species_armor+2,"species and instance armor stack")
		for kind in ["normal","facility","counter","chain"]:
			check(m.combat.hit(0,e.id,maxi(1,9-species_armor),"bigmouth",kind).amount==maxi(1,9-species_armor-2),"damage mitigated once "+kind)
			check(m.combat.hit(0,e.id,1,"bigmouth",kind).amount==1,"minimum one damage "+kind)
		check(m.combat.hit(e.id,b.guardians[0].id,4,species,"enemy").amount==4,"enemy attack is unaffected by its own armor")
		e.hp=100;e.max_hp=100;b.commands_left=2;b.tools=["whistle_focus","radish_aid"]
		check(m.use_tool("whistle_focus",m.enemy_position(e),e.id),"whistle hits armored target")
		check(e.hp==100-maxi(1,m.whistle_damage()-species_armor-2),"whistle uses total armor")
		if not "bean_bomb" in m.state.profile.tools:m.state.profile.tools.append("bean_bomb")
		b.tools=["bean_bomb","radish_aid"]
		var hp: int=e.hp
		check(m.use_tool("bean_bomb",m.enemy_position(e)),"bomb hits armored target")
		check(e.hp==hp-maxi(1,m.bomb_damage()-species_armor-2),"bomb uses total armor")
	var store=Store.new();store.folder="user://armor_roundtrip"
	check(store.save(m.state),"armor saves: "+store.error)
	var loaded=store.load_state()
	check(loaded!=null and loaded.battle.enemies[0].armor_bonus==2,"armor survives disk reload")
	var invalid: Dictionary=m.state.duplicate(true)
	invalid.battle.enemies[0].armor_bonus=3
	check(not store.valid(invalid),"invalid armor rejected")
	invalid.battle.enemies[0].armor_bonus="2"
	check(not store.valid(invalid),"string armor rejected")
	b.erase("armor_revision")
	for e in b.enemies:e.erase("armor_bonus")
	check(store.valid(m.state),"old S5 battle without armor fields stays valid: "+store.error)
	check(m.wave_queue().all(func(s):return not s.has("armor_bonus")),"old battle keeps original queue")

func health_checks() -> void:
	var bar=Health.new();bar.set_value(10,10)
	check(bar.hp==10 and bar.trail==10,"health initializes without false damage")
	bar.set_value(7,10);bar.advance(.2,false)
	check(bar.hp==7 and bar.trail==10,"HP immediate and damage trail held")
	bar.set_value(5,10);bar.advance(.2,false)
	check(bar.hp==5 and bar.trail==10,"rapid hits refresh hold without stacking callbacks")
	bar.advance(1,false)
	check(bar.trail==5,"damage trail settles")
	bar.set_value(9,10)
	check(bar.trail==9 and bar.hold==0,"repair snaps both values together")
	bar.set_value(2,10,true)
	check(bar.hp==2 and bar.trail==2 and bar.hit_time==0,"reduced motion removes trails and flashing")
	bar.set_value(0,10);bar.advance(2,false)
	check(bar.hp==0 and bar.trail==0,"zero HP settles without callbacks")

func frames() -> void:
	for i in range(5):await process_frame

func capture(name: String) -> void:
	if DisplayServer.get_name()=="headless":return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0].get_base_dir().path_join(name+".png"))

func has_text(node: Node, value: String) -> bool:
	if (node is Label or node is Button) and value in node.text:return true
	for child in node.get_children():
		if has_text(child,value):return true
	return false

func background_checks() -> void:
	app=load("res://scenes/garden_guard/app.tscn").instantiate()
	app.store.folder="user://armor_background_app";root.add_child(app);await frames()
	app.preview=true
	app.get_window().warp_mouse(Vector2(8,8))
	app.model.state=app.model.fresh();app.model.start_mission(false,"G001")
	app.model.state.settings.tutorial=false
	app.model.farm(0);app.model.place("bigmouth",0);app.model.start_wave()
	app.main_view.rebuild();app.paused=false;app.on_focus_exited()
	var b: Dictionary=app.model.state.battle
	var tick: int=b.tick
	app._process(.1)
	check(not app.paused and b.tick>tick,"unfocused battle continues")
	tick=b.tick;app.minimize_to_tray();app._process(.1)
	check(not app.paused and b.tick>tick,"tray battle continues")
	app.restore_from_tray();app.switch_mode("pet");tick=b.tick;app._process(.1)
	check(not app.paused and b.tick>tick,"battle continues in companion mode")
	app.paused=true;tick=b.tick;app.on_focus_exited();app._process(.1)
	check(app.paused and b.tick==tick,"manual pause survives focus changes")
	app.paused=false;app._process(3)
	check(not app.paused and b.tick==tick,"sleep gap discards elapsed time without setting pause")
	var c: Dictionary=app.model.state.camp
	c.crop=true;c.remaining=100
	app.minimize_to_tray();app._process(1)
	check(c.remaining==99,"hidden companion crop continues")
	app.restore_from_tray();app.switch_mode("main");app.paused=true
	b.enemies=[]
	app.model.combat.spawn({"enemy":"shell_slime","lane":0,"distance":200})
	app.main_view.sync_actors()
	check(app.main_view.nodes[b.enemies[0].id].armor==60,"v2 percent armor has visible badge")
	for hp in [10,6,3,0]:
		b.hp=hp;app.main_view.refresh();await frames()
		check(app.main_view.goal_health[0].hp==hp,"house bar reflects real HP %d" % hp)
		await capture("s5_house_hp_%d" % hp)
	b.hp=3;app.model.state.settings.large_text=true;app.refresh_text_size();await frames()
	await capture("s5_house_large_text")
	# Dual goal has independently keyed trails, even when both values match.
	unlock(app.model)
	# Use a campaign level with the actual dual objective.
	for level in app.model.campaign.levels.values():
		if level.goal=="dual":
			app.model.start_mission(false,level.id);break
	app.main_view.rebuild();await frames()
	b=app.model.state.battle
	check(app.main_view.goal_health.size()==2,"dual baskets have independent bars")
	b.goal.hp=[2,5];app.main_view.refresh();await frames()
	check(app.main_view.goal_health[0].hp==2 and app.main_view.goal_health[1].hp==5,"dual bars bind to their own basket")
	await capture("s5_basket_health")
	app.model.start_mission(false,"G100")
	b=app.model.state.battle
	for wave in range(app.model.level().waves.size()):
		if app.model.level().waves[wave].spawns.any(func(s):return s.enemy=="shell_slime"):
			b.wave=wave;break
	app.main_view.rebuild();await frames()
	for large in [false,true]:
		app.model.state.settings.large_text=large;app.refresh_text_size()
		app.s4_menu.wave_details();await frames()
		check(has_text(app.content_body,"物抗60%"),"forecast shows actual percentage armor")
		var cards: Array=get_nodes_in_group("wave_enemy_cards")
		check(cards.size()>0,"forecast contains enemy cards")
		for card in cards:
			check(card.get_global_rect().size.x<app.active_box.get_global_rect().size.x,"forecast cards fit modal width")
		check(app.modal_actions.get_global_rect().end.y<=app.active_box.get_global_rect().end.y,"forecast footer stays inside modal")
		await capture("s5_armored_forecast_large" if large else "s5_armored_forecast")
		app.close_modal();await frames()
	app.audio.stop_all()

func run() -> void:
	model_checks();health_checks();await background_checks()
	var result={"assertions":assertions,"failures":failures,"progression":progression}
	var file=FileAccess.open(OS.get_cmdline_user_args()[0],FileAccess.WRITE)
	file.store_string(JSON.stringify(result,"\t"));file.close()
	print(JSON.stringify({"assertions":assertions,"failures":failures}))
	quit(0 if failures.is_empty() else 1)

func pin_v1(m: RefCounted) -> void:
	# These assertions preserve the old additive armor contract for old saves.
	var b=m.state.battle
	for key in ["balance_snapshot","balance_level","schedule_revision"]:b.erase(key)
	b.balance_revision="S5-1";b.lane_rules="simultaneous_v1";b.armor_revision=1
