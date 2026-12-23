extends "res://tests/m3_session.gd"
## Only the QA session is instrumented. The observer is shared with direct P-wave stress probes.
var timing_recorder=preload("res://tests/m32_timing_recorder.gd").new()
func tick()->void:
	var b:Dictionary=state.battle
	if b.phase!="battle":super.tick();return
	var wi:int=b.wave;var stamp:int=b.tick
	timing_recorder.before(self)
	super.tick()
	timing_recorder.after(self,b,wi,stamp)
func collected()->Dictionary:
	return timing_recorder.collected()
