extends Button
## One real production bed inside the miniature garden. The bed keeps the
## existing planting rules: index 0 is the original field, later indexes are
## purchased plots with their own crop, water flag and caretaker switch.
## All art comes from already registered textures; nothing here invents
## progress, stock or rewards.

signal action_requested(index: int)
signal detail_requested(index: int)

const Journal = preload("res://scripts/garden_guard/s8_journal_ui.gd")
const AbstractSkins18 = preload("res://scripts/garden_guard/m18_abstract_skins.gd")
const ShaderFinishes18 = preload("res://scripts/garden_guard/m18_shader_finishes.gd")
const GROW_FIRST := 1.0 / 3.0
const SPARKLE_HZ := 6.0

var scene: Control
var app: Node
var index := 0
var art: Control
var neon_bed_view: TextureRect
var crop_view: TextureRect
var crop_id := ""
var stage := -1
var ripe := false
var progress := 0.0
var hover := false
var sway_phase := 0.0
var born := 1.0
var water_time := 0.0
var born_time := 0.0
var pop := 0.0
var sparkle := 0.0
var sparkle_clock := 0.0
var reduced := false
var auto_care := false
var detail := ""
var title := ""
var last_look: Array = []
var field_texture: Texture2D

func setup(controller: Node, owner_view: Control, bed_index: int) -> void:
	app = controller
	scene = owner_view
	index = bed_index
	sway_phase = float(index) * 1.7 + .4
	name = "PlotBed%d" % index
	flat = true
	focus_mode = Control.FOCUS_NONE
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	action_mode = BaseButton.ACTION_MODE_BUTTON_RELEASE
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	art = Control.new()
	art.name = "BedArt"
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.pivot_offset = size * .5
	art.draw.connect(paint.bind(art))
	add_child(art)
	neon_bed_view = TextureRect.new()
	neon_bed_view.name = "NeonBedArt"
	neon_bed_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	neon_bed_view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	neon_bed_view.stretch_mode = TextureRect.STRETCH_SCALE
	neon_bed_view.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	neon_bed_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	neon_bed_view.hide()
	art.add_child(neon_bed_view)
	crop_view = TextureRect.new()
	crop_view.name = "Crop"
	crop_view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	crop_view.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	crop_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	crop_view.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	crop_view.hide()
	crop_view.pivot_offset = Vector2(19, 40)
	add_child(crop_view)
	mouse_entered.connect(func() -> void:
		hover = true
		art.queue_redraw())
	mouse_exited.connect(func() -> void:
		hover = false
		art.queue_redraw())
	pressed.connect(func() -> void: action_requested.emit(index))
	gui_input.connect(input)
	resized.connect(func() -> void:
		art.pivot_offset = size * .5
		place_crop())

func input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
		detail_requested.emit(index)
		accept_event()

func crop_extent() -> Vector2:
	# Each growth stage uses a different source size, so the on-bed footprint is
	# normalised here instead of stretching a 24 px UI icon across the bed.
	match stage:
		0: return Vector2(28, 28) * (1.0 + .12 * progress)
		1: return Vector2(40, 40) * (1.0 + .04 * progress)
		_: return Vector2(46, 52)

func place_crop() -> void:
	if crop_view == null:
		return
	var extent := crop_extent()
	crop_view.size = extent
	crop_view.pivot_offset = Vector2(extent.x * .5, extent.y)
	crop_view.position = Vector2((size.x - extent.x) * .5, size.y * .66 - extent.y)

func refresh() -> void:
	if app == null:
		return
	reduced = app.model.state.settings.reduced_motion
	var camp: Dictionary = app.model.state.camp
	var remaining := 0.0
	var total := 1.0
	var watered := false
	auto_care = false
	if index == 0:
		crop_id = String(camp.crop_id) if camp.crop else ""
		remaining = float(camp.remaining)
		watered = bool(camp.watered)
		total = maxf(1.0, float(app.model.crop(crop_id).desktop_seconds)) if not crop_id.is_empty() else 1.0
		title = "第一块田"
	else:
		var plots: Array = app.model.camp_goals.production_plots()
		if index - 1 >= plots.size():
			visible = false
			return
		var plot: Dictionary = plots[index - 1]
		crop_id = String(plot.crop_id)
		remaining = float(plot.remaining)
		watered = bool(plot.watered)
		auto_care = bool(plot.auto)
		total = maxf(1.0, float(app.model.crop(crop_id).desktop_seconds)) if not crop_id.is_empty() else 1.0
		title = "第 %d 块田" % (index + 1)
	visible = true
	ripe = not crop_id.is_empty() and remaining <= 0.0
	progress = 0.0 if crop_id.is_empty() else (1.0 if remaining <= 0.0 else clampf(1.0 - remaining / total, 0.0, 1.0))
	var next_stage := 2 if ripe else 1 if progress >= GROW_FIRST else 0
	var next_texture: Texture2D = null
	if not crop_id.is_empty():
		# The full crop is the ripe stage; the painted middle stage doubles as a
		# young shoot, drawn smaller. The 24 px UI sprout icon read as a pink bow
		# on a 112 px bed, so it stays in menus only.
		var alias := "crop_" + crop_id if ripe else "s5_growth_" + crop_id
		next_texture = app.art.texture(alias)
		# The seed pouch only appears while the bed is empty.
	if crop_view.texture != next_texture:
		crop_view.texture = next_texture
		crop_view.visible = next_texture != null
	if next_stage != stage:
		stage = next_stage
		pop = .28
	if not ripe:
		sparkle = 0.0
	var caption := hint(remaining, watered)
	if tooltip_text != caption:
		tooltip_text = caption
		accessibility_name = caption
	var texture := bed_texture()
	var plot_skin := String(app.cosmetic_visuals.scene_equipped(app.model.state.profile, "scene_plot"))
	var use_neon := plot_skin == "m18_plot_neon" and AbstractSkins18.tube_revision() and texture != null
	if is_instance_valid(neon_bed_view):
		neon_bed_view.visible = use_neon
		if use_neon:
			neon_bed_view.texture = texture
			neon_bed_view.material = ShaderFinishes18.neon_material("default", 1.0, reduced, 1.0, true)
		else:
			neon_bed_view.material = null
	var look := [crop_id, stage, auto_care, reduced, texture, use_neon]
	if look != last_look:
		last_look = look
		field_texture = texture
		place_crop()
		art.queue_redraw()

func bed_texture() -> Texture2D:
	# Exposed so checks can confirm the equipped field art without a node per bed.
	return app.cosmetic_visuals.garden_scene_image(app.model.state.profile, "scene_plot")

func hint(remaining: float, watered: bool) -> String:
	if crop_id.is_empty():
		return "%s · 空田\n左键播种 · 右键田地详情" % title
	var crop: String = String(app.model.crop_name(crop_id))
	if ripe:
		return "%s · %s 已成熟\n左键收获 · 右键田地详情" % [title, crop]
	var seconds := ceili(remaining)
	var clock := "%d:%02d" % [seconds / 60, seconds % 60]
	var care := " · 托管中" if auto_care else ""
	if watered:
		return "%s · %s 生长中 %s · 已浇水%s\n右键田地详情" % [title, crop, clock, care]
	return "%s · %s 生长中 %s%s\n左键浇水（缩短 15 秒） · 右键田地详情" % [title, crop, clock, care]

func play_water() -> void:
	water_time = .25 if reduced else .62
	art.queue_redraw()

func play_expand() -> void:
	born = .0
	born_time = .0
	art.scale = Vector2(.72, .72)
	art.modulate.a = 0.0

func play_pop() -> void:
	pop = .34

func _process(dt: float) -> void:
	if app == null or not visible:
		return
	if born < 1.0:
		born = minf(1.0, born + dt / .42)
		born_time += dt
		var eased := ease(born, .42)
		art.scale = Vector2.ONE * lerpf(.72, 1.0, eased)
		art.modulate.a = minf(1.0, born * 2.4)
		if born >= 1.0:
			art.scale = Vector2.ONE
			art.modulate.a = 1.0
		art.queue_redraw()
	if water_time > 0.0:
		water_time = maxf(0.0, water_time - dt)
		art.queue_redraw()
	if pop > 0.0:
		pop = maxf(0.0, pop - dt)
		var lift := sin(PI * (1.0 - pop / .34)) * 4.0
		crop_view.position.y = size.y * .66 - crop_view.size.y - lift
	if crop_view.visible and not reduced and not app.modal_open:
		var sway := 1.6 if ripe else 1.0
		crop_view.rotation = sin(app.model.state.camp.life_elapsed * 1.15 + sway_phase) * .022 * sway
	else:
		crop_view.rotation = 0.0
	if ripe and not reduced:
		sparkle_clock += dt
		if sparkle_clock >= 1.0 / SPARKLE_HZ:
			sparkle_clock = 0.0
			sparkle = fmod(sparkle + 1.0 / SPARKLE_HZ, 2.6)
			art.queue_redraw()

func paint(canvas: Control) -> void:
	var extent := canvas.size
	if extent.x <= 0.0:
		return
	var center := Vector2(extent.x * .5, extent.y * .5)
	canvas.draw_set_transform(Vector2(center.x, extent.y * .83), -.04, Vector2(1.0, .17))
	canvas.draw_circle(Vector2.ZERO, extent.x * .48, Color(.27, .25, .12, .17), true, -1.0, true)
	canvas.draw_circle(Vector2.ZERO, extent.x * .40, Color(.26, .20, .12, .23), true, -1.0, true)
	canvas.draw_set_transform(Vector2.ZERO)
	var using_default: bool = app == null or app.cosmetic_visuals.scene_equipped(app.model.state.profile, "scene_plot").is_empty()
	var v2_bed: Texture2D = Journal.texture("scene/garden/plot_bed")
	var base_tex: Texture2D = field_texture
	if base_tex == null and using_default:
		base_tex = v2_bed
	if is_instance_valid(neon_bed_view) and neon_bed_view.visible:
		pass
	elif base_tex != null:
		canvas.draw_texture_rect(base_tex, Rect2(Vector2.ZERO, extent), false)
	else:
		canvas.draw_rect(Rect2(Vector2(4, extent.y * .28), Vector2(extent.x - 8, extent.y * .62)), Color("9a7550"))
	if ripe:
		var ripe_glow := Journal.texture("scene/garden/plot_ripe_glow")
		if ripe_glow != null:
			canvas.draw_texture_rect(ripe_glow, Rect2(Vector2.ZERO, extent), false)
	if hover:
		var hover_rim := Journal.texture("scene/garden/plot_hover")
		if hover_rim != null:
			canvas.draw_texture_rect(hover_rim, Rect2(Vector2.ZERO, extent), false)
		else:
			canvas.draw_set_transform(center + Vector2(0, -1), 0.0, Vector2(1.0, .58))
			canvas.draw_circle(Vector2.ZERO, extent.x * .55, Color("f7e3a8", .26), true, -1.0, true)
			canvas.draw_set_transform(Vector2.ZERO)
	if crop_id.is_empty() and not (using_default and v2_bed != null):
		paint_furrows(canvas, extent)
	if hover and crop_id.is_empty():
		var mark := center + Vector2(0, -2)
		canvas.draw_circle(mark, 7.0, Color("fff4d2", .74), true, -1.0, true)
		var ink := Color("7a5a3c")
		canvas.draw_line(mark - Vector2(3, 0), mark + Vector2(3, 0), ink, 1.4, true)
		canvas.draw_line(mark - Vector2(0, 3), mark + Vector2(0, 3), ink, 1.4, true)
	if ripe:
		paint_sparkles(canvas, extent)
	if water_time > 0.0 and not reduced:
		paint_droplets(canvas, extent)
	if born < 1.0:
		paint_dust(canvas, extent, center)
	if auto_care:
		paint_auto_mark(canvas, extent)

func paint_furrows(canvas: Control, extent: Vector2) -> void:
	var ink := Color("6f5136", .30)
	for row in range(3):
		var y := extent.y * (.42 + row * .12)
		canvas.draw_line(Vector2(extent.x * .26, y), Vector2(extent.x * .74, y - 1.4), ink, 1.2, true)

func paint_sparkles(canvas: Control, extent: Vector2) -> void:
	var fade := .65 if reduced else .62 + .20 * sin(sparkle * TAU / 2.6)
	for entry in [[Vector2(extent.x * .34, extent.y * .18), 3.4], [Vector2(extent.x * .68, extent.y * .3), 2.4]]:
		var at: Vector2 = entry[0]
		var radius: float = entry[1] * (0.8 + .2 * fade)
		var color := Color("ffe9a8", fade)
		canvas.draw_colored_polygon(PackedVector2Array([at + Vector2(0, -radius), at + Vector2(radius * .5, 0),
			at + Vector2(0, radius), at + Vector2(-radius * .5, 0)]), color)
		canvas.draw_colored_polygon(PackedVector2Array([at + Vector2(-radius, 0), at + Vector2(0, -radius * .5),
			at + Vector2(radius, 0), at + Vector2(0, radius * .5)]), color)

func paint_droplets(canvas: Control, extent: Vector2) -> void:
	var life := 1.0 - water_time / .62
	for i in range(5):
		var drop := clampf(life - i * .07, 0.0, 1.0)
		if drop <= 0.0 or drop >= 1.0:
			continue
		var x := extent.x * (.3 + .11 * i)
		var top := extent.y * .12
		var bottom := extent.y * .44
		var at := Vector2(x, lerpf(top, bottom, drop))
		canvas.draw_circle(at, 1.7, Color("bfe0e8", .85 * sin(PI * drop)), true, -1.0, true)
		canvas.draw_circle(at + Vector2(6, 4), 1.2, Color("bfe0e8", .6 * sin(PI * drop)), true, -1.0, true)

func paint_dust(canvas: Control, extent: Vector2, center: Vector2) -> void:
	var age := 1.0 - born
	for i in range(7):
		var angle := TAU * float(i) / 7.0 + .4
		var reach := extent.x * (.18 + .34 * age)
		var at := center + Vector2(cos(angle) * reach, sin(angle) * reach * .42 + 4)
		canvas.draw_circle(at, 2.4 * (1.0 - age), Color("a67d52", .5 * (1.0 - age)), true, -1.0, true)

func paint_auto_mark(canvas: Control, extent: Vector2) -> void:
	var at := Vector2(extent.x - 12, 10)
	canvas.draw_circle(at, 6.0, Color("fff4d8", .88), true, -1.0, true)
	canvas.draw_arc(at, 6.0, 0.0, TAU, 16, Color("8b6b45"), 1.0, true)
	canvas.draw_line(at - Vector2(2, 0), at + Vector2(0, 2), Color("6f8f4f"), 1.3, true)
	canvas.draw_line(at + Vector2(0, 2), at + Vector2(3, -2), Color("6f8f4f"), 1.3, true)
