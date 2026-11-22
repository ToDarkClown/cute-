extends SceneTree
const Cosmetics = preload("res://scripts/garden_guard/s5_cosmetics.gd")
const Model = preload("res://scripts/garden_guard/model.gd")
const Store = preload("res://scripts/garden_guard/s5_save_store.gd")
var assertions = 0
var failures: Array = []
func check(value: bool, message: String = "transaction assertion") -> void:
	assertions += 1
	if not value: failures.append(message); push_error(message)
func _initialize() -> void:
	var shop = Cosmetics.new()
	check(shop.items.size() == 111 and shop.targets.size() == 16)
	var profile = {"coins": 100, "unlocked": ["bigmouth", "claude"]}
	check(shop.validate(profile).is_empty())
	check(shop.purchase(profile, "straw_hat").is_empty())
	check(profile.coins == 82)
	check(not shop.purchase(profile, "straw_hat").is_empty())
	check(profile.coins == 82)
	check(shop.apply_outfit(profile, "claude", {"head": "straw_hat"}).is_empty())
	var copy = shop.outfit(profile, "claude")
	copy.clear()
	check(shop.outfit(profile, "claude").head == "straw_hat")
	check(not shop.apply_outfit(profile, "slime", {"head": "straw_hat"}).is_empty())
	check(not shop.apply_outfit(profile, "claude", {"aura": "fireflies"}).is_empty())
	profile.coins = 0
	check(not shop.purchase(profile, "fireflies").is_empty())
	check(not "fireflies" in profile.cosmetics.owned)
	check(shop.validate(profile).is_empty())
	profile.cosmetics.owned.append("unknown")
	check(not shop.validate(profile).is_empty())
	var model = Model.new()
	model.start_mission()
	model.state.profile.coins = 100
	check(shop.purchase(model.state.profile, "straw_hat").is_empty())
	check(shop.apply_outfit(model.state.profile, "bigmouth", {"head": "straw_hat"}).is_empty())
	var store = Store.new()
	store.folder = "user://test_cosmetics_%d" % Time.get_ticks_usec()
	check(store.save(model.state), store.error)
	var restored = store.load_state()
	check(restored != null, store.error)
	check(restored.profile.coins == 82)
	check(shop.outfit(restored.profile, "bigmouth").head == "straw_hat")
	var old = model.state.duplicate(true)
	old.profile.erase("cosmetics")
	check(store.valid(old), store.error)
	var migrated = model.migrate(old)
	check(migrated.profile.cosmetics.owned.is_empty())
	var full = model.fresh()
	full.profile.coins = 3000
	full.profile.unlocked.assign(shop.guardians)
	var old_battle = full.battle.duplicate(true)
	var old_camp = full.camp.duplicate(true)
	for item in shop.items:
		check(shop.purchase(full.profile,item.id).is_empty(), "purchase " + item.id)
	check(full.profile.coins == 128 and full.profile.cosmetics.owned.size()==111,"exact total cost for all 111 products")
	for target in shop.TARGETS:
		var outfit = {"skin":target+"_garden","color":target+"_palette","aura":"paper_ring"}
		if target in shop.GUARDIANS: outfit.head = "straw_hat"
		elif target == "slime": outfit.head = "leaf_cap"
		check(shop.apply_outfit(full.profile,target,outfit).is_empty(),"apply full combination for "+target)
	for target in shop.targets:
		if target in shop.TARGETS: continue
		var outfit = {"head":target+"_fieldwear","aura":"dew_charms"}
		check(shop.apply_outfit(full.profile,target,outfit).is_empty(),"apply second collection for "+target)
	check(not shop.apply_outfit(full.profile,"slime",{"head":"shell_slime_fieldwear"}).is_empty(),"shared monster animation does not grant a different species its costume")
	for id in ["deepseek_gamini", "deepseek_gqt", "claude_coco", "claude_doubao"]:
		var target = shop.by_id[id].targets[0]
		check(shop.apply_outfit(full.profile, target, {"skin":id}).is_empty(), "equip disguise " + id)
		check(not shop.apply_outfit(full.profile, "bigmouth", {"skin":id}).is_empty(), "reject disguise for other guardian")
	check(full.battle==old_battle and full.camp==old_camp,"purchases and outfits do not change gameplay")
	check(store.save(full),store.error)
	var loaded = store.load_state()
	check(loaded.profile.cosmetics==full.profile.cosmetics and loaded.profile.coins==128,"all ownership and sixteen outfits survive disk reload")
	for scene in shop.scene_targets:
		check(shop.apply_outfit(full.profile,scene,{"skin":scene+"_straw"}).is_empty(),"equip static scene skin "+scene)
	check(not shop.apply_outfit(full.profile,"scene_plot",{"skin":"scene_home_straw"}).is_empty(),"scene products cannot cross object types")
	check(store.save(full),"save every equipped scene skin")
	check(store.load_state().profile.cosmetics.equipped.scene_home.skin=="scene_home_straw","warehouse skin persists on disk")
	var old_fieldwear = full.duplicate(true)
	old_fieldwear.profile.cosmetics.equipped.roller = {"skin":"roller_fieldwear","aura":"dew_charms"}
	check(store.save(old_fieldwear),"previous collection save is still valid")
	var upgraded = store.load_state().profile
	check(upgraded.coins == 128 and "roller_fieldwear" in upgraded.cosmetics.owned,"hat conversion preserves balance and ownership")
	check(upgraded.cosmetics.equipped.roller == {"head":"roller_fieldwear","aura":"dew_charms"},"old equipped fieldwear moves to the head slot")
	for data in [{"version":2,"owned":[],"equipped":{}},{"version":1,"owned":["straw_hat","straw_hat"],"equipped":{}},{"version":1,"owned":[],"equipped":{4:{}}},{"version":1,"owned":[],"equipped":{"slime":{"skin":"claude_garden"}}}]:
		var broken=full.duplicate(true)
		broken.profile.cosmetics=data
		check(not store.valid(broken),"invalid cosmetic data rejected without mutation")
	var future=full.duplicate(true)
	future.profile.cosmetics.version=2
	var raw=JSON.stringify(future)
	var future_file=FileAccess.open(store.folder+"/save.json",FileAccess.WRITE)
	future_file.store_string(raw)
	future_file.close()
	check(store.load_state()==null and store.blocked,"future cosmetic version blocks instead of restoring an older backup")
	check(FileAccess.get_file_as_string(store.folder+"/save.json")==raw and not store.save(full),"future-version original bytes preserved and writes blocked")
	var args=OS.get_cmdline_user_args()
	if not args.is_empty():
		var report=FileAccess.open(args[0],FileAccess.WRITE)
		report.store_string(JSON.stringify({"assertions":assertions,"failures":failures},"  "))
	print("Cosmetic transactions: ",assertions," assertions; ",failures)
	quit(0 if failures.is_empty() else 1)
