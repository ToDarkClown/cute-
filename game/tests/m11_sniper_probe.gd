extends "res://tests/m8_attack_probe.gd"
## Diagnostic controlled real native resolver with real paid troops. Geometry,
## funds, HP and clock are fixtures, not normal-grain or human-play results.
const Sniper=preload("res://tests/m11_sniper.gd")
const Ember=preload("res://scripts/garden_guard/s7_chestnut_slinger.gd")

func bench_snipe(stage:int,twin:bool=false)->Dictionary:
	var m=LaneBench.new()
	if not m.enable_trial_session() or not m.configure_m67(candidate,InputM.effective) or not m.apply_progress() or not m.start_mission(false,"G125"):
		check(false,"signed G125 load");return {}
	check(m.m11_active()==("--m11" in OS.get_cmdline_user_args()),"signed mode matches flag")
	m.state.settings.tutorial=false
	var b:Dictionary=m.state.battle
	b.food=100
	var members:Array=[]
	for n:int in (2 if twin else 1):
		var placed:=false
		for i:int in m.m1_layout().pad_to_cell.size():
			if not m.placement_error("longneck",i).is_empty() or not m.place("longneck",i):continue
			var g:Dictionary=b.guardians.back()
			m.coordinates[i]=Vector2(346+n*16,8)
			members.append(g);placed=true;break
		if not placed:check(false,"legal longneck seat");return {}
	m.chosen_routes["longneck"]="longneck_snipe"
	var before:int=b.food
	for g:Dictionary in members:
		for n:int in stage:
			var quote:Array=m.quote(g.id)
			check(m.train(quote) and not m.train(quote),"one native ticket per instance")
		check(m.tier(g.id)==stage,"independent paid tier")
	check(before-b.food==stage*4*members.size(),"exact 4+4 food")
	if not m.start_wave():check(false,"native start wave");return {}
	m.combat.rebuild_values()
	for g:Dictionary in members:g.cooldown=0;g.skill_in=0;g.attack_count=0
	return {"m":m,"b":b,"c":m.combat,"g":members[0],"u":members}

func make(f:Dictionary,who:String,x:float=350.0,hp:int=300)->Dictionary:
	var q:Dictionary={"lane":0,"enemy":who}
	if who=="shell_thrower":q.throw_damage=6
	f.c.spawn(q)
	var e:Dictionary=f.b.enemies.back()
	e.distance=x;e.hp=hp;e.max_hp=hp
	return e

func arm(f:Dictionary)->void:
	f.c.lock_throws()
	Ember.begin(f.c,f.b)

func next_primary(f:Dictionary)->void:
	# Advance the fixture clock by a native cooldown, not fabricated attacks.
	var ticks:=0
	for g:Dictionary in f.u:ticks=maxi(ticks,int(g.cooldown))
	f.b.tick+=maxi(ticks,1)
	for g:Dictionary in f.u:g.cooldown=0
	f.b.focus_id=-1

func attack(f:Dictionary)->Array:
	var hits:Array=[];var heals:Array=[]
	f.c.guardians(hits,heals)
	f.c.settle_heals(heals)
	for a:Dictionary in hits:f.c.apply_attack(a,{})
	return hits

func is_cast(e:Dictionary)->bool:
	return int(e.get("throw_at",-1))>=0 or int(e.get("ember_at",-1))>=0

func receipts(f:Dictionary,key:String)->Array:
	return f.m.route_events.filter(func(v):return v.kind==key)

func due(f:Dictionary)->int:
	var q:Array=f.b.get(Sniper.QUEUE,[])
	return -1 if q.is_empty() else int(q[0].due)

func settle_ticket(f:Dictionary)->void:
	var deadline:=due(f)
	if deadline<0:
		check(false,"real chase ticket exists");return
	f.b.tick=deadline
	f.c.settle_throws({})

func e0()->void:
	var f:=bench_snipe(0)
	if f.is_empty():return
	var normal:=make(f,"slime",390)
	var remote:=make(f,"chestnut_slinger")
	arm(f)
	check(is_cast(remote),"native chestnut begins real cast")
	var hits:=attack(f)
	check(hits.size()==1 and hits[0].to==normal.id,"E0 ordinary attack retains existing urgency")
	check(seen(f,"interrupt")==0 and is_cast(remote),"E0 cannot interrupt")
	next_primary(f)
	f.g.attack_count=3
	hits=attack(f)
	check(hits.size()==1 and hits[0].to==remote.id and hits[0].get("visual","")=="power_shot","E0 fourth shot keeps cast preference")
	check(seen(f,"interrupt")==0 and is_cast(remote),"E0 fourth does not grant paid interrupt")
	record(f,"E0")

func limits()->void:
	var f:=bench_snipe(1)
	if f.is_empty():return
	var new_mode:bool=f.m.m11_active()
	for i:int in 4:
		f.b.enemies.clear()
		var actor:="shell_thrower" if i%2==0 else "chestnut_slinger"
		var normal:=make(f,"slime",390)
		var e:=make(f,actor)
		arm(f)
		check(is_cast(e),"native throw arm "+actor+"/"+str(i))
		if i==0:
			# Manual order must bypass even a legitimate E1 interruption.
			f.b.focus_id=normal.id
			var forced:=attack(f)
			check(forced.size()==1 and forced[0].to==normal.id and seen(f,"interrupt")==0,"manual is first priority")
			var empty:=attack(f)
			check(empty.is_empty(),"normal cooldown not skipped")
			next_primary(f)
			f.b.enemies.clear()
			e=make(f,actor);arm(f)
		var before:int=seen(f,"interrupt")
		var h:=attack(f)
		if new_mode or i==0:
			check(h.size()==1 and h[0].to==e.id and e.hp<300,"real target selected")
			check(not is_cast(e) and seen(f,"interrupt")==before+1,"real unlimited cancel")
		else:
			check(seen(f,"interrupt")==before,"M10 limit remains")
		check(not f.b.has(Sniper.QUEUE),"E1 never creates follow ticket")
		next_primary(f)
	check(seen(f,"interrupt")== (4 if new_mode else 1),"same wave actual E1 interrupt count")
	if new_mode:check(int(f.b.report.get("m11_interrupts",0))==4,"persistent E1 count")
	record(f,"E1-many")

func e2()->void:
	var f:=bench_snipe(2)
	if f.is_empty():return
	var b:Dictionary=f.b
	var first:=make(f,"shell_thrower",375)
	var second:=make(f,"chestnut_slinger",350)
	arm(f)
	var shots:=attack(f)
	if shots.is_empty():check(false,"real E2 primary");return
	var chose:Dictionary=first if shots[0].to==first.id else second
	var other:Dictionary=second if chose.id==first.id else first
	check(not is_cast(chose) and is_cast(other),"single primary cancel, second still casting")
	if not f.m.m11_active():
		check(due(f)==-1 and seen(f,"snipe_follow")==0,"M10 has no chase")
		next_primary(f)
		b.enemies.clear()
		var renewed:=make(f,"shell_thrower");arm(f);attack(f)
		check(not is_cast(renewed) and seen(f,"interrupt")==2,"M10 has two real E2 cancels")
		next_primary(f);b.enemies.clear();renewed=make(f,"shell_thrower");arm(f);attack(f)
		check(is_cast(renewed) and seen(f,"interrupt")==2,"M10 3rd cancel forbidden")
		record(f,"M10-E2");return
	var deadline:=due(f)
	if deadline<0:check(false,"E2 ticket missing");return
	check(deadline-b.tick>=2 and deadline-b.tick<=5 and b.get(Sniper.QUEUE,[]).size()==1,"fast follow schedule")
	var start_tick:int=b.tick
	var cd:int=f.g.cooldown
	var count:int=f.g.attack_count
	var hp:int=other.hp
	b.tick=deadline-1;f.c.settle_throws({})
	check(other.hp==hp and seen(f,"snipe_follow")==0,"no premature follow")
	b.tick=deadline;f.c.settle_throws({})
	var follow:=receipts(f,"snipe_follow")
	check(follow.size()==1 and follow[0].target==other.id and follow[0].amount==hp-other.hp and hp>other.hp,"real chase changes target and HP")
	check(f.g.cooldown==cd and f.g.attack_count==count,"regular cadence and fourth-shot counter unchanged")
	check(not is_cast(other) and seen(f,"interrupt")==2 and not b.has(Sniper.QUEUE),"follow also cancels but never recursively chases")
	check(int(b.report.get("m11_follow_hits",0))==1 and int(b.report.get("m11_follow_damage",0))==hp-other.hp and int(b.report.get("m11_follow_interrupts",0))==1,"real E2 metrics")
	var declared:Array=f.m.events.filter(func(ev):return ev.get("m11_follow_action",false))
	check(declared.size()==1 and declared[0].to==other.id,"native follow action uses actual victim")
	b.tick+=15;f.c.settle_throws({})
	check(seen(f,"snipe_follow")==1,"no loop after chase")
	traces.append({"follow_delay":deadline-start_tick,"hp_delta":hp-other.hp,"events":f.m.route_events.duplicate(true),"stats":b.report.duplicate(true),"ledger":f.c.m67_contribution_report()})

func manual_and_edges()->void:
	var f:=bench_snipe(2)
	if f.is_empty():return
	var b:Dictionary=f.b
	var e:=make(f,"shell_thrower")
	arm(f);attack(f)
	var ordinary:=make(f,"slime",390)
	var other:=make(f,"chestnut_slinger",330)
	arm(f)
	b.focus_id=ordinary.id
	var before:int=ordinary.hp
	settle_ticket(f)
	check(ordinary.hp<before and is_cast(other),"manual focus takes priority over another chase caster")
	next_primary(f);b.enemies.clear()
	e=make(f,"chestnut_slinger")
	arm(f);attack(f)
	e.distance=2000
	var count:=seen(f,"snipe_follow")
	settle_ticket(f)
	check(seen(f,"snipe_follow")==count and not b.has(Sniper.QUEUE),"out of range at due loses chase")
	next_primary(f);b.enemies.clear()
	e=make(f,"shell_thrower",350,1)
	arm(f)
	var was:=seen(f,"interrupt")
	attack(f)
	check(e.hp==0 and seen(f,"interrupt")==was and not b.has(Sniper.QUEUE),"lethal hit not counted as interrupt")
	next_primary(f);b.enemies.clear()
	e=make(f,"shell_thrower")
	arm(f)
	b.tick=int(e.throw_at);f.c.settle_throws({})
	check(not is_cast(e) and not b.get("seed_projectiles",[]).is_empty(),"native shell launched")
	var seed:Array=b.get("seed_projectiles",[]).duplicate(true)
	attack(f)
	check(b.seed_projectiles==seed and seen(f,"interrupt")==was,"in-flight seed untouched")
	next_primary(f);b.enemies.clear()
	e=make(f,"chestnut_slinger")
	arm(f)
	b.tick=int(e.ember_at);Ember.settle(f.c,b,{})
	check(not is_cast(e) and not b.get("ember_shots",[]).is_empty(),"native chestnut launched")
	var fire:Array=b.get("ember_shots",[]).duplicate(true)
	attack(f)
	check(b.ember_shots==fire and seen(f,"interrupt")==was,"in-flight fire untouched")
	next_primary(f);b.enemies.clear()
	e=make(f,"shell_thrower")
	arm(f);e.throw_target=-1;attack(f)
	check(seen(f,"interrupt")==was,"invalid defense target does not mint cancel")
	next_primary(f);b.enemies.clear()
	e=make(f,"shell_thrower")
	arm(f);e.distance=2000
	hits_no_range(f,was)
	record(f,"E2-edge")

func hits_no_range(f:Dictionary,was:int)->void:
	var hits:=attack(f)
	check(hits.is_empty() and seen(f,"interrupt")==was,"normal real-range excludes distant caster")

func concurrent()->void:
	var f:=bench_snipe(2,true)
	if f.is_empty():return
	var e:=make(f,"shell_thrower")
	arm(f)
	var hits:=attack(f)
	check(hits.size()==2 and seen(f,"interrupt")==1 and f.b.get(Sniper.QUEUE,[]).size()==1,"two paid archers cannot both claim one windup")
	settle_ticket(f)
	check(seen(f,"snipe_follow")==1 and seen(f,"interrupt")==1,"one earned follow only")
	record(f,"two-archers")

func run()->void:
	if DisplayServer.get_name()!="headless" or "--m10" not in OS.get_cmdline_user_args():quit(2);return
	candidate=InputM.read(self,"m11_sniper_probe")
	if candidate.get("id")!="G125":quit(2);return
	e0();limits();e2()
	if "--m11" in OS.get_cmdline_user_args():manual_and_edges();concurrent()
	var sink:=FileAccess.open(report_path,FileAccess.WRITE)
	if sink==null:quit(2);return
	sink.store_string(JSON.stringify({"complete":true,"map":candidate.id,"effective_id":InputM.effective.effective_id,"assertions":assertions,"failures":failures,"traces":traces,"scope":"controlled signed native model; real purchases, native cast beginnings, target selection, cooldown and HP; controlled money, placement geometry and clock; not a natural clear"}, "\t"))
	sink.close();quit(int(not failures.is_empty()))
