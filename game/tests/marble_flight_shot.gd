extends SceneTree
## Dev-only capture harness for the 连珠小径 shot: aim, flight, impact, reload,
## wave entry and the pop staging. Never part of the release path.
## Run: godot --path game --script res://tests/marble_flight_shot.gd -- --out <dir> [--slow 0.25]

const Arcade = preload("res://scripts/garden_guard/s5_arcade.gd")
const Rules = preload("res://scripts/garden_guard/s5_marble.gd")
const MarbleView = preload("res://scripts/garden_guard/s5_marble_view.gd")
const MarbleAudio = preload("res://scripts/garden_guard/s5_marble_audio.gd")

var out_dir := "user://flight"
var slow := 1.0
var font: Font
var view: Control
var audio: Node
var activity: Dictionary
var chrome: Control
var frame_index := 0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	for i in range(args.size()):
		if args[i] == "--out" and i + 1 < args.size():
			out_dir = args[i + 1]
		if args[i] == "--slow" and i + 1 < args.size():
			slow = float(args[i + 1])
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
	await entry_shots()
	await flight_shots()
	await trail_shots()
	await miss_shots()
	await pop_shots()
	quit(0)

func build(seed_value: int = 7) -> void:
	if view != null:
		chrome.queue_free()
		await process_frame
	activity = Arcade.new_game("play_marble", seed_value, false)
	activity.ready_for = 0.0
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
	frame_index = 0

func labels() -> void:
	var title := Label.new()
	title.text = "连珠小径"
	title.position = Vector2(17, 5)
	title.add_theme_font_size_override("font_size", 19)
	title.add_theme_color_override("font_color", Color("493126"))
	chrome.add_child(title)
	var status := Label.new()
	status.text = "第 1 波"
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
	for kind in ["normal", "hover", "pressed", "disabled", "focus"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Color("f6cb72") if kind == "normal" else Color("e6d4ae") \
			if kind in ["hover", "pressed"] else Color("e5dfd0") if kind == "disabled" else Color(0, 0, 0, 0)
		style.border_color = Color("9d7128")
		style.set_border_width_all(2)
		style.set_corner_radius_all(9)
		theme.set_stylebox(kind, "Button", style)
	return theme

## Advance both layers by one rendered frame and save the window back buffer.
func step(dt: float, name: String = "", zoom: Rect2i = Rect2i()) -> void:
	Rules.tick(activity, dt)
	view.frame(activity, dt, false, 7, audio)
	await process_frame
	await process_frame
	if name.is_empty():
		return
	var image: Image = root.get_texture().get_image()
	if zoom.size.x > 0:
		image = image.get_region(zoom)
		image.resize(zoom.size.x * 3, zoom.size.y * 3, Image.INTERPOLATE_NEAREST)
	image.save_png(out_dir + "/" + name + ".png")

func run(frames: int, label: String, gap: int = 1, zoom: Rect2i = Rect2i()) -> void:
	var dt := (1.0 / 60.0) * slow
	var shot := 0
	for i in range(frames):
		await step(dt, "%s_%02d" % [label, shot] if (i % gap) == 0 else "", zoom)
		if (i % gap) == 0:
			shot += 1

func aim_at(index: int) -> void:
	var beads: Array = activity.marble.beads
	index = clampi(index, 0, beads.size() - 1)
	var point := Rules.Track.point_at(Rules.track_data(activity), float(beads[index].s))
	print("aim_at ", index, " s=", beads[index].s, " point=", point, " angle=", rad_to_deg(Rules.aim_angle_at({ "aim": [point.x, point.y], "aim_angle": 0.0 })))
	Rules.input(activity, point, false)
	print("  stored aim=", activity.aim, " target=", rad_to_deg(float(activity.aim_target)))

func entry_shots() -> void:
	await build(23)
	activity.color = 0
	await run(1, "entry_start")
	await run(78, "entry", 6)

func flight_shots() -> void:
	await build(11)
	# Settle the chain so the shot is the only thing moving.
	await step(3.0)
	aim_at(3)
	await run(1, "flight_aim")
	await step(0.0, "launcher_up", Rect2i(186, 258, 152, 86))
	Rules.input(activity, Vector2(60.0, 200.0), false)
	await step(0.12, "launcher_left", Rect2i(186, 258, 152, 86))
	Rules.input(activity, Vector2(430.0, 210.0), false)
	await step(0.12, "launcher_right", Rect2i(186, 258, 152, 86))
	aim_at(3)
	await step(0.12, "launcher_mid", Rect2i(186, 258, 152, 86))
	Rules.input(activity, Vector2(activity.aim[0], activity.aim[1]), false, true)
	await run(6, "swap", 1, Rect2i(186, 258, 152, 86))
	await run(6, "")
	aim_at(3)
	Rules.input(activity, Vector2(activity.aim[0], activity.aim[1]), true)
	print("shot from ", activity.shot, " speed=", Rules.SHOT_SPEED, " muzzle=", Rules.MUZZLE)
	await run(12, "launch_fx", 1, Rect2i(186, 258, 152, 86))
	await run(16, "flight")
	print("shot after flight=", activity.shot, " beads=", activity.marble.beads.size())
	await run(4, "flight_land")

func trail_shots() -> void:
	await build(11)
	await step(3.0)
	aim_at(6)
	print("trail target ", Rules.Track.point_at(Rules.track_data(activity), float(activity.marble.beads[6].s)))
	Rules.input(activity, Vector2(activity.aim[0], activity.aim[1]), true)
	await run(2, "")
	await run(8, "trail", 1, Rect2i(130, 120, 210, 150))

func miss_shots() -> void:
	await build(11)
	await step(3.0)
	Rules.input(activity, Vector2(452.0, 120.0), true)
	print("miss shot ", activity.shot)
	await run(30, "miss", 3)
	await step(0.0, "miss_launcher", Rect2i(186, 258, 152, 86))
	print("after miss beads=", activity.marble.beads.size(), " shot=", activity.shot, " color=", activity.color, " next=", activity.next)

func pop_shots() -> void:
	await build(11)
	await step(3.0)
	var beads: Array = activity.marble.beads
	if beads.size() < 8:
		return
	var color := int(beads[5].color)
	beads[4].color = color
	beads[3].color = color
	beads[6].color = (color + 1) % 4
	Rules.mirror(activity)
	Rules.insert(activity, 5, color, Vector2(240, 200))
	activity.color = color
	aim_at(7)
	await run(1, "pop_before")
	await run(22, "pop", 1, Rect2i(150, 54, 220, 110))
