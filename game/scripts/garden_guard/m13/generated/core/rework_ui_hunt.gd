extends "res://scripts/garden_guard/m13/generated/core/treasure_overlay.gd"
## Generated M13 runtime projection; source of truth: tests/rework_ui_hunt.gd
## Stateful hit feedback for the existing treasure model. Never awards or modifies HP.
var visual_durability:Dictionary={}
var impact := {}
var identity := ""
var previous_wave := -1
var chime_at := -1000

func _ready():
	super._ready()
	identity=str(m.state.battle.id)
	previous_wave=int(m.state.battle.wave)
	name="ReworkTreasure"
	visual_durability=m.left.duplicate()

func display_durability(key):
	return int(visual_durability.get(key,m.left[key])) if "t10_r2_hunt" in m and m.t10_r2_hunt else int(m.left[key])

func settled_contact(key:String,remaining:int):
	if not m.points.has(key):return
	var shown:=int(visual_durability.get(key,m.left[key]))
	visual_durability[key]=mini(shown,remaining)
	if impact.has(key) and impact[key].open and remaining>0:return
	var now:=Time.get_ticks_msec()
	impact[key]={"time":now,"open":remaining==0,"where":m.points[key]}
	if remaining==0 or now-chime_at>155:
		app.audio.sound("order" if remaining==0 else "guard",false)
		chime_at=now
	queue_redraw()

func item_name(key):
	if m.mission in ["G017","G134"]:return super.item_name(key)
	return {"box":"木箱","hay":"草堆","vault":"宝箱"}.get(key,"宝物")

func _process(_delta):
	if not is_instance_valid(app) or m!=app.model or not m.hunt_active():
		visible=false
		return
	visible=true
	var b:Dictionary=m.state.battle
	var now:=Time.get_ticks_msec()
	if identity!=str(b.id) or previous_wave>int(b.wave) or seen>m.history.size():
		impact.clear();visual_durability=m.left.duplicate(); preview_key=""; seen=m.history.size(); message=""; until=0
		identity=str(b.id)
	previous_wave=int(b.wave)
	# Show a settled hit even at 3x, but coalesce same-box hits per UI frame.
	for i in range(seen,m.history.size()):
		var e=m.history[i]
		if e.size()<8 or e[2] not in ["hit","splash"]:continue
		var key=str(e[4])
		if not m.points.has(key):continue
		if e.size()>=9 and e[2]=="hit" and "t10_r2_hunt" in m and m.t10_r2_hunt:continue # renderer signals actual visible contact
		settled_contact(key,int(e[5]))
	seen=m.history.size()
	for key in impact.keys():
		if now-int(impact[key].time)>700:impact.erase(key)
	queue_redraw()

func _draw():
	if not is_instance_valid(app) or m!=app.model or not m.hunt_active():return
	var b:Dictionary=m.state.battle
	var key=at_point(get_local_mouse_position())
	var hovering := not str(key).is_empty()
	if not hovering:key=preview_key if b.phase=="prep" else m.order
	if not m.points.has(key):key=""
	for id in m.points:item(id,id==key or id==m.order)
	if app.modal_open:return
	var brief:bool=m.has_method("m67_active") and m.m67_active()
	if brief:key=preview_key
	if key!="" and m.left.has(key) and (Time.get_ticks_msec()<until or (not brief and (hovering or m.order==key))):
		var ready:=0
		var busy_count:=0
		for g in b.guardians:
			if not m.covers(g,key):continue
			var busy_now:bool=b.phase=="battle" and m.occupied(g)
			if busy_now:busy_count+=1
			else:ready+=1
			if hovering and not app.paused:draw_arc(m.pad_position(g.pad),24,0,TAU,24,Color("cb966a") if busy_now else Color("469973"),2,true)
		var caption: String
		if display_durability(key)==0:caption="已开启"
		elif Time.get_ticks_msec()<until and not message.is_empty():caption=message
		elif b.phase=="prep":caption="%s  %d/%d  ·  %d 位可打" % [item_name(key),display_durability(key),m.treasure_life(key),ready]
		elif ready+busy_count==0:caption=m.reach_hint()
		else:caption="%s  %d/%d  ·  %s" % [item_name(key),display_durability(key),m.treasure_life(key),"等待守卫回防" if ready==0 else "空闲守卫集火"]
		midtag(m.points[key]+Vector2(0,-46),caption)
	var now:=Time.get_ticks_msec()
	for id in impact:
		var hit:Dictionary=impact[id]
		var f:=clampf(float(now-int(hit.time))/690.0,0.0,1.0)
		var p:Vector2=hit.where
		if hit.open:
			if not m.state.settings.reduced_motion:
				for j in 4:
					var q:=p+Vector2.RIGHT.rotated(j*PI*.5-PI*.25)*(15+18*f)
					draw_circle(q,2.5,Color(1,.81,.36,1-f))
			midtag(p+Vector2(0,-31 if m.state.settings.reduced_motion else -31-6*f),"开箱 · +%d 待结算" % int(m.treasure_coin(id)))
		elif not m.state.settings.reduced_motion and f<.42:
			draw_arc(p,21+10*f,PI*.92,PI*1.76,12,Color(1,.88,.54,1-f*2),2,true)

func midtag(pos:Vector2,s:String):
	var font=app.ui_theme.default_font
	var w:float=ceil(font.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x)+17
	var where:=Vector2(clampf(pos.x,w*.5+3,960-w*.5-3),clampf(pos.y,17,518))
	var alpha:=1.0
	if m.has_method("m67_active") and m.m67_active() and not s.begins_with("露出草地"):
		alpha=clampf(float(until-Time.get_ticks_msec())/280.,0.,1.)
	tag(where,s,Color(PAPER,alpha),Color(INK,alpha),15)
