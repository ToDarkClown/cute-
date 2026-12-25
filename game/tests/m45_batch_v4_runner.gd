extends "res://tests/m32_battle.gd"
## Headless batch runner for Trial v4 verification campaigns (90 frozen maps,
## 8-guardian roster & evolution branch suites, Q13-A range A/B, boss A/B,
## escort 4-segment & Q18-A-LONG, outpost protect/give-up, and exp waves).
## Strictly --headless + --test-user + isolated temp dir; validates EVERY job's
## signed effective.json against the real Godot model before simulating combat.

const QInput = preload("res://tests/m45_input.gd")
const Effective = preload("res://tests/m45_effective.gd")
const QCatalog = preload("res://tests/m45_catalog.gd")
const QS = preload("res://tests/m45_qa_session.gd")
const RosterTrial = preload("res://tests/m45_roster_trial.gd")

var current_candidate: Dictionary = {}
var current_effective: Dictionary = {}
var current_range_mode: String = "trial_60"
var last_q_model

func model_for(_sample: String, _band: String):
	var m = QS.new()
	m.range_mode = current_range_mode
	m.original_range = (current_range_mode == "original")
	if not m.enable_trial_session() or not m.configure_candidate(current_candidate, current_effective):
		push_warning("Batch Q load failed: " + str(m.last_error))
		return null
	var id: String = m.m3_level_id()
	var prev: Array = m.campaign.predecessors(id)
	for p in prev:
		m.state.profile.cleared.append(p)
		m.unlock_clear(p)
	Growth.install(m, "C", prev.size())
	m.state.settings.tutorial = false
	if not m.start_mission(false, id) or not m.active() or not m.m1_active():
		push_warning("Batch Q start refused: " + str(m.last_error))
		return null
	var why: String = Effective.mismatch(m, current_effective)
	if not why.is_empty():
		push_warning("Batch Q effective/native mismatch on %s: %s" % [str(current_candidate.get("id", "")), why])
		return null
	last_q_model = m
	return m

func _load_job(job: Dictionary) -> bool:
	var c_path: String = str(job.candidate_path)
	var e_path: String = str(job.effective_path)
	if not FileAccess.file_exists(c_path) or not FileAccess.file_exists(e_path):
		return false
	var c_raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(c_path))
	var e_raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(e_path))
	if not c_raw is Dictionary or not e_raw is Dictionary:
		return false
	if job.has("candidate_sha") and FileAccess.get_sha256(c_path)!=str(job.candidate_sha):return false
	if job.has("effective_sha") and FileAccess.get_sha256(e_path)!=str(job.effective_sha):return false
	current_candidate = QCatalog.integers(c_raw)
	current_effective = QCatalog.integers(e_raw)
	current_range_mode = str(job.get("range_mode", "trial_60"))
	QInput.effective=current_effective
	report_path=e_path.get_base_dir()+"/inside.json"
	return true

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or "--test-user" not in args or DisplayServer.get_name() != "headless":
		quit(2)
		return
	path_ = args[0].replace("\\", "/").simplify_path()
	var manifest_path := ""
	for arg in args:
		if arg.begins_with("--manifest="):
			manifest_path = arg.trim_prefix("--manifest=").replace("\\", "/").simplify_path()
	if manifest_path.is_empty() or not FileAccess.file_exists(manifest_path):
		push_error("Missing --manifest=...")
		quit(2)
		return
	var manifest: Variant = JSON.parse_string(FileAccess.get_file_as_string(manifest_path))
	if not manifest is Dictionary or not manifest.get("jobs") is Array:
		push_error("Invalid manifest")
		quit(2)
		return

	var out_rows: Array = []
	var job_i := 0
	for job: Dictionary in manifest.jobs:
		job_i += 1
		var t_job := Time.get_ticks_msec()
		var mode: String = str(job.get("mode", "natural"))
		var tag: String = str(job.get("tag", str(job.get("id", job_i))))
		if not _load_job(job):
			verify(false, "Failed loading job " + tag)
			out_rows.append({"tag": tag, "error": "load_failed"})
			continue
		var entry: Dictionary = {
			"tag": tag,
			"id": str(current_candidate.id),
			"qid": str(current_candidate.qid),
			"candidate_id": str(current_candidate.candidate_id),
			"mode": mode,
			"profile": str(job.get("profile", "trial_v4")),
			"range_mode": current_range_mode,
			"wave_variant": str(job.get("wave_variant", "orig")),
			"legacy_boss": bool(job.get("legacy_boss", false)),
			"legacy_escort": bool(job.get("legacy_escort", false)),
			"effective_id": str(current_effective.get("effective_id", "")),
			"wave_digest": JSON.stringify(current_effective.get("native", {}).get("wave_spawns", [])).sha256_text(),
		}
		var probe_m = model_for("", "N")
		if probe_m == null:
			verify(false, "Model validation failed for " + tag)
			entry["error"] = "model_validation_failed"
			out_rows.append(entry)
			continue
		entry["unlocked"] = probe_m.state.profile.unlocked.duplicate()
		entry["start_food"] = int(probe_m.state.battle.food)

		if mode=="growth_edges":
			entry["growth_probe"]=preload("res://tests/m45_v5_growth_probe.gd").run(self,current_candidate)
		elif mode=="qualification":
			entry["qualification"]=preload("res://tests/m45_qualification.gd").run(self,current_candidate)
			var bm=probe_m
			var original_food:int=bm.state.battle.food
			var placed_foot:=-1
			for pid in bm.m1_layout().pad_to_cell.size():
				if bm.placement_error("bigmouth",pid)=="" and bm.place("bigmouth",pid):
					placed_foot=pid;break
			var did_restart:bool=placed_foot>=0 and bm.restart_campaign()
			var back:Dictionary=bm.state.battle
			var restored:bool=did_restart and back.phase=="prep" and int(back.wave)==0 and back.guardians.is_empty() and int(back.food)==original_food
			entry["qualification"]["restart"]={"legal_foot":placed_foot,"reset":restored,"opening_food":original_food,"restored_food":back.food,"new_guards":back.guardians.size(),"wave":back.wave+1}
			verify(restored,"legal recruitment then fresh restart restores initial grain/W1/empty board "+tag)
		elif mode=="challenge":
			var crush:Array=[]
			for style:String in ["dualposts","lane_triangle","boss_focus"]:
				var prof:Dictionary=RosterTrial.PROFILES[7 if style!="boss_focus" else 8].duplicate(true)
				prof.name="paid_reserve_"+style;prof.style=style;prof.field_tools=true
				prof.budget_policy="hybrid" if style!="boss_focus" else "evolve"
				crush.append(RosterTrial.run_profile(self,current_candidate,prof))
			if current_candidate.goal.get("special",{}).get("kind","")=="dual" and not crush.any(func(r):return r.phase=="victory"):
				# In-play basket HP is public. Reassign future recruits only; no moving,
				# refunding or implicit handouts. Hot repair uses the normal two grain.
				for opening:Array in [
					["react_chicken_pair","evolve",["deepseek","deepseek","bigmouth","bigmouth","mushroom","longneck","bigmouth","healer"]],
					["react_mushroom_pair","army",["mushroom","mushroom","bigmouth","bigmouth","longneck","deepseek","bigmouth","fog"]],
					["react_mark_and_splash","hybrid",["longneck","mushroom","bigmouth","bigmouth","deepseek","healer","mushroom","claude"]]]:
					var p:Dictionary={"name":opening[0],"style":"dual_react","roster":opening[2],"routes":["deepseek_rebound","mushroom_burst","longneck_pierce","bigmouth_bump"],"budget_policy":opening[1],"field_tools":true,"repair_only":true,"opening_cap":5,"repair_below":4}
					crush.append(RosterTrial.run_profile(self,current_candidate,p))
			entry["runs"]=crush
		elif mode=="focus_branch":
			var dedicated:Array=[]
			for focus:String in job.get("profiles",[]):
				var parts:=focus.split(":")
				var route_name:String=parts[0]
				var style_name:String=parts[1] if parts.size()>1 else "forward"
				var actor_name:=route_name.get_slice("_",0)
				var roster:Array=[actor_name,"bigmouth",actor_name,"longneck","mushroom","healer","bigmouth","deepseek"]
				if route_name=="mushroom_mat":roster=["mushroom","bell","bigmouth","mushroom","longneck","healer","deepseek","bigmouth"]
				if actor_name in ["healer","bell"]:
					roster=["bigmouth",actor_name,"longneck","bigmouth",actor_name,"deepseek","mushroom","bigmouth"]
				if actor_name not in entry.unlocked:continue
				var profile:Dictionary={"name":"focus_"+focus,"style":style_name,"roster":roster,"routes":[route_name],"budget_policy":"evolve","focus_only":true}
				dedicated.append(RosterTrial.run_profile(self,current_candidate,profile))
			entry["runs"]=dedicated
		elif mode=="budget":
			var runs_b:Array=[]
			for strat:String in ["army","evolve","hybrid","hybrid_miss"]:
				var prof:Dictionary=RosterTrial.PROFILES[0].duplicate(true)
				prof.name=strat
				prof.budget_policy="hybrid" if strat=="hybrid_miss" else strat
				prof.miss_one=strat=="hybrid_miss"
				runs_b.append(RosterTrial.run_profile(self,current_candidate,prof))
			entry["runs"]=runs_b
		elif mode == "natural90":
			# Fast 90-map verification: run 2 active strategies (classic_dps_a + classic_sniper_b)
			# plus 1 intentional unattended fail check on recommended -A maps or every map
			var runs: Array = []
			for pi in [0, 1]:
				runs.append(RosterTrial.run_profile(self, current_candidate, RosterTrial.PROFILES[pi]))
			# If neither classic strategy won, try fog/deepseek/claude profiles if unlocked to check true solvability!
			var any_win: bool = runs.any(func(r): return r.get("phase") == "victory")
			if not any_win:
				for pi in range(2, RosterTrial.PROFILES.size()):
					var prof: Dictionary = RosterTrial.PROFILES[pi]
					var ok_req := true
					for req: String in prof.requires:
						if req not in entry.unlocked:
							ok_req = false
							break
					if ok_req:
						var extra_r := RosterTrial.run_profile(self, current_candidate, prof)
						runs.append(extra_r)
						if extra_r.get("phase") == "victory":
							break
			if bool(job.get("with_unattended", false)):
				var unatt := fight(current_candidate.qid, "unattended")
				runs.append({
					"id": current_candidate.id,
					"profile": "unattended",
					"intentional_fail": true,
					"phase": unatt.get("phase"),
					"hp": unatt.get("hp"),
					"waves_cleared": unatt.get("waves", []).size(),
					"retry": unatt.get("retry", {}),
				})
			entry["runs"] = runs
		elif mode == "roster_full":
			var only_p: Array = job.get("profiles", [])
			entry["runs"] = RosterTrial.run_roster_suite(self, current_candidate, only_p)
		elif mode == "q13_audit":
			entry["audit"] = RosterTrial.run_q13_audit(self, current_candidate)
		elif mode == "outpost_audit":
			entry["audit"] = RosterTrial.run_outpost_audit(self, current_candidate)
		elif mode == "escort_retry":
			var only_e: Array = job.get("profiles", [])
			var runs_e := RosterTrial.run_roster_suite(self, current_candidate, only_e)
			entry["runs"] = runs_e
			# Naturally verify defeat -> can_retry_wave() -> retry_wave() in 4-segment escort (zero HP edits!)
			var rm = model_for("", "N")
			var retry_check: Dictionary = {}
			if rm != null:
				var rb: Dictionary = rm.state.battle
				var lay_r: Dictionary = rm.m1_layout()
				var origin_r: Vector2 = rm.enemy_position({"lane": 0, "distance": 0.0})
				var far_pid := -1
				var far_d := -1.0
				for pid in lay_r.pad_to_cell.size():
					if rm.placement_error("bigmouth", pid).is_empty():
						var d := origin_r.distance_squared_to(rm.pad_position(pid))
						if d > far_d:
							far_d = d
							far_pid = pid
				if far_pid >= 0:
					rm.place("bigmouth", far_pid)
				var lost_wave := -1
				for wi_r in rm.level().waves.size():
					if rb.phase != "prep":
						break
					rm.start_wave()
					var r_ticks := 0
					while rb.phase == "battle" and r_ticks < 6000:
						rm.tick()
						r_ticks += 1
					if rb.phase == "defeat":
						lost_wave = wi_r + 1
						break
					if rb.phase == "reward":
						for _rx in 6:
							if rb.phase != "reward":
								break
							var src_r: String = rb.reward_queue[0].source
							rm.decline_balance_reward(src_r)
				if rb.phase == "defeat":
					var can_r: bool = rm.can_retry_wave()
					var did_r: bool = rm.retry_wave()
					retry_check = {
						"lost_wave": lost_wave,
						"can_retry_wave": can_r,
						"did_retry_wave": did_r,
						"wave_after_retry": int(rm.state.battle.wave) + 1,
						"phase_after_retry": str(rm.state.battle.phase),
						"cart_hp_after_retry": int(rm.state.battle.goal.cart.hp),
					}
					verify(can_r and did_r and int(rm.state.battle.wave) + 1 == lost_wave and str(rm.state.battle.phase) in ["prep", "reward"], "4-segment escort natural defeat retry restored cleanly")
			entry["retry_check"] = retry_check
		out_rows.append(entry)
		print("BATCH_V4 %d/%d %s (%dms)" % [job_i, manifest.jobs.size(), tag, Time.get_ticks_msec() - t_job])
		await process_frame

	var f := FileAccess.open(path_, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({
			"complete": true,
			"jobs_total": manifest.jobs.size(),
			"jobs_done": out_rows.size(),
			"failures": failures,
			"results": out_rows,
		}, "\t"))
		f.close()
	quit(0 if failures.is_empty() else 1)
