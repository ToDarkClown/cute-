extends SceneTree
## 试衣间实景取证：仅在隔离启动器下运行，-- <report.json> wear_guard|wear_enemy|wear_small [--actors=fog,bell] --test-user
## 商品与页签走本窗口鼠标事件；下拉框用真实 item_selected 回调，不操纵系统弹出菜单。
## 默认朝向是商城实况。镜像为当前预览精灵 flip_h 的附加回归，不是新增的商城入口。
const Scene = preload("res://scenes/garden_guard/app.tscn")
class NoKeys extends "res://scripts/garden_guard/s5_boss_key.gd":
	func start(_binding: Array, _window: Window) -> void:
		pass
class NoTyping extends "res://scripts/garden_guard/s5_typing_input.gd":
	func supported() -> bool:
		return false

const GUARDS := ["fog", "bell", "deepseek", "claude", "mushroom", "bigmouth", "healer", "longneck"]
const ENEMIES := ["slime", "armadillo", "shell_thrower", "shell_slime", "roller", "sprout_slime",
	"herb_snail", "burrow_mole", "slimelet", "clover_medic", "wind_hare", "brass_beetle", "frost_moth"]
# 名单用于小窗复现和挑选完整窗口照；主两批实际遍历当前整个商城所有头部商品。
const SERIES := {
	"fog": ["winter_beanie", "fog_fieldwear", "shell_ornament"],
	"bell": ["chestnut_cap", "shell_ornament"],
	"deepseek": ["tulip_hat", "deepseek_fieldwear"],
	"claude": ["harbor_cap", "straw_hat"],
	"mushroom": ["mushroom_fieldwear", "berry_beret"],
	"slime": ["leaf_cap"], "shell_thrower": ["shell_thrower_court_cap"],
	"burrow_mole": ["burrow_mole_fieldwear"], "wind_hare": ["wind_hare_twilight"],
}

var app: Node
var shop: Control
var sprite: AnimatedSprite2D
var mode := ""
var report := ""
var folder := ""
var render := false
var actors := PackedStringArray()
var assertions := 0
var failures := []
var catalog := {}
var fitted := {}
var evidence := []
var files := []
var samples := {}
var warnings := []
var preview_profile := {}
var started := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> bool:
	assertions += 1
	if not ok:
		print("FAIL ", message)
		failures.append(message)
	return ok

func settle(count: int = 3) -> void:
	for _i in count:
		await process_frame

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or "--test-user" not in args or not args[0].is_absolute_path() or args[0].get_extension() != "json":
		quit(2)
		return
	report = args[0]
	mode = args[1] if args.size() > 1 and not args[1].begins_with("--") else "wear_guard"
	if mode not in ["wear_guard", "wear_enemy", "wear_small"]:
		quit(2)
		return
	for arg in args:
		if arg.begins_with("--actors="):
			actors = arg.trim_prefix("--actors=").split(",", false)
	started = Time.get_ticks_msec()
	render = DisplayServer.get_name() != "headless"
	folder = report.get_base_dir().path_join(mode + "_shots")
	if render:
		check(DirAccess.make_dir_recursive_absolute(folder) == OK, "screenshot folder")
	app = Scene.instantiate()
	app.boss_key = NoKeys.new()
	app.typing_input = NoTyping.new()
	app.store.folder = "user://s7_wear_%s" % Time.get_ticks_usec()
	root.add_child(app)
	await settle(12)
	app.set_process(false)
	app.close_modal()
	app.clear_notice()
	if not check(app.boss_key.runner.is_empty() and app.typing_input.worker == null and not app.store.blocked, "isolated clean profile, no input bridge"):
		await finish()
		return
	if render:
		var expected := Vector2i(960, 540) if mode == "wear_small" else Vector2i(1280, 720)
		root.size = expected
		await settle(6)
		check(root.size == expected, "requested window size %s, actual %s" % [expected, root.size])
	scan()
	await press(app.main_view.get_node("CosmeticShopButton"))
	var deadline := Time.get_ticks_msec() + 6000
	while not app.shop_open() and Time.get_ticks_msec() < deadline:
		await process_frame
	if check(app.shop_open(), "main navigation opens storefront"):
		await settle(5)
		shop = app.shop_view
		sprite = shop.preview_sprite
		preview_profile = app.model.state.profile.duplicate(true)
		if mode != "wear_enemy":
			await section("guardian", GUARDS)
		if mode != "wear_guard":
			await section("monster", ENEMIES)
		check(not fitted.is_empty(), "at least one fitting performed")
		for id in actors:
			check(fitted.has(id), "requested actor reached: " + id)
		check(app.model.state.profile == preview_profile, "preview does not change the profile, wallet or equipped outfit")
		app.close_modal()
		await settle()
		check(not app.shop_open() and app.model.state.profile == preview_profile, "closing storefront leaves profile unchanged")
	await finish()

func scan() -> void:
	var store = app.model.cosmetic_shop
	var names: Array = store.targets.duplicate()
	var total := {"guardian": 0, "monster": 0, "outfits_only": 0}
	for actor in names:
		var scope := "guardian" if actor in store.guardians else "monster"
		var heads := []
		var skins := []
		for item in store.items:
			if actor in item.targets:
				if item.slot == "head":
					heads.append(item.id)
				elif item.slot == "skin":
					skins.append(item.id)
		total[scope] += heads.size()
		if heads.is_empty():
			total.outfits_only += 1
			check(actor in app.model.Balance.SUPPORT_ENEMIES and not skins.is_empty(), str(actor) + " full skin only")
		check(not catalog.has(actor), str(actor) + " unique shop target")
		catalog[actor] = {"scope":scope, "heads":heads, "skins":skins}
	check(names.size() == 21 and store.guardians.size() == 8, "8 shop guardians + 13 shop enemies")
	check(total.guardian == 70 and total.monster == 61 and total.outfits_only == 4, "70/61 head pairs and four support skins")
	for actor in GUARDS + ENEMIES:
		check(actor in catalog and catalog[actor].scope == ("guardian" if actor in GUARDS else "monster"), "actor category " + actor)

func press(control: Control) -> void:
	if not check(is_instance_valid(control) and control.is_visible_in_tree(), "visible button"):
		return
	var point := control.get_global_rect().get_center()
	var motion := InputEventMouseMotion.new()
	motion.position = point
	motion.global_position = point
	motion.relative = Vector2.ONE
	control.get_window().push_input(motion, true)
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		e.position = point
		e.global_position = point
		e.pressed = down
		control.get_window().push_input(e, true)
	await settle(3)

func choose(picker: OptionButton, value: String) -> bool:
	for index in picker.item_count:
		if picker.get_item_metadata(index) == value:
			picker.select(index)
			picker.item_selected.emit(index)
			return true
	return check(false, "missing option " + value)

func section(scope: String, expected: Array) -> void:
	await press(shop.scope_buttons[scope])
	if not check(shop.scope == scope, "switch to " + scope):
		return
	var listed := []
	for index in shop.targets.item_count:
		listed.append(shop.targets.get_item_metadata(index))
	check(listed.size() == expected.size() and expected.all(func(id):return listed.count(id) == 1), "complete dropdown: " + scope)
	for actor in expected:
		if not actors.is_empty() and actor not in actors:
			continue
		if mode == "wear_small" and not SERIES.has(actor):
			continue
		if not catalog.has(actor) or not choose(shop.targets, actor):
			continue
		await settle()
		if not check(shop.target == actor and shop.preview_actor_sprite() == sprite and sprite.visible, actor + " preview active"):
			continue
		var row: Dictionary = catalog[actor]
		var products: Array = row.skins if row.heads.is_empty() else row.heads
		if mode == "wear_small":
			products = SERIES[actor]
		samples.clear()
		fitted[actor] = []
		for id in products:
			await try_on(actor, id)
		check(fitted[actor] == products, actor + " all assigned products visited")
		check(app.model.state.profile == preview_profile, actor + " preview only")
		print("wear ", actor, " ", fitted[actor].size(), "/", products.size(), " elapsed_ms=", Time.get_ticks_msec() - started)

func try_on(actor: String, id: String) -> void:
	var key := actor + "__" + id
	var tile: Button = shop.grid.find_child("Product_" + id, false, false)
	if not check(tile != null and not tile.disabled, key + " listed"):
		return
	sprite.flip_h = false
	if shop.preview_action != "":
		choose(shop.clip_picker, "")
	shop.scroll.ensure_control_visible(tile)
	await settle(2)
	if not check(shop.scroll.get_global_rect().has_point(tile.get_global_rect().get_center()), key + " product center reachable"):
		return
	await press(tile)
	var item: Dictionary = app.model.cosmetic_shop.by_id[id]
	if not check(shop.selected.get("id") == id and shop.draft().get(item.slot) == id and not shop.comparing, key + " actual try-on"):
		return
	var rig: Node = sprite.get_meta("cosmetic_rig") if sprite.has_meta("cosmetic_rig") else null
	if item.slot == "head":
		if not check(is_instance_valid(rig) and rig.body == sprite and is_instance_valid(rig.head) and rig.head.is_visible_in_tree() and rig.head.texture != null, key + " live attachment"):
			return
	else:
		check(sprite.sprite_frames == app.cosmetic_visuals.frames(actor, shop.preview_context(), shop.draft()), key + " full skin")
		check(not is_instance_valid(rig) or not is_instance_valid(rig.head) or not rig.head.visible, key + " no previous actor's hat")
	check(shop.preview_area.get_global_rect().has_area() and shop.get_global_rect().grow(1).encloses(shop.preview_area.get_global_rect()), key + " preview within window")
	check("试穿" in shop.fitting_status.text, key + " pending, not purchased")
	fitted[actor].append(id)
	var feature: bool = id in SERIES.get(actor, [])
	var hero: bool = feature or fitted[actor].size() == 1
	if not check(sprite.animation == &"idle" and sprite.frame == 0 and not sprite.is_playing(), key + " still frame"):
		return
	await record(actor, item, false, hero)
	var options := ["walk", "celebrate", "held"] if actor in GUARDS else ["move", "attack", "support_cast", "hurt", "support_windup"]
	var clips := []
	for name in options:
		if sprite.sprite_frames.has_animation(name) and sprite.sprite_frames.get_frame_count(name) > 0:
			clips.append(name)
	if not check(not clips.is_empty(), key + " valid motion"):
		return
	# 每件都查行走/移动及其镜像；每个角色至少一件再查另一个独立动作。
	for i in mini(2 if hero else 1, clips.size()):
		var clip: String = clips[i]
		if not choose(shop.clip_picker, clip):
			continue
		if not check(sprite.animation == StringName(clip) and shop.preview_action == clip, key + " selected " + clip):
			continue
		sprite.pause()
		var frame := floori(sprite.sprite_frames.get_frame_count(clip) * 0.5)
		sprite.set_frame_and_progress(frame, 0.0)
		await settle(1)
		await record(actor, item, false, false)
		var base := Transform2D.IDENTITY
		if item.slot == "head":
			base = rig.head.transform
		sprite.flip_h = true
		await settle(2)
		check(sprite.animation == StringName(clip) and sprite.frame == frame and sprite.flip_h, key + " fixed frame mirrored: " + clip)
		if item.slot == "head":
			var mirrored: Transform2D = rig.head.transform
			var flip := Vector2(-1, 1)
			check(mirrored.origin.distance_to(base.origin * flip) < .25 and mirrored.x.distance_to(base.x * flip) < .02 and mirrored.y.distance_to(base.y * flip) < .02, key + " transform mirror " + clip)
		await record(actor, item, true, false)
		sprite.flip_h = false
	choose(shop.clip_picker, "")

func record(actor: String, item: Dictionary, mirror: bool, full: bool) -> void:
	var dir := "flip" if mirror else "native"
	var name := "%s__%s__%s_%02d_%s" % [actor, item.id, sprite.animation, sprite.frame, dir]
	var row := {"actor":actor, "product":item.id, "name":item.name, "kind":item.kind, "slot":item.slot,
		"clip":str(sprite.animation), "frame":sprite.frame, "mirror":mirror, "context":shop.preview_context()}
	if item.slot == "head":
		var rig: Node = sprite.get_meta("cosmetic_rig")
		check(rig.head.visible and rig.head.transform.is_finite() and absf(rig.head.transform.determinant()) > .000001, name + " finite placement")
		row["contact"] = contact(rig.head, name)
	if render:
		await RenderingServer.frame_post_draw
		var src := root.get_texture().get_image()
		if not check(src != null and not src.is_empty(), name + " viewport read"):
			return
		var ratio := Vector2(src.get_size()) / root.get_visible_rect().size
		var bounds: Rect2 = shop.preview_area.get_global_rect()
		var area := Rect2i(Vector2i((bounds.position * ratio).round()), Vector2i((bounds.size * ratio).round()))
		if not check(Rect2i(Vector2i.ZERO, src.get_size()).encloses(area) and area.has_area(), name + " preview fits image"):
			return
		var path := name + ".png"
		if check(src.get_region(area).save_png(folder.path_join(path)) == OK, name + " save crop"):
			files.append(path)
			row["file"] = path
			row["rect"] = [area.position.x, area.position.y, area.size.x, area.size.y]
		if full:
			var window := "%s__%dx%d.png" % [name, src.get_width(), src.get_height()]
			if check(src.save_png(folder.path_join(window)) == OK, name + " save window"):
				files.append(window)
				row["window"] = window
	evidence.append(row)

func decode(texture: Texture2D) -> Image:
	var key := texture.get_instance_id()
	if not samples.has(key):
		var image := texture.get_image()
		if image == null or image.is_empty():
			return null
		if image.is_compressed() and image.decompress() != OK:
			return null
		samples[key] = image
	return samples[key]

# 用配饰非透明区在当前局部坐标下采样身体覆盖程度。只用于标可疑帧，不捏造“审美合格”。
func contact(head: Sprite2D, name: String) -> Dictionary:
	var body_tex := sprite.sprite_frames.get_frame_texture(sprite.animation, sprite.frame)
	var body := decode(body_tex)
	var piece := decode(head.texture)
	if body == null or piece == null:
		warnings.append(name + ": no readable texture")
		return {}
	var size := body_tex.get_size()
	var rect := head.get_rect()
	var area := Rect2(Vector2.ZERO, shop.preview_area.size)
	var min_pt := Vector2(INF, INF)
	var max_pt := -min_pt
	var ink := 0
	var attached := 0
	var clipped := 0
	var center := Vector2.ZERO
	for iy in 36:
		for ix in 36:
			var uv := (Vector2(ix, iy) + Vector2(.5, .5)) / 36.0
			var texel := Vector2i(uv * Vector2(piece.get_size()))
			if piece.get_pixelv(texel).a < .40:
				continue
			if head.flip_h:
				uv.x = 1 - uv.x
			if head.flip_v:
				uv.y = 1 - uv.y
			var pos: Vector2 = head.transform * (rect.position + rect.size * uv)
			min_pt = min_pt.min(pos)
			max_pt = max_pt.max(pos)
			center += pos
			ink += 1
			if not area.has_point(sprite.transform * pos):
				clipped += 1
			var p := (pos - sprite.offset) / size
			if sprite.centered:
				p += Vector2(.5, .5)
			if sprite.flip_h:
				p.x = 1.0 - p.x
			if sprite.flip_v:
				p.y = 1.0 - p.y
			if p.x >= 0 and p.x < 1 and p.y >= 0 and p.y < 1:
				var point := Vector2i(p * Vector2(body.get_size()))
				if body.get_pixelv(point).a >= .40:
					attached += 1
	if ink == 0:
		warnings.append(name + ": no head alpha samples")
		return {}
	var fraction := float(attached) / ink
	if fraction < .03 or clipped > 0:
		warnings.append(name + ": inspect low overlap or viewport crop")
	var normalized := center * (128.0 / (size.x * ink))
	return {"samples":ink, "covered":attached, "coverage":snappedf(fraction, .001), "outside":clipped,
		"cx128":snappedf(normalized.x, .01), "cy128":snappedf(normalized.y, .01),
		"width128":snappedf((max_pt.x - min_pt.x) * 128.0 / size.x, .01), "behind":head.show_behind_parent}

func finish() -> void:
	check(app.boss_key.runner.is_empty() and app.typing_input.worker == null, "input bridges remained off")
	var pairs := 0
	for actor in fitted:
		pairs += fitted[actor].size()
	var data := {"assertions":assertions, "failures":failures, "mode":mode, "native":render, "size":[root.size.x, root.size.y],
		"catalog":catalog, "fitted":fitted, "pairs":pairs, "frames":evidence, "shots":files, "warnings":warnings,
		"elapsed_ms": Time.get_ticks_msec() - started, "folder":folder,
		"limits":"Root window events for tabs and products, OptionButton signal for choices; flip_h is rig-only. Alpha overlap is diagnostic, not visual approval."}
	var out := FileAccess.open(report, FileAccess.WRITE)
	if out != null:
		out.store_string(JSON.stringify(data, "  "))
		out.close()
	else:
		failures.append("cannot write report")
	print("wear ", mode, ": ", assertions, " checks, ", failures.size(), " failures, ", pairs, " products, ", evidence.size(), " frames, ", files.size(), " shots")
	samples.clear()
	# 原生截图结束后先停流，给音频线程留出释放播放实例的时间，再移除场景。
	if render and is_instance_valid(app.audio):
		app.audio.stop_all()
		await create_timer(0.18, true, false, true).timeout
	app.queue_free()
	await settle()
	quit(0 if failures.is_empty() else 1)
