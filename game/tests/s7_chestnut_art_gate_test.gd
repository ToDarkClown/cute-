extends SceneTree

const Scene = preload("res://scenes/garden_guard/app.tscn")
const ShopView = preload("res://scripts/garden_guard/s5_shop_view.gd")
const Balance = preload("res://scripts/garden_guard/s5_balance.gd")

class NoKeys extends "res://scripts/garden_guard/s5_boss_key.gd":
	func start(_binding: Array, _window: Window) -> void: pass
class NoTyping extends "res://scripts/garden_guard/s5_typing_input.gd":
	func supported() -> bool: return false

var assertions := 0
var failures: Array[String] = []
var images := {}
var formal_schedule := false

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, what: String) -> void:
	assertions += 1
	if not ok:
		failures.append(what)
		push_error(what)

func is_listed(view: Control, id: String) -> bool:
	for i in view.targets.item_count:
		if view.targets.get_item_metadata(i)==id:
			return true
	return false

func has_label(node: Node,name: String) -> bool:
	if node is Label and node.text==name:return true
	for child in node.get_children():
		if has_label(child,name):return true
	return false

func capture(name: String) -> void:
	if DisplayServer.get_name()=="headless":return
	for i in 3:await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var path:=OS.get_cmdline_user_args()[0].get_base_dir().path_join(name+".png")
	if image!=null and not image.is_empty() and image.save_png(path)==OK:
		images[name]=path

func live_g021(app: Node) -> void:
	if DisplayServer.get_name()=="headless" or not formal_schedule:
		return
	var m: RefCounted=app.model
	var b: Dictionary=m.state.battle
	b.grown_waves=[0]
	b.food=14
	check(m.place("bigmouth",5),"place real G021 defender for visual trace")
	app.refresh_active_views()
	for i in 4:await process_frame
	app.main_view.start.pressed.emit()
	check(b.phase=="battle","real Start button begins authored G021 W2")
	var seen_aim:=false
	var seen_burn:=false
	for i in 280:
		if b.phase!="battle" or not app.combat_step():break
		var e: Dictionary={}
		for unit in b.enemies:
			if unit.actor==Balance.CHESTNUT:
				e=unit
				break
		if not seen_aim and not e.is_empty() and e.get("ember_at",-1)>b.tick:
			app.main_view.sync_actors()
			await capture("g021-chestnut-windup")
			seen_aim=true
		if not seen_burn and not e.is_empty() and b.guardians.any(func(g):return g.get("ember_until",-1)>b.tick):
			app.main_view.sync_actors()
			await capture("g021-chestnut-burn")
			seen_burn=true
			break
	check(seen_aim and seen_burn and app.main_view.chestnut_cues.visible,"authored G021 draws windup, visible chestnut and burn status")

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.has("--test-user") or args.size()<2:
		quit(2)
		return
	var frames: Dictionary=Balance.chestnut().frames
	var stock_id: String=Balance.chestnut().item.id
	var stock_name: String=Balance.chestnut().enemy.name
	var default_key: String=Balance.CHESTNUT+"/default/battle"
	var actual_path: String=frames[default_key]
	# Simulate a partially synced machine in this process only; neither the
	# real resource files nor any player save is renamed or overwritten.
	var unavailable := actual_path.get_basename() + ".unavailable-test-fixture.tres"
	check(not ResourceLoader.exists(unavailable), "still a missing frame-set fixture")
	frames[default_key]=unavailable
	Balance.chestnut_art_confirmed=false
	var app: Node=Scene.instantiate()
	app.boss_key=NoKeys.new()
	app.typing_input=NoTyping.new()
	root.add_child(app)
	for i in 12:await process_frame
	app.set_process(false)

	var shop: RefCounted=app.model.cosmetic_shop
	check(app.store.folder=="user://test_garden_guard_s5","isolated normal game profile")
	check(shop.by_id.has(stock_id) and Balance.CHESTNUT in shop.targets,"internal IDs retained despite unavailable art")
	check(not Balance.chestnut_art_ready() and not shop.target_visible(Balance.CHESTNUT),"missing art is not playable merchandise")
	check(app.art.portrait(Balance.CHESTNUT)==null and app.cosmetic_visuals.item_texture(stock_id)==null,"safe missing portrait and item art")
	var profile: Dictionary=app.model.state.profile.duplicate(true)
	var before: int=profile.coins
	check(not shop.purchase(profile,stock_id).is_empty() and profile.coins==before and not stock_id in profile.cosmetics.owned,"cannot buy and no charge while missing")
	profile.cosmetics.owned.append(stock_id)
	profile.cosmetics.equipped[Balance.CHESTNUT]={"skin":stock_id}
	check(shop.validate(profile).is_empty(),"previously bought/equipped skin stays valid on unsynced host")

	var codex := VBoxContainer.new()
	root.add_child(codex)
	app.build_codex_content(codex)
	check(not has_label(codex,stock_name) and has_label(codex,Balance.shell_thrower().enemy.name),"normal guide still loads and only hides missing character")
	codex.queue_free()
	var view: Control=ShopView.new()
	root.add_child(view)
	view.setup(app)
	view.change_scope("monster")
	check(not is_listed(view,Balance.CHESTNUT) and is_listed(view,Balance.SHELL_THROWER),"monster shop still loads existing items, hides missing category")
	view.queue_free()

	frames[default_key]=actual_path
	# Only this test changed the declared path. A real import fills the
	# existing path instead, so its shared visual-library binding is stable.
	app.cosmetic_visuals.config.frames[default_key]=actual_path
	var actual_ready:=Balance.chestnut_art_ready()
	if actual_ready:
		check(shop.target_visible(Balance.CHESTNUT) and app.art.portrait(Balance.CHESTNUT)!=null
			and app.cosmetic_visuals.item_texture(stock_id)!=null,"restored real resources reveal stock without recreating profile")
		codex=VBoxContainer.new()
		root.add_child(codex)
		app.build_codex_content(codex)
		check(has_label(codex,stock_name),"real guide renders newly available chestnut")
		codex.queue_free()
		view=ShopView.new()
		root.add_child(view)
		view.setup(app)
		view.change_scope("monster")
		check(is_listed(view,Balance.CHESTNUT),"real monster shop lists the newly available category")
		for i in view.targets.item_count:
			if view.targets.get_item_metadata(i)==Balance.CHESTNUT:
				view.targets.select(i)
				view.targets.item_selected.emit(i)
				break
		check(has_label(view,Balance.chestnut().item.name) and view.preview_actor_sprite().sprite_frames!=null,"visible shelf and actual try-on sprites")
		var m: RefCounted=app.model
		var quote: int=shop.by_id[stock_id].price
		# A fresh profile has 6,000 while the authored skin quote is 30,000.
		# Credit only this isolated test profile before using the real buttons.
		m.add_coins(quote)
		view.refresh()
		var tile:=view.find_child("Product_"+stock_id,true,false) as Button
		check(tile!=null,"real chestnut product tile can be selected")
		if tile!=null:tile.pressed.emit()
		var before_buy: int=m.state.profile.coins
		check(not view.buy_button.disabled and view.selected.get("id","")==stock_id,"shop checkout action enabled at advertised price " + str(quote))
		if not view.buy_button.disabled:view.buy_button.pressed.emit()
		await capture("chestnut-shop-tea")
		check(m.state.profile.coins==before_buy-quote and m.cosmetic_shop.outfit(m.state.profile,Balance.CHESTNUT).get("skin","")==stock_id,
			"actual shop buttons debit exact quote and equip; wallet %d > %d, store %s" % [before_buy,m.state.profile.coins,app.store.error])
		view.queue_free()
		m.state.settings.tutorial=false
		m.state.profile.cleared.assign(m.campaign.predecessors("G021"))
		m.install_campaign_recruits(m.state.profile)
		app.new_mission(false,"G021")
		var b: Dictionary=m.state.battle
		b.wave=1
		# Only the isolated instance may preview the candidate if the
		# authored file still contains the ordinary variant.
		formal_schedule=b.balance_level.waves[1].spawns.any(func(s):return s.enemy==Balance.CHESTNUT)
		if not formal_schedule:
			for spawn in b.balance_level.waves[1].spawns:
				if spawn.enemy=="shell_thrower":
					spawn.enemy=Balance.CHESTNUT
					spawn.erase("throw_damage")
					spawn.erase("throw_armor")
					break
		app.main_view.update_entry_light(0.0)
		check(app.main_view.chestnut_spawns.size()==1,"actual wave entry board finds the one incoming chestnut")
		app.s4_menu.wave_details()
		check(has_label(app.modal,stock_name),"actual wave preview shows the creature and fire instructions")
		app.close_modal()
		await live_g021(app)
	else:
		check(not shop.target_visible(Balance.CHESTNUT),"machine still lacks the full real art bundle")
	app.audio.stop_all()
	app.queue_free()
	for i in 4:await process_frame
	var report: Dictionary={"complete":true,"assertions":assertions,"failures":failures,"real_art_ready":actual_ready,"formal_schedule":formal_schedule,"images":images}
	var file:=FileAccess.open(args[0],FileAccess.WRITE)
	file.store_string(JSON.stringify(report))
	file.close()
	print(JSON.stringify(report))
	quit(int(not failures.is_empty()))
