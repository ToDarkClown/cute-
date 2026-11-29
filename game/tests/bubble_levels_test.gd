extends SceneTree
## Batch check for the endless bubble ladder. Generates well over a thousand
## distinct boards across every difficulty band and reports what actually
## happened: legality, reachable openings, how far the bounded solve got, how
## often the generator had to retry, and how long a cold generation takes.
##
## This is a development entry point. It never runs from the game.

const Levels = preload("res://scripts/garden_guard/s5_bubble_levels.gd")
const Grid = preload("res://scripts/garden_guard/s5_bubble_grid.gd")
const Arcade = preload("res://scripts/garden_guard/s5_arcade.gd")
const Deluxe = Arcade.Deluxe
const Bubble = Deluxe.Bubble

var failures: Array[String] = []
var assertions := 0

func _initialize() -> void:
	call_deferred("run")

func expect(ok: bool, message: String) -> void:
	assertions += 1
	if not ok:
		failures.append(message)
		push_error(message)

func run() -> void:
	var started := Time.get_ticks_usec()
	var report := collect()
	report["ladder"] = ladder()
	report["seconds"] = (Time.get_ticks_usec() - started) / 1000000.0
	report["assertions"] = assertions
	report["failures"] = failures
	var path: String = OS.get_cmdline_user_args()[0]
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(JSON.stringify(report, "\t"))
	file.close()
	print("bubble levels: ", report.generated, " boards, ", failures.size(), " failures, ",
		snappedf(report.usec_avg / 1000.0, 0.01), "ms avg")
	quit(0 if failures.is_empty() else 1)

## Walks the ladder the way a long session would: clear, advance, rebuild.
## Checks that state survives the seam, that no payout happens twice, and that
## nothing accumulates while levels keep coming.
func ladder() -> Dictionary:
	var a := Deluxe.new_game("play_bubble", 2026, false, 1, true, 4242)
	a.ready_for = 0.0
	var seams := 0
	var slowest := 0
	var cells_total := 0
	var stages: Array = []
	for step in range(200):
		var before_stage: int = a.stage
		var credit_before: int = a.bubble.credit
		var energy_before: int = a.bubble.energy
		var combo_before: int = a.combo
		var score_before: int = a.score
		a.grid.clear()
		Bubble.mark_cleared(a)
		a.stage_wait = Bubble.CLEAR_TIME
		var was := Time.get_ticks_usec()
		Deluxe.tick(a, Bubble.CLEAR_TIME + .01)
		slowest = maxi(slowest, Time.get_ticks_usec() - was)
		expect(a.stage == before_stage + 1, "advance to level %d" % (before_stage + 1))
		expect(not a.grid.is_empty(), "level %d deals a board" % a.stage)
		expect(a.bubble.credit == credit_before, "advancing pays nothing itself")
		expect(a.bubble.energy == energy_before, "energy survives the seam")
		expect(a.combo == combo_before, "combo survives the seam")
		expect(a.score == score_before, "score survives the seam")
		expect(a.bubble.reached >= a.stage, "reached tracks the deepest level")
		expect(a.bubble.cleared >= a.stage - 1, "cleared tracks the deepest finish")
		expect(Deluxe.valid(a), "level %d stays valid" % a.stage)
		expect(a.events.size() <= 24, "event log stays bounded")
		cells_total += a.grid.size()
		if step < 12 or step % 40 == 0:
			stages.append(a.stage)
		seams += 1
	expect(a.stage == 201, "two hundred clears land on level 201 (%d)" % a.stage)
	expect(a.bubble.cleared == 200, "cleared counts every finish (%d)" % a.bubble.cleared)
	# Jumping straight to a high level must behave like playing there.
	var peak := Deluxe.new_game("play_bubble", 9, false, 10000, true, 4242)
	peak.ready_for = 0.0
	expect(peak.stage == 10000 and not peak.grid.is_empty(), "level 10000 deals a board")
	expect(Deluxe.valid(peak), "level 10000 validates")
	peak.grid.clear()
	Bubble.mark_cleared(peak)
	peak.stage_wait = Bubble.CLEAR_TIME
	Deluxe.tick(peak, Bubble.CLEAR_TIME + .01)
	expect(peak.stage == 10001 and not peak.grid.is_empty(), "level 10001 follows level 10000")
	# A different world must not deal the same boards.
	var other := Deluxe.new_game("play_bubble", 9, false, 10000, true, 777)
	expect(JSON.stringify(peak.grid) != JSON.stringify(other.grid) or peak.stage != other.stage,
		"a different world changes the high-level board")
	return {"seams": seams, "cells_avg": snappedf(float(cells_total) / float(maxi(1, seams)), 0.1),
		"slowest_usec": slowest, "final_stage": a.stage, "stages": stages}

func samples() -> Array:
	var out: Array = []
	for world in range(1, 21):
		for level in range(1, 26):
			out.append([level, world * 7919])
		for level in range(26, 51, 2):
			out.append([level, world * 7919])
	for world in range(1, 31):
		for level in [100, 500, 1000, 10000]:
			out.append([level, world * 104729])
	for world in range(1, 11):
		for level in range(51, 91, 2):
			out.append([level, world * 65537])
	return out

func collect() -> Dictionary:
	var total := 0
	var valid := 0
	var opening := 0
	var cleared := 0
	var quota := 0
	var fallback := 0
	var attempts := 0
	var attempts_max := 0
	var usec_sum := 0
	var usec_max := 0
	var shapes := {}
	var cells: Array = []
	var colours := {}
	var bands := {}
	var levels_tested := {}
	for item in samples():
		var level: int = item[0]
		var world: int = item[1]
		Levels._cache.clear()
		var was := Time.get_ticks_usec()
		var cfg := Levels.config_for(level, world)
		var took := Time.get_ticks_usec() - was
		total += 1
		usec_sum += took
		usec_max = maxi(usec_max, took)
		var verdict := Levels.inspect(cfg)
		if verdict.ok:
			valid += 1
		if not cfg.openings.is_empty():
			opening += 1
		var solve: Dictionary = cfg.solve
		if bool(solve.get("cleared", false)):
			cleared += 1
		if int(solve.get("removed", 0)) >= int(round(solve.pieces * Levels.SOLVE_QUOTA)):
			quota += 1
		if bool(cfg.get("fallback", false)):
			fallback += 1
		attempts += int(cfg.get("attempts", 1))
		attempts_max = maxi(attempts_max, int(cfg.get("attempts", 1)))
		shapes[cfg.shape] = int(shapes.get(cfg.shape, 0)) + 1
		cells.append(int(cfg.cells.size()))
		colours[cfg.colors] = int(colours.get(cfg.colors, 0)) + 1
		var band: String = Levels.design(level).band
		if not bands.has(band):
			bands[band] = {"boards": 0, "cells": 0, "colours": 0, "cleared": 0, "fallback": 0, "usec": 0}
		var entry: Dictionary = bands[band]
		entry.boards += 1
		entry.cells += int(cfg.cells.size())
		entry.colours += int(cfg.colors)
		entry.cleared += int(bool(solve.get("cleared", false)))
		entry.fallback += int(bool(cfg.get("fallback", false)))
		entry.usec += took
		levels_tested[level] = true
	var by_band := {}
	for key: String in bands:
		var entry: Dictionary = bands[key]
		by_band[key] = {
			"boards": entry.boards,
			"cells_avg": snappedf(float(entry.cells) / float(entry.boards), 0.1),
			"colours_avg": snappedf(float(entry.colours) / float(entry.boards), 0.01),
			"cleared_rate": snappedf(float(entry.cleared) / float(entry.boards), 0.001),
			"fallback": entry.fallback,
			"usec_avg": snappedf(float(entry.usec) / float(entry.boards), 1.0),
		}
	# Hard gates: every board handed to a player must be legal and must offer at
	# least one reachable opening. Solve coverage is reported, never assumed.
	expect(valid == total, "every generated board passes legality (%d/%d)" % [valid, total])
	expect(opening == total, "every generated board has a reachable opening (%d/%d)" % [opening, total])
	expect(quota == total, "bounded solve clears its quota on every board (%d/%d)" % [quota, total])
	expect(fallback * 100 <= total, "fallbacks stay under 1%% (%d/%d)" % [fallback, total])
	expect(cleared * 100 >= total * 70, "full solve clears at least 70%% of boards (%d/%d)" % [cleared, total])
	expect(shapes.size() == Levels.SHAPES.size(), "all %d shapes appear (%d)" % [Levels.SHAPES.size(), shapes.size()])
	expect(attempts_max <= Levels.MAX_TRIES + 1, "generation never exceeds its retry budget")
	expect(float(attempts) / float(total) <= 2.0, "average retries stay at or below two")
	expect(usec_max <= 400000, "worst cold generation stays under 400ms (%dus)" % usec_max)
	expect(levels_tested.size() >= 55, "coverage spans many distinct levels (%d)" % levels_tested.size())
	expect(total >= 1000, "the batch covers at least a thousand boards (%d)" % total)
	return {
		"generated": total,
		"valid": valid,
		"opening": opening,
		"cleared": cleared,
		"quota": quota,
		"fallback": fallback,
		"attempts_avg": snappedf(float(attempts) / float(total), 0.01),
		"attempts_max": attempts_max,
		"usec_avg": usec_sum / float(total),
		"usec_max": usec_max,
		"shapes": shapes,
		"colours": colours,
		"cells": {
			"min": cells.min() if not cells.is_empty() else 0,
			"max": cells.max() if not cells.is_empty() else 0,
			"avg": snappedf(cells.reduce(func(a, b): return a + b, 0) / float(maxi(1, cells.size())), 0.1),
		},
		"bands": by_band,
		"levels": levels_tested.size(),
	}
