extends RefCounted

const ARCADE_COLORS := {
	"play_bubble": [Color("3f2439"), Color("eaa4c7")],
	"play_marble": [Color("263725"), Color("b9d68f")],
	"play_pea": [Color("344022"), Color("e2d276")],
	"play_ball": [Color("462f27"), Color("efb78c")],
	"play_pinball": [Color("203b3a"), Color("95d8c8")],
}

static func plate(fill: Color, rim: Color, radius: int = 8) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = rim
	style.set_corner_radius_all(radius)
	style.set_border_width_all(1)
	style.border_width_left = 4
	return style

static func field_note(fill: Color, rim: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = rim
	style.set_corner_radius_all(10)
	style.set_border_width_all(2)
	style.border_width_bottom = 3
	return style

static func label_plate(label: Label, fill: Color, rim: Color, ink: Color, padding: Vector2) -> void:
	var style := plate(fill, rim)
	style.content_margin_left = padding.x
	style.content_margin_right = padding.x
	style.content_margin_top = padding.y
	style.content_margin_bottom = padding.y
	label.add_theme_stylebox_override("normal", style)
	label.add_theme_color_override("font_color", ink)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

static func arcade_colors(kind: String) -> Array:
	return ARCADE_COLORS.get(kind, ARCADE_COLORS["play_marble"])

static func arcade_footer(label: Label, kind: String, message: String, feedback: bool) -> void:
	if label.text == message:
		return
	var colors := arcade_colors(kind)
	label_plate(label, colors[1] if feedback else colors[0], colors[0] if feedback else colors[1],
		colors[0] if feedback else Color("fff4dc"), Vector2(10, 1))
	label.text = message
