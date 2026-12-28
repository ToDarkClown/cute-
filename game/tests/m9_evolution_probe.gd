extends RefCounted
## Native controlled photo test; placements/route availability are prepared,
## actual right mouse input and each 4-grain transaction follow production.
## This is not evidence of a natural draft, income, win, or human play.
const Grid=preload("res://tests/m1_g134_gallery.gd")
const Shop=preload("res://tests/m3_play_gallery.gd")
const Sizing=preload("res://tests/m45_v5_guard_size_probe.gd")
const Camera=preload("res://tests/rework_r2_frame_clock.gd")
const Reveal=preload("res://tests/m9_evolution_fx.gd")
const ROUTES={"bigmouth":"bigmouth_bump","healer":"healer_relay","fog":"fog_corridor","bell":"bell_duet",
	"deepseek":"deepseek_rebound","claude":"claude_fold","longneck":"longneck_pierce","mushroom":"mushroom_mat"}

static func snap(t,suffix:String,clip:Rect2i,buffer:Array)->void:
	var im:Image=t.root.get_texture().get_image()
	buffer.append([suffix,im.get_region(clip) if clip.has_area() else im])

static func flush(t,buffer:Array)->void:
	for item:Array in buffer:
		t.verify(item[1].save_png(t.report_path.get_base_dir().path_join(item[0]+".png"))==OK,"native screenshot "+item[0])
	buffer.clear()

static func run(t)->void:
	if DisplayServer.get_name()=="headless":
		t.verify(false,"paid evolution needs a rendered native window");return
	var app=t.app;var m=app.model;var v=app.main_view;var b:Dictionary=m.state.battle
	if not m.m9_active() or not b.phase=="prep" or not m.can_recruit("bell"):
		t.verify(false,"use M9 G143 or a later prepared full-roster sample");return
	var cells:Array=Sizing.find_feet(Shop.free_ids(m))
	if cells.size()<8:t.verify(false,"eight free cells (including adjacent feet) required");return
	var ids:Array=[];var waves:Array=[];var rows:Array=[];var buffer:Array=[]
	b.food=180 # controlled visual fixture ONLY; never used by the normal-grain ledger.
	for i in ROUTES.size():
		var kind:String=ROUTES.keys()[i]
		var uid:int=await Shop.buy(t,kind,cells[i])
		if uid<0:t.verify(false,"real recruit/buy "+kind);return
		ids.append(uid)
	v.sync_actors();await t.frames(4)
	await t.shot("m9-evo-00-eight-ordinary-bodies")
	for i in ids.size():
		var uid:int=ids[i];var g:Dictionary=m.unit(uid);var kind:String=g.actor
		# Inject route availability only; the 2 payments, receipt, stats, image
		# selection and rendering are not injected. Eight simultaneous directions
		# are a display matrix, not a claim about the campaign's route capacity.
		m.chosen_routes[kind]=ROUTES[kind];v.refresh();v.sync_actors()
		for target in [1,2]:
			var f0:int=b.food;var n0:int=m.training_receipts.size()
			var old_stats:Dictionary=m.guardian_stats(g).duplicate(true)
			var old_form:SpriteFrames=v.nodes[uid].sprite.sprite_frames
			var rect:=Camera.native_rect(t,m.pad_position(g.pad)+Vector2(0,-54),Vector2i(462,270))
			await RenderingServer.frame_post_draw
			var prefix:="m9-evo-%s-e%d-"%[kind,target]
			snap(t,prefix+"00-old",rect,buffer)
			await Grid.tap(t,cells[i],MOUSE_BUTTON_RIGHT)
			var card=v.guard_tip
			if not is_instance_valid(card) or not card.get_meta("m9_card",false):
				t.verify(false,prefix+"right click did not open M9 card");return
			var button:Button=card.find_child("Train",true,false)
			if not is_instance_valid(button) or button.disabled:
				t.verify(false,prefix+"honest payable quote required");return
			var saved_click:Vector2=button.get_global_transform_with_canvas()*(button.size*.5)
			await t.click_point(saved_click)
			var fx=v.board.get_node_or_null("M9PaidEvolution_%d_%d"%[uid,target])
			t.verify(m.tier(uid)==target and b.food==f0-4 and n0+1==m.training_receipts.size(),prefix+"one genuine four-grain receipt")
			if not is_instance_valid(fx):
				t.verify(false,prefix+"missing committed, real old/new reveal");return
			t.verify(not is_instance_valid(v.guard_tip),prefix+"successful card closed")
			t.verify(fx.old_pose.frames==old_form and fx.new_pose.frames==v.nodes[uid].sprite.sprite_frames and old_form!=fx.new_pose.frames,prefix+"different loaded source and paid destination")
			var net:=Reveal.changes(kind,old_stats,m.guardian_stats(g))
			t.verify(net==fx.delta_line and not "+0" in net and not fx.ability.is_empty(),prefix+"actual instance net change/no zero")
			var plan:Array=[[.14,"01-gather"],[.39,"02-rise"],[.55,"03-swap"],[.82,"04-land"],[1.08,"05-receipt"]]
			var next:=0;var record:Array=[]
			for frame in 240:
				await RenderingServer.frame_post_draw
				if not is_instance_valid(fx) or fx.completed:break
				if fx.age/fx.span<float(plan[next][0]):continue
				var label:String=plan[next][1]
				snap(t,prefix+label,rect,buffer)
				record.append({"stage":label,"s":fx.age,"frame":Engine.get_frames_drawn(),"real_body_visible":v.nodes[uid].sprite.visible})
				next+=1
				if next==plan.size():break
			t.verify(next==plan.size(),prefix+"all five live-clock frames collected")
			if is_instance_valid(fx):
				t.verify(fx.restored and fx.showing_receipt and v.nodes[uid].sprite.visible and Rect2(Vector2.ZERO,v.board.size).encloses(fx.receipt_rect),prefix+"real body restored; receipt within field")
			if i==0 and target==1:
				await t.click_point(saved_click)
				t.verify(b.food==f0-4 and m.training_receipts.size()==n0+1,prefix+"stale native click no second payment")
			if i==1 and target==1 and is_instance_valid(fx):
				var before:float=fx.age;app.paused=true;await t.frames(5)
				t.verify(is_instance_valid(fx) and is_equal_approx(fx.age,before),prefix+"pause stops local clock")
				app.paused=false
			rows.append({"actor":kind,"id":uid,"tier":target,"net":net,"ability":fx.ability if is_instance_valid(fx) else "","before_food":f0,"remaining_food":b.food,"frames":record})
			flush(t,buffer)
	# The last floating receipt may still be active; starting the battle must
	# clean it without reverting form/price or leaving a hidden live actor.
	var final_food:int=b.food
	await t.click_control(v.start);await t.frames(5)
	t.verify(b.phase=="battle" and b.food==final_food and t.get_nodes_in_group(Reveal.GROUP).is_empty(),"starting wave clears receipt and preserves food")
	for uid:int in ids:
		t.verify(m.tier(uid)==2 and v.nodes[uid].sprite.visible,"new atlas remains visible after interruption "+str(uid))
	await t.shot("m9-evo-99-eight-e2-wave-start")
	t.observations.append({"m9_paid_native":{"fixture":"controlled initial grain and route availability; real right click, train and live rendered frames; no natural win claim","rows":rows,"feedback_s":Reveal.DISPLAY,"stages_per_guard":2,"audio":"existing S3/S5 service, user volume untouched; listening not inferred"}})
