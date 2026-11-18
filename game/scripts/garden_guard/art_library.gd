extends RefCounted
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
	if not frames.has(actor): frames[actor] = load(config.actors[actor])
	return frames[actor]
func life_frames(actor: String) -> SpriteFrames:
	var key="life_"+actor
	if not frames.has(key):frames[key]=load(config.life[actor])
	return frames[key]
func portrait(actor: String) -> Texture2D:
	if actor in ["deepseek","claude"]:return texture("s5_portrait_"+actor)
	if actor in ["mushroom","bell"]: return texture("s3_"+actor+"_portrait")
	if actor in ["sprout_slime","herb_snail","burrow_mole"]:return texture("s4_"+actor+"_portrait")
	return actor_frames(actor).get_frame_texture("idle",0)

func effect_frames(id: String) -> SpriteFrames:
	if not frames.has(id): frames[id]=load(config.effects[id])
	return frames[id]
