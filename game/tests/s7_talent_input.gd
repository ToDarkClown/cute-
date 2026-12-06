extends RefCounted

static func center(node: Control) -> Vector2:
	return node.get_global_transform_with_canvas() * (node.size * 0.5)

static func move(viewport: Viewport, point: Vector2, left_down: bool = false) -> void:
	var event := InputEventMouseMotion.new()
	event.position = point
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if left_down else 0
	viewport.push_input(event, true)

static func mouse_button(viewport: Viewport, point: Vector2, down: bool, double_click: bool = false,
		button_index: MouseButton = MOUSE_BUTTON_LEFT) -> void:
	var event := InputEventMouseButton.new()
	event.position = point
	event.button_index = button_index
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if down and button_index == MOUSE_BUTTON_LEFT else 0
	event.pressed = down
	event.double_click = double_click
	viewport.push_input(event, true)

static func click(node: Control, twice: bool = false) -> void:
	var viewport := node.get_viewport()
	var point := center(node)
	move(viewport, point)
	for index in (2 if twice else 1):
		mouse_button(viewport, point, true, index == 1)
		mouse_button(viewport, point, false)
