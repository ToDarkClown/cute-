extends RefCounted
## Test-only observer. The business checkpoint and retry code remain native.
## A terminal harvest grace uses the post-final cursor, never a fictitious wave.
const Checkpoint=preload("res://scripts/garden_guard/s7_wave_checkpoint.gd")
const Effective=preload("res://tests/m45_effective.gd")

static func observation(m,last:Dictionary)->Dictionary:
	var b:Dictionary=m.state.battle
	var total:int=m.level().waves.size()
	var observed:int=int(last.get("wave",0))-1
	var raw:int=int(b.get("wave",-1))
	var checkpoint:Dictionary=b.get("wave_checkpoint",{})
	var final_grace:bool=raw==total and observed==total-1 and bool(b.get("goal_deferred",false)) and b.goal.kind=="harvest" and b.goal.get("result","")=="failed_harvest" and int(b.hp)>0 and b.grown_waves.size()==total
	# Missing actual authored orders or the older two-harvest condition.
	if final_grace:
		final_grace=not m.orders_complete() if b.get("mechanics",{}).has("orders") else int(b.harvest_count)<2
	var ordinary:bool=raw==observed and raw<total and b.grown_waves.size()==raw and not bool(b.get("goal_deferred",false))
	var valid_terminal:bool=b.phase=="defeat" and int(last.get("ticks",0))>0 and last.get("phase")=="defeat" and observed>=0 and observed<total and (ordinary or final_grace)
	var decoded:Dictionary=Checkpoint.decode(m,b)
	var checkpoint_binds:bool=not decoded.is_empty() and int(decoded.get("wave",-1))==observed and int(checkpoint.get("wave",-1))==observed and decoded.get("id") == b.get("id") and decoded.get("level")==b.get("level") and decoded.get("phase") in ["prep","reward"] and decoded.grown_waves.size()==observed
	return {"terminal_cursor":raw,"actual_failed_wave":observed+1,"native_wave_count":total,"terminal_phase":b.phase,"goal_kind":b.goal.kind,"goal_result":b.goal.get("result",""),"final_harvest_grace":final_grace,"ordinary_defeat":ordinary,"valid_terminal":valid_terminal,"checkpoint_bound":checkpoint_binds,"checkpoint_wave":int(checkpoint.get("wave",-1))+1,"checkpoint_checksum":checkpoint.get("checksum",""),"decoded":decoded}

static func capture(m,last:Dictionary)->Dictionary:
	var b:Dictionary=m.state.battle
	var state0:=observation(m,last)
	var expected:int=int(state0.actual_failed_wave)
	var decoded:Dictionary=state0.decoded
	state0.erase("decoded")
	var before_profile:Dictionary=m.state.profile.duplicate(true)
	var cp:Dictionary=b.get("wave_checkpoint",{}).duplicate(true)
	var allowed:bool=m.can_retry_wave()
	var number:int=m.retry_wave_number()
	var expected_native:bool=number==expected and expected>=1 and expected<=int(state0.native_wave_count)
	var did:bool=m.retry_wave() if allowed else false
	var restored:Dictionary=m.state.battle
	var same_snapshot:bool=did and not decoded.is_empty()
	var fields:Array=["food","hp","plots","plot_crops","grown_waves","guardian_next_id","guardians","goal","commands_left"]
	var field_matches:Dictionary={}
	for key:String in fields:
		# Both absent is permitted for a historical optional field; asymmetric
		# presence or non-identical value is an actual retry-state failure.
		var same:bool=decoded.has(key)==restored.has(key) and Effective.approx_value(decoded.get(key),restored.get(key))
		field_matches[key]=same
		same_snapshot=same_snapshot and same
	var profile_safe:bool=int(m.state.profile.coins)==int(before_profile.coins) and Effective.approx_value(m.state.profile.cleared,before_profile.cleared)
	var exact_boundary:bool=did and int(restored.wave)+1==expected and restored.phase in ["prep","reward"] and restored.get("id")==b.get("id") and restored.get("level")==b.get("level") and restored.get("wave_checkpoint",{})==cp
	state0.merge({"allowed":allowed,"applied":did,"native_retry_number":number,"expected_native":expected_native,"failed_wave":expected,"actual_wave":int(restored.wave)+1,"phase":restored.phase,"same_snapshot":same_snapshot,"field_matches":field_matches,"coins_unchanged":int(m.state.profile.coins)==int(before_profile.coins),"cleared_unchanged":Effective.approx_value(m.state.profile.cleared,before_profile.cleared),"profile_safe":profile_safe,"exact_boundary":exact_boundary},true)
	state0.pass=state0.valid_terminal and state0.checkpoint_bound and expected_native and exact_boundary and same_snapshot and profile_safe
	return state0

static func negative_cases(m)->Dictionary:
	# Run only in a separately identified controlled terminal fixture. Restore
	# the original data before positive retry. No production rules are patched.
	var b:Dictionary=m.state.battle
	var cp:Dictionary=b.get("wave_checkpoint",{}).duplicate(true)
	if b.phase!="defeat" or cp.is_empty():return {"pass":false,"reason":"requires actual terminal checkpoint"}
	var raw:int=b.wave
	var before_coins:int=m.state.profile.coins
	b.wave_checkpoint=cp.duplicate(true)
	b.wave_checkpoint.checksum="bad-checksum"
	var bad_hash:bool=not m.can_retry_wave() and not m.retry_wave() and is_same(b,m.state.battle) and b.phase=="defeat"
	b.wave_checkpoint=cp.duplicate(true)
	b.wave=raw+2 # Neither actual attempted wave nor the one valid harvest grace.
	var bad_cursor:bool=not m.can_retry_wave() and not m.retry_wave() and is_same(b,m.state.battle) and b.phase=="defeat"
	b.wave=raw
	b.wave_checkpoint=cp.duplicate(true)
	var same_coins:bool=m.state.profile.coins==before_coins
	return {"checksum_refused":bad_hash,"false_terminal_cursor_refused":bad_cursor,"coins_unchanged":same_coins,"pass":bad_hash and bad_cursor and same_coins}
