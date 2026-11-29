extends RefCounted
## Ground anchoring for map props, buildings and actors.
##
## Painted props keep their own transparent margin, so a sprite placed by its
## texture rectangle floats by a different amount per asset. `s5_scene_anchors.json`
## records the measured foot point of every prop together with the shadow
## profile of its category. Everything that stands on the map reads its anchor
## from here, so a new prop only needs a rebuild of the table.

const PATH := "res://data/s5_scene_anchors.json"
const DEFAULT_CATEGORY := "prop"

static var _table: Dictionary = {}
static var _soft_shadow: Texture2D
static var _contact_shadow: Texture2D

static func table() -> Dictionary:
	if _table.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		_table = parsed if parsed is Dictionary else {"items": {}}
	return _table

static func entry(alias: String) -> Dictionary:
	var items: Dictionary = table().get("items", {})
	return items.get(alias, {})

static func category(alias: String) -> String:
	return String(entry(alias).get("category", DEFAULT_CATEGORY))

## Foot point as a fraction of the texture: where the object meets the soil.
static func foot(alias: String, fallback: Vector2 = Vector2(.5, .94)) -> Vector2:
	var row := entry(alias)
	if row.is_empty():
		return fallback
	var value: Array = row.get("foot", [])
	if value.size() != 2:
		return fallback
	return Vector2(float(value[0]), float(value[1]))

static func profile(alias: String) -> Dictionary:
	var name := category(alias)
	var categories: Dictionary = table().get("categories", {})
	return categories.get(name, categories.get(DEFAULT_CATEGORY, {}))

## How much of the visible silhouette sits below the foot line. Props whose
## painted base is already flush need no correction; a loose tuft that ends
## above the canvas edge gets the sprite pushed down so it still touches.
static func bottom_margin(alias: String) -> float:
	var row := entry(alias)
	if row.is_empty():
		return 0.0
	var value: Array = row.get("bbox", [])
	if value.size() != 4:
		return 0.0
	return maxf(0.0, 1.0 - float(value[3]))

static func shadow_box(alias: String, texture_size: Vector2, scale: float, band: String) -> Dictionary:
	var spec: Dictionary = profile(alias).get(band, {})
	if spec.is_empty():
		return {}
	var row := entry(alias)
	var visible := texture_size
	if not row.is_empty():
		var v: Array = row.get("visible", [])
		if v.size() == 2:
			visible = Vector2(float(v[0]), float(v[1]))
	return {
		"size": Vector2(float(spec.get("rx", .4)) * visible.x, float(spec.get("ry", .16)) * visible.y) * scale * 2.0,
		"offset": Vector2(float(spec.get("dx", 0.0)) * visible.x, float(spec.get("dy", 0.0)) * visible.y) * scale,
		"alpha": float(spec.get("alpha", .2)),
	}

## A soft elliptical falloff. Hard-edged circles are what make a shadow read as
## a painted disc; every shadow in this pass uses these two textures instead.
static func soft_shadow() -> Texture2D:
	if _soft_shadow == null:
		_soft_shadow = _falloff([0.0, 0.30, 0.58, 0.78, 0.92, 1.0], [1.0, 0.92, 0.62, 0.30, 0.09, 0.0], 96)
	return _soft_shadow

static func contact_shadow() -> Texture2D:
	if _contact_shadow == null:
		_contact_shadow = _falloff([0.0, 0.40, 0.70, 0.88, 1.0], [1.0, 0.86, 0.46, 0.13, 0.0], 96)
	return _contact_shadow

static func _falloff(offsets: Array, alphas: Array, px: int) -> Texture2D:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array(offsets)
	var colors := PackedColorArray()
	for alpha in alphas:
		colors.append(Color(1, 1, 1, float(alpha)))
	gradient.colors = colors
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(.5, .5)
	texture.fill_to = Vector2(1.0, .5)
	texture.width = px
	texture.height = px
	return texture
