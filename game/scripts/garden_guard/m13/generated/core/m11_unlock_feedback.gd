extends Control
## Generated M13 runtime projection; source of truth: tests/m11_unlock_feedback.gd
## A free direction draft has already committed. Visual snapshot only; no model edits.
## Position arguments are in board-local pixels, not window or screen coordinates.
const Badge=preload("res://scripts/garden_guard/m13/generated/core/m10_route_badge.gd")
const LIFE:=1.58
const SIZE:=Vector2(92,23)
const CAMP_SIZE:=Vector2(138,23)
const INK:=Color("#503c32")
const PAPER:=Color("#fff1c0")
const GOLD:=Color("#ffca62")
const MINT:=Color("#b4e1a1")
const ROUTE_TINTS:={"bigmouth_bump":"e5a566","bigmouth_cover":"a5cf8a","healer_relay":"93d4ad","healer_leaf":"b3c86f","fog_corridor":"8ec3d1","fog_runner":"a7b3df","bell_duet":"efca76","bell_watch":"b5d49d","deepseek_rebound":"edac6b","deepseek_pool":"8cc9bc","claude_fold":"f1a06d","claude_trap":"d0947a","longneck_pierce":"a7ca78","longneck_snipe":"b0c9bc","mushroom_burst":"e8a191","mushroom_mat":"b6c984"}
var theme_tint:=MINT
var seen:Dictionary={}
var routes_seen:Dictionary={}
var actors_live:Array=[]
var boxes:Array[Rect2]=[]
var active_route:=""
var elapsed:=0.0
var low_motion:=false
var camp_only:=false
var reserved:Array[Rect2]=[]
var event_count:=0
var _last_size:=Vector2.ZERO

func _ready()->void:
	name="M11FreeDirectionFeedback"
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	focus_mode=Control.FOCUS_NONE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	z_index=110
	set_process(not actors_live.is_empty())
	queue_redraw()

func reset_feedback()->void:
	seen.clear()
	routes_seen.clear()
	actors_live.clear()
	boxes.clear()
	active_route=""
	elapsed=0.
	camp_only=false
	set_process(false)
	queue_redraw()

func present(key:String,route_id:String,actors:Array,camp:Vector2,reduced:bool=false)->bool:
	if key.is_empty() or seen.has(key) or routes_seen.has(route_id) or not Badge.ICONS.has(route_id):
		return false
	seen[key]=true
	routes_seen[route_id]=true
	actors_live.clear()
	var ids:Dictionary={}
	for entry in actors:
		if not entry is Dictionary:continue
		if not entry.has("id") or ids.has(entry.id):continue
		if typeof(entry.get("foot"))!=TYPE_VECTOR2 or typeof(entry.get("head"))!=TYPE_VECTOR2:continue
		if not entry.foot.is_finite() or not entry.head.is_finite():continue
		ids[entry.id]=true
		actors_live.append({"id":entry.id,"foot":entry.foot,"head":entry.head})
	camp_only=actors_live.is_empty()
	if camp_only:
		var anchor:=camp if camp.is_finite() else size*.5
		actors_live.append({"id":"camp","foot":anchor,"head":anchor})
	active_route=route_id
	theme_tint=Color(str(ROUTE_TINTS.get(route_id,"b4e1a1")))
	low_motion=reduced
	elapsed=0.
	event_count+=1
	_layout_boxes()
	set_process(true)
	queue_redraw()
	return true

func _process(delta:float)->void:
	# Independent of combat tick and player-selected battle speed.
	elapsed+=maxf(0.,delta)
	if elapsed>=LIFE:
		actors_live.clear()
		boxes.clear()
		set_process(false)
	elif size!=_last_size:
		_layout_boxes()
	queue_redraw()

func set_reserved(obstacles:Array)->void:
	reserved.clear()
	for item in obstacles:
		if typeof(item)==TYPE_RECT2 and item.has_area():reserved.append(item)
	if not actors_live.is_empty():
		_layout_boxes()
		queue_redraw()

func _rect_here(item:CanvasItem,rect:Rect2)->Rect2:
	var xform:=get_global_transform_with_canvas().affine_inverse()*item.get_global_transform_with_canvas()
	return xform*rect

func _layout_boxes()->void:
	_last_size=size
	boxes.clear()
	var span:=CAMP_SIZE if camp_only else SIZE
	var faces:Array[Rect2]=[]
	var blockers:Array[Rect2]=reserved.duplicate()
	var visible_area:=Rect2(Vector2.ZERO,size)
	var view=get_parent()
	# This projection is optional for a plain board in a controlled fixture.
	# Use the existing main map's UI coordinate helpers, not hard-coded screen Y.
	if view!=null and view.has_method("m1_warehouse_plate_center") and not camp_only:
		var board:Control=view.get("board") as Control
		if is_instance_valid(board):
			visible_area=visible_area.intersection(_rect_here(board,Rect2(Vector2.ZERO,board.size)))
		for chrome_name:String in ["PhaseGoal","WaveForecast"]:
			var chrome:Control=view.find_child(chrome_name,true,false) as Control
			if is_instance_valid(chrome) and chrome.is_visible_in_tree():
				blockers.append(_rect_here(chrome,Rect2(Vector2.ZERO,chrome.size)))
		var center:Vector2=view.call("m1_warehouse_plate_center")
		blockers.append(_rect_here(view,Rect2(center-Vector2(61,20),Vector2(122,40))))
		var app=view.get("app")
		if app!=null and is_instance_valid(board):
			var battle:Dictionary=app.model.state.battle
			if battle.get("goal",{}).get("kind","")=="dual" and view.has_method("basket_warning_plate"):
				for q:int in battle.goal.hp.size():
					var h:Vector2=view.call("basket_warning_plate",q,Vector2.ZERO)
					blockers.append(_rect_here(board,Rect2(h-Vector2(61,20),Vector2(122,40))))
			if view.has_method("m2_actor_geometry"):
				for g:Dictionary in battle.get("guardians",[]):
					if int(g.hp)<=0:continue
					var face:Rect2=view.call("m2_actor_geometry",g.id).get("face",Rect2())
					if face.has_area():faces.append(_rect_here(board,face))
	for a:Dictionary in actors_live:
		var head:Vector2=a.head
		faces.append(Rect2(head-Vector2(14,10),Vector2(28,25)))
	# Allocate nearest legal shelf. Lines are NOT drawn between labels and heads:
	# simultaneous foot glints and the icon identify the subjects.
	var offsets:=[0,-1,1,-2,2,-3,3,-4,4,-5,5]
	for a:Dictionary in actors_live:
		var head:Vector2=a.head
		var preferred:=head-Vector2(span.x*.5,span.y+7.)
		var best:=Rect2(preferred,span)
		var best_cost:=INF
		for row in offsets:
			for col in [0,-1,1,-2,2,-3,3]:
				var origin:=preferred+Vector2(col*(span.x+3.)*.51,row*(span.y+3.))
				var safe_min:=visible_area.position+Vector2(3.,11.)
				origin=origin.clamp(safe_min,(visible_area.end-span-Vector2(3.,4.)).max(safe_min))
				var test:=Rect2(origin,span)
				var score:=origin.distance_squared_to(preferred)+absf(float(col))*25.
				if score>=best_cost:continue
				for b:Rect2 in boxes:score+=test.grow(1.5).intersection(b).get_area()*450.
				for hud:Rect2 in blockers:score+=test.grow(2.).intersection(hud).get_area()*600.
				for f:Rect2 in faces:score+=test.intersection(f).get_area()*140.
				if score<best_cost:
					best_cost=score
					best=test
				if score<0.01:break
			if best_cost<0.01:break
		boxes.append(best)

func _lozenge(r:Rect2,fill:Color)->void:
	var h:=r.size.y*.5
	var ends:=r.position+Vector2(h,h)
	draw_rect(Rect2(r.position+Vector2(h,0.),Vector2(r.size.x-h*2.,r.size.y)),fill)
	draw_circle(ends,h,fill,true,-1,true)
	draw_circle(ends+Vector2(r.size.x-h*2.,0.),h,fill,true,-1,true)

func _spark(p:Vector2,rad:float,color:Color)->void:
	var shape:=PackedVector2Array([p+Vector2(0,-rad),p+Vector2(rad*.35,-rad*.24),p+Vector2(rad*.73,0),p+Vector2(rad*.3,rad*.23),p+Vector2(0,rad),p+Vector2(-rad*.3,rad*.23),p+Vector2(-rad*.73,0),p+Vector2(-rad*.35,-rad*.24)])
	draw_colored_polygon(shape,color)

func _foot_flare(foot:Vector2,head:Vector2,t:float,alpha:float)->void:
	var g:=clampf(t/.48,0.,1.)
	var flash:=1.-smoothstep(.5,1.17,t)
	if flash<=0:return
	var radius:=lerpf(10.,23.,g) if not low_motion else 16.
	var ellipse:=PackedVector2Array()
	for i in 33:
		var a:=float(i)*TAU/32.
		ellipse.append(foot+Vector2(cos(a)*radius,sin(a)*radius*.28))
	draw_polyline(ellipse,Color(theme_tint.lerp(GOLD,.48),alpha*flash*.86),2.1,true)
	if low_motion:return
	for i in 4:
		var sign_x:=1. if i%2==0 else -1.
		var lane:=int(i/2)
		var p:=foot.lerp(head,clampf(g*(.83+lane*.15),0.,1.))+Vector2(sign_x*(13.+lane*7.+g*4.),-lane*4.)
		_spark(p,2.5+sin(g*PI)*1.6,Color(theme_tint.lerp(PAPER,.48),alpha*flash*.95))

func _draw()->void:
	if actors_live.is_empty() or size.x<20. or size.y<20.:return
	var t:=elapsed
	var alpha:=smoothstep(0.,.10,t)*(1.-smoothstep(1.13,LIFE,t))
	var lift:=0. if low_motion else lerpf(3.,-5.,smoothstep(0.,1.15,t))
	var font:=get_theme_default_font()
	for i in mini(actors_live.size(),boxes.size()):
		var a:Dictionary=actors_live[i]
		var box:=boxes[i]
		box.position.y+=lift
		if not camp_only:_foot_flare(a.foot,a.head,t,alpha)
		var legend:="进化已解锁" if not camp_only else "营地 · 进化已解锁"
		var r:=Rect2(box.position+Vector2(0,1.5),box.size)
		_lozenge(r,Color(INK,alpha*.40))
		_lozenge(box,Color(theme_tint.lerp(GOLD,.36),alpha*.98))
		_lozenge(box.grow(-1.2),Color(INK,alpha*.96))
		var pin:=box.position+Vector2(12.8,box.size.y*.5)
		var pulse:=0. if low_motion else .50*sin(PI*clampf(t/.42,0.,1.))
		draw_circle(pin,9.5+pulse,Color(PAPER,alpha*.84),true,-1,true)
		if not low_motion and t<.55:
			_spark(pin+Vector2(6.4,-6.),1.4+3.6*sin(PI*t/.55),Color(PAPER,alpha*.9))
		var s:=Badge.sheet()
		if s!=null:
			var ix:int=Badge.ICONS[active_route]
			var sr:=Rect2((ix%8)*64,(ix>>3)*64,64,64)
			draw_texture_rect_region(s,Rect2(box.position+Vector2(3.5,2.),Vector2(19,19)),sr,Color(1.,1.,1.,alpha),false,true)
		draw_string_outline(font,box.position+Vector2(23.,16.7),legend,HORIZONTAL_ALIGNMENT_LEFT,-1.,13,2,Color(Color("#795437"),alpha))
		draw_string(font,box.position+Vector2(23.,16.7),legend,HORIZONTAL_ALIGNMENT_LEFT,-1.,13,Color(PAPER,alpha))

func snapshot()->Dictionary:
	return {"active":not actors_live.is_empty(),"route":active_route,"ids":actors_live.map(func(a):return a.id),"boxes":boxes.duplicate(),"camp_only":camp_only,"events":event_count,"seconds":elapsed,"reduced":low_motion,"click_through":mouse_filter==Control.MOUSE_FILTER_IGNORE}
