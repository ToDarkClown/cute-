extends RefCounted
## Read-only scene theme table. Themes describe materials and decoration
## pools; they never change routes, pads or battle rules.

const PATH := "res://data/s5_scene_themes.json"
static var _data: Dictionary = {}

static func data() -> Dictionary:
	if _data.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		_data = parsed if parsed is Dictionary else {"themes": {}}
	return _data

static func theme(map_id: String) -> Dictionary:
	var all: Dictionary = data().get("themes", {})
	return all.get(map_id, all.get("M01", {}))

static func ids() -> Array:
	return data().get("themes", {}).keys()
