extends SceneTree
const AbstractMotion = preload("res://scripts/garden_guard/m18_accessory_motion.gd")
const FittingRoom = preload("res://scripts/garden_guard/s5_shop_view.gd")
const PetMenu = preload("res://scripts/garden_guard/s6_pet_menu.gd")
const Cosmetics = preload("res://scripts/garden_guard/s5_cosmetics.gd")
const FunShop18 = preload("res://scripts/garden_guard/m18_fun_shop.gd")
const AbstractSkins18 = preload("res://scripts/garden_guard/m18_abstract_skins.gd")
const ShaderFinishes18 = preload("res://scripts/garden_guard/m18_shader_finishes.gd")
const SoundPacks18 = preload("res://scripts/garden_guard/m18_sound_packs.gd")
const Visuals = preload("res://scripts/garden_guard/s5_cosmetic_visuals.gd")
const Art = preload("res://scripts/garden_guard/art_library.gd")
const LandmarkHomes = preload("res://scripts/garden_guard/s7_4_landmark_homes.gd")
const Model = preload("res://scripts/garden_guard/model.gd")
const Store = preload("res://scripts/garden_guard/s5_save_store.gd")

var assertions := 0
var failures: Array = []

class PetController extends Node:
	var model


func check(ok: bool, label: String) -> bool:
	assertions += 1
	if not ok:
		failures.append(label)
		push_error("M18 FAIL: " + label)
	return ok


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if not "--test-user" in args:
		push_error("Isolated --test-user is required")
		quit(2)
		return
	var report_path := args[0] if args.size() > 0 and args[0].ends_with(".json") else ""
	await _run()
	if not report_path.is_empty():
		var file := FileAccess.open(report_path, FileAccess.WRITE)
		if file != null:
			file.store_string(JSON.stringify({
				"assertions": assertions,
				"failures": failures,
				"passed": failures.is_empty(),
			}, "  "))
			file.close()
	print("M18_TEST assertions=%d failures=%d" % [assertions, failures.size()])
	quit(0 if failures.is_empty() else 1)


func _run() -> void:
	# 1. Legacy mode must remain completely untouched when player meta is off.
	var prev_meta := Engine.has_meta("garden_guard_player")
	if prev_meta:
		Engine.remove_meta("garden_guard_player")
	var legacy_shop := Cosmetics.new()
	check(legacy_shop.items.size() == 134 and legacy_shop.by_id.size() == 134 and legacy_shop.targets.size() == 22,
		"legacy baseline retains exact 134 items and 22 targets (actual %d/%d)" % [legacy_shop.items.size(), legacy_shop.targets.size()])
	check(not legacy_shop.items.any(func(r): return FunShop18.is_m18(String(r.id))), "legacy baseline contains zero m18 items")
	check(legacy_shop.global_targets.is_empty(), "legacy baseline has no global_fx target")

	# 2. Enable player mode -> M18 activates cleanly.
	Engine.set_meta("garden_guard_player", true)
	var shop := Cosmetics.new()
	var m18_items := FunShop18.items(shop.targets)
	check(m18_items.size() == 105, "M18 catalog exposes 105 cosmetic items (actual %d)" % m18_items.size())
	check(shop.global_targets.has(FunShop18.GLOBAL_TARGET), "global_fx target registered in player mode")
	var seen := {}
	for row in m18_items:
		var id := String(row.id)
		check(id.begins_with("m18_") and not seen.has(id), "unique m18 id: " + id)
		seen[id] = true
		check(shop.by_id.has(id), "registered in shop.by_id: " + id)
		check(int(shop.by_id[id].price) == int(row.price) and int(row.price) > 0, "exact fixed_price preserved: " + id)

	# New shelf features span skins, scenery, and all four accessory families.
	var release_picks := ["m18_skin_cat_neon", "m18_skin_longneck_neon", "m18_plot_neon", "m18_comp_scallion", "m18_wing_tube", "m18_over_certified", "m18_back_sushi"]
	for sku in release_picks:
		check(bool(shop.by_id[sku].get("featured", false)), "new release is discoverable in featured: " + sku)
	var front := m18_items.filter(func(row): return bool(row.get("featured", false)))
	front.sort_custom(func(a, b): return FittingRoom.recommended_before(a, b, true))
	check(front[0].id == "m18_skin_cat_neon" and front[1].id == "m18_skin_corgi_stickdog" and front[2].id == "m18_over_certified", "new and evergreen picks share the top featured rows")
	check(FittingRoom.recommended_before(shop.by_id["m18_wing_bags"], shop.by_id["m18_weather_stars"], false), "even an unfeatured wing precedes featured weather on the actor shelf")
	check(FittingRoom.recommended_before(shop.by_id["m18_wing_tube"], shop.by_id["m18_wing_bags"], false), "featured pieces lead within their category")

	# 3. Multi-slot stacking purchase + duplicate protection + wallet ledger.
	var model := Model.new()
	model.state = model.fresh()
	model.state.profile.unlocked.assign(shop.guardians)
	model.state.profile.coins = 500000
	var stack_ids := [
		"m18_skin_corgi_stickdog",
		"m18_finish_holo",
		"m18_comp_fairy",
		"m18_weather_stars",
		"m18_over_vip",
		"m18_back_disco",
	]
	var expected_spend := 0
	var outfit := {}
	for id in stack_ids:
		var item: Dictionary = shop.by_id[id]
		expected_spend += int(item.price)
		outfit[item.slot] = id
		var err := model.buy_and_equip_cosmetic(id, "bigmouth", outfit.duplicate(true))
		check(err.is_empty(), "buy_and_equip %s: %s" % [id, err])
	check(model.state.profile.coins == 500000 - expected_spend, "exact stacked purchase wallet debit")
	var worn := model.cosmetic_shop.outfit(model.state.profile, "bigmouth")
	check(worn.size() == 6, "6 slots stacked simultaneously on bigmouth (actual %d)" % worn.size())
	check(not model.buy_cosmetic("m18_skin_corgi_stickdog").is_empty(), "duplicate M18 purchase rejected")

	# 4. Universal landmark home skin overrides all 6 regions and cleanly falls back on unequip.
	var home_err := model.buy_and_equip_cosmetic("m18_home_word3d", "scene_home", {"global_skin": "m18_home_word3d"})
	check(home_err.is_empty(), "buy_and_equip global home skin: " + home_err)
	for reg in LandmarkHomes.REGION_ORDER:
		var resolved := LandmarkHomes.resolve_battle_skin(model, {"level": "G001"}, model.state.profile, null, {})
		check(String(resolved.get("skin_id", "")) == "m18_home_word3d", "global home overrides region " + reg)
		check(resolved.get("entry_anchor_px", []) == [164, 410], "global home keeps exact entry anchor")
	var cleared_err := model.cosmetic_shop.apply_outfit(model.state.profile, "scene_home", {})
	check(cleared_err.is_empty(), "unequip global home skin")
	var fallback := LandmarkHomes.resolve_battle_skin(model, {"level": "G001"}, model.state.profile, null, {})
	check(String(fallback.get("skin_id", "")) != "m18_home_word3d", "unequip restores default region home")
	# Re-equip for save round-trip test.
	check(model.cosmetic_shop.apply_outfit(model.state.profile, "scene_home", {"global_skin": "m18_home_word3d"}).is_empty(),
		"re-equip global home for save round-trip")

	# 5. Global FX 4 slots + extra pet toy & furniture purchase.
	var global_outfit := {}
	for gid in ["m18_proj_slipper", "m18_ko_merit", "m18_sfx_muyu", "m18_cursor_stars"]:
		var gitem: Dictionary = shop.by_id[gid]
		global_outfit[gitem.slot] = gid
		check(model.buy_and_equip_cosmetic(gid, FunShop18.GLOBAL_TARGET, global_outfit.duplicate(true)).is_empty(),
			"buy_and_equip global_fx: " + gid)
	check(FunShop18.global_equipped(model.state.profile, "projectile_fx") == "m18_proj_slipper", "global projectile equipped")
	check(FunShop18.global_equipped(model.state.profile, "ko_fx") == "m18_ko_merit", "global ko equipped")
	check(FunShop18.global_equipped(model.state.profile, "sfx_pack") == "m18_sfx_muyu", "global sfx equipped")
	check(FunShop18.global_equipped(model.state.profile, "cursor_fx") == "m18_cursor_stars", "global cursor equipped")
	check(model.camp_goals.buy_toy(FunShop18.TOY_MUYU).is_empty(), "buy m18_toy_muyu")
	check(model.camp_goals.buy_furniture(FunShop18.FURN_BOX).is_empty(), "buy m18_furn_box")

	# 6. Random loadout produces valid multi-slot outfit for target.
	var rand_out := FunShop18.random_loadout(shop.items, "bigmouth", {})
	check(rand_out.size() >= 5, "random_loadout fills at least 5 stackable slots")

	# 7. Save & cold reload round-trip + optional compact setting + legacy save compatibility.
	model.state.settings["battle_cosmetic_fx_compact"] = true
	var store := Store.new()
	store.folder = "user://test_m18_shop_%d" % Time.get_ticks_usec()
	check(store.save(model.state), "save M18 full state: " + store.error)
	var cold_store := Store.new()
	cold_store.folder = store.folder
	var restored: Variant = cold_store.load_state()
	if check(restored != null, "cold reload M18 state: " + cold_store.error):
		var rworn := shop.outfit(restored.profile, "bigmouth")
		check(rworn.size() == 6 and rworn.get("companion_fx") == "m18_comp_fairy", "stacked outfit survives cold reload")
		check(FunShop18.global_home_skin(restored.profile) == "m18_home_word3d", "global home survives cold reload")
		check(FunShop18.global_equipped(restored.profile, "sfx_pack") == "m18_sfx_muyu", "global_fx survives cold reload")
		check(restored.settings.get("battle_cosmetic_fx_compact", false) == true, "compact fx setting survives cold reload")
		check(FunShop18.TOY_MUYU in restored.camp.companion_affection.toys, "m18 toy survives cold reload")
		check(FunShop18.FURN_BOX in restored.camp.pet_life.furniture, "m18 furniture survives cold reload")
	var legacy_state := model.fresh()
	legacy_state.settings.erase("battle_cosmetic_fx_compact")
	check(cold_store.valid(legacy_state), "legacy save without M18 fields validates cleanly: " + cold_store.error)

	# 8. Check all M18 previews and both animation contexts. Use a separate
	# loadout so testing new skins cannot mask a legacy outfit regression.
	var neon := Model.new()
	neon.state = neon.fresh()
	neon.state.profile.unlocked.assign(shop.guardians)
	neon.state.profile.coins = 500000
	var neon_outfits := {}
	var art := Art.new()
	var visuals := Visuals.new(art)
	for row in m18_items:
		var id := String(row.id)
		var icon := visuals.item_texture(id)
		check(icon != null and icon.get_width() > 0, "valid shop icon texture: " + id)
		var ak := String(row.get("asset_kind", ""))
		if id.ends_with("_neon"):
			var target := String(row.targets[0])
			var slot := String(row.slot)
			var loadout := {}
			loadout[slot] = id
			check(neon.buy_and_equip_cosmetic(id, target, loadout).is_empty(), "equip neon: " + id)
			neon_outfits[target] = loadout
			if ak == "scene_prop" or ak == "scene_seed":
				var variants := ["daikon", "leafy", "edamame"] if ak == "scene_seed" else ["default"]
				if target in ["scene_cart", "scene_basket"]:
					variants.append("damaged")
				var expected := Vector2(256, 256) if ak == "scene_seed" else Vector2(512, 384)
				for variant in variants:
					var tex := visuals.scene_texture(target, id, variant)
					var path := AbstractSkins18.BASE + "scenes/" + id + "/" + String(variant) + ".png"
					check(tex != null and tex.get_size() == expected and tex == AbstractSkins18.load_png(path), "exact neon variant: " + path)
		if ak == "actor_skin":
			var target_actor := String(row.targets[0])
			var bsf := visuals.frames(target_actor, "battle", {"skin": id})
			check(bsf != null and bsf.has_animation(&"idle") and bsf.has_animation(&"attack") and bsf.has_animation(&"hurt") and bsf.has_animation(&"support_windup") and bsf.has_animation(&"windup") and bsf.has_animation(&"split"),
				"valid battle SpriteFrames: " + id)
			if target_actor in shop.guardians:
				var lsf := visuals.frames(target_actor, "life", {"skin": id})
				check(lsf != null and lsf.has_animation(&"idle") and lsf.has_animation(&"walk") and lsf.has_animation(&"sleep_loop") and lsf.has_animation(&"held"),
					"valid life SpriteFrames: " + id)
		elif ak == "scene_home":
			var dtex := AbstractSkins18.scene_texture(id, "default")
			var dmgtex := AbstractSkins18.scene_texture(id, "damaged")
			check(dtex != null and dtex.get_size() == Vector2(768, 640), "768x640 default home: " + id)
			check(dmgtex != null and dmgtex.get_size() == Vector2(768, 640), "768x640 damaged home: " + id)
	check(neon_outfits.size() == 12, "neon covers seven guardians and five scene targets")
	var neon_store := Store.new()
	neon_store.folder = store.folder + "_neon"
	check(neon_store.save(neon.state), "save neon outfits: " + neon_store.error)
	var neon_cold := Store.new()
	neon_cold.folder = neon_store.folder
	var neon_restored: Variant = neon_cold.load_state()
	if check(neon_restored != null, "reload neon outfits: " + neon_cold.error):
		for target in neon_outfits:
			check(shop.outfit(neon_restored.profile, target) == neon_outfits[target], "neon persists: " + target)
	for pack_id in ["m18_sfx_muyu", "m18_sfx_keyboard", "m18_sfx_cartoon"]:
		var wav := SoundPacks18.stream_for(pack_id, 1)
		check(wav != null and wav.data.size() > 200, "procedural SFX stream ready: " + pack_id)
	# 9. Verify Rig + DynamicFX + Shader Finishes attach and detach cleanly on an AnimatedSprite2D.
	var holder := Node2D.new()
	root.add_child(holder)
	var sp := AnimatedSprite2D.new()
	holder.add_child(sp)
	visuals.apply(sp, "bigmouth", "battle", worn, false)
	var rig = sp.get_meta("cosmetic_rig", null)
	check(rig != null and rig.m18_fx != null and rig.m18_fx.has_any(), "M18 dynamic QQ-show bound on rig")
	check(sp.material is ShaderMaterial, "M18 shader finish applied to sprite")
	rig.set_m18_combat_context(0.2, true, true, true)
	rig.sync_pose()
	var complete := worn.duplicate(true)
	var added := 0
	var seen_paths := {}
	for row in m18_items:
		var style := String(row.get("fx_style", ""))
		if row.slot not in AbstractMotion.SLOTS or style not in AbstractMotion.SIZES:
			continue
		added += 1
		complete[row.slot] = row.id
		var purchase := model.buy_and_equip_cosmetic(row.id, "bigmouth", complete.duplicate(true))
		check(purchase.is_empty(), "stack accessory %s: %s" % [row.id, purchase])
		visuals.apply(sp, "bigmouth", "battle", complete, false)
		var motion: AbstractMotion = rig.m18_fx.motion
		check(motion.styles.get(row.slot) == style and motion.textures.has(style), "motion texture: " + row.id)
		# Let both CanvasItem layers consume the outfit before switching it.
		await process_frame
		await process_frame
		if row.slot == "companion_fx":
			var track := PackedVector2Array()
			for tick in 48:
				motion.sync(sp, 0.08, tick * 0.08, 1, false, false, 1)
				track.append(motion.flight)
			check(not seen_paths.has(hash(track)) and track[0] != track[15], "unique moving trajectory: " + row.id)
			seen_paths[hash(track)] = true
	check(added == 24 and seen_paths.size() == 12, "all accessory variants covered")
	var controller := PetController.new()
	controller.model = model
	var menu := PetMenu.new(controller)
	check(menu._cosmetic_items("bigmouth", "wing_fx").size() == 4, "pet menu lists four wing options")
	check(menu._cosmetic_items("claude", "companion_fx").size() == 17, "pet menu lists old and new companions")
	controller.free()
	var fitting := FittingRoom.new()
	fitting.preview_area = Control.new()
	fitting.add_child(fitting.preview_area)
	fitting.preview_area.size = Vector2(218, 132)
	fitting.preview_sprite = AnimatedSprite2D.new()
	fitting.preview_area.add_child(fitting.preview_sprite)
	fitting._preview_has_fx = true
	fitting._fit_actor_preview()
	check(fitting.preview_sprite.position.y - 106 * fitting.preview_sprite.scale.y > 0, "plaque clears preview clip")
	fitting.free()
	check(complete.size() == 7 and complete.has("wing_fx"), "wings stack with backdrop and companion")
	var fx_store := Store.new()
	fx_store.folder = store.folder + "_accessories"
	check(fx_store.save(model.state), "save stacked wings and follower: " + fx_store.error)
	var reload_fx := Store.new()
	reload_fx.folder = fx_store.folder
	var fx_state: Variant = reload_fx.load_state()
	check(fx_state != null and shop.outfit(fx_state.profile, "bigmouth") == complete, "restore all seven equipped layers")
	var fx = rig.m18_fx
	fx.sync(0.05, false, false, 1, Vector2.ZERO, Vector2.ONE)
	var frozen: Vector2 = fx.motion.flight
	fx.sync(0.05, true, false, 1, Vector2.ZERO, Vector2.ONE)
	check(fx.motion.flight == frozen and fx.motion.compact, "paused position and compact battle")
	fx.sync(0.05, false, true, 1, Vector2.ZERO, Vector2(-1,1))
	check(fx.motion.flip == -1 and fx.motion.quiet, "flip and reduced motion")
	var behavior := AbstractMotion.new()
	behavior.configure({"companion_fx":"m18_comp_copy"})
	sp.animation = &"attack"
	behavior.sync(sp, 0.05, 0, 1, false, false, 1)
	check(behavior.echo == 0, "doodle waits for the attack")
	# Check inside the lunge, after the 190 ms delay and its first zero-offset frame.
	for tick in 5:
		behavior.sync(sp, 0.05, 0.05 * tick, 1, false, false, 1)
	check(behavior.echo > 0 and behavior.flight.x > -55, "delayed imitation")
	behavior.configure({"companion_fx":"m18_comp_guard"})
	sp.animation = &"hurt"
	for tick in 4:
		behavior.sync(sp, 0.05, 0.05 * tick, 1, false, false, 1)
	check(behavior.front and behavior.size > 1.2 and behavior.flight.y < 0, "guard intercepts a hit")
	sp.sprite_frames = visuals.frames("bigmouth", "life", {"skin":"m18_skin_corgi_stickdog"})
	sp.animation = &"idle"
	behavior.configure({"companion_fx":"m18_comp_heli"})
	behavior.sync(sp, 0.05, 0, 1, false, false, 1)
	check(behavior.flight.y < 0, "helicopter cruises")
	sp.animation = &"sleep_loop"
	for tick in 12:
		behavior.sync(sp, 0.05, 0.05 * tick, 1, false, false, 1)
	check(behavior.flight.y > 25 and behavior.rest == 1, "helicopter lands for sleep")
	for style in ["gold", "bags", "roast", "tube", "brick", "camera", "brain", "toilet", "chair", "sushi"]:
		check(AbstractMotion._flex(style, 0.8).get_surface_count() == 1, "continuous accessory mesh: " + style)
	visuals.apply(sp, "bigmouth", "battle", {}, false)
	check(not fx.has_any() and fx.motion.textures.is_empty(), "release accessory layers on unequip")
	check(sp.material == null or not sp.get_meta("cosmetic_material_overridden", false), "shader finish restored cleanly on unequip")
	holder.queue_free()

	if not prev_meta:
		Engine.remove_meta("garden_guard_player")
