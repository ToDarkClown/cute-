extends RefCounted

const Registry := preload("res://scripts/garden_guard/economy/arcade_registry.gd")
const KIND := "play_sky"
const TITLE := "萝卜空战"
const VERSION := 1
const CANVAS := Vector2i(400, 610)
const PRIMARY_WEAPONS := ["spread", "laser", "plasma", "missile", "blade", "prism"]
const WEAPONS := ["spread", "laser", "plasma", "missile", "blade", "prism", "chain", "wing", "wing2"]
const WEAPON_NAMES := {
	"spread": "宽幅散射",
	"laser": "贯穿激光",
	"plasma": "锁敌电浆",
	"missile": "齐射飞弹",
	"blade": "旋风回刃",
	"prism": "折射棱镜",
}
const FIRST_CLEAR_RANK := 0
const SAVE_LIMIT := 999999999999

static func record(camp: Dictionary) -> Dictionary:
	return camp.get("sky_progress", {"cleared": 0, "best_score": 0})

static func open(camp: Dictionary) -> Dictionary:
	return {"sky_version": VERSION, "kind": KIND, "id": camp.activity_counter,
		"actor": camp.selected_companion_id, "phase": "select", "stage": next_stage(camp),
		"paused": false, "loadout": {}, "next_loadout": {}, "score": 0, "coins": 0}

static func next_stage(camp: Dictionary) -> int:
	return mini(SAVE_LIMIT, int(record(camp).cleared) + 1)

static func reward(won: bool, stage: int, cleared: int, ranks: Array) -> int:
	return int(ranks[FIRST_CLEAR_RANK]) if won and stage == cleared + 1 else 0

static func primary_of(gear: Dictionary) -> String:
	var list: Array = gear.get("weapons", [])
	for item in list:
		var id := str(item)
		if id == "chain":
			return "plasma"
		if id in PRIMARY_WEAPONS:
			return id
	return "spread"

static func wings_of(gear: Dictionary) -> int:
	var list: Array = gear.get("weapons", [])
	if "wing2" in list:
		return 2
	if "wing" in list:
		return 1
	return 0

static func lives_of(gear: Dictionary, default_lives: int = 3) -> int:
	if gear.has("lives"):
		return clampi(int(gear.get("lives", default_lives)), 1, 5)
	return default_lives

static func decay_power(power: int) -> int:
	return clampi(power, 1, 5)

## 通关带入下一关（雷电残机制）：切关完整保留主武器系与当前等级及僚机，残机跨关继承（击破每 3 关首领额外奖 +1 命，上限 5）。
static func carry_gear(gear: Dictionary, boss_cleared: bool = false) -> Dictionary:
	var primary := primary_of(gear)
	var next_power := clampi(int(gear.get("power", 1)), 1, 5)
	var next_weapons := [primary]
	var wings := wings_of(gear)
	if wings >= 2:
		next_weapons.append("wing2")
	elif wings == 1:
		next_weapons.append("wing")
	var next_lives := clampi(lives_of(gear, 3) + (1 if boss_cleared else 0), 1, 5)
	return {"power": next_power, "weapons": next_weapons, "energy": 0, "lives": next_lives}

static func weapon_label(id: String) -> String:
	return str(WEAPON_NAMES.get("plasma" if id == "chain" else id, "宽幅散射"))

static func gear_label(gear: Dictionary) -> String:
	if gear.is_empty():
		return "宽幅散射 Lv1 · 残机 ×3"
	var text := "%s Lv%d" % [weapon_label(primary_of(gear)), clampi(int(gear.get("power", 1)), 1, 5)]
	var wings := wings_of(gear)
	if wings > 0:
		text += " · 僚机 ×%d" % wings
	if gear.has("lives"):
		text += " · 残机 ×%d" % lives_of(gear)
	return text

static func settle(model: Variant, won: bool, score: int, gear: Dictionary, credit: int = 0, active_ms: int = 0, boss_cleared: bool = false) -> bool:
	var camp: Dictionary = model.state.camp
	var active: Dictionary = camp.activity
	if active.get("kind") != KIND or active.phase != "flight":
		if active.get("kind") == KIND and active.get("phase") in ["clear", "lost"] and model.economy_dev != null:
			model.economy_dev.reject("duplicate")
		return false
	var before: Dictionary = model.state.duplicate(true)
	var old := record(camp)
	var stage := int(active.stage)
	var coins := reward(won, stage, int(old.cleared), model.Progress.ARCADE_COINS)
	var earned := Registry.settle(model.state, active, credit, mini(active_ms, Registry.MAX_ACTIVE_MS), stage if won else 0,
		"flight", coins)
	if not earned.ok:
		return false
	camp.sky_progress = {"cleared": maxi(int(old.cleared), stage) if won else int(old.cleared),
		"best_score": maxi(int(old.best_score), score)}
	active.phase = "clear" if won else "lost"
	active.next_loadout = carry_gear(gear, boss_cleared) if won else {}
	active.score = score
	active.coins = earned.applied
	active.economy_version = Registry.Wallet.Rules.VERSION
	active.erase("economy_legacy")
	model.state.profile.arcade_completed += 1
	model.update_achievements()
	return model.commit_economy(before)

## 历史在途档保留起装；通关进入下一关继承降档后的武器系；战败重飞或重选关卡从初始装开始。
static func launch_gear(active: Dictionary, stage: int, archived: Dictionary) -> Dictionary:
	if active.get("phase") == "flight" and int(active.get("stage", 0)) == stage:
		return archived
	if active.get("phase") == "clear" and stage == int(active.get("stage", 0)) + 1 and not archived.is_empty():
		return archived
	return {}

static func select_stage(active: Dictionary, stage: int, checkpoint: int, carried: Dictionary = {}) -> bool:
	if stage < 1 or stage > checkpoint or active.get("kind") != KIND:
		return false
	if active.phase != "flight":
		active.erase("economy_legacy")
	active.stage = stage
	active.phase = "flight"
	active.paused = false
	active.loadout = carried.duplicate(true)
	active.next_loadout = {}
	active.score = 0
	active.coins = 0
	active.erase("economy_checkpoint")
	active.economy_attempt = int(active.get("economy_attempt", 0)) + 1
	return true

static func whole(value: Variant, low: int, high: int) -> bool:
	return (value is int or value is float) and is_finite(value) and value >= low and value <= high and value == int(value)

static func valid_record(value: Variant) -> bool:
	return value is Dictionary and whole(value.get("cleared"), 0, SAVE_LIMIT) \
		and whole(value.get("best_score"), 0, SAVE_LIMIT)

static func valid_gear(gear: Variant) -> bool:
	if not gear is Dictionary:
		return false
	if gear.is_empty():
		return true
	if not whole(gear.get("power"), 1, 6) or not whole(gear.get("energy"), 0, 100) \
			or not gear.get("weapons") is Array or gear.weapons.size() > WEAPONS.size():
		return false
	if gear.has("lives") and not whole(gear.get("lives"), 1, 5):
		return false
	var seen := []
	for item in gear.weapons:
		if item not in WEAPONS or item in seen:
			return false
		seen.append(item)
	return true

static func valid(active: Dictionary, camp: Dictionary, actors: Array, ranks: Array) -> bool:
	if active.get("sky_version") != VERSION or active.get("actor") not in actors \
			or not whole(active.get("id"),1,int(camp.activity_counter)) or active.id in camp.activity_done \
			or active.get("phase") not in ["select","flight","clear","lost"] or not active.get("paused") is bool:
		return false
	var cleared: int = int(record(camp).cleared)
	if not whole(active.get("stage"), 1, next_stage(camp)) or not whole(active.get("score"), 0, SAVE_LIMIT) \
			or not whole(active.get("coins"), 0, Registry.Wallet.MAX_BALANCE if active.get("economy_version") == Registry.Wallet.Rules.VERSION else int(ranks[FIRST_CLEAR_RANK])) \
			or not valid_gear(active.get("loadout")) or not valid_gear(active.get("next_loadout")):
		return false
	if active.phase == "clear":
		return active.stage <= cleared and not active.next_loadout.is_empty()
	return (active.phase == "lost" or active.coins == 0) and active.next_loadout.is_empty()
