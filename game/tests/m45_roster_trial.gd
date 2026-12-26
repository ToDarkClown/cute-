extends RefCounted
## Comprehensive isolated Trial v4 headless verification harness.
## Uses ONLY real recruitment, farm, unseal, evolution (E1 & E2), treasure, tool, start_wave & tick APIs.
## Zero food grants, zero HP edits, zero fake enemies, zero formal save writes.
const Policy = preload("res://tests/m32_test_policy.gd")
const Routes = preload("res://scripts/garden_guard/s5_routes.gd")
const Raid = preload("res://scripts/garden_guard/s7_counterraid.gd")
const Seals = preload("res://scripts/garden_guard/s7_grain_pads.gd")
const Scout = preload("res://scripts/garden_guard/s7_frontline_outpost.gd")

const PROFILES := [
	{
		"name": "classic_dps_a",
		"style": "spread",
		"roster": ["mushroom", "longneck", "bigmouth", "healer", "mushroom", "longneck", "bigmouth", "mushroom"],
		"routes": ["mushroom_burst", "longneck_pierce", "bigmouth_bump", "healer_relay"],
		"requires": [],
	},
	{
		"name": "classic_sniper_b",
		"style": "forward",
		"roster": ["longneck", "bigmouth", "mushroom", "healer", "longneck", "mushroom", "bigmouth", "longneck"],
		"routes": ["longneck_snipe", "bigmouth_cover", "mushroom_mat", "healer_leaf"],
		"requires": [],
	},
	{
		"name": "fog_control_a",
		"style": "spread",
		"roster": ["fog", "bigmouth", "longneck", "healer", "fog", "mushroom", "longneck", "bigmouth"],
		"routes": ["fog_corridor", "bigmouth_bump", "healer_relay", "longneck_pierce"],
		"requires": ["fog"],
	},
	{
		"name": "bell_buff_b",
		"style": "spread",
		"roster": ["bell", "longneck", "bigmouth", "fog", "bell", "healer", "mushroom", "longneck"],
		"routes": ["bell_watch", "fog_runner", "longneck_snipe", "healer_leaf"],
		"requires": ["bell"],
	},
	{
		"name": "deepseek_bounce_a",
		"style": "spread",
		"roster": ["deepseek", "bigmouth", "bell", "healer", "deepseek", "fog", "longneck", "bigmouth"],
		"routes": ["deepseek_rebound", "bell_duet", "fog_corridor", "bigmouth_bump"],
		"requires": ["deepseek"],
	},
	{
		"name": "claude_trap_b",
		"style": "spread",
		"roster": ["claude", "deepseek", "bigmouth", "healer", "claude", "longneck", "fog", "mushroom"],
		"routes": ["claude_trap", "deepseek_pool", "bigmouth_cover", "healer_leaf"],
		"requires": ["claude"],
	},
	{
		"name": "claude_fold_bell",
		"style": "forward",
		"roster": ["claude", "bell", "bigmouth", "mushroom", "claude", "healer", "deepseek", "longneck"],
		"routes": ["claude_fold", "bell_duet", "mushroom_mat", "bigmouth_cover"],
		"requires": ["claude", "bell"],
	},
	{
		"name": "dual_balanced",
		"style": "dualposts",
		"roster": ["deepseek", "deepseek", "bigmouth", "bigmouth", "longneck", "mushroom", "healer", "claude"],
		"routes": ["deepseek_rebound", "mushroom_burst", "longneck_pierce", "claude_trap"],
		"requires": [],
	},
	{
		"name": "boss_lane_focus",
		"style": "boss_focus",
		"roster": ["deepseek", "claude", "bigmouth", "longneck", "mushroom", "longneck", "fog", "healer"],
		"routes": ["deepseek_rebound", "longneck_pierce", "claude_trap", "fog_corridor"],
		"requires": [],
	},
]

static func _score_pad_v4(m, actor: String, style: String, wi: int, allow_sealed: bool = false, cached_paths: Array = []) -> Dictionary:
	var lay: Dictionary = m.m1_layout()
	var b: Dictionary = m.state.battle
	var best_pid := -1
	var best_score := -INF
	var best_sealed := false
	var high_pad: int = int(b.route.get("highground_pad", -1))
	var base_r: float = float(m.stats(actor).radius)
	var path_pts: Array = cached_paths
	if path_pts.is_empty():
		for path: Array in lay.paths:
			var exp_p: Array = Routes.expand(path)
			var pts := PackedVector2Array()
			for pt: Array in exp_p:
				pts.append(Vector2(60.0 + float(pt[0]) * 56.0, 88.0 + float(pt[1]) * 56.0))
			path_pts.append(pts)
	var cover_pos := PackedVector2Array()
	var cover_r2 := PackedFloat32Array()
	var guard_pos := PackedVector2Array()
	var guard_pri := PackedFloat32Array()
	for placed: Dictionary in b.guardians:
		if placed.hp > 0:
			var gp: Vector2 = m.pad_position(placed.pad)
			cover_pos.append(gp)
			var cr: float = minf(135.0, float(m.guardian_stats(placed).radius))
			cover_r2.append(cr * cr)
			guard_pos.append(gp)
			guard_pri.append(2.4 if placed.actor in ["bigmouth", "claude", "fog", "deepseek"] else 1.8)
	var sealed_set: Dictionary = {}
	if allow_sealed:
		for sp: int in Seals.sealed(b):
			sealed_set[sp] = true
	var escort_cfg: Dictionary = b.get("mechanics", {}).get("escort", {})
	var has_escort: bool = (b.goal.kind == "escort" and not escort_cfg.is_empty())
	var escort_target := Vector2.ZERO
	if has_escort:
		var lane := int(escort_cfg.lane)
		var total: float = m.path_length(lane)
		var prog := 0.5
		if escort_cfg.get("schedule_mode", "") == "seven_waves_four_segments" and escort_cfg.has("wave_plan"):
			var wp: Dictionary = escort_cfg.wave_plan[mini(wi, escort_cfg.wave_plan.size() - 1)]
			prog = float(wp.to_progress)
		else:
			var stops: Array = escort_cfg.get("stops", [])
			if not stops.is_empty():
				prog = float(stops[mini(wi, stops.size() - 1)].progress)
		escort_target = m.enemy_position({"lane": lane, "distance": total * prog})
	var has_outpost: bool = b.has("outpost") and int(b.outpost.hp) > 0
	var op_pos: Vector2 = Scout.point(m) if has_outpost else Vector2.ZERO
	var boss_lane: int = int(m.held_candidate.get("goal", {}).get("special", {}).get("boss_lane", -1)) if b.get("mechanics", {}).has("boss") else -1
	var is_support: bool = actor in ["healer", "bell"]
	var assigned_lane: int=-1
	if style=="dual_react" and path_pts.size()==2 and b.goal.kind=="dual":
		var n:int=b.guardians.filter(func(g):return g.hp>0 and g.actor not in ["healer","bell"]).size()
		assigned_lane=n%2
		if wi>0 and abs(int(b.goal.hp[0])-int(b.goal.hp[1]))>=2:
			assigned_lane=0 if int(b.goal.hp[0])<int(b.goal.hp[1]) else 1
	elif style=="lane_triangle" and path_pts.size()>1:
		var n:int=b.guardians.filter(func(g):return g.hp>0 and g.actor not in ["healer","bell"]).size()
		var order:Array=[0,1,0,0,1,0,1,0]
		assigned_lane=int(order[n%order.size()])
	var is_melee: bool = actor == "bigmouth"
	var is_ctrl: bool = actor in ["fog", "claude", "deepseek"]
	var n_cov: int = cover_pos.size()

	for pid: int in lay.pad_to_cell.size():
		var is_sealed: bool = sealed_set.has(pid)
		if not is_sealed and not m.placement_error(actor, pid).is_empty():
			continue
		if is_sealed and m.m1_cell_state(int(lay.pad_to_cell[pid])) != "sealed":
			continue
		var pos: Vector2 = m.pad_position(pid)
		var radius: float = base_r + (32.0 if pid == high_pad else 0.0)
		var r2: float = radius * radius
		var curr := 0.0
		if is_support:
			for gi in guard_pos.size():
				var d2: float = pos.distance_squared_to(guard_pos[gi])
				if d2 <= r2:
					curr += guard_pri[gi] * (1.1 - 0.25 * sqrt(d2) / maxf(1.0, radius))
			for pts: PackedVector2Array in path_pts:
				var mid: Vector2 = pts[int(pts.size() / 2)]
				curr += maxf(0.0, (240.0 - pos.distance_to(mid)) / 400.0)
		else:
			for li in path_pts.size():
				var pts: PackedVector2Array = path_pts[li]
				var psz: int = pts.size()
				var denom: float = float(maxi(1, psz - 1))
				var unique := 0.0
				var s := 0
				while s < psz:
					var binpos: Vector2 = pts[s]
					var d2: float = pos.distance_squared_to(binpos)
					if d2 <= r2:
						var progress: float = float(s) / denom
						var weight: float = (0.38 + 1.45 * progress) if style != "forward" else (1.45 - 0.55 * progress)
						if is_melee:
							weight *= 1.35 if d2 < 4624.0 else 0.25
						elif is_ctrl:
							weight *= 1.15 if d2 <= r2 * 0.6724 else 0.75
						for ci in n_cov:
							if cover_pos[ci].distance_squared_to(binpos) < cover_r2[ci]:
								weight *= 0.84
						unique += weight * (1.12 - 0.22 * sqrt(d2) / maxf(1.0, radius))
					if s == psz - 1:
						break
					s = mini(psz - 1, s + 2)
				# Players reading the W1 Boss Alert know which entrance the boss uses and reinforce it from W3+
				var lane_mult: float = 1.0
				if assigned_lane>=0:
					lane_mult=5.4 if li==assigned_lane else 0.12
				elif style == "dualposts" and b.goal.kind == "dual":
					var sworn_lane: int = b.guardians.filter(func(g): return g.hp > 0 and g.actor not in ["healer", "bell"]).size() % maxi(1, path_pts.size())
					lane_mult = 4.5 if li == sworn_lane else 0.12
				elif style == "boss_focus" and boss_lane >= 0:
					lane_mult = 2.4 if (li == boss_lane and wi >= 3) else 1.0
				elif boss_lane >= 0 and li == boss_lane and wi >= 2:
					lane_mult = 1.65
				curr += lane_mult * unique / maxf(0.6, float(psz) / 48.0)
			if has_escort:
				curr += maxf(0.0, (220.0 - pos.distance_to(escort_target)) / 42.0)
			if has_outpost and pos.distance_squared_to(op_pos) <= (radius + 24.0) * (radius + 24.0):
				curr += 2.2
			if pid == high_pad and not is_melee:
				curr += 1.2
		if is_sealed:
			curr -= 1.8
		if curr > best_score:
			best_score = curr
			best_pid = pid
			best_sealed = is_sealed
	return {"pid": best_pid, "score": best_score, "sealed": best_sealed}

static func _choose_cards_v4(t, m, preferred_routes: Array, roster: Array, focus_only:bool=false) -> Array:
	var b: Dictionary = m.state.battle
	var payouts: Array = []
	for _x in 12:
		if b.phase != "reward":
			break
		var source: String = b.reward_queue[0].source
		var chosen := ""
		var route_opts: Array = m.current_route_options()
		# First try explicitly preferred evolution branches for this profile
		for want: String in preferred_routes:
			if want in route_opts:
				chosen = want
				break
		# Dedicated proof profile may legally pass an offered direction rather
		# than selecting the opposite path and thus locking itself out.
		if focus_only and chosen=="" and not route_opts.is_empty():
			var passed:bool=m.decline_balance_reward(source)
			payouts.append([source,"PASS_FOCUS",passed])
			t.verify(passed,"legal focus policy decline "+source)
			if not passed:break
			continue
		# Next try any branch matching this profile's roster
		if chosen == "":
			for actor: String in roster:
				for k: String in route_opts:
					if m.route_info(k).actor == actor:
						chosen = k
						break
				if chosen != "":
					break
		# Next try any offered route
		if chosen == "" and not route_opts.is_empty():
			chosen = route_opts[0]
		# Otherwise pick normal balance cards
		if chosen == "":
			for n: String in ["field_rations", "repair", "herbs"]:
				if n in b.candidates:
					chosen = n
					break
		if chosen == "" and not b.candidates.is_empty():
			chosen = b.candidates[0]
		var ok: bool = m.choose_upgrade(chosen, source) if chosen != "" else m.decline_balance_reward(source)
		payouts.append([source, chosen, ok])
		t.verify(ok, "legal v4 reward " + source)
		if not ok:
			break
	return payouts

static func run_profile(t, c: Dictionary, profile: Dictionary) -> Dictionary:
	var m = t.model_for(c.qid, "N")
	if m == null:
		return {"error": "model_refused", "profile": profile.name}
	var b: Dictionary = m.state.battle
	var lay: Dictionary = m.m1_layout()
	var style: String = profile.style
	var roster: Array = profile.roster
	var pref_routes: Array = profile.routes

	var budget_mode: String = str(profile.get("budget_policy", "classic"))
	var first_eligible := -1
	var tier_unit_ticks: Array = [0,0,0]
	var branch_action_at_tier: Dictionary = {}
	var seen_seq := -1
	var field_tools:bool=bool(profile.get("field_tools",false))
	var cast_history:Array=[]
	var pulse_receivers:Dictionary={}
	var first_3_spends: Array = []
	var placements: Array = []
	var evolutions: Array = []
	var unseals: Array = []
	var treasures_broken: Array = []
	var guardian_metrics: Dictionary = {}
	var enemy_threats: Dictionary = {}
	var spawn_hp_bins:Dictionary={}
	var boss_timeline: Dictionary = {}
	var escort_waves: Array = []
	var waves_summary: Array = []
	var leaks_total := 0
	var high_pad: int = int(b.route.get("highground_pad", -1))
	var cached_paths: Array = []
	for path: Array in lay.paths:
		var exp_p: Array = Routes.expand(path)
		var pts := PackedVector2Array()
		for pt: Array in exp_p:
			pts.append(Vector2(60.0 + float(pt[0]) * 56.0, 88.0 + float(pt[1]) * 56.0))
		cached_paths.append(pts)

	if field_tools and m.tool_open("store_bolt") and m.tool_open("whistle_focus"):
		m.equip_tools(["whistle_focus","store_bolt"])
	elif m.tool_open("whistle_focus") and m.tool_open("radish_aid"):
		m.equip_tools(["whistle_focus", "radish_aid"])

	for wi in m.level().waves.size():
		b = m.state.battle
		if b.phase != "prep":
			break
		var w_actions: Array = []
		var opening_food: int = b.food
		var pending_receipts: int = b.get("v5_harvest_receipts", []).size()
		var tool_spend := 0
		var skipped_harvest := false
		if Raid.awaiting(b):
			var pick_side := "south" if style == "forward" else "north"
			Raid.choose(m, pick_side)
			Raid.arrive(m)
			b = m.state.battle
			w_actions.append(["counterraid", pick_side])
		var missed_plot := -1
		if bool(profile.get("miss_one",false)) and wi==2:
			for idx in b.plots.size():
				if m.mature(idx):
					missed_plot=idx
					skipped_harvest=true
					break
		Policy.tend(m, wi, style, w_actions,missed_plot)
		if first_eligible < 0 and b.food >= int(m.PRICE) and b.guardians.any(func(g):return m.eligible(g)):
			first_eligible=wi+1

		# 1. Try E1 & E2 evolution first in mid/late waves when routes are active so E1/E2 actually happen!
		if wi >= 1 and budget_mode != "army" and (budget_mode!="hybrid" or wi%2==0):
			var evolve_budget := 2 if wi >= 3 and budget_mode!="hybrid" else 1
			for _ev_i in evolve_budget:
				# Prefer tier-1 -> tier-2 (E2) when eligible so E2 gets genuine coverage, then E1!
				var cand_guards: Array = b.guardians.filter(func(g): return g.hp > 0 and m.eligible(g))
				cand_guards.sort_custom(func(a, z): return m.tier(a.id) > m.tier(z.id))
				var evolved := false
				for g: Dictionary in cand_guards:
					var q: Array = m.quote(g.id)
					if q.is_empty():
						continue
					var cost := int(m.PRICE)
					if b.food < cost:
						continue
					var before_f: int = b.food
					if m.train(q):
						var t_now: int = m.tier(g.id)
						var r_id: String = m.route_for(g.id)
						var ev_rec := [wi + 1, g.actor, r_id, t_now, before_f - b.food, b.food]
						evolutions.append(ev_rec)
						w_actions.append(["evolve", g.actor, r_id, t_now, before_f - b.food])
						if first_3_spends.size() < 3:
							first_3_spends.append([wi + 1, "evolve_t%d" % t_now, g.actor + ":" + r_id, before_f - b.food, b.food])
						evolved = true
						break
				if not evolved:
					break

		# 2. Recruit guardians following profile roster (with sealed-pad unlock consideration)
		var desired: int = int(profile.get("opening_cap",3)) + 2 * wi
		var alive_now: int = b.guardians.filter(func(g): return g.hp > 0).size()
		for nn in range(alive_now, desired):
			var want_actor: String = roster[nn % roster.size()]
			var candidates_list: Array = [want_actor]
			for fb: String in roster:
				if fb not in candidates_list:
					candidates_list.append(fb)
			for fb: String in ["longneck", "mushroom", "bigmouth", "healer", "fog", "bell", "deepseek", "claude"]:
				if fb not in candidates_list:
					candidates_list.append(fb)
			var placed := false
			for actor: String in candidates_list:
				if field_tools and wi>=2 and b.food<int(m.definition(actor).cost)+int(m.ACTIVE_SKILL_FOOD_COST):continue
				if not m.can_recruit(actor) or actor not in m.state.profile.unlocked:
					continue
				var cost: int = int(m.definition(actor).cost)
				if b.food < cost:
					continue
				# Don't place healer/bell as first unit before any attacker
				if actor in ["healer", "bell"] and not b.guardians.any(func(g): return g.hp > 0 and g.actor not in ["healer", "bell"]):
					continue
				var can_unseal: bool = (b.food >= cost + 2 and not Seals.sealed(b).is_empty())
				var pick := _score_pad_v4(m, actor, style, wi, can_unseal, cached_paths)
				if pick.pid < 0:
					continue
				if pick.sealed:
					var sb_before: int = b.food
					var unlock_err: String = Seals.buy(m, pick.pid)
					if unlock_err.is_empty():
						var scell: int = lay.pad_to_cell[pick.pid]
						unseals.append([wi + 1, scell, sb_before - b.food])
						w_actions.append(["unseal", scell, sb_before - b.food])
						if first_3_spends.size() < 3:
							first_3_spends.append([wi + 1, "unseal", str(scell), sb_before - b.food, b.food])
					else:
						continue
				if b.food < cost:
					continue
				var f_before: int = b.food
				if m.place(actor, pick.pid):
					var cell: int = lay.pad_to_cell[pick.pid]
					placements.append([wi + 1, actor, cell, pick.pid == high_pad, f_before - b.food])
					w_actions.append(["recruit", actor, cell, f_before - b.food])
					if first_3_spends.size() < 3:
						first_3_spends.append([wi + 1, "recruit", actor + "@" + str(cell), f_before - b.food, b.food])
					placed = true
					break
			if not placed:
				break

		# Track escort pre-wave state
		var cart_before: Dictionary = b.goal.get("cart", {}).duplicate(true) if b.goal.kind == "escort" else {}
		var mech_log0: Array = b.report.get("mechanics", [])
		var prev_mech_n: int = mech_log0.size()
		var left_before: Dictionary = m.left.duplicate()

		if not m.start_wave():
			t.verify(false, "roster_trial cannot start W%d (%s/%s): %s" % [wi + 1, c.id, profile.name, str(m.last_error)])
			break

		var ticks := 0
		var w_leaks := 0
		var w_kills := 0
		var boss_enter_tick := -1
		var boss_uid := -1
		var boss_alone_ticks := 0
		var boss_damage_ticks := 0
		var boss_prev_hp := -1
		var boss_dist_prev:=-1.0
		var measured_speed:Array[float]=[]
		var boss_original_speed:=0.0
		var boss_queue_size:int=m.wave_queue().size()
		var boss_first_hit := -1
		var boss_max_dist := 0.0
		var boss_p2_tick := -1
		var boss_kill_tick := -1
		var last_minion_kill_tick := -1
		var boss_skills := 0
		var amb_track: Dictionary = {} # source_idx/key -> record
		var amb_uids:Dictionary={}
		var contacts_cursor:int=b.report.get("contacts",[]).size()
		var cart_arrive_tick := -1
		var cart_complete_tick := -1
		var enemy_actors_seen: Dictionary = {}

		while b.phase == "battle" and ticks < 8000:
			if m.order == "" and ticks % 35 == 0:
				for key: String in ["box", "hay", "vault"]:
					if m.left.get(key, 0) > 0 and m.command_box(b.id, b.wave, key):
						break
			for e: Dictionary in b.enemies:
				if not enemy_actors_seen.has(e.id):
					preload("res://tests/m45_v5_spawn_observation.gd").observe(m,b,e,spawn_hp_bins)
					enemy_actors_seen[e.id] = str(e.actor)
					if not enemy_threats.has(e.actor):
						enemy_threats[e.actor] = {"spawned": 0, "leaks": 0, "ranged_hits": 0, "ember_hits": 0, "burrows": 0, "warnings":0, "ember_guard_hp":0, "shell_guard_hp":0}
					enemy_threats[e.actor].spawned += 1
				if e.has("boss"):
					boss_uid=int(e.id)
					boss_original_speed=float(m.definition(e.actor,false).speed)
					if boss_dist_prev>=0 and float(e.distance)>boss_dist_prev:
						measured_speed.append((float(e.distance)-boss_dist_prev)/float(m.STEP))
					boss_dist_prev=float(e.distance)
					if int(b.spawn_cursor)>=boss_queue_size and b.enemies.size()==1:boss_alone_ticks+=1
					if boss_prev_hp>=0 and int(e.hp)<boss_prev_hp:boss_damage_ticks+=1
					boss_prev_hp=int(e.hp)
					boss_max_dist = maxf(boss_max_dist, float(e.distance))
					if boss_enter_tick < 0:
						boss_enter_tick = ticks
					if int(e.boss.phase) == 2 and boss_p2_tick < 0:
						boss_p2_tick = ticks
					if int(e.hp) < int(e.max_hp) and boss_first_hit < 0:
						boss_first_hit = ticks
					# Use normal paid whistle_focus on boss when affordable and available
					if "whistle_focus" in b.tools and b.commands_left > 0 and b.food >= m.ACTIVE_SKILL_FOOD_COST and b.get("focus_until", 0) <= b.tick and boss_first_hit >= 0:
						var prior: int = b.food
						m.use_tool("whistle_focus", m.enemy_position(e), e.id)
						tool_spend += prior-int(b.food)
			if field_tools and ticks%12==0 and b.commands_left>0 and b.food>=m.ACTIVE_SKILL_FOOD_COST:
				var before_tool:int=b.food
				var used:=""
				if "store_bolt" in b.tools and b.goal.kind=="dual":
					for k in 2:
						if int(b.goal.hp[k])<=int(profile.get("repair_below",3)) and m.use_tool("store_bolt",preload("res://scripts/garden_guard/s5_campaign_skills.gd").objective_feedback(m,k)):
							used="store_bolt";break
				if used=="" and not profile.get("repair_only",false) and "whistle_focus" in b.tools:
					var mark:Dictionary={};var far_progress:=0.4
					for e:Dictionary in b.enemies:
						var now:float=float(e.distance)/maxf(1,m.path_length(int(e.lane)))
						if now>far_progress and m.targetable(e):
							mark=e;far_progress=now
					if not mark.is_empty() and m.use_tool("whistle_focus",m.enemy_position(mark),mark.id):
						used="whistle_focus"
				if used!="":
					tool_spend+=before_tool-int(b.food)
					cast_history.append([wi+1,ticks,used,before_tool-int(b.food)])
			var prev_b_tick: int = b.tick
			m.events.clear()
			m.tick()
			ticks += 1

			# Track actual paid tiers in battle, not card offers. route_events sequence is monotonic, bounded by the model.
			if budget_mode!="classic":
				for live_g:Dictionary in b.guardians:
					if live_g.hp>0:tier_unit_ticks[clampi(m.tier(live_g.id),0,2)]+=1
			if not m.route_events.is_empty():
				for ri in range(m.route_events.size()-1,-1,-1):
					var re:Dictionary=m.route_events[ri]
					if int(re.seq)<=seen_seq:break
					if str(re.route)!="" and str(re.kind) not in ["learn_route","train"]:
						var key: String="%s/%s/%s"%[re.route,re.get("tier",0),re.kind]
						branch_action_at_tier[key]=int(branch_action_at_tier.get(key,0))+1
				seen_seq=int(m.route_events[-1].seq)

			# Inspect real battle events
			for ev: Dictionary in m.events:
				var ek: String = str(ev.get("kind", ""))
				if ek=="bell_pulse" and str(ev.get("effect",""))=="attack_up" and bool(profile.get("focus_only",false)):
					for tid in ev.get("targets",[]):
						var g=m.unit(int(tid))
						if not g.is_empty() and g.has("pad"):
							var pk:String="%d>%d/%s"%[ev["from"],int(tid),g.actor]
							pulse_receivers[pk]=int(pulse_receivers.get(pk,0))+1
				if ek == "leak":
					w_leaks += 1
					leaks_total += 1
					var ea: String = str(enemy_actors_seen.get(int(ev.get("enemy_id", -1)), "unknown"))
					if enemy_threats.has(ea):
						enemy_threats[ea].leaks += 1
				elif ek=="retreat" and ev.has("elite"):
					# Native v2 emits retreat for both sides; only an enemy receipt has elite.
					w_kills+=1
					if int(ev.id)==boss_uid:boss_kill_tick=ticks
					else:last_minion_kill_tick=ticks
				elif ek == "s5_throw_hit":
					if enemy_threats.has("shell_thrower"):
						enemy_threats["shell_thrower"].ranged_hits += 1
						enemy_threats["shell_thrower"].shell_guard_hp+=int(ev.get("hp_lost",0))
				elif ek == "ember_impact":
					if enemy_threats.has("chestnut_slinger"):
						enemy_threats["chestnut_slinger"].ember_hits += 1
				elif ek=="enemy_skill_cue":
					var threat_actor:=str(ev.get("actor",""))
					if enemy_threats.has(threat_actor):
						if ev.get("phase","")=="warn":enemy_threats[threat_actor].warnings+=1
						if threat_actor=="burrow_mole" and ev.get("phase","")=="flight" and ev.get("effect","")=="burrow":
							enemy_threats[threat_actor].burrows+=1
				elif ek=="hit":
					var receipt:Dictionary=ev.get("t10_receipt",{})
					if receipt.get("actor","")=="chestnut_slinger" and receipt.get("action","")=="ember" and receipt.get("guardian_target",false) and enemy_threats.has("chestnut_slinger"):
						enemy_threats.chestnut_slinger.ember_guard_hp+=int(receipt.get("hp",0))
				# Guardian impact metrics
				var from_id: int = int(ev.get("from", -1))
				if from_id >= 0:
					var g: Dictionary = m.unit(from_id)
					if not g.is_empty():
						var ga: String = str(g.actor)
						if not guardian_metrics.has(ga):
							guardian_metrics[ga] = {"hits": 0, "damage": 0, "real_hp_damage":0,"shield_damage":0,"blocks": 0, "heals": 0, "shields": 0, "slows": 0, "pushes": 0}
						var gm: Dictionary = guardian_metrics[ga]
						if ek == "hit" and int(ev.get("amount", 0)) > 0:
							gm.hits += 1
							gm.damage += int(ev.amount)
							if enemy_actors_seen.has(int(ev.get("to",-1))):
								gm.real_hp_damage+=int(ev.get("t10_receipt",{}).get("hp",0))
								gm.shield_damage+=int(ev.get("t10_receipt",{}).get("shield",0))
						elif ek == "s5_block":
							gm.blocks += 1
						elif ek == "heal" and int(ev.get("amount", 0)) > 0:
							gm.heals += int(ev.amount)
						elif ek in ["s5_shield", "shield"]:
							gm.shields += int(ev.get("amount", 1))
						elif ek in ["s5_slow", "fog_slow"]:
							gm.slows += 1
						elif ek in ["s5_push", "knockback"]:
							gm.pushes += 1

			# Inspect mechanics log incrementally for escort & boss
			var mech_log: Array = b.report.get("mechanics", [])
			for mi in range(prev_mech_n, mech_log.size()):
				var mev: Dictionary = mech_log[mi]
				var mk: String = str(mev.get("kind", ""))
				if mk == "boss_skill" or mk == "boss_warning":
					boss_skills += 1
				elif mk == "boss_defeated" and boss_kill_tick < 0:
					boss_kill_tick = ticks
				elif mk == "ambush_warning":
					var akey := "%d:%.4f:%s" % [wi + 1, float(mev.progress), str(mev.enemy)]
					amb_track[akey] = {
						"wave": wi + 1,
						"enemy": str(mev.enemy),
						"progress": float(mev.progress),
						"warning_tick": int(mev.tick),
						"cart_dist_warn": float(b.goal.cart.distance),
						"spawn_tick": -1,
						"cart_dist_spawn": -1.0,
						"road_gap_px": -1.0,
						"world_dist_px": -1.0,
						"first_cart_hit_tick": -1,
					}
				elif mk == "ambush_spawn":
					var akey := "%d:%.4f:%s" % [wi + 1, float(mev.progress), str(mev.enemy)]
					var lane_len: float = m.path_length(m.escort_lane())
					var s_dist: float = float(mev.progress) * lane_len
					var c_dist: float = float(b.goal.cart.distance)
					var w_dist: float = m.enemy_position({"lane": m.escort_lane(), "distance": s_dist}).distance_to(m.enemy_position({"lane": m.escort_lane(), "distance": c_dist}))
					if not amb_track.has(akey):
						amb_track[akey] = {"wave": wi + 1, "enemy": str(mev.enemy), "progress": float(mev.progress), "warning_tick": -1, "cart_dist_warn": -1.0, "first_cart_hit_tick": -1}
					amb_track[akey].spawn_tick = int(mev.tick)
					# The official mechanics log records the species, not the ID; use the
					# newly spawned real cart_hunter at this ambush marker and match
					# subsequent cart damage by the authoritative contact enemy ID.
					var nearest_uid:=-1
					var near_dist:=12.0
					for hunter:Dictionary in b.enemies:
						if not hunter.get("cart_hunter",false) or hunter.actor!=mev.enemy or amb_uids.has(hunter.id) or enemy_actors_seen.has(hunter.id):continue
						var dd:float=absf(float(hunter.distance)-s_dist)
						if dd<=near_dist:near_dist=dd;nearest_uid=int(hunter.id)
					amb_track[akey].enemy_uid=nearest_uid
					if nearest_uid>=0:amb_uids[nearest_uid]=akey
					amb_track[akey].cart_dist_spawn = c_dist
					amb_track[akey].road_gap_px = roundf(absf(s_dist - c_dist) * 10.0) / 10.0
					amb_track[akey].world_dist_px = roundf(w_dist * 10.0) / 10.0
				elif mk == "cart_stop" and cart_arrive_tick < 0:
					cart_arrive_tick = prev_b_tick
				elif mk in ["cart_stage", "cart_delivery", "cart_hold_done"] and cart_complete_tick < 0:
					cart_complete_tick = prev_b_tick
			prev_mech_n = mech_log.size()
			var contacts:Array=b.report.get("contacts",[])
			for ci in range(contacts_cursor,contacts.size()):
				var co:Dictionary=contacts[ci]
				var uid:int=int(co.get("enemy",-1))
				if amb_uids.has(uid):
					var rec:Dictionary=amb_track[amb_uids[uid]]
					if int(rec.first_cart_hit_tick)<0:rec.first_cart_hit_tick=int(co.tick)
			contacts_cursor=contacts.size()

		# Check broken treasures this wave
		for tk: String in left_before:
			if int(left_before[tk]) > 0 and int(m.left.get(tk, 0)) == 0:
				treasures_broken.append([wi + 1, tk, m.treasure_coin(tk)])

		if wi == 5 and b.get("mechanics", {}).has("boss"):
			measured_speed.sort()
			var blane := int(c.goal.special.get("boss_lane", 0))
			var blen: float = maxf(1.0, m.path_length(blane))
			boss_timeline = {
				"boss_hp": int(b.mechanics.boss.hp),
				"boss_speed_scale": float(m.trial_boss_speed_scale),
				"enter_tick": boss_enter_tick,
				"first_hit_tick": boss_first_hit,
				"max_dist_px": roundf(boss_max_dist * 10.0) / 10.0,
				"max_progress_pct": roundf(boss_max_dist / blen * 1000.0) / 10.0,
				"phase2_tick": boss_p2_tick,
				"kill_tick": boss_kill_tick,
				"last_minion_kill_tick": last_minion_kill_tick,
				"idle_tail_ticks": maxi(0, boss_kill_tick - last_minion_kill_tick) if (boss_kill_tick >= 0 and last_minion_kill_tick >= 0) else 0,
				"boss_skills": boss_skills,
				"boss_only_after_final_spawn_ticks":boss_alone_ticks,
				"real_damage_ticks":boss_damage_ticks,
				"actual_boss_lane":blane,"actual_length_px":blen,
				"base_actor_speed":boss_original_speed,"moving_frames":measured_speed.size(),
				"observed_moving_speed_p50":measured_speed[measured_speed.size()>>1] if not measured_speed.is_empty() else null,
				"observed_moving_speed_max":measured_speed[-1] if not measured_speed.is_empty() else null,
				"boss_defeated": bool(b.goal.get("boss_defeated", false)),
				"wave6_ticks": ticks,
				"wave6_leaks": w_leaks,
			}

		if b.goal.kind == "escort":
			var cfg: Dictionary = b.mechanics.escort
			var mode_str := "legacy_drive"
			var s_idx: int = wi
			if cfg.get("schedule_mode", "") == "seven_waves_four_segments" and wi < cfg.get("wave_plan", []).size():
				mode_str = str(cfg.wave_plan[wi].mode)
				s_idx = int(cfg.wave_plan[wi].station_index)
			var amb_list: Array = []
			for akey in amb_track:
				var row: Dictionary = amb_track[akey]
				row["time_to_hit_s"] = roundf(float(row.first_cart_hit_tick - row.spawn_tick) * 0.05 * 100.0) / 100.0 if (row.first_cart_hit_tick >= 0 and row.spawn_tick >= 0) else null
				amb_list.append(row)
			escort_waves.append({
				"wave": wi + 1,
				"mode": mode_str,
				"station_index": s_idx,
				"start_dist": roundf(float(cart_before.get("distance", 0.0)) * 10.0) / 10.0,
				"end_dist": roundf(float(b.goal.cart.distance) * 10.0) / 10.0,
				"arrive_tick": cart_arrive_tick,
				"complete_tick": cart_complete_tick,
				"wave_ticks": ticks,
				"cart_hp_before": int(cart_before.get("hp", 0)),
				"cart_hp_after": int(b.goal.cart.hp),
				"warehouse_hp": int(b.hp),
				"ambushes": amb_list,
			})

		var rewards := _choose_cards_v4(t, m, pref_routes, roster,bool(profile.get("focus_only",false)))
		b = m.state.battle
		if b.phase == "goal":
			Policy.tend(m, wi, style, w_actions)
			m.complete_goal()
		var ledger:Dictionary={"opening":opening_food,"harvest":0,"recruit":0,"unseal":0,"E1":0,"E2":0,"tools":tool_spend,"closing":int(b.food),"deployed_cells":b.guardians.filter(func(g):return g.hp>0).size(),"harvest_skipped":skipped_harvest}
		for action:Array in w_actions:
			match str(action[0]):
				"harvest":ledger.harvest+=int(action[2])
				"recruit":ledger.recruit+=int(action[3])
				"unseal":ledger.unseal+=int(action[2])
				"evolve":ledger["E"+str(action[3])]+=int(action[4])
		ledger["other_net"]=int(b.food)-opening_food-int(ledger.harvest)+int(ledger.recruit)+int(ledger.unseal)+int(ledger.E1)+int(ledger.E2)+tool_spend
		ledger["harvest_receipts"]=b.get("v5_harvest_receipts",[]).slice(pending_receipts)
		waves_summary.append({
			"ledger":ledger,
			"wave": wi + 1,
			"ticks": ticks,
			"kills": w_kills,
			"leaks": w_leaks,
			"hp": b.hp,
			"food": b.food,
			"phase": b.phase,
			"rewards": rewards,
		})

	m.settle_trial()
	var e1_first := -1
	var e2_first := -1
	var e1_n := 0
	var e2_n := 0
	for ev_rec: Array in evolutions:
		if int(ev_rec[3]) == 1:
			e1_n += 1
			if e1_first < 0:
				e1_first = int(ev_rec[0])
		elif int(ev_rec[3]) == 2:
			e2_n += 1
			if e2_first < 0:
				e2_first = int(ev_rec[0])

	var special_goal: Dictionary = {"kind": c.goal.kind}
	if b.has("outpost"):
		special_goal["outpost"] = m.outpost_reward_status()
	if not boss_timeline.is_empty():
		special_goal["boss"] = boss_timeline
	if not escort_waves.is_empty():
		special_goal["escort"] = {"cart": b.goal.cart.duplicate(true), "waves": escort_waves}
	if b.goal.kind == "dual":
		special_goal["dual_hp"] = b.goal.hp.duplicate()

	return {
		"id": c.id,
		"qid": c.qid,
		"profile": profile.name,
		"range_mode": m.range_mode,
		"phase": b.phase,
		"hp": b.hp,
		"food_end": b.food,
		"paid_treasure": m.paid,
		"waves_cleared": waves_summary.size(),
		"leaks_total": leaks_total,
		"chosen_routes": m.chosen_routes.duplicate(true),
		"first_3_spends": first_3_spends,
		"placements": placements,
		"evolutions": evolutions,
		"first_affordable_wave":first_eligible,
		"tier_unit_ticks":tier_unit_ticks,
		"route_triggers_by_tier":branch_action_at_tier,
		"route_totals":m.route_totals.duplicate(true),
		"challenge_paid_casts":cast_history,
		"actual_bell_speedup_targets":pulse_receivers,
		"e1_first_wave": e1_first,
		"e2_first_wave": e2_first,
		"e1_count": e1_n,
		"e2_count": e2_n,
		"unseals": unseals,
		"treasures_broken": treasures_broken,
		"guardian_metrics": guardian_metrics,
		"enemy_threats": enemy_threats,
		"spawn_hp_bins":spawn_hp_bins,
		"special_goal": special_goal,
		"waves": waves_summary,
	}

static func run_roster_suite(t, c: Dictionary, only_names: Array = []) -> Array:
	var probe_m = t.model_for(c.qid, "N")
	if probe_m == null:
		return []
	var unlocked: Array = probe_m.state.profile.unlocked.duplicate()
	var results: Array = []
	for prof: Dictionary in PROFILES:
		if not only_names.is_empty() and str(prof.name) not in only_names:
			continue
		var ok_req := true
		for req: String in prof.requires:
			if req not in unlocked or not probe_m.can_recruit(req):
				ok_req = false
				break
		if not ok_req:
			continue
		results.append(run_profile(t, c, prof))
	return results

## Dedicated Item ④ Q13-A pre-fork single-point vs split-bank real combat verification.
static func run_q13_audit(t, c: Dictionary) -> Dictionary:
	var out: Dictionary = {"id": c.id, "single_point": [], "split_defense": []}
	var single_cases := [
		["longneck", 51], ["mushroom", 51], ["deepseek", 51],
		["longneck", 62], ["mushroom", 62], ["deepseek", 62],
		["longneck", 64], ["mushroom", 64],
		["longneck", 34], ["mushroom", 34],
	]
	for pair: Array in single_cases:
		var actor: String = pair[0]
		var cell: int = pair[1]
		var m = t.model_for(c.qid, "N")
		if m == null:
			continue
		var lay: Dictionary = m.m1_layout()
		var pid: int = lay.pad_to_cell.find(cell)
		if pid < 0 or not m.can_recruit(actor) or not m.placement_error(actor, pid).is_empty():
			continue
		m.place(actor, pid)
		var g: Dictionary = m.state.battle.guardians[0]
		var rad: float = float(m.guardian_stats(g).radius)
		var b: Dictionary = m.state.battle
		if not m.start_wave():
			continue
		var first_hit_north := -1
		var first_hit_south := -1
		var hits_north := 0
		var hits_south := 0
		var dmg_north := 0
		var dmg_south := 0
		var leaks_north := 0
		var leaks_south := 0
		var enemy_lane: Dictionary = {}
		var ticks := 0
		while b.phase == "battle" and ticks < 4000:
			for e: Dictionary in b.enemies:
				enemy_lane[e.id] = int(e.lane)
			m.events.clear()
			m.tick()
			ticks += 1
			for ev: Dictionary in m.events:
				if ev.kind == "hit" and int(ev.get("from", -1)) == g.id and int(ev.get("amount", 0)) > 0:
					var el := int(enemy_lane.get(int(ev.get("to", -1)), -1))
					if el in [0, 2]:
						hits_north += 1
						dmg_north += int(ev.amount)
						if first_hit_north < 0:
							first_hit_north = ticks
					elif el in [1, 3]:
						hits_south += 1
						dmg_south += int(ev.amount)
						if first_hit_south < 0:
							first_hit_south = ticks
				elif ev.kind == "leak":
					if int(ev.lane) in [0, 2]:
						leaks_north += 1
					else:
						leaks_south += 1
		out.single_point.append({
			"actor": actor,
			"cell": cell,
			"xy": [cell % 15, floori(cell / 15.0)],
			"highground": pid == int(b.route.get("highground_pad", -1)),
			"range_mode": m.range_mode,
			"actual_radius": rad,
			"w1_ticks": ticks,
			"first_hit_north": first_hit_north,
			"first_hit_south": first_hit_south,
			"hits_north": hits_north,
			"hits_south": hits_south,
			"dmg_north": dmg_north,
			"dmg_south": dmg_south,
			"leaks_north": leaks_north,
			"leaks_south": leaks_south,
			"covers_both_entrances_in_combat": (hits_north > 0 and hits_south > 0),
			"hp_after_w1": b.hp,
		})
	# Split defense opening comparison (2 affordable guards covering north & south separately)
	var split_openings := [
		{"name": "split_34_64", "units": [["longneck", 34], ["longneck", 64]]},
		{"name": "split_51_64", "units": [["longneck", 51], ["longneck", 64]]},
		{"name": "split_62_76", "units": [["longneck", 62], ["longneck", 76]]},
	]
	for sp: Dictionary in split_openings:
		var m = t.model_for(c.qid, "N")
		var lay: Dictionary = m.m1_layout()
		var b: Dictionary = m.state.battle
		for u: Array in sp.units:
			var pid: int = lay.pad_to_cell.find(int(u[1]))
			if pid >= 0 and m.placement_error(u[0], pid).is_empty():
				m.place(u[0], pid)
		m.start_wave()
		var ticks := 0
		var leaks := 0
		while b.phase == "battle" and ticks < 4000:
			m.events.clear()
			m.tick()
			ticks += 1
			for ev: Dictionary in m.events:
				if ev.kind == "leak":
					leaks += 1
		out.split_defense.append({
			"name": sp.name,
			"units": sp.units,
			"range_mode": m.range_mode,
			"w1_ticks": ticks,
			"w1_leaks": leaks,
			"hp_after_w1": b.hp,
			"food_after_w1": b.food,
		})
	return out

## Dedicated Item ③ Outpost protect / give-up / no-duplicate-claim settlement audit.
static func run_outpost_audit(t, c: Dictionary) -> Dictionary:
	var out: Dictionary = {"id": c.id, "protect_run": {}, "duplicate_claim_check": {}, "giveup_run": {}}
	# 1. Run protect path + call real settle() to verify exact bonus and claim_key, then restart & verify no double-claim
	var m = t.model_for(c.qid, "N")
	if m == null:
		return out
	var b: Dictionary = m.state.battle
	var initial_status: Dictionary = m.outpost_reward_status()
	# Play with classic_sniper_b / forward priority targeting upstream of outpost
	var lay: Dictionary = m.m1_layout()
	var spec: Dictionary = c.goal.outpost
	var approach_cells: Array = spec.get("approach_feet", [])
	var guard_cells: Array = spec.get("guard_feet", [])
	for wi in m.level().waves.size():
		b = m.state.battle
		if b.phase != "prep":
			break
		var acts: Array = []
		Policy.tend(m, wi, "forward", acts)
		if wi == 0:
			for k in approach_cells + guard_cells:
				var pid: int = lay.pad_to_cell.find(int(k))
				if pid >= 0 and m.placement_error("longneck", pid).is_empty() and b.food >= int(m.definition("longneck").cost):
					m.place("longneck", pid)
		var desired: int = 3 + 2 * wi
		for _n in range(b.guardians.filter(func(g): return g.hp > 0).size(), desired):
			var actor := "longneck" if b.food >= int(m.definition("longneck").cost) else "bigmouth"
			var pick := _score_pad_v4(m, actor, "forward", wi, false)
			if pick.pid >= 0 and b.food >= int(m.definition(actor).cost):
				m.place(actor, pick.pid)
			else:
				break
		if wi >= 1:
			for g: Dictionary in b.guardians:
				if g.hp > 0 and m.eligible(g) and m.train(m.quote(g.id)):
					break
		if not m.start_wave():
			break
		var ticks := 0
		while b.phase == "battle" and ticks < 8000:
			m.tick()
			ticks += 1
		_choose_cards_v4(t, m, ["longneck_snipe", "bigmouth_cover"], ["longneck", "bigmouth", "healer"])
		b = m.state.battle
		if b.phase == "goal":
			m.complete_goal()
	var settled_ok: bool = m.settle() if b.phase == "victory" else false
	var after_settle: Dictionary = m.outpost_reward_status()
	out.protect_run = {
		"initial": initial_status,
		"phase": b.phase,
		"hp": b.hp,
		"settled": settled_ok,
		"after_settle": after_settle,
	}
	# Verify restart in same isolated profile cannot claim outpost reward a second time!
	if b.phase == "victory" and bool(after_settle.get("claimed", false)):
		var restarted: bool = m.restart_campaign()
		var after_restart: Dictionary = m.outpost_reward_status()
		out.duplicate_claim_check = {
			"restarted": restarted,
			"claimed_persists": bool(after_restart.get("claimed", false)),
			"award_now_after_restart": int(after_restart.get("award_now", -1)),
			"no_duplicate_claim": (restarted and bool(after_restart.get("claimed", false)) and int(after_restart.get("award_now", -1)) == 0),
		}
		t.verify(out.duplicate_claim_check.no_duplicate_claim, "outpost reward never double-claims after restart")

	# 2. Give-up outpost path (deploy strictly rear near warehouse so outpost falls while warehouse survives!)
	var m2 = t.model_for(c.qid, "N")
	var b2: Dictionary = m2.state.battle
	var lay2: Dictionary = m2.m1_layout()
	var home_pos: Vector2 = m2.enemy_position({"lane": 0, "distance": m2.path_length(0)})
	for wi in m2.level().waves.size():
		b2 = m2.state.battle
		if b2.phase != "prep":
			break
		var acts2: Array = []
		Policy.tend(m2, wi, "spread", acts2)
		var rear_pads: Array = []
		for pid in lay2.pad_to_cell.size():
			if m2.placement_error("longneck", pid).is_empty():
				var pos: Vector2 = m2.pad_position(pid)
				if pos.distance_to(Scout.point(m2)) > 170.0:
					rear_pads.append([pos.distance_to(home_pos), pid])
		rear_pads.sort_custom(func(a, z): return float(a[0]) < float(z[0]))
		for row: Array in rear_pads:
			var actor := "longneck" if b2.food >= int(m2.definition("longneck").cost) else "bigmouth"
			if b2.food < int(m2.definition(actor).cost):
				break
			if m2.placement_error(actor, int(row[1])).is_empty():
				m2.place(actor, int(row[1]))
		if not m2.start_wave():
			break
		var ticks2 := 0
		while b2.phase == "battle" and ticks2 < 8000:
			m2.tick()
			ticks2 += 1
		_choose_cards_v4(t, m2, ["longneck_pierce", "bigmouth_bump"], ["longneck", "bigmouth", "healer"])
	var settled2: bool = m2.settle() if b2.phase == "victory" else false
	out.giveup_run = {
		"phase": b2.phase,
		"hp": b2.hp,
		"settled": settled2,
		"status": m2.outpost_reward_status(),
	}
	return out
