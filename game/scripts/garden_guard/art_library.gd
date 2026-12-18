extends RefCounted
const Balance=preload("res://scripts/garden_guard/s5_balance.gd")
var config: Dictionary
var textures: Dictionary = {}
var frames: Dictionary = {}
func _init() -> void:
	config = JSON.parse_string(FileAccess.get_file_as_string("res://data/art_library.json"))
func texture(alias: String) -> Texture2D:
	if not config.textures.has(alias):return null
	if not textures.has(alias): textures[alias] = load(config.textures[alias])
	return textures[alias]
func actor_frames(actor: String) -> SpriteFrames:
	if not frames.has(actor):
		frames[actor]=load(actor_path(actor))
	return frames[actor]
## S5 battle look: the reviewed base clips plus an extended attack clip built
## from an approved extra-frame sheet. Legacy stages keep the base resource.
func battle_frames(actor: String) -> SpriteFrames:
	var key := "battle_"+actor
	if frames.has(key): return frames[key]
	var base: SpriteFrames = actor_frames(actor)
	var spec: Dictionary = config.get("battle_sheets", {}).get(actor, {})
	var sheet: Texture2D = texture(String(spec.get("sheet",""))) if not spec.is_empty() else null
	if base == null or sheet == null:
		frames[key] = base
		return base
	var clip := String(spec.get("clip", "attack"))
	var cell := int(spec.get("cell", 128))
	var built := SpriteFrames.new()
	built.remove_animation("default")
	for name in base.get_animation_names():
		if name == clip: continue
		built.add_animation(name)
		built.set_animation_speed(name, base.get_animation_speed(name))
		built.set_animation_loop(name, base.get_animation_loop(name))
		for i in range(base.get_frame_count(name)):
			built.add_frame(name, base.get_frame_texture(name, i), base.get_frame_duration(name, i))
	built.add_animation(clip)
	built.set_animation_speed(clip, float(spec.get("fps", 12.0)))
	built.set_animation_loop(clip, false)
	for i in range(int(spec.get("columns", 1))):
		var atlas := AtlasTexture.new()
		atlas.atlas = sheet
		atlas.region = Rect2(i * cell, 0, cell, cell)
		atlas.filter_clip = true
		built.add_frame(clip, atlas, 1.0)
	frames[key] = built
	return built

func life_frames(actor: String) -> SpriteFrames:
	var key="life_"+actor
	if not frames.has(key):
		var life: SpriteFrames=load(config.life[actor])
		if config.get("life_hd",{}).has(actor):
			life=life.duplicate()
			for clip in config.life_hd[actor]:
				var sheet: Texture2D=load(config.life_hd[actor][clip])
				for i in range(life.get_frame_count(clip)):
					var atlas:=AtlasTexture.new()
					atlas.atlas=sheet
					atlas.region=Rect2(i*512,0,512,512)
					atlas.filter_clip=true
					life.set_frame(clip,i,atlas,life.get_frame_duration(clip,i))
		frames[key]=life
	return frames[key]
func life_render_scale(actor: String) -> float:
	return .25 if config.get("life_hd",{}).has(actor) else 1.0

# Build once per outfit. Keep the original idle silhouette from crest to toes.
# The hip shifts over the planted leg. Bend each cuff separately before toe-off.
const STEP_SWAY := [3, 7, 4, -3, -7, -4]
const STEP_RISE := [0, 5, 3, 0, 5, 3]
const STEP_LIFT := [0, 12, 8, 0, 0, 0]
const STEP_REACH := [-9, -4, 10, 12, 5, -3]
const EAT_NO_BALL := [0, 1, 2, 4, 5]

func chicken_stride(original: SpriteFrames) -> Texture2D:
	var source := original.get_frame_texture(&"idle", 1).get_image()
	if source == null or source.get_size() != Vector2i(512, 512):
		return null
	if source.is_compressed() and source.decompress() != OK:
		return null
	var sheet := Image.create(3072, 512, false, source.get_format())
	for i in 6:
		var x: int = 512 * i + STEP_SWAY[i]
		var rise: int = STEP_RISE[i]
		sheet.blit_rect(source, Rect2i(0, 0, 512, 380), Vector2i(x, -rise))
		# Bend the trouser cuffs before lifting each foot. Interpolate across
		# the crotch to avoid a seam, and preserve the toes at full height.
		var opposite := (i + 3) % 6
		for column in range(220, 285):
			var mix := smoothstep(220, 284, column)
			var lift := roundi(lerpf(STEP_LIFT[i], STEP_LIFT[opposite], mix))
			var stride := roundi(lerpf(STEP_REACH[i], STEP_REACH[opposite], mix))
			var start := 112 if column == 220 else column
			var width := 109 if column == 220 else (108 if column == 284 else 1)
			for y in range(380 - rise, 419 - lift):
				var t := float(y - 380 + rise) / (419 - lift - 380 + rise)
				var sy := 380 + floori(t * 39)
				var dx := roundi(lerpf(STEP_SWAY[i], stride, smoothstep(.28, 1, t)))
				var rect := Rect2i(start - dx, sy, width, 1)
				sheet.blit_rect(source, rect, Vector2i(512 * i + start, y))
		# Sample each toe as a rigid piece once the feet separate.
		for side in 2:
			var phase := (i + side * 3) % 6
			var foot_x := 160 + side * 92
			var to := Vector2i(512 * i + foot_x + STEP_REACH[phase], 419 - STEP_LIFT[phase])
			sheet.blend_rect(source, Rect2i(foot_x, 419, 92, 29), to)
	return ImageTexture.create_from_image(sheet)

func chicken_desktop_frames(skin: String = "default", original: SpriteFrames = null) -> SpriteFrames:
	var key := "life_deepseek_desktop/" + skin
	if not frames.has(key):
		if original == null:
			original = life_frames("deepseek")
		var sheet := chicken_stride(original)
		if sheet == null:
			return original
		var clips: SpriteFrames = original.duplicate()
		clips.add_animation(&"walk_no_ball")
		clips.set_animation_speed(&"walk_no_ball", 8.0)
		clips.set_animation_loop(&"walk_no_ball", true)
		for i in 6:
			var frame := AtlasTexture.new()
			frame.atlas = sheet
			frame.region = Rect2(i * 512, 0, 512, 512)
			frame.filter_clip = true
			clips.add_frame(&"walk_no_ball", frame)
		clips.add_animation(&"eat_no_ball")
		clips.set_animation_speed(&"eat_no_ball", original.get_animation_speed(&"eat"))
		clips.set_animation_loop(&"eat_no_ball", false)
		for i in EAT_NO_BALL:
			clips.add_frame(&"eat_no_ball", original.get_frame_texture(&"eat", i), original.get_frame_duration(&"eat", i))
		frames[key] = clips
	return frames[key]

func life_paths(actor: String) -> Array:
	if frames.has("life_" + actor):
		return []
	var paths := [config.life[actor]]
	paths.append_array(config.get("life_hd", {}).get(actor, {}).values())
	return paths

func actor_path(actor: String) -> String:
	if actor==Balance.CHESTNUT:return Balance.chestnut().frames[actor+"/default/battle"]
	var path: String = config.actors.get(actor, "")
	if path.is_empty() and actor in Balance.SUPPORT_ENEMIES:
		return Balance.support().frames[actor + "/default/battle"]
	return path

func battle_paths(actor: String) -> Array:
	var spec: Dictionary = config.get("battle_sheets", {}).get(actor, {})
	return [actor_path(actor), config.textures.get(spec.get("sheet", ""), "")]
func portrait(actor: String) -> Texture2D:
	if actor == Balance.CHESTNUT and not Balance.chestnut_art_ready():
		return null
	if actor in ["deepseek","claude"]:return texture("s5_portrait_"+actor)
	if actor in ["mushroom","bell"]: return texture("s3_"+actor+"_portrait")
	if actor in ["sprout_slime","herb_snail","burrow_mole"]:return texture("s4_"+actor+"_portrait")
	return actor_frames(actor).get_frame_texture("idle",0)

func card_portrait(actor: String) -> Texture2D:
	# 守卫卡优先采用轮廓更清晰的陪伴待机帧，鸡太美和萝卜猫已有 512 像素画布。
	if actor in ["bigmouth", "healer", "longneck", "fog", "deepseek", "claude"]:
		return life_frames(actor).get_frame_texture("idle", 0)
	if not actor.contains("/"):return portrait(actor)
	if not frames.has(actor):frames[actor]=load(Balance.support().frames[actor+"/battle"])
	return frames[actor].get_frame_texture("idle",0)

func effect_frames(id: String) -> SpriteFrames:
	if not frames.has(id): frames[id]=load(config.effects[id])
	return frames[id]
