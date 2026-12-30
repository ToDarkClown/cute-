extends SceneTree
## Deterministic render/contact evidence, not simulation, player feedback or independent QA.
## Real cosmetic visuals and sprite frames, no fixture textures substituted.
const Scene=preload("res://scenes/garden_guard/app.tscn")
class NoKeys extends "res://scripts/garden_guard/s5_boss_key.gd":
	func start(_b:Array,_w:Window)->void:pass
class NoTyping extends "res://scripts/garden_guard/s5_typing_input.gd":
	func supported()->bool:return false
var app
var directory:String
var output:String
var receipts:Dictionary={}
var faults:Array[String]=[]
var checks:=0
func _initialize()->void:
	var args:=OS.get_cmdline_user_args()
	if args.size()!=2 or args[1]!="--test-user" or DisplayServer.get_name()=="headless":
		quit(2);return
	var base:=""
	for key:String in ["TEMP","TMP","APPDATA","LOCALAPPDATA"]:
		var d:=OS.get_environment(key).replace("\\","/").simplify_path().to_lower()
		if d.get_file()!=key.to_lower() or not d.get_base_dir().get_file().begins_with("s5_m18r_visual_matrix_") or (base!="" and base!=d.get_base_dir()):
			quit(2);return
		base=d.get_base_dir()
	output=args[0];directory=output.get_base_dir().path_join("visual-matrix")
	DirAccess.make_dir_recursive_absolute(directory)
	Engine.set_meta("garden_guard_player",true);call_deferred("run")
func check(ok:bool,desc:String)->void:
	checks+=1
	if not ok:faults.append(desc)
func run()->void:
	app=Scene.instantiate();app.boss_key=NoKeys.new();app.typing_input=NoTyping.new();app.preview=true
	root.add_child(app)
	for _i in 16:await process_frame
	app.set_process(false)
	var wings:Array=[]
	for skin:String in ["m18_skin_cat_neon","m18_skin_cat_liquid"]:
		for wing:String in ["gold","bags","roast","tube"]:
			for flip:bool in [false,true]:
				wings.append(["claude",{"skin":skin,"wing_fx":"m18_wing_"+wing},"battle","idle",flip])
	await gallery("wings-neon-and-liquid",wings)
	var followers:Array=[]
	for id:String in ["heli","brick","fly","slipper","camera","brain","sausage","toilet","egg","scallion","guard","copy"]:
		followers.append(["bigmouth",{"skin":"m18_skin_corgi_stickdog","companion_fx":"m18_comp_"+id},"life","sleep_loop",false])
	await gallery("twelve-settled-followers",followers)
	var action:Array=[]
	for id:String in ["slipper","scallion","sausage","guard","camera","fly"]:
		for flip:bool in [false,true]:
			action.append(["claude",{"skin":"m18_skin_cat_neon","companion_fx":"m18_comp_"+id},"battle","attack",flip])
	await gallery("action-and-trails",action)
	var stage:Array=[]
	for id:String in ["carpet","sushi","stool","chair"]:
		for skin:String in ["m18_skin_cat_neon","m18_skin_cat_liquid"]:
			stage.append(["claude",{"skin":skin,"backdrop_fx":"m18_back_"+id},"battle","idle",false])
	await gallery("stage-sushi-bases",stage)
	var ink:Array=[]
	for id:String in ["certified","typing","power","champion"]:
		for skin:String in ["m18_skin_cat_neon","m18_skin_cat_liquid"]:
			ink.append(["claude",{"skin":skin,"overhead_fx":"m18_over_"+id,"weather_fx":"m18_weather_storm"},"battle","idle",false])
	await gallery("title-storm",ink)
	var stills:Array=[]
	var bases:=["carpet","sushi","stool","chair"]
	var titles:=["certified","typing","power","champion"]
	for i in 4:
		stills.append(["claude",{"skin":"m18_skin_cat_neon","overhead_fx":"m18_over_"+titles[i],"backdrop_fx":"m18_back_"+bases[i]},"battle","idle",false])
	await gallery("reduced-static-titles-bases",stills,true)
	var ear:Array=[]
	for clip:String in ["idle","sleep_loop"]:
		for flip:bool in [false,true]:
			ear.append(["bigmouth",{"skin":"m18_skin_corgi_stickdog","head":"sprout_clip"},"life",clip,flip])
	await gallery("sprout-ear-anchor",ear)
	var f:=FileAccess.open(output,FileAccess.WRITE)
	if f:f.store_string(JSON.stringify({"schema":"m18r.render-contacts/1","scope":"Actual render-layer fixture; two states per contact; not natural battles, native passthrough or manual art acceptance","assertions":checks,"failures":faults,"sheets":receipts},"  "))
	Engine.remove_meta("garden_guard_player")
	quit(0 if faults.is_empty() else 1)
func gallery(name_:String,lines:Array,quiet:=false)->void:
	var v:=SubViewport.new();v.size=Vector2i(4*246,ceili(lines.size()/4.0)*238)
	v.transparent_bg=false;v.render_target_update_mode=SubViewport.UPDATE_ALWAYS;root.add_child(v)
	var bg:=ColorRect.new();bg.color=Color("#44505b");bg.size=Vector2(v.size);v.add_child(bg)
	var rigs:Array=[];var desc:Array=[]
	for i in lines.size():
		var row:Array=lines[i];var holder:=Node2D.new();v.add_child(holder)
		var coord:=Vector2((i%4)*246,floori(i/4.0)*238)
		holder.position=coord+Vector2(123,125)
		var body:=AnimatedSprite2D.new();holder.add_child(body)
		app.cosmetic_visuals.apply(body,row[0],row[2],row[1],quiet)
		if body.sprite_frames==null or not body.sprite_frames.has_animation(row[3]):
			check(false,"missing actual pose "+name_+str(row));continue
		body.flip_h=row[4];body.animation=StringName(row[3]);body.frame=0;body.pause()
		var tex:=body.sprite_frames.get_frame_texture(body.animation,0)
		if tex==null:check(false,"null bound texture "+name_+str(i));continue
		var units:=tex.get_width()/128.0
		body.scale=Vector2.ONE/units
		if not body.has_meta("cosmetic_rig"):check(false,"missing cosmetic rig "+name_+str(i));continue
		var rig=body.get_meta("cosmetic_rig")
		rig.presentation_paused=true;rig.set_process(false);rig.sync_pose()
		var fx=rig.m18_fx
		if fx!=null:
			fx._phase_seed=0.0
			fx.set_combat_context(1.0,false,false,false)
			rigs.append([fx,units,body.flip_h])
		if row[1].has("head"):
			var anchored=rig.head.position/units*Vector2(-1 if body.flip_h else 1,1)-body.offset/units
			var wanted:=Vector2(12,-16) if row[3]=="idle" else Vector2(11,5)
			check(anchored.distance_to(wanted)<.05 and rig.head.visible,"actual sprout_clip exact "+str(row)+" got "+str(anchored))
		var note:=Label.new();note.position=coord+Vector2(5,211);note.add_theme_font_size_override("font_size",11)
		var names:PackedStringArray=[]
		for slot:String in row[1]:
			if slot!="skin":names.append(str(row[1][slot]).trim_prefix("m18_"))
		note.text="/".join(names)+("  <" if body.flip_h else "  >");v.add_child(note)
		desc.append([row,tex.get_size(),body.frame])
	receipts[name_]={"rows":desc,"quiet":quiet}
	var checksums:Array=[]
	for stage in 2:
		for frame in (15 if stage==0 else 32):
			for r in rigs:r[0].sync(1.0/30,false,quiet,r[1],Vector2.ZERO,Vector2(-1 if r[2] else 1,1))
		await process_frame;await RenderingServer.frame_post_draw
		var im:=v.get_texture().get_image()
		if im==null or im.is_empty():check(false,"empty contact "+name_);break
		var fn:=name_+"-"+str(stage)+".png"
		check(im.save_png(directory.path_join(fn))==OK,"saved "+fn)
		var ctx:=HashingContext.new();ctx.start(HashingContext.HASH_SHA256);ctx.update(im.get_data());checksums.append(ctx.finish().hex_encode())
	receipts[name_].render_sha=checksums
	if quiet:check(checksums.size()==2 and checksums[0]==checksums[1],"quiet motion: actual unchanged GPU pixels across 32 updates, same body frame")
	v.queue_free();await process_frame
