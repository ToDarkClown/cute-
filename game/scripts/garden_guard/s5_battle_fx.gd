extends Node2D

const CombatMarks = preload("res://scripts/garden_guard/s7_4_combat_marks.gd")

const COLORS := {
	"attack_up": Color("ffd15c"), "attack_down": Color("e49bc3"),
	"move_up": Color("9ce988"), "move_down": Color("bdb9ff"),
	"frozen": Color("a6eeff"), "held": Color("efbf76"),
	"shield": Color("ffe9a9"), "seal": Color("fce0a0"),
	"tidal": Color("80eee8"), "heal": Color("b7ed8b"),
	"brace": Color("f6b872"), "mist": Color("b9c9f9"),
	"power_shot": Color("ffdd7e"), "chain": Color("efb6e1"), "counter": Color("ffb072"),
	"dust": Color("d8c49a"), "leaf_hit": Color("b7d98a"), "spore": Color("d9b57a"),
	"splash": Color("8fd8d2"), "seal_hit": Color("f4d79a"), "chime": Color("ffe08a"),
	"mend": Color("c6eaa0"), "strike": Color("f2dcc0"),
	"enemy_contact": Color("fff3d3"), "whistle_impact": Color("ffe4a4"),
}
const NAMES := {
	"attack_up": "攻速提升", "attack_down": "攻速降低",
	"move_up": "移速提升", "move_down": "移速降低",
	"frozen": "冻结", "held": "定身", "shield": "护盾", "brace": "固守",
}
const MAX_BURSTS := 32
const MAX_SHOTS := 14
const IMPACT_STYLES := ["dust", "leaf_hit", "spore", "splash", "seal_hit", "chime", "mend", "strike", "enemy_contact", "whistle_impact"]
const STYLE_BUDGET := {"dust": 5, "leaf_hit": 4, "spore": 4, "splash": 3,
	"seal_hit": 3, "chime": 3, "mend": 3, "strike": 4, "enemy_contact": 4, "whistle_impact": 1}
const SHOT_STYLES := {
	"longneck": "leaf", "deepseek": "water", "claude": "paper",
	"mushroom": "spore", "healer": "mend", "fog": "mist",
}
var bursts: Array[Dictionary] = []
var shots: Array[Dictionary] = []
var reduced_motion := false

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
		bursts.remove_at(index)
	bursts.append({"style": style, "point": at, "radius": radius, "targets": targets,
		"time": elapsed, "seconds": seconds, "warning": warning, "source": source})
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
	shots.append({"style": style, "from": from, "to": to, "time": 0.0,
		"seconds": maxf(.09, seconds), "arc": lift * (.45 if reduced_motion else 1.0)})
	queue_redraw()

func shot_point(shot: Dictionary, progress: float) -> Vector2:
	var from: Vector2 = shot.from
	var to: Vector2 = shot.to
	var control := (from + to) * .5 - Vector2(0, shot.arc)
	var t := clampf(progress, 0.0, 1.0)
	return from.lerp(control, t).lerp(control.lerp(to, t), t)

func advance(delta: float) -> void:
	# In-place expiry: this runs every frame during a wave, so no temporary
	# arrays are built and nothing is allocated per frame.
	var index := shots.size() - 1
	while index >= 0:
		shots[index].time += delta
		if shots[index].time >= shots[index].seconds:
			shots.remove_at(index)
		index -= 1
	if bursts.is_empty():
		return
	index = bursts.size() - 1
	while index >= 0:
		bursts[index].time += delta
		if bursts[index].time >= bursts[index].seconds:
			bursts.remove_at(index)
		index -= 1
	queue_redraw()

func _draw() -> void:
	for burst in bursts:
		var progress: float = burst.time / burst.seconds
		var motion: float = .66 if reduced_motion else progress
		var opacity: float = 1.0 - smoothstep(.52, 1.0, progress)
		if opacity<.025:continue
		var color: Color = COLORS[burst.style]
		var ring: float = burst.radius
		if burst.warning:
			var point: Vector2 = burst.point
			var footprint := Vector2(ring,ring*.73)
			CombatMarks.wash(self,point,footprint,color,.48)
			if burst.style == "move_up":
				CombatMarks.speed_lines(self,point,footprint,Color("5e764b"),.90,motion)
			else:
				CombatMarks.dabs(self,point,footprint,color,.82,6,.52)
			var start := point + Vector2(-ring*.40,9)
			var meter := Vector2(ring*.80,0)
			draw_line(start,start+meter,Color(.28,.26,.21,.72),3.1,true)
			draw_line(start,start+meter*maxf(.035,progress),Color(color,.96),1.8,true)
			draw_symbol(self, point - Vector2(0, 12), burst.style, color)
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

func impact(point: Vector2, radius: float, style: String, time: float, opacity: float) -> void:
	var tint: Color = COLORS[style]
	var reach := radius * (.55 + .85 * ease(time, .45))
	match style:
		"enemy_contact":
			# Brief broken edges leave the struck character readable.
			var spread := radius * (.38 + .60 * ease(time, .50))
			for angle in [-2.38, -1.46, -.55]:
				var ray := Vector2.from_angle(angle)
				var start := point + ray * spread
				var tip := start + ray * (8.5 * (1.0 - .55 * time))
				draw_line(start + Vector2(0, 1), tip + Vector2(0, 1), Color(.22, .20, .11, .78 * opacity), 4.2, true)
				draw_line(start, tip, Color(tint, opacity), 2.2, true)
		"whistle_impact":
			# Two outward breaths focus one target. Keep the centre clear.
			for i in range(2):
				var beat := clampf((time - i * .18) / .72, 0, 1)
				var edge := radius * (.42 + .76 * ease(beat, .45))
				var alpha := (.5 + .5 * smoothstep(.0, .13, beat)) * (1.0 - smoothstep(.52, 1.0, beat))
				if i > 0 and time < .18:
					alpha = 0.0
				for angle in [-2.65, .52]:
					draw_arc(point, edge, angle, angle + 1.03, 20, Color(.22, .24, .14, alpha * opacity), 5.2 - i, true)
					draw_arc(point, edge, angle, angle + 1.03, 20, Color(tint, alpha * opacity), 2.5 - i * .6, true)
			for i in range(3):
				var ray := Vector2.from_angle(-2.4 + i * .86)
				var tip := point + ray * radius * (.7 + time * .45)
				draw_line(tip - ray * 7, tip, Color(tint, .85 * (1.0 - time) * opacity), 2.4, true)
		"dust":
			CombatMarks.wash(self,point,Vector2(reach*.78,reach*.49),tint,.42*opacity)
			for index in range(6):
				var angle := TAU * index / 6.0 + .4
				var tip := point + Vector2.from_angle(angle) * reach * (1.0 + .25 * (index % 2))
				draw_line(point + Vector2.from_angle(angle) * reach * .35,
					tip, Color(tint, .55 * opacity), 2.2, true)
		"strike":
			CombatMarks.wash(self,point,Vector2(reach*.69,reach*.51),tint,.47*opacity)
			draw_arc(point, reach, -2.5, -.55, 18, Color("fff6e2", .9 * opacity), 3.0, true)
			for index in range(4):
				var angle2 := -2.9 + index * .55
				var tip2 := point + Vector2.from_angle(angle2) * reach * 1.25
				draw_line(point + Vector2.from_angle(angle2) * reach * .5, tip2,
					Color(tint, .62 * opacity), 2.0, true)
		"leaf_hit":
			CombatMarks.wash(self,point,Vector2(reach*.8,reach*.52),tint,.30*opacity)
			for index in range(4):
				var angle3 := TAU * index / 4.0 + time * 1.4
				var at := point + Vector2.from_angle(angle3) * reach * (.5 + .5 * time)
				draw_set_transform(at, angle3 + time * 2.2, Vector2(.62, 1.0))
				draw_colored_polygon(PackedVector2Array([Vector2(-4.5, 0), Vector2(0, -3.4),
					Vector2(4.5, 0), Vector2(0, 3.4)]), Color(tint, .8 * opacity))
				draw_set_transform(Vector2.ZERO)
		"spore":
			for index in range(7):
				var angle4 := TAU * index / 7.0 + .7
				var at2 := point + Vector2.from_angle(angle4) * reach * (.4 + .62 * time)
				at2.y -= time * 6
				draw_circle(at2, 2.6 * (1.0 - time * .5), Color(tint, .72 * opacity), true, -1, true)
			CombatMarks.wash(self,point,Vector2(reach*.58,reach*.40),tint,.32*opacity)
		"splash":
			CombatMarks.wash(self,point,Vector2(reach*.86,reach*.44),tint,.50*opacity)
			for index in range(6):
				var angle5 := -PI * .5 + (index - 2.5) * .46
				var at3 := point + Vector2.from_angle(angle5) * reach * (.3 + .8 * time)
				at3.y += 26.0 * time * time
				draw_circle(at3, 2.2, Color("e8fbf7", .8 * opacity), true, -1, true)
		"seal_hit":
			for index in range(6):
				var angle6 := TAU * index / 6.0 - .3
				var ray := Vector2.from_angle(angle6)
				draw_line(point + ray * reach * .2, point + ray * reach * .9,
					Color(tint, .78 * opacity), 1.8, true)
			CombatMarks.dabs(self,point,Vector2(reach*.72,reach*.52),Color("fff4d6"),.80*opacity,4,.35)
		"chime":
			for index in range(2):
				draw_arc(point, reach * (.5 + index * .42), -.9, .9,
					18, Color(tint, (.66 - index * .2) * opacity), 3.0 - index, true)
			for index in range(3):
				var at4 := point + Vector2((index - 1) * reach * .42, -reach * .5 - time * 10)
				draw_circle(at4, 2.0, Color("fff2c9", .85 * opacity), true, -1, true)
		"mend":
			for index in range(3):
				var at5 := point + Vector2((index - 1) * reach * .3, -reach * .35 - time * 12 - index * 3)
				draw_line(at5 - Vector2(3.2, 0), at5 + Vector2(3.2, 0), Color(tint, .9 * opacity), 2.0, true)
				draw_line(at5 - Vector2(0, 3.2), at5 + Vector2(0, 3.2), Color(tint, .9 * opacity), 2.0, true)
			CombatMarks.wash(self,point,Vector2(reach*.56,reach*.39),tint,.28*opacity)

func draw_shot(shot: Dictionary) -> void:
	var progress: float = clampf(shot.time / shot.seconds, 0.0, 1.0)
	var head := shot_point(shot, progress)
	var ahead := shot_point(shot, minf(1.0, progress + .04))
	var heading := head.angle_to_point(ahead) if head.distance_squared_to(ahead) > .01 else 0.0
	var tint: Color = {"leaf": Color("c8e39a"), "water": Color("8fe2dc"),
		"paper": Color("f7e3ae"), "spore": Color("dcbe8d"),
		"mend": Color("cdeeae"), "mist": Color("dbe6e4")}[shot.style]
	var fade := 1.0 - smoothstep(.86, 1.0, progress)
	for index in range(1, 4):
		var back := clampf(progress - index * .045, 0.0, 1.0)
		var point := shot_point(shot, back)
		draw_circle(point, 2.9 - index * .55, Color(tint, (.42 - index * .1) * fade), true, -1, true)
	match shot.style:
		"leaf":
			draw_set_transform(head, heading, Vector2(1.0, .8))
			var leaf := PackedVector2Array([Vector2(-6.5, 0), Vector2(-1, -3.4),
				Vector2(6.5, 0), Vector2(-1, 3.4)])
			draw_colored_polygon(leaf, Color(tint, .95 * fade))
			draw_line(Vector2(-5.2, 0), Vector2(5.2, 0), Color("7d9c53", .9 * fade), 1.2, true)
			draw_set_transform(Vector2.ZERO)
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
	if style in ["seal", "shield", "brace"]:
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
		"move_up":
			CombatMarks.speed_lines(self,point,Vector2(spread,spread*.75),tint,.92*opacity,time)
		"tidal":
			for index in range(3):
				var crest := point + Vector2(0,(index-1)*spread*.24)
				var span := spread*(.40+index*.15)
				draw_polyline(PackedVector2Array([crest-Vector2(span,0),crest+Vector2(-span*.46,-4),
					crest+Vector2(span*.07,1),crest+Vector2(span*.47,3),crest+Vector2(span,-2)]),
					Color(tint,.72*opacity),2.1,true)
		"attack_up", "attack_down":
			for side in [-1, 1]:
				var tip := point + Vector2(side * spread * .45, -8.0 - time * 12.0)
				draw_symbol(self, tip, style, Color(tint, opacity))
		"frozen":
			for index in range(6):
				var ray := Vector2.from_angle(index * TAU / 6 - PI / 2) * spread
				draw_line(point + ray * .24, point + ray * .59, Color(tint, .73 * opacity), 2, true)
				draw_symbol(self, point + ray * .8, style, Color("d7f6ff", opacity))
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
		var width := (2.5 + (i % 3)) * opacity
		draw_colored_polygon(PackedVector2Array([mote - Vector2(0, width * 1.8), mote + Vector2(width, 0),
			mote + Vector2(0, width * 1.8), mote - Vector2(width, 0)]), Color(tint, opacity))

static func draw_statuses(canvas: Node2D, active: Array[String], time: float, height: float, ground: float) -> void:
	for index in range(active.size()):
		var kind: String = active[index]
		var tint: Color = COLORS[kind]
		var point := Vector2((index - (active.size() - 1) * .5) * 21.0, height)
		canvas.draw_circle(point, 9.3, Color("3a382e"), true, -1, true)
		canvas.draw_circle(point, 8.2, tint, false, 1.2, true)
		draw_symbol(canvas, point, kind, tint)
	if "move_up" in active or "move_down" in active or "held" in active:
		var kind := "held" if "held" in active else "move_down" if "move_down" in active else "move_up"
		var tint: Color = COLORS[kind]
		for i in range(3):
			var angle := i * TAU / 3.0 + time * (2.2 if kind == "move_up" else -.8)
			var heel := Vector2(cos(angle) * 23, ground + sin(angle) * 6)
			canvas.draw_line(heel - Vector2(5, 0), heel + Vector2(4, 0), Color(tint, .85), 2.5, true)
	if "frozen" in active:
		var ice: Color = COLORS.frozen
		for side in [-1, 1]:
			var foot := Vector2(side * 21, ground + 4)
			var tip := foot + Vector2(side * 6, -24 - 4 * (side + 1))
			var shape := PackedVector2Array([foot - Vector2(side * 8, 0), tip, foot + Vector2(side * 10, 0)])
			canvas.draw_colored_polygon(shape, Color(ice, .6))
			shape.append(shape[0])
			canvas.draw_polyline(shape, Color("4e909e", .86), 3.1, true)
			canvas.draw_polyline(shape, Color("e5fbff"), 1.3, true)
			canvas.draw_line(tip,foot+Vector2(side*2,0),Color("d9f9ff"),1.5,true)
	if "shield" in active:
		var center := Vector2(0, -27)
		for side in [-1, 1]:
			var angle: float = 0.0 if side == 1 else PI
			canvas.draw_arc(center, 33, angle - .74, angle + .74, 24, Color("fce3a3", .45), 5, true)
			canvas.draw_arc(center, 33, angle - .68, angle + .68, 24, Color("fff1be"), 1.7, true)

static func draw_symbol(canvas: Node2D, point: Vector2, style: String, color: Color) -> void:
	match style:
		"attack_up", "attack_down", "move_up", "move_down":
			var sign_y := 1.0 if style.ends_with("up") else -1.0
			var x_scale := 1.0 if style.begins_with("attack") else .55
			for x in ([0.0] if x_scale == 1.0 else [-3.1, 3.1]):
				var origin := point + Vector2(x, 0)
				canvas.draw_polyline(PackedVector2Array([origin + Vector2(-3.8 * x_scale, 0),
					origin + Vector2(0, -4.1 * sign_y), origin + Vector2(3.8 * x_scale, 0)]), color, 1.6, true)
				canvas.draw_line(origin + Vector2(0, -3.5 * sign_y), origin + Vector2(0, 4.8 * sign_y), color, 1.4, true)
		"frozen":
			for i in range(3):
				var line := Vector2.from_angle(i * PI / 3.0) * 5.2
				canvas.draw_line(point - line, point + line, color, 1.6, true)
			canvas.draw_circle(point, 2, color, false, 1.0, true)
		"heal":
			canvas.draw_line(point - Vector2(5, 0), point + Vector2(5, 0), color, 2.1, true)
			canvas.draw_line(point - Vector2(0, 5), point + Vector2(0, 5), color, 2.1, true)
		"held":
			for side in [-1, 1]: canvas.draw_circle(point + Vector2(side * 2.6, 0), 2.9, color, false, 1.25, true)
		_:
			var shield_shape := PackedVector2Array([point + Vector2(-4, -4), point + Vector2(4, -4),
				point + Vector2(3.5, 2), point + Vector2(0, 5), point + Vector2(-3.5, 2), point + Vector2(-4, -4)])
			canvas.draw_polyline(shield_shape, color, 1.5, true)
