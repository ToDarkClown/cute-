extends SceneTree
## Dev-only capture harness for the bubble shooter presentation.
## Run: godot --path game --script res://tests/bubble_shot.gd -- --out <dir>

const Arcade = preload("res://scripts/garden_guard/s5_arcade.gd")
const Rules = preload("res://scripts/garden_guard/s5_bubble_rules.gd")
const BubbleView = preload("res://scripts/garden_guard/s5_bubble_view.gd")
const BubbleAudio = preload("res://scripts/garden_guard/s5_bubble_audio.gd")

var out_dir := "user://shots"
var font: Font
var view: Control
var audio: Node
var activity: Dictionary

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	for i in range(args.size()):
		if args[i] == "--out" and i + 1 < args.size():
			out_dir = args[i + 1]
	DirAccess.make_dir_recursive_absolute(out_dir)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	root.content_scale_size = Vector2i(480, 400)
	root.size = Vector2i(720, 600)
	await process_frame
	await process_frame
	font = ThemeDB.fallback_font
	audio = BubbleAudio.new()
	audio.set("muted", true)
	root.add_child(audio)
	await board_shots()
	await notice_shots()
	await effect_shots()
	await preview_shots()
	await end_shots()
	await state_shots()
	quit(0)

func build(tinted: bool, quote: int = 7) -> void:
	if view != null:
		view.queue_free()
		await process_frame
	activity = Arcade.new_game("play_bubble", 11, false, 1)
	activity.ready_for = 0.0
	activity.score = 834
	activity.bubble.credit = 520
	if tinted:
		activity.grid[0].color = Rules.BOMB
		activity.grid[1].color = Rules.RAINBOW
		activity.color = Rules.RAINBOW
		activity.next = Rules.BOMB
		activity.bubble.energy = 6
		activity.misses = 3
	var chrome := Control.new()
	chrome.size = Vector2(480, 400)
	chrome.theme = game_theme()
	root.add_child(chrome)
	view = BubbleView.new()
	view.position = Vector2.ZERO
	view.size = Vector2(480, 400)
	chrome.add_child(view)
	view.configure(activity, font, quote)
	add_buttons(chrome)

func game_theme() -> Theme:
	var theme := Theme.new()
	var face: Font = load("res://assets/fonts/noto_sans_cjk_sc_regular.otf")
	theme.default_font = face
	theme.default_font_size = 18
	for type in ["Label", "Button", "CheckBox", "TooltipLabel"]:
		theme.set_color("font_color", type, Color("493126"))
		theme.set_font("font", type, face)
	for kind in ["hover", "pressed", "focus", "hover_pressed"]:
		theme.set_color("font_" + kind + "_color", "Button", Color("493126"))
	theme.set_color("font_disabled_color", "Button", Color("887b6d"))
	for kind in ["normal", "hover", "pressed", "disabled", "focus"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Color("fff3db") if kind == "normal" else Color("e6d4ae") \
			if kind in ["hover", "pressed"] else Color("e5dfd0") if kind == "disabled" else Color(0, 0, 0, 0)
		style.border_color = Color("795247")
		style.set_border_width_all(3 if kind == "focus" else 2)
		style.set_corner_radius_all(10)
		style.content_margin_left = 8
		style.content_margin_right = 8
		theme.set_stylebox(kind, "Button", style)
	return theme

func add_buttons(parent: Control) -> void:
	var specs := [["发射 · 空格", Rect2(44, 358, 118, 30), true],
		["换色 · X", Rect2(168, 358, 92, 30), false],
		["⚙ 设置", Rect2(266, 358, 76, 30), false]]
	for spec in specs:
		var node := Button.new()
		node.text = spec[0]
		node.position = spec[1].position
		node.size = spec[1].size
		node.focus_mode = Control.FOCUS_NONE
		node.add_theme_font_size_override("font_size", 14 if spec[2] else 12)
		var fill := Color("f6cb72") if spec[2] else Color("f5e8cf")
		var edge := Color("9d7128") if spec[2] else Color("d3bd97")
		var ink := Color("4e3310") if spec[2] else Color("7d6a56")
		for kind in ["normal", "hover", "pressed", "disabled", "focus"]:
			var style := StyleBoxFlat.new()
			style.bg_color = fill if kind == "normal" else fill.darkened(.12)
			style.border_color = edge
			style.set_border_width_all(2 if spec[2] else 1)
			style.set_corner_radius_all(9)
			node.add_theme_stylebox_override(kind, style)
		node.add_theme_color_override("font_color", ink)
		parent.add_child(node)

func settle(frames: int, quote: int = -1) -> void:
	for i in range(frames):
		view.frame(activity, 1.0 / 60.0, false, quote if quote >= 0 else 7, audio)
	await process_frame
	await process_frame

func shoot(name: String) -> void:
	var shot: Image = root.get_texture().get_image()
	shot.save_png(out_dir + "/" + name + ".png")

func zoom(name: String, region: Rect2i) -> void:
	var shot: Image = root.get_texture().get_image()
	var crop := shot.get_region(region)
	crop.resize(region.size.x * 3, region.size.y * 3, Image.INTERPOLATE_NEAREST)
	crop.save_png(out_dir + "/" + name + ".png")

func board_shots() -> void:
	await build(false)
	activity.aim = [318.0, 96.0]
	await settle(6)
	shoot("board")
	zoom("bottom_zoom", Rect2i(360, 430, 240, 130))
	zoom("board_zoom", Rect2i(126, 84, 240, 132))
	zoom("launcher_zoom", Rect2i(282, 448, 156, 110))
	view.route = {}
	activity.aim = [240.0, 56.0]
	await settle(3)
	shoot("board_clean")
	await build(true)
	activity.aim = [150.0, 110.0]
	await settle(6)
	shoot("specials")
	zoom("specials_zoom", Rect2i(66, 84, 240, 150))

func notice_shots() -> void:
	await build(false)
	activity.bubble.press = 0.5
	await settle(3)
	shoot("notice_warn")
	activity.bubble.press = 0.0
	view.receive({"kind": "power_ready", "x": 240.0, "y": 329.0, "color": Rules.BOMB, "value": 0, "balls": []}, audio)
	await settle(3)
	shoot("notice_ready")

func effect_shots() -> void:
	await build(false)
	activity.aim = [240.0, 56.0]
	await settle(3)
	var balls: Array = []
	for i in range(9):
		balls.append({"x": 150.0 + (i % 5) * 40.0, "y": 200.0 + (i / 5) * 34.0, "color": 2})
	view.receive({"kind": "pop", "x": 230.0, "y": 214.0, "color": 2, "value": 9, "balls": balls}, audio)
	await settle(8)
	shoot("fx_pop_early")
	await settle(5)
	shoot("fx_pop_mid")
	await settle(6)
	shoot("fx_pop_late")

	await build(false)
	await settle(2)
	var falling: Array = []
	for i in range(7):
		falling.append({"x": 150.0 + i * 30.0, "y": 130.0 + (i % 3) * 35.0, "color": 1})
	view.receive({"kind": "fall", "x": 240.0, "y": 200.0, "color": 1, "value": 140, "balls": falling}, audio)
	await settle(14)
	shoot("fx_fall")

	await build(false)
	await settle(2)
	view.receive({"kind": "fall", "x": 240.0, "y": 200.0, "color": 1, "value": 140, "balls": falling}, audio)
	await settle(44)
	shoot("fx_tally")

	await build(false)
	await settle(2)
	view.small_text(Vector2(240, 150), "泡泡大丰收！", 4)
	view.small_text(Vector2(240, 210), "COMBO ×6", 2)
	view.small_text(Vector2(240, 250), "+220", 0)
	await settle(4)
	shoot("fx_text")

	await build(false, 2)
	await settle(2)
	view.coin_origin = Vector2(240, 190)
	view.award_coins(2)
	await settle(9, 4)
	shoot("fx_coin")

func preview_shots() -> void:
	await build(true)
	activity.color = Rules.BOMB
	activity.next = Rules.RAINBOW
	activity.aim = [250.0, 140.0]
	await settle(6)
	shoot("preview_bomb")
	zoom("preview_bomb_zoom", Rect2i(126, 130, 300, 210))
	await build(true)
	activity.color = Rules.RAINBOW
	activity.aim = [196.0, 128.0]
	await settle(6)
	shoot("preview_rainbow")
	zoom("preview_rainbow_zoom", Rect2i(126, 130, 300, 210))

func state_shots() -> void:
	await build(false)
	activity.misses = Rules.MISSES_TO_PRESS - 1
	view.last_misses = activity.misses - 1
	await settle(4)
	shoot("gauge_warn")
	await build(false)
	activity.misses = Rules.MISSES_TO_PRESS
	await settle(3)
	shoot("gauge_press")
	await build(false)
	var balls: Array = []
	for i in range(22):
		balls.append({"x": 110.0 + (i % 6) * 46.0, "y": 96.0 + (i / 6) * 32.0, "color": i % 6})
	view.receive({"kind": "pop", "x": 240.0, "y": 168.0, "color": 3, "value": 22, "balls": balls}, audio)
	await settle(10)
	shoot("fx_mega")
	await settle(16)
	shoot("fx_mega_late")
	await build(false)
	var falling: Array = []
	for i in range(24):
		falling.append({"x": 92.0 + (i % 8) * 44.0, "y": 100.0 + (i / 8) * 34.0, "color": i % 6})
	view.receive({"kind": "fall", "x": 240.0, "y": 200.0, "color": 1, "value": 480, "balls": falling}, audio)
	await settle(18)
	shoot("fx_fall_big")
	await settle(34)
	shoot("fx_fall_big_tally")

func end_shots() -> void:
	await build(false)
	activity.aim = [240.0, 60.0]
	await settle(2)
	Rules.finish(activity, "泡泡触及警戒线", "line")
	await settle(6)
	shoot("end_alert")
	await settle(9)
	shoot("end_fall")
	await settle(12)
	shoot("end_late")
	await settle(18)
	shoot("end_chip")
