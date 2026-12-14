extends SceneTree
## T01. Only the production typing view runs, with synthetic packets and a manual clock.
const View = preload("res://scripts/garden_guard/s5_typing_view.gd")
const Art = preload("res://scripts/garden_guard/art_library.gd")
const ACTORS := ["claude", "fog", "deepseek"]
const CENTER := Vector2(135, 135)
const SIZE := Vector2i(268, 282)
const CROP := Rect2i(35, 5, 198, 247)
const NAMES := ["pose", "state", "left", "right", "burst-a", "burst-b"]
const KEYS := [14, 1, 34] # mirrored keyboard, screen left to right then center
const FAST := [14, 1, 35, 34, 11, 30, 14, 1, 35, 34, 11, 30]
const RNG_SEED := 6101
var surface: SubViewport
var view: Control
var folder := ""
var full: Array[Image] = []
var crops: Array[Image] = []
var frames := {}
var checks := 0
var failures: Array[String] = []
var row := 0
var baseline := ""
var originals: Array[Image] = []
var compared := 0
var pixel_changes := 0
var differences := {}
var cat_only := false

func _initialize() -> void:
	root.unfocusable = true
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures.append(label)

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 2 or not args.has("--test-user") or DisplayServer.get_name() == "headless":
		quit(2)
		return
	var report := args[0]
	folder = report.get_base_dir()
	baseline = OS.get_environment("T01_COMPARE_DIR")
	cat_only = args.has("--protect-cat")
	if folder.is_empty() or (cat_only and baseline.is_empty()):
		quit(2)
		return
	root.size = SIZE
	root.position = Vector2i(-4096, -4096)
	Engine.max_fps = 60
	surface = SubViewport.new()
	surface.size = SIZE
	surface.transparent_bg = true
	surface.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(surface)
	view = View.new()
	surface.add_child(view)
	var art := Art.new()
	view.setup(art, true, false, ThemeDB.fallback_font)
	check(View.CANVAS == SIZE and View.DESK_EDGE == 150, "canvas / desk")
	check(View.CONTACT_AT == .056 and View.REBOUND_AT == .091 and View.STRIKE_TIME == .12, "strike schedule")
	check(View.FLASH_TIME == .12 and View.KEY_RETURN_TIME == .033, "key return")
	check(View.MOUSE_HOLD_TIME == .45 and View.MOUSE_KEY_GUARD == .24, "mouse timing")
	check(View.DROWSY_AFTER == 21.0 and View.SLEEP_AFTER == 26.0, "sleep schedule")
	for page in NAMES:
		full.append(Image.create(SIZE.x * 6, SIZE.y * 3, false, Image.FORMAT_RGBA8))
		crops.append(Image.create(CROP.size.x * 6, CROP.size.y * 3, false, Image.FORMAT_RGBA8))
		if not baseline.is_empty():
			var ref := Image.load_from_file(baseline.path_join(page + "-1x.png"))
			if ref == null or ref.get_size() != full.back().get_size():
				quit(2)
				return
			ref.convert(Image.FORMAT_RGBA8)
			originals.append(ref)
	for index in ACTORS.size():
		row = index
		var id: String = ACTORS[index]
		if not view.set_actor(art, id) or view.actor_id != id or view.canvas != SIZE:
			failures.append(id + " missing, fallback or wrong canvas")
			continue
		frames[id] = []
		if index == 0:
			check(view.shoulders == PackedVector2Array([Vector2(120, 145), Vector2(151, 145)]), "cat shoulders")
			check(view.rest_hands == PackedVector2Array([Vector2(124, 139), Vector2(145, 139)]), "cat rest hands")
			for layer in ["head", "blink", "body", "tail", "sleep"]:
				check(view.art_layers.has(layer), "cat layer " + layer)
		await poses()
		check(frames[id].size() == 36, id + " frame count")
	for i in NAMES.size():
		var stem: String = folder.path_join(NAMES[i])
		check(full[i].save_png(stem + "-1x.png") == OK, NAMES[i] + " 1x")
		check(crops[i].save_png(stem + "-crop.png") == OK, NAMES[i] + " crop")
	if not baseline.is_empty():
		check(compared == (36 if cat_only else 108), "reference coverage")
		check(pixel_changes == 0, "different pixels: %d" % pixel_changes)
	var result := {"assertions": checks, "failures": failures, "engine": Engine.get_version_info().string,
		"adapter": RenderingServer.get_video_adapter_name(), "seed": RNG_SEED, "cursor": xy(CENTER),
		"size": [SIZE.x, SIZE.y], "crop": [CROP.position.x, CROP.position.y, CROP.size.x, CROP.size.y],
		"actors": ACTORS, "sheets": NAMES, "fast_scans": FAST, "frames": frames,
		"compared": compared, "changed_pixels": pixel_changes, "differences": differences}
	var file := FileAccess.open(report, FileAccess.WRITE)
	file.store_string(JSON.stringify(result, "\t"))
	file.close()
	print("T01 checks ", checks, ", compared ", compared, ", changed pixels ", pixel_changes, ", failures ", failures)
	quit(0 if failures.is_empty() else 1)

func start() -> void:
	seed(RNG_SEED)
	view.reset()
	for i in 10:
		step(.02)

func step(dt: float) -> void:
	view.advance(dt, CENTER, false)

func down(scan: int) -> void:
	view.feed(PackedInt32Array([scan]))

func up(scan: int) -> void:
	view.feed(PackedInt32Array([scan | View.RELEASE]))

func poses() -> void:
	start()
	await shot(0, "idle")
	for i in 45:
		step(.08)
	await shot(1, "blink-3.80")
	if row == 0:
		check(view.head_sprite.texture == view.art_layers.blink.texture, "cat blink")
	for i in 3:
		start()
		var scan: int = KEYS[i]
		down(scan)
		var hand: int = view.held[scan].hand
		var key: Dictionary = view.key_map[scan]
		check(hand == (0 if i == 0 else 1), "hand " + str(scan))
		step(.028)
		if i < 2:
			await shot(12 + 6 * i, key.id + "-028")
		step(.0279)
		check(view.contacts[hand] != view.key_contact(key, hand), "before contact " + key.id)
		if i < 2:
			await shot(13 + 6 * i, key.id + "-055.9")
		step(.0002)
		check(view.contacts[hand] == view.key_contact(key, hand), "contact " + key.id)
		await shot(2 + i, key.id + "-hit")
		if i < 2:
			await shot(14 + 6 * i, key.id + "-056.1")
		step(.0348)
		check(view.contacts[hand] == view.key_contact(key, hand), "hold " + key.id)
		if i < 2:
			await shot(15 + 6 * i, key.id + "-090.9")
		up(scan)
		step(.0146)
		check(not view.strikes[hand].is_empty() and view.contacts[hand] != view.key_contact(key, hand), "rebound " + key.id)
		if i < 2:
			await shot(16 + 6 * i, key.id + "-105.5")
		step(.0146)
		check(view.strikes[hand].is_empty() and view.contacts[hand] == view.rest_hands[hand], "rest " + key.id)
		if i < 2:
			await shot(17 + 6 * i, key.id + "-120.1")
	start()
	view.feed_mouse(1)
	for i in 3:
		step(.06)
	check(view.mouse_mix == 1.0 and view.mouse_buttons == 1, "mouse settled")
	await shot(5, "mouse-held")
	down(35)
	step(.0561)
	check(view.held[35].hand == 0 and view.mouse_engaged(), "keyboard + mouse")
	await shot(6, "mouse-and-h")
	up(35)
	view.feed_mouse(2)
	start()
	for i in FAST.size():
		down(FAST[i])
		up(FAST[i])
		step(.03)
		await shot(24 + i, "burst-%02d" % (i + 1))
		if i == 5:
			await shot(7, "fast")
	check(view.strike_sequence == FAST.size() and view.held.is_empty(), "complete burst")
	start()
	for i in 270:
		step(.09)
	check(view.sleep_mix == 0, "drowsy")
	await shot(8, "drowsy")
	for i in 30:
		step(.09)
	check(view.sleep_mix == 1, "sleep")
	await shot(9, "sleep")
	down(34)
	step(.0561)
	check(view.sleep_mix > 0 and view.sleep_mix < 1, "wake blend")
	await shot(10, "waking")
	up(34)
	step(.06)
	step(.06)
	check(view.sleep_mix == 0, "awake")
	await shot(11, "awake")

func xy(p: Vector2) -> Array:
	return [snappedf(p.x, .0001), snappedf(p.y, .0001)]

func shot(slot: int, label: String) -> void:
	view.invalidate()
	await RenderingServer.frame_post_draw
	var image := surface.get_texture().get_image()
	image.convert(Image.FORMAT_RGBA8)
	check(image.get_size() == SIZE and image.get_used_rect().size.y > 60, "render " + label)
	var page := floori(slot / 6.0)
	var cell := Vector2i(slot % 6, row)
	var region := Rect2i(cell * SIZE, SIZE)
	full[page].blit_rect(image, Rect2i(Vector2i.ZERO, SIZE), region.position)
	crops[page].blit_rect(image, CROP, cell * CROP.size)
	var pixels := image.get_data()
	var sha := HashingContext.new()
	sha.start(HashingContext.HASH_SHA256)
	sha.update(pixels)
	var body: Transform2D = view.live_body_transform()
	var tips := []
	var targets := []
	var shoulders := []
	for hand in 2:
		tips.append(xy(view.rendered_paw_tip(hand, body)))
		targets.append(xy(view.contacts[hand]))
		shoulders.append(xy(body * view.shoulders[hand]))
	var frame := {"slot": slot, "pose": label, "clock": snappedf(view.clock, .0001),
		"contacts": targets, "tips": tips, "shoulders": shoulders, "look": xy(view.look),
		"mouse": snappedf(view.mouse_mix, .0001), "sleep": snappedf(view.sleep_mix, .0001),
		"rgba256": sha.finish().hex_encode()}
	frames[view.actor_id].append(frame)
	if not originals.is_empty() and (not cat_only or row == 0):
		compared += 1
		var other := originals[page].get_region(region).get_data()
		if other != pixels:
			var changed := 0
			var delta := 0
			for offset in range(0, pixels.size(), 4):
				var diff := 0
				for channel in 4:
					diff = maxi(diff, absi(pixels[offset + channel] - other[offset + channel]))
				if diff > 0:
					changed += 1
					delta = maxi(delta, diff)
			pixel_changes += changed
			differences[view.actor_id + "/" + label] = {"pixels": changed, "max_delta": delta}
