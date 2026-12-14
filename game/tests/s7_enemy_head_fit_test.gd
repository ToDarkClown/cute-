extends SceneTree
# Read actual equipped sprite transforms and sample the original art masks. The
# generated sheets are diagnostics, not substitutes for the native shop preview.
const Art = preload("res://scripts/garden_guard/art_library.gd")
const Visuals = preload("res://scripts/garden_guard/s5_cosmetic_visuals.gd")
const Shop = preload("res://scripts/garden_guard/s5_cosmetics.gd")
const ACTORS = ["slime", "shell_slime", "sprout_slime", "slimelet", "armadillo",
	"roller", "burrow_mole", "herb_snail", "shell_thrower"]
const CELL := Vector2i(136, 136)
var visuals := Visuals.new(Art.new())
var counts := {"actors":0, "products":0, "looks":0, "pairs":0, "frames":0, "hidden":0, "mirrored":0}
var failures := []
var checks := 0
var raw := {}
var min_overlap := 1.0
var weakest := ""
var folder := ""
var overview := Image.create(8*CELL.x, 12*CELL.y, false, Image.FORMAT_RGBA8)

func _initialize() -> void:
	if not "--test-user" in OS.get_cmdline_user_args():
		quit(2)
		return
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok: failures.append(message)

func pixels(texture: Texture2D) -> Image:
	var path := texture.resource_path
	if not raw.has(path):
		var art := Image.new()
		var payload := FileAccess.get_file_as_bytes(path)
		var code := art.load_svg_from_buffer(payload) if path.ends_with(".svg") else art.load_png_from_buffer(payload)
		check(code == OK, "decode "+path)
		art.convert(Image.FORMAT_RGBA8)
		raw[path] = art
	return raw[path]

func sample(tag: String, body: AtlasTexture, head: Sprite2D, sheet: Image, cell: Vector2i) -> void:
	var atlas := pixels(body.atlas)
	var area := Rect2i(body.region)
	var base := CELL * cell + Vector2i(4,4)
	sheet.blend_rect(atlas, area, base)
	if not head.visible: return
	var image := pixels(head.texture)
	var inverse := head.transform.affine_inverse()
	var center := image.get_size() * .5 - head.offset
	var bounds: Rect2 = head.transform * head.get_rect()
	var start := Vector2i(bounds.position.floor())
	var end := Vector2i(bounds.end.ceil())
	var total := 0
	var overlap := 0
	var clipped := 0
	for y in range(start.y, end.y):
		for x in range(start.x, end.x):
			var p := Vector2i(x, y)
			var uv := Vector2i((inverse * (Vector2(p)+Vector2(.5,.5)) + center).floor())
			if not Rect2i(Vector2i.ZERO, image.get_size()).has_point(uv): continue
			var ink := image.get_pixelv(uv)
			if ink.a <= 0.07: continue
			var local := p + area.size/2
			var inside := Rect2i(Vector2i.ZERO, area.size).has_point(local)
			if ink.a > .45:
				total += 1
				if inside and atlas.get_pixelv(area.position+local).a > .6: overlap += 1
				if not inside: clipped += 1
			if inside and not head.show_behind_parent:
				var dst := base + local
				sheet.set_pixelv(dst, sheet.get_pixelv(dst).blend(ink))
	var ratio := float(overlap) / maxi(total,1)
	check(total >= 18 and ratio >= .12 and clipped == 0, tag+" art overlap "+str(overlap)+"/"+str(total)+" outside "+str(clipped))
	if ratio < min_overlap:
		min_overlap = ratio
		weakest = tag

func verify(actor: String, skin: String, products: Array) -> void:
	var look := actor+"/"+skin+"/battle"
	var body := AnimatedSprite2D.new()
	root.add_child(body)
	var frames := visuals.frames(actor,"battle",{"skin":skin})
	body.sprite_frames = frames
	var clips := frames.get_animation_names()
	var poses := 0
	for clip in clips:
		poses += frames.get_frame_count(clip)
	var sheet := Image.create(CELL.x*products.size(), CELL.y*poses, false, Image.FORMAT_RGBA8)
	sheet.fill(Color("f5edda"))
	for i in products.size():
		var item: String = products[i]
		var outfit := {"skin": skin, "head": item}
		body.play("idle")
		body.set_frame_and_progress(0, .42)
		body.pause()
		visuals.apply(body,actor,"battle",outfit,true)
		var rig = body.get_meta("cosmetic_rig")
		counts.pairs += 1
		var row := 0
		for clip in clips:
			body.play(clip)
			body.pause()
			for n in frames.get_frame_count(clip):
				body.set_frame_and_progress(n,.42)
				rig.sync_pose()
				var head: Sprite2D = rig.head
				var tag := "%s/%s/%s/%d" % [look,item,clip,n]
				# Opaque FX are not proof of contact. These clips used to follow
				# healing sparkles, raised shell plates, and the top of a soil heap.
				var mount := head.position + Vector2(64,64)
				if actor == "herb_snail" and clip == "heal":
					check(mount.y >= 60 and mount.y <= 75 and mount.x <= 47, tag+" avoids healing sparkles")
				if actor == "herb_snail" and clip == "hurt" and n == 0:
					check(mount.y >= 77 and mount.y <= 85,tag+" crouch stays above eyes")
				if actor in ["armadillo","roller"] and clip in ["idle","move"]:
					check(mount.x >= 40 and mount.x <= 50 and mount.y >= 68 and mount.y <= 82,tag+" ear seat, not shell")
				if actor == "shell_thrower" and clip in ["idle","move"]:
					check(mount.x < 54 and mount.y >= 24,tag+" forehead rather than ear")
				if actor == "slime" and clip == "attack" and n == 1:
					check(mount.y > 103,tag+" follows compressed forehead")
				var under := actor == "burrow_mole" and clip == "burrow"
				counts.frames += 1
				if under: counts.hidden += 1
				check(head.visible != under and head.texture != null and rig.missing.is_empty(), tag+" unexpected visibility or missing pose")
				check(rig.contact == null or not under or not rig.contact.visible,tag+" contact left above ground")
				check(not body.is_playing() and body.sprite_frames == frames and is_equal_approx(body.frame_progress,.42), tag+" animation state")
				var anchor := head.position
				var tilt := head.rotation
				var size := head.scale
				var atlas: AtlasTexture = frames.get_frame_texture(clip,n)
				sample(tag,atlas,head,sheet,Vector2i(i,row))
				if clip == "idle" and n == 0:
					overview.blit_rect(sheet,Rect2i(CELL * Vector2i(i,row),CELL),CELL * Vector2i(i,counts.looks))
				body.flip_h = true
				rig.sync_pose()
				check(head.visible != under and head.position.is_equal_approx(anchor*Vector2(-1,1)) and head.scale.is_equal_approx(size*Vector2(-1,1)) and is_equal_approx(head.rotation,-tilt),tag+" mirror")
				body.flip_h = false
				rig.sync_pose()
				counts.mirrored += 1
				row += 1
		if actor == "burrow_mole":
			body.play("burrow")
			body.frame = 3
			body.play("emerge")
			body.pause()
			check(rig.head.visible,item+" first emergence frame restores automatically")
	check(sheet.save_png(folder.path_join(actor+"_"+skin+".png"))==OK,look+" sheet")
	counts.looks += 1
	body.free()

func run() -> void:
	var report := OS.get_cmdline_user_args()[0]
	folder = report.get_base_dir().path_join("enemy_poses")
	DirAccess.make_dir_recursive_absolute(folder)
	overview.fill(Color("f5edda"))
	check(visuals.loaded_head_tables.has("res://data/s5_enemy_head_fit.json"),"enemy table")
	var shop := Shop.new()
	var order := {}
	for actor in ACTORS:
		var products := []
		var skins := ["default"]
		for item in shop.items:
			if item.slot == "head" and actor in item.targets: products.append(item.id)
		for key in visuals.config.poses:
			if key.begins_with(actor+"/") and key.ends_with("/battle") and key.split("/")[1] != "default":
				skins.append(key.split("/")[1])
		counts.actors += 1
		counts.products += products.size()
		order[actor] = products
		for skin in skins:
			verify(actor,skin,products)
		await process_frame
	check(counts.actors==9 and counts.products==61 and counts.pairs==77 and counts.looks==12,"complete wearable catalog")
	check(counts.frames==1279 and counts.hidden==32 and counts.mirrored==1279,"all clips in both directions")
	check(overview.save_png(folder.path_join("overview.png")) == OK,"overview")
	var summary := {"assertions":checks,"failures":failures,"counts":counts,"order":order,"weakest":weakest,"minimum_overlap":min_overlap}
	var output := FileAccess.open(report, FileAccess.WRITE)
	output.store_string(JSON.stringify(summary,"  "))
	output.close()
	print(counts, " checks ", checks, " failures ", failures.size(), " ", failures.slice(0,4))
	quit(0 if failures.is_empty() else 1)
