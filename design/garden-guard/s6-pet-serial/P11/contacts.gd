extends "observe.gd"
## Frozen launch frames from the two owned windows, not a desktop screenshot.
func gap(body: Image, toy: Image, offset: Vector2i, side: int) -> int:
	var distance := 9999
	for y in toy.get_height():
		var line := y+offset.y
		if line<0 or line>=body.get_height():
			continue
		var pet_border := -9999
		var toy_border := 9999
		for x in toy.get_width():
			if toy.get_pixel(x,y).a>.55:
				toy_border=mini(toy_border,(offset.x+x)*side)
		for x in body.get_width():
			if body.get_pixel(x,line).a>.55:
				pet_border=maxi(pet_border,x*side)
		if pet_border>-9999 and toy_border<9999:
			distance = mini(distance,toy_border-pet_border)
	return distance

func record_native() -> void:
	var rows := []
	for actor in ACTORS:
		for size_side in [-1.0,1.0,.5,.75,1.25,1.5,2.0,-1.5,-2.0]:
			var side: int = int(signf(size_side))
			var size := absf(size_side)
			prepare_piece(BALL,actor,"screen",side)
			if size_side<-1.0:
				desk.windows[BALL].size=Vector2i(52,52) # representative 96 DPI geometry
			if size!=1.0:
				var home: Vector2 = app.desktop_foot()
				app.companion_window.size=Vector2i(Vector2(236,200)*size)
				app.companion_window.position+=Vector2i(home-app.desktop_foot())
				app.pet_anchor=app.desktop_foot()
				var margin: float = (float(pet.fit.footprint)*.5+5.0)*size
				var goal_x: float = side*(size*73+margin)- (desk.windows[BALL].size.x if side<0 else 0)
				at(BALL,Vector2i((app.pet_home()+Vector2(goal_x,-desk.windows[BALL].size.y*.9)).round()))
			await process_frame
			await RenderingServer.frame_post_draw
			var w: Window = app.companion_window
			var obj: Window = desk.windows[BALL]
			tick(DT)
			for i in 720:
				if pet.state=="desk_ball":
					break
				tick(DT)
			check(pet.state=="desk_ball" and desk.rolled==BALL,actor+" release")
			await process_frame
			await RenderingServer.frame_post_draw
			var body := w.get_texture().get_image()
			var toy := obj.get_texture().get_image()
			body.convert(Image.FORMAT_RGBA8)
			toy.convert(Image.FORMAT_RGBA8)
			var pixels := gap(body,toy,obj.position-w.position,side)
			var span := float(obj.size.x)/size
			var forward: float = absf(desk.bounds(BALL).get_center().x - app.desktop_foot().x)/size - span*17.0/48.0 - pet.ball_reach - pixels/size
			var count := intersection(body,toy,obj.position-w.position)
			check(count>0 and pixels<=0,"%s %.2fx side %d contact" % [actor,size,side])
			var a := w.position.min(obj.position)
			var extent := (w.position+w.size).max(obj.position+obj.size)-a
			var img := Image.create_empty(extent.x,extent.y,false,Image.FORMAT_RGBA8)
			img.fill(Color("758a80"))
			img.blend_rect(toy,Rect2i(Vector2i.ZERO,obj.size),obj.position-a)
			img.blend_rect(body,Rect2i(Vector2i.ZERO,w.size),w.position-a)
			var name: String = actor+str(side)+("_"+str(size) if size!=1.0 else "")+".png"
			check(img.save_png(output.path_join(name))==OK,"own capture "+name)
			rows.append({"actor":actor,"side":side,"scale":size,"span":span,"file":name,"overlap":count,"foot":app.desktop_foot()-Vector2(a),
				"shift":pet.ball_reach,"gap":pixels,"reach":forward,"extent":pet.fit.body,"footprint":pet.fit.footprint,
				"facing":pet.facing,"flip":pet.motion.body.flip_h,"actor_rect":body.get_used_rect(),"ball":obj.position-a})
	result={"contacts":rows}
