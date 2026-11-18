extends SceneTree
func _initialize() -> void:
	call_deferred("setup")
func setup() -> void:
	root.title="S4 鼠标穿透验证背景"
	root.mode=Window.MODE_WINDOWED
	root.size=Vector2i(1000,800);root.position=Vector2i(2400,550)
	var button=Button.new();button.text="S4 自有测试背景：点击透明空白后自动记录并关闭";button.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);root.add_child(button)
	button.pressed.connect(func():
		var args=OS.get_cmdline_user_args();var f=FileAccess.open(args[0],FileAccess.WRITE);f.store_string(JSON.stringify({"background_received_real_click":true}));f.close();quit())
