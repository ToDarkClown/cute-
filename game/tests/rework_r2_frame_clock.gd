extends RefCounted
## Read-only photo booth. A single real cast, time zero at dispatch, shared native
## render clock. Never seek a particle, skip to a hit, or shorten a link delay.
static func capture(t,layer,plan:Array,stamp:String,rect:Rect2i=Rect2i(),full_index:int=-1)->Array:
	var born_us:=Time.get_ticks_usec()
	var start_clock:float=float(layer.presentation_clock) if is_instance_valid(layer) else 0.
	var results:Array=[]
	var shots:Array=[]
	var extra:Image
	var next:=0
	var elapsed:=0.
	for n in 700:
		await RenderingServer.frame_post_draw
		if is_instance_valid(layer):elapsed=float(layer.presentation_clock)-start_clock
		elif n>0:elapsed+=t.app.get_process_delta_time()
		var cue:Dictionary=plan[next]
		if elapsed+.00001<float(cue.when):continue
		var states:Array=[]
		if is_instance_valid(layer):
			for fx in layer.active:
				states.append({"seq":fx.seq,"actor":fx.actor,"kind":fx.kind,"age":fx.age,"scheduled":fx.age<0,"duration":fx.duration,"commit":fx.commit})
		var sample={"stage":cue.get("label",""),"filename":cue.name,"goal_s":cue.when,"rendered_s":elapsed,"wall_ms":(Time.get_ticks_usec()-born_us)/1000.,"render_frame":Engine.get_frames_drawn(),"items":states}
		if DisplayServer.get_name()!="headless":
			var img:Image=t.root.get_texture().get_image()
			if full_index==next:extra=img
			shots.append(img.get_region(rect) if rect.has_area() else img)
		results.append(sample)
		next+=1
		if next>=plan.size():break
	t.verify(next==plan.size(),"complete shared-clock captures "+stamp)
	if DisplayServer.get_name()!="headless":
		var folder:String=t.report_path.get_base_dir()
		for i in shots.size():
			t.verify(shots[i].save_png(folder.path_join(plan[i].name))==OK,"native frame "+plan[i].name)
		if extra:t.verify(extra.save_png(folder.path_join("five-full-board.png"))==OK,"full board evidence")
	return results

static func native_rect(t,center:Vector2,size:Vector2i)->Rect2i:
	var viewport=t.root
	var xf:Transform2D=t.app.main_view.board.get_global_transform_with_canvas()
	var fb:Vector2i=viewport.get_texture().get_size()
	var ratio:=Vector2(fb)/Vector2(viewport.get_visible_rect().size)
	var clip:=Vector2i(mini(size.x,fb.x),mini(size.y,fb.y))
	var pos:Vector2i=Vector2i((xf*center)*ratio)-clip/2
	return Rect2i(pos.clamp(Vector2i.ZERO,fb-clip),clip)

static func verify_primary(t,rows:Array,base:Dictionary,stamp:String):
	if rows.is_empty() or base.is_empty():return
	var seen:Dictionary={}
	for row in rows:
		var label:String=row.stage
		if label not in ["launch","flight","contact","impact","decay"]:continue
		var own:Array=row.items.filter(func(fx):return fx.seq==base.seq)
		var clock:float=float(row.rendered_s)
		var duration:=float(base.duration)
		var fraction:=clock/duration
		if label=="launch":t.verify(not own.is_empty() and fraction<.22,stamp+" native launch before flight")
		elif label=="flight":t.verify(not own.is_empty() and fraction>=.20 and fraction<.62,stamp+" in-flight before contact")
		elif label=="contact":t.verify(not own.is_empty() and fraction>=.62 and fraction<.80,stamp+" contact seen before release")
		elif label=="impact":t.verify(not own.is_empty() and fraction>=.75,stamp+" post-contact response")
		elif label=="decay":t.verify(fraction>.86,stamp+" residual or fully dissolved")
		seen[label]=true
	t.verify(seen.size()==5,"five distinct phases on one clock: "+stamp)
