extends SceneTree
const Cosmetics = preload("res://scripts/garden_guard/s5_cosmetics.gd")
const Model = preload("res://scripts/garden_guard/model.gd")
const Store = preload("res://scripts/garden_guard/s5_save_store.gd")
const Art = preload("res://scripts/garden_guard/art_library.gd")
const Visuals = preload("res://scripts/garden_guard/s5_cosmetic_visuals.gd")
var assertions = 0
var failures: Array = []
func check(value: bool, message: String = "transaction assertion") -> bool:
	assertions += 1
	if not value: failures.append(message); push_error(message)
	return value

func _initialize() -> void:
	var shop = Cosmetics.new()
	check(shop.items.size() == 134 and shop.by_id.size() == 134 and shop.targets.size() == 22,
		"current catalog lists 134 distinct products and 22 actors (got %d, %d)" % [shop.items.size(), shop.targets.size()])
	if not check(shop.by_id.has("straw_hat") and shop.by_id.has("fireflies"), "required shop products are listed"):
		finish()
		return
	var hat: Dictionary = shop.by_id.straw_hat
	var hat_price: int = hat.price
	var aura_price: int = shop.by_id.fireflies.price
	var catalog: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/s5_shop_catalog.json"))
	var source: Array = catalog.items.filter(func(item): return item.id == "straw_hat")
	if not check(source.size() == 1 and hat_price > 0 and aura_price > 0
			and hat_price == Cosmetics.Wallet.Rules.shop_price(int(source[0].price), source[0].kind)
			and shop.price_text(hat) == "%s 金币" % Cosmetics.Wallet.Rules.format(hat_price),
			"displayed hat price is the authored base price converted by the live shop rules"):
		finish()
		return
	# Leave enough to buy a second hat: the duplicate must fail on ownership,
	# not because the first purchase exhausted the balance.
	var initial_coins := hat_price * 2 + 1
	var after_hat := initial_coins - hat_price
	var model = Model.new()
	var profile: Dictionary = model.fresh().profile
	profile.unlocked.assign(["bigmouth", "claude"])
	profile.coins = initial_coins
	profile.erase("cosmetics")
	check(shop.validate(profile).is_empty(), "pre-cosmetics profile remains compatible")
	var problem: String = shop.purchase(profile, "straw_hat")
	if not check(problem.is_empty() and profile.get("cosmetics", {}).get("owned") == ["straw_hat"],
			"buy and install the first hat: " + problem):
		finish()
		return
	check(profile.coins == after_hat and profile.economy.totals.get("shop", {}).get("spend") == hat_price,
		"exact displayed price charged to the wallet")
	var before_repeat := profile.duplicate(true)
	check(not shop.purchase(profile, "straw_hat").is_empty(), "an owned hat cannot be bought again")
	check(profile == before_repeat, "duplicate purchase leaves balance, ledger and ownership unchanged")
	check(shop.apply_outfit(profile, "claude", {"head": "straw_hat"}).is_empty(), "equip the purchased hat")
	var copy = shop.outfit(profile, "claude")
	copy.clear()
	check(shop.outfit(profile, "claude").get("head") == "straw_hat", "outfit query returns a copy")
	check(not shop.apply_outfit(profile, "slime", {"head": "straw_hat"}).is_empty(), "reject a hat on the wrong actor")
	check(not shop.apply_outfit(profile, "claude", {"aura": "fireflies"}).is_empty(), "unowned aura cannot be equipped")
	for balance in [0, aura_price - 1]:
		profile.coins = balance
		var before_short := profile.duplicate(true)
		check(not shop.purchase(profile, "fireflies").is_empty(), "insufficient funds rejected: %d" % balance)
		check(profile == before_short and "fireflies" not in profile.cosmetics.owned,
			"insufficient funds never deduct or grant the aura")
	check(shop.validate(profile).is_empty())
	profile.cosmetics.owned.append("unknown")
	check(not shop.validate(profile).is_empty())
	check(model.start_mission(), "initialize the isolated mission")
	model.state.profile.coins = initial_coins
	check(shop.purchase(model.state.profile, "straw_hat").is_empty(), "buy the hat on a live model")
	check(shop.apply_outfit(model.state.profile, "bigmouth", {"head": "straw_hat"}).is_empty(), "equip before save")
	var store = Store.new()
	store.folder = "user://test_cosmetics_%d" % Time.get_ticks_usec()
	check(store.save(model.state), store.error)
	var restored = store.load_state()
	if not check(restored != null, "read back purchased hat: " + store.error):
		finish()
		return
	check(restored.profile.coins == after_hat, "wallet balance survives disk reload")
	check(shop.outfit(restored.profile, "bigmouth").get("head") == "straw_hat", "equipped hat survives disk reload")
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
	check(full.profile.coins == remaining_coins and full.profile.cosmetics.owned.size()==134,"exact total coin cost with vegetable and arcade item exchanges")
	for target in shop.TARGETS:
		var outfit = {"skin":target+"_garden","color":target+"_palette","aura":"paper_ring"}
		if target in shop.GUARDIANS: outfit.head = "straw_hat"
		elif target == "slime": outfit.head = "leaf_cap"
		check(shop.apply_outfit(full.profile,target,outfit).is_empty(),"apply full combination for "+target)
	for target in shop.targets:
		if target in shop.TARGETS or target=="shell_thrower" or target in shop.Balance.SUPPORT_ENEMIES: continue
		if target == shop.Balance.CHESTNUT:
			check(shop.apply_outfit(full.profile, target, {"skin":"chestnut_slinger_tea"}).is_empty(), "apply dedicated chestnut skin")
			continue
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
	if not check(loaded != null, "read back full catalog: " + store.error):
		finish()
		return
	check(loaded.profile.cosmetics==full.profile.cosmetics and loaded.profile.coins==remaining_coins,"all ownership and equipped outfits survive disk reload")
	for scene in shop.scene_targets:
		if scene == "scene_home":
			check(shop.apply_outfit(full.profile,scene,{"region-05":"s74_landmark_home_snow_aurora_cold"}).is_empty(),"equip regional landmark home skin")
		else:
			check(shop.apply_outfit(full.profile,scene,{"skin":scene+"_straw"}).is_empty(),"equip static scene skin "+scene)
	check(not shop.apply_outfit(full.profile,"scene_plot",{"skin":"s74_landmark_home_snow_aurora_cold"}).is_empty(),"scene products cannot cross object types")
	check(not shop.apply_outfit(full.profile,"scene_home",{"region-01":"s74_landmark_home_snow_aurora_cold"}).is_empty(),"warehouse skins cannot cross regions")
	check(store.save(full),"save every equipped scene skin")
	var scenes = store.load_state()
	if not check(scenes != null, "read back scene skins: " + store.error):
		finish()
		return
	check(scenes.profile.cosmetics.equipped.get("scene_home", {}).get("region-05") == "s74_landmark_home_snow_aurora_cold", "warehouse skin persists on disk")
	var old_fieldwear = full.duplicate(true)
	old_fieldwear.profile.cosmetics.equipped.roller = {"skin":"roller_fieldwear","aura":"dew_charms"}
	check(store.save(old_fieldwear),"previous collection save is still valid")
	var previous = store.load_state()
	if not check(previous != null, "read back legacy fieldwear: " + store.error):
		finish()
		return
	var upgraded = previous.profile
	check(upgraded.coins == remaining_coins and "roller_fieldwear" in upgraded.cosmetics.owned,"hat conversion preserves balance and ownership")
	check(upgraded.cosmetics.equipped.get("roller") == {"head":"roller_fieldwear","aura":"dew_charms"},"old equipped fieldwear moves to the head slot")
	for data in [{"version":2,"owned":[],"equipped":{}},{"version":1,"owned":["straw_hat","straw_hat"],"equipped":{}},{"version":1,"owned":[],"equipped":{4:{}}},{"version":1,"owned":[],"equipped":{"slime":{"skin":"claude_garden"}}}]:
		var broken=full.duplicate(true)
		broken.profile.cosmetics=data
		check(not store.valid(broken),"invalid cosmetic data rejected without mutation")
	var future=full.duplicate(true)
	future.profile.cosmetics.version=2
	var raw=JSON.stringify(future)
	var future_file=FileAccess.open(store.folder+"/save.json",FileAccess.WRITE)
	if not check(future_file != null, "open isolated future-version fixture for writing"):
		finish()
		return
	future_file.store_string(raw)
	future_file.close()
	check(store.load_state()==null and store.blocked,"future cosmetic version blocks instead of restoring an older backup")
	check(FileAccess.get_file_as_string(store.folder+"/save.json")==raw and not store.save(full),"future-version original bytes preserved and writes blocked")
	finish()

func finish() -> void:
	var args = OS.get_cmdline_user_args()
	if not args.is_empty() and not args[0].begins_with("--"):
		var report = FileAccess.open(args[0], FileAccess.WRITE)
		if report == null:
			push_error("Cannot write the cosmetic transaction report")
			quit(2)
			return
		report.store_string(JSON.stringify({"assertions":assertions,"failures":failures},"  "))
		report.close()
	print("Cosmetic transactions: ",assertions," assertions; ",failures)
	quit(0 if failures.is_empty() else 1)
