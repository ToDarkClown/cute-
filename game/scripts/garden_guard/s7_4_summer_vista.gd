extends Node2D
## Official summer-region lighting, tree art and breeze. Cosmetic only; board pixels.
const BOARD := Rect2(0, 0, 960, 540)
const MASK_SIZE := Vector2i(128, 72)
const FRAME := 1.0 / 24.0
const LIGHT_SHADER := """
shader_type canvas_item;
render_mode unshaded;
uniform sampler2D no_light : filter_linear, repeat_disable;
varying vec2 board_uv;
void vertex() { board_uv = VERTEX / vec2(960.0, 540.0); }
void fragment() { COLOR.a *= 1.0 - texture(no_light, board_uv).r; }
"""
const WILLOW_PNG := "res://assets/garden_guard_s7_4/atmosphere/g100_weeping_willow.png"
const PILOT_WILLOW_ALIASES := ["s74_summer_sprite_006", "s74_summer_sprite_026", "s74_summer_sprite_052"]
const SUN_DIRECTION := 0.46
const SUN := Color("#f7d38e")
const FLECK := Color("#ffeab5")
const LEAF_BASE := Color("#638654")
const LEAF_RIM := Color("#426940")
const GRASS_COLORS := [Color("#779d56"), Color("#89ad63"), Color("#699354"), Color("#a0b366")]
const PETALS := [Color("#fff0b3"), Color("#f2d179"), Color("#fff4cf")]
const GLADE := [Vector2(410,145),Vector2(715,116),Vector2(690,400),Vector2(387,431),Vector2(838,307),Vector2(487,270)]
static var _brush: Texture2D
static var _shader: Shader
static var _willow: Texture2D
static var _tree_shadow: Texture2D
static var _pond_texture: Texture2D
const MAX_DECORATIVE_PONDS := 2
const StoneArt = preload("res://scripts/garden_guard/s7_4_pond_stone_art.gd")
var _ornamental_ponds: Array[Rect2] = []
var _pond_stone_specs: Array[Dictionary] = []
var _dry_glades: Array[Rect2] = []
var _glade_accents: Array[Dictionary] = []
var _tree_feet: Array[Vector3] = []
var _plants: Array[Vector2] = []
var _shade: Array[Vector2] = []
var _sun: Array[Vector2] = []
var _leaves: Array[Vector2] = []
var _time := 0.0
# Empty in normal play. An isolated native probe may supply a sequence-equivalent bloom painter.
var flower_sequence_painter:Callable
var _tick := 0.0
var _reduced := false
var _dense := false
var _level := ""
var _summer_region := false
var _shade_pass := false
var _road: Array[Vector2] = []
var _pads := PackedVector2Array()
var _goals: Array[Vector2] = []
var _ponds := PackedVector2Array()
var _props: Array[Rect2] = []
var _brook: Node2D


const CATTAIL_ALIASES := ["s74_summer_hero_reed_clump", "s74_summer_sprite_008",
	"s74_summer_sprite_030", "s74_summer_sprite_032", "s74_summer_sprite_036"]
const GROUND_MODULES := ["s74_summer_sprite_016", "s74_summer_sprite_018"]


static func apply_ground_module(sprite: Sprite2D, art: RefCounted, level: String) -> bool:
	var old_alias := str(sprite.get_meta("alias",""))
	if not old_alias in CATTAIL_ALIASES:
		return false
	var box: Rect2 = sprite.transform * sprite.get_rect()
	var variation := posmod(roundi(box.position.x * 3.0 + box.position.y * 7.0) + int(level.trim_prefix("G")),4)
	# A few matching pale flower accents are enough; let the rest breathe.
	if variation >= GROUND_MODULES.size():
		sprite.hide()
		sprite.texture = null
		sprite.set_meta("summer_ground_omitted",old_alias)
		sprite.set_meta("alias","")
		return true
	var new_alias: String = GROUND_MODULES[variation]
	var texture: Texture2D = art.texture(new_alias)
	if texture == null:
		return false
	var original_height := box.size.y
	var crop_scale := minf(box.size.x / texture.get_width(), original_height / texture.get_height())
	sprite.texture = texture
	sprite.centered = false
	sprite.scale = Vector2.ONE * crop_scale
	sprite.position = Vector2(box.get_center().x - texture.get_width() * crop_scale * 0.5,box.end.y - texture.get_height() * crop_scale)
	sprite.offset = Vector2.ZERO
	sprite.self_modulate = Color(0.98, 1.02, 0.99)
	sprite.set_meta("alias",new_alias)
	sprite.set_meta("summer_ground_module_from",old_alias)
	var updated: Rect2 = sprite.transform * sprite.get_rect()
	sprite.set_meta("board_rect",updated)
	if sprite.has_meta("pad_fade_mask") and sprite.material is ShaderMaterial:
		sprite.material.set_shader_parameter("board_top_left",updated.position)
		sprite.material.set_shader_parameter("draw_size",updated.size)
	return true


static func apply_willow(sprite: Sprite2D, alias: String, old: Rect2, level: String) -> bool:
	# In G100 these two baked sprites also include creek pebbles/bank art.
	# Keep those complete original groups rather than deleting their shoreline details.
	if level == "G100" and alias in ["s74_summer_sprite_001", "s74_summer_sprite_045"]:
		return false
	if _willow == null:
		# A synchronized checkout can display the original PNG before Godot
		# has regenerated its local import cache. Exports use the imported texture.
		if FileAccess.file_exists(WILLOW_PNG):
			var source := Image.new()
			if source.load_png_from_buffer(FileAccess.get_file_as_bytes(WILLOW_PNG)) == OK:
				_willow = ImageTexture.create_from_image(source)
		elif ResourceLoader.exists(WILLOW_PNG, "Texture2D"):
			_willow = load(WILLOW_PNG) as Texture2D
	if _willow == null:
		return false
	var pin := old.position + old.size * Vector2(0.51, 0.94)
	var dims := _willow.get_size()
	var original_three := level == "G100" and alias in PILOT_WILLOW_ALIASES
	var ratio := old.size.y * 1.11 / dims.y
	if not original_three:
		# The actual opaque image occupies x=18..243 and y=14..236.
		# Fit the new silhouette at the old trunk anchor without moving the
		# original protected ground footprint, even beside a road or pad.
		var crop := Vector2(226.0,223.0)
		ratio = minf(old.size.x * 0.93 / crop.x, old.size.y * 0.98 / crop.y)
	sprite.texture = _willow
	sprite.scale = Vector2.ONE * ratio
	sprite.offset = -dims * Vector2(0.5, 0.93)
	# Sample trees with a per-sprite accessibility fade need updated rect
	# uniforms because their atlas dimensions/offset have changed.
	sprite.position = pin
	var variation := posmod(roundi(pin.x * 3.0 + pin.y * 7.0) + int(level.trim_prefix("G")) * 13, 4)
	sprite.flip_h = (alias == "s74_summer_sprite_026") if original_three else variation in [1,3]
	if not original_three and variation == 1:
		sprite.self_modulate = Color(0.98,1.0,0.94)
	elif not original_three and variation == 2:
		sprite.self_modulate = Color(0.93,0.98,0.97)
	sprite.set_meta("summer_willow", true)
	if sprite.has_meta("pad_fade_mask") and sprite.material is ShaderMaterial:
		var updated: Rect2 = sprite.transform * sprite.get_rect()
		sprite.material.set_shader_parameter("board_top_left", updated.position)
		sprite.material.set_shader_parameter("draw_size", updated.size)
	return true


func setup_shade_pass() -> void:
	_shade_pass = true


const Journey := preload("res://scripts/garden_guard/s7_region_journey.gd")

static func matches(id: String) -> bool:
	return Journey.override_for(id) == "region-02"


func configure(id: String, road: Array[Vector2], pads: PackedVector2Array, goals: Array[Vector2],
		ponds: PackedVector2Array, props: Array[Rect2], crowns: Array[Rect2], brook: Node2D,
		shared_plan: Dictionary = {}) -> void:
	_level = id
	_summer_region = shared_plan.get("explicit_region", "") == "region-02" or matches(id)
	_road = road.duplicate()
	_pads = pads
	_goals = goals.duplicate()
	_props = props
	_ponds = ponds
	_brook = brook
	_time = 0.0
	_tick = 0.0
	_reduced = false
	_dense = false
	_plants.clear()
	_sun.clear()
	_shade.clear()
	_tree_feet.clear()
	_leaves.clear()
	_ornamental_ponds.clear()
	_pond_stone_specs.clear()
	_dry_glades.clear()
	_glade_accents.clear()
	if not _summer_region:
		queue_redraw()
		return
	if shared_plan.get("level", "") == id:
		# Keep each layer's arrays independent. It can clear them when reconfigured.
		_ornamental_ponds.assign(shared_plan.ponds)
		_pond_stone_specs.assign(shared_plan.stones)
		_dry_glades.assign(shared_plan.dry_glades)
		_glade_accents.assign(shared_plan.accents)
	else:
		_place_ornamental_ponds()
		_plan_dry_glade_accents()
		_plan_pond_stones()
	if _shade_pass:
		if not _ornamental_ponds.is_empty() and _pond_texture == null:
			_pond_texture = _bake_ornamental_pond()
		_setup_lighting()
		for box in crowns:
			var foot := box.position + box.size * Vector2(0.51, 0.94)
			if BOARD.grow(12.0).has_point(foot):
				_tree_feet.append(Vector3(foot.x, foot.y, clampf(box.size.x, 50.0, 105.0)))
			var base := Vector2(box.get_center().x + box.size.x * 0.23, box.end.y + 10.0)
			if _shade.size() < 5 and BOARD.grow(-24.0).has_point(base) and _spread(base,_shade,155.0):
				_shade.append(base)
		for point in GLADE:
			if _safe_glade(point) and _spread(point,_sun,180.0):
				_sun.append(point)
			if _sun.size() >= 4:
				break
		if _sun.size() < 3:
			for y in [84.0,196.0,345.0,455.0]:
				for x in [236.0,412.0,591.0,802.0]:
					var point := Vector2(x,y)
					if _safe_glade(point) and _spread(point,_sun,155.0):
						_sun.append(point)
					if _sun.size() >= 3:
						break
				if _sun.size() >= 3:
					break
		if id == "G100":
			_place_floating_leaves()
	else:
		_plant_edges()
	queue_redraw()


func board_plan() -> Dictionary:
	# Both layers receive the same board during sync_scene; only the shade
	# layer needs to search pond and bank placements.
	return {"level":_level, "ponds":_ornamental_ponds, "stones":_pond_stone_specs,
		"dry_glades":_dry_glades, "accents":_glade_accents}


func _place_ornamental_ponds() -> void:
	# Keep the approved G067 pond in place if its glade is still free.
	var original := Rect2(153,132,154,88)
	if _level == "G067" and _pond_safe(original):
		_ornamental_ponds.append(original)
	# Keep at most two ponds. The other independent glades get small dry
	# accents while the rest of the clearing stays open.
	var planted_glades: Array[Rect2] = _ornamental_ponds.duplicate()
	var seed := int(_level.trim_prefix("G"))
	var candidates: Array[Vector2] = []
	for y in range(104,495,16):
		for x in range(90,874,16):
			var jitter := Vector2(posmod(seed + x*3 + y*7,9)-4,posmod(seed*3 + x*11 + y*5,9)-4)
			candidates.append(Vector2(x,y)+jitter)
	for size: Vector2 in [Vector2(154,88),Vector2(128,74),Vector2(108,64)]:
		var fresh: Array[Rect2] = []
		for center in candidates:
			var box := Rect2(center-size*.5,size)
			if _pond_safe(box):
				fresh.append(box)
		# Pick the best clearing first, then omit candidates that crowd it.
		while not fresh.is_empty():
			var best := Rect2()
			var score := -INF
			var left: Array[Rect2] = []
			for box in fresh:
				var center := box.get_center()
				if not _pond_separate(box,planted_glades):
					continue
				left.append(box)
				var room := 155.0
				for p in _road:
					room = minf(room,center.distance_to(p))
				for p in _pads:
					room = minf(room,center.distance_to(p))
				for prop in _props:
					room = minf(room,center.distance_to(prop.get_center())-minf(prop.size.x,prop.size.y)*.30)
				var composition := room + float(posmod(roundi(center.x*5.0+center.y*11.0)+seed*7,41))*.16
				if composition > score:
					best = box
					score = composition
			if not best.has_area():
				break
			planted_glades.append(best)
			if _ornamental_ponds.size() < MAX_DECORATIVE_PONDS:
				_ornamental_ponds.append(best)
			else:
				_dry_glades.append(best)
			fresh = left


const BANK_WATERLINE := .865
const BANK_MIN_WET := .26
const BANK_MAX_WET := .62


func _plan_pond_stones() -> void:
	var seed := int(_level.trim_prefix("G"))
	for i in _ornamental_ponds.size():
		var pond := _ornamental_ponds[i]
		var variant: int = posmod(seed+3*i,StoneArt.MODELS.size())
		var flipped := posmod(seed+i,3)==0
		var samples := _bank_stone_samples(StoneArt.texture(variant),flipped)
		var scale_at := pond.size.x/154.0
		var dims: Vector2 = Vector2(45,27) * maxf(.80,scale_at) * (.92+float(variant)*.045)
		var first_angle := posmod(seed*7+i*5,12)
		var best := Rect2()
		var best_wet := 0.0
		var best_score := INF
		for turn in 12:
			var angle := float(posmod(first_angle+turn*5,12))*TAU/12.0
			for edge in [.91,.86,.95,.82,.99,.78,1.04,.74]:
				var center: Vector2 = pond.get_center()+Vector2.from_angle(angle)*pond.size*.50*float(edge)
				var box := Rect2(center-dims*.5,dims)
				if not _bank_stone_safe(box,pond):
					continue
				var wet := _bank_stone_wet_fraction(pond,box,samples)
				if wet < BANK_MIN_WET or wet > BANK_MAX_WET:
					continue
				# Prefer an uneven half-wet group, with a little variation in
				# which bank it lands on so both ponds do not mirror each other.
				var score := absf(wet - .45) + float(turn)*.009
				if score < best_score:
					best = box
					best_wet = wet
					best_score = score
		if best.has_area():
			_pond_stone_specs.append({"box":best,"variant":variant,"pond":pond,"flip":flipped,
				"wet_fraction":best_wet})


static func _bank_contour(pond: Rect2, point: Vector2) -> float:
	var uv := (point-pond.position)/pond.size
	return _pond_contour((uv-Vector2(.5,.5))*Vector2(256.0/113.0,146.0/59.0))


static func _bank_stone_samples(texture: Texture2D, flipped: bool) -> PackedVector2Array:
	var source := texture.get_image()
	var samples := PackedVector2Array()
	if source == null or source.is_empty():
		return samples
	var dims := source.get_size()
	for y in 12:
		for x in 18:
			var uv := Vector2((float(x)+.5)/18.0,(float(y)+.5)/12.0)
			var texel := Vector2i(uv*Vector2(dims))
			if source.get_pixelv(texel).a > .68:
				samples.append(Vector2(1.0-uv.x if flipped else uv.x,uv.y))
	return samples


static func _bank_stone_wet_fraction(pond: Rect2, box: Rect2, samples: PackedVector2Array) -> float:
	var wet := 0
	for uv in samples:
		wet += int(_bank_contour(pond,box.position+box.size*uv) < BANK_WATERLINE)
	return float(wet)/maxf(1.0,float(samples.size()))


static func _wet_stone_texture(tile: Texture2D, pond: Rect2, box: Rect2, flipped: bool) -> ImageTexture:
	var source := tile.get_image().duplicate() as Image
	if flipped:
		source.flip_x()
	source.resize(144,87,Image.INTERPOLATE_LANCZOS)
	var dims := source.get_size()
	var shallow_water := Color("#83aea2")
	for y in dims.y:
		for x in dims.x:
			var stone := source.get_pixel(x,y)
			if stone.a < .01:
				continue
			var uv := (Vector2(x,y)+Vector2.ONE*.5)/Vector2(dims)
			var edge := _bank_contour(pond,box.position+box.size*uv)
			var immerse := 1.0-smoothstep(BANK_WATERLINE-.039,BANK_WATERLINE+.012,edge)
			var rim := (1.0-smoothstep(.004,.013,absf(edge-BANK_WATERLINE+.006))) * smoothstep(.46,.91,stone.a)
			var a := stone.a
			stone = stone.lerp(shallow_water,.50*immerse)
			stone = stone.lerp(Color("#cbe5d5"),rim*.26)
			stone.a = a*lerpf(1.0,.80,immerse)
			source.set_pixel(x,y,stone)
	return ImageTexture.create_from_image(source)


static func _nearest_pond_contour(pond: Rect2, box: Rect2) -> float:
	# Work in exactly the same space as the original painted water.
	# Bound check also protects water belonging to a different pond.
	var distance := 10.0
	for y in 5:
		for x in 5:
			var uv := (box.position+box.size*Vector2(x,y)*.25-pond.position)/pond.size
			var p := (uv-Vector2(.5,.5))*Vector2(256.0/113.0,146.0/59.0)
			distance = minf(distance,_pond_contour(p))
	return distance


func _bank_stone_safe(box: Rect2, target: Rect2 = Rect2()) -> bool:
	if not BOARD.grow(-11.0).encloses(box):
		return false
	if _level == "G100" and box.position.x < 340.0:
		return false
	for p in _road:
		if box.grow(29.0).has_point(p):
			return false
	for p in _pads:
		if box.grow(29.0).has_point(p):
			return false
	for p in _goals:
		if box.grow(66.0).has_point(p):
			return false
	for wet in _ponds:
		if box.grow(50.0).has_point(wet):
			return false
	for other in _props:
		if box.grow(5.0).intersects(other):
			return false
	for glade in _dry_glades:
		if box.grow(5.0).intersects(glade):
			return false
	for pond in _ornamental_ponds:
		var minimum := .48 if pond == target else .945
		if _nearest_pond_contour(pond,box) < minimum:
			return false
	return true


func make_pond_stones() -> Array[Sprite2D]:
	var sprites: Array[Sprite2D] = []
	for spec in _pond_stone_specs:
		var box: Rect2 = spec.box
		var texture := _wet_stone_texture(StoneArt.texture(spec.variant),spec.pond,box,spec.flip)
		var sprite := Sprite2D.new()
		sprite.texture = texture
		sprite.position = box.get_center()
		sprite.scale = box.size/texture.get_size()
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		sprite.set_meta("alias","s74_summer_pond_stone_cluster_%d" % int(spec.variant+2))
		sprite.set_meta("summer_pond_stone_count",int(spec.variant+2))
		sprite.set_meta("summer_pond_stone_target",spec.pond)
		sprite.set_meta("summer_pond_stone_wet",spec.wet_fraction)
		sprites.append(sprite)
	return sprites


func _plan_dry_glade_accents() -> void:
	var level_seed := int(_level.trim_prefix("G"))
	for i in _dry_glades.size():
		var glade := _dry_glades[i]
		var center := glade.get_center()
		var key := level_seed + i * 7
		var face := -1.0 if key % 2 == 0 else 1.0
		var flower := center + Vector2(face * 14.0, -3.0 if key % 3 else 6.0)
		var flower_size := Vector2(33, 27) if key % 3 == 1 else Vector2(28, 24)
		_glade_accents.append({"alias": GROUND_MODULES[key % GROUND_MODULES.size()],
			"box": Rect2(flower - flower_size * .5, flower_size), "flip": key % 4 > 1})
		if key % 3 != 0:
			var pebble := center + Vector2(-face * 18.0, 8.0)
			var stone_size := Vector2(21, 16) if key % 2 else Vector2(17, 13)
			_glade_accents.append({"alias": "s74_summer_hero_smooth_stone",
				"box": Rect2(pebble - stone_size * .5, stone_size), "flip": key % 4 == 0})


func make_glade_accents(art: RefCounted) -> Array[Sprite2D]:
	# The gameplay scenery list owns these after creation, so the original
	# opaque-pixel click feedback and scene cleanup work as before.
	var sprites: Array[Sprite2D] = []
	for spec in _glade_accents:
		var texture: Texture2D = art.texture(spec.alias)
		if texture == null:
			continue
		var box: Rect2 = spec.box
		var sprite := Sprite2D.new()
		sprite.texture = texture
		sprite.position = box.get_center()
		var scale_fit := minf(box.size.x / texture.get_width(), box.size.y / texture.get_height())
		sprite.scale = Vector2.ONE * scale_fit
		sprite.flip_h = spec.flip
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		sprite.set_meta("alias", spec.alias)
		sprite.set_meta("summer_dry_glade_accent", true)
		sprites.append(sprite)
	return sprites


static func _pond_separate(box: Rect2, placed: Array[Rect2]) -> bool:
	# A second pond must read as a separate scene, not a row of duplicates.
	for earlier in placed:
		if box.grow(47.0).intersects(earlier) or box.get_center().distance_to(earlier.get_center()) < 255.0:
			return false
	return true


func _pond_safe(box: Rect2) -> bool:
	if not box.has_area() or not Rect2(14,64,925,466).encloses(box):
		return false
	for p in _road:
		if box.grow(29.0).has_point(p):
			return false
	for p in _pads:
		if box.grow(31.0).has_point(p):
			return false
	for p in _goals:
		if box.grow(71.0).has_point(p):
			return false
	for other in _props:
		if box.grow(7.0).intersects(other):
			return false
	for wet in _ponds:
		if box.grow(73.0).has_point(wet):
			return false
	# The authored G100 creek winds through the west bank. Its lit/masked
	# water texture doesn't include the whole shoreline, so reserve the
	# whole bank strip, including the mills and stones just off the water.
	if _level == "G100" and box.position.x < 340.0:
		return false
	return true


static func _pond_contour(p: Vector2) -> float:
	var theta := p.angle()
	return p.length() - 0.075 * sin(3.0*theta+0.2) - 0.047 * cos(5.0*theta+1.2) - 0.11*cos(theta-1.1)


static func _pond_value(x: int, y: int) -> float:
	return float(posmod(x*73+y*157+(x+y)*x*17+y*y*23,127))/126.0


static func _bake_ornamental_pond() -> Texture2D:
	# Small premixed watercolor-style board prop. Every tone and grain is
	# baked once; only the short glint strokes are animated at runtime.
	const WIDTH := 256
	const HEIGHT := 146
	var image := Image.create_empty(WIDTH,HEIGHT,false,Image.FORMAT_RGBA8)
	var moss := Color("#8d9b6a")
	var clay := Color("#c1bf91")
	var aqua := Color("#9bccbb")
	var deep := Color("#68a8a4")
	var fleck := Color("#e2e5ce")

	for y in range(HEIGHT):
		for x in range(WIDTH):
			var p := (Vector2(x,y)-Vector2(128,73))/Vector2(113,59)
			var contour := _pond_contour(p)
			var noise := _pond_value(x,y)
			var brush := sin(p.y*11.0+p.x*4.0)*0.024 + sin(p.x*8.0-p.y*5.0)*0.015
			var shell := clampf((contour-0.78)/0.26,0.0,1.0)
			var color := deep.lerp(aqua,smoothstep(.25,.90,contour) * .89).lerp(clay, smoothstep(.80,.94,contour))
			color = color.lerp(moss,smoothstep(.91,1.075,contour)*.89)
			color = color.lerp(fleck, maxf(0.0, 0.10 + brush + noise*.07 + p.x*.06))
			color = color.darkened(maxf(0.0,(.56-noise)*.115 + brush))
			color.a = (1.0-smoothstep(.985,1.115,contour)) * lerpf(.94,.76,shell)
			image.set_pixel(x,y,color)
	return ImageTexture.create_from_image(image)


func _draw_ornamental_pond(box: Rect2, t: float) -> void:
	if _pond_texture == null:
		return
	draw_texture_rect(_pond_texture,box,false)
	var home := box.position + box.size*Vector2(.54,.39)
	var wave_ink := Color("#e4f1dc")
	for i in range(3):
		var phase := 0.5+0.5*sin(t*1.15+float(i)*1.73)
		var p := home + Vector2(-box.size.x*.23+float(i)*box.size.x*.11,5.5*float(i))
		var k := box.size.x/154.0
		var width := (8.5+phase*6.0)*k
		draw_polyline(PackedVector2Array([p-Vector2(width,0),p-Vector2(width*.56,1.1),
			p+Vector2(width*.07,-1.7),p+Vector2(width*.62,-.8),p+Vector2(width,0.4)]),
			Color(wave_ink,0.20+phase*0.24),1.15,true)
	# Tiny pads, not the blue glow used by interactive battle spots.
	for i in range(2):
		var p := box.position + box.size*Vector2(.60+float(i)*.13,.63-float(i)*.075)
		p += Vector2(0.95*sin(t*.56+i),.55*cos(t*.67+i))
		var scale_factor := box.size.x/154.0
		var r := (6.1-float(i)*1.4)*scale_factor
		draw_set_transform(p,.49+float(i)*.66,Vector2(1.0,.57))
		var leaf := PackedVector2Array([Vector2.ZERO])
		for k in range(14):
			leaf.append(Vector2.from_angle(-2.44+float(k)*.39)*r)
		draw_colored_polygon(leaf,Color("#759b6a"))
		draw_line(Vector2.ZERO,Vector2(r*.62,-r*.24),Color("#c4d5a3"),.8,true)
		draw_set_transform(Vector2.ZERO)


func _safe_glade(p: Vector2) -> bool:
	if _level == "G100" and p.x < 312.0:
		return false
	for goal in _goals:
		if p.distance_squared_to(goal) < 75.0 * 75.0:
			return false
	for other in _shade:
		if p.distance_squared_to(other) < 80.0 * 80.0:
			return false
	return true


func _setup_lighting() -> void:
	if _shader == null:
		_shader = Shader.new()
		_shader.code = LIGHT_SHADER
	if _brush == null:
		var img := Image.create_empty(88, 88, false, Image.FORMAT_RGBA8)
		for y in range(88):
			for x in range(88):
				var v := Vector2(float(x) - 43.5, float(y) - 43.5) / 43.5
				var contour := v.length() + 0.037 * sin(v.angle() * 5.0) + 0.035 * sin(v.angle() * 8.0)
				img.set_pixel(x,y,Color(1,1,1,1.0 - smoothstep(0.11,0.93,contour)))
		_brush = ImageTexture.create_from_image(img)
	if _tree_shadow == null:
		_tree_shadow = _bake_tree_shadow()
	var bytes := PackedByteArray()
	bytes.resize(MASK_SIZE.x * MASK_SIZE.y)
	for p in _road:
		_stamp_guard(bytes,p,23.0,58.0)
	for p in _pads:
		_stamp_guard(bytes,p,23.0,43.0)
	for p in _goals:
		_stamp_guard(bytes,p,45.0,78.0)
	var map := Image.create_from_data(MASK_SIZE.x,MASK_SIZE.y,false,Image.FORMAT_L8,bytes)
	var mat := ShaderMaterial.new()
	mat.shader = _shader
	mat.set_shader_parameter("no_light",ImageTexture.create_from_image(map))
	material = mat
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR


static func _bake_tree_shadow() -> Texture2D:
	var img := Image.create_empty(108,64,false,Image.FORMAT_RGBA8)
	var blobs := [Vector4(0.30,0.54,0.24,0.27),Vector4(0.42,0.34,0.28,0.27),
		Vector4(0.59,0.36,0.25,0.29),Vector4(0.71,0.56,0.22,0.28),
		Vector4(0.50,0.66,0.31,0.26),Vector4(0.86,0.53,0.13,0.17)]
	for y in range(64):
		for x in range(108):
			var point := Vector2(float(x)/107.0,float(y)/63.0)
			var edge := 8.0
			for lobe: Vector4 in blobs:
				var d := (point - Vector2(lobe.x,lobe.y)) / Vector2(lobe.z,lobe.w)
				edge = minf(edge,d.length())
			img.set_pixel(x,y,Color(1.0,1.0,1.0,1.0 - smoothstep(0.82,1.10,edge)))
	return ImageTexture.create_from_image(img)


func _draw_tree_shadow(row: Vector3) -> void:
	var foot := Vector2(row.x,row.y)
	var stretch := row.z * 0.90 + 13.0
	var breadth := row.z * 0.37 + 9.0
	var tint := Color(0.22,0.42,0.32,0.42)
	# One clear sun angle, contact at the roots, irregular lower contrast at the far edge.
	_soft(foot+Vector2(2.0,0.5),Vector2(23.0,12.0),Color(0.23,0.34,0.23,0.46))
	draw_set_transform(foot,SUN_DIRECTION)
	draw_line(Vector2(-2,0),Vector2(stretch*0.37,0),Color(tint,0.34),4.0,true)
	draw_texture_rect(_tree_shadow,Rect2(Vector2(7.0,-breadth*0.51),Vector2(stretch,breadth)),false,tint)
	draw_set_transform(Vector2.ZERO)


static func _stamp_guard(bytes: PackedByteArray, at: Vector2, min_r: float, max_r: float) -> void:
	var cell := BOARD.size / Vector2(MASK_SIZE)
	var lo := Vector2i(((at - Vector2.ONE * max_r) / cell).floor()).clamp(Vector2i.ZERO,MASK_SIZE-Vector2i.ONE)
	var hi := Vector2i(((at + Vector2.ONE * max_r) / cell).ceil()).clamp(Vector2i.ZERO,MASK_SIZE-Vector2i.ONE)
	for y in range(lo.y,hi.y+1):
		for x in range(lo.x,hi.x+1):
			var p := (Vector2(x,y) + Vector2.ONE * 0.5) * cell
			var i := y * MASK_SIZE.x + x
			bytes[i] = maxi(bytes[i],roundi(255.0 * (1.0 - smoothstep(min_r,max_r,p.distance_to(at)))))


static func _plant_bounds(at: Vector2) -> Rect2:
	return Rect2(at + Vector2(-34,-37),Vector2(68,45))


func planted_bounds() -> Array[Rect2]:
	var bounds: Array[Rect2] = []
	for point in _plants:
		bounds.append(_plant_bounds(point))
	return bounds


func _can_plant(p: Vector2) -> bool:
	var box := _plant_bounds(p)
	for pond in _ornamental_ponds:
		if box.grow(7.0).intersects(pond):
			return false
	for bank in _pond_stone_specs:
		if box.grow(7.0).intersects(bank.box):
			return false
	for spec in _glade_accents:
		if box.grow(8.0).intersects(spec.box):
			return false
	if not BOARD.grow(-9.0).encloses(box):
		return false
	for other in _road:
		if box.grow(26.0).has_point(other):
			return false
	for other in _pads:
		if box.grow(20.0).has_point(other):
			return false
	for other in _goals:
		if box.grow(50.0).has_point(other):
			return false
	for other in _ponds:
		if box.grow(40.0).has_point(other):
			return false
	for prop in _props:
		if prop.grow(2.0).intersects(box):
			return false
	if _level == "G100" and is_instance_valid(_brook) and box.position.x < 307.0:
		for dy in [0.0,0.5,1.0]:
			for dx in [0.0,0.33,0.66,1.0]:
				if _brook.mask_covers(box.position + box.size * Vector2(dx,dy)):
					return false
	return true


func _plant_edges() -> void:
	# Spread clumps across available meadow pockets, not on composited props.
	var best_per_patch: Array[Vector2] = []
	var n := int(_level.trim_prefix("G"))
	for row in range(15):
		for col in range(26):
			var x := 45.0 + 34.0 * col + float(posmod(n + col*7 + row*11,15) - 7)
			var y := 54.0 + 32.0 * row + float(posmod(n + col*11 + row*7,13) - 6)
			var p := Vector2(x,y)
			if _can_plant(p):
				best_per_patch.append(p)
	while _plants.size() < 6 and not best_per_patch.is_empty():
		var best := -1
		var score := -1.0
		for i in best_per_patch.size():
			var p := best_per_patch[i]
			if not _spread(p,_plants,105.0):
				continue
			var room := 220.0
			for earlier in _plants:
				room = minf(room,p.distance_to(earlier))
			var interest := room + float(posmod(roundi(p.x * 19.0 + p.y * 7.0),83)) * 0.33
			if interest > score:
				best = i
				score = interest
		if best < 0:
			break
		_plants.append(best_per_patch[best])
		best_per_patch.remove_at(best)


static func _spread(p: Vector2, placed: Array[Vector2], gap: float) -> bool:
	for q in placed:
		if p.distance_squared_to(q) < gap * gap:
			return false
	return true


func _place_floating_leaves() -> void:
	if not is_instance_valid(_brook):
		return
	# Staggered y priority. Confirm the entire drift and ripple box stays wet.
	for mid_y in [62,193,350,484,100,258,452]:
		var found := false
		for y in range(mid_y-10,mid_y+12,3):
			for x in range(99,255,4):
				var p := Vector2(x,y)
				if _spread(p,_leaves,96.0) and _safe_leaf(p):
					_leaves.append(p)
					found = true
					break
			if found:
				break
		if _leaves.size() >= 3:
			break


func _safe_leaf(p: Vector2) -> bool:
	var area := Rect2(p-Vector2(17,12),Vector2(34,26))
	for prop in _props:
		if prop.intersects(area):
			return false
	for dy in [-10.0,0.0,10.0]:
		for dx in [-16.0,0.0,16.0]:
			if not _brook.mask_covers(p + Vector2(dx,dy)):
				return false
	return true


func advance(dt: float, awake: bool, reduced: bool, dense: bool) -> void:
	if _reduced != reduced or _dense != dense:
		_reduced = reduced
		_dense = dense
		queue_redraw()
	if not awake or reduced:
		return
	var step := clampf(dt,0.0,0.12)
	_time += step
	_tick -= step
	if _tick <= 0.0:
		_tick = FRAME
		queue_redraw()


static func gust(p: Vector2, t: float) -> float:
	# The strong part of the gust passes one clump and then the next.
	var sweep := sin(t * 1.63 - p.x * 0.010 - p.y * 0.003)
	return 0.95 * sin(t * 1.18 - p.x * 0.009) + 7.0 * pow(maxf(sweep,0.0),2.2)


func _draw() -> void:
	if not _summer_region:
		return
	var t := 0.0 if _reduced else _time
	if _shade_pass:
		for index in _ornamental_ponds.size():
			_draw_ornamental_pond(_ornamental_ponds[index],t+float(index)*1.97)
		for i in _sun.size():
			_soft(_sun[i],Vector2(274.0 + 18.0*i,191.0),Color(SUN,0.39))
		if _tree_shadow != null:
			for tree in _tree_feet:
				_draw_tree_shadow(tree)
		for i in _shade.size():
			var p := _shade[i]
			for k in range(5 if _dense else 7):
				var bend := float(k*k + i*13)
				var local := Vector2(float(posmod(k * 31 + i*17,106))-47.0, float(posmod(k*19+i*9,53))-24.0)
				var motion := Vector2(3.9 * sin(t*0.96+bend),2.2 * cos(t*0.82+bend))
				var alpha := 0.28 + 0.12 * sin(t * 1.7 + bend)
				# Flecks follow the direction of the projected canopy.
				var fleck := p + Vector2(32.0+local.x*0.46,6.8+local.y*0.50) + motion
				_soft(fleck,Vector2(16+ (k%3)*11,8+(k%3)*6),Color(FLECK,alpha))
		for i in _leaves.size():
			_draw_float(_leaves[i],i,t)
	else:
		for i in _plants.size():
			_draw_clump(_plants[i],i,t)


func _soft(center: Vector2, extent: Vector2, tint: Color) -> void:
	draw_texture_rect(_brush,Rect2(center-extent*0.5,extent),false,tint)


func _draw_clump(p: Vector2, index: int, t: float) -> void:
	var wind := 0.0 if _reduced else gust(p,t)
	draw_set_transform(p+Vector2(0,1),0,Vector2(1.0,0.26))
	draw_circle(Vector2.ZERO,15.0,Color(0.22,0.40,0.22,0.17),true,-1,true)
	draw_set_transform(Vector2.ZERO)
	for i in range(6):
		var base := p + Vector2(float(i)*4.3-10.9,float(posmod(i*7+index,6))*0.62-1.0)
		var height := 13.0 + float(posmod(i*11+index*5,21))
		var bend := (float(i)-2.48)*4.15 + wind*(0.55+height*0.025)
		var end := base + Vector2(bend,-height)
		var width := 2.9 + float(posmod(i+index,4))*0.58
		var knot := base.lerp(end,0.56) + Vector2(-1.3,1.2)
		var grass: Color = GRASS_COLORS[posmod(i+index*3,GRASS_COLORS.size())]
		var poly := PackedVector2Array([base-Vector2(0.85,0),base.lerp(knot,0.41)-Vector2(width*0.62,0),
			knot-Vector2(width,0),knot.lerp(end,0.70)-Vector2(width*0.49,0),end,
			knot.lerp(end,0.70)+Vector2(width*0.53,0),knot+Vector2(width*0.90,1),
			base.lerp(knot,0.41)+Vector2(width*0.65,0),base+Vector2(1.2,0)])
		draw_colored_polygon(poly,grass)
		draw_polyline(poly,Color(LEAF_RIM,0.75),0.85,true)
		draw_polyline(PackedVector2Array([base.lerp(knot,0.36),knot,knot.lerp(end,0.67)]),
			Color("#c8ce86a8"),0.7,true)
	var bloom_count := 2 if index % 3 == 1 else 3
	for i in range(mini(1, bloom_count) if _dense else bloom_count):
		var side := float(i) - float(bloom_count - 1) * 0.5
		var root := p + Vector2(6.0 * side,1.0)
		var head := root + Vector2(side * (9.5 + float(index%2)*2.0) + wind * 0.77,
			-19.0 - float(posmod(index*3+i*7,11)))
		var bend := root.lerp(head,0.57) + Vector2(-1.1,0)
		draw_polyline(PackedVector2Array([root,bend,head]),LEAF_RIM,1.1,true)
		draw_colored_polygon(PackedVector2Array([bend,bend+Vector2(-4.0,-4.4),bend+Vector2(-5.0,-1.2)]),LEAF_BASE)
		var tint: Color = PETALS[(index+i)%PETALS.size()]
		if flower_sequence_painter.is_valid():
			flower_sequence_painter.call(self,head,side*0.24,tint,true);continue
		for k in range(5):
			var angle := float(k)*TAU/5.0 + side*0.24
			draw_circle(head+Vector2.from_angle(angle)*2.65,2.0,tint,true,-1,true)
		draw_circle(head,2.15,Color("#c18b49"),true,-1,true)
		draw_circle(head+Vector2(-0.6,-0.45),0.78,Color("#ffe195"),true,-1,true)


func _draw_float(base: Vector2,index: int,t: float) -> void:
	var p := base + Vector2(2.6*sin(t*0.69+index*1.23),2.4*cos(t*0.78+index))
	var phase := fposmod(t + float(index)*1.55,5.1)
	if not _reduced and phase < 1.75:
		var a := phase / 1.75
		draw_set_transform(p+Vector2(1.0,0.8),0.0,Vector2(1.0,0.56))
		draw_arc(Vector2.ZERO,5.0 + 10.0*a,0.18,5.37,22,Color(0.82,0.96,0.84,sin(a*PI)*0.37),1.2,true)
		draw_set_transform(Vector2.ZERO)
	var rot := 0.32*sin(t*0.94+index*0.63) + float(index - 1) * 0.45
	draw_set_transform(p+Vector2(1.4,1.0),rot,Vector2(1.0,0.65))
	draw_circle(Vector2.ZERO,6.1,Color(0.19,0.37,0.30,0.29),true,-1,true)
	draw_set_transform(p,rot,Vector2(1.0,0.65))
	var leaf := PackedVector2Array([Vector2.ZERO])
	for i in range(15):
		var angle := -2.54 + float(i)/14.0*5.24
		leaf.append(Vector2.from_angle(angle)*6.3)
	draw_colored_polygon(leaf,Color("#779c53"))
	leaf.append(Vector2.ZERO)
	draw_polyline(leaf,Color("#4b7650"),0.95,true)
	draw_line(Vector2.ZERO,Vector2(4.55,-0.55),Color("#cade86"),0.85,true)
	draw_set_transform(Vector2.ZERO)


func debug_snapshot() -> Dictionary:
	return {"map":_level,"plants":_plants.duplicate(),"shade":_shade.size(),"sun":_sun.size(),
		"floaters":_leaves.duplicate(),"ornamental_ponds":_ornamental_ponds.duplicate(),"dry_glades":_dry_glades.duplicate(),"phase":_time,"reduced":_reduced,"tree_shadows":_tree_feet.size()}
