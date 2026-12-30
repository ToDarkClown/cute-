extends RefCounted
## M18 Fun Shop overlay: abstract skins, stackable dynamic QQ-show layers,
## global battle flair, sound packs, and universal landmark home overrides.
## Stays completely dormant unless the player runtime or isolated --m18-shop
## probe is active so legacy S5 tests and frozen catalogs remain untouched.

const DATA_PATH := "res://data/m18_fun_shop.json"
const DYNAMIC_SLOTS := ["companion_fx", "weather_fx", "overhead_fx", "backdrop_fx", "wing_fx"]
const ACTOR_SLOTS := ["skin", "head", "color", "aura"] + DYNAMIC_SLOTS
const GLOBAL_TARGET := "global_fx"
const GLOBAL_SLOTS := ["projectile_fx", "ko_fx", "sfx_pack", "cursor_fx"]
const HOME_GLOBAL_SLOT := "global_skin"
const TOY_MUYU := "m18_toy_muyu"
const FURN_BOX := "m18_furn_box"

const EXTRA_TOYS := {
	"m18_toy_muyu": {
		"name": "桌边电子木鱼",
		"price": 3800,
		"fixed_price": true,
		"description": "点一下清脆敲响并冒出「功德+1」，伙伴路过也会好奇凑过来敲。",
	},
}

const EXTRA_FURNITURE := {
	"m18_furn_box": {
		"name": "猫猫大纸箱",
		"icon": "s5_basket_ok",
		"price": 4200,
		"fixed_price": true,
		"action": "rest",
		"time": 18.0,
		"hint": "伙伴会钻进大纸箱歇着，只露头顶和两只发光眼睛。",
	},
}

static var _cache: Dictionary = {}
static var _items_cache: Array = []
static var _by_id_cache: Dictionary = {}


static func active() -> bool:
	if Engine.get_meta("garden_guard_player", false) == true:
		return true
	var args := OS.get_cmdline_user_args()
	return "--test-user" in args and "--m18-shop" in args


static func raw() -> Dictionary:
	if _cache.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
		_cache = parsed if parsed is Dictionary else {}
	return _cache


static func items(all_actor_targets: Array = []) -> Array:
	var data := raw()
	var actors: Array = all_actor_targets if not all_actor_targets.is_empty() else data.get("all_actors", [])
	var result: Array = []
	for row in data.get("items", []):
		if not row is Dictionary:
			continue
		var copy: Dictionary = row.duplicate(true)
		if copy.get("targets", []) == ["*"]:
			copy["targets"] = actors.duplicate()
		result.append(copy)
	return result


static func by_id() -> Dictionary:
	if _by_id_cache.is_empty():
		for row in items():
			_by_id_cache[String(row.id)] = row
	return _by_id_cache


static func item_spec(id: String) -> Dictionary:
	return by_id().get(id, {})


static func is_m18(id: String) -> bool:
	return id.begins_with("m18_")


static func is_shader_finish(id: String) -> bool:
	return String(item_spec(id).get("kind", "")) == "shader_finish"


static func is_abstract_skin(id: String) -> bool:
	return String(item_spec(id).get("kind", "")) == "abstract_skin"


static func is_abstract_scene(id: String) -> bool:
	return String(item_spec(id).get("kind", "")) == "abstract_scene"


static func is_dynamic_fx(id: String) -> bool:
	return String(item_spec(id).get("slot", "")) in DYNAMIC_SLOTS


static func is_global_fx(id: String) -> bool:
	return String(item_spec(id).get("slot", "")) in GLOBAL_SLOTS


static func slots_for(target: String, base_home_slots: Array, base_actor_slots: Array) -> Array:
	if not active():
		return base_home_slots if target == "scene_home" else base_actor_slots
	if target == GLOBAL_TARGET:
		return GLOBAL_SLOTS.duplicate()
	if target == "scene_home":
		return [HOME_GLOBAL_SLOT] + base_home_slots
	if target in ["scene_plot", "scene_seed", "scene_cart", "scene_basket"]:
		return ["skin"]
	return ACTOR_SLOTS.duplicate()


static func global_equipped(profile: Dictionary, slot: String) -> String:
	if not active() or profile.is_empty():
		return ""
	var eq: Variant = profile.get("cosmetics", {}).get("equipped", {}).get(GLOBAL_TARGET, {})
	if not eq is Dictionary:
		return ""
	var id := String(eq.get(slot, ""))
	if id.is_empty():
		return ""
	var owned: Array = profile.get("cosmetics", {}).get("owned", [])
	return id if id in owned else ""


static func global_home_skin(profile: Dictionary) -> String:
	if not active() or profile.is_empty():
		return ""
	var eq: Variant = profile.get("cosmetics", {}).get("equipped", {}).get("scene_home", {})
	if not eq is Dictionary:
		return ""
	var id := String(eq.get(HOME_GLOBAL_SLOT, ""))
	if id.is_empty():
		return ""
	var owned: Array = profile.get("cosmetics", {}).get("owned", [])
	return id if id in owned else ""


static func landmark_home_spec(skin_id: String) -> Dictionary:
	var item := item_spec(skin_id)
	if item.is_empty() or String(item.get("slot", "")) != HOME_GLOBAL_SLOT:
		return {}
	return {
		"skin_id": skin_id,
		"region_id": "global",
		"theme": "m18_abstract",
		"name": String(item.get("name", skin_id)),
		"description": String(item.get("tagline", "")),
		"role": "shop",
		"battle_alias": skin_id,
		"thumb_alias": skin_id + "_thumb",
		"texture_size_px": [768, 640],
		"thumbnail_size_px": [320, 240],
		"entry_anchor_px": [164, 410],
		"suggested_scale_board_px_per_texture_px": 0.245,
		"visible_bbox_px_xyxy": [108, 128, 616, 566],
		"m18_global": true,
	}


static func random_loadout(shop_items: Array, target: String, current: Dictionary = {}) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var by_slot := {}
	for row in shop_items:
		if target not in row.get("targets", []):
			continue
		if not is_m18(String(row.get("id", ""))):
			continue
		var slot := String(row.get("slot", ""))
		if not by_slot.has(slot):
			by_slot[slot] = []
		by_slot[slot].append(String(row.id))
	var out: Dictionary = {}
	for slot in ["skin", "color"] + DYNAMIC_SLOTS:
		var pool: Array = by_slot.get(slot, [])
		if pool.is_empty():
			continue
		var prev := String(current.get(slot, ""))
		var filtered := pool.filter(func(x): return x != prev)
		var choices: Array = filtered if not filtered.is_empty() else pool
		out[slot] = choices[rng.randi() % choices.size()]
	return out


static func slot_label(slot: String) -> String:
	return {
		"skin": "主体皮肤",
		"head": "发饰/帽",
		"color": "动态涂装",
		"aura": "经典光环",
		"companion_fx": "飞行随从",
		"wing_fx": "背部翅膀",
		"weather_fx": "飘落氛围",
		"overhead_fx": "头顶悬浮",
		"backdrop_fx": "脚底背板",
		"global_skin": "全区老家",
		"projectile_fx": "攻击子弹",
		"ko_fx": "击杀KO",
		"sfx_pack": "抽象音效",
		"cursor_fx": "光标特效",
	}.get(slot, slot)


static func style_label(style: String) -> String:
	return {
		"unhinged": "彻底抽象",
		"cute_absurd": "可爱抽象",
		"qq_show": "动态QQ秀",
	}.get(style, "")


static func toy_price(id: String) -> int:
	return int(EXTRA_TOYS.get(id, {}).get("price", 0))


static func furniture_price(id: String) -> int:
	return int(EXTRA_FURNITURE.get(id, {}).get("price", 0))
