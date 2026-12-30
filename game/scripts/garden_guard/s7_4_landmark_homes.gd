extends RefCounted
## Read-only S7-4 six-region landmark granary catalog, exact threshold alignment,
## and per-region skin resolution. Pure presentation: never alters routes, goal
## coordinates, HP rules, or save schema.

const CATALOG_PATH := "res://data/s7_4_landmark_homes.json"
const SceneTheme := preload("res://scripts/garden_guard/s5_scene_theme.gd")
const FunShop18 := preload("res://scripts/garden_guard/m18_fun_shop.gd")
const REGION_ORDER := ["region-01", "region-02", "region-03", "region-04", "region-05", "region-06"]
const DISPLAY_DESCRIPTIONS := {
	"s74_landmark_home_spring_pear_glass_bloom": "白玻璃配梨花横架，春苗绕着种仓抽出新芽。",
	"s74_landmark_home_spring_mint_roof_vent": "育苗仓顶起一座透气小塔，四面都开了通风木格。",
	"s74_landmark_home_summer_blue_moon_mill": "磨坊顶上立起望灯，檐下还挂着两盏港湾灯。",
	"s74_landmark_home_autumn_default": "高低两座谷阁立在西门两旁，深浅铜瓦错落排开，架空转运桥下留出宽敞的入仓通道。",
	"s74_landmark_home_forest_dew_leaf_crown": "两片宽叶翻起蓄水，豆绿色铜水管顺着树根往下延伸。",
	"s74_landmark_home_snow_aurora_cold": "蓝绿穹顶配暖光拱门，在雪夜里静静守着路尾。",
	"s74_landmark_home_snow_frost_vent_stack": "柔雪压着层层短檐，三只排气烟囱错落排开。",
	"s74_landmark_home_snow_aurora_prism": "多面冰青屋顶，顶上嵌着一块剔透的棱晶。",
	"s74_landmark_home_ancient_default": "厚重石阶层层收向玉印仓顶，细根顺着石缝攀下，宽敞的西门正对着三路汇合口。",
}

static var _catalog: Dictionary = {}
static var _by_id: Dictionary = {}
static var _by_region: Dictionary = {}


static func catalog() -> Dictionary:
	if _catalog.is_empty():
		if FileAccess.file_exists(CATALOG_PATH):
			var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(CATALOG_PATH))
			_catalog = parsed if parsed is Dictionary else {}
		_rebuild_index()
	return _catalog


static func _rebuild_index() -> void:
	_by_id.clear()
	_by_region.clear()
	for row in _catalog.get("skins", []):
		if not (row is Dictionary):
			continue
		var sid := str(row.get("skin_id", ""))
		if sid.is_empty():
			continue
		if DISPLAY_DESCRIPTIONS.has(sid):
			row["description"] = DISPLAY_DESCRIPTIONS[sid]
		_by_id[sid] = row
		var reg := str(row.get("region_id", ""))
		if not _by_region.has(reg):
			_by_region[reg] = []
		_by_region[reg].append(row)
	for reg in _by_region:
		_by_region[reg].sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return int(a.get("sort_index", 0)) < int(b.get("sort_index", 0)))


static func enabled() -> bool:
	return bool(catalog().get("enabled", true))


static func regions() -> Dictionary:
	var r: Variant = catalog().get("regions", {})
	return r if r is Dictionary else {}


static func region_name(region_id: String) -> String:
	return str(regions().get(region_id, {}).get("display_name", region_id))


static func skin(skin_id: String) -> Dictionary:
	catalog()
	var row: Variant = _by_id.get(skin_id, {})
	return row if row is Dictionary else {}


static func region_skins(region_id: String) -> Array:
	catalog()
	return _by_region.get(region_id, [])


static func default_skin_id(region_id: String) -> String:
	return str(regions().get(region_id, {}).get("default_skin_id", ""))


static func default_skin(region_id: String) -> Dictionary:
	var sid := default_skin_id(region_id)
	return skin(sid) if not sid.is_empty() else {}


static func is_valid_price(value: Variant) -> bool:
	if value == null:
		return false
	if typeof(value) == TYPE_INT or typeof(value) == TYPE_FLOAT:
		return int(value) > 0
	return false


## Build shop product records strictly for priced shop skins (role == "shop" and
## positive numeric price_gold). Default skins and unpriced (null) candidates are
## never listed and never coerced to 0 gold.
static func build_shop_items(source_catalog: Dictionary = {}) -> Array[Dictionary]:
	var cat := source_catalog if not source_catalog.is_empty() else catalog()
	var reg_map: Dictionary = cat.get("regions", {})
	var result: Array[Dictionary] = []
	for row in cat.get("skins", []):
		if not (row is Dictionary):
			continue
		if str(row.get("role", "")) != "shop":
			continue
		if bool(row.get("available_by_default", false)):
			continue
		var price_val: Variant = row.get("price_gold", null)
		if not is_valid_price(price_val):
			continue
		var sid := str(row.get("skin_id", ""))
		var reg := str(row.get("region_id", ""))
		if sid.is_empty() or not (reg in REGION_ORDER):
			continue
		result.append({
			"id": sid,
			"name": str(row.get("name", sid)),
			"description": str(row.get("description", "")),
			"kind": "scene",
			"slot": reg,
			"region_id": reg,
			"region_name": str(reg_map.get(reg, {}).get("display_name", reg)),
			"price": int(price_val),
			"fixed_price": true,
			"targets": ["scene_home"],
		})
	return result


## Build visual lookup entries (shop thumbnails + battle textures) for all 31 skins.
static func build_shop_visuals(source_catalog: Dictionary = {}) -> Dictionary:
	var cat := source_catalog if not source_catalog.is_empty() else catalog()
	var visuals: Dictionary = {}
	for row in cat.get("skins", []):
		if not (row is Dictionary):
			continue
		var sid := str(row.get("skin_id", ""))
		if sid.is_empty():
			continue
		var thumb := str(row.get("shop_thumbnail", ""))
		var battle := str(row.get("battle_texture", ""))
		visuals[sid] = {
			"texture": thumb,
			"battle_texture": battle,
			"battle_alias": str(row.get("battle_alias", sid)),
			"thumb_alias": str(row.get("thumb_alias", sid + "_thumb")),
			"region_id": str(row.get("region_id", "")),
			"variants": {
				"default": thumb,
				"damaged": thumb,
			},
		}
	return visuals


static func equipped_skin_id(profile: Dictionary, region_id: String) -> String:
	if region_id.is_empty():
		return ""
	var equipped: Variant = profile.get("cosmetics", {}).get("equipped", {}).get("scene_home", {})
	if not (equipped is Dictionary):
		return ""
	return str(equipped.get(region_id, ""))


static func resolve_region_id(model: RefCounted, battle: Dictionary) -> String:
	if model == null or not model.is_s5() or battle.is_empty():
		return ""
	var level_id := str(battle.get("level", ""))
	if level_id.is_empty() or model.campaign == null:
		return ""
	return SceneTheme.region_for_level(model.campaign, level_id)


static func _skin_texture_ready(spec: Dictionary, art: RefCounted) -> bool:
	if spec.is_empty():
		return false
	if art == null:
		return true
	var alias := str(spec.get("battle_alias", spec.get("skin_id", "")))
	return not alias.is_empty() and art.texture(alias) != null


## Resolve the active landmark granary skin for the current battle.
## 1) Official campaign region -> legal owned & equipped shop skin for that region.
## 2) Otherwise -> that region's approved default landmark granary.
## 3) Non-campaign / unknown region -> theme's granary alias or spring default.
static func resolve_battle_skin(model: RefCounted, battle: Dictionary, profile: Dictionary,
		art: RefCounted, scene_theme: Dictionary = {}) -> Dictionary:
	var m18_global := FunShop18.global_home_skin(profile)
	if not m18_global.is_empty():
		var m18_spec := FunShop18.landmark_home_spec(m18_global)
		if not m18_spec.is_empty():
			return m18_spec
	var region_id := resolve_region_id(model, battle)
	if not region_id.is_empty() and regions().has(region_id):
		var eq_id := equipped_skin_id(profile, region_id)
		if not eq_id.is_empty():
			var eq_spec := skin(eq_id)
			var owned: Array = profile.get("cosmetics", {}).get("owned", [])
			if not eq_spec.is_empty() and str(eq_spec.get("region_id", "")) == region_id \
					and eq_id in owned and _skin_texture_ready(eq_spec, art):
				return eq_spec
		var reg_default := default_skin(region_id)
		if _skin_texture_ready(reg_default, art):
			return reg_default
	var theme_alias := str(scene_theme.get("granary", ""))
	if not theme_alias.is_empty():
		var theme_spec := skin(theme_alias)
		if _skin_texture_ready(theme_spec, art):
			return theme_spec
	return default_skin("region-01")


## Compute exact board-coordinate draw rect and visible building rect from the
## runtime logic entry point. All 31 skins share entry_anchor_px=(164,410) and
## scale=0.245, so swapping skins never shifts the threshold.
static func layout_rect(spec: Dictionary, logic_entry: Vector2) -> Dictionary:
	var anchor_arr: Array = spec.get("entry_anchor_px", [164, 410])
	var anchor := Vector2(float(anchor_arr[0]), float(anchor_arr[1]))
	var scale := float(spec.get("suggested_scale_board_px_per_texture_px", 0.245))
	var sz_arr: Array = spec.get("texture_size_px", [768, 640])
	var draw_size := Vector2(float(sz_arr[0]) * scale, float(sz_arr[1]) * scale)
	var top_left := logic_entry - anchor * scale
	var bbox: Array = spec.get("visible_bbox_px_xyxy", [100, 140, 612, 580])
	var vis_pos := top_left + Vector2(float(bbox[0]) * scale, float(bbox[1]) * scale)
	var vis_size := Vector2((float(bbox[2]) - float(bbox[0])) * scale, (float(bbox[3]) - float(bbox[1])) * scale)
	return {
		"draw_rect": Rect2(top_left, draw_size),
		"visible_rect": Rect2(vis_pos, vis_size),
		"entry": logic_entry,
		"anchor": anchor,
		"scale": scale,
	}


## Position the 118x36 health bar safely above the visible roof peak, centered on
## the visible building body and clamped clear of both the right board edge and
## the top-right scene tag.
static func health_bar_center(visible_rect: Rect2, origin: Vector2, scene_tag_rect: Rect2) -> Vector2:
	var bar_x := clampf(origin.x + visible_rect.get_center().x, origin.x + 64.0, origin.x + 960.0 - 64.0)
	var floor_y := origin.y + 20.0
	if absf(bar_x - scene_tag_rect.get_center().x) < scene_tag_rect.size.x * 0.5 + 62.0:
		floor_y = maxf(floor_y, scene_tag_rect.end.y + 24.0)
	var desired_y := origin.y + visible_rect.position.y - 24.0
	return Vector2(bar_x, clampf(desired_y, floor_y, origin.y + 520.0))
