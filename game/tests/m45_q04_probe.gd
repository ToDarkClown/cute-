extends RefCounted
const Raid=preload("res://scripts/garden_guard/s7_counterraid.gd")
const Policy=preload("res://tests/m32_test_policy.gd")
const QInput=preload("res://tests/m45_input.gd")
static func model(t)->Dictionary:
	var evidence:Dictionary={}
	for side:String in Raid.SIDES:
		var m=t.model_for("","N")
		if m==null:
			t.verify(false,"Q04 fresh branch model");continue
		var b:Dictionary=m.state.battle
		var wi:=Raid.wave_index(b)
		t.verify(b.has("counterraid_choice") and wi==1 and b.counterraid_choice=="","real Q04 install + original choice at W2")
		if not b.has("counterraid_choice"):continue
		for marker:Dictionary in m.m1_layout().get("q04_nests",[]):
			for k:int in marker.footprint:t.verify(not m.m1_layout().cell_to_pad.has(k),"occupied nest foot "+str(k))
		b.wave=wi
		var full:Array=m.wave_queue()
		t.verify(full.size()==17 and Raid.awaiting(b),"real W2 before selection: 17")
		t.verify(not m.start_wave(),"cannot launch before counterraid")
		var unchanged_food:int=b.food;var unchanged_coins:int=m.session_coins()
		var impact:=Raid.impact(b,side)
		var ordered:=Raid.choose(m,side)
		t.verify(ordered and not Raid.choose(m,Raid.other(side)) and not m.start_wave(),"one order only, no launch while dispatch travels")
		var arrived:=Raid.arrive(m);b=m.state.battle
		var after:Array=m.wave_queue()
		var expected:Array=full.filter(func(r):return r.get("counterraid_group","")!=side)
		# Independent signed snapshot, not a second copy of the model queue.
		# Batch and native Q fixtures both read this before loading the real model.
		var projected:Dictionary=QInput.effective.get("native",{})
		var signed:Array=projected.get("wave_spawns",[])
		t.verify(wi<signed.size() and full==signed[wi],"actual full W2 matches signed effective queue")
		if wi>=signed.size():continue
		var fixed:Array=signed[wi].filter(func(row):return row.get("counterraid_group","")!=side)
		var targets:Dictionary={}
		for row:Dictionary in projected.get("counterraid",[]):targets[row.id]=row.enemy
		t.verify(targets.get("south")=="burrow_mole" and targets.get("north")=="shell_thrower" and Raid.target(b,"south").enemy==targets["south"] and Raid.target(b,"north").enemy==targets["north"],"high threat nests agree with signed projection")
		t.verify(arrived and impact.count==2 and after==expected and after==fixed and after.size()==15,"actual "+side+" removes exact squad 17 → 15, no refill")
		t.verify(not Raid.choose(m,side) and not Raid.arrive(m) and b.food==unchanged_food and m.session_coins()==unchanged_coins,"no duplicate order/arrival/debit/reward")
		evidence[side]={"before":full,"after":after,"impact":impact,"phase":b.phase,"choice":b.counterraid_choice,"receipt":"formal CounterRaid transaction; isolated W2 prep fixture"}
	return evidence

static func run(t)->void:
	var app=t.app;var m=app.model;var v=app.main_view
	var b:Dictionary=m.state.battle
	app.set_process(false)
	app.paused=false
	await t.shot("raid-01-preview")
	# Natural grain: identical lawful W1 deployment to the normal economy
	# model policy, no injected enemy/coin/guardian and no artificially advanced wave.
	Policy.tend(m,0,"spread",[])
	for n in range(3):
		for who:String in [["mushroom","longneck","bigmouth"][n],"longneck","bigmouth"]:
			if not m.can_recruit(who) or b.food<int(m.definition(who).cost):continue
			var pad:=Policy.score_pad(m,who,"spread",0)
			if pad>=0 and m.place(who,pad):break
	v.rebuild();v.sync_actors();await t.frames(2)
	if not m.start_wave():
		t.verify(false,"real W1 cannot begin");return
	for n in 8000:
		if b.phase!="battle":break
		m.tick()
		if n%180==0:await t.frames(1)
	Policy.cards(t,m,"spread");b=m.state.battle
	t.verify(b.wave==1 and Raid.awaiting(b),"normal grain real W1 success then original decision")
	if not Raid.awaiting(b):return
	v.refresh();v.sync_actors();await t.frames(5)
	await t.shot("raid-02-choice")
	var button=v.find_child("CounterRaidNorth",true,false)
	if not is_instance_valid(button) or not button.is_visible_in_tree():
		t.verify(false,"native dispatch button absent");return
	var full:Array=m.wave_queue()
	await t.click_control(button)
	await t.frames(5)
	await t.shot("raid-03-dispatch")
	var deadline:=Time.get_ticks_msec()+5000
	while Raid.awaiting(m.state.battle) and Time.get_ticks_msec()<deadline:await t.frames(3)
	b=m.state.battle
	t.verify(b.counterraid_choice=="north" and m.wave_queue()==full.filter(func(row):return row.get("counterraid_group","")!="north") and m.wave_queue().size()==15,"native button dispatch and arrival removes proper two")
	await t.shot("raid-04-destroyed")
	t.observations.append({"q04_north_removed":full.size()-m.wave_queue().size(),"choice":b.counterraid_choice,"still_live":Raid.impact(b,"south"),"route_marks":m.m1_layout().q04_nests})
	# Capture 2nd-wave native arrival and enemy types after actual selection.
	if not m.start_wave():
		t.verify(false,"W2 cannot start after actual arrival");return
	for n in range(160):
		if b.phase!="battle":break
		m.tick()
	v.refresh();v.sync_actors();await t.frames(3)
	await t.shot("raid-05-live-w2")
