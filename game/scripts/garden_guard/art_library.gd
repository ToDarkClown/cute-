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

func chicken_desktop_frames() -> SpriteFrames:
	const KEY := "life_deepseek_desktop"
	if not frames.has(KEY):
		var sheet: Texture2D = texture("s6_pet_chicken_walk")
		if sheet == null:
			frames[KEY] = life_frames("deepseek")
			return frames[KEY]
		var original := life_frames("deepseek")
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
		for i in [0, 1, 2, 4, 5]:
			clips.add_frame(&"eat_no_ball", original.get_frame_texture(&"eat", i), original.get_frame_duration(&"eat", i))
		frames[KEY] = clips
	return frames[KEY]

func life_paths(actor: String) -> Array:
	if frames.has("life_" + actor):
		return []
	var paths := [config.life[actor]]
	paths.append_array(config.get("life_hd", {}).get(actor, {}).values())
	return paths

func actor_path(actor: String) -> String:
	var path: String = config.actors.get(actor, "")
	if path.is_empty() and actor in Balance.SUPPORT_ENEMIES:
		return Balance.support().frames[actor + "/default/battle"]
	return path

func battle_paths(actor: String) -> Array:
	var spec: Dictionary = config.get("battle_sheets", {}).get(actor, {})
	return [actor_path(actor), config.textures.get(spec.get("sheet", ""), "")]
func portrait(actor: String) -> Texture2D:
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
