extends RefCounted
## 统一复用小院手账金币图标；仅在资源缺失时退回程序化金圆片。

const Kit = preload("res://scripts/garden_guard/s5_ui_kit.gd")
static var _texture: Texture2D

static func texture(size: int = 64) -> Texture2D:
	if _texture != null:
		return _texture
	var journal_coin := Kit.Journal.texture("color/coin")
	if journal_coin != null:
		_texture = journal_coin
		return _texture
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var center := Vector2(size, size) * 0.5
	var radius := size * 0.5 - 1.0
	var edge_dark := Color("8f5f12")
	var body_hi := Color("ffe89a")
	var body_lo := Color("d99a24")
	for y in size:
		for x in size:
			var p := Vector2(x + 0.5, y + 0.5)
			var d := p.distance_to(center)
			if d > radius:
				img.set_pixel(x, y, Color(0, 0, 0, 0))
				continue
			var t := d / radius
			var col := body_hi.lerp(body_lo, t * t)
			if d > radius * 0.90:
				col = edge_dark.lerp(body_lo, (1.0 - (d - radius * 0.90) / (radius * 0.10)) * 0.55)
			# 细内环，缩到 16px 时也能读成"硬币"而不是"黄圆点"
			if absf(d - radius * 0.76) < maxf(0.8, size * 0.022):
				col = col.lerp(Color("fff6d0"), 0.75)
			# 左上高光
			var hl := p.distance_to(center + Vector2(-radius * 0.34, -radius * 0.40))
			if hl < radius * 0.34:
				col = col.lerp(Color(1, 1, 1), 0.62 * (1.0 - hl / (radius * 0.34)))
			img.set_pixel(x, y, col)
	_texture = ImageTexture.create_from_image(img)
	return _texture

## 常用尺寸的贴图节点
static func make(size: float) -> TextureRect:
	var node := TextureRect.new()
	node.texture = texture()
	node.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	node.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	node.custom_minimum_size = Vector2(size, size)
	node.size = Vector2(size, size)
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return node
