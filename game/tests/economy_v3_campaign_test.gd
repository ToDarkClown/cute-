extends "res://tests/s5_balance_campaign_test.gd"

func spend(model: RefCounted, strategy: int) -> void:
	if strategy < 4:
		super.spend(model, strategy)
		return
	# A simple defensive plan buys the same four guardians repeatedly.
	var battle: Dictionary = model.state.battle
	for index in battle.plots.size():
		if model.mature(index):model.farm(index)
		if battle.plots[index] == -1:model.farm(index, false, "daikon")
	for actor in ["bigmouth","healer","longneck","bigmouth"].slice(battle.guardians.size()):
		var open_pad := -1
		for pad in model.map_data().pads.size():
			if not battle.guardians.any(func(guard):return guard.pad == pad):
				open_pad = pad
				break
		if open_pad < 0 or not model.place(actor, open_pad):
			break

func deploy_skill(model: RefCounted, strategy: int) -> void:
	if strategy != 5:
		return
	var battle: Dictionary = model.state.battle
	if battle.tick % 10 != 0 or battle.commands_left <= 0 or battle.food < model.ACTIVE_SKILL_FOOD_COST:
		return
	var target: Dictionary = model.quick_tool_target("whistle_focus", Vector2.ZERO)
	if not target.is_empty():
		model.use_tool("whistle_focus", target.point, int(target.get("id", -1)))

func run() -> void:
	var ids := PackedStringArray()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--levels="):
			ids = arg.get_slice("=", 1).split(",", false)
	var source = Model.new()
	var pressure := "--pressure" in OS.get_cmdline_user_args()
	check(not ids.is_empty(), "campaign batch contains levels")
	for id in ids:
		var recipe: String = source.campaign.levels[id].recipe.id
		var attempts := []
		var result := {}
		for strategy in ([4,5,0] if pressure else range(4)):
			result = play(id, recipe, "A", strategy)
			attempts.append(result)
			if result.outcome == "invalid" or (result.outcome == "victory" and not pressure):
				break
		check(result.outcome in ["victory", "defeat"], id + " terminal battle: " + result.get("error", ""))
		var payout: Dictionary = source.Economy.battle_quote(id, true)
		check(result.get("coins_paid", 0) == (payout.base + payout.chapter if result.outcome == "victory" else 0),
			id + " actual first-clear wallet delta")
		traces.append({"level":id, "attempts":attempts})
		checkpoint()
		print(id, " ", result.outcome, " attempts=", attempts.size())
	var output := FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.WRITE)
	output.store_string(JSON.stringify({"complete":true,"assertions":assertions,"failures":failures,"traces":traces}))
	output.close()
	quit(0 if failures.is_empty() else 1)

