extends RefCounted
## Generated M13 runtime projection; source of truth: tests/m45_q05_cue_cache.gd
## Q05-only presentation cache. Original arrows/plates are drawn in exactly the
## original order, with original phase, scales, opacity, font and stylebox.
## Neither the native gate state nor route data is mutated.
## Trial v4: avoids overlapping adjacent treasure footprints (e.g. Q13-A North Gate vs box 15).
const Gate=preload("res://scripts/garden_guard/s7_sluice.gd")
const Art=preload("res://scripts/garden_guard/s5_ground_art.gd")
const TreasureFeet=preload("res://scripts/garden_guard/m13/generated/core/m45_treasure_footprint.gd")
var route_identity:Dictionary={}
var fork_identity:=Vector2.INF
var approaches:Array=[]
var outlets:Dictionary={}
var geometry_builds:=0
var outlet_builds:=0

func reset()->void:
	route_identity={}
	fork_identity=Vector2.INF
	approaches.clear()
	outlets.clear()

func _arrow(model,lane:int,distance:int)->Array:
	var at:Vector2=model.enemy_position({"lane":lane,"distance":distance})
	var to:Vector2=model.enemy_position({"lane":lane,"distance":distance+12})
	return [at,at.direction_to(to)]

func _treasure_rects(model)->Array:
	var rects:Array=[]
	if not model.has_method("m1_layout"):return rects
	var lay:Dictionary=model.m1_layout()
	for k:int in TreasureFeet.treasure_cells(lay):
		var c:=Vector2(60+56*(k%15),88+56*floori(k/15.0))
		rects.append(Rect2(c-Vector2(28,28),Vector2(56,56)))
	return rects

func _fit_entrance_plate(source:Array,treasures:Array)->Dictionary:
	var base:=Vector2(source[0]-19,source[1]-33)
	if source[1]<=90:base.x+=40.0
	var default_bg:=Rect2(base-Vector2(6,17),Vector2(47,24))
	var hits:=func(r:Rect2)->bool:
		for tr:Rect2 in treasures:
			if r.intersects(tr):return true
		return false
	if not hits.call(default_bg):
		return {"base":base,"bg":default_bg,"shifted":false}
	# Try clean shoulder alternatives right next to the entrance (right shoulder, lower shoulder, inner-east)
	var candidates:Array=[
		Vector2(source[0]+30,source[1]-22),
		Vector2(source[0]+30,source[1]+34),
		Vector2(source[0]-19,source[1]+46),
		Vector2(source[0]+48,source[1]-33),
		Vector2(source[0]+48,source[1]+46),
	]
	for cand:Vector2 in candidates:
		var cx:=clampf(cand.x,14.0,902.0)
		var cy:=clampf(cand.y,26.0,518.0)
		var bg:=Rect2(Vector2(cx,cy)-Vector2(6,17),Vector2(47,24))
		if not hits.call(bg):
			return {"base":Vector2(cx,cy),"bg":bg,"shifted":true}
	return {"base":base,"bg":default_bg,"shifted":false}

func geometry(model,b:Dictionary,side:int)->Dictionary:
	var fork:=Gate.fork_point(b)
	if not is_same(route_identity,b.route) or fork!=fork_identity:
		reset()
		route_identity=b.route
		fork_identity=fork
		geometry_builds+=1
		var treasures:=_treasure_rects(model)
		for entrance in 2:
			var arrows:Array=[]
			var stop:=Gate.fork_distance(b,entrance)
			for distance in range(18,int(stop)-40,115):
				arrows.append(_arrow(model,entrance,distance))
			var source:Array=b.route.lanes[entrance][0]
			var fit:=_fit_entrance_plate(source,treasures)
			approaches.append({"arrows":arrows,"base":fit.base,"bg":fit.bg,"shifted":fit.shifted})
	if not outlets.has(side):
		var active:int=side*2;var arrows:Array=[]
		var end:float=model.path_length(active)
		for distance in range(int(Gate.fork_distance(b,0))+50,int(end)-75,106):
			arrows.append(_arrow(model,active,distance))
		outlets[side]=arrows
		outlet_builds+=1
	return {"approaches":approaches,"outlet":outlets[side]}

func paint(canvas:Node2D,model,b:Dictionary,font:Font,phase:float)->void:
	var row:=geometry(model,b,Gate.destination(b))
	for entrance in 2:
		var inlet:Dictionary=row.approaches[entrance]
		for a:Array in inlet.arrows:
			Art.route_entry(canvas,a[0],a[1],.48,.62,phase)
		canvas.draw_style_box(Gate.entrance_box(entrance),inlet.bg)
		canvas.draw_string(font,inlet.base,"北门" if entrance==0 else "南门",HORIZONTAL_ALIGNMENT_LEFT,-1,15,Color("4a6858") if entrance==0 else Color("8a6649"))
	for a:Array in row.outlet:
		Art.route_entry(canvas,a[0],a[1],.56,.85,phase)
