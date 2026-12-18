extends RefCounted
## Read-only scene theme table. Themes describe materials and decoration
## pools; they never change routes, pads or battle rules.

const Journey := preload("res://scripts/garden_guard/s7_region_journey.gd")
const PATH := "res://data/s5_scene_themes.json"
const VISUAL_PATH := "res://data/s7_4_visual_themes.json"
const DEFAULT_MAP := "M01"
const AuthoredVistas = preload("res://scripts/garden_guard/s7_authored_vistas.gd")
const DETAIL_STYLES := {"clover": 0.0, "stubble": 1.0, "rushes": 2.0}
static var _data: Dictionary = {}
static var _visual_data: Dictionary = {}

static func data() -> Dictionary:
	if _data.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		_data = parsed if parsed is Dictionary else {"themes": {}}
	return _data

static func visual_data() -> Dictionary:
	if _visual_data.is_empty():
		if FileAccess.file_exists(VISUAL_PATH):
			var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(VISUAL_PATH))
			_visual_data = parsed if parsed is Dictionary else {"whitelist": [], "level_map": {}, "themes": {}}
		else:
			_visual_data = {"whitelist": [], "level_map": {}, "themes": {}}
	return _visual_data

static func theme(map_id: String) -> Dictionary:
	var all: Dictionary = data().get("themes", {})
	return all.get(map_id, all.get(DEFAULT_MAP, {}))

static func ids() -> Array:
	return data().get("themes", {}).keys()

static func registered(id: Variant) -> bool:
	return id is String and data().get("themes", {}).has(id)

static func detail_style(scene: Dictionary) -> float:
	return DETAIL_STYLES.get(scene.get("detail", {}).get("style", "clover"), 0.0)

static func visual_spec_for_level(level_id: String, region_id: String = "") -> Dictionary:
	if level_id.is_empty():
		return {}
	var cfg := visual_data()
	var whitelist: Array = cfg.get("whitelist", [])
	if not level_id in whitelist:
		return {}
	var visual_key: String = str(cfg.get("level_map", {}).get(level_id, ""))
	if visual_key.is_empty():
		return {}
	if not region_id.is_empty():
		var regional_key := str(cfg.get("region_map", {}).get(region_id, ""))
		if visual_key != regional_key.trim_suffix("_region"):
			# Postcards contain baked roads, water and prop placement from the original season.
			return {}
	var spec: Variant = cfg.get("themes", {}).get(visual_key, {})
	return spec if spec is Dictionary else {}

static func region_for_level(campaign: RefCounted, level_id: String) -> String:
	if campaign == null or level_id.is_empty() or not campaign.entries.has(level_id):
		return ""
	var visit := Journey.override_for(level_id)
	if not visit.is_empty():
		return visit
	var ch_idx := int(campaign.entries[level_id].get("chapter_index", -1))
	if ch_idx < 0 or ch_idx >= campaign.chapter_rows.size():
		return ""
	return str(campaign.chapter_rows[ch_idx].get("region", ""))

static func visual_spec_for_region(region_id: String) -> Dictionary:
	if region_id.is_empty():
		return {}
	var cfg := visual_data()
	if not bool(cfg.get("region_rollout", false)):
		return {}
	var visual_key: String = str(cfg.get("region_map", {}).get(region_id, ""))
	if visual_key.is_empty():
		return {}
	var spec: Variant = cfg.get("themes", {}).get(visual_key, {})
	return spec if spec is Dictionary else {}

static func _collect_spec_aliases(spec: Dictionary) -> Array:
	var aliases: Array = []
	var ground: Dictionary = spec.get("ground", {})
	var road: Dictionary = spec.get("road", {})
	for alias in [ground.get("base", ""), ground.get("terrain", ""),
			road.get("texture", ""), road.get("shoulder_texture", ""), road.get("bridge_texture", ""),
			spec.get("granary", "")]:
		if alias is String and not alias.is_empty():
			aliases.append(alias)
	for sp in spec.get("sample_sprites", []):
		if sp is Dictionary:
			var a := str(sp.get("alias", sp.get("asset_id", "")))
			if not a.is_empty():
				aliases.append(a)
	var rprops: Dictionary = spec.get("region_props", {})
	for pool_key in ["landmarks", "trees", "accents"]:
		for item in rprops.get(pool_key, []):
			if item is Dictionary:
				var a := str(item.get("alias", item.get("asset_id", "")))
				if not a.is_empty() and not a in aliases:
					aliases.append(a)
	return aliases

static func visual_aliases_for_level(level_id: String, region_id: String = "") -> Array:
	var spec := visual_spec_for_level(level_id, region_id)
	if spec.is_empty() and not region_id.is_empty():
		spec = visual_spec_for_region(region_id)
	if spec.is_empty():
		return []
	return _collect_spec_aliases(spec)

## Render-layer only resolver:
## 1) Curated sample levels in whitelist with exact layout match get sample themes.
## 2) Official campaign levels under region_rollout get their region's generic theme
##    (ground/road/shoulder/ambient + bbox-safe reusable props; never sample terrain or bridges).
## 3) Any editor preview, custom override, sample preview, missing asset, or disabled rollout
##    falls back cleanly to the original map_id theme without partial mixing.
static func resolve_battle_theme(model: RefCounted, battle: Dictionary, art: RefCounted) -> Dictionary:
	var map_id := str(battle.get("map", DEFAULT_MAP))
	var fallback := theme(map_id)
	if model == null or not model.is_s5() or battle.is_empty():
		return fallback
	var level_id := str(battle.get("level", ""))
	if level_id.is_empty():
		return fallback
	if not model.campaign.entries.has(level_id):
		return fallback
	if model.campaign.sample_entries.has(level_id):
		return fallback
	if model.campaign.overrides.has(level_id):
		return fallback
	if bool(battle.get("editor_preview", false)):
		return fallback
	var route: Variant = battle.get("route", {})
	if not route is Dictionary:
		return fallback
	var region_id := region_for_level(model.campaign, level_id)
	var spec := visual_spec_for_level(level_id, region_id)
	if not spec.is_empty() and str(battle.get("goal", {}).get("kind", "")) != "dual":
		var layout_ok := (
			str(route.get("variant", "")) == str(spec.get("route_variant", "A"))
			and _paths_match(route.get("paths", []), spec.get("expected_paths", []))
			and _pads_match(route.get("pads", []), spec.get("expected_pads", []))
			and _cells_match(route.get("wetland_cells", []), spec.get("expected_wetland", []))
		)
		if layout_ok and _assets_ready(spec, art):
			return spec
	var region_spec := visual_spec_for_region(region_id)
	if not region_spec.is_empty() and _assets_ready(region_spec, art):
		var opening: Dictionary = region_spec.get("opening_vista", {})
		if (str(opening.get("level", "")) == level_id
				and str(opening.get("recipe_id", "")) == str(route.get("recipe_id", ""))
				and str(opening.get("variant", "")) == str(route.get("variant", ""))
				and _paths_match(route.get("paths", []), opening.get("paths", []))
				and _pads_match(route.get("pads", []), opening.get("pads", []))
				and _cells_match(route.get("wetland_cells", []), opening.get("wetland_cells", []))):
			var authored := region_spec.duplicate(true)
			authored["ground"]["terrain"] = opening["terrain"]
			authored["sample_sprites"] = opening["sprites"]
			authored["opening_vista_active"] = true
			if _assets_ready(authored, art):
				return authored
		# Layout-authored auxiliary postcards belong to the original catalogue region.
		# In a different season only use geometry-fitted native props/landforms.
		var chapter: int = model.campaign.chapter_index(level_id)
		var same_region: bool = model.campaign.chapter_rows[chapter].region == region_id
		var authored_sample := AuthoredVistas.sample(level_id) if same_region else {}
		if not authored_sample.is_empty():
			var recipe: Dictionary = model.campaign.level(level_id).get("recipe",{})
			for row in recipe.get("variants",[]):
				if (str(row.get("id","")) != str(route.get("variant",""))
						or str(recipe.get("id","")) != str(route.get("recipe_id",""))
						or not _paths_match(route.get("paths",[]),row.get("paths",[]))
						or not _pads_match(route.get("pads",[]),recipe.get("pad_cells",[]))
						or not _cells_match(route.get("wetland_cells",[]),recipe.get("wetland_cells",[]))):
					continue
				var composition := region_spec.duplicate(true)
				composition["ground"]["terrain"] = str(authored_sample.get("terrain",""))
				composition["sample_sprites"] = authored_sample["sprites"]
				composition["authored_vista_active"] = true
				if not str(composition.ground.terrain).is_empty() and _assets_ready(composition,art):
					return composition
		return region_spec
	return fallback


static func _paths_match(actual: Variant, expected: Variant) -> bool:
	if not actual is Array or not expected is Array or actual.size() != expected.size():
		return false
	for i in range(actual.size()):
		if not _cells_match(actual[i], expected[i]):
			return false
	return true

static func _cells_match(actual: Variant, expected: Variant) -> bool:
	if not actual is Array or not expected is Array or actual.size() != expected.size():
		return false
	for i in range(actual.size()):
		var a: Variant = actual[i]
		var b: Variant = expected[i]
		if not a is Array or not b is Array or a.size() != 2 or b.size() != 2:
			return false
		if int(a[0]) != int(b[0]) or int(a[1]) != int(b[1]):
			return false
	return true

static func _pads_match(actual_px: Variant, expected_cells: Variant) -> bool:
	if not actual_px is Array or not expected_cells is Array or actual_px.size() != expected_cells.size():
		return false
	for i in range(actual_px.size()):
		var p: Variant = actual_px[i]
		var c: Variant = expected_cells[i]
		if not p is Array or not c is Array or p.size() != 2 or c.size() != 2:
			return false
		if int(round(float(p[0]))) != 60 + 56 * int(c[0]) or int(round(float(p[1]))) != 88 + 56 * int(c[1]):
			return false
	return true

static func _assets_ready(spec: Dictionary, art: RefCounted) -> bool:
	if art == null or not (art.config is Dictionary):
		return false
	var textures: Dictionary = art.config.get("textures", {})
	var ground: Dictionary = spec.get("ground", {})
	var road: Dictionary = spec.get("road", {})
	var required: Array = [
		str(ground.get("base", "")),
		str(road.get("texture", "")),
	]
	var terrain_alias := str(ground.get("terrain", ""))
	if not terrain_alias.is_empty():
		required.append(terrain_alias)
	for optional_key in ["shoulder_texture", "bridge_texture"]:
		var alias := str(road.get(optional_key, ""))
		if not alias.is_empty():
			required.append(alias)
	for sp in spec.get("sample_sprites", []):
		if sp is Dictionary:
			required.append(str(sp.get("alias", sp.get("asset_id", ""))))
	var rprops: Dictionary = spec.get("region_props", {})
	for pool_key in ["landmarks", "trees", "accents"]:
		for item in rprops.get(pool_key, []):
			if item is Dictionary:
				required.append(str(item.get("alias", item.get("asset_id", ""))))
	for alias in required:
		if alias.is_empty() or not textures.has(alias):
			return false
		if art.texture(alias) == null:
			return false
	return true
