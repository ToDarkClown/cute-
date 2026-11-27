extends Label

const CENTER_Y := 29.0
const RISE_DURATION := 0.55
const FADE_DURATION := 0.22

func _ready() -> void:
	name = "BubbleFeedback"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	z_index = 8
	autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	max_lines_visible = 2
	text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_theme_color_override("font_color", Color("573047"))
	var paper := StyleBoxFlat.new()
	paper.bg_color = Color("fff3e9")
	paper.border_color = Color("bb7990")
	paper.set_border_width_all(2)
	paper.set_corner_radius_all(12)
	paper.set_content_margin_all(3)
	paper.content_margin_left = 6
	paper.content_margin_right = 6
	paper.shadow_color = Color("53374655")
	paper.shadow_size = 5
	paper.shadow_offset = Vector2(0, 3)
	add_theme_stylebox_override("normal", paper)
	size = Vector2(174, 43)
	hide()

func show_feedback(message: String, remaining: float, reduced_motion: bool) -> void:
	if remaining <= 0.0 or message.is_empty():
		hide()
		return
	if text != message:
		text = message
	var rise := 0.0 if reduced_motion else 5.0 * (1.0 - smoothstep(0.0, RISE_DURATION, remaining))
	modulate.a = 1.0 if reduced_motion else smoothstep(0.0, FADE_DURATION, remaining)
	position = Vector2((get_parent_control().size.x - size.x) * .5, CENTER_Y - size.y * .5 - rise).round()
	show()
