extends "res://scripts/garden_guard/actor_view.gd"
## G250 only. Impact playback uses presentation seconds, never the battle clock.
const Mechanics = preload("res://scripts/garden_guard/s7_2_mechanics.gd")
const INK := Color("382e40")
const ICE := Color("89e5ef")
const LIGHT := Color("fff6da")
const BLUE := Color("306486")
var second := false
var winding := false
var running := false
var effort := 0.0
var stride := 0.0
var landing_age := 100
var phase_age := 100
const IMPACT_SECONDS := 0.34
var impact_left := 0.0
var impact_ice := false
var impact_breach := false
var impact_guard := Vector2.ZERO
var impact_frame := -1
var impact_stamp := 0
var sampled_battle: Dictionary
var attack_pose := false
var clearance := 0.0
var trail := PackedVector2Array()
var last_tick := -1
var last_wave := -1

static func matches(b: Dictionary, e: Dictionary) -> bool:
	return b.get("level") == "G250" and e.get("boss",{}).get("id") == "frost_ram"

func head_anchor() -> Vector2:
	return position - Vector2(0,78 + clearance)

static func age(b: Dictionary, kind: String) -> int:
	var rows: Array = b.report.mechanics
	for i in range(rows.size()-1,-1,-1):
		var event: Dictionary = rows[i]
		if event.wave != b.wave+1 or b.tick-event.tick > 25:
			break
		if event.kind == kind:
			return b.tick-event.tick
	return 100

func sample(b: Dictionary, e: Dictionary) -> void:
	sprite.hide()
	# Never replay the saved report on creation, replacement or rewind.
	if not is_same(sampled_battle,b) or last_wave != b.wave or b.tick < last_tick:
		sampled_battle = b
		impact_left = 0.0
	elif last_tick == b.tick:
		return
	else:
		_consume_impacts(b)
	last_tick = b.tick
	last_wave = b.wave
	var s: Dictionary = e.boss
	second = s.phase == 2
	winding = s.warning_until >= b.tick
	running = s.active_until > b.tick
	effort = 1.0 - float(s.warning_until-b.tick)/Mechanics.boss_spec(b.mechanics.boss).windup if winding else 0.0
	stride = e.distance * TAU / (45.0 if running else 58.0)
	attack_pose = e.pose == "attack"
	landing_age = age(b,"boss_enter")
	phase_age = age(b,"boss_phase")
	if not running or reduced_motion:
		trail.clear()
	else:
		trail.append(position)
		if trail.size() > 17:
			trail.remove_at(0)
	queue_redraw()

func _consume_impacts(b: Dictionary) -> void:
	# A frame may cover multiple steps, including a cast and block in one step.
	# The report uses the pre-step tick, while b.tick is the next step.
	var rows: Array = b.report.mechanics
	for i in range(rows.size()-1,-1,-1):
		var hit: Dictionary = rows[i]
		if hit.wave != b.wave+1 or hit.tick < last_tick:
			break
		if hit.kind not in ["boss_intercepted","boss_breakthrough"] or hit.boss != "frost_ram" or hit.tick >= b.tick:
			continue
		impact_breach = hit.kind == "boss_breakthrough"
		impact_ice = false
		for j in range(i+1,rows.size()):
			var frost: Dictionary = rows[j]
			if frost.tick != hit.tick:
				break
			if frost.kind == "boss_frost_hit" and frost.guard == hit.guard and frost.boss == hit.boss:
				impact_ice = true
				break
		# Keep the contact point fixed even if the defender falls on impact.
		impact_guard = Vector2.INF
		for guard in b.guardians:
			if guard.id == hit.guard:
				var pad: Array = b.route.pads[guard.pad]
				impact_guard = Vector2(pad[0],pad[1])
				break
		impact_left = IMPACT_SECONDS
		impact_frame = Engine.get_process_frames()
		impact_stamp = Time.get_ticks_usec()
		break

func _process(dt: float) -> void:
	super._process(dt)
	if impact_left <= 0:
		return
	var now := Time.get_ticks_usec()
	if presentation_awake:
		impact_left = maxf(0.0,impact_left-(now-impact_stamp)*.000001)
		queue_redraw()
	impact_stamp = now

func _draw_impact(t: float, quiet: bool) -> void:
	var guard := impact_guard-position
	var muzzle := Vector2(43 if sprite.flip_h else -43,-40)
	var touch := muzzle.lerp(guard+Vector2(0,-13),.32) if guard.is_finite() else muzzle
	var fade := 1.0-smoothstep(.46,1.0,t)
	var edge := Color("126588") if impact_ice else Color("834b36")
	var light := Color("affaff") if impact_ice else Color("fff0bc")
	if impact_ice and guard.is_finite():
		# Highlight only the sides and base of the struck guard, below its face.
		for side in [-1.0,1.0]:
			var base := guard+Vector2(side*16,3)
			var crystal := PackedVector2Array([base,base+Vector2(side*12,-16),
				base+Vector2(side*16,-32),base+Vector2(side*22,-20),base+Vector2(side*17,-2)])
			draw_colored_polygon(crystal,Color(ICE,.8*fade))
			crystal.append(base)
			draw_polyline(crystal,Color(edge,fade),4,true)
			draw_polyline(crystal,Color(Color.WHITE,fade),1.8,true)
			draw_line(base,crystal[2],Color(Color.WHITE,fade),2,true)
		draw_line(guard+Vector2(-16,2),guard+Vector2(16,2),Color(ICE,fade),4,true)
	var radius := 12.0 if quiet else 22.0-12.0*t
	var flash := PackedVector2Array()
	for i in 12:
		flash.append(touch+Vector2.from_angle(i*TAU/12+.22)*radius*(1.0 if i%2==0 else .36))
	draw_colored_polygon(flash,Color(light,fade))
	flash.append(flash[0])
	draw_polyline(flash,Color(edge,fade),2.4,true)
	draw_circle(touch,4,Color(Color.WHITE,fade))
	if impact_breach:
		# Split the frost fan in the direction of travel instead of bouncing.
		var axis := Vector2.RIGHT if sprite.flip_h else Vector2.LEFT
		for i in 2:
			var tip := muzzle + axis*(6.0+i*10.0+(0.0 if quiet else 14.0*t)) + Vector2(0,22)
			var delta := axis*8
			var blade := PackedVector2Array([tip-delta+Vector2.UP*7,tip,tip-delta+Vector2.DOWN*7])
			draw_polyline(blade, Color(BLUE,fade),5.0,true)
			draw_polyline(blade, Color(LIGHT,fade),2.4,true)
	if quiet:
		return
	for i in 9:
		var axis := Vector2.from_angle(i*TAU/9+.2)
		var p := touch+axis*(11+(32+i%3*10)*t)+Vector2(0,35*t*t-26*t)
		var size_px := (5.0+i%3)*(1.0-.65*t)
		if impact_ice:
			var wing := axis.orthogonal()*size_px*.55
			var shard := PackedVector2Array([p-wing,p+axis*size_px*1.7,p+wing,p-axis*size_px])
			draw_colored_polygon(shard,Color(light,fade))
			shard.append(shard[0])
			draw_polyline(shard,Color(edge,fade),1.5,true)
		else:
			draw_circle(p,size_px,Color("938ca9",.75*fade),true,-1,true)
			draw_circle(p-Vector2(0,1),size_px*.84,Color("fff9ec",fade),true,-1,true)

func oval(at: Vector2, r: Vector2, color: Color, border := 0.0) -> void:
	var pts := PackedVector2Array()
	for i in 32:
		pts.append(at + Vector2.from_angle(i*TAU/32)*r)
	shape(pts,color,border)

func shape(pts: PackedVector2Array, color: Color, border := 0.0) -> void:
	draw_colored_polygon(pts,color)
	if border > 0:
		pts.append(pts[0])
		draw_polyline(pts,INK,border,true)

func horn(at: Vector2, far: bool) -> void:
	# Ridged, forward-sweeping ivory. Dark roots separate the two tips in snow.
	var ridge := PackedVector2Array([Vector2(-8,-6),Vector2(1,-10),Vector2(11,-6),Vector2(18,-7),Vector2(26,-13),Vector2(31,-22),Vector2(32,-11),Vector2(29,-2),Vector2(22,5),Vector2(11,10),Vector2(1,11),Vector2(-7,6)])
	for i in ridge.size():
		ridge[i] += at
	shape(ridge,Color("c18862") if far else Color("ffcc80"),2.6)
	shape(PackedVector2Array([at+Vector2(4,-7),at+Vector2(15,-4),at+Vector2(23,-8),at+Vector2(29,-15),at+Vector2(24,-3),at+Vector2(15,2),at+Vector2(7,2)]),ICE if second else LIGHT)
	for i in 2:
		var root := at + Vector2(3+i*7,-6+i*2)
		draw_line(root,root+Vector2(2,14-i*3),Color("966245"),1.7,true)

func _draw() -> void:
	var quiet: bool = reduced_motion or "frozen" in statuses
	var step := 0.0 if quiet or winding else sin(stride)
	var plunge := 0.0 if quiet else maxf(0,1.0-landing_age/8.0)
	var t_hit := 1.0-impact_left/IMPACT_SECONDS
	# Drive into contact even on a stationary cast, snap back, then settle.
	var recoil := 0.0 if quiet else lerpf(-.65,1.0,smoothstep(.06,.32,t_hit))*(1.0-smoothstep(.38,.96,t_hit))
	if impact_breach and not quiet:
		recoil = -.55*(1.0-smoothstep(.16,.89,t_hit))
	var flare := maxf(0,1.0-phase_age/18.0)
	var crouch := (0.42+effort*.58 if winding else .65 if running else 0.0)
	var bob := 0.0 if quiet else absf(step)*2.5
	var lean := 0.0 if quiet else -5*effort+(4 if running or attack_pose else 0)
	lean -= (13 if sprite.flip_h else -13)*recoil
	var drop := 7*crouch - bob - 10*plunge + 4*sin(PI*plunge) - 4*recoil
	if quiet:
		drop = 3*crouch
	oval(Vector2(0,1),Vector2(44,8),Color("35324e66"))
	if trail.size() > 1:
		for i in range(1,trail.size()):
			var a := trail[i-1]-position
			var d := trail[i]-position
			for k in [-1,1]:
				var off: Vector2 = a.direction_to(d).orthogonal() * (k*6.0)
				draw_line(a+off,d+off,Color(ICE,float(i)/trail.size()),3,true)
	if not quiet and (landing_age <= 12 or phase_age <= 14):
		var t := mini(landing_age,phase_age)/15.0
		for k in 10:
			var p := Vector2.from_angle(k*TAU/10)*Vector2(34+t*30,9)
			draw_circle(p-Vector2(0,16*sin(t*PI)),3*(1-t)+1,Color(LIGHT,1-t),true,-1,true)
	draw_set_transform(Vector2.ZERO,0,Vector2(1 if sprite.flip_h else -1,1))
	for i in 4:
		var fore := i%2 == 1
		var gait := step * (1 if i in [0,3] else -1)
		if winding and fore and not quiet:
			gait = sin(effort*TAU*3)
		var foot := Vector2((18 if fore else -30)+(9 if i<2 else -5)+gait*5,-9-maxf(0,gait)*6-10*plunge)
		if fore and recoil > 0.0:
			# Brace against planted hooves as the shoulder rocks back.
			var joint := foot + Vector2(-13*recoil,-9-14*recoil)
			draw_line(foot,joint,INK,15,true)
			draw_line(foot,joint,Color("815253"),11,true)
		oval(foot,Vector2(9 if fore else 7,10),Color("815253") if i<2 else Color("ad6b55"),2)
		oval(foot+Vector2(1,6),Vector2(9 if fore else 7,4),INK)
	draw_set_transform(Vector2(lean,drop),0,Vector2(1 if sprite.flip_h else -1,1))
	oval(Vector2(-42,-32),Vector2(9,7),Color("e49360"),2)
	oval(Vector2(-10,-32),Vector2(35,22),Color("9e5748"),2.6)
	oval(Vector2(-9,-37),Vector2(32,18),Color("d88552"))
	# Overlapping glacis plates, with a warm undercoat left visible.
	for i in 3:
		var a := Vector2(-36+i*14,-47-i*5)
		shape(PackedVector2Array([a+Vector2(-8,13),a+Vector2(-3,-3),a+Vector2(9,-9),a+Vector2(22,-3),a+Vector2(16,18),a+Vector2(5,22)]),BLUE,2.4)
		shape(PackedVector2Array([a+Vector2(-6,11),a+Vector2(-2,-2),a+Vector2(9,-7),a+Vector2(19,-3),a+Vector2(10,3),a+Vector2(5,13)]),ICE if second else Color("82acc0"))
		draw_line(a+Vector2(-1,-1),a+Vector2(8,-5),LIGHT,2.5,true)
		if second:
			draw_line(a+Vector2(5,13),a+Vector2(9,6),LIGHT,2+flare*2,true)
	var facing := 1.0 if sprite.flip_h else -1.0
	var pitch := 0.0 if quiet else .14*crouch - .24*recoil
	draw_set_transform(Vector2(lean,drop),pitch*facing,Vector2(facing,1))
	horn(Vector2(16,-48),true)
	oval(Vector2(12,-38),Vector2(25,28),Color("633f47"),2.5)
	oval(Vector2(20,-35),Vector2(23,23),Color("dc8252"),2.5)
	oval(Vector2(32,-26),Vector2(16,12),Color("ffdbad"),2)
	oval(Vector2(43,-28),Vector2(5,4),INK)
	oval(Vector2(26,-39),Vector2(4,5),INK)
	draw_circle(Vector2(27,-40),1.6,LIGHT)
	draw_line(Vector2(20,-48),Vector2(32,-43),INK,3,true)
	oval(Vector2(-8,-36),Vector2(13,15),Color("aa6b4d"),2)
	horn(Vector2(-13,-32),false)
	shape(PackedVector2Array([Vector2(4,-55),Vector2(13,-69),Vector2(25,-64),Vector2(32,-52),Vector2(17,-46)]),BLUE,2)
	shape(PackedVector2Array([Vector2(11,-56),Vector2(15,-65),Vector2(22,-61),Vector2(18,-50)]),LIGHT if winding else ICE)
	if second:
		draw_line(Vector2(9,-51),Vector2(17,-47),ICE,3,true)
		draw_line(Vector2(17,-47),Vector2(30,-52),ICE,3,true)
	draw_set_transform(Vector2.ZERO)
	super._draw()
	if impact_left > 0:
		_draw_impact(t_hit,quiet)

# Forecast only from the current snapshot. Recomputed as occupancy or speed changes.
# The active tick has already moved when the renderer sees the battle.
static func full(b: Dictionary, g: Dictionary, capacity: int) -> bool:
	var used := 0
	for other in b.enemies:
		if other.hp > 0 and other.target == g.id:
			used += 1
	return used >= capacity

static func passing_full_guard(m: RefCounted, b: Dictionary, e: Dictionary) -> bool:
	if e.target >= 0 or e.boss.active_until <= b.tick:
		return false
	for g in b.guardians:
		if g.actor == "bigmouth" and g.hp > 0:
			var stats: Dictionary = m.combat.values(g)
			if m.enemy_position(e).distance_to(m.pad_position(g.pad)) <= stats.radius and full(b,g,stats.block):
				return true
	return false

static func forecast(m: RefCounted, b: Dictionary, e: Dictionary) -> PackedVector2Array:
	var s: Dictionary = e.boss
	var ticks: int = Mechanics.boss_spec(b.mechanics.boss).duration if s.warning_until >= b.tick else s.active_until-b.tick
	var points := PackedVector2Array()
	if ticks <= 0:
		return points
	var distance: float = e.distance
	points.append(m.enemy_position(e))
	var can_breach: bool = s.get("break_ready",false)
	if e.target >= 0 and not can_breach:
		return points
	var moving := e.duplicate()
	moving.boss = s.duplicate()
	moving.boss.active_until = b.tick + ticks
	var advance: float = m.combat.speed(moving)*m.STEP
	var limit: float = m.path_length(e.lane)
	var available := []
	for g in b.guardians:
		if g.actor != "bigmouth" or g.hp <= 0:
			continue
		var stats: Dictionary = m.combat.values(g)
		if s.has("passed_pads") and m.combat.crossed_pad(s, g.pad):
			continue
		if not full(b,g,stats.block) or e.target == g.id:
			var pad: Vector2 = m.pad_position(g.pad)
			available.append([pad,stats.radius])
	# Stop at the first free, independent line AFTER a real breakthrough.
	# Ignore just the discs touching that contact, never all remaining guards.
	var start := 0 if m.Balance.regional_boss_block_mode(b) in ["charge","breakthrough"] else 1
	for i in range(start,ticks+1):
		if i > 0:
			distance = minf(limit,distance+advance)
			points.append(m.enemy_position({"lane":e.lane,"distance":distance}))
		var hit := false
		for j in range(available.size()-1,-1,-1):
			var slot: Array = available[j]
			if points[-1].distance_to(slot[0]) <= slot[1]:
				if not can_breach: return points
				hit = true
				available.remove_at(j)
		if hit: can_breach = false
		if distance >= limit:
			break
	return points

static func paint_path(canvas: Node2D, m: RefCounted, b: Dictionary, e: Dictionary) -> void:
	var pts := forecast(m,b,e)
	if pts.is_empty():
		return
	var active: bool = e.boss.active_until > b.tick
	var frost: bool = e.boss.get("skill_phase",e.boss.phase) == 2
	var core := ICE if frost else Color("ffcf89")
	var tip := pts[-1]
	var normal := Vector2.UP
	if pts.size() > 1:
		canvas.draw_polyline(pts,Color("244866b0"),13,true)
		canvas.draw_polyline(pts,Color(core,.85),8,true)
		var spacing := 0.0
		for i in range(1,pts.size()):
			var v := pts[i]-pts[i-1]
			spacing += v.length()
			if i != pts.size()-1 and (spacing < 36 or pts[i].distance_to(tip) < 22):
				continue
			spacing = 0
			var d := v.normalized()
			var n := d.orthogonal()
			normal = n
			var mark := PackedVector2Array([pts[i]-d*9+n*10,pts[i],pts[i]-d*9-n*10])
			canvas.draw_polyline(mark,Color("613b40"),6,true)
			canvas.draw_polyline(mark,LIGHT if active else Color("ffac54"),3,true)
			if frost:
				for k in [-1,1]:
					var a: Vector2 = pts[i]-d*14+n*k*4
					canvas.draw_line(a,a-d*6+n*k*6,BLUE,2,true)
					canvas.draw_line(a,a-d*6+n*k*6,LIGHT,1,true)
	else:
		tip += Vector2(0,9)
	for k in [-1,1]:
		var edge: Vector2 = tip+normal*(14.0*k)
		canvas.draw_circle(edge,4,BLUE)
		canvas.draw_circle(edge,2,LIGHT)
