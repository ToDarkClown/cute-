extends Control
## 卡牌组件独立预览：验证透视翻面、全息材质、中文排版。
## 运行：godot --path game res://scenes/card_pack/demo.tscn

const CardViewScript = preload("res://scripts/card_pack/card_view.gd")
const CardDataScript = preload("res://scripts/card_pack/card_data.gd")

var card
var hint: Label
var frames := 0
var auto_shot := false
var shot_dir := ""

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	auto_shot = "--shot" in OS.get_cmdline_args()
	shot_dir = ProjectSettings.globalize_path("user://cardpack_shots")
	DirAccess.make_dir_recursive_absolute(shot_dir)

	var bg := ColorRect.new()
	bg.color = Color("15161d")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	var title := Label.new()
	title.text = "卡牌组件预览 · SubViewport 透视 + 内层全息"
	title.position = Vector2(0, 28)
	title.size = Vector2(1280, 40)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_color_override("font_color", Color("cbd3ea"))
	add_child(title)

	card = CardViewScript.new()
	card.position = Vector2(640 - 140, 360 - 196)
	add_child(card)

	var d := CardDataScript.new()
	d.card_id = &"bigmouth"
	d.display_name = "大嘴守卫"
	d.star = 5
	d.kind = "guard"
	d.role_text = "拦截／承伤 · 一次挡两只"
	d.front_texture = _make_art()
	d.accent_color = Color("f2c664")
	card.configure(d)
	card.clicked.connect(_on_clicked)
	card.flip_completed.connect(_on_flip_completed)

	hint = Label.new()
	hint.text = "点卡牌翻开 · 翻开后移动鼠标倾斜查看全息"
	hint.position = Vector2(0, 640)
	hint.size = Vector2(1280, 30)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 18)
	hint.add_theme_color_override("font_color", Color("9aa4bf"))
	add_child(hint)

func _make_art() -> Texture2D:
	var grad := Gradient.new()
	grad.set_color(0, Color("3a2b63"))
	grad.set_color(1, Color("c07a45"))
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill_from = Vector2(0.0, 0.0)
	tex.fill_to = Vector2(1.0, 1.0)
	tex.width = 240
	tex.height = 240
	return tex

func _on_clicked(_view) -> void:
	if card.is_flipping:
		return
	if not card.is_revealed:
		card.reveal(true)
	elif not card.is_inspecting:
		card.begin_inspection()
		hint.text = "检视中：移动鼠标 · 点空白处回正"

func _on_flip_completed(_data) -> void:
	card.begin_inspection()
	card.set_glow(Color("f2c664"), 0.55)
	hint.text = "检视中：移动鼠标 · 点空白处回正"

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if card.is_inspecting:
			card.end_inspection()
			card.reset_view()
			card.set_glow(Color("f2c664"), 0.0)
			hint.text = "点卡牌翻开 · 翻开后移动鼠标倾斜查看全息"

func _process(_delta: float) -> void:
	if not auto_shot:
		return
	frames += 1
	match frames:
		10:
			_save("card_01_back")
		24:
			card.reveal(true)
		40:
			_save("card_02_mid")
		70:
			_save("card_03_front")
		80:
			card.set_tilt_normalized(Vector2(0.75, -0.6))
		90:
			_save("card_04_tilt")
		100:
			print("CARD_DEMO_OK")
			get_tree().quit()

func _save(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var err := img.save_png(shot_dir.path_join(name + ".png"))
	print("SHOT ", name, " err=", err)
