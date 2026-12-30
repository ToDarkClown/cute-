extends SceneTree
## Headless presentation cadence test; not a GPU frame-time benchmark.
const Rig = preload("res://scripts/garden_guard/s5_cosmetic_rig.gd")
const Skins = preload("res://scripts/garden_guard/m18_abstract_skins.gd")

var failed: Array[String] = []
var rows := {}

func test(ok: bool, label: String) -> void:
	rows[label] = ok
	if not ok:
		failed.append(label)

func _initialize() -> void:
	if "--test-user" not in OS.get_cmdline_user_args() or DisplayServer.get_name() != "headless":
		quit(2)
		return
	call_deferred("run")

func run() -> void:
	var body := AnimatedSprite2D.new()
	body.sprite_frames = Skins.build_actor_frames("bigmouth", "m18_skin_corgi_stickdog", "life")
	body.animation = &"idle"
	root.add_child(body)
	var rig := Rig.new()
	root.add_child(rig)
	rig.set_process(false)
	rig.bind(body, {})
	rig.equip_m18({"weather_fx":"m18_weather_storm"})
	rig.sync_pose()
	for calm in [true, false]:
		rig.m18_low_power_idle = calm
		var previous: float = rig.m18_fx.clock
		var start_clock := previous
		var advances := 0
		for i in 60:
			rig._process(1.0 / 60.0)
			# Same-frame pose notifications (still update the non-M18 head).
			rig.sync_pose()
			if rig.m18_fx.clock > previous:
				advances += 1
				previous = rig.m18_fx.clock
		test(advances == (15 if calm else 60), "phase advances @60Hz calm=%s: %d" % [calm, advances])
		test(is_equal_approx(previous - start_clock, 1.0), "no idle time lost calm=%s" % calm)
	rig.m18_low_power_idle = true
	body.flip_h = true
	rig.sync_pose()
	test(rig.m18_fx.flip_x == -1.0, "turn bypasses idle gate immediately")
	body.free()
	rig.free()
	var result := {"passed":failed.is_empty(), "checks":rows, "failures":failed}
	var args := OS.get_cmdline_user_args()
	if args.size() > 0 and args[0].ends_with(".json"):
		var file := FileAccess.open(args[0],FileAccess.WRITE)
		if file != null:
			file.store_string(JSON.stringify(result, "  "))
	print("M18 idle cadence ", JSON.stringify(result))
	quit(0 if failed.is_empty() else 1)
