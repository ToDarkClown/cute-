extends RefCounted
## Sprite-based accessories. All motion uses the rig's 128-unit local space.
## Advance once in sync, never in draw (front and back can redraw separately).
const Art = preload("res://scripts/garden_guard/m18_abstract_skins.gd")
const Shop = preload("res://scripts/garden_guard/m18_fun_shop.gd")
const SLOTS := ["companion_fx", "wing_fx", "overhead_fx", "backdrop_fx"]
const SIZES := {
	"heli": 44, "brick": 38, "fly": 24, "slipper": 32, "camera": 37,
	"brain": 32, "sausage": 36, "toilet": 37, "egg": 29, "scallion": 46,
	"guard": 41, "copy": 36, "gold": 152, "bags": 144, "roast": 142,
	"tube": 146, "champion": 84, "certified": 90, "typing": 86, "power": 82,
	"carpet": 104, "chair": 88, "stool": 67, "sushi": 96,
}
var styles := {}
var textures := {}
var time := 0.0
var flight := Vector2.ZERO
var tilt := 0.0
var size := 1.0
var front := false
var attack := 0.0
var hurt := 0.0
var walk := 0.0
var rest := 0.0
var held := 0.0
var echo := 0.0
var lag := Vector2.ZERO
var _last_position := Vector2.ZERO
var _tracking := false
var _clip := ""
var _delay := 0.0
var _echo_kind := 0.0
var compact := false
var quiet := false
var flip := 1.0
var beat := 0.0
var _previous_frame := -1
var _open_body := false
var _stick_dog := false
var _short_dog := false
var _open_face := false
var _stick_cat := false
var _liquid_cat := false
var _flight_dir := Vector2.ZERO
var _flight_valid := false
var _last_facing := 1.0
var _hit_guard := 0.0
var _typing_blank: Texture2D
static var _typing_blanks := {}

# Remove only the painted ellipsis on a derived texture. Sample the same glass
# column immediately above/below the three dots; a flat painted disc leaves a
# fringe against this translucent, graded background. The source PNG stays intact.
static func _blank_typing(tex: Texture2D) -> Texture2D:
	if _typing_blanks.has(tex):
		return _typing_blanks[tex]
	var img := tex.get_image()
	if img == null or img.get_size() != Vector2i(256,256):
		return null
	for x in range(201,234):
		var a := img.get_pixel(x,118)
		var b := img.get_pixel(x,134)
		for y in range(119,134):
			img.set_pixel(x,y,a.lerp(b,(y-118)/16.0))
	var clean := ImageTexture.create_from_image(img)
	_typing_blanks[tex] = clean
	return clean


func configure(outfit: Dictionary) -> void:
	styles.clear()
	textures.clear()
	var skin := String(outfit.get("skin", ""))
	_stick_dog = skin == "m18_skin_corgi_stickdog"
	_open_face = skin in ["m18_skin_fog_neon", "m18_skin_mushroom_neon"]
	_stick_cat = skin == "m18_skin_cat_neon"
	_liquid_cat = skin == "m18_skin_cat_liquid"
	_flight_valid = false
	_hit_guard = 0.0
	_previous_frame = -1
	_typing_blank = null
	_open_body = skin.ends_with("_neon") or skin in [
		"m18_skin_corgi_stickdog", "m18_skin_chicken_stick", "m18_skin_longneck_laser",
	]
	for slot in SLOTS:
		var id := String(outfit.get(slot, ""))
		if id.is_empty():
			continue
		var spec := Shop.item_spec(id)
		var style := String(spec.get("fx_style", ""))
		if style not in SIZES or spec.get("slot") != slot:
			continue
		var tex := Art.item_icon(id)
		if tex != null:
			styles[slot] = style
			textures[style] = tex
			if style == "typing":
				_typing_blank = _blank_typing(tex)
	_tracking = false
	_clip = ""
	_delay = 0.0
	attack = 0.0
	hurt = 0.0
	echo = 0.0
	lag = Vector2.ZERO


# Forwarded only after real damage; it must not interrupt the body clip.
func trigger_hit() -> void:
	if styles.is_empty():
		return
	hurt = 1.0
	_delay = 0.19
	_echo_kind = -1.0
	_hit_guard = 0.12


func sync(body: AnimatedSprite2D, dt: float, t: float, facing: float, small: bool, reduced: bool, units: float) -> void:
	if styles.is_empty():
		return
	time = t
	flip = facing
	compact = small
	quiet = reduced
	_short_dog = false
	var clip := String(body.animation)
	var move := clip in ["walk", "walk_no_ball", "move", "retreat"]
	var sleeping := clip.begins_with("sleep") or clip == "drowsy"
	var action := clip in ["attack", "skill", "support_cast", "heal", "brace", "celebrate", "play", "pet_start", "eat", "m12_bite", "m12_paw", "m12_bump", "m16_strike"]
	var hit := clip in ["hurt", "m12_hurt", "interrupt", "support_interrupt", "land"]
	var position := body.global_position
	if not _tracking:
		_last_position = position
		rest = float(sleeping)
		walk = float(move)
		held = float(clip == "held")
		_tracking = true
	if dt > 0.0:
		var distance := (position - _last_position) / maxf(0.01, units * body.global_scale.abs().x)
		_last_position = position
		lag = (lag - distance).limit_length(18.0) * exp(-dt * 7.5) if distance.length() < 70.0 else Vector2.ZERO
		walk = move_toward(walk, float(move), dt * 5.0)
		rest = move_toward(rest, float(sleeping), dt * 2.2)
		held = move_toward(held, float(clip == "held"), dt * 5.0)
		_hit_guard = maxf(0.0, _hit_guard - dt)
		attack = move_toward(attack, 0.0, dt * 1.9)
		hurt = move_toward(hurt, 0.0, dt * 2.8)
		echo = move_toward(echo, 0.0, dt * 2.4)
		if _delay > 0.0:
			_delay -= dt
			if _delay <= 0.0:
				echo = _echo_kind
	if clip != _clip or body.frame < _previous_frame:
		if action or hit:
			if hit:
				if _hit_guard <= 0.0:
					trigger_hit()
			else:
				attack = 1.0
				# A simultaneous cast may not swallow the delayed damage echo.
				if _delay <= 0.0 or _echo_kind > 0.0:
					_delay = 0.19
					_echo_kind = 1.0
		_clip = clip
	_previous_frame = body.frame
	beat = sin(PI * attack) if not quiet else 0.0
	if styles.has("companion_fx"):
		var prev := flight
		_flight(styles.companion_fx)
		if dt > 0.0:
			var delta_pos := flight - prev
			if _flight_valid and is_equal_approx(_last_facing, flip) and delta_pos.length_squared() < 45.0*45.0:
				_flight_dir = delta_pos.normalized() if delta_pos.length_squared() > 0.006 else Vector2.ZERO
			else:
				_flight_dir = Vector2.ZERO
			_flight_valid = true
			_last_facing = flip


func _flight(style: String) -> void:
	var t := 0.0 if quiet else time
	var p := fposmod(t, 3.6) / 3.6
	var pulse := sin(t * 3.0)
	var lift := sin(t * 5.0)
	var strike := maxf(beat, sin(PI * smoothstep(0.35, 0.67, p)))
	var hit := sin(hurt * PI)
	tilt = 0.0
	size = 1.0
	front = false
	match style:
		"heli":
			flight = Vector2(-55 + 9 * sin(t * 1.45) + 15 * beat, -41 + pulse * 3 - 6 * beat)
			tilt = 0.22 * walk + 0.14 * beat + 0.04 * lift
		"brick":
			# Lift in short frantic bursts, sink under the load between them.
			var drop := fposmod(t, 2.1) / 2.1
			var fall := smoothstep(0.0, 0.64, drop) - smoothstep(0.64, 1.0, drop)
			flight = Vector2(-64 + 3 * pulse, -38 + 46 * fall + sin(t * 26) * fall * 2 - 9 * beat)
			tilt = -0.14 + 0.16 * sin(t * 6) + 0.4 * hit
		"fly":
			# Perches trace the outside of the silhouette; while crossing above the
			# animal, the original opaque body naturally masks the insect.
			var perches := [Vector2(-59,-43), Vector2(-70,-14), Vector2(-32,-60), Vector2(-12,-66), Vector2(-61,-30), Vector2(-33,-60)]
			var step := fposmod(t * 1.45, 6.0)
			var k := int(step)
			flight = perches[k].lerp(perches[(k + 1) % 6], smoothstep(0.66, 1.0, step - k))
			flight.y += 1.2 * sin(t * 36) - hit * 12
			tilt = sin(t * 22) * 0.12
			front = flight.x < -54.0
		"slipper":
			flight = Vector2(-56 + 122 * strike, -16 - 35 * sin(PI * strike) + pulse * 3)
			tilt = strike * TAU - 0.36 * (1.0 - strike)
			front = strike > 0.78
		"camera":
			flight = Vector2(-61 + 13 * beat, -18 + sin(t * 1.65) * 22 - 12 * beat)
			tilt = flight.angle_to(Vector2.LEFT) * 0.65
			size += 0.2 * beat
		"brain":
			flight = Vector2(67 + 4 * pulse, -24 + 10 * sin(t * 1.8) - 15 * beat)
			size += 0.1 * pow(maxf(0.0, lift), 4) + 0.2 * beat
			tilt = 0.16 * pulse
		"sausage":
			var thrust := maxf(beat, smoothstep(0.18, 0.35, p) - smoothstep(0.46, 0.94, p))
			flight = Vector2(54 + 20 * thrust, 15 - 69 * thrust + lift * 3)
			tilt = -0.53 + (1.0 - thrust) * 0.26 * pulse
			size = 0.85 + thrust * 0.27
			front = true
		"toilet":
			flight = Vector2(-53 + pulse * 4, -20 + 15 * cos(t * 1.5) - 13 * beat)
			tilt = 0.09 * sin(t * 1.5)
		"egg":
			var orbit := t * 1.9
			flight = Vector2(58 * cos(orbit), 15 + 19 * sin(orbit))
			front = sin(orbit) > 0.0
			tilt = t * 2.6
			size = 0.95 + 0.24 * sin(orbit)
		"scallion":
			flight = Vector2(74 + 6 * strike, -12 + 38 * strike + pulse * 4)
			tilt = -0.38 - strike * 1.98
			front = strike > 0.5
		"guard":
			flight = Vector2(63 + 6 * sin(t * 2.0) + 7 * hit, 7 + 5 * lift - 22 * hit - 9 * walk)
			tilt = -0.24 * hit + walk * 0.1
			size += 0.28 * hit
			front = true
		"copy":
			var mimic := sin(echo * PI)
			flight = Vector2((-71.0 + 6.0*mimic if _stick_dog or _stick_cat or _liquid_cat else -55.0 + 13.0*mimic), 31 - absf(sin(t * 9)) * (2 + 10 * walk) - 19 * maxf(mimic, 0.0) - held * 28)
			tilt = -0.42 * mimic - 0.2 * held * lift
			size += 0.2 * minf(mimic, 0.0)
			front = true
	if quiet:
		flight = Vector2(-58, -25)
		front = false
		tilt = 0.0
		size = 0.94
	else:
		flight += lag * Vector2(flip, 1) * (0.95 if style == "copy" else 0.47)
	if styles.has("wing_fx") and style not in ["fly", "egg", "slipper"]:
		front = true
	var landed_x := -72.0 if _stick_dog or _stick_cat or _liquid_cat else -66.0
	flight = flight.lerp(Vector2(landed_x, 47 - 0.38 * float(SIZES[style])), rest)
	tilt = lerp_angle(tilt, 0.0, rest)
	if compact:
		flight *= 0.86
		size *= 0.74

# Continuous UV grid, shared by every wearer. Root vertices stay fixed. No
# duplicate cutouts, per-frame texture uploads or splits down the middle.
static var _meshes := {}

static func _flex(style: String, phase: float) -> ArrayMesh:
	var step := clampi(roundi(phase * 8), -8, 8)
	var key := style + str(step)
	if _meshes.has(key):
		return _meshes[key]
	var verts := PackedVector2Array()
	var uv := PackedVector2Array()
	var indices := PackedInt32Array()
	var amount := float(step) / 8.0
	# Gold/tube/roast depend only on x and translate each column rigidly:
	# 12x1 is the exact same piecewise affine map as 12x12 (incl UVs).
	# Chair is its horizontal analogue. Preserve the full 2D lattice for
	# bags/sushi/flapping props, whose deformation genuinely depends on x and y.
	var nx := 1 if style == "chair" else 12
	var ny := 1 if style in ["gold", "tube", "roast"] else 12
	for j in ny + 1:
		for i in nx + 1:
			var point := Vector2(float(i)/nx, float(j)/ny)
			uv.append(point)
			var v := point - Vector2(0.5, 0.5)
			var edge := absf(v.x) * 2.0
			var lift := amount * smoothstep(0.12, 1.0, edge)
			match style:
				"brick", "camera", "brain", "toilet":
					lift *= smoothstep(0.42, 0.95, edge) * (1 - smoothstep(0.4, 0.68, point.y))
					v.y -= lift * 0.17
					v.x *= 1.0 - 0.13 * absf(lift)
				"bags":
					v.x *= 1.0 + 0.13 * lift
					v.y *= 1.0 + 0.16 * lift
					v.y -= 0.07 * lift + 0.032 * sin(point.x * TAU * 3.0) * amount
				"roast":
					v.y -= lift * (0.2 if v.x < 0 else -0.18)
					v.x *= 1.0 - 0.13 * absf(lift)
				"gold", "tube":
					v.y -= lift * (0.12 if style == "gold" else 0.21)
					v.x *= 1.0 - 0.14 * absf(lift)
				"sushi":
					# Rotate the decorated rim in its tilted ellipse; keep the belt fixed.
					var q := (point - Vector2(0.5, 0.47)) * Vector2(1, 1.84)
					var a := amount * 0.48 * (1.0 - smoothstep(0.36, 0.54, q.length()))
					v += (q.rotated(a) - q) / Vector2(1, 1.84)
				"chair":
					v.x += amount * 0.09 * (1.0 - smoothstep(0.34, 0.85, point.y))
			verts.append(v)
			if i < nx and j < ny:
				var k := j * (nx + 1) + i
				indices.append_array(PackedInt32Array([k, k+1, k+nx+1, k+1, k+nx+2, k+nx+1]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_meshes[key] = mesh
	return mesh


func _paint(c: CanvasItem, style: String, at: Vector2, angle: float, scale: Vector2, flex := 0.0, tint := Color.WHITE) -> void:
	var side := float(SIZES[style])
	c.draw_set_transform(at, angle, scale)
	if absf(flex) > 0.06:
		c.draw_mesh(_flex(style, flex), textures[style], Transform2D.IDENTITY.scaled(Vector2.ONE * side), tint)
	else:
		var tex: Texture2D = _typing_blank if style == "typing" and not quiet and _typing_blank != null else textures[style]
		c.draw_texture_rect(tex, Rect2(-side/2, -side/2, side, side), false, tint)
	c.draw_set_transform(Vector2.ZERO)


# One shared soft sprite instead of tessellating and submitting three
# antialiased circles for each glint on each actor on each draw.
static var _glows := {}
static func _glow(c: CanvasItem, at: Vector2, r: float, col: Color) -> void:
	if r <= 0.015:
		return
	var key := col.to_rgba32()
	if not _glows.has(key):
		var img := Image.create_empty(48,48,false,Image.FORMAT_RGBA8)
		for y in 48:
			for x in 48:
				var d := (Vector2(x+0.5,y+0.5)-Vector2(24,24)).length()/23.5
				var v := col.lerp(Color.WHITE, 1.0-smoothstep(0.14,0.31,d))
				v.a = col.a * (1.0-smoothstep(0.28,1.0,d)) * (1.0-0.60*smoothstep(0.35,0.62,d))
				img.set_pixel(x,y,v)
		_glows[key] = ImageTexture.create_from_image(img)
	var extent := Vector2.ONE * r * 2.2
	c.draw_texture_rect(_glows[key],Rect2(at-extent,extent*2.0),false)


func draw_flight(c: CanvasItem, front_pass: bool) -> void:
	if front != front_pass or not styles.has("companion_fx"):
		return
	var style: String = styles.companion_fx
	var t := time
	var flap := 0.0
	var active := not quiet and rest < 0.85
	var scale := Vector2.ONE * size
	if style == "copy":
		scale.x *= -1.0
	if active:
		match style:
			"brick":
				flap = sin(t * 27) * (0.25 + smoothstep(0.27, 0.66, fposmod(t, 2.1) / 2.1) * 0.75)
			"camera", "brain", "toilet":
				flap = sin(t * (5.0 if style == "toilet" else 11.0))
			"heli":
				var lamp := flight + Vector2(9, 12).rotated(tilt) * size
				var aim := Vector2(18 + 12 * sin(t * 2.0) + 23 * beat, 43) * size
				c.draw_colored_polygon(PackedVector2Array([lamp, lamp + aim - Vector2(10,0), lamp + aim + Vector2(10,0)]), Color(1,0.87,0.45,0.13 + beat * 0.16))
			"guard", "sausage":
				# The exhaust cone already exists in the PNG: illuminate its
				# painted root instead of drawing another rod at a guessed angle.
				var sockets := [Vector2(93,164),Vector2(164,164)] if style == "guard" else [Vector2(92,150)]
				for socket: Vector2 in sockets:
					var nozzle := (socket/256.0-Vector2(0.5,0.5))*float(SIZES[style])
					var a := flight + nozzle.rotated(tilt)*size
					_glow(c,a,size*(2.2+0.55*sin(t*29.0)),Color("ffb04b"))
			"slipper", "scallion":
				var trail := Color("86daff") if style == "slipper" else Color("97ffc5")
				for k in 3:
					var f := fposmod(t * 2.6 + k / 3.0, 1.0)
					if _flight_dir != Vector2.ZERO:
						var loc := flight - _flight_dir * ((13.0+16.0*f)*size)
						loc += _flight_dir.orthogonal()*2.2*sin(t*4.0-f*2.0)*size
						c.draw_line(loc,loc-_flight_dir*6.0*size,Color(trail,0.62*(1-f)),1.6*size,true)
			"fly":
				scale.y *= 1.0 + 0.075 * sin(t * 39)
	_paint(c, style, flight, tilt, scale, flap)
	if not active:
		return
	c.draw_set_transform(flight, tilt, Vector2.ONE * size)
	match style:
		"heli":
			var blade := Vector2(19*cos(t*30), 2.6*sin(t*30))
			c.draw_line(Vector2(0,-15)-blade, Vector2(0,-15)+blade, Color("e4edff99"), 1.1, true)
			_glow(c, Vector2(9,12), 1.6, Color("ffd678"))
		"camera":
			if fposmod(t, 1.1) < 0.6:
				_glow(c, Vector2(-8,3), 1.35, Color.RED)
			if beat > 0.82:
				_glow(c, Vector2(6,3), 3.0 * beat, Color("b0f6ff"))
		"toilet":
			for i in 3:
				var f := fposmod(t * 0.74 + i / 3.0, 1.0)
				c.draw_circle(Vector2(5*sin(t*4+i*2), 5-23*f), 1.2+1.3*f, Color(0.7,0.95,1,1-f), false, 0.9, true)
		"fly":
			for side in [-1,1]:
				c.draw_line(Vector2(6,2), Vector2(8+side*1.5*sin(t*27),6), Color("3d556b"), 1.25, true)
	c.draw_set_transform(Vector2.ZERO)


func draw_wings(c: CanvasItem) -> void:
	if not styles.has("wing_fx"):
		return
	var style: String = styles.wing_fx
	var t := time
	var factor := 0.77 if compact else 1.0
	var scale := Vector2(1.0 - rest * 0.27, 0.72 - rest * 0.34) * factor
	var at := Vector2(0, -8 + 30 * rest + (0.0 if quiet else 2 * sin(t*3)))
	# A transparent line drawing can't occlude its own wings. Keep the
	# feather tips below the face while the root stays at shoulder height.
	if _open_body:
		at += Vector2(-7, 18 - 12 * rest)
		scale.y *= 0.69
	var pitch := 0.0
	if _stick_dog:
		# The head sits well ahead of the shoulders. Bank the far wing
		# under the jaw instead of cutting through the neon eye rings.
		at += Vector2(-5, 8)
		pitch = 0.32
		if _short_dog:
			at = Vector2(-19,21)
			scale *= Vector2(.61,.64)
			pitch = .48
	if _open_face:
		at.y += 13. * (1. - rest)
		scale.y *= .75
	if _stick_cat:
		# Fold against the back, leaving both the face and floor clear.
		at = Vector2(-21, 17 + 11*rest)
		scale *= Vector2(.56, .74)
		pitch = .30
	if _liquid_cat:
		# The flattened cat's back is far below a standing actor's shoulders.
		at += Vector2(-9, 28 - 16*rest)
		scale *= Vector2(0.86,0.62)
		pitch = 0.14
	var freq := float({"gold":3.2, "bags":6.0, "roast":9.5, "tube":7.2}[style])
	var flap := clampf(sin(t * freq) * (0.72 + 0.28 * walk) + beat, -1, 1) * (1 - rest)
	if quiet:
		flap = 0.0
	var tint := Color(1, 1, 1, 0.68 if compact else 0.94)
	if _open_body:
		tint.a *= .47 if _open_face or _short_dog else .72
	if style == "tube" and not quiet:
		tint.a *= 0.85 + 0.15 * sin(t*6)
	_paint(c, style, at, pitch, scale, flap, tint)
	if quiet or compact or rest > 0.5:
		return
	if style == "gold":
		for side in [-1,1]:
			var p := fposmod(t * 0.62, 1.0)
			var glint := Vector2(side*(31+32*p), (-10-19*p-8*flap)*scale.y/0.72)
			_glow(c, at + Vector2(glint.x*scale.x,glint.y).rotated(pitch), 1.7*sin(p*PI), Color("ffcd63"))
	elif style == "roast":
		var f := fposmod(t, 1.0)
		var drop := Vector2((57 if int(t)%2 else -57)*scale.x, 17*scale.y/0.72).rotated(pitch)
		c.draw_circle(at + drop + Vector2.DOWN * 30*f*f, 1.7*(1-f), Color("ffb334"), true, -1, true)

func draw_title(c: CanvasItem, shoulder_badge := false) -> void:
	if not styles.has("overhead_fx"):
		return
	var style: String = styles.overhead_fx
	var t := time
	var sc := 0.78 if compact else 1.0
	var at := Vector2(0, -73 + (0.0 if quiet else sin(t * 2.5)*2.0) + 14*rest)
	if shoulder_badge:
		at = Vector2(-31,-35)
		sc *= 0.82
	var stretch := Vector2(flip, 0.74) * sc
	var angle := 0.0
	var p := fposmod(t, 3.0)
	if not quiet:
		match style:
			"champion":
				at.y -= 4 * beat
				angle = sin(t*3)*0.04
			"certified":
				var stamp := sin(minf(1,p*2.5)*PI)
				stretch *= 1.0 + 0.13 * stamp
				angle = stamp * -0.12
			"power":
				at += Vector2(sin(t * 48), cos(t * 40)) * 2.5 * beat
				stretch *= 1.0 + 0.1 * beat
	var title_tint := Color(1,1,1,0.62) if shoulder_badge else Color.WHITE
	_paint(c, style, at, angle, stretch, 0.0, title_tint)
	if quiet:
		return
	c.draw_set_transform(at, angle, stretch)
	match style:
		"typing":
			for i in 3:
				if _typing_blank == null:
					break
				var x := 26.37 + i * 3.36
				var jump := maxf(0,sin(t*6 - i*1.1))
				c.draw_circle(Vector2(x,-0.5-2.4*jump),0.98,Color(0.16,0.16,0.21,title_tint.a),true,-1,true)
		"champion":
			_glow(c, Vector2(0,-12), 1.7+sin(5*t), Color("ff5438"))
			for side in [-1,1]:
				_glow(c, Vector2(29*side,-13), 1.4+side*sin(t*5), Color("ffd868"))
		"certified":
			if p < 1.2:
				c.draw_circle(Vector2(0,0), 5 + 13*p, Color(0.4,1,0.72,0.68*(1-p/1.2)), false, 1.4, true)
		"power":
			for side in [-1,1]:
				var x := int(side)*32
				var y := sin(12*t)*5
				var bolt := PackedVector2Array([Vector2(x,-12),Vector2(x+side*5,y-3),Vector2(x,y),Vector2(x+side*6,12)])
				c.draw_polyline(bolt, Color(0.93,0.78,1,0.5+0.4*sin(9*t)), 1.2, true)
	c.draw_set_transform(Vector2.ZERO)


func draw_base(c: CanvasItem) -> void:
	if not styles.has("backdrop_fx"):
		return
	var style: String = styles.backdrop_fx
	var t := time
	var scale := Vector2.ONE
	var angle := 0.0
	var at := Vector2(0, 46)
	var flex := 0.0
	var recoil := 0.0 if quiet else sin(PI*hurt)
	match style:
		"carpet":
			scale.y = 0.46 if quiet else 0.46 + 0.14*walk + 0.05*sin(t*2.0)
		"chair":
			flex = 0.0 if quiet else sin(t*2.3)
			angle = -0.14 * recoil
			at.y = 28
		"stool":
			var load := 0.0 if quiet else absf(sin(t*7)) * (0.035 + 0.15 * walk) + 0.2 * recoil
			scale = Vector2(1 + load*0.4, 0.59 - load)
			at.y += 10 - load * 19
			angle = load * sin(t*22) * 0.42
			if _stick_dog or _stick_cat or _liquid_cat:
				scale.x *= 1.52 if _stick_cat else 1.33
				at.x -= 5.0 if _stick_cat else 2.0
				at.y -= 4.0
		"sushi":
			flex = 0.0 if quiet else sin(t*2.5)
			scale.y = 0.66
			at.y += 6
	if compact:
		scale *= 0.8
	var alpha := 0.6 if compact else 0.97
	if style == "chair" and _open_body:
		alpha *= 0.63
	_paint(c, style, at, angle, scale, flex, Color(1,1,1,alpha))
	if quiet:
		return
	c.draw_set_transform(at, angle, scale)
	if style == "carpet":
		for side in [-1,1]:
			for k in 2:
				var cap := Vector2(side*(20.3 if k==0 else 36.15),-35.8 if k==0 else -19.5)
				_glow(c,cap,1.7+0.55*sin(t*6+k*PI),Color("ffce60"))
	if style == "sushi":
		for hub: Vector2 in [Vector2(65,200),Vector2(204,188)]:
			var axle := (hub-Vector2(128,128))*(96.0/256.0)
			var arm := Vector2.from_angle(t*5) * 2.8
			c.draw_line(axle-arm, axle+arm, Color("ffd372"), 1.2, true)
		# Perspective: the forward belt descends toward the near (left) wheel.
		for i in 5:
			var f := fposmod(i/5.0+t*0.42,1.0)
			var p := Vector2(-18.6,24.8).lerp(Vector2(23.8,20.7),f)
			c.draw_line(p,p+Vector2(1.5,-0.18),Color("fceab56e"),1.0,true)
	c.draw_set_transform(Vector2.ZERO)
