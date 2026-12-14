extends Node2D
## G100 art adapter. Only the real blocker, visible HP loss and the existing
## report drive the pose. The owner draws the body in its normal Y-sort slot;
## the small shield / water pass sits above both actors but below the header.
const STOP_SECONDS := .46
const BREAK_SECONDS := .40
const HURT_SECONDS := .22
const COLS := [0, 46, 94, 148, 190, 230, 264, 298, 330, 365, 408, 453, 512]
const ROWS := [0, 48, 87, 123, 160, 196, 234, 266, 300, 326, 349, 384]
const HELM := [Vector2(52,147),Vector2(60,172),Vector2(69,181),Vector2(106,166),
	Vector2(158,151),Vector2(178,132),Vector2(206,121),Vector2(233,119)]
const COPPER := Color("c37737")
const FOAM := Color("faffdf")
const INK := Color("284851")
const WATER := Color("68dfde")

var held := false
var face := 1.0
var guard_at := Vector2.INF
var guard_id := -1
var contact_world := Vector2.INF
var direction := Vector2.RIGHT
var reach := Vector2.ZERO
var last_hp := -1
var hurt_left := 0.0
var hurt_count := 0
var hurt_load := 0.0
var load_time := 0.0
var planted := 0.0
var stop := 0.0
var breach := 0.0
var still := false
var winding := 0.0
var advance_head := Vector2.ZERO
var shoulder := Vector2.ZERO
var streamer := Vector2.ZERO
var lift := 0.0
var clench := 0.0
var flare := 0.0
var facing_road := 1.0

func _init() -> void:
	z_index = 1

func sample(host: Node2D, battle: Dictionary, enemy: Dictionary, reset: bool) -> void:
	if reset:
		hurt_left = 0.0
		hurt_count = 0
		planted = 0.0
		load_time = 0.0
		contact_world = Vector2.INF
		guard_at = Vector2.INF
		guard_id = -1
		last_hp = enemy.hp
		held = false
	if enemy.hp < last_hp and enemy.hp > 0 and hurt_left <= 0.0:
		# Do not manufacture a hit when loading, or strobe on every pellet.
		hurt_left = HURT_SECONDS
		hurt_load = clampf(.65 + (last_hp - enemy.hp) / 40.0, .65, 1.0)
		hurt_count += 1
	last_hp = enemy.hp
	facing_road = 1.0 if host.sprite.flip_h else -1.0
	var guard := Vector2.INF
	if enemy.target >= 0 and not enemy.boss.piercing:
		for g in battle.guardians:
			if g.id == enemy.target and g.actor == "bigmouth" and g.hp > 0:
				var pad: Array = battle.route.pads[g.pad]
				guard = Vector2(pad[0],pad[1])
				break
	if guard.is_finite() and not held:
		load_time = 0.0
	held = guard.is_finite()
	if held:
		guard_at = guard
		guard_id = enemy.target
		aim(host.position,guard)
	elif host.pulse("boss_intercepted") <= 0.0:
		face = facing_road
	if reset:
		planted = 1.0 if held else 0.0
	winding = host.winding
	pose(host)

func aim(base: Vector2, guard: Vector2) -> void:
	# Top-down 3/4 silhouettes: helmet lip and near edge of the defender,
	# not the road centre and not the empty patch between the two shadows.
	var relative := guard - base
	face = signf(relative.x) if absf(relative.x) > 18.0 else facing_road
	var brow := Vector2(face * 45.0, -46.0)
	var target := relative + Vector2(0,-19.0)
	var gap := target - brow
	var axis := gap.normalized() if gap.length() > 1.0 else Vector2(face,0.0)
	if axis.x*face < -.35:
		axis = Vector2(face * .25, signf(gap.y)).normalized()
	reach = (gap - axis * 21.0).limit_length(16.0)
	# Keep a low or overlapping pad from folding the forearm onto a planted
	# paw. The shield follows the same clamped contact as the painted brow.
	reach.x = face * maxf(-6.0,face*reach.x)
	reach.y = minf(5.0,reach.y)

func strike(host: Node2D, guard: Vector2, victim: int) -> void:
	if not guard.is_finite() and guard_id == victim: guard = guard_at
	if not guard.is_finite():
		contact_world = Vector2.INF
		return
	aim(host.position,guard)
	var brow := host.position + Vector2(face * 45.0,-46.0) + reach
	var delta := guard + Vector2(0,-19.0) - brow
	direction = delta.normalized() if delta.length() > 1.0 else Vector2(face,0.0)
	if direction.x * face < -.35:
		direction = Vector2(face * .35,signf(direction.y)).normalized()
	contact_world = brow + direction * clampf((delta.length()-19.0)*.5,0.0,9.0)
	planted = 1.0
	pose(host)

func advance(host: Node2D, dt: float) -> void:
	if not host.presentation_awake: return
	if not held and planted <= 0.0 and hurt_left <= 0.0 and stop <= 0.0 and breach <= 0.0:
		return
	hurt_left = maxf(hurt_left-dt,0.0)
	if held:
		# This is effort, not a second combat timer. Faster play should never
		# turn the stance or the water spray into a three-times-speed strobe.
		load_time = fmod(load_time+dt*(1.0+.10*(host.combat_speed-1.0)),1.08)
	planted = move_toward(planted,1.0 if held else 0.0,dt*6.5)
	pose(host)
	host.queue_redraw()

func pose(host: Node2D) -> void:
	still = host.reduced_motion or "frozen" in host.statuses
	stop = host.pulse("boss_intercepted")
	breach = host.pulse("boss_breakthrough")
	flare = hurt_load * smoothstep(0.0,.70,hurt_left / HURT_SECONDS)
	var support := 1.0 if still and held else planted
	var cycle := load_time / 1.08
	var drive := smoothstep(.28,.49,cycle) - smoothstep(.69,.99,cycle)
	var catch := sin(PI*clampf((cycle-.50)/.42,0.0,1.0))
	var recoil := 1.0 - stop
	var bump := sin(PI*clampf(recoil/.24,0.0,1.0))
	var settle := sin(PI*clampf((recoil-.17)/.69,0.0,1.0))
	var local := Vector2(-face*reach.x,reach.y)*support
	if still:
		advance_head = local
		shoulder = local*.36
		streamer = Vector2.ZERO
		lift = 0.0
		clench = .24
	else:
		# The helmet leads the drive, the shoulder dips behind, the tied
		# streamers follow late. Both front soles and rear claws stay planted.
		clench = support * (.23 + .56*drive + .37*winding)
		advance_head = local + Vector2(2.1-4.5*drive+5.4*winding,2.9*drive+3.3*winding-1.7)
		advance_head += Vector2(-6.3*bump+7.2*settle+2.6*flare,2.2*bump-5.2*settle-1.9*flare)
		shoulder = local*.41 + Vector2(-4.0*drive+3.6*winding+3.3*settle,1.7*drive+4.6*winding-2.7*catch)
		streamer = Vector2(6.7*catch-3.7*drive+5.2*winding+5.5*settle,4.3*catch-4.1*drive-3.3*settle)
		lift = 3.7*drive - 2.5*catch + 5.0*winding
	queue_redraw()

func warp(x: float, y: float) -> Vector2:
	var head := 1.0 - smoothstep(151,297,x)
	var shoulder_weight := 1.0 - smoothstep(283,426,x)
	var shift := (shoulder*shoulder_weight).lerp(advance_head,head)
	# Armoured brow rotates down around the neck as the forelegs bend.
	shift.y += head * (168.0-x)*.027*clench
	shift.y -= smoothstep(245,367,x) * lift
	shift += streamer * smoothstep(272,363,x) * (1.0-smoothstep(65,149,y))
	shift += Vector2(streamer.y*.58,-streamer.x*.36) * smoothstep(403,489,x)
	var paw := smoothstep(195,342,y)
	shift = shift.lerp(Vector2.ZERO,paw)
	shift.x += 3.2*clench * smoothstep(199,250,y)*(1.0-smoothstep(253,331,y))*(1.0-smoothstep(238,300,x))
	return shift

func draw_press(host: Node2D, rect: Rect2, texture: Texture2D, tint: Color) -> void:
	var vertices := PackedVector2Array()
	var uv := PackedVector2Array()
	var indices := PackedInt32Array()
	var colors := PackedColorArray()
	for r in ROWS.size():
		var y := float(ROWS[r])
		for c in COLS.size():
			var x := float(COLS[c])
			var coord := Vector2(x/512.0, y/384.0)
			vertices.append(rect.position + coord*rect.size + warp(x,y))
			uv.append(coord)
			colors.append(tint.lerp(Color(1.42,1.24,.94), flare*(1.0-smoothstep(175,302,x))*(1.0-smoothstep(157,270,y))))
			if c>0 and r>0:
				var a := vertices.size()-1
				var k := a-COLS.size()
				indices.append_array(PackedInt32Array([k-1,k,a-1,a-1,k,a]))
	RenderingServer.canvas_item_add_triangle_array(host.get_canvas_item(),indices,vertices,colors,uv,
		PackedInt32Array(),PackedFloat32Array(),texture.get_rid())
	if not still and clench > .5:
		for i in 3:
			var at := Vector2(29.0+float(i)*3.6,-2.0+i%2*2.5)
			host.draw_line(at,at+Vector2(4.0+clench*4.5,-1.0-i),Color(Color("8d6541"),.72*(clench-.50)),1.7,true)

func draw_glint(host: Node2D, rect: Rect2, pressed: bool, rolling: bool) -> void:
	if flare < .01: return
	var rail := PackedVector2Array()
	for point in HELM:
		var p: Vector2 = point
		if rolling:
			p = Vector2(70, 110) + p*Vector2(.80,.74)
		var v := rect.position + p / Vector2(512,384) * rect.size
		if pressed: v += warp(p.x,p.y)
		rail.append(v)
	host.draw_polyline(rail, Color(Color("ef7f32"),.87*flare),4.4,true)
	host.draw_polyline(rail, Color(Color("fffad9"),flare),2.0,true)
	if not still:
		var f := 1.0-hurt_left/HURT_SECONDS
		var spark := rail[3].lerp(rail[5],f) - Vector2(0,4.2)
		host.draw_line(spark-Vector2(3,5),spark+Vector2(2,4),Color(FOAM,flare),1.7,true)
		host.draw_line(spark-Vector2(4,-2),spark+Vector2(4,-2),Color(FOAM,flare),1.5,true)

func _draw() -> void:
	if not contact_world.is_finite() or maxf(stop,breach) <= 0: return
	var at: Vector2 = contact_world - get_parent().position
	var burst := breach > stop
	var t := 1.0 - maxf(stop,breach)
	var alpha := 1.0 - smoothstep(.36,1.0,t)
	var age := .23 if still else t
	var spread: float = 1.0 - pow(1.0-age,3)
	var along := direction
	if burst:
		along = Vector2(facing_road,0.0).lerp(direction,.25).normalized()
	draw_set_transform(at,along.angle())
	# Shield facing the ram. On a stop the rim compresses and springs back;
	# a breach parts the rim and carries the paint forward instead.
	var core := Color("ffc45d") if burst else WATER
	var rim := Color("894725") if burst else INK
	for side in [-1.0,1.0]:
		var points := PackedVector2Array()
		var gap := (3.0 + 11.0*spread) if burst else 0.0
		for i in 11:
			var u := i*.10
			var span := (16.0 if burst else 19.0) + 7.0*spread
			var x := (9.5 - 5.0*sin(PI*age))*u*u + (9.0*spread if burst else -3.0*spread)
			points.append(Vector2(x,side*(gap+span*u)))
		draw_polyline(points,Color(rim,.90*alpha),6.0,true)
		draw_polyline(points,Color(core,alpha),3.7,true)
		draw_polyline(points,Color(FOAM,alpha),1.6,true)
		if still: continue
		for i in 4:
			var ray := Vector2.from_angle(side*(.38+.28*i))
			if not burst: ray.x *= -1.0
			var radius := 6.0 + (20.0 + (i%3)*5.0)*spread
			var tip := ray*radius + Vector2(0,age*age*9.0)
			var len := (7.0+float(i%2)*5.0)*(1.0-age)
			var edge := ray.orthogonal() * (1.8-age*.7)
			var stem := tip - ray*len
			var shape := PackedVector2Array([stem,tip+edge,tip+ray*2.3,tip-edge])
			draw_colored_polygon(shape,Color(core,.95*alpha))
			draw_line(stem,tip,Color(FOAM,alpha),1.45,true)
			if i%2 == 1:
				draw_circle(tip+ray*4.5,1.65,Color(rim,.87*alpha),true,-1,true)
				draw_circle(tip+ray*4.5,1.15,Color(FOAM,alpha),true,-1,true)
	var flash := 1.0-smoothstep(.13,.68,age)
	if flash > .0:
		var p := Vector2(5.0*spread if burst else -2.0,0.0)
		var r := (10.0 if still else 15.0) * (.46+flash*.54)
		var glint := PackedVector2Array([p-Vector2(r,0),p-Vector2(r*.24,r*.26),p-Vector2(0,r*.93),
			p+Vector2(r*.20,-r*.25),p+Vector2(r*.79,0),p+Vector2(r*.22,r*.18),
			p+Vector2(0,r),p+Vector2(-r*.30,r*.21)])
		draw_colored_polygon(glint,Color(FOAM,flash))
		glint.append(glint[0])
		draw_polyline(glint,Color(COPPER,flash),1.4,true)
	draw_set_transform(Vector2.ZERO)
