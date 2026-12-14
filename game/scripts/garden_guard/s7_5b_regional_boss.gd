extends "res://scripts/garden_guard/actor_view.gd"
## S7-5B visuals only. No writes to the combat model or event report.
const Mechanics = preload("res://scripts/garden_guard/s7_2_mechanics.gd")
const SpringSummerWalk = preload("res://scripts/garden_guard/s7_5b_walk_spring_summer.gd")
const AutumnForestWalk = preload("res://scripts/garden_guard/s7_5b_walk_autumn_forest.gd")
const RamPress = preload("res://scripts/garden_guard/s7_5b_ram_contact.gd")
const PROFILES := {
	"G050": ["iron_shell", Color("cce184"), Color("526843"), 106.0],
	"G100": ["furrow_ram", Color("ffe5a5"), Color("316f7d"), 116.0],
	"G150": ["bramble_caller", Color("ffcb79"), Color("92463a"), 116.0],
	"G200": ["lantern_warden", Color("ebcbff"), Color("694577"), 113.0],
	"G300": ["root_caller", Color("e7d692"), Color("6d5049"), 132.0],
}
const ART := {
	"G050": {"idle":"res://assets/garden_guard_s7_5b/g050/idle.png", "cast":"res://assets/garden_guard_s7_5b/g050/cast.png"},
	"G100": {"idle":"res://assets/garden_guard_s7_5b/g100/idle.png", "cast":"res://assets/garden_guard_s7_5b/g100/cast.png"},
	"G150": {"idle":"res://assets/garden_guard_s7_5b/g150/idle.png", "cast":"res://assets/garden_guard_s7_5b/g150/cast.png"},
	"G200": {"idle":"res://assets/garden_guard_s7_5b/g200/idle.png", "cast":"res://assets/garden_guard_s7_5b/g200/cast.png"},
	"G300": {"idle":"res://assets/garden_guard_s7_5b/g300/idle.png"},
}
const DURATIONS := {"boss_enter": .50, "boss_phase": .66, "boss_cast": .38,
	"boss_intercepted": .34, "boss_breakthrough": .34, "boss_shell_burst": .36, "boss_summon": .42, "boss_interrupt": .29}
static var textures: Dictionary = {}
static var disabled_for_test := false
static var legacy_walk_for_test := false # A/B the same official route, no gameplay changes.
var regional_walk_previous := Vector2.INF
var regional_walk_distance := 0.0
var regional_walk_tangent := Vector2.RIGHT
var regional_walk_visible := false
var regional_walk_last_motion_ms := -1
var level_id := ""
var contact_point := Vector2.INF
var line_fighter := false
var held_pressure := 0.0
var ram_press: RamPress
var idle_art: Texture2D
var cast_art: Texture2D
var light := Color.WHITE
var ink := Color.BLACK
var body_width := 112.0
var skill := ""
var exposed := false
var second := false
var warning := false
var active := false
var winding := 0.0
var gait := 0.0
var walking := false
var recoil := {}
var shown_events := {}
var last_battle: Dictionary
var last_tick := -1
var last_wave := -1

static func art(level: String, pose: String) -> Texture2D:
	var key := level + ":" + pose
	if not textures.has(key):
		var path: String = ART.get(level,{}).get(pose,"")
		textures[key] = load(path) if not path.is_empty() and ResourceLoader.exists(path,"Texture2D") else null
	return textures[key] as Texture2D

# Only a new formal trial opts into its counterpart's presentation.
# The level ID used for combat and all balance fields are left untouched.
static func art_profile(b: Dictionary) -> String:
	var id: String = b.get("level","")
	if id in ["G156","G266"] and b.get("balance_snapshot",{}).has("regional_boss_block_revision"):
		return "G100" if id == "G156" else "G150"
	return id

static func matches(b: Dictionary, e: Dictionary) -> bool:
	var id := art_profile(b)
	return not disabled_for_test and PROFILES.has(id) and e.get("boss", {}).get("id") == PROFILES[id][0] and art(id,"idle") != null

func head_anchor() -> Vector2:
	return position - Vector2(0,105.0 if ram_press != null else body_width*.74)

func sample(b: Dictionary, e: Dictionary) -> void:
	var initial := level_id.is_empty()
	if initial:
		level_id = art_profile(b)
		var profile: Array = PROFILES[level_id]
		idle_art = art(level_id,"idle")
		cast_art = art(level_id,"cast")
		light = profile[1]
		ink = profile[2]
		body_width = profile[3]
		sprite.hide()
		if level_id == "G100" and e.boss.has("break_ready"):
			ram_press = RamPress.new()
			add_child(ram_press)
	var state: Dictionary = e.boss
	skill = state.skill
	line_fighter = state.has("break_ready") and level_id in ["G150","G200","G300"]
	held_pressure = 0.0
	if line_fighter and e.target >= 0 and e.control_until <= b.tick:
		# Weight shift about the planted feet, accenting actual attack poses.
		var push := clampf(float(e.pose_until-b.tick)/12.0,0.0,1.0) if e.pose == "attack" else 0.0
		held_pressure = .24+.12*sin(float(b.tick)*.22)+.64*push
	warning = state.warning_until >= b.tick
	active = state.active_until > b.tick
	exposed = skill == "shell" and active
	second = state.phase == 2
	walking = e.pose == "move"
	gait = e.distance * TAU / (37.0 if active and skill == "charge" else 47.0)
	winding = 0.0
	if warning:
		var spec := Mechanics.boss_spec(b.mechanics.boss)
		winding = clampf(1.0 - float(state.warning_until-b.tick) / float(maxi(1,spec.windup)),0.0,1.0)
	var same_battle: bool = is_same(last_battle,b) and last_wave == b.wave and b.tick >= last_tick
	if level_id == "G300":
		_sample_root(not same_battle)
	elif not legacy_walk_for_test:
		_sample_regional_walk(not same_battle)
	if not same_battle:
		recoil.clear()
		shown_events.clear()
		contact_point = Vector2.INF
	if ram_press != null:
		ram_press.sample(self,b,e,not same_battle)
	if not same_battle or b.tick != last_tick:
		var rows: Array = b.report.get("mechanics",[])
		var earliest: int = last_tick if same_battle else b.tick-1
		for i in range(rows.size()-1,-1,-1):
			var row: Dictionary = rows[i]
			if row.wave != b.wave+1 or row.tick < earliest:
				break
			var kind: String = row.kind
			if row.get("boss","") != state.id:
				continue
			if not DURATIONS.has(kind) or (not same_battle and (not initial or kind != "boss_enter")):
				continue
			if row.tick > b.tick or (row.tick == b.tick and kind != "boss_enter"):
				continue
			if shown_events.get(kind,-1) == row.tick:
				continue
			shown_events[kind] = row.tick
			recoil[kind] = effect_duration(kind)
			if kind in ["boss_intercepted","boss_breakthrough","boss_shell_burst"]:
				contact_point = Vector2.INF
				for guard in b.guardians:
					if guard.id == row.get("guard",-1):
						var pad: Array = b.route.pads[guard.pad]
						contact_point = Vector2(pad[0],pad[1])
						break
				if ram_press != null:
					ram_press.strike(self,contact_point,row.guard)
		last_battle = b
		last_tick = b.tick
		last_wave = b.wave
	queue_redraw()

func _process(dt: float) -> void:
	super._process(dt)
	if presentation_awake and not recoil.is_empty():
		for key in recoil.keys():
			var left: float = recoil[key] - dt
			if left > 0:
				recoil[key] = left
			else:
				recoil.erase(key)
		queue_redraw()

	if ram_press != null:
		ram_press.advance(self,dt)

func effect_duration(kind: String) -> float:
	if ram_press != null:
		if kind == "boss_intercepted": return RamPress.STOP_SECONDS
		if kind == "boss_breakthrough": return RamPress.BREAK_SECONDS
	return float(DURATIONS[kind])

func pulse(kind: String) -> float:
	return float(recoil.get(kind,0.0))/effect_duration(kind)

func _draw() -> void:
	if idle_art == null:
		return
	var moving := not reduced_motion and not "frozen" in statuses
	var facing := 1.0 if sprite.flip_h else -1.0
	var root_walk := level_id == "G300" and moving and walking
	var regional := level_id != "G300" and not legacy_walk_for_test
	var stride := sin(gait) if moving and walking and not root_walk and (not regional or (skill == "charge" and active)) else 0.0
	var landing := pulse("boss_enter")
	var phase := pulse("boss_phase")
	var cast := pulse("boss_cast")
	var impact := pulse("boss_intercepted") if ram_press == null else 0.0
	var shell_burst := pulse("boss_shell_burst")
	var breach := pulse("boss_breakthrough") if line_fighter else 0.0
	var summon := pulse("boss_summon")
	var interrupted := pulse("boss_interrupt")
	var charge := skill == "charge" and active
	var displacement := Vector2.ZERO
	var stretch := Vector2.ONE
	var tilt := 0.0
	if moving:
		displacement.y = -absf(stride)*(3.5 if charge else 2.0)-10.0*landing+4.8*winding
		displacement.x = facing*((2.9 if charge else 0.0)+2.0*cast-11.0*impact)
		stretch = Vector2(1.0+.075*winding-.035*phase,1.0-.11*winding+.08*phase)
		tilt = facing*(-.045*stride+.09*impact)
		if line_fighter:
			var drive := sin(PI*breach)
			var weight := held_pressure+drive
			if level_id == "G150":
				# Lift the hedge to the side with a light forward step.
				tilt += facing*(.072*held_pressure-.13*drive)
				displacement.y -= 5.0*drive
			elif level_id == "G200":
				# Spread the shell at ground level and press the shield open.
				stretch += Vector2(.055,-.078)*weight
				tilt += facing*.042*weight
			else:
				# A low, deliberate shoulder dip before the roots part.
				stretch.y -= .058*weight
				tilt += facing*.08*weight
			displacement.x += facing*5.0*drive
	if root_walk or (regional and regional_walk_visible):
		displacement.y -= 4.8*winding # squash around the planted foot, not through the road
	if moving and skill == "summon" and cast > 0.0:
		displacement.y -= (5.0 if level_id == "G150" else 2.5)*sin(PI*cast)
	var texture := idle_art
	if cast_art != null and (exposed or (skill == "charge" and (charge or impact > .53)) or (skill == "summon" and cast > .18)):
		texture = cast_art
	var height := body_width*.75
	draw_set_transform(Vector2(0,3),0,Vector2(1,.22))
	draw_circle(Vector2.ZERO,body_width*.36,Color(ink,.34),true,-1,true)
	draw_circle(Vector2.ZERO,body_width*.28,Color(ink,.20),true,-1,true)
	draw_set_transform(Vector2.ZERO)
	_draw_ground(landing, phase, summon, charge, facing, moving)
	var sprite_rect := Rect2(-body_width*.5,-height*364.0/384.0,body_width,height)
	var braced := ram_press != null and not charge and (ram_press.held or ram_press.stop > .0)
	if braced:
		draw_set_transform(Vector2.ZERO,0.0,Vector2(-ram_press.face,1.0))
	elif charge and moving and cast_art != null:
		var axle := Vector2(0,-height*.44)
		sprite_rect.position -= axle
		draw_set_transform(displacement+axle,facing*gait*.53,Vector2(-facing,1))
	else:
		draw_set_transform(displacement,tilt,Vector2(-facing*stretch.x, stretch.y))
	# G300 keeps the rigid stone arches together, moving the paws separately.
	var tint := Color.WHITE.lerp(light,.10*phase)
	if braced:
		ram_press.draw_press(self,sprite_rect,idle_art,tint)
	elif root_walk:
		_draw_root(sprite_rect,tint,-1.25*pow(sin(TAU*root_distance/ROOT_CYCLE),2.0))
	elif regional and regional_walk_visible and moving and not charge and not (level_id == "G100" and texture == cast_art):
		if level_id in ["G050","G100"]:
			SpringSummerWalk.draw_walk(self,level_id,texture,sprite_rect,tint,regional_walk_distance,regional_walk_axis(),true)
		else:
			AutumnForestWalk.draw_walk(self,level_id,texture,sprite_rect,tint,regional_walk_distance,regional_walk_axis(),true)
	else:
		draw_texture_rect(texture,sprite_rect,false,tint)
	if ram_press != null:
		ram_press.draw_glint(self,sprite_rect,braced,charge)
	draw_set_transform(Vector2.ZERO)
	_draw_signals(displacement, facing, phase, impact, shell_burst, interrupted, moving)

# Read only the rendered ground point; slowdowns, corners and stopping
# automatically change gait without a wall-clock cycle or logic writes.
func _sample_regional_walk(reset: bool) -> void:
	var travel := position - regional_walk_previous if regional_walk_previous.is_finite() else Vector2.ZERO
	regional_walk_previous = position
	if reset or travel.length_squared() > 18.0 * 18.0:
		regional_walk_distance = 0.0
		regional_walk_tangent = Vector2.RIGHT if sprite.flip_h else Vector2.LEFT
		travel = Vector2.ZERO
		regional_walk_last_motion_ms = -1
	var can_step := walking and presentation_awake and not reduced_motion and not "frozen" in statuses and not (skill == "charge" and (active or warning))
	var now := Time.get_ticks_msec()
	if can_step and travel.length_squared() > .00001:
		regional_walk_distance += travel.length()
		regional_walk_tangent = travel.normalized()
		regional_walk_last_motion_ms = now
	if not can_step:
		regional_walk_last_motion_ms = -1
	# sync_actors may be called twice in one frame; a zero-repeat sample is not a stop.
	regional_walk_visible = can_step and regional_walk_last_motion_ms >= 0 and now - regional_walk_last_motion_ms <= 72

func regional_walk_axis() -> Vector2:
	return Vector2(-regional_walk_tangent.x if sprite.flip_h else regional_walk_tangent.x,regional_walk_tangent.y)

# The original 512x384 stone beast faces left. Follow the *rendered* path,
# including its rounded corners, not the 20 Hz logical distance or a timer.
const ROOT_CYCLE := 29.0
const ROOT_BEATS := [.5, 0.0, .075, .575] # far/near fore, far/near hind
var root_previous := Vector2.INF
var root_distance := 0.0
var root_tangent := Vector2.RIGHT

func _sample_root(reset: bool) -> void:
	if reset or not root_previous.is_finite() or position.distance_to(root_previous)>12.0:
		root_distance = 0.0
		root_tangent = Vector2.RIGHT if sprite.flip_h else Vector2.LEFT
	else:
		var travel := position-root_previous
		if travel.length_squared()>.00001 and walking and not reduced_motion and not "frozen" in statuses:
			root_distance = fposmod(root_distance+travel.length(),ROOT_CYCLE)
			root_tangent = travel.normalized()
	root_previous = position

# Displacements in unmirrored local pixels. During stance the paw travels
# backwards by the distance covered. On the return stroke it rises and swings
# forward; the two diagonals do not land at exactly the same instant.
func root_offsets() -> PackedVector2Array:
	var axis := Vector2(-root_tangent.x if sprite.flip_h else root_tangent.x,root_tangent.y)
	var offsets := PackedVector2Array()
	for i in 4:
		var beat := fposmod(root_distance/ROOT_CYCLE+float(ROOT_BEATS[i]),1.0)
		var slide := .25-beat
		var lift := 0.0
		if beat>.5:
			var t := (beat-.5)*2.0
			slide = smoothstep(0.0,1.0,t)-t*.5-.25
			lift = sin(t*PI)*(4.8 if i<2 else 4.2)
		# The near rear paw is already lifted in the painting. Set it down
		# on its own plane; keep the two more distant paws behind it.
		offsets.append(axis*slide*ROOT_CYCLE + Vector2(0,(4.1 if i==3 else 0.0)-lift))
	return offsets

# Texture-space cross sections through the shoulder, knee, gaps and toes.
# Adjacent legs share a vertical rail until the painted silhouette splits. Draw
# the far pair first, so the nearer paws can pass in front of them.
const ROOT_ROWS := [
	[0,156,274,321],[241,145,272,325],[267,145,272,325],
	[285,145,272,325],[298,145,272,340],[309,145,265,340],
	[317,145,257,340],[326,132,249,340],[339,126,246,340],
	[384,126,246,340],
]
func _draw_root(rect: Rect2, tint: Color, bob: float) -> void:
	var shifts := root_offsets()
	var vertices := PackedVector2Array()
	var uv := PackedVector2Array()
	var indices := PackedInt32Array()
	for leg in [0,2,1,3]:
		for r in ROOT_ROWS.size():
			var row: Array = ROOT_ROWS[r]
			var y := float(row[0])
			var a := float(row[leg]) if leg>0 else 0.0
			var b := float(row[leg+1]) if leg<3 else 512.0
			var base := vertices.size()
			for side in 3:
				var x := lerpf(a,b,side*.5)
				var seam: int = leg + (1 if side==2 else 0)
				var joint: Vector2 = shifts[leg]
				if side!=1 and seam>0 and seam<4:
					var split := float([0,314,293,278][seam])
					var shared: Vector2 = (shifts[seam-1]+shifts[seam])*.5
					joint.x = lerpf(shared.x,joint.x,smoothstep(split,split+22.0,y))
					joint.y = lerpf(shared.y,joint.y,smoothstep(split-48.0,split+12.0,y))
				var weight := smoothstep(242.0,323.0,y)
				var coord := Vector2(x/512.0,y/384.0)
				uv.append(coord)
				vertices.append(rect.position+coord*rect.size+Vector2(0,bob).lerp(joint,weight))
			if r>0:
				for j in 2:
					var u := base+j
					indices.append_array(PackedInt32Array([u-3,u-2,u,u,u-2,u+1]))
	RenderingServer.canvas_item_add_triangle_array(get_canvas_item(),indices,vertices,
		PackedColorArray([tint]),uv,PackedInt32Array(),PackedFloat32Array(),idle_art.get_rid())

func _draw_ground(landing: float, phase: float, summon: float, charge: bool, facing: float, moving: bool) -> void:
	var footprints := 0.0
	if moving:
		footprints = maxf(landing,summon)
	if footprints > 0:
		var t := 1.0-footprints
		for i in 5:
			var x := float(i-2)*(15.0+5.0*t)
			var p := Vector2(x, 2.0+float(i%2)*4.0)
			match level_id:
				"G050": draw_line(p,p+Vector2(3.0,-3.0-t*7.0),Color(light,.75*footprints),2.0,true)
				"G100": draw_arc(p,4.0+i%3,0,PI,8,Color(light,.75*footprints),1.4,true)
				"G150": draw_colored_polygon(PackedVector2Array([p,p+Vector2(5,-5),p+Vector2(8,-3),p+Vector2(3,1)]),Color(light,.78*footprints))
				"G200": draw_circle(p-Vector2(0,t*13.0),1.3+i%2,Color(light,.8*footprints),true,-1,true)
				"G300": draw_polyline(PackedVector2Array([p-Vector2(3,0),p+Vector2(0,-5),p+Vector2(4,-1)]),Color(light,.85*footprints),2,true)
	if charge and moving:
		for i in 3:
			var edge := Vector2(-facing*(19.0+i*11.0),1.0+i*4.0)
			draw_line(edge,edge-Vector2(facing*(11.0+i*5.0),1),Color(Color("aa7e54"),.78-.15*i),2.4,true)
	if phase > 0:
		for side in [-1.0,1.0]:
			var start := Vector2(side*42.0,-1.0)
			draw_line(start,start+Vector2(side*6,0),Color(light,.85*phase),2.7,true)

func _draw_signals(displacement: Vector2, facing: float, phase: float, impact: float, shell_burst: float, interrupted: float, moving: bool) -> void:
	if warning or second or exposed:
		var opacity := clampf(.25 + .58*winding + .23*phase + (.19 if second else 0.0),0.0,.92)
		var fore := displacement + Vector2(facing*23,-body_width*.44)
		match level_id:
			"G050":
				if warning or exposed:
					draw_line(fore,fore+Vector2(-facing*10,-4),Color(light,opacity),2.5,true)
			"G100":
				if warning and (ram_press == null or not ram_press.held):
					draw_arc(fore,7.0,-.8,1.0,12,Color(light,opacity),2.0,true)
			"G150":
				var twig := fore+Vector2(-facing*21,-12)
				draw_polyline(PackedVector2Array([twig+Vector2(-5,3),twig,twig+Vector2(5,-5)]),Color(light,opacity),1.9,true)
			"G200":
				var lamp := fore+Vector2(-facing*19,-4)
				draw_circle(lamp,3.5 if exposed else 2.2,Color(light,opacity),true,-1,true)
			"G300":
				var rune := fore+Vector2(-facing*16,-7)
				draw_polyline(PackedVector2Array([rune+Vector2(-4,2),rune+Vector2(0,-4),rune+Vector2(4,2),rune+Vector2(0,5)]),Color(light,opacity),2.2,true)
	var contact := maxf(maxf(impact,shell_burst),pulse("boss_breakthrough")) if ram_press == null else 0.0
	if contact > 0:
		var center := Vector2(facing*42,-23)
		if contact_point.is_finite():
			center = center.lerp(contact_point-position+Vector2(0,-11),.53)
		if line_fighter:
			_draw_line_contact(center,facing,contact,pulse("boss_breakthrough")>0,moving)
			return
		if level_id == "G100":
			var swell := 12.0 + (1.0-contact)*8.0 if moving else 10.0
			var at := center + Vector2(0,9)
			var stamps := PackedVector2Array([at+Vector2(-swell*.8,-swell*.16),
				at+Vector2(-swell*.36,-swell*.62),at+Vector2(swell*.23,-swell*.48),
				at+Vector2(swell*.75,swell*.08),at+Vector2(swell*.15,swell*.32)])
			draw_colored_polygon(stamps,Color("fff0b5",.88*contact))
			stamps.append(stamps[0])
			draw_polyline(stamps,Color("99613f",.84*contact),1.3,true)
		for j in (5 if moving else 3):
			var axis := Vector2.from_angle(j*TAU/5)
			var arm := 4.0 + (1.0-contact)*9.0 if moving else 4.0
			draw_line(center+axis*3,center+axis*arm,Color(light,.95*contact),2.0,true)
	elif interrupted > 0 and skill == "charge":
		var p := Vector2(facing*36,-49)
		draw_line(p-Vector2(4,3),p+Vector2(4,3),Color(light,.85*interrupted),1.9,true)
		draw_line(p+Vector2(-4,3),p+Vector2(4,-3),Color(light,.85*interrupted),1.9,true)


func _draw_line_contact(center: Vector2, facing: float, strength: float, breach: bool, moving: bool) -> void:
	# The contact ridge separates only after a successful second cast.
	var t := 1.0-strength if moving else .42
	var alpha := 1.0-smoothstep(.58,1.0,1.0-strength)
	var split := (5.0+11.0*t) if breach else 0.0
	var origin := center+Vector2(facing*t*(11.0 if breach else -4.0),0)
	for side in [-1.0,1.0]:
		var start := origin+Vector2(0,side*split)
		var mid := start+Vector2(-facing*3,side*7)
		var tip := start+Vector2(-facing*8,side*12)
		var edge := PackedVector2Array([start,mid,tip])
		draw_polyline(edge,Color(ink,.94*alpha),5.0,true)
		draw_polyline(edge,Color(light,alpha),2.8,true)
		if not breach: continue
		var end := mid+Vector2(facing*(5+t*7),side*3)
		match level_id:
			"G150":
				var d := Vector2(facing*5,side*-2)
				draw_colored_polygon(PackedVector2Array([end-d,end+Vector2.UP*3,end+d,end+Vector2.DOWN*3]),Color(light,alpha))
			"G200":
				draw_circle(end,4,Color(ink,alpha),true,-1,true)
				draw_circle(end,2.8,Color(light,alpha),true,-1,true)
			"G300":
				draw_polyline(PackedVector2Array([mid,end,end+Vector2(3*facing,-side*5)]),Color(light,alpha),2.7,true)
	if breach:
		for i in 2:
			var tip := origin+Vector2(facing*(i*8+3),0)
			var arm := tip-Vector2(facing*6,0)
			var arrow := PackedVector2Array([arm+Vector2.UP*6,tip,arm+Vector2.DOWN*6])
			draw_polyline(arrow,Color(ink,alpha),5,true)
			draw_polyline(arrow,Color("fff5cd",alpha),2.6,true)
	else:
		draw_circle(origin,3.1,Color("fff6cd",alpha),true,-1,true)

static func reinforcement_mark(layer: Node2D, event: Dictionary, level: String, quiet: bool, view: Node) -> void:
	var mark := SpawnMark.new()
	mark.position = event.at
	mark.origin = event.origin-event.at
	mark.actor = event.enemy
	mark.roots = level == "G300"
	mark.quiet = quiet
	mark.view = view
	layer.add_child(mark)

class SpawnMark extends Node2D:
	var view: Node
	var origin := Vector2.ZERO
	var actor := ""
	var roots := false
	var quiet := false
	var left := .44

	func _process(dt: float) -> void:
		if is_instance_valid(view) and view.battle_presentation_awake():
			left = maxf(0,left-dt)
			queue_redraw()
		if left <= 0: queue_free()

	func _draw() -> void:
		var fade := smoothstep(0.0,.3,left)
		var axis := origin.normalized()
		if axis.is_zero_approx(): axis = Vector2.RIGHT
		var side := axis.orthogonal()
		var shell := actor in ["brass_beetle","shell_slime"]
		var herb := actor == "herb_snail"
		var pigment := Color("a8d893") if herb else Color("ecc382") if shell else Color("dda48b")
		var edge := Color("685643") if roots else Color("864529")
		if roots:
			var length := minf(origin.length(),15.0 if quiet else 36.0)
			var branch := PackedVector2Array([axis*length, axis*length*.66+side*2,
				axis*length*.28-side*3,Vector2.ZERO,side*7-axis*2])
			draw_polyline(branch,Color(edge,fade*.86),4,true)
			draw_polyline(branch,Color(pigment,fade*.93),2,true)
			draw_line(axis*length*.28-side*3,-side*11,Color(pigment,fade*.81),1.8,true)
			if shell: draw_line(-side*5+Vector2(0,2),side*6+Vector2(0,2),Color(pigment,fade),2.7,true)
		else:
			for i in (2 if quiet else 4):
				var seed := side*(float(i)-1.5)*5+Vector2(0,7)
				var tip := seed-axis*5
				draw_colored_polygon(PackedVector2Array([seed+axis*3,seed+side*2,tip,seed-side*2]),
					Color(pigment,fade*.95))
