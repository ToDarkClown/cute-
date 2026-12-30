extends SceneTree
## Synthetic view states on a real formal art provider. Separate from the normal-wallet opening test.
const Collection=preload("res://scripts/garden_guard/s5_card_collection.gd")
const Book=preload("res://scripts/garden_guard/m19/collection_book.gd")
const Legacy=preload("res://scripts/garden_guard/s5_card_dex_book.gd")
const Face=preload("res://scripts/garden_guard/m19/card_face.gd")
var checks:Array=[]
var failures:Array=[]
var shots:Array=[]
var output:=""
var capture:=false
var host
var app
var layer:CanvasLayer
var pane:PanelContainer
var book:Book
var recent_events:Array=[]
var reward_events:Array=[]
func _initialize()->void:
	var argv:=OS.get_cmdline_user_args()
	for a in argv:
		if str(a).ends_with(".json"):output=str(a)
	if not "--test-user" in argv or not output.is_absolute_path():
		quit(2)
		return
	capture="--m19-capture" in argv and DisplayServer.get_name()!="headless"
	run.call_deferred()

func frames(count:int=2)->void:
	for _i in count:await process_frame

func check(valid:bool,msg:String,detail:Variant=null)->bool:
	var row:={"ok":valid,"label":msg,"details":detail}
	checks.append(row)
	if not valid:failures.append(row)
	return valid

func photo(id:String)->void:
	if not capture:return
	await RenderingServer.frame_post_draw
	var img:=root.get_texture().get_image()
	var path:=output.get_base_dir().path_join(id+".png")
	if check(img!=null and img.save_png(path)==OK,"photo "+id):shots.append(path)

func actual_press(c:Control)->void:
	var at:=c.get_global_transform_with_canvas()*(c.size*.5)
	var e:=InputEventMouseMotion.new()
	e.position=at
	e.global_position=at
	root.push_input(e,true)
	for down:bool in [true,false]:
		var b:=InputEventMouseButton.new()
		b.position=at
		b.global_position=at
		b.button_index=MOUSE_BUTTON_LEFT
		b.pressed=down
		root.push_input(b,true)
		await process_frame
	await frames(2)

func album_layout(label:String)->void:
	var page:=pane.get_global_rect()
	var rects:Array[Rect2]=[]
	var substrate:=book.find_child("M19PaintedBinding",true,false) as TextureRect
	var seal:=book.find_child("CollectionImprint",true,false) as TextureRect
	check(is_instance_valid(substrate) and substrate.texture!=null and substrate.texture.resource_path=="res://assets/garden_guard/m19r_album/open_album.webp" and substrate.is_visible_in_tree(),"real hand-painted page substrate is mounted "+label)
	check(is_instance_valid(seal) and seal.texture!=null and seal.texture.resource_path=="res://assets/garden_guard/m19r_album/botanical_seal.webp" and seal.is_visible_in_tree(),"real botanical seal is mounted "+label)
	for node in book._slot_row.get_children():
		if node.is_visible_in_tree():
			var rr:Rect2=node.get_global_rect()
			var info:={"slot":str(node.name),"rect":str(rr),"page":str(page)}
			check(page.grow(2).encloses(rr) and rr.size.x>64 and rr.size.y>74,"displayed plate has usable and unclipped click area "+label,info)
			var clear:=true
			for previous in rects:
				if previous.intersects(rr):clear=false
			check(clear,"no two mounted plates overlap "+label,info)
			rects.append(rr)
	for c in [book._tabs[0],book._tabs[4],book._sort,book._next]:
		check(c.is_visible_in_tree() and page.grow(2).encloses(c.get_global_rect()),"tabs and persistent navigation in page "+label,{"id":str(c.name),"rect":str(c.get_global_rect()),"pane":str(page)})
	var previous:=book.spread
	await actual_press(book._tabs[2])
	check(book.spread==2,"actual tab hit switches folio "+label)
	await actual_press(book._tabs[previous])
	if book._slot_row.get_child_count()>0:
		var tile:=book._slot_row.get_child(0) as Button
		await actual_press(tile)
		check(is_instance_valid(book._inspect) and book._inspect.visible,"actual plate hit opens visible single-card inspection "+label)
		if is_instance_valid(book._inspect):
			var closer:=book._inspect.find_child("M19InspectClose",true,false) as Button
			if check(is_instance_valid(closer),"single-card close available "+label):await actual_press(closer)
			check(not is_instance_valid(book._inspect),"single-card close returns to same folio "+label)

func pixels_key()->String:
	var img:Image=root.get_texture().get_image()
	if img==null or img.is_empty():return ""
	img.resize(31,27,Image.INTERPOLATE_BILINEAR)
	return Marshalls.raw_to_base64(img.get_data())

func finish()->void:
	if is_instance_valid(layer):layer.free()
	if is_instance_valid(host):
		if host.store!=null:host.store.close_slot()
		host.free()
	var file:=FileAccess.open(output,FileAccess.WRITE)
	if file==null:quit(2);return
	file.store_string(JSON.stringify({"scope":"formal runtime artwork + synthetic album states; no reward/purchase callback and no player data; not a human playtest","checks":checks,"failures":failures,"shots":shots},"  "))
	file.close()
	print("M19_ALBUM ",checks.size()," checks / ",failures.size()," failures")
	quit(0 if failures.is_empty() else 1)

func synthetic(filled:bool)->Dictionary:
	var p:Dictionary = app.model.state.profile.duplicate(true)
	p.card_dex={}
	p.card_dex_new=[]
	p.card_dex_completed_seen=[]
	if filled:
		for item in Collection.catalog():
			p.card_dex[str(item.id)]={"count":5,"best_star":5,"stars":[1,2,3,4,5]}
	return p

func mount(p:Dictionary,small:=false,big:=false)->void:
	if is_instance_valid(layer):layer.free()
	layer=CanvasLayer.new()
	layer.layer=100
	root.add_child(layer)
	var surround:=ColorRect.new()
	surround.color=Color("e3d9c5")
	layer.add_child(surround)
	surround.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pane=PanelContainer.new()
	surround.add_child(pane)
	var extent:=root.get_visible_rect().size
	var target:=Vector2(minf(extent.x-16,466 if small else 1024),minf(extent.y-16,400 if small else 580))
	pane.position=(extent-target)*.5
	pane.size=target
	pane.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	book=Book.new()
	book.profile=p
	book.reduced_motion=true
	book.skin="companion" if small else "main"
	book.large_text=big
	book.portrait=app.art.card_portrait
	book.art_ref=app.art
	book.recent_cells=[{"id":"bigmouth","star":1},{"id":"bigmouth","star":5}]
	recent_events=[]
	reward_events=[]
	book.cells_viewed.connect(func(items:Array): recent_events.append_array(items))
	book.completed_pages_viewed.connect(func(indices:Array[int]): reward_events.append_array(indices))
	pane.add_child(book)
	await frames(5)

func visit_all()->Dictionary:
	var visited:Dictionary={}
	for s in 5:
		book._select_star(s)
		await frames()
		for k in book._groups.size():
			if k>0:
				book.turn(1)
				await frames()
			for node in book._slot_row.get_children():
				var token:=str(node.name)
				visited[token]=true
			check(book._slot_row.get_global_rect().size.x>=90,"positive folio width")
	return visited

func run()->void:
	host=(load("res://scenes/garden_guard/campaign.tscn") as PackedScene).instantiate()
	root.add_child(host)
	var deadline:=Time.get_ticks_msec()+20000
	while Time.get_ticks_msec()<deadline:
		if host.blocked:break
		if host.opened and not host.loading and is_instance_valid(host.app) and host.store.revision>0:
			app=host.app
			break
		await create_timer(.04).timeout
	if not check(is_instance_valid(app),"formal art provider initialized on isolated fresh profile"):
		finish()
		return
	var empty:=synthetic(false)
	await mount(empty)
	check(book._count.text.contains("0 / 75"),"0/75 honest empty")
	check(reward_events.is_empty(),"empty saves never signal page reward")
	book._set_filter(1)
	check(book._empty.visible,"owned-only empty state")
	await photo("m19-album-empty-filter")
	# Same album scene in a modest, partly filled collection, independent of pack RNG.
	var partial:=synthetic(false)
	for item in Collection.catalog().slice(0,3):
		partial.card_dex[item.id]={"count":2,"best_star":3,"stars":[1,3]}
	await mount(partial)
	check(book._count.text.contains("6 / 75"),"partial collection counts id/star, unlike copy count")
	check(reward_events.is_empty(),"partial album cannot grant a completed-page reward")
	await photo("m19r-album-partial")
	var filled:=synthetic(true)
	await mount(filled)
	var wallet_before:int=int(filled.coins)
	check(book._count.size.x>90 and book._stamp.size.x>40,"header total and paper stamp reserve readable width")
	check(book._count.text.contains("75 / 75"),"full book: 75/75")
	check(book._card(Collection.dex_pages()[0][0]).front_texture!=null,"actual current front texture")
	check(book._card(Collection.dex_pages()[0][0]).display_name!="大嘴守卫","formal Corgi name, not old bigmouth")
	# Same authoritative fixture & same true art callback, no economic handler on the old comparison.
	if capture:
		book.hide()
		var old:=Legacy.new()
		old.profile=filled.duplicate(true)
		old.portrait=app.art.card_portrait
		old.art_ref=app.art
		old.reduced_motion=true
		old.size_flags_vertical=Control.SIZE_EXPAND_FILL
		pane.add_child(old)
		await frames(5)
		await photo("m19-album-before-legacy-same-state")
		pane.remove_child(old)
		old.queue_free()
		book.show()
		await frames(3)
		await photo("m19-album-after-same-state")
	await album_layout("wide")
	var old_mark:=book.get_bookmark()
	check(book.focus_recent_cell("bigmouth",5) and book.spread==4,"exact fresh card focal folio")
	book.restore_bookmark(old_mark)
	check(book.get_bookmark()==old_mark,"restore nonpersistent session bookmark")
	check(not book.focus_recent_cell("invented",1),"do not focus counterfeit/unknown card")
	for id in Face.POSTCARDS:
		var cc:Array=Collection.catalog().filter(func(e):return str(e.id)==str(id))
		var f:=Face.new()
		var ce:Dictionary={"id":id,"star":1,"entry":cc[0]}
		f.setup(book._card(ce),true,book._get_serial(ce),false,true)
		check(f._postcard and f._portrait.get_size()==Vector2(384,256),"mounted original painting "+id)
		f.free()
	var visited:=await visit_all()
	check(visited.size()==75,"all 75 stable printed serials reachable",visited.size())
	check(reward_events.size()==10 and not reward_events.has(-1),"ten business pages each signal only once",reward_events)
	check(recent_events.size()==2,"only two fixture-new exact cells emitted",recent_events)
	# The four higher-star print editions for the three reillustrated actors must bind all twelve approved HD originals.
	for id in Face.PLATE_KEYS:
		for tier in range(2,6):
			var found:Array=Collection.catalog().filter(func(item):return str(item.id)==str(id))
			var f:=Face.new()
			var c:Dictionary={"id":id,"star":tier,"entry":found[0]}
			f.setup(book._card(c),true,book._get_serial(c),false,true)
			var tex:Texture2D=Face.ApprovedForms.approved_portrait(Face.PLATE_KEYS[id][tier-2])
			check(tex!=null and f._portrait==tex and mini(tex.get_width(),tex.get_height())>300,"approved full-resolution plate %s/%d"%[id,tier])
			f.free()
	check(int(filled.coins)==wallet_before,"standalone book owns no wallet transaction")
	for v in Collection.catalog():
		var c:={"id":v.id,"star":2,"entry":v}
		var data:=book._card(c)
		check(data.front_texture!=null,"current art "+str(v.id))
	book._select_star(4)
	await frames()
	await photo("m19-album-gold-folio")
	var folio_pixels:=pixels_key() if capture else ""
	book._inspect_card(book._groups[0].cells[0])
	await frames()
	check(is_instance_valid(book._inspect_face),"owned full-size inspection")
	check(book._inspect.layer>layer.layer,"inspection overlay above host CanvasLayer")
	if capture: check(pixels_key()!="" and pixels_key()!=folio_pixels,"native inspection changes rendered pixels")
	var before:=book._inspected
	book._inspect_step(1)
	check(book._inspected!=before,"next owned card")
	book._inspect_step(-1)
	check(book._inspected==before,"previous owned card")
	await photo("m19-album-foil-inspection")
	check(book.dismiss_inspection() and not book.dismiss_inspection(),"dismiss affects only single-card layer")
	await mount(filled,true,true)
	check(book._compact and book.large_text,"compact large-text variant")
	await album_layout("compact large text")
	var at_small:=await visit_all()
	check(at_small.size()==75,"small variant still reaches all 75")
	for node in [book._counter,book._sort,book._prev,book._next]:
		check(pane.get_global_rect().grow(2).encloses(node.get_global_rect()),"compact boundary "+str(node.name))
	await photo("m19-album-small-large-text")
	await mount(filled)
	book._inspect_card(book._groups[0].cells[0])
	for j in 15:
		book._inspect_step(-1)
		if str(book._inspected.id)=="bigmouth" and int(book._inspected.star)==5: break
	await frames(5)
	check(recent_events.count({"id":"bigmouth","star":5})==1,"new owned card reached by inspection arrows emitted exactly once")
	book.dismiss_inspection()
	await frames(2)
	# Historical multi-star saves have an actor marker, not proof of a particular new star.
	var legacy_view:=filled.duplicate(true)
	legacy_view.card_dex_new=["healer"]
	await mount(legacy_view)
	check(recent_events.any(func(v):return str(v.id)=="healer" and int(v.star)==1),"visible real legacy actor is acknowledged")
	check(not book._recent.has("healer:1") and not book._recent.has("healer:5"),"legacy actor alone is never given a fabricated star")
	# Native moving-paper exercise; synthetic inventory, no real wallet callbacks.
	if capture:
		await mount(filled)
		book.reduced_motion=false
		await frames(3)
		var page_before:=book.get_bookmark()
		var before_pixels:=pixels_key()
		await photo("m19r-turn-before")
		await actual_press(book._next)
		check(book._page_fold.turn_amount>0 and book._page_fold.turn_direction==1,"forward paper turn is active and directional")
		if is_instance_valid(book._book_tween):
			book._book_tween.pause()
			book._page_fold.turn_amount=.67
		await photo("m19r-turn-forward")
		var turning_pixels:=pixels_key()
		if is_instance_valid(book._book_tween):
			book._page_fold.turn_amount=.31
			await photo("m19r-turn-forward-backface")
			book._book_tween.play()
		await create_timer(.65).timeout
		await frames(3)
		var page_after:=book.get_bookmark()
		var after_pixels:=pixels_key()
		await photo("m19r-turn-after")
		check(page_before!=page_after,"animated native next turn advances the folio")
		check(turning_pixels!="" and turning_pixels!=before_pixels and turning_pixels!=after_pixels,"moving paper has a distinct native intermediate frame")
		await actual_press(book._prev)
		check(book._page_fold.turn_amount>0 and book._page_fold.turn_direction==-1,"reverse paper turn is active and directional")
		if is_instance_valid(book._book_tween):
			book._book_tween.pause()
			book._page_fold.turn_amount=.67
		await photo("m19r-turn-backward")
		if is_instance_valid(book._book_tween):book._book_tween.play()
		await create_timer(.65).timeout
		await frames(3)
		check(book.get_bookmark()==page_before,"animated native reverse turn restores bookmark")
		# A rapid second gesture must never produce out-of-bounds card slots or strand the controls.
		await actual_press(book._next)
		await actual_press(book._next)
		await create_timer(.65).timeout
		await frames(3)
		check(book._folio>=0 and book._folio<book._groups.size() and book._slot_row.get_child_count()>0,"rapid turn leaves valid real page")
		await actual_press(book._tabs[4])
		await create_timer(.65).timeout
		await frames(3)
		check(book.spread==4,"bookmark tab animation reaches requested edition")
		book.reduced_motion=true
		book._select_star(0)
		await frames(3)
		check(book.spread==0 and book._folio==0 and book._page_fold.turn_amount==0,"reduced motion navigation stays immediate")
		await photo("m19r-turn-reduced-motion")
	# Engine-rendered five-tier contact sheet, same real actor, no in-game acquisition claimed.
	book.hide()
	var gallery:=HBoxContainer.new()
	pane.add_child(gallery)
	for s in range(1,6):
		var entry:Dictionary=Collection.catalog()[0]
		var f:=Face.new()
		var data:=Collection.make_card_with_portrait(entry,s,app.art.card_portrait(entry.actor))
		data.display_name=Collection.shown_name(entry,app.art)
		f.setup(data,true,(s-1)*15+1,false,true)
		f.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		gallery.add_child(f)
	pane.position=Vector2(15,40)
	pane.size=root.get_visible_rect().size-Vector2(30,80)
	await frames()
	await photo("m19-album-five-original-plates")
	finish()

