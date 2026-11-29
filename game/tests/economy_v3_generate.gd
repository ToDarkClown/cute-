extends SceneTree

const Model = preload("res://scripts/garden_guard/model.gd")

func _initialize() -> void:
	var target := "res://data/economy_v3.json"
	var config: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(target))
	var model := Model.new()
	config.packs = {}
	for style in model.Progress.Cards.PACKS:
		var pack: Dictionary = model.Progress.Cards.PACKS[style].duplicate(true)
		pack.price = int(pack.price) * int(config.card_multiplier)
		pack.pay = pack.pay.map(func(value):return int(value) * int(config.card_multiplier))
		config.packs[style] = pack
	config.battle_step_seconds = model.STEP
	for id in model.Progress.NODES:
		config.talents[id] = {"roots":1500, "watch":3000, "orbit":4500, "paper":4500}.get(id, model.Progress.NODES[id].cost * 450)
	for level in range(1, 101):
		var id := "G%03d" % level
		var chapter := ceili(level / 10.0)
		var ticks := 0
		for wave in model.campaign.shipped_level(id).waves:
			ticks += int(wave.spawns.back().at_tick)
		var minutes := maxf(1.0, ticks * model.STEP / 60.0 + 1.5)
		config.campaign[id] = {"first":1600 + 300 * (chapter - 1),
			"chapter_end":2000 + 500 * (chapter - 1) if level % 10 == 0 else 0,
			"schedule_ticks":ticks, "replay":roundi(250 * minutes / 50.0) * 50}
	var file := FileAccess.open(target, FileAccess.WRITE)
	file.store_string(JSON.stringify(config, "\t") + "\n")
	file.close()
	quit()
