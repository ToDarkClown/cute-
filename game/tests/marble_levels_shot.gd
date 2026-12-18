extends SceneTree
## Dev-only capture harness: one shot per level so the five handcrafted maps and
## the generated ones can be compared side by side.
## Run: godot --path game -s tests/marble_levels_shot.gd -- --out <dir>

const Arcade = preload("res://scripts/garden_guard/s5_arcade.gd")
const Rules = preload("res://scripts/garden_guard/s5_marble.gd")
const MarbleView = preload("res://scripts/garden_guard/s5_marble_view.gd")
const MarbleAudio = preload("res://scripts/garden_guard/s5_marble_audio.gd")

const LEVELS := [1, 2, 3, 4, 5, 6, 10, 12, 30, 100, 1000]

var out_dir := "user://shots"
var font: Font
var view: Control
var audio: Node
var activity: Dictionary
var chrome: Control
var world := 20261127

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
	for level in LEVELS:
		await capture(level)
	await capture_result(false)
	await capture_result(true)
	await capture_combo()
	quit(0)

func build(level: int) -> void:
	if view != null:
		chrome.queue_free()
		await process_frame
	activity = Arcade.new_game("play_marble", 11, false, level, world)
	activity.ready_for = 0.0
	Rules.tick(activity, 5.0)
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
	var total := 1
	var cfg: Variant = activity.get("marble_cfg")
	if cfg is Dictionary and cfg.get("waves") is Array:
		total = (cfg.waves as Array).size()
	var title := Label.new()
	title.text = "连珠小径"
	title.position = Vector2(17, 5)
	title.add_theme_font_size_override("font_size", 19)
	title.add_theme_color_override("font_color", Color("493126"))
	chrome.add_child(title)
	var status := Label.new()
	status.text = "第 %d 关 · %d/%d 波 · 余 %d 颗" % [int(activity.level), int(activity.stage),
		total, activity.marble.beads.size() + int(activity.marble.pending)]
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
	detail.text = "最高 %d 关" % int(activity.level)
	detail.position = Vector2(251, 31)
	detail.size.x = 211
	detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	detail.add_theme_font_size_override("font_size", 12)
	detail.add_theme_color_override("font_color", Color("6b5a45"))
	chrome.add_child(detail)
	for spec in [["换珠 X", Rect2(12, MarbleView.FOOTER_Y, 92, 29)], ["发射 Enter", Rect2(111, MarbleView.FOOTER_Y, 113, 29)]]:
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
	for type in ["Label", "Button"]:
		theme.set_color("font_color", type, Color("493126"))
		theme.set_font("font", type, face)
	for kind in ["normal", "hover", "pressed", "disabled"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Color("f6cb72") if kind == "normal" else Color("e6d4ae")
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

func Marble_next(a: Dictionary) -> int:
	return Rules.next_id(a)

func capture(level: int) -> void:
	await build(level)
	activity.aim = [318.0, 96.0]
	await settle(6)
	shot("level_%04d" % level)
	print("shot level ", level, " track=", Rules.level_config(activity).get("template"),
		" len=", snappedf(float(activity.marble.length), 1.0),
		" waves=", Rules.waves(activity).size())

func capture_result(cleared: bool) -> void:
	await build(9)
	activity.score = 1240
	activity.best_combo = 4
	view.pop_total = 86
	if cleared:
		activity.level_done = true
		activity.stage = Rules.waves(activity).size()
	else:
		Rules.fail(activity)
	await settle(4)
	shot("result_%s" % ("clear" if cleared else "fail"))

## A four-chain with the banked total on screen.
func capture_combo() -> void:
	await build(8)
	var beads: Array = activity.marble.beads
	if beads.size() > 8:
		# Four alternating runs, each three long. Dropping a green into the
		# first run cascades four times, which is the top feedback tier.
		var plan := [0, 0, 1, 1, 1, 2, 2, 2, 3, 3, 3, 0, 0]
		while beads.size() > plan.size():
			beads.remove_at(beads.size() - 1)
		while beads.size() < plan.size():
			beads.append({"id": Marble_next(activity), "color": 0, "s": 0.0, "special": 0, "touching": false})
		var head := float(activity.marble.length) * 0.72
		for i in range(beads.size()):
			beads[i].color = plan[i]
			beads[i].s = head - float(i) * Rules.PITCH
		Rules.mirror(activity)
		Rules.insert(activity, 3, 1, Vector2(240, 190))
		await settle(90)
	shot("combo_chain")
