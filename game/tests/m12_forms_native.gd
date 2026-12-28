extends RefCounted
## Real native purchase and per-form verification, controlled grain/route availability only.
const Grid=preload("res://tests/m1_g134_gallery.gd")
const Shop=preload("res://tests/m3_play_gallery.gd")
const Sizing=preload("res://tests/m45_v5_guard_size_probe.gd")
const Form=preload("res://tests/m8_form_view.gd")
const Camera=preload("res://tests/rework_r2_frame_clock.gd")
const Reveal=preload("res://tests/m9_evolution_fx.gd")
const KINDS=["bigmouth","bell","fog","mushroom"]
const ROUTES=[["bigmouth_bump","bigmouth_cover"],["bell_duet","bell_watch"],["fog_corridor","fog_runner"],["mushroom_burst","mushroom_mat"]]
static func save(t,label:String)->void:
	await RenderingServer.frame_post_draw
	var im:Image=t.root.get_texture().get_image()
	t.verify(im.save_png(t.report_path.get_base_dir().path_join(label+".png"))==OK,"native screenshot "+label)
static func run(t)->void:
	var m=t.app.model;var v=t.app.main_view;var b:Dictionary=m.state.battle
	if DisplayServer.get_name()=="headless" or not m.m12_active() or b.phase!="prep":t.verify(false,"requires native M12 prep");return
	var side:int=1 if "--check=m12-forms-b" in OS.get_cmdline_user_args() else 0
	var cells:Array=Sizing.find_feet(Shop.free_ids(m))
	if cells.size()<4:t.verify(false,"4 actual free feet needed");return
	b.food=180
	var ids:Array=[]
	for i in KINDS.size():
		var uid:int=await Shop.buy(t,KINDS[i],cells[i])
		if uid<0:t.verify(false,"real recruit "+KINDS[i]);return
		ids.append(uid)
	v.sync_actors();await t.frames(4);await save(t,"m12-native-e0")
	var rows:Array=[]
	for i in ids.size():
		var uid:int=ids[i];var kind:String=KINDS[i];var route:String=ROUTES[i][side]
		m.chosen_routes[kind]=route;v.refresh();v.sync_actors()
		for tier in [1,2]:
			var key:String=route+":"+str(tier)
			var old_frames:SpriteFrames=v.nodes[uid].sprite.sprite_frames
			var want:SpriteFrames=Form.actual_clips(m,key)
			var cost:int=b.food;var n:int=m.training_receipts.size()
			t.verify(want!=null and want!=old_frames,"registered distinct "+key)
			await Grid.tap(t,cells[i],MOUSE_BUTTON_RIGHT)
			var card=v.guard_tip
			if not is_instance_valid(card):t.verify(false,key+" missing right-click card");return
			var button:Button=card.find_child("Train",true,false)
			if not is_instance_valid(button) or button.disabled:t.verify(false,key+" payable quote");return
			await t.click_control(button)
			t.verify(m.tier(uid)==tier and b.food==cost-4 and m.training_receipts.size()==n+1,key+" genuine 4 grain")
			var fx=v.board.get_node_or_null("M9PaidEvolution_%d_%d"%[uid,tier])
			if not is_instance_valid(fx):t.verify(false,key+" missing real evolution reveal");return
			t.verify(fx.old_pose.frames==old_frames and fx.new_pose.frames==want and v.nodes[uid].sprite.sprite_frames==want,key+" exact loaded new original")
			for pose in ["idle","attack","hurt","death"]:
				t.verify(want.has_animation(pose) and want.get_frame_count(pose)>0,key+" native loaded "+pose)
			var targets:Array=[.16,.48,.78,1.08];var step:int=0
			for frame in 300:
				await RenderingServer.frame_post_draw
				if not is_instance_valid(fx):break
				if fx.age/fx.span<float(targets[step]):continue
				await save(t,"m12-"+key.replace(":","-")+"-"+str(step))
				step+=1
				if step==targets.size():break
			t.verify(step==targets.size(),key+" four actual paid-evolution frames")
			t.verify(v.nodes[uid].sprite.sprite_frames==want and v.nodes[uid].sprite.visible,key+" real body restored")
			rows.append({"key":key,"actual_payment":4,"frames":step,"pose_counts":{"idle":want.get_frame_count("idle"),"attack":want.get_frame_count("attack"),"hurt":want.get_frame_count("hurt"),"death":want.get_frame_count("death")}})
	await t.click_control(v.start);await t.frames(5)
	t.verify(b.phase=="battle" and t.get_nodes_in_group(Reveal.GROUP).is_empty(),"normal start preserves real units and closes reveal")
	for uid in ids:t.verify(m.tier(uid)==2 and v.nodes[uid].sprite.visible,"new E2 after start "+str(uid))
	await save(t,"m12-native-start")
	t.observations.append({"m12_forms_native":{"fixture":"controlled grain and routes; real recruit, right click, 4+4 grain, actual sprite and evolution, no natural win claim","side":side,"rows":rows}})
