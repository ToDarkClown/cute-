extends Node2D
## Generated M13 runtime projection; source of truth: tests/m3c_seal_ink.gd
## Pure visual, behind actors. Spawned on interaction only. Never holds a
## Control, hitbox, shadow node or callable that buys, opens or awards anything.
const Art=preload("res://scripts/garden_guard/m13/generated/core/m3c_art.gd")
const ROOT="03_locked_cell/"
const LIFE=.70
const HOLD=1.1
var view
var battle_ref:Dictionary
var wave:int
var hints:Dictionary={}
var sparks:Dictionary={}
var theme:=""
static func rect(p:Vector2,wh:Vector2)->Rect2:return Rect2(p-wh*.5,wh)
static func mark(n:CanvasItem,tex:Texture2D,area:Rect2,tint:=Color.WHITE)->void:
	if tex:n.draw_texture_rect(tex,area,false,tint)

static func draw_closed(n:CanvasItem,v,cell:int,p:Vector2)->void:
	var b:Dictionary=v.app.model.state.battle;var cost:int=v.app.model.GrainPads.COST
	var theme_id:String=v.m3c_region()
	var rich:=int(b.food)>=cost
	var editing:bool=b.phase=="prep" and not v.app.modal_open
	var hot:bool=editing and v.m1_hover==cell
	var fx=n.get_node_or_null("M3CSealFeedback")
	var chosen:bool=editing and is_instance_valid(fx) and fx.hints.has(cell) and v.seal_click_pad==int(v.app.model.m1_layout().cell_to_pad[cell])
	var stem:=ROOT+theme_id+"/locked_cell_"+theme_id+"_"
	if hot or chosen:
		var g:=ROOT+("locked_cell_confirm_ring" if chosen else "locked_cell_highlight_unlockable")
		mark(n,Art.tex(g),rect(p,Vector2(53,50)),Color.WHITE if rich else Color(.86,.74,.68,.84))
	var body:=stem+("insufficient_body" if not rich else "confirm_body" if chosen else "body")
	var panel:=Rect2(p-Vector2(22,26),Vector2(44,44))
	mark(n,Art.tex(body),panel)
	mark(n,Art.tex(ROOT+"locked_cell_lock_badge"),rect(p+Vector2(-14,-14),Vector2(15,15)))
	var shift:= -4. if v.app.model.m3_sample=="P08" else 0.
	var price:=rect(p+Vector2(shift,16.5),Vector2(43,20))
	mark(n,Art.tex(ROOT+("locked_cell_cost_plate" if rich else "locked_cell_cost_plate_insufficient")),price)
	var color:=Color("#453728") if rich else Color("#773626")
	n.draw_string(v.app.ui_theme.default_font,price.position+Vector2(13.3,14.4),"%d粮"%cost,HORIZONTAL_ALIGNMENT_CENTER,24.0,11,color)

static func interact(v,cell:int,was_closed:bool)->void:
	if not is_instance_valid(v.m1_ink) or not was_closed or v.app.model.state.battle.phase!="prep":return
	var fx=v.m1_ink.get_node_or_null("M3CSealFeedback")
	if fx==null:
		fx=load("res://scripts/garden_guard/m13/generated/core/m3c_seal_ink.gd").new()
		fx.name="M3CSealFeedback";fx.view=v;fx.battle_ref=v.app.model.state.battle
		fx.wave=fx.battle_ref.wave;fx.theme=v.m3c_region()
		v.m1_ink.add_child(fx)
	# A successful buy is observed only AFTER the native transaction committed.
	# The release happened in the model already. This is not its completion handler.
	if v.app.model.m1_cell_state(cell)!="sealed":
		fx.hints.erase(cell);fx.sparks[cell]=0.
	else:
		fx.hints.clear()
		fx.hints[cell]=0.
	fx.queue_redraw();v.m1_ink.queue_redraw()

func _process(delta:float)->void:
	if not is_instance_valid(view) or not is_same(battle_ref,view.app.model.state.battle) or int(battle_ref.wave)!=wave or battle_ref.phase!="prep":
		_finish();return
	if view.app.paused or view.app.modal_open:return
	var dirty:=false
	for c in hints.keys():
		hints[c]=float(hints[c])+delta
		if float(hints[c])>=HOLD:hints.erase(c);dirty=true
	for c in sparks.keys():
		var old:=floori(float(sparks[c])*10.0)
		sparks[c]=float(sparks[c])+delta
		if float(sparks[c])>=LIFE:sparks.erase(c);queue_redraw()
		elif old!=floori(float(sparks[c])*10.0):queue_redraw()
	if dirty and is_instance_valid(get_parent()):get_parent().queue_redraw()
	if hints.is_empty() and sparks.is_empty():_finish()

func _finish()->void:
	if is_queued_for_deletion():return
	var parent:=get_parent()
	if is_instance_valid(parent):parent.remove_child(self);parent.queue_redraw()
	queue_free()
func _draw()->void:
	if not is_instance_valid(view) or view.app.modal_open:return
	var id:=ROOT+theme+"/locked_cell_"+theme+"_unlock_sheet"
	for c:int in sparks:
		var age:=float(sparks[c]);var i:=mini(6,floori(age*10.0))
		# Reduced motion shows a short, stationary dissolve instead of flying wood.
		var quiet:bool=view.app.model.state.settings.reduced_motion
		var tex:=Art.frame(id,5 if quiet else i)
		var p:=Vector2(60+56*(c%15),88+56*floori(c/15.0))
		mark(self,tex,Rect2(p-Vector2(22,26),Vector2(44,44)),Color(1,1,1,clampf(1.-age/LIFE,0.,1.) if quiet else 1.))
