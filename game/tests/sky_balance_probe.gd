extends SceneTree

# 平衡测量：实际 DPS、击毁时间、空屏时长、同屏密度与音频烘焙耗时。
# 结果写入 -- 之后传入的 JSON 路径。

const Battle = preload("res://scripts/garden_guard/sky_battle.gd")
const Driver = preload("res://tests/sky_driver.gd")
const Audio = preload("res://scripts/garden_guard/sky_audio.gd")
const Tuning = preload("res://scripts/garden_guard/sky_tuning.gd")

var report := {}
var report_path := ""

func _initialize() -> void:
	call_deferred("run")

func free_run(stage: int, power: int, weapons: Array) -> Battle:
	var run := Battle.new(stage, 93410, {"power": power, "weapons": weapons, "energy": 100})
	run.next_flight = run.flights.size()
	run.config.gate = 1.0e9
	run.invincible = 1.0e9
	run.drop_index = run.config.drops.size()
	return run

func dummy(run: Battle, x: float, y: float) -> void:
	run.spawn_enemy(6, (x - 28) / 344.0, 0.0, 0)
	var enemy = run.enemies.live.back()
	enemy.p = Vector2(x, y)
	enemy.x = x
	enemy.age = -100000.0
	enemy.hp = 1.0e9
	enemy.max_hp = 1.0e9
	enemy.speed = 0.0
	enemy.bias = 0.0
	enemy.path = "line"
	enemy.fire = 1.0e9
	enemy.armed = true

func measure(stage: int, power: int, weapons: Array, targets: int, seconds: float) -> Dictionary:
	var run := free_run(stage, power, weapons)
	run.cannon = .01
	run.secondary = [.01, .01, .01, .01]
	var xs := [200.0, 96.0, 304.0, 48.0, 352.0, 248.0, 152.0]
	for index in range(targets):
		dummy(run, xs[index % xs.size()], 170.0 + float(index) * 26.0)
	var start := run.damage_by.duplicate()
	var frames := int(seconds * 60.0)
	for frame in range(frames):
		run.player = Vector2(200, 520)
		run.advance(1.0 / 60.0, Vector2.ZERO, Vector2.INF)
	var total := 0.0
	var by := {}
	for key in run.damage_by:
		var gained: float = float(run.damage_by[key]) - float(start.get(key, 0.0))
		by[key] = snappedf(gained / seconds, .1)
		total += gained
	return {"dps": snappedf(total / seconds, .1), "by": by,
		"peak_friendly": run.friendly.peak}

func dps_table() -> void:
	var rows := []
	var sets := [
		{"label": "cannon", "weapons": []},
		{"label": "cannon+missile", "weapons": ["missile"]},
		{"label": "cannon+missile+laser", "weapons": ["missile", "laser"]},
		{"label": "all", "weapons": ["missile", "laser", "chain", "wing"]},
	]
	for power in range(1, 7):
		for spec in sets:
			var single := measure(3, power, spec.weapons, 1, 14.0)
			var multi := measure(3, power, spec.weapons, 6, 14.0)
			rows.append({"power": power, "set": spec.label, "single": single.dps,
				"multi": multi.dps, "by": single.by, "peak_friendly": single.peak_friendly})
	report.dps = rows

func enemy_ttk() -> void:
	var rows := []
	var labels := ["small", "mid", "heavy", "elite"]
	for stage in [1, 5, 10, 20]:
		for power in [1, 3, 6]:
			var row := {"stage": stage, "power": power}
			for type in [0, 4, 3, 8]:
				var run := free_run(stage, power, ["missile", "laser", "chain", "wing"])
				run.cannon = .01
				run.secondary = [.01, .01, .01, .01]
				dummy(run, 200.0, 170.0)
				var enemy = run.enemies.live.back()
				enemy.type = type
				enemy.hp = 1.0e9
				enemy.max_hp = 1.0e9
				var start := run.damage_by.duplicate()
				for frame in range(int(6.0 * 60.0)):
					run.player = Vector2(200, 520)
					run.advance(1.0 / 60.0, Vector2.ZERO, Vector2.INF)
				var total := 0.0
				for key in run.damage_by:
					total += float(run.damage_by[key]) - float(start.get(key, 0.0))
				var dps: float = total / 6.0
				var base: float = Battle.Routes.enemy_hp(type, stage)
				row[labels[[0, 4, 3, 8].find(type)]] = snappedf(base / maxf(1.0, dps), .01)
				if type == 0:
					row["dps"] = snappedf(dps, .1)
			rows.append(row)
	report.ttk = rows

func boss_dps() -> void:
	var rows := []
	for stage in [1, 2, 3, 4, 5, 10]:
		var power := 4 if stage == 1 else 6
		var weapons := ["missile"] if stage == 1 else ["missile", "laser", "chain", "wing"]
		var run := Battle.new(stage, 93410, {"power": power, "weapons": weapons, "energy": 100})
		run.change_phase("boss")
		run.boss_vulnerable = true
		run.boss_hp = 1.0e9
		run.boss_max = 1.0e9
		run.boss_lock = 1.0e9
		run.boss_position = Vector2(200, 160)
		run.invincible = 1.0e9
		run.cannon = .01
		run.secondary = [.01, .01, .01, .01]
		var start := run.damage_by.duplicate()
		for frame in range(int(10.0 * 60.0)):
			run.player = Vector2(run.boss_position.x, 400)
			run.advance(1.0 / 60.0, Vector2.ZERO, Vector2.INF)
		var total := 0.0
		for key in run.damage_by:
			total += float(run.damage_by[key]) - float(start.get(key, 0.0))
		rows.append({"stage": stage, "power": power, "dps": snappedf(total / 10.0, .1),
			"hp": Tuning.boss_hp(stage, int(run.config.boss)),
			"seconds": snappedf(Tuning.boss_hp(stage, int(run.config.boss)) / maxf(1.0, total / 10.0), .01)})
	report.boss_dps = rows

func flight(stage: int, gear: Dictionary, limit: float, seed_value: int = 93410) -> Dictionary:
	var run := Battle.new(stage, seed_value, gear)
	var target := Battle.HOME
	var frames := int(limit * 60.0)
	for frame in range(frames):
		if frame % 6 == 0:
			target = Driver.choose(run, target)
		if run.phase == "boss":
			run.use_super()
		run.advance(1.0 / 60.0, Vector2.ZERO, target)
		run.sounds.clear()
		if run.phase in ["won", "lost"]:
			break
	return {"stage": stage, "phase": run.phase, "seconds": snappedf(run.clock, .01),
		"boss_seconds": snappedf(run.boss_seconds, .01), "hull": run.hull, "score": run.score,
		"blank_peak": snappedf(run.blank_peak, .01),
		"alive_avg": snappedf(run.alive_sum / maxf(.01, run.alive_time), .01),
		"alive_peak": run.enemies.peak, "bullet_peak": run.hostile.peak,
		"power": run.power, "weapons": run.weapons.size(), "combo_peak": run.combo_peak,
		"hits": run.hits,
		"boss_phase": run.boss_phase, "credit": run.economy_credit,
		"damage": run.damage_by.duplicate(), "tier_kills": run.tier_kills,
		"tier_age": run.tier_age.map(func(v): return snappedf(v, .01))}

func campaign() -> void:
	var rows := []
	var gear := {}
	for stage in [1, 2, 3, 4, 5, 6, 10, 20, 50, 100]:
		var row := {}
		for attempt in range(3):
			Driver.salt = float(attempt) * 7.3 + float(stage)
			row = flight(stage, gear, 170.0, 93410 + attempt * 7717)
			row["attempts"] = attempt + 1
			if row.phase == "won":
				break
		rows.append(row)
		if row.phase == "won":
			gear = {"power": row.power, "weapons": [], "energy": 0}
	report.campaign = rows

func audio_timing() -> void:
	var start := Time.get_ticks_usec()
	var cues := Audio.new()
	cues.prepare()
	var sfx_ms := (Time.get_ticks_usec() - start) / 1000.0
	start = Time.get_ticks_usec()
	var stage: AudioStreamWAV = cues.music_stream("stage")
	var stage_ms := (Time.get_ticks_usec() - start) / 1000.0
	start = Time.get_ticks_usec()
	var boss: AudioStreamWAV = cues.music_stream("boss")
	var boss_ms := (Time.get_ticks_usec() - start) / 1000.0
	report.audio = {"sfx_ms": snappedf(sfx_ms, .1), "stage_ms": snappedf(stage_ms, .1),
		"boss_ms": snappedf(boss_ms, .1), "stage_seconds": snappedf(float(stage.data.size() * .5) / Audio.RATE, .01),
		"boss_seconds": snappedf(float(boss.data.size() * .5) / Audio.RATE, .01),
		"cues": Audio.CUES.size()}

func run() -> void:
	report_path = OS.get_cmdline_user_args()[0]
	audio_timing()
	dps_table()
	enemy_ttk()
	boss_dps()
	campaign()
	var file := FileAccess.open(report_path, FileAccess.WRITE)
	file.store_string(JSON.stringify(report, "\t"))
	file.close()
	print("SKY BALANCE DONE")
	quit(0)
