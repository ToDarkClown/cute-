extends SceneTree
## Controlled presentation, not natural unlocks or independent QA. This test never opens a save.
const ModelFactory=preload("res://scripts/garden_guard/m14/factory.gd")
const Catalog=preload("res://scripts/garden_guard/m14/generated/core/campaign_codex/catalog.gd")
const Honors=preload("res://scripts/garden_guard/m19/honors.gd")
const Book=preload("res://scripts/garden_guard/m19/honor_book.gd")
const Pins=preload("res://scripts/garden_guard/m19/honor_illustration.gd")
const Fixture=preload("res://tests/m19_honor_view_fixture.gd")
var output:=""
var kind:="normal"
var checks:Array=[]
var failures:Array=[]
var shots:Array=[]
var extents:Array=[]
var book:Book
var holder:ScrollContainer
var backdrop:ColorRect
var touched:Array=[]
func _initialize()->void:
	var args:=OS.get_cmdline_user_args()
	if args.size()<2 or "--test-user" not in args or not args[0].is_absolute_path():quit(2);return
	output=args[0]
	for a:String in args:
		if a.begins_with("--case="):kind=a.trim_prefix("--case=")
	if kind not in ["normal","small","large","all"]:quit(2);return
	create_timer(35.0).timeout.connect(_timeout)
	call_deferred("run")
func _timeout()->void:
	ck(false,"fixture did not finish in 35s; retaining diagnostics");finish()
func ck(ok:bool,label:String)->void:
	checks.append({"ok":ok,"label":label})
	if not ok:failures.append(label)
func wait_frames(n:int=4)->void:
	for i in n:await process_frame
func save_shot(tag:String)->void:
	if DisplayServer.get_name()=="headless" or "--m19-capture" not in OS.get_cmdline_user_args():return
	await RenderingServer.frame_post_draw
	var file:=output.get_base_dir().path_join("honor-"+kind+"-"+tag+".png")
	var im:=root.get_texture().get_image()
	var rc:=im.save_png(file)
	ck(rc==OK,"capture "+tag);shots.append({"file":file.get_file(),"width":im.get_width(),"height":im.get_height()})
func press_button(tag:String)->void:
	var x:=book.find_child(tag,true,false) as Button
	ck(x!=null,"button "+tag)
	if x==null:return
	holder.ensure_control_visible(x);await wait_frames(3)
	x.grab_focus();var pos:=x.get_global_transform_with_canvas()*(x.size*.5)
	var mo:=InputEventMouseMotion.new();mo.position=pos;mo.global_position=pos;root.push_input(mo,true)
	for down in [true,false]:
		var e:=InputEventMouseButton.new();e.button_index=MOUSE_BUTTON_LEFT;e.position=pos;e.global_position=pos;e.pressed=down
		root.push_input(e,true);await process_frame
	await wait_frames(4)
func layout_probe(section:String)->void:
	var width:=book.size.x;var minimum:=book.get_combined_minimum_size().x
	var over:Array=[]
	for x in book.find_children("*","Control",true,false):
		if x is Button and x.is_visible_in_tree():
			var r:Rect2=x.get_global_rect()
			if r.position.x<book.global_position.x-1 or r.end.x>book.get_global_rect().end.x+1:over.append(x.name)
	ck(width<=holder.size.x+1 and minimum<=holder.size.x+1 and over.is_empty(),"horizontal fit "+section)
	extents.append({"section":section,"book":width,"available":holder.size.x,"minimum":minimum,"out":over})
func run()->void:
	Engine.set_meta("garden_guard_player",true)
	var model=ModelFactory.build("G001")
	if model==null:ck(false,"formal model "+ModelFactory.last_error);finish();return
	# No Store, account path, acceptance record or persistence callable. All progress below is artificial.
	var prior:Dictionary=model.state.duplicate(true)
	var cat=Catalog.new();cat.bind_m11(model)
	var actual:=Honors.snapshot(model)
	var full:=Fixture.decorate(actual,"full")
	var partial:=Fixture.decorate(actual,"partial")
	var empty:=Fixture.decorate(actual,"empty")
	ck(full.graduation.earned and full.treasure.owned==891 and full.forms.owned==32,"full display-only projection")
	ck(not empty.graduation.earned and empty.treasure.owned==0 and empty.forms.owned==0,"empty display-only projection")
	ck(partial.graduation.cleared>0 and partial.graduation.cleared<300 and partial.forms.owned<32,"partial display-only projection")
	root.content_scale_mode=Window.CONTENT_SCALE_MODE_DISABLED
	root.size=(Vector2i(620,520) if kind=="small" else Vector2i(1024,650))
	backdrop=ColorRect.new();backdrop.color=Color("f2e7d4");root.add_child(backdrop);backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	holder=ScrollContainer.new();holder.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED;backdrop.add_child(holder)
	holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT,Control.PRESET_MODE_MINSIZE,12)
	book=Book.new();book.configure(partial,cat,kind=="large",false)
	holder.add_child(book);book.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	book.level_requested.connect(func(g):touched.append("level:"+str(g)))
	book.codex_requested.connect(func(t,g):touched.append("%d:%s"%[t,g]))
	book.album_requested.connect(func():touched.append("album"))
	await wait_frames(8)
	ck(book.find_children("M19Region*","Button",true,false).size()==6,"six actual region emblems")
	for key:String in Pins.MOTIFS:
		var tex:=Pins.texture(key);ck(tex!=null and tex.get_width()==512,"native vector raster "+key)
	ck(Pins._cache.size()==7,"exact bounded native medal cache")
	layout_probe("regions");await save_shot("01-regions")
	await press_button("M19Regionspring")
	ck(book.detail=="spring","real pointer selected region closeup");await save_shot("02-spring")
	await press_button("M19PinReturn");ck(book.detail.is_empty(),"close up return")
	await press_button("M19HonorTabpartners")
	ck(book.tab_id=="partners","real pointer opened partner page")
	await press_button("M19Stage2")
	ck(book.stage==2 and is_instance_valid(book.frame_image) and book.frame_image.texture!=null,"real super form art, not a placeholder")
	if book.find_child("M19Poseattack",true,false)!=null:await press_button("M19Poseattack")
	ck(book.animations!=null and book.animations.get_frame_count(book.pose)>0,"real action atlas contains frames")
	ck(book.find_child("M19Poseheal",true,false)==null and book.find_child("M19Poseaura",true,false)==null and book.find_child("M19Posem16_strike",true,false)!=null,"corgi shows its own strike, never healer or aura compatibility aliases")
	layout_probe("partners");await save_shot("03-partner-action-a")
	await wait_frames(6);await save_shot("03-partner-action-b")
	await press_button("M19HonorTabbosses");layout_probe("bosses")
	ck(book.find_children("M19BossG*","Button",true,false).size()==14,"14 actual boss nodes")
	ck(book.find_child("M19BossPortrait",true,false)!=null,"first actual boss identity rather than ordinary spawn art")
	await save_shot("04-boss")
	await press_button("M19BossCodex")
	ck(touched.has("2:"+str(book.boss_gid)),"boss jumps to the matching codex entry")
	await press_button("M19HonorTabtreasure");book._open_area("summer");await wait_frames(3)
	layout_probe("treasure");await save_shot("05-treasure")
	var links:=book.find_children("M19TreasureG*","Button",true,false)
	ck(not links.is_empty(),"treasure list filtered to actual missing caches")
	if not links.is_empty():
		var btn:Button=links[0];var gid:=str(btn.name).trim_prefix("M19Treasure")
		await press_button(str(btn.name));ck(touched.has("level:"+gid),"missing cache actual gate emits navigation intent only")
	await press_button("M19HonorTabgames");layout_probe("games")
	ck(book.find_children("M19Record*","Label",true,false).size()==9,"nine personal record captions")
	await press_button("M19GamesAlbum");ck(touched.has("album"),"card album returns through host callback")
	book.configure(full,cat,kind=="large",false);book.select_section("graduation");await wait_frames(10)
	layout_probe("graduation");ck(book.find_child("M19GraduationPin",true,false)!=null,"complete trophy plate")
	await save_shot("06-graduation")
	book.configure(empty,cat,kind=="large",true);book.select_section("regions");await wait_frames(3)
	await save_shot("07-empty")
	ck(model.state==prior,"opening/rendering/fixture/linear interaction never touches any profile or battle state")
	finish()
func finish()->void:
	var f:=FileAccess.open(output,FileAccess.WRITE)
	if f==null:quit(2);return
	f.store_string(JSON.stringify({"scope":"controlled projection and scripted native pointer; not a natural win, player review or independent QA","case":kind,"ok":failures.is_empty(),"checks":checks,"failures":failures,"screens":shots,"geometry":extents}, "  "));f.close()
	Engine.remove_meta("garden_guard_player")
	quit(0 if failures.is_empty() else 1)

