extends RefCounted
## Pure candidate adapter: never installed into any app or real save. Only callers are isolated QA.
const Wallet=preload("res://scripts/garden_guard/economy/wallet.gd")
const Treasure=preload("res://tests/treasure_model.gd")
var state:Dictionary
var errors:Array=[]
var checked:=0
func require(ok:bool,name:String):
	checked+=1
	if not ok:errors.append(name)
func _init():
	state={"profile":{"coins":0},"sample":{"receipt_version":1,"progress":{},"per_box":{},"terminal":{}}}
	Wallet.initialize(state.profile,true)
func settle_trial_v1(run_id:String,number:int,level:String,opened:Array,authoritative_base:int,won:bool,store_ok:bool):
	# The new campaign run sequence must be the real persistent channel's next step. Snapshot into a private transaction, never mutate the sealed state on failure.
	if not won or state.sample.terminal.has(run_id):return false
	var staged=state.duplicate(true)
	var p=staged.profile
	var book=staged.sample
	var quota=maxi(0,Wallet.MAX_BALANCE-int(p.coins))
	var base_applied=mini(quota,authoritative_base)
	quota-=base_applied
	var alloc={}
	var box_paid:=0
	for box in ["box","hay","vault"]:
		if box not in opened:continue
		var key:=level+"/"+str(box)
		var owed:int=Treasure.GOLD[box]-int(book.per_box.get(key,0))
		var apply=mini(quota,maxi(0,owed))
		if apply>0:
			alloc[key]=apply
			box_paid+=apply
			quota-=apply
	var tx=Wallet.credit(p,base_applied+box_paid,"campaign",run_id,"campaign",number)
	if not tx.ok or tx.applied!=base_applied+box_paid:return false
	for key in alloc:book.per_box[key]=int(book.per_box.get(key,0))+int(alloc[key])
	book.progress[level]=true
	book.terminal[run_id]={"base":base_applied,"treasure":box_paid,"awarded":alloc}
	if not store_ok:return false
	state=staged
	return true
func test(path:String)->Dictionary:
	var prior=state.duplicate(true)
	require(not settle_trial_v1("sample-1",1,"G017",["box"],1600,false,true) and state==prior,"failed battle, no reward/progress")
	require(not settle_trial_v1("sample-1",1,"G017",["box"],1600,true,false) and state==prior,"injected persistence refusal: wallet, cleared, per-box, report unchanged")
	require(settle_trial_v1("sample-1",1,"G017",["box","unknown","box"],1600,true,true),"accepted victory")
	require(state.profile.coins==7610 and state.sample.per_box=={"G017/box":10},"authoritative dedup + unknown key ignored")
	var committed=state.duplicate(true)
	require(not settle_trial_v1("sample-1",1,"G017",["box","vault"],1600,true,true) and state==committed,"duplicate completion: no double credit")
	# Use local-only JSON to distinguish actual reopen from two refs to the same object.
	var f=FileAccess.open(path,FileAccess.WRITE)
	if f==null:require(false,"isolation fixture writable");return {"assertions":checked,"failures":errors}
	f.store_string(JSON.stringify(state));f.close()
	var old=JSON.parse_string(FileAccess.get_file_as_string(path))
	require(old is Dictionary and int(old.profile.coins)==7610 and old.sample.per_box.has("G017/box"),"actual reopen of disposable receipt")
	state=old
	require(settle_trial_v1("sample-2",2,"G017",["box","hay","vault"],500,true,true) and state.sample.terminal['sample-2'].treasure==50,"replay fills missing boxes only")
	Wallet.legacy_balance(state.profile,Wallet.MAX_BALANCE-11)
	require(settle_trial_v1("sample-3",3,"G018",["vault"],9,true,true) and state.profile.coins==Wallet.MAX_BALANCE and state.sample.per_box['G018/vault']==2,"cap: base priority; pay part without claiming full box")
	require(settle_trial_v1("sample-4",4,"G018",["vault"],9,true,true) and state.sample.terminal['sample-4'].treasure==0,"at cap: keep remainder")
	var spent=Wallet.spend(state.profile,100,"shop","sample-space")
	require(spent.ok and settle_trial_v1("sample-5",5,"G018",["vault"],9,true,true) and state.sample.terminal['sample-5'].treasure==28 and state.sample.per_box['G018/vault']==30,"later replay credits exactly outstanding 28")
	var old_system={"cleared":["G017"],"version":0}
	require(not old_system.has("per_box") and not state.sample.per_box.has("G017/unseen"),"legacy missing bag handled in test contract, not a migration")
	return {"assertions":checked,"failures":errors,"status":"candidate transaction only; actual Wallet, one disposable JSON readback; not an implemented production migration, not disk failure injection in SaveStore","sample_cap":[2,0,28],"replay_box_coins":[10,50]}
