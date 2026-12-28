extends Node
## Generated M13 runtime projection; source of truth: tests/rework_ui_tier_fence.gd
## Short-lived input guard between two independently quoted purchases.
## It catches the *second* press of a double click, never a board click elsewhere.
var prior_button:=Rect2()
var age:=0.0
var swallowed:=false

func _input(event:InputEvent)->void:
	if not event is InputEventMouseButton or event.button_index!=MOUSE_BUTTON_LEFT:return
	if event.pressed:
		swallowed=prior_button.has_point(event.position) and (event.double_click or age<.24)
		if swallowed:get_viewport().set_input_as_handled()
	elif swallowed:
		get_viewport().set_input_as_handled()
		swallowed=false

func _process(delta:float)->void:
	age+=delta
	if age>=1.6 and not swallowed:queue_free()
