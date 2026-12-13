extends RefCounted
## Shared non-gameplay feedback for standalone Sprite2D and manually painted props.
const TIME := 0.41
const FLASH := 0.21
const TRACK := [Vector3(0.00, 1.00, 1.00), Vector3(0.19, 1.13, 0.85),
	Vector3(0.42, 0.92, 1.13), Vector3(0.64, 1.055, 0.954), Vector3(0.83, 0.984, 1.025), Vector3(1, 1, 1)]
const CAP := 8

var _sprites: Dictionary = {}
var _flat: Dictionary = {}
var _hits: Dictionary = {}
var _images: Dictionary = {}

static func pick_sprite(nodes: Array[Node2D], at: Vector2) -> Sprite2D:
	var front: Sprite2D
	var depth := -INF
	# All authored/region props use their draw order; fallback legacy props are Y-sorted.
	for i in range(nodes.size() - 1, -1, -1):
		var sprite := nodes[i] as Sprite2D
		if not is_instance_valid(sprite) or not sprite.is_visible_in_tree() or sprite.texture == null:
			continue
		var local := sprite.to_local(at)
		if not sprite.get_rect().has_point(local) or not sprite.is_pixel_opaque(local):
			# The animated mill's visible blades are a separate child, but
			# they and the tower must bounce as one prop.
			if sprite.get_meta("alias", "") != "s74_g001_intro_windmill":
				continue
			var sails := sprite.get_node_or_null("G001MillSails") as Sprite2D
			if sails == null or not sails.visible or not sails.is_pixel_opaque(sails.to_local(at)):
				continue
		var parent := sprite.get_parent() as Node2D
		var sorted := parent != null and parent.y_sort_enabled
		var order := (10000.0 + sprite.position.y) if sorted else float(i)
		order += float(sprite.z_index) * 100000.0
		if order > depth:
			depth = order
			front = sprite
	return front

func _pixels(texture: Texture2D) -> Image:
	var iid := texture.get_instance_id()
	if not _images.has(iid):
		var pixels := texture.get_image()
		if pixels != null and pixels.is_compressed() and pixels.decompress() != OK:
			pixels = null
		_images[iid] = pixels
	return _images[iid]

func pick_ground(nodes: Array[Sprite2D], at: Vector2) -> Sprite2D:
	# New landforms are inserted at child 0. Foreground props are picked first.
	# Ignore feathered shadows, including the mirrored side of the silhouette.
	for sprite in nodes:
		if not is_instance_valid(sprite) or not sprite.is_visible_in_tree() or sprite.texture == null:
			continue
		var local := sprite.to_local(at)
		var rect := sprite.get_rect()
		if not rect.has_point(local):
			continue
		var image := _pixels(sprite.texture)
		if image == null or image.is_empty():
			if sprite.is_pixel_opaque(local):
				return sprite
			continue
		var pixel := Vector2i((local - rect.position) / rect.size * Vector2(image.get_size()))
		if sprite.flip_h:
			pixel.x = image.get_width() - 1 - pixel.x
		if Rect2i(Vector2i.ZERO, image.get_size()).has_point(pixel) and image.get_pixelv(pixel).a >= 0.5:
			return sprite
	return null

func start_sprite(sprite: Sprite2D, reduced: bool) -> bool:
	var key := sprite.get_instance_id()
	if _sprites.has(key) or _sprites.size() + _flat.size() >= CAP:
		return false
	var rect := sprite.get_rect()
	var pivot := Vector2(rect.get_center().x, rect.end.y - rect.size.y * 0.055)
	# Sample and legacy scene art already have a measured local foot at (0,0).
	if sprite.has_meta("vista_landform"):
		pivot = rect.get_center()
	elif not sprite.has_meta("s74_region_prop"):
		pivot = Vector2.ZERO
	_sprites[key] = {"sprite":sprite, "base":sprite.transform, "tint":sprite.self_modulate,
		"pivot":pivot, "time":0.0, "reduced":reduced}
	return true

func register_flat(key: String, tex: Texture2D, rect: Rect2, region: Rect2 = Rect2()) -> void:
	if tex != null and rect.has_area():
		_hits[key] = {"texture":tex, "rect":rect, "region":region}

func pick_flat(at: Vector2) -> String:
	var keys: Array = _hits.keys()
	keys.reverse()
	for key: String in keys:
		var row: Dictionary = _hits[key]
		var r: Rect2 = row.rect
		if not r.has_point(at):
			continue
		var texture: Texture2D = row.texture
		var image := _pixels(texture)
		if image == null or image.is_empty():
			continue
		var region: Rect2 = row.region
		if not region.has_area():
			region = Rect2(Vector2.ZERO, texture.get_size())
		var point := Vector2i(region.position + (at - r.position) / r.size * region.size)
		if point.x >= 0 and point.x < image.get_width() and point.y >= 0 and point.y < image.get_height() and image.get_pixelv(point).a >= 0.2:
			return key
	return ""

func start_flat(key: String, reduced: bool) -> bool:
	if _flat.has(key) or _sprites.size() + _flat.size() >= CAP:
		return false
	_flat[key] = {"time":0.0, "reduced":reduced}
	return true

func flat_active(key: String) -> bool:
	return _flat.has(key)

func flat_scale(key: String) -> Vector2:
	var row: Dictionary = _flat.get(key, {})
	return Vector2.ONE if row.is_empty() or row.reduced else pose(float(row.time))

func flat_brightness(key: String) -> float:
	var row: Dictionary = _flat.get(key, {})
	return 1.0 if row.is_empty() or not row.reduced else 1.0 + 0.22 * sin(PI * float(row.time) / FLASH)

static func anchored_rect(rect: Rect2, pivot: Vector2, shape: Vector2) -> Rect2:
	return Rect2(pivot + (rect.position - pivot) * shape, rect.size * shape)

static func pose(time: float) -> Vector2:
	var progress := clampf(time / TIME, 0.0, 1.0)
	for i in range(1, TRACK.size()):
		var a: Vector3 = TRACK[i-1]
		var b: Vector3 = TRACK[i]
		if progress <= b.x:
			return Vector2(a.y, a.z).lerp(Vector2(b.y, b.z), smoothstep(a.x, b.x, progress))
	return Vector2.ONE

func advance(dt: float) -> bool:
	var flat_changed := not _flat.is_empty()
	if _sprites.is_empty() and not flat_changed:
		return false
	var elapsed := clampf(dt, 0.0, 0.095)
	for key in _sprites.keys():
		var row: Dictionary = _sprites[key]
		var sprite: Sprite2D = row.sprite
		if not is_instance_valid(sprite):
			_sprites.erase(key)
			continue
		row.time = float(row.time) + elapsed
		var reduced: bool = row.reduced
		if float(row.time) >= (FLASH if reduced else TIME):
			sprite.transform = row.base
			sprite.self_modulate = row.tint
			_sprites.erase(key)
			continue
		if reduced:
			var brightness := 1.0 + 0.25 * sin(PI * float(row.time) / FLASH)
			sprite.self_modulate = row.tint * Color(brightness, brightness, brightness)
			continue
		var base: Transform2D = row.base
		var pivot: Vector2 = row.pivot
		var shape := pose(float(row.time))
		if sprite.has_meta("vista_landform"):
			# Alternate compression axes inside the approved footprint; an
			# outward overshoot could cross a neighbouring crop or the road.
			shape = Vector2.ONE.lerp(shape.min(Vector2.ONE), 0.78)
		var bent := base.scaled_local(shape)
		bent.origin = base * pivot - bent.basis_xform(pivot)
		sprite.transform = bent
	for key in _flat.keys():
		var row: Dictionary = _flat[key]
		row.time = float(row.time) + elapsed
		if float(row.time) >= (FLASH if row.reduced else TIME):
			_flat.erase(key)
	return flat_changed

func clear() -> void:
	for row: Dictionary in _sprites.values():
		var sprite: Sprite2D = row.sprite
		if is_instance_valid(sprite):
			sprite.transform = row.base
			sprite.self_modulate = row.tint
	_sprites.clear()
	_flat.clear()
	_hits.clear()
	_images.clear()
