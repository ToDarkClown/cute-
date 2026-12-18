extends Node2D
## Readable cues for real ordinary enemy skills. Coordinates follow the *drawn*
## actors and never feed combat. Bosses keep their own life bars and tells.
const INK:=Color("634b3c")
const PAPER:=Color("fff5dc")
const FRAME:=Rect2(8,9,944,520)
const CORNER:=Rect2(0,0,58,63)
const PHASE_HUD:=Rect2(742,0,218,58)
const MAX_CUES:=18
const PROFILES := {
	"brass_beetle":["ring",Color("e4b569"),"摇铃","慢一拍"],
	"wind_hare":["wind",Color("99c788"),"集合","快跑"],
	"clover_medic":["heal",Color("aece89"),"招来叶药","治疗"],
	"herb_snail":["heal",Color("b7c895"),"备药","回春"],
	"frost_moth":["ice",Color("a9dce4"),"凝霜","冻结"],
	"shell_thrower":["seed",Color("e9c183"),"抬果壳","命中"],
	"chestnut_slinger":["flame",Color("e8a075"),"掂栗子","灼烧"],
	"burrow_mole":["earth",Color("ca9e77"),"打洞","出土"],
	"roller":["charge",Color("e4be91"),"蜷身","冲出"],
	"sprout_slime":["split",Color("b1ce9d"),"裂芽","分出小芽"],
}
const SUPPORTS:=["brass_beetle","wind_hare","clover_medic","herb_snail","frost_moth"]
const LABEL_SHIFTS: Array[Vector2]=[
	Vector2(28,-35),Vector2(-28,-35),Vector2(49,-53),Vector2(-49,-53),Vector2(0,-72),
	Vector2(61,-15),Vector2(-61,-15),Vector2(67,21),Vector2(-67,21),
	Vector2(44,61),Vector2(-44,61),Vector2(0,68),
]
var cues: Dictionary={}
var actor_nodes: Dictionary={}
var crowd_badge: Node2D
var protected: Array[Rect2]=[]
var landed: Array[Rect2]=[]
var font: Font
var reduced:=false
var plate:=StyleBoxFlat.new()

static func pilot(b: Dictionary, actor: String) -> bool:
	match actor:
		"brass_beetle":return b.get("level")=="G022" and b.get("wave")==1
		"wind_hare":return b.get("level")=="G008" and b.get("wave")==2 and b.get("campaign_snapshot",{}).get("level",{}).get("content_revision",0)==7
		"clover_medic":return b.get("level")=="G041" and b.get("wave")==1 and b.get("clover_triage_revision",0)==1
	return false

static func support(actor: String) -> bool:
	return actor in SUPPORTS

func _init() -> void:
	plate.bg_color=PAPER;plate.border_color=INK;plate.set_border_width_all(1);plate.set_corner_radius_all(8)
	plate.shadow_size=1;plate.shadow_color=Color("654b3a55")

func reset() -> void:
	if not cues.is_empty():cues.clear();queue_redraw()

func clear_id(id: int) -> void:
	if cues.erase(id):queue_redraw()

func ingest(event: Dictionary, b: Dictionary) -> bool:
	var actor: String=event.get("actor","")
	if not PROFILES.has(actor):return false
	var id:=int(event.get("source_id",-1))
	if id<0:return false
	var phase: String=event.get("cue_phase",event.get("phase","") if event.kind=="enemy_skill_cue" else "")
	if phase.is_empty():
		phase={"s5_support_warning":"warn","s5_support_cast":"cast","s5_support_interrupt":"cancel"}.get(event.kind,"")
	if phase not in ["warn","cast","cancel","flight","trail"]:return false
	var ids: Array=event.get("target_ids",[]).duplicate()
	var points: Array=event.get("target_points",[]).duplicate()
	var local: bool=event.get("cue_local",false)
	if phase=="cast" and ids.is_empty() and points.is_empty() and not local:
		clear_id(id);return true
	var raw: Variant=event.get("source_position",event.get("origin",event.get("position",[])))
	var origin:=_vector(raw)
	if not origin.is_finite():
		if cues.has(id):origin=cues[id].origin
		else:origin=_actor_pos(id,Vector2.INF)
	if not origin.is_finite():return true
	if phase=="cancel" or (phase=="flight" and actor!="burrow_mole"):
		ids.clear();points.clear()
	var settle: Array=event.get("targets",[]).duplicate()
	if phase=="cancel" or phase=="flight":settle.clear()
	var label: String=event.get("cast_label","")
	if label.is_empty():
		label="打断" if phase=="cancel" else ("投出" if phase=="flight" else str(PROFILES[actor][2+int(phase=="cast")]))
	var tick:=int(b.get("tick",0))
	var duration:=maxi(1,int(event.get("duration",0)))
	# Prevent an unbounded effect layer in presets with many casters.
	if cues.size()>=MAX_CUES and not cues.has(id):cues.erase(cues.keys()[0])
	cues[id]={"phase":phase,"actor":actor,"source_id":id,"origin":origin,"ids":ids,"label":label,
		"age":0.0,"end":tick+duration,"points":points,"settled":settle,"path":event.get("cue_path",[]),"local":local}
	queue_redraw()
	return true

static func _vector(raw: Variant) -> Vector2:
	if raw is Vector2:return raw
	if (raw is Array or raw is PackedFloat32Array) and raw.size()==2:return Vector2(float(raw[0]),float(raw[1]))
	return Vector2.INF

func restore(actor: Dictionary, b: Dictionary, windup: int) -> void:
	if not support(actor.actor) or cues.has(int(actor.id)) or actor.get("cast_targets",[]).is_empty():return
	var at:=_actor_pos(int(actor.id),Vector2.INF)
	if not at.is_finite():return
	var label: String="急救准备" if actor.actor=="clover_medic" and pilot(b,actor.actor) else ""
	ingest({"kind":"s5_support_warning","actor":actor.actor,"source_id":actor.id,"position":at,
		"duration":maxi(1,int(actor.cast_at)-int(b.tick)),"target_ids":actor.cast_targets,"cast_label":label},b)
	if cues.has(actor.id):cues[actor.id].age=maxi(0,windup-(int(actor.cast_at)-int(b.tick)))*.05

func advance(dt: float,relax: bool, tick: int=-1) -> void:
	reduced=relax
	if cues.is_empty():return
	for id in cues.keys():
		var c: Dictionary=cues[id]
		c.age+=dt
		match c.phase:
			"warn":
				if not _live(id) or (tick>=0 and tick>int(c.end)+1):cues.erase(id)
			"trail":
				if c.age>2.5 or (tick>=0 and tick>int(c.end)+1):cues.erase(id)
			"cast":
				if c.age>=.53:cues.erase(id)
			"flight":
				if c.age>=.52:cues.erase(id)
			_:
				if c.age>=.31:cues.erase(id)
	queue_redraw()

func _live(id: int) -> bool:
	var v=actor_nodes.get(id)
	return is_instance_valid(v) and v.visible and not v.is_queued_for_deletion()

func _actor_pos(id: int, fallback: Vector2) -> Vector2:
	if not _live(id):return fallback
	return actor_nodes[id].position

func _draw() -> void:
	if font==null or cues.is_empty():return
	var occupied: Array[Rect2]=[CORNER,PHASE_HUD]
	occupied.append_array(protected)
	var bars: Array[Rect2]=[]
	bars.append_array(protected)
	if is_instance_valid(crowd_badge):
		for box in crowd_badge.boxes:
			occupied.append(box.rect.grow(3));bars.append(box.rect.grow(2))
	for id in actor_nodes:
		if not _live(id):continue
		var node=actor_nodes[id]
		var p: Vector2=node.position
		if not node.show_bar:
			# Includes overhead RegionalBoss/FrostRam name and bar.
			var space:=Rect2(p+Vector2(-81,-145),Vector2(162,163))
			occupied.append(space);bars.append(space)
		elif not node.underground:
			occupied.append(Rect2(p+Vector2(-24,-57),Vector2(48,79)))
			var hp:=Rect2(p+Vector2(-28,8),Vector2(56,15))
			bars.append(hp)
	var an: Array[Dictionary]=[]
	landed.clear()
	for c: Dictionary in cues.values():
		var src:=_actor_pos(c.source_id,c.origin)
		var style: String=PROFILES[c.actor][0]
		var pigment: Color=PROFILES[c.actor][1]
		var crown:=src+Vector2(0,-44)
		if style=="earth":crown=src+Vector2(0,2)
		var w:=maxf(39.,font.get_string_size(c.label,HORIZONTAL_ALIGNMENT_LEFT,-1,12).x+23.)
		var rect:=_safe_tag(crown,w,occupied)
		if not rect.has_area():rect=_safe_tag(crown,19.,occupied)
		if rect.has_area():
			occupied.append(rect.grow(3));landed.append(rect)
			an.append({"c":c,"rect":rect,"crown":crown,"style":style,"pigment":pigment})
		# IDs always win over static points. Only a confirmed impact family can show
		# the final impact position when its target died in the damage tick.
		for i in c.ids.size():
			var id:=int(c.ids[i]);var dst:=_actor_pos(id,Vector2.INF)
			if not dst.is_finite() and c.phase=="cast" and style in ["seed","flame","charge"] and i<c.settled.size():
				dst=_vector(c.settled[i])
			if dst.is_finite():_cue(crown,dst+Vector2(0,-28),style,pigment,c,bars)
		if style=="earth" and not c.path.is_empty():
			for i in c.path.size():
				var d:=_vector(c.path[i])
				if d.is_finite() and _spot(d,bars):_mound(d,1.0 if i==c.path.size()-1 else .66,pigment)
		elif style=="earth" and c.phase=="flight":
			for point in c.points:
				var d:=_vector(point)
				if d.is_finite() and _spot(d,bars):_mound(d,1.0,pigment)
		elif not c.points.is_empty():
			for point in c.points:
				var d:=_vector(point)
				if d.is_finite():_cue(crown,d,style,pigment,c,bars)
		if c.local and c.phase=="cast" and _spot(crown,bars):_motif(crown,Vector2.RIGHT,style,pigment,1.,true)
	for item in an:
		_tag(item,bars)

func _safe_tag(crown: Vector2,w: float, occupied: Array[Rect2]) -> Rect2:
	for delta in LABEL_SHIFTS:
		var p:=crown+delta
		p.x=clampf(p.x,FRAME.position.x+w*.5,FRAME.end.x-w*.5)
		p.y=clampf(p.y,FRAME.position.y+9.,FRAME.end.y-9.)
		var rect:=Rect2((p-Vector2(w*.5,9)).round(),Vector2(w,18))
		var safe:=true
		for obstacle in occupied:
			if rect.grow(1).intersects(obstacle):safe=false;break
		if safe:return rect
	return Rect2()

static func _spot(point: Vector2, bars: Array[Rect2]) -> bool:
	if not FRAME.has_point(point):return false
	for zone in bars:
		if zone.has_point(point):return false
	return true

func _thread(a: Vector2,b: Vector2,pigment: Color,alpha: float,bars: Array[Rect2], width: float=1.6) -> void:
	# Short, masked segments stop behind nearby health bars, goal UI and number badges.
	var delta:=b-a
	var count:=maxi(1,ceili(delta.length()/6.0))
	var start:=Vector2.INF
	for i in range(count):
		var l:=a+delta*(i/float(count))
		var r:=a+delta*((i+1)/float(count))
		if _spot(l,bars) and _spot(l.lerp(r,.5),bars) and _spot(r,bars):
			if not start.is_finite():start=l
			if i==count-1:
				draw_line(start,r,Color(INK,alpha*.7),width+1.2,true)
				draw_line(start,r,Color(pigment,alpha),width,true)
		elif start.is_finite():
			draw_line(start,l,Color(INK,alpha*.7),width+1.2,true)
			draw_line(start,l,Color(pigment,alpha),width,true)
			start=Vector2.INF

func _cue(a: Vector2,b: Vector2,style: String,pig: Color,c: Dictionary,bars: Array[Rect2]) -> void:
	var delta:=b-a
	var len:=delta.length()
	var dir:=delta.normalized() if len>0.5 else Vector2.RIGHT
	if c.phase=="warn":
		# Jitter-free previews: use a shape at the chosen target, not a generic ring of damage.
		if len>23.0:
			var t:=.65 if style in ["heal","ice"] else .42
			var hint:=a+delta*t
			if _spot(hint,bars):_motif(hint,dir,style,pig,.62,false)
		if _spot(b,bars):_motif(b,dir,style,pig,.72,false)
		return
	if c.phase!="cast":return
	var age:=float(c.age)
	var alpha:=clampf((.53-age)/.20,.04,1.)
	var t:=1.0 if reduced else clampf(.26+age*3.9,.26,1.)
	var end:=a+delta*t
	match style:
		"ring","ice":
			if len>=13.:_thread(a,end,pig,alpha,bars)
			for lag in [0.,.16]:
				var front:=clampf(t-float(lag),.06,1.)
				var tip:=a+delta*front
				if _spot(tip,bars):_motif(tip,dir,style,pig,alpha,true)
		"wind","charge","heal":
			var spacing: Array=[.15,.36,.59,.84,1.] if style=="heal" else [.34,.65,1.]
			for step in spacing:
				var dot:=a+delta*(t*float(step))
				if _spot(dot,bars):_motif(dot,dir,style,pig,alpha*lerpf(.60,1.,step),step==1.)
		_:
			# Thrown objects already have a projectile of their own; show only real contact.
			if _spot(b,bars):_motif(b,dir,style,pig,alpha,true)

func _tag(item: Dictionary,bars: Array[Rect2]) -> void:
	var c: Dictionary=item.c
	var rect: Rect2=item.rect
	var root: Vector2=item.crown
	var dest:=rect.get_center();dest.y+=9. if dest.y<root.y else -9.
	_thread(root,dest,PAPER,1.,bars,1.)
	if _spot(root,bars):
		draw_circle(root,2.5,INK,true,-1,true);draw_circle(root,1.3,PAPER,true,-1,true)
	draw_style_box(plate,rect)
	var p:=rect.position+Vector2(10,9)
	if c.phase=="cancel":
		draw_line(p-Vector2(3,3),p+Vector2(3,3),INK,1.7,true)
		draw_line(p-Vector2(3,-3),p+Vector2(3,-3),INK,1.7,true)
	elif item.style=="ring":
		var bell:=PackedVector2Array([p+Vector2(-5,3),p+Vector2(-3,-1),p+Vector2(-2,-4),p+Vector2(1,-5),p+Vector2(3,-2),p+Vector2(3,0),p+Vector2(5,3)])
		var outline:=bell.duplicate();outline.append(bell[0])
		draw_colored_polygon(bell,item.pigment);draw_polyline(outline,INK,1.2,true)
		draw_circle(p+Vector2(0,4),1.3,INK,true,-1,true)
	else:
		_motif(p,Vector2.RIGHT,item.style,item.pigment,1.,false)
	if rect.size.x<21.:return # In the tightest formation the distinct icon still points to the caster.
	var base:=rect.get_center().y+(font.get_ascent(12)-font.get_descent(12))*.5
	draw_string(font,Vector2(roundf(rect.position.x+19.),roundf(base)),c.label,HORIZONTAL_ALIGNMENT_LEFT,-1,12,INK)

func _motif(p: Vector2,d: Vector2,style: String,pig: Color,alpha: float,full: bool) -> void:
	var n:=d.orthogonal()
	var s:=1.28 if full else .76
	var ink:=Color(INK,alpha)
	var light:=Color(pig,alpha)
	match style:
		"ring":
			var radius:=9.*s
			var q:=p-d*radius
			draw_arc(q,radius,d.angle()-.94,d.angle()+.94,12,ink,2.8,true)
			draw_arc(q,radius,d.angle()-.94,d.angle()+.94,12,Color(PAPER,alpha),1.4,true)
		"wind","charge":
			for slide in ([0.,5.] if full else [0.]):
				var q:=p-d*float(slide)
				var shape:=PackedVector2Array([q-d*5*s-n*3*s,q,q-d*5*s+n*3*s])
				draw_polyline(shape,ink,2.8,true);draw_polyline(shape,light,1.35,true)
		"heal":
			if full:
				draw_line(p-Vector2(4.5,0),p+Vector2(4.5,0),ink,4.,true)
				draw_line(p-Vector2(0,4.5),p+Vector2(0,4.5),ink,4.,true)
				draw_line(p-Vector2(4.5,0),p+Vector2(4.5,0),light,2.2,true)
				draw_line(p-Vector2(0,4.5),p+Vector2(0,4.5),light,2.2,true)
			else:
				for v: Vector2 in [Vector2(-2.2,0),Vector2(2.2,0),Vector2(0,-2.6)]:
					draw_circle(p+v,2.2,ink,true,-1,true);draw_circle(p+v,1.6,light,true,-1,true)
				draw_line(p,p+Vector2(0,3.8),ink,1.2,true)
		"ice":
			for i in range(3):
				var v:=Vector2.from_angle(PI*i/3.)*4.4*s
				draw_line(p-v,p+v,ink,2.5,true);draw_line(p-v,p+v,light,1.2,true)
			draw_circle(p,1.3,Color(PAPER,alpha),true,-1,true)
		"flame":
			var shape:=PackedVector2Array([p+Vector2(-3,2)*s,p+Vector2(-2,-4)*s,p+Vector2(0,-7)*s,p+Vector2(1,-3)*s,p+Vector2(4,1)*s,p+Vector2(2,4)*s,p+Vector2(-2,4)*s])
			draw_colored_polygon(shape,light)
			var outline:=shape.duplicate();outline.append(shape[0]);draw_polyline(outline,ink,1.5,true)
		"earth":
			_mound(p,s,light)
		"split":
			for side in [-1.,1.]:
				var leaf:=p+Vector2(float(side)*4.,-2.)*s
				draw_line(p+Vector2(0,4.)*s,leaf,ink,1.6,true)
				draw_circle(leaf,2.4*s,light,true,-1,true)
		_:
			var ellipse:=PackedVector2Array([p-d*4*s,p-n*3*s+d*s,p+d*4*s,p+n*3*s+d*s])
			draw_colored_polygon(ellipse,light)
			ellipse.append(ellipse[0]);draw_polyline(ellipse,ink,1.4,true)

func _mound(p: Vector2,s: float,pig: Color) -> void:
	var left:=p+Vector2(-6,1)*s;var right:=p+Vector2(6,1)*s
	var shape:=PackedVector2Array([left,p+Vector2(-3,-2)*s,p+Vector2(-1,-4)*s,p+Vector2(3,-2)*s,right,p+Vector2(1,3)*s])
	draw_colored_polygon(shape,pig)
	shape.append(left);draw_polyline(shape,INK,1.2,true)
