extends "res://scripts/garden_guard/m13/generated/core/rework_ui_hunt.gd"
## Generated M13 runtime projection; source of truth: tests/m1_g134_hunt_ink.gd
## Physical cache and claimed coin are deliberately independent in M1.
func item_name(key):
	if m.m1_box_feet(key).size()==4:return {"box":"大木箱","hay":"大草垛","vault":"大宝箱"}.get(key,"大宝物")+" · 占四格"
	return {"box":"田边小箱","hay":"藏金草堆","vault":"铜扣宝箱"}.get(key,"宝物")

func at_point(p):
	var cell:int=m.m1_cell_at(p)
	return m.m1_box_at(cell)

func item(key,focus):
	if int(m.left[key])<=0:return # A broken box exposes grass, not a permanent checkmark.
	var big:bool=m.m1_box_feet(key).size()==4
	if big:draw_set_transform(-Vector2(m.points[key]),0,Vector2(2,2))
	super.item(key,focus)
	if big:draw_set_transform(Vector2.ZERO,0,Vector2.ONE)
	if m.claimed.has(m.mission+"/"+str(key)):
		var pos:Vector2=m.points[key]+Vector2(16,-12)
		draw_circle(pos,6.4,Color("#faecd1"))
		draw_arc(pos,5,0,TAU,14,Color("#8d795d"),1.7,true)
		draw_line(pos+Vector2(-3,2),pos+Vector2(3,-2),Color("#8d795d"),1.1,true)

func midtag(pos:Vector2,s:String):
	for key in m.points:
		if pos.distance_squared_to(m.points[key]+Vector2(0,-46))<1 and m.claimed.has(m.mission+"/"+str(key)) and m.left[key]>0:
			s="已领 · 清除可布阵"
			break
	if s.begins_with("开箱 ·"):
		var nearest:=""
		var distance:=INF
		for key in m.points:
			var d:=Vector2(m.points[key]).distance_squared_to(pos)
			if d<distance:nearest=key;distance=d
		var coin:=int(m.treasure_coin(nearest)) if not m.claimed.has(m.mission+"/"+nearest) else 0
		s="露出草地 · 备战可布阵" if coin<=0 else "露出草地 · 待结算 +%d"%coin
	if m.points.has(preview_key) and m.m1_box_feet(preview_key).size()==4 and pos.distance_to(m.points[preview_key]+Vector2(0,-46))<1:pos.y-=17
	super.midtag(pos,s)
