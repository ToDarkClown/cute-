extends CanvasLayer

signal decision(accepted: bool)
const TERMS := "res://data/opentracks_terms.txt"
const RECEIPT := "user://audio_terms.sha256"
const FONT := preload("res://assets/fonts/noto_sans_cjk_sc_regular.otf")

func confirm(host: Node) -> bool:
	var body := FileAccess.get_file_as_string(TERMS).strip_edges()
	if body.is_empty():
		queue_free()
		push_error("Audio terms missing")
		host.get_tree().quit(1)
		return false
	var digest := body.sha256_text()
	if FileAccess.file_exists(RECEIPT) and FileAccess.get_file_as_string(RECEIPT) == digest:
		queue_free()
		return true
	var mode := host.process_mode
	host.process_mode = Node.PROCESS_MODE_DISABLED
	process_mode = Node.PROCESS_MODE_ALWAYS
	host.add_child(self)
	show_terms(body)
	var accepted: bool = await decision
	queue_free()
	if not accepted:
		host.get_tree().quit()
		return false
	var receipt := FileAccess.open(RECEIPT, FileAccess.WRITE)
	if receipt:
		receipt.store_string(digest)
		receipt.close()
	host.process_mode = mode
	return true

func show_terms(body: String) -> void:
	var backdrop := ColorRect.new()
	backdrop.color = Color("16362f")
	add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var content := VBoxContainer.new()
	backdrop.add_child(content)
	content.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_KEEP_SIZE)
	content.offset_left = -440
	content.offset_right = 440
	content.offset_top = -295
	content.offset_bottom = 295
	content.theme = Theme.new()
	content.theme.default_font = FONT
	content.theme.default_font_size = 21
	content.add_theme_constant_override("separation", 20)
	var title := Label.new()
	title.text = "音乐使用条款  /  Music terms"
	title.add_theme_font_size_override("font_size", 32)
	title.add_theme_color_override("font_color", Color("ffdc93"))
	content.add_child(title)
	var text := RichTextLabel.new()
	text.text = body
	text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	text.focus_mode = Control.FOCUS_ALL
	text.selection_enabled = true
	content.add_child(text)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 18)
	content.add_child(actions)
	for accept in [false, true]:
		var button := Button.new()
		button.text = "同意并继续 / Agree" if accept else "不同意，退出 / Exit"
		button.custom_minimum_size.y = 58
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.pressed.connect(decision.emit.bind(accept), CONNECT_ONE_SHOT)
		actions.add_child(button)
	text.grab_focus()
