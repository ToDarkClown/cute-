extends SceneTree
## A single window; each production view occupies one unscaled 268 x 282 cell.
## Fixed-step visual replay, not an input latency or desktop recording.
const View := preload("res://scripts/garden_guard/s5_typing_view.gd")
const Art := preload("res://scripts/garden_guard/art_library.gd")
const ACTORS := ["claude","fog","deepseek"]
var views := []
var frames := []
var transitions := []
var errors := []
var checks := 0

func _initialize() -> void:
	root.unfocusable=true
	run.call_deferred()

func check(ok: bool, why: String) -> void:
	checks+=1
	if not ok and errors.size()<12:
		errors.append(why)

func run() -> void:
	var args:=OS.get_cmdline_user_args()
	if DisplayServer.get_name()=="headless" or not args.has("--test-user"):
		quit(2)
		return
	var folder:=args[0]
	root.position=Vector2i(-4096,-4096)
	root.borderless=true
	root.transparent=true
	root.transparent_bg=true
	root.content_scale_size=Vector2i(804,282)
	root.size=root.content_scale_size
	Engine.max_fps=60
	await process_frame
	await RenderingServer.frame_post_draw
	var art:=Art.new()
	for i in 3:
		var actor:=View.new()
		root.add_child(actor)
		actor.setup(art,false,false,ThemeDB.fallback_font,ACTORS[i])
		actor.position=Vector2(i*268,0)
		views.append(actor)
		check(actor.actor_id==ACTORS[i] and actor.size==Vector2(268,282),"actor")
	var previous:=-1
	var last_lean:=0.0
	for i in 174:
		var beat:=i==10 or (i>=33 and i<82 and (i-33)%7==0) or (i>=82 and i<137 and i%2==0)
		for actor: Control in views:
			if beat:
				actor.feed_rhythm(1)
			for j in 2:
				actor.advance(1.0/60.0,Vector2(135,135),false)
			check(actor.bubbles.is_empty() and actor.held.is_empty() and actor.flashes.is_empty(),"no key detail")
			check(actor.cadence.phase==views[0].cadence.phase and is_equal_approx(actor.cadence.lean,views[0].cadence.lean),"synchronized")
			actor.invalidate()
		var phase: int=views[0].cadence.phase
		var lean: float=views[0].cadence.lean
		if phase!=previous:
			transitions.append([i,phase])
			previous=phase
		check(absf(lean-last_lean)<.25,"gradual posture")
		last_lean=lean
		await RenderingServer.frame_post_draw
		var im:=root.get_texture().get_image()
		im.convert(Image.FORMAT_RGBA8)
		check(im.get_size()==Vector2i(804,282),"size")
		for col in 3:
			var rect:=im.get_region(Rect2i(col*268,0,268,282)).get_used_rect()
			check(rect.position.x>0 and rect.position.y>0 and rect.end.x<268 and rect.end.y<282 and rect.size.x>120,"bounds")
		check(im.save_png(folder.path_join("frame%04d.png"%i))==OK,"save")
		frames.append(float(i)/30.0)
	check(last_lean==0.0 and previous==0,"fully relaxed")
	var phases: Array=[]
	for pair in transitions:
		phases.append(pair[1])
	check(phases==[0,1,0,1,2,3,0],"ordered phases")
	var out:=FileAccess.open(folder.path_join("result.json"),FileAccess.WRITE)
	out.store_string(JSON.stringify({"assertions":checks,"failures":errors,"times":frames,"transitions":transitions},"\t"))
	out.close()
	print("T11 replay ",checks," transitions ",transitions," errors ",errors)
	quit(0 if errors.is_empty() else 1)
