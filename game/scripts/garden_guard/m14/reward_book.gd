extends RefCounted
## Receivables only. Never a second balance: the existing Wallet is the only payer.
const WalletAPI = preload("res://scripts/garden_guard/economy/wallet.gd")
const VERSION = 1

static func ensure(p:Dictionary)->Dictionary:
	return p.get_or_add("m14_rewards", {"version":VERSION,"seen":{},"awards":{},"queue":[],"serial":0})

static func whole(v:Variant,high:int)->bool:
	return (v is int or v is float) and is_finite(float(v)) and v >= 0 and v <= high and v == int(v)

static func valid(p:Dictionary)->bool:
	if not p.has("m14_rewards"):return true # pristine new profile only
	var book:Variant=p.m14_rewards
	if not book is Dictionary or book.get("version",0)!=VERSION or not whole(book.get("serial"),WalletAPI.MAX_STAT):return false
	if not book.get("seen") is Dictionary or not book.get("awards") is Dictionary or not book.get("queue") is Array:return false
	var waiting:Dictionary={}
	for k:Variant in book.queue:
		if not k is String or waiting.has(k) or not book.awards.has(k):return false
		waiting[k]=true
	for k:Variant in book.seen:
		if not k is String or k.is_empty() or not book.seen[k] is bool or not book.seen[k]:return false
	for k:Variant in book.awards:
		var a:Variant=book.awards[k]
		if not k is String or k.is_empty() or not a is Dictionary:return false
		if not whole(a.get("total"),WalletAPI.MAX_BALANCE) or not whole(a.get("credited"),int(a.total)):return false
		if a.get("source","") not in WalletAPI.SOURCES or not a.get("kind") is String:return false
		if (int(a.credited)<int(a.total))!=waiting.has(k):return false
		if a.kind=="outpost" and (not k.begins_with("outpost/G") or a.get("native_key")!="frontline_scout_"+k.trim_prefix("outpost/").to_lower()):return false
		if a.kind=="treasure" and (not a.get("gid") is String or not a.get("cache") is String or k!="treasure/"+a.gid+"/"+a.cache):return false
	return true

static func add(book:Dictionary,id:String,total:int,credited:int,source:String,kind:String,extra:Dictionary={})->bool:
	if book.awards.has(id) or total<=0 or credited<0 or credited>total:return false
	book.awards[id]={"total":total,"credited":credited,"source":source,"kind":kind}.merged(extra)
	if total>credited:book.queue.append(id)
	return true

static func outstanding(p:Dictionary)->int:
	var book:Dictionary=p.get("m14_rewards",{})
	var total:=0
	for id:String in book.get("queue",[]):
		var a:Dictionary=book.awards[id]
		total+=int(a.total)-int(a.credited)
	return total

## Redeem in issue order, including partial redemption. A monotonic channel is independent
## of Wallet.HISTORY and works across restarts. Caller commits this and the actual wallet atomically.
static func redeem(p:Dictionary)->Dictionary:
	var book:=ensure(p)
	var changes:Dictionary={}
	var complete:Array[String]=[]
	for id:String in book.queue:
		var free:=WalletAPI.MAX_BALANCE-int(p.coins)
		if free<=0:break
		var a:Dictionary=book.awards[id]
		var n:=mini(int(a.total)-int(a.credited),free)
		var serial:=int(book.serial)+1
		var delta:=WalletAPI.credit(p,n,a.source,"m14/receivable/%d"%serial,"m14.receivable",serial)
		if not delta.ok or int(delta.applied)!=n:return {"ok":false}
		book.serial=serial
		a.credited=int(a.credited)+n
		changes[id]=n
		if int(a.credited)==int(a.total):complete.append(id)
	if not complete.is_empty():book.queue=book.queue.slice(complete.size())
	return {"ok":true,"paid":changes,"completed":complete}

static func transaction_key(row:Dictionary)->String:
	# Source is a closed enum; the suffix retains the original, unmodified native identifier.
	return str(row.source)+"/"+str(row.tx_id)

static func appended(before:Dictionary,profile:Dictionary)->Array:
	var a:Dictionary=before.economy.totals
	var b:Dictionary=profile.economy.totals
	var n:=0
	for key:String in b:n+=int(b[key].count)-int(a.get(key,{}).get("count",0))
	if n<0 or n>profile.economy.recent.size():return [{"error":"oversize_transaction"}]
	return profile.economy.recent.slice(profile.economy.recent.size()-n)
