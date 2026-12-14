extends SceneTree
## T03: full production view with no system input. Fixed scale and synthetic gaze.
const View := preload("res://scripts/garden_guard/s5_typing_view.gd")
const Art := preload("res://scripts/garden_guard/art_library.gd")
const S := Vector2i(268,282)
const CENTER := Vector2(135,135)
var failures: Array[String] = []
var count := 0
var samples := {}
var frames := {}
var view: Control
var surface: SubViewport

func check(condition: bool, message: String) -> void:
	count += 1
	if not condition:
		failures.append(message)

func _initialize() -> void:
	root.unfocusable = true
	run.call_deferred()

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 2 or not args.has("--test-user") or DisplayServer.get_name() == "headless":
		quit(2)
		return
	Engine.max_fps = 60
	root.size = S
	root.position = Vector2i(-4096,-4096)
	surface = SubViewport.new()
	surface.size = S
	surface.transparent_bg = true
	surface.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(surface)
	view = View.new()
	surface.add_child(view)
	var art := Art.new()
	view.setup(art,true,false,ThemeDB.fallback_font,"fog")
	check(view.actor_id == "fog" and view.canvas == S,"native canvas")
	for key in ["body","cloud_left_eye","cloud_right_eye","cloud_blink","cloud_blush","cloud_mouth","expression","sleep","cloud_shadow"]:
		var layer: Dictionary = view.art_layers[key]
		check(layer.texture.get_size() == layer.rect.size * 3.0,"3x import " + key)
	var sequence := [
		["idle",.20,CENTER,false], ["left",.20,Vector2(8,78),false],
		["right",.20,Vector2(260,78),false], ["blink",3.54,CENTER,false],
		["down",.75,CENTER,false], ["up",2.25,CENTER,false],
		["smile",12.30,CENTER,false], ["sleep",27.2,CENTER,false],
		["reduced",.20,CENTER,true], ["still",3.54,Vector2(8,78),true],
		["still_smile",12.30,Vector2(260,78),true], ["still_late",27.2,CENTER,true]]
	var sheet := Image.create(4*S.x,3*S.y,false,Image.FORMAT_RGBA8)
	for slot in sequence.size():
		var spec: Array = sequence[slot]
		var key: String = spec[0]
		await capture(key,spec[1],spec[2],spec[3])
		sheet.blit_rect(frames[key],Rect2i(Vector2i.ZERO,S),Vector2i(slot%4,floori(slot/4.0))*S)
	check(samples.idle.dark > 160 and samples.blink.dark < samples.idle.dark*.5,"open vs closed eyes")
	check(samples.blink.blink and not samples.idle.blink,"scheduled blink")
	check(samples.right.eye_x - samples.left.eye_x > 7.0,"eyes follow horizontal gaze")
	check(samples.down.bottom - samples.up.bottom >= 2,"slight hover")
	check(samples.sleep.sleep == 1.0 and samples.sleep.dark == 0 and frames.sleep.get_pixel(133,80).a < .05
		and frames.sleep.get_pixel(134,133).a > .95 and view.sleep_mix == 0.0,"sleep pose and low motion fallback")
	for key in ["idle","left","right","blink","up","down","smile","reduced"]:
		check(samples[key].bottom < 146 and samples[key].bottom >= 132, "body clear of desk: " + key)
		# Parts not covered by old moving arms: legs, left apron, central keys and mouse.
		for rect in [Rect2i(42,193,200,49),Rect2i(47,150,32,43),Rect2i(119,151,30,39),Rect2i(190,150,44,43)]:
			check(frames[key].get_region(rect).get_data() == frames.idle.get_region(rect).get_data(),"desk "+key+" "+str(rect))
	for key in ["still","still_smile","still_late"]:
		check(frames[key].get_data() == frames.reduced.get_data() and not samples[key].blink,"reduced "+key)
	check(view.set_actor(art,"deepseek"),"switch to chicken")
	view.advance(.05,CENTER,false)
	await RenderingServer.frame_post_draw
	check(view.body_sprites.body.visible and not view.art_layers.has("cloud_left_eye"),"chicken restored")
	check(view.set_actor(art,"fog"),"return to fog")
	await capture("again",.20,CENTER,false)
	check(frames.again.get_data() == frames.idle.get_data(),"no stale clips after switching")
	check(sheet.save_png(args[0].get_base_dir().path_join("face-1x.png")) == OK,"write image")
	var report := FileAccess.open(args[0],FileAccess.WRITE)
	report.store_string(JSON.stringify({"assertions":count,"samples":samples,"failures":failures,
		"engine":Engine.get_version_info().string,"gpu":RenderingServer.get_video_adapter_name()},"\t"))
	report.close()
	print("T03 ",count," checks, failures ",failures)
	quit(0 if failures.is_empty() else 1)

func capture(label: String, elapsed: float, gaze: Vector2, reduced: bool) -> void:
	seed(6101)
	view.reset()
	var ticks := ceili(elapsed/.05)
	for i in ticks:
		view.advance(elapsed/ticks,gaze,reduced)
	await RenderingServer.frame_post_draw
	var im := surface.get_texture().get_image()
	im.convert(Image.FORMAT_RGBA8)
	frames[label] = im
	var bottom := -1 # Sleeping art overlaps the opaque board; do not infer its bottom from alpha.
	var dark := 0
	var xsum := 0
	for y in range(45,181):
		for x in range(99,172):
			var c := im.get_pixel(x,y)
			if c.a > .65 and x >= 120 and x < 152 and label != "sleep" and y < 149:
				bottom = y
			if c.a > .8 and c.r < .55 and y >= 83 and y < 103 and (x < 126 or x > 144):
				dark += 1
				xsum += x
	check(not view.body_sprites.body.visible and not view.body_sprites.expression.visible,"no clipped duplicate " + label)
	var raw := HashingContext.new()
	raw.start(HashingContext.HASH_SHA256)
	raw.update(im.get_data())
	samples[label] = {"dark":dark,"eye_x":snappedf(float(xsum)/maxi(dark,1),.001),
		"bottom":bottom,"clock":snappedf(view.clock,.001),"blink":view.cloud_blinking(),
		"sleep":view.sleep_mix,"rgba256":raw.finish().hex_encode()}
