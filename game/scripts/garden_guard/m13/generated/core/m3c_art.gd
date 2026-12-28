extends RefCounted
## Generated M13 runtime projection; source of truth: tests/m3c_art.gd
## Isolated M3-C B2 textures. Call release() when leaving / switching the trial:
## this namespace never references the formal ArtLibrary or alters the save.
const INDEX := "res://tests/m3c_art/index.json"
const PREFIX := "res://tests/m3c_art/"
static var _catalog: Dictionary = {}
static var _looked_up := false
static var _textures: Dictionary = {}
static var _frames: Dictionary = {}
static var _loads := 0
static var _bytes := 0
static var _bad := 0
static var _epoch := 0

static func meta(id: String) -> Dictionary:
	if not _looked_up:
		_looked_up = true
		if FileAccess.file_exists(INDEX):
			var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(INDEX))
			if raw is Dictionary:
				_catalog = raw.get("assets", {})
	return _catalog[id] if _catalog.has(id) else {}

static func tex(id: String) -> Texture2D:
	if _textures.has(id): return _textures[id]
	var spec := meta(id)
	if spec.is_empty(): return null
	var path := PREFIX + id + ".png"
	var answer: Texture2D = null
	if ResourceLoader.exists(path, "Texture2D"):
		answer = ResourceLoader.load(path, "Texture2D", ResourceLoader.CACHE_MODE_REUSE) as Texture2D
	if answer == null and FileAccess.file_exists(path):
		# Imported projects use ResourceLoader; fresh diagnostic worktrees may
		# not have .import yet. Decode once, not inside each draw command.
		var img := Image.load_from_file(path)
		if img != null and not img.is_empty(): answer = ImageTexture.create_from_image(img)
	_textures[id] = answer
	if answer != null:
		_loads += 1
		_bytes += answer.get_width() * answer.get_height() * 4
	else:
		_bad += 1
	return answer

static func frame(sheet_id: String, index: int) -> Texture2D:
	if _frames.has(sheet_id):
		var loaded: Array = _frames[sheet_id]
		return loaded[index] if index >= 0 and index < loaded.size() else null
	var frames: Array = []
	var spec := meta(sheet_id)
	var n := int(spec.get("frames", 0))
	if n <= 1 or index < 0 or index >= n: return null
	var sheet := tex(sheet_id)
	if sheet == null or sheet.get_width() % n != 0: return null
	var w := int(sheet.get_width() / n)
	var h := sheet.get_height()
	for i in n:
		var region := AtlasTexture.new()
		region.atlas = sheet
		region.region = Rect2(i * w, 0, w, h)
		region.filter_clip = true
		frames.append(region)
	_frames[sheet_id] = frames
	return frames[index]

## Diagnostic snapshot on demand only, not part of the per-frame paint path.
static func loaded_ids() -> Array:
	var keys: Array = []
	for key: String in _textures:
		if _textures[key] != null: keys.append(key)
	keys.sort()
	return keys

static func stats() -> Dictionary:
	var regions := 0
	for f: Array in _frames.values(): regions += f.size()
	return {"textures":_textures.size(), "sheets":_frames.size(), "frame_regions":regions,
		"loads":_loads, "estimated_rgba_bytes":_bytes, "errors":_bad, "epoch":_epoch}

static func release() -> void:
	_frames.clear()
	_textures.clear()
	_catalog.clear()
	_looked_up = false
	_loads = 0
	_bytes = 0
	_bad = 0
	_epoch += 1
