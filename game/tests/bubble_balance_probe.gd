extends SceneTree
## Observation-only probe for the V2.3 report: how often the ammo slot actually
## holds a special, and how a plain straight-ahead run behaves. Changes nothing.

const Arcade = preload("res://scripts/garden_guard/s5_arcade.gd")
const Deluxe = Arcade.Deluxe
const Bubble = Deluxe.Bubble

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var rounds := 24
	var shots := 0
	var specials := 0
	var clears := 0
	var stages := 0
	var stage_reward := 0
	var power_ready := 0
	var max_fall := 0
	var max_pop := 0
	var big_falls := 0
	var combos := []
	for seed_value in range(1, rounds + 1):
		var a := Deluxe.new_game("play_bubble", seed_value * 7717, false, 1, true, 20261128)
		a.ready_for = 0.0
		var guard := 0
		while not a.ended and guard < 4000:
			guard += 1
			if a.stage_wait > 0.0:
				Deluxe.tick(a, 1.0)
				continue
			if a.bubble.press > 0.0:
				Deluxe.tick(a, .1)
				continue
			if a.color >= Bubble.BOMB:
				specials += 1
			if Deluxe.input(a, Vector2(240, 120), true):
				shots += 1
			Deluxe.tick(a, .32)
		max_fall = maxi(max_fall, int(a.bubble.max_fall))
		max_pop = maxi(max_pop, int(a.bubble.max_pop))
		big_falls += int(int(a.bubble.max_fall) >= 10)
		for i in range(a.events.size()):
			var e: Dictionary = a.events[i]
			if e.kind == "power_ready":
				power_ready += 1
		combos.append(a.best_combo)
		stages += a.stage
		if a.bubble.cleared > 0:
			clears += 1
		# The first ammo of every level above one is a rainbow by design.
		stage_reward += maxi(0, a.bubble.reached - 1)
	var report := {
		"rounds": rounds,
		"shots": shots,
		"specials_fired": specials,
		"special_share": snappedf(float(specials) / float(maxi(1, shots)), 0.001),
		"power_ready": power_ready,
		"stage_reward_rainbows": stage_reward,
		"avg_stage": snappedf(float(stages) / float(rounds), 0.01),
		"avg_best_combo": snappedf(combos.reduce(func(x, y): return x + y, 0) / float(maxi(1, combos.size())), 0.01),
		"max_fall": max_fall,
		"max_pop": max_pop,
		"rounds_with_big_fall": big_falls,
	}
	var path: String = OS.get_cmdline_user_args()[0]
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(JSON.stringify(report, "\t"))
	file.close()
	print("balance: ", JSON.stringify(report))
	quit(0)
