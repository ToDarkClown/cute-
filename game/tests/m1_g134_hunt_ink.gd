extends "res://tests/rework_ui_hunt.gd"
## Physical cache and claimed coin are deliberately independent in M1.
func item_name(key):
	return {"box":"田边小箱","hay":"藏金草堆","vault":"铜扣宝箱"}.get(key,"宝物")

func at_point(p):
	var cell:int=m.m1_cell_at(p)
	for key in m.m1_layout().boxes:
		if m.m1_layout().boxes[key]==cell and int(m.left.get(key,0))>0:return key
	return ""

func item(key,focus):
	if int(m.left[key])<=0:return # A broken box exposes grass, not a permanent checkmark.
	super.item(key,focus)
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
		var coin:=int(m.GOLD.get(nearest,0)) if not m.claimed.has(m.mission+"/"+nearest) else 0
		s="露出草地 · 备战可布阵" if coin<=0 else "露出草地 · 待结算 +%d"%coin
	super.midtag(pos,s)
