extends SceneTree
## Production typing view with only deterministic synthetic input.
const View := preload("res://scripts/garden_guard/s5_typing_view.gd")
const Art := preload("res://scripts/garden_guard/art_library.gd")
const S := Vector2i(268,282)
const CROP := Rect2i(35,5,198,247)
const CENTER := Vector2(151,77)
var view: Control
var port: SubViewport
var count:=0
var failures: Array[String]=[]
var shots: Dictionary={}
var pictures: Dictionary={}
var layers: Dictionary={}
var atlas: Image
var crops: Image

func check(ok: bool, label: String) -> void:
	count+=1
	if not ok and failures.size()<30:
		failures.append(label)

func _initialize() -> void:
	root.unfocusable=true
	run.call_deferred()

func run() -> void:
	var args:=OS.get_cmdline_user_args()
	if args.size()<2 or not args.has("--test-user") or DisplayServer.get_name()=="headless":
		quit(2)
		return
	Engine.max_fps=60
	root.position=Vector2i(-4096,-4096)
	root.size=S
	port=SubViewport.new()
	port.size=S
	port.transparent_bg=true
	port.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(port)
	view=View.new()
	port.add_child(view)
	var art:=Art.new()
	view.setup(art,true,false,ThemeDB.fallback_font,"deepseek")
	check(view.actor_id=="deepseek" and view.canvas==S,"original canvas")
	check(not view.art_layers.has("standing_reference") and not art.textures.has("s6_typing_chicken_body"),"no standing image loaded")
	for key in ["body","tail","chicken_seat","chicken_crest","chicken_face","chicken_hair","chicken_brow","chicken_eye","chicken_blink","chicken_beak"]:
		var part:Dictionary=view.art_layers[key]
		check(part.texture.get_size()==part.rect.size*3.0,"3x import "+key)
		var raster:Image=part.texture.get_image()
		var bounds:=raster.get_used_rect()
		var edge:=minf(mini(bounds.position.x,bounds.position.y),mini(raster.get_width()-bounds.end.x,raster.get_height()-bounds.end.y))
		check(bounds.has_area() and edge>0,"unclipped "+key+" "+str(bounds))
		layers[key]={"border":edge,"size":[raster.get_width(),raster.get_height()]}
	atlas=Image.create(4*S.x,4*S.y,false,Image.FORMAT_RGBA8)
	crops=Image.create(4*CROP.size.x,4*CROP.size.y,false,Image.FORMAT_RGBA8)
	var cases:=[
		["idle",.2,CENTER,false,0],["left",.38,Vector2(6,77),false,0],["right",.38,Vector2(265,77),false,0],["blink",3.8,CENTER,false,0],
		["before",3.74,CENTER,false,0],["after",3.91,CENTER,false,0],["up",.24,Vector2(151,0),false,0],["down",.24,Vector2(151,260),false,0],
		["left_key",.2,CENTER,false,14],["right_key",.2,CENTER,false,1],["center_key",.2,CENTER,false,34],["mouse",.2,CENTER,false,-1],
		["low",.2,Vector2(6,77),true,0],["low2",3.8,Vector2(257,77),true,0],["drowsy",25.4,CENTER,false,0],["sleep",27.2,CENTER,false,0]]
	for j in cases.size():
		var spec: Array=cases[j]
		await capture(spec[0],j,spec[1],spec[2],spec[3],spec[4])
	check(shots.left.angle<-.06 and shots.right.angle>.06 and absf(shots.idle.angle)<.001,"independent turn")
	check(shots.left.middle+5.0<shots.right.middle,"gaze across face")
	check(shots.idle.eye_pixels>70 and shots.blink.eye_pixels<shots.idle.eye_pixels*.62,"readable closed eyes")
	check(shots.blink.closed and not shots.before.closed and not shots.after.closed,"blink timing")
	check(pictures.before.get_data()==pictures.after.get_data(),"return to open")
	check(pictures.low.get_data()==pictures.low2.get_data() and not shots.low2.closed,"reduced motion")
	check(shots.sleep.mix==1.0 and not view.body_sprites.body.visible,"old sleep fallback")
	for key in ["left","right","blink","before","after","up","down","low","low2"]:
		for area in [Rect2i(76,197,116,44),Rect2i(119,122,31,27),Rect2i(54,153,30,42),Rect2i(190,152,40,32)]:
			check(pictures[key].get_region(area).get_data()==pictures.idle.get_region(area).get_data(),"fixed seat, chest and desk "+key+" "+str(area))
	check(view.set_actor(art,"fog"),"switch to cloud")
	view.advance(.06,CENTER,false)
	await RenderingServer.frame_post_draw
	check(not view.body_sprites.body.visible and not view.art_layers.has("chicken_crest"),"clear bird")
	check(view.set_actor(art,"claude"),"switch cat")
	view.advance(.06,CENTER,false)
	await RenderingServer.frame_post_draw
	check(view.head_sprite.visible,"restore cat")
	check(view.set_actor(art,"deepseek"),"return chicken")
	await capture("again",-1,.2,CENTER,false,0)
	check(pictures.again.get_data()==pictures.idle.get_data(),"clean revisit")
	var folder:=args[0].get_base_dir()
	check(atlas.save_png(folder.path_join("seated-1x.png"))==OK,"full proof")
	check(crops.save_png(folder.path_join("seated-crop.png"))==OK,"crop proof")
	var file:=FileAccess.open(args[0],FileAccess.WRITE)
	file.store_string(JSON.stringify({"assertions":count,"failures":failures,"shots":shots,"layers":layers,
		"gpu":RenderingServer.get_video_adapter_name(),"engine":Engine.get_version_info().string},"\t"))
	file.close()
	print("T07 ",count," checks. ",failures)
	quit(0 if failures.is_empty() else 1)

func capture(label:String, slot:int, timer:float, gaze:Vector2, reduced:bool, action:int) -> void:
	view.reset()
	var n:=ceili(timer/.05)
	for i in n:
		view.advance(timer/n,gaze,reduced)
	if action>0:
		view.feed(PackedInt32Array([action]))
		view.advance(.0561,gaze,reduced)
	elif action==-1:
		view.feed_mouse(1)
		for tick in 3:
			view.advance(.06,gaze,reduced)
	await RenderingServer.frame_post_draw
	var im:=port.get_texture().get_image()
	im.convert(Image.FORMAT_RGBA8)
	pictures[label]=im
	if slot>=0:
		var cell:=Vector2i(slot%4,floori(slot/4.0))
		atlas.blit_rect(im,Rect2i(Vector2i.ZERO,S),cell*S)
		crops.blit_rect(im,CROP,cell*CROP.size)
	var crown:=282
	var lower:=0
	var toes:=0
	var dark:=0
	var dx:=0
	for y in 243:
		for x in range(63,206):
			var color:=im.get_pixel(x,y)
			if color.a<.75: continue
			crown=mini(crown,y)
			if y>=197 and y<=237 and x>=78 and x<=188:
				lower+=1
				if y>=220 and color.r>.75 and color.b<.5:
					toes+=1
			if y>=77 and y<93 and x>=100 and x<169 and (x<125 or x>142) and color.r<.48:
				dark+=1
				dx+=x
	check(view.body_sprites.body.texture==view.art_layers.body.texture and not view.head_sprite.visible,"one body "+label)
	if label!="sleep":
		check(crown>=6 and crown<=23,"crest "+label)
		check(lower>=2700 and toes>230,"support "+label)
		check(view.body_sprites.tail.visible and view.body_sprites.body.visible,"tail bib "+label)
	var raw:=HashingContext.new()
	raw.start(HashingContext.HASH_SHA256)
	raw.update(im.get_data())
	var head:=view.chicken_head_transform(view.live_body_transform()) as Transform2D
	shots[label]={"crown_y":crown,"angle":snappedf(head.get_rotation(),.0001),"closed":view.chicken_blinking(),
		"eye_pixels":dark,"middle":snappedf(float(dx)/maxi(1,dark),.01),"lower":lower,"toes":toes,
		"mix":view.sleep_mix,"rgba":raw.finish().hex_encode()}
