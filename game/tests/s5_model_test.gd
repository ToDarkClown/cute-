extends SceneTree
const Model=preload("res://scripts/garden_guard/model.gd")
const Store=preload("res://scripts/garden_guard/save_store.gd")
const Old=preload("res://scripts/garden_guard/s4_frozen/model.gd")
const Routes=preload("res://scripts/garden_guard/s5_routes.gd")
var assertions=0
var failures=[]
func check(ok: bool, message: String) -> void:
	assertions+=1
	if not ok:failures.append(message);push_error(message)
func valid(m: RefCounted, context: String) -> void:
	var store=Store.new();check(store.valid(m.state),context+" "+store.error)
func progress(m: RefCounted) -> void:
	for l in m.data.levels:
		if not l.id in m.state.profile.cleared:m.state.profile.cleared.append(l.id)
		m.unlock_clear(l.id)
	m.add_coins(13500)
	for talent_id in ["roots","watch","orbit","paper"]:
		check(m.buy_tree_talent(talent_id),"fixture unlocks "+talent_id)
func fresh(id: String = "L09") -> RefCounted:
	var m=Model.new();progress(m);m.start_mission(false,id);return m
func _initialize() -> void:call_deferred("run")
func routes() -> void:
	var m=Model.new();var count=0
	for recipe in m.s5.routes:
		for variant in ["A","B"]:
			for dual in [false,true]:
				var r=Routes.resolve(recipe,variant,dual);check(Routes.validate(r).is_empty(),"route "+recipe.id+variant+str(dual));count+=2
	check(count==96,"96 resolved lane geometries")
	for seed_value in range(100):
		var a=[Routes.stream(seed_value,"L04","route")];var b=a.duplicate()
		for i in range(5):check(Routes.uniform(a,7)==Routes.uniform(b,7),"deterministic stream")
		var selected=Routes.select(m.s5,"L03",seed_value,["R01","R02"],true);check(not selected in ["R01","R02"],"recent routes excluded")
	var broken=Routes.resolve(m.s5.routes[0],"A");broken.paths[0][1]=[8,8];check(not Routes.validate(broken).is_empty(),"broken route rejected")
func battle_transactions() -> void:
	var m=fresh("L02");var b=m.state.battle;valid(m,"fresh S5")
	var fixed_route=b.route.duplicate(true);check(not m.has_method("change_variant"),"no route switching operation")
	m.farm(0);m.place("longneck",0);var g=b.guardians[0];g.hp-=1;g.cooldown=17
	check(not m.place("longneck",1,g.id) and g.pad==0 and g.hp==m.stats("longneck").hp-1 and g.cooldown==17,"direct relocation leaves placement and state intact")
	check(m.start_wave(),"battle starts");check(b.route==fixed_route,"battle retains both fixed roads")
	m.combat.spawn({"enemy":"slime","lane":0,"distance":100});var e=b.enemies[-1];var charges=b.commands_left
	b.food=2
	check(not m.use_tool("radish_aid",Vector2.ZERO,-1) and b.commands_left==charges and b.food==2,"invalid aid preserves grain and charges")
	check(m.command("radish_aid",g.id) and b.commands_left==charges-1 and b.food==0,"effective aid consumes grain and a charge once")
	check(not m.command("radish_aid",g.id),"full health aid invalid")
	b.phase="prep";b.enemies=[];check(m.equip_tools(["bean_bomb","grass_hedge"])==false,"tools locked after first wave")
	m=fresh("L09");b=m.state.battle;b.tools=["bean_bomb","grass_hedge"];m.farm(0);m.place("longneck",0);m.start_wave();m.combat.spawn({"enemy":"slime","lane":0,"distance":100});e=b.enemies[-1];var p=m.enemy_position(e)
	b.food=4
	check(not m.use_tool("bean_bomb",Vector2(-10,10)) and b.commands_left==2,"off board invalid")
	check(m.use_tool("grass_hedge",p) and e.control_until==80,"hedge effective for four seconds")
	var distance=e.distance;m.tick();check(e.distance==distance,"hedge prevents movement")
	check(m.use_tool("bean_bomb",p) and not m.use_tool("bean_bomb",p),"bomb once shared charges")
	m=fresh();b=m.state.battle;m.farm(0);m.place("deepseek",0);m.start_wave();b.spawn_cursor=m.wave_queue().size();m.combat.spawn({"enemy":"shell_slime","lane":0,"distance":m.path_length(0)-200});e=b.enemies[-1];e.crossed=true;e.cart_contact=true;e.push_at=b.tick;e.push_distance=48;distance=e.distance;m.tick();check(is_equal_approx(e.distance,distance-48) and e.crossed and e.cart_contact,"push skips movement and preserves marks")
	for form in m.rules.forms:
		m=fresh();m.state.battle.form=form.id;m.state.battle.upgrades=m.data.upgrades.map(func(u):return u.id)
		for actor in m.s5.companions:
			var d=m.stats(actor);check(d.get("damage",0)>=0 and d.get("block",0)<=3 and d.get("slow",0)<=.5 and d.interval_ticks>=1,"bounded combinations "+form.id+actor)
func living() -> void:
	var m=fresh();m.state.mode="garden";var c=m.state.camp;valid(m,"S5 garden")
	var remaining=c.remaining;c.crop=true;c.remaining=100;m.camp_tick(1);check(c.remaining==99,"visible real time")
	m.state.mode="main";m.camp_tick(1);check(c.remaining==99,"main freezes life");m.state.mode="pet";m.camp_tick(1);check(c.remaining==98,"pet same clock");m.camp_tick(1,false);check(c.remaining==97,"hidden companion continues life");m.camp_tick(3);check(c.remaining==97,"sleep gap has no catchup")
	for w in m.rules.wishes:
		check(m.camp_goals.select_wish(w.id),"select invite "+w.id)
		for material in w.materials:c.materials[material]=w.materials[material]
		m.camp_goals.deliver();c.care_in=0;c.sleep=false;c.activity={};m.camp_goals.animate("idle")
		if w.action in ["pet","feed"]:check(m.care(w.action),"care action "+w.id);m.camp_goals.end_pet()
		elif w.action=="water":c.crop=true;c.remaining=100;c.watered=false;check(m.water(),"wish water")
		elif w.action=="visitor":c.visitor=m.rules.visitors[0].id;check(m.camp_goals.visitor_interact("hello"),"wish visitor")
		elif w.action=="meal":c.meals.leaf_roll=1;check(m.camp_goals.feed_meal("leaf_roll"),"wish real meal")
		else:
			check(m.camp_goals.start_activity_legacy(w.action,true),"activity begins")
			for i in range(30):m.camp_tick(1)
		check(m.camp_goals.ready(),"wish ready "+w.id);check(m.camp_goals.claim() and not m.camp_goals.claim(),"wish claim once "+w.id);m.camp_goals.animate("idle")
	check(c.claimed.size()==24 and c.collections.size()==24,"all 24 wishes and collections")
	for actor in m.s5.companions:
		m.camp_goals.animate("idle")
		m.camp_goals.select_actor(actor)
		for r in m.s5.recipes:
			m.camp_goals.animate("idle");c.meals[r.id]=1;check(m.camp_goals.feed_meal(r.id),"taste "+actor+r.id)
	check(c.tastes.size()==32,"32 unique tastes")
	m.camp_goals.animate("idle")
	for r in m.s5.recipes:
		c.meals={"leaf_roll":0,"root_bun":0,"bean_cookie":0,"garden_plate":0}
		for material in r.materials:c.materials[material]=r.materials[material]
		check(m.camp_goals.begin_cooking(r.id),"select recipe")
		for i in range(3):check(m.camp_goals.stir(),"stir")
		check(m.camp_goals.cook() and not m.camp_goals.cook(),"cook atomic once")
		for material in r.materials:check(c.materials[material]==0,"exact ingredients")
	valid(m,"completed living")
func saves() -> void:
	var old=Old.new();old.start_mission();old.farm(0);old.place("bigmouth",0);old.start_wave();old.tick();var snapshot=old.state.battle.duplicate(true)
	var m=Model.new();m.state=m.migrate(old.state);check(m.state.battle==Model.normalize(snapshot) and m.state.schema_version==5,"actual S4 battle preserved exactly");valid(m,"migrated S4")
	m.state.mode="pet";m.camp_tick(1);m.state.mode="main";m.tick();check(m.state.battle.ruleset=="S4" and m.state.battle.tick==snapshot.tick+1,"frozen battle continues after pet")
	var store=Store.new();store.folder="user://s5_automated_save";check(store.save(m.state),"atomic disk save "+store.error);var loaded=store.load_state();check(loaded!=null and loaded.battle==Model.normalize(m.state.battle),"disk exact business frame")
	var future=m.state.duplicate(true);future.schema_version=6;check(not store.valid(future),"future schema rejected")
	m=fresh();var bad=m.state.duplicate(true);bad.battle.route.paths[0][0]=[100,100];check(not store.valid(bad),"forged geometry rejected")
func run() -> void:
	routes();battle_transactions();living();saves()
	var args=OS.get_cmdline_user_args();var report={"assertions":assertions,"failures":failures}
	if not args.is_empty():var f=FileAccess.open(args[0],FileAccess.WRITE);f.store_string(JSON.stringify(report,"\t"));f.close()
	print(JSON.stringify(report));quit(0 if failures.is_empty() else 1)
