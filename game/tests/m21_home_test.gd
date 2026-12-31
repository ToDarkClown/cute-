extends "res://tests/m20_home_edges.gd"
## Inherited M20 real four-facing, four-skin, two-state assertions are unchanged.
## M21 records the actual local pixel & alpha for all 33 real cap points, not a mock.
func cap_count(tex:Texture2D,draw:Rect2,pts:Array)->int:
	var n:=super.cap_count(tex,draw,pts)
	if not probe.has("sampler"):probe["sampler"]=[]
	var q:Array=[]
	if tex!=null and draw.has_area():
		var im:=tex.get_image()
		for pt:Vector2 in pts:
			var pixel:=Vector2i(((pt-draw.position)/draw.size*Vector2(im.get_size())).floor())
			var inside:=Rect2i(Vector2i.ZERO,im.get_size()).has_point(pixel)
			q.append([pt.x,pt.y,pixel.x,pixel.y,im.get_pixelv(pixel).a8 if inside else 0])
	var skin_id:=Store18.global_home_skin(app.model.state.profile)
	probe.sampler.append({"gid":host.current,"sku":skin_id,"health":int(app.model.state.battle.hp),"draw":str(draw),"missing":n,"world_x_y_source_x_y_alpha":q})
	return n
func shot(tag:String)->void:
	if not tag.begins_with("geometry-"):
		await super.shot(tag);return
	var b:Dictionary=app.model.state.battle;var v=app.main_view
	if not probe.has("plaques"):probe["plaques"]=[]
	var base:Vector2=v.m1_warehouse_plate_center();var original_hp:int=b.hp
	var fit:Dictionary=v.active_granary_layout()
	verify(base.is_equal_approx(v.granary_plate_position(fit.visible_rect)),"actual HP plaque remains at regional warehouse roof")
	await super.shot(tag+"-normal")
	b.hp=4;v.queue_redraw();await frames(3)
	var plate:Vector2=v.m1_warehouse_plate_center()
	verify(plate.is_equal_approx(base),"damaged sprite never moves actual 4/10 plaque or warehouse")
	probe.plaques.append({"gid":host.current,"normal":original_hp,"damaged":int(b.hp),"normal_anchor":str(base),"damaged_anchor":str(plate)})
	await super.shot(tag+"-damaged");b.hp=original_hp;v.queue_redraw();await frames(2)
func observe_game()->void:
	await super.observe_game()
	probe["special_maps"]=[]
	for case_:String in ["dual","escort"]:
		task=case_;await skin_special()
		if not probe.has("special"):return
		probe.special_maps.append({"source":probe.provenance.duplicate(true),"actual":probe.special.duplicate(true)})
