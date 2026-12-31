extends RefCounted
## Used only by the source-gated official QA runner, on a synthetic isolated
## account. No clock-control, fake balance or failed-I/O switch in the game.
const R=preload("res://scripts/garden_guard/m21/gift_rules.gd")
const Wallet=preload("res://scripts/garden_guard/economy/wallet.gd")
const Book=preload("res://scripts/garden_guard/m14/reward_book.gd")
const Store=preload("res://scripts/garden_guard/m14/save_store.gd")

class NoPublish extends "res://scripts/garden_guard/m14/save_io.gd":
	func publish_verified(_temp:String,_dest:String)->Error:return ERR_FILE_CANT_WRITE

static func run(host,check:Callable)->Dictionary:
	var model=host.app.model
	# Current formal runtime, never a legacy scene or a real user archive.
	const COMPACT="battle_cosmetic_fx_compact"
	check.call(model.state.settings.has(COMPACT) and model.state.settings[COMPACT]==false,"fresh account has original full-quality cosmetic default")
	var current:Dictionary=host.store.snapshot(model,host.current)
	for explicit:Variant in [null,true,false]:
		var old_settings:=current.duplicate(true)
		if explicit==null:old_settings.settings.erase(COMPACT)
		else:old_settings.settings[COMPACT]=explicit
		check.call(host._restore_or_seed(model,old_settings,host.current) and model.state.settings.has(COMPACT) and model.state.settings[COMPACT]==(false if explicit==null else explicit),"formal old/missing/explicit compact preference preserved",explicit)
	check.call(host._restore_or_seed(model,current,host.current),"restore exact controlled account before testing gift")
	var p:Dictionary=model.state.profile
	var rows:Dictionary={}
	var initial:int=p.coins
	var grain:int=model.state.battle.food

	# Old and invalid profile shapes. Do not seed a last-seen wall timestamp.
	var old:Dictionary=host.store.snapshot(model,host.current)
	old.profile.erase(R.KEY)
	check.call(Store.valid(old),"legacy bank with absent gift field remains a legal save")
	check.call(R.ensure(old.profile)=={"version":1,"elapsed_ms":0,"cycle":1},"legacy starts at zero without backpay")
	for corrupt in [{"version":2,"elapsed_ms":0,"cycle":1},{"version":1,"elapsed_ms":-1,"cycle":1},{"version":1,"elapsed_ms":300001,"cycle":1},{"version":1,"elapsed_ms":0,"cycle":0},{"version":1,"elapsed_ms":0.5,"cycle":1},"old timestamp"]:
		old.profile[R.KEY]=corrupt
		check.call(not Store.valid(old),"malformed gift state does not silently become payable",corrupt)
	p[R.KEY]={"version":1,"cycle":1,"elapsed_ms":0}
	check.call(host.save_checkpoint(),"seed isolated formal gift before save-frequency comparison")
	var seq:int=host.store.revision
	R.advance(p,1250);host.scheduled=true;host._flush_queued()
	check.call(host.store.revision==seq and int(host.store._saved.profile[R.KEY].elapsed_ms)==0,"queued autosave with only 1250ms progress does not publish a whole bank")
	var setting:bool=model.state.settings.reduced_motion
	model.state.settings.reduced_motion=not setting
	host.scheduled=true;host._flush_queued()
	check.call(host.store.revision==seq+1 and int(host.store._saved.profile[R.KEY].elapsed_ms)==1250 and bool(host.store._saved.settings.reduced_motion)==(not setting),"real settings change still publishes immediately together with exact progress")
	R.advance(p,490);check.call(host.save_checkpoint() and host.store.revision==seq+2 and int(host.store._saved.profile[R.KEY].elapsed_ms)==1740,"direct checkpoint preserves subminute progress exactly")
	model.state.settings.reduced_motion=setting
	p[R.KEY].elapsed_ms=0
	check.call(not R.advance(p,-400) and int(p[R.KEY].elapsed_ms)==0,"negative monotonic delta ignored")
	check.call(not R.advance(p,7*24*3600*1000) and int(p[R.KEY].elapsed_ms)==0,"long sleep/clock discontinuity gives no offline credit")
	for i:int in 299:R.advance(p,1000)
	check.call(int(p[R.KEY].elapsed_ms)==299000 and not R.claim(model,1).ok and p.coins==initial,"299 seconds is insufficient")
	check.call(R.advance(p,1000) and int(p[R.KEY].elapsed_ms)==R.PERIOD_MS,"exactly 300 seconds becomes eligible")
	for i:int in 650:R.advance(p,1000)
	check.call(int(p[R.KEY].elapsed_ms)==R.PERIOD_MS and int(p[R.KEY].cycle)==1 and int(p.coins)==initial,"waiting another ten minutes cannot stack or auto-pay")
	var r:=R.claim(model,1)
	rows.normal=r
	check.call(r.ok and r.applied==500 and r.pending==0 and p.coins==initial+500,"first gift credits canonical wallet exactly 500",r)
	check.call(int(p[R.KEY].cycle)==2 and int(p[R.KEY].elapsed_ms)==0,"claim restarts at 05:00")
	check.call(not R.claim(model,1).ok and not R.claim(model,2).ok and p.coins==initial+500,"rapid same-cycle/next-cycle click cannot duplicate")
	check.call(Book.valid(p) and p.m14_rewards.awards["m21/online_gift/1"].credited==500,"unique receipt in existing M14 register")
	for i:int in 300:R.advance(p,1000)
	check.call(not R.claim(model,1).ok and int(p[R.KEY].elapsed_ms)==R.PERIOD_MS,"stale pressed cycle cannot take next available gift")
	check.call(host.save_checkpoint(),"checkpoint ready before injected atomic publication fault")
	var before:Dictionary=host.store.snapshot(model,host.current)
	var disk_before:Dictionary=host.store._saved.duplicate(true)
	var revision:int=host.store.revision
	var real_io=host.store.io
	host.store.io=NoPublish.new()
	r=R.claim(model,2)
	host.store.io=real_io
	check.call(not r.ok and r.reason=="store","actual bank rename fault rejects receipt",r)
	check.call(host.store.snapshot(model,host.current)==before and host.store._saved==disk_before and host.store.revision==revision,"failure restores wallet, entitlement, pending book and unchanged published bank")
	check.call(int(p[R.KEY].elapsed_ms)==300000 and not p.m14_rewards.awards.has("m21/online_gift/2"),"ready cycle remains claimable after failure")
	r=R.claim(model,2);rows.after_fault=r
	check.call(r.ok and r.applied==500 and int(p.coins)==initial+1000 and host.store.revision==revision+1,"retry publishes exactly once; genuine second cycle",r)

	# Edge balances are expressly controlled. Issuance, credit and pending
	# redemption use the real game APIs and real bank commits throughout.
	p.coins=Wallet.MAX_BALANCE-1;p[R.KEY].elapsed_ms=R.PERIOD_MS
	r=R.claim(model,3);rows.one_free=r
	check.call(r.ok and r.applied==1 and r.pending==499 and p.coins==Wallet.MAX_BALANCE and model.m14_pending()==499,"one free coin reports +1 and 499 pending",r)
	p[R.KEY].elapsed_ms=R.PERIOD_MS
	r=R.claim(model,4);rows.full=r
	check.call(r.ok and r.applied==0 and r.pending==500 and model.m14_pending()==999 and p.coins==Wallet.MAX_BALANCE,"full wallet records 500 pending, no fictional +500",r)
	check.call(model.claim_pending_rewards().applied==0 and model.m14_pending()==999,"full-wallet manual claim preserves all receivables")
	var state_before:Dictionary=model.state.duplicate(true)
	var debit:=Wallet.spend(p,29,"legacy","qa/m21/redeem/1")
	check.call(debit.ok and model.commit_economy(state_before),"actual spend releases capacity for oldest pending")
	check.call(p.coins==Wallet.MAX_BALANCE and p.m14_rewards.awards[R.id_for(3)].credited==30 and p.m14_rewards.awards[R.id_for(4)].credited==0 and model.m14_pending()==970,"FIFO partial redemption: older claim first")
	# A pre-existing FIFO can use the full single-coin capacity before the
	# current gift. Its actual claim receipt must say 0, not the wallet delta.
	p.coins=Wallet.MAX_BALANCE-1;p[R.KEY].elapsed_ms=R.PERIOD_MS
	r=R.claim(model,5);rows.prior_debt=r
	check.call(r.ok and r.applied==0 and r.pending==500 and p.m14_rewards.awards[R.id_for(3)].credited==31 and p.coins==Wallet.MAX_BALANCE,"gift receipt excludes a different older FIFO payment",r)
	state_before=model.state.duplicate(true)
	var outstanding:int=model.m14_pending()
	debit=Wallet.spend(p,outstanding,"legacy","qa/m21/redeem/rest")
	check.call(debit.ok and model.commit_economy(state_before) and model.m14_pending()==0 and Book.valid(p),"eventual complete redemption through canonical ledger")
	for cycle:int in range(1,6):
		check.call(p.m14_rewards.awards[R.id_for(cycle)].total==500 and p.m14_rewards.awards[R.id_for(cycle)].credited==500,"cycle %d ultimately credits exactly 500"%cycle)
	var keep:Dictionary=p[R.KEY].duplicate()
	p[R.KEY].cycle=3;p[R.KEY].elapsed_ms=R.PERIOD_MS
	r=R.claim(model,3)
	check.call(not r.ok and r.reason=="duplicate" and p.coins==Wallet.MAX_BALANCE,"even duplicate issuer request cannot reuse durable award id")
	p[R.KEY]=keep
	check.call(model.state.battle.food==grain,"all gift claims leave battle grain intact")
	rows.final={"wallet":p.coins,"cycle":p[R.KEY].cycle,"pending":model.m14_pending(),"revision":host.store.revision}
	return rows
