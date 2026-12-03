extends RefCounted
## Read-only scene theme table. Themes describe materials and decoration
## pools; they never change routes, pads or battle rules.

const PATH := "res://data/s5_scene_themes.json"
const DEFAULT_MAP := "M01"
const DETAIL_STYLES := {"clover": 0.0, "stubble": 1.0, "rushes": 2.0}
static var _data: Dictionary = {}

static func data() -> Dictionary:
	if _data.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		_data = parsed if parsed is Dictionary else {"themes": {}}
	return _data

static func theme(map_id: String) -> Dictionary:
	var all: Dictionary = data().get("themes", {})
	return all.get(map_id, all.get(DEFAULT_MAP, {}))

static func ids() -> Array:
	return data().get("themes", {}).keys()

static func registered(id: Variant) -> bool:
	return id is String and data().get("themes", {}).has(id)

static func detail_style(scene: Dictionary) -> float:
	return DETAIL_STYLES.get(scene.get("detail", {}).get("style", "clover"), 0.0)
