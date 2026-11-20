extends RefCounted
const Rig = preload("res://scripts/garden_guard/s5_cosmetic_rig.gd")
const Shop = preload("res://scripts/garden_guard/s5_cosmetics.gd")
var art: RefCounted
var config: Dictionary
var cache: Dictionary = {}
var frames_cache: Dictionary = {}
var palette_shader: Shader
var warmed_masks: Dictionary = {}
var expansion_targets: Dictionary
var expansion_poses: Dictionary
var scene_targets: Dictionary
var extra_poses: Dictionary = {}

func _init(library: RefCounted = null) -> void:
	art = library
	config = JSON.parse_string(FileAccess.get_file_as_string("res://data/s5_cosmetic_art.json"))
	var scenes = Shop.scenes()
	scene_targets = scenes.targets
	config.items.merge(scenes.visuals)
	var expansion = Shop.expansion()
	expansion_targets = expansion.targets
	expansion_poses = expansion.poses
	for key in expansion.extra_heads:
		var looks: Dictionary = config.poses[key].duplicate(true)
		for clip in expansion.extra_heads[key]:
			for frame in expansion.extra_heads[key][clip]:
				looks[clip][frame].head = expansion.extra_heads[key][clip][frame]
		extra_poses[key] = looks
	config.items.merge(expansion.visuals)
	config.items.merge(expansion.palette_overrides, true)
	var disguises = Shop.disguises()
	config.items.merge(disguises.visuals)
	for section in ["frames", "poses", "masks"]:
		config[section].merge(disguises[section])
	palette_shader = Shader.new()
	palette_shader.code = """shader_type canvas_item;
uniform sampler2D region_mask : filter_linear;
uniform vec4 replacement : source_color = vec4(0.6, 0.7, 0.4, 1.0);
uniform float dye_strength = 1.0;
uniform bool cloth_lighting = false;
varying vec4 visual_tint;
void vertex() { visual_tint = COLOR; }
void fragment() {
 vec4 source = texture(TEXTURE, UV);
 float coverage = texture(region_mask, UV).r;
 float lightness = dot(source.rgb, vec3(0.299, 0.587, 0.114));
 vec3 recolored = replacement.rgb * (0.5 + lightness * 0.7);
 if (cloth_lighting) {
  float cloth_shade = smoothstep(0.21, 0.85, lightness);
  recolored = mix(replacement.rgb * 0.59, mix(replacement.rgb, vec3(0.94, 0.96, 0.85), 0.28), cloth_shade);
 }
 COLOR = vec4(mix(source.rgb, recolored, coverage * dye_strength), source.a) * visual_tint;
}
"""

func ready() -> bool:
	return config.get("ready", false)

func texture(path: String) -> Texture2D:
	if path.is_empty(): return null
	if not cache.has(path): cache[path] = load(path)
	return cache[path]

func item_texture(id: String) -> Texture2D:
	var spec = config.items.get(id, {})
	if spec.has("portrait_actor"):
		var actor = spec.portrait_actor
		var context = spec.get("portrait_context", "life" if actor in ["bigmouth", "claude"] else "battle")
		return frames(actor, context, {"skin":id}).get_frame_texture("idle", 0)
	return texture(spec.get("texture", ""))

func equipment_texture(id: String) -> Texture2D:
	var spec = config.items.get(id, {})
	return texture(spec.get("runtime_texture", spec.get("texture", "")))

func scene_texture(target: String, id: String, variant: String = "default") -> Texture2D:
	var versions: Dictionary = config.items.get(id, {}).get("variants", {})
	if not versions.is_empty():
		return texture(versions.get(variant, versions.get("default", "")))
	var fallback: Dictionary = scene_targets[target].fallback
	return art.texture(fallback.get(variant, fallback.get("default", "")))

func scene_equipped(profile: Dictionary, target: String) -> String:
	return profile.get("cosmetics", {}).get("equipped", {}).get(target, {}).get("skin", "")

func scene_image(profile: Dictionary, target: String, variant: String = "default") -> Texture2D:
	return scene_texture(target, scene_equipped(profile, target), variant)

func scene_tint(id: String, damaged: bool) -> Color:
	return Color("b69c91") if damaged and not id.is_empty() else Color.WHITE

func frames(actor: String, context: String, outfit: Dictionary) -> SpriteFrames:
	var skin = outfit.get("skin", "default")
	var key = actor + "/" + skin + "/" + context
	if not frames_cache.has(key):
		var path = config.frames.get(key, "")
		if not path.is_empty(): frames_cache[key] = load(path)
		else:
			var renderer = expansion_targets.get(actor, {}).get("renderer", actor)
			frames_cache[key] = art.life_frames(renderer) if context == "life" else art.actor_frames(renderer)
	return frames_cache[key]

func apply(sprite: AnimatedSprite2D, actor: String, context: String, outfit: Dictionary, reduced: bool = false) -> void:
	var default_key = actor + "/default/" + context
	var default_poses = config.poses.get(default_key, expansion_poses.get(default_key, {}))
	if not ready() or default_poses.is_empty(): return
	if outfit.is_empty() and expansion_targets.has(actor) and not sprite.has_meta("cosmetic_rig"): return
	var key = actor + "/" + outfit.get("skin", "default") + "/" + context
	var equipment_key = key + ":" + str(outfit)
	var rig = sprite.get_meta("cosmetic_rig") if sprite.has_meta("cosmetic_rig") else null
	if rig == null or not is_instance_valid(rig):
		rig = Rig.new()
		sprite.get_parent().add_child(rig)
		sprite.set_meta("cosmetic_rig", rig)
	if sprite.get_meta("cosmetic_equipment_key", "") != equipment_key:
		rig.suspended = true
		var animation = sprite.animation
		var frame = sprite.frame
		var progress = sprite.frame_progress
		var playing = sprite.is_playing()
		var resource = frames(actor, context, outfit)
		if sprite.sprite_frames != resource:
			sprite.sprite_frames = resource
			if not resource.has_animation(animation): animation = "idle"
			sprite.play(animation)
			sprite.set_frame_and_progress(mini(frame, resource.get_frame_count(animation) - 1), progress)
			if not playing: sprite.pause()
		rig.bind(sprite, extra_poses.get(key, config.poses.get(key, default_poses)))
		var head_id = outfit.get("head", "")
		var spec = config.items.get(head_id, {})
		var fit = spec.get("fit", {}).get(actor, {})
		var offset = fit.get("offset", [0, 0])
		rig.equip(equipment_texture(head_id), equipment_texture(outfit.get("aura", "")), Vector2(offset[0], offset[1]), fit.get("scale", 1.0))
		rig.suspended = false
		sprite.set_meta("cosmetic_equipment_key", equipment_key)
	rig.reduced_motion = reduced
	rig.sync_pose()
	apply_palette(sprite, key, outfit.get("color", ""))

func apply_palette(sprite: AnimatedSprite2D, key: String, id: String) -> void:
	var masks = config.get("masks", {}).get(key, {})
	if id.is_empty() or masks.is_empty():
		if sprite.get_meta("cosmetic_material_overridden", false):
			sprite.material = sprite.get_meta("cosmetic_original_material") if sprite.has_meta("cosmetic_original_material") else null
			if sprite.has_meta("cosmetic_original_material"): sprite.remove_meta("cosmetic_original_material")
			sprite.remove_meta("cosmetic_material_overridden")
			sprite.remove_meta("cosmetic_palette_key")
		return
	if not warmed_masks.has(key):
		for path in masks.values(): texture(path)
		warmed_masks[key] = true
	var material_key = key + "/" + id
	if sprite.get_meta("cosmetic_palette_key", "") != material_key:
		if not sprite.get_meta("cosmetic_material_overridden", false):
			sprite.set_meta("cosmetic_original_material", sprite.material)
			sprite.set_meta("cosmetic_material_overridden", true)
		var material = ShaderMaterial.new()
		material.shader = palette_shader
		var spec = config.items.get(id, {})
		var color = spec.get("color", [0.6, 0.7, 0.4])
		material.set_shader_parameter("replacement", Color(color[0], color[1], color[2]))
		material.set_shader_parameter("dye_strength", spec.get("strength", 1.0))
		material.set_shader_parameter("cloth_lighting", spec.get("cloth_lighting", false))
		sprite.material = material
		sprite.set_meta("cosmetic_palette_key", material_key)
	var mask = texture(masks.get(str(sprite.animation), ""))
	if mask != null:
		sprite.material.set_shader_parameter("region_mask", mask)
