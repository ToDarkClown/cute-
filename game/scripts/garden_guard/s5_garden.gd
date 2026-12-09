extends RefCounted

const CAPACITY := 1_000_000_000
const CROP_MATERIALS := {"leafy": "leaf", "daikon": "root", "edamame": "bean"}
const NEW_CROPS := {
	"carrot": {"name": "胡萝卜", "main_waves": 1, "desktop_seconds": 120},
	"tomato": {"name": "番茄", "main_waves": 2, "desktop_seconds": 180},
	"pumpkin": {"name": "南瓜", "main_waves": 3, "desktop_seconds": 240},
}
const BATTLE_HARVESTS := {
	"leafy": {"main_food": 1, "fertile_food": 3},
	"carrot": {"main_food": 2},
	"daikon": {"main_food": 2, "fertile_food": 3},
	"tomato": {"main_food": 3},
	"edamame": {"main_food": 4},
	"pumpkin": {"main_food": 3, "fertile_food": 3},
}
const EXCHANGES := {
	"scene_seed_pouch": {"crop": "leafy", "amount": 2},
	"scene_plot_keyhole": {"crop": "daikon", "amount": 3},
	"scene_plot_stump": {"crop": "edamame", "amount": 3},
	"scene_seed_gourd": {"crop": "carrot", "amount": 2},
	"scene_basket_leafwrap": {"crop": "tomato", "amount": 3},
	"scene_cart_flatbed": {"crop": "pumpkin", "amount": 3},
}

static func material(crop_id: String) -> String:
	return CROP_MATERIALS.get(crop_id, crop_id)

static func crop_name(crop_id: String) -> String:
	if NEW_CROPS.has(crop_id):
		return NEW_CROPS[crop_id].name
	return {"leafy": "叶菜", "daikon": "白萝卜", "edamame": "毛豆"}.get(crop_id, crop_id)

static func install(state: Dictionary) -> void:
	if not state.camp.has("production_plots"):
		state.camp.production_plots = []
	for id in NEW_CROPS:
		if not id in state.profile.crops:
			state.profile.crops.append(id)
		if not state.camp.materials.has(id):
			state.camp.materials[id] = 0
