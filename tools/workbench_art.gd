extends SceneTree

const Library = preload("res://scripts/garden_guard/art_library.gd")
var library := Library.new()
var selector: OptionButton
var frames: SpriteFrames
var original: SpriteFrames
var sprites: Array[TextureRect] = []
var stage: Control
var info: Label
var frame_index := 0
var elapsed := 0.0
var playing := true
var playback := 1.0
var loop := true

func _initialize() -> void:
	call_deferred("build")

func build() -> void:
	var args := OS.get_cmdline_user_args()
	var category: String = args[0]
	var id: String = args[1]
	root.title = "游戏素材检查 · " + id
	root.size = Vector2i(670, 420)
	var box := VBoxContainer.new()
	root.add_child(box)
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 12)
	info = Label.new()
	info.add_theme_font_override("font", load("res://assets/fonts/noto_sans_cjk_sc_regular.otf"))
	box.add_child(info)
	if category == "audio":
		audio_preview(box, id.split("|"))
		return
	stage = Control.new()
	stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(stage)
	if category == "textures":
		var image := TextureRect.new()
		stage.add_child(image)
		image.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		image.texture = library.texture(id)
		info.text = "%s · %s" % [id, image.texture.get_size()]
		return
	match category:
		"life":
			frames = library.life_frames(id)
			if library.life_render_scale(id) != 1.0:
				original = load(library.config.life[id])
		"actors":
			frames = library.actor_frames(id)
		"effects":
			frames = library.effect_frames(id)
	for _side in range(2 if original != null else 1):
		var sprite := TextureRect.new()
		stage.add_child(sprite)
		sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		sprites.append(sprite)
	var row := HBoxContainer.new()
	box.add_child(row)
	selector = OptionButton.new()
	row.add_child(selector)
	for clip in frames.get_animation_names():
		selector.add_item(clip)
	selector.select(0)
	selector.item_selected.connect(func(_index): frame_index = 0; elapsed = 0; render())
	for action in ["播放/暂停", "上一帧", "下一帧", "0.5×", "1×", "2×"]:
		var button := Button.new()
		button.text = action
		button.add_theme_font_override("font", info.get_theme_font("font"))
		row.add_child(button)
		button.pressed.connect(func():
			match action:
				"播放/暂停": playing = not playing
				"上一帧": playing = false; advance(-1)
				"下一帧": playing = false; advance(1)
				_: playback = action.trim_suffix("×").to_float()
		)
	var repeat := CheckButton.new()
	repeat.text = "循环"
	repeat.button_pressed = true
	repeat.add_theme_font_override("font", info.get_theme_font("font"))
	repeat.toggled.connect(func(value): loop = value)
	row.add_child(repeat)
	stage.resized.connect(render)
	process_frame.connect(update)
	render()

func clip_name() -> String:
	return selector.get_item_text(selector.selected)

func advance(direction: int) -> void:
	frame_index = posmod(frame_index + direction, frames.get_frame_count(clip_name()))
	render()

func update() -> void:
	if not playing:
		return
	elapsed += root.get_process_delta_time() * playback
	var duration := frames.get_frame_duration(clip_name(), frame_index) / maxf(frames.get_animation_speed(clip_name()), .1)
	if elapsed >= duration:
		elapsed = 0
		if loop or frame_index + 1 < frames.get_frame_count(clip_name()):
			advance(1)
		else:
			playing = false

func render() -> void:
	var clip := clip_name()
	var actual := frames.get_frame_texture(clip, frame_index)
	var rect := actual.get_image().get_used_rect()
	var scale_factor := .25 if original != null else 1.0
	var baseline := floorf(stage.size.y * .75)
	var line := stage.get_node_or_null("Baseline") as ColorRect
	if line == null:
		line = ColorRect.new()
		line.name = "Baseline"
		line.color = Color("#a55b4d")
		stage.add_child(line)
	line.position = Vector2(0, baseline)
	line.size = Vector2(stage.size.x, 1)
	for index in range(sprites.size()):
		var texture := original.get_frame_texture(clip, frame_index) if index == 0 and original != null else actual
		var sprite := sprites[index]
		sprite.texture = texture
		sprite.size = texture.get_size() * (1.0 if index == 0 and original != null else scale_factor)
		sprite.position = Vector2(stage.size.x * (index + .5) / sprites.size() - sprite.size.x / 2, baseline - sprite.size.y)
	var order := "左 原版 / 右 高清实际比例 · " if original != null else ""
	info.text = "%s%s · %d/%d · %.1f FPS · 透明边界 %s" % [order, clip, frame_index + 1,
		frames.get_frame_count(clip), frames.get_animation_speed(clip), rect]

func audio_preview(box: VBoxContainer, paths: PackedStringArray) -> void:
	var tracks: Array[AudioStreamPlayer] = []
	info.text = "场景音效试听 · " + ", ".join(paths)
	for path in paths:
		var player := AudioStreamPlayer.new()
		player.stream = load(path)
		if player.stream != null:
			box.add_child(player)
			tracks.append(player)
	var volume := HSlider.new()
	volume.min_value = -40
	volume.max_value = 0
	volume.value = -10
	box.add_child(volume)
	volume.value_changed.connect(func(gain: float):
		for track in tracks:
			track.volume_db = gain)
	for label in ["播放组合", "停止"]:
		var button := Button.new()
		button.text = label
		button.add_theme_font_override("font", info.get_theme_font("font"))
		box.add_child(button)
		button.pressed.connect(func():
			for track in tracks:
				if label == "停止":
					track.stop()
				else:
					track.volume_db = volume.value
					track.play())
