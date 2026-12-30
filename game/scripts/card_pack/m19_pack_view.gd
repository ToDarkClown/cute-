extends "res://scripts/card_pack/card_view.gd"
## The same printed card used in the album, inside the existing flip viewport.
## Keep the original input, outer wax stamp, return coin row and reveal effects.
const Face19 = preload("res://scripts/garden_guard/m19/card_face.gd")
const Notes19 = preload("res://scripts/card_pack/m19_pack_notes.gd")
var _edition_face: Face19

func configure(card: Resource) -> void:
	super.configure(card)
	if not is_instance_valid(_front): return
	_attach_edition(card)

func _ready() -> void:
	super._ready()
	if data != null: _attach_edition(data)

func _attach_edition(card: Resource) -> void:
	for layer in _front.get_children():
		if layer != _edition_face:
			layer.hide()
	if not is_instance_valid(_edition_face):
		_edition_face = Face19.new()
		_edition_face.name = "M19PrintedCard"
		_edition_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_front.add_child(_edition_face)
		_edition_face.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_edition_face.setup(card, true, Notes19.serial(card), false, not motion_enabled)
	if _new_badge != null and _new_badge.get_child_count() > 0:
		var tag := _new_badge.get_child(0) as Label
		if tag != null:
			tag.text = "初藏 · ×1.5"

func begin_inspection() -> void:
	super.begin_inspection()
	if is_instance_valid(_edition_face): _edition_face.set_admiration(true)

func end_inspection() -> void:
	super.end_inspection()
	if is_instance_valid(_edition_face): _edition_face.set_admiration(false)

func set_live(enabled: bool) -> void:
	super.set_live(enabled)
	if is_instance_valid(_edition_face):
		_edition_face.process_mode = Node.PROCESS_MODE_INHERIT if enabled and motion_enabled else Node.PROCESS_MODE_DISABLED
