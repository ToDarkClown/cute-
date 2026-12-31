extends RefCounted
const M13Id = preload("res://scripts/garden_guard/m13_identity.gd")
const Rig = preload("res://scripts/garden_guard/s5_cosmetic_rig.gd")
const Shop = preload("res://scripts/garden_guard/s5_cosmetics.gd")
const Journal = preload("res://scripts/garden_guard/s8_journal_ui.gd")
const LandmarkHomes = preload("res://scripts/garden_guard/s7_4_landmark_homes.gd")
const FunShop18 = preload("res://scripts/garden_guard/m18_fun_shop.gd")
const AbstractSkins18 = preload("res://scripts/garden_guard/m18_abstract_skins.gd")
const ShaderFinishes18 = preload("res://scripts/garden_guard/m18_shader_finishes.gd")
const CLAUDE_EAR_CLIP_OFFSET := Vector2(-14, 4)
var art: RefCounted
var config: Dictionary
var cache: Dictionary = {}
var frames_cache: Dictionary = {}
var fitting_icons: Dictionary = {}
var palette_shader: Shader
var warmed_masks: Dictionary = {}
var expansion_targets: Dictionary
var expansion_poses: Dictionary
var scene_targets: Dictionary
var extra_poses: Dictionary = {}
var m16_battle_pins: Dictionary = {}
var hat_fit: Dictionary
var hat_reference_scales: Dictionary = {}

# Opt-in corrections use the old 128-unit pose grid. A missing, empty or
# unparseable sidecar cannot disable the baseline cosmetics or their animations.
const HEAD_TABLES := ["res://data/s5_guard_head_fit.json", "res://data/s5_enemy_head_fit.json"]
var head_fits: Dictionary = {}
var loaded_head_tables: Dictionary = {}


func _load_head_fits() -> void:
	for path in HEAD_TABLES:
		var source := FileAccess.open(path, FileAccess.READ) if FileAccess.file_exists(path) else null
		if source == null:
			continue
		var parsed := JSON.new()
		if parsed.parse(source.get_as_text()) != OK or not parsed.data is Dictionary:
			continue
		var count := 0
		for key in parsed.data:
			var value: Variant = parsed.data[key]
			if key is String and key.count("/") == 2 and value is Dictionary and not value.is_empty():
				head_fits[key] = value
				count += 1
		if count > 0:
			loaded_head_tables[path] = count


func head_fit(key: String, id: String) -> Dictionary:
	if id.is_empty() or head_fits.is_empty():
		return {}
	var parts := key.split("/")
	if parts.size() != 3:
		return {}
	var kind := "hats" if hat_fit.hats.has(id) else "pins"
	var fit := {}
	# Specific contexts, item classes and individual products override common
	# fields; per-action tracks only replace the clips explicitly supplied.
	for pattern in [parts[0]+"/*/*", parts[0]+"/*/"+parts[2], parts[0]+"/"+parts[1]+"/*", key]:
		if not head_fits.has(pattern):
			continue
		var data: Dictionary = head_fits[pattern]
		var slots: Variant = data.get("slots", {})
		var product: Variant = slots.get(id, {}) if slots is Dictionary else {}
		for settings in [data, data.get(kind, {}), product]:
			if not settings is Dictionary:
				continue
			for field in settings:
				if field in ["slots", "hats", "pins"]:
					continue
				var value: Variant = settings[field]
				if field in ["angles", "layers", "scales", "crowns"]:
					if value is Dictionary:
						fit.get_or_add(field, {}).merge(value, true)
				elif field in ["base_offset", "offset", "brim"]:
					if value is Array and value.size() == 2 and _valid_number(value[0]) and _valid_number(value[1]):
						fit[field] = value
				elif field == "layer":
					if value in ["front", "behind", "hidden"]:
						fit[field] = value
				elif field in ["sx","sy","width","rotation_deg","contact"] and _valid_number(value):
					if field not in ["sx","sy","width"] or value > 0:
						fit[field] = value
	return fit


static func _valid_number(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(float(value))


func _init(library: RefCounted = null) -> void:
	art = library
	config = JSON.parse_string(FileAccess.get_file_as_string("res://data/s5_cosmetic_art.json"))
	hat_fit = JSON.parse_string(FileAccess.get_file_as_string("res://data/s5_hat_fit.json"))
	_load_head_fits()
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
	var chestnut: Dictionary=Shop.Balance.chestnut()
	config.frames.merge(chestnut.frames)
	config.items[chestnut.item.id]={"portrait_actor":chestnut.enemy.id}
	config.items[thrower.item.id]={"portrait_actor":thrower.enemy.id}
	var battle_support: Dictionary=Shop.Balance.support()
	config.frames.merge(battle_support.get("frames", {}))
	config.items.merge(battle_support.get("visuals", {}))
	if Shop.Wardrobe16.active():config.items.merge(Shop.Wardrobe16.visuals())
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
	if FunShop18.is_m18(id):
		return AbstractSkins18.item_icon(id)
	var spec = config.items.get(id, {})
	if spec.has("portrait_actor"):
		var actor = spec.portrait_actor
		if actor == Shop.Balance.CHESTNUT and not Shop.Balance.chestnut_art_ready():
			return null
		var context := portrait_context(spec)
		return frames(actor, context, {"skin":id}).get_frame_texture("idle", 0)
	return texture(spec.get("texture", ""))

# Only the removable slots use trimmed art. Each source (including an individual
# atlas frame) is stable in the visual library across fitting-room refreshes.
func fitting_icon(id: String) -> Texture2D:
	return trimmed_icon(item_texture(id))

func trimmed_icon(source: Texture2D) -> Texture2D:
	if source == null:
		return null
	if not fitting_icons.has(source):
		fitting_icons[source] = _trim_fitting_icon(source)
	return fitting_icons[source]

func _trim_fitting_icon(source: Texture2D) -> Texture2D:
	var sheet := source
	var frame := Rect2i(Vector2i.ZERO, Vector2i(source.get_size()))
	if source is AtlasTexture:
		sheet = source.atlas
		frame = Rect2i(source.region)
	if sheet == null or not frame.has_area():
		return source
	var image := sheet.get_image()
	if image == null or image.is_empty() or (image.is_compressed() and image.decompress() != OK):
		return source
	if image.get_size() != Vector2i(sheet.get_size()) or not Rect2i(Vector2i.ZERO, image.get_size()).encloses(frame):
		return source
	# Scan only this cel, not its neighbours. Keep even faint and detached pixels.
	var local := image if frame.size == image.get_size() else image.get_region(frame)
	var ink := local.get_used_rect()
	if not ink.has_area() or ink.size == frame.size:
		return source
	var trimmed := AtlasTexture.new()
	trimmed.atlas = sheet
	trimmed.region = Rect2(ink.position + frame.position, ink.size)
	trimmed.filter_clip = true
	return trimmed

func equipment_texture(id: String) -> Texture2D:
	var spec = config.items.get(id, {})
	return texture(spec.get("runtime_texture", spec.get("texture", "")))

func scene_texture(target: String, id: String, variant: String = "default") -> Texture2D:
	if FunShop18.is_m18(id):
		return AbstractSkins18.scene_texture(id, variant)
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

func home_preview_texture(region_id: String, skin_id: String = "", variant: String = "default") -> Texture2D:
	if FunShop18.is_m18(skin_id):
		return AbstractSkins18.scene_texture(skin_id, variant)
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
	if FunShop18.is_m18(id):
		return Color.WHITE
	if id.begins_with("s74_landmark_home_"):
		return Color(.76, .71, .69) if damaged else Color.WHITE
	if id.is_empty():
		return Color.WHITE
	return Color("b69c91") if damaged else Color(.955, .945, .905)

func frames(actor: String, context: String, outfit: Dictionary) -> SpriteFrames:
	var skin = outfit.get("skin", "default")
	if FunShop18.is_abstract_skin(String(skin)):
		var m18_sf := AbstractSkins18.build_actor_frames(actor, String(skin), context, art)
		if m18_sf != null:
			return m18_sf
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
	var source: String = config.frames.get(key, "")
	# The rare wardrobe warm-up must use the same atlas actually shown. Do not
	# mutate config.frames: legacy clients and old skin IDs still need their .tres.
	if actor == "bigmouth" and get_meta("m12_f1_installed",false) and M13Id.active():
		var current := frames_cache.get(key) as SpriteFrames
		if current != null and current.has_animation("idle"):
			var frame := current.get_frame_texture("idle",0) as AtlasTexture
			if frame != null and frame.atlas != null:
				source=frame.atlas.resource_path
	var paths := [source]
	for slot in ["head", "aura"]:
		paths.append(config.items.get(outfit.get(slot, ""), {}).get("texture", ""))
	if outfit.has("color"):
		paths.append_array(config.get("masks", {}).get(key, {}).values())
	return paths

func _has_m18_visual(outfit: Dictionary) -> bool:
	for k in FunShop18.DYNAMIC_SLOTS:
		if not String(outfit.get(k, "")).is_empty():
			return true
	var col_id := String(outfit.get("color", ""))
	if FunShop18.is_shader_finish(col_id):
		return true
	return FunShop18.is_abstract_skin(String(outfit.get("skin", "")))


func apply(sprite: AnimatedSprite2D, actor: String, context: String, outfit: Dictionary, reduced: bool = false) -> void:
	var default_key = actor + "/default/" + context
	var default_poses = config.poses.get(default_key, expansion_poses.get(default_key, {}))
	var has_m18 := _has_m18_visual(outfit)
	if not ready():return
	if default_poses.is_empty() and not has_m18:
		if config.frames.has(default_key):
			# The shop reuses one actor sprite. A skin-only support character
			# has no anchors, but can inherit the previous preview's rig.
			if sprite.has_meta("cosmetic_rig"):
				var previous: Node2D = sprite.get_meta("cosmetic_rig")
				if is_instance_valid(previous) and not previous.suspended:
					previous.suspended = true
					previous.equip(null, null)
					previous.equip_m18({})
			if sprite.has_meta("cosmetic_equipment_key"):
				sprite.remove_meta("cosmetic_equipment_key")
			if sprite.get_meta("cosmetic_material_overridden", false):
				apply_palette(sprite, default_key, "", reduced)
			set_body_frames(sprite, frames(actor,context,outfit))
		return
	if actor==Shop.Balance.SHELL_THROWER and not has_m18 and not outfit.has("head") and not outfit.has("aura") and not sprite.has_meta("cosmetic_rig"):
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
		elif sprite.sprite_frames != null and sprite.sprite_frames.has_meta(&"m18_skin"):
			set_body_frames(sprite, sprite.get_meta("battle_sheet"))
		rig.bind(sprite, extra_poses.get(key, config.poses.get(key, default_poses)))
		equip_accessories(rig, actor, key, outfit)
		rig.equip_m18(outfit)
		rig.suspended = false
		sprite.set_meta("cosmetic_equipment_key", equipment_key)
	rig.reduced_motion = reduced
	rig.sync_pose()
	apply_palette(sprite, key, outfit.get("color", ""), reduced)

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
	if Shop.Wardrobe16.active() and actor not in Shop.Wardrobe16.HAT_WEARERS and (hat_fit.hats.has(id) or id in Shop.Wardrobe16.SUPPORT_HATS):
		id="" # Defensive: old/in-memory fitting-room drafts cannot draw a retired hat.
	var fit: Dictionary = config.items.get(id, {}).get("fit", {}).get(actor, {})
	var head := equipment_texture(id)
	var aura := equipment_texture(outfit.get("aura", ""))
	var scale_factor: float = fit.get("scale", 1.0)
	var hat: Dictionary = hat_fit.hats.get(id, {})
	var tweaks := head_fit(key, id)
	if hat.is_empty():
		if Shop.Wardrobe16.active() and actor=="bigmouth" and get_meta("m12_f1_installed",false) and head!=null:
			# F1 HD life rig supplies measured ear roots per frame. Actual F1 battle
			# cells use their own landmarks. No legacy crown offsets or tilted brims.
			var points:Dictionary={}
			var frames:SpriteFrames=rig.body.sprite_frames
			if key.ends_with("/battle") and frames != null and not frames.has_meta(&"m18_skin"):
				if not m16_battle_pins.has(frames):
					m16_battle_pins[frames]=Shop.Wardrobe16.battle_ear_tracks(frames)
				points=m16_battle_pins[frames]
			_equip_fitted(rig,head,aura,Vector2.ZERO,clampf(scale_factor,.20,.34),Vector2.ZERO,points,{}, {})
			return
		var offset: Array = fit.get("offset", [0, 0])
		var attachment := Vector2(offset[0], offset[1])
		# Claude's pins and bows sit at the left ear base on the authored head poses.
		if actor == "claude" and not fit.is_empty():
			attachment = CLAUDE_EAR_CLIP_OFFSET
		if key.ends_with("/life"):
			# Positions are in the pose's 128-unit grid, before HD scaling.
			match actor:
				"deepseek":
					attachment = Vector2(-16, 0)
					scale_factor = .255
				"longneck":
					attachment = Vector2(-22, 1)
					scale_factor = .61
				"healer":
					attachment = Vector2(-4, 11)
				"claude":
					attachment = Vector2(-16, 1)
					if id in ["paper_bow", "flower_clip"]:
						scale_factor *= .80
				"bigmouth":
					attachment.y -= 3
		_equip_fitted(rig, head, aura, attachment, scale_factor, Vector2.ZERO, {}, tweaks, hat)
		return
	var look: Dictionary = hat_fit.looks.get(key.get_base_dir(), {})
	if look.has("hat_width") or tweaks.has("width"):
		# Match visible width on a 128 px idle frame and retain each pose's relative scale.
		var target_width: float = tweaks.get("width", look.get("hat_width", 0.0)) * hat.get("width_factor", 1.0)
		scale_factor = target_width / (hat.art_width * hat_reference_scales.get(key, 1.0))
	var offset: Array = look.get("offset", [0, 2])
	var crowns: Dictionary = hat_fit.crowns.get(key, {})
	if key.ends_with("/life"):
		if actor == "claude":
			# The cat's face is much shorter in the dangling and nodding poses.
			crowns = crowns.duplicate()
			for clip in ["held", "drowsy"]:
				var points := []
				var poses: Dictionary = rig.poses[clip]
				for i in poses.size():
					var point: Array = poses[str(i)].head.position.duplicate()
					point[1] -= 7 if clip == "held" else (4 if i == 2 else 0)
					points.append(point)
				crowns[clip] = points
		elif actor == "bigmouth" and id == "night_cap":
			offset = [offset[0] - 3, offset[1] - 4]
	var brim: Array = hat.brim
	_equip_fitted(rig, head, aura, Vector2(offset[0], offset[1]), scale_factor,
			Vector2(brim[0], brim[1]), crowns, tweaks, hat)

func _equip_fitted(rig: Node2D, head: Texture2D, aura: Texture2D, offset: Vector2, factor: float,
		brim: Vector2, crowns: Dictionary, tweaks: Dictionary, hat: Dictionary) -> void:
	var base: Array = tweaks.get("base_offset", [offset.x, offset.y])
	var delta: Array = tweaks.get("offset", [0, 0])
	var pivot: Array = tweaks.get("brim", [brim.x, brim.y])
	var tracked := crowns.merged(tweaks.get("crowns", {}), true)
	# A contact patch is only added to a fitted hat, never to a floating aura.
	# It uses painted width (not the transparent square around the accessory).
	if not tweaks.is_empty() and head != null:
		tweaks["art_width"] = hat.get("art_width", head.get_width() * .45)
		if not hat.is_empty() and not tweaks.has("contact"):
			tweaks["contact"] = .22
	rig.equip(head, aura, Vector2(base[0] + delta[0], base[1] + delta[1]), factor,
			Vector2(pivot[0], pivot[1]), tracked, tweaks)


func apply_palette(sprite: AnimatedSprite2D, key: String, id: String, reduced: bool = false) -> void:
	var has_neon_shader: bool = sprite.sprite_frames != null and bool(sprite.sprite_frames.get_meta(&"m21_neon_shader", false))
	if has_neon_shader:
		var finish_mode := "default"
		if FunShop18.is_shader_finish(id):
			var sid := String(FunShop18.item_spec(id).get("shader_id", ""))
			if not sid.is_empty() and sid != "fakepng":
				finish_mode = sid
		var units := 1.0
		if sprite.sprite_frames.has_animation(sprite.animation) and sprite.sprite_frames.get_frame_count(sprite.animation) > 0:
			var ft := sprite.sprite_frames.get_frame_texture(sprite.animation, 0)
			if ft != null:
				units = maxf(0.5, float(ft.get_width()) / 128.0)
		var straight_alpha := sprite.get_viewport() != null and sprite.get_viewport().transparent_bg
		var neon_key := "m21_neon_shader/%s/%.2f/%s/%s" % [finish_mode, units, str(reduced), str(straight_alpha)]
		if sprite.get_meta("cosmetic_palette_key", "") != neon_key:
			if not sprite.get_meta("cosmetic_material_overridden", false):
				sprite.set_meta("cosmetic_original_material", sprite.material)
				sprite.set_meta("cosmetic_material_overridden", true)
			sprite.material = ShaderFinishes18.neon_material(finish_mode, units, reduced, 4.0, straight_alpha)
			sprite.set_meta("cosmetic_palette_key", neon_key)
		return
	if FunShop18.is_shader_finish(id):
		var shader_id := String(FunShop18.item_spec(id).get("shader_id", ""))
		if shader_id == "fakepng":
			if sprite.get_meta("cosmetic_material_overridden", false):
				sprite.material = sprite.get_meta("cosmetic_original_material") if sprite.has_meta("cosmetic_original_material") else null
				if sprite.has_meta("cosmetic_original_material"): sprite.remove_meta("cosmetic_original_material")
				sprite.remove_meta("cosmetic_material_overridden")
				sprite.remove_meta("cosmetic_palette_key")
			return
		var units := 1.0
		if sprite.sprite_frames != null and sprite.sprite_frames.has_animation(sprite.animation) and sprite.sprite_frames.get_frame_count(sprite.animation) > 0:
			var ft := sprite.sprite_frames.get_frame_texture(sprite.animation, 0)
			if ft != null:
				units = maxf(0.5, float(ft.get_width()) / 128.0)
		var has_tube:bool=sprite.sprite_frames!=null and int(sprite.sprite_frames.get_meta(&"m21_neon_version",0))==1
		var m18_mat_key := "m18_finish/" + id
		if has_tube:m18_mat_key+="/m21/"+str(units)+"/"+str(reduced)
		if sprite.get_meta("cosmetic_palette_key", "") != m18_mat_key:
			if not sprite.get_meta("cosmetic_material_overridden", false):
				sprite.set_meta("cosmetic_original_material", sprite.material)
				sprite.set_meta("cosmetic_material_overridden", true)
			sprite.material = ShaderFinishes18.tube_material(shader_id, units, reduced) if has_tube else ShaderFinishes18.make_material(shader_id, units, reduced)
			sprite.set_meta("cosmetic_palette_key", m18_mat_key)
		elif not has_tube:
			ShaderFinishes18.update_material(sprite.material, units, reduced)
		return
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
