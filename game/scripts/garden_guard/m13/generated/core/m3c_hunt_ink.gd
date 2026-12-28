extends "res://scripts/garden_guard/m13/generated/core/m1_g134_hunt_ink.gd"
## Generated M13 runtime projection; source of truth: tests/m3c_hunt_ink.gd
## M3-C presentation only. model.left, command_box, chip, pending/settle and cell state remain authoritative.
const Sprites=preload("res://scripts/garden_guard/m13/generated/core/m3c_hunt_sprites.gd")
var art=Sprites.new()
var region:=""
var elapsed:=0.0
var flashes:Dictionary={}
var bursts:Dictionary={}
var confirmed:Dictionary={}
var displayed_open:Dictionary={}
var receipt_count:Dictionary={}
var initial_claims:Dictionary={}
var old_mouse:=Vector2.INF
var old_order:=""
var old_mod:=false
var old_pause:=false
var old_phase:=""
var old_tick:=-1
var old_caption:=false
var hover_id:=""
var old_quiet:=false

func _enter_tree():
	# A detached board may be reattached. Do not keep its old biome textures alive.
	if not region.is_empty() and art.bodies.is_empty():art.prepare(region)

func _exit_tree():
	art=Sprites.new()

func _ready():
	super._ready()
	if m.has_method("m67_active") and m.m67_active():
		z_index=0
		var actors:Node=app.main_view.actor_layer
		if actors.get_parent()==get_parent():get_parent().move_child(self,actors.get_index())
	region=str(app.main_view.m3c_region())
	art.prepare(region)
	initial_claims=m.claimed.duplicate()
	for k in m.points:
		if int(m.left[k])<=0:displayed_open[k]=true

func pick(p,double_click):
	var prior:String=str(m.order)
	var key:String=str(at_point(p))
	var handled:bool=super.pick(p,double_click)
	if handled and not double_click and key!="" and not app.paused:
		if m.has_method("m67_active") and m.m67_active():until=Time.get_ticks_msec()+1850
		if (m.state.battle.phase=="battle" and prior!=m.order and m.order==key) or (m.state.battle.phase=="prep" and preview_key==key):
			confirmed[key]=elapsed
			queue_redraw()
	return handled

func settled_contact(key:String,remaining:int):
	if not is_instance_valid(app) or m!=app.model or not m.points.has(key):return
	if remaining<int(m.left[key]):return # an old in-flight effect after retry
	var before:=int(visual_durability.get(key,m.left[key]))
	if remaining>=before:return # late/duplicate arrival may never reopen/reward
	visual_durability[key]=remaining
	flashes[key]=elapsed
	if remaining==0 and not displayed_open.has(key):
		displayed_open[key]=true
		receipt_count[key]=int(receipt_count.get(key,0))+1
		bursts[key]=elapsed
		confirmed.erase(key)
	var now:=Time.get_ticks_msec()
	if remaining==0 or now-chime_at>155:
		app.audio.sound("order" if remaining==0 else "guard",false)
		chime_at=now
	queue_redraw()

func restore_visual():
	flashes.clear();bursts.clear();confirmed.clear();displayed_open.clear();receipt_count.clear()
	visual_durability=m.left.duplicate()
	preview_key="";message="";until=0
	for k in m.points:
		if int(m.left[k])<=0:displayed_open[k]=true
	queue_redraw()

func _process(delta):
	if not is_instance_valid(app) or m!=app.model or not m.hunt_active():
		visible=false
		return
	visible=true
	var b:Dictionary=m.state.battle
	if identity!=str(b.id) or previous_wave>int(b.wave) or seen>m.history.size():
		identity=str(b.id);seen=m.history.size();restore_visual()
	previous_wave=int(b.wave)
	if not app.paused:elapsed+=delta*maxf(.1,app.speed)
	for idx in range(seen,m.history.size()):
		var e:Array=m.history[idx]
		if e.size()>0 and str(e[0])=="retry":
			restore_visual()
		elif e.size()>=8 and str(e[2]) in ["hit","splash"]:
			if e.size()>=9 and e[2]=="hit" and m.t10_r2_hunt:continue
			settled_contact(str(e[4]),int(e[5]))
	seen=m.history.size()
	var dirty:bool=not app.paused and not (bursts.is_empty() and flashes.is_empty() and confirmed.is_empty())
	if dirty:
		expire(bursts,1.15);expire(flashes,.15);expire(confirmed,.44)
	var pointer:=get_local_mouse_position()
	if pointer!=old_mouse or dirty:
		var hovered:=str(at_point(pointer))
		dirty=dirty or hovered!=hover_id
		hover_id=hovered;old_mouse=pointer
	var caption_on:bool=Time.get_ticks_msec()<until
	var quiet:bool=m.state.settings.reduced_motion
	if old_order!=str(m.order) or old_mod!=app.modal_open or old_phase!=b.phase or old_pause!=app.paused or old_caption!=caption_on or old_quiet!=quiet:
		dirty=true
	if m.has_method("m67_active") and m.m67_active():
		if caption_on and (old_tick!=b.tick or until-Time.get_ticks_msec()<300):dirty=true
	elif old_tick!=b.tick and (hover_id!="" or m.order!=""):dirty=true
	old_order=str(m.order);old_mod=app.modal_open;old_phase=str(b.phase);old_pause=app.paused
	old_tick=int(b.tick);old_caption=caption_on;old_quiet=quiet
	if dirty:queue_redraw()

func expire(entries:Dictionary,after:float):
	for key in entries.keys():
		if elapsed-float(entries[key])>=after:entries.erase(key)

func kind_state(key:String)->String:
	var hp:int=display_durability(key)
	if hp<=0:return "breaking" if bursts.has(key) else "released"
	var ratio:float=float(hp)/float(m.treasure_life(key))
	if ratio<=.35:return "damaged_heavy"
	if ratio<=.70:return "damaged_light"
	return "intact"

func item(key,focus):
	if not art.bodies.has(key):return
	var p:Vector2=m.points[key]
	var visual_size:=2.0 if m.m1_box_feet(key).size()==4 else 1.0
	var state:=kind_state(str(key))
	var quiet:bool=m.state.settings.reduced_motion
	if state=="released":return
	if state=="breaking":
		var credit:=0 if initial_claims.has(m.mission+"/"+str(key)) else int(m.treasure_coin(key))
		art.puff(self,str(key),p,elapsed-float(bursts[key]),quiet,credit,visual_size)
		return
	var selected:bool=focus or confirmed.has(key)
	var flash:=clampf(1.0-(elapsed-float(flashes.get(key,-1)))/.15,0,1)
	var center:=p+Vector2(0,-2)
	var dim:=Vector2(48,48) if key=="hay" else Vector2(46,46)
	if selected:Sprites.blit(self,art.ui.focus_frame,p,Vector2(55,55)*visual_size)
	if flash>0 and not quiet:center+=Vector2(1.5,-1.2)*flash
	Sprites.blit(self,art.bodies[key][state],center,dim*visual_size)
	if confirmed.has(key) and not quiet:
		var n:=mini(5,floori((elapsed-float(confirmed[key]))*14))
		Sprites.blit(self,art.confirm[n],p,Vector2(54,54)*visual_size,.85)
	art.hp(self,p+Vector2(0,19)*visual_size,float(display_durability(key))/m.treasure_life(key),flash)
	if m.claimed.has(m.mission+"/"+str(key)):
		Sprites.blit(self,art.ui.claimed_badge,p+Vector2(16,-13)*visual_size,Vector2(19,19))
	else:
		# A small brass token, not a task arrow: identifies treasure among real farm props.
		var badge:=p+Vector2(15,-14)*visual_size
		draw_circle(badge,5.1,Color("#795136"),true,-1,true)
		Sprites.blit(self,art.fx.coin_small,badge,Vector2(11,11))
	if flash>0 and not quiet:
		Sprites.blit(self,art.fx.hit_star,p+Vector2(11,-9),Vector2(16,16),flash)

func m3c_snapshot(key:String)->Dictionary:
	return {"region":region,"state":kind_state(key),"logical":int(m.left[key]),"displayed":int(display_durability(key)),
		"picked":at_point(m.points[key])==key,"order":str(m.order),"preview":str(preview_key),"breaks":int(receipt_count.get(key,0)),
		"frame":mini(7,floori(maxf(0,elapsed-float(bursts.get(key,elapsed))-.055)*12)) if bursts.has(key) else -1,
		"claimed":m.claimed.has(m.mission+"/"+key),"missing":art.missing.duplicate()}

