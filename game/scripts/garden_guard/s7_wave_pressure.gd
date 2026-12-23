extends RefCounted
## Authored optional prep hint. For every render, derive the claim from the live queue.

static func measure(mark: Variant, queue: Array, lanes: int) -> Dictionary:
	if not mark is Dictionary or not mark.get("lane") is int or mark.lane < 0 or mark.lane >= lanes:
		return {}
	var window: String = str(mark.get("window", ""))
	if window not in ["whole", "opening"] or (window == "whole" and mark.has("through")):
		return {}
	if window == "opening" and (not mark.get("through") is int or mark.through < 0):
		return {}
	var through: int = mark.get("through", 3600)
	var counts: Array[int] = []
	counts.resize(lanes)
	counts.fill(0)
	var late := false
	var total := 0
	var entire := 0
	for enemy in queue:
		if not enemy is Dictionary or not enemy.get("lane") is int or enemy.lane < 0 or enemy.lane >= lanes \
				or not enemy.get("at_tick") is int or enemy.at_tick < 0:
			return {}
		entire += int(enemy.lane != mark.lane)
		if int(enemy.at_tick) > through:
			late = true
			continue
		counts[enemy.lane] += 1
		total += 1
	if total < 4 or (window == "opening" and not late) or entire == 0:
		return {}
	var dominant: int = counts[mark.lane]
	if dominant < 2 or float(dominant) / total < (.44 if lanes >= 4 else .50 if lanes == 3 else .57) - .10:
		return {}
	for lane in lanes:
		if lane != mark.lane and counts[lane] >= dominant:
			return {}
	return {"lane": mark.lane, "focus": dominant, "total": total, "early": window == "opening"}


static func valid_level(level: Dictionary, lane_count: int) -> bool:
	var seen: Array[int] = []
	for wave in level.get("waves", []):
		if not wave.has("pressure_focus"):
			continue
		if level.get("goal") != "survive" or level.get("mechanics", {}).has("boss") or lane_count < 2:
			return false
		var data := measure(wave.pressure_focus, wave.spawns, lane_count)
		if data.is_empty() or data.lane in seen:
			return false
		seen.append(data.lane)
	return seen.size() in [0, 2]


static func forecast(level: Dictionary, index: int, queue: Array, lanes: int) -> String:
	var waves: Array = level.get("waves", [])
	if index < 0 or index >= waves.size() or not waves[index].has("pressure_focus"):
		return ""
	var live := measure(waves[index].pressure_focus, queue, lanes)
	if live.is_empty():
		return ""
	var label: String = ["上路", "下路"][live.lane] if lanes == 2 else "入口 %d" % (live.lane + 1)
	var labels:Array=level.get("m3_lane_labels",[])
	if int(live.lane)<labels.size():label=str(labels[live.lane])
	if live.early:
		return "%s 先来一拨：前段 %d / %d 只。其他入口也会来怪。" % [label, live.focus, live.total]
	return "本波先顾 %s：%d / %d 只。其他入口也会来怪。" % [label, live.focus, live.total]
