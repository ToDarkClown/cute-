extends "res://scripts/garden_guard/s5_campaign_view.gd"
## Generated M13 runtime projection; source of truth: tests/m1_g134_picker.gd
## Only G134 uses this miniature in an isolated M1 window. Uses the same layout
## and raw cells as combat; no decorative mock pad dots or RNG-painted buildings.
class PlotMap extends Control:
	var layout:Dictionary
	var art
	var roads:Array[PackedVector2Array]=[]
	var goal_c:Vector2
	var inputs:PackedVector2Array
	func unit(c:Vector2)->Vector2:
		return Vector2(9,8)+c*(size-Vector2(18,16))/Vector2(14,7)
	func _draw()->void:
		var paper:=StyleBoxFlat.new();paper.bg_color=Color("#f3dfae");paper.set_corner_radius_all(8)
		draw_style_box(paper,Rect2(Vector2.ZERO,size))
		roads.clear();inputs.clear()
		for path in layout.paths:
			var rr:=PackedVector2Array()
			for rc in path:rr.append(unit(Vector2(rc[0],rc[1])))
			roads.append(rr);inputs.append(rr[0]);goal_c=rr[-1]
		for line in roads:draw_polyline(line,Color("#a77950"),6.3,true)
		for line in roads:draw_polyline(line,Color("#ffe7b7"),4.1,true)
		for p in inputs:draw_circle(p,3.1,Color("#857052"),true,-1,true)
		for obj in layout.props:
			var t:Texture2D=art.texture(str(obj.alias))
			if not t:continue
			var at:=unit(Vector2(obj.origin)+(Vector2(obj.size)-Vector2.ONE)*.5)
			var sz:Vector2=Vector2(obj.size)*(size-Vector2(18,16))/Vector2(14,7)
			var region:Rect2=obj.source_rect
			var ext:=region.size*minf(sz.x/region.size.x,sz.y/region.size.y)
			draw_texture_rect_region(t,Rect2(at-ext*.5,ext),region)
		for key in layout.boxes:
			var id:int=layout.boxes[key]
			var p:=unit(Vector2(id%15,floori(id/15.0)))
			draw_circle(p,2.6,Color("#8d6544"));draw_circle(p,1.5,Color("#f9c860"))
		var home:=preload("res://scripts/garden_guard/s5_ui_kit.gd").Journal.texture("color/house")
		if home:draw_texture_rect(home,Rect2(goal_c-Vector2(6,6),Vector2(13,13)),false)

func _init(controller:Node)->void:
	super(controller)

func _level_card(grid:GridContainer,id:String,terminal:bool)->void:
	super._level_card(grid,id,terminal)
	if id!="G134" or not app.model.m1_active():return
	var card:Button=grid.get_node("CampaignLevel_G134");var old:Control=card.get_node("CampaignMap")
	var thumb:=PlotMap.new();thumb.name="CampaignMap"
	thumb.layout=app.model.m1_layout();thumb.art=app.art
	thumb.set_meta("m1_revision",thumb.layout.revision)
	card.remove_child(old);old.queue_free()
	thumb.mouse_filter=Control.MOUSE_FILTER_IGNORE
	card.add_child(thumb);thumb.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	thumb.offset_left=10;thumb.offset_right=-10;thumb.offset_top=33;thumb.offset_bottom=119
