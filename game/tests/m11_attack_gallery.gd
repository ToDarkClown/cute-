extends SceneTree
## Isolated projector: real character sheets and the exact production attack renderer.
## Scripted receipts here demonstrate appearance ONLY; never count them as natural wins.
const Layer=preload("res://tests/m11_attack_layer.gd")
const Forms=preload("res://tests/m8_form_view.gd")
const Sfx=preload("res://tests/m11_audio_bank.gd")
const Art=preload("res://scripts/garden_guard/art_library.gd")
const NAMES=["大嘴守卫","叶帽医师","雾团守护","铃铛团子","鸡太美","萝卜猫","长颈哨兵","蘑菇投手"]
const TITLES=[["反撞护田","替身护卫"],["接力救护","留一片叶"],["连绵阵雨","压住领跑"],["双人合奏","守望铃"],["回场篮板","缓冲球印"],["火垄","余烬"],["穿垄叶刃","摘掉后援"],["拦截爆散","菌毯接力"]]
const ORIGIN=Vector2(170,138)
const DEST=Vector2(325,138)
const TONE=Color("604a35")
var board:Control
var stage:Node2D
var fx
var caster:=AnimatedSprite2D.new()
var mark:=AnimatedSprite2D.new()
var receiver:=AnimatedSprite2D.new()
var character:=OptionButton.new()
var branch:=OptionButton.new()
var rank:=OptionButton.new()
var status:=Label.new()
var speed:=OptionButton.new()
var source_up:=false
var active_id:=0
var route_slot:=0
var tier:=0
var beat:=0.
var played_count:=0
var auto:=true
var report:=""
var defined_errors:Array=[]
var bank
var audition:=CheckButton.new()
var model_art
var shots:Array=[]
var evidence:=false
var input_ready:=false
var selected_source:Vector2
var selected_target:Vector2
var exit_written:=false

func _initialize()->void:
	call_deferred("setup")

func label(txt:String,p:Vector2,px:int,parent:Node)->Label:
	var v:=Label.new();v.text=txt;v.position=p
	v.add_theme_color_override("font_color",TONE)
	v.add_theme_font_size_override("font_size",px);v.mouse_filter=Control.MOUSE_FILTER_IGNORE
	parent.add_child(v);return v

func box(color:Color,at:Vector2,sz:Vector2,parent:Node)->ColorRect:
	var n:=ColorRect.new();n.color=color;n.position=at;n.size=sz;n.mouse_filter=Control.MOUSE_FILTER_IGNORE
	parent.add_child(n);return n

func setup()->void:
	var args:=OS.get_cmdline_user_args()
	if args.is_empty() or not args.has("--test-user"):
		push_error("M11 projector requires isolated --test-user.");quit(2);return
	report=args[0]
	evidence=args.has("--capture")
	auto_accept_quit=false
	root.close_requested.connect(finish)
	root.title="守住萝卜田 · 八守卫攻击画册 | M11 隔离"
	root.size=Vector2i(960,540)
	root.content_scale_size=Vector2i(960,540)
	root.content_scale_mode=Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	board=Control.new();root.add_child(board);board.size=Vector2(960,540)
	box(Color("eee6cf"),Vector2.ZERO,board.size,board)
	box(Color("f8f2e2"),Vector2(17,15),Vector2(926,472),board)
	label("萝卜田  /  战斗画册",Vector2(37,26),16,board)
	label("八守卫 · 攻击工坊",Vector2(34,48),33,board)
	label("受控演示  /  与实战共用绘制器，不计入实战触发记录。",Vector2(38,99),16,board)
	var field:=ColorRect.new();field.position=Vector2(38,144);field.size=Vector2(884,259);field.color=Color("bec6a0");board.add_child(field)
	box(Color("c6cba9"),Vector2(5,5),Vector2(874,250),field)
	box(Color("d8c49f"),Vector2(5,158),Vector2(874,51),field)
	box(Color("e5d1ae"),Vector2(5,159),Vector2(874,47),field)
	stage=Node2D.new();stage.position=Vector2(25,-23);stage.scale=Vector2.ONE*1.33;field.add_child(stage)
	model_art=Art.new()
	for sprite in [caster,mark,receiver]:
		stage.add_child(sprite);sprite.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	fx=Layer.new();fx.manual=true;stage.add_child(fx)
	status.position=Vector2(42,415);status.add_theme_color_override("font_color",TONE);board.add_child(status)
	var row:=HBoxContainer.new();row.position=Vector2(38,447);row.add_theme_constant_override("separation",10);board.add_child(row)
	for s in NAMES:character.add_item(s)
	for s in ["基础形态","进化 E1","超级进化 E2"]:rank.add_item(s)
	for s in ["1×","2×","3×"]:speed.add_item(s)
	for ctrl in [character,branch,rank,speed]:row.add_child(ctrl)
	var replay:=Button.new();replay.text="重播";row.add_child(replay);replay.pressed.connect(rewind)
	character.item_selected.connect(func(i):active_id=i;setup_branches();select_state())
	branch.item_selected.connect(func(i):route_slot=i;select_state())
	rank.item_selected.connect(func(i):tier=i;select_state())
	speed.item_selected.connect(func(_i):rewind())
	audition.text="试听音效";row.add_child(audition)
	if not evidence and not args.has("--contract"):
		bank=Sfx.new();board.add_child(bank)
	root.gui_embed_subwindows=true
	label("深浅土带为对照背景，不表示伤害半径。   Esc 关闭",Vector2(38,501),14,board)
	setup_branches();select_state();input_ready=true
	if args.has("--contract"):
		contract();finish()
	elif evidence:call_deferred("capture")

func setup_branches()->void:
	branch.clear()
	for title in TITLES[active_id]:branch.add_item(title)
	branch.select(route_slot)

func frames(sprite:AnimatedSprite2D,id:String,stage_level:int,route:String)->void:
	var clips:SpriteFrames=Forms.clips(route+":"+str(stage_level)) if stage_level>0 else model_art.battle_frames(id)
	if clips==null:
		defined_errors.append("missing real sheet "+id+":"+route+":"+str(stage_level));sprite.hide();return
	sprite.show();sprite.sprite_frames=clips
	var anim:StringName=&"idle" if clips.has_animation(&"idle") else StringName(clips.get_animation_names()[0])
	sprite.play(anim)
	var tex:Texture2D=clips.get_frame_texture(anim,0)
	if tex!=null:
		var side:=maxf(tex.get_width(),tex.get_height())
		sprite.scale=Vector2.ONE*70./side*(1.+.075*stage_level)
	sprite.centered=true

func select_state()->void:
	var rid:String=Layer.BRANCHES[active_id][route_slot]
	frames(caster,Layer.ACTORS[active_id],tier,rid)
	var friend_=active_id in [1,3]
	frames(mark,"bigmouth" if friend_ else "slime",0,"")
	frames(receiver,"longneck" if friend_ else "slime",0,"")
	caster.flip_h=true;mark.flip_h=false
	selected_source=ORIGIN;selected_target=Vector2(222,138) if active_id==0 else DEST
	caster.position=selected_source+Vector2(-12.,0.);mark.position=selected_target;receiver.position=selected_target+Vector2(63.,-8.)
	receiver.visible=tier>0 and active_id not in [0,2]
	status.text="%s   /   %s   /   %s"%[NAMES[active_id],"基础" if tier==0 else TITLES[active_id][route_slot],["E0","E1","E2"][tier]]
	rewind()

func rewind()->void:
	beat=0.;played_count=0;fx.clear_events()
	if caster.sprite_frames!=null:
		var clips:SpriteFrames=caster.sprite_frames
		var pose:=&"heal" if active_id==1 and clips.has_animation(&"heal") else &"attack"
		if not clips.has_animation(pose):pose=&"skill"
		if clips.has_animation(pose):caster.play(pose);caster.set_frame_and_progress(0,0.)
	call_event(0);played_count=1

func show_phase()->String:
	return ["hit","heal","control","shield" if route_slot==1 and tier>0 else "buff","control" if route_slot==1 and tier>0 else "hit","hit","hit","hit"][active_id]

func call_event(step:int)->void:
	var phase:="cast" if step==0 else show_phase()
	var a:=selected_source;var b:=selected_target
	var leg:="";var target_id:=1
	if step==2:
		if tier==0:return
		phase=["control" if route_slot==0 else "absorb","secondary" if route_slot==0 else "shield","zone","buff" if route_slot==0 else "absorb","secondary" if route_slot==0 else "zone","zone" if route_slot==0 else "secondary","secondary" if route_slot==0 else ("secondary" if tier==2 else "hit"),"secondary" if route_slot==0 else "zone"][active_id]
		leg=["bump" if route_slot==0 else "cover","relay" if route_slot==0 else "saved","rain_extend" if route_slot==0 else "rain_relay","duet" if route_slot==0 else "shield_absorb","rebound" if route_slot==0 else "pool","fire_impact" if route_slot==0 else "ember_spread","pierce" if route_slot==0 else ("snipe_follow" if tier==2 else "interrupt"),"aftershock" if route_slot==0 else "mature"][active_id]
		if active_id in [1,3,4,5,6,7] and receiver.visible:
			if active_id!=6 or route_slot==0:a=selected_target
			b=receiver.position;target_id=2
	var ok:bool=fx.push_event({"event_id":"preview-"+str(step),"source_id":0,"target_id":target_id,"actor":Layer.ACTORS[active_id],"route":Layer.BRANCHES[active_id][route_slot],"tier":tier,"phase":phase,"leg":leg,"origin":a,"target":b,"amount":4,"points":[b],"aiming":active_id==6 and route_slot==1 and tier>0,"enemy":"shell_thrower","sync_cast":false})
	if not ok:defined_errors.append("rejected controlled event: "+phase)
	if ok and bank!=null and audition.button_pressed:
		var cue_name:String={"cast":"launch","heal":"heal","shield":"buff","absorb":"shield","zone":"control","control":"control","buff":"buff"}.get(phase,"hit")
		if active_id==7 and phase in ["hit","secondary"]:cue_name="burst"
		if active_id==6 and leg=="interrupt":cue_name="interrupt"
		if active_id==5 and phase=="hit":cue_name="fire"
		if active_id==2 and phase=="control":cue_name="rain"
		bank.cue(cue_name,Layer.ACTORS[active_id],tier,.8)
	if step==1 and mark.sprite_frames!=null and mark.sprite_frames.has_animation(&"hurt") and active_id not in [1,3]:
		mark.play(&"hurt")

func advance_time(dt:float)->void:
	var boundary:=float(Layer.TRANSIT[active_id])
	var next:=beat+dt
	if played_count==1 and next>=boundary:
		fx.advance(maxf(0.,boundary-beat));beat=boundary;call_event(1);played_count=2
	if played_count==2 and next>=boundary+.39:
		fx.advance(maxf(0.,boundary+.39-beat));beat=boundary+.39;call_event(2);played_count=3
	fx.advance(maxf(0.,next-beat));beat=next

func _process(dt:float)->bool:
	if not input_ready or evidence:return false
	if Input.is_key_pressed(KEY_ESCAPE):finish();return false
	if auto:advance_time(minf(dt,.09)*minf(1.+speed.selected,1.65))
	if beat>2.:rewind()
	return false

func contract()->void:
	for i in Layer.ACTORS.size():
		for v in 5:
			active_id=i;route_slot=1 if v>=3 else 0;tier=0 if v==0 else 1 if v in [1,3] else 2
			select_state();advance_time(.99)
			if fx.seen.size()<(2 if tier==0 else 3):defined_errors.append("missing phase "+str([i,v]))
	if Layer.prepare_atlas()==null:defined_errors.append("missing atlas")

func capture()->void:
	if DisplayServer.get_name()=="headless":defined_errors.append("cannot capture native frames in headless");finish();return
	for i in Layer.ACTORS.size():
		var sheet:=Image.create(5*320,4*125,false,Image.FORMAT_RGB8)
		for v in 5:
			active_id=i;route_slot=1 if v>=3 else 0;tier=0 if v==0 else 1 if v in [1,3] else 2
			character.select(i);setup_branches();rank.select(tier);select_state()
			var transit:float=Layer.TRANSIT[i]
			for j in 4:
				var target_time:float=[transit*.15,transit*.58,transit+.085,transit+.39+.10][j]
				advance_time(maxf(0.,target_time-beat))
				# Pin real sheet frames to the sampled action phase, not the IO speed of the previous PNG.
				var sc:SpriteFrames=caster.sprite_frames
				if sc!=null and sc.has_animation(caster.animation):
					var num:=sc.get_frame_count(caster.animation)
					caster.pause();caster.set_frame_and_progress(clampi(roundi((num-1)*[.12,.50,.84,.99][j]),0,num-1),0.)
				await process_frame
				await RenderingServer.frame_post_draw
				var img:=root.get_texture().get_image()
				if img==null or img.is_empty():defined_errors.append("empty viewport");finish();return
				# Identical framing for all five states, including base and secondary.
				if j==1 and v==2 and i in [5,6,7]:
					var full:="native-controlled-window-%s.png"%Layer.ACTORS[i]
					if img.save_png(report.get_base_dir().path_join(full))!=OK:defined_errors.append("save "+full)
				var crop:=img.get_region(Rect2i(193,193,465,179))
				crop.resize(320,125,Image.INTERPOLATE_LANCZOS)
				if crop.get_format()!=Image.FORMAT_RGB8:crop.convert(Image.FORMAT_RGB8)
				sheet.blit_rect(crop,Rect2i(0,0,320,125),Vector2i(v*320,j*125))
		var name:="fx-controlled-%02d-%s.png"%[i,Layer.ACTORS[i]]
		if sheet.save_png(report.get_base_dir().path_join(name))!=OK:defined_errors.append("save "+name)
		else:shots.append(name)
	finish()

func finish()->void:
	if exit_written:return
	exit_written=true
	var f:=FileAccess.open(report,FileAccess.WRITE)
	if f!=null:f.store_string(JSON.stringify({"fixture":"controlled presentation / not battle","failures":defined_errors,"sheets":shots,"frame_rows":["windup","flight","actual contact fixture","branch receipt fixture"],"columns":["E0","A1","A2","B1","B2"],"states":40,"capture_size":[960,540]}));f.close()
	quit(0 if defined_errors.is_empty() else 1)
