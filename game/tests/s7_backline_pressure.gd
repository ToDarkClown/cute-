extends "res://tests/s7_3b_campaign_gate.gd"
## Paired real-combat trial for S7 ranged substitutions. No combat state injection.
var shots := []
var event_keys := {}
var focus_used := false
var open_coins := 0
var shifted := false

func policy_roster(m: RefCounted, id: String, policy: String) -> Array:
	if policy in ["mixed_wall", "mixed_signal", "mixed_shift"]:
		return ["bigmouth", "healer", "bigmouth", "bigmouth", "healer"].filter(m.can_recruit)
	if policy == "mixed_no_mouth":
		return ["longneck", "mushroom", "fog", "deepseek", "claude", "healer"].filter(m.can_recruit)
	return super.policy_roster(m, id, policy)

func setup_mission(id: String, profile: String) -> RefCounted:
	var m := super.setup_mission(id, profile)
	if m != null:
		open_coins = m.state.profile.coins
		check(not m.state.battle.assist_used, id + " no assisted opening")
	return m

func cast_if_useful(m: RefCounted, actions: Array) -> void:
	if active_policy == "mixed_shift":
		return
	if not active_policy in ["mixed_wall", "mixed_signal"]:
		super.cast_if_useful(m, actions)
		return
	if active_policy == "mixed_wall" or focus_used:
		return
	var b: Dictionary = m.state.battle
	for foe in b.enemies:
		if foe.actor != "shell_thrower" or foe.throw_at <= b.tick or foe.throw_at - b.tick > 14:
			continue
		var before: int = b.food
		if m.use_tool("whistle_focus", Vector2.ZERO, foe.id):
			log_action(b, actions, "tool", {"tool":"whistle_focus", "target":foe.id, "enemy":foe.actor}, before)
			focus_used = true
			break

func observe_before_tick(m: RefCounted) -> Dictionary:
	var b: Dictionary = m.state.battle
	var old := {}
	for e in b.enemies:
		if e.actor == "shell_thrower":
			old[e.id] = e.throw_at
	return {"wave":b.wave + 1, "tick":b.tick, "old":old}

func guard_label(b: Dictionary, id: int) -> String:
	for g in b.guardians:
		if g.id == id:
			return "%s@%d" % [g.actor,g.pad]
	return "absent"

func observe_tick(m: RefCounted, before: Dictionary) -> void:
	var b: Dictionary = m.state.battle
	for e in b.enemies:
		if e.actor != "shell_thrower":
			continue
		var old_at: int = before.old.get(e.id,-1)
		if e.throw_at == old_at and before.old.has(e.id):
			continue
		var near := INF
		var pos: Vector2 = m.enemy_position(e)
		for other in b.enemies:
			if other.id != e.id and other.hp > 0:
				near = minf(near, pos.distance_to(m.enemy_position(other)))
		var kind: String = "reset"
		if e.throw_at >= 0:
			kind = "windup"
		elif e.throw_at == -3:
			kind = "blocked" if e.target >= 0 else "interrupt"
		elif e.throw_at == -2:
			kind = "release"
		elif not before.old.has(e.id):
			kind = "spawn"
		if kind != "reset" and (kind != "blocked" or not event_keys.has([before.wave,e.id])):
			shots.append({"wave":before.wave, "tick":before.tick, "id":e.id, "type":kind, "target":guard_label(b,e.throw_target), "near_px":snappedf(near,0.1) if is_finite(near) else -1.0, "position":[pos.x,pos.y], "hp":e.hp, "due":e.throw_at})
		if kind == "blocked":
			event_keys[[before.wave,e.id]] = true
	for event in m.events:
		if event.kind == "s5_throw_hit":
			shots.append({"wave":before.wave, "tick":before.tick, "id":event.from, "type":"hit", "target":guard_label(b,event.to),"loss":event.hp_lost,"shield":event.shield_lost})

func simulate_policy(id: String, policy: String) -> Dictionary:
	shots = []
	shifted = false
	event_keys = {}
	focus_used = false
	var row := super.simulate_policy(id,policy)
	row.shifted = shifted
	row.ranged = shots
	row.signal = focus_used
	row.coins_at_start = open_coins
	return row

func setup_guards(m: RefCounted, roster: Array, policy: String, actions: Array, support: bool) -> void:
	super.setup_guards(m, roster, policy, actions, support)
	var b: Dictionary = m.state.battle
	if policy != "mixed_shift" or shifted or not m.wave_queue().any(func(f):return f.enemy == "shell_thrower"):
		return
	var healers: Array = b.guardians.filter(func(g):return g.actor == "healer" and g.hp > 0)
	if healers.is_empty():
		return
	healers.sort_custom(func(a,d):return m.pad_position(a.pad).x < m.pad_position(d.pad).x)
	var source: Dictionary = healers[0]
	var choices: Array = []
	for idx in m.map_data().pads.size():
		if not b.guardians.any(func(g):return g.pad == idx):
			choices.append(idx)
	choices.sort_custom(func(a,d):return m.pad_position(a).x > m.pad_position(d).x)
	for target in choices:
		var before: int = b.food
		var old: int = source.pad
		if m.swap_guardian(source.id,target):
			log_action(b,actions,"move",{"id":source.id,"from":old,"to":target},before)
			shifted = true
			return
