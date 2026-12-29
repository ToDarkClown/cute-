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

# Geometry is in the same work-area coordinate space as Window.size. Applying the
# Windows DPI multiplier again would double-scale on 150%/200% monitors.
static func initial_window_scale(kind: String, logical: Vector2i, available: Vector2i) -> float:
	var area := available if available.x > 0 and available.y > 0 else Vector2i(1920, 1040)
	var proportion: float = {"main": .88, "garden": .57, "pet": .38, "typing": .43, "arcade": .78, "manage": .84}.get(kind, .78)
	var fit := minf(float(area.x) / maxi(1,logical.x), float(area.y) / maxi(1,logical.y))
	var readable: float = {"main":1.25, "garden":2.0, "pet":2.0, "typing":2.0, "arcade":1.5, "manage":1.35}.get(kind,1.0)
	if kind=="arcade" and logical==Vector2i(480,400):
		# Small laptops already used almost their full height for these five cabinets.
		readable = clampf(minf((area.x-32)/480.0, (area.y-32)/400.0),1.5,2.0)
	return minf(fit, maxf(readable,fit*proportion))

static func menu_owner_scale(render_scale: float, area: Vector2i, logical_width: float) -> float:
	# Menu typography and hitboxes grow in one canvas, not independently.
	return minf(clampf(render_scale * .64, .80, 16.0), minf(area.x / maxf(logical_width + 24.0, 1.0), area.y / 340.0))
