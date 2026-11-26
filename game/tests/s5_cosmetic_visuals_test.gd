extends SceneTree
const Art = preload("res://scripts/garden_guard/art_library.gd")
const Visuals = preload("res://scripts/garden_guard/s5_cosmetic_visuals.gd")
const Shop = preload("res://scripts/garden_guard/s5_cosmetics.gd")
var library = Art.new()
var visuals = Visuals.new(library)
var assertions = 0
var failures: Array = []
var captures: Array = []
var folder: String
var used_rects: Dictionary = {}
func _initialize() -> void: call_deferred("run")
func check(value: bool, message: String) -> void:
	assertions += 1
	if not value: failures.append(message); push_error(message)
func viewport(dimensions: Vector2i) -> SubViewport:
	var view = SubViewport.new()
	view.size = dimensions
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var paper = ColorRect.new()
	paper.color = Color("f5edda")
	paper.size = dimensions
	view.add_child(paper)
	return view
func draw_image(view: SubViewport) -> Image:
	await process_frame
	await RenderingServer.frame_post_draw
	return view.get_texture().get_image()
func save_image(name: String, image: Image) -> void:
	var path = folder + "/" + name + ".png"
	image.save_png(path)
	captures.append(path)
func fits_companion(decoration: Sprite2D, sprite: AnimatedSprite2D) -> bool:
	if decoration.texture == null: return true
	var id = decoration.texture.get_instance_id()
	if not used_rects.has(id): used_rects[id] = decoration.texture.get_image().get_used_rect()
	var used: Rect2 = Rect2(used_rects[id])
	used.position += decoration.offset - decoration.texture.get_size()*.5
	var bounds = Rect2(sprite.global_position+Vector2(-72,-84),Vector2(144,154)).grow(.6)
	for point in [used.position,Vector2(used.end.x,used.position.y),used.end,Vector2(used.position.x,used.end.y)]:
		if not bounds.has_point(decoration.get_global_transform()*point):return false
	return true
func actor(parent: Node, id: String, context: String, outfit: Dictionary, clip: String, frame: int, point: Vector2) -> AnimatedSprite2D:
	var sprite = AnimatedSprite2D.new()
	parent.add_child(sprite)
	sprite.sprite_frames = visuals.frames(id, context, outfit)
	sprite.position = point
	sprite.scale = Vector2.ONE * (library.life_render_scale(id) if context == "life" else 1.0)
	sprite.play(clip)
	sprite.set_frame_and_progress(frame, .37)
	sprite.pause()
	visuals.apply(sprite, id, context, outfit, true)
	return sprite
func run() -> void:
	var report = OS.get_cmdline_user_args()[0]
	folder = report.get_base_dir() + "/cosmetic_pose_screenshots"
	DirAccess.make_dir_recursive_absolute(folder)
	check(visuals.ready(), "production art ready")
	var poses = 0
	var head_poses = 0
	for key in visuals.config.poses:
		var parts = key.split("/")
		var id: String = parts[0]
		var context: String = parts[2]
		var outfit: Dictionary = {} if parts[1] == "default" else {"skin":str(parts[1])}
		var head_id = {"bigmouth":"straw_hat","claude":"straw_hat","slime":"leaf_cap","deepseek":"deepseek_fieldwear"}.get(id, "")
		if not head_id.is_empty(): outfit.head = head_id
		outfit.aura = "paper_ring"
		var frames = visuals.frames(id, context, outfit)
		var base = visuals.frames(id, context, {})
		var clips = visuals.config.poses[key].keys()
		var view = viewport(Vector2i(1800 if key == "claude/default/battle" else 900, clips.size()*148))
		for n in range(clips.size()):
			var clip: String = clips[n]
			var frame_count: int = base.get_frame_count(clip)
			if id == "claude" and context == "battle" and clip == "idle":
				frame_count = 13 if parts[1] == "default" else 4
			check(frames.get_frame_count(clip) == frame_count and frames.get_animation_speed(clip) == base.get_animation_speed(clip) and frames.get_animation_loop(clip) == base.get_animation_loop(clip), key + "/" + clip + " preserves animation contract")
			var title = Label.new()
			title.text = clip
			title.position = Vector2(3,n*148+12)
			title.add_theme_color_override("font_color",Color("493326"))
			view.add_child(title)
			for i in range(frames.get_frame_count(clip)):
				poses += 1
				var sprite = actor(view,id,context,outfit,clip,i,Vector2(164+i*132,n*148+64))
				var rig = sprite.get_meta("cosmetic_rig")
				check(rig.missing.is_empty() and rig.transform == sprite.transform, key + "/" + clip + str(i) + " exact pose data")
				if not head_id.is_empty():
					head_poses += 1
					check(rig.head.visible and rig.head.texture != null, "head accessory retained in " + key + "/" + clip + str(i))
				var normal_position = rig.head.position if not head_id.is_empty() else Vector2.ZERO
				sprite.flip_h = true
				rig.sync_pose()
				if not head_id.is_empty(): check(is_equal_approx(rig.head.position.x, -normal_position.x) and rig.head.scale.x<0, "mirrored head follows body")
				sprite.flip_h = false
				rig.sync_pose()
		var image = await draw_image(view)
		save_image(key.replace("/","_"),image)
		view.queue_free()
		await process_frame
	check(poses == 679 and head_poses == 621, "all 679 body poses and 621 legacy head poses reviewed")
	var matrix = Node2D.new()
	root.add_child(matrix)
	var combinations = 0
	for item in Shop.new().items:
		check(visuals.item_texture(item.id) != null, "real product art: " + item.id)
		if item.slot != "head" or visuals.config.items[item.id].get("crown_hat",false): continue
		for key in visuals.config.poses:
			var parts = key.split("/")
			if not parts[0] in item.targets: continue
			var outfit: Dictionary = {"head":item.id}
			if parts[1] != "default": outfit.skin = str(parts[1])
			var frames = visuals.frames(parts[0],parts[2],outfit)
			var sprite = actor(matrix,parts[0],parts[2],outfit,"idle",0,Vector2.ZERO)
			var rig = sprite.get_meta("cosmetic_rig")
			for clip in frames.get_animation_names():
				sprite.play(clip)
				sprite.pause()
				for i in range(frames.get_frame_count(clip)):
					sprite.frame = i
					rig.sync_pose()
					combinations += 1
					check(rig.head.visible and rig.missing.is_empty() and rig.head.get_parent()==sprite, item.id+" follows "+key+"/"+str(clip)+str(i))
					check(fits_companion(rig.head,sprite),item.id+" stays inside companion native region in "+key+"/"+str(clip)+str(i))
			sprite.queue_free()
	check(combinations >= 1746, "existing head products cover base and new compatible looks")
	var new_profiles = visuals.config.poses.duplicate()
	new_profiles.merge(visuals.expansion_poses)
	new_profiles.merge(visuals.extra_poses, true)
	verify_hat_widths(matrix, new_profiles)
	var checked_new = 0
	for item in Shop.new().items:
		if not visuals.config.items[item.id].get("crown_hat",false): continue
		for key in new_profiles:
			var parts = key.split("/")
			if not parts[0] in item.targets: continue
			var outfit = {"head":item.id}
			if parts[1] != "default": outfit.skin = str(parts[1])
			var sprite = actor(matrix,parts[0],parts[2],outfit,"idle",0,Vector2.ZERO)
			var rig = sprite.get_meta("cosmetic_rig")
			for clip in sprite.sprite_frames.get_animation_names():
				sprite.play(clip)
				sprite.pause()
				for i in range(sprite.sprite_frames.get_frame_count(clip)):
					sprite.frame = i
					rig.sync_pose()
					check(rig.head.visible and rig.missing.is_empty(),item.id+" follows "+key+"/"+str(clip)+str(i))
					if parts[2] == "life":
						check(fits_companion(rig.head,sprite),item.id+" fits the companion window "+key+"/"+str(clip)+str(i))
					checked_new += 1
			sprite.queue_free()
	check(checked_new > 4000, "new hats and clips exercised across compatible action sets")
	matrix.queue_free()
	var envelope = Node2D.new()
	root.add_child(envelope)
	for key in visuals.config.poses:
		var p = key.split("/")
		for decoration in ["fireflies","falling_leaves","bubbles","paper_ring"]:
			var outfit: Dictionary={"aura":decoration}
			if p[1]!="default":outfit.skin=str(p[1])
			var sprite = actor(envelope,p[0],p[2],outfit,"idle",0,Vector2.ZERO)
			var rig = sprite.get_meta("cosmetic_rig")
			for clip in sprite.sprite_frames.get_animation_names():
				sprite.play(clip); sprite.pause()
				for i in range(sprite.sprite_frames.get_frame_count(clip)):
					sprite.frame=i
					for bob_phase in [PI/4.4,3*PI/4.4]:
						rig.clock=bob_phase; rig.reduced_motion=false; rig.sync_pose()
						check(fits_companion(rig.aura,sprite),decoration+" avoids native clipping in "+key+"/"+str(clip)+str(i))
			sprite.queue_free()
	envelope.queue_free()
	# Actual rendered presence catches decorations accidentally hidden by a scene
	# background even when their node visibility flag is still true.
	for id in ["bigmouth","claude","slime","armadillo"]:
		var view = viewport(Vector2i(160,160))
		var sprite = actor(view,id,"battle",{},"idle",0,Vector2(80,80))
		var original = await draw_image(view)
		for decoration in ["fireflies","falling_leaves","bubbles","paper_ring"]:
			visuals.apply(sprite,id,"battle",{"aura":decoration},true)
			var decorated = await draw_image(view)
			var different = 0
			for y in range(160):
				for x in range(160):
					if original.get_pixel(x,y) != decorated.get_pixel(x,y): different += 1
			check(different>12, decoration+" actually renders around "+id+": "+str(different)+" pixels")
			save_image(id+"_"+decoration,decorated)
		view.queue_free()
		await process_frame
	# Render each localized palette against its own baseline. Pixels outside its
	# explicit mask (including face, eyes, hair and outlines) must remain intact.
	for id in ["bigmouth","claude","slime","armadillo"]:
		var skins = ["default",id+"_garden"]
		if id == "claude": skins.append_array(["claude_coco", "claude_doubao"])
		for skin in skins:
			var outfit: Dictionary = {} if skin == "default" else {"skin":skin}
			var frames = visuals.frames(id,"battle",outfit)
			var size = frames.get_frame_texture("idle",0).get_width()
			var view = viewport(Vector2i(size,size))
			var sprite = actor(view,id,"battle",outfit,"idle",0,Vector2(size,size)*.5)
			var original = await draw_image(view)
			outfit.color = id+"_palette"
			visuals.apply(sprite,id,"battle",outfit,true)
			var colored = await draw_image(view)
			var mask = visuals.texture(visuals.config.masks[id+"/"+skin+"/battle"].idle).get_image()
			var changed = 0
			var outside = 0
			for y in range(size):
				for x in range(size):
					var before = original.get_pixel(x,y)
					var after = colored.get_pixel(x,y)
					var difference = absf(before.r-after.r)+absf(before.g-after.g)+absf(before.b-after.b)
					if difference > .03:
						changed += 1
						if mask.get_pixel(x,y).r < .01: outside += 1
			check(changed>3 and outside<=4, id+"/"+skin+" colors only its approved region: "+str(changed)+" changed; "+str(outside)+" outside")
			save_image(id+"_"+skin+"_palette",colored)
			outfit.erase("color")
			visuals.apply(sprite,id,"battle",outfit,true)
			check(sprite.material == null, "removing palette restores original material")
			view.queue_free()
			await process_frame
	var holder = Node2D.new()
	root.add_child(holder)
	var moving = actor(holder,"claude","battle",{},"attack",2,Vector2.ZERO)
	moving.speed_scale = .57
	moving.flip_h = true
	visuals.apply(moving,"claude","battle",{"skin":"claude_garden","color":"claude_palette","head":"straw_hat"},true)
	check(moving.animation == "attack" and moving.frame == 2 and is_equal_approx(moving.frame_progress,.37) and not moving.is_playing() and is_equal_approx(moving.speed_scale,.57) and moving.flip_h, "skin swap preserves animation phase, pause, speed and direction")
	var other = actor(holder,"claude","battle",{"color":"claude_palette"},"idle",0,Vector2.ZERO)
	check(other.material != moving.material, "palette materials are isolated per actor instance")
	var untouched = actor(holder,"slime","battle",{},"idle",0,Vector2.ZERO)
	var original_frames = untouched.sprite_frames
	visuals.apply(untouched,"shell_slime","battle",{"skin":"slime_garden","color":"slime_palette"})
	check(untouched.sprite_frames == original_frames and untouched.material == null, "shared enemy renderer does not change unsupported logical enemy types")
	await verify_expansion()
	await verify_hat_landmarks()
	holder.queue_free()
	var file = FileAccess.open(report,FileAccess.WRITE)
	file.store_string(JSON.stringify({"assertions":assertions,"failures":failures,"poses":poses,"head_poses":head_poses,"captures":captures},"  "))
	print("Cosmetic visual checks: ",assertions," assertions; ",failures)
	await process_frame
	quit(0 if failures.is_empty() else 1)

func verify_hat_widths(parent: Node2D, profiles: Dictionary) -> void:
	for item in Shop.new().items:
		if item.kind != "hat": continue
		var hat: Dictionary = visuals.hat_fit.hats.get(item.id, {})
		check(hat.has("art_width"), item.id + " has visible width data")
		if not hat.has("art_width"): continue
		var art_width: int = visuals.equipment_texture(item.id).get_image().get_used_rect().size.x
		check(art_width == hat.art_width, item.id + " width matches the painted pixels")
		for key in profiles:
			var parts: PackedStringArray = key.split("/")
			if parts[0] not in item.targets: continue
			var look: Dictionary = visuals.hat_fit.looks.get(key.get_base_dir(), {})
			check(look.has("hat_width"), key + " has a calibrated hat width")
			if not look.has("hat_width"): continue
			var outfit := {"skin": parts[1], "head": item.id}
			var sprite := actor(parent, parts[0], parts[2], outfit, "idle", 0, Vector2.ZERO)
			var rig: Node2D = sprite.get_meta("cosmetic_rig")
			var units := sprite.sprite_frames.get_frame_texture("idle", 0).get_width() / 128.0
			var width := art_width * absf(rig.head.scale.x) / units
			var expected: float = look.hat_width * hat.get("width_factor", 1.0)
			check(is_equal_approx(width, expected), item.id + " matches the calibrated idle width in " + key)
			sprite.queue_free()

func verify_hat_landmarks() -> void:
	var view := viewport(Vector2i(1050, 575))
	var looks := [
		["deepseek", "default"], ["deepseek", "deepseek_gamini"], ["deepseek", "deepseek_gqt"],
		["claude", "default"], ["claude", "claude_garden"], ["claude", "claude_coco"], ["claude", "claude_doubao"],
	]
	for column in looks.size():
		var look: Array = looks[column]
		var id: String = look[0]
		var skin: String = look[1]
		var hat := "deepseek_fieldwear" if id == "deepseek" else "straw_hat"
		var label := Label.new()
		label.text = id + " / " + skin.trim_prefix(id + "_")
		label.position = Vector2(column*150+7, 8)
		label.add_theme_color_override("font_color", Color("493326"))
		view.add_child(label)
		var poses := [["life", "idle", 0], ["life", "sleep_loop", 0], ["battle", "attack", 2], ["life", "held", 1]]
		for row in poses.size():
			var pose: Array = poses[row]
			var sprite := actor(view, id, pose[0], {"skin":skin, "head":hat}, pose[1], pose[2], Vector2(column*150+75, row*135+102))
			var rig: Node2D = sprite.get_meta("cosmetic_rig")
			var brim: Array = visuals.hat_fit.hats[hat].brim
			check(rig.head.offset == -Vector2(brim[0],brim[1]), skin+" rotates about the visible brim")
			var texture: Texture2D = sprite.sprite_frames.get_frame_texture(pose[1], pose[2])
			var image := texture.get_image()
			var contact := Vector2i(rig.head.position + texture.get_size()*.5)
			check(image.get_pixelv(contact).a > 0.7, skin+" brim contacts opaque head pixels in "+pose[1])
			if skin == "default" and id == "deepseek" and row == 0:
				check(absf(rig.head.position.x/4.0)<25.0 and rig.head.position.y/4.0 < -12, "basketball chicken's cap rests above its face")
	save_image("reviewed_hat_landmarks", await draw_image(view))
	view.queue_free()

func verify_expansion() -> void:
	var count = 0
	var catalog = viewport(Vector2i(960, 640))
	var clips_preview = viewport(Vector2i(960, 640))
	var products = Shop.new().items
	var index = 0
	for key in visuals.expansion_poses:
		var parts = key.split("/")
		var id: String = parts[0]
		var context: String = parts[2]
		var outfit = {"head": id+"_fieldwear", "aura":"dew_charms"}
		var point = Vector2(80+(index%6)*160, 88+floori(index/6.0)*200)
		var sprite = actor(catalog, id, context, outfit, "idle", 0, point)
		var rig = sprite.get_meta("cosmetic_rig")
		check(visuals.frames(id, context, outfit) == visuals.frames(id, context, {}), key+" retains base action timing")
		for clip in sprite.sprite_frames.get_animation_names():
			sprite.play(clip)
			sprite.pause()
			for i in range(sprite.sprite_frames.get_frame_count(clip)):
				sprite.frame = i
				sprite.flip_h = false
				rig.sync_pose()
				var anchor = visuals.expansion_poses[key][str(clip)][str(i)].head
				var crowns: Dictionary = visuals.hat_fit.crowns.get(key, {})
				var contact: Array = crowns[str(clip)][i] if crowns.has(str(clip)) else anchor.position
				var offset: Array = visuals.hat_fit.looks.get(id+"/default", {}).get("offset", [0,2])
				var unit = sprite.sprite_frames.get_frame_texture(clip, i).get_width()/128.0
				var expected = (Vector2(contact[0], contact[1])+Vector2(offset[0],offset[1]))*unit
				check(rig.head.visible and rig.head.position.is_equal_approx(expected), key+" hat follows "+str(clip)+str(i))
				sprite.flip_h = true
				rig.sync_pose()
				check(is_equal_approx(rig.head.position.x,-expected.x) and rig.head.scale.x<0 and fits_companion(rig.head,sprite), key+" mirrored hat fits on screen")
				count += 1
		var title = Label.new()
		title.text = id+"\n"+context
		title.position = point+Vector2(-64,67)
		title.add_theme_color_override("font_color",Color("493326"))
		catalog.add_child(title)
		sprite.flip_h = false
		sprite.play("idle")
		sprite.set_frame_and_progress(0,0)
		sprite.pause()
		rig.sync_pose()
		var accessories = products.filter(func(item):
			return item.kind == "hair" and id in item.targets and visuals.config.items[item.id].get("crown_hat", false))
		if not accessories.is_empty():
			var item: Dictionary = accessories[index % accessories.size()]
			actor(clips_preview,id,context,{"head":item.id},"idle",0,point)
			var caption = title.duplicate()
			clips_preview.add_child(caption)
		index+=1
	check(count==508,"all second-collection action frames have a working hat binding")
	save_image("second_collection", await draw_image(catalog))
	save_image("second_collection_hair_accessories", await draw_image(clips_preview))
	catalog.queue_free()
	clips_preview.queue_free()
