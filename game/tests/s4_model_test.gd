extends SceneTree
const Model=preload("res://scripts/garden_guard/model.gd")
const Store=preload("res://scripts/garden_guard/save_store.gd")
const Old=preload("res://scripts/garden_guard/s3_frozen/model.gd")
const Clock=preload("res://scripts/garden_guard/battle_clock.gd")
var assertions=0
var failures=[]
var scenarios=[]
func check(ok: bool, message: String) -> void:
	assertions+=1
	if not ok:failures.append(message);push_error(message)
func valid(m: RefCounted, context: String) -> void:
	var store=Store.new();var result=store.valid(m.state);check(result,context+" "+store.error)
func all_progress(m: RefCounted) -> void:
	for l in m.data.levels:
		if not l.id in m.state.profile.cleared:m.state.profile.cleared.append(l.id)
		m.unlock_clear(l.id)
func fresh_battle(level_id: String = "L04") -> RefCounted:
	var m=Model.new();all_progress(m);m.start_mission(false,level_id);return m
func _initialize() -> void:call_deferred("run")

func talents_and_costs() -> void:
	var m=Model.new();check(m.state.profile.talent_owned.size()==3,"three free roots")
	check(not m.unlock_talent("rally"),"no point without first clear")
	all_progress(m);check(m.state.profile.talent_points==9,"nine points from first clears")
	m.grant_points();check(m.state.profile.talent_points==9,"points not duplicated")
	for t in m.rules.talents:
		if t.cost>0:check(m.unlock_talent(t.id),"unlock "+t.id)
	check(m.state.profile.talent_points==0,"nine point total cost")
	check(m.equip_talent("first_shield") and m.equip_talent("extra_command") and not m.equip_talent("refund"),"two equipment limit")
	m.start_mission();check(m.state.battle.commands_left==3,"extra shared command charge")
	m.farm(0);m.place("bigmouth",0);m.start_wave();check(m.state.battle.guardians[0].shield==4,"opening shield")
	check(not m.equip_talent("first_harvest"),"equipment locks after start")
	var snapshot=m.state.battle.talents.duplicate();m.respec_talents();check(m.state.profile.talent_points==9 and m.state.battle.talents==snapshot,"respec preserves battle snapshot")
	valid(m,"respec midbattle")
	for form in m.rules.forms:
		m=fresh_battle();m.state.battle.form=form.id;m.state.battle.upgrades=m.data.upgrades.map(func(u):return u.id)
		for g in m.data.guardians:
			var d=m.stats(g.id);check(d.get("damage",0)>=0 and d.get("block",0)<=2 and d.get("slow",0)<=.5 and d.interval_ticks>=1,"bounded stats "+form.id+g.id)
	m=fresh_battle();m.state.battle.talents=["discount","refund"];m.state.battle.food=10
	check(m.equip_facility(0,"pod_trap") and m.state.battle.food==8,"discount reserves actual two")
	check(m.equip_facility(0,"") and m.state.battle.food==10,"cancel returns actual cost")
	check(m.equip_facility(0,"pod_trap") and m.equip_facility(0,"root_trap") and m.state.battle.food==9,"swap atomically recalculates")
	m.place("longneck",0);m.start_wave();check(m.state.battle.talent_used.discount,"discount locks on first combat")
	m.state.battle.phase="battle";m.finish_wave();check(m.state.battle.food==6,"unused facility refunds one after successful wave")
	valid(m,"discount after wave")
	m=fresh_battle();m.state.battle.talents=["first_harvest","early_sprout"];var food=m.state.battle.food;m.farm(0);check(m.state.battle.food==food+6,"first mature radish counts first harvest")
	m.farm(0,false,"leafy");check(m.mature(0),"early leafy matures immediately");m.farm(0);m.farm(0,false,"leafy");check(not m.mature(0),"early sprout only once")
	m.state.battle.phase="battle";m.finish_wave();var candidates=m.state.battle.candidates.duplicate();var save=m.migrate(m.state);check(save.battle.candidates==candidates,"candidate persistence")
	var source=m.state.battle.reward_queue[0].source;check(m.choose_upgrade(candidates[0],source) and not m.choose_upgrade(candidates[0],source),"reward source idempotence")

func enemies_and_commands() -> void:
	var m=fresh_battle();var b=m.state.battle;m.state.battle.food=30;m.place("longneck",0);m.start_wave();b.spawn_cursor=m.wave_queue().size()
	m.combat.spawn({"enemy":"sprout_slime","lane":0});var parent=b.enemies[0];parent.hp=0;parent.crossed=true;m.tick()
	check(b.pending.size()==2 and b.phase=="battle","split waits one frame and prevents victory")
	valid(m,"split pending save")
	m.tick();check(b.pending.is_empty() and b.enemies.size()==2,"two children next step")
	for e in b.enemies:check(e.actor=="slimelet" and e.max_hp==int(ceil(6*b.hp_multiplier)) and e.hp<=e.max_hp and e.crossed,"child multiplier once and crossing inherited")
	check(not m.command("radish_aid",b.guardians[0].id) and b.commands_left==2,"full health no charge")
	b.guardians[0].hp-=2;check(m.command("radish_aid",b.guardians[0].id) and b.commands_left==1,"aid consumes shared charge once")
	check(m.command("whistle_focus",b.enemies[0].id) and b.commands_left==0,"focus shares charges")
	check(not m.command("whistle_focus",b.enemies[0].id),"no replenishment by repeated action")
	var copy=m.migrate(m.state);check(copy.battle.commands_left==0 and copy.battle.focus_id==b.focus_id,"command save persistence")
	m=fresh_battle();b=m.state.battle;m.state.battle.food=30;m.place("longneck",0);m.start_wave();b.spawn_cursor=m.wave_queue().size()
	m.combat.spawn({"enemy":"herb_snail","lane":0});m.combat.spawn({"enemy":"herb_snail","lane":0});m.combat.spawn({"enemy":"slime","lane":0});m.combat.spawn({"enemy":"armadillo","lane":0})
	for e in b.enemies:e.hp-=3;e.heal_in=0
	m.tick();check(b.enemies[0].hp==b.enemies[0].max_hp-3 and b.enemies[1].hp==b.enemies[1].max_hp-3,"snails do not heal themselves or each other")
	check(b.report.snail_heal==6,"effective snail healing excludes excess")
	m=fresh_battle();b=m.state.battle;m.place("bigmouth",0);m.start_wave();b.spawn_cursor=m.wave_queue().size()
	m.combat.spawn({"enemy":"burrow_mole","lane":1,"distance":m.path_length(1)*.35});var mole=b.enemies[0]
	m.tick();check(mole.burrow_state=="warning" and m.targetable(mole),"mole visible warning")
	for i in range(19):m.tick()
	check(mole.burrow_state=="underground" and not m.targetable(mole),"mole 20 tick warning")
	check(not m.command("whistle_focus",mole.id) and b.commands_left==2,"underground cannot focus")
	var underground_ticks=0
	while mole.burrow_state=="underground" and underground_ticks<500:m.tick();underground_ticks+=1
	check(mole.burrow_state=="emerging" and m.targetable(mole),"mole targetable at emerge start")
	for i in range(20):m.tick()
	check(mole.burrow_done and mole.burrow_state=="ground","only one burrow lifetime")
	valid(m,"mole lifecycle")

func camp_lifecycle() -> void:
	var m=fresh_battle();m.state.mode="desktop";var c=m.state.camp;var g=m.camp_goals
	check(not c.auto_care and c.materials=={"leaf":0,"root":0,"bean":0},"new camp defaults")
	m.camp_farm("leafy");var remaining=c.remaining;m.camp_tick(1,false);m.camp_tick(3,true);check(c.remaining==remaining,"hidden and long frames do not grow")
	m.state.mode="main";m.camp_tick(1,true);check(c.remaining==remaining,"main does not grow camp")
	m.state.mode="desktop"
	for w in m.rules.wishes:
		if c.crop:
			while c.remaining>0:m.camp_tick(1,true)
			g.farm(c.crop_id,true)
		check(g.select_wish(w.id),"select wish "+w.id)
		for material in w.materials:
			var crop_id={"leaf":"leafy","root":"daikon","bean":"edamame"}[material]
			while g.need(material)>0:
				m.camp_farm(crop_id);m.water()
				while c.remaining>0:m.camp_tick(1,true)
				m.camp_farm(crop_id)
		if w.action in ["pet","feed"]:
			while c.care_in>0:m.camp_tick(1,true)
			check(m.care(w.action),"wish interaction "+w.id)
		elif w.action=="visitor":
			while c.visitor.is_empty():m.camp_tick(1,true)
			check(g.visitor_interact("hello"),"wish visitor "+w.id)
		elif w.action=="water" and not g.progress(w.id).action:m.camp_farm("daikon");m.water()
		check(g.ready(),"wish ready "+w.id);check(g.claim() and not g.claim(),"wish claimed exactly once "+w.id);valid(m,"wish save "+w.id)
	check(c.collections.size()==18 and c.claimed.size()==18 and m.state.profile.decor.size()==14,"all 18 collections and 14 decor")
	for actor in m.rules.camp.companions:check(c.friendship[actor]==3,"three friendship tiers "+actor)
	for v in m.rules.visitors:
		c.visitor=v.id;c.materials[v.gift_material]=1;check(g.visitor_interact("gift"),"gift visitor "+v.id)
	check(c.visitor_seen.size()==6 and c.visitor_gifted.size()==6,"six visitor records and letters")
	c.materials={"leaf":3,"root":3,"bean":3};m.state.profile.supply=3
	if c.crop:
		while c.remaining>0:m.camp_tick(1,true)
		g.farm(c.crop_id,true)
	m.camp_farm("daikon");c.remaining=0;var cycle=c.cycle;g.farm("daikon");check(c.crop,"full inventory retains mature crop")
	g.farm("daikon",true);check(not c.crop and c.cycle==cycle and c.materials.root==3,"explicit gift clears without fake rewards")
	c.auto_care=true;c.auto_mode="fixed";c.auto_seed="daikon";m.camp_tick(1,true);check(not c.crop,"automation rests when material full")
	c.materials.root=0;m.camp_tick(1,true);check(c.crop,"automation plants only when enabled")
	m.camp_tick(1,true);check(c.watered,"automation waters once")
	while c.remaining>0:m.camp_tick(1,true)
	check(c.materials.root>=1,"automation actually harvests")
	valid(m,"full camp save")

func saves_and_legacy() -> void:
	var old=Old.new();old.start_mission();old.farm(0);old.place("bigmouth",0);old.place("bigmouth",1);old.place("healer",2);old.start_wave()
	for i in range(100):old.tick()
	var m=Model.new();m.state=m.migrate(old.state);check(Model.normalize(m.state.battle)==Model.normalize(old.state.battle),"S3 active snapshot unchanged")
	for i in range(100):old.tick();m.tick()
	check(Model.normalize(m.state.battle)==Model.normalize(old.state.battle),"frozen S3 identical future logic frames")
	check(m.state.camp.materials.root==0 and not m.state.camp.auto_care and m.state.settings.main_speed_index==0,"migration no imaginary rewards or autoplay")
	valid(m,"legacy S3 active save")
	var store=Store.new();store.folder="user://s4_test_save";DirAccess.make_dir_recursive_absolute(store.folder)
	var f=FileAccess.open(store.folder+"/save.json",FileAccess.WRITE);f.store_string(JSON.stringify(old.state));f.close()
	check(store.save(m.state),"S4 write from S3 actual file "+store.error)
	check(FileAccess.file_exists(store.folder+"/save.s3-original.json"),"S3 original preserved")
	check(Model.normalize(store.load_state())==Model.normalize(m.state),"S4 disk round trip")
	check(store.save(m.state),"backup roundtrip")
	f=FileAccess.open(store.folder+"/save.json",FileAccess.WRITE);f.store_string("broken");f.close();check(store.load_state()!=null and not store.error.is_empty(),"damaged main recovers backup")
	f=FileAccess.open(store.folder+"/save.json",FileAccess.WRITE);f.store_string('{"schema_version":5}');f.close();check(store.load_state()==null and store.blocked and not store.save(m.state),"schema5 refuses overwrite")
	var fresh=fresh_battle();fresh.save_preset(0);fresh.state.battle.food=20;fresh.place("bigmouth",0);fresh.place("longneck",1);fresh.save_preset(0);var before=fresh.state.battle.food
	check(fresh.apply_preset(0) and fresh.state.battle.food==before,"preset no free units or loss")
	fresh.state.profile.presets[0].map_id="M03";var original=fresh.state.battle.duplicate(true);check(not fresh.apply_preset(0) and fresh.state.battle==original,"cross map transaction untouched")

func clocks() -> void:
	var reference={}
	for fps in [15,30,60]:
		for multiplier in [1.0,1.5,2.0,3.0]:
			var clock=Clock.new();var count=[0]
			for frame in range(fps*10):clock.advance(1.0/fps,multiplier,func():count[0]+=1;return true)
			check(abs(count[0]-int(200*multiplier))<=1,"20Hz clock %dFPS/%s" % [fps,str(multiplier)])
			var before=count[0];clock.advance(2.1,multiplier,func():count[0]+=1;return true);check(count[0]==before and clock.interrupted,"long real frame pauses "+str(multiplier))
			var model=fresh_battle();model.farm(0);model.place("bigmouth",0);model.place("healer",1);model.place("longneck",2);model.start_wave();clock.reset()
			while model.state.battle.tick<300:
				clock.advance(1.0/fps,multiplier,func():
					if model.state.battle.tick>=300:return false
					if model.state.battle.tick==100 and not model.state.battle.enemies.is_empty():model.command("whistle_focus",model.state.battle.enemies[0].id)
					model.tick();return true)
			if reference.is_empty():reference=Model.normalize(model.state.battle)
			check(reference==Model.normalize(model.state.battle),"identical model at tick300 across FPS/speed and scheduled command")
	var clock=Clock.new();var count=[0];clock.advance(.5,3,func():count[0]+=1;return true)
	check(count[0]==12 and clock.accumulator>.85 and not clock.interrupted,"render tick cap retains debt without false pause")
	for i in range(10):clock.advance(0,3,func():count[0]+=1;return true)
	check(count[0]>=29,"debt eventually processed without dropped business frames")

func combinations() -> void:
	var template=fresh_battle();var talents=template.rules.talents.map(func(t):return t.id)
	for i in range(talents.size()):
		for j in range(i+1,talents.size()):
			for form in template.rules.forms:
				var m=fresh_battle("L06");m.state.battle.food=100;m.state.battle.form=form.id;m.state.battle.talents=[talents[i],talents[j]];m.state.battle.upgrades=m.data.upgrades.map(func(u):return u.id)
				var actors=["bigmouth","healer","longneck","mushroom","bell"]
				for pad_id in range(5):m.place(actors[pad_id],pad_id)
				m.equip_facility(0,"pod_trap");m.equip_facility(1,"root_trap");m.start_wave()
				for tick_id in range(90):m.tick()
				valid(m,"66 talent pairs ×6 forms combat "+form.id)
				for g in m.state.battle.guardians:check(g.shield>=0 and g.shield<=6 and g.hp>=0,"bounded shield and HP in combined combat")

func run() -> void:
	talents_and_costs();enemies_and_commands();camp_lifecycle();saves_and_legacy();clocks();combinations()
	var args=OS.get_cmdline_user_args();var report={"assertions":assertions,"failures":failures}
	if args.size()>0:
		var file=FileAccess.open(args[0],FileAccess.WRITE);file.store_string(JSON.stringify(report,"\t"));file.close()
	print(JSON.stringify(report));quit(0 if failures.is_empty() else 1)
