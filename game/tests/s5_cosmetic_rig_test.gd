extends SceneTree
const Rig = preload("res://scripts/garden_guard/s5_cosmetic_rig.gd")
const Visuals = preload("res://scripts/garden_guard/s5_cosmetic_visuals.gd")
var assertions := 0
var failures: Array[String] = []


func check(ok: bool, label: String) -> void:
	assertions += 1
	if not ok:
		failures.append(label)
		push_error(label)


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or not "--test-user" in args:
		quit(2)
		return
	var image := Image.create(128,128,false,Image.FORMAT_RGBA8)
	image.fill(Color.WHITE)
	var texture := ImageTexture.create_from_image(image)
	var frames := SpriteFrames.new()
	frames.add_animation("idle")
	frames.add_frame("idle",texture)
	frames.add_frame("idle",texture)
	frames.add_animation("walk_no_ball")
	frames.add_frame("walk_no_ball",texture)
	var hd := ImageTexture.create_from_image(Image.create(256,256,false,Image.FORMAT_RGBA8))
	frames.add_animation("attack")
	for i in 3:
		frames.add_frame("attack",hd)
	var sprite := AnimatedSprite2D.new()
	root.add_child(sprite)
	sprite.sprite_frames = frames
	sprite.animation = "idle"
	var poses := {
		"idle":{"0":{"head":{"position":[3,-40]}},
				"1":{"head":{"position":[7,-34],"rotation_deg":12,"layer":"behind"}}},
		"attack":{"0":{"head":{"position":[-2,-11],"scale":[.6,.6]}}},
	}
	var rig := Rig.new()
	root.add_child(rig)
	rig.bind(sprite,poses)
	rig.equip(texture,null)
	check(rig.head.position == Vector2(3,-40), "original idle attachment")
	sprite.frame = 1
	check(rig.head.position == Vector2(7,-34), "synchronous frame update")
	check(rig.head.show_behind_parent, "authored rear layer")
	check(is_equal_approx(rig.head.rotation_degrees,12.0), "authored rotation")
	sprite.flip_h = true
	rig.sync_pose()
	check(rig.head.position == Vector2(-7,-34), "mirror position")
	check(rig.head.scale.x < 0, "mirror artwork")
	check(is_equal_approx(rig.head.rotation_degrees,-12.0), "mirror rotation")
	sprite.position = Vector2(33,77)
	sprite.scale = Vector2(.7,.9)
	rig.sync_pose()
	check(rig.transform == sprite.transform, "parent transform")
	check(rig.head.visible, "visible default")
	check(rig.missing.is_empty(), "no missing base frames")
	sprite.flip_h = false
	sprite.frame = 0
	var tracks := {"idle":[[4,-35],[8,-31]], "extended":[[1,-12],[2,-13],[3,-14]]}
	var correction := {"sx":1.2,"sy":.8,"rotation_deg":9,"angles":{"idle":[2,-3],"extended":[0,0,5]},
			"layers":{"idle":["front","hidden"]}, "scales":{"idle":[[1,.5],[1,.8]]},
			"contact":.22, "art_width":77}
	rig.equip(texture,texture,Vector2(1,3),.75,Vector2(-7,4),tracks,correction)
	check(rig.head.position == Vector2(5,-32) and rig.head.offset == Vector2(7,-4), "crown and painted brim pivot")
	check(rig.head.scale.is_equal_approx(Vector2(.9,.3)), "nonuniform foreshortening")
	check(is_equal_approx(rig.head.rotation_degrees,11.0), "per-frame angle")
	check(rig.contact.visible and rig.contact.texture == texture and rig.contact.get_index() < rig.head.get_index(),
			"brim shadow uses the active silhouette before the front layer")
	var corner := Vector2(9,12)
	var original := rig.head.transform * corner
	for flip in [Vector2(-1,1), Vector2(-1,-1), Vector2(1,-1)]:
		sprite.flip_h = flip.x < 0
		sprite.flip_v = flip.y < 0
		rig.sync_pose()
		var projected: Vector2 = rig.head.transform * corner
		check(projected.is_equal_approx(original * flip), "mirrored projected brim corner "+str(flip))
		check(rig.contact.scale.is_equal_approx(flip), "silhouette mirrors with pose")
	sprite.flip_v = false
	sprite.frame = 1
	check(not rig.head.visible and not rig.contact.visible and rig.aura.visible, "authored occlusion hides only headwear")
	sprite.frame = 0
	check(rig.head.visible and rig.contact.visible, "visibility restored after occlusion")
	sprite.animation = "attack"
	sprite.frame = 2
	check(rig.head.position.is_equal_approx(Vector2(8,-22)) and rig.contact.texture == hd,
			"extended sheet uses its own HD contact track")
	check(is_equal_approx(rig.head.rotation_degrees,14.0), "extended sheet has independent angle")
	rig.equip(texture,null)
	check(rig.head.position == Vector2(-4,-22) and not rig.contact.visible, "legacy fallback holds preceding anchor without stale shade")
	sprite.animation = "walk_no_ball"
	check(rig.head.position.is_equal_approx(Vector2(7.75,-34)), "ball-free walk applies the original subpixel sway")
	rig.equip(null,null)
	check(not rig.head.visible and not rig.aura.visible and not rig.contact.visible, "unequipping clears all attachment layers")
	check(rig.missing.is_empty(), "no missing extended poses")
	var visuals := Visuals.new()
	visuals.head_fits = {
		"test/*/*":{"offset":[2,3],"hats":{"sy":.87, "offset":[4,1]},"pins":{"rotation_deg":-16}},
		"test/default/battle":{"slots":{"straw_hat":{"sx":1.1, "offset":[-3,2]}}}
	}
	var hat := visuals.head_fit("test/default/battle","straw_hat")
	check(hat.offset == [-3,2] and hat.sx == 1.1 and hat.sy == .87, "item overrides group without adding offsets twice")
	var clip := visuals.head_fit("test/default/life","paper_bow")
	check(clip.offset == [2,3] and clip.rotation_deg == -16 and not clip.has("sy"), "pins do not inherit hat geometry")
	check(visuals.head_fit("unsupported/default/life","straw_hat").is_empty(), "missing correction keeps baseline")
	sprite.free()
	rig.free()
	if not args[0].begins_with("--"):
		var file := FileAccess.open(args[0],FileAccess.WRITE)
		file.store_string(JSON.stringify({"assertions":assertions,"failures":failures}, "\t"))
		file.close()
	print("Cosmetic rig: ", assertions, " assertions; ", failures.size(), " failures")
	quit(0 if failures.is_empty() else 1)
