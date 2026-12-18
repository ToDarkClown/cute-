extends Node
## Keeps Godot's hover delay and tooltip ownership. Only the engine's
## non-focusable, pass-through TooltipPanel variation is styled here.

const Kit = preload("res://scripts/garden_guard/s5_ui_kit.gd")
const MAX_WIDTH := 460.0
const GAP := 8.0
const PADDING := Vector2(44, 44)
const WRAP := TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE

var _theme: Theme
var _panel_style: StyleBox
var _hosts: Dictionary = {}
var _active: Dictionary = {}
var native_host: Window

func setup(theme: Theme) -> void:
	_theme = theme
	var skin := Kit.Journal.style("panel_tooltip")
	if skin != null:
		var box := skin.duplicate() as StyleBoxTexture
		for side in Kit.Journal.SIDES:
			box.set_expand_margin(side, 0)
		box.content_margin_left = 22
		box.content_margin_right = 22
		box.content_margin_top = 14
		box.content_margin_bottom = 30
		_panel_style = box
	else:
		var fallback := Kit.paper(Kit.PAPER, Kit.BORDER, 9, 1, 4)
		fallback.content_margin_left = 10
		fallback.content_margin_right = 10
		fallback.content_margin_top = 7
		fallback.content_margin_bottom = 7
		_panel_style = fallback

func _ready() -> void:
	set_process(false)
	get_tree().node_added.connect(_on_node_added)

func watch(window: Window) -> void:
	var id := window.get_instance_id()
	if _hosts.has(id):
		return
	_hosts[id] = true
	window.focus_exited.connect(_close.bind(id))
	window.mouse_exited.connect(_close.bind(id))
	window.visibility_changed.connect(_close.bind(id))
	window.size_changed.connect(_close.bind(id))
	window.dpi_changed.connect(_close.bind(id))
	window.tree_exiting.connect(func(): _close(id); _hosts.erase(id))

func dismiss() -> void:
	for id in _active.keys():
		_close(id)

func _close(id: int) -> void:
	var current: Dictionary = _active.get(id, {})
	_active.erase(id)
	var panel: PopupPanel = current.get("panel") # May already have been retired by Godot.
	if is_instance_valid(panel) and not panel.is_queued_for_deletion():
		panel.queue_free()
	set_process(not _active.is_empty())

func _process(_delta: float) -> void:
	for id in _active.keys():
		var state: Dictionary = _active[id]
		var host: Window = state.host
		var owner: Control = state.owner
		if not is_instance_valid(owner) or not is_instance_valid(host) or not owner.is_visible_in_tree() or not host.visible or host.position != state.position or host.mode == Window.MODE_MINIMIZED:
			_close(id)

func _on_node_added(node: Node) -> void:
	var panel := node as PopupPanel
	if panel == null or panel.theme_type_variation != &"TooltipPanel" or not panel.unfocusable or not panel.mouse_passthrough:
		return
	var owner := panel.get_parent() as Control
	if owner == null:
		return
	var host := owner.get_window()
	var id := host.get_instance_id()
	if not _hosts.has(id):
		return
	if panel.get_child_count() != 1:
		return
	if host == native_host:
		panel.force_native = true
	var label := panel.get_child(0) as Label
	if label != null:
		style_label(label, owner)
	var journal := owner.has_meta(&"journal_tooltip")
	panel.transparent = true
	panel.transparent_bg = true
	panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new() if journal else _panel_style)
	_active[id] = {"panel": panel, "owner": owner, "host": host, "position": host.position}
	set_process(true)
	panel.tree_exiting.connect(func():
		if _active.has(id) and _active[id].panel == panel:
			_active.erase(id)
			set_process(not _active.is_empty()))
	panel.size_changed.connect(func(): _place.call_deferred(id))
	_place.call_deferred(id)

func style_label(label: Label, owner: Control, title: bool = false) -> void:
	var font_size := 13 + (2 if _theme.default_font_size >= 20 else 0)
	var font := _theme.default_font
	if title:
		font = Kit.font(font, .55)
	label.add_theme_color_override("font_color", Kit.INK if title else Kit.INK_SOFT)
	label.add_theme_font_override("font", font)
	label.add_theme_font_size_override("font_size", font_size)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var area := owner.get_window().get_visible_rect().size
	var limit := maxf(1.0, minf(MAX_WIDTH, area.x * .60) - PADDING.x)
	var height := maxf(1.0, area.y - PADDING.y - GAP * 2)
	var text_size := font.get_multiline_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, limit, font_size, -1, WRAP)
	if text_size.y > height:
		limit = maxf(limit, area.x - PADDING.x - GAP * 2)
		text_size = font.get_multiline_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, limit, font_size, -1, WRAP)
		if text_size.y > height and owner.has_meta(&"tooltip_summary"):
			# The caller supplies a short explanation with the existing details entry.
			label.text = str(owner.get_meta(&"tooltip_summary"))
	label.custom_minimum_size.x = ceilf(minf(limit, font.get_multiline_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x))

func content_for(owner: Control, description: String, title: String = "", icon: Texture2D = null) -> Control:
	var body := Label.new()
	body.text = description
	style_label(body, owner)
	if title.is_empty() and icon == null:
		return body
	var content := VBoxContainer.new()
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var header := HBoxContainer.new()
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(header)
	if icon != null:
		var image := TextureRect.new()
		image.texture = icon
		image.custom_minimum_size = Vector2(20, 20)
		image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		image.mouse_filter = Control.MOUSE_FILTER_IGNORE
		header.add_child(image)
	if not title.is_empty():
		var heading := Label.new()
		heading.text = title
		style_label(heading, owner, true)
		header.add_child(heading)
	content.add_child(body)
	return content

func _place(id: int) -> void:
	if not _active.has(id):
		return
	var state: Dictionary = _active[id]
	var panel: PopupPanel = state.panel
	var owner: Control = state.owner
	var host: Window = state.host
	if panel.is_queued_for_deletion() or not panel.visible or not owner.is_visible_in_tree():
		return
	var bounds := host.get_visible_rect()
	var transform := owner.get_global_transform_with_canvas()
	var gap := GAP
	if not panel.is_embedded():
		var screen := Transform2D(0.0, Vector2(host.position)) * host.get_screen_transform()
		var usable := Rect2(DisplayServer.screen_get_usable_rect(host.current_screen))
		bounds = (screen * bounds).intersection(usable) if usable.has_area() else (screen * bounds)
		transform = screen * transform
		gap *= minf(absf(screen.get_scale().x), absf(screen.get_scale().y))
	var target := transform * Rect2(Vector2.ZERO, owner.size)
	var tail := panel.find_child("JournalTooltipTail", true, false) as Control
	if tail != null:
		var above := target.position.y - panel.size.y - gap
		var center := target.get_center().x - panel.size.x * .5
		var pointed := above >= bounds.position.y and center >= bounds.position.x and center + panel.size.x <= bounds.end.x
		tail.self_modulate.a = 1.0 if pointed else 0.0
		if pointed:
			panel.position = Vector2i(Vector2(center, above).round())
			return
	panel.position = Vector2i(place(bounds, target, Vector2(panel.size), gap).round())

static func place(bounds: Rect2, target: Rect2, extent: Vector2, gap: float = GAP) -> Vector2:
	var candidates := [
		Vector2(target.end.x + gap, target.position.y),
		Vector2(target.position.x - extent.x - gap, target.position.y),
		Vector2(target.position.x, target.end.y + gap),
		Vector2(target.position.x, target.position.y - extent.y - gap),
	]
	var fallback := bounds.position
	var overlap := INF
	for candidate: Vector2 in candidates:
		var point := candidate.clamp(bounds.position, bounds.position.max(bounds.end - extent))
		var area := target.intersection(Rect2(point, extent)).get_area()
		if area < overlap:
			overlap = area
			fallback = point
		if is_zero_approx(area):
			break
	return fallback

