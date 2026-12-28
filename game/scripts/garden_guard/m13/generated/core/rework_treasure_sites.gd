extends RefCounted
## Generated M13 runtime projection; source of truth: tests/rework_treasure_sites.gd
## Board-space placement only. No packed scenes, no campaign data changes.
const LIM := Rect2(46, 53, 864, 447)
const PAD_GAP := 40.0
const ROAD_GAP := 36.0

static func build(m) -> Dictionary:
	var b = m.state.battle
	var authored:Dictionary=m.FIELD.duplicate() if b.level=="G017" else (m.SLOPE.duplicate() if b.level=="G134" else {})
	if not m.t10_r2_hunt and not authored.is_empty():return authored
	var map = m.map_data()
	var anchors: Array = []
	for i in map.pads.size():
		if not m.GrainPads.blocked(b,i): anchors.append(m.pad_position(i))
	var all_pads: Array = []
	for i in map.pads.size(): all_pads.append(m.pad_position(i))
	if anchors.is_empty(): return {}
	# Preserve the authored layout when a contact user can already reach at least
	# one cache. Other boxes may reward reaching farther or actually moving.
	if not authored.is_empty() and authored.values().any(func(p):return _nearest(p,anchors)<=m.CONTACT_REACH):
		return authored
	var occupied: Array = []
	for lane in map.paths:
		for endpoint in [lane[0],lane[-1]]:
			occupied.append(Vector2(endpoint[0],endpoint[1]))
	# Reserve places players will click later, even while nothing is installed yet.
	for i in m.level().get("recipe",{}).get("facility_cells",[]).size():
		occupied.append(m.facility_position(i))
	if b.has("outpost"):occupied.append(m.S5Combat.Outpost.point(m))
	if b.has("sluice_auto"):occupied.append(m.Sluice.fork_point(b))
	if b.has("counterraid_choice"):
		for side in m.CounterRaid.SIDES:
			var nest=m.CounterRaid.target(b,side)
			if not nest.is_empty():occupied.append(m.enemy_position({"lane":nest.lane,"distance":39.0}))
	var result = {}
	var salt = int(str(b.level).substr(1))
	if not authored.is_empty():occupied.append_array([authored.hay,authored.vault])
	for key in (["box"] if not authored.is_empty() else ["box","hay","vault"]):
		var best := -INF
		var chosen := Vector2.INF
		# Many deterministic opportunities, reachable from a real unlocked pad even
		# at basic ranged stats. Reject road/UI edges, pad overlap and duplicate sites.
		for j in anchors.size():
			var anchor: Vector2 = anchors[(j+salt)%anchors.size()]
			for r in ([49,56,63,70] if m.t10_r2_hunt and key=="box" else [63,97,135]):
				for k in 12:
					var p: Vector2 = (anchor+Vector2.from_angle(TAU*((k+salt)%12)/12.0)*float(r)).round()
					if not LIM.has_point(p) or p.y < 87 and p.x > 735: continue
					if b.has("counterraid_choice") and Rect2(280,0,423,164).has_point(p):continue
					var pad_distance := _nearest(p,all_pads)
					if pad_distance < PAD_GAP or _nearest(p,occupied)<84.0: continue
					var to_road := p.distance_to(m.road_nearest(p))
					if to_road < ROAD_GAP: continue
					var apart := _nearest(p,result.values())
					if apart < 102.0: continue
					var ideal: Vector2 = [Vector2(630,240), Vector2(290,140),Vector2(410,420)][result.size()]
					var rank := minf(96.0,pad_distance)*0.25+minf(80.0,to_road)*0.3+minf(200.0,apart)*0.19-p.distance_to(ideal)*0.24
					if rank>best: best=rank; chosen=p
		if chosen==Vector2.INF: return authored # Don't place an unreachable/unusable objective.
		result[key]=chosen
	if not authored.is_empty():
		authored.box=result.box;return authored
	return result

static func _nearest(at:Vector2,points:Array)->float:
	var distance := INF
	for p in points: distance=minf(distance,at.distance_to(p))
	return distance
