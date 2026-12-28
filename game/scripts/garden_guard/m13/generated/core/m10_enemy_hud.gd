extends Node2D
## Generated M13 runtime projection; source of truth: tests/m10_enemy_hud.gd
## M10 only: identical per-enemy HP colors/size in a single canvas, with a
## deterministic bounded local placement for bars and existing status icons.
## Does not move a combat body or suppress a status, boss panel, or damage cue.
const GAPS: Array[Vector2]=[Vector2.ZERO,Vector2(0,9),Vector2(0,18),Vector2(-12,9),Vector2(12,9),Vector2(-20,0),Vector2(20,0),Vector2(-12,18),Vector2(12,18),Vector2(0,27),Vector2(-22,27),Vector2(22,27),Vector2(0,36)]
const HEAD_GAPS: Array[Vector2]=[Vector2.ZERO,Vector2(0,-21),Vector2(-14,-10),Vector2(14,-10),Vector2(0,-42),Vector2(-22,-21),Vector2(22,-21),Vector2(-22,-42),Vector2(22,-42)]
var board_size:=Vector2(960,540)
var bar_rows:Array[Dictionary]=[]
var protected_rows:Array[Rect2]=[]
var bar_nodes:Dictionary={}
var bar_offsets:Dictionary={}
var status_offsets:Dictionary={}
var status_placements:Dictionary={}
var previous_input:Array=[]
var status_count:=0
var overlap_fallbacks:=0
var background:=StyleBoxFlat.new()
var healthy:=StyleBoxFlat.new()
var hurt:=StyleBoxFlat.new()

func _init()->void:
	background.bg_color=Color("795247");background.set_corner_radius_all(3)
	healthy.bg_color=Color("adc985");healthy.set_corner_radius_all(3)
	hurt.bg_color=Color("dc967b");hurt.set_corner_radius_all(3)
	z_index=5

func _rect(at:Vector2,size:Vector2)->Rect2:
	return Rect2(at.clamp(Vector2(4,4),(board_size-size-Vector2(4,4)).max(Vector2(4,4))),size)

func _placement(origin:Vector2, size:Vector2, offsets:Array[Vector2], occupied:Array[Rect2], previous:Vector2)->Dictionary:
	var best:=_rect(origin,size)
	var best_overlap:=INF
	var best_score:=INF
	var picked:=Vector2.ZERO
	var free:=false
	for d:Vector2 in offsets:
		var c:=_rect(origin+d,size)
		var area:=0.0
		for zone:Rect2 in occupied:
			if c.grow(1).intersects(zone):area+=c.grow(1).intersection(zone).get_area()
		var score:=d.length_squared()+.30*d.distance_squared_to(previous)
		if area<best_overlap or (is_equal_approx(area,best_overlap) and score<best_score):
			best=c;best_overlap=area;best_score=score;picked=d
		if d==Vector2.ZERO and area==0.:break
	free=is_zero_approx(best_overlap)
	return {"rect":best,"offset":picked,"free":free}

func sync(b:Dictionary,nodes:Dictionary,frame_size:Vector2)->void:
	# Native actor positions are updated at the 20 Hz battle boundary. On
	# intervening frames, keep the same exact geometry if all drawing inputs
	# (including animation offsets/HP/status composition) have not changed.
	var input:Array=[frame_size]
	for g:Dictionary in b.get("guardians",[]):
		var n=nodes.get(g.id)
		if is_instance_valid(n):input.append([g.id,n.get_instance_id(),g.get("hp",0)>0,n.position])
	for e:Dictionary in b.get("enemies",[]):
		var n=nodes.get(e.id)
		if not is_instance_valid(n):continue
		input.append([e.id,n.get_instance_id(),e.get("hp",0)>0,e.has("boss"),n.position,n.hp,n.recovery_time>0.0,n.hare_ground_shift if n.hopping_hare else Vector2.ZERO,n.knock_shift,n.knock_air,n.statuses.duplicate(),n.badge_height()])
	if input==previous_input:
		# ActorView reapplies its native animation offset during _process;
		# preserve the previously solved status displacement exactly.
		for id in status_placements:
			var node=nodes.get(id)
			if is_instance_valid(node) and is_instance_valid(node.status_overlay):node.status_overlay.position=status_placements[id]
		return
	previous_input=input
	board_size=frame_size
	status_placements.clear()
	var old_nodes:Dictionary=bar_nodes
	bar_nodes={}
	bar_rows.clear();protected_rows.clear()
	status_count=0;overlap_fallbacks=0
	var occupied:Array[Rect2]=[]
	var heads:Array[Rect2]=[]
	var live_ids:Dictionary={}
	# Guard/boss life bars never move. Reserve their actual existing near-foot
	# rectangles before placing ordinary enemy bars.
	for g:Dictionary in b.get("guardians",[]):
		if g.get("hp",0)<=0:continue
		var n=nodes.get(g.id)
		if is_instance_valid(n):
			occupied.append(Rect2(n.position+Vector2(-17,11),Vector2(34,10)))
	for e:Dictionary in b.get("enemies",[]):
		if e.get("hp",0)<=0:continue
		var node=nodes.get(e.id)
		if not is_instance_valid(node):continue
		live_ids[e.id]=true
		if e.has("boss") or node.recovery_time>0.0:
			if old_nodes.has(e.id):
				node.show_bar=true;node.queue_redraw()
			continue
		var lean:Vector2=(node.hare_ground_shift if node.hopping_hare else Vector2.ZERO)+node.knock_shift
		var at:Vector2=node.position+lean+Vector2(-24,12)
		var row:=_placement(at,Vector2(48,6),GAPS,occupied,bar_offsets.get(e.id,Vector2.ZERO))
		bar_offsets[e.id]=row.offset
		occupied.append(row.rect.grow(1));protected_rows.append(row.rect.grow(2))
		if not row.free:overlap_fallbacks+=1
		# Only the original native bar is replaced; same size, style, threshold,
		# actual HP ratio, all enemies, even when no local position is free.
		var ratio:float=clampf(node.hp,0.,1.)
		bar_rows.append({"id":e.id,"rect":row.rect,"hp":ratio})
		bar_nodes[e.id]=node
		if node.show_bar:node.show_bar=false;node.queue_redraw()
		if is_instance_valid(node.status_overlay) and not node.statuses.is_empty():
			var width:=float(maxi(1,node.statuses.size()))*21.
			var status_at:Vector2=node.position+lean-Vector2(0,node.knock_air)+Vector2(-width*.5,node.badge_height()-10.)
			var slot:=_placement(status_at,Vector2(width,20),HEAD_GAPS,heads,status_offsets.get(e.id,Vector2.ZERO))
			status_offsets[e.id]=slot.offset
			node.status_overlay.position=lean-Vector2(0,node.knock_air)+(slot.rect.position-status_at)
			status_placements[e.id]=node.status_overlay.position
			heads.append(slot.rect.grow(1));protected_rows.append(slot.rect.grow(1))
			status_count+=node.statuses.size()
			if not slot.free:overlap_fallbacks+=1
	for key in old_nodes:
		if bar_nodes.has(key):continue
		var node=old_nodes[key]
		if is_instance_valid(node) and node.visible:
			node.show_bar=true;node.queue_redraw()
	for key in bar_offsets.keys():
		if not live_ids.has(key):bar_offsets.erase(key)
	for key in status_offsets.keys():
		if not live_ids.has(key):status_offsets.erase(key)
	queue_redraw()

func _draw()->void:
	for row:Dictionary in bar_rows:
		var r:Rect2=row.rect
		draw_style_box(background,r)
		draw_style_box(healthy if row.hp>.35 else hurt,Rect2(r.position+Vector2(1,1),Vector2(46*row.hp,4)))

func report()->Dictionary:
	return {"bars":bar_rows.size(),"status_icons":status_count,"fallback_overlap":overlap_fallbacks,"scope":"native HP/status rendering only; boss and guardian original bars preserved"}
