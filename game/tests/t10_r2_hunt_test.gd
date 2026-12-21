extends "res://tests/s7_campaign_curve_audit.gd"
## R2-only role contracts. Actor arms use natural recruit/placements, the real
## input and real first-wave clock. Explicit injected boundary cases are NOT balance evidence.
const Session = preload("res://tests/rework_trial_session.gd")
var cases:Array=[]
var samples:Dictionary={}

func launch(id:String,enabled:bool):
	var m=Session.new()
	if not m.enable_trial_session():return null
	m.t10_r2_hunt=enabled
	m.state.profile=history_profile(m,id)
	if not m.start_mission(false,id):return null
	return m

func can_move_to(m,actor:String,cluster:bool=false)->Array:
	var found:Array=[]
	var safe:float=-1.0
	for key in m.points:
		for i in m.map_data().pads.size():
			if m.placement_error(actor,i)!="" or not m.covers({"hp":1,"actor":actor,"pad":i},key):continue
			if actor!="bell":return [key,i]
			# A bell on the spawning corner should correctly buff fighting friends,
			# not the box. Prove actual work is possible on the quieter rear bank.
			var friends:=0
			var radius:float=m.guardian_stats({"hp":1,"actor":actor,"pad":i}).radius
			for j in m.map_data().pads.size():
				if j!=i and m.placement_error("bigmouth",j)=="" and m.pad_position(j).distance_to(m.pad_position(i))<=radius:friends+=1
			if cluster and friends<2:continue
			var gap:float=INF
			for lane in m.map_data().paths.size():
				gap=minf(gap,m.pad_position(i).distance_to(m.enemy_position({"distance":0,"lane":lane})))
			if gap>safe:safe=gap;found=[key,i]
	return found

func helper(m,actor:String,near:Vector2)->Dictionary:
	var best=-1
	var dist=INF
	for i in m.map_data().pads.size():
		if m.placement_error(actor,i)!="":continue
		var dd:float=m.pad_position(i).distance_to(near)
		if dd<dist:dist=dd;best=i
	if best>=0 and m.place(actor,best):return m.state.battle.guardians.back()
	return {}

func receipts(m,id):
	return m.history.filter(func(row):return row.size()>=8 and row[2]=="hit" and row[3]==id)

func actor_arm(actor:String):
	var m=launch("G134",true)
	if m==null:check(false,"session G134");return
	var b=m.state.battle
	m.farm(0)
	var pair=can_move_to(m,actor)
	check(not pair.is_empty(),actor+" has a legal reachable treasure")
	if pair.is_empty():return
	var key=pair[0]
	if not m.place(actor,pair[1]):check(false,actor+" recruit");return
	var g:Dictionary=b.guardians.back()
	var ally:Dictionary={}
	if actor in ["healer","bell"]:ally=helper(m,"bigmouth",m.pad_position(g.pad))
	if not m.start_wave():check(false,actor+" real launch");return
	check(m.command_box(b.id,b.wave,key),actor+" accepts a map command")
	for t in 400:
		if b.phase!="battle" or not receipts(m,g.id).is_empty():break
		m.tick()
	var hits:Array=receipts(m,g.id)
	if hits.is_empty():
		cases.append({"actor":actor,"key":key,"slot":g.pad,"order_at_end":m.order,"remaining":m.left.duplicate(),"guardian_state":b.guardians.map(func(d):return [d.actor,d.pad,d.target,d.cooldown,d.hp]),"commands":m.history.duplicate(true)})
		check(false,actor+" caused a real durability hit");return
	check(hits[0].size()==9 and hits[0][8]==m.HUNT_ACTION[actor] and hits[0][6]>0,actor+" own action and actual cooldown")
	check(g.cooldown>0,actor+" recovery kept after the hit")
	var before=m.left[key]
	m.clean_step()
	check(m.left[key]==before,actor+" cannot double-spend a cooldown")
	cases.append({"actor":actor,"key":key,"slot":g.pad,"reach":m.pad_position(g.pad).distance_to(m.points[key]),"actual_hit":hits[0],"pose":g.pose})
	if actor=="bigmouth":
		var saved=m.points[key]
		m.points[key]=m.pad_position(g.pad)+Vector2(m.CONTACT_REACH+1,0)
		check(not m.covers(g,key),"bite cannot span the interception radius")
		m.points[key]=saved
		samples["boundary"]=m # hold for cost / retry tests
	if actor=="healer" and not ally.is_empty():
		check(m.pad_position(g.pad).distance_to(m.pad_position(ally.pad))<=m.guardian_stats(g).radius,"real reachable teammate for treatment")
		var prev_hp:int=ally.hp
		ally.hp-=8 # a wounded ally arrives immediately after a real box hit
		check(m.occupied(g),"wounded ally is not counted as an idle hunter")
		m.combat.guardians([],[])
		check(g.target==ally.id and g.cooldown>0 and ally.hp==prev_hp-8,"will return to patient but cannot heal before recovery")
		var heals:Array=[]
		g.cooldown=0 # fast-forward only this boundary probe
		m.combat.guardians([],heals)
		check(not heals.is_empty() and heals[0].to==ally.id and receipts(m,g.id).size()==hits.size(),"treatment before treasure; no spurious extra box hit")
		m.combat.settle_heals(heals)
		check(ally.hp>prev_hp-8,"real healing settlement")
		ally.hp=m.stats(ally.actor).hp
		g.cooldown=0
		m.combat.guardians([],[])
		check(receipts(m,g.id).size()==hits.size()+1 and m.order==key,"same-wave hunt resumes after triage")
	if actor=="bell":
		check(g.cooldown==int(hits[0][6]) and hits[0][6]==60,"ordinary bell pays the real support pulse recovery")

func bell_combat_probe():
	var m=launch("G134",true)
	if m==null:check(false,"bell team launch");return
	m.farm(0)
	var pair=can_move_to(m,"bell",true)
	if pair.is_empty() or not m.place("bell",pair[1]):check(false,"field a bell with two reachable support slots");return
	var b=m.state.battle
	var key=pair[0]
	var g:Dictionary=b.guardians.back()
	var ally=helper(m,"bigmouth",m.pad_position(g.pad))
	var ally2=helper(m,"bigmouth",m.pad_position(g.pad))
	if ally.is_empty() or ally2.is_empty():check(false,"two genuine beneficiaries recruited");return
	check(m.pad_position(g.pad).distance_to(m.pad_position(ally2.pad))<=m.guardian_stats(g).radius,"ordinary support radius covers both allies")
	if not m.start_wave() or not m.command_box(b.id,b.wave,key):check(false,"bell team legal command");return
	check(m.combat.bell_targets(g,b.guardians,false).is_empty(),"idle full formation defers its otherwise unneeded buff to an explicit hunt")
	# The selection stays live. A real target near the bell's allies reinstates ordinary support.
	var spec=m.wave_queue()[0].duplicate(true)
	m.combat.spawn(spec)
	var foe=b.enemies.back()
	var center:Vector2=m.pad_position(ally.pad)
	var best=INF
	var winning_lane=0
	var winning_d=0
	for lane in m.map_data().paths.size():
		for d in range(0,int(m.path_length(lane)),8):
			var gap=center.distance_to(m.enemy_position({"distance":d,"lane":lane}))
			if gap<best:best=gap;winning_d=d;winning_lane=lane
	foe.lane=winning_lane;foe.distance=winning_d
	g.cooldown=0
	var responding=m.combat.bell_targets(g,b.guardians,false)
	samples["bell_defensive_fixture"]={"eligible_nearby":responding.map(func(o):return [o.id,o.pad]),"ally_enemy_count":m.combat.valid_enemies(ally).size(),"foe":foe.actor,"closest_distance":best}
	check(responding.size()>=2 and not m.combat.valid_enemies(ally).is_empty(),"real threat inside fighting ally range, ordinary two-beneficiary gate met")
	var events_before=m.events.size()
	m.combat.bells()
	var new_events=m.events.slice(events_before)
	check(g.cooldown>0 and new_events.any(func(e):return e.kind=="bell_pulse" and e.from==g.id),"threat near allied formation gets the real bell buff first")
	m.clean_step()
	check(receipts(m,g.id).is_empty(),"bell pulse and treasure cannot both fire")

func retry_and_settle():
	if not samples.has("boundary"):return
	var m=samples.boundary
	var b=m.state.battle
	var key=m.order
	var amount=m.left[key]
	check(amount<m.LIFE[key] and m.paid==0 and m.session_coins()==0,"damaging treasure does not directly pay")
	b.hp=0 # isolated failure boundary: invoke the real tick, not a mocked ledger
	m.tick()
	check(b.phase=="defeat" and m.paid==0,"defeat pays nothing")
	if not m.retry_wave():check(false,"real retry accepted");return
	b=m.state.battle
	check(m.left[key]==m.LIFE[key] and m.order=="" and m.paid==0,"retry removes only failed-wave treasure work")
	# First-wave checkpoint is BEFORE deployment. The player chooses a new
	# layout; restoring our late placement here would itself be a rollback bug.
	if not b.guardians.any(func(g):return m.covers(g,key)):
		for i in m.map_data().pads.size():
			if m.placement_error("bigmouth",i)=="" and m.covers({"hp":1,"actor":"bigmouth","pad":i},key):
				check(m.place("bigmouth",i),"re-deploy through the legal first-wave preparation")
				break
	var started:bool=m.start_wave()
	var renewed:bool=started and m.command_box(b.id,b.wave,key)
	check(renewed,"after retry order is legal again")
	if not renewed:return
	m.left[key]=1 # explicitly compressed last-hit boundary only
	m.tick()
	check(m.left[key]==0 and m.order=="" and m.pending()==m.GOLD[key],"real final hit closes order, queues only")
	var wallet:int=m.state.profile.coins
	b.phase="victory" # isolate ledger contract. G134 complete real games run separately.
	m.settle_trial();m.settle_trial()
	check(m.paid==m.GOLD[key] and m.session_coins()==m.GOLD[key] and m.state.profile.coins==wallet,"duplicate settlement safe; no real wallet change")

func run():
	var args=OS.get_cmdline_user_args()
	if not ("--test-user" in args and "--preview" in args and "--rework" in args and "--r2-hunt" in args):quit(2);return
	var cli=Session.new()
	check(cli.enable_trial_session() and cli.t10_r2_hunt,"actual launcher flag reaches model before level binding")
	for level_id in ["G001","G002","G003","G004","G017","G134","G201","G292"]:
		var m=launch(level_id,true)
		if m==null:check(false,"entry "+level_id);continue
		check(m.hunt_active()==(int(level_id.substr(1))>3),"protected tutorial / enabled real map "+level_id)
		if m.hunt_active():check(not can_move_to(m,"bigmouth").is_empty(),"ordinary melee placement within 72px "+level_id)
	var old=launch("G134",false)
	check(old!=null and old.hunt_active() and not old.can_hunt("healer") and not old.can_hunt("bigmouth") and not old.can_hunt("bell") and not old.can_hunt("fog") and old.can_hunt("mushroom"),"disabled R2 preserves signed ranged-only trial")
	if old!=null:
		check(old.points==old.SLOPE and old.left==old.LIFE,"legacy authored geometry and durability unaffected")
	for actor in ["bigmouth","healer","fog","bell","longneck","mushroom","deepseek","claude"]:actor_arm(actor)
	bell_combat_probe()
	retry_and_settle()
	var f=FileAccess.open(args[0],FileAccess.WRITE)
	f.store_string(JSON.stringify({"assertions":assertions,"failures":failures,"real_opening_arms":cases,"bell_defensive_fixture":samples.get("bell_defensive_fixture",{}),"fixture_notes":"Isolated wounded ally, in-range threat, defeat + near-break + settlement for deterministic boundaries; not human QA or difficulty samples."}, "\t"))
	f.close()
	quit(int(not failures.is_empty()))
