extends RefCounted
## Native art fixture only. Portraits are real Actor views bound by the M8 adapter;
## supplied stage/route are projections, not evidence of a natural purchase/win.
const Form=preload("res://tests/m8_form_view.gd")
const GuardActor=preload("res://scripts/garden_guard/actor_view.gd")
const Branches=preload("res://tests/rework_ui_marks.gd").MASTER_LABELS
const ROSTER=["deepseek","bigmouth","healer","longneck","mushroom","fog","bell","claude"]
class PortraitRoute extends RefCounted:
	var m8_enabled:=true
	var state:Dictionary={"battle":{"phase":"prep","tick":0}}
	var route:String
	func route_for(_id:int)->String:return route
	func route_runtime_view(_id:int)->Dictionary:return {}

static func caption(parent:Control,font:Font,txt:String,pos:Vector2,w:float,h:int,font_px:int,colour:Color)->Label:
	var c:=Label.new()
	c.text=txt;c.position=pos;c.size=Vector2(w,h)
	c.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;c.clip_text=true
	c.mouse_filter=Control.MOUSE_FILTER_IGNORE
	c.add_theme_color_override("font_color",colour)
	c.add_theme_font_size_override("font_size",font_px)
	c.add_theme_font_override("font",font)
	parent.add_child(c)
	return c

static func gallery(t,profile:Dictionary)->void:
	var layer:=CanvasLayer.new();layer.layer=51;t.root.add_child(layer)
	var bg:=ColorRect.new();bg.size=Vector2(1280,720);bg.color=Color("f4ecdc");layer.add_child(bg)
	var title:=caption(bg,t.app.ui_theme.default_font,"M8 · 进化形态 / 原生渲染对照",Vector2(0,1),1280,30,17,Color("574934"))
	var nodes:Array=[]
	var missing:Array=[]
	for col in ROSTER.size():
		var kind:String=ROSTER[col]
		var routes:Array=Branches.keys().filter(func(id):return id.begins_with(kind+"_"))
		t.verify(routes.size()==2,kind+" registers two branch families")
		if routes.size()!=2:continue
		for row in 5:
			var stage:=0 if row==0 else 1+(row-1)%2
			var route:String="" if row==0 else str(routes[(row-1)/2])
			var panel:=ColorRect.new();panel.size=Vector2(152,131)
			panel.position=Vector2(12+col*157,36+row*136)
			panel.color=Color("f9f5e8") if row==0 else (Color("f7e6c8") if row<=2 else Color("e1ebd8"));bg.add_child(panel)
			var actor=GuardActor.new();panel.add_child(actor)
			actor.setup(t.app.art,kind,float(profile.original_sprite_factor)*float(profile.actors[kind].ratio)*float(profile.tier_scale[stage]),true)
			actor.position=Vector2(76,96);actor.grounded=true;actor.show_bar=false
			actor.enable_guard_animation();actor.finish_battle_sprite({})
			actor.reduced_motion=true;actor.render_guard()
			var projector:=PortraitRoute.new();projector.route=route
			Form.sync(actor,projector,{"actor":kind,"id":col*5+row,"hp":1},stage,-1)
			actor.set_process(false)
			var ok:bool=stage==0 or actor.get_meta("m8_art_ready",false)==true
			var key:="%s:%d"%[route,stage]
			t.verify(ok and actor.get_node_or_null("EvolutionMantle")==null,kind+" "+key+" actually registered; no crown")
			var label:=str(t.app.model.definition(kind).name) if stage==0 else str(t.app.model.route_info(route).name)
			if not ok:
				missing.append(key);actor.hide();label="缺少专属图集（未验）"
			caption(panel,t.app.ui_theme.default_font,"E%d · "%stage+label,Vector2(0,104),152,24,13,Color("644933") if ok else Color("a13429"))
			nodes.append({"view":actor,"valid":ok,"kind":kind,"key":key,"tier":stage,"display_fit":float(actor.get_meta("m8_visual_fit",1.0))})
	var stages:Array=[
		["idle","待机，身份与轮廓",0.],["windup","起手",0.],["release","出手",.18],["recovery","收招",.89],
		["fallen","倒地下落",.27],["fallen_late","倒地后段",.68]]
	for frame:Array in stages:
		title.text="M8 形态展示 · "+str(frame[1])+"   /   E0 与两条独立进化方向   /   美术夹具，非自然通关"
		for row:Dictionary in nodes:
			if not row.valid:continue
			var v=row.view
			match str(frame[0]):
				"idle":v.guard_animation.enter(&"idle",&"idle",0)
				"windup":v.guard_animation.enter(&"attack_windup",&"attack",.4)
				"release":v.guard_animation.enter(&"heal" if row.kind=="healer" else &"attack_release",&"heal" if row.kind=="healer" else &"attack",.4)
				"recovery":v.guard_animation.enter(&"attack_recovery",&"attack",.4)
				_:v.guard_animation.enter(&"death",&"hurt",.4)
			v.guard_animation.age=v.guard_animation.duration*float(frame[2]);v.render_guard()
		await t.frames(2)
		await t.shot("m8-eight-forms-native-"+str(frame[0]))
	t.observations.append({"native_art_gallery":{"cells":nodes.size(),"missing_art":missing,"display_fits":nodes.map(func(n):return {"key":n.key,"fit":n.display_fit}),"panels":["E0","路线A一进","路线A二进","路线B一进","路线B二进"],"fixture":"Controlled animation poses using native combat renderer; not natural choice or victory, no legacy crown used."}})
	layer.queue_free();await t.frames(2)
