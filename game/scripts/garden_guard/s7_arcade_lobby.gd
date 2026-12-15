extends RefCounted
## 游乐园大厅的编排配置：精选位、普通位、每个项目的主题色与封面裁切区。

const Registry = preload("res://scripts/garden_guard/s5_arcade_registry.gd")
const Journal = preload("res://scripts/garden_guard/s8_journal_ui.gd")
# These skins are first used by the lobby draw callbacks, not its cover catalog.
const FIRST_DRAW_SKINS := [
	"lobby_bg", "lobby_sign", "lobby_garland", "lobby_garland_pin",
	"lobby_frame_wood", "lobby_frame_wood_hover", "lobby_ticket",
	"lobby_note", "lobby_note_rose", "lobby_note_wheat", "lobby_ribbon_s",
	"lobby_awning_rose", "lobby_speech",
]
const PATH := "res://data/s7_arcade_lobby.json"

static var _cache: Dictionary = {}

static func data() -> Dictionary:
	if _cache.is_empty():
		var text := FileAccess.get_file_as_string(PATH)
		var parsed: Variant = JSON.parse_string(text) if not text.is_empty() else null
		_cache = parsed if parsed is Dictionary else {}
	return _cache

static func first_draw_texture_paths() -> Array[String]:
	var paths: Array[String] = []
	for id in FIRST_DRAW_SKINS:
		var path: String = Journal.entry("scene/lobby/" + id).get("texture", "")
		if not path.is_empty():
			paths.append(path)
	return paths

static func featured() -> Array:
	return data().get("featured", [])

static func tiles() -> Array:
	return data().get("tiles", [])

static func companions() -> Dictionary:
	return data().get("companions", {})

static func cover_alias(id: String) -> String:
	return str(look(id).get("cover", "s5_arcade_cover_" + id))

static func cover(id: String, art: Object) -> Texture2D:
	return art.texture(cover_alias(id))

## 某款游戏在配置里的外观；没登记的退回到注册表顺序与中性色。
static func look(id: String) -> Dictionary:
	var look_by_id: Dictionary = data().get("art", {})
	if look_by_id.has(id):
		return look_by_id[id]
	for group in [featured(), tiles()]:
		for item in group:
			if str(item.get("id", "")) == id:
				return item
	return {}

## 配置里没有的已注册项目，补成普通位，保证新增小游戏不会从大厅消失。
static func tile_order() -> Array:
	var order: Array = []
	var taken := featured_order()
	for item in tiles():
		var id := str(item.get("id", ""))
		if not id.is_empty() and not Registry.game(id).is_empty() and not id in order and not id in taken:
			order.append(id)
	for entry in Registry.entries():
		if not entry.id in order and not entry.id in taken:
			order.append(str(entry.id))
	return order

static func featured_order() -> Array:
	var order: Array = []
	for item in featured():
		var id := str(item.get("id", ""))
		if not id.is_empty() and not Registry.game(id).is_empty() and not id in order:
			order.append(id)
	return order
