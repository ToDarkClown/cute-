extends SceneTree
## Controlled inspection of the formal default campaign; never resolve any external profile.
const Registry=preload("res://scripts/garden_guard/s5_arcade_registry.gd")
const Cards=preload("res://scripts/garden_guard/s5_card_collection.gd")
const Source=preload("res://tests/m20_formal_source.gd")
var host
var app
var out:=""
var which:=""
var checks:Array=[]
var failures:Array=[]
var faults:Array=[]
var samples:Array=[]
var source:Dictionary={}
var captures:Array=[]
var profile_snapshot:Dictionary={}

func _initialize()->void:
	var args:=OS.get_cmdline_user_args()
	for v in args:
		if v.ends_with(".json"):out=v
		if v.begins_with("--case="):which=v.trim_prefix("--case=")
	if not "--test-user" in args or not out.is_absolute_path() or which not in ["wallet","cold","arcade","life"]:
		quit(2);return
	var parent:=""
	for key in ["APPDATA","LOCALAPPDATA","TEMP","TMP"]:
		var dir:=OS.get_environment(key).replace("\\","/").simplify_path()
		if not dir.is_absolute_path() or dir.get_file().to_upper()!=key or not dir.get_base_dir().get_file().begins_with("m20-experience-") or (not parent.is_empty() and parent!=dir.get_base_dir()):
			quit(2);return
		parent=dir.get_base_dir()
	if ProjectSettings.globalize_path("user://").replace("\\","/").simplify_path().trim_suffix("/").to_lower()!=OS.get_environment("APPDATA").replace("\\","/").path_join("GardenGuard").to_lower():quit(2);return
	run.call_deferred()

func check(ok:bool,label:String,data:Variant=null)->bool:
	checks.append({"ok":ok,"check":label,"details":data})
	if not ok:failures.append(label)
	return ok

func frames(n:=3)->void:
	for _i in n:await process_frame

func shot(w:Window,id:String)->void:
	if DisplayServer.get_name()=="headless":return
	await RenderingServer.frame_post_draw
	var im:=w.get_texture().get_image()
	var path:=out.get_base_dir().path_join(id+".png")
	if check(im!=null and not im.is_empty() and im.save_png(path)==OK,"actual native framebuffer "+id):captures.append({"name":id+".png","size":str(im.get_size())})

func finish()->void:
	var f:=FileAccess.open(out,FileAccess.WRITE)
	if f==null:quit(2);return
	f.store_string(JSON.stringify({"kind":which,"pid":OS.get_process_id(),"source":source,"checks":checks,"failures":failures,"known_product_failures":faults,"samples":samples,"frames":captures,"snapshot":profile_snapshot,"evidence_complete":failures.is_empty(),"product_pass":failures.is_empty() and faults.is_empty(),"scope":"Fresh isolated formal campaign. Wallet balances and completed card pages are explicitly controlled; Godot viewport input (not hardware nor human QA). No stakes, personal consent, or personal saves."},"  "));f.close()
	if is_instance_valid(host):host.free()
	quit(0 if failures.is_empty() else 1)

func run()->void:
	var scene:=str(ProjectSettings.get_setting("application/run/main_scene"))
	if not check(scene=="res://scenes/garden_guard/campaign.tscn" and current_scene==null,"resolve default formal project, not a preview override"):finish();return
	if not check(change_scene_to_file(scene)==OK,"instantiate project's actual main scene"):finish();return
	await scene_changed
	host=current_scene
	var end:=Time.get_ticks_msec()+20000
	while not host.blocked and Time.get_ticks_msec()<end:
		if host.opened and not host.loading and is_instance_valid(host.app):break
		await create_timer(.04).timeout
	if not check(host.opened and not host.blocked and not host.loading and is_instance_valid(host.app),"formal campaign finished boot"):finish();return
	app=host.app
	await frames()
	source=Source.inspect(host,app)
	if not check(source.get("ok",false),"M20 actual runtime provenance",source):finish();return
	if which=="cold":await cold()
	elif which=="wallet":await wallet()
	elif which=="arcade":await arcade()
	else:await life()
	finish()

func current_profile()->Dictionary:
	var p:Dictionary=app.model.state.profile
	return {"coins":p.coins,"paid_packs":p.get("card_pack_counter",0),"pending_pack":p.get("card_pack_pending",{}).duplicate(true),"claimed_pages":p.card_dex_completed_seen.duplicate(),"dex":p.card_dex.duplicate(true),"rewards":p.get("m14_rewards",{}).duplicate(true),"history":p.economy.recent.duplicate(true)}

func cold()->void:
	if not check(host.had_save,"copied only producer's two isolated banks into a fresh process"):return
	if app.modal_open:app.close_modal()
	var p:Dictionary=app.model.state.profile
	profile_snapshot=current_profile()
	var before:=current_profile()
	var pages:Array[int]=[0,1,0]
	app.mark_card_dex_pages_viewed(pages)
	check(current_profile()==before,"reopening both pages after cold boot never pays twice")
	await app.open_card_cabinet({},1,"arcade_hub")
	check(is_instance_valid(app.card_opening) and p.get("card_pack_pending",{}).is_empty(),"reopening cabinet does not fabricate an unfinished pack")
	check(current_profile()==before,"cold cabinet open itself does not credit or debit")
	var pending:int=app.model.m14_pending()
	var book:Dictionary=p.m14_rewards
	var ids:Array=book.queue.duplicate()
	var types:Array=[]
	for id:String in ids:types.append(book.awards[id].source)
	if not check(pending>0 and ids.size()==2 and "card_return" in types and "card_page" in types,"both classes of outstanding awards survived reboot",types):return
	if not drain(pending,"cold-first"):return
	for id:String in ids:
		check(book.awards[id].total==book.awards[id].credited and id not in book.queue,"cold automatic payment complete "+id)
	var net:int=p.coins
	var redo:Dictionary=app.model.claim_pending_rewards()
	check(redo.ok and redo.applied==0 and app.model.m14_pending()==0 and net==p.coins,"explicit second redemption cannot duplicate funds")
	samples.append({"cold_claimed":pending,"ids":ids,"actual_final":p.coins})

func drain(due:int,tag:String)->bool:
	var m=app.model;var p:Dictionary=m.state.profile
	var before:Dictionary=m.state.duplicate(true)
	var balance:int=p.coins
	var spend:=due+100
	var tx:Dictionary=m.Wallet.spend(p,spend,"legacy","m20-fixture/consume/"+tag)
	return check(tx.ok and int(tx.applied)==-spend and m.commit_economy(before) and int(p.coins)==balance-spend+due and m.m14_pending()==0,"controlled spend creates room; all pending automatically credited once: "+tag,{"prior":balance,"spend":spend,"due":due,"final":p.coins})


func set_balance(value:int,tag:String)->bool:
	var m=app.model;var p:Dictionary=m.state.profile
	var before:Dictionary=m.state.duplicate(true)
	var delta:=value-int(p.coins)
	if delta==0:return true
	var tx:Dictionary=m.Wallet.credit(p,delta,"legacy","m20-fixture/"+tag) if delta>0 else m.Wallet.spend(p,-delta,"legacy","m20-fixture/"+tag)
	return check(tx.ok and tx.applied==delta and m.commit_economy(before),"controlled fixture for wallet availability "+tag,value)

func wallet()->void:
	var m=app.model;var p:Dictionary=m.state.profile
	if not check(not host.had_save and int(p.coins)==6000,"starts from real fresh wallet"):return
	if app.modal_open:app.close_modal()
	await app.open_card_cabinet({},1,"arcade_hub")
	if not check(is_instance_valid(app.card_opening) and app.card_stage,"real card cabinet and callbacks active"):return
	var cap:int=m.Wallet.MAX_BALANCE
	for spare:int in [0,1]:
		if not set_balance(cap,"before-buy-"+str(spare)):return
		var saved:Dictionary=m.state.duplicate(true)
		p.card_pack_rng=245+spare
		if not check(m.commit_economy(saved),"save fixed RNG for reproducibility"):return
		var before_p:Dictionary=p.duplicate(true)
		var buy:Dictionary=app.purchase_card_pack("normal")
		if not check(buy.has("payload") and int(p.coins)==int(before_p.coins)-Cards.pack_price("normal"),"canonical purchase at full funds"):return
		var pack=buy.payload
		if not check(app.purchase_card_pack("normal").has("error"),"double buy blocked while pending"):return
		var due:=Cards.pending_total(p.card_pack_pending)
		if not set_balance(cap-spare,"space-before-return-"+str(spare)):return
		var old_get:Callable=m.economy_persist
		var state:Dictionary=p.duplicate(true)
		m.economy_persist=func()->bool:return false
		var refused:int=app.settle_card_pack(pack)
		m.economy_persist=old_get
		if not check(refused<0 and p==state,"failed commit restores entire pending pack and balance"):return
		var prior:int=p.coins
		var paid:int=app.settle_card_pack(pack)
		var remaining:bool=p.has("card_pack_pending")
		var again:int=app.settle_card_pack(pack)
		var record:Dictionary={"source":"card_return","space":spare,"pack_id":str(pack.pack_id),"due":due,"paid":paid,"after":p.coins,"pending_pack":remaining,"m14_rewards":p.get("m14_rewards",{}).duplicate(true),"second_result":again}
		samples.append(record)
		check(paid==int(p.coins)-prior and paid==spare and due>spare and again==-1,"signed ledger and actual amount match capacity, double settlement refused",record)
		var key:="wallet/card_return/"+str(pack.pack_id)
		var award:Dictionary=p.m14_rewards.awards.get(key,{})
		if not check(not remaining and key in p.m14_rewards.queue and int(award.get("total",-1))==due and int(award.get("credited",-1))==paid and m.m14_pending()==due-paid,"actual outstanding return preserved "+key):return
		if not drain(due-paid,"return-"+str(spare)):return
	var pages:=Cards.dex_pages()
	for spare:int in [0,1]:
		if not set_balance(cap-spare,"page-space-"+str(spare)):return
		var before:Dictionary=m.state.duplicate(true)
		var ix:=spare
		for cell in pages[ix]:
			if not p.card_dex.has(cell.id):p.card_dex[cell.id]={"count":0,"best_star":1,"stars":[]}
			var c:Dictionary=p.card_dex[cell.id]
			if cell.star not in c.stars:c.stars.append(cell.star);c.count+=1;c.best_star=maxi(c.best_star,cell.star)
		if not check(m.commit_economy(before) and Cards.page_complete(pages[ix],p.card_dex),"persist controlled genuinely complete collection page"):return
		var due:=Cards.page_reward()*int(pages[ix][0].star)
		var ledger_before:Dictionary=p.duplicate(true)
		var persist:Callable=m.economy_persist
		m.economy_persist=func()->bool:return false
		var indices:Array[int]=[ix,ix]
		app.mark_card_dex_pages_viewed(indices)
		m.economy_persist=persist
		if not check(p==ledger_before,"page credit and seen marker rolled back together on commit failure"):return
		app.mark_card_dex_pages_viewed(indices)
		var paid:=int(p.coins)-int(ledger_before.coins)
		var marked:bool=ix in p.card_dex_completed_seen
		var seen:Dictionary=p.duplicate(true)
		app.mark_card_dex_pages_viewed(indices)
		var record:Dictionary={"source":"card_page","space":spare,"index":ix,"due":due,"paid":paid,"after":p.coins,"marked_claimed":marked,"m14_rewards":p.get("m14_rewards",{}).duplicate(true)}
		samples.append(record)
		check(paid==spare and due>paid and marked and seen==p,"committed cap and marker/double-open behavior observed",record)
		var id:String=str(p.m14_rewards.queue.back()) if not p.m14_rewards.queue.is_empty() else ""
		var award:Dictionary=p.m14_rewards.awards.get(id,{})
		if not check(not id.is_empty() and int(award.get("total",-1))==due and int(award.get("credited",-1))==paid and m.m14_pending()==due-paid,"actual outstanding page reward preserved "+id):return
		if not drain(due-paid,"page-"+str(spare)):return
	# Stage a separate pack and distinct unclaimed page at cap, then cold-copy only this synthetic profile.
	if not set_balance(cap,"final-buy"):return
	var last:Dictionary=app.purchase_card_pack("normal")
	if not check(last.has("payload") and set_balance(cap,"final-return"),"cold source stages real paid pack"):return
	if not check(app.settle_card_pack(last.payload)==0 and m.m14_pending()>0,"cold source stages pending pack receivable"):return
	var cp:Dictionary=m.state.duplicate(true)
	for cell in pages[2]:
		if not p.card_dex.has(cell.id):p.card_dex[cell.id]={"count":0,"best_star":1,"stars":[]}
		var row:Dictionary=p.card_dex[cell.id]
		if cell.star not in row.stars:row.stars.append(cell.star);row.count+=1;row.best_star=maxi(row.best_star,cell.star)
	if not check(m.commit_economy(cp) and Cards.page_complete(pages[2],p.card_dex),"cold source stages separate completed page"):return
	var cold_page:Array[int]=[2,2]
	app.mark_card_dex_pages_viewed(cold_page)
	if not check(p.m14_rewards.queue.size()==2,"both independent pending awards survive producer checkpoint"):return
	if not check(host.save_checkpoint(),"final isolated banks persisted"):return
	profile_snapshot=current_profile()

func click(c:Control)->bool:
	if not is_instance_valid(c) or not c.is_visible_in_tree():return false
	var parent:Node=c.get_parent()
	while parent!=null:
		if parent is ScrollContainer:parent.ensure_control_visible(c)
		parent=parent.get_parent()
	await frames(3)
	var vp:=c.get_viewport();var pt:=c.get_global_transform_with_canvas()*Vector2(c.size*.5)
	var motion:=InputEventMouseMotion.new();motion.position=pt;motion.global_position=pt;vp.push_input(motion,true)
	await frames(3)
	var signals:Array=[]
	var button_click:bool=c is BaseButton
	if c is BaseButton:c.pressed.connect(func():signals.append(true),CONNECT_ONE_SHOT)
	var hovered:=vp.gui_get_hovered_control()
	var diag:={"button":str(c.get_path()),"target":str(pt),"viewport":str(vp.get_visible_rect()),"hover":str(hovered.get_path()) if hovered else "none"}
	for state_:bool in [true,false]:
		var e:=InputEventMouseButton.new();e.position=pt;e.global_position=pt;e.button_index=MOUSE_BUTTON_LEFT;e.pressed=state_;vp.push_input(e,true);await process_frame
	await frames(4)
	if button_click and signals.size()!=1:
		samples.append({"unpressed":diag});return false
	return true

func arcade()->void:
	if DisplayServer.get_name()=="headless":check(false,"needs actual Windows render to test mode windows");return
	if not check(not host.had_save and host.current=="G001","brand new current G001"):return
	if app.modal_open:app.close_modal()
	var p:Dictionary=app.model.state.profile;var wallet_start:int=p.coins
	var entrance:=app.main_view.find_child("ArcadeMenuButton",true,false) as Button
	if not check(await click(entrance) and app.arcade_hub_open,"current campaign -> arcade hub via viewport input"):return
	var initial_id:String=str(app.model.state.battle.id)
	var ids:Array=[]
	for game in Registry.entries():
		var id:=str(game.id);var hub=app.arcade_hub
		if not check(hub.stalls.has(id),"stall registered "+id):return
		var tile:Control=hub.stalls[id]
		var btn:=tile.get("action") as Button
		hub.scroll.ensure_control_visible(tile);await frames(4)
		if not check(await click(btn),"clicked visible stall "+id):return
		var until:=Time.get_ticks_msec()+8000
		while Time.get_ticks_msec()<until:
			if id=="play_pack" and app.card_stage and is_instance_valid(app.card_opening):break
			if id!="play_pack" and app.companion_window.visible and str(app.model.state.camp.activity.get("kind",""))==id:break
			await create_timer(.04).timeout
		var w:=root if id=="play_pack" else app.companion_window as Window
		if not check((app.card_stage and is_instance_valid(app.card_opening)) if id=="play_pack" else (w.visible and app.model.state.camp.activity.get("kind","")==id),"actual running mode "+id):return
		await frames(6)
		var usable:=DisplayServer.screen_get_usable_rect(w.current_screen)
		var client:=Rect2i(w.position,w.size)
		check(usable.grow(2).encloses(client),"native client fits current display "+id,{"rect":str(client),"usable":str(usable)})
		if id in ["play_pack","play_bubble","play_pinball","play_slots"]:await shot(w,id)
		var view=app.modal if id=="play_pack" else app.desktop_view
		var toolbar:=view.find_child("ArcadeToolbar",true,false) as Control
		if not check(is_instance_valid(toolbar) and toolbar.is_visible_in_tree(),"visible toolbar "+id):return
		var ex:Button=app.card_opening.get_node_or_null("CardPackExit") if id=="play_pack" else toolbar.get_node_or_null("Exit")
		if not check(await click(ex),"clicked exit control "+id):return
		await frames(9)
		if not check(app.arcade_hub_open and app.arcade_hub.is_visible_in_tree() and not app.card_stage,"returned to same live arcade hub "+id):return
		if not check(p.coins==wallet_start and initial_id==str(app.model.state.battle.id),"no unintended spend, reward or mission change "+id):return
		check(root.gui_get_focus_owner()==btn,"keyboard focus restored to the actual stall rather than Back: "+id)
		ids.append(id)
	samples.append({"stalls":ids,"balance_before":wallet_start,"balance_after":p.coins})
	check(ids.size()==9,"all nine registered games, without making a wager or claiming full playthroughs")
	if not check(await click(app.arcade_hub.back) and not app.arcade_hub_open,"hub return restores formal view"):return
func life()->void:
	if DisplayServer.get_name()=="headless":check(false,"requires native display");return
	if app.modal_open:app.close_modal()
	var p:Dictionary=app.model.state.profile
	var wallet_start:int=p.coins;var initial_id:String=str(app.model.state.battle.id)
	for pair in [["GardenModeButton","garden"],["PetModeButton","pet"],["TypingModeButton","typing"]]:
		var id:String=pair[1];var btn:=app.main_view.find_child(pair[0],true,false) as Button
		if not check(await click(btn),"open "+id+" via player's navigation"):return
		await frames(10)
		if not check(str(app.model.state.mode)==id and app.current_window().visible,"actual physical "+id+" window"):return
		var w:=app.current_window() as Window
		var usable:=DisplayServer.screen_get_usable_rect(w.current_screen)
		check(usable.grow(2).encloses(Rect2i(w.position,w.size)),"native window fits current monitor "+id,{"client":str(Rect2i(w.position,w.size)),"usable":str(usable)})
		await shot(w,"life-"+id);app.tray_action("main");await frames(10)
		if not check(str(app.model.state.mode)=="main" and app.main_view.is_visible_in_tree() and str(app.model.state.battle.id)==initial_id and p.coins==wallet_start,"tray's public return action restored mission, wallet and UI "+id):return

