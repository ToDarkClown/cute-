extends Node2D
const Scout=preload("res://scripts/garden_guard/s7_frontline_outpost.gd")
# Stand on the near side of the lower road; keep the gameplay contact point unchanged.
const FOOT_OFFSET:=Vector2(5,12)
const ATTACK_PATH:="res://assets/garden_guard/frontline_scarecrow/dusk_attack.png"
const DEATH_PATH:="res://assets/garden_guard/frontline_scarecrow/dusk_death.png"
var app
var attack: Texture2D
var death: Texture2D
var stamp := ""
var fall_tail: float = 0.0
var recovery_ping: float = 0.0
var recovery_gain: int = 0
var recovery_seen: int = 0
var recovery_battle: String = ""
func setup(host) -> void:
	name = "FrontlineScout"
	app = host
	# A synced checkout can receive the source PNGs before rebuilding its import
	# cache. Keep the approved previous pair together until both new imports exist.
	attack=load(ATTACK_PATH) as Texture2D if ResourceLoader.exists(ATTACK_PATH) else null
	death=load(DEATH_PATH) as Texture2D if ResourceLoader.exists(DEATH_PATH) else null
	if attack==null or death==null:
		attack=load("res://assets/garden_guard/frontline_scarecrow/attack.png")
		death=load("res://assets/garden_guard/frontline_scarecrow/death.png")
	var b: Dictionary=app.model.state.battle
	recovery_battle=b.get("id","")
	recovery_seen=int(b.get("outpost",{}).get("recovery_wave",0))
	refresh()
func _process(dt:float) -> void:
	if is_instance_valid(app):
		var b: Dictionary=app.model.state.battle
		var completed: int=b.get("outpost",{}).get("recovery_wave",0)
		recovery_ping=maxf(0.0,recovery_ping-dt)
		if recovery_battle!=b.get("id","") or completed<recovery_seen:
			recovery_battle=b.get("id","")
			recovery_ping=0.0
		elif completed>recovery_seen:
			recovery_gain=int(b.outpost.get("recovery_amount",0))
			recovery_ping=1.7 if recovery_gain>0 else 0.0
		recovery_seen=completed
		if b.has("outpost") and b.outpost.hp==0 and b.phase!="battle":
			fall_tail=minf(15.0,fall_tail+dt*20.0)
		elif not b.has("outpost") or b.outpost.hp>0:fall_tail=0.0
	refresh()
func refresh() -> void:
	if not is_instance_valid(app):return
	var b: Dictionary=app.model.state.battle
	visible=b.has("outpost")
	if not visible:return
	position=Scout.point(app.model)+FOOT_OFFSET
	var s: Dictionary=b.outpost
	var key: String="%d/%d/%d/%d/%s/%s"%[s.hp,frame(s),s.face,roundi(minf(recovery_ping,0.36)*30),b.phase,app.model.state.profile.get(Scout.claim_key(b),false)]
	if key!=stamp:
		stamp=key
		queue_redraw()
func frame(s: Dictionary) -> int:
	if s.hp<=0:return mini(5,maxi(0,(s.clock-s.fell+int(fall_tail))/3))
	var age: int=s.clock-s.start
	return mini(5,age/2) if age>=0 and age<Scout.SWING_TICKS else 0
func _draw() -> void:
	if not is_instance_valid(app):return
	var b: Dictionary=app.model.state.battle
	if not b.has("outpost"):return
	var s: Dictionary=b.outpost
	var tex: Texture2D=attack if s.hp>0 else death
	var flip:=float(s.face)
	var rect:=Rect2(-40,-70,80,80)
	draw_set_transform(Vector2.ZERO,0.0,Vector2(flip,1))
	if tex:
		var cell:=Vector2(tex.get_width()/6.0,tex.get_height())
		draw_texture_rect_region(tex,rect,Rect2(Vector2(frame(s)*cell.x,0),cell))
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE)
	if s.hp<=0:return
	var panel:=Rect2(-22,4,44,5)
	draw_rect(panel,Color("554539"))
	draw_rect(Rect2(-21,5,42.0*s.hp/Scout.hp_limit(s),3),Color("9fc47e"))
	if recovery_ping>0:
		var font: Font=app.ui_theme.default_font
		var alpha:=clampf(recovery_ping/0.36,0.0,1.0)
		var feedback: String="+%d"%recovery_gain
		draw_string_outline(font,Vector2(-30,24),feedback,HORIZONTAL_ALIGNMENT_CENTER,60,12,3,Color(0.23,0.29,0.18,alpha))
		draw_string(font,Vector2(-30,24),feedback,HORIZONTAL_ALIGNMENT_CENTER,60,12,Color(0.84,0.97,0.64,alpha))
	if b.phase=="prep":
		var caption := "守住前哨"
		if app.model.state.profile.get(Scout.claim_key(b),false):caption="前哨已获谢礼"
		elif Scout.reward(s)>0:caption+="  +%d"%Scout.reward(s)
		var font: Font=app.ui_theme.default_font
		draw_string_outline(font,Vector2(-68,-67),caption,HORIZONTAL_ALIGNMENT_CENTER,136,12,3,Color("574938"))
		draw_string(font,Vector2(-68,-67),caption,HORIZONTAL_ALIGNMENT_CENTER,136,12,Color("fff2c6"))
