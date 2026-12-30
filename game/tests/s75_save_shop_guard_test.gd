extends SceneTree
## Self-contained synthetic profiles only. --test-user plus a fresh run_s5_runtime.py root.
const Model = preload("res://scripts/garden_guard/model.gd")
const Store = preload("res://scripts/garden_guard/save_store.gd")
const Scene = preload("res://scenes/garden_guard/app.tscn")
const PRIMARY := "user://test_garden_guard_s5"
const OLD := ["scene_home_straw", "scene_home_moss", "scene_home_river", "scene_home_berry", "scene_home_plum", "scene_home_honey",
	"scene_home_toadstool", "scene_home_silo", "scene_home_windmill", "scene_home_burrow", "scene_home_pagoda", "scene_home_pumpkin"]
const CONTINUE := "继续上次独立新档"
class NoKeys extends "res://scripts/garden_guard/s5_boss_key.gd":
	func start(_binding: Array, _window: Window) -> void: pass
class NoTyping extends "res://scripts/garden_guard/s5_typing_input.gd":
	func supported() -> bool: return false
var failures: Array[String]=[]
var assertions := 0
var observations := {}
var app: Node
var stage: String
var out_path: String
var proof: String
func _initialize() -> void: run.call_deferred()
func check(ok: bool, message: String) -> void:
	assertions += 1
	if not ok: failures.append(message)
func write_file(path: String, value: Variant) -> void:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var f := FileAccess.open(path,FileAccess.WRITE)
	f.store_string(JSON.stringify(value,"",true,true))
	f.close()
func button(title: String) -> Button:
	for node in app.find_children("*","Button",true,false):
		if node.text == title and node.is_visible_in_tree(): return node
	return null
func wait_frames(n := 6) -> void:
	for i in n: await process_frame
func run() -> void:
	var args := OS.get_cmdline_user_args()
	if not "--test-user" in args or not "/s5_s75_save_shop_guard_test_" in OS.get_user_data_dir().replace("\\","/").to_lower() or DirAccess.dir_exists_absolute(PRIMARY):
		quit(2)
		return
	stage = args[1] if args.size() > 2 else "shop"
	out_path = args[0]
	proof = out_path.get_base_dir().path_join("synthetic")
	DirAccess.make_dir_recursive_absolute(proof)
	var m := Model.new()
	if stage=="shop":
		probe_model(m)
		write_file(PRIMARY+"/save.json", old_save(m))
		write_file(PRIMARY+"/save.bak.json",m.fresh())
	elif stage=="new":
		write_file(PRIMARY+"/save.json",[])
		write_file(PRIMARY+"/save.bak.json",[])
	elif stage in ["resume","original","bad_recovery"]:
		var first := m.fresh()
		first.profile.coins = 6173
		write_file(PRIMARY+"/save.json",first if stage=="original" else [])
		write_file(PRIMARY+"/save.bak.json",[])
		var folder := FileAccess.get_file_as_string(proof+"/recovery.txt")
		if not folder.begins_with("user://garden_guard_recovery_") or "/" in folder.trim_prefix("user://") or "\\" in folder:
			quit(2)
			return
		DirAccess.make_dir_recursive_absolute(folder)
		check(DirAccess.copy_absolute(proof+"/independent.json",folder+"/save.json")==OK,"restore isolated independent bytes")
		if stage=="bad_recovery":
			# Neither an older healthy independent profile nor its backup may
			# silently stand in for the newer damaged independent profile.
			var newest := "user://garden_guard_recovery_test_9999999999"
			write_file(newest+"/save.json",[])
			write_file(newest+"/save.bak.json",first)
	else:
		quit(2)
		return
	var before := FileAccess.get_sha256(PRIMARY+"/save.json")
	var backup := FileAccess.get_sha256(PRIMARY+"/save.bak.json")
	app = Scene.instantiate()
	app.boss_key = NoKeys.new()
	app.typing_input = NoTyping.new()
	root.add_child(app)
	await wait_frames(16)
	check(app.boss_key.runner.is_empty() and app.typing_input.worker==null,"no external input services")
	if stage=="shop":
		await probe_shop()
	elif stage=="bad_recovery":
		var newest := "user://garden_guard_recovery_test_9999999999"
		var hash_before := FileAccess.get_sha256(newest+"/save.json")
		var hash_backup := FileAccess.get_sha256(newest+"/save.bak.json")
		var action := button(CONTINUE)
		check(action!=null,"explicit recovery only")
		if action!=null:
			action.pressed.emit()
			await wait_frames()
		check(app.store.blocked and app.modal_open and app.store.folder==PRIMARY and app.model.state.profile.coins==6000,"bad recovery never silently replaced")
		check(FileAccess.get_sha256(newest+"/save.json")==hash_before and FileAccess.get_sha256(newest+"/save.bak.json")==hash_backup,"damaged independent bytes preserved")
		check(FileAccess.get_sha256(PRIMARY+"/save.json")==before and FileAccess.get_sha256(PRIMARY+"/save.bak.json")==backup,"main still preserved")
	elif stage=="original":
		check(app.store.folder==PRIMARY and app.model.state.profile.coins==6173 and not app.store.blocked and button(CONTINUE)==null,"repaired primary starts normally")
	else:
		check(app.store.blocked and app.modal_open,"broken primary shows protective modal")
		var action := button("保留原档，使用独立新档" if stage=="new" else CONTINUE)
		check(action!=null,"recovery action available: "+stage)
		if action!=null:
			action.pressed.emit()
			await wait_frames(8)
			check(not app.modal_open and not app.store.blocked and app.store.folder!=PRIMARY,"entered separate profile")
			check(app.model.state.battle.level=="G001" and app.main_view.route_surface.visual_theme_id=="s74_spring_region","G001 active")
			if stage=="new":
				check(app.model.state.profile.coins==6000 and not app.paused,"new profile is playable")
				app.model.add_coins(231)
				check(app.flush_save() and app.model.state.profile.coins==6231,"independent progress committed")
				var f:=FileAccess.open(proof+"/recovery.txt",FileAccess.WRITE)
				f.store_string(app.store.folder)
				f.close()
				check(DirAccess.copy_absolute(app.store.folder+"/save.json",proof+"/independent.json")==OK,"keep synthetic checkpoint for isolated restart")
			else:
				check(app.model.state.profile.coins==6231 and app.store.folder==FileAccess.get_file_as_string(proof+"/recovery.txt"),"previous progress resumed")
				app.model.add_coins(18)
				var reader:=Store.new()
				reader.folder = app.store.folder
				var state: Variant = reader.load_state()
				check(state is Dictionary and state.profile.coins==6249 and not reader.blocked,"resume saves to the independent profile only")
		check(FileAccess.get_sha256(PRIMARY+"/save.json")==before and FileAccess.get_sha256(PRIMARY+"/save.bak.json")==backup,"both broken originals byte-identical")
	observations["final_coins"] = app.model.state.profile.coins
	app.audio.stop_all()
	app.poll_arcade_covers(true)
	app.queue_free()
	await wait_frames(6)
	var report := {"stage":stage,"assertions":assertions,"failures":failures,"observations":observations}
	write_file(out_path,report)
	print(JSON.stringify(report))
	quit(int(not failures.is_empty()))

func old_save(m: RefCounted) -> Dictionary:
	var old: Dictionary = m.fresh()
	old.profile.coins = 46500
	old.profile.cosmetics.owned = OLD.duplicate()
	old.profile.cosmetics.owned.append("straw_hat")
	old.profile.cosmetics.equipped = {"scene_home":{"skin":OLD.back()},"bigmouth":{"head":"straw_hat"}}
	old.save_sequence = 9
	return old

func probe_model(m: RefCounted) -> void:
	var store := Store.new()
	store.folder = "user://proof-a"
	var shop = m.cosmetic_shop
	check(store.valid(m.state) and m.state.profile.coins==6000,"fresh profile and balance")
	var q := old_save(m)
	var product_count: int = shop.items.filter(func(r):return "scene_home" in r.targets).size()
	check(product_count==25,"only live region products")
	var live: Dictionary = shop.items.filter(func(r):return r.get("region_id","")=="region-05")[0]
	q.profile.cosmetics.owned.append(live.id)
	q.profile.cosmetics.equipped.scene_home["region-05"] = live.id
	for id in OLD:
		q.profile.cosmetics.equipped.scene_home.skin = id
		check(store.valid(q),"load legacy "+id)
		check(not shop.by_id.has(id) and not shop.purchase(q.profile,id).is_empty(),"retired cannot be bought "+id)
		check(not shop.apply_outfit(q.profile,"scene_home",{"skin":id}).is_empty(),"retired cannot be re-equipped "+id)
	var migrated: Dictionary = m.migrate(q)
	check(migrated.profile.cosmetics.equipped.scene_home=={"region-05":live.id},"preserve active regional slots")
	check(migrated.profile.cosmetics.get("retired_home_skin","")==OLD.back(),"keep retired selection without an invalid slot")
	check(migrated.profile.cosmetics.owned==q.profile.cosmetics.owned and migrated.profile.coins==q.profile.coins,"no change to ownership or money")
	check(m.migrate(migrated).profile.cosmetics==migrated.profile.cosmetics,"retired migration idempotent")
	var bad: Dictionary = old_save(m)
	bad.profile.cosmetics.owned.append("scene_home_never_sold")
	check(not store.valid(bad),"unknown old ID rejected")
	bad = old_save(m)
	bad.profile.cosmetics.owned.erase(OLD.back())
	check(not store.valid(bad),"unowned old item rejected")
	bad = old_save(m)
	bad.profile.cosmetics.equipped.bigmouth.head=OLD.front()
	check(not store.valid(bad),"retired ID wrong target rejected")
	bad = old_save(m)
	bad.profile.cosmetics.owned.append(OLD[0])
	check(not store.valid(bad),"duplicate retired ownership rejected")
	write_file(store.folder+"/save.json",[])
	write_file(store.folder+"/save.bak.json",q)
	var recovered: Variant=store.load_state()
	check(recovered is Dictionary and recovered.profile.coins==46500 and recovered.profile.cosmetics.equipped.scene_home=={"region-05":live.id},"retired backup restores progress")
	var orphan := Store.new()
	orphan.folder="user://proof-orphan"
	write_file(orphan.folder+"/save.bak.json",[])
	check(orphan.load_state()==null and orphan.blocked and not orphan.save(m.fresh()),"damaged backup without main never silently overwritten")
	var future := Store.new()
	future.folder="user://proof-future"
	bad=m.fresh()
	bad.profile.economy_version=99
	write_file(future.folder+"/save.json",bad)
	write_file(future.folder+"/save.bak.json",m.fresh())
	check(future.load_state()==null and future.blocked and not future.save(m.fresh()),"future primary protected")
	bad=m.fresh()
	bad.profile.erase("economy_version")
	check(not store.valid(bad),"existing wallet book without version cannot be multiplied as legacy")
	var mixed := Store.new()
	mixed.folder="user://proof-mixed"
	write_file(mixed.folder+"/save.json",bad)
	write_file(mixed.folder+"/save.bak.json",m.fresh())
	var hash_before := FileAccess.get_sha256(mixed.folder+"/save.json")
	check(mixed.load_state()==null and mixed.blocked and not mixed.save(m.fresh()) and FileAccess.get_sha256(mixed.folder+"/save.json")==hash_before,"versionless current wallet not replaced even by valid stale backup")
	var legacy: Dictionary=m.fresh()
	legacy.profile.erase("economy_version")
	legacy.profile.erase("economy")
	legacy.profile.coins=37
	var once: Dictionary=m.migrate(legacy)
	check(store.valid(legacy) and once.profile.coins==3700 and m.migrate(once).profile.coins==3700,"true legacy balance converts exactly once")
	var p: Dictionary=m.fresh().profile
	check(m.Wallet.credit(p,7,"garden","crop/1","garden/1",1).ok,"unique credit")
	check(not m.Wallet.credit(p,7,"garden","crop/1","garden/1",1).ok and p.coins==6007,"duplicate watermark rejected")
	var detached: Dictionary=m.fresh().profile
	var before_book: Dictionary=detached.duplicate(true)
	check(not m.Wallet.spend(detached,6001,"shop","too-expensive").ok and detached==before_book,"insufficient funds do not write ledger")
	check(not m.Wallet.spend(detached,-1,"shop","negative").ok and not m.Wallet.spend(detached,1.1,"shop","fraction").ok and detached==before_book,"invalid spend request unchanged")
	check(m.Wallet.spend(detached,6000,"shop","exact").ok and detached.coins==0 and not m.Wallet.spend(detached,6000,"shop","exact").ok,"exact balance purchase once")
	var original: Dictionary=m.state.duplicate(true)
	m.economy_persist=func(): return false
	check(not m.buy_and_equip_cosmetic("straw_hat","bigmouth",{"head":"straw_hat"}).is_empty() and m.state==original,"failed write rolls back entire purchase")
	m.economy_persist=Callable()
	check(not m.buy_and_equip_cosmetic("straw_hat","bigmouth",{}).is_empty() and m.state==original,"buy-and-wear without selected item cannot charge")

func select_tile(shop: Node, id: String) -> void:
	var product: Button=shop.grid.find_child("Product_"+id,false,false)
	check(product!=null,"visible "+id)
	if product!=null: product.pressed.emit()

func probe_shop() -> void:
	var profile: Dictionary=app.model.state.profile
	observations["startup_wallet"] = profile.coins
	check(profile.coins==46500 and app.model.state.save_sequence>=9,"newer legacy primary wins over valid but stale backup")
	check(profile.cosmetics.owned.has(OLD[0]) and profile.cosmetics.owned.has("straw_hat") and profile.cosmetics.equipped.get("bigmouth",{}).get("head")=="straw_hat","legacy purchases and current outfit survive real startup")
	check(profile.cosmetics.equipped.get("scene_home",{}).is_empty(),"old unavailable art falls back to regional default")
	# Keep downstream UI reproduction independent of any startup failure above.
	if app.modal_open: app.close_modal()
	check(app.flush_save(),"drain startup")
	profile.coins=46500
	await app.open_shop()
	await wait_frames()
	var shop=app.shop_view
	check(is_instance_valid(shop),"main shop opens via app")
	if not is_instance_valid(shop): return
	select_tile(shop,"night_cap")
	var slot_button: Button = shop.slots.get_child(0)
	slot_button.pressed.emit()
	check(shop.selected.get("id") == "night_cap" and shop.draft().has("head"), "chip focuses without removing")
	shop.slots.get_child(0).get_node("RemovePiece").pressed.emit()
	check(shop.selected.is_empty() and shop.pending_ids().is_empty() and shop.action_button.text == "应用搭配","removed preview only allows applying the empty slot for free")
	var coins: int=profile.coins
	if shop.action_button.visible and not shop.action_button.disabled: shop.action_button.pressed.emit()
	check(profile.coins==coins and not "night_cap" in profile.cosmetics.owned,"cancelled trial does not spend")
	shop.change_scope("scene")
	for n in shop.targets.item_count:
		if shop.targets.get_item_metadata(n)=="scene_home":
			shop.targets.select(n)
			shop.targets.item_selected.emit(n)
			break
	var houses: Array = app.model.cosmetic_shop.items.filter(func(r):return r.get("region_id","")=="region-01")
	var snow: Dictionary=app.model.cosmetic_shop.items.filter(func(r):return r.get("region_id","")=="region-05")[0]
	check(houses.size()>=2 and shop.target=="scene_home","landmark region picker")
	select_tile(shop,houses[0].id)
	shop.action_button.pressed.emit()
	var first: int=profile.coins
	check(profile.cosmetics.equipped.scene_home.get("region-01")==houses[0].id and first==coins-8800,"buy and equip first region")
	select_tile(shop,houses[1].id)
	select_tile(shop,snow.id)
	shop.action_button.pressed.emit()
	var official: Dictionary=profile.cosmetics.equipped.scene_home
	check(official.get("region-01")==houses[0].id and official.get("region-05")==snow.id,"other region's unbought trial cannot strip equipped skin")
	check(profile.coins==first-8800 and houses[1].id not in profile.cosmetics.owned,"only selected skin is charged")
	check(profile.economy.totals.shop.spend==17600 and profile.economy.totals.shop.count==2,"two real purchases accounted once")
	check(not OLD.back() in app.model.cosmetic_shop.by_id and OLD.back() in profile.cosmetics.owned and profile.cosmetics.retired_home_skin==OLD.back(),"retired ownership survives actual menu use")
	check(app.flush_save(),"flush confirmed purchase")
	var disk:=Store.new()
	disk.folder=PRIMARY
	var loaded: Variant=disk.load_state()
	check(loaded is Dictionary and loaded.profile.coins==profile.coins and loaded.profile.cosmetics==profile.cosmetics,"disk readback after purchase")
	var stale: Dictionary=app.model.state.duplicate(true)
	shop.default_button.pressed.emit()
	check(profile.cosmetics.equipped.scene_home=={"region-01":houses[0].id},"regional reset leaves others intact")
	check(not disk.save(stale),"stale snapshot cannot overwrite later reset")
	var rest: Variant = disk.load_state()
	check(rest is Dictionary and rest.profile.cosmetics.equipped.scene_home=={"region-01":houses[0].id} and rest.profile.coins==profile.coins,"regional reset survives restart")
	app.close_modal()
