extends RefCounted
const Rig = preload("res://scripts/garden_guard/s5_cosmetic_rig.gd")
const Shop = preload("res://scripts/garden_guard/s5_cosmetics.gd")
const Journal = preload("res://scripts/garden_guard/s8_journal_ui.gd")
const LandmarkHomes = preload("res://scripts/garden_guard/s7_4_landmark_homes.gd")
const CLAUDE_EAR_CLIP_OFFSET := Vector2(-14, 4)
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
var hat_fit: Dictionary
var hat_reference_scales: Dictionary = {}

func _init(library: RefCounted = null) -> void:
	art = library
	config = JSON.parse_string(FileAccess.get_file_as_string("res://data/s5_cosmetic_art.json"))
	hat_fit = JSON.parse_string(FileAccess.get_file_as_string("res://data/s5_hat_fit.json"))
	apply_radish_cat_idle_cosmetics()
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
	var thrower: Dictionary=Shop.Balance.shell_thrower()
	config.frames.merge(thrower.frames)
	config.items[thrower.item.id]={"portrait_actor":thrower.enemy.id}
	var battle_support: Dictionary=Shop.Balance.support()
	config.frames.merge(battle_support.get("frames", {}))
	config.items.merge(battle_support.get("visuals", {}))
	config.poses.merge(battle_support.get("poses", {}))
	var hat_poses: Dictionary = config.poses.duplicate()
	hat_poses.merge(expansion_poses)
	hat_poses.merge(extra_poses, true)
	for key in hat_poses:
		var idle: Dictionary = hat_poses[key].get("idle", {}).get("0", {}).get("head", {})
		hat_reference_scales[key] = idle.get("scale", [1.0])[0]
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

func apply_radish_cat_idle_cosmetics() -> void:
	const LOOK = "claude/default/battle"
	var revision: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/s5_radish_cat_idle.json"))
	var idle_poses: Dictionary = config.poses[LOOK].idle
	var updated_poses := {}
	for frame: int in range(revision.anchor_frames.size()):
		updated_poses[str(frame)] = idle_poses[str(int(revision.anchor_frames[frame]))]
	config.poses[LOOK].idle = updated_poses
	config.masks[LOOK].idle = revision.mask

func texture(path: String) -> Texture2D:
	if path.is_empty(): return null
	if not cache.has(path): cache[path] = load(path)
	return cache[path]

func shop_preview_paths(items: Array, target: String) -> Array[String]:
	var paths: Array[String] = []
	for item in items:
		if not target in item.targets:continue
		var spec: Dictionary = config.items.get(item.id, {})
		if spec.has("portrait_actor"):
			var actor: String = spec.portrait_actor
			var context := portrait_context(spec)
			paths.append(config.frames.get(actor + "/" + item.id + "/" + context, ""))
		else:
			paths.append(spec.get("texture", ""))
	return paths

func portrait_context(spec: Dictionary) -> String:
	return spec.get("portrait_context", "life" if spec.portrait_actor in ["bigmouth", "claude"] else "battle")

func item_texture(id: String) -> Texture2D:
	var spec = config.items.get(id, {})
	if spec.has("portrait_actor"):
		var actor = spec.portrait_actor
		var context := portrait_context(spec)
		return frames(actor, context, {"skin":id}).get_frame_texture("idle", 0)
	return texture(spec.get("texture", ""))

func equipment_texture(id: String) -> Texture2D:
	var spec = config.items.get(id, {})
	return texture(spec.get("runtime_texture", spec.get("texture", "")))

func scene_texture(target: String, id: String, variant: String = "default") -> Texture2D:
	var versions: Dictionary = config.items.get(id, {}).get("variants", {})
	if target == "scene_seed" and Shop.Garden.NEW_CROPS.has(variant):
		return art.texture("crop_" + variant) if id.is_empty() else item_texture(id)
	if not versions.is_empty():
		return texture(versions.get(variant, versions.get("default", "")))
	var fallback: Dictionary = scene_targets[target].fallback
	return art.texture(fallback.get(variant, fallback.get("default", "")))

func scene_equipped(profile: Dictionary, target: String, region_id: String = "") -> String:
	if target == "scene_home":
		if not region_id.is_empty():
			return LandmarkHomes.equipped_skin_id(profile, region_id)
		var equipped: Variant = profile.get("cosmetics", {}).get("equipped", {}).get("scene_home", {})
		if equipped is Dictionary:
			if equipped.has("skin"):
				return str(equipped.get("skin", ""))
			for reg in LandmarkHomes.REGION_ORDER:
				var sid := str(equipped.get(reg, ""))
				if not sid.is_empty():
					return sid
		return ""
	return profile.get("cosmetics", {}).get("equipped", {}).get(target, {}).get("skin", "")

func home_preview_texture(region_id: String, skin_id: String = "") -> Texture2D:
	if not skin_id.is_empty():
		var tex := item_texture(skin_id)
		if tex != null:
			return tex
	var def_id := LandmarkHomes.default_skin_id(region_id if not region_id.is_empty() else "region-01")
	if not def_id.is_empty():
		var def_tex := item_texture(def_id)
		if def_tex != null:
			return def_tex
	return scene_texture("scene_home", "")

func scene_image(profile: Dictionary, target: String, variant: String = "default") -> Texture2D:
	return scene_texture(target, scene_equipped(profile, target), variant)

func garden_scene_texture(target: String, id: String, variant: String = "default") -> Texture2D:
	if target == "scene_plot" and id.is_empty():
		var v2 := Journal.texture("scene/garden/plot_bed")
		if v2 != null:
			return v2
	return scene_texture(target, id, variant)

func garden_scene_image(profile: Dictionary, target: String, variant: String = "default") -> Texture2D:
	return garden_scene_texture(target, scene_equipped(profile, target), variant)

## Shop scene art is flat vector work; a light warm grade drops it onto the
## painted meadow key without changing its own colours. Built-in art is
## already painted for the map and stays untouched.
func scene_tint(id: String, damaged: bool) -> Color:
	if id.begins_with("s74_landmark_home_"):
		return Color(.76, .71, .69) if damaged else Color.WHITE
	if id.is_empty():
		return Color.WHITE
	return Color("b69c91") if damaged else Color(.955, .945, .905)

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

func equipped_art_paths(actor: String, context: String, outfit: Dictionary) -> Array:
	var key := actor + "/" + str(outfit.get("skin", "default")) + "/" + context
	var paths := [config.frames.get(key, "")]
	for slot in ["head", "aura"]:
		paths.append(config.items.get(outfit.get(slot, ""), {}).get("texture", ""))
	if outfit.has("color"):
		paths.append_array(config.get("masks", {}).get(key, {}).values())
	return paths

func apply(sprite: AnimatedSprite2D, actor: String, context: String, outfit: Dictionary, reduced: bool = false) -> void:
	var default_key = actor + "/default/" + context
	var default_poses = config.poses.get(default_key, expansion_poses.get(default_key, {}))
	if not ready():return
	if default_poses.is_empty():
		if config.frames.has(default_key):set_body_frames(sprite,frames(actor,context,outfit))
		return
	if actor==Shop.Balance.SHELL_THROWER and not outfit.has("head") and not outfit.has("aura") and not sprite.has_meta("cosmetic_rig"):
		set_body_frames(sprite,frames(actor,context,outfit))
		return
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
		# The default battle look already carries the extended attack sheet from
		# Actor.setup. Keep it: a hat or aura must not drop the extra poses, and
		# the rig clamps any missing anchor to the nearest authored frame.
		var keep_battle_sheet: bool = context == "battle" and outfit.get("skin", "default") == "default" \
			and sprite.has_meta("battle_sheet")
		if not keep_battle_sheet:
			set_body_frames(sprite,frames(actor,context,outfit))
		rig.bind(sprite, extra_poses.get(key, config.poses.get(key, default_poses)))
		equip_accessories(rig, actor, key, outfit)
		rig.suspended = false
		sprite.set_meta("cosmetic_equipment_key", equipment_key)
	rig.reduced_motion = reduced
	rig.sync_pose()
	apply_palette(sprite, key, outfit.get("color", ""))

func set_body_frames(sprite: AnimatedSprite2D, resource: SpriteFrames) -> void:
	if resource == null or sprite.sprite_frames == resource:return
	var animation:=sprite.animation
	var frame:=sprite.frame
	var progress:=sprite.frame_progress
	var playing:=sprite.is_playing()
	sprite.sprite_frames=resource
	if not resource.has_animation(animation):animation="idle"
	sprite.play(animation)
	sprite.set_frame_and_progress(mini(frame,resource.get_frame_count(animation)-1),progress)
	if not playing:sprite.pause()

func equip_accessories(rig: Node2D, actor: String, key: String, outfit: Dictionary) -> void:
	var id: String = outfit.get("head", "")
	var fit: Dictionary = config.items.get(id, {}).get("fit", {}).get(actor, {})
	var head := equipment_texture(id)
	var aura := equipment_texture(outfit.get("aura", ""))
	var scale_factor: float = fit.get("scale", 1.0)
	var hat: Dictionary = hat_fit.hats.get(id, {})
	if hat.is_empty():
		var offset: Array = fit.get("offset", [0, 0])
		var attachment := Vector2(offset[0], offset[1])
		# Claude's pins and bows sit at the left ear base on the authored head poses.
		if actor == "claude" and not fit.is_empty():
			attachment = CLAUDE_EAR_CLIP_OFFSET
		rig.equip(head, aura, attachment, scale_factor)
		return
	var look: Dictionary = hat_fit.looks.get(key.get_base_dir(), {})
	if look.has("hat_width"):
		# Match visible width on a 128 px idle frame and retain each pose's relative scale.
		var target_width: float = look.hat_width * hat.get("width_factor", 1.0)
		scale_factor = target_width / (hat.art_width * hat_reference_scales.get(key, 1.0))
	var offset: Array = look.get("offset", [0, 2])
	var brim: Array = hat.brim
	rig.equip(head, aura, Vector2(offset[0], offset[1]), scale_factor,
		Vector2(brim[0], brim[1]), hat_fit.crowns.get(key, {}))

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
