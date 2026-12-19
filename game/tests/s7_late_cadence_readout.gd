extends "res://tests/s7_3_campaign_gate.gd"
## Read-only observations around real campaign and payment methods, isolated by the base harness.
var late_cadence_wallet_at_open: int
var lane_activity: Dictionary = {}

func setup_mission(id: String, profile: String) -> RefCounted:
	var m := super.setup_mission(id, profile)
	lane_activity.clear()
	if m != null:
		late_cadence_wallet_at_open = int(m.state.profile.coins)
	return m

func observe_tick(m: RefCounted, _before: Dictionary) -> void:
	var b: Dictionary = m.state.battle
	var wave_no: int = int(b.wave)+1
	if not lane_activity.has(wave_no):
		lane_activity[wave_no]={"at_least_three_lane_ticks":0,"all_four_lane_ticks":0,"max":0}
	var row: Dictionary=lane_activity[wave_no]
	var lanes: Dictionary={}
	for e in b.enemies:
		if int(e.get("hp",0))>0:
			lanes[int(e.lane)]=true
	row.max=maxi(int(row.max),lanes.size())
	if lanes.size()>=3:
		row.at_least_three_lane_ticks+=1
	if lanes.size()>=4:
		row.all_four_lane_ticks+=1

func simulate_policy(id: String, policy: String) -> Dictionary:
	var result:=super.simulate_policy(id,policy)
	if live_model!=null:
		var b: Dictionary=live_model.state.battle
		result.cadence={"wallet_before":late_cadence_wallet_at_open,"wallet_after":int(live_model.state.profile.coins),"credited":int(b.get("coins_earned",0)),"quote":b.get("economy_quote",{}).duplicate(true),"settled":b.id in live_model.state.profile.settled,"lanes_by_wave":lane_activity.duplicate(true)}
	return result
