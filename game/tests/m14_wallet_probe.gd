extends SceneTree
## Both forced terminal phase and seeded boundary balances below are declared QA
## controls. All earning/spending/claim/persistence code under test is production.
const Factory=preload("res://scripts/garden_guard/m14/factory.gd")
const Save=preload("res://scripts/garden_guard/m14/save_store.gd")
const Wallet=preload("res://scripts/garden_guard/economy/wallet.gd")
const Book=preload("res://scripts/garden_guard/m14/reward_book.gd")
class NoPublish extends "res://scripts/garden_guard/m14/save_io.gd":
	func publish_verified(_temp:String,_dest:String)->Error:return ERR_FILE_CANT_WRITE
var rows:Dictionary={}
var checks:Array=[]
var failures:Array=[]
var disk=Save.new()
var current_gid:=""
var current_case:=""

func check(ok:bool,name:String,details:Variant=null)->bool:
	var entry:Dictionary={"case":current_case,"name":name,"ok":ok}
	if details!=null:entry.details=details
	checks.append(entry)
	if not ok:failures.append(entry)
	return ok

func seed(m,gid:String)->bool:
	# QA access only: mark previous missions cleared, WITHOUT rewards or purchased ranks.
	for g in m.campaign.predecessors(gid):
		if not g in m.state.profile.cleared:m.state.profile.cleared.append(g)
		m.unlock_clear(g)
	return true

func bind_model(gid:String,payload:Dictionary={}):
	var model=Factory.build(gid,seed if payload.is_empty() else func(m,_id):return disk.apply_persistent(m,payload))
	if model:
		var ref:WeakRef=weakref(model)
		model.economy_persist=func():
			var target=ref.get_ref()
			return target!=null and disk.commit_model(target,gid)
	else:check(false,"candidate factory loaded "+gid,Factory.last_error)
	return model

func open_case(name:String)->bool:
	current_case=name
	var opened:Dictionary=disk.open_slot(name)
	return check(opened.ok and not opened.exists,"new isolated disk slot",opened.error)

func fresh(name:String,gid:String):
	if not open_case(name):return null
	current_gid=gid
	return bind_model(gid)

func broken(m)->String:
	for key:String in m.points:
		if m.left.has(key) and int(m.left[key])>0:
			m.left[key]=0
			return key
	return ""

func reopen_model(gid:String):
	var slot:String=disk.slot_id
	disk.close_slot()
	var state:Dictionary=disk.open_slot(slot)
	if not check(state.ok and state.exists,"disk reopen",state.error):return null
	return bind_model(gid,state.payload)

func run_cap(name:String,balance:int)->void:
	var m=fresh(name,"G143")
	if m==null:return
	m.state.profile.coins=balance
	var key:=broken(m)
	if not check(not key.is_empty(),"real map treasure"):return
	m.state.battle.phase="victory"
	var price:int=m.treasure_coin(key)
	check(m.m1_box_feet(key).size()==4,"G143 real 2x2 cache, single award",m.m1_box_feet(key))
	var revision:int=disk.revision
	var ok:bool=m.settle()
	if not check(ok,"victory committed",m.last_error):return
	var b:Dictionary=m.state.battle
	var receipt:Dictionary=b.m14_reward_receipt
	var real:int=m.state.profile.coins-balance
	check(real==int(receipt.applied) and int(b.m67_treasure_paid)==int(receipt.treasure_applied),"display equals actual credit")
	check(int(receipt.quoted)==real+int(receipt.pending) and price==receipt.treasure_quoted,"conservation and frozen cache price",[key,price])
	check(disk.revision==revision+1,"one durable transaction for wallet + progress + box")
	check("G143" in m.state.profile.cleared,"clear retained at cap")
	var tag:="G143/"+key
	check((m.claimed.has(tag))==(int(receipt.treasure_applied)==price),"no false fully-claimed flag")
	check(not m.settle() and m.state.profile.coins==balance+real,"double settle rejected")
	check(Book.valid(m.state.profile),"issuer ledger passes validation")
	rows[name]=receipt.duplicate(true)
	if int(receipt.pending)>0:
		var expected:int=receipt.pending
		m=reopen_model("G143")
		if m==null:return
		check(m.m14_pending()==expected,"pending survived genuine close/reopen")
		check(m.claim_pending_rewards().applied==0,"full wallet manual retry does not consume entitlement")
		var before:Dictionary=m.state.duplicate(true)
		var freed:=mini(19,expected)
		var debit:=Wallet.spend(m.state.profile,freed,"legacy","qa/room/1")
		check(debit.ok and m.commit_economy(before) and m.m14_pending()==expected-freed,"partial redemption equals new capacity")
		before=m.state.duplicate(true)
		debit=Wallet.spend(m.state.profile,expected-freed,"legacy","qa/room/2")
		check(debit.ok and m.commit_economy(before) and m.m14_pending()==0,"all remaining rewards redeemed once")
		check(m.state.profile.coins==Wallet.MAX_BALANCE and m.m67_treasure_book.G143.has(tag),"paid cache is now claimed")
		m=reopen_model("G143")
		if m==null:return
		check(m.m14_pending()==0 and m.claim_pending_rewards().applied==0,"no second credit after reopen")
		var cash:int=m.state.profile.coins
		m.left[key]=0
		m.state.battle.phase="victory"
		check(m.settle() and int(m.state.battle.m14_reward_receipt.treasure_quoted)==0,"legitimate replay only, cannot farm cache")
		check(int(m.state.profile.coins)==cash,"replay cannot overfill wallet")
	disk.close_slot()

func fault_and_history()->void:
	var m=fresh("recovery","G143")
	if m==null:return
	var key:=broken(m)
	m.state.profile.coins=5000
	m.state.battle.phase="defeat"
	var pre:int=m.state.profile.coins
	check(not m.settle() and m.state.profile.coins==pre and not m.claimed.has("G143/"+key) and m.m14_pending()==0,"defeat cannot post broken cache")
	m.state.battle.phase="victory"
	check(disk.commit_model(m,"G143"),"persist preceding state")
	var old:Dictionary=disk.snapshot(m,"G143")
	var io=disk.io
	disk.io=NoPublish.new()
	check(not m.settle(),"publish fault rejects entire win")
	check(disk.snapshot(m,"G143")==old and not m.claimed.has("G143/"+key),"wallet, progress, achievements and box rolled back together")
	disk.io=io
	check(m.settle(),"retry after failed write credits once")
	var stable:String="qa/old/no-channel"
	var before:Dictionary=m.state.duplicate(true)
	check(Wallet.credit(m.state.profile,3,"legacy",stable).ok and m.commit_economy(before),"first original transaction accepted")
	for segment in 2:
		before=m.state.duplicate(true)
		for i in 132:
			Wallet.credit(m.state.profile,0,"legacy","qa/filler/%d/%d"%[segment,i])
		check(m.commit_economy(before),"132 genuine wallet rows, batch %d"%segment)
	m=reopen_model("G143")
	if m==null:return
	check(m.state.profile.economy.recent.size()==256,"original short wallet ledger rotated")
	before=m.state.duplicate(true)
	var balance_before:int=m.state.profile.coins
	var dup:=Wallet.credit(m.state.profile,3,"legacy",stable)
	check(dup.ok and not m.commit_economy(before) and m.state.profile.coins==balance_before and m.state==before,"durable duplicate rejected beyond 256 with memory rollback")
	disk.close_slot()

func cross_modes()->void:
	var m=fresh("crossmode","G143")
	if m==null:return
	var before_talent:float=m.guardian_stats({"id":-1,"actor":"bigmouth","pad":-999}).radius
	var initial:int=m.growth_offer("roots").price-1
	m.state.profile.coins=initial
	var key:=broken(m)
	m.state.battle.phase="victory"
	if not check(m.settle(),"campaign income posted"):return
	var opening:int=m.state.profile.coins
	var offer:Dictionary=m.growth_offer("roots")
	var price:int=offer.get("price",0)
	check(price>initial and opening>=price and m.buy_tree_talent("roots"),"victory makes unaffordable talent affordable",offer)
	var after:int=m.state.profile.coins
	check(after==opening-price,"talent paid from campaign wallet")
	m=reopen_model("G144")
	if m==null:return
	var stats:Dictionary=m.guardian_stats({"id":-1,"actor":"bigmouth","pad":-999})
	check(float(stats.radius)>before_talent and int(m.state.profile.growth_ranks.get("roots",0))==1,"purchased talent applied to next battle snapshot",stats)
	m.state.battle.phase="victory"
	if not check(m.settle(),"next campaign income available to shop"):return
	# Use current catalog, never lower a price for a QA purchase.
	var choices:Array=[]
	for id:String in m.cosmetic_shop.by_id:
		var row:Dictionary=m.cosmetic_shop.by_id[id]
		if row.has("price") and not row.has("token") and not row.has("exchange") and row.get("slot","")=="head" and row.targets.has("bigmouth") and id not in m.state.profile.cosmetics.owned:
			choices.append(row)
	choices.sort_custom(func(a,b):return int(a.price)<int(b.price))
	var got:=""
	for item:Dictionary in choices:
		if item.price>m.state.profile.coins:continue
		var outfit:Dictionary=m.cosmetic_shop.outfit(m.state.profile,"bigmouth").duplicate(true)
		outfit[item.slot]=item.id
		var old:int=m.state.profile.coins
		if m.buy_and_equip_cosmetic(item.id,"bigmouth",outfit)!="":continue
		got=item.id
		check(m.state.profile.coins==old-int(item.price) and m.cosmetic_shop.outfit(m.state.profile,"bigmouth").get(item.slot)==item.id,"shop purchase + equip committed together")
		break
	check(not got.is_empty(),"one affordable canonical hat equipped",got)
	# Controlled arcade score/time; then call the actual companion activity settlement.
	var cp=m.camp_goals
	var old_money:int=m.state.profile.coins
	var ok:bool=cp.start_activity("play_pea")
	if check(ok,"enter actual arcade activity"):
		var act:Dictionary=m.state.camp.activity
		act.score=120
		act.economy_credit=120
		act.economy_ms=8000
		cp.finish_activity()
		var earned:int=m.state.profile.coins-old_money
		check(earned>0,"game result reached campaign wallet",earned)
		cp.finish_activity()
		check(m.state.profile.coins==old_money+earned,"reopened result does not pay twice")
	# First real production bed. Only maturity time is accelerated by the fixture.
	if not m.state.camp.crop:cp.farm("daikon")
	if m.state.camp.crop:
		m.state.camp.remaining=0.0
		old_money=m.state.profile.coins
		var msg:String=cp.farm("daikon")
		check(m.state.profile.coins>old_money,"garden harvest enters same wallet",msg)
	var owned=m.state.profile.cosmetics.owned.duplicate(true)
	var camp=m.state.camp.duplicate(true)
	var final_balance:int=m.state.profile.coins
	m=reopen_model("G143")
	if m!=null:
		check(final_balance==m.state.profile.coins and m.state.profile.cosmetics.owned==owned and m.state.camp==camp,"balance, cosmetic and garden/pet state survived close and reopen")
		if not got.is_empty():check(m.cosmetic_shop.outfit(m.state.profile,"bigmouth").get("head")==got,"equipped item survives across views")
	rows.cross={"initial":initial,"after_victory":opening,"talent_price":price,"after_talent":after,"hat":got,"box":key,"after_garden_arcade":final_balance}
	disk.close_slot()

func special()->void:
	var m=fresh("outpost","G041")
	if m==null:return
	if check(m.state.battle.has("outpost"),"actual outpost bound"):
		var old:int=m.state.profile.coins
		m.state.battle.phase="victory"
		if check(m.settle(),"protected outpost victory"):
			var r:Dictionary=m.state.battle.m14_reward_receipt
			check(r.parts.get("outpost",{}).get("applied",-1)==1000 and r.applied==m.state.profile.coins-old,"outpost 1000, included exactly once",r)
			m=reopen_model("G041")
			if m!=null:
				m.state.battle.phase="victory"
				check(m.settle() and not m.state.battle.m14_reward_receipt.parts.has("outpost"),"replay does not pay second outpost")
	disk.close_slot()

func capped_outpost()->void:
	var m=fresh("outpost-full","G041")
	if m==null:return
	m.state.profile.coins=Wallet.MAX_BALANCE
	m.state.battle.phase="victory"
	if check(m.settle(),"protected outpost at cap keeps clear"):
		var status:Dictionary=m.outpost_reward_status()
		check(not status.claimed and status.pending==1000 and status.award_now==0,"unpaid outpost entitlement reserved, not claimed")
		var owed:int=m.m14_pending()
		m=reopen_model("G041")
		if m!=null:
			var before:Dictionary=m.state.duplicate(true)
			var debit:=Wallet.spend(m.state.profile,owed,"legacy","qa/outpost-room")
			check(debit.ok and m.commit_economy(before) and m.outpost_reward_status().claimed and m.m14_pending()==0,"protected outpost recovered at true amount")
	disk.close_slot()

func _initialize()->void:
	if DisplayServer.get_name()!="headless" or "--test-user" not in OS.get_cmdline_user_args():
		quit(2);return
	disk.player_profile="--m15-formal-qa" in OS.get_cmdline_user_args()
	Engine.set_meta("garden_guard_m14_campaign",true)
	call_deferred("run")

func run()->void:
	run_cap("normal",10000)
	run_cap("one-free",Wallet.MAX_BALANCE-1)
	run_cap("at-cap",Wallet.MAX_BALANCE)
	run_cap("exact",Wallet.MAX_BALANCE-4748)
	run_cap("partial-box",Wallet.MAX_BALANCE-4351)
	fault_and_history()
	cross_modes()
	special()
	capped_outpost()
	var folder:=OS.get_environment("GG_M14_EVIDENCE")
	if folder.is_empty():quit(2);return
	var file:=FileAccess.open(folder.path_join("wallet.json"),FileAccess.WRITE)
	if not file:quit(3);return
	file.store_string(JSON.stringify({"case_type":"real Godot business APIs / controlled battle terminal and boundary balances; not player or independent QA","rows":rows,"checks":checks,"failures":failures}, "  "))
	file.close()
	print("M14_WALLET checks=%d failed=%d"%[checks.size(),failures.size()])
	for f in failures:print("FAIL ",f)
	quit(0 if failures.is_empty() else 1)
