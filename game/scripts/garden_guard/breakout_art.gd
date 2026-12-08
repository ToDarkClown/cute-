extends Control

const Rules = preload("res://scripts/garden_guard/breakout_rules.gd")
const Data = Rules.Data
const Journal = preload("res://scripts/garden_guard/s8_journal_ui.gd")

const CREAM := Color("fff8e8")
const GOLD := Color("ffd36d")
const MUTED := Color("8b7457")
const INK := Color("4a3221")
const INK_SOFT := Color("6b5038")
const SHADOW := Color(.07, .08, .05, .56)

const BRICK_F := [
	"scene/breakout/brk_brick_f_0",
	"scene/breakout/brk_brick_f_1",
	"scene/breakout/brk_brick_f_2",
]
const BRICK_W := [
	"scene/breakout/brk_brick_w_1",
	"scene/breakout/brk_brick_w_2",
]
const BRICK_S := [
	"scene/breakout/brk_brick_s_1",
	"scene/breakout/brk_brick_s_2",
	"scene/breakout/brk_brick_s_3",
]
const BRICK_G := [
	"scene/breakout/brk_brick_g_1",
	"scene/breakout/brk_brick_g_2",
]
const BALL_TEX := {
	"": "scene/breakout/brk_ball",
	"fire": "scene/breakout/brk_ball_fire",
	"blast": "scene/breakout/brk_ball_blast",
	"gold": "scene/breakout/brk_ball_gold",
	"slow": "scene/breakout/brk_ball_slow",
}
const ICON_TEX := {
	"triple": "scene/breakout/brk_icon_triple",
	"storm": "scene/breakout/brk_icon_storm",
	"fire": "scene/breakout/brk_icon_fire",
	"blast": "scene/breakout/brk_icon_blast",
	"wide": "scene/breakout/brk_icon_wide",
	"slow": "scene/breakout/brk_icon_slow",
	"magnet": "scene/breakout/brk_icon_magnet",
	"net": "scene/breakout/brk_icon_net",
	"gold": "scene/breakout/brk_icon_gold",
	"rapid": "scene/breakout/brk_icon_rapid",
}

var font: Font
var styles := {}
var tile: Dictionary = {}
var tile_style := ""

func use_tile(b: Dictionary) -> void:
	var family := (int(b.row) + int(b.col)) % 3 if b.type == "F" else 0
	var style := "%s%d%d" % [b.type, b.hp, family]
	if style != tile_style:
		tile_style = style
		tile = {"type": b.type, "hp": b.hp, "row": b.row, "col": b.col}
		queue_redraw()

func _draw() -> void:
	if not tile.is_empty():
		brick(tile)

func slab(rect: Rect2, tint: Color, corner: int = 3) -> void:
	var key := (tint.to_rgba32() << 4) | corner
	if not styles.has(key):
		var style := StyleBoxFlat.new()
		style.bg_color = tint
		style.set_corner_radius_all(corner)
		styles[key] = style
	draw_style_box(styles[key], rect)

func line(p: Vector2, q: Vector2, tint: Color, width := 1.0) -> void:
	draw_line(p, q, tint, width, true)

func shape(points: Array, tint: Color) -> void:
	draw_colored_polygon(PackedVector2Array(points), tint)

func text_at(text: String, p: Vector2, size_px: int, tint := CREAM, centered := false, face: Font = null) -> void:
	var use_font := face if face != null else font
	if centered:
		p.x -= use_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x * .5
	draw_string(use_font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, tint)

func text_at_right(text: String, right: float, y: float, size_px: int, tint := CREAM, face: Font = null) -> void:
	var use_font := face if face != null else font
	var width := use_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x
	draw_string(use_font, Vector2(right - width, y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, tint)

func _brick_asset_id(b: Dictionary) -> String:
	var type: String = b.type
	var hp: int = int(b.hp)
	match type:
		"F":
			return BRICK_F[(int(b.row) + int(b.col)) % 3]
		"W":
			return BRICK_W[clampi(hp - 1, 0, 1)]
		"S":
			return BRICK_S[clampi(hp - 1, 0, 2)]
		"X":
			return "scene/breakout/brk_brick_x"
		"G":
			return BRICK_G[clampi(hp - 1, 0, 1)]
		"L":
			return "scene/breakout/brk_brick_l"
		"#":
			return "scene/breakout/brk_brick_iron"
		_:
			return BRICK_F[0]

func brick(b: Dictionary) -> void:
	var tex := Journal.texture(_brick_asset_id(b))
	if tex != null:
		draw_texture_rect(tex, Rect2(-26.0, -12.0, 52.0, 26.0), false)
	else:
		slab(Rect2(-23, -9, 46, 18), Color(Data.BRICKS[b.type][2]), 4)

func paddle(p: Vector2, width: float, impact: float, slant: float, powers: Dictionary, recoil: float) -> void:
	draw_set_transform(p, slant, Vector2(1.0 + .07 * impact, 1.0 - .24 * impact))
	var has_magnet := powers.has("magnet")
	var has_rapid := powers.has("rapid")
	var box_id := "scene/breakout/brk_paddle"
	if has_magnet:
		box_id = "scene/breakout/brk_paddle_magnet"
	elif has_rapid:
		box_id = "scene/breakout/brk_paddle_rapid"
	var box := Journal.style(box_id)
	if box != null:
		draw_style_box(box, Rect2(-width, 0.0, width * 2.0, 14.0))
	else:
		slab(Rect2(-width, 0.0, width * 2.0, 14.0), Color("c2844d"), 6)
	var inlay_id := "scene/breakout/brk_paddle_inlay_magnet" if has_magnet else "scene/breakout/brk_paddle_inlay_leaf"
	var inlay := Journal.texture(inlay_id)
	if inlay != null:
		draw_texture_rect(inlay, Rect2(-10.0, 1.0, 20.0, 10.0), false)
	if has_rapid and has_magnet:
		var cannon := Journal.texture("scene/breakout/brk_paddle_cannon")
		if cannon != null:
			for side in [-1.0, 1.0]:
				var pos := Vector2((width - 8.0) * side - 4.0, 1.0 + recoil * 3.0 - 9.2)
				draw_texture_rect(cannon, Rect2(pos, Vector2(8.0, 10.0)), false)
	draw_set_transform(Vector2.ZERO)

func sparkle(p: Vector2, r: float, tint: Color) -> void:
	if r < .65:
		return
	shape([p + Vector2(0, -r), p + Vector2(r * .24, -r * .24), p + Vector2(r, 0),
		p + Vector2(r * .24, r * .24), p + Vector2(0, r), p + Vector2(-r * .24, r * .24),
		p + Vector2(-r, 0), p + Vector2(-r * .24, -r * .24)], tint)

func ball_sprite(p: Vector2, state: String, stretch: float, angle: float) -> void:
	var tex := Journal.texture(str(BALL_TEX.get(state, BALL_TEX[""])))
	if tex != null:
		if not is_equal_approx(stretch, 1.0):
			var xform := Transform2D(angle, p) * Transform2D().scaled(Vector2(stretch, 1.0 / stretch)) * Transform2D(-angle, Vector2.ZERO)
			draw_set_transform_matrix(xform)
			draw_texture_rect(tex, Rect2(-9.0, -9.0, 18.0, 18.0), false)
			draw_set_transform(Vector2.ZERO)
		else:
			draw_texture_rect(tex, Rect2(p.x - 9.0, p.y - 9.0, 18.0, 18.0), false)
		return
	sphere(p, Rules.RADIUS, Color("fff5c9"), stretch, angle)

func sphere(p: Vector2, radius: float, tint: Color, stretch: float, angle: float) -> void:
	draw_circle(p + Vector2(1.4, 2.1), radius + 1, SHADOW, true, -1, true)
	draw_set_transform(p, angle, Vector2(stretch, 1.0 / stretch))
	draw_circle(Vector2.ZERO, radius, tint.darkened(.57), true, -1, true)
	draw_circle(Vector2(-.7, -.85), radius * .88, tint.darkened(.12), true, -1, true)
	draw_circle(Vector2(-1.25, -1.50), radius * .65, tint.lightened(.23), true, -1, true)
	draw_circle(Vector2(-1.9, -2.15), radius * .34, tint.lightened(.75), true, -1, true)
	draw_set_transform(Vector2.ZERO)

func power_icon(kind: String, top_left: Vector2, tint: Color = Color.WHITE) -> void:
	var id := str(ICON_TEX.get(kind, ""))
	if id.is_empty():
		return
	var tex := Journal.texture(id)
	if tex != null:
		draw_texture_rect(tex, Rect2(top_left, Vector2(14.0, 14.0)), false, tint)

func glyph(kind: String, p: Vector2, tint: Color, radius := 6.0) -> void:
	var id := str(ICON_TEX.get(kind, ""))
	if not id.is_empty():
		var tex := Journal.texture(id)
		if tex != null:
			var extent := radius * 2.33
			draw_texture_rect(tex, Rect2(p.x - extent * 0.5, p.y - extent * 0.5, extent, extent), false, Color(1, 1, 1, tint.a))
			return
	draw_circle(p, radius, tint, true, -1, true)
