extends SceneTree
## Run via the isolated M19 runner only. Engine mouse events exercise Godot hit
## testing; they are not Windows hardware input or human acceptance.
const Book = preload("res://scripts/garden_guard/s5_card_collection.gd")
const Form = preload("res://scenes/garden_guard/campaign.tscn")
const Opening = preload("res://scripts/card_pack/card_pack_opening.gd")
const Notes = preload("res://scripts/card_pack/m19_pack_notes.gd")
const Marks = preload("res://scripts/garden_guard/m19/album_marks.gd")
var checks: Array = []
var failures: Array = []
var transactions: Array = []
var shots: Array = []
var output := ""
var capture := false
var host
var app
var style_funding := "natural opening 6000"

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	for a in args:
		if str(a).to_lower().ends_with(".json"): output = a
	if not "--test-user" in args or not output.is_absolute_path():
		quit(2)
		return
	capture = "--m19-capture" in args and DisplayServer.get_name() != "headless"
	run.call_deferred()

func rec(ok: bool, label: String, info: Variant=null) -> bool:
	var row := {"ok":ok, "label":label, "details":info}
	checks.append(row)
	if not ok: failures.append(row)
	return ok

func frames(n:=2) -> void:
	for _i in n: await process_frame

func stop() -> void:
	if is_instance_valid(host):
		host.free()
	var f := FileAccess.open(output,FileAccess.WRITE)
	if f == null:
		quit(2)
		return
	f.store_string(JSON.stringify({"scope":"Formal isolated model/scene and Godot viewport input. First standard purchase uses opening 6000. Later fixed liquidity/card states are labelled fixtures, not natural sessions or player acceptance.","checks":checks,"failures":failures,"transactions":transactions,"shots":shots}, "  "))
	f.close()
	print("M19_PACK checks=",checks.size()," failures=",failures.size())
	quit(0 if failures.is_empty() else 1)

func boot() -> bool:
	host = Form.instantiate()
	root.add_child(host)
	var limit := Time.get_ticks_msec() + 20000
	while Time.get_ticks_msec()<limit:
		if host.blocked: break
		if host.opened and not host.loading and is_instance_valid(host.app) and host.store.revision>0:
			app=host.app
			return rec(host.store.player_profile, "formal namespace; isolated four directories")
		await create_timer(.03).timeout
	return rec(false,"formal startup or test-terms fixture unavailable",host.last_error)

func cabinet() -> bool:
	await app.open_card_cabinet({},1,"arcade_hub")
	if not is_instance_valid(app.card_opening): return rec(false,"canonical arcade cabinet unavailable")
	return await phase(app.card_opening,Opening.State.WAIT_TEAR)

func phase(opening, goal: int) -> bool:
	var limit := Time.get_ticks_msec()+6300
	while Time.get_ticks_msec()<limit:
		if is_instance_valid(opening) and opening.state==goal: return true
		await create_timer(.04).timeout
	return rec(false,"opening phase timeout",goal)

func click(target: Control) -> void:
	var at: Vector2 = target.get_global_transform_with_canvas()*(target.size*.5)
	var motion:=InputEventMouseMotion.new()
	motion.position=at
	motion.global_position=at
	root.push_input(motion,true)
	for pressed in [true,false]:
		var event := InputEventMouseButton.new()
		event.position=at
		event.global_position=at
		event.button_index=MOUSE_BUTTON_LEFT
		event.pressed=pressed
		root.push_input(event,true)
		await process_frame
	await frames()

func album_entry(opening, id:String, stage:String, owned:int) -> bool:
	var c:=opening.find_child(id,true,false) as Control
	if not rec(is_instance_valid(c) and c.is_visible_in_tree(),stage+" album entry is visible"): return false
	var r:=c.get_global_rect()
	var board:Rect2=opening.get_global_rect()
	var title:=c.find_child("AlbumEntryTitle",true,false) as Label
	var progress:=c.find_child("AlbumEntryProgress",true,false) as Label
	var icon:=c.find_child("DeckBookCover",true,false) as Control
	var geometry:={"x":r.position.x,"y":r.position.y,"w":r.size.x,"h":r.size.y,"board":str(board)}
	if not rec(board.grow(2).encloses(r) and r.get_center().x>board.position.x+board.size.x*.55 and r.get_center().y<board.position.y+board.size.y*.4,stage+" collection entrance in upper right, not between purchase and exit",geometry): return false
	if not rec(is_instance_valid(title) and title.is_visible_in_tree() and title.text.contains("卡册") and is_instance_valid(icon) and icon.is_visible_in_tree() and icon is TextureRect and (icon as TextureRect).texture!=null and (icon as TextureRect).texture.resource_path=="res://assets/garden_guard/m19r_album/closed_album.webp",stage+" readable title and illustrated album entrance",geometry):return false
	if not rec(is_instance_valid(progress) and progress.is_visible_in_tree() and progress.text.replace(" ","").contains("%d/75"%owned),stage+" progress reflects real distinct owned id/star",str(progress.text) if is_instance_valid(progress) else ""):return false
	await photo("entry-"+stage)
	return true

func press(opening, id: String) -> bool:
	var c := opening.find_child(id,true,false) as Control
	if not rec(is_instance_valid(c) and c.is_visible_in_tree(),"visible control "+id): return false
	await click(c)
	return true

func photo(id: String) -> void:
	if not capture: return
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var path := output.get_base_dir().path_join("pack-"+id+".png")
	if rec(image!=null and image.save_png(path)==OK,"capture "+id):
		shots.append({"id":id,"path":path,"size":[image.get_width(),image.get_height()]})

func swap_host() -> bool:
	host.free()
	await frames()
	return await boot()

func close_cabinet(opening) -> void:
	opening.close_opening()
	await frames(4)
	if app.modal_open: app.close_modal()
	await frames()

func run() -> void:
	if not await boot(): stop();return
	var profile: Dictionary = app.model.state.profile
	if not rec(int(profile.coins)==6000,"ordinary fresh starting wallet",profile.coins): stop();return
	if not await cabinet(): stop();return
	var o = app.card_opening
	if not await album_entry(o,"M19BrowseStandAlbum","stand",0):stop();return
	if not await press(o,"M19BrowseStandAlbum"): stop();return
	if not rec(is_instance_valid(o._dex_layer) and profile.coins==6000 and profile.get("card_pack_counter",0)==0,"card album from stand before purchase costs zero"): stop();return
	await photo("00-empty-stand-album")
	if not await press(o,"CardDexClose"): stop();return
	if not rec(o._dex_layer==null and o._stand_bar.visible,"stand restored, not receipt"):stop();return
	var before: Dictionary = profile.duplicate(true)
	var saved_flag: bool = app.save_failure
	app.save_failure=true
	var rejected: Dictionary=app.purchase_card_pack("normal")
	app.save_failure=saved_flag
	rec(rejected.has("error") and profile==before,"save failure before purchase does not charge, roll or collect")
	if not await press(o,"PackCard_deluxe"): stop();return
	rec(profile==before and o._payload==null,"insufficient opening coins for deluxe: no mutation")
	if not await buy_round("normal",true):stop();return
	profile=app.model.state.profile
	before=app.model.state.duplicate(true)
	var extra: int = maxi(0,22000-int(profile.coins))
	if extra>0:
		var added: Dictionary=app.model.Wallet.credit(profile,extra,"legacy","m19-isolated-test-liquidity")
		if not rec(added.ok and app.model.commit_economy(before),"isolated liquidity fixture for later packs",extra):stop();return
	style_funding="controlled 22000 balance in isolated slot"
	for style in ["premium","deluxe"]:
		o=app.card_opening
		if is_instance_valid(o):await close_cabinet(o)
		if not await cabinet():stop();return
		if style=="deluxe":
			# Only this last pack forces its existing pity threshold and a seed
			# with a genuine duplicate. Real purchase/snapshot, not dummy cards.
			profile=app.model.state.profile
			before=app.model.state.duplicate(true)
			profile.card_pity[style]=int(Book.PACKS[style].pity)-1
			var seed := find_duplicate_seed(profile,style)
			if not rec(seed>0,"mixed repeat fixture seed exists"):stop();return
			profile.card_pack_rng=seed
			if not rec(app.model.commit_economy(before),"isolated pity/seed fixture persisted"):stop();return
			style_funding="controlled liquidity, previous misses (pity-1) and duplicate seed"
		if not await buy_round(style,false):stop();return
	await check_page_fixture()
	stop()

func find_duplicate_seed(profile: Dictionary, style: String) -> int:
	for seed_value in range(1,257):
		var rng := {"rng":seed_value}
		var detail := Book.roll_pack_detail(style,int(profile.card_pity[style]),rng)
		var pool := Book.catalog()
		for star in detail.stars:
			var entry: Dictionary=pool.pop_at(Book.Random.random_index(rng,pool.size()))
			if Book.has_cell(profile.card_dex,entry.id,int(star)):return seed_value
	return 0

func buy_round(style: String, interrupt: bool) -> bool:
	var o=app.card_opening
	var p: Dictionary=app.model.state.profile
	var prior: Dictionary=p.duplicate(true)
	var price := Book.pack_price(style)
	if not await press(o,"PackCard_"+style):return false
	if not rec(o._payload!=null and p.has("card_pack_pending"),"paid "+style+" pack has durable pending record"):return false
	var pending: Dictionary=p.card_pack_pending.duplicate(true)
	var exact_marks := Marks.read(p)
	var first_count := 0
	var total := 0
	var best := 0
	for c in pending.cards:
		var first := not Book.has_cell(prior.card_dex,c.id,c.star)
		var amount := Book.card_payout(int(Book.PACKS[style].pay[int(c.star)-1]),first)
		if not rec(bool(c.first_copy)==first and int(c.coins)==amount and Book.has_cell(p.card_dex,c.id,c.star),"canonical cell and exact rebate",[style,c.id,c.star,first,amount]):return false
		if first and not rec({"id":c.id,"star":c.star} in exact_marks,"new precise id/star persisted with purchase",style):return false
		first_count+=int(first)
		total+=amount
		best=maxi(best,int(c.star))
	if not rec(pending.cards.size()==5 and best>=2 and int(p.coins)==int(prior.coins)-price,"five paid cards and exact price",style):return false
	if style=="deluxe":rec(best==5 and int(p.card_pity[style])==0 and first_count<5,"original pity and genuine duplicate")
	if interrupt:
		if not rec(first_count==5,"ordinary first pack: five new cells"):return false
		var locked: Dictionary=p.duplicate(true)
		app.mark_card_dex_seen()
		if not rec(p==locked and not p.card_dex_new.is_empty(),"opening a book cover never clears historical actor flags or precise unread stars"):return false
		var retry: Dictionary=app.purchase_card_pack(style)
		o._on_quick_replay()
		if not rec(retry.has("error") and locked==p,"extra clicks while pending cannot charge twice"):return false
		if not await swap_host():return false
		p=app.model.state.profile
		if not rec(p.card_pack_pending==pending and p.coins==locked.coins and p.card_dex==locked.card_dex and Marks.read(p)==exact_marks,"cold host restores identical already-paid pack and exact unread stars"):return false
		if not await cabinet():return false
		o=app.card_opening
	if not await phase(o,Opening.State.WAIT_TEAR):return false
	await photo(style+"-01-pack")
	if not await press(o,"PackAction"):return false
	if not await phase(o,Opening.State.WAIT_SELECTION):return false
	await photo(style+"-02-fan")
	if interrupt:
		# Rejected second-phase commit leaves the original receipt retryable.
		var persist: Callable=app.model.economy_persist
		app.model.economy_persist=func()->bool:return false
		var stalled: Dictionary=p.duplicate(true)
		o.skip_to_results()
		app.model.economy_persist=persist
		if not rec(p==stalled and not o._finished_ids.has(o._payload.pack_id) and not is_instance_valid(o._finish_bar),"return failure rolls back; no successful receipt shown"):return false
		if not await press(o,"PackAction"):return false
	else:
		if not await press(o,"PackAction"):return false
		await create_timer(.12).timeout
		o.skip_to_results()
	await frames(3)
	if not rec(o._finished_ids.has(o._payload.pack_id) and not p.has("card_pack_pending") and int(p.coins)==int(prior.coins)-price+total,"real committed return before success feedback",style):return false
	o.skip_to_results()
	await photo(style+"-03-receipt")
	var paid: Dictionary=p.duplicate(true)
	o.skip_to_results()
	o._finish_opening()
	if not rec(p==paid and is_instance_valid(o.find_child("M19CollectionSlip",true,false)),"presentation skip/repeat and paper slip cannot pay twice"):return false
	var old_actor_flags:Array=p.card_dex_new.duplicate()
	var exact_owned:=0
	for data in p.card_dex.values():exact_owned+=data.stars.size()
	if not await album_entry(o,"CardPackDex","receipt-"+style,exact_owned):return false
	if not await press(o,"CardPackDex"):return false
	if not rec(is_instance_valid(o._dex_book),"new book opened",style):return false
	for cell in Notes.cells(o._payload):
		if not rec(cell in o._dex_book.recent_cells,"precise paid id/star sent to book",[style,cell]):return false
	var lead:Resource
	for card in o._payload.cards:
		if str(card.card_id) in o._payload.meta.new_ids and (lead==null or card.star>lead.star): lead=card
	if lead!=null:
		var tile:=o._dex_book.find_child("M19Plate_%03d"%Notes.serial(lead),true,false) as Control
		if not rec(is_instance_valid(tile) and tile.is_visible_in_tree() and o._dex_book.spread==lead.star-1,"first album from receipt displays its highest-star new card",style):return false
	var drawn:Dictionary={}
	var cat:=Book.catalog()
	for tile in o._dex_book._slot_row.get_children():
		if not str(tile.name).begins_with("M19Plate_") or not tile.is_visible_in_tree():continue
		var ix:=int(str(tile.name).trim_prefix("M19Plate_"))-1
		var actor_id:=str(cat[ix%cat.size()].id)
		var star:=floori(float(ix)/cat.size())+1
		if Book.has_cell(p.card_dex,actor_id,star):drawn[actor_id]=true
	var accurate:=true
	for actor_id in old_actor_flags:
		if (actor_id in p.card_dex_new)==drawn.has(actor_id):accurate=false
	if not rec(accurate,"visible owned actors only clear corresponding historical identity flags",style):return false
	await photo(style+"-04-album")
	if not await press(o,"CardDexClose"):return false
	if not rec(o._finish_bar.visible and o._dex_book==null,"receipt restored, no implicit purchase"):return false
	transactions.append({"style":style,"funding":style_funding,"before":prior.coins,"price":price,"after_purchase":int(prior.coins)-price,"first":first_count,"repeat":5-first_count,"value":total,"balance_at_receipt":paid.coins,"highest":best,"id":pending.id})
	return true

func check_page_fixture() -> void:
	var o=app.card_opening
	await close_cabinet(o)
	var p: Dictionary=app.model.state.profile
	var pages := Book.dex_pages()
	var index := pages.size()-1
	var page: Array=pages[index]
	var old: Dictionary=app.model.state.duplicate(true)
	for cell in page:
		if not p.card_dex.has(cell.id):
			p.card_dex[cell.id]={"count":1,"best_star":cell.star,"stars":[cell.star]}
		else:
			var c: Dictionary=p.card_dex[cell.id]
			if cell.star not in c.stars:
				c.stars.append(cell.star)
				c.count+=1
				c.best_star=maxi(c.best_star,cell.star)
	if not rec(app.model.commit_economy(old),"isolated page completion fixture; no direct reward"):return
	var before: int=p.coins
	var expected := Book.page_reward()*int(page.front().star)
	var indices: Array[int]=[index,index]
	app.mark_card_dex_pages_viewed(indices)
	if not rec(index in p.card_dex_completed_seen and p.coins==before+expected,"completed page viewed, exactly one reward",expected):return
	app.mark_card_dex_pages_viewed(indices)
	var wallet: int=p.coins
	var dex: Dictionary=p.card_dex.duplicate(true)
	if not await swap_host():return
	p=app.model.state.profile
	app.mark_card_dex_pages_viewed(indices)
	rec(p.coins==wallet and p.card_dex==dex and index in p.card_dex_completed_seen,"cold reopen: previously paid page cannot pay again")
