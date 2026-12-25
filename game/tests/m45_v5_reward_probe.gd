extends RefCounted
## Controlled terminal states only: proves actual isolated transaction, not natural victory.
const Scout=preload("res://scripts/garden_guard/s7_frontline_outpost.gd")

static func run(t,c:Dictionary)->Dictionary:
	var m=t.model_for(c.qid,"N")
	if m==null:t.verify(false,"reward fixture model unavailable");return {}
	var b:Dictionary=m.state.battle
	var key:String=Scout.claim_key(b)
	var native:int=Scout.reward(b.outpost)
	var expected:=1000 if m.v5_reward_active() else native
	var official:Dictionary=b.balance_level.duplicate(true)
	var data:Dictionary=official.frontline_outpost.duplicate(true)
	data.bonus=1000
	official.frontline_outpost=data
	t.verify(native==180 and Scout.MAX_AUTHORED_BONUS==240 and not Scout.authored_valid(official),"G010 authored spec is untouched, 1000 remains invalid in production")
	t.verify(m.outpost_reward_status().reward==expected and m.outpost_reward_status().award_now==expected,"prepared banner quotes payable amount")
	var starting:int=m.state.profile.coins
	# The real entry refuses an empty formation; buy one legal affordable guard, no grants.
	var bought:=false
	for pid in m.m1_layout().pad_to_cell.size():
		if m.placement_error("bigmouth",pid).is_empty() and m.place("bigmouth",pid):
			bought=true;break
	t.verify(bought,"reward fixture: deployed one guard at the actual grain cost")
	t.verify(m.start_wave(),"reward fixture: native start for retry")
	b.hp=0
	m.tick()
	t.verify(b.phase=="defeat" and not m.settle() and not m.state.profile.get(key,false),"warehouse loss grants neither bonus nor claim")
	t.verify(m.can_retry_wave() and m.retry_wave(),"reward fixture: native loss retry")
	b=m.state.battle
	t.verify(b.phase=="prep" and b.outpost.hp>0 and m.outpost_reward_status().award_now==expected,"retry restored live scout and claim eligibility")
	b.outpost.hp=0;b.outpost.fell=b.outpost.clock;b.phase="victory";b.goal.result="success"
	t.verify(m.settle() and m.outpost_reward_status().settled_award==0 and not m.state.profile.get(key,false),"win with fallen scout: no bonus, no claim")
	var fallen:Dictionary=m.outpost_reward_status()
	t.verify(m.restart_campaign(),"restart to protect previously lost scout")
	b=m.state.battle
	b.outpost.hp=1;b.phase="victory";b.goal.result="success"
	var before:int=m.state.profile.coins
	m.economy_persist=func():return false
	t.verify(not m.settle() and m.state.profile.coins==before and not m.state.profile.get(key,false),"failed settlement atomically restores coin and claim")
	m.economy_persist=Callable()
	t.verify(m.settle(),"retry real settlement after a refused transaction")
	b=m.state.battle
	var status:Dictionary=m.outpost_reward_status()
	var quote:Dictionary=b.get("economy_quote",{})
	var base:=int(quote.get("base",0))+int(quote.get("chapter",0))+int(quote.get("replay",0))
	var gain:int=m.state.profile.coins-before
	t.verify(b.outpost.hp==1 and status.settled_award==expected and status.claimed and status.award_now==0 and gain==base+expected,"1 HP win pays ledger, quote and claim agree")
	before=m.state.profile.coins
	t.verify(not m.settle() and m.state.profile.coins==before,"second settle cannot credit duplicate")
	t.verify(m.restart_campaign() and m.outpost_reward_status().claimed and m.outpost_reward_status().award_now==0,"restart preserves claim")
	b=m.state.battle;b.phase="victory";b.goal.result="success"
	t.verify(m.settle() and m.outpost_reward_status().settled_award==0,"second victorious challenge cannot reclaim")
	return {"kind":"controlled real model, not a natural clear","isolated":true,"candidate":c.id,"starting_coins":starting,"claim_key":key,"authored_bonus":native,"expected_bonus":expected,"fallen":fallen,"one_hp_win":status,"credited_total":gain,"credited_base_only":base,"replay":m.outpost_reward_status()}
