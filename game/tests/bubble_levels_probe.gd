extends SceneTree
## Development probe for the bubble level catalogue. Prints nothing to the
## player and is never referenced by the game; it exists so the generator can be
## measured without opening a window.

const Levels = preload("res://scripts/garden_guard/s5_bubble_levels.gd")

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var levels: Array = [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 12, 15, 20, 25, 30, 40, 50, 100, 500, 1000]
	var out: Array = []
	for level in levels:
		var cfg := Levels.config_for(level, 20261128)
		var verdict := Levels.inspect(cfg)
		out.append({
			"level": level, "name": cfg.name, "shape": cfg.shape,
			"cells": cfg.cells.size(), "colours": cfg.colors,
			"rows": cfg.rows, "openings": cfg.openings.size(),
			"solve": cfg.solve, "audit": Levels.audit(cfg),
			"attempts": cfg.attempts, "fallback": cfg.fallback,
			"usec": cfg.get("usec", 0), "ok": verdict.ok, "reasons": verdict.reasons,
			"grid": mask(cfg),
		})
	var path: String = OS.get_cmdline_user_args()[0]
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(JSON.stringify(out, "\t"))
	file.close()
	print("bubble levels probe: ", out.size(), " levels")
	quit(0)

func mask(cfg: Dictionary) -> Array:
	var rows: Array = []
	for row in range(6):
		var line := ""
		for col in range(11):
			var found := false
			for item in cfg.cells:
				if int(item.row) == row and int(item.col) == col:
					line += str(item.color)
					found = true
					break
			if not found:
				line += "."
		rows.append(line)
	return rows
