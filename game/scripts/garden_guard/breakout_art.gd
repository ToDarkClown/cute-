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
	if str(b.type) == "#":
		# Indestructible iron-studded granite boundary marker (clearly reads as solid obstacle, not treasure chest).
		slab(Rect2(-23.5, -9.5, 47.0, 20.5), Color("2b3235", 0.52), 4)
		slab(Rect2(-23.0, -9.0, 46.0, 18.0), Color("4f595d"), 3)
		slab(Rect2(-21.2, -7.4, 42.4, 14.8), Color("748186"), 2)
		line(Vector2(-20.0, -6.5), Vector2(20.0, -6.5), Color("b8c6cb", 0.85), 1.4)
		line(Vector2(-20.0, 6.4), Vector2(20.0, 6.4), Color("363e42", 0.85), 1.4)
		line(Vector2(-11.0, -5.0), Vector2(-4.0, 4.5), Color("a7b7bd", 0.35), 2.0)
		line(Vector2(3.0, -5.0), Vector2(10.0, 4.5), Color("a7b7bd", 0.35), 2.0)
		for rx: float in [-18.0, 18.0]:
			for ry: float in [-4.8, 4.8]:
				draw_circle(Vector2(rx, ry), 1.7, Color("384145"), true, -1, true)
				draw_circle(Vector2(rx - 0.4, ry - 0.4), 0.9, Color("d4e0e4"), true, -1, true)
		return
	var tex := Journal.texture(_brick_asset_id(b))
	if tex != null:
		draw_texture_rect(tex, Rect2(-26.0, -12.0, 52.0, 26.0), false)
	else:
		slab(Rect2(-23, -9, 46, 18), Color(Data.BRICKS[b.type][2]), 4)

func paddle(p: Vector2, width: float, impact: float, slant: float, powers: Dictionary, recoil: float, expiry_pulse: float = 0.0) -> void:
	var y_sink := 3.2 * impact
	draw_set_transform(p + Vector2(0.0, y_sink), slant, Vector2(1.0 + .07 * impact, 1.0 - .22 * impact))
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
	# Golden edge-slice tips highlight sharp-angle return zones.
	for side: float in [-1.0, 1.0]:
		var ex := (width - 9.0) if side > 0.0 else -width
		slab(Rect2(ex, 1.6, 9.0, 10.0), Color("ffdf7e", 0.34 + 0.16 * impact), 4)
		line(Vector2(ex + (7.0 if side > 0.0 else 2.0), 3.0),
			Vector2(ex + (7.0 if side > 0.0 else 2.0), 10.2), Color("fff6d1", 0.65), 1.4)
	if expiry_pulse > 0.0:
		slab(Rect2(-width - 1.5, -1.0, width * 2.0 + 3.0, 15.5), Color("ffdf7e", 0.32 * expiry_pulse), 7)
	var inlay_id := "scene/breakout/brk_paddle_inlay_magnet" if has_magnet else "scene/breakout/brk_paddle_inlay_leaf"
	var inlay := Journal.texture(inlay_id)
	if inlay != null:
		draw_texture_rect(inlay, Rect2(-10.0, 1.0, 20.0, 10.0), false)
	if has_rapid:
		var cannon := Journal.texture("scene/breakout/brk_paddle_cannon")
		for side: float in [-1.0, 1.0]:
			var cx: float = (width - 8.0) * side
			var cy: float = 1.0 + recoil * 3.2 - 9.2
			if cannon != null:
				draw_texture_rect(cannon, Rect2(Vector2(cx - 4.0, cy), Vector2(8.0, 10.0)), false)
			else:
				slab(Rect2(cx - 3.0, cy + 1.0, 6.0, 9.0), Color("9466a8"), 2)
			if recoil > 0.35:
				var glow_a := (recoil - 0.35) / 0.65
				draw_circle(Vector2(cx, cy - 1.5), 4.8 * glow_a, Color("f6c2ff", 0.65 * glow_a), true, -1, true)
				draw_circle(Vector2(cx, cy - 1.5), 2.2 * glow_a, Color("ffffff", 0.92 * glow_a), true, -1, true)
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
