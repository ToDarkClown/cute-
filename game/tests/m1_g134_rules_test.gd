extends SceneTree
## Independent M1 G134 rule/strategy fixture. Full sessions use only ordinary player transactions.
const R2=preload("res://tests/rework_trial_session.gd")
const Growth=preload("res://scripts/garden_guard/s7_growth_profiles.gd")
const Grain=preload("res://scripts/garden_guard/s7_grain_pads.gd")
var mode:=""
var saved_profile:Dictionary={}
var checks:=0
var failures:Array=[]
var notes:Dictionary={}
var seed_input:=13402
func _initialize():call_deferred("run")
func ck(condition:bool,label:String):
	checks+=1
	if not condition:
		failures.append(label)
		printerr("M1 assertion: ",label)
func point(c:int)->Vector2:return Vector2(60+56*(c%15),88+56*floori(c/15.0))
func world_to_cell(p:Vector2)->int:
	var x:=floori((p.x-32.)/56.)
	var y:=floori((p.y-60.)/56.)
	return 15*y+x if x in range(15) and y in range(8) else -1
func new_model():
	var m=R2.new() if mode=="" else load("res://tests/m1_g134_session.gd").new()
	if m==null:return null
	if mode!="":
		m.m1_mode=mode
		m.m2_enabled="--m2" in OS.get_cmdline_user_args()
	if not m.enable_trial_session():return null
	if saved_profile.is_empty():
		var prior:Array=m.campaign.predecessors("G134")
		for key in prior:
			m.state.profile.cleared.append(key);m.unlock_clear(key)
		Growth.install(m,"C",prior.size())
		saved_profile=m.state.profile.duplicate(true)
	else:m.state.profile=saved_profile.duplicate(true)
	if not m.start_mission(false,"G134") or not m.active():return null
	m.state.settings.tutorial=false
	return m
func prepare(m):
	var b=m.state.battle
	for i in b.plots.size():
		if m.mature(i):m.farm(i)
		if b.plots[i]<0:m.farm(i,false,"leafy" if m.battle_crop_open("leafy") else "daikon")
func nearest(m,actor:String,p:Vector2)->int:
	var best:=-1;var dist:=INF
	for i in m.map_data().pads.size():
		if m.placement_error(actor,i)!="":continue
		var d:float=p.distance_squared_to(m.pad_position(i))
		if d<dist:
			best=i;dist=d
	return best
func admit(m,actor:String,p:Vector2)->int:
	var i:=nearest(m,actor,p)
	if i<0 or not m.place(actor,i):return -1
	return int(m.state.battle.guardians.back().id)
func rules(m):
	var b=m.state.battle;var l:Dictionary=m.m1_layout();var static_pads:Array=l.pad_to_cell.duplicate()
	var counts:Dictionary={};var can:Array=[];var occupied_pad_ids:Dictionary={}
	ck(l.boxes.size()==3 and l.seals.size()>0,"predeclared 3 boxes and at least one seal")
	for c in range(120):
		var p:=point(c)
		ck(m.m1_cell_at(p)==c and m.m1_cell_at(p-Vector2(28,28))==c and m.m1_cell_at(p+Vector2(27.95,27.95))==c,"half-open 3 samples cell "+str(c))
		var st:String=m.m1_cell_state(c)
		counts[st]=1+int(counts.get(st,0))
		var pad:int=m.m1_pad_at(p)
		if st=="free":
			can.append(c)
			ck(pad>=0 and m.pad_position(pad)==p and l.pad_to_cell[pad]==c and l.cell_to_pad[c]==pad,"free-cell round trip "+str(c))
			ck(m.placement_error("bigmouth",pad).is_empty(),"free grass permits off-recommendation "+str(c))
		elif st in ["road","goal","prop"]:
			ck(not l.cell_to_pad.has(c),"permanent cell not a candidate "+str(c))
		elif st in ["sealed","treasure"]:
			ck(l.cell_to_pad.has(c) and not m.placement_error("bigmouth",l.cell_to_pad[c]).is_empty(),"temporarily blocked pad remains indexed "+str(c))
		else:ck(false,"unexpected status "+st+" cell "+str(c))
	for c in l.pad_to_cell:
		var pad:int=l.cell_to_pad[c]
		ck(not occupied_pad_ids.has(pad),"no dual mapping "+str(c));occupied_pad_ids[pad]=true
	for p in [Vector2(31.99,60),Vector2(32,59.99),Vector2(872,90),Vector2(42,508),Vector2(-1,-1)]:
		ck(m.m1_cell_at(p)==-1,"outside without snapping "+str(p))
	ck(can.size()>m.team_cap() and int(counts.get("prop",0))>0 and int(counts.get("treasure",0))==3,"broad free field and real footprints")
	notes.layout={"revision":l.revision,"counts":counts,"pad_count":l.pad_to_cell.size(),"boxes":l.boxes,"seals":l.seals,"props":l.props,"stable_pad_to_cell":l.pad_to_cell,"goals":l.permanent}
	var recs:Dictionary={}
	for actor in ["bigmouth","healer","longneck","mushroom","bell","fog","deepseek","claude"]:
		var list:Array=m.m1_recommend(actor)
		for row in list:ck(row.cell_id in can and not str(row.reason).is_empty(),"recommendations free + reason "+actor)
		recs[actor]=list
	notes.recommendations=recs
	var sealed_cell:int=l.seals[0];var sp:int=l.cell_to_pad[sealed_cell]
	var before:int=b.food;b.food=1 # explicit boundary fixtures, never used for the game comparisons
	ck(Grain.buy(m,sp)!="" and b.food==1 and m.m1_cell_state(sealed_cell)=="sealed","one food can't remove seal")
	b.food=before
	m.economy_persist=func()->bool:return false
	var w_before=m.state.profile.get("coins",null)
	ck(Grain.buy(m,sp)!="" and m.state.battle.food==before and m.m1_cell_state(sealed_cell)=="sealed","failed write retains food and seal")
	m.economy_persist=Callable();b=m.state.battle
	ck(Grain.buy(m,sp)=="" and b.food==before-2 and m.m1_cell_state(sealed_cell)=="free","one seal transaction exactly two")
	ck(Grain.buy(m,sp)!="" and b.food==before-2 and m.state.profile.get("coins",null)==w_before,"duplicate seal transaction does not spend")
	var square:Array=[]
	for c in can:
		if c%15>12 or c>=90:continue
		var q:Array=[c,c+1,c+2,c+15,c+16,c+17,c+30,c+31,c+32]
		if q.all(func(k):return k in can):square=q;break
	if square.is_empty(): # not every map promises a free 3x3; assert contiguous 2x2 and use other free spots for cap
		for c in can:
			if c%15>=14 or c>=105:continue
			var q:Array=[c,c+1,c+15,c+16]
			if q.all(func(k):return k in can):square=q;break
	ck(square.size()>=4,"at least one accessible adjoining 2x2")
	notes.dense=square.duplicate()
	if square.is_empty():return
	b.food=200 # dense/cap boundary only
	var ids:Array=[]
	for candidate in square+can:
		if ids.size()>=m.team_cap():break
		var ap:int=l.cell_to_pad[candidate]
		if m.m1_cell_state(candidate)!="free":continue
		var gtype:String="bigmouth" if ids.size()!=1 else "mushroom"
		ck(m.place(gtype,ap),"place adjacent or cap-fill "+str(candidate))
		if not b.guardians.is_empty():ids.append(b.guardians.back().id)
	ck(ids.size()==9 and b.guardians.size()==m.team_cap(),"cap remains nine")
	if ids.size()<2:return
	var first=m.unit(ids[0]);var second=m.unit(ids[1]);var fp:int=first.pad;var tp:int=second.pad;var hp:int=first.hp;var cd:int=first.cooldown
	var before_team:Array=b.guardians.duplicate(true);var before_food:int=b.food
	var before_progress:Dictionary=m.trained.duplicate(true)
	if m.m2_enabled:
		ck(not m.placement_error(first.actor,tp,first.id).is_empty() and not m.swap_guardian(first.id,tp),"M2 occupied adjacent exchange refused by both model entry points")
		ck(before_team==b.guardians and before_food==b.food and before_progress==m.trained,"denied exchange leaves every unit and grain unchanged")
	else:
		ck(m.swap_guardian(first.id,tp) and first.pad==tp and second.pad==fp and first.hp==hp and first.cooldown==cd,"legacy occupied adjacent swap at full cap")
	var spare:int=-1
	for candidate in can:
		if m.m1_cell_state(candidate)=="free":spare=l.cell_to_pad[candidate];break
	ck(spare>=0 and not m.place("bigmouth",spare),"ten guardians forbidden")
	if spare>=0:
		if m.m2_enabled:
			ck(not m.placement_error(first.actor,spare,first.id).is_empty() and not m.swap_guardian(first.id,spare),"M2 free cell cannot take an already recruited partner")
			ck(before_team==b.guardians and before_food==b.food and before_progress==m.trained and m.m1_cell_state(l.pad_to_cell[spare])=="free","denied relocation leaves original feet and legal new recruit cell")
			ck(m.m1_recommend(first.actor,first.id).is_empty(),"M2 offers no movement candidates at cap")
		else:
			ck(m.swap_guardian(first.id,spare) and m.m1_cell_state(l.pad_to_cell[tp])=="free","legacy moving from occupied releases prior cell")
	var fallen=m.unit(ids[1]);var fallen_pid:int=fallen.pad;fallen.hp=0;var count:int=b.guardians.size()
	ck(m.place("bigmouth",fallen_pid) and m.unit(ids[1]).is_empty() and b.guardians.size()==count,"fallen replaced, no extra slot")
	var g=b.guardians.back();var food:int=b.food;var refund:int=m.recall_refund(g);var last:int=g.pad
	ck(m.recall(g.id) and b.food==food+refund and m.m1_cell_state(l.pad_to_cell[last])=="free","recall exactly native refund releases one cell")
	ck(l.pad_to_cell==static_pads,"indices stable throughout unlock and move")
func hunt_edges(m):
	var b=m.state.battle;var l:Dictionary=m.m1_layout();var c:int=l.boxes.box;var pos:Vector2=m.points.box;var agent:=admit(m,"bigmouth",pos)
	ck(agent>=0 and m.covers(m.unit(agent),"box"),"first treasure reachable by free contact")
	if agent<0:return
	ck(m.start_wave(),"hunt boundary real start")
	var g=m.unit(agent);var before:int=m.left.box;var orig:Dictionary=l.cell_to_pad.duplicate()
	for i in range(before-1):m.chip("box",g,"fixture",pos)
	ck(m.left.box==1 and m.m1_cell_state(c)=="treasure","partly damaged treasure still blocks")
	m.chip("box",g,"fixture",pos);m.chip("box",g,"fixture",pos)
	ck(m.left.box==0 and m.m1_cell_state(c)=="free" and l.cell_to_pad==orig,"same-tick duplicate chip clamps and releases one cell")
	ck(not m.place("bigmouth",l.cell_to_pad[c]),"newly open box cannot deploy in battle")
	var sp:int=l.cell_to_pad[l.seals[0]];var f:int=b.food
	ck(Grain.buy(m,sp)!="" and b.food==f,"combat cannot buy seal")
	# Force terminal pressure via natural path movement rather than faking a reward or retry callback.
	var ticks:=0
	while b.phase=="battle" and ticks<6200:
		m.tick();ticks+=1
	notes.hunt_boundary={"wave_end":b.phase,"ticks":ticks,"box_hp":m.left.box}
	if b.phase=="reward":
		for _k in 8:
			if b.phase!="reward":break
			m.decline_balance_reward(b.reward_queue[0].source)
	if b.phase=="prep":
		var pad:int=l.cell_to_pad[c]
		if m.m2_enabled:
			var present_team:Array=b.guardians.duplicate(true);var grain:int=b.food
			if not m.unit(agent).is_empty():ck(not m.swap_guardian(agent,pad) and b.guardians==present_team and b.food==grain,"M2 released box does not waive fixed feet")
			ck(m.place("bigmouth",pad) and b.guardians.back().pad==pad,"M2 completed wave box tile actually usable for a new recruit next prep")
		else:
			ck(m.swap_guardian(agent,pad) if not m.unit(agent).is_empty() else m.place("bigmouth",pad),"legacy completed wave box tile actually usable next prep")
	if b.phase=="defeat":
		ck(m.retry_wave() and m.left.box==before and m.m1_cell_state(c)=="treasure","failed wave restores unbroken box and occupancy")
	ck(m.restart_campaign() and m.left.box==before and m.m1_cell_state(c)=="treasure","whole mission restart restores treasure footprint")
func pick_offer(m,preference:String)->Array:
	var picks:Array=[]
	for j in 8:
		var b=m.state.battle
		if b.phase!="reward":break
		var options:Array=m.current_route_options();var source:String=b.reward_queue[0].source;var choice:=""
		for actor in [preference,"bigmouth","longneck","healer"]:
			for id in options:
				if m.route_info(id).actor==actor:choice=id;break
			if choice!="":break
		if choice=="":
			for id in ["field_rations","repair","herbs"]:
				if id in b.candidates:choice=id;break
		if choice=="" and not b.candidates.is_empty():choice=b.candidates[0]
		var ok:bool=m.choose_upgrade(choice,source) if choice!="" else m.decline_balance_reward(source)
		ck(ok,"one real choice "+source)
		if not ok:break
		picks.append([source,choice,options.duplicate()])
	return picks
func strategy(style:String,hunt:String):
	var m=new_model();var b=m.state.battle;var turns:Array=[];var opened:Array=[];var first_release_wave:=-1
	var positions:Array
	match style:
		"front":positions=[Vector2i(3,2),Vector2i(5,2),Vector2i(4,4),Vector2i(4,5),Vector2i(7,5),Vector2i(10,4)]
		"split":positions=[Vector2i(7,5),Vector2i(7,4),Vector2i(7,3),Vector2i(5,2),Vector2i(9,5),Vector2i(12,4)]
		"tail_hay":positions=[Vector2i(12,4),Vector2i(10,6),Vector2i(11,4),Vector2i(12,2),Vector2i(11,3),Vector2i(13,4)]
		_:positions=[Vector2i(12,4),Vector2i(12,3),Vector2i(11,4),Vector2i(12,2),Vector2i(11,3),Vector2i(13,4)]
	var baseline_coins=m.state.profile.get("coins",null)
	for wi in m.level().waves.size():
		if b.phase=="goal":m.complete_goal()
		if b.phase!="prep":break
		prepare(m)
		var max_recruit:int=3+maxi(0,wi-1)
		var order:Array=["bigmouth","mushroom","healer","longneck","mushroom","bigmouth","longneck","healer","mushroom"]
		var full:int=b.guardians.filter(func(g):return g.hp>0).size()
		var row:Dictionary={"wave":wi+1,"before":b.food,"queue":m.level().waves[wi].spawns.size(),"placed":[]}
		for n in range(full,mini(max_recruit,9)):
			var a:String=order[n];var cell:Vector2i=positions[n%positions.size()]
			var placed:=admit(m,a,point(cell.y*15+cell.x))
			if placed<0:continue
			row.placed.append([a,world_to_cell(m.pad_position(m.unit(placed).pad))])
		var trained_id=-1
		if wi>=1 and b.food>=4:
			for g in b.guardians:
				if g.hp>0 and m.eligible(g) and m.train(m.quote(g.id)):
					trained_id=g.id;break
		row.evolved=trained_id
		var opened_move=false
		if mode!="" and hunt!="none" and wi>=1 and m.left.box==0 and wi==first_release_wave:
			var to:int=m.m1_layout().cell_to_pad[m.m1_layout().boxes.box]
			for g in b.guardians:
				if g.actor=="healer" and g.hp>0:
					if m.m2_enabled:
						var original:int=g.pad;var grain:int=b.food;var tier:int=m.tier(g.id)
						opened_move=m.swap_guardian(g.id,to)
						ck(not opened_move and g.pad==original and b.food==grain and m.tier(g.id)==tier,"M2 natural chest clearance keeps healer at original feet")
					else:opened_move=m.swap_guardian(g.id,to)
					break
		row.moved_healer_to_open_box=opened_move
		row.roster=b.guardians.map(func(g):return [g.id,g.actor,world_to_cell(m.pad_position(g.pad)),m.tier(g.id),g.hp])
		ck(m.start_wave(),"combat start "+style+" wave "+str(wi+1))
		if b.phase!="battle":break
		var ticks:=0;var issued=0;var pressure_max=0
		while b.phase=="battle" and ticks<6500:
			if hunt!="none" and m.order=="" and ticks%30==0:
				for k in (["box","hay","vault"] if hunt=="all" else ["box"]):
					if m.left.get(k,0)>0 and m.command_box(b.id,b.wave,k):issued+=1;break
			m.events.clear();m.tick();ticks+=1
			if first_release_wave<0 and m.left.box<=0:first_release_wave=wi+1
			pressure_max=maxi(pressure_max,b.enemies.size())
		ck(ticks<6500,"wave terminates")
		row.ticks=ticks;row.peak=pressure_max;row.orders=issued;row.picks=pick_offer(m,"mushroom");row.boxes=m.left.duplicate()
		if b.phase=="goal":m.complete_goal()
		row.hp=b.hp;row.phase=b.phase;row.food=b.food;turns.append(row)
	ck(b.phase in ["victory","defeat"],"real final state "+style)
	m.settle_trial();var coins:int=m.paid;m.settle_trial()
	ck(m.paid==coins and (b.phase=="victory" or coins==0),"idempotent victory reward and no defeat reward")
	# If a real winning attempt claimed a box: replay body/hp must return, receipt must not.
	if mode!="" and coins>0 and m.left.box==0:
		var prior=m.claimed.duplicate();var won_hp=b.hp;var last_phase=b.phase
		ck(m.restart_campaign() and m.left.box==m.LIFE.box and m.m1_cell_state(m.m1_layout().boxes.box)=="treasure","claimed box still an obstacle on replay")
		ck(prior==m.claimed,"replay keeps same logical receipts")
		return {"style":style,"hunt":hunt,"phase":last_phase,"warehouse":won_hp,"coins":coins,"first_box_wave":first_release_wave,"waves":turns,"replay":true}
	return {"style":style,"hunt":hunt,"phase":b.phase,"warehouse":b.hp,"coins":coins,"first_box_wave":first_release_wave,"waves":turns,"replay":false}
func run():
	var args=OS.get_cmdline_user_args()
	if args.size()<2 or not "--test-user" in args or not "--preview" in args or not "--rework" in args:quit(2);return
	for arg in args:
		if arg.begins_with("--m1="):mode=arg.trim_prefix("--m1=")
		if arg.begins_with("--seed="):seed_input=int(arg.trim_prefix("--seed="))
	if mode not in ["","original-road","new-road"]:quit(2);return
	var m=new_model()
	ck(m!=null,"create isolated C-profile R2 model with selected layout")
	if m!=null:
		var config=m.level()
		notes.seed=m.state.battle.seed;notes.input_seed=seed_input;notes.food=m.state.battle.food;notes.paths=m.map_data().paths.duplicate(true)
		notes.waves=config.waves.map(func(w):return w.spawns.map(func(e):return [e.enemy,e.lane,e.at_tick]))
		notes.cap=m.team_cap();notes.pads=m.map_data().pads.size();notes.fixed=not m.has_method("m1_layout")
		ck(notes.cap==9 and notes.waves.size()==6,"same G134 cap and six R2 waves")
		if mode!="":
			rules(m);hunt_edges(new_model())
			if m.m2_enabled:preload("res://tests/m2_g134_advice_checks.gd").run(new_model(),ck,notes)
		else:ck(notes.pads==10 and notes.fixed,"unchanged ten fixed R2 pads")
		notes.arms=[]
		for arm in [["front","near"],["split","none"],["tail","all"]]:
			notes.arms.append(strategy(arm[0],arm[1]))
	var f=FileAccess.open(args[0],FileAccess.WRITE)
	f.store_string(JSON.stringify({"complete":true,"failures":failures,"checks":checks,"mode":mode,"notes":notes,"methods":"G134 real combat ticks, native recruit/plant/upgrade/optional treasure. Only named boundary fixtures assign food, chip or fallen guard; no grants in strategy arms."},"\t"));f.close()
	print("M1 ",mode," checks=",checks," failed=",failures.size());quit(0 if failures.is_empty() else 1)
