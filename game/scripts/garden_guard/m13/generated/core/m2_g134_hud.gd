extends RefCounted
## Generated M13 runtime projection; source of truth: tests/m2_g134_hud.gd
const M32Perf=preload("res://tests/m32_perf_clock.gd")
## G134 presentation only. The grid is 56px wide: the short foot label never
## escapes its own 54px column. It belongs to an instance, not to an actor type.
## No gameplay flags, collision changes, artificial training, or animated layout.
var plates:Dictionary={}
var display:Dictionary={}
var clustered:Dictionary={}
var cluster_key:Array=[]
var old_state:Dictionary={}
var old_layout:Array=[]
var card_key:Array=[]
var card_rect:=Rect2()
var placement_runs:=0
var card_runs:=0
const WARM=Color("fff3d1")
const INK=Color("574233")
const DARK=Color("2b423b")
const MINT=Color("a1e5de")
const LEAF=Color("b9de85")
const RED=Color("ff9b73")
const STATUS={"frozen":"冻","held":"缚","attack_down":"缓攻","brace":"撑","attack_up":"奋","move_down":"缓","move_up":"疾"}

const Field=preload("res://scripts/garden_guard/m13/generated/core/m3c_field.gd")
const RouteBadge=preload("res://scripts/garden_guard/m13/generated/core/m10_route_badge.gd")

func hazards(view)->Array[Rect2]:
	var r:Array[Rect2]=[]
	var warehouse:Vector2=view.m1_warehouse_plate_center()-view.board.position
	r.append(Rect2(warehouse-Vector2(59,17),Vector2(118,34)))
	for item in [view.phase_title,view.throw_preview,view.route_upgrade_hover]:
		if not is_instance_valid(item) or not item.is_visible_in_tree():continue
		var c:Control=item.get_parent() if item==view.phase_title else item
		if not c is Control:continue
		var xform:Transform2D=view.board.get_global_transform().affine_inverse()*c.get_global_transform()
		r.append(xform*Rect2(Vector2.ZERO,c.size))
	# Square inputs are sampled at their fixed target, not at a moving projectile.
	# This avoids chasing telegraphs or jumping every animation tick.
	var b:Dictionary=view.app.model.state.battle
	var marked:Dictionary={}
	for e:Dictionary in b.enemies:
		for pair in [["throw_at","throw_target"],["ember_at","ember_mark"]]:
			if int(e.get(pair[0],-1))<int(b.tick):continue
			var id:int=e.get(pair[1],-1)
			if id>=0:marked[id]=true
	for g:Dictionary in b.guardians:
		if marked.has(int(g.id)):
			var foot:Vector2=view.app.model.pad_position(g.pad)
			r.append(Rect2(foot-Vector2(24,54),Vector2(65,58)))
	return r

func refresh(m,view)->bool:
	var started:=M32Perf.clock()
	var next:Dictionary={}
	var m10:bool=RouteBadge.enabled(m)
	var keys:Array=[view.board.size,bool(m.state.settings.large_text),m10]
	var b:Dictionary=m.state.battle
	# Compact only touching units. A solitary/removed-neighbor guard keeps the
	# original R2 crest, arrow, palette and full animation.
	var formation:Array=[]
	for g:Dictionary in b.guardians:formation.append([g.id,g.pad])
	if formation!=cluster_key:
		cluster_key=formation;clustered.clear()
		for i in formation.size():
			var row:Array=formation[i]
			var foot:Vector2=m.pad_position(int(row[1]))
			for j in range(i):
				var off:Vector2=(foot-m.pad_position(int(formation[j][1]))).abs()
				if maxf(off.x,off.y)<=57.0:
					clustered[int(row[0])]=true;clustered[int(formation[j][0])]=true
	var focus:int=view.m2_focus_guard() if view.has_method("m2_focus_guard") else view.selected_guard_id
	for g:Dictionary in b.guardians:
		var id:int=g.id
		var n=view.nodes.get(id)
		if not clustered.has(id):
			if is_instance_valid(n) and n.has_meta("m2_native_bar"):
				n.show_bar=n.get_meta("m2_native_bar");n.remove_meta("m2_native_bar");n.queue_redraw()
			continue
		var rid:String=m.route_for(id) if g.hp>0 else ""
		var tier:int=m.tier(id) if not rid.is_empty() else 0
		var mark:String=str(m.route_info(rid).get("mark","")) if not rid.is_empty() else ""
		var pct:=clampf(float(n.hp),0,1) if is_instance_valid(n) and g.hp>0 else (1.0 if g.hp>0 else 0.0)
		var shield:int=int(g.get("shield",0))
		var debuff:String=""
		if g.hp>0:
			if int(g.get("ember_until",-1))>=int(b.tick):debuff="灼"
			if is_instance_valid(n):
				for status:String in n.statuses:
					if STATUS.has(status) and debuff.length()<3:debuff+=str(STATUS[status])
		var ready:=0
		if b.phase=="prep" and not view.app.modal_open and g.hp>0 and int(b.food)>=int(m.PRICE) and m.eligible(g):
			ready=tier+1
		var charged:bool=bool(m.route_runtime_view(id).get("leaf",false)) if m.has_method("route_runtime_view") and not rid.is_empty() else false
		if is_instance_valid(n) and n.show_bar:
			n.set_meta("m2_native_bar",n.show_bar);n.show_bar=false;n.queue_redraw()
		var foot:Vector2=m.pad_position(g.pad)
		var has_geometry:bool=view.m2_separation.samples.has(id)
		keys.append([id,foot,has_geometry])
		next[id]=[pct,shield,mark,tier,ready,debuff,focus==id,g.hp<=0,charged]
		if m10:
			var offer:int=tier+1 if b.phase=="prep" and not view.app.modal_open and m.eligible(g) else 0
			next[id].append_array([rid,offer])
	if keys!=old_layout:
		old_layout=keys;plates.clear();placement_runs+=1
		var used:Array[Rect2]=hazards(view)
		var faces:Array[Rect2]=[]
		for other:Dictionary in b.guardians:
			if other.hp<=0:continue
			var heel:Vector2=m.pad_position(other.pad)
			var fr:=Rect2(heel-Vector2(12,37),Vector2(24,17))
			if view.has_method("m2_actor_geometry"):
				var geom:Dictionary=view.m2_actor_geometry(other.id)
				var actual:Rect2=geom.get("face",Rect2())
				if actual.has_area():fr=actual
			faces.append(fr)
		for g:Dictionary in b.guardians:
			if not clustered.has(int(g.id)):continue
			var foot:Vector2=m.pad_position(g.pad)
			var w:=52.0
			var extent:=Vector2(w,28. if m10 else 23.)
			var best:=Rect2()
			var score:=INF
			# Above/below the own heel, never beside an unrelated unit or at a
			# distant board edge. The winner persists through attack animation.
			for dy:float in [4.0,-3.0,-15.0,14.0,-26.0]:
				var want:=Vector2(foot.x-w*.5,foot.y+dy)
				var r:=Rect2(want.clamp(Vector2.ONE,view.board.size-extent-Vector2.ONE),extent)
				var cost:=float(absf(dy-4.0))*.25+r.position.distance_to(want)
				for occupied in used:cost+=r.grow(1).intersection(occupied).get_area()*5.0
				# A line near the mouth reads like a strike-through even if the rest
				# of a 52x23 plaque clears the face. Price the *actual bar* and
				# central facial features more strongly than its empty margins.
				var bar:=Rect2(r.position+Vector2(5,0),Vector2(42,6))
				for face in faces:
					cost+=r.intersection(face).get_area()*.65
					cost+=bar.intersection(face.grow(2)).get_area()*6.0
					if m10:
						var route_box:=Rect2(r.position+Vector2(13,7),Vector2(26,19))
						cost+=route_box.intersection(face.grow(1)).get_area()*8.0
				if cost<score:best=r;score=cost
			plates[g.id]=best;used.append(best)
		old_state={}
	display=next
	var changed:=next!=old_state
	old_state=next
	M32Perf.count("foot_hud",started)
	return changed

func paint(canvas,view,taken:Array)->void:
	var large:bool=view.app.model.state.settings.large_text
	var m10:bool=RouteBadge.enabled(view.app.model)
	var font:Font=view.app.ui_theme.default_font
	var fs:int=13 if large else 12
	for id in display:
		if not plates.has(id):continue
		var row:Array=display[id]
		var p:Rect2=plates[id]
		var center:=p.get_center()
		var focus:bool=row[6]
		var fallen:bool=row[7]
		var has_tag:bool=not str(row[2]).is_empty() or int(row[4])>0 or not str(row[5]).is_empty() or fallen
		var w:=40.0 if focus or float(row[0])<.36 else 32.0
		var a:=Vector2(center.x-w*.5,p.position.y+3).round()
		# A centered V and single bar share a fixed foot; neither native
		# y-sort nor fading a front guardian dims the rear guardian's HUD.
		canvas.draw_line(a,a+Vector2(w,0),INK,6.0,true)
		var color:=Color("dbb390") if fallen else (RED if float(row[0])<=.35 else LEAF)
		if float(row[0])>0.0:canvas.draw_line(a+Vector2(1,0),a+Vector2(1+(w-2)*float(row[0]),0),color,3.4,true)
		if focus:
			if not (Field.enabled(view) and Field.mark(canvas,Field.E+"guard_selected_pip",a+Vector2(w*.5,-4),Vector2(10,8))):
				canvas.draw_polyline(PackedVector2Array([a+Vector2(w*.5-3,-5),a+Vector2(w*.5,-2),a+Vector2(w*.5+3,-5)]),WARM,2,true)
		if int(row[1])>0:
			var q:=a+Vector2(w+3,0)
			var armor:=PackedVector2Array([q+Vector2(-3,-3),q+Vector2(3,-3),q+Vector2(3,1),q+Vector2(0,4),q+Vector2(-3,1)])
			canvas.draw_colored_polygon(armor,MINT);armor.append(armor[0]);canvas.draw_polyline(armor,DARK,1,true)
		if not has_tag:
			taken.append(Rect2(a-Vector2(2,4),Vector2(w+6,8)))
			continue
		if m10 and not fallen and row.size()>10 and RouteBadge.ICONS.has(str(row[9])):
			# The new route shape occupies the former text row, beneath the
			# same real HP bar. No background text plate, no new Control.
			var phase:String=str(view.app.model.state.battle.phase)
			var offer:int=int(row[10])
			var arrow:int=int(row[4])
			var aff:=arrow>0
			var status:String=str(row[5])
			var size_:float=(20. if phase=="prep" or large else 18.)
			var pt:=Vector2(center.x-(10. if not status.is_empty() else (5. if offer>0 else 0.)),p.position.y+16.)
			var badge_box:=RouteBadge.paint(canvas,pt,str(row[9]),int(row[3]),size_,bool(row[8]))
			canvas.marker_geometry[id]=pt
			canvas.badge_tiers[id]=int(row[3])
			canvas.m10_badge_rects[id]=badge_box
			canvas.m10_badge_routes[id]=str(row[9])
			if offer>0:
				var chevron_at:=Vector2(center.x+18.,p.position.y+13.)
				RouteBadge.chevron(canvas,chevron_at,offer,aff)
				if aff:
					canvas.available_geometry[id]=chevron_at
					canvas.available_stages[id]=arrow
			if not status.is_empty():
				# Preserve actual status summaries; route identity no longer
				# consumes those characters. A cream outline reads over terrain.
				var tx:=pt+Vector2(size_*.5+3.,4.)
				var max_w:float=maxf(5.,p.end.x-tx.x-(10. if offer>0 else 1.))
				canvas.draw_string_outline(font,tx,status,HORIZONTAL_ALIGNMENT_CENTER,max_w,fs,3,Color("fff0d3"))
				canvas.draw_string(font,tx,status,HORIZONTAL_ALIGNMENT_CENTER,max_w,fs,INK)
			taken.append(p)
			continue
		var badge:String=str(row[2]).left(1)
		var code:String=["","Ⅰ","Ⅱ"][clampi(int(row[3]),0,2)] if not badge.is_empty() else ""
		var icon_only:bool=canvas.action_ink and view.app.model.state.battle.phase=="battle" and not fallen and not badge.is_empty()
		var tag:String="倒地" if fallen else (str(row[5]) if icon_only else badge+code+str(row[5]))
		var show_arrow:int=int(row[4])
		# Draw the actual purchase arrow, not a clickable fake action. Its icon
		# and stage are tracked independently from already-paid rank.
		var clip:=Rect2(p.position+Vector2(1,6),Vector2(50,16))
		var tw:=font.get_string_size(tag,HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x
		var aw:=8.0 if show_arrow>0 else 0.0
		var icon_w:=13.0 if icon_only else 0.0
		var width:=clampf(tw+aw+icon_w+5.0,12.0,48.0)
		var origin:=Vector2(center.x-width*.5,clip.position.y)
		if not tag.is_empty() or not icon_only:canvas.draw_rect(Rect2(origin,Vector2(width,15)),Color("f9edd2",.95))
		if icon_only:
			var at:=origin+Vector2(7,6)
			canvas.SkillInk.sprout(canvas,at,str(view.app.model.route_for(id)) in canvas.WARM,bool(row[8]),true)
			for i in clampi(int(row[3]),0,2):
				var pin:=at+Vector2(-1.+4.*i,6)
				canvas.draw_line(pin,pin+Vector2(1,-3),DARK,2.6,true)
				canvas.draw_line(pin,pin+Vector2(1,-3),WARM,1.,true)
		var available:=maxf(0.0,width-aw-icon_w-3)
		if not tag.is_empty():canvas.draw_string(font,origin+Vector2(1+icon_w,12),tag,HORIZONTAL_ALIGNMENT_CENTER,available,fs,INK,TextServer.JUSTIFICATION_NONE,TextServer.DIRECTION_AUTO,TextServer.ORIENTATION_HORIZONTAL)
		if bool(row[8]) and not icon_only:canvas.draw_circle(origin+Vector2(2,2),2.0,Color("6e994b"))
		if fallen and Field.enabled(view):
			Field.mark(canvas,Field.E+"fallen_standby_badge",origin+Vector2(-4,7),Vector2(11,11))
		if not badge.is_empty():
			canvas.marker_geometry[id]=clip.get_center()
			canvas.badge_tiers[id]=int(row[3])
		if show_arrow>0:
			var tip:=origin+Vector2(width-5,6)
			if not (Field.enabled(view) and Field.mark(canvas,Field.E+("ready_tier2_ok" if show_arrow==2 else "ready_food_ok"),tip+Vector2(0,1),Vector2(11,13))):
				for j in (2 if show_arrow==2 else 1):
					var at:=tip+Vector2(0,4*j)
					canvas.draw_polyline(PackedVector2Array([at+Vector2(-3,2),at-Vector2(0,2),at+Vector2(3,2)]),Color("8c511c") if show_arrow==2 else Color("427549"),1.8,true)
			canvas.available_geometry[id]=tip;canvas.available_stages[id]=show_arrow
		taken.append(p)

func fit_card(view,g:Dictionary,tip:Control)->void:
	if not is_instance_valid(view.board) or tip.size.x<5:return
	var m=view.app.model
	var key:Array=[g.id,tip.size,view.board.size]
	for other:Dictionary in m.state.battle.guardians:key.append([other.id,other.pad,other.hp<=0])
	var fixed:Array[Rect2]=hazards(view)
	key.append(fixed)
	if key==card_key and card_rect.has_area():
		tip.position=card_rect.position;return
	card_runs+=1;card_key=key
	var size:Vector2=tip.size
	var anchor:Vector2=m.pad_position(g.pad)
	var candidates:Array[Vector2]=[]
	# Test both centered and shifted variants of all four sides so a dense
	# group close to the boundary does not force the card onto its own foot.
	for dx:float in [0.0,-55.0,55.0]:
		candidates.append(anchor+Vector2(-size.x*.5+dx,-size.y-68))
		candidates.append(anchor+Vector2(-size.x*.5+dx,32))
	for dy:float in [-.5,-.85,-.12]:
		candidates.append(anchor+Vector2(42,size.y*dy))
		candidates.append(anchor+Vector2(-size.x-42,size.y*dy))
	# A card exactly one heel to the right can still cover the whole right
	# column of a 3x3. Offer the outside rim of the actual local formation,
	# not just more vertical shifts on that same column.
	var group:=Rect2(anchor-Vector2(19,55),Vector2(38,75))
	for other:Dictionary in m.state.battle.guardians:
		var pt:Vector2=m.pad_position(other.pad)
		if (pt-anchor).abs().x<=113 and (pt-anchor).abs().y<=113:
			group=group.merge(Rect2(pt-Vector2(24,60),Vector2(48,82)))
	for dy:float in [-.5,-.85,-.12]:
		candidates.append(Vector2(group.end.x+6,anchor.y+size.y*dy))
		candidates.append(Vector2(group.position.x-size.x-6,anchor.y+size.y*dy))
	for dx:float in [-.5,-.8,-.2]:
		candidates.append(Vector2(anchor.x+size.x*dx,group.position.y-size.y-6))
		candidates.append(Vector2(anchor.x+size.x*dx,group.end.y+6))
	var best:=INF
	var limit:Vector2=(view.board.size-size-Vector2(3,3)).max(Vector2(3,3))
	for candidate:Vector2 in candidates:
		var rect:=Rect2(candidate.clamp(Vector2(3,3),limit),size)
		var nearest:=anchor.clamp(rect.position,rect.end)
		var cost:=candidate.distance_to(rect.position)*.04+nearest.distance_to(anchor)*.025
		for f in fixed:cost+=rect.intersection(f).get_area()*35
		for other:Dictionary in m.state.battle.guardians:
			var foot:Vector2=m.pad_position(other.pad)
			var weight:=150.0 if other.id==g.id else 35.0
			cost+=rect.intersection(Rect2(foot-Vector2(13,11),Vector2(26,22))).get_area()*weight
			var body:=Rect2(foot-Vector2(25,58),Vector2(50,67))
			if view.has_method("m2_actor_geometry"):
				var geometry:Dictionary=view.m2_actor_geometry(other.id)
				var actual:Rect2=geometry.get("face",Rect2())
				if actual.has_area():body=actual
			cost+=rect.intersection(body).get_area()*(12.0 if other.id==g.id else 2.0)
			if plates.has(other.id):cost+=rect.intersection(plates[other.id]).get_area()*6
		if cost<best:best=cost;card_rect=rect
	tip.position=card_rect.position
