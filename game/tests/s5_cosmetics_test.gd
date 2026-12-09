extends SceneTree
const Cosmetics = preload("res://scripts/garden_guard/s5_cosmetics.gd")
const Model = preload("res://scripts/garden_guard/model.gd")
const Store = preload("res://scripts/garden_guard/s5_save_store.gd")
const Art = preload("res://scripts/garden_guard/art_library.gd")
const Visuals = preload("res://scripts/garden_guard/s5_cosmetic_visuals.gd")
var assertions = 0
var failures: Array = []
func check(value: bool, message: String = "transaction assertion") -> void:
	assertions += 1
	if not value: failures.append(message); push_error(message)
func _initialize() -> void:
	var shop = Cosmetics.new()
	check(shop.items.size() == 120 and shop.targets.size() == 21)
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
	full.profile.coins = 2_000_000
	full.profile.unlocked.assign(shop.guardians)
	var old_battle = full.battle.duplicate(true)
	var old_camp = full.camp.duplicate(true)
	var coin_spend := 0
	for item in shop.items:
		if item.has("token"):
			full.profile.arcade_tokens[item.token] = Cosmetics.ARCADE_TOKENS[item.token].cost
		elif item.has("exchange"):
			var material := Cosmetics.Garden.material(item.exchange.crop)
			full.camp.materials[material] = item.exchange.amount
		else:
			coin_spend += item.price
		check(shop.purchase(full.profile,item.id,full.camp.materials).is_empty(), "purchase " + item.id)
	var remaining_coins := 2_000_000 - coin_spend
	check(full.profile.coins == remaining_coins and full.profile.cosmetics.owned.size()==133,"exact total coin cost with vegetable and arcade item exchanges")
	for target in shop.TARGETS:
		var outfit = {"skin":target+"_garden","color":target+"_palette","aura":"paper_ring"}
		if target in shop.GUARDIANS: outfit.head = "straw_hat"
		elif target == "slime": outfit.head = "leaf_cap"
		check(shop.apply_outfit(full.profile,target,outfit).is_empty(),"apply full combination for "+target)
	for target in shop.targets:
		if target in shop.TARGETS or target=="shell_thrower" or target in shop.Balance.SUPPORT_ENEMIES: continue
		var outfit = {"head":target+"_fieldwear","aura":"dew_charms"}
		check(shop.apply_outfit(full.profile,target,outfit).is_empty(),"apply second collection for "+target)
	check(not shop.apply_outfit(full.profile,"slime",{"head":"shell_slime_fieldwear"}).is_empty(),"shared monster animation does not grant a different species its costume")
	for id in ["deepseek_gamini", "deepseek_gqt", "claude_coco", "claude_doubao"]:
		var target = shop.by_id[id].targets[0]
		check(shop.apply_outfit(full.profile, target, {"skin":id}).is_empty(), "equip disguise " + id)
		check(not shop.apply_outfit(full.profile, "bigmouth", {"skin":id}).is_empty(), "reject disguise for other guardian")
	var dress={"skin":"shell_thrower_harvest"}
	check(shop.apply_outfit(full.profile,"shell_thrower",dress).is_empty(),"equip the thrower skin")
	var art=Art.new()
	var visuals=Visuals.new(art)
	var sprite=AnimatedSprite2D.new()
	sprite.sprite_frames=art.actor_frames("shell_thrower")
	sprite.play("windup")
	visuals.apply(sprite,"shell_thrower","battle",dress)
	check(visuals.item_texture("shell_thrower_harvest")!=null and sprite.animation=="windup" and sprite.sprite_frames.has_animation("interrupt") and sprite.sprite_frames!=art.actor_frames("shell_thrower"),"shop skin has new sprites across actions")
	visuals.apply(sprite,"shell_thrower","battle",{})
	check(sprite.sprite_frames==art.actor_frames("shell_thrower"),"removing shop skin restores original")
	sprite.free()
	check(full.battle==old_battle and full.camp==old_camp,"purchases consume only the given stock and coins")
	check(store.save(full),store.error)
	var loaded = store.load_state()
	check(loaded.profile.cosmetics==full.profile.cosmetics and loaded.profile.coins==remaining_coins,"all ownership and equipped outfits survive disk reload")
	for scene in shop.scene_targets:
		if scene == "scene_home":
			check(shop.apply_outfit(full.profile,scene,{"region-05":"s74_landmark_home_snow_aurora_cold"}).is_empty(),"equip regional landmark home skin")
		else:
			check(shop.apply_outfit(full.profile,scene,{"skin":scene+"_straw"}).is_empty(),"equip static scene skin "+scene)
	check(not shop.apply_outfit(full.profile,"scene_plot",{"skin":"s74_landmark_home_snow_aurora_cold"}).is_empty(),"scene products cannot cross object types")
	check(not shop.apply_outfit(full.profile,"scene_home",{"region-01":"s74_landmark_home_snow_aurora_cold"}).is_empty(),"warehouse skins cannot cross regions")
	check(store.save(full),"save every equipped scene skin")
	check(store.load_state().profile.cosmetics.equipped.scene_home["region-05"]=="s74_landmark_home_snow_aurora_cold","warehouse skin persists on disk")
	var old_fieldwear = full.duplicate(true)
	old_fieldwear.profile.cosmetics.equipped.roller = {"skin":"roller_fieldwear","aura":"dew_charms"}
	check(store.save(old_fieldwear),"previous collection save is still valid")
	var upgraded = store.load_state().profile
	check(upgraded.coins == remaining_coins and "roller_fieldwear" in upgraded.cosmetics.owned,"hat conversion preserves balance and ownership")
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
