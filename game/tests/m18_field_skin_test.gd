extends SceneTree
## Exercise the production campaign presenter after the fitting-room renderer.
const Skins = preload("res://scripts/garden_guard/m18_abstract_skins.gd")
const Shop = preload("res://scripts/garden_guard/m18_fun_shop.gd")
const Factory = preload("res://scripts/garden_guard/m14/factory.gd")
const Field = preload("res://scripts/garden_guard/m14/render_view.gd")
const Actor = preload("res://scripts/garden_guard/actor_view.gd")
const Art = preload("res://scripts/garden_guard/m14/generated/core/m12_corgi_library.gd")
const Visuals = preload("res://scripts/garden_guard/s5_cosmetic_visuals.gd")

class Controller extends Node:
	var model
	var battle_result_effect
	var accumulator := 0.0

var failures := []
var assertions := 0

func check(ok: bool, label: String) -> void:
	assertions += 1
	if not ok:
		failures.append(label)
		print("FAIL ", label)

func _initialize() -> void:
	if "--test-user" not in OS.get_cmdline_user_args() or DisplayServer.get_name() != "headless":
		quit(2)
		return
	Engine.set_meta("garden_guard_player", true)
	Engine.set_meta("garden_guard_m14_campaign", true)
	call_deferred("run")

func run() -> void:
	var m = Factory.build("G001")
	check(m != null, "initialize G001 " + Factory.last_error)
	if m != null:
		exercise(m)
	Engine.remove_meta("garden_guard_player")
	Engine.remove_meta("garden_guard_m14_campaign")
	var result := {"assertions": assertions, "failures": failures, "passed": failures.is_empty()}
	var file := FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.WRITE)
	file.store_string(JSON.stringify(result, "  "))
	file.close()
	print("M18 field ", assertions, " checks, ", failures.size(), " failures")
	quit(0 if failures.is_empty() else 1)

func exercise(m) -> void:
	var field := Field.new()
	var app := Controller.new()
	app.model = m
	field.app = app
	var art := Art.new()
	var visuals := Visuals.new(art)
	art.install_wardrobe(visuals)
	var skin := "m18_skin_corgi_stickdog"
	var wing := "m18_wing_bags"
	m.state.profile.coins = 100000
	# The campaign requires a checkpoint callback. Keep this test entirely in memory.
	m.economy_persist = func(): return true
	var result: String = m.buy_and_equip_set([skin,wing],"bigmouth",{"skin":skin,"wing_fx":wing})
	check(result.is_empty(), "shop checkout: " + result)
	var outfit: Dictionary = m.cosmetic_shop.outfit(m.state.profile,"bigmouth")
	check(outfit.get("skin") == skin, "skin equipped")
	var pad := -1
	for i in m.m1_layout().pad_to_cell.size():
		if m.placement_error("bigmouth",i) == "":
			pad = i
			break
	check(pad >= 0 and m.place("bigmouth",pad), "place corgi")
	if m.state.battle.guardians.is_empty():
		field.free()
		app.free()
		return
	var g: Dictionary = m.state.battle.guardians.back()
	var view := Actor.new()
	root.add_child(view)
	view.setup(art,"bigmouth",1.0,true)
	view.enable_guard_animation()
	visuals.apply(view.sprite,"bigmouth","battle",outfit)
	view.applied_outfit = outfit.duplicate()
	var expected := visuals.frames("bigmouth","battle",outfit)
	check(view.sprite.sprite_frames == expected and expected != Art.frame_set("battle"), "abstract battle body before field sync")
	var landing := AnimatedSprite2D.new()
	view.add_child(landing)
	visuals.apply(landing,"bigmouth","life",outfit)
	view.begin_landing(landing)
	check(landing.sprite_frames == visuals.frames("bigmouth","life",outfit), "matching landing skin")
	view.end_landing()
	m.chosen_routes["bigmouth"] = "bigmouth_bump"
	m.state.battle.food = 60
	for tier in 3:
		if tier > 0:
			check(m.train(m.quote(g.id)), "train tier %d" % tier)
		var base := visuals.frames("bigmouth","battle",outfit)
		expected = Skins.build_actor_frames("bigmouth",skin,"battle",art,"bigmouth_bump",tier)
		check((expected == base) == (tier == 0), "distinct campaign tier %d" % tier)
		for repeat in 2:
			field.sync_guard_animation(view,g,m.state.battle,tier == 0 and repeat == 0)
			view.render_guard()
			check(view.sprite.sprite_frames == expected, "skin after sync tier %d pass %d" % [tier,repeat])
			check(view.sprite.get_meta("cosmetic_rig").m18_fx.motion.styles.get("wing_fx") == "bags", "wings survive")
		check(view.get_meta("m45_v5_tier",-1) == tier, "field observes tier %d" % tier)
		check(view.current_foot_offset == 48 and view.sprite.visible, "visible and grounded after landing")
		var motion = view.get_node("M12F1Motion")
		motion.set_frame("m12_bite", 2)
		check(view.sprite.sprite_frames == expected and view.sprite.animation == &"m12_bite", "corgi bite uses shop sheet")
		if tier > 0:
			motion.strike_ready = true
			view.guard_animation.enter(&"attack_windup",&"attack",.14)
			for i in 2:
				view.guard_animation.age = .01 + .09*i
				motion._process(0.)
				check(view.sprite.animation == &"m16_strike" and view.sprite.frame == i, "strike windup %d frame %d" % [tier,i])
			check(motion.painted_contact("strike",2).is_finite(),"skin impact point")
			motion.strike_ready = false
			view.guard_animation.enter(&"idle",&"idle",0.)
		# Exercise a live wardrobe change on the same placed actor.
		var plain := {"wing_fx":wing}
		visuals.apply(view.sprite,"bigmouth","battle",plain)
		view.applied_outfit = plain
		field.sync_guard_animation(view,g,m.state.battle,false)
		var original: SpriteFrames = view.sprite.sprite_frames
		check(not view.uses_m18_body() and (original == Art.frame_set("battle") if tier == 0 else view.has_meta("m12_v2_body")), "restore original tier %d" % tier)
		visuals.apply(view.sprite,"bigmouth","battle",outfit)
		view.applied_outfit = outfit.duplicate()
		field.sync_guard_animation(view,g,m.state.battle,false)
		check(view.sprite.sprite_frames == expected and not view.has_meta("m12_v2_body"), "re-equip skin at tier %d" % tier)
	check_all_forms(art,view)
	view.free()
	field.free()
	app.free()

func check_all_forms(art, placed) -> void:
	var count := 0
	var original: SpriteFrames = placed.sprite.sprite_frames
	for row in Shop.items():
		if row.get("asset_kind") != "actor_skin":
			continue
		var actor := str(row.targets[0])
		if not Skins.EVOLUTION_ROUTES.has(actor):
			continue
		var skin := str(row.id)
		var view := Actor.new()
		root.add_child(view)
		view.setup(art,actor,1.0,true)
		view.enable_guard_animation()
		var base := Skins.build_actor_frames(actor,skin,"battle",art)
		view.sprite.sprite_frames = base
		var seen := [base]
		for route in Skins.EVOLUTION_ROUTES[actor]:
			for tier in [1,2]:
				count += 1
				view.sync_m18_form(route,tier)
				var frames := view.sprite.sprite_frames
				var form := str(route)+"_"+str(tier)
				var label := skin+" "+form
				check(frames not in seen and frames.get_meta("m18_form","") == form,label)
				seen.append(frames)
				for clip in ["idle","move","attack","hurt","skill"]:
					check(frames.has_animation(clip) and frames.get_frame_count(clip) == (2 if clip=="hurt" else 4),label+" "+clip)
				if actor=="bigmouth":
					check(frames.has_animation("m16_strike"),label+" strike")
				view.sync_m18_form(route,tier)
				check(view.sprite.sprite_frames == frames and placed.sprite.sprite_frames == original,label+" independent")
		view.sync_m18_form("",0)
		check(view.sprite.sprite_frames == base,skin+" restore")
		view.free()
	check(count == 72,"all guardian evolutions")
