extends "res://scripts/garden_guard/m14/performance_geometry.gd"
## Candidate-only adapter. Progress, camp, achievements and all mode assets remain
## the real model objects. No wallet is copied out to an alternative economy.
const RewardBook = preload("res://scripts/garden_guard/m14/reward_book.gd")
var _m14_victory:=false
var _m14_saving:=false

func settle_trial()->void:
	# Legacy prototype could reserve all boxes on tick, before the wallet write.
	# M14 calculates the same rewards, same IDs, *inside* the S5 commit boundary.
	pass

func settle()->bool:
	if _m14_victory:return false
	var previous:=paid
	paid=0 # parent session's legacy second credit must never be entered
	_m14_victory=true
	var ok:=super.settle()
	_m14_victory=false
	paid=int(state.battle.get("m67_treasure_paid",0)) if ok else previous
	return ok

func m14_pending()->int:
	return RewardBook.outstanding(state.profile)

func claim_pending_rewards()->Dictionary:
	var initial:=m14_pending()
	if initial==0 or int(state.profile.coins)>=Wallet.MAX_BALANCE:
		return {"ok":true,"applied":0,"remaining":initial}
	var before:=state.duplicate(true)
	var ok:=commit_economy(before)
	return {"ok":ok,"applied":initial-m14_pending(),"remaining":m14_pending()}

func _reject_commit(before:Dictionary,reason:String)->bool:
	rollback_economy(before)
	last_error=reason
	return false

func _m14_register_rows(before:Dictionary,book:Dictionary)->bool:
	var p:Dictionary=state.profile
	for row:Dictionary in RewardBook.appended(before.profile,p):
		if row.has("error"):return false
		var id:=RewardBook.transaction_key(row)
		if book.seen.has(id):return false
		book.seen[id]=true
		if _m14_victory and row.source=="campaign" and row.tx_id==state.battle.id:continue
		# Preserve payouts from other actual sources too (garden, arcade, cards…).
		var requested:=int(row.requested)
		if requested>int(row.applied) and not RewardBook.add(book,"wallet/"+id,requested,int(row.applied),row.source,"other"):
			return false
	return true

func _outpost_settlement_award(battle:Dictionary,profile:Dictionary)->int:
	if profile.get("m14_rewards",{}).get("awards",{}).has("outpost/"+str(battle.level)):return 0
	return super._outpost_settlement_award(battle,profile)

func outpost_reward_status()->Dictionary:
	var info:=super.outpost_reward_status()
	if not info.get("has_outpost",false):return info
	var award:Dictionary=state.profile.get("m14_rewards",{}).get("awards",{}).get("outpost/"+str(state.battle.level),{})
	if not award.is_empty():
		info.claimed=int(award.total)==int(award.credited)
		info.settled_award=int(award.credited)
		info.pending=int(award.total)-int(award.credited)
	return info

func _m14_register_win(book:Dictionary)->Dictionary:
	var b:Dictionary=state.battle
	var q:Dictionary=b.economy_quote
	var rest:=int(b.coins_earned)
	var parts:Dictionary={}
	var ids:Array[String]=[]
	for kind:String in ["base","chapter","replay","outpost"]:
		var total:=int(q.get(kind,0))
		if total<=0:continue
		var applied:=mini(total,rest)
		rest-=applied
		var id:="win/%s/%s"%[b.id,kind]
		if kind=="outpost":id="outpost/"+str(b.level)
		var extra:Dictionary={}
		if kind=="outpost":
			extra["native_key"]=S5Combat.Outpost.claim_key(b)
			if applied<total:state.profile.erase(extra.native_key)
		if not RewardBook.add(book,id,total,applied,"campaign",kind,extra):return {}
		parts[kind]={"quoted":total,"applied":applied,"pending":total-applied}
		ids.append(id)
	if rest!=0:return {}
	if hunt_active():
		# Authoritative scene object IDs, not occupied cells. A 2x2 cache pays exactly once.
		for key:String in points:
			var tag:=str(mission)+"/"+key
			var id:="treasure/"+tag
			if int(left.get(key,1))!=0 or claimed.has(tag) or book.awards.has(id):continue
			var value:=treasure_coin(key)
			if not RewardBook.add(book,id,value,0,"campaign","treasure",{"gid":str(mission),"cache":key}):return {}
			ids.append(id)
	return {"ids":ids,"parts":parts}

func _m14_receipt(book:Dictionary,items:Dictionary)->Dictionary:
	var total:=0
	var actual:=0
	var treasure:=0
	var treasure_quote:=0
	for id:String in items.ids:
		var a:Dictionary=book.awards[id]
		total+=int(a.total)
		actual+=int(a.credited)
		if a.kind=="treasure":
			treasure+=int(a.credited)
			treasure_quote+=int(a.total)
		else:
			items.parts[a.kind]={"quoted":int(a.total),"applied":int(a.credited),"pending":int(a.total)-int(a.credited)}
	return {"quoted":total,"applied":actual,"pending":total-actual,"treasure_applied":treasure,
		"treasure_quoted":treasure_quote,"parts":items.parts,"awards":items.ids,"all_pending":m14_pending()}

func _mark_paid_boxes(book:Dictionary,completed:Array)->Array:
	var changes:Array=[]
	for id:String in completed:
		var a:Dictionary=book.awards[id]
		if a.kind=="outpost" and a.has("native_key"):
			state.profile[str(a.native_key)]=true
		if a.kind!="treasure":continue
		var gid:String=a.gid
		var made:=not m67_treasure_book.has(gid)
		var ledger:Dictionary=m67_treasure_book.get_or_add(gid,{})
		var key:=gid+"/"+str(a.cache)
		changes.append({"ledger":ledger,"key":key,"new":made,"gid":gid,"old":ledger.get(key)})
		ledger[key]=int(a.total)
		if gid==str(mission) and not is_same(ledger,claimed):
			changes.append({"ledger":claimed,"key":key,"new":false,"gid":gid,"old":claimed.get(key)})
			claimed[key]=int(a.total)
	return changes

func commit_economy(before:Dictionary)->bool:
	if _m14_saving:return _reject_commit(before,"上笔交易尚未完成")
	if not economy_persist.is_valid():return _reject_commit(before,"尚未连接存档，交易已撤销")
	var p:Dictionary=state.profile
	var book:=RewardBook.ensure(p)
	if not _m14_register_rows(before,book):return _reject_commit(before,"交易记录重复或不完整，未扣费")
	var items:Dictionary={}
	var b:Dictionary=state.battle
	var settling:bool=_m14_victory and b.get("phase","")=="victory" and b.has("coins_earned") and b.id in p.settled and b.id not in before.profile.settled
	if settling:
		items=_m14_register_win(book)
		if items.is_empty():return _reject_commit(before,"胜利奖励冲突，交易已撤销")
	var redemption:=RewardBook.redeem(p)
	if not redemption.ok:return _reject_commit(before,"待领交易冲突，交易已撤销")
	var changes:=_mark_paid_boxes(book,redemption.completed)
	if settling:
		b.m14_reward_receipt=_m14_receipt(book,items)
		b.m67_treasure_paid=int(b.m14_reward_receipt.treasure_applied)
	_m14_saving=true
	var ok:=super.commit_economy(before)
	_m14_saving=false
	if not ok:
		# S5 rolled profile, battle, camp and all receipts back in place. The old
		# per-map treasure journal lives outside state and also needs to roll back.
		changes.reverse()
		for change:Dictionary in changes:
			if change.old==null:change.ledger.erase(change.key)
			else:change.ledger[change.key]=change.old
			if change.new:m67_treasure_book.erase(change.gid)
	return ok
