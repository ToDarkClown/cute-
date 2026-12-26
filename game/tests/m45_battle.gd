extends "res://tests/m32_battle.gd"
const QInput=preload("res://tests/m45_input.gd")
var frozen:Dictionary={}
var last_q_model
func model_for(_sample:String,_band:String):
	last_q_model=QInput.model(frozen,true)
	return last_q_model
func run()->void:
	frozen=QInput.read(self,"m45_battle")
	if frozen.is_empty() or DisplayServer.get_name()!="headless":quit(2);return
	path_=report_path;scenery_="B2"
	var m=model_for("","N")
	if m==null:verify(false,"Q real model refused");save_(false);quit(1);return
	var lay:Dictionary=m.m1_layout();var waves:Array=m.level().waves
	var mechanism:String=frozen.goal.kind
	var observed:Array=[];var frozen_rows:Array=frozen.wave.waves
	verify(lay.paths==frozen.route.paths and lay.goal_cells.size()==(2 if mechanism=="dual" else 1) and m.m2_fixed_formation(),"独立冻结路网与实际开局一致")
	for i in waves.size():
		var rows:Array=waves[i].spawns
		var expected:Array=QInput.effective.native.wave_spawns[i]
		verify(QInput.Effective.approx_value(rows,expected) and rows.size()>=15,"真实波表相符 W"+str(i+1))
		observed.append({"n":rows.size(),"h":JSON.stringify(rows).sha256_text(),"end":rows[-1].at_tick})
	var err:String=m.mission_geometry_error(m.state.battle.route);verify(err.is_empty(),"真实路径终点、脚格与拦截 "+err)
	var id:String=frozen.qid
	if mechanism=="outpost":verify(m.state.battle.has("outpost") and m.state.battle.outpost.hp>0,"G010 原生前哨")
	build_rows.append({"shortlist":frozen.id,"candidate_id":frozen.candidate_id,"region":lay.region,"sample":m.m3_sample,"source":m.m3_level_id(),"waves":observed,"grain":m.state.battle.food,"unlocked":m.state.profile.unlocked,"free":m.m3_free_cells(),"actual_switches":OS.get_cmdline_user_args(),"used":lay.revision})
	if "--qualify" in OS.get_cmdline_user_args():
		build_rows[-1]["qualification"]=preload("res://tests/m45_qualification.gd").run(self,frozen)
	save_(false)
	if "--outpost-policy" in OS.get_cmdline_user_args():
		records.append_array(preload("res://tests/m45_outpost_policy.gd").run(self,frozen))
		save_(false)
	elif "--roster-trial" in OS.get_cmdline_user_args():
		records.append_array(preload("res://tests/m45_roster_trial.gd").run_roster_suite(self,frozen))
		save_(false)
	elif "--q13-audit" in OS.get_cmdline_user_args():
		records.append(preload("res://tests/m45_roster_trial.gd").run_q13_audit(self,frozen))
		save_(false)
	elif "--outpost-audit" in OS.get_cmdline_user_args():
		records.append(preload("res://tests/m45_roster_trial.gd").run_outpost_audit(self,frozen))
		save_(false)
	elif "--build" not in OS.get_cmdline_user_args():
		for policy:String in (["spread","dualposts","forward","unattended"] if mechanism=="dual" else ["spread","forward","unattended"]):
			var res:=fight(id,policy)
			res.guard_impact=last_q_model.q_impact.duplicate(true);res.first_real_guard_hits=last_q_model.q_contacts.duplicate(true);res.real_chest_breaks=last_q_model.q_recoveries.duplicate(true)
			records.append(res);save_(false);await process_frame
	save_(true);quit(0 if failures.is_empty() else 1)
