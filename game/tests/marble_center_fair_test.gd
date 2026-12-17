extends SceneTree
const A := preload("res://scripts/garden_guard/s5_arcade.gd")
const M := preload("res://scripts/garden_guard/s5_marble.gd")
const L := M.Levels
var bad := []
var n := 0
var results := []
func check(ok: bool, msg: String) -> void:
	n += 1
	if not ok: bad.append(msg)
func _initialize() -> void:
	go.call_deferred()
func target(a: Dictionary) -> bool:
	var beads: Array = a.marble.beads
	if beads.is_empty(): return false
	var route := M.track_data(a)
	var origin := M.launcher(a)
	var points := PackedVector2Array()
	for b in beads:
		points.append(M.Track.point_at(route, b.s))
	var best := -999.0
	var dest := Vector2.ZERO
	var swap := false
	# Physical first contact, no looking at the hidden queue, no hand edits.
	for i in beads.size():
		for d in [-9.0, 0.0, 9.0]:
			var aim_point := M.Track.point_at(route, float(beads[i].s) + float(d))
			var dir := origin.direction_to(aim_point)
			var start := origin + dir * M.MUZZLE
			var end := start + dir * 540.0
			var first := -1
			var t := 1.0
			for j in points.size():
				var h := M.sweep(start,end,points[j],M.BEAD_RADIUS + M.SHOT_RADIUS - 3)
				if h >= 0.0 and h < t:
					t = h
					first = j
			if first < 0: continue
			var ix := M.insert_index_for(a,first,start.lerp(end,t))
			for alt in range(2):
				var color := int(a.next if alt else a.color)
				var streak := 0
				var power := 0
				for step in [-1,1]:
					var k := ix-1 if int(step) == -1 else ix
					while k >= 0 and k < beads.size() and int(beads[k].color) == color:
						streak += 1
						if int(beads[k].special) != 0: power += 1
						k += int(step)
				var worth := float(streak*10 + power*5) + (15.0 if streak>=2 else 0.0) + float(beads[first].s)/1000.0 - float(alt)*0.55
				if ix == 0 and streak<2: worth -= 2.0
				if worth > best:
					best = worth
					swap = alt > 0
					dest = aim_point
	if dest == Vector2.ZERO: return false
	if best < 9.0:
		# Discard away from the visible chain if neither of the held colours helps.
		for k in 36:
			var dir := Vector2.from_angle(TAU*k/36.0)
			var blocked := false
			for pt in points:
				if M.sweep(origin+dir*M.MUZZLE,origin+dir*530,pt,26.0)>=0.0:
					blocked = true
					break
			if not blocked:
				dest = origin + dir * 100.0
				swap = false
				break
	if swap: M.input(a,dest,false,true)
	return M.input(a,dest,true)
func play(level: int, world: int, cadence: float) -> Dictionary:
	var a: Dictionary = A.new_game("play_marble",1,false,level,world)
	var elapsed := 0.0
	var next_shot := 1.4
	var max_danger := 0.0
	while not a.ended and not a.level_done and elapsed < 220.0:
		if elapsed >= next_shot and a.ready_for <= 0.0 and a.stage_wait <= 0.0 and a.cooldown <= 0 and a.shot.is_empty():
			if target(a): next_shot = elapsed+cadence
		M.tick(a,1.0/15.0)
		elapsed += 1.0/15.0
		max_danger = maxf(float(a.marble.danger),max_danger)
	return {"level":level, "world":world, "cadence_s":cadence, "clear":bool(a.level_done), "ended":bool(a.ended),
		"seconds":snappedf(elapsed,0.1),"shots":a.shots,"score":a.score,"max_danger":snappedf(max_danger,0.001),"template":a.marble_cfg.template}
func go() -> void:
	var argv := OS.get_cmdline_user_args()
	if not "--test-user" in argv or argv.is_empty(): quit(2); return
	# A suspended gen-1 game can finish/retry its original layout. New stages should not inherit it.
	var legacy: Dictionary = A.new_game("play_marble",1,false,4,51)
	legacy.marble_cfg = legacy.marble_cfg.duplicate(true)
	legacy.marble_cfg.gen = 1
	legacy.marble_cfg.shooter = [240,306]
	var old_cfg: Dictionary = legacy.marble_cfg.duplicate(true)
	check(M.retry_level(legacy) and legacy.marble_cfg == old_cfg and M.launcher(legacy) == Vector2(240,306),"legacy retry honors saved table and position")
	legacy.level_done = true
	check(M.next_level(legacy) and int(legacy.marble_cfg.gen) == 2 and M.launcher(legacy) == L.LAUNCHER,"next level enters new table")
	var types := {}
	for lv in range(1,11):
		var cfg := L.config_for(lv,1986)
		check(L.validate(cfg).ok and L.launcher(cfg)==Vector2(240,197),"legal center "+str(lv))
		types[cfg.template] = true
	check(types.size()==10,"ten different authored circuits")
	for world in [1,20261127,77351]:
		var previous := str(L.HANDMADE[9].template)
		var preceding := {}
		for i in range(5):
			var bag := {}
			for j in range(10):
				var lv := 11+i*10+j
				var cfg := L.config_for(lv,world)
				check(types.has(cfg.template) and not bag.has(cfg.template) and cfg.template != previous, "no repeat %s/%s"%[lv,world])
				check(L.validate(cfg).ok,"replay geometry %s/%s"%[lv,world])
				var fresh := L.generate(lv,world)
				check(cfg == fresh,"deterministic retry %s/%s"%[lv,world])
				if preceding.has(cfg.template):
					check(cfg.waves[0].seed != preceding[cfg.template].waves[0].seed and cfg.track != preceding[cfg.template].track,"remix %s/%s"%[lv,world])
				bag[cfg.template]=cfg
				previous=cfg.template
			preceding=bag
	for lv in range(1,21):
		var one: Dictionary = A.new_game("play_marble",1,false,lv,77351)
		var same: Dictionary = A.new_game("play_marble",1,false,lv,77351)
		var other: Dictionary = A.new_game("play_marble",1,false,lv,11900)
		check(one.marble.entry_queue == same.marble.entry_queue,"real colors reproducible "+str(lv))
		check(one.marble.entry_queue != other.marble.entry_queue,"real colors differ "+str(lv))
	for lv in [1,2,3,4,5,6,7,8,9,10,11,20,35,60,100,1000,1000000]:
		var row := play(lv,20261127,0.72)
		results.append(row)
		check(row.clear or row.ended,"round terminates "+str(lv))
	for world in [71,811,1977]:
		for lv in [3,10,11,35,60]:
			var row := play(lv,world,0.72)
			results.append(row)
			check(row.clear or row.ended,"other world terminates "+str(lv))
	for lv in [1,5,10,20,60]:
		results.append(play(lv,20261127,1.18))
	var out := FileAccess.open(argv[0],FileAccess.WRITE)
	out.store_string(JSON.stringify({"assertions":n,"failures":bad,"plays":results},"\t"))
	out.close()
	print("centered tests: ",n," failures=",bad," rounds=",results.size())
	quit(0 if bad.is_empty() else 1)
