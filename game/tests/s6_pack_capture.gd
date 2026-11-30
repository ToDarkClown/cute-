extends SceneTree
## S6 evidence for the card-pack cabinet: the reward summary copy and the
## surround. Mounted in the main window because the companion window is not
## available in this session. Nothing here touches the real settlement path.
## Run: godot --path game --script res://tests/s6_pack_capture.gd -- <report.json>

const Opening = preload("res://scripts/card_pack/card_pack_opening.gd")
const Collection = preload("res://scripts/garden_guard/s5_card_collection.gd")

var app: Node
var folder := ""
var failures: Array[String] = []
var shots := 0

func _initialize() -> void:
	call_deferred("run")

func frames(count: int = 4) -> void:
	for i in range(count):
		await process_frame

func shoot(label: String) -> void:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	if image == null:
		failures.append("capture " + label)
		return
	image.save_png(folder.path_join(label + ".png"))
	shots += 1

func _mount() -> Control:
	var opening: Control = Opening.new()
	opening.reduced_motion = false
	opening.buy_hook = func(_style): return true
	opening.settle_hook = func(payload):
		var total := 0
		for card in payload.cards:
			total += int(card.coin_value)
		payload.meta.coins_awarded = total
		return total
	opening.set_coin_balance(app.model.state.profile.coins)
	opening.set_dex_context(func(): return app.model.state.profile, app.art.card_portrait, false)
	opening.guardian_order = app.model.guardian_ids_by_food()
	app.root.add_child(opening)
	return opening

func run() -> void:
	var args := OS.get_cmdline_user_args()
	var report: String = args[0]
	folder = report.get_base_dir()
	DirAccess.make_dir_recursive_absolute(folder)
	root.size = Vector2i(1280, 720)
	app = load("res://scenes/garden_guard/app.tscn").instantiate()
	app.store.folder = "user://s6_pack_%d" % Time.get_ticks_msec()
	root.add_child(app)
	await frames(12)
	app.close_modal()
	app.model.state.profile.coins = 40000
	app.main_view.hide()

	var items: Array = []
	for style in Collection.PACKS:
		items.append(Collection.stand_item(style, app.model.state.profile.card_pity[style]))

	var opening: Control = _mount()
	opening.open_stand(items)
	await frames(20)
	await shoot("pack_stand")
	opening.free()
	await frames(4)

	# Open the middle pack and jump to the settled reward header.
	opening = _mount()
	var payload = Collection.collect(app.model, app.art, "normal", &"s6_capture_pack")
	if not opening.open_pack(payload, Vector2.INF):
		failures.append("open_pack rejected the payload")
	await create_timer(1.4).timeout
	opening._show_results()
	await create_timer(3.4).timeout
	opening._show_reward_summary(opening._received_value() - opening._pack_cost(), true)
	await frames(6)
	await shoot("pack_result")

	var output := FileAccess.open(report, FileAccess.WRITE)
	output.store_string(JSON.stringify({"failures": failures, "frames": shots,
		"price": int(payload.meta.price), "value": int(payload.meta.coin_total),
		"summary": opening._reward_details.text, "title": opening._reward_title.text}))
	output.close()
	print("S6_PACK ", shots, " frames ", JSON.stringify(failures))
	app.audio.stop_all()
	app.queue_free()
	await frames(2)
	quit(0 if failures.is_empty() else 1)
