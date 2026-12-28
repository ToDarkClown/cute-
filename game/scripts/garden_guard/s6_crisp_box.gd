extends StyleBox
## Nine-slice drawn from a 2x texture. The stock StyleBoxTexture maps one texel
## to one logical pixel, so skins look soft once the garden is scaled to 200%.

const DENSITY := 2.0

var texture: Texture2D
var slice := Vector4.ZERO # left, top, right, bottom in texels
var pad := Vector4.ZERO # painted overflow outside the control, in logical pixels

static func make(source: Texture2D, cut: Vector4, overflow: Vector4, content: Vector4) -> StyleBox:
	var box := new()
	box.texture = source
	box.slice = cut
	box.pad = overflow
	box.content_margin_left = content.x
	box.content_margin_top = content.y
	box.content_margin_right = content.z
	box.content_margin_bottom = content.w
	return box

func _get_draw_rect(rect: Rect2) -> Rect2:
	return rect.grow_individual(pad.x, pad.y, pad.z, pad.w)

func _draw(canvas: RID, rect: Rect2) -> void:
	if texture == null:
		return
	var area := _get_draw_rect(rect)
	RenderingServer.canvas_item_add_set_transform(canvas, Transform2D(0.0, Vector2.ONE / DENSITY, 0.0, Vector2.ZERO))
	RenderingServer.canvas_item_add_nine_patch(canvas, Rect2(area.position * DENSITY, area.size * DENSITY),
		Rect2(Vector2.ZERO, texture.get_size()), texture.get_rid(), Vector2(slice.x, slice.y), Vector2(slice.z, slice.w))
	RenderingServer.canvas_item_add_set_transform(canvas, Transform2D.IDENTITY)
