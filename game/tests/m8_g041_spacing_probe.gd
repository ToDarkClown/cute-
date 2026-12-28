extends "res://tests/m67_fixed_counterstrategy.gd"
## Counterfactual diagnosis, NEVER a current-rule win receipt. G041 has no boss,
## so swapping the M67 subclass for its direct parent removes only the field-2
## separation/motion layer in this off-M8 fixture. No food, stats, units or geometry edits.
const ParentCombat=preload("res://tests/m45_combat.gd")
const Slices=preload("res://tests/m8_g041_spacing_probe_slices.gd")
var use_separation:=true
var factors:Dictionary={}
var slice_combat
var obs:Dictionary={}
var last_b:Dictionary={}
func model_for(sample:String,band:String):
	var m=super.model_for(sample,band)
	slice_combat=null
	if m!=null and (not use_separation or not factors.is_empty()):
		var observer:Callable=m.combat.spawn_observer
		if factors.is_empty():m.combat=ParentCombat.new(m)
		else:
			slice_combat=Slices.new(m)
			slice_combat.flags=factors.duplicate()
			m.combat=slice_combat
		m.combat.spawn_observer=observer
	return m

func cast_if_needed(m,wi:int,ticks:int,ledger:Dictionary)->void:
	var b:Dictionary=m.state.battle
	last_b=b
	if wi<2 and ticks%5==0:
		var row:Dictionary=obs.get_or_add(str(wi+1),{"samples":0,"near_but_out":{},"outside_but_in":{},"displaced_pairs":0,"debt_max_px":0.})
		row.samples+=1
		for e:Dictionary in b.enemies:
			if not m.targetable(e):continue
			row.debt_max_px=maxf(float(row.debt_max_px),e.get("m67_debt",0.))
			var at:Vector2=m.enemy_position(e)
			var center:Vector2=m.centerline(e)
			if at.is_equal_approx(center):continue
			for g:Dictionary in b.guardians:
				if g.hp<=0 or g.actor in ["healer","bell"]:continue
				var origin:Vector2=m.pad_position(g.pad)
				var rad:float=m.guardian_stats(g).radius
				var theoretical:bool=origin.distance_squared_to(center)<=rad*rad
				var actual:bool=origin.distance_squared_to(at)<=rad*rad
				row.displaced_pairs+=1
				if theoretical==actual:continue
				var counts:Dictionary=row.near_but_out if theoretical else row.outside_but_in
				var key:String="%s@%d/lane%d"%[g.actor,int(m.m1_layout().pad_to_cell[g.pad]),e.lane]
				counts[key]=counts.get(key,0)+1
	super.cast_if_needed(m,wi,ticks,ledger)

func run()->void:
	M67=load("res://tests/m67_input.gd")
	current_candidate=M67.read(self,"m8_g041_spacing_probe")
	current_effective=M67.effective
	if current_candidate.get("id")!="G041" or DisplayServer.get_name()!="headless" or current_effective.m67.growth_profile!="C" or current_effective.has("m8"):quit(2);return
	var args:=OS.get_cmdline_user_args()
	var spec:=report_path.get_base_dir()+"/strategy.json"
	var sha:=FileAccess.get_sha256(spec)
	if sha.length()!=64 or ("--strategy-sha="+sha) not in args:quit(2);return
	tactical_plan=read_dict(spec)
	if tactical_plan.get("candidate_id")!=current_candidate.candidate_id or int(tactical_plan.variants.size())!=2 or current_candidate.goal.kind!="outpost":quit(2);return
	current_job={"tag":"G041-C","level":"G041","growth_profile":"C"}
	var runs:Array=[]
	var name:="tail_cat_one_nurse_then_right_bomb"
	select_variant(name)
	if active_variant.is_empty():quit(2);return
	var modes:Array=[["live",true,{}],["no_spacing",false,{}]]
	if "--spacing-factors" in args:
		for spec_:Array in [["clone_all",true,true,true,false],["side_only",true,false,false,false],["brake_only",false,true,false,false],["brake_repay",false,true,true,false],["side_brake",true,true,false,false],["aligned_only",true,true,true,true],["aligned_or_same_turn",true,true,true,true]]:
			modes.append([spec_[0],true,{"side":spec_[1],"brake":spec_[2],"repay":spec_[3],"align":spec_[4],"keep_turn":spec_[0]=="aligned_or_same_turn"}])
	if "--spacing-contexts" in args:
		modes=[["live",true,{}],["clone_all",true,{"side":true,"brake":true,"repay":true,"align":false}],["no_unshared_cross",true,{"side":true,"brake":true,"repay":true,"align":false,"unshared_gate":true}]]
	for mode:Array in modes:
		use_separation=mode[1]
		factors=mode[2]
		obs={};last_b={}
		var receipt:Dictionary=one_attempt(name)
		receipt.spacing=use_separation
		receipt.arm=mode[0]
		if slice_combat!=null:receipt.factor_audit=slice_combat.audit.duplicate(true)
		receipt.sampled_geometry=obs.duplicate(true)
		receipt.leaks=last_b.get("report",{}).get("leaks",[]).duplicate(true)
		runs.append(receipt)
		await process_frame
	if "--spacing-contexts" in args:verify(runs[0].waves==runs[1].waves and runs[0].leaks==runs[1].leaks and runs[0].sampled_geometry==runs[1].sampled_geometry,"context observer is outcome and geometry neutral")
	if "--spacing-factors" in args:
		verify(runs[0].waves==runs[2].waves and runs[0].leaks==runs[2].leaks and runs[0].sampled_geometry==runs[2].sampled_geometry,"all enabled diagnostic clone exactly mirrors native signed behavior")
		for r:Dictionary in runs:
			for s:Dictionary in r.get("factor_audit",{}).values():verify(s.max_side<=16.001 and s.max_debt<=38.001 and s.repay_max_frac<=.12001 and s.stopped_changed==0 and s.overshot==0,"bounded, no motion while stopped, no warehouse overshoot")
	var failed:Array=current_checks.filter(func(q):return not q.ok)
	var sink:=FileAccess.open(report_path,FileAccess.WRITE)
	sink.store_string(JSON.stringify({"complete":true,"assertions":current_checks.size(),"failures":failed,"candidate_id":current_candidate.candidate_id,"effective_id":current_effective.effective_id,"historical_plan_sha":sha,"runs":runs,"scope":"same current G041 C identities, historical right plan byte-for-byte, real native model; diagnostic only; range pairs are 5t samples, NOT counterfactual hits; no player odds/qualification credit"},"\t"));sink.close()
	quit(int(not failed.is_empty()))
