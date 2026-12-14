extends SceneTree
## Real G053 deployment, with just the selected wave's moth advanced to a sample spot.
## The clock is stepped here so native captures and headless checks see the same poses.
const Scene := preload("res://scenes/garden_guard/app.tscn")
class NoKeys extends "res://scripts/garden_guard/s5_boss_key.gd":
	func start(_binding: Array, _window: Window) -> void:
		pass
class NoTyping extends "res://scripts/garden_guard/s5_typing_input.gd":
	func supported() -> bool:
		return false

var app: Node
var failures: Array[String] = []
var checks := 0
var images: Array[String] = []
var report: String

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)
		printerr(message)

func capture(label: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(report.get_base_dir().path_join(label+".png")) == OK, label)
	images.append(label)

func atlas(s: AnimatedSprite2D, look: String, pose: String) -> void:
	check(s.animation == pose and s.sprite_frames.has_animation(pose), look+" pose "+pose)
	var cell := s.sprite_frames.get_frame_texture(pose, 0) as AtlasTexture
	check(cell != null and cell.atlas.resource_path.ends_with("/"+look+"_"+pose+".png"), look+" sheet "+pose)
	check(s.position.is_equal_approx(Vector2(0, -62*s.scale.y)), look+" sole "+pose)
	if pose != "move" or not cell:
		return
	var frames := s.sprite_frames
	check(frames.get_frame_count(&"move")==42 and frames.get_animation_speed(&"move")==60.0
		and frames.get_animation_loop(&"move"), "unchanged flight clock")
	var texture: Image
	if DisplayServer.get_name()=="headless":
		# Dummy rendering has no imported GPU readback. Audit the registered
		# source pixels here; native runs must use the loaded .ctex below.
		texture = Image.new()
		check(texture.load_png_from_buffer(FileAccess.get_file_as_bytes(cell.atlas.resource_path))==OK, "read source pixels")
	else:
		texture = cell.atlas.get_image()
	if texture == null or texture.is_empty():
		check(false, "missing texture: import the source atlas")
		return
	if texture.is_compressed():
		texture.decompress()
	var edges: Array[int] = []
	for i in 42:
		var frame := frames.get_frame_texture(&"move",i) as AtlasTexture
		var rect := Rect2i((i%8)*192, floori(i/8.0)*192,192,192)
		check(frame.atlas==cell.atlas and Rect2i(frame.region)==rect, "atlas cell "+str(i))
		var ink := texture.get_region(rect).get_used_rect()
		check(ink.has_area() and Rect2i(8,8,176,176).encloses(ink) and ink.end.y in range(149,158), "unclipped "+str(i))
		edges.append(ink.end.x)
	# An unrefreshed .ctex has the old single, small *opposite* excursion.
	check(edges[16]-edges[5]>=20 and edges[37]-edges[26]>=20, "two independent fan strokes: refresh stale import")
	check(absi(edges[41]-edges[0]) <= 6, "seam into frame zero")

func sample(look: String) -> void:
	var m = app.model
	var board = app.main_view
	m.state.settings.reduced_motion = false
	if look != "frost_moth":
		m.cosmetic_shop.install(m.state.profile)
		m.state.profile.cosmetics.equipped["frost_moth"] = {"skin":look}
	app.new_mission(false,"G053")
	app.close_modal()
	app.clear_notice()
	var b: Dictionary = m.state.battle
	var spawn: Dictionary = {}
	for wave in b.balance_level.waves:
		for item in wave.spawns:
			if item.enemy == "frost_moth":
				spawn = item.duplicate(true)
				break
		if not spawn.is_empty():
			break
	# G053's first three authored pads are beside lanes 0, 1 and 2 respectively.
	var pad := int(spawn.get("lane", 0))
	check(b.level=="G053" and not spawn.is_empty() and m.place("bigmouth",pad) and m.start_wave(), "G053 teaching wave and deployment")
	if spawn.is_empty() or b.phase!="battle":
		return
	spawn.distance = 238.0
	m.combat.spawn(spawn)
	var e: Dictionary = b.enemies.back()
	var initial: float = e.distance
	m.combat.move_enemies()
	check(is_equal_approx(e.distance-initial, m.combat.speed(e)*m.STEP), "motion does not drive map speed")
	var distance: float = e.distance
	m.pose(e,"move",2)
	app.paused = false
	board.sync_actors()
	var v = board.nodes[e.id]
	var s: AnimatedSprite2D = v.sprite
	atlas(s,look,"move")
	var moving := s.frame
	for n in 8:
		await process_frame
	check(s.frame != moving and s.speed_scale > 0.0 and e.distance==distance, "presentation advances independently")
	m.state.settings.reduced_motion = true
	board.sync_actors()
	for n in 2:
		await process_frame
	var frozen := s.frame
	for n in 4:
		await process_frame
	check(s.frame==frozen and is_zero_approx(s.speed_scale), "reduced motion holds the pose")
	m.state.settings.reduced_motion = false
	app.paused = true
	board.sync_actors()
	await process_frame
	var pivot := s.position
	var facing := s.flip_h
	for frame in [5,16]:
		s.set_frame_and_progress(frame, 0.0)
		s.flip_h = facing
		await capture(look+"_"+str(frame))
		s.flip_h = not facing
		await capture(look+"_"+str(frame)+"_mirror")
		check(s.position==pivot and s.frame==frame and e.distance==distance, "frozen frame and facing keep pivot")
	s.flip_h = facing
	# Resolve a real lock from the authored lane at the position nearest to the pad.
	var best := INF
	var cast_distance := 0.0
	for j in range(0, floori(m.path_length(e.lane)), 3):
		e.distance = float(j)
		var gap: float = m.enemy_position(e).distance_to(m.pad_position(pad))
		if gap < best:
			best = gap
			cast_distance = e.distance
	e.distance = cast_distance
	b.tick = e.cast_ready
	m.combat.support_casts([])
	board.sync_actors()
	check(e.cast_at>b.tick and board.battle_fx.has_warning(e.id), "freeze warning started")
	if e.cast_at>b.tick:
		atlas(s,look,"support_windup")
		await capture(look+"_warning")
		b.tick = e.cast_at
		m.combat.support_casts([])
		board.sync_actors()
		atlas(s,look,"support_cast")
		check("frozen" in board.nodes[b.guardians[0].id].statuses, "freeze hits the target")
	m.pose(e,"hurt",2)
	board.sync_actors()
	atlas(s,look,"hurt")
	check(s.position==pivot, "hurt and cast use the same root")

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size()<2 or args[0].begins_with("--") or "--test-user" not in args or "--preview" in args:
		quit(2)
		return
	report = args[0]
	Engine.max_fps = 60
	app = Scene.instantiate()
	app.boss_key = NoKeys.new()
	app.typing_input = NoTyping.new()
	root.add_child(app)
	for n in 12:
		await process_frame
	check(app.store.folder=="user://test_garden_guard_s5" and app.boss_key.runner.is_empty()
		and app.typing_input.worker==null and not app.store.blocked, "isolated profile; no input bridge")
	app.close_modal()
	app.set_process(false)
	app.preview = true # Synthetic spawns and try-on never persist.
	for stage in app.model.campaign.predecessors("G053"):
		if stage not in app.model.state.profile.cleared:
			app.model.state.profile.cleared.append(stage)
			app.model.unlock_clear(stage)
	await sample("frost_moth")
	await sample("frost_moth_pearl")
	app.audio.stop_all()
	app.queue_free()
	await process_frame
	var f := FileAccess.open(report,FileAccess.WRITE)
	f.store_string(JSON.stringify({"assertions":checks,"failures":failures,"screens":images},"\t"))
	f.close()
	print("G053 flight checks: ",checks,", errors: ",failures.size())
	quit(int(not failures.is_empty()))
