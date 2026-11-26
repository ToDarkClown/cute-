extends SceneTree
const Model=preload("res://scripts/garden_guard/model.gd")
const Clock=preload("res://scripts/garden_guard/battle_clock.gd")
var assertions=0
var failures=[]
func check(ok: bool, message: String) -> void:
	assertions+=1
	if not ok:failures.append(message);push_error(message)
func _initialize() -> void:call_deferred("run")
func fresh(id: String = "L09") -> RefCounted:
	var m=Model.new()
	for l in m.data.levels:m.state.profile.cleared.append(l.id);m.unlock_clear(l.id)
	m.add_coins(66)
	for talent_id in ["roots","watch","orbit","paper"]:
		check(m.buy_tree_talent(talent_id),"fixture unlocks "+talent_id)
	m.start_mission(false,id);m.farm(0);return m
func closest_distance(m: RefCounted, lane: int, p: Vector2) -> float:
	var best=0.0;var distance=INF
	for x in range(int(m.path_length(lane))+1):
		var d=m.enemy_position({"lane":lane,"distance":x}).distance_squared_to(p)
		if d<distance:distance=d;best=x
	return best
func skills() -> void:
	for form in ["","deepseek_fan","deepseek_pool"]:
		var m=fresh();var b=m.state.battle;b.form=form;m.place("deepseek",0);m.start_wave();b.spawn_cursor=m.wave_queue().size()
		var q=m.road_nearest(m.pad_position(0));var distance=closest_distance(m,0,q)
		for i in range(5):m.combat.spawn({"enemy":"armadillo","lane":0,"distance":distance-i*4})
		m.tick()
		var targets=b.enemies.filter(func(e):return e.push_at==1)
		check(targets.size()==(0 if form=="deepseek_pool" else 5 if form=="deepseek_fan" else 3),"tidal targets "+form)
		if form=="deepseek_pool":check(b.zones.size()==1 and b.zones[0].until==60,"pool duration and owner")
		else:
			var positions=targets.map(func(e):return e.distance);m.tick()
			for i in range(targets.size()):check(is_equal_approx(targets[i].distance,maxf(0,positions[i]-(32 if form=="deepseek_fan" else 48))),"push effective next step, no move")
	for form in ["","claude_fold","claude_trap"]:
		var m=fresh();var b=m.state.battle;b.form=form;m.place("claude",0)
		var g: Dictionary=b.guardians[0]
		var p: Vector2=m.road_nearest(m.pad_position(0))
		m.start_wave()
		b.spawn_cursor=m.wave_queue().size()
		m.combat.spawn({"enemy":"armadillo","lane":0,"distance":m.path_length(0)*.85})
		check(m.enemy_position(b.enemies[0]).distance_to(m.pad_position(0))>m.stats("claude").radius,"distant enemy starts outside cast range")
		m.tick()
		check(b.seals.is_empty() and g.skill_in==0,"seal stays ready without an enemy in range")
		g.seal_point=[900,500]
		var distance: float=closest_distance(m,0,p)
		m.combat.spawn({"enemy":"armadillo","lane":0,"distance":distance-15.0})
		m.combat.spawn({"enemy":"armadillo","lane":0,"distance":distance})
		var e: Dictionary=b.enemies.back()
		m.tick()
		check(b.seals.is_empty() and g.skill_in==120,"seal triggers once and cooldown starts")
		check(g.shield==(0 if form=="claude_trap" else 7 if form=="claude_fold" else 5),"seal radius and shape shield "+form)
		check(e.s5_slows.size()==1 and e.s5_slows[0].slow==(.4 if form=="claude_trap" else .3),"shape slow "+form)
		var casts: Array=m.events.filter(func(event):return event.kind=="s5_seal")
		check(casts.size()==1 and Vector2(casts[0].position[0],casts[0].position[1]).is_equal_approx(m.enemy_position(e)),"seal picks the in-range enemy with the shortest time to the exit")
		var shield=g.shield;m.tick();check(g.shield==shield and b.seals.is_empty(),"no repeated seal trigger")
func objectives() -> void:
	var m=fresh("L06");var b=m.state.battle;m.place("longneck",0);b.wave=1;m.start_wave();b.spawn_cursor=m.wave_queue().size();var cart=b.goal.cart;m.combat.spawn({"enemy":"sprout_slime","lane":1,"distance":cart.distance});var e=b.enemies[0];m.tick();check(cart.hp==5 and e.cart_contact,"one body cart contact");m.tick();check(cart.hp==5,"contact never repeats")
	e.hp=0;m.tick();check(b.pending.size()==2 and b.pending[0].cart_contact and b.pending[1].cart_contact,"split children inherit exact contact mark")
	m=fresh("L09");b=m.state.battle;m.place("longneck",0);m.start_wave();b.spawn_cursor=m.wave_queue().size();b.goal.hp=[1,6];b.shield=1;m.combat.spawn({"enemy":"armadillo","lane":1,"distance":0});m.combat.spawn({"enemy":"slime","lane":0,"distance":m.path_length(0)});m.tick();check(b.goal.hp==[1,6] and b.shield==0,"one shared camp shield, no duplicate basket shield")
	m.combat.spawn({"enemy":"slime","lane":0,"distance":m.path_length(0)});m.tick();check(b.goal.hp[0]==0 and b.phase=="defeat","any zero basket fails immediately")
	m=fresh("L05");b=m.state.battle;m.place("longneck",0);b.wave=m.level().waves.size()-1;b.phase="battle";b.plots=[-1,-1];b.plot_crops=["daikon","daikon"];m.finish_wave()
	while b.phase=="reward":m.choose_upgrade(b.candidates[0],b.reward_queue[0].source)
	check(b.phase=="defeat" and b.goal.result=="failed_harvest","unprepared harvest cannot stall forever")
func clock_case(fps: int, speed: float) -> Dictionary:
	var m=fresh("L04");m.place("longneck",0);m.start_wave();var clock=Clock.new();var steps=[0]
	for frame in range(3000):
		clock.advance(1.0/fps,speed,func():
			if steps[0]>=300:return false
			m.tick();steps[0]+=1;return true)
		if steps[0]>=300:break
	return Model.normalize(m.state.battle)
func clocks() -> void:
	var expected=clock_case(60,1)
	for fps in [15,30,60]:
		for speed in [1.0,1.5,2.0,3.0]:check(clock_case(fps,speed)==expected,"same logic at FPS/speed "+str(fps)+"/"+str(speed))
func run() -> void:
	skills();objectives();clocks();var report={"assertions":assertions,"failures":failures};var args=OS.get_cmdline_user_args()
	if not args.is_empty():var f=FileAccess.open(args[0],FileAccess.WRITE);f.store_string(JSON.stringify(report,"\t"));f.close()
	print(JSON.stringify(report));quit(0 if failures.is_empty() else 1)
