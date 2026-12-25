extends RefCounted
## Open each of the two actual trial branches, click the real terminal/board and export its rendered pixels.
const G=preload("res://tests/m1_g134_gallery.gd")
const Shop=preload("res://tests/m3_play_gallery.gd")
static func run(t)->void:
	var m=t.app.model;var v=t.app.main_view;var lay:Dictionary=m.m1_layout();var b:Dictionary=m.state.battle
	t.verify(v.has_method("m32_terminal_probe"),"terminal geometry exported by the drawing view")
	if not v.has_method("m32_terminal_probe"):return
	var probe:Dictionary=v.m32_terminal_probe()
	t.opening["terminal"]=probe
	t.opening["structures"]=lay.props.size();t.opening["ground"]=lay.decors.size()
	t.opening["accents"]=lay.scenery_accents.size();t.opening["edges"]=lay.scenery_edges.size();t.opening["groups"]=lay.scenery_groups
	t.opening["density_solid_cells"]=0
	for cell in 120:
		if lay.permanent.get(cell,"")=="prop":t.opening.density_solid_cells+=1
	t.verify(v.preview_mode=="scene" and not v.m1_grid_visible(),"natural ungridded opening")
	t.verify(probe.get("ladder",true)==false,"no ladder drawn in terminal layer")
	var seam:Dictionary=probe.get("cap_mesh",{})
	t.verify(seam.has("max_gap") and seam.get("checked",-1)==v.route_surface.endcaps.size() and float(seam.get("max_gap",-1.))>=0.0 and float(seam.max_gap)<=0.02,"actual drawn base ribbon meets all real end caps; no grass seam")
	if m.m3_sample=="P12" and m.m1_layout().get("scenery","")=="B2":
		var yard:Dictionary=seam.get("forest_yard_mesh",{})
		t.verify(absf(float(yard.get("actual_scale",0.))-.90)<.002 and float(yard.get("center_gap",999.))<.02 and yard.get("length",0)==16.,"P12 actual native ribbon eases over 16 px with no lane/center movement")
	if m.m3_sample=="P10":t.verify(seam.get("checked",0)>=2 and is_equal_approx(float(seam.get("terminal_width_factor",0.)),1.0),"both basket approaches keep full width to their real openings")
	var targets:Array=probe.get("targets",[])
	t.verify(targets.size()==(2 if m.m3_sample=="P10" else 1),"one active terminal HP anchor per real protection target")
	await t.shot("01-scene")
	var preview=v.find_child("M3PreviewSwitch",true,false)
	for mode in ["paths","occupancy","range","scene"]:
		await t.click_control(preview);t.verify(v.preview_mode==mode,"actual preview "+mode)
		if mode in ["paths","occupancy"]:await t.shot("02-"+mode)
	for i in targets.size():
		var row:Dictionary=targets[i]
		var body:Rect2=row.body;var bar:Vector2=row.bar
		if m.m3_sample=="P10":
			t.verify(body.has_point(Vector2(60,88)+Vector2(row.end_cell)*56.0),"actual end-of-travel lies inside basket "+str(i))
		var gap:float=body.position.y-bar.y
		var dx:float=absf(bar.x-body.get_center().x)
		t.verify(body.has_area() and bar.y>=0 and bar.x>0 and bar.x<960 and gap>=-1.0 and gap<=49.0 and dx<=maxf(23.0,body.size.x*.38),"HP over the visible roof, safe coordinates "+str(i))
		var snap:int=b.food;var hp0:int=b.hp
		var key:String="basket_"+str(i) if targets.size()==2 else "granary"
		var found:=false;var point:=Vector2.ZERO
		for fy:float in [0.6,0.8,0.4,0.2,0.7]:
			for fx:float in [0.5,0.3,0.7,0.2,0.8]:
				var candidate:=body.position+Vector2(fx,fy)*body.size
				if v.scenery_feedback.pick_flat(candidate)==key and m.m1_cell_state(m.m1_cell_at(candidate)) not in ["treasure","sealed"]:
					found=true;point=candidate;break
			if found:break
		t.verify(found,"opaque terminal accepts hit test "+key)
		if found:
			await t.click_point(G.at(t,point))
			var acted:bool=v.scenery_feedback.flat_active(key)
			t.verify(acted and b.food==snap and b.hp==hp0 and b.guardians.size()==0,"real viewport click reacts to "+key+" without recruiting or repairing")
			t.observations.append({"terminal_click":key,"point":point,"bounce":acted,"bar":bar,"roof":body,"dx":dx,"gap":gap})
	# Test the actual first placement and range/attribute input close to the same subject.
	var free:=Shop.free_ids(m)
	var origin:Vector2=targets[0].foot if not targets.is_empty() else Vector2(500,250)
	free.sort_custom(func(a,b_):return G.p(a).distance_squared_to(origin)<G.p(b_).distance_squared_to(origin))
	if free.is_empty():t.verify(false,"free deployment cell");return
	var cell:int=free[0];var uid:int=await Shop.buy(t,"bigmouth",cell)
	await G.tap(t,cell);t.verify(v.m3_inspect_id==uid and uid>=0,"nearest terminal deploy cell responds on left foot")
	await G.tap(t,cell,MOUSE_BUTTON_RIGHT);t.verify(is_instance_valid(v.guard_tip) and v.guard_tip.get_meta("m2_guard_id",-999)==uid,"right foot shows same recruit")
	v.close_guard_tip()
	await t.click_control(v.start);t.verify(b.phase=="battle","start legal wave")
	await t.create_timer(.55).timeout
	if m.m3_sample=="P11":
		t.verify(is_instance_valid(v.escort_cart) and v.escort_cart.visible,"real escort cart exists and is visible")
		if not is_instance_valid(v.escort_cart):return
		var cart=v.escort_cart
		var before=cart.observed_hp
		await t.click_point(cart.get_global_transform_with_canvas()*Vector2(0,-12))
		t.observations.append({"cart_native_click":true,"cart_global":cart.global_position,"hp_before":before,"hp_after":cart.observed_hp,"warehouse_hp":b.hp,"cart_snapshot":m.state.battle.goal.cart.duplicate(true)})
		t.verify(before==b.goal.cart.hp and cart.observed_hp==before and b.hp==hp0_safe(t.opening),"cart's own health remains independent of warehouse and ordinary click")
	await t.shot("03-live")
	t.opening["atmosphere"]=v.m32_atmosphere_probe()
	t.observations.append({"live_tick":b.tick,"phase":b.phase,"targets_live":v.m32_terminal_probe()})
static func hp0_safe(opening:Dictionary)->int:
	return int(opening.terminal.targets[0].hp)
