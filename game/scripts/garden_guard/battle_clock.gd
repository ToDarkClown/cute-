extends RefCounted
## Wall time only scales combat accrual; the business step stays exactly 0.05s.
var accumulator=0.0
var backlog_seconds=0.0
var interrupted=false
func reset() -> void:accumulator=0.0;backlog_seconds=0.0;interrupted=false
func advance(dt: float, multiplier: float, step: Callable) -> int:
	interrupted=false
	if dt>2 or dt<0:reset();interrupted=true;return 0
	accumulator+=dt*multiplier
	var count=0
	while accumulator>=.05 and count<12:
		if not step.call():break
		accumulator-=.05;count+=1
	backlog_seconds=backlog_seconds+dt if accumulator>=1 else 0.0
	if backlog_seconds>1:accumulator=0;interrupted=true
	return count
