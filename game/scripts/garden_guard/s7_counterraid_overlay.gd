extends Control
## Shared authored nest art and dispatch presentation. The battle model still owns every successful arrival.
const Rule=preload("res://scripts/garden_guard/s7_counterraid.gd")
const Kit=preload("res://scripts/garden_guard/s5_ui_kit.gd")
const TRAVEL := 2.35
const IMPACT := .86
const INKS := [Color("8e4e29"),Color("496749")]
const TINTS := [Color("e99647"),Color("83a362")]
const PALES := [Color("fbebd6"),Color("eaf1dd")]
const PROP_PATHS := [
	"res://assets/garden_guard_s7_4/special_pilots/counterraid_acorn_den.png",
	"res://assets/garden_guard_s7_4/special_pilots/counterraid_leaf_den.png",
]
const FALLBACK := [
	"res://assets/garden_guard_s7_4/forest/props/hero_acorn_workshop.png",
	"res://assets/garden_guard_s7_4/forest/props/hero_leaf_tile_hut.png",
]
var view
var paper:Panel
var header:Label
var title:Label
var detail:Label
var north:Button
var south:Button
var badges:Array[Label]=[]
var helper:Texture2D
var foes:Array[Texture2D]=[]
var dens:Array[Texture2D]=[]
var chip_styles:Array[StyleBoxFlat]=[]
var empty_style:StyleBoxFlat
var ticket:=""
var direction:=""
var t:=0.0
var failed:=false
var impact_age := -1.0
var impact_side := -1
var impact_count := 0
var observed_wave:=-1
var observed_side:=""
var centers:Array[Vector2]=[]
var paths:Array[PackedVector2Array]=[]
var light_motion:=false
var winter_art:=false
var nests:Array[Dictionary]=[]
var impacts:Array[Dictionary]=[]

func label_at(parent:Control,at:Vector2,sz:Vector2,font_px:int,tone:Color)->Label:
	var l:=Label.new()
	l.position=at;l.size=sz;l.mouse_filter=MOUSE_FILTER_IGNORE
	l.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size",font_px);l.add_theme_color_override("font_color",tone)
	parent.add_child(l);return l

func action(lane:int,at:Vector2)->Button:
	var n:=Button.new()
	var id:String=Rule.SIDES[lane]
	n.name="CounterRaid"+id.capitalize();n.position=at;n.size=Vector2(174,54);n.clip_contents=true
	var fill:Color=PALES[lane]
	var edge:Color=TINTS[lane].darkened(.14)
	n.add_theme_stylebox_override("normal",Kit.paper(fill,edge,9,1,2))
	n.add_theme_stylebox_override("hover",Kit.paper(fill.lightened(.14),edge,9,2,2))
	n.add_theme_stylebox_override("pressed",Kit.paper(fill.darkened(.09),edge,9,2))
	n.add_theme_stylebox_override("focus",Kit.Journal.focus_ring(9))
	paper.add_child(n);n.pressed.connect(dispatch.bind(id))
	var icon:=TextureRect.new()
	icon.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;icon.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture=foes[lane];icon.mouse_filter=MOUSE_FILTER_IGNORE;n.add_child(icon);icon.name="Portrait"
	icon.position=Vector2(9,10);icon.size=Vector2(32,32)
	var action_title:=label_at(n,Vector2(47,4),Vector2(121,23),14,INKS[lane])
	action_title.name="ChoiceName"
	var effect:=label_at(n,Vector2(47,26),Vector2(121,21),12,Kit.INK_SOFT)
	effect.name="ChoiceEffect"
	return n

func crop_texture(tex_path:String,region:Rect2)->Texture2D:
	var cropped:=AtlasTexture.new()
	cropped.atlas=load(tex_path);cropped.region=region;cropped.filter_clip=true
	return cropped

func setup(v)->void:
	view=v;name="CounterRaidOverlay";size=view.board.size;mouse_filter=MOUSE_FILTER_IGNORE;z_index=9
	helper=load("res://assets/garden_guard/ui/cute_kit/scene/pinball/pin_radish_0.png")
	foes=[crop_texture("res://assets/garden_guard_s5/shell_thrower/shell_thrower_idle.png",Rect2(10,18,112,110)),
		crop_texture("res://assets/garden_guard_s5_battle_support/wind_hare_idle.png",Rect2(28,23,145,145))]
	paper=Panel.new();paper.name="DispatchNote";paper.position=Vector2(302,12);paper.size=Vector2(376,73)
	paper.add_theme_stylebox_override("panel",Kit.paper(Color("fffaed"),Color("ba996e"),13,2,3))
	paper.mouse_filter=MOUSE_FILTER_IGNORE;add_child(paper)
	header=label_at(paper,Vector2(14,4),Vector2(345,18),11,Kit.LEAF_DARK)
	title=label_at(paper,Vector2(14,20),Vector2(346,24),17,Kit.INK)
	title.add_theme_font_override("font",Kit.font(title.get_theme_font("font"),.48))
	detail=label_at(paper,Vector2(14,46),Vector2(346,22),13,Kit.INK_SOFT)
	north=action(0,Vector2(12,74));south=action(1,Vector2(190,74))
	for lane in 2:
		dens.append(load(PROP_PATHS[lane] if ResourceLoader.exists(PROP_PATHS[lane]) else FALLBACK[lane]))
		chip_styles.append(Kit.paper(PALES[lane],TINTS[lane].darkened(.21),7,1,1))
		var l:=label_at(self,Vector2.ZERO,Vector2(82,21),12,INKS[lane])
		l.name="NestSign"+str(lane);l.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		badges.append(l)
	empty_style=Kit.paper(Color("eee6d6"),Color("ab987f"),7,1,1)
	set_process(false)

func layout_paths(b:Dictionary)->void:
	paths.clear();centers.clear();nests.clear();impacts.clear()
	var m=view.app.model
	winter_art=Rule.spec(b).look=="winter"
	for side in Rule.SIDES:
		nests.append(Rule.target(b,side));impacts.append(Rule.impact(b,side))
	for slot in 2:
		var lane:int=nests[slot].lane
		var points:=PackedVector2Array()
		var length:float=m.path_length(lane)
		# A generated Q04 nest has its own legal grass bay. Legacy campaign/P
		# retains exactly the original offset and the original 97 path samples.
		var bay:Dictionary=view.q04_nest_point(Rule.SIDES[slot]) if view.has_method("q04_nest_point") else {}
		if bay.is_empty():
			for i in 97:
				var dist:=lerpf(length-16.0,39.0,i/96.0)
				points.append(m.enemy_position({"lane":lane,"distance":dist}))
		else:
			var approach:float=bay.approach
			for i in 85:
				points.append(m.enemy_position({"lane":lane,"distance":lerpf(length-16.0,approach,i/84.0)}))
			var at:Vector2=points[-1]
			for i in range(1,13):points.append(at.lerp(bay.point,i/12.0))
		paths.append(points);centers.append(points[-1])
		badges[slot].position=points[-1]+Vector2(-38,29)

func travelling(b:Dictionary)->bool:
	return b.has("counterraid_order") and b.has("counterraid_choice") and b.phase=="prep"

func sync(b:Dictionary)->void:
	visible=b.has("counterraid_choice") and int(b.wave)<=Rule.wave_index(b) and b.phase not in ["goal","defeat","victory"]
	if not visible:set_process(false);return
	var id:=str(b.id);var wave:=int(b.wave);var side:=str(b.counterraid_choice)
	if ticket!=id or centers.is_empty() or (wave==0 and observed_wave>0) or (side=="" and observed_side!=""):
		ticket=id;layout_paths(b);direction="";t=0.0;impact_age=-1.0;impact_side=-1;failed=false
	light_motion=view.app.model.state.settings.reduced_motion
	var order:=str(b.get("counterraid_order",""))
	if order!=direction:
		direction=order;t=0;failed=false
	observed_side=side;observed_wave=wave
	var appear:bool=b.phase=="prep" and not view.app.wave_outro_active() and not view.app.modal_open
	paper.visible=appear
	var pick:=Rule.awaiting(b) and order==""
	north.visible=pick;south.visible=pick
	paper.size.y=137 if pick or failed else 73
	for i in 2:
		var button:Button=north if i==0 else south
		var info:=nests[i]
		var retry_visual: bool=failed and i==0
		var actor: String=info.enemy
		var effect: Dictionary=impacts[i]
		var title_label: Label=button.get_node("ChoiceName")
		var explanation: Label=button.get_node("ChoiceEffect")
		var face: TextureRect=button.get_node("Portrait")
		var title_text: String="拆%s · 少%d只"%[info.name,effect.count]
		title_label.text="重试保存" if retry_visual else title_text
		title_label.add_theme_font_size_override("font_size",12 if title_text.length()>10 else 14)
		explanation.text="不会再次派队" if retry_visual else effect.text
		explanation.add_theme_font_size_override("font_size",11 if explanation.text.length()>11 else 12)
		face.visible=not retry_visual
		if face.get_meta("raid_actor","")!=actor:
			face.set_meta("raid_actor",actor)
			if actor=="shell_thrower":face.texture=foes[0]
			elif actor=="wind_hare":face.texture=foes[1]
			else:face.texture=view.app.art.portrait(actor)
		button.tooltip_text="仅重试保存，不会再次派队。" if retry_visual else "拆%s：取消%s（%s）；另一窝照常来援。"%[info.name,effect.text,info.threat]
		button.accessibility_name="重试保存" if retry_visual else "拆%s，阻止%d只：%s"%[info.name,effect.count,effect.text]
	var journal := "雪埂札记" if winter_art else "田畔札记"
	var mark:=Rule.wave_index(b)
	if wave<mark:
		header.text=journal+"   01 / 03"
		title.text="先守住第一波" if mark==1 else "先守住第 %d 波"%mark
		detail.text="第 %d 波两窝来援，守完前一波可派队拆一窝。"%(mark+1)
	elif pick:
		header.text=journal+"   02 / 03   ·   只能拆一窝"
		title.text="守住了！找一个窝下手"
		detail.text="拆掉一窝，那窝列出的援军就不会来。"
	elif order!="":
		header.text=journal+"   02 / 03   ·   萝卜队出动"
		title.text="沿%s去%s"%[("雪埂" if winter_art else "田埂"),Rule.target(b,order).name]
		detail.text="萝卜队抵达后才能开始第 %d 波。"%(mark+1) if not failed else "反攻结果未保存。请重试，不会重复派队。"
		if failed:north.visible=true
	else:
		var lost:=Rule.target(b,side);var left:=Rule.target(b,Rule.other(side))
		header.text=journal+"   03 / 03   ·   少了 %d 只援军"%impacts[Rule.SIDES.find(side)].count
		title.text="%s已拆，%s照常来援"%[lost.name,left.name]
		detail.text="留意：%s仍有%s，可以先调阵。"%[left.route,Rule.squad_text(left)]
	sync_signs()
	set_process((order!="" and not failed) or impact_age>=0.0)
	queue_redraw()

func sync_signs()->void:
	for lane in 2:
		var badge:=badges[lane]
		var alternate:String=Rule.SIDES[lane]
		var fallen: bool=alternate==observed_side
		badge.text=nests[lane].name+(" · 已拆" if fallen else "  × %d"%impacts[lane].count)
		badge.add_theme_stylebox_override("normal",empty_style if fallen else chip_styles[lane])
		badge.add_theme_color_override("font_color",Kit.INK_MUTED if fallen else INKS[lane])

func dispatch(side:String)->void:
	var m=view.app.model
	if failed and travelling(m.state.battle):
		failed=false;t=TRAVEL;set_process(true);return
	if not Rule.choose(m,side):
		view.app.notify(m.last_error if not m.last_error.is_empty() else "这次反攻已经派出");return
	view.entry_wave=-1;view.refresh()

func _process(dt:float)->void:
	if not is_visible_in_tree():return
	var m=view.app.model;var b:Dictionary=m.state.battle
	if not b.has("counterraid_choice") or str(b.id)!=ticket:hide();set_process(false);return
	if not direction.is_empty() and not failed:
		t+=dt*(TRAVEL/.6 if light_motion else 1.0)
		if t>=TRAVEL:
			var target:int=Rule.SIDES.find(direction)
			if Rule.arrive(m):
				# Neither sync nor a persisted completion has permission to animate.
				if not light_motion:
					impact_age=0.0;impact_side=target;impact_count+=1
				view.entry_wave=-1;view.refresh()
				var selected:Dictionary=nests[target]
				var left:Dictionary=nests[1-target]
				view.app.notify("%s拆掉了！%s还有%s增援。"%[selected.name,left.route,Rule.squad_text(left)])
			else:
				failed=true;sync(b);set_process(false)
	elif impact_age>=0.0:
		impact_age+=dt
		if impact_age>=IMPACT or light_motion:
			impact_age=-1.0;impact_side=-1;set_process(false)
	else:set_process(false)
	queue_redraw()

func place_on_line(points:PackedVector2Array,fraction:float)->Vector2:
	var at:=clampf(fraction,0,1)*float(points.size()-1)
	var lo:=int(at)
	return points[lo].lerp(points[mini(points.size()-1,lo+1)],at-lo)

func shadow(p:Vector2,width:float,opacity:float)->void:
	for i in 3:
		draw_set_transform(p,0,Vector2(1,.30))
		draw_circle(Vector2.ZERO,width+float(i)*2.0,Color(.26,.18,.11,opacity*(.5-.12*i)),true,-1,true)
	draw_set_transform(Vector2.ZERO)

func _paint_snow_ellipse(p:Vector2,radius:Vector2,tone:Color)->void:
	var contour:=PackedVector2Array()
	for k in 32:contour.append(p+Vector2.from_angle(TAU*k/32.0)*radius)
	draw_colored_polygon(contour,tone)

func house(lane:int,p:Vector2,swell:float=0.0,alpha:float=1.0,rotation:float=0.0)->void:
	var tex:=dens[lane]
	var h:float=minf(57,63*tex.get_height()/float(tex.get_width()))
	var w:float=h*tex.get_width()/float(tex.get_height())
	var already_shaking:=swell>0
	draw_set_transform(p,rotation,Vector2(1+.21*swell,1-.34*swell))
	if winter_art:
		# A small powder skirt and roof snow; preserve the familiar two silhouettes.
		_paint_snow_ellipse(Vector2(-7,-2),Vector2(30,4),Color("dfe5ed"))
	draw_texture_rect(tex,Rect2(-w*.5,-h,w,h),false,Color(1.0,1.0-.08*swell,.98,alpha))
	if winter_art:
		var rim:=PackedVector2Array([Vector2(-22,-h*.68),Vector2(-14,-h*.81),Vector2(-7,-h*.85),Vector2(1,-h*.83),Vector2(9,-h*.75),Vector2(16,-h*.65)])
		if lane==1:rim=PackedVector2Array([Vector2(-16,-h*.59),Vector2(-8,-h*.68),Vector2(1,-h*.72),Vector2(10,-h*.68),Vector2(19,-h*.56)])
		draw_polyline(rim,Color("bfc9dc"),5.0,true)
		draw_polyline(rim,Color("f2f4f8"),3.0,true)
	draw_set_transform(Vector2.ZERO)
	if not already_shaking and alpha==1.0:
		draw_line(p+Vector2(23,-2),p+Vector2(25,-41),INKS[lane],2,true)
		draw_colored_polygon(PackedVector2Array([p+Vector2(25,-43),p+Vector2(40,-39),p+Vector2(36,-35),p+Vector2(24,-31)]),TINTS[lane])

func splinter(lane:int,p:Vector2,k:int,angle:float,fade:float,scale_value:float)->void:
	draw_set_transform(p,angle,Vector2.ONE*scale_value)
	var shape:=PackedVector2Array([Vector2(-6,1),Vector2(-1,-4),Vector2(6,-2),Vector2(4,2),Vector2(-4,3)])
	var tone:Color=TINTS[lane].lerp(Color("dca775"),.24+float(k%4)*.09)
	draw_colored_polygon(shape,Color(tone,fade))
	draw_polyline(shape,Color(INKS[lane],fade*.82),1.2,true)
	draw_line(Vector2(-3,0),Vector2(4,-1),Color(PALES[lane],fade*.6),1,true)
	draw_set_transform(Vector2.ZERO)

func wreck(lane:int,p:Vector2,progress:float=1.0)->void:
	draw_set_transform(p,0,Vector2(1,.23))
	draw_circle(Vector2.ZERO,29,Color("b6bbc4") if winter_art else Color("ba9975"),true,-1,true)
	draw_circle(Vector2(-2,-2),18,Color("8c735c"),true,-1,true)
	draw_set_transform(Vector2.ZERO)
	for k in 7:
		var land:=Vector2(-24+k*8,2.0+float(k%3)*3.0)
		splinter(lane,p+land,k,-.4+float(k%4)*.39,1.0,.81 if k%2==0 else .64)
	var ease_value:=smoothstep(.0,.57,progress)
	draw_line(p+Vector2(14,-6),p+Vector2(14+24*ease_value,-27+25*ease_value),INKS[lane],2.0,true)

func attack(lane:int,p:Vector2,u:float)->void:
	if u<.13:
		var crush:=sin(u/.13*PI*.5)
		house(lane,p+Vector2(-crush*3,0),crush,1.0,.06*crush*sin(u*73))
		return
	var time:=u-.13
	wreck(lane,p,clampf(time,0,1))
	# Big, brief, soft-edged impact near the ground, then woody pieces settle.
	var burst:=clampf(time/.34,0,1)
	var fade:=1.0-burst
	if fade>0.0:
		var at:=p+Vector2(0,-3)
		draw_set_transform(at,0,Vector2(1,.43))
		for i in 4:
			draw_arc(Vector2.ZERO,13.0+burst*37.0+float(i)*2.0,PI*.08,TAU-PI*.08,36,Color("f2cea0",fade*(.64-float(i)*.11)),3.0,true)
		draw_set_transform(Vector2.ZERO)
	for k in 12:
		var phase:=clampf(time/(.34+float(k%5)*.054),0,1)
		var x:=float(k-6)*6.8
		var height:=-(27.0+float(k%4)*4.0)*sin(phase*PI)
		var spot:=p+Vector2(x*phase,float(k%5)*2.8+height-15.0*(1-phase))
		if phase<1.0:
			splinter(lane,spot,k,phase*float(k-5)*.55,1.0-smoothstep(.8,1,phase),1.0)
	for k in 7:
		var f:=clampf(time/(.43+float(k%3)*.17),0,1)
		var base:=p+Vector2(float(k-3)*(9.7+f*2),-4.0-f*(16.0+float(k%3)*4.0))
		for w in 3:
			draw_circle(base+Vector2(float(w)*3.0,-float(w)*3.0),4.0+9.0*f+float(w),Color(.87,.92,.98,(1-f)*(.28-float(w)*.056)) if winter_art else Color(.95,.85,.69,(1-f)*(.28-float(w)*.056)),true,-1,true)

func helpers(lane:int,adv:float,step:float)->void:
	for k in 3:
		var f:=clampf(adv*1.20-.08*k,0,1)
		var p:=place_on_line(paths[lane],f)+Vector2((7+k*13)*smoothstep(.7,1.0,f),(k-1)*8+15*smoothstep(.88,1.0,f))
		var cycle:=f*TAU*8.0
		var bounce:=absf(sin(cycle))*5.0 if not light_motion else 0.0
		bounce+=maxf(0.0,sin(clampf(step/.33,0,1)*PI))*10.0 if step>=0.0 else 0.0
		shadow(p,8.0,0.22)
		draw_set_transform(p+Vector2(0,-bounce-3),0.0 if light_motion else -.12+.11*sin(cycle),Vector2.ONE)
		draw_texture_rect(helper,Rect2(-10,-24,21,29),false)
		draw_set_transform(Vector2.ZERO)

func _draw()->void:
	if centers.size()!=2:return
	for lane in 2:
		var p:=centers[lane]+Vector2(0,15)
		var broken:bool=observed_side==Rule.SIDES[lane]
		shadow(p,29.0,.25)
		if impact_side==lane and impact_age>=0.0:
			attack(lane,p,impact_age)
		elif broken:wreck(lane,p)
		else:house(lane,p)
		if view.has_method("m3c_glyph"):
			if broken:
				view.m3c_glyph(self,"counterraid_demolished_seal",p+Vector2(16,-2),Vector2(19,19))
			elif direction==Rule.SIDES[lane] or (direction=="" and Rule.awaiting(view.app.model.state.battle)):
				view.m3c_glyph(self,"counterraid_target_selected" if direction!="" else "counterraid_target_selectable",p+Vector2(0,-2),Vector2(76,24))
	if direction!="":
		var lane:int=Rule.SIDES.find(direction)
		if not light_motion:
			for i in range(4,95,6):
				var point:=paths[lane][i]
				draw_circle(point,2.25,Color(TINTS[lane],.80),true,-1,true)
		helpers(lane,t/TRAVEL,-1.0)
	elif impact_side>=0 and impact_age<.49:
		helpers(impact_side,1.0,impact_age-.12)
