extends SceneTree
## Resource inspection only. Never instantiate gameplay scenes or advance rules.

var errors: Array[String] = []
var animations_checked: int = 0
var frames_checked: int = 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	args.erase("--test-user")
	if args.size() != 2:
		push_error("Expected inspection config and report paths")
		quit(2)
		return
	var expected: Variant = JSON.parse_string(FileAccess.get_file_as_string(args[0]))
	if not expected is Array:
		push_error("Invalid inspection config")
		quit(2)
		return
	var permitted: Dictionary = {}
	for spec: Dictionary in expected:
		var path: String = spec["resource"]
		if not permitted.has(path):
			permitted[path] = []
		permitted[path].append(spec["name"])
		_check_clip(spec)
	for path: String in permitted:
		var library: SpriteFrames = load(path) as SpriteFrames
		if library == null:
			continue
		for animation: StringName in library.get_animation_names():
			if not str(animation) in permitted[path] and library.get_frame_count(animation) > 0:
				errors.append("Unregistered nonempty animation: %s / %s" % [path, animation])
	var report: FileAccess = FileAccess.open(args[1], FileAccess.WRITE)
	if report == null:
		push_error("Cannot write inspection report")
		quit(2)
		return
	report.store_string(JSON.stringify({
		"animations_checked": animations_checked,
		"frames_checked": frames_checked,
		"errors": errors,
	}, "  "))
	report.close()
	quit(0 if errors.is_empty() else 1)


func _check_clip(spec: Dictionary) -> void:
	var path: String = spec["resource"]
	var animation: StringName = StringName(spec["name"])
	if not ResourceLoader.exists(path, "SpriteFrames"):
		errors.append("Missing SpriteFrames: " + path)
		return
	var library: SpriteFrames = load(path) as SpriteFrames
	if library == null or not library.has_animation(animation):
		errors.append("Missing animation: %s / %s" % [path, animation])
		return
	animations_checked += 1
	var frames: Array = spec["frames"]
	if library.get_frame_count(animation) != frames.size():
		errors.append("Wrong frame count: %s / %s" % [path, animation])
		return
	if not is_equal_approx(library.get_animation_speed(animation), float(spec["fps_initial"])):
		errors.append("Wrong FPS: %s / %s" % [path, animation])
	if library.get_animation_loop(animation) != bool(spec["loop"]):
		errors.append("Wrong loop setting: %s / %s" % [path, animation])
	# Godot 4.7 adds ping-pong loops; a linear loop is the reviewed convention.
	if library.has_method("get_animation_loop_mode"):
		var mode: int = int(library.call("get_animation_loop_mode", animation))
		if mode != (1 if bool(spec["loop"]) else 0):
			errors.append("Wrong loop mode: %s / %s" % [path, animation])
	for i: int in range(frames.size()):
		frames_checked += 1
		var expected_frame: Dictionary = frames[i]
		var texture: Texture2D = library.get_frame_texture(animation, i)
		var label: String = "%s / %s / frame %d" % [path, animation, i]
		if texture == null:
			errors.append("Missing texture: " + label)
			continue
		if not is_equal_approx(library.get_frame_duration(animation, i), float(expected_frame.get("duration", 1.0))):
			errors.append("Wrong relative frame duration: " + label)
		if expected_frame["region"] == null:
			if texture.resource_path != expected_frame["source"]:
				errors.append("Wrong single-frame source: " + label)
			continue
		if not texture is AtlasTexture:
			errors.append("Expected sliced AtlasTexture: " + label)
			continue
		var atlas: AtlasTexture = texture as AtlasTexture
		var region: Array = expected_frame["region"]
		var expected_region: Rect2 = Rect2(float(region[0]), float(region[1]), float(region[2]), float(region[3]))
		if atlas.atlas == null or atlas.atlas.resource_path != expected_frame["source"]:
			errors.append("Wrong atlas source: " + label)
		if atlas.region != expected_region or atlas.margin != Rect2():
			errors.append("Wrong slice rectangle or margin: " + label)

