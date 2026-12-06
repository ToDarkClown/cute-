extends "res://tests/s7_3_campaign_gate.gd"

const BOSS_ROSTERS := {
	"mouth": ["bigmouth"],
	"mouth_healer": ["bigmouth", "healer"],
	"mixed_front_support": ["bigmouth", "healer", "mushroom", "longneck", "deepseek"],
	"mixed_control": ["fog", "claude", "deepseek", "longneck", "mushroom", "healer"],
}
const CONTROL_ROSTERS := {
	"mixed_focus_control": ["mushroom", "longneck", "deepseek", "claude", "fog", "mushroom", "longneck"],
	"mixed_lane_response": ["mushroom", "longneck", "deepseek", "claude", "fog", "bigmouth", "mushroom", "longneck"],
}
var boss_measure := {}

func policy_roster(m: RefCounted, id: String, policy: String) -> Array:
	if BOSS_ROSTERS.has(policy):
		return BOSS_ROSTERS[policy].filter(m.can_recruit)
	if CONTROL_ROSTERS.has(policy):
		return CONTROL_ROSTERS[policy].filter(m.can_recruit)
	return super.policy_roster(m, id, policy)

func road_samples(m: RefCounted) -> Array:
	var roads := super.road_samples(m)
	if not CONTROL_ROSTERS.has(active_policy):
		return roads
	var appearance := Objectives.boss_appearance(m.level())
	if not appearance.is_empty() and m.state.battle.wave + 1 == appearance.wave:
		for point in roads[appearance.lane]:
			point.weight *= 1.8
	return roads

func setup_guards(m: RefCounted, roster: Array, policy: String, history: Array, support: bool) -> void:
	var battle: Dictionary = m.state.battle
	if CONTROL_ROSTERS.has(policy) and not battle.started:
		for tool_id in ["grass_hedge", "radish_decoy"]:
			if m.equip_tools(["whistle_focus", tool_id]):
				log_action(battle, history, "equip_tools", {"tools": battle.tools.duplicate()}, battle.food)
				break
	if not BOSS_ROSTERS.has(policy):
		super.setup_guards(m, roster, policy, history, support)
		return
	var roads := road_samples(m)
	for actor in roster:
		if battle.guardians.any(func(guard): return guard.actor == actor and guard.hp > 0):
			continue
		var choices := coverage_scores(m, actor, roads)
		choices.sort_custom(func(a, b): return a.value > b.value if a.value != b.value else a.pad < b.pad)
		for choice in choices:
			var before: int = battle.food
			if m.place(actor, choice.pad):
				log_action(battle, history, "place", {"id": battle.guardians.back().id,
					"actor": actor, "pad": choice.pad}, before)
				break

func cast_if_useful(m: RefCounted, actions: Array) -> void:
	if not CONTROL_ROSTERS.has(active_policy):
		super.cast_if_useful(m, actions)
		return
	var battle: Dictionary = m.state.battle
	if battle.tick % 4 != 0:
		return
	var boss := Objectives.lived_boss(battle)
	if boss.is_empty():
		super.cast_if_useful(m, actions)
		return
	var before: int = battle.food
	if boss.boss.warning_until > battle.tick and boss.boss.skill == "charge":
		for tool in battle.tools:
			if tool in ["grass_hedge", "radish_decoy"] and m.use_tool(tool, m.enemy_position(boss)):
				log_action(battle, actions, "tool", {"tool": tool, "target": boss.id, "enemy": boss.actor}, before)
				return
	if battle.focus_until > battle.tick:
		return
	for foe in battle.enemies:
		if foe.hp > 0 and foe.actor in ["herb_snail", "clover_medic"] and m.use_tool("whistle_focus", Vector2.ZERO, foe.id):
			log_action(battle, actions, "tool", {"tool": "whistle_focus", "target": foe.id, "enemy": foe.actor}, before)
			return
	var can_focus: bool = boss.boss.skill != "shell" or boss.boss.active_until > battle.tick
	if can_focus and m.use_tool("whistle_focus", Vector2.ZERO, boss.id):
		log_action(battle, actions, "tool", {"tool": "whistle_focus", "target": boss.id, "enemy": boss.actor}, before)

func simulate_policy(id: String, policy: String) -> Dictionary:
	boss_measure = {"id": -1, "blocked_ticks": 0, "up_to_distance": 0.0, "control_ticks": 0,
		"forward_distance": 0.0, "front_healing": 0, "reinforcement_alive_peak": 0}
	var row := super.simulate_policy(id, policy)
	if live_model != null and live_model.combat.observation != null:
		var blocking: Dictionary = live_model.combat.observation.get("blocking", {}).duplicate(true)
		for guard in blocking.values():
			guard.erase("held")
			guard.erase("vacated")
		row.blocking = blocking
		check(blocking.values().all(
			func(guard): return not live_model.Balance.single_block(live_model) or guard.max_blocked <= 1),
			id + "/" + policy + " blocking capacity")
	if boss_measure.id >= 0:
		var battle: Dictionary = live_model.state.battle
		boss_measure.attacks = live_model.combat.observation.get(boss_measure.id, {})
		boss_measure.timeline = battle.report.mechanics.filter(func(e): return str(e.kind).begins_with("boss_"))
		boss_measure.reinforcement_damage = live_model.combat.observation.get("reinforcements", {})
		row.boss_measure = boss_measure
	return row

func observe_before_tick(m: RefCounted) -> Dictionary:
	var boss := Objectives.lived_boss(m.state.battle)
	return {} if boss.is_empty() else {"distance": boss.distance}

func observe_tick(m: RefCounted, before: Dictionary) -> void:
	var battle: Dictionary = m.state.battle
	var boss := Objectives.lived_boss(battle)
	if boss.is_empty():
		return
	boss_measure.id = boss.id
	boss_measure.blocked_ticks += int(boss.target >= 0)
	boss_measure.control_ticks += int(boss.control_until >= battle.tick or m.Balance.frozen(boss, battle.tick - 1))
	boss_measure.up_to_distance = maxf(boss_measure.up_to_distance, boss.distance)
	boss_measure.forward_distance += maxf(0.0, boss.distance - before.get("distance", 0.0))
	var summons: Array = battle.enemies.filter(func(e): return e.has("summoned_by"))
	boss_measure.reinforcement_alive_peak = maxi(boss_measure.reinforcement_alive_peak, summons.size())
	var front: Array = battle.guardians.filter(func(g): return g.actor == "bigmouth").map(func(g): return g.id)
	for event in m.events:
		if event.kind == "heal" and not event.snail and event.to in front:
			boss_measure.front_healing += event.amount
