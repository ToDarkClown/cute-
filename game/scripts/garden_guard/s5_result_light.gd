extends ColorRect
## One-shot result lighting shared by the card table and the arcade cabinets.

const RESULT_SHADER = preload("res://scripts/card_pack/shaders/result_light.gdshader")
const RAINBOW := 3
const DURATIONS := [0.75, 1.1, 1.5, 3.1]

func play(tier: int, reduced_motion: bool, ray_opacity: float = 1.0, corner_radius: float = 0.0, inset: float = 0.0) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	offset_left = inset
	offset_top = inset
	offset_right = -inset
	offset_bottom = -inset
	var effect := ShaderMaterial.new()
	effect.shader = RESULT_SHADER
	effect.set_shader_parameter("tier", tier)
	effect.set_shader_parameter("reduced_motion", reduced_motion)
	effect.set_shader_parameter("ray_opacity", ray_opacity)
	if corner_radius > 0.0:
		effect.set_shader_parameter("corner_radius", corner_radius * 2.0 / size.y)
		effect.set_shader_parameter("panel_aspect", size.x / size.y)
	material = effect
	var animation := create_tween()
	animation.tween_method(func(progress: float) -> void:
		effect.set_shader_parameter("progress", progress), 0.0, 1.0, DURATIONS[tier])
	animation.tween_callback(queue_free)
