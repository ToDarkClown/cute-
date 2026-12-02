extends RefCounted

const DEFAULT := "claude"
const SAVE_KEY := "typing_companion_id"
const ROSTER_PATH := "res://data/s6_typing_actors.json"
static var roster := load_roster()

static func load_roster() -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(ROSTER_PATH))
	if parsed is Dictionary and parsed.has(DEFAULT):
		return parsed
	return {DEFAULT: {"pose": "res://data/s5_typing_slender.json"}}

static func choice(state: Dictionary) -> String:
	var id: String = state.settings.get(SAVE_KEY, DEFAULT)
	return id if selectable(state, id) else DEFAULT

static func selectable(state: Dictionary, id: String) -> bool:
	# The original typing cat was always available, including in a fresh profile.
	return roster.has(id) and (id == DEFAULT or id in state.profile.unlocked)

static func spec(id: String) -> Dictionary:
	var entry: Dictionary = roster.get(id, {})
	if entry.has("pose"):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(entry.pose))
		return parsed if parsed is Dictionary else {}
	return entry

static func available(art: RefCounted, pose: Dictionary) -> bool:
	if not pose.get("layers") is Dictionary or not pose.layers.has("body") or not pose.has("body_pivot"):
		return false
	if not pose.get("hands") is Array or pose.hands.size() != 2:
		return false
	var entries: Array = pose.layers.values()
	for hand: Dictionary in pose.hands:
		if hand.has("alias"):
			entries.append(hand)
	for entry: Dictionary in entries:
		var path: String = art.config.textures.get(entry.alias, "")
		if path.is_empty() or not ResourceLoader.exists(path, "Texture2D"):
			return false
	return true
