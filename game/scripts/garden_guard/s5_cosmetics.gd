extends RefCounted
## Cosmetic transactions are synchronous model operations. The app persists the
## resulting complete snapshot before acknowledging a purchase to the player.
const ARCADE_TOKENS := {
	"play_ball": {"name": "砖阵徽章", "game": "弹球消砖", "score": 60, "item": "scene_plot_sundial", "cost": 2},
	"play_pinball": {"name": "花灯徽章", "game": "花园弹珠台", "score": 150, "item": "scene_cart_bicycle", "cost": 2},
}
const Wardrobe16 = preload("res://scripts/garden_guard/m16_wardrobe.gd")
const FunShop18 = preload("res://scripts/garden_guard/m18_fun_shop.gd")
var archive_targets:Dictionary = {}
var global_targets: Dictionary = {}
const TOKEN_LIMIT := 9999
const SLOTS = ["skin", "head", "color", "aura"]
const TARGETS = ["bigmouth", "claude", "slime", "armadillo"]
const GUARDIANS = ["bigmouth", "claude"]
const EXPANSION_PATH = "res://data/s5_shop_expansion.json"
const DISGUISES_PATH = "res://data/s5_shop_disguises.json"
const SCENES_PATH = "res://data/s5_shop_scenes.json"
const SCENE_MODELS_PATH = "res://data/s5_shop_scene_models.json"
const Wallet = preload("res://scripts/garden_guard/economy/wallet.gd")
const Garden = preload("res://scripts/garden_guard/s5_garden.gd")
const Balance = preload("res://scripts/garden_guard/s5_balance.gd")
const LandmarkHomes = preload("res://scripts/garden_guard/s7_4_landmark_homes.gd")
const HOME_SLOTS = LandmarkHomes.REGION_ORDER
# Exact former S5 products. They remain proof of ownership, not merchandise.
const RETIRED_HOMES := [
	"scene_home_straw", "scene_home_moss", "scene_home_river", "scene_home_berry", "scene_home_plum", "scene_home_honey",
	"scene_home_toadstool", "scene_home_silo", "scene_home_windmill", "scene_home_burrow", "scene_home_pagoda", "scene_home_pumpkin",
]
var items: Array = []
var by_id: Dictionary = {}
var targets: Array
var guardians: Array
var replaced_fieldwear: Dictionary = {}
var scene_targets: Dictionary

static func expansion() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(EXPANSION_PATH))

static func disguises() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(DISGUISES_PATH))

static func scenes() -> Dictionary:
	var catalog: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SCENES_PATH))
	var models: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SCENE_MODELS_PATH))
	var items: Array = models.items
	items.append_array(catalog.items)
	items.append_array(LandmarkHomes.build_shop_items())
	catalog.items = items
	catalog.visuals.merge(models.visuals)
	catalog.visuals.merge(LandmarkHomes.build_shop_visuals())
	return catalog

static func slots_for(target: String) -> Array:
	return FunShop18.slots_for(target, HOME_SLOTS, SLOTS)

func _init() -> void:
	var catalog = JSON.parse_string(FileAccess.get_file_as_string("res://data/s5_shop_catalog.json"))
	items = catalog.items
	targets = TARGETS.duplicate()
	guardians = GUARDIANS.duplicate()
	var second_collection = expansion()
	items.append_array(second_collection.items)
	items.append_array(disguises().items)
	items.append(Balance.shell_thrower().item.duplicate(true))
	targets.append(Balance.SHELL_THROWER)
	targets.append(Balance.CHESTNUT)
	items.append(Balance.chestnut().item.duplicate(true))
	items.append_array(Balance.support().items.duplicate(true))
	targets.append_array(Balance.SUPPORT_ENEMIES)
	var scene_catalog = scenes()
	scene_targets = scene_catalog.targets
	items.append_array(scene_catalog.items)
	for id in second_collection.visuals:
		if second_collection.visuals[id].get("replaces_fieldwear", false):
			replaced_fieldwear[id] = true
	for id in second_collection.targets:
		targets.append(id)
		if second_collection.targets[id].guardian: guardians.append(id)
	if Wardrobe16.active():
		items.append_array(Wardrobe16.items())
		# by_id retains unavailable IDs for ownership/legacy loadout validation;
		# the live targets drive both the shop and small desktop dressing room.
		for i in items.size():
			var legacy:Dictionary=items[i]
			if Wardrobe16.is_hat(legacy):
				archive_targets[legacy.id]=legacy.targets.duplicate()
				items[i]=Wardrobe16.storefront(legacy)
	if FunShop18.active():
		global_targets[FunShop18.GLOBAL_TARGET] = {"name": "全局特效"}
		items.append_array(FunShop18.items(targets))
	for item in items:
		if Garden.EXCHANGES.has(item.id):
			item.exchange = Garden.EXCHANGES[item.id]
		by_id[item.id] = item
	for kind in ARCADE_TOKENS:
		by_id[ARCADE_TOKENS[kind].item].token = kind
	for item in items:
		if not item.has("exchange") and not item.has("token") and not bool(item.get("fixed_price", false)):
			item.price = Wallet.Rules.shop_price(int(item.price), item.kind)
	if Wardrobe16.active():
		items=items.filter(func(row):return not row.targets.is_empty())

static func install(profile: Dictionary) -> void:
	if not profile.has("cosmetics"):
		profile.cosmetics = {"version": 1, "owned": [], "equipped": {}}
	if not profile.has("arcade_tokens"):
		profile.arcade_tokens = {}

static func valid_tokens(profile: Dictionary) -> bool:
	var tokens: Variant = profile.get("arcade_tokens", {})
	if not tokens is Dictionary:
		return false
	for kind in tokens:
		if not ARCADE_TOKENS.has(kind) or not tokens[kind] is int or tokens[kind] < 0 or tokens[kind] > TOKEN_LIMIT:
			return false
	return true

static func grant_arcade_token(profile: Dictionary, kind: String, score: int) -> bool:
	if not ARCADE_TOKENS.has(kind) or score < ARCADE_TOKENS[kind].score:
		return false
	install(profile)
	var stock: int = profile.arcade_tokens.get(kind, 0)
	if stock >= TOKEN_LIMIT:
		return false
	profile.arcade_tokens[kind] = stock + 1
	return true

static func token_source(kind: String) -> String:
	var reward: Dictionary = ARCADE_TOKENS[kind]
	return "%s单局达到 %d 分获得 1 枚%s" % [reward.game, reward.score, reward.name]

func target_visible(target: String) -> bool:
	# Keep stable IDs registered so a synced profile retains purchases and
	# equips even on a computer that has not imported the new art yet.
	return target != Balance.CHESTNUT or Balance.chestnut_art_ready()

func validate(profile: Dictionary) -> String:
	if not valid_tokens(profile):
		return "小游戏兑换物库存无效"
	if not profile.has("cosmetics"):
		return ""
	var data = profile.cosmetics
	if not data is Dictionary or data.get("version") != 1:
		return "外观存档版本不支持"
	if not data.get("owned") is Array or not data.get("equipped") is Dictionary:
		return "外观存档结构无效"
	var seen = {}
	for id in data.owned:
		if not id is String or (not by_id.has(id) and id not in RETIRED_HOMES) or seen.has(id):
			return "外观所有权无效"
		seen[id] = true
	if data.has("retired_home_skin") and (data.retired_home_skin not in RETIRED_HOMES or not seen.has(data.retired_home_skin)):
		return "已下架的旧粮仓记录无效"
	for target in data.equipped:
		if not target is String: return "外观目标无效"
		var problem = validate_loadout(profile, target, data.equipped[target], true)
		if not problem.is_empty():
			return problem
	return ""

func validate_loadout(profile: Dictionary, target: String, outfit: Variant, allow_legacy_slot: bool = false) -> String:
	if (not target in targets and not scene_targets.has(target) and not global_targets.has(target)) or not outfit is Dictionary:
		return "外观目标或搭配无效"
	var allowed_slots: Array = slots_for(target)
	for slot in outfit:
		var id = outfit[slot]
		if allow_legacy_slot and target == "scene_home" and slot == "skin" and id in RETIRED_HOMES and id in profile.cosmetics.owned:
			continue
		if not slot in allowed_slots or not id is String or not by_id.has(id):
			return "外观槽位或商品无效"
		var item = by_id[id]
		var legacy_slot = allow_legacy_slot and slot == "skin" and replaced_fieldwear.has(id)
		var valid_targets:Array=archive_targets.get(id,item.targets) if allow_legacy_slot else item.targets
		if (item.slot != slot and not legacy_slot) or not target in valid_targets:
			return "外观与角色不兼容"
		if not id in profile.get("cosmetics", {}).get("owned", []):
			return "搭配中有尚未购买的商品"
	return ""

func price_text(item: Dictionary) -> String:
	if item.has("token"):
		var token: Dictionary = ARCADE_TOKENS[item.token]
		return "%s × %d" % [token.name, token.cost]
	if item.has("exchange"):
		return "%s × %d" % [Garden.crop_name(item.exchange.crop), item.exchange.amount]
	return "%s 金币" % Wallet.Rules.format(item.price)

func cost_problem(profile: Dictionary, item: Dictionary, materials: Dictionary) -> String:
	if item.has("token"):
		var token: Dictionary = ARCADE_TOKENS[item.token]
		var stock: int = profile.get("arcade_tokens", {}).get(item.token, 0)
		if stock < token.cost:
			return "还差 %d 枚%s" % [token.cost - stock, token.name]
	elif item.has("exchange"):
		var stock: int = materials.get(Garden.material(item.exchange.crop), 0)
		var shortfall: int = item.exchange.amount - stock
		if shortfall > 0:
			return "%s不足，还差 %d 份" % [Garden.crop_name(item.exchange.crop), shortfall]
	elif profile.get("coins", 0) < item.price:
		return "还差 %s 金币" % Wallet.Rules.format(item.price - profile.get("coins", 0))
	return ""

func purchase(profile: Dictionary, id: String, materials: Dictionary = {}) -> String:
	if not by_id.has(id):
		return "商品不存在"
	var problem = validate(profile)
	if not problem.is_empty():
		return problem
	var item = by_id[id]
	if item.targets.is_empty():
		return "这件帽子已停止出售"
	if item.targets == [Balance.CHESTNUT] and not target_visible(Balance.CHESTNUT):
		return "这件装扮的素材还未就绪"
	if item.targets.all(func(target): return target in guardians and not target in profile.get("unlocked", [])):
		return "请先解锁对应的守卫"
	var owned = profile.get("cosmetics", {}).get("owned", [])
	if id in owned:
		return "已拥有这件装扮"
	problem = cost_problem(profile, item, materials)
	if not problem.is_empty():
		return problem
	install(profile)
	if item.has("token"):
		profile.arcade_tokens[item.token] -= ARCADE_TOKENS[item.token].cost
	elif item.has("exchange"):
		var material := Garden.material(item.exchange.crop)
		materials[material] -= item.exchange.amount
	else:
		if not Wallet.spend(profile, int(item.price), "shop", "shop/"+id).ok:
			return "购买未完成"
	profile.cosmetics.owned.append(id)
	return ""

func apply_outfit(profile: Dictionary, target: String, outfit: Dictionary) -> String:
	var problem = validate(profile)
	if not problem.is_empty():
		return problem
	problem = validate_loadout(profile, target, outfit)
	if not problem.is_empty():
		return problem
	install(profile)
	profile.cosmetics.equipped[target] = outfit.duplicate(true)
	return ""

func outfit(profile: Dictionary, target: String) -> Dictionary:
	var result:=_read_historical_outfit(profile,target)
	var id:String=str(result.get("head",""))
	if archive_targets.has(id) and target not in by_id[id].targets:
		result.erase("head")
	return result

func _read_historical_outfit(profile: Dictionary, target: String) -> Dictionary:
	var result: Dictionary = profile.get("cosmetics", {}).get("equipped", {}).get(target, {}).duplicate(true)
	var old_item = result.get("skin", "")
	if target == "scene_home" and old_item in RETIRED_HOMES:
		result.erase("skin")
	if replaced_fieldwear.has(old_item):
		if not result.has("head"):
			result.head = old_item
		result.erase("skin")
	return result

func migrate_fieldwear(profile: Dictionary) -> void:
	var old_home: Variant = profile.cosmetics.equipped.get("scene_home", {}).get("skin", "")
	if old_home in RETIRED_HOMES and old_home in profile.cosmetics.owned:
		profile.cosmetics.retired_home_skin = old_home
	for target in profile.cosmetics.equipped:
		profile.cosmetics.equipped[target] = _read_historical_outfit(profile, target)
