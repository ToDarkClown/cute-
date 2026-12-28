extends Control
## Generated M13 runtime projection; source of truth: tests/treasure_overlay.gd
const INK=Color("543326")
const SUN=Color("ffd451")
const PAPER=Color("fff4ce")
const TEAL=Color("135c52")
const NAMES={"box":"合流小箱","hay":"上路草堆","vault":"下路宝箱"}
var app
var m
var preview_key=""
var seen=0
var sparks=[]
var message=""
var until=0

func item_name(key):
	if m.mission=="G134":return {"box":"南弯小箱","hay":"北弯草堆","vault":"坡地宝箱"}[key]
	return NAMES[key]

func _ready():
	mouse_filter=MOUSE_FILTER_IGNORE
	z_index=12
	m=app.model
	seen=m.history.size()
	app.main_view.trial_click=pick

func at_point(p):
	for key in m.points:
		if p.distance_to(m.points[key])<=27:return key
	return ""

func pick(p,double_click):
	if not m.active() or app.modal_open:return false
	var b=m.state.battle
	var key=at_point(p)
	if key=="" or b.phase not in ["prep","battle"]:return false
	if b.enemies.any(func(e):return m.enemy_position(e).distance_to(p)<30):return false
	if double_click or (app.paused and b.phase=="battle"):return true
	preview_key=key
	message=""
	if b.phase=="battle":
		if m.left[key]==0:message="已经开启"
		elif not m.command_box(b.id,b.wave,key):message=m.reach_hint()
		elif m.order=="":message="已取消 · 保留进度"
		else:message="已指定 · 遇敌自动回防"
		until=Time.get_ticks_msec()+1200
	app.audio.sound("click")
	queue_redraw()
	return true

func _process(_dt):
	if not m.active():return
	if seen>m.history.size():seen=0
	while seen<m.history.size():
		var e=m.history[seen]
		seen+=1
		if e.size()>3 and e[2] in ["hit","splash"]:
			app.audio.sound("guard",false)
			if not m.state.settings.reduced_motion:
				sparks.append([m.points[e[4]],Time.get_ticks_msec(),e[5]==0,e[7],e[2]=="splash"])
	queue_redraw()

func tag(p,s,bg,fg,fs=16):
	var font=app.ui_theme.default_font
	var w=ceil(font.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x)+16
	var r=Rect2(p-Vector2(w/2,14),Vector2(w,28))
	var style=StyleBoxFlat.new()
	style.bg_color=bg
	style.set_corner_radius_all(12)
	style.set_border_width_all(2)
	style.border_color=INK
	draw_style_box(style,r)
	draw_string(font,r.position+Vector2(8,20),s,HORIZONTAL_ALIGNMENT_LEFT,-1,fs,fg)

func display_durability(key):return m.left[key]

func item(key,focus):
	var p=m.points[key]
	var hp=display_durability(key)
	var w=23 if key=="vault" else 19
	if hp==0:
		draw_circle(p,16,TEAL)
		draw_polyline([p+Vector2(-8,0),p+Vector2(-2,6),p+Vector2(9,-7)],PAPER,4,true)
		return
	draw_circle(p+Vector2(1,3),25,Color("602f2144"))
	if focus:draw_arc(p,29,0,TAU,40,SUN,3,true)
	if key=="hay":
		for x in [-10,10,0]:
			var q=p+Vector2(x,abs(x)-10)
			draw_circle(q,14,INK)
			draw_circle(q,11,Color("edaa37"))
			draw_arc(q,6,0,5,15,PAPER,2)
	else:
		draw_rect(Rect2(p-Vector2(w,15),Vector2(w*2,31)),INK)
		draw_rect(Rect2(p-Vector2(w-3,12),Vector2(w*2-6,25)),Color("b96337"))
		draw_rect(Rect2(p-Vector2(w-3,12),Vector2(w*2-6,9)),SUN)
		draw_line(p+Vector2(-w,-2),p+Vector2(w,-2),INK,3)
		draw_rect(Rect2(p-Vector2(4,4),Vector2(8,10)),SUN)
	if hp<m.treasure_life(key):
		draw_polyline([p+Vector2(-9,-14),p+Vector2(-5,-4),p+Vector2(-11,2),p+Vector2(-6,14)],INK,3)
	var leaf=p+Vector2(10,-19)
	draw_colored_polygon([leaf,leaf+Vector2(3,-10),leaf+Vector2(17,-13),leaf+Vector2(13,-2)],SUN)
	draw_polyline([leaf,leaf+Vector2(3,-10),leaf+Vector2(17,-13),leaf+Vector2(13,-2),leaf],INK,2,true)
	var bar=Rect2(p+Vector2(-23,16),Vector2(46,9))
	draw_rect(bar,INK)
	draw_rect(Rect2(bar.position+Vector2(2,2),Vector2(42.0*hp/m.treasure_life(key),5)),SUN)
	if focus:
		draw_string_outline(app.ui_theme.default_font,p+Vector2(-24,8),str(hp),HORIZONTAL_ALIGNMENT_CENTER,48,18,5,INK)
		draw_string(app.ui_theme.default_font,p+Vector2(-24,8),str(hp),HORIZONTAL_ALIGNMENT_CENTER,48,18,PAPER)

func _draw():
	if not m.active():return
	var b=m.state.battle
	var key=at_point(get_local_mouse_position())
	if key=="":key=preview_key if b.phase=="prep" else m.order
	for id in m.points:item(id,id==key or id==m.order)
	var status="点金叶查看远程射程" if b.phase=="prep" else "远程打宝 · 再点取消"
	if m.t10_r2_hunt:status="点宝物查看附近守卫" if b.phase=="prep" else "空闲守卫寻宝 · 再点取消"
	var count=0
	var ready=0
	if key!="" and m.left[key]>0:
		for g in b.guardians:
			if not m.covers(g,key):continue
			count+=1
			var busy=b.phase=="battle" and m.occupied(g)
			if not busy:ready+=1
			draw_arc(m.pad_position(g.pad),29,0,TAU,32,Color("ff8c51") if busy else Color("62f6cd"),4,true)
		status="%s +%d · 可打%d 交战%d" % [item_name(key),m.treasure_coin(key),ready,count-ready]
		if count==0:status=("%s +%d · %s" % [item_name(key),m.treasure_coin(key),m.reach_hint()]) if m.t10_r2_hunt else ("%s +%d · 需要远程守卫" % [item_name(key),m.treasure_coin(key)])
		elif ready==0:status=item_name(key)+" · 等空闲"
	if Time.get_ticks_msec()<until:status=message
	if b.phase in ["victory","defeat"]:status="胜利 · 本次 +%d" % m.paid if b.phase=="victory" else "失守 · 本次 +0"
	tag(Vector2(455,24),"%s · 试验币不入账   待结算 %d   |   %s" % ["主动+溅射" if m.splash else "主动",0 if b.phase=="defeat" else m.pending(),status],PAPER,INK)
	for s in sparks.duplicate():
		var t=(Time.get_ticks_msec()-s[1])/480.0
		if t>=1:
			sparks.erase(s)
			continue
		if s[4]:
			draw_arc(s[3],12+60*t,0,TAU,32,Color(1,.68,.34,1-t),3,true)
			draw_string(app.ui_theme.default_font,s[0]-Vector2(18,25+20*t),"溅射",HORIZONTAL_ALIGNMENT_LEFT,-1,16,PAPER)
		elif t<0.35:draw_dashed_line(s[3],s[0],SUN,3,7)
		for i in 5:draw_circle(s[0]+Vector2.RIGHT.rotated(i*TAU/5)*(15+t*30),4*(1-t),SUN)
		if s[2]:draw_circle(s[0].lerp(Vector2(420,24),t),8,SUN)
