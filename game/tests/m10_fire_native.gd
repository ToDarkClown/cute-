extends RefCounted
## The existing signed native fire film still performs real inputs/settlements.
## M10 gathers body-presentation receipts on those same current canvas nodes.
const Film=preload("res://tests/m9_fire_native.gd")

static func by_tick(data:Dictionary,tick:int)->Dictionary:
	for row:Dictionary in data.frames:
		if int(row.tick)==tick:return row
	return {}

static func body(data:Dictionary,tick:int,which:String)->Dictionary:
	var snap:=by_tick(data,tick)
	return snap.get("m10_body",{}).get(int(snap.get(which,-1)),{})

static func run(t)->void:
	if not t.app.model.m10_active() or DisplayServer.get_name()=="headless":
		t.verify(false,"signed M10 and real native window required");return
	var floor_ink=t.app.main_view.board.get_node_or_null("M8LivingTerrain")
	t.verify(is_instance_valid(floor_ink) and floor_ink.m10_ink and is_instance_valid(floor_ink.burn_ink),"separate M10 actor-adjacent burn canvas exists")
	await Film.run(t)
	var natural:Dictionary={}
	var fold:Dictionary={}
	var ember:Dictionary={}
	for obs:Dictionary in t.observations:
		if obs.has("m8_native_actions"):natural=obs.m8_native_actions
		if obs.has("m9_fire_controlled") and obs.m9_fire_controlled.route=="claude_fold":fold=obs.m9_fire_controlled
		if obs.has("m9_fire_controlled") and obs.m9_fire_controlled.route=="claude_trap":ember=obs.m9_fire_controlled
	t.verify(not natural.is_empty() and not fold.is_empty() and not ember.is_empty(),"natural W1 and two separated controlled E2 passes captured")
	if natural.is_empty() or fold.is_empty() or ember.is_empty():return
	var body_frames:=0
	var actual_pulse_frames:=0
	for shot:Dictionary in natural.frames:
		var drawn:Dictionary=shot.get("m10_body",{})
		if not drawn.is_empty():body_frames+=1
		if drawn.values().any(func(x):return int(x.pulse_age)>=0):actual_pulse_frames+=1
	t.verify(body_frames>0 and actual_pulse_frames>0,"actual normal-grain W1 screenshot includes lower-body fire and actual injury sparks")
	var first:=body(fold,15,"host_id")
	var late:=body(fold,26,"neighbor_id")
	t.verify(first.get("mode","")=="burn" and late.get("mode","")=="burn" and int(first.get("pulse_age",-1))>=0,"native ground victim gets body flame, real E2 rear victim appears only after pulse")
	t.verify(body(fold,23,"neighbor_id").is_empty() and body(fold,35,"host_id").is_empty(),"uninjured rear victim not painted early and expired ground host clears")
	var stay:=body(ember,8,"host_id")
	var carrying:=body(ember,15,"host_id")
	var extra:=body(ember,36,"host_id")
	var transfer:=body(ember,36,"neighbor_id")
	t.verify(stay.get("mode","")=="burn" and carrying.get("mode","")=="ember","actual attached body visibly distinguishes inside versus genuine departure")
	t.verify(extra.get("mode","")=="pulse" and extra.get("pulse_leg","")=="fire_afterburn","actual t35 extra injury emits a short spark, not a persistent flame after ending")
	t.verify(transfer.get("mode","")=="ember" and body(ember,45,"neighbor_id").get("pulse_leg","")=="fire_spark","new legal transfer shows ember and actual delayed recipient injury")
	t.verify(body(ember,42,"host_id").is_empty(),"carried host presentation has cleared after its last spark")
	t.observations.append({"m10_burn_native_summary":{"natural_body_frames":body_frames,
		"natural_real_pulse_frames":actual_pulse_frames,"ground_example":first,
		"left_example":carrying,"afterburn_example":extra,"transfer_example":transfer,
		"scope":"same real native M9 film under signed M10; controlled E2 not natural victory; no new damage; each body row drawn once"}})

