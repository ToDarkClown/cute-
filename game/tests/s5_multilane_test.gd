extends SceneTree
const Model=preload("res://scripts/garden_guard/model.gd")
const Store=preload("res://scripts/garden_guard/save_store.gd")
var assertions=0
var failures=[]
var wave_checks=[]
var app: Node
func check(ok: bool, message: String) -> void:
	assertions+=1
	if not ok:failures.append(message);push_error(message)
func _initialize() -> void:call_deferred("run")
func frames() -> void:
	await process_frame;await process_frame;await process_frame
func unlock(m: RefCounted) -> void:
	for l in m.data.levels:
		if not l.id in m.state.profile.cleared:m.state.profile.cleared.append(l.id)
		m.unlock_clear(l.id)
func text_contains(node: Node, value: String) -> bool:
	if (node is Label or node is Button) and value in node.text:return true
	for child in node.get_children():
		if text_contains(child,value):return true
	return false
func schedule_checks() -> void:
	var m=Model.new();unlock(m)
	for l in m.s5.levels:
		check(m.start_mission(false,l.id),"mission starts "+l.id)
		var b=m.state.battle;var roads=b.route.duplicate(true)
		check(roads.paths.size()==2 and roads.paths[0][0]!=roads.paths[1][0],"two separate entrances "+l.id)
		check(not m.has_method("change_variant"),"no road switching API "+l.id)
		for w in range(l.waves.size()):
			b.wave=w;b.phase="prep";b.enemies=[];b.pending=[];b.guardians=[]
			b.food=1000;m.place("bigmouth",0)
			var queue=m.wave_queue();var lanes=[]
			for s in queue:
				if s.at_tick==0 and not s.lane in lanes:lanes.append(s.lane)
			check(queue.size()==m.level().waves[w].spawns.size(),"enemy count preserved "+l.id+str(w))
			check(not lanes.is_empty() and queue[0].at_tick==0,"explicit first entrance starts at tick zero "+l.id+str(w))
			var foods=b.food
			check(m.start_wave(),"wave starts without selecting a road "+l.id+str(w))
			m.tick()
			check(b.enemies.map(func(e):return e.lane).all(func(lane):return lane in lanes) and b.enemies.size()==queue.filter(func(s):return s.at_tick==0).size(),"production respects authored first spawns "+l.id+str(w))
			check(b.route==roads and b.food==foods,"wave never reroutes or charges food "+l.id+str(w))
			wave_checks.append({"level":l.id,"wave":w+1,"enemies":queue.size(),"first_entrances":lanes})
	check(wave_checks.size()==57,"all 57 waves covered")
	# Both modifier queues preserve their intended count; simultaneous spawning
	# also applies to rich's extra enemies and elite waves without duplicating them.
	for modifier in ["lean","rich","dual"]:
		m.start_mission(false,"L05",modifier,true)
		for w in range(m.level().waves.size()):
			m.state.battle.wave=w
			var queue=m.wave_queue();var count=m.lookup(m.data.levels,"L05").waves[w].spawns.size()+(2 if modifier=="rich" else 0)+(1 if w==1 else 0)
			check(queue.size()==count,"modifier and elite counts "+modifier+str(w))
			check(queue==m.level().waves[w].spawns,"modifier respects frozen v2 schedule "+modifier+str(w))
func save_checks() -> void:
	var m=Model.new();unlock(m);m.start_mission(false,"L01")
	var b=m.state.battle;var store=Store.new();store.folder="user://multilane_saves"
	check(store.save(m.state),"new simultaneous prep saves: "+store.error)
	var loaded=store.load_state();check(loaded!=null and loaded.battle==Model.normalize(b),"new prep roundtrip exact")
	m.farm(0);m.place("bigmouth",0);m.start_wave();m.tick()
	check(store.save(m.state),"simultaneous active battle saves: "+store.error)
	loaded=store.load_state();check(loaded!=null and loaded.battle==Model.normalize(b),"both live enemies restore exactly")
	var expected=m.wave_queue();m.state=loaded;check(m.wave_queue()==expected,"queue and spawn cursor remain aligned on load")
	var bad=m.state.duplicate(true);bad.battle.lane_rules="future";check(not store.valid(bad),"unknown lane rule rejected")
	# Reconstruct a pre-change S5 battle, including B geometry and a spent gate.
	m.start_mission(false,"L01");b=m.state.battle;b.erase("lane_rules")
	for key in ["balance_snapshot","balance_level","schedule_revision"]:b.erase(key)
	b.balance_revision="S5-1";b.armor_revision=1
	b.route=m.Routes.resolve(m.lookup(m.s5.routes,b.route.recipe_id),"B");b.report.variant="B";b.gate_changed=true
	m.state.profile.s5_events.append("gate_L02")
	expected=m.wave_queue();check(expected[1].lane==0 and expected[1].at_tick==120,"old queue still uses original timing")
	var snapshot=b.duplicate(true);m.state=m.migrate(m.state)
	check(m.state.battle==Model.normalize(snapshot),"migration keeps legacy B battle untouched")
	check(store.save(m.state),"old B prep saves: "+store.error)
	loaded=store.load_state();check(loaded!=null and loaded.battle==Model.normalize(snapshot),"legacy geometry food and gate record survive load")
	m.state=loaded;m.farm(0);m.place("bigmouth",0);m.start_wave();m.tick();check(m.state.battle.enemies.size()==1 and m.state.battle.enemies[0].lane==0,"old active queue is not silently realigned")
	check(store.save(m.state),"old active battle saves: "+store.error)
	loaded=store.load_state();snapshot=m.state.battle.duplicate(true);m.state=loaded
	check(loaded.battle==Model.normalize(snapshot) and m.wave_queue()==expected,"legacy active cursor and queue roundtrip exact")
	check(m.start_mission(false,"L01","",false,true),"legacy retry starts")
	check(m.state.battle.route==snapshot.route and m.state.battle.lane_rules=="simultaneous_v1","retry keeps roads and adopts new spawning on a fresh battle")
	m.start_mission(false,"L01");check(m.state.battle.route.variant=="A","new mission has one canonical map per recipe")
func view_checks() -> void:
	app=load("res://scenes/garden_guard/app.tscn").instantiate();app.store.folder="user://multilane_app";root.add_child(app);await frames()
	app.model.state=app.model.fresh();app.model.start_mission();app.model.state.settings.tutorial=false;app.paused=true;app.main_view.rebuild();await frames()
	check(not text_contains(app.main_view,"道路布局") and not text_contains(app.main_view,"岔路"),"no layout or gate button")
	check(not app.s4_menu.has_method("gate_preview"),"layout modal removed")
	for btn in app.main_view.tool_buttons:
		check(btn.get_rect().position.x>=0 and btn.get_rect().end.x<388,"tools fit reclaimed bottom row")
	app.s4_menu.mission("L01");await frames()
	check(text_contains(app.modal,"2 个入口 · 分批错峰进攻"),"mission explains simultaneous paths and player placement")
	check(not text_contains(app.modal,"两路齐来"),"redundant simultaneous modifier not offered")
	app.close_modal();app.model.farm(0);app.model.place("bigmouth",0);app.model.place("bigmouth",1)
	check(app.model.state.battle.guardians.size()==2,"player can defend two chosen pads")
	app.model.start_wave();app.model.tick();app.main_view.refresh();app.main_view.sync_actors();await frames()
	check(app.model.state.battle.enemies.size()==app.model.wave_queue().filter(func(s):return s.at_tick==0).size(),"view receives only authored tick-zero enemies")
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0].get_base_dir()+"/s5_multilane_main.png")
	facing_checks()
	app.audio.stop_all()

func facing_checks() -> void:
	var model = app.model
	var view = app.main_view
	var battle: Dictionary = model.state.battle
	var route: Dictionary = battle.route.duplicate(true)
	route.lanes = [
		[[60, 88], [60, 144], [844, 144]],
		[[60, 312], [284, 312], [284, 368], [172, 368], [172, 424], [844, 424]]
	]
	battle.route = route
	battle.enemies.clear()
	for definition in model.active_data().enemies:
		model.combat.spawn({"enemy": definition.id, "lane": 1})
	model.combat.spawn({"enemy": "armadillo", "lane": 0, "distance": 28.0})
	for sample in [[0.0, true], [259.0, true], [280.0, false], [419.0, false], [448.0, true], [1120.0, true]]:
		for enemy in battle.enemies:
			if enemy.lane == 1:
				enemy.distance = sample[0]
		view.sync_actors()
		for enemy in battle.enemies:
			var actor_view = view.nodes[enemy.id]
			check(actor_view.sprite.flip_h == (enemy.lane == 0 or sample[1]), "%s follows lane %d at %.0f" % [enemy.actor, enemy.lane, enemy.distance])
		for guardian in battle.guardians:
			check(not view.nodes[guardian.id].sprite.flip_h, "guardian keeps original orientation")

func run() -> void:
	schedule_checks();save_checks();await view_checks()
	var report={"assertions":assertions,"failures":failures,"waves":wave_checks,"verification":"automated production ticks, save compatibility and native view; no manual play"}
	var f=FileAccess.open(OS.get_cmdline_user_args()[0],FileAccess.WRITE);f.store_string(JSON.stringify(report,"\t"));f.close()
	print(JSON.stringify({"assertions":assertions,"failures":failures}));quit(0 if failures.is_empty() else 1)
