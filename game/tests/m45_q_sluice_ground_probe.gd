extends RefCounted
## Full native board comparison from the same paused presentation state.
## Never counted in a pressure interval: all screenshot readbacks outside it.
static func sha(data:PackedByteArray)->String:
	var hash:=HashingContext.new()
	hash.start(HashingContext.HASH_SHA256)
	hash.update(data)
	return hash.finish().hex_encode()

static func run(t)->void:
	var app=t.app
	var v=app.main_view
	var cache=v.q_ground_cache
	if is_instance_valid(cache):
		t.observations.append({"q_ground_alignment":cache.receipt()})
	if not is_instance_valid(cache) or not cache.cached:
		t.verify(false,"native aligned road-canvas cache was not mounted")
		return
	t.verify(v.route_surface.external_wet_art and v.route_surface.campaign_wetland>=0 and cache.ribbon_static() and is_instance_valid(v.sluice_river),"actual external wet art: unreachable original ripple branch, independent live river remains")
	var water_clock:float=v.sluice_river.clock_s
	var origin:=Vector2i((cache.get_viewport().get_final_transform()*cache.get_global_transform_with_canvas()).origin.round())
	var crop:=Rect2i(origin,Vector2i(960,540))
	var prior:Node.ProcessMode=app.process_mode
	# Stop the same live board, not a synthetic recreated postcard.
	app.process_mode=Node.PROCESS_MODE_DISABLED
	cache.set_cached(false)
	await t.frames(5)
	var first_full:Image=t.root.get_texture().get_image()
	var first:Image=first_full.get_region(crop)
	await t.shot("q13-ground-direct-frozen")
	cache.set_cached(true)
	await t.frames(5)
	var second_full:Image=t.root.get_texture().get_image()
	var second:Image=second_full.get_region(crop)
	await t.shot("q13-ground-cached-frozen")
	var a:PackedByteArray=first.get_data()
	var b:PackedByteArray=second.get_data()
	var whole_same:bool=first_full.get_size()==second_full.get_size() and first_full.get_format()==second_full.get_format() and first_full.get_data()==second_full.get_data()
	var same:bool=first.get_size()==second.get_size() and first.get_format()==second.get_format() and a==b and whole_same
	t.verify(same,"same native frozen board: cached and direct bytes identical")
	var receipt:={"exact":same,"board_equal":a==b,"whole_window_equal":whole_same,"format":[first.get_format(),second.get_format()],"rect":str(crop),
		"direct_sha256":sha(a),
		"cached_sha256":sha(b)}
	if not same and a.size()==b.size():
		var changes:=0;var max_delta:=0
		for i in a.size():
			var d:=absi(int(a[i])-int(b[i]))
			max_delta=maxi(d,max_delta)
			if d>0:changes+=1
		receipt["different_channels"]=changes;receipt["largest_delta"]=max_delta
	# Force a genuine redraw of the exact same route canvas, including future
	# click feedback. The texture cache must not become a frozen thumbnail.
	var previous:int=cache.draws
	var old_updates:int=cache.updates
	var old_reuses:int=cache.reused_draws
	v.route_surface.queue_redraw()
	await t.frames(3)
	t.verify(cache.draws>previous and cache.updates==old_updates and cache.reused_draws>old_reuses and cache.original==v.route_surface,"same static route redraw reuses original pixels without repaint")
	# Real source theme mutations are not inert requests. A temporary fixture
	# tint proves invalidation and restoration, never saved to project/profile.
	var before_texture:PackedByteArray=cache.painter.get_texture().get_image().get_data()
	var theme:Dictionary=v.route_surface.theme
	var altered:=theme.duplicate(true)
	altered.ground.tint="#bca99c"
	v.route_surface.theme=altered;v.route_surface.queue_redraw()
	await t.frames(4)
	t.verify(cache.updates>old_updates,"actual native ground content change invalidates cache")
	var changed:Image=cache.painter.get_texture().get_image()
	t.verify(not changed.is_empty() and changed.get_data()!=before_texture,"actual changed ground texture regenerated and differs")
	v.route_surface.theme=theme;v.route_surface.queue_redraw()
	await t.frames(4)
	var restored:Image=t.root.get_texture().get_image().get_region(crop)
	t.verify(not same or restored.get_data()==a,"restoring original source restores exactly the prior board")
	# The original route remains the actual data binding. Exercise resizing
	# with the real root, no lower-resolution texture stretch.
	app.process_mode=prior
	var size_:Vector2i=t.root.size
	t.root.size=Vector2i(1600,900)
	await t.frames(8)
	t.verify(not cache.cached and cache.original.get_parent()==cache and cache.original==v.route_surface,"non-native scale renders original surface")
	await t.shot("q13-ground-scaled-direct")
	t.root.size=size_
	await t.frames(8)
	# Restore the exact prior native arm for the actual special fight only if
	# its pixel equality passed. A failure never enables cache by default.
	if same and cache.can_cache():
		cache.set_cached(true)
		await t.frames(4)
	if same:
		await scenery_click(t,v)
		t.verify(v.sluice_river.clock_s>water_clock,"live independent river clock advances while cached ground remains")
	t.observations.append({"q_ground_pixel_parity":receipt,"resized_fallback":cache.native_abandoned,
		"redraws":cache.draws,"render_updates":cache.updates,"redundant_requests":cache.reused_draws,"post_restore_cached":cache.cached})

static func scenery_click(t,v)->void:
	var clicked:Sprite2D
	var pos:=Vector2.INF
	for sprite in v.decor_nodes:
		if not sprite is Sprite2D or not sprite.visible:continue
		for offset:Vector2 in [Vector2(.5,.5),Vector2(.5,.72),Vector2(.4,.5),Vector2(.6,.65)]:
			var local:Vector2=sprite.get_rect().position+sprite.get_rect().size*offset
			var at:Vector2=sprite.to_global(local)
			var p:Vector2=v.board.get_global_transform().affine_inverse()*at
			if not Rect2(0,64,960,470).has_point(p):continue
			if v.app.model.m1_pad_at(p)>=0:continue
			if v.scenery_feedback.pick_sprite(v.decor_nodes,at)!=sprite:continue
			clicked=sprite
			pos=sprite.get_global_transform_with_canvas()*local
			break
		if is_instance_valid(clicked):break
	t.verify(is_instance_valid(clicked),"legitimate clickable solid scenery remains")
	if not is_instance_valid(clicked):return
	await t.click_point(pos)
	t.verify(v.scenery_feedback._sprites.has(clicked.get_instance_id()),"actual native scenery click starts existing bounce while ground cached")
	await t.shot("q13-ground-prop-bounce")

