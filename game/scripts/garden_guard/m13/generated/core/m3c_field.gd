extends RefCounted
## Generated M13 runtime projection; source of truth: tests/m3c_field.gd
## Passive, trial-only visual bindings. Data and target selection belong to the existing model.
const Art = preload("res://scripts/garden_guard/m13/generated/core/m3c_art.gd")
const D := "05_deployment/deploy_"
const R := "04_route/route_"
const E := "08_evolution_ui/evo_"
const S := "07_special_modes/"
const NAME := "M3CSpecialField"

static func enabled(v)->bool:
	return is_instance_valid(v) and v.has_method("m3c_enabled") and v.m3c_enabled()

static func mark(c:CanvasItem,id:String,p:Vector2,extent:Vector2,tint:Color=Color.WHITE)->bool:
	var tex:=Art.tex(id)
	if tex==null:return false
	c.draw_texture_rect(tex,Rect2((p-extent*.5).round(),extent),false,tint)
	return true

static func oriented(c:CanvasItem,id:String,p:Vector2,dir:Vector2,extent:Vector2,tint:Color)->bool:
	if dir.length_squared()<.0001:return false
	var tex:=Art.tex(id)
	if tex==null:return false
	c.draw_set_transform(p.round(),dir.angle(),Vector2.ONE)
	c.draw_texture_rect(tex,Rect2(-extent*.5,extent),false,tint)
	c.draw_set_transform(Vector2.ZERO,0.,Vector2.ONE)
	return true

static func route(v,c:CanvasItem,p:Vector2,dir:Vector2,opacity:float,cycle:float)->bool:
	if not enabled(v):return false
	var night:bool=v.m3c_region() in ["forest","ancient","night","dark"]
	var front:=opacity>.9
	var id:=R+("arrow_double_light" if night else "arrow_double_dark")
	# Same pulse cycle and lane tangent as the previously drawn chevrons.
	# The master has 40% empty margin. Size the *ink* to 25/21 px, not the whole PNG.
	var alpha:= (.97 if front else .89)+.025*cos(TAU*cycle)
	var tint:=Color(1.,1.,.98,alpha) if night else Color(.64,.55,.46,alpha)
	return oriented(c,id,p,dir,Vector2(42,32) if front else Vector2(35,27),tint)

static func order(v)->void:
	var title=v.farm_order_title
	if not enabled(v) or not is_instance_valid(title):return
	var m=v.app.model;var b:Dictionary=m.state.battle
	var chip=title.get_parent().get_node_or_null("M3COrderSeal")
	if not is_instance_valid(chip):
		chip=TextureRect.new();chip.name="M3COrderSeal"
		chip.mouse_filter=Control.MOUSE_FILTER_IGNORE;chip.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		chip.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		chip.size=Vector2(18,18);title.get_parent().add_child(chip)
	# Place immediately before the right-aligned title, not over crop quantities.
	var fs:int=title.get_theme_font_size("font_size")
	var tw:float=title.get_theme_font("font").get_string_size(title.text,HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x
	chip.position=Vector2(maxf(61,title.position.x+title.size.x-tw-20),title.position.y+(title.size.y-18)*.5).round()
	var suffix:="state_done"
	if not m.orders_complete():
		suffix="state_missing" if b.phase=="goal" or b.goal.get("result","")=="failed_harvest" else "state_pending"
		if b.phase in ["prep","goal"]:
			for i in b.plots.size():
				if m.can_ship_order(i):suffix="state_ready_submit";break
	chip.texture=Art.tex(S+"order_"+suffix)

class Special extends Node2D:
	var view
	var previous: Array=[]
	var marks: Array=[]
	var last_outpost_hp:=-1
	var last_outpost_id:=""
	var outpost_hit_until:=-1
	func update_gate_banner(warning:bool)->void:
		var tag=view.sluice_status
		if not is_instance_valid(tag) or not is_instance_valid(tag.get_parent()):return
		var parent=tag.get_parent()
		var stamp=parent.get_node_or_null("M3CGateStatus")
		if not is_instance_valid(stamp):
			stamp=TextureRect.new();stamp.name="M3CGateStatus";stamp.mouse_filter=Control.MOUSE_FILTER_IGNORE
			stamp.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;stamp.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			stamp.size=Vector2(25,25);parent.add_child(stamp)
		var id: String=S+("sluice_switch_soon_badge" if warning else "sluice_status_open")
		if stamp.get_meta("field_key","")!=id:
			stamp.set_meta("field_key",id);stamp.texture=Art.tex(id)
		var fs:int=tag.get_theme_font_size("font_size")
		if stamp.get_meta("field_text","")!=tag.text or stamp.get_meta("field_font",-1)!=fs or stamp.get_meta("field_rect",Rect2())!=tag.get_rect():
			stamp.set_meta("field_text",tag.text);stamp.set_meta("field_font",fs);stamp.set_meta("field_rect",tag.get_rect())
			var ln:float=tag.get_theme_font("font").get_string_size(tag.text,HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x
			var free:float=(tag.size.x-ln)*.5
			stamp.visible=free>=27.
			stamp.position=(tag.position+Vector2(free-26.,(tag.size.y-25.)*.5)).round()
	func sync()->void:
		if not is_instance_valid(view) or not is_instance_valid(view.app):return
		var m=view.app.model;var b:Dictionary=m.state.battle
		var kind:String=b.get("goal",{}).get("kind","")
		var o:Dictionary=b.get("outpost",{})
		var phase:String=b.get("phase","")
		var gate:bool=b.has("sluice_auto")
		if o.is_empty() and not gate and kind!="dual":
			if not marks.is_empty():marks.clear();previous.clear();queue_redraw()
			return
		var hp_o:=int(o.get("hp",-1))
		if not o.is_empty() and last_outpost_id==str(b.id) and last_outpost_hp>hp_o:
			outpost_hit_until=int(o.get("clock",0))+14
		if last_outpost_id!=str(b.id) or last_outpost_hp<hp_o or b.phase!="battle":outpost_hit_until=-1
		last_outpost_hp=hp_o;last_outpost_id=str(b.id)
		var being_hit:bool=not o.is_empty() and int(o.get("clock",0))<outpost_hit_until
		var outlet:int=m.Sluice.destination(b) if gate else -1
		var warning:bool=gate and m.Sluice.upcoming(b)
		if gate:update_gate_banner(warning)
		var hp:Array=b.goal.get("hp",[]) if kind=="dual" else []
		var key:Array=[b.id,phase,being_hit,hp_o,int(hp[0]) if hp.size()>0 else -1,int(hp[1]) if hp.size()>1 else -1,outlet,warning,view.preview_mode]
		if key==previous:return
		previous=key;marks.clear()
		if view.preview_mode=="scene" and phase in ["battle","prep","goal","reward"]:
			if not o.is_empty():
				var p:Vector2=m.enemy_position({"lane":int(o.lane),"distance":float(o.at)})
				var name_:="outpost_destroyed_mark" if hp_o<=0 else ("outpost_under_attack_warn" if being_hit else "outpost_badge")
				marks.append([name_,p+Vector2(25,4),Vector2(19,19)])
			if gate:
				var fork:Vector2=m.Sluice.fork_point(b)
				var dist:float=m.Sluice.fork_distance(b,0)
				var lead:Vector2=m.enemy_position({"lane":outlet*2,"distance":dist+20.})
				var dir:Vector2=fork.direction_to(lead)
				if dir.length_squared()>.01:marks.append(["@primary",fork+dir*37,Vector2(22,16),dir])
			if kind=="dual" and view.has_method("basket_warning_plate"):
				for i in mini(2,hp.size()):
					var p:Vector2=view.basket_warning_plate(i,Vector2.ZERO)
					marks.append(["dual_basket_hit_warn" if int(hp[i])<=2 else ("dual_basket_id_a" if i==0 else "dual_basket_id_b"),p+Vector2(0,26),Vector2(17,17)])
		queue_redraw()
	func _draw()->void:
		for row in marks:
			if row[0]=="@primary":oriented_(row)
			else:draw_mark_(row)
	func oriented_(row:Array)->void:
		var tex:=Art.tex(R+"main_attack_arrow")
		if tex==null:return
		draw_set_transform(row[1],Vector2(row[3]).angle(),Vector2.ONE)
		draw_texture_rect(tex,Rect2(-Vector2(row[2])*.5,row[2]),false,Color.WHITE)
		draw_set_transform(Vector2.ZERO,0.,Vector2.ONE)
	func draw_mark_(row:Array)->void:
		var t:=Art.tex(S+str(row[0]))
		if t:draw_texture_rect(t,Rect2((Vector2(row[1])-Vector2(row[2])*.5).round(),row[2]),false)

static func install(v)->void:
	if not enabled(v) or not is_instance_valid(v.board):return
	var layer=v.board.get_node_or_null(NAME)
	if not is_instance_valid(layer):
		layer=Special.new();layer.name=NAME;layer.view=v;layer.z_index=8;v.board.add_child(layer)
		layer.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
		if v.app.model.state.battle.has("sluice_auto") and is_instance_valid(v.actor_layer) and v.actor_layer.get_parent()==v.board:
			# Physical flow belongs to the road, never to a crowded enemy face.
			layer.z_index=v.road_arrow_layer.z_index;v.board.move_child(layer,v.actor_layer.get_index())
	layer.sync()

static func sync(v)->void:
	if not enabled(v) or not is_instance_valid(v.board):return
	var layer=v.board.get_node_or_null(NAME)
	if is_instance_valid(layer):layer.sync()
