extends RefCounted
## Native UI comparison against M9. Forced previews and explicit budget
## states isolate presentation; no injected route/food is counted as a win.
const Grid=preload("res://tests/m1_g134_gallery.gd")
const Shop=preload("res://tests/m3_play_gallery.gd")
const GROUPS=[
	["fog_corridor","fog_runner","claude_fold"],
	["claude_trap","bigmouth_bump","bigmouth_cover"],
	["healer_relay","healer_leaf","bell_duet"],
	["bell_watch","deepseek_rebound","deepseek_pool"],
	["longneck_pierce","longneck_snipe"],["mushroom_burst","mushroom_mat"]]

static func point(c:Control)->Vector2:return c.get_global_transform_with_canvas()*(c.size*.5)

static func move(t,p:Vector2)->void:
	var event:=InputEventMouseMotion.new()
	event.position=p;event.global_position=p;t.root.push_input(event,true)
	await t.frames(3)

static func hover(t,button:Button,expected:Control,tag:String)->void:
	await move(t,Vector2(10,10))
	await move(t,point(button))
	t.verify(t.root.gui_get_hovered_control()==expected,"real mouse over "+tag)
	var deadline:=Time.get_ticks_msec()+2400
	var popup:PopupPanel
	while Time.get_ticks_msec()<deadline:
		var row:Dictionary=t.app.tooltip_style._active.get(t.root.get_instance_id(),{})
		if row.get("owner")==expected:
			popup=row.get("panel") as PopupPanel
			if is_instance_valid(popup) and popup.visible:break
		await t.frames(1)
	var label:Label=popup.find_child("M10PriceLabel",true,false) if is_instance_valid(popup) else null
	t.verify(is_instance_valid(label) and popup.visible and label.text=="4粮","native visible short price "+tag)
	await t.shot("M10-price-"+tag)

static func double_press(t,p:Vector2)->void:
	for pressed in [true,false]:
		var event:=InputEventMouseButton.new()
		event.button_index=MOUSE_BUTTON_LEFT;event.position=p;event.global_position=p
		event.pressed=pressed;event.double_click=pressed
		t.root.push_input(event,true);await t.frames(1)
	await t.frames(2)

static func drafts(t,ten:bool)->void:
	var app=t.app;var m=app.model;var tag:="M10" if ten else "M9"
	var seen:Dictionary={};var bodies:Dictionary={};var budget:int=m.state.battle.food
	# M12 V2 deliberately previews the offered E1 form, not the base body.
	# M9/M10/M11, M12 V1 and the five unaffected M12 V2 partners retain
	# the historical same-base-body assertions below.
	var v2_mode:bool=ten and m.has_method("m12_active") and m.m12_active() and not ("--m12-art-v1" in OS.get_cmdline_user_args())
	var forms=load("res://tests/m12_form_view.gd") if v2_mode else null
	var v2_bodies:Dictionary={};var v2_shas:Dictionary={};var v2_species:Dictionary={}
	# These are all sixteen REAL selection components, not assertions that a
	# single live choice can offer both directions for one species.
	for page in GROUPS.size():
		var group:Array=GROUPS[page]
		var body:VBoxContainer=app.open_content_modal("伙伴进化",false,minf(930.,maxf(550.,group.size()*284.+48.)))
		body.name="ControlledEvolutionVignettes"
		app.content_layout.get_child(0).hide()
		app.s4_menu.hero(body,1)
		var row:=HBoxContainer.new();row.add_theme_constant_override("separation",12);body.add_child(row)
		for i in group.size():app.s4_menu.evolution_card(row,group[i],i,true,false)
		app.queue_modal_fit()
		await t.create_timer(.72).timeout;await t.frames(4)
		for rid:String in group:
			var card:Button=row.get_node_or_null("EvolutionCard_"+rid) as Button
			var art=card.find_child("EvolutionVignette",true,false) if is_instance_valid(card) else null
			t.verify(is_instance_valid(art),"real selection widget "+rid)
			if not is_instance_valid(art):continue
			if ten:
				var actor:String=m.route_info(rid).actor
				t.verify(art.m10_body and str(art.get_meta("m10_body_actor",""))==actor and str(art.body_source)==("move" if actor=="claude" else "idle"),"base body only "+rid)
				t.verify(art.body_picture!=null and art.body_rect.size.x>10. and art.body_rect.size.y>10. and Rect2(Vector2.ZERO,art.size).encloses(art.body_rect),"complete uncropped body "+rid)
				if v2_mode and actor in ["bigmouth","fog","mushroom"]:
					var key:=rid+":1"
					var spec:Dictionary=forms.spec(key)
					var path:=str(spec.get("portrait_texture",""))
					var sha:=str(spec.get("approved_portrait_sha256",""))
					var approved:Texture2D=forms.approved_portrait(key)
					t.verify(forms.is_v2_key(key) and str(art.get_meta("m12_preview_form",""))==key and str(spec.get("actor",""))==actor and str(spec.get("route",""))==rid and int(spec.get("tier",0))==1,"offered route E1 identity "+rid)
					t.verify(path=="res://tests/m12_forms_v2/"+rid+"_1_portrait.png" and sha.length()==64 and str(spec.get("portrait_texture_sha256",""))==sha and FileAccess.get_sha256(path)==sha,"approved E1 portrait file SHA "+rid)
					t.verify(approved!=null and art.body_picture==approved,"actual card uses the approved E1 portrait texture "+rid)
					if art.body_picture!=null:
						v2_bodies[rid]=art.body_picture.get_instance_id()
						v2_shas[rid]=sha
						var routes:Array=v2_species.get(actor,[])
						routes.append(rid);v2_species[actor]=routes
				elif art.body_picture!=null:
					var identity:int=art.body_picture.get_instance_id()
					if bodies.has(actor):t.verify(bodies[actor]==identity,"both routes retain the same unpurchased character "+actor)
					else:bodies[actor]=identity
			seen[rid]=true
		await t.shot(tag+"-draft-%02d"%page)
		app.close_modal();await t.frames(3)
	t.verify(seen.size()==16 and int(m.state.battle.food)==budget,"sixteen previews do not pay food")
	if ten:
		var distinct:Dictionary={}
		for key in bodies.values():distinct[key]=true
		if v2_mode:
			t.verify(bodies.size()==5 and distinct.size()==5,"five unaffected distinct base body sources")
			var shas:Dictionary={}
			for key in v2_bodies.values():distinct[key]=true
			for sha in v2_shas.values():shas[sha]=true
			t.verify(v2_species.size()==3 and v2_bodies.size()==6 and shas.size()==6 and distinct.size()==11,"six distinct approved E1 portraits plus five distinct base bodies")
			for actor:String in ["bigmouth","fog","mushroom"]:
				var routes:Array=v2_species.get(actor,[])
				t.verify(routes.size()==2 and v2_bodies.get(routes[0])!=v2_bodies.get(routes[1]) and v2_shas.get(routes[0])!=v2_shas.get(routes[1]),"two distinct approved route E1 portraits "+actor)
		else:
			t.verify(bodies.size()==8 and distinct.size()==8,"eight distinct base body sources")
	t.observations.append({"m10_draft_matrix":tag,"routes":seen.keys(),"bodies":bodies.keys(),"scope":"controlled UI rendering of actual choice-card components; not legal/forced campaign rewards"})
	if v2_mode:
		t.observations.append({"m12_v2_draft_e1_approved":v2_shas,"species":v2_species,"base_species":bodies.keys()})

static func run(t)->void:
	if DisplayServer.get_name()=="headless":
		t.verify(false,"M10 UI native screen required");return
	var app=t.app;var v=app.main_view;var m=app.model;var b:Dictionary=m.state.battle
	var ten:bool=m.has_method("m10_active") and m.m10_active()
	if not m.m9_active() or not b.guardians.is_empty() or b.phase!="prep" or m.m3_level_id()!="G291":
		t.verify(false,"clean G291 M9 or M10 comparator");return
	await drafts(t,ten)
	var cells:=Shop.free_ids(m)
	cells.sort_custom(func(a:int,h:int):return Grid.p(a).distance_squared_to(Vector2(410,265))<Grid.p(h).distance_squared_to(Vector2(410,265)))
	var owned:Array=[]
	for actor in ["bigmouth","healer"]:
		for cell:int in cells:
			if cell not in owned and m.place(actor,m.m1_layout().cell_to_pad[cell]):
				owned.append(cell);break
	if owned.size()!=2:
		t.verify(false,"two legal guard purchases");return
	var g:Dictionary=b.guardians[0];var other:Dictionary=b.guardians[1]
	m.chosen_routes[g.actor]="bigmouth_bump";m.chosen_routes[other.actor]="healer_relay"
	b.food=12;app.refresh_active_views();app.clear_notice();await t.frames(8)
	await Grid.tap(t,owned[0],MOUSE_BUTTON_LEFT)
	t.verify(v.m3_inspect_id==g.id and is_equal_approx(v.m3_inspect_radius,float(m.guardian_stats(g).radius)),"left still uses true range")
	await Grid.tap(t,owned[0],MOUSE_BUTTON_RIGHT)
	if not is_instance_valid(v.guard_tip):t.verify(false,"opens real right-click card");return
	var buy:Button=v.guard_tip.find_child("Train",true,false)
	if not is_instance_valid(buy):t.verify(false,"real Train exists");return
	await t.shot(("M10" if ten else "M9")+"-evolve-rich")
	if not ten:
		t.verify(buy.text=="4粮进化","M9 label retained")
		b.food=3;v.guard_tip.refresh();await t.frames(3)
		t.verify(buy.disabled and "1" in buy.text,"M9 historical shortage retained")
		await t.shot("M9-evolve-poor")
		return
	t.verify(buy.text=="进化" and not buy.disabled and buy.tooltip_text=="4粮","rich first-stage button is only 进化")
	await hover(t,buy,buy,"E1-enabled")
	b.food=3;v.guard_tip.refresh();await t.frames(3)
	var wrapper:Control=buy.get_parent()
	t.verify(buy.text=="进化" and buy.disabled and buy.tooltip_text=="4粮" and wrapper.tooltip_text=="4粮","poor first-stage label same / disabled / price owner")
	await hover(t,buy,wrapper,"E1-disabled")
	await t.click_control(buy)
	t.verify(is_instance_valid(v.guard_tip) and b.food==3 and m.tier(g.id)==0,"disabled payment consumes no click, money, or stage")
	b.food=12;v.guard_tip.refresh();await t.frames(3)
	var p:=point(buy);var receipt_count:int=m.training_receipts.size()
	await t.click_control(buy)
	await double_press(t,p)
	t.verify(not is_instance_valid(v.guard_tip) and m.tier(g.id)==1 and b.food==8 and m.training_receipts.size()==receipt_count+1,"continuous click pays exactly once and closes")
	await t.create_timer(.6).timeout
	await Grid.tap(t,owned[0],MOUSE_BUTTON_RIGHT)
	if not is_instance_valid(v.guard_tip):t.verify(false,"reopen E1");return
	buy=v.guard_tip.find_child("Train",true,false)
	t.verify(buy.text=="超级进化" and not buy.disabled and buy.tooltip_text=="4粮","second stage named only 超级进化")
	await hover(t,buy,buy,"E2-enabled")
	b.food=3;v.guard_tip.refresh();await t.frames(3)
	t.verify(buy.text=="超级进化" and buy.disabled,"insufficient second stage retains name")
	await hover(t,buy,buy.get_parent(),"E2-disabled")
	await t.click_control(buy)
	t.verify(is_instance_valid(v.guard_tip) and b.food==3 and m.tier(g.id)==1 and m.training_receipts.size()==receipt_count+1,"disabled second stage no debit")
	b.food=8;v.guard_tip.refresh();await t.frames(3);p=point(buy)
	await t.click_control(buy);await double_press(t,p)
	t.verify(not is_instance_valid(v.guard_tip) and m.tier(g.id)==2 and b.food==4 and m.training_receipts.size()==receipt_count+2,"E2 exactly four / no third debit")
	await t.create_timer(.6).timeout
	await Grid.tap(t,owned[0],MOUSE_BUTTON_RIGHT)
	if not is_instance_valid(v.guard_tip):t.verify(false,"reopen E2");return
	var done:Label=v.guard_tip.find_child("EvolutionComplete",true,false)
	t.verify(v.guard_tip.find_child("Train",true,false)==null and is_instance_valid(done) and done.text.contains("已超级进化"),"true terminal stage")
	await t.shot("M10-evolve-complete")
	var start:Vector2=point(v.start)
	await t.click_point(start)
	t.verify(not is_instance_valid(v.guard_tip) and b.phase=="prep","outside start press dismisses; no leak to start")
	await Grid.tap(t,owned[1],MOUSE_BUTTON_RIGHT)
	if not is_instance_valid(v.guard_tip):t.verify(false,"switch guardian");return
	t.verify(v.guard_tip.get_meta("m2_guard_id")==other.id and v.guard_tip.find_child("Train",true,false).text=="进化","switch to different instance")
	var recall:Button=v.guard_tip.find_child("Recall",true,false)
	var refund:int=m.recall_refund(other)
	await t.click_control(recall)
	t.verify(b.guardians.size()==2 and b.food==4,"first recall click is harmless")
	await t.click_control(recall)
	t.verify(b.guardians.size()==1 and b.food==4+refund and not is_instance_valid(v.guard_tip),"confirmed real recall refunds recruitment only")
	await t.click_control(v.start);t.verify(b.phase=="battle","real new wave starts")
	if b.phase!="battle":return
	await t.click_control(v.start);t.verify(app.paused,"real combat paused")
	await Grid.tap(t,owned[0],MOUSE_BUTTON_RIGHT)
	if not is_instance_valid(v.guard_tip):t.verify(false,"paused combat property card");return
	t.verify(v.guard_tip.find_child("Train",true,false)==null,"paused combat cannot buy evolution")
	# Controlled fallen boundary, not a claimed combat kill. The real card
	# must close as soon as its selected live instance becomes unavailable.
	g.hp=0;v.guard_tip.refresh();await t.frames(4)
	t.verify(not is_instance_valid(v.guard_tip),"dead selected guardian card closes")
	t.observations.append({"m10_ui_scope":"controlled native clicks and real payment/recall/start/pause; controlled disabled/fallen boundary; not a natural win","paid_receipts":m.training_receipts.size()-receipt_count,"stage":m.tier(g.id)})
