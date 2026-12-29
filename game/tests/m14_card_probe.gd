extends SceneTree
## Headless native candidate UI integration, not wall-clock or manual visual QA.
const Entry=preload("res://scenes/garden_guard/m14_candidate.tscn")
const Cards=preload("res://scripts/garden_guard/s5_card_collection.gd")
const Wallet=preload("res://scripts/garden_guard/economy/wallet.gd")
var rows:Array=[]
var failures:Array=[]
var first_copies:=0
var duplicate_cards:=0

func record(ok:bool,label:String,detail:Variant=null):
	var r={"ok":ok,"label":label,"details":detail}
	rows.append(r)
	if not ok:failures.append(r)
	return ok

func _initialize():
	if DisplayServer.get_name()!="headless" or "--test-user" not in OS.get_cmdline_user_args():quit(2);return
	call_deferred("run")

func boot():
	var scene:PackedScene=Entry
	if "--m15-formal-qa" in OS.get_cmdline_user_args():
		scene=load(str(ProjectSettings.get_setting("application/run/main_scene"))) as PackedScene
		if scene==null or scene.resource_path!="res://scenes/garden_guard/campaign.tscn":
			record(false,"formal entry must be current canonical campaign scene")
			return null
	var host=scene.instantiate()
	root.add_child(host)
	for i in 180:
		await process_frame
		if host.blocked:break
		if host.opened and not host.loading and is_instance_valid(host.app) and host.store.revision>0:
			if "--m15-formal-qa" in OS.get_cmdline_user_args() and not record(host.store.player_profile,"card cabinet uses formal bank"):
				host.free();return null
			return host
	record(false,"actual candidate ready",host.last_error)
	host.free()
	return null

func cabinet(app):
	await app.open_card_cabinet({},1,"arcade_hub")
	return record(app.card_stage,"native arcade cabinet opened")

func run():
	var host=await boot()
	if not is_instance_valid(host):finish();return
	var app=host.app
	var m=app.model
	var b:Dictionary=m.state.battle
	b.phase="victory"
	if not record(m.settle(),"campaign victory credited in actual app",m.last_error):finish();return
	var income:int=m.state.profile.coins
	if not await cabinet(app):finish();return
	for i in 12:
		var p:Dictionary=m.state.profile
		var start_money:int=p.coins
		var old:Dictionary=p.card_dex.duplicate(true)
		if start_money<Cards.pack_price("normal"):break
		var purchase:Dictionary=app.purchase_card_pack("normal")
		if not record(purchase.has("payload"),"native pack %d bought"%i,purchase.get("error","")):break
		var pending:Dictionary=p.card_pack_pending.duplicate(true)
		if not record(p.coins==start_money-Cards.pack_price("normal") and app.purchase_card_pack("normal").has("error"),"single paid pack while pending"):break
		for card:Dictionary in pending.cards:
			var first:=not Cards.has_cell(old,card.id,card.star)
			var base:int=Cards.PACKS.normal.pay[int(card.star)-1]
			record(card.coins==Cards.card_payout(base,first) and Cards.has_cell(p.card_dex,card.id,card.star),"canonical payout and collection",[card.id,card.star,first,card.coins])
			if first:first_copies+=1
			else:duplicate_cards+=1
		var payload=purchase.payload
		if i==0:
			var price_paid:int=p.coins
			record(host.save_checkpoint(),"actual save before opening pack")
			host.free()
			await process_frame
			host=await boot()
			if not is_instance_valid(host):break
			app=host.app;m=app.model;p=m.state.profile
			record(p.coins==price_paid and p.get("card_pack_pending",{})==pending,"new candidate scene loaded pending pack + identical wallet")
			if not await cabinet(app):break
			payload=Cards.restore_pending(pending,app.art)
		var expected:=Cards.pending_total(pending)
		var old_balance:int=p.coins
		var applied:int=app.settle_card_pack(payload)
		record(applied==expected and p.coins==old_balance+expected and not p.has("card_pack_pending"),"actual cabinet return in campaign wallet",applied)
		record(app.settle_card_pack(payload)==-1,"already returned pack cannot pay twice")
		if duplicate_cards>0:break
	record(duplicate_cards>0 and first_copies>0,"both old and new collection cells observed",{"first":first_copies,"duplicates":duplicate_cards})
	if is_instance_valid(host):
		var end_balance:int=host.app.model.state.profile.coins
		var dex:Dictionary=host.app.model.state.profile.card_dex.duplicate(true)
		host.free();await process_frame
		host=await boot()
		if is_instance_valid(host):
			record(host.app.model.state.profile.coins==end_balance and host.app.model.state.profile.card_dex==dex,"return to main and re-open preserves actual balance & collection",{"before_packs":income,"current":end_balance})
			host.free()
	finish()

func finish():
	var folder:=OS.get_environment("GG_M14_EVIDENCE")
	if folder.is_empty():quit(2);return
	var out:=FileAccess.open(folder.path_join("card.json"),FileAccess.WRITE)
	if not out:quit(2);return
	out.store_string(JSON.stringify({"scope":"native app + cabinet GDScript in headless Godot, forced campaign victory only; not visual evaluation","checks":rows,"failures":failures}, "  "))
	out.close()
	for row in failures:print("FAIL ",row)
	print("M14_CARD ",rows.size()," / failures ",failures.size())
	quit(0 if failures.is_empty() else 1)
