extends SceneTree
## Deterministic rules tests for 连珠小径. No rendering, no saves on the wire.

const Arcade = preload("res://scripts/garden_guard/s5_arcade.gd")
const Marble = preload("res://scripts/garden_guard/s5_marble.gd")
const Model = preload("res://scripts/garden_guard/model.gd")
const Levels = preload("res://scripts/garden_guard/s5_procedural_levels.gd")
const MarbleLevels = preload("res://scripts/garden_guard/s5_marble_levels.gd")

var assertions := 0
var failures: Array[String] = []

func _initialize() -> void:
	call_deferred("run")

func check(condition: bool, message: String) -> void:
	assertions += 1
	if not condition:
		failures.append(message)
		push_error(message)

func board(colors: Array, head: float = 620.0, speed: float = 20.0) -> Dictionary:
	var a: Dictionary = Arcade.new_game("play_marble", 7, false)
	a.ready_for = 0.0
	head = minf(head, float(a.marble.length) - 44.0)
	var m: Dictionary = a.marble
	m.beads = []
	m.pending = 0
	m.speed = speed
	m.colors = 6
	m.freeze = 0.0
	m.retro = 0.0
	m.settle = 0.0
	m.queue = []
	# A hand-built board is already settled; skip the grotto entry rush.
	m.entry = 0.0
	m.entry_queue = []
	for i in range(colors.size()):
		m.beads.append({"id": Marble.next_id(a), "color": int(colors[i]),
			"s": head - float(i) * Marble.PITCH, "special": 0, "touching": false})
	Marble.mirror(a)
	a.color = 1
	a.next = 2
	return a

func pump(a: Dictionary, seconds: float) -> void:
	var left := seconds
	while left > 0.0:
		var step := minf(left, 1.0 / 60.0)
		Marble.tick(a, step)
		left -= step

func colors(a: Dictionary) -> Array:
	var result := []
	for bead in a.marble.beads:
		result.append(int(bead.color))
	return result

func gaps(a: Dictionary) -> int:
	var beads: Array = a.marble.beads
	var count := 0
	for i in range(1, beads.size()):
		if float(beads[i - 1].s) - float(beads[i].s) > Marble.PITCH + 0.6:
			count += 1
	return count

func test_match() -> void:
	var a := board([0, 0])
	a.marble.pending = 0
	Marble.insert(a, 2, 0)
	pump(a, 0.4)
	check(a.marble.beads.is_empty() and a.score == 30, "three of a kind clears and scores 30")
	var b := board([0, 0, 0])
	Marble.insert(b, 0, 0)
	pump(b, 0.4)
	check(b.marble.beads.is_empty() and b.score == 40, "four at the head clear together")
	var c := board([0, 0, 1, 2, 2])
	Marble.insert(c, 2, 0)
	pump(c, 0.4)
	check(colors(c) == [1, 2, 2] and c.score == 30, "clearing the middle keeps both neighbours")
	var d := board([1, 2, 3, 0, 0])
	Marble.insert(d, 5, 0)
	pump(d, 0.4)
	check(colors(d) == [1, 2, 3] and d.score == 30, "clearing the tail leaves the front intact")
	var e := board([0, 0, 1, 1])
	Marble.insert(e, 0, 0)
	pump(e, 0.4)
	check(colors(e) == [1, 1] and e.score == 30, "clearing at the head pulls the new head back")

func test_chain() -> void:
	var a := board([0, 0, 1, 1, 0, 0])
	Marble.insert(a, 2, 1)
	pump(a, 1.2)
	# Chain 1: 3*10=30; Chain 2 (1.5x): 4*15=60 -> total 90.
	check(a.score == 90 and a.marble.beads.is_empty(), "blue break absorbs into a red four with 1.5x chain bonus")
	check(a.combo == 2 and a.best_combo == 2, "two-stage reaction counts as a two-chain")
	var b := board([0, 0, 1, 1, 2, 2, 1, 1, 0, 0])
	Marble.insert(b, 4, 2)
	pump(b, 1.0)
	# Chain 1: 3*10=30; Chain 2 (1.5x): 4*15=60; Chain 3 (2.0x): 4*20=80 -> total 170.
	check(b.score == 170 and b.marble.beads.is_empty(), "nested break clears eleven beads with escalating chain bonus")
	check(b.best_combo == 3 and b.stage_wait > 0.0, "nested break reaches a three-chain")
	pump(b, 1.4)
	check(b.stage == 2 and b.combo == 0, "the three-chain hands over to the next wave")
	var c := board([0, 0, 1, 1, 1, 2, 2])
	Marble.insert(c, 3, 1)
	pump(c, 1.0)
	check(colors(c) == [0, 0, 2, 2] and c.score == 40 and c.combo == 1,
		"different colours merge without a false match")

func test_absorption() -> void:
	var a := board([0, 0, 1, 1, 1, 2, 2], 620.0, 20.0)
	var tail_id: int = a.marble.beads[6].id
	var tail_before := float(a.marble.beads[6].s)
	Marble.insert(a, 3, 1)
	pump(a, 0.15)
	check(gaps(a) == 1, "a pop leaves a real gap in the chain")
	check(Marble.find_bead(a, tail_id) == 3, "the rear group keeps its order after the pop")
	var seen_touch := false
	var moved := 0.0
	for i in range(180):
		pump(a, 1.0 / 60.0)
		var index := Marble.find_bead(a, tail_id)
		if index >= 0:
			moved = maxf(moved, float(a.marble.beads[index].s) - tail_before)
		if gaps(a) == 0:
			seen_touch = true
			break
	check(seen_touch, "the rear beads close the gap on their own")
	check(moved > 2.0, "the absorbed beads actually travelled")
	check(colors(a) == [0, 0, 2, 2], "absorption never reorders the chain")

func test_insert_geometry() -> void:
	var a := board([1, 2, 3, 4, 5], 700.0)
	var data := Marble.track_data(a)
	var center := Marble.Track.point_at(data, float(a.marble.beads[1].s))
	var tangent := Marble.Track.tangent_at(data, float(a.marble.beads[1].s))
	var ahead := center + tangent * (Marble.BEAD_RADIUS + 3.0)
	var behind := center - tangent * (Marble.BEAD_RADIUS + 3.0)
	check(Marble.insert_index_for(a, 1, ahead) == 1, "a hit in front inserts towards the head")
	check(Marble.insert_index_for(a, 1, behind) == 2, "a hit behind inserts towards the tail")
	check(Marble.preview(a).point != Vector2.ZERO, "aim preview reports a point")
	var b := board([1, 2, 3, 4, 5], 700.0)
	b.color = 0
	Marble.input(b, Marble.Track.point_at(Marble.track_data(b), float(b.marble.beads[2].s)), true)
	for i in range(400):
		if b.shot.is_empty():
			break
		Marble.tick(b, 1.0 / 120.0)
	check(b.marble.beads.size() == 6, "a real shot inserts one marble")
	var exact := true
	for i in range(1, b.marble.beads.size()):
		if absf(float(b.marble.beads[i - 1].s) - float(b.marble.beads[i].s) - Marble.PITCH) > 0.75:
			exact = false
	check(exact, "an insertion keeps the pitch exact on every neighbour")

func test_curve() -> void:
	var a := board([1, 2, 3, 4, 5, 1, 2, 3], 760.0)
	var index := 4
	var data := Marble.track_data(a)
	var at := float(a.marble.beads[index].s)
	var before := float(a.marble.beads[index - 1].s)
	var after := float(a.marble.beads[index].s)
	Marble.insert(a, index, 0)
	var placed := float(a.marble.beads[index].s)
	check(absf(placed - (before + after) * 0.5) < Marble.PITCH * 0.6,
		"a bead inserted on a bend lands between its neighbours")
	check(absf(float(a.marble.beads[index - 1].s) - placed) - Marble.PITCH < 0.6,
		"pitch stays exact after a bend insertion")

func test_specials() -> void:
	var a := board([0, 1, 1, 1, 2, 3, 0, 1], 700.0)
	a.marble.beads[2].special = Marble.SPECIAL_BOMB
	Marble.insert(a, 3, 1)
	pump(a, 0.6)
	check(a.marble.beads.size() <= 2, "a bomb clears the run plus its neighbours")
	check(a.event_seq > 0 and a.events.any(func(e): return e.kind == "bomb"), "bomb reports its own event")
	var b := board([0, 1, 1, 1, 2, 3])
	b.marble.beads[1].special = Marble.SPECIAL_FREEZE
	Marble.insert(b, 3, 1)
	pump(b, 0.3)
	check(b.marble.freeze > 1.0, "freeze stops the chain")
	var held := float(b.marble.beads[0].s)
	pump(b, 0.5)
	check(absf(float(b.marble.beads[0].s) - held) < 0.01, "a frozen chain does not advance")
	pump(b, 3.0)
	check(absf(float(b.marble.beads[0].s) - held) > 1.0, "the chain resumes after the freeze")
	var c := board([0, 1, 1, 1, 2, 3], 500.0)
	c.marble.beads[1].special = Marble.SPECIAL_RETRO
	Marble.insert(c, 2, 1)
	var head := float(c.marble.beads[0].s)
	pump(c, 0.7)
	check(float(c.marble.beads[0].s) < head - 40.0, "retro pulls the chain back towards the grotto")

func test_pressure() -> void:
	var a := board([1, 2, 3, 4, 0, 1, 2, 3], 900.0, 30.0)
	var id_before: int = a.marble.beads[3].id
	a.color = 4
	Marble.input(a, Marble.Track.point_at(Marble.track_data(a), float(a.marble.beads[3].s)), true)
	check(not a.shot.is_empty() and a.shots == 1, "a click fires one marble")
	var steps := 0
	while not a.shot.is_empty() and steps < 400:
		Marble.tick(a, 1.0 / 120.0)
		steps += 1
	check(steps < 400 and steps >= 1, "the marble reaches the chain instead of flying on")
	check(a.marble.beads.size() == 9, "the fired marble joined the chain")
	check(a.marble.beads.any(func(b): return b.id == id_before), "existing beads keep their identity")
	# A long frame must not tunnel through the chain.
	var b := board([1, 2, 3, 4, 5, 0], 660.0, 0.0)
	b.color = 4
	Marble.input(b, Marble.Track.point_at(Marble.track_data(b), float(b.marble.beads[2].s)), true)
	for i in range(8):
		Marble.tick(b, 0.25)
		if b.shot.is_empty():
			break
	check(b.marble.beads.size() == 7, "a 250 ms frame still lands the marble in the chain")
	check(a.score >= 0 and Arcade.valid(a), "the round is still valid after a real shot")
	check(a.marble.beads.size() <= Marble.MAX_BEADS, "chain length stays bounded")

## The shot has to be a real object that travels: it leaves the muzzle, it is
## still short of the chain a few frames later, and the chain only reacts when
## the marble actually arrives.
func test_flight() -> void:
	var a := board([1, 2, 3, 4, 5, 0], 700.0, 0.0)
	# Aim at whichever bead sits furthest from the launcher: that is the shot a
	# player takes most of the time, so its flight time has to be watchable.
	var data := Marble.track_data(a)
	var index := 0
	var reach := 0.0
	for i in range(a.marble.beads.size()):
		var spot := Marble.Track.point_at(data, float(a.marble.beads[i].s))
		if spot.distance_to(Marble.SHOOTER) > reach:
			reach = spot.distance_to(Marble.SHOOTER)
			index = i
	var target := Marble.Track.point_at(data, float(a.marble.beads[index].s))
	a.color = 4
	Marble.input(a, target, true)
	var shot: Dictionary = a.shot
	var origin := Vector2(shot.x, shot.y)
	check(origin.distance_to(Marble.SHOOTER) > Marble.MUZZLE - 0.5,
		"the marble leaves the muzzle, not the pivot")
	var heading := Vector2(shot.vx, shot.vy).normalized()
	check(absf(heading.angle_to((target - Marble.SHOOTER).normalized())) < 0.01,
		"the shot follows the barrel angle")
	var beads_before: int = a.marble.beads.size()
	var locked := Vector2(a.shot.vx, a.shot.vy)
	# Wrenching the pointer away must not bend a marble that is already flying.
	Marble.input(a, Vector2(60.0, 330.0), false)
	var route: Array = []
	var frames := 0
	var hit_frame := -1
	while not a.shot.is_empty() and frames < 400:
		Marble.tick(a, 1.0 / 120.0)
		frames += 1
		if not a.shot.is_empty():
			check(Vector2(a.shot.vx, a.shot.vy).distance_to(locked) < 0.001,
				"a shot keeps its heading after the pointer moves")
		if hit_frame < 0 and a.marble.beads.size() != beads_before:
			hit_frame = frames
		elif hit_frame < 0:
			route.append(Vector2(a.shot.x, a.shot.y) if not a.shot.is_empty() else origin)
	check(frames > 8, "a normal shot flies for several physics frames")
	check(route.size() > 6, "the flight is continuous, not a teleport")
	var monotonic := true
	for i in range(1, route.size()):
		if route[i].distance_to(Marble.SHOOTER) <= route[i - 1].distance_to(Marble.SHOOTER) - 0.01:
			monotonic = false
	check(monotonic, "the marble keeps moving away from the launcher")
	var flight_seconds := float(frames) / 120.0
	check(flight_seconds > 0.18 and flight_seconds < 0.42,
		"normal shots take 180-420 ms, measured " + str(snappedf(flight_seconds, 0.001)))
	check(a.score == 0 or hit_frame >= 0, "the chain never clears before the marble lands")

## Insertion must not settle on the same frame: the slide has to be seen first.
func test_insert_hold() -> void:
	var a := board([0, 0])
	a.marble.pending = 0
	Marble.insert(a, 2, 0)
	Marble.tick(a, 1.0 / 60.0)
	check(a.score == 0 and a.marble.beads.size() == 3, "a fresh insert does not clear instantly")
	pump(a, 0.2)
	check(a.score == 30 and a.marble.beads.is_empty(), "the insert clears after the settle beat")

## A wave is never a finished line dropped on the track: it starts at the mouth.
func test_entry() -> void:
	var a: Dictionary = Arcade.new_game("play_marble", 5, false)
	a.ready_for = 0.0
	check(a.marble.beads.size() <= 1, "a fresh wave starts empty")
	check(int(a.marble.pending) >= 16, "the rest of the wave waits in the grotto")
	if not a.marble.beads.is_empty():
		check(float(a.marble.beads[0].s) < Marble.PITCH, "the first bead starts at the mouth")
	var start_y := -1.0
	for i in range(90):
		Marble.tick(a, 1.0 / 60.0)
		if a.marble.beads.size() >= 8:
			start_y = float(a.marble.beads[0].s)
			break
	check(start_y >= 0.0, "the chain streams in within 1.5 s")
	check(float(a.marble.entry) >= 0.0, "entry state is tracked")
	pump(a, 1.0)
	check(float(a.marble.get("move_speed", 0.0)) < 40.0 and float(a.marble.get("move_speed", 0.0)) > 0.0,
		"the entry rush settles back to the level speed")
	check(a.marble.pending < 18, "spawned beads leave the pending pool")

## A miss keeps flying past the frame and is recycled, never frozen mid-air.
func test_miss() -> void:
	var a := board([0, 1, 2], 900.0, 0.0)
	a.color = 3
	Marble.input(a, Vector2(Marble.SHOOTER.x + 4.0, 70.0), true)
	var steps := 0
	while not a.shot.is_empty() and steps < 600:
		Marble.tick(a, 1.0 / 120.0)
		steps += 1
	check(a.shot.is_empty(), "a missed marble is recycled")
	check(a.events.any(func(event): return event.kind == "miss"), "a miss is reported once")
	check(a.marble.beads.size() == 3, "a miss never joins the chain")

## The aim holds still when the pointer sits on the pivot, and takes the short
## way round when it crosses behind the launcher.
func test_aim() -> void:
	var a := board([0, 1, 2], 700.0, 0.0)
	Marble.input(a, Marble.SHOOTER + Vector2(120, -40), false)
	var settled := float(a.aim_angle)
	Marble.input(a, Marble.SHOOTER + Vector2(6, -3), false)
	Marble.tick(a, 1.0 / 60.0)
	check(absf(float(a.aim_angle) - settled) < 0.02, "a pointer on the pivot cannot flip the barrel")
	Marble.input(a, Marble.SHOOTER + Vector2(-140, 30), false)
	var before := float(a.aim_angle)
	Marble.tick(a, 1.0 / 60.0)
	var turned := absf(wrapf(float(a.aim_angle) - before, -PI, PI))
	check(turned < 0.9, "the barrel turns the short way instead of spinning a full circle")

func test_timing() -> void:
	var a := board([1, 2, 3, 4, 5, 1], 640.0, 24.0)
	var start := float(a.marble.beads[0].s)
	Marble.tick(a, 1.0 / 60.0)
	var one := float(a.marble.beads[0].s) - start
	var b := board([1, 2, 3, 4, 5, 1], 640.0, 24.0)
	for i in range(4):
		Marble.tick(b, 1.0 / 240.0)
	var four := float(b.marble.beads[0].s) - start
	check(absf(one - four) < 0.02, "chain speed does not depend on frame size")
	var c := board([1, 2, 3, 4, 5, 1], 640.0, 24.0)
	c.paused = true
	var held := float(c.marble.beads[0].s)
	Marble.tick(c, 1.0)
	check(float(c.marble.beads[0].s) == held, "pause freezes the chain")
	c.paused = false
	Marble.tick(c, 1.0)
	check(float(c.marble.beads[0].s) > held, "resume continues the chain")

func test_endings() -> void:
	var a := board([1, 2, 3])
	a.marble.pending = 0
	a.marble.beads[0].s = float(a.marble.length) - 1.0
	Marble.tick(a, 0.5)
	check(a.ended and not a.won, "reaching the hollow ends the round")
	var b := board([0, 0])
	Marble.insert(b, 2, 0)
	pump(b, 0.5)
	check(b.stage_wait > 0.0 and not b.ended, "clearing the first wave waits for the next")
	pump(b, 1.4)
	check(b.stage == 2 and not b.marble.beads.is_empty(), "the next wave deals a fresh chain")
	b.stage = 2
	b.marble.beads = []
	b.marble.pending = 0
	Marble.tick(b, 1.0 / 60.0)
	check(b.level_done and not b.ended, "clearing the last wave opens the level result")
	check(Marble.next_level(b), "the ladder advances after a cleared level")
	check(int(b.level) == 2 and int(b.stage) == 1 and not b.level_done, "the next level starts on wave one")
	check(b.marble.beads.size() >= 0 and float(b.marble.length) > 200.0, "the next level has its own map")
	var c := board([0, 0])
	Marble.insert(c, 2, 0)
	c.marble.beads[0].s = float(c.marble.length)
	pump(c, 0.5)
	check(c.ended and not c.won, "a win and a loss cannot both settle")

func test_save() -> void:
	var m := Model.new()
	m.start_mission()
	m.state.mode = "pet"
	m.camp_goals.start_activity("play_marble")
	var a: Dictionary = m.state.camp.activity
	a.ready_for = 0.0
	Marble.tick(a, 0.5)
	var snapshot: Dictionary = Model.normalize(m.state.camp.activity.duplicate(true))
	m.state.camp.activity.paused = true
	check(Arcade.valid(m.state.camp.activity), "a live marble round is valid")
	m.state.camp.activity = snapshot
	check(Arcade.valid(m.state.camp.activity), "a restored marble round is valid")
	var broken: Dictionary = m.state.camp.activity.duplicate(true)
	broken.marble.beads[0].color = 99
	check(not Arcade.valid(broken), "an out-of-palette bead is rejected")
	var dup: Dictionary = m.state.camp.activity.duplicate(true)
	dup.marble.beads.append(dup.marble.beads[0].duplicate(true))
	check(not Arcade.valid(dup), "duplicate bead ids are rejected")
	m.camp_goals.stop_activity()
	check(m.state.camp.activity.is_empty(), "leaving frees the round")
	m.camp_goals.start_activity("play_marble")
	var b: Dictionary = m.state.camp.activity
	b.ready_for = 0.0
	b.score = 200
	b.economy_ms = 60000.0
	var expected: int = m.camp_goals.Registry.quote(b.kind, b.score, 60000)
	Marble.finish(b, true)
	b.end_for = 0.0
	m.camp_goals.activity_tick(0.01)
	check(m.state.camp.activity.is_empty(), "ending settles exactly once")
	var first: Dictionary = m.state.camp.activity_result
	check(first.coins == expected, "score 200 pays the V3 quote")
	var wallet: int = m.state.profile.coins
	m.camp_goals.finish_activity()
	check(m.state.profile.coins == wallet, "a repeated settle cannot pay twice")

## A scripted player clears a small wave through the real input path: fire,
## settle, collapse, and the wave must hand over on its own.
func test_playable() -> void:
	var a := board([0, 0, 1, 1, 2, 2], 620.0, 13.0)
	a.marble.pending = 0
	for color in [0, 1, 2]:
		var index := -1
		for i in range(a.marble.beads.size()):
			if int(a.marble.beads[i].color) == color:
				index = i
				break
		check(index >= 0, "the scripted wave still holds colour %d" % color)
		if index < 0:
			break
		a.color = color
		var point := Marble.Track.point_at(Marble.track_data(a), float(a.marble.beads[index].s))
		check(Marble.input(a, point, true), "the scripted shot fires")
		var guard := 0
		while not a.shot.is_empty() and guard < 400:
			Marble.tick(a, 1.0 / 120.0)
			guard += 1
		pump(a, 0.35)
	check(a.score >= 60, "each scripted shot clears its pair plus one")
	check(a.marble.beads.is_empty() and a.stage_wait > 0.0, "clearing the wave opens the next one")
	pump(a, 1.4)
	check(a.stage == 2 and not a.marble.beads.is_empty(), "the next wave is dealt and playable")

## The endless ladder: the five handcrafted maps differ, generated levels are
## reproducible, and a retry replays the same map and the same wave colours.
func test_levels() -> void:
	var a: Dictionary = Arcade.new_game("play_marble", 3, false, 1, 424242)
	check(int(a.level) == 1 and int(a.stage) == 1, "a fresh ladder starts on level one wave one")
	check(MarbleLevels.waves_of(Marble.level_config(a)).size() == 2, "level one deals two waves")
	var first_map: Array = Marble.level_config(a).get("track", [])
	var b: Dictionary = Arcade.new_game("play_marble", 3, false, 1, 424242)
	check(first_map == Marble.level_config(b).get("track", []), "the same seed deals the same handcrafted map")
	var g1: Dictionary = Arcade.new_game("play_marble", 9, false, 12, 424242)
	var g2: Dictionary = Arcade.new_game("play_marble", 9, false, 12, 424242)
	check(int(g1.level) == 12, "a generated level keeps its number")
	check(Marble.level_config(g1).get("track") == Marble.level_config(g2).get("track"),
		"the same world and level generate the same track")
	check(int(Marble.level_config(g1).get("gen", 0)) == MarbleLevels.GEN_VERSION, "the generator version travels with the level")
	var other: Dictionary = Arcade.new_game("play_marble", 9, false, 12, 999)
	check(Marble.level_config(other).get("track") != Marble.level_config(g1).get("track"),
		"a different save seed generates a different map")
	var shapes := {}
	for level in range(1, 11):
		var run: Dictionary = Arcade.new_game("play_marble", 1, false, level, 424242)
		shapes[str(Marble.level_config(run).track)] = true
	check(shapes.size() == 10, "the ten authored routes have different geometry")
	# A retry replays the same map, wave and colour sequence.
	var level3: Dictionary = Arcade.new_game("play_marble", 4, false, 3, 424242)
	level3.ready_for = 0.0
	for i in range(40):
		Marble.tick(level3, 1.0 / 60.0)
	var before: Array = []
	for bead in level3.marble.beads:
		before.append(int(bead.color))
	var seed_before: int = int(level3.marble.entry_queue.size())
	level3.score = 350
	level3.marble.beads[0].s = float(level3.marble.length) - 2.0
	Marble.tick(level3, 0.2)
	check(level3.ended and level3.hold_result, "hitting the hollow fails the level and holds the panel")
	check(Marble.retry_level(level3), "a failed level can be retried")
	check(not level3.ended and int(level3.score) == 0, "a retry rewinds the score to the level start")
	level3.ready_for = 0.0
	for i in range(40):
		Marble.tick(level3, 1.0 / 60.0)
	var again: Array = []
	for bead in level3.marble.beads:
		again.append(int(bead.color))
	check(again == before and int(level3.marble.entry_queue.size()) == seed_before,
		"a retry replays the same map and the same colours")
	# Validation and progress.
	check(Arcade.valid(level3), "a retried level is still valid")
	Marble.tick(level3, 0.0)
	check(Marble.valid(level3), "the level state survives a validation pass")
	var progress: Dictionary = Levels.progress({"camp": true}, "play_marble")
	check(int(progress.level) == 1 and int(progress.best) == 0, "progress defaults to level one")
	var camp := {}
	Levels.note(camp, "play_marble", 7, true)
	check(int(Levels.progress(camp, "play_marble").level) == 8, "clearing a level records the next one")
	check(int(Levels.progress(camp, "play_marble").best) == 7, "the best cleared level is remembered")
	Levels.note(camp, "play_marble", 7, false)
	check(int(Levels.progress(camp, "play_marble").best) == 7, "a failed retry never lowers the record")

func test_top_fx_redraw() -> void:
	var MarbleView := preload("res://scripts/garden_guard/s5_marble_view.gd")
	var a: Dictionary = Arcade.new_game("play_marble", 42, false)
	var view := MarbleView.new()
	view.configure(a, ThemeDB.fallback_font, 0)
	root.add_child(view)
	await process_frame
	var draws := [0]
	view.frame_layer.draw.connect(func(): draws[0] += 1)
	view.frame(a, 0.0, false, 0, null)
	await process_frame
	# Flying coin expires on a low-fps large dt step while HUD state is unchanged.
	view.coins[0] = {"age": 0.0, "life": 0.10, "delay": 0.0, "from": Vector2(349, 235)}
	view.frame(a, 0.01, false, 0, null)
	await process_frame
	check(view.frame_top_fx, "active flying coin marks frame_top_fx")
	var draws_active: int = draws[0]
	view.frame(a, 0.25, false, 0, null)
	await process_frame
	check(float(view.coins[0].life) == 0.0 and not view.frame_top_fx,
		"expired flying coin clears frame_top_fx even on a large dt frame")
	if DisplayServer.get_name() != "headless":
		check(draws[0] > draws_active, "expiring last coin triggers a clearing redraw of frame_layer")
	# Flying score card expires cleanly during a level-clear pause.
	a.level_done = true
	view.frame(a, 0.01, false, 0, null)
	view.spawn_fly(150)
	view.frame(a, 0.01, false, 0, null)
	await process_frame
	check(view.frame_top_fx, "active flying score card marks frame_top_fx during level-clear hold")
	var draws_fly_active: int = draws[0]
	view.frame(a, 1.50, false, 0, null)
	await process_frame
	check(not view.frame_top_fx and not view.effects.any(func(e): return float(e.life) > 0.0 and e.kind == "fly"),
		"expired flying score card clears frame_top_fx during level-clear hold")
	if DisplayServer.get_name() != "headless":
		check(draws[0] > draws_fly_active, "expiring last fly text triggers a clearing redraw of frame_layer")
	view.queue_free()
	await process_frame

func run() -> void:
	test_match()
	test_chain()
	test_absorption()
	test_insert_geometry()
	test_curve()
	test_specials()
	test_pressure()
	test_flight()
	test_insert_hold()
	test_entry()
	test_miss()
	test_aim()
	test_timing()
	test_playable()
	test_endings()
	test_save()
	test_levels()
	await test_top_fx_redraw()
	var report := FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.WRITE)
	report.store_string(JSON.stringify({"assertions": assertions, "failures": failures}, "\t"))
	report.close()
	print("S5 marble: ", assertions, " checks, ", failures.size(), " failures")
	quit(0 if failures.is_empty() else 1)
