extends Control
## Same droplets as the courtyard, drawn only during the short watering response.
var progress := 0.0
var still := false
static func paint(canvas: Control, extent: Vector2, life: float) -> void:
	for i in range(5):
		var drop := clampf(life - i * .07, 0.0, 1.0)
		if drop <= 0.0 or drop >= 1.0:
			continue
		var x := extent.x * (.3 + .11 * i)
		var at := Vector2(x, lerpf(extent.y * .12, extent.y * .44, drop))
		canvas.draw_circle(at, 1.7, Color("bfe0e8", .85 * sin(PI * drop)), true, -1.0, true)
		canvas.draw_circle(at + Vector2(6, 4), 1.2, Color("bfe0e8", .6 * sin(PI * drop)), true, -1.0, true)

func show_on(button: Control, reduced: bool) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	still = reduced
	button.add_child(self)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func _process(delta: float) -> void:
	progress += delta / (.25 if still else .62)
	if progress >= 1.0:
		queue_free()
	else:
		queue_redraw()

func _draw() -> void:
	paint(self, size, .62 if still else progress)
