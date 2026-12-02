extends RefCounted

const LEGACY_CANVAS := Vector2(236, 200)
const LEGACY_FLOOR := 169.0
const RANGES := ["fixed", "nearby", "screen"]

static func clamp_window(at: Vector2i, extent: Vector2i, area: Rect2i) -> Vector2i:
	return at.clamp(area.position, area.position + (area.size - extent).max(Vector2i.ZERO))

static func to_desktop(local: Vector2, origin: Vector2i, scale_factor: float) -> Vector2:
	return Vector2(origin) + local * scale_factor

static func to_local(desktop: Vector2, origin: Vector2i, scale_factor: float) -> Vector2:
	return (desktop - Vector2(origin)) / maxf(.01, scale_factor)

static func screen_for(point: Vector2i) -> int:
	for screen in DisplayServer.get_screen_count():
		if Rect2i(DisplayServer.screen_get_position(screen), DisplayServer.screen_get_size(screen)).has_point(point):
			return screen
	return DisplayServer.get_primary_screen()

static func work_area(point: Vector2i) -> Rect2i:
	var area := DisplayServer.screen_get_usable_rect(screen_for(point))
	if area.has_area():
		return area
	# The headless display exposes no monitor geometry.
	return Rect2i()

static func migration_point(normalized: float, origin: Vector2i, scale_factor: float, extent: Vector2i) -> Vector2i:
	return Vector2i(to_desktop(Vector2(normalized * LEGACY_CANVAS.x, LEGACY_FLOOR), origin, scale_factor)) - Vector2i(extent.x / 2, roundi(extent.y * .9))

static func read_point(value: Variant, fallback: Vector2i) -> Vector2i:
	if value is Array and value.size() == 2:
		for coordinate in value:
			if not (coordinate is int or coordinate is float) or not is_finite(coordinate) or absf(coordinate) > 1000000:
				return fallback
		return Vector2i(int(value[0]), int(value[1]))
	return fallback

static func write_point(point: Vector2i) -> Array:
	return [point.x, point.y]
