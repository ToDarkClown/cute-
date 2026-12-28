extends RefCounted
## Isolated native visual fixture; rich grain/selected route, NOT a natural win.
const Grid=preload("res://tests/m1_g134_gallery.gd")
const Shop=preload("res://tests/m3_play_gallery.gd")
const Actor=preload("res://scripts/garden_guard/actor_view.gd")
const Roster=["deepseek","bigmouth","healer","longneck","mushroom","fog","bell","claude"]

static func gallery(t,actors:Array,profile:Dictionary)->void:
	if t.app.model.get("m8_enabled")==true and t.app.model.get("m8_fx")==true:
		await preload("res://tests/m8_native_gallery.gd").gallery(t,profile)
		return
	# Two strips at native viewport scale. Real Actor nodes and source animation;
	# use no Photoshop crops, re-rendered illustrations, or illegal map deployment.
	var layer:=CanvasLayer.new()
	layer.layer=50
	t.root.add_child(layer)
	var bg:=ColorRect.new()
	bg.position=Vector2(56,148);bg.size=Vector2(1168,320);bg.color=Color("#f4ead6")
	bg.mouse_filter=Control.MOUSE_FILTER_IGNORE
	layer.add_child(bg)
	for row in 2:
		var label:=Label.new()
		label.position=Vector2(76,168+row*145)
		label.add_theme_color_override("font_color",Color("#563d32"))
		label.text="V4 · 原体量" if row==0 else "V5 · 未进化"
		layer.add_child(label)
		for idx in actors.size():
			var actor:String=actors[idx].actor
			var v=Actor.new()
			layer.add_child(v)
			v.setup(t.app.art,actor,float(profile.original_sprite_factor)*(1.0 if row==0 else float(profile.actors[actor].ratio)),true)
			v.name=actor+str(row);v.position=Vector2(150+idx*140,279+row*145)
			v.grounded=true;v.show_bar=false;v.enable_guard_animation();v.finish_battle_sprite({})
			v.reduced_motion=true;v.render_guard();v.set_process(false)
	await t.frames(3)
	await t.shot("guard-size-eight-e0-v4-v5-native")
	if t.app.model.has_method("m67_active"):
		for child in layer.get_children():child.hide()
		bg.position=Vector2.ZERO;bg.size=Vector2(1280,720);bg.show()
		var marks=preload("res://tests/rework_ui_marks.gd")
		var mantle=preload("res://tests/m67_regalia.gd")
		for i in 8:
			var kind:String=Roster[i]
			var routes:Array=marks.MASTER_LABELS.keys().filter(func(id):return id.begins_with(kind+"_"))
			for j in 5:
				var pane:=ColorRect.new()
				layer.add_child(pane)
				pane.position=Vector2(32+i*152,30+j*132)
				pane.size=Vector2(150,130)
				pane.color=Color("f6edcf") if j==0 else (Color("ffdfb3") if j<=2 else Color("c6e7df"))
				var v=Actor.new()
				var stage:=0 if j==0 else 1+(j-1)%2
				var route:String="" if j==0 else routes[(j-1)/2]
				pane.add_child(v)
				v.setup(t.app.art,kind,float(profile.original_sprite_factor)*float(profile.actors[kind].ratio)*float(profile.tier_scale[stage]),true)
				v.position=Vector2(75,88)
				v.grounded=true;v.show_bar=false;v.enable_guard_animation();v.finish_battle_sprite({})
				v.reduced_motion=true;v.render_guard();v.set_process(false)
				mantle.equip(v,route,stage,false)
				var caption:=Label.new()
				caption.add_theme_font_override("font",t.app.ui_theme.default_font)
				caption.add_theme_color_override("font_color",Color("47332c"))
				caption.text="E%d "%stage+str(t.app.model.definition(kind).name if j==0 else t.app.model.route_info(route).name)
				caption.position=Vector2(0,99);caption.size.x=150;caption.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
				pane.add_child(caption)
		await t.frames(4)
		await t.shot("eight-routes-native")
	layer.queue_free();await t.frames(2)

static func find_feet(free:Array)->Array:
	for cell:int in free:
		if cell%15>=14 or cell>=105:continue
		var four=[cell,cell+1,cell+15,cell+16]
		if not four.all(func(x):return x in free):continue
		for other:int in free:
			if four.size()>=8:break
			if other not in four:four.append(other)
		return four
	return []

static func run(t)->void:
	if OS.get_environment("M10_UI_CAPTURE")=="1":
		await load("res://tests/m10_evolution_ui_probe.gd").run(t)
		return
	if OS.get_environment("M10_BADGE_CAPTURE")=="1":
		await load("res://tests/m10_badge_probe.gd").run(t)
		return
	if t.app.model.has_method("m9_active") and t.app.model.m9_active() and OS.get_environment("M9_FIRE_CAPTURE")=="1":
		await load("res://tests/m9_fire_native.gd").run(t)
		return
	if t.app.model.get("m8_enabled")==true and OS.get_environment("M9_CARD_CAPTURE")=="1":
		await load("res://tests/m9_card_probe.gd").run(t)
		return
	if t.app.model.has_method("m9_active") and t.app.model.m9_active() and OS.get_environment("M9_EVOLUTION_CAPTURE")=="1":
		await load("res://tests/m9_evolution_probe.gd").run(t)
		return
	if t.app.model.get("m8_enabled")==true and OS.get_environment("M8_NATIVE_ROUTES")=="1":
		await load("res://tests/m8_native_routes_probe.gd").run(t)
		return
	if t.app.model.get("m8_enabled")==true and OS.get_environment("M8_NATIVE_ACTION")=="1":
		await preload("res://tests/m8_native_action_probe.gd").run(t)
		return
	var app=t.app;var m=app.model;var v=app.main_view
	var b:Dictionary=m.state.battle
	if not v.v5_visual:t.verify(false,"guard-size requires isolated V5");return
	var cells:Array=find_feet(Shop.free_ids(m))
	t.verify(cells.size()>=8,"free legal 2x2 cluster and eight sellable positions")
	if cells.size()<8:return
	b.food=140
	var actors=[];var ids=[];var records=[]
	for i in Roster.size():
		var id:int=await Shop.buy(t,Roster[i],cells[i])
		if id<0:return
		actors.append(m.unit(id));ids.append(id)
	await t.frames(15)
	var profile:Dictionary=v.v5_guard_profile
	await gallery(t,actors,profile)
	var e0:Dictionary={}
	for i in ids.size():
		var id:int=ids[i];var n=v.nodes[id];var pos=Grid.p(cells[i])
		var geom:Dictionary=v.m2_actor_geometry(id)
		var rec:Dictionary=v.m2_separation.actors[id]
		var base:float=float(n.get_meta("m45_v5_rest"))
		t.verify(float(rec.native_scale)==base and absf(float(n.sprite_factor)-base*float(rec.fit))<.001,"one M2 rest scale "+Roster[i])
		t.verify(n.position.is_equal_approx(pos) and not geom.is_empty() and Rect2(geom.body).has_area(),"body geometry and real foot "+Roster[i])
		e0[id]=base
		records.append({"actor":Roster[i],"id":id,"cell":cells[i],"baseline":base,"fit":rec.fit,"body":str(geom.body),"foot":str(n.position)})
	await t.shot("guard-size-eight-deployed")
	# A pre-existing shared mat route weakens even an E0 mushroom's single
	# direct hit. Verify the actual recruit card, not a synthetic string.
	m.chosen_routes["mushroom"]="mushroom_mat"
	v.refresh();v.update_recruit_preview()
	for card in v.guard_buttons:
		if card.actor_id!="mushroom":continue
		var preview_unit={"id":-1,"actor":"mushroom","pad":-999}
		var expected_stats:Dictionary=m.guardian_stats(preview_unit)
		# Rebuild is the normal draft-completion boundary.
		v._sync_guard_card(card,m.definition("mushroom"),[])
		t.verify(not card.disabled and card.tooltip_text==card.accessibility_description and v.guard_combat_description("mushroom",expected_stats) in card.tooltip_text and m.v5_evolution_quote_line(preview_unit,0) in card.tooltip_text,"real unlocked mushroom recruit card uses shared-route E0 damage, reach and accessible E1 quote")
		break
	m.chosen_routes["bigmouth"]="bigmouth_bump";m.chosen_routes["healer"]="healer_relay"
	for row in [[ids[1],1],[ids[2],2]]:
		var id:int=row[0];var level:int=row[1]
		for try_no in level:
			var previous:int=b.food
			t.verify(m.train(m.quote(id)) and b.food==previous-4,"actual four-grain evolution "+str(id))
	v.sync_actors();await t.frames(14)
	for i in range(4):
		var id:int=ids[i];var n=v.nodes[id]
		var expected:float=[1.0,1.08,1.15,1.0][i]
		if m.get("m8_fx")==true:expected*=float(n.get_meta("m8_visual_fit",1.0))
		var rec:Dictionary=v.m2_separation.actors[id]
		t.verify(absf(n.sprite_factor/(float(e0[id])*float(rec.fit))-expected)<.001 and n.position.is_equal_approx(Grid.p(cells[i])),"mixed 2x2 fixed foot, cumulative tier "+str(i))
		await Grid.tap(t,cells[i]);await t.frames(2)
		t.verify(v.m3_inspect_id==id and is_equal_approx(v.m3_inspect_radius,float(m.guardian_stats(m.unit(id)).radius)),"left click real range "+str(i))
		await Grid.tap(t,cells[i],MOUSE_BUTTON_RIGHT);await t.frames(2)
		t.verify(is_instance_valid(v.guard_tip) and v.guard_tip.visible and v.guard_tip.get_meta("m2_guard_id",-1)==id,"right click correct foot "+str(i))
		if i==1:
			await t.shot("guard-size-e1-quote")
			if m.has_method("m67_active"):
				for mouse in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]:
					var stock:int=b.food
					await t.click_point(Vector2(18,18),mouse)
					t.verify(not is_instance_valid(v.guard_tip) and stock==b.food and not app.modal_open,"consume outside "+str(mouse))
					await Grid.tap(t,cells[i],MOUSE_BUTTON_RIGHT)
		v.close_guard_tip()
	await t.shot("guard-size-2x2-mixed")
	var before_id:int=ids[2]
	t.verify(m.recall(before_id),"recall paid E2 in preparation")
	v.rebuild();v.sync_actors();await t.frames(3)
	var fresh:int=await Shop.buy(t,"healer",cells[2])
	if fresh<0:return
	await t.frames(6)
	t.verify(fresh!=before_id and m.tier(fresh)==0 and int(v.nodes[fresh].get_meta("m45_v5_tier",-1))==0,"new recruit has own E0 scale and foot")
	# Deliberately arrange a terminal HP boundary for presentation; NOT natural
	# incoming damage, and never mix this richer fixture into combat results.
	var fallen:Dictionary=m.unit(ids[1]);var old_pad:int=fallen.pad
	var live_count:int=b.guardians.size();var paid_before:int=b.food
	fallen.hp=0
	v.sync_actors();await t.frames(5)
	var dying=v.nodes[ids[1]]
	t.verify(dying.guard_animation.state==&"death" and dying.position.is_equal_approx(Grid.p(cells[1])),"controlled fallen E1 retains death pose and original foot")
	await t.shot("guard-size-controlled-fallen")
	t.verify(m.place("longneck",old_pad) and b.guardians.size()==live_count and b.food==paid_before-int(m.definition("longneck").cost),"normal paid replacement over a fallen guard")
	v.sync_actors();await t.frames(6)
	var sub:Dictionary=b.guardians.back()
	t.verify(sub.id!=ids[1] and m.unit(ids[1]).is_empty() and m.tier(sub.id)==0 and int(v.nodes[sub.id].get_meta("m45_v5_tier",-1))==0 and v.nodes[sub.id].position.is_equal_approx(Grid.p(cells[1])),"new recruit takes exactly the fallen foot with fresh scale")
	t.observations.append({"guard_size_native":records,"fixture":"visual only: 140 diagnostic grain; actual recruitment/evolution/recall, real left/right input; gallery comparison rows staged, dense board live; one HP boundary deliberately zeroed for death / paid substitute","mixed_cells":cells.slice(0,4),"viewport":str(t.root.size)})

