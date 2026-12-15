extends SceneTree

const AppScene = preload("res://scenes/garden_guard/app.tscn")
const Opening = preload("res://scripts/card_pack/card_pack_opening.gd")
const CardData = preload("res://scripts/card_pack/card_data.gd")
const CardArt = preload("res://scripts/card_pack/card_art.gd")
const CardView = preload("res://scripts/card_pack/card_view.gd")
const Payload = preload("res://scripts/card_pack/pack_payload.gd")
const RewardStyle = preload("res://scripts/card_pack/reward_style.gd")
const Collection = preload("res://scripts/garden_guard/s5_card_collection.gd")
const Model = preload("res://scripts/garden_guard/model.gd")

const Growth = preload("res://scripts/garden_guard/s7_growth_profiles.gd")
var app: Node
var folder: String
var failures := []
var samples := []

func _initialize() -> void:
	call_deferred("run")

func frames(n: int = 5) -> void:
	for i in n: await process_frame

func capture(id: String) -> void:
	await frames()
	await RenderingServer.frame_post_draw
	var pic: Image = app.current_window().get_texture().get_image()
	if pic.save_png(folder.path_join(id + ".png")) != OK: failures.append(id)
	samples.append(id)

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if not "--test-user" in args or DisplayServer.get_name() == "headless":
		quit(2)
		return
	folder = args[0].get_base_dir()
	app = AppScene.instantiate()
	root.add_child(app)
	await frames(14)
	app.preview = true
	app.close_modal()
	Growth.install(app.model,"C",299)
	app.model.state.profile.cleared = app.model.campaign.ids().duplicate()
	app.paused = true
	for level in ["G008","G112","G211"]:
		app.new_mission(false,level)
		app.close_modal()
		app.dismiss_resource_floats()
		app.clear_notice()
		await capture(level)
	var overlap := await cards(false)
	var large_overlap := await cards(true)
	app.model.state.settings.large_text = false
	await frames()
	app.switch_mode("pet")
	await frames()
	for mode in ["play_bubble","play_pinball"]:
		app.model.camp_goals.stop_activity()
		await frames(2)
		if not app.model.camp_goals.start_activity(mode):
			failures.append(mode)
			continue
		app.resize_companion()
		await frames(12)
		app.dismiss_resource_floats()
		var activity: Dictionary = app.model.state.camp.activity
		activity.ready_for = 0.0
		if mode == "play_bubble":
			await capture("bubble")
			var board = app.desktop_view.get_child(0).garden_bubble_view
			board.symbols = true
			app.desktop_view.bubble_symbols = true
			await capture("symbols")
		else:
			for i in 6:
				activity.pinball.mission = i
				activity.pinball.progress = 1 if i in [0,3] else 0
				activity.pinball.seeds = 1
				activity.pinball.crops = 1
				await capture("pin%d" % i)
	var report := FileAccess.open(args[0], FileAccess.WRITE)
	report.store_string(JSON.stringify({"failures":failures,"samples":samples,"overlap":overlap or large_overlap}))
	report.close()
	app.queue_free()
	await frames(2)
	quit(int(not failures.is_empty()))

func cards(large: bool) -> bool:
	app.model.state.settings.large_text = large
	app.reset_modal(app.root)
	var opening := Opening.new()
	app.modal.add_child(opening)
	app.card_stage = true
	app.card_opening = opening
	opening.reduced_motion = true
	opening.set_dex_context(func(): return app.model.state.profile,app.art.card_portrait,large)
	opening.set_coin_balance(24300)
	var payload := Payload.new()
	payload.pack_id = &"garden_detail"
	var ids := ["fog","bell","longneck","claude","herb_snail"] if large else ["bigmouth","healer","longneck","mushroom","roller"]
	if large:
		payload.meta = {"title": Collection.PACKS.normal.name, "price": Collection.PACKS.normal.price,
			"coin_total": 4500, "new_ids": ids}
	for id in ids:
		var entry: Dictionary = Collection.catalog().filter(func(row):return row.id == id)[0]
		var card = Collection.make_card(entry, 2, app.art)
		card.coin_value = 900
		payload.cards.append(card)
	if not opening.open_pack(payload): failures.append("open")
	opening.skip_to_results()
	await frames(10)
	app.clear_notice()
	app.notify("成就达成 · 小院开场")
	await capture("large" if large else "cards")
	var notice: Rect2 = app.toast_back.get_global_rect()
	var overlap: bool = notice.intersects(opening._reward_header.get_global_rect())
	var caption := opening.find_child("CardAlbumCaption", true, false)
	if not app.toast_back.is_visible_in_tree() or caption == null or not caption.is_visible_in_tree():
		failures.append("missing achievement or caption")
	else:
		for item in caption.get_children():
			if item.is_visible_in_tree() and notice.intersects(item.get_global_rect()):
				overlap = true
	print("DETAIL_HEADER_OR_CAPTION_OVERLAP ",overlap)
	if overlap and not "--before" in OS.get_cmdline_user_args(): failures.append("notice")
	app.clear_notice()
	app.close_modal()
	await frames()
	return overlap
