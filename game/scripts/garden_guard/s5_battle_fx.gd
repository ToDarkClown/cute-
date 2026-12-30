extends Node2D

const Particles = preload("res://scripts/garden_guard/s7_battle_particles.gd")
const CombatMarks = preload("res://scripts/garden_guard/s7_4_combat_marks.gd")
const BattleFlair18 = preload("res://scripts/garden_guard/m18_battle_flair.gd")

const COLORS := {
	"attack_up": Color("ffd15c"), "attack_down": Color("e49bc3"),
	"move_up": Color("89e5f5"), "move_down": Color("bdb9ff"),
	"frozen": Color("a6eeff"), "held": Color("efbf76"),
	"shield": Color("ffe9a9"), "seal": Color("fce0a0"),
	"tidal": Color("80eee8"), "heal": Color("b7ed8b"),
	"brace": Color("f6b872"), "mist": Color("b9c9f9"),
	"power_shot": Color("ffdd7e"), "chain": Color("efb6e1"), "counter": Color("ffb072"),
	"dust": Color("d8c49a"), "leaf_hit": Color("b7d98a"), "spore": Color("d9b57a"),
	"splash": Color("8fd8d2"), "seal_hit": Color("f4d79a"), "chime": Color("ffe08a"),
	"mend": Color("c6eaa0"), "strike": Color("f2dcc0"),
	"enemy_contact": Color("fff3d3"),
}
const NAMES := {
	"attack_up": "攻速提升", "attack_down": "攻速降低",
	"move_up": "移速提升", "move_down": "移速降低",
	"frozen": "冻结", "held": "定身", "shield": "护盾", "brace": "固守",
}
const MAX_BURSTS := 32
const MAX_SHOTS := 14
# One landed burst owns all three wavefronts (seconds in the combat clock).
const SPORE_DURATION := .52
const SPORE_PULSE_DELAYS := [0.0, .083, .166]
const SPORE_PULSE_SPAN := .315
const SPORE_PULSE_WEIGHT := [1.0, .89, .75]
const IMPACT_STYLES := ["dust", "leaf_hit", "spore", "splash", "seal_hit", "chime", "mend", "strike", "enemy_contact"]
const STYLE_BUDGET := {"shield_hit": 4, "thaw": 4, "dust": 5, "leaf_hit": 4, "spore": 4, "spore_footprint": 4, "splash": 3,
	"seal_hit": 3, "chime": 3, "mend": 3, "strike": 4, "enemy_contact": 4}
const SHOT_STYLES := {
	"longneck": "leaf", "deepseek": "water", "claude": "paper",
	"mushroom": "spore", "healer": "mend", "fog": "mist",
}
var bursts: Array[Dictionary] = []
var shots: Array[Dictionary] = []
var reduced_motion := false
var custom_projectile_skin := ""
var _shot_seq := 0
var spore_floor:Node2D
static var spore_feather:GradientTexture2D

func setup_spore_floor(actor_layer:Node2D) -> void:
	# One dormant underlay per board. Only the landing rim goes behind real
	# sprites/health bars; the projectile and all prior effects keep their layer.
	spore_floor=Node2D.new()
	spore_floor.name="MushroomLandingSoil"
	var board:=actor_layer.get_parent()
	board.add_child(spore_floor)
	board.move_child(spore_floor,actor_layer.get_index())
	spore_floor.draw.connect(draw_spore_ground)

func redraw_spore_ground() -> void:
	if is_instance_valid(spore_floor):spore_floor.queue_redraw()

func draw_spore_ground() -> void:
	for burst in bursts:
		if burst.style!="spore_footprint":continue
		var p:float=burst.time/burst.seconds
		var opacity:=1.0-smoothstep(.52,1.0,p)
		if opacity>=.025:spore_footprint(spore_floor,burst.point,burst.radius,p,opacity)


static func statuses(entity: Dictionary, tick: int) -> Array[String]:
	var result: Array[String] = []
	if entity.get("freeze_until", 0) > tick: result.append("frozen")
	if entity.get("control_until", 0) > tick: result.append("held")
	if entity.get("move_up_until", 0) > tick: result.append("move_up")
	if entity.get("slow", 0.0) > 0.0: result.append("move_down")
	if entity.get("buff_until", 0) > tick: result.append("attack_up")
	if entity.get("attack_slow_until", 0) > tick: result.append("attack_down")
	if entity.get("shield", 0) > 0: result.append("shield")
	if entity.get("brace_until", 0) > tick: result.append("brace")
	return result

func cast(style: String, at: Vector2, radius: float, targets: Array = [], seconds: float = .68, warning: bool = false, source: int = -1, elapsed: float = 0.0) -> void:
	# A high-frequency style keeps its own small budget so one busy lane can
	# never starve a skill cue somewhere else on the field.
	var cap: int = STYLE_BUDGET.get(style, MAX_BURSTS)
	if cap < MAX_BURSTS:
		var live := 0
		for burst in bursts:
			if burst.style == style and not burst.warning:
				live += 1
				if live >= cap: return
	if bursts.size() >= MAX_BURSTS:
		var index := bursts.find_custom(func(burst): return not burst.warning)
		if index < 0:
			return
		if bursts[index].style=="spore_footprint":redraw_spore_ground()
		bursts.remove_at(index)
	bursts.append({"style": style, "point": at, "radius": radius, "targets": targets,
		"time": elapsed, "seconds": seconds, "warning": warning, "source": source})
	if style=="spore_footprint":redraw_spore_ground()
	queue_redraw()

func has_warning(source: int) -> bool:
	return bursts.any(func(burst): return burst.warning and burst.source==source)

func end_warning(source: int) -> void:
	bursts = bursts.filter(func(burst): return not burst.warning or burst.source != source)
	queue_redraw()

func launch(style: String, from: Vector2, to: Vector2, seconds: float = .2, arc: float = 16.0) -> void:
	if style not in ["leaf", "water", "paper", "spore", "mend", "mist"]:
		return
	if shots.size() >= MAX_SHOTS:
		shots.pop_front()
	var lift := arc
	if style == "spore": lift = maxf(arc, 26.0)
	elif style == "paper": lift = maxf(arc, 20.0)
	_shot_seq += 1
	shots.append({"style": style, "from": from, "to": to, "time": 0.0,
		"seconds": maxf(.09, seconds), "arc": lift * (.45 if reduced_motion else 1.0), "seq": _shot_seq})
	queue_redraw()

func launch_spore(from:Vector2, ground:Vector2, seconds:float, radius:float, actor:int, tick:int) -> void:
	launch("spore",from,ground,seconds)
	var shot:Dictionary=shots[-1]
	shot.splash_radius=radius
	shot.splash_source=actor
	shot.splash_tick=tick
	shot.splash_landed=false

func confirm_spore(actor:int, tick:int) -> void:
	for i in range(shots.size()-1,-1,-1):
		var shot:=shots[i]
		if shot.get("splash_source",-2)==actor and shot.get("splash_tick",-2)==tick:
			shot.splash_landed=true
			return

func shot_point(shot: Dictionary, progress: float) -> Vector2:
	var from: Vector2 = shot.from
	var to: Vector2 = shot.to
	var control := (from + to) * .5 - Vector2(0, shot.arc)
	var t := clampf(progress, 0.0, 1.0)
	return from.lerp(control, t).lerp(control.lerp(to, t), t)

func advance(delta: float) -> void:
	# In-place expiry: this runs every frame during a wave, so no temporary
	# arrays are built and nothing is allocated per frame.
	if shots.is_empty() and bursts.is_empty():return
	var floor_dirty:=false
	var index := bursts.size() - 1
	while index >= 0:
		if bursts[index].style=="spore_footprint":floor_dirty=true
		bursts[index].time += delta
		if bursts[index].time >= bursts[index].seconds:
			bursts.remove_at(index)
		index -= 1
	index=shots.size()-1
	while index>=0:
		var s:=shots[index]
		s.time+=delta
		if s.time>=s.seconds:
			if s.get("splash_landed",false):
				var age:float=s.time-s.seconds
				if age<SPORE_DURATION:cast("spore_footprint",s.to,s.splash_radius,[],SPORE_DURATION,false,s.splash_source,age)
			shots.remove_at(index)
		index-=1
	if floor_dirty:redraw_spore_ground()
	queue_redraw()

func _draw() -> void:
	for burst in bursts:
		var progress: float = burst.time / burst.seconds
		var motion: float = .66 if reduced_motion else progress
		var opacity: float = 1.0 - smoothstep(.52, 1.0, progress)
		if opacity<.025:continue
		if burst.style=="spore_footprint":
			if not is_instance_valid(spore_floor):spore_footprint(self,burst.point,burst.radius,progress,opacity)
			continue
		if burst.style in ["thaw", "shield_hit"]:
			Particles.release(self,burst.style,burst.point,motion,opacity)
			continue
		var color: Color = COLORS[burst.style]
		var ring: float = burst.radius
		if burst.warning:
			var point: Vector2 = burst.point
			var footprint := Vector2(ring,ring*.73)
			CombatMarks.wash(self,point,footprint,color,.48)
			if burst.style == "move_up":
				CombatMarks.speed_lines(self,point,footprint,Color("39778c"),.90,motion)
			else:
				CombatMarks.dabs(self,point,footprint,color,.82,6,.52)
			var start := point + Vector2(-ring*.40,9)
			var meter := Vector2(ring*.80,0)
			draw_line(start,start+meter,Color(.28,.26,.21,.72),3.1,true)
			draw_line(start,start+meter*maxf(.035,progress),Color(color,.96),1.8,true)
			draw_symbol(self, point - Vector2(0, 12), burst.style, color)
			continue
		if burst.style in ["shield","attack_up","attack_down","frozen"]:
			Particles.transfer(self,burst,motion,opacity)
			continue
		if burst.style == "move_up" or (burst.style == "heal" and not burst.targets.is_empty()):
			support_trail(burst, motion, opacity)
			continue
		if burst.style in IMPACT_STYLES:
			impact(burst.point, ring, burst.style, motion, opacity)
			continue
		field(burst.point, ring, burst.style, motion, opacity)
		for target in burst.targets:
			var destination := Vector2(target[0], target[1])
			if destination.distance_squared_to(burst.point) > 2:
				var start: Vector2 = burst.point - Vector2(0, 28)
				var finish := destination - Vector2(0, 20)
				var joint := start.lerp(finish, .5) - Vector2(0, 17)
				var path := PackedVector2Array()
				for i in range(19):
					var step := float(i) / 18
					path.append(start.lerp(joint, step).lerp(joint.lerp(finish, step), step))
				draw_polyline(path, Color(color, .17 * opacity), 8, true)
				draw_polyline(path, Color(color, .82 * opacity), 2, true)
				var spark := path[mini(18, roundi(motion * 32))]
				draw_circle(spark, 3.5, Color("fff8df", opacity), true, -1, true)
			field(destination, 25.0, burst.style, motion, opacity)
	for shot in shots:
		if shot.time >= shot.seconds:
			continue
		draw_shot(shot)

# A reusable radial alpha ramp: transparent interior and perimeter, never a
# wash on the board. Its absolute feather grows with the expanding ring.
static func spore_ink() -> GradientTexture2D:
	if spore_feather==null:
		var ink:=Gradient.new()
		ink.offsets=PackedFloat32Array([0.0,.80,.857,.892,.922,.953,.977,1.0])
		ink.colors=PackedColorArray([
			Color("c59864",0.0),Color("c59864",0.0),Color("c59864",.16),Color("b17a50",.60),
			Color("fff0c5",.85),Color("f0cc96",.38),Color("f0cc96",.10),Color("f0cc96",0.0)
		])
		spore_feather=GradientTexture2D.new()
		spore_feather.width=192
		spore_feather.height=192
		spore_feather.fill=GradientTexture2D.FILL_RADIAL
		spore_feather.fill_from=Vector2(.5,.5)
		spore_feather.fill_to=Vector2(1.0,.5)
		spore_feather.gradient=ink
	return spore_feather

static func spore_wave_phase(elapsed:float, wave:int) -> float:
	return (elapsed-float(SPORE_PULSE_DELAYS[wave]))/SPORE_PULSE_SPAN

static func spore_wave_radius(phase:float) -> float:
	var t:=clampf(phase,0,1)
	return lerpf(.10,1.0,t*(1.75-.75*t))

static func spore_wave_alpha(phase:float) -> float:
	return smoothstep(0.0,.12,phase) * (1.0-smoothstep(.14,1.0,phase))

func spore_footprint(surface:Node2D, at: Vector2, radius:float, progress:float, opacity:float) -> void:
	var ramp:=spore_ink()
	if reduced_motion:
		# One stationary feather, not three flashing wavefronts.
		var size:=Vector2.ONE*radius
		surface.draw_texture_rect(ramp,Rect2(at-size,size*2),false,Color(1,1,1,.72*opacity))
		return
	var elapsed:=progress*SPORE_DURATION
	for wave in SPORE_PULSE_DELAYS.size():
		var p:=spore_wave_phase(elapsed,wave)
		if p<=0.0 or p>=1.0:continue
		var fraction:=spore_wave_radius(p)
		var reach:=radius*fraction
		var alpha:=spore_wave_alpha(p)*float(SPORE_PULSE_WEIGHT[wave])*opacity
		if alpha<.025:continue
		var size:=Vector2.ONE*reach
		surface.draw_texture_rect(ramp,Rect2(at-size,size*2),false,Color(1,1,1,alpha))
		# A narrow stroke at takeoff reads like pressure on soil. Let it
		# disappear first, leaving only the broad soft edge at the perimeter.
		var core:=alpha*(1.0-smoothstep(.24,.69,fraction))
		if core>.03:
			surface.draw_arc(at,reach*.918,0,TAU,34,Color("a96e46",.64*core),2.0,true)
	for j in 3:
		var mote_phase:=elapsed/.25
		if mote_phase>=1.0:break
		var dir:=Vector2.from_angle(j*2.09+.35+sin(j*3.2+.8)*.31)
		var mote:=at+dir*radius*(.11+(.28+.08*(j%2))*mote_phase)-Vector2(0,(4+2*j)*sin(mote_phase*PI))
		var mote_alpha:=.87*(1.0-smoothstep(.15,1.0,mote_phase))
		surface.draw_circle(mote,2.25,Color("b88050",mote_alpha),true,-1,true)
		surface.draw_circle(mote-Vector2(.4,.5),1.05,Color("fff0c5",mote_alpha),true,-1,true)

func impact(point: Vector2, radius: float, style: String, time: float, opacity: float) -> void:
	var tint: Color = COLORS[style]
	var reach := radius * (.55 + .85 * ease(time, .45))
	match style:
		"enemy_contact", "strike":
			var edge := radius * (.62 + .55 * ease(time,.48))
			draw_arc(point,edge,-2.68,-.82,17,Color("bb6634",.72 * opacity),3.6,true)
			draw_arc(point,edge,-2.68,-.82,17,Color("fff3bf",opacity),1.9,true)
			for i in 3:
				var tip := point + Vector2.from_angle(-2.66 + i * 1.04) * (edge + 5 + i)
				Particles.glint(self,tip,(7 - i) * (1 - time * .5),Color("ffbb48"),opacity)
		"dust":
			for i in 5:
				var at := point + Vector2((i - 2) * reach * .52, -time * (8 + 4 * (i % 3)))
				draw_circle(at, (4 + i % 3) * (1 - time * .5), Color("dfc794", .62 * opacity),true,-1,true)
				draw_arc(at, 3,-2.8,-.7,9,Color("fff4d3",opacity * .75),1.4,true)
		"leaf_hit":
			for i in 3:
				var angle := -2.84 + i * 1.22
				var at := point + Vector2.from_angle(angle) * reach + Vector2(0,14 * time * time)
				sprout_leaf(self,at,Vector2.from_angle(angle + time * 3) * (10 - i),opacity)
		"spore", "splash":
			var water := style == "splash"
			for i in 5:
				var direction := Vector2.from_angle(-2.9 + i * .65)
				var at := point + direction * reach * (1 + .22 * (i % 2))
				at.y += 21 * time * time if water else -6 * time
				var r := (3.7 - time) if i % 2 == 0 else 2.4
				draw_circle(at, r, Color("4295a2" if water else "995a39",opacity),true,-1,true)
				draw_circle(at, r - .9, Color("9bf0f7" if water else "ffc079",opacity),true,-1,true)
				draw_circle(at - Vector2(.7,1), .96,Color("fffbe1",opacity),true,-1,true)
		"seal_hit":
			for i in 4:
				var angle := i * PI * .5 + .55
				var at := point + Vector2.from_angle(angle) * reach
				draw_set_transform(at,angle + time * 4,Vector2.ONE)
				draw_rect(Rect2(-3,-4,6,8),Color("fff1bc",opacity))
				draw_line(Vector2(-2,-2),Vector2(2,-2),Color("b85739",opacity),1.5,true)
				draw_set_transform(Vector2.ZERO)
		"chime":
			for side in [-1,1]:
				Particles.note(self,point + Vector2(side * reach,-time * 17),tint,opacity,false)
		"mend":
			var at := point - Vector2(0,reach * .7 + time * 10)
			draw_circle(at,8,Color("4e8448",.85 * opacity),true,-1,true)
			draw_symbol(self,at,"heal",Color("f3ffce",opacity))
			for side in [-1,1]:
				sprout_leaf(self,at + Vector2(side * 9,5),Vector2(side * 7,-6),opacity)

func draw_shot(shot: Dictionary) -> void:
	var progress: float = clampf(shot.time / shot.seconds, 0.0, 1.0)
	var head := shot_point(shot, progress)
	var ahead := shot_point(shot, minf(1.0, progress + .04))
	var heading := head.angle_to_point(ahead) if head.distance_squared_to(ahead) > .01 else 0.0
	var tint: Color = {"leaf": Color("c8e39a"), "water": Color("8fe2dc"),
		"paper": Color("f7e3ae"), "spore": Color("dcbe8d"),
		"mend": Color("cdeeae"), "mist": Color("dbe6e4")}[shot.style]
	var fade := 1.0 - smoothstep(.86, 1.0, progress)
	if BattleFlair18.draw_custom_shot(self, custom_projectile_skin, shot, head, heading, progress, fade, int(shot.get("seq", 0))):
		return
	for index in range(1, 4):
		var back := clampf(progress - index * .045, 0.0, 1.0)
		var point := shot_point(shot, back)
		draw_circle(point, 2.9 - index * .55, Color(tint, (.42 - index * .1) * fade), true, -1, true)
	match shot.style:
		"leaf":
			var axis := Vector2.from_angle(heading) * 13
			sprout_leaf(self,head - axis * .5,axis,fade)
		"water":
			draw_circle(head, 4.4, Color(tint, .92 * fade), true, -1, true)
			draw_circle(head + Vector2(-1.2, -1.4), 1.7, Color("f2fffd", .9 * fade), true, -1, true)
			draw_arc(head, 6.4, heading + PI * .4, heading + PI * 1.5, 12, Color(tint, .5 * fade), 1.6, true)
		"paper":
			draw_set_transform(head, progress * 6.4, Vector2.ONE)
			draw_rect(Rect2(-4.2, -5.2, 8.4, 10.4), Color(tint, .95 * fade))
			draw_line(Vector2(-2.4, -2.6), Vector2(2.4, -2.6), Color("c08a4e", .9 * fade), 1.0, true)
			draw_line(Vector2(0, -1.2), Vector2(0, 3.0), Color("c08a4e", .9 * fade), 1.0, true)
			draw_set_transform(Vector2.ZERO)
		"spore":
			draw_circle(head, 4.0, Color(tint, .9 * fade), true, -1, true)
			for index in range(3):
				var wobble := Vector2.from_angle(progress * 9.0 + index * 2.1) * 2.6
				draw_circle(head + wobble, 1.5, Color("f0e2c4", .8 * fade), true, -1, true)
		"mend":
			draw_set_transform(head, progress * 3.0, Vector2.ONE)
			draw_line(Vector2(-3.4, 0), Vector2(3.4, 0), Color(tint, .95 * fade), 2.2, true)
			draw_line(Vector2(0, -3.4), Vector2(0, 3.4), Color(tint, .95 * fade), 2.2, true)
			draw_circle(Vector2.ZERO, 5.6, Color(tint, .2 * fade), true, -1, true)
			draw_set_transform(Vector2.ZERO)
		"mist":
			draw_circle(head, 7.0, Color(tint, .22 * fade), true, -1, true)
			draw_circle(head + Vector2(-4, 2), 4.6, Color(tint, .16 * fade), true, -1, true)

func field(point: Vector2, radius: float, style: String, time: float, opacity: float) -> void:
	var tint: Color = COLORS[style]
	var spread := radius * (.22 + .78 * ease(time, .35))
	if style in ["seal", "brace"]:
		var corners := PackedVector2Array()
		for index in range(7):
			var offset := Vector2.from_angle(PI / 6 + index * TAU / 6) * spread
			corners.append(point + offset * Vector2(1, .68))
		draw_colored_polygon(corners.slice(0, 6), Color(tint, .2 * opacity))
		draw_polyline(corners, Color("78593d", .62 * opacity), 5, true)
		draw_polyline(corners, Color(tint, opacity), 2, true)
	else:
		CombatMarks.wash(self,point,Vector2(spread,spread*.75),tint,.56*opacity)
	match style:
		"tidal":
			for index in range(3):
				var crest := point + Vector2(0,(index-1)*spread*.24)
				var span := spread*(.40+index*.15)
				draw_polyline(PackedVector2Array([crest-Vector2(span,0),crest+Vector2(-span*.46,-4),
					crest+Vector2(span*.07,1),crest+Vector2(span*.47,3),crest+Vector2(span,-2)]),
					Color(tint,.72*opacity),2.1,true)
		"heal":
			for index in range(3):
				draw_symbol(self, point + Vector2((index - 1) * spread * .42, -8.0 - time * 12.0 - index * 4),
					style, Color(tint, opacity))
		"power_shot", "counter":
			for index in range(4):
				var ray := Vector2.from_angle(PI / 4 + index * PI / 2) * spread
				draw_line(point + ray * .55,point + ray * 1.38,Color("fff3ce",opacity),2.6,true)
	for i in range(5):
		var heading := Vector2.from_angle(i * TAU / 5.0 + time * .5)
		var mote := point + heading * spread * Vector2(1, .72)
		mote.y -= time * 13
		Particles.glint(self,mote,3.0 + i % 3,tint,opacity)

# Short, tapered gust with a rolled tip. Also used behind a running enemy.
static func gust(canvas: CanvasItem, origin: Vector2, direction: float, length: float, alpha: float) -> void:
	var stroke := PackedVector2Array()
	for i in 11:
		var t := i * .1
		stroke.append(origin + Vector2(direction * length * t, sin(t * PI) * 2.8))
	var tip := stroke[-1]
	for i in 8:
		var angle := i * .59
		stroke.append(tip + Vector2(direction * sin(angle), cos(angle) - 1) * (3.6 - i * .18))
	canvas.draw_polyline(stroke, Color("367896", .68 * alpha), 3.4, true)
	canvas.draw_polyline(stroke, Color("d5fbff", alpha), 1.85, true)

func support_trail(burst: Dictionary, t: float, opacity: float) -> void:
	var wind: bool = burst.style == "move_up"
	var start: Vector2 = burst.point - Vector2(0, 35)
	var travel := clampf(t * 2.4, 0.0, 1.0)
	for target in burst.targets:
		var end := Vector2(target[0], target[1] - 35)
		var side := signf(end.x - start.x)
		if side == 0: side = 1.0
		var head := start.lerp(end, travel) - Vector2(0, sin(PI * travel) * 17)
		if wind:
			gust(self, head - Vector2(side * 26, 0), side, 27, opacity)
			gust(self, head - Vector2(side * 33, -8), side, 17, opacity * .75)
		else:
			# A single two-tone bud, leaving the face and HP digits clear.
			head += Vector2(15, -8)
			draw_circle(head, 9, Color("fff5a9", .32 * opacity), true, -1, true)
			sprout_leaf(self, head, Vector2(8,-8), opacity)
			sprout_leaf(self, head, Vector2(-6,-4), opacity)

static func sprout_leaf(canvas: CanvasItem, stem: Vector2, axis: Vector2, alpha: float) -> void:
	var width := axis.orthogonal() * .29
	var shape := PackedVector2Array([stem, stem + axis * .22 + width * .85, stem + axis * .55 + width,
		stem + axis, stem + axis * .55 - width, stem + axis * .22 - width * .85, stem])
	canvas.draw_colored_polygon(shape, Color("ace371",alpha))
	canvas.draw_polyline(shape, Color("486937",alpha), 1.2, true)
	canvas.draw_line(stem, stem + axis * .68, Color("f3ffbc",alpha), 1.1, true)

static func movement_mark(canvas: Node2D, active: Array[String], time: float, ground: float, facing: float, running: bool) -> void:
	var base := Vector2(0, ground)
	if "held" in active:
		for side in [-1, 1]:
			var root := base + Vector2(side * 23, 5)
			var vine := PackedVector2Array()
			for i in 15:
				var t := i / 14.0
				vine.append(root + Vector2(-side * (sin(t * TAU) * 4 + 6 * t), -15 * t))
			canvas.draw_polyline(vine, Color("684727"), 4.6, true)
			canvas.draw_polyline(vine, Color("dfb46e"), 2.1, true)
			sprout_leaf(canvas, vine[-1], Vector2(side * 9,-5), 1)
			sprout_leaf(canvas, vine[5], Vector2(-side * 7,-3), 1)
	elif "move_down" in active:
		var pulse := sin(time * 3)
		canvas.draw_set_transform(base, 0, Vector2(1,.27))
		canvas.draw_circle(Vector2.ZERO, 23, Color("8e76be",.27), true,-1,true)
		canvas.draw_arc(Vector2.ZERO, 24 + pulse * 2, -.45, PI + .45, 22, Color("76579e",.9), 4, true)
		canvas.draw_arc(Vector2.ZERO, 20 + pulse * 2, .1, PI - .1, 19, Color("f1dcff"), 3, true)
		canvas.draw_set_transform(Vector2.ZERO)
		for side in [-1,1]:
			canvas.draw_circle(base + Vector2(side * 19,-5 + side * pulse * 2), 3, Color("d7bcf6",.83), true,-1,true)
	elif "move_up" in active and running and not "frozen" in active:
		var flutter := sin(time * 10)
		gust(canvas, base - Vector2(facing * 15, 12 + flutter), -facing, 22 + 3 * flutter, .95)
		gust(canvas, base - Vector2(facing * 19, 4), -facing, 12 - 2 * flutter, .8)

static func draw_statuses(canvas: Node2D, active: Array[String], time: float, height: float, ground: float, facing: float, running: bool, brass_font: Font = null) -> void:
	for index in range(active.size()):
		var kind: String = active[index]
		var point := Vector2((index - (active.size() - 1) * .5) * 21.0, height)
		if brass_font!=null and kind=="attack_down":
			# Only the confirmed, still-live slow receives this target mark. The old HP bar below the guard is never covered.
			canvas.draw_circle(point,9.6,Color("705241"),true,-1,true)
			canvas.draw_circle(point,8.3,Color("ffe5aa"),true,-1,true)
			var baseline:=point+Vector2(-5.5,(brass_font.get_ascent(11)-brass_font.get_descent(11))*.5)
			canvas.draw_string(brass_font,baseline.round(),"慢",HORIZONTAL_ALIGNMENT_LEFT,-1,11,Color("654432"))
			continue
		canvas.draw_circle(point + Vector2(0,1), 9.7, Color("764e37",.42),true,-1,true)
		canvas.draw_circle(point, 9.5, Color("79563e"),true,-1,true)
		canvas.draw_circle(point, 8.4, Color("fff6dc"),true,-1,true)
		canvas.draw_circle(point, 7.2, COLORS[kind].lightened(.28),true,-1,true)
		draw_symbol(canvas, point, kind, COLORS[kind].darkened(.61))
	movement_mark(canvas, active, time, ground, facing, running)
	Particles.status(canvas,active,time,ground)

static func draw_symbol(canvas: Node2D, point: Vector2, style: String, color: Color) -> void:
	match style:
		"move_up", "move_down":
			var tilt := -1 if style == "move_up" else 1
			for dy in [-2, 2]:
				var apex := point + Vector2(0, dy + tilt * 2)
				var foot := point + Vector2(0, dy - tilt)
				canvas.draw_polyline(PackedVector2Array([foot - Vector2(4,0),apex,foot + Vector2(4,0)]), color, 1.9, true)
		"attack_up", "attack_down":
			var sign_y := 1.0 if style.ends_with("up") else -1.0
			canvas.draw_polyline(PackedVector2Array([point + Vector2(-3.8, 0),
				point + Vector2(0, -4.1 * sign_y), point + Vector2(3.8, 0)]), color, 1.6, true)
			canvas.draw_line(point - Vector2(0, 3.5 * sign_y), point + Vector2(0, 4.8 * sign_y), color, 1.4, true)
		"frozen":
			for i in range(3):
				var line := Vector2.from_angle(i * PI / 3.0) * 5.2
				canvas.draw_line(point - line, point + line, color, 1.6, true)
			canvas.draw_circle(point, 2, color, false, 1.0, true)
		"heal":
			canvas.draw_line(point - Vector2(5, 0), point + Vector2(5, 0), color, 2.1, true)
			canvas.draw_line(point - Vector2(0, 5), point + Vector2(0, 5), color, 2.1, true)
		"brace":
			for x in [-3, 0, 3]: canvas.draw_line(point + Vector2(x,-4),point + Vector2(x,4),color,1.8,true)
		"held":
			canvas.draw_arc(point - Vector2(0,1), 3.1, PI, TAU, 10, color, 1.6, true)
			canvas.draw_rect(Rect2(point - Vector2(4,1), Vector2(8,5)), color)
			canvas.draw_circle(point + Vector2(0,1), 1, Color("ffedbb"))
		_:
			var shield_shape := PackedVector2Array([point + Vector2(-4, -4), point + Vector2(4, -4),
				point + Vector2(3.5, 2), point + Vector2(0, 5), point + Vector2(-3.5, 2), point + Vector2(-4, -4)])
			canvas.draw_polyline(shield_shape, color, 1.5, true)
