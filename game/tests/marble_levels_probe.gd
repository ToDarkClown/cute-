extends SceneTree
## Diagnostic probe for the marble level catalogue. Prints geometry metrics so a
## bad handcrafted track can be fixed with numbers instead of guesses.

const Levels = preload("res://scripts/garden_guard/s5_procedural_levels.gd")
const MarbleLevels = preload("res://scripts/garden_guard/s5_marble_levels.gd")
const Track = MarbleLevels.Track

func _initialize() -> void:
	call_deferred("run")

func metrics(cfg: Dictionary) -> Dictionary:
	var data := MarbleLevels.track_of(cfg)
	var pts: PackedVector2Array = data.points
	var out := Rect2(pts[0], Vector2.ZERO)
	for p in pts:
		out = out.expand(p)
	return {
		"length": data.length,
		"radius": MarbleLevels.min_radius(pts),
		"clear": MarbleLevels.self_clear(pts),
		"shooter": MarbleLevels.shooter_clear(pts, MarbleLevels.launcher(cfg)),
		"sight": MarbleLevels.sight_ratio(pts, MarbleLevels.launcher(cfg)),
		"time": MarbleLevels.play_time(cfg),
		"box": [out.position.x, out.position.y, out.end.x, out.end.y]
	}

func run() -> void:
	var world := 20261127
	print("--- handcrafted ---")
	for level in range(1, 11):
		var cfg := MarbleLevels.config_for(level, world)
		var m := metrics(cfg)
		var verdict := MarbleLevels.validate(cfg)
		print("L%d %-8s len=%.0f r=%.1f clear=%s shoot=%.0f sight=%.2f time=%.1f waves=%d box=%s %s" % [
			level, cfg.name, m.length, m.radius, str(m.clear), m.shooter, m.sight, m.time,
			cfg.waves.size(), str(m.box), "OK" if verdict.ok else str(verdict.reasons)])
	print("--- generated 11..40 ---")
	for level in range(11, 41):
		var cfg := MarbleLevels.config_for(level, world)
		var m := metrics(cfg)
		print("L%-4d %-8s %-8s len=%.0f r=%.1f clear=%s sight=%.2f time=%.1f waves=%d try=%d %s" % [
			level, cfg.template, cfg.challenge, m.length, m.radius, str(m.clear), m.sight, m.time,
			cfg.waves.size(), int(cfg.get("attempts", 1)), "FALLBACK" if cfg.get("fallback", false) else ""])
	print("--- sweep 11..1010 ---")
	var start := Time.get_ticks_msec()
	var failures := 0
	var fallbacks := 0
	var reasons := {}
	var tries := 0
	var worst_time := 999.0
	var worst_level := 0
	for level in range(11, 1011):
		var cfg := MarbleLevels.config_for(level, world)
		var verdict := MarbleLevels.validate(cfg)
		tries += int(cfg.get("attempts", 1))
		if cfg.get("fallback", false):
			fallbacks += 1
		if not verdict.ok:
			failures += 1
			for reason in verdict.reasons:
				reasons[reason] = int(reasons.get(reason, 0)) + 1
		var t := MarbleLevels.play_time(cfg)
		if t < worst_time:
			worst_time = t
			worst_level = level
	print("levels=1000 failures=%d fallbacks=%d avg_try=%.2f ms=%d worst_time=%.1f@L%d reasons=%s" % [
		failures, fallbacks, float(tries) / 1000.0, Time.get_ticks_msec() - start, worst_time, worst_level,
		str(reasons)])
	print("--- determinism ---")
	var a := MarbleLevels.config_for(37, world)
	var fresh := MarbleLevels.generate(37, world)
	print("same=%s repeat=%s" % [str(a.track == fresh.track), str(a.waves[0].seed == fresh.waves[0].seed)])
	var other := MarbleLevels.config_for(37, world + 1)
	print("other_world_differs=%s" % str(a.track != other.track))
	quit(0)
