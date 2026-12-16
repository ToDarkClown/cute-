extends SceneTree

# 比较只求过关和主动拦截。只读目标位置，经 battle.advance 改变航向，不能免伤或瞬移。
const Battle := preload("res://scripts/garden_guard/sky_battle.gd")
const Driver := preload("res://tests/sky_driver.gd")
var rows := []
var failures := []

func _initialize() -> void:
	run.call_deferred()

func pursuit(b: Battle, fallback: Vector2) -> Vector2:
	var front := -1.0
	var aim := fallback
	for unit in b.enemies.live:
		if not unit.armed or not b.cards.marked(unit): continue
		var t := clampf((518.0 - float(unit.p.y)) / (Battle.Tuning.CANNON_SPEED + float(unit.speed)), 0, .40)
		var x := float(unit.p.x)
		match unit.path:
			"snake":
				x = unit.x + sin((unit.age + t) * 2.9 + unit.seed) * 34 + unit.bias * (unit.age + t) * 7
			"flank", "cross":
				var side := signf(unit.bias) if unit.bias != 0.0 else signf(200 - unit.x)
				x = unit.x + side * (sin((unit.age + t) * .85) * 86 if unit.path == "flank" else sin((unit.age + t) * .7) * 118)
		var priority := float(unit.p.y) - .18 * absf(b.player.x - x)
		if priority > front:
			front = priority
			aim = Vector2(clampf(x, 25, 375), 520)
	return aim

func intercept(n: int, route: String, level: int, armed: bool) -> Dictionary:
	var gear := {"power": level, "weapons": Battle.WEAPONS if armed else [], "energy": 0}
	var b := Battle.new(n, 93410, gear)
	b.begin_cards(13, 1, true)
	b.cards.event_preference = "squad"
	var c := b.cards
	var aim := Battle.HOME
	var size := 0
	var start := 0.0
	Driver.salt = n
	for i in 36 * 60:
		if not c.offer.is_empty():
			if not b.choose_card(13,1,1,route): failures.append("unexpected offer")
			c.preview(1)
		if i % 6 == 0:
			aim = Driver.choose(b, aim) if c.event_state != "active" else pursuit(b, aim)
		b.advance(1.0/60.0, Vector2.ZERO, aim)
		b.sounds.clear()
		if c.event_state == "active" and size == 0:
			size = c.remaining
			start = b.clock
		if c.event_state in ["failed", "success", "canceled"] or b.hull <= 0: break
	return {"stage": n, "gear": gear, "picks": c.picks, "phase": b.phase, "hull": b.hull,
		"event": c.event_state, "size": size, "start_s": start, "duration": b.clock - start,
		"remaining": c.remaining, "deadline": c.deadline}

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if "--test-user" not in args or DisplayServer.get_name() != "headless":
		quit(2)
		return
	for n in [1,2,5]:
		for route in ["fan", "beam", "guard"]:
			for armed in [false, true]:
				var r := intercept(n, route, 6 if armed or n == 5 else (1 if n == 1 else 5), armed)
				if r.size < 3 or r.event not in ["failed", "success"]: failures.append("unreachable squad")
				rows.append(r)
				print(n, " ", route, " ", armed, " ", r.event, " / ", r.remaining, " of ", r.size)
	var file := FileAccess.open(args[0], FileAccess.WRITE)
	file.store_string(JSON.stringify({"rows":rows,"failures":failures},"\t"))
	file.close()
	quit(0 if failures.is_empty() else 1)
