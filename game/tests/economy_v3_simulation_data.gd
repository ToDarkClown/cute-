extends SceneTree

const Model := preload("res://scripts/garden_guard/model.gd")
const Registry := preload("res://scripts/garden_guard/economy/arcade_registry.gd")

func _initialize() -> void:
	var model := Model.new()
	var catalog := {"shop":{}, "toy":{}, "furniture":{}, "talent":{}}
	for item in model.cosmetic_shop.items:
		if not item.has("exchange") and not item.has("token"):
			var restricted: bool = item.targets.all(func(actor):return actor in model.cosmetic_shop.guardians)
			catalog.shop[item.id] = {"price":int(item.price), "actors":item.targets if restricted else []}
	for id in model.camp_goals.TOYS:
		catalog.toy[id] = model.Economy.shop_price(model.camp_goals.TOYS[id].price)
	for id in model.camp_goals.PetProfiles.FURNITURE:
		catalog.furniture[id] = model.Economy.shop_price(model.camp_goals.PetProfiles.FURNITURE[id].price)
	for id in model.Progress.NODES:
		catalog.talent[id] = {"price":model.talent_price(id), "parent":model.Progress.NODES[id].parent,
			"gate":model.talent_gate(id), "actor":model.Progress.NODES[id].get("actor", "")}
	var vectors := []
	for kind in model.Economy.config().arcade:
		var staged: bool = model.Economy.config().arcade[kind].clear > 0
		for stage in ([0, 1, 5, 6, 10, 500000] if staged else [0]):
			for previous in [0, stage]:
				for pair in [[0,0], [110,22499], [400,85000], [999999999,1000000000000]]:
					var detail := {}
					var amount := Registry.quote(kind,pair[0],pair[1],stage,previous,detail)
					vectors.append([kind,pair[1],pair[0],stage,previous,amount,detail])
	var cards: Dictionary = {}
	for entry in model.Progress.Cards.catalog():
		var set_id: String = entry.kind
		cards.get_or_add(set_id, []).append(entry.id)
	var unlocked := [model.state.profile.unlocked.duplicate()]
	for level in range(1, 101):
		var id := "G%03d" % level
		model.state.profile.cleared.append(id)
		model.unlock_clear(id)
		unlocked.append(model.state.profile.unlocked.duplicate())
	var file := FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.WRITE)
	file.store_string(JSON.stringify({"catalog":catalog,"vectors":vectors,"card_groups":cards,"unlocked":unlocked,"failures":[]}))
	file.close()
	quit()

