extends Control
## S6 Third-stage A: the miniature garden island.
##
## The scene is a painted diorama built from already registered S5 scene art.
## The land, its soil edge and the footpath are drawn as textured meshes so the
## desktop stays transparent around the island. Every bed, prop and badge is
## bound to the real camp state; nothing here fakes progress or stock.

const Bed = preload("res://scripts/garden_guard/s6_plot_bed.gd")

const CANVAS := Vector2(480, 300)
const ISLAND_CENTER := Vector2(240, 176)
const SOIL_DEPTH := 15.0
const PATH := [Vector2(90, 104), Vector2(124, 126), Vector2(150, 154), Vector2(150, 198),
	Vector2(152, 232), Vector2(172, 252), Vector2(216, 262), Vector2(268, 260),
	Vector2(314, 250), Vector2(348, 236)]
const PATH_HALF := [5.5, 6.5, 8.0, 8.5, 9.0, 9.0, 8.5, 8.0, 7.0, 6.5]
## Fixed production slots. The first bed always keeps slot 0; bought beds
## appear in the following slots, which leaves unexpanded ground as plain grass.
const PLOT_SLOTS := [Rect2(34, 132, 112, 56), Rect2(172, 132, 112, 56),
	Rect2(34, 200, 112, 56), Rect2(172, 200, 112, 56)]
const REST_MAT := Rect2(346, 202, 92, 44)
const COMPANION_FOOT := Vector2(392, 238)
const SIGN_BOARD := Rect2(18, 14, 101, 34)
const SIGN_FEET := [Vector2(38, 126), Vector2(95, 106)]
# Aliases are registered S5 scene textures. The reward identifiers remain in camp.theme.
const THEME_SCENERY := {
	"bigmouth": ["meadow", "fruit", "flower", "fence", "bucket", Color("f3c8aa"), Color("bc806a")],
	"healer": ["wetland", "tall", "round", "stump", "bucket", Color("c8cf9d"), Color("849157")],
	"longneck": ["wheat", "tall", "dark", "haystack", "crate", Color("f0d597"), Color("ae8e4b")],
	"fog": ["wetland", "old", "dark", "boulder", "stones", Color("b4c7c5"), Color("708c98")],
	"mushroom": ["meadow", "old", "dark", "stump", "branch", Color("e0c5bc"), Color("ac7693")],
	"bell": ["wheat", "round", "flower", "haystack", "bucket", Color("e8d79a"), Color("b77d39")],
	"deepseek": ["wetland", "round", "dark", "fence", "crate", Color("b5d5cb"), Color("679486")],
	"claude": ["wheat", "fruit", "flower", "barrel", "haystack", Color("eec599"), Color("b7784d")],
}
const THEME_PALETTES := {
	"bigmouth": Color("d98d86"), "healer": Color("8fae6a"), "longneck": Color("d3a54a"),
	"fog": Color("7e9aa6"), "mushroom": Color("a97a8f"), "bell": Color("c79040"),
	"deepseek": Color("e0955a"), "claude": Color("c2704a"),
}

var app: Node
var view: Control
var art: RefCounted
var built := false
var beds: Array = []
var plot_count := 1
var theme_accent := Color.TRANSPARENT
var title_label: Label
var island_points := PackedVector2Array()
var grass_mesh: ArrayMesh
var soil_mesh: ArrayMesh
var shadow_mesh: ArrayMesh
var path_mesh: ArrayMesh
var soil_polygon := PackedVector2Array()
var path_polygon := PackedVector2Array()
var decor: Array[Control] = []
var charms: Array[TextureRect] = []
var sway: Array[Dictionary] = []
var shadows: Array = []
var patches: Array = []
var butterflies: Array = []
var leaf: TextureRect
var leaf_clock := 24.0
var ambient_time := 0.0
var theme_id := "-"
var theme_settings: Array = []
var large_title := false
var sign: Control
var sign_hovered := false
var path_centers := PackedVector2Array()
var native_outline := PackedVector2Array()
var native_overlays: Array[Rect2] = []
var hit_top := PackedFloat32Array()
var hit_bottom := PackedFloat32Array()
var ambient_step := 0.0
var reduced_ambient := false
var white_texture: ImageTexture

func setup(controller: Node, owner_view: Control) -> void:
	app = controller
	view = owner_view
	art = app.art
	name = "GardenScene"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	size = CANVAS
	var pixel := Image.create(2, 2, false, Image.FORMAT_RGBA8)
	pixel.fill(Color.WHITE)
	white_texture = ImageTexture.create_from_image(pixel)
	island_points = smooth_outline(anchors(), 7)
	soil_polygon = _offset_outline(island_points, SOIL_DEPTH, .988)
	path_centers = smooth_open_path()
	var widths: Array = []
	for i in path_centers.size():
		var segment := mini(i / 5, PATH_HALF.size() - 2)
		widths.append(lerpf(PATH_HALF[segment], PATH_HALF[segment + 1], float(i - segment * 5) / 5.0))
	path_polygon = ribbon(Array(path_centers), widths)
	grass_mesh = textured_mesh(island_points, Vector2(512, 512), Color.WHITE)
	soil_mesh = textured_mesh(soil_polygon, Vector2(180, 110), Color(.86, .70, .51))
	shadow_mesh = textured_mesh(_offset_outline(island_points, 22.0, .982), Vector2.ONE, Color(.28, .20, .12, .09))
	path_mesh = textured_mesh(path_polygon, Vector2(170, 170), Color(.98, .95, .86, .94))
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	build()

func anchors() -> Array:
	return [
		Vector2(26, 166), Vector2(28, 122), Vector2(58, 94), Vector2(100, 80),
		Vector2(144, 86), Vector2(188, 70), Vector2(238, 62), Vector2(288, 66),
		Vector2(334, 60), Vector2(386, 66), Vector2(428, 78), Vector2(456, 102),
		Vector2(462, 142), Vector2(458, 184), Vector2(442, 222), Vector2(406, 250),
		Vector2(356, 264), Vector2(296, 270), Vector2(228, 272), Vector2(160, 270),
		Vector2(96, 260), Vector2(48, 238), Vector2(26, 204),
	]

static func smooth_outline(points: Array, per_segment: int = 6) -> PackedVector2Array:
	var out := PackedVector2Array()
	var count := points.size()
	for i in range(count):
		var p0: Vector2 = points[(i - 1 + count) % count]
		var p1: Vector2 = points[i]
		var p2: Vector2 = points[(i + 1) % count]
		var p3: Vector2 = points[(i + 2) % count]
		for step in range(per_segment):
			var t := float(step) / float(per_segment)
			var t2 := t * t
			var t3 := t2 * t
			out.append(.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2
				+ (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3))
	return out

func _offset_outline(points: PackedVector2Array, drop: float, squeeze: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for point in points:
		out.append(ISLAND_CENTER + (point - ISLAND_CENTER) * squeeze + Vector2(0, drop))
	return out

static func smooth_open_path() -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in PATH.size() - 1:
		var a: Vector2 = PATH[i]
		var b: Vector2 = PATH[i + 1]
		var before: Vector2 = PATH[maxi(0, i - 1)]
		var after: Vector2 = PATH[mini(PATH.size() - 1, i + 2)]
		for j in 5:
			points.append(a.cubic_interpolate(b, before, after, float(j) / 5.0))
	points.append(PATH[-1])
	return points

static func ribbon(centers: Array, halves: Array) -> PackedVector2Array:
	var left := PackedVector2Array()
	var right := PackedVector2Array()
	for i in range(centers.size()):
		var previous: Vector2 = centers[maxi(0, i - 1)]
		var next: Vector2 = centers[mini(centers.size() - 1, i + 1)]
		var direction := (next - previous).normalized()
		var normal := Vector2(-direction.y, direction.x)
		left.append(centers[i] + normal * halves[i])
		right.append(centers[i] - normal * halves[i])
	var polygon := PackedVector2Array()
	polygon.append_array(left)
	# Rounded caps keep the road from ending in a straight blade.
	for i in range(1, 5):
		var angle := PI * float(i) / 5.0
		var tip: Vector2 = centers[-1] + (left[-1] - centers[-1]) * cos(angle) + (centers[-1] - centers[-2]).normalized() * halves[-1] * sin(angle)
		polygon.append(tip)
	for i in range(right.size() - 1, -1, -1):
		polygon.append(right[i])
	for i in range(1, 5):
		var angle := PI * float(i) / 5.0
		var tail: Vector2 = centers[0] + (right[0] - centers[0]) * cos(angle) - (centers[1] - centers[0]).normalized() * halves[0] * sin(angle)
		polygon.append(tail)
	return polygon

static func textured_mesh(polygon: PackedVector2Array, uv_scale: Vector2, tint: Color, swap_uv: bool = false) -> ArrayMesh:
	var indices := Geometry2D.triangulate_polygon(polygon)
	if indices.is_empty():
		return null
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(indices.size()):
		var point: Vector2 = polygon[indices[i]]
		tool.set_color(tint)
		var uv := Vector2(point.x / maxf(1.0, uv_scale.x), point.y / maxf(1.0, uv_scale.y))
		tool.set_uv(Vector2(uv.y, uv.x) if swap_uv else uv)
		tool.add_vertex(Vector3(point.x, point.y, 0))
	return tool.commit()

func theme_accent_for(alias: String) -> Color:
	if alias.is_empty():
		return Color.TRANSPARENT
	var key := alias.get_basename().get_file().trim_prefix("island_").trim_prefix("s5_theme_").trim_prefix("s4_theme_")
	return THEME_PALETTES.get(key, Color.TRANSPARENT)

# ------------------------------------------------------------------- build

func build() -> void:
	if built:
		return
	built = true
	sign = build_sign()
	add_child(sign)
	build_beds()
	build_ambient()

func build_sign() -> Control:
	var holder := Control.new()
	holder.name = "Sign"
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.size = CANVAS
	holder.draw.connect(draw_sign.bind(holder))
	title_label = Label.new()
	title_label.name = "GardenTitle"
	title_label.text = "萝卜小院"
	title_label.position = SIGN_BOARD.position + Vector2(17, 4)
	title_label.size = Vector2(72, 25)
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title_label.add_theme_font_size_override("font_size", 17)
	title_label.add_theme_color_override("font_color", Color("4a3221"))
	title_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(title_label)
	# Three wish charms hang from the sign, in their real slot order.
	for i in range(3):
		var charm := TextureRect.new()
		charm.name = "Charm" + ["A", "B", "C"][i]
		charm.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		charm.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		charm.size = Vector2(19, 21)
		charm.position = Vector2(24 + i * 29, SIGN_BOARD.end.y + 2)
		charm.pivot_offset = Vector2(9, 0)
		charm.mouse_filter = Control.MOUSE_FILTER_IGNORE
		charm.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		charm.visible = false
		holder.add_child(charm)
		charms.append(charm)
	return holder

func set_sign_hovered(hovered: bool) -> void:
	sign_hovered = hovered
	sign.queue_redraw()

func draw_sign(holder: Control) -> void:
	for foot: Vector2 in SIGN_FEET:
		holder.draw_set_transform(foot + Vector2(1, 0), 0.0, Vector2(1, .37))
		holder.draw_circle(Vector2.ZERO, 8, Color("53472b", .26), true, -1.0, true)
		holder.draw_circle(Vector2(-1, 0), 4.8, Color("675634", .56), true, -1.0, true)
		holder.draw_set_transform(Vector2.ZERO)
		var top := SIGN_BOARD.end.y - 4
		holder.draw_rect(Rect2(foot.x - 2.5, top, 5, foot.y - top), Color("8a6440"))
		holder.draw_line(Vector2(foot.x + 1.2, top), foot + Vector2(1.2, -2), Color("a9805a"), 1.1, true)
		holder.draw_polyline(PackedVector2Array([foot + Vector2(-4, -3), foot + Vector2(-2, 0),
			foot + Vector2(1, -.5), foot + Vector2(4, -2)]), Color("657747"), 1.4, true)

	var board := PackedVector2Array([
		SIGN_BOARD.position + Vector2(1, 0), Vector2(SIGN_BOARD.end.x - 2, SIGN_BOARD.position.y + 1),
		SIGN_BOARD.end + Vector2(-1, -2), Vector2(SIGN_BOARD.position.x + 2, SIGN_BOARD.end.y - 1),
	])
	var wood: Color = theme_settings[6] if not theme_settings.is_empty() else Color("c08f5f")
	holder.draw_colored_polygon(board, wood.lightened(.13) if sign_hovered else wood)
	holder.draw_colored_polygon(PackedVector2Array([board[0] + Vector2(4, 4), board[1] + Vector2(-4, 5),
		board[2] + Vector2(-5, -5), board[3] + Vector2(5, -4)]), Color("d3a373", .40))
	board.append(board[0])
	holder.draw_polyline(board, Color("6b4a31"), 1.8, true)
	holder.draw_circle(SIGN_BOARD.position + Vector2(6, 7), 1.5, Color("6b4a31"), true, -1.0, true)
	holder.draw_texture_rect(art.texture("sprout_icon"), Rect2(SIGN_BOARD.position + Vector2(4, 11), Vector2(13, 13)), false)

	var grip := Vector2(SIGN_BOARD.end.x - 7, SIGN_BOARD.get_center().y)
	holder.draw_line(grip + Vector2(0, -5), grip + Vector2(0, 5), Color("795638", .64), 8, true)
	for row in [-4, 0, 4]:
		for column in [-1.6, 1.6]:
			holder.draw_circle(grip + Vector2(column, row), 1, Color("f3d4a8"), true, -1.0, true)

func prop(alias: String, foot: Vector2, width: float, layer: int, flip: bool = false, tint: Color = Color.WHITE) -> TextureRect:
	var texture: Texture2D = art.texture(alias)
	var node := TextureRect.new()
	node.texture = texture
	node.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	node.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	node.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var aspect := 1.0
	if texture != null and texture.get_width() > 0:
		aspect = float(texture.get_height()) / float(texture.get_width())
	node.size = Vector2(width, width * aspect)
	node.position = foot - Vector2(width * .5, node.size.y)
	node.pivot_offset = Vector2(width * .5, node.size.y)
	node.z_index = layer
	node.modulate = tint
	if flip:
		node.flip_h = true
	node.name = "Prop_" + alias
	add_child(node)
	decor.append(node)
	# Every prop gets a tight contact shadow, so nothing reads as floating.
	shadows.append({"at": foot, "width": width, "alpha": .10 if width > 80.0 else .16})
	return node

func swaying(node: Control, amplitude: float, speed: float, phase: float) -> void:
	node.set_meta("sway_base", node.rotation)
	sway.append({"node": node, "amp": amplitude, "speed": speed, "phase": phase})

func build_decor() -> void:
	var scenery: Array = theme_settings if not theme_settings.is_empty() else ["meadow", "fruit", "flower", "fence", "barrel", Color.WHITE, Color("c08f5f")]
	var tree := prop("s5_scene_tree_" + scenery[1], Vector2(358, 135), 103 if scenery[1] == "tall" else 112, 3)
	tree.pivot_offset = Vector2(tree.size.x * .5, tree.size.y)
	swaying(tree, .010, .5, .4)
	prop("s5_scene_bush_round", Vector2(22, 256), 52, 4)
	prop("s5_scene_bush_" + scenery[2], Vector2(318, 258), 46, 4)
	prop("s5_scene_fern", Vector2(338, 270), 40, 4, true)
	prop("s5_scene_prop_" + scenery[3], Vector2(414, 190), 58, 2)
	prop("s5_scene_prop_stones", Vector2(106, 98), 30, 4)
	prop("s5_scene_prop_stones", Vector2(330, 232), 24, 4, true)
	prop("s5_scene_prop_" + scenery[4], Vector2(300, 150), 34, 5)
	prop("s5_scene_prop_bucket", Vector2(36, 186), 26, 5)
	prop("s5_scene_flower_patch", Vector2(250, 268), 38, 5)
	prop("s5_scene_flower_patch", Vector2(74, 266), 32, 5, true)
	# The rest mat is part of the scene, not a card; the companion stands on it.
	var mat := prop("s5_pet_cushion", REST_MAT.end - Vector2(REST_MAT.size.x * .5, 4), REST_MAT.size.x, 2, false, scenery[5])
	mat.position = REST_MAT.position
	mat.size = REST_MAT.size
	mat.pivot_offset = REST_MAT.size * .5
	# Grass tufts along the shore; some of them breathe with the wind.
	var spots := [[62, 268, 26.0], [126, 272, 24.0], [196, 274, 22.0], [246, 270, 26.0],
		[288, 262, 24.0], [396, 268, 22.0], [438, 252, 22.0], [30, 130, 20.0],
		[104, 86, 18.0], [158, 82, 16.0], [214, 70, 15.0], [268, 70, 16.0],
		[318, 66, 14.0], [368, 68, 16.0], [416, 80, 15.0]]
	var k := 0
	for spot in spots:
		var tuft := prop("s5_scene_grass_tuft", Vector2(spot[0], spot[1]), float(spot[2]), 6)
		if k % 2 == 0:
			swaying(tuft, .035, 1.1, float(k) * 1.3)
		k += 1
	# Soft texture patches break the flat meadow into lived-in ground.
	patches = [[Vector2(120, 150), "s5_scene_patch_grass", .52, .22, .0],
		[Vector2(250, 200), "s5_scene_patch_moss", .44, .20, 1.4],
		[Vector2(96, 232), "s5_scene_patch_grass", .40, .18, 2.2],
		[Vector2(300, 118), "s5_scene_patch_moss", .34, .16, .8]]

func build_beds() -> void:
	for index in range(PLOT_SLOTS.size()):
		var bed: Button = Bed.new()
		bed.setup(app, self, index)
		bed.position = PLOT_SLOTS[index].position
		bed.size = PLOT_SLOTS[index].size
		bed.z_index = 7
		bed.action_requested.connect(func(at: int) -> void: view.request_bed_action(at))
		bed.detail_requested.connect(func(at: int) -> void: view.open_bed_detail(at))
		add_child(bed)
		beds.append(bed)

func build_ambient() -> void:
	for i in range(2):
		var fly := Control.new()
		fly.name = "Butterfly%d" % i
		fly.size = Vector2(14, 14)
		fly.z_index = 9
		fly.mouse_filter = Control.MOUSE_FILTER_IGNORE
		fly.pivot_offset = Vector2(7, 7)
		fly.draw.connect(paint_butterfly.bind(fly, i))
		add_child(fly)
		butterflies.append({"node": fly, "phase": float(i) * 2.1, "speed": .16 + .05 * float(i)})
	leaf = TextureRect.new()
	leaf.name = "FallingLeaf"
	leaf.texture = art.texture("crop_leafy")
	leaf.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	leaf.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	leaf.size = Vector2(12, 12)
	leaf.pivot_offset = Vector2(6, 6)
	leaf.mouse_filter = Control.MOUSE_FILTER_IGNORE
	leaf.z_index = 10
	leaf.visible = false
	leaf.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	add_child(leaf)

# ------------------------------------------------------------------ update

func refresh() -> void:
	if not built:
		return
	var camp: Dictionary = app.model.state.camp
	var current_theme := String(camp.theme)
	if current_theme != theme_id:
		theme_id = current_theme
		theme_accent = theme_accent_for(current_theme)
		theme_settings = THEME_SCENERY.get(current_theme.get_file().trim_prefix("s4_theme_").trim_prefix("s5_theme_"), [])
		for node in decor:
			remove_child(node)
			node.queue_free()
		decor.clear()
		sway.clear()
		shadows.clear()
		build_decor()
		sign.queue_redraw()
		title_label.add_theme_color_override("font_color", Color("342619"))
		native_outline = PackedVector2Array()
		queue_redraw()
	plot_count = 1 + app.model.camp_goals.production_plots().size()
	for bed in beds:
		bed.refresh()
	if large_title != app.model.state.settings.large_text:
		large_title = app.model.state.settings.large_text
		title_label.add_theme_font_size_override("font_size", 18 if large_title else 16)
	if charms.size() == 3:
		for i in range(3):
			var alias := String(camp.decor_slots.get(["A", "B", "C"][i], ""))
			var charm := charms[i]
			if alias != charm.get_meta("alias", "-"):
				charm.set_meta("alias", alias)
				charm.texture = art.texture(alias) if not alias.is_empty() else null
				charm.visible = not alias.is_empty()

func bed_at(point: Vector2) -> int:
	for bed in beds:
		if bed.visible and bed.get_global_rect().has_point(point):
			return bed.index
	return -1

func bed_center(index: int) -> Vector2:
	if index < 0 or index >= PLOT_SLOTS.size():
		return COMPANION_FOOT
	return PLOT_SLOTS[index].get_center()

func play_expand(index: int) -> void:
	if index >= 0 and index < beds.size():
		beds[index].play_expand()

func play_water(index: int) -> void:
	if index >= 0 and index < beds.size():
		beds[index].play_water()

func play_pop(index: int) -> void:
	if index >= 0 and index < beds.size():
		beds[index].play_pop()

func _process(dt: float) -> void:
	if app == null or not visible:
		return
	ambient_step += dt
	if ambient_step < 1.0 / 18.0:
		return
	dt = ambient_step
	ambient_step = 0.0
	ambient_time += dt
	var reduced: bool = app.model.state.settings.reduced_motion
	if not reduced and not app.modal_open:
		for item in sway:
			var node: Control = item.node
			if is_instance_valid(node):
				node.rotation = float(node.get_meta("sway_base", 0.0)) + sin(ambient_time * item.speed + item.phase) * item.amp
		for fly in butterflies:
			var node: Control = fly.node
			var t: float = ambient_time * fly.speed + fly.phase
			node.position = Vector2(186 + 104 * sin(t * .9), 118 + 24 * sin(t * 1.7)) - node.size * .5
			node.scale = Vector2(1.0, .7 + .5 * absf(sin(t * 5.2)))
		if leaf_clock > 0.0:
			leaf_clock -= dt
			if leaf_clock <= 0.0:
				start_leaf_fall()
		if leaf != null and leaf.visible:
			advance_leaf(dt)
	elif not reduced_ambient:
		for i in butterflies.size():
			var fly: Control = butterflies[i].node
			fly.position = Vector2(242 + 48 * i, 116 - 10 * i) - fly.size * .5
			fly.scale = Vector2.ONE
		for item in sway:
			item.node.rotation = item.node.get_meta("sway_base", 0.0)
		leaf.hide()
	reduced_ambient = reduced or app.modal_open

func start_leaf_fall() -> void:
	leaf.visible = true
	leaf.modulate.a = 1.0
	leaf.position = Vector2(330, 86)
	leaf.set_meta("fall", 0.0)
	leaf_clock = 26.0 + randf() * 12.0

func advance_leaf(dt: float) -> void:
	var fall: float = float(leaf.get_meta("fall", 0.0)) + dt
	leaf.set_meta("fall", fall)
	leaf.position = Vector2(330 - fall * 13.0 + sin(fall * 1.8) * 14.0, 86 + fall * 22.0)
	leaf.rotation = sin(fall * 2.1) * .8
	if fall > 7.6 or leaf.position.y > 276.0:
		leaf.visible = false

func paint_butterfly(canvas: Control, index: int) -> void:
	var tint := Color("f6e3ab") if index == 0 else Color("e7c3cf")
	var wing := canvas.size * .5
	for side in [-1.0, 1.0]:
		var fore := PackedVector2Array()
		var hind := PackedVector2Array()
		for point: Vector2 in [Vector2(0, 1), Vector2(2, -4), Vector2(6, -6), Vector2(7, -4), Vector2(6, -1), Vector2(3, 1)]:
			fore.append(wing + Vector2(point.x * side, point.y))
		for point: Vector2 in [Vector2(0, 0), Vector2(5, -1), Vector2(5, 2), Vector2(3, 4), Vector2(1, 3)]:
			hind.append(wing + Vector2(point.x * side, point.y))
		canvas.draw_colored_polygon(hind, tint.darkened(.17))
		canvas.draw_colored_polygon(fore, tint)
		canvas.draw_line(wing + Vector2(side, 0), wing + Vector2(5 * side, -4), tint.darkened(.25), .65, true)
	canvas.draw_line(wing + Vector2(0, -3), wing + Vector2(0, 3), Color("6b5038"), 1.1, true)

# -------------------------------------------------------------------- draw

func _draw() -> void:
	if art == null:
		return
	draw_mesh(shadow_mesh, white_texture)
	draw_mesh(soil_mesh, art.texture("s5_scene_dirt"))
	draw_mesh(grass_mesh, art.texture("s5_scene_base_" + (theme_settings[0] if not theme_settings.is_empty() else "meadow")))
	# Contact shadows sit above the painted soil and below the prop layers.
	for shadow in shadows:
		draw_set_transform(shadow.at + Vector2(0, -1), 0.0, Vector2(1.0, .22))
		draw_circle(Vector2.ZERO, float(shadow.width) * .38, Color(.30, .21, .12, float(shadow.alpha)), true, -1.0, true)
	draw_set_transform(Vector2.ZERO)
	for patch in patches:
		var texture: Texture2D = art.texture(patch[1])
		if texture == null:
			continue
		var extent := Vector2(420, 300) * float(patch[2])
		draw_set_transform(patch[0], float(patch[4]), Vector2(1.0, .82))
		draw_texture_rect(texture, Rect2(-extent.x * .5, -extent.y * .5, extent.x, extent.y), false, Color(1, 1, 1, float(patch[3])))
	draw_set_transform(Vector2.ZERO)
	# The path tucks under the beds; its shoulder keeps it painted into the grass.
	draw_polyline(path_centers, Color(.35, .27, .15, .13), 20.0, true)
	draw_mesh(path_mesh, art.texture("s5_scene_dirt"))
	_draw_path_stones()
	draw_polyline(island_points, Color("6b4b31", .34), 1.5, true)
	# A warm rim on the crest separates the grass from the desktop behind it.
	var crest := PackedVector2Array()
	for point in island_points:
		if point.y < ISLAND_CENTER.y - 6.0:
			crest.append(point)
	if crest.size() > 2:
		draw_polyline(crest, Color(1.0, .97, .86, .30), 2.2, true)
	if theme_accent.a > 0.0:
		var base := SIGN_BOARD.end + Vector2(-12, -2)
		draw_colored_polygon(PackedVector2Array([base, base + Vector2(0, 18), base + Vector2(-15, 9)]), theme_accent)
		draw_circle(base + Vector2(0, 2), 2.1, Color("6b4a31"), true, -1.0, true)

func _draw_path_stones() -> void:
	var stones: Texture2D = art.texture("s5_scene_prop_stones")
	if stones == null:
		return
	var pebbles := [[146, 132, 8.0, .3], [163, 190, 7.5, 1.4], [174, 248, 8.5, 2.4],
		[230, 254, 7.5, .9], [296, 244, 8.0, 2.0], [340, 226, 8.0, .2]]
	for pebble in pebbles:
		draw_set_transform(Vector2(pebble[0], pebble[1]), pebble[3], Vector2(1.0, .62))
		draw_texture_rect(stones, Rect2(-pebble[2] * .5, -pebble[2] * .5, pebble[2], pebble[2]), false, Color(1, 1, 1, .80))
	draw_set_transform(Vector2.ZERO)

func composer_state() -> Dictionary:
	return {"plots": plot_count, "accent": theme_accent}

func input_polygon() -> PackedVector2Array:
	var overlay: Array[Rect2] = []
	for control: Control in [view.production_button, view.visitor_chip, view.garden_quick_bar]:
		if is_instance_valid(control) and control.visible:
			overlay.append(control.get_rect().grow(4))
	if app.toast_back.is_visible_in_tree() and app.toast_back.get_viewport() == app.companion_window:
		overlay.append(app.toast_back.get_rect().grow(4))
	# Callers scale the result into window pixels in place. Packed arrays share
	# their buffer, so hand out a copy: returning the cache itself let the
	# companion view multiply the stored outline again on every frame.
	if not native_outline.is_empty() and overlay == native_overlays:
		return native_outline.duplicate()
	native_overlays = overlay

	native_outline = outline_with_overlays(overlay)
	return native_outline.duplicate()

func prepare_hit_outline() -> void:
	if island_points.is_empty():
		island_points = smooth_outline(anchors(), 7)
	var points := island_points.duplicate()
	points.append_array(_offset_outline(island_points, 24.0, .982))
	points.append_array(PackedVector2Array([
		Vector2(0, 231), Vector2(0, 258), Vector2(24, 271),
		Vector2(449, 269), Vector2(475, 238), Vector2(475, 148),
	]))
	var hull := Geometry2D.convex_hull(points)
	# Cache the top and bottom intersections of each logical-pixel column.
	# The native window region is a single simple polygon in canvas units.
	hit_top.resize(476)
	hit_bottom.resize(476)
	for x in hit_top.size():
		var top := CANVAS.y
		var bottom := 0.0
		for i in range(hull.size() - 1):
			var a := hull[i]
			var b := hull[i + 1]
			if x < minf(a.x, b.x) or x > maxf(a.x, b.x):
				continue
			if is_equal_approx(a.x, b.x):
				top = minf(top, minf(a.y, b.y))
				bottom = maxf(bottom, maxf(a.y, b.y))
			else:
				var y := lerpf(a.y, b.y, (x - a.x) / (b.x - a.x))
				top = minf(top, y)
				bottom = maxf(bottom, y)
		hit_top[x] = top
		hit_bottom[x] = bottom

func outline_with_overlays(overlays: Array[Rect2]) -> PackedVector2Array:
	if hit_top.is_empty():
		prepare_hit_outline()
	var regions: Array[Rect2] = [
		SIGN_BOARD.grow(4),
		Rect2(22, SIGN_BOARD.end.y - 2, 84, 26), # Hanging charms.
		Rect2(35, SIGN_BOARD.end.y - 6, 10, 70), # Left wooden post.
		Rect2(90, SIGN_BOARD.end.y - 6, 10, 60), # Right wooden post.
		Rect2(304, 21, 109, 116), # Tree canopy and trunk.
		Rect2(399, 4, 76, 43), # Mode tab and management button.
	]
	regions.append_array(overlays)
	var polygon := PackedVector2Array()
	for x in hit_top.size():
		var y := hit_top[x]
		for rect in regions:
			if x >= rect.position.x and x <= rect.end.x:
				y = minf(y, rect.position.y)
		append_outline_point(polygon, Vector2(x, clampf(y, 0.0, CANVAS.y)))
	for x in range(hit_bottom.size() - 1, -1, -1):
		append_outline_point(polygon, Vector2(x, clampf(hit_bottom[x], 0.0, CANVAS.y)))
	return polygon

static func append_outline_point(polygon: PackedVector2Array, point: Vector2) -> void:
	if polygon.size() >= 2:
		var previous := polygon[-1] - polygon[-2]
		var next := point - polygon[-1]
		if absf(previous.cross(next)) < .01 and previous.dot(next) > 0:
			polygon[-1] = point
			return
	polygon.append(point)
