extends RefCounted
## Runtime hot-loader for M18 abstract character skins, universal landmark homes,
## scene props, and bespoke shop card icons.
## Supports zero-reimport direct PNG drop-in under res://assets/garden_guard_m18_shop/
## so external competing skins can replace any file without touching code.

const PetLandmarks = preload("res://scripts/garden_guard/m18_pet_landmarks.gd")
const BASE := "res://assets/garden_guard_m18_shop/"
const FunShop18 := preload("res://scripts/garden_guard/m18_fun_shop.gd")
const Balance := preload("res://scripts/garden_guard/s5_balance.gd")

const EVOLUTION_ROUTES := {
	"bigmouth": ["bigmouth_bump","bigmouth_cover"],
	"claude": ["claude_fold","claude_trap"],
	"deepseek": ["deepseek_rebound","deepseek_pool"],
	"healer": ["healer_relay","healer_leaf"],
	"longneck": ["longneck_pierce","longneck_snipe"],
	"fog": ["fog_corridor","fog_runner"],
	"mushroom": ["mushroom_burst","mushroom_mat"],
	"bell": ["bell_duet","bell_watch"],
}

# M21: procedural shader-driven neon matchstick series (keeps clean original M18 PNGs).
# Independent laser-bar, 3-D word, liquid-cat, home glass-pane and all non-stick assets keep their paths.
const NEON_SHADER_SKUS := [
	"m18_skin_corgi_stickdog","m18_skin_chicken_stick","m18_skin_cat_neon",
	"m18_skin_healer_neon","m18_skin_fog_neon","m18_skin_mushroom_neon",
	"m18_skin_bell_neon","m18_skin_longneck_neon","m18_skin_chicken_neon",
	"m18_plot_neon","m18_cart_neon","m18_seed_neon","m18_basket_neon",
	"m18_wing_tube","m18_comp_copy"]

# Legacy offline-baked list (empty now that all matchstick SKUs use the live procedural neon shader).
const TUBE_SKUS := []
const TUBE_BASE := "res://assets/garden_guard_m21/neon/"

static func tube_revision() -> bool:
	return not (Engine.get_meta(&"m21_neon_before",false) and "--test-user" in OS.get_cmdline_user_args())

static func effective_source(path: String) -> String:
	if not path.begins_with(BASE) or not tube_revision(): return path
	var rel := path.trim_prefix(BASE)
	var bits := rel.split("/",false)
	if bits.size()<2:return path
	var category:=bits[0]
	var sku:=bits[1].get_basename()
	if category in ["skins","scenes","icons"] and sku in TUBE_SKUS:
		return TUBE_BASE+rel
	return path

static var _tex_cache: Dictionary = {}
static var _frames_cache: Dictionary = {}


static func load_png(path: String) -> Texture2D:
	path = effective_source(path)
	if path.is_empty():
		return null
	if _tex_cache.has(path):
		return _tex_cache[path]
	var tex: Texture2D = null
	if FileAccess.file_exists(path):
		var bytes := FileAccess.get_file_as_bytes(path)
		if not bytes.is_empty():
			var img := Image.new()
			if img.load_png_from_buffer(bytes) == OK and not img.is_empty():
				tex = ImageTexture.create_from_image(img)
	if tex == null and ResourceLoader.exists(path):
		tex = load(path) as Texture2D
	if tex != null:
		_tex_cache[path] = tex
	return tex


static func clear_cache() -> void:
	_tex_cache.clear()
	_frames_cache.clear()


static func skin_sheet_path(skin_id: String, context: String) -> String:
	var dir := BASE + "skins/" + skin_id + "/"
	var candidate := dir + ("life.png" if context == "life" else "battle.png")
	if FileAccess.file_exists(candidate) or ResourceLoader.exists(candidate):
		return candidate
	return dir + "battle.png"


# In an imported installation the logical texture exists but raw PNG bytes need
# not. Keep source hot-replacement and avoid permanently caching full-size E1/E2.
static func evolution_image(path: String, project_neon: bool = true) -> Image:
	if project_neon: path = effective_source(path)
	if FileAccess.file_exists(path):
		var source := Image.new()
		if source.load_png_from_buffer(FileAccess.get_file_as_bytes(path)) == OK:
			return source
	if ResourceLoader.exists(path):
		var imported := ResourceLoader.load(path, "Texture2D") as Texture2D
		if imported != null:
			return imported.get_image()
	return null


static func expected_cell_size(actor: String, context: String, art: Variant) -> int:
	if context == "life":
		var scale := 1.0
		if art != null and art.has_method("life_render_scale"):
			scale = maxf(0.1, float(art.life_render_scale(actor)))
		return clampi(roundi(128.0 / scale), 128, 512)
	if actor in Balance.SUPPORT_ENEMIES:
		return 192
	return 128


static func build_actor_frames(actor: String, skin_id: String, context: String, art: Variant = null, route: String = "", tier: int = 0) -> SpriteFrames:
	var form := ""
	if context == "battle" and tier in [1, 2] and route in EVOLUTION_ROUTES.get(actor, []) and FunShop18.item_spec(skin_id).get("targets", []) == [actor]:
		form = route + "_" + str(tier)
	var cell := expected_cell_size(actor, context, art)
	var key := "%s/%s/%s/%d" % [actor, skin_id, context, cell] + form
	var tube := skin_id in TUBE_SKUS and tube_revision()
	var neon_shader := skin_id in NEON_SHADER_SKUS and tube_revision()
	if tube: key += "#m21tube1"
	if neon_shader: key += "#m21neonshader"
	if _frames_cache.has(key):
		return _frames_cache[key]
	var img: Image
	if form.is_empty():
		# Only cache the resized SpriteFrames atlas, not a duplicate full-size GPU sheet.
		img = evolution_image(skin_sheet_path(skin_id, context))
		if img == null or img.is_empty():
			return null
	else:
		# Only cache the resized animation, not a second full-size GPU sheet.
		var path := BASE + "skins/" + skin_id + "/evo_" + form + ".png"
		img = evolution_image(path)
		if img == null or img.is_empty() or img.get_size() not in [Vector2i(512, 512), Vector2i(1024, 1024)]:
			push_warning("Missing or invalid evolution sheet: " + path)
			_frames_cache[key] = build_actor_frames(actor, skin_id, context, art)
			return _frames_cache[key]
	if img == null or img.is_empty():
		return null
	if img.is_compressed():
		img.decompress()
	if img.get_format() != Image.FORMAT_RGBA8:
		img.convert(Image.FORMAT_RGBA8)
	# E0 alone has baked captions. Work on the decoded copy, before filtering.
	if skin_id == "m18_skin_bell_muyu" and context == "battle" and form.is_empty() and img.get_size() == Vector2i(1024, 1024):
		var raw_path := skin_sheet_path(skin_id, context)
		var original := not FileAccess.file_exists(raw_path) or FileAccess.get_sha256(raw_path) == "bc5f3dce3258c9d53b3cf2b15efa4783055b73a9000d86e053bfe927ac0cb078"
		for i in [9, 10, 11, 14, 15] if original else []:
			var origin := Vector2i(i % 4, i >> 2) * 256
			for y in range(19, 61):
				for x in range(65, 176):
					# The raised mallet overlaps the last glyph in cell 11.
					if i == 11 and Vector2(x + 0.5, y + 0.5).distance_to(Vector2(144, 65)) <= 18.5:
						continue
					img.set_pixelv(origin + Vector2i(x, y), Color.TRANSPARENT)
	var target_side := cell * 4
	if img.get_width() != target_side or img.get_height() != target_side:
		var interp := Image.INTERPOLATE_LANCZOS if target_side < img.get_width() else Image.INTERPOLATE_CUBIC
		img.resize(target_side, target_side, interp)
	var sheet := ImageTexture.create_from_image(img)
	var cells: Array[AtlasTexture] = []
	for r in 4:
		for c in 4:
			var a := AtlasTexture.new()
			a.atlas = sheet
			a.region = Rect2(c * cell, r * cell, cell, cell)
			a.filter_clip = true
			cells.append(a)
	var sf := SpriteFrames.new()
	# Identify the actual loaded body, not just an outfit requesting a missing PNG.
	sf.set_meta(&"m18_skin", skin_id)
	sf.set_meta(&"m18_form", form)
	if tube:
		var origin_path:=skin_sheet_path(skin_id,context) if form.is_empty() else BASE+"skins/"+skin_id+"/evo_"+form+".png"
		sf.set_meta(&"m21_neon_version",1)
		sf.set_meta(&"m21_neon_path",effective_source(origin_path))
	if neon_shader:
		sf.set_meta(&"m21_neon_shader",true)
	sf.remove_animation(&"default")
	var add_clip := func(name: String, indices: Array, fps: float, loop: bool) -> void:
		var sn := StringName(name)
		if sf.has_animation(sn):
			sf.remove_animation(sn)
		sf.add_animation(sn)
		sf.set_animation_speed(sn, fps)
		sf.set_animation_loop(sn, loop)
		for idx in indices:
			sf.add_frame(sn, cells[int(idx)], 1.0)
	if context == "life":
		add_clip.call("idle", [0, 1, 2, 3], 6.0, true)
		add_clip.call("walk", [4, 5, 6, 7], 8.0, true)
		add_clip.call("walk_no_ball", [4, 5, 6, 7], 8.0, true)
		add_clip.call("move", [4, 5, 6, 7], 8.0, true)
		add_clip.call("play", [8, 9, 10, 11], 8.0, true)
		add_clip.call("celebrate", [8, 9, 10, 11], 8.0, false)
		add_clip.call("eat", [8, 9, 10, 9], 7.0, false)
		add_clip.call("eat_no_ball", [8, 9, 10, 9], 7.0, false)
		add_clip.call("pet_start", [8, 9], 8.0, false)
		add_clip.call("pet_loop", [9, 10, 11, 10], 7.0, true)
		add_clip.call("pet_end", [9, 0], 8.0, false)
		add_clip.call("wake", [12, 8, 0], 7.0, false)
		add_clip.call("land", [10, 0], 8.0, false)
		add_clip.call("drowsy", [0, 12, 13], 4.0, true)
		add_clip.call("sleep_start", [0, 12, 13], 5.0, false)
		add_clip.call("sleep_loop", [12, 13], 3.5, true)
		add_clip.call("sleep", [12, 13], 3.5, true)
		add_clip.call("held", [14, 15], 6.0, true)
	else:
		add_clip.call("idle", [0, 1, 2, 3], 6.5, true)
		add_clip.call("move", [4, 5, 6, 7], 8.5, true)
		add_clip.call("walk", [4, 5, 6, 7], 8.5, true)
		add_clip.call("attack", [8, 9, 10, 11], 10.0, false)
		add_clip.call("skill", [14, 15, 10, 0], 9.0, false)
		add_clip.call("hurt", [12, 13], 9.0, false)
		add_clip.call("retreat", [12, 13, 0], 8.0, false)
		add_clip.call("celebrate", [0, 14, 15, 0], 8.0, false)
		add_clip.call("death", [12, 13], 6.0, false)
		add_clip.call("brace", [14, 15, 14], 8.0, false)
		add_clip.call("land", [4, 0], 8.0, false)
		add_clip.call("heal", [8, 9, 10, 11], 9.0, false)
		add_clip.call("aura", [14, 15], 6.0, true)
		add_clip.call("curl", [4, 5, 14, 15], 10.0, false)
		add_clip.call("curled", [14, 15, 6, 7], 12.0, true)
		add_clip.call("burrow", [12, 13], 8.0, false)
		add_clip.call("dive", [12, 13], 8.0, false)
		add_clip.call("emerge", [14, 15, 0], 8.0, false)
		add_clip.call("split", [14, 15, 12, 13], 9.0, false)
		add_clip.call("windup", [8, 14, 15], 8.0, false)
		add_clip.call("interrupt", [12, 13, 0], 9.0, false)
		add_clip.call("support_windup", [14, 15, 14], 7.0, true)
		add_clip.call("support_cast", [14, 15, 10, 11], 9.0, false)
		add_clip.call("support_interrupt", [12, 13, 0], 9.0, false)
		# M12/M16 bigmouth battle aliases so evolution/combat clips never miss.
		if actor == "bigmouth" and not form.is_empty():
			add_clip.call("m16_strike", [8, 14, 15, 11], 10.0, false)
		for extra in ["m12_bite", "m12_paw", "m12_bump"]:
			add_clip.call(extra, [8, 9, 10, 11], 10.0, false)
		add_clip.call("m12_hurt", [12, 13, 0], 9.0, false)
		add_clip.call("m12_down", [12, 13], 6.0, false)
		add_clip.call("m12_restore", [13, 14, 0], 8.0, false)
	if actor == "bigmouth" and form.is_empty():
		# The new exterior light is not flesh: measure original paw contact only.
		var fit_img:=img
		if tube and context=="life":
			var unlit:=evolution_image(skin_sheet_path(skin_id,context),false)
			if unlit!=null:
				if unlit.is_compressed():unlit.decompress()
				if unlit.get_format()!=Image.FORMAT_RGBA8:unlit.convert(Image.FORMAT_RGBA8)
				if unlit.get_size()!=Vector2i(target_side,target_side):
					unlit.resize(target_side,target_side,Image.INTERPOLATE_LANCZOS if target_side<unlit.get_width() else Image.INTERPOLATE_CUBIC)
				fit_img=unlit
		PetLandmarks.install(sf, fit_img, cell, skin_id, context == "life")
	if context == "battle" and actor in ["bigmouth", "claude"]:
		PetLandmarks.install_battle_fit(sf, skin_id, form)
	_frames_cache[key] = sf
	return sf


static func scene_texture(skin_id: String, variant: String = "default") -> Texture2D:
	var dir := BASE + "scenes/" + skin_id + "/"
	# Versioned underpainting follows the original authored, upright tubes.
	if skin_id == "m18_home_neon":dir = "res://assets/garden_guard_m21/home_neon/"
	if variant != "default" and not variant.is_empty():
		var vpath := dir + variant + ".png"
		var vtex := load_png(vpath)
		if vtex != null:
			return vtex
	var dtex := load_png(dir + "default.png")
	if dtex != null:
		return dtex
	return load_png(dir + "daikon.png")


static func item_icon(id: String) -> Texture2D:
	var spec := FunShop18.item_spec(id)
	if spec.is_empty():
		return null
	var asset_kind := String(spec.get("asset_kind", ""))
	if asset_kind == "actor_skin":
		var t := load_png(BASE + "skins/" + id + "/thumb.png")
		if t != null:
			return t
		var sf := build_actor_frames(String(spec.targets[0]), id, "battle", null)
		return sf.get_frame_texture(&"idle", 0) if sf != null else null
	if asset_kind in ["scene_home", "scene_prop", "scene_seed"]:
		if id == "m18_home_neon":return scene_texture(id,"thumb")
		var st := load_png(BASE + "scenes/" + id + "/thumb.png")
		if st != null:
			return st
		return scene_texture(id, "daikon" if asset_kind == "scene_seed" else "default")
	return load_png(BASE + "icons/" + id + ".png")
