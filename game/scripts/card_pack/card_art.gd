extends RefCounted
## 卡面与图鉴共用同一套立绘适配。记录的是源纹理坐标，不生成新图片。

const STAR_SCALE := [1.0, 1.0, 1.03, 1.08, 1.15]
const FACE_AREA := Rect2(33.0, 56.0, 214.0, 228.0)
static var _profiles: Dictionary = {}

static func profile(texture: Texture2D) -> Dictionary:
	var key := texture.get_instance_id()
	if _profiles.has(key):
		return _profiles[key]
	var image: Image
	if texture is AtlasTexture:
		# 只读当前帧。AtlasTexture 的透明 margin 也属于逻辑画布的一部分。
		image = texture.atlas.get_image() if texture.atlas != null else null
		if image != null and not image.is_empty() and texture.region.has_area():
			image = image.get_region(Rect2i(texture.region))
	else:
		image = texture.get_image()
	var source_size := texture.get_size()
	var match_rect := Rect2(Vector2.ZERO, source_size)
	var result := {"bounds": match_rect, "center": match_rect.get_center(), "mass": source_size.x * source_size.y}
	if image != null and not image.is_empty():
		var used := image.get_used_rect()
		if used.has_area():
			var centroid := Vector2.ZERO
			var mass := 0.0
			for y in range(used.position.y, used.end.y):
				for x in range(used.position.x, used.end.x):
					var alpha := image.get_pixel(x, y).a
					if alpha >= 0.08:
						centroid += (Vector2(x, y) + Vector2(0.5, 0.5)) * alpha
						mass += alpha
			var offset: Vector2 = texture.margin.position if texture is AtlasTexture else Vector2.ZERO
			var bounds := Rect2(Vector2(used.position) + offset, Vector2(used.size))
			var center := bounds.get_center()
			if mass > 0.0:
				var max_bias := bounds.size * 0.12
				center += ((centroid / mass + offset - center) * 0.48).clamp(-max_bias, max_bias)
			result = {"bounds": bounds, "center": center, "mass": maxf(mass, 1.0)}
	_profiles[key] = result
	return result

static func place(art: TextureRect, area: Rect2, star: int, correction := 1.0,
		offset := Vector2.ZERO, angle := 0.0) -> void:
	if art.texture == null or not area.has_area():
		return
	var metrics := profile(art.texture)
	var bounds: Rect2 = metrics.bounds
	var center: Vector2 = metrics.center
	var anchor := area.get_center() + offset
	var edges := Transform2D(angle, Vector2.ZERO) * Rect2(bounds.position - center, bounds.size)
	var available: Vector2 = area.size * 0.5
	var extent := Vector2(
		minf((available.x + offset.x) / maxf(1.0, -edges.position.x), (available.x - offset.x) / maxf(1.0, edges.end.x)),
		minf((available.y + offset.y) / maxf(1.0, -edges.position.y), (available.y - offset.y) / maxf(1.0, edges.end.y)))
	var limit := minf(extent.x, extent.y)
	# 先用宽高约束极细或极宽的形体，再用实心面积收小视觉重量过高的角色。
	var coverage := sqrt(area.size.x * area.size.y / float(metrics.mass)) * 0.53
	var fit := maxf(0.0, minf(limit * 0.98, clampf(coverage, limit * 0.69, limit * 0.82)
		* STAR_SCALE[clampi(star, 1, 5) - 1] * correction))
	art.size = art.texture.get_size() * fit
	art.pivot_offset = center * fit
	art.position = anchor - art.pivot_offset
	art.rotation = angle
