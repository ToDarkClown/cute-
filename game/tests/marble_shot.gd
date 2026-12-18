extends SceneTree
## Dev-only capture harness for the 连珠小径 cabinet.
## Run: godot --path game --script res://tests/marble_shot.gd -- --out <dir>

const Arcade = preload("res://scripts/garden_guard/s5_arcade.gd")
const Rules = preload("res://scripts/garden_guard/s5_marble.gd")
const MarbleView = preload("res://scripts/garden_guard/s5_marble_view.gd")
const MarbleAudio = preload("res://scripts/garden_guard/s5_marble_audio.gd")

var out_dir := "user://shots"
var font: Font
var view: Control
var audio: Node
var activity: Dictionary
var chrome: Control

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	for i in range(args.size()):
		if args[i] == "--out" and i + 1 < args.size():
			out_dir = args[i + 1]
	DirAccess.make_dir_recursive_absolute(out_dir)
	RenderingServer.set_default_clear_color(Color(0, 0, 0, 0))
	root.transparent_bg = true
	root.size = Vector2i(480, 400)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	root.content_scale_size = Vector2i(480, 400)
	await process_frame
	await process_frame
	font = ThemeDB.fallback_font
	audio = MarbleAudio.new()
	audio.set("muted", true)
	root.add_child(audio)
	await board_shots()
	await effect_shots()
	quit(0)

func build(seed_value: int = 11) -> void:
	if view != null:
		chrome.queue_free()
		await process_frame
	activity = Arcade.new_game("play_marble", seed_value, false)
	activity.ready_for = 0.0
	Rules.tick(activity, 6.0)
	chrome = Control.new()
	chrome.size = Vector2(480, 400)
	chrome.theme = game_theme()
	root.add_child(chrome)
	view = MarbleView.new()
	view.position = Vector2.ZERO
	view.size = Vector2(480, 400)
	chrome.add_child(view)
	view.configure(activity, font, 7)
	labels()

func labels() -> void:
	var title := Label.new()
	title.text = "连珠小径"
	title.position = Vector2(17, 5)
	title.add_theme_font_size_override("font_size", 19)
	title.add_theme_color_override("font_color", Color("493126"))
	chrome.add_child(title)
	var status := Label.new()
	status.text = "第 1 波 · 余 22 颗"
	status.position = Vector2(17, 30)
	status.add_theme_font_size_override("font_size", 12)
	status.add_theme_color_override("font_color", Color("6b5a45"))
	chrome.add_child(status)
	var score := Label.new()
	score.text = "%d 分" % activity.score
	score.position = Vector2(251, 6)
	score.size.x = 211
	score.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	score.add_theme_font_size_override("font_size", 19)
	score.add_theme_color_override("font_color", Color("493126"))
	chrome.add_child(score)
	var detail := Label.new()
	detail.text = "最高 320"
	detail.position = Vector2(251, 31)
	detail.size.x = 211
	detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	detail.add_theme_font_size_override("font_size", 12)
	detail.add_theme_color_override("font_color", Color("6b5a45"))
	chrome.add_child(detail)
	var specs := [["换珠 X", Rect2(12, MarbleView.FOOTER_Y, 92, 29)], ["发射 Enter", Rect2(111, MarbleView.FOOTER_Y, 113, 29)]]
	for spec in specs:
		var node := Button.new()
		node.text = spec[0]
		node.position = spec[1].position
		node.size = spec[1].size
		node.focus_mode = Control.FOCUS_NONE
		node.add_theme_font_size_override("font_size", 13)
		chrome.add_child(node)

func game_theme() -> Theme:
	var theme := Theme.new()
	var face: Font = load("res://assets/fonts/noto_sans_cjk_sc_regular.otf")
	theme.default_font = face
	theme.default_font_size = 18
	for type in ["Label", "Button", "CheckBox", "TooltipLabel"]:
		theme.set_color("font_color", type, Color("493126"))
		theme.set_font("font", type, face)
	theme.set_color("font_disabled_color", "Button", Color("887b6d"))
	for kind in ["normal", "hover", "pressed", "disabled", "focus"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Color("f6cb72") if kind == "normal" else Color("e6d4ae") \
			if kind in ["hover", "pressed"] else Color("e5dfd0") if kind == "disabled" else Color(0, 0, 0, 0)
		style.border_color = Color("9d7128")
		style.set_border_width_all(2)
		style.set_corner_radius_all(9)
		theme.set_stylebox(kind, "Button", style)
	return theme

func settle(frames: int) -> void:
	for i in range(frames):
		Rules.tick(activity, 1.0 / 60.0)
		view.frame(activity, 1.0 / 60.0, false, 7, audio)
	await process_frame
	await process_frame

func shot(name: String) -> void:
	var image: Image = root.get_texture().get_image()
	image.save_png(out_dir + "/" + name + ".png")

func zoom(name: String, region: Rect2i) -> void:
	var image: Image = root.get_texture().get_image()
	var crop := image.get_region(region)
	crop.resize(region.size.x * 3, region.size.y * 3, Image.INTERPOLATE_NEAREST)
	crop.save_png(out_dir + "/" + name + ".png")

func board_shots() -> void:
	await build()
	activity.aim = [318.0, 96.0]
	await settle(8)
	shot("marble_idle")
	var probe_corner: Image = root.get_texture().get_image()
	print("corner2=", probe_corner.get_pixel(2, 2), " corner0=", probe_corner.get_pixel(0, 0))
	shot("marble_board")
	var probe_px: Image = root.get_texture().get_image()
	for i in range(6):
		print("px(", i, ",", i, ")=", probe_px.get_pixel(i, i))
	zoom("marble_beads_zoom", Rect2i(110, 60, 150, 90))
	zoom("marble_launcher_zoom", Rect2i(186, 258, 152, 86))
	activity.aim = [120.0, 200.0]
	await settle(2)
	shot("marble_aim_left")

func effect_shots() -> void:
	await build(11)
	var beads: Array = activity.marble.beads
	if beads.size() > 6:
		activity.marble.beads[4].color = 0
		activity.marble.beads[3].color = 0
		activity.marble.beads[2].color = 1
		activity.marble.beads[5].color = 2
		Rules.mirror(activity)
		Rules.insert(activity, 5, 0, Vector2(240, 200))
		for i in range(9):
			Rules.tick(activity, 1.0 / 60.0)
			view.frame(activity, 1.0 / 60.0, false, 7, audio)
		await process_frame
		await process_frame
		print("effects alive=", view.effects.filter(func(e): return e.life > 0.0).size(),
			" particles=", view.particles.filter(func(p): return p.life > 0.0).size(),
			" events=", activity.events.map(func(e): return e.kind))
		shot("marble_pop")
		zoom("marble_pop_zoom", Rect2i(236, 44, 150, 84))
		for i in range(10):
			Rules.tick(activity, 1.0 / 60.0)
			view.frame(activity, 1.0 / 60.0, false, 7, audio)
		await process_frame
		await process_frame
		shot("marble_absorb")
