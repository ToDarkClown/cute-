extends RefCounted
## Rework the authored lanes in place before a new mission takes its snapshot.
const PATH = "res://data/s5_battle_tuning.json"
const OLD_ESCORTS = ["armadillo", "roller", "slime"]

static func apply(level: Dictionary, data: Dictionary) -> void:
	var classic: Dictionary = data.classic.get(level.id, {})
	var number: int = level.id.substr(1).to_int() if classic.is_empty() else classic.rank
	var finale: Dictionary = data.finale_pressure
	var late: bool = classic.is_empty() and number >= finale.from
	level.tuning_revision = data.revision
	if classic.is_empty():
		var late_health: float = (number - finale.from + 1) * finale.health_step if late else 0.0
		level.hp_multiplier = snappedf(0.96 + (number - 1) * 0.0022 + late_health, 0.001)
		if level.goal in ["escort", "dual"]:level.initial_food += 1
	else:
		level.initial_food = classic.food
		level.hp_multiplier = classic.hp
		for index in range(level.waves.size()):
			level.waves[index].profile = "finale" if index == level.waves.size() - 1 else "recovery" if index == 2 and index < level.waves.size() - 2 else "probe" if index == 0 else "rush"
			for spawn in level.waves[index].spawns:spawn.at_tick += int(spawn.lane) * 62

	var split_index: int = data.split_peaks.get(level.id, -1)
	if split_index >= 0:
		var main: Dictionary = level.waves[split_index]
		var respite: Array = []
		var lanes: Dictionary = by_lane(main.spawns)
		for lane in lanes:
			# Pull the last two ordinary enemies out of each lane of the preceding peak.
			var tail: Array = lanes[lane].filter(func(s):return s.enemy in OLD_ESCORTS and not s.get("elite", false))
			for spawn in tail.slice(maxi(0, tail.size() - 2)):
				main.spawns.erase(spawn)
				respite.append(spawn)
		level.waves.insert(split_index + 1, {"profile":"recovery", "name":"分路缓冲", "spawns":respite})

	var lessons: Dictionary = {}
	for actor in data.first_appearance:
		if number == data.first_appearance[actor] and classic.is_empty():lessons[data.teaching_wave[level.id]] = actor
	for index in range(level.waves.size()):
		var wave: Dictionary = level.waves[index]
		wave.wave = index + 1
		var last: bool = index == level.waves.size() - 1
		var lanes: Dictionary = by_lane(wave.spawns)
		var lane_order: Array = lanes.keys()
		lane_order.sort_custom(func(a, b):
			var a_tick: int = lanes[a][0].at_tick
			var b_tick: int = lanes[b][0].at_tick
			return a_tick < b_tick if a_tick != b_tick else a < b)
		var available: Array = data.first_appearance.keys().filter(func(actor):return number > data.first_appearance[actor] or (not classic.is_empty() and number >= data.first_appearance[actor]))
		var assigned: Dictionary = {}
		if lessons.has(index):
			assigned[lane_order[0]] = lessons[index]
			wave.profile = "support"
			wave.name = "新来客试探"
		elif wave.profile != "recovery" and not available.is_empty():
			var count := mini(lanes.size(), 1 + int(number >= 41 and last) + int(number >= 71 and (last or wave.profile == "support")))
			if index == 0:count = 1 if number >= 12 else 0
			for pick in range(mini(count, available.size())):
				var lane: int = lane_order[(number + index + pick) % lane_order.size()]
				var actor: String = available[(number + index + pick) % available.size()]
				if late and last and pick == 0:actor = "shell_thrower"
				if wave.profile == "support" and pick == 0 and "clover_medic" in available:actor = "clover_medic"
				if actor in assigned.values():
					var remaining := available.filter(func(id):return id not in assigned.values())
					actor = remaining[0]
				assigned[lane] = actor
		var queue: Array = []
		for lane in lane_order:
			var group: Array = lanes[lane]
			if assigned.has(lane):place_special(group, assigned[lane], number)
			if wave.profile == "recovery" and group.size() > 3:
				var trim: int = group.find_custom(func(s):return s.enemy == "armadillo" and not s.get("elite", false))
				if trim >= 0:group.remove_at(trim)
			if group.size() >= 6 or wave.profile == "recovery":
				for slot in range(group.size()):
					group[slot].at_tick += slot * (6 if group.size() >= 6 else 4)
			queue.append_array(group)
		var first: int = queue.map(func(spawn):return spawn.at_tick).min()
		var spacing: float = 1.0
		if late and last:spacing = finale.chapter_end_spacing if number % 10 == 0 else finale.spawn_spacing
		for spawn in queue:spawn.at_tick = roundi((spawn.at_tick - first) * spacing)
		queue.sort_custom(func(a, b):return a.at_tick < b.at_tick if a.at_tick != b.at_tick else a.lane < b.lane)
		# Other fields on the source wave describe the pre-tuning queue.
		level.waves[index] = {"wave":index + 1, "profile":wave.profile, "name":wave.get("name", ""), "spawns":queue}

static func by_lane(spawns: Array) -> Dictionary:
	var lanes: Dictionary = {}
	for spawn in spawns:
		var group: Array = lanes.get_or_add(spawn.lane, [])
		group.append(spawn)
	return lanes

static func place_special(group: Array, actor: String, number: int) -> void:
	# Keep a frontline escort ahead of healers and a runner behind haste casters.
	var candidate := -1
	var best := INF
	for index in range(group.size()):
		var spawn: Dictionary = group[index]
		if spawn.get("elite", false) or (spawn.enemy not in OLD_ESCORTS and spawn.enemy != "herb_snail"):continue
		var score := absf(index - (0 if actor == "wind_hare" else 1))
		if actor == "clover_medic" and spawn.enemy == "herb_snail":score -= group.size()
		if score < best:
			best = score
			candidate = index
	if candidate < 0:return
	var spawn: Dictionary = group[candidate]
	spawn.enemy = actor
	if actor == "shell_thrower":
		spawn.merge(throw_stats(number))

static func throw_stats(number: int) -> Dictionary:
	var amount := 8 if number <= 20 else 9 if number <= 70 else 10
	return {"throw_damage":amount, "throw_armor":10} if number >= 91 else {"throw_damage":amount}
