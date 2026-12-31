extends RefCounted
## Formal online-gift entitlement, not a second wallet. All units are independent
## of simulation tick/time_scale. Never persist a monotonic or calendar timestamp.
const Book = preload("res://scripts/garden_guard/m14/reward_book.gd")
const KEY := "m21_online_gift"
const VERSION := 1
const PERIOD_MS := 300_000
const COINS := 500
const SAVE_EVERY_MS := 60_000
const MAX_SAMPLE_MS := 5_000
const MAX_CYCLE := 1_000_000_000_000
const SOURCE := "online_gift"

static func ensure(profile:Dictionary)->Dictionary:
	return profile.get_or_add(KEY,{"version":VERSION,"elapsed_ms":0,"cycle":1})

static func valid(profile:Dictionary)->bool:
	if not profile.has(KEY):return true # legacy saves: no retroactive income
	var state:Variant=profile[KEY]
	return state is Dictionary and state.get("version") is int and state.version==VERSION and state.get("elapsed_ms") is int and state.elapsed_ms>=0 and state.elapsed_ms<=PERIOD_MS and state.get("cycle") is int and state.cycle>=1 and state.cycle<=MAX_CYCLE

static func id_for(cycle:int)->String:
	return "m21/online_gift/%d"%cycle

static func advance(profile:Dictionary,span_ms:int)->bool:
	# A sleep, app suspend, or clock discontinuity cannot mint rewards.
	if span_ms<=0 or span_ms>=MAX_SAMPLE_MS or not valid(profile):return false
	var state:=ensure(profile)
	if state.elapsed_ms==PERIOD_MS:return false
	state.elapsed_ms=mini(PERIOD_MS,int(state.elapsed_ms)+span_ms)
	return state.elapsed_ms==PERIOD_MS

static func claim(model,expected_cycle:int)->Dictionary:
	var p:Dictionary=model.state.profile
	if not valid(p):return {"ok":false,"reason":"invalid"}
	var s:=ensure(p)
	if s.cycle!=expected_cycle or s.elapsed_ms!=PERIOD_MS or expected_cycle>=MAX_CYCLE:
		return {"ok":false,"reason":"not_ready"}
	var id:=id_for(expected_cycle)
	var before:Dictionary=model.state.duplicate(true)
	var book:=Book.ensure(p)
	if not Book.add(book,id,COINS,0,SOURCE,"online_gift"):
		return {"ok":false,"reason":"duplicate","id":id}
	s.cycle=expected_cycle+1
	s.elapsed_ms=0
	# Existing M14 FIFO always redeems older claims first, including at cap−1.
	# Snapshot, eligibility, award ID, receipts and actual wallet publish together.
	if not model.commit_economy(before):return {"ok":false,"reason":"store","id":id}
	var credited:int=model.state.profile.m14_rewards.awards[id].credited
	return {"ok":true,"cycle":expected_cycle,"id":id,"amount":COINS,"applied":credited,"pending":COINS-credited}
