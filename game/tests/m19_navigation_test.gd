extends "res://tests/m19_pack_flow_test.gd"
## Default host, real ordinary recruit/phase; the UI route never alters the wallet.
func by_caption(parent:Node,caption:String)->Control:
	for n in parent.find_children("*","Button",true,false):
		if n.is_visible_in_tree() and n.text==caption:return n
	return null
func choose(c:Control,label:String)->bool:
	if not rec(is_instance_valid(c) and c.is_visible_in_tree(),"visible: "+label):return false
	var n:Node=c
	while n!=null:
		if n is ScrollContainer:n.ensure_control_visible(c)
		n=n.get_parent()
	await frames(3)
	var at:Vector2=c.get_global_transform_with_canvas()*(c.size*.5)
	var e:=InputEventMouseMotion.new();e.position=at;e.global_position=at;root.push_input(e,true)
	await frames(3)
	var seen:Array=[]
	if c is BaseButton:c.pressed.connect(func():seen.append(true),CONNECT_ONE_SHOT)
	var hover:=root.gui_get_hovered_control()
	var info:Dictionary={"button":str(c.get_path()),"at":str(at),"viewport":str(root.get_visible_rect()),"hover_before":str(hover.get_path()) if hover else "none","paused":app.paused,"battle_phase":app.model.state.battle.phase}
	if capture:await photo("target-"+label.validate_filename())
	await click(c)
	await frames(3)
	info["pressed"]=seen.size(); info["modal_children"]=[]
	for child in app.modal.get_children():info.modal_children.append(str(child.name))
	return rec(seen.size()==1,"actual hit test pressed "+label,info)
var release_state:Dictionary={}
func esc()->void:
	for down:bool in [true,false]:
		var e:=InputEventKey.new();e.keycode=KEY_ESCAPE;e.physical_keycode=KEY_ESCAPE;e.pressed=down;root.push_input(e,true)
	release_state={"modal":app.modal_open,"pause":app.paused,"tick":app.model.state.battle.tick}
	await frames(3)
func run()->void:
	if not await boot():stop();return
	var m=app.model
	if app.modal_open:app.close_modal()
	var b:Dictionary=m.state.battle
	var placed:=false
	for idx:int in m.m1_layout().pad_to_cell.size():
		if m.placement_error("bigmouth",idx).is_empty() and m.place("bigmouth",idx):placed=true;break
	if not rec(placed and m.start_wave() and b.phase=="battle","real ordinary guard paid food; battle started"):stop();return
	var wallet:=int(m.state.profile.coins)
	for manual:bool in [true,false]:
		app.paused=manual
		app.show_codex();await frames(3)
		var journal=app.modal.get_node_or_null("AdventureHandbook")
		if not rec(is_instance_valid(journal) and app.modal_open,"actual campaign encyclopedia open"):stop();return
		var tick:=int(b.tick);var food:=int(b.food)
		# Use a nondefault chapter item to distinguish restoring from reopening blindly.
		if not await choose(journal.entries[1],"handbook second entry"):stop();return
		var journal_tab:int=journal.tab
		var journal_id:String=str(journal.catalog.tabs[journal_tab][journal.selected[journal_tab]].id)
		# The new direct handbook directory entrance must route through real hit testing.
		if not await choose(journal.find_child("M19HandbookAlbum",true,false),"direct book from handbook"):stop();return
		var direct=app.modal.find_child("CardDexBook",true,false)
		if not rec(is_instance_valid(direct) and app.modal_open and b.tick==tick and m.state.profile.coins==wallet,"direct entrance is free, no combat advance"):stop();return
		await esc()
		journal=app.modal.get_node_or_null("AdventureHandbook")
		if not rec(is_instance_valid(journal) and app.modal.find_child("M19HonorBook",true,false)==null and app.paused==manual,"direct book returns to the handbook, not the honor gallery"):stop();return
		if not rec(journal.tab==journal_tab and str(journal.catalog.tabs[journal.tab][journal.selected[journal.tab]].id)==journal_id,"direct book restores original chosen nondefault handbook item",journal_id):stop();return
		if not await choose(by_caption(journal,"收藏荣誉"),"existing encyclopedia honor button"):stop();return
		var honor=app.modal.find_child("M19HonorBook",true,false)
		if not rec(is_instance_valid(honor),"campaign host opened honors"):stop();return
		if manual:await photo("navigation-01-entry")
		if not await choose(honor.find_child("M19HonorTabgames",true,false),"games folio"):stop();return
		if not await choose(honor.find_child("M19GamesAlbum",true,false),"collection link"):stop();return
		var album=app.modal.find_child("CardDexBook",true,false)
		if not rec(is_instance_valid(album) and app.modal_open and b.tick==tick,"album active, underlying combat frozen"):stop();return
		if manual:await photo("navigation-02-album")
		await esc()
		if not rec(app.modal.find_child("M19HonorBook",true,false)!=null,"ESC restores honors"):stop();return
		await esc()
		if not rec(app.modal.has_node("AdventureHandbook"),"ESC restores original handbook"):stop();return
		await create_timer(.22).timeout
		if not rec(b.tick==tick and b.food==food and m.state.profile.coins==wallet and app.paused==manual,"no simulation, cost, stray input or change to explicit pause"):stop();return
		await esc()
		var after:Dictionary={"at_release":release_state,"3_frames":{"modal":app.modal_open,"pause":app.paused,"tick":b.tick,"children":[],"guide":str(app.field_guide.current) if is_instance_valid(app.field_guide) else "none"}}
		for c in app.modal.get_children():after["3_frames"].children.append(str(c.name))
		if not rec(not release_state.modal and release_state.pause==manual,"ESC itself closes; restores original button pause",after):stop();return
	rec(int(m.state.profile.coins)==6000,"no collection reward or fee")
	stop()
