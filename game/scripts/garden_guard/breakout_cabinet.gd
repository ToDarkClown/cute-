extends Control

const Journal = preload("res://scripts/garden_guard/s8_journal_ui.gd")
const FIELD := Rect2(22, 69, 436, 268)

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	size = Vector2(480, 400)
	var playfield := TextureRect.new()
	playfield.name = "Playfield"
	playfield.position = FIELD.position
	playfield.size = FIELD.size
	playfield.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	playfield.stretch_mode = TextureRect.STRETCH_SCALE
	playfield.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	playfield.mouse_filter = MOUSE_FILTER_IGNORE
	playfield.texture = Journal.texture("scene/breakout/brk_playfield")
	add_child(playfield)

	var frame := TextureRect.new()
	frame.name = "CabinetFrame"
	frame.position = Vector2.ZERO
	frame.size = Vector2(480, 400)
	frame.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	frame.stretch_mode = TextureRect.STRETCH_SCALE
	frame.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	frame.mouse_filter = MOUSE_FILTER_IGNORE
	frame.texture = Journal.texture("scene/breakout/brk_frame")
	add_child(frame)
