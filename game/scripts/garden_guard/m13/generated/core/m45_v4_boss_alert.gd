extends "res://scripts/garden_guard/m13/generated/core/m45_boss_alert.gd"
## Generated M13 runtime projection; source of truth: tests/m45_v4_boss_alert.gd
## Historical V4-only optional dismissal and unmodified right-hand badge layout.
var dismiss_btn: Button

func setup(controller: Node) -> void:
	super.setup(controller)
	dismiss_btn = Button.new()
	dismiss_btn.name = "BossAlertDismiss"
	dismiss_btn.text = "知道了"
	dismiss_btn.focus_mode = Control.FOCUS_NONE
	dismiss_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	dismiss_btn.add_theme_font_size_override("font_size", 13)
	dismiss_btn.add_theme_stylebox_override("normal", Kit.paper(Color("fff2d4"), Color("c48a42"), 7, 1))
	dismiss_btn.add_theme_stylebox_override("hover", Kit.paper(Color("ffe8b8"), Color("d99a44"), 7, 2))
	dismiss_btn.add_theme_color_override("font_color", Color("5c3520"))
	dismiss_btn.pressed.connect(_fold)
	dismiss_btn.hide()
	add_child(dismiss_btn)

func _process(dt:float)->void:
	super._process(dt)
	if not is_instance_valid(dismiss_btn):return
	dismiss_btn.visible=visible and not active_alert.is_empty() and not app.modal_open and not app.small_mode()
	if dismiss_btn.visible:
		var r:=_banner_rect()
		dismiss_btn.size=Vector2(64,26)
		dismiss_btn.position=Vector2(r.end.x-76,r.end.y-34)

func _badge_rect(inner:Rect2)->Rect2:
	return Rect2(inner.end.x-108.0,inner.position.y+10,96,30)

func _body_width(inner:Rect2,text_x:float)->float:
	return inner.end.x-84.0-text_x
