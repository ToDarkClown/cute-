extends "res://tests/s7_sluice_phase2_biome_native.gd"
# Real level picker, official level, HUD, renderer and start button. Stages only the
# wave number in each fresh local fight to inspect switch feedback without repeating the campaign.
const Gate=preload("res://scripts/garden_guard/s7_sluice.gd")
var candidate_dir:=""

# Sample actual visible texture pixels in the same global coordinates as both UI controls.
# Unlike an actor bounds test this ignores transparent frame padding and hidden frame corners.
func occluded_pixels(actor,view)->Dictionary:
	var sprite:AnimatedSprite2D=actor.sprite
	var tex:Texture2D=sprite.sprite_frames.get_frame_texture(sprite.animation,sprite.frame)
	var im:Image=tex.get_image()
	if im.is_compressed():im.decompress()
	var phase:Control=view.get_node("SceneStatusTag")
	var fore:Control=view.throw_preview
	var r:={"opaque":0,"forecast":0,"phase":0}
	var used:=im.get_used_rect()
	for y in range(used.position.y,used.end.y,3):
		for x in range(used.position.x,used.end.x,3):
			if im.get_pixel(x,y).a<.40:continue
			var uv:=Vector2((x+.5)/im.get_width(),(y+.5)/im.get_height())
			if sprite.flip_h:uv.x=1.-uv.x
			if sprite.flip_v:uv.y=1.-uv.y
			var pos:=sprite.to_global(sprite.offset+(uv-Vector2(.5,.5))*tex.get_size())
			r.opaque+=1
			if fore.is_visible_in_tree() and fore.get_global_rect().has_point(pos):r.forecast+=1
			if phase.is_visible_in_tree() and phase.get_global_rect().has_point(pos):r.phase+=1
	return r

func forecast_witness(id:String,m,view,b:Dictionary)->void:
	# Use a real ranged-threat wave, not a fabricated forecast. Crop test is based on
	# the idle actor's first nontransparent head pixels from its actual frame.
	var ranged_wi:=-1
	for i in b.balance_level.waves.size():
		if b.balance_level.waves[i].spawns.any(func(s):return s.has("throw_damage") or s.get("enemy","")=="chestnut_slinger"):
			ranged_wi=i;break
	if ranged_wi<0:return
	b.wave=ranged_wi
	view.refresh();view.sync_actors();await frames(3)
	var rect:Rect2=view.throw_preview.get_rect()
	var best:=-1;var best_weight:=-1.
	for i in b.route.pads.size():
		var p:Vector2=m.pad_position(i)
		var envelope:=Rect2(p-Vector2(30,55),Vector2(60,65))
		var risk:=Rect2(Vector2(628,32),Vector2(200,41)).intersection(envelope).get_area()
		if risk>best_weight:best=i;best_weight=risk
	var any_spawn:=false
	if best>=0:
		if m.GrainPads.blocked(b,best):m.GrainPads.buy(m,best)
		any_spawn=m.place("longneck",best)
	view.refresh();view.sync_actors();await frames(4)
	var head:=Vector2.INF
	if any_spawn:
		for g in b.guardians:
			if g.pad==best and view.nodes.has(g.id):head=view.nodes[g.id].head_anchor()
	var board_origin:Vector2=view.actor_layer.position
	head+=board_origin
	rect=view.throw_preview.get_rect()
	var visible:bool=view.throw_preview.is_visible_in_tree()
	var exact:=visible and head.is_finite() and rect.has_point(head)
	var occupied_tiles:Array=[]
	if visible:
		for i in b.route.pads.size():
			var p:Vector2=m.pad_position(i)
			if rect.intersects(Rect2(p-Vector2(30,55),Vector2(60,65))):occupied_tiles.append(i)
	evidence[id+"-card-layout"]={"wave":ranged_wi+1,"visible":visible,"local_rect":str(rect),"pad":best,"living_longneck":any_spawn,"head":str(head),"actual_head_in_card":exact,"envelope_overlap_pads":occupied_tiles}
	var coverage:={}
	if any_spawn:
		for g in b.guardians:
			if g.pad==best and view.nodes.has(g.id):coverage=occluded_pixels(view.nodes[g.id],view)
	evidence[id+"-card-layout"]["opaque_guardian_samples"]=coverage
	ck(any_spawn and visible and int(coverage.get("opaque",0))>0
		and int(coverage.get("forecast",-1))==0 and int(coverage.get("phase",-1))==0,
		id+" actual opaque guardian pixels unobstructed by forecast and phase cards")
	await picture(id+"-forecast")
	if any_spawn:
		# Restart uses a new in-memory test fight only, like the player's restart control.
		# No wallet or player save is involved.
		view.restart_button.pressed.emit();await frames(2)
		var yes=app.modal.find_child("RestartConfirm",true,false)
		if is_instance_valid(yes):yes.pressed.emit();await frames(3)
		app.close_modal()

func sample(id:String)->void:
	if not await enter(id):ck(false,id+" enter through real range picker");return
	var m=app.model;var view=app.main_view;var b:Dictionary=m.state.battle
	var witness:Dictionary=m.normalize(JSON.parse_string(FileAccess.get_file_as_string(candidate_dir.path_join(id+"-candidate.json"))))
	var same:bool=b.balance_level.recipe==witness.recipe and b.balance_level.content_revision==witness.content_revision
	ck(same and Gate.valid_level(b.balance_level,b.balance_level.recipe.variants[0].paths) and Gate.automatic(b),id+" exact official stage and approved recipe")
	if not same or not Gate.automatic(b):return
	await forecast_witness(id,m,view,b)
	b=m.state.battle;view=app.main_view
	var wi:int=-1
	for i in b.balance_level.sluice_waves.size():
		if b.balance_level.sluice_waves[i].has("switch_tick"):wi=i
	if wi<0:ck(false,id+" missing switched wave");return
	b.wave=wi;b.grown_waves=[]
	for i in wi:b.grown_waves.append(i)
	var pads:Array=range(b.route.pads.size())
	pads.sort_custom(func(i,j):return m.pad_position(i).x>m.pad_position(j).x)
	var placed:=false
	for p in pads:
		if m.place("bigmouth",p):placed=true;break
	ck(placed,id+" legit rear guardian")
	root.size=Vector2i(1280,720)
	m.state.settings.large_text=false;m.state.settings.reduced_motion=false
	view.rebuild();view.refresh()
	ck(view.sluice_status.is_visible_in_tree(),id+" passive gate sign visible in prep")
	await picture(id+"-before")
	var row:Dictionary=Gate.schedule(b);var switch_tick:int=row.switch_tick
	view.start.pressed.emit();app.paused=true
	ck(b.phase=="battle",id+" real Start Defense control starts wave")
	var pre:={}
	var remained:int=0;var diverted:int=0;var after_change:bool=false;var jumped:=false
	for i in range(switch_tick+520):
		if b.phase!="battle":break
		m.tick()
		for e in b.enemies:
			if not e.sluice_committed:continue
			var branch:int=floori(int(e.lane)/2.0)
			if b.tick<switch_tick and branch==int(row.open):pre[e.id]=e.lane
			if b.tick>switch_tick:
				if pre.has(e.id):
					jumped=jumped or e.lane!=pre[e.id]
					remained+=1
				elif branch==int(row.then):diverted+=1
		if b.tick>switch_tick and remained>0 and diverted>0:
			after_change=true;break
		if i%250==0:await process_frame
	ck(after_change and not jumped and Gate.destination(b)==int(row.then),id+" actual switched traffic; existing and newly committed monitored")
	var name:String=Gate.titles(b)[int(row.then)]
	root.size=Vector2i(960,540);m.state.settings.large_text=true;m.state.settings.reduced_motion=true
	view.rebuild();view.refresh()
	ck(name in view.sluice_status.text and view.sluice_status.is_visible_in_tree(),id+" correct new bank in compact HUD")
	await picture(id+"-switched")
	evidence[id]={"stage":id,"wave":wi+1,"revision":int(b.balance_level.content_revision),"switch":switch_tick,"old_enemy_unchanged_ticks":remained,"new_enemy_ticks":diverted,"actual_fights_from_start":false}
	app.paused=false

func run()->void:
	var args:=OS.get_cmdline_user_args()
	if not "--test-user" in args or args.size()<4 or DisplayServer.get_name()=="headless":quit(2);return
	var ids:PackedStringArray=String(args[1]).split(",");candidate_dir=String(args[2])
	path=args[0].get_base_dir()
	app=AppScene.instantiate();root.add_child(app)
	var end:=Time.get_ticks_msec()+18000
	while (app.main_view==null or app.main_view.board==null) and Time.get_ticks_msec()<end:await process_frame
	if app.main_view==null:ck(false,"app entry");finish();return
	app.close_modal();var m=app.model
	var top:int=0
	for id in ids:top=maxi(top,int(id.trim_prefix("G")))
	for j in range(1,top):
		var id:="G%03d"%j
		if id not in m.state.profile.cleared:m.state.profile.cleared.append(id);m.unlock_clear(id)
	m.install_campaign_recruits(m.state.profile)
	for id in ids:await sample(id)
	finish()
