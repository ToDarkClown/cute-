extends RefCounted
## Generated M13 runtime projection; source of truth: tests/m2_g134_occlusion.gd
const M32Perf=preload("res://tests/m32_perf_clock.gd")
## G134 M2 only. No writes to units or their animation/tint/material/foot.
## Coordinates here are actor_layer (board) coordinates, not screen pixels.
const FaceWindows=preload("res://scripts/garden_guard/m13/generated/core/m2_g134_face_window.gd")
const Masks=preload("res://scripts/garden_guard/m13/generated/core/m2_g134_frame_masks.gd")
const Edge=preload("res://tests/m2_g134_outline.gdshader")
const FACE := {
	"bigmouth":Vector2(.48,.57), "longneck":Vector2(.5,.23),
	"mushroom":Vector2(.50,.64), "fog":Vector2(.5,.53),
	"bell":Vector2(.5,.52), "deepseek":Vector2(.48,.48),
	"claude":Vector2(.50,.48), "healer":Vector2(.48,.56)}
class Shoe extends Node2D:
	var kind:=0
	func set_kind(k:int)->void:
		if kind==k:return
		kind=k;visible=k>0;z_index=1 if k==2 else 0;queue_redraw()
	func _draw()->void:
		if kind==0:return
		# Wax and leaf ink. The open toe does not become a deployment pad.
		var is_hot:=kind==2
		var w:=24.0 if is_hot else 12.5
		draw_set_transform(Vector2(0,3),0,Vector2(1,.36))
		draw_arc(Vector2.ZERO,w,.12,PI-.12,22,Color(.39,.27,.15,.65 if is_hot else .30),3.3 if is_hot else 2.0,true)
		if is_hot:
			draw_arc(Vector2.ZERO,w-1.2,.17,PI-.17,22,Color("#f4db9e"),2.1,true)
			draw_arc(Vector2.ZERO,w+1.0,PI+.23,TAU-.23,22,Color(.51,.60,.34,.74),2.1,true)
			draw_set_transform(Vector2(0,3),0,Vector2.ONE)
			# Leave two seed tips visible outside the 34px compact health strip.
			for side in [-1,1]:
				var pts:=PackedVector2Array([Vector2(side*20,-.5),Vector2(side*24,-5),Vector2(side*25,-2),Vector2(side*22,1)])
				draw_colored_polygon(pts,Color("#9b7546"))
				draw_line(Vector2(side*22,-1),Vector2(side*24,-3),Color("#fff0ca"),1.4,true)

# Actors commit their own palette/animation alpha at normal priority.
# One local late pass composes after those commits, without changing their clocks.
class LatePass extends Node:
	var owner_view
	var controller
	func _process(dt:float)->void:
		if is_instance_valid(owner_view) and owner_view.m2_enabled() and owner_view.is_visible_in_tree():
			var started:=M32Perf.clock()
			controller.tick(owner_view,dt)
			M32Perf.count("overlap",started)

var late:Node
func mount(view)->void:
	if is_instance_valid(late) and not late.is_queued_for_deletion() and late.get_parent()==view.board:return
	late=LatePass.new()
	late.name="M2VisualComposition"
	late.owner_view=view
	late.controller=self
	late.process_priority=8
	view.board.add_child(late)

var masks:=Masks.new()
var windows:=FaceWindows.new()
var actors:Dictionary={}
var samples:Dictionary={}
var pairs:Array=[]
var last_layout:=PackedInt64Array()
var focus:=-1
var elapsed:=1.0
var dirty:=true
var last_phase:=""
var actual_contacts:=0
var last_part_test_count:=0

func invalidate()->void:
	dirty=true

func clear()->void:
	if is_instance_valid(late):late.queue_free()
	late=null
	for id in actors:_retire(actors[id])
	actors.clear();samples.clear();pairs.clear();last_layout.clear();windows.clear()
	focus=-1;elapsed=1.0;dirty=true;actual_contacts=0

func _retire(rec:Dictionary)->void:
	var v=rec.v
	if is_instance_valid(v):
		v.sprite_factor=float(rec.native_scale)*float(rec.get("stage",1.0))*(float(rec.fit) if v.has_meta(&"m45_v5_tier") else 1.0)
		windows.release(v.sprite)
		if is_instance_valid(rec.hat_node):windows.release(rec.hat_node)
		if is_instance_valid(v.sprite):v.sprite.modulate.a=float(rec.body_base)
		if is_instance_valid(rec.hat_node):rec.hat_node.modulate.a=float(rec.hat_base)
	for item in [rec.shoe,rec.edge,rec.hat_edge]:
		if is_instance_valid(item):item.queue_free()

func _outline(parent:Node2D)->Sprite2D:
	var p:=Sprite2D.new()
	p.name="M2BuriedContour"
	p.visible=false;p.z_index=1
	var ink:=ShaderMaterial.new()
	ink.shader=Edge
	p.material=ink
	parent.add_child(p)
	return p

func _make(v)->Dictionary:
	var shoe:=Shoe.new()
	shoe.name="M2FootInk";shoe.visible=false;shoe.show_behind_parent=true
	v.add_child(shoe);v.move_child(shoe,0)
	return {"v":v,"shoe":shoe,"edge":null,"hat_edge":null,
		"native_scale":float(v.get_meta(&"m45_v5_rest",v.sprite_factor)),"stage":float(v.get_meta(&"m45_v5_stage",1.0)),"fit":1.0,"fit_goal":1.0,
		"body_base":v.sprite.modulate.a,"hat_node":null,"hat_base":1.0,
		"body_alpha":1.0,"hat_alpha":1.0,"body_goal":1.0,"hat_goal":1.0,
		"body_windows":[],"hat_windows":[],"body_contacts":[],"hat_contacts":[],"dense":false,"focus":false}

func geometry(id:int)->Dictionary:
	if not samples.has(id):return {}
	var s:Dictionary=samples[id]
	return {"body":s.body.bounds if not s.body.is_empty() else Rect2(),
		"hat":s.hat.bounds if not s.hat.is_empty() else Rect2(),"face":s.face,"foot":s.foot}

func _sample(rec:Dictionary)->Dictionary:
	var v=rec.v
	var sprite:AnimatedSprite2D=v.sprite
	var mat:Transform2D=v.transform*sprite.transform
	var tex:=masks.frame(sprite)
	var body:Dictionary=masks.part(tex,mat,sprite.offset,sprite.centered,sprite.flip_h,sprite.flip_v)
	var hat:Dictionary={}
	var rig=sprite.get_meta("cosmetic_rig") if sprite.has_meta("cosmetic_rig") else null
	var h:Sprite2D=rig.head if is_instance_valid(rig) else null
	if rec.hat_node!=h:
		if is_instance_valid(rec.hat_node):windows.release(rec.hat_node)
		if is_instance_valid(rec.hat_node):rec.hat_node.modulate.a=float(rec.hat_base)
		rec.hat_node=h;rec.hat_base=h.modulate.a if h!=null else 1.0
	if h!=null and h.visible and h.texture!=null:
		hat=masks.part(h.texture,mat*h.transform,h.offset,h.centered,h.flip_h,h.flip_v)
	var f:=Rect2()
	if not body.is_empty():
		var b:Rect2=body.bounds
		var at:Vector2=FACE.get(v.actor,Vector2(.5,.5))
		if sprite.flip_h:at.x=1.0-at.x
		var dim:=Vector2(minf(26.0,b.size.x*.52),minf(22.0,b.size.y*.42))
		f=Rect2(b.position+b.size*at-dim*.5,dim)
	return {"body":body,"hat":hat,"face":f,"foot":v.position,"body_tex":tex}

func _focus(view)->int:
	if view.app.model.state.battle.phase!="prep" or view.app.modal_open or not view.app.aim_tool.is_empty() or view.app.small_mode():return -1
	if is_instance_valid(view.guard_tip) and view.guard_tip.visible:
		var card_id:int=view.guard_tip.get_meta("m2_guard_id",view.selected_guard_id)
		if actors.has(card_id):return card_id
	if view.m1_hover>=0:
		var pt:=Vector2(60+56*(view.m1_hover%15),88+56*floori(view.m1_hover/15.0))
		var g:Dictionary=view.guard_at(pt)
		if not g.is_empty() and actors.has(int(g.id)):return int(g.id)
	if view.m1_grid_visible() and view.selected_guard_id>=0 and actors.has(int(view.selected_guard_id)):return view.selected_guard_id
	return -1

func _wire(view)->bool:
	var signature:=PackedInt64Array()
	var present:Dictionary={}
	for g:Dictionary in view.app.model.state.battle.guardians:
		var id:=int(g.id)
		var v=view.nodes.get(id)
		if int(g.hp)<=0 or not is_instance_valid(v) or not v.visible:continue
		present[id]=true
		if not actors.has(id) or actors[id].v!=v:
			if actors.has(id):_retire(actors[id])
			actors[id]=_make(v)
		if v.has_meta(&"m45_v5_stage"):
			actors[id].stage=float(v.get_meta(&"m45_v5_stage"))
		signature.append(id);signature.append(int(g.pad));signature.append(v.get_instance_id())
	for id in actors.keys():
		if not present.has(id):
			_retire(actors[id]);actors.erase(id);samples.erase(id)
	if signature==last_layout:return false
	last_layout=signature
	pairs.clear()
	for rec:Dictionary in actors.values():rec.dense=false
	var ids:=actors.keys()
	for i in ids.size():
		var a:int=ids[i]
		for j in range(i+1,ids.size()):
			var b:int=ids[j]
			var va=actors[a].v
			var vb=actors[b].v
			var delta:Vector2=(va.position-vb.position).abs()
			# Broad phase admits a tall hat extending past an adjoining row.
			if delta.x>113.0 or delta.y>113.0:continue
			var front:bool=va.position.y>vb.position.y or (is_equal_approx(va.position.y,vb.position.y) and va.get_index()>vb.get_index())
			pairs.append(Vector2i(b,a) if front else Vector2i(a,b))
			if delta.x<57 and delta.y<57:
				actors[a].dense=true;actors[b].dense=true
	# Only oversize neighbours get a small rest-size correction. Never measure
	# each animation pose for this: a swinging weapon must not pump the scale.
	for rec:Dictionary in actors.values():
		rec.fit_goal=1.0
		# T10 leaf arrows use the animated ear. Never change its render origin.
		if not rec.dense or rec.v.actor=="longneck":continue
		var fs:SpriteFrames=rec.v.sprite.sprite_frames
		if not fs.has_animation("idle") or fs.get_frame_count("idle")==0:continue
		var alpha:Dictionary=masks.shape(fs.get_frame_texture("idle",0))
		if alpha.is_empty():continue
		var painted:Vector2=Rect2(alpha.trim).size*float(rec.native_scale)
		var ratio:=maxf(painted.x/54.0,painted.y/70.0)
		rec.fit_goal=clampf(1.0-(ratio-1.0)*.38,.92,1.0)
	return true

## Narrow phase requires both alpha masks to be painted at the same samples.
## Return a tight contact region for the outline and a weighted occupied area.
func _contact(back:Dictionary,front:Dictionary,face:Rect2)->Dictionary:
	if back.is_empty() or front.is_empty():return {}
	var overlap:Rect2=back.bounds.intersection(front.bounds)
	if overlap.size.x<1.6 or overlap.size.y<1.6:return {}
	last_part_test_count+=1
	var hits:=0
	var important:=0
	var small:=Rect2()
	for y in range(ceili(overlap.position.y)+1,ceili(overlap.end.y),3):
		for x in range(ceili(overlap.position.x)+1,ceili(overlap.end.x),3):
			var p:=Vector2(x,y)
			if not Masks.ink_at(front,p) or not Masks.ink_at(back,p):continue
			small=small.expand(p) if hits else Rect2(p,Vector2.ZERO)
			hits+=1
			if face.has_point(p):important+=1
	if hits<2:return {}
	return {"area":hits*9,"face":important*9,"bounds":small.grow(2.75)}

func _contact_fast(back:Dictionary,front:Dictionary,face:Rect2)->Dictionary:
	if back.is_empty() or front.is_empty():return {}
	var overlap:Rect2=back.bounds.intersection(front.bounds)
	if overlap.size.x<1.6 or overlap.size.y<1.6:return {}
	last_part_test_count+=1
	# Same world-space lattice, affine transforms, alpha bits, bounds and counts.
	# Hoist the invariant dictionaries and avoid two scripted calls per sample.
	var fi:Transform2D=front.inv;var bi:Transform2D=back.inv
	var fs:Vector2=front.data["size"];var bs:Vector2=back.data["size"]
	var fr:PackedInt32Array=front.data.rows;var br:PackedInt32Array=back.data.rows
	var hits:=0;var important:=0;var small:=Rect2()
	for y in range(ceili(overlap.position.y)+1,ceili(overlap.end.y),3):
		for x in range(ceili(overlap.position.x)+1,ceili(overlap.end.x),3):
			var p:=Vector2(x,y);var q:=fi*p
			var ix:=floori(q.x/fs.x*Masks.N);var iy:=floori(q.y/fs.y*Masks.N)
			if ix<0 or iy<0 or ix>=Masks.N or iy>=Masks.N or not (fr[iy]&(1<<ix)):continue
			q=bi*p;ix=floori(q.x/bs.x*Masks.N);iy=floori(q.y/bs.y*Masks.N)
			if ix<0 or iy<0 or ix>=Masks.N or iy>=Masks.N or not (br[iy]&(1<<ix)):continue
			small=small.expand(p) if hits else Rect2(p,Vector2.ZERO)
			hits+=1
			if face.has_point(p):important+=1
	if hits<2:return {}
	return {"area":hits*9,"face":important*9,"bounds":small.grow(2.75)}

func _collect(a:int,b:int)->void:
	var back:Dictionary=samples[a]
	var front:Dictionary=samples[b]
	for rkey in ["body","hat"]:
		for fkey in ["body","hat"]:
			var c:=_contact_fast(back[rkey],front[fkey],back.face) if M32Perf.enabled else _contact(back[rkey],front[fkey],back.face)
			if c.is_empty():continue
			actual_contacts+=1
			actors[a][rkey+"_contacts"].append(c)
			# Ordinary idle/battle: uncover the face locally, not the entire
			# front actor. Faces covered only by a brim affect only the hat.
			if rkey=="body" and float(c.face)>=27 and back.face.has_area():
				var share:=float(c.face)/float(back.face.get_area())
				if share>=.055:
					actors[b][fkey+"_windows"].append({"face":back.face,"share":share})
			# No permanent transparency. Body and brim alpha are separate
			# properties; hurt/boost colors, particles, HP, badges stay untouched.
			if a==focus:
				var area:=float(c.area)
				if area>=36.0 or float(c.face)>=9:
					var weight:=clampf((area+float(c.face)*2.0)/340.0,0.0,1.0)
					var amt:=lerpf(.83,.57,weight) if fkey=="body" else lerpf(.72,.40,weight)
					var key:String=fkey+"_goal"
					actors[b][key]=minf(float(actors[b][key]),amt)

func _draw_edge(rec:Dictionary,key:String,part:Dictionary,source,tex:Texture2D,contacts:Array)->void:
	var e:Sprite2D=rec[key]
	if contacts.is_empty() or part.is_empty() or tex==null:
		if is_instance_valid(e):e.hide()
		return
	if not is_instance_valid(e):
		e=_outline(rec.v)
		rec[key]=e
	var xf:Transform2D=source.transform if key=="edge" else rec.v.sprite.transform*source.transform
	e.transform=xf;e.texture=tex;e.centered=source.centered;e.offset=source.offset
	e.flip_h=source.flip_h;e.flip_v=source.flip_v
	var full:=Rect2(Vector2.ZERO,Vector2.ONE)
	if tex is AtlasTexture and tex.atlas!=null:
		var dim:Vector2=tex.atlas.get_size()
		full=Rect2((tex.region.position+Vector2(.5,.5))/dim,(tex.region.size-Vector2(1,1))/dim)
	e.material.set_shader_parameter("atlas_clip",Vector4(full.position.x,full.position.y,full.end.x,full.end.y))
	var inv:Transform2D=(rec.v.transform*xf).affine_inverse()
	contacts.sort_custom(func(x,y):return x.area>y.area)
	for i in 3:
		var uniform_rect:=Vector4.ZERO
		if i<contacts.size():
			var box:Rect2=inv*Rect2(contacts[i].bounds)
			uniform_rect=Vector4(box.position.x,box.position.y,box.size.x,box.size.y)
		e.material.set_shader_parameter("contact"+str(i),uniform_rect)
	e.material.set_shader_parameter("ink",Color("#ffe7af") if rec.focus else Color(.39,.27,.19,.84))
	e.material.set_shader_parameter("width_px",2.8 if rec.focus else 2.0)
	e.visible=true

func _paint(dt:float,reduced:bool)->void:
	var k:=1.0 if reduced else clampf(dt*20.0,.0,1.0)
	for id in actors:
		var r:Dictionary=actors[id]
		var v=r.v
		if not is_instance_valid(v):continue
		r.fit=lerpf(float(r.fit),float(r.fit_goal),k)
		if absf(float(r.fit)-float(r.fit_goal))<.001:r.fit=r.fit_goal
		var display_size:=float(r.native_scale)*float(r.fit)*float(r.stage)
		if not is_equal_approx(v.sprite_factor,display_size):v.sprite_factor=display_size
		r.body_alpha=lerpf(float(r.body_alpha),float(r.body_goal),k)
		r.hat_alpha=lerpf(float(r.hat_alpha),float(r.hat_goal),k)
		if absf(float(r.body_alpha)-float(r.body_goal))<.008:r.body_alpha=r.body_goal
		if absf(float(r.hat_alpha)-float(r.hat_goal))<.008:r.hat_alpha=r.hat_goal
		var ba:=float(r.body_base)*float(r.body_alpha)
		if not is_equal_approx(v.sprite.modulate.a,ba):v.sprite.modulate.a=ba
		if is_instance_valid(r.hat_node):
			# Hat inherits body alpha; avoid applying two fades to the same hat.
			var ha:=float(r.hat_base)*minf(1.0,float(r.hat_alpha)/maxf(.01,float(r.body_alpha)))
			if not is_equal_approx(r.hat_node.modulate.a,ha):r.hat_node.modulate.a=ha

func tick(view,dt:float)->void:
	if not is_instance_valid(view.board):clear();return
	elapsed+=dt
	# Geometry follows discrete frames and poses, decoupled from world and UI FPS.
	var phase:String=view.app.model.state.battle.phase
	if phase!=last_phase:
		last_phase=phase;dirty=true
	if elapsed<.08 and not dirty:
		_paint(dt,view.app.model.state.settings.reduced_motion)
		return
	elapsed=0.0;dirty=false
	_wire(view)
	focus=_focus(view)
	for id in actors:
		var r:Dictionary=actors[id]
		samples[id]=_sample(r)
		r.focus=id==focus;r.body_goal=1.0;r.hat_goal=1.0
		r.body_contacts=[];r.hat_contacts=[];r.body_windows=[];r.hat_windows=[]
	actual_contacts=0;last_part_test_count=0
	for p:Vector2i in pairs:_collect(p.x,p.y)
	windows.sweep();windows.active_count=0
	for id in actors:
		var r:Dictionary=actors[id]
		var s:Dictionary=samples[id]
		var v=r.v
		r.shoe.set_kind(2 if r.focus else 1 if r.dense else 0)
		var body_to_board:Transform2D=v.transform*v.sprite.transform
		windows.bind(v.sprite,body_to_board,r.body_windows,false)
		if is_instance_valid(r.hat_node):
			windows.bind(r.hat_node,body_to_board*r.hat_node.transform,r.hat_windows,true)
		_draw_edge(r,"edge",s.body,v.sprite,s.body_tex,r.body_contacts)
		if is_instance_valid(r.hat_node):_draw_edge(r,"hat_edge",s.hat,r.hat_node,r.hat_node.texture,r.hat_contacts)
		elif is_instance_valid(r.hat_edge):r.hat_edge.hide()
	_paint(dt,view.app.model.state.settings.reduced_motion)
