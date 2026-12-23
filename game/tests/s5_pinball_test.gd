extends SceneTree

const Arcade = preload("res://scripts/garden_guard/s5_arcade.gd")
const Rules = Arcade.Deluxe
const Pinball = Rules.Pinball
const Layout = Pinball.Layout
const Model = preload("res://scripts/garden_guard/model.gd")
const Store = preload("res://scripts/garden_guard/save_store.gd")
var checks := 0
var failures: Array[String] = []

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)

func fresh(easy: bool = false) -> Dictionary:
	var table := Rules.new_game("play_pinball", 982, easy)
	table.ready_for = 0.0
	return table

func put(a: Dictionary, p: Vector2, v: Vector2) -> void:
	a.await_launch = false
	a.pinball.balls = [Pinball.ball(a, p, v)]
	a.pinball.multiball = false

func run_for(a: Dictionary, seconds: float, hz: float = 120.0) -> void:
	for i in range(roundi(seconds * hz)):
		Rules.tick(a, 1.0 / hz)

func count(a: Dictionary, kind: String) -> int:
	return a.events.filter(func(e): return e.kind == kind).size()

func test_launch() -> void:
	var standard := fresh()
	standard.pinball.charging = true
	run_for(standard, .55)
	check(standard.elapsed == 0 and standard.pinball.charge > Pinball.PRECISE_MIN, "charging pauses round time and reaches the green zone")
	check(Rules.launch(standard) and not Rules.launch(standard), "single release produces one ball")
	run_for(standard, .7)
	check(count(standard, "precision") == 1 and standard.pinball.balls[0].mode == "free", "precise release scores once on table entry")
	var slow := fresh()
	Rules.launch(slow)
	run_for(slow, .7)
	check(count(slow, "precision") == 0 and slow.pinball.balls[0].mode == "launch", "quick tap uses a weaker shot")
	var restored: Dictionary = Model.normalize(JSON.parse_string(JSON.stringify(standard, "", true, true)))
	check(Rules.valid(restored), "active table round-trips through JSON")
	Rules.tick(restored, 1.0 / 60)
	check(Rules.valid(restored), "restored table advances")
	restored.pinball.cd = [0]
	check(not Rules.valid(restored), "bad cooldown array is rejected")

func test_physics() -> void:
	for side in range(2):
		var upward: Array[float] = []
		for length in [18.0, 42.0]:
			var a := fresh()
			var sign_x := 1.0 if side == 0 else -1.0
			var axis := Vector2(sign_x * cos(Layout.REST), sin(Layout.REST))
			var normal := Vector2(sign_x * sin(Layout.REST), -cos(Layout.REST))
			var p: Vector2 = Layout.PIVOTS[side] + axis * length + normal * 13.0
			put(a, p, Vector2(0, 155))
			Rules.input(a, Vector2(p.x, 304), true)
			run_for(a, .025)
			upward.append(a.velocity[1])
			check(count(a, "flipper") == 1 and Rules.valid(a), "powered flipper makes one valid strike")
		check(upward[0] < -180 and upward[1] < upward[0] - 90, "tip transfers more speed than pivot on side " + str(side) + " speeds=" + str(upward))
	for i in range(12):
		var a := fresh()
		put(a, Vector2(116, 165 + i * 4.3), Vector2(-Pinball.MAX_SPEED, -94 + i * 16))
		run_for(a, .075)
		check(a.ball[0] > 108 and not a.await_launch and Rules.valid(a), "maximum-speed wall shot stays on the playfield")
	var a := fresh()
	put(a, Layout.FLOWERS[2] + Vector2(0, 23), Vector2(0, -Pinball.MAX_SPEED))
	run_for(a, .09)
	check(count(a, "bumper") == 1 and a.velocity[1] > 480, "high-speed flower responds without repeat scoring")
	var sling := fresh()
	put(sling, Vector2(152, 244), Vector2(-300, 150))
	run_for(sling, .08)
	check(count(sling, "sling") == 1 and sling.velocity[1] < 0, "sling produces one inward kick")
	var stuck := fresh()
	put(stuck, Vector2(101 + Layout.RADIUS + 2.6, 251), Vector2.ZERO)
	var item: Dictionary = stuck.pinball.balls[0]
	item.still = 1.399
	Rules.tick(stuck, Pinball.STEP)
	check(count(stuck, "unstick") == 1 and stuck.velocity[1] < -100, "stuck ball receives a deterministic recovery")

func test_missions() -> void:
	var a := fresh()
	for p in Layout.SEEDS:
		put(a, p, Vector2.DOWN * 70)
		Rules.tick(a, Pinball.STEP)
	check(a.pinball.seeds == 15 and a.pinball.mission == 1 and a.multiplier == 2, "four lights complete sowing and unlock irrigation")
	put(a, Layout.WATER + Vector2(0, 19), Vector2.UP * 360)
	run_for(a, .17)
	check(a.pinball.mission == 2 and count(a, "splash") > 0, "water collision completes irrigation and emits timed splashes")
	var flower: Vector2 = Layout.FLOWERS[a.pinball.flower_goal]
	put(a, flower + Vector2(0, 22), Vector2.UP * 370)
	Rules.tick(a, Pinball.STEP)
	check(a.pinball.mission == 3, "designated flower unlocks crop bank")
	for p in Layout.CROPS:
		put(a, p + Vector2(0, 12), Vector2.UP * 420)
		Rules.tick(a, Pinball.STEP)
	check(a.pinball.crops == 7 and a.pinball.mission == 4 and a.pinball.multiball and a.pinball.balls.size() == 3, "third drop target triggers harvest and three balls")
	check(count(a, "harvest") == 1 and Rules.valid(a), "harvest is committed once and saves")
	var pool: Array = a.pinball.balls
	pool[1].y = 352.0
	pool[2].y = 352.0
	Rules.tick(a, Pinball.STEP)
	check(not a.pinball.multiball and a.lives == 3 and a.pinball.crops == 0, "draining the two added balls ends multiball without consuming a life and resets crops")
	# Seed lamps cycle again during later missions instead of staying dead.
	var score_before_lamps: int = a.score
	for p in Layout.SEEDS:
		put(a, p, Vector2.DOWN * 70)
		Rules.tick(a, Pinball.STEP)
	check(a.pinball.seeds == 0 and a.score > score_before_lamps + 40, "lighting all four seed lamps outside Mission 0 grants full-bank bonus and resets")
	put(a, Layout.WIND + Vector2(0, 13), Vector2.UP * 550)
	run_for(a, 1.15)
	check(a.pinball.mission == 5 and a.multiplier == 5, "windmill counts two physical revolutions and multiplier climbs to 5x")
	for i in range(2):
		put(a, Layout.BRIDGE_MOUTH + Vector2(0, 2), Vector2.UP * 340)
		run_for(a, .1)
		check(a.pinball.balls[0].mode == "bridge" and Rules.valid(a), "ascending shot enters and saves during the bridge path")
		run_for(a, .8)
	check(a.pinball.completed == 6 and a.pinball.mission == 0 and a.pinball.seeds == 0, "two traversals complete the task cycle")
	put(a, Layout.CAVE + Vector2(7, 0), Vector2.LEFT * 200)
	run_for(a, .15)
	check(a.pinball.balls[0].mode == "cave" and Rules.valid(a), "reward cave captures the moving ball")
	run_for(a, .75)
	check(count(a, "eject") == 1 and a.pinball.balls[0].mode == "free", "cave ejects once into open play")

func test_regression() -> Dictionary:
	var legacy := Arcade.legacy_new_game("play_pinball", 982, false)
	legacy.duration = 60.0
	legacy.elapsed = 59.9
	Arcade.tick(legacy, .2)
	check(legacy.elapsed > 60.0 and not legacy.ended and Arcade.valid(legacy),
		"the version-three table also keeps playing after its old deadline")
	var old := fresh()
	old.erase("pinball")
	old.merge({"score": 32, "lives": 2, "elapsed": 17.0, "ball": [240.0, 210.0], "velocity": [60.0, 42.0],
		"await_launch": false, "targets": [true, false, false, false], "bumper_cd": [0.0, 0.0, 0.0], "flipper": 0.0, "save_for": 0.0}, true)
	check(Rules.valid(old), "previous version-four table still loads")
	Rules.tick(old, 1.0 / 60)
	check(old.await_launch and old.score == 32 and old.elapsed == 17 and old.lives == 2 and Rules.valid(old), "old table resumes through the shooter without losing round totals")
	var left := fresh()
	Rules.launch(left)
	var right := left.duplicate(true)
	run_for(left, 4, 60)
	run_for(right, 4, 144)
	check(left.pinball.balls == right.pinball.balls and left.score == right.score and is_equal_approx(left.elapsed, right.elapsed), "60 and 144 Hz frame schedules advance identical fixed steps")
	var histogram := {}
	var scores: Array[int] = []
	var timing := Time.get_ticks_usec()
	for i in range(6):
		var table := Rules.new_game("play_pinball", i + 600, i % 2 == 0)
		table.ready_for = 0.0
		var previous_seq := 0
		for frame in range(7200):
			if table.ended:
				break
			if table.await_launch:
				table.pinball.charge = [.24, .6, .94][(i + table.shots) % 3]
				Rules.launch(table)
			elif table.ball[1] > 277 and table.ball[1] < 313 and table.velocity[1] > 35:
				Rules.input(table, Vector2(table.ball[0], 306), true)
			Rules.tick(table, 1.0 / 60)
			if frame % 15 == 0 and not Rules.valid(table):
				check(false, "integrated session stays valid at frame " + str(frame))
				break
			for e in table.events:
				if e.seq > previous_seq:
					histogram[e.kind] = histogram.get(e.kind, 0) + 1
					previous_seq = e.seq
		scores.append(table.score)
	check(histogram.get("bumper", 0) >= 6 and histogram.get("flipper", 0) >= 6 and histogram.has("chain_bonus"), "normal serves and timed flippers reach active mechanisms and earn a combo")
	return {"scores": scores, "events": histogram, "elapsed_ms": (Time.get_ticks_usec() - timing) / 1000.0}

func test_settlement() -> void:
	var model := Model.new()
	var store := Store.new()
	store.folder = "user://pinball_rebuild"
	model.state.mode = "pet"
	model.camp_goals.start_activity("play_pinball")
	var a: Dictionary = model.state.camp.activity
	a.ready_for = 0.0
	a.elapsed = 119.9
	Rules.launch(a)
	run_for(a, 1.0)
	check(a.elapsed > 120.0 and not a.ended and not a.pinball.balls.is_empty(),
		"the ball keeps moving past the old round deadline")
	check(store.save(model.state), "active game saves to disk")
	var saved: Variant = store.load_state()
	var resumed: Dictionary = saved.camp.activity if saved is Dictionary else {}
	check(not resumed.is_empty() and is_equal_approx(resumed.elapsed, a.elapsed)
		and resumed.pinball.mission == a.pinball.mission
		and resumed.pinball.progress == a.pinball.progress and resumed.pinball.seeds == a.pinball.seeds
		and Vector2(resumed.ball[0], resumed.ball[1]).is_equal_approx(Vector2(a.ball[0], a.ball[1]))
		and Vector2(resumed.velocity[0], resumed.velocity[1]).is_equal_approx(Vector2(a.velocity[0], a.velocity[1])),
		"load preserves the actual ball and task state")
	a.score = 151
	a.pinball.completed = 4
	a.economy_ms = 60000.0
	var expected: int = model.camp_goals.Registry.quote(a.kind, model.camp_goals.Registry.credit(a), 60000)
	Rules.end(a, true)
	a.end_for = 0.0
	var coins: int = model.state.profile.coins
	model.camp_goals.activity_tick(Pinball.STEP)
	model.camp_goals.finish_activity()
	check(model.state.profile.coins == coins + expected and model.state.camp.activity_result.missions == 4,
		"settlement pays the V3 quote once and records completed missions")
	check(store.save(model.state) and store.load_state().camp.activity_result.missions == 4, "mission summary survives disk reload")

func test_v2_contrast() -> void:
	var PinballView := preload("res://scripts/garden_guard/s5_pinball_view.gd")
	var bg := Color("61906e")
	var lum := func(c: Color) -> float:
		return 0.2126 * pow(c.r, 2.2) + 0.7152 * pow(c.g, 2.2) + 0.0722 * pow(c.b, 2.2)
	var bg_l: float = lum.call(bg)
	var fg_l: float = lum.call(PinballView.ENAMEL_LABEL)
	var sh_l: float = lum.call(PinballView.ENAMEL_SHADOW)
	var direct_contrast: float = (maxf(fg_l, bg_l) + 0.05) / (minf(fg_l, bg_l) + 0.05)
	var outline_contrast: float = (maxf(fg_l, sh_l) + 0.05) / (minf(fg_l, sh_l) + 0.05)
	check(direct_contrast >= 3.4 and outline_contrast >= 10.0,
		"V2 enamel gauge labels maintain high contrast (direct=%.2f, outline=%.2f)" % [direct_contrast, outline_contrast])

func run() -> void:
	test_launch()
	test_physics()
	test_missions()
	test_settlement()
	test_v2_contrast()
	var simulation := test_regression()
	var result := {"assertions": checks, "failures": failures, "simulation": simulation}
	var out := FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.WRITE)
	out.store_string(JSON.stringify(result, "\t"))
	out.close()
	print(JSON.stringify(result))
	quit(0 if failures.is_empty() else 1)
