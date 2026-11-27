extends RefCounted
## Timing and pitch shared by arcade coin gains.

const QUICK_DURATION := 0.12
const FULL_DURATION := 0.82
const TICK_INTERVAL := 0.075

static func duration(total: int) -> float:
	return QUICK_DURATION if total < 50 else FULL_DURATION

static func amount_at(total: int, elapsed: float, count_time: float) -> int:
	return floori(total * ease(clampf(elapsed / count_time, 0.0, 1.0), 0.66))

static func should_tick(previous: int, shown: int, total: int, since_last_tick: float) -> bool:
	return shown > previous and (shown == total or since_last_tick >= TICK_INTERVAL)

static func tick_pitch(amount: int, total: int) -> float:
	return lerpf(0.9, 1.24, clampf(float(amount) / maxf(1.0, total), 0.0, 1.0))

static func animate(target: Node, total: int, reduced_motion: bool, update: Callable, play_tick: Callable) -> Tween:
	if reduced_motion:
		update.call(total, 0)
		play_tick.call(tick_pitch(total, total))
		return null
	update.call(0, 0)
	var count_time := duration(total)
	var previous := {"amount": 0, "time": -1.0}
	var tween := target.create_tween()
	tween.tween_method(func(elapsed: float) -> void:
		var shown := amount_at(total, elapsed, count_time)
		if should_tick(previous.amount, shown, total, elapsed - previous.time):
			previous.time = elapsed
			play_tick.call(tick_pitch(shown, total))
		if shown != previous.amount:
			update.call(shown, previous.amount)
			previous.amount = shown
	, 0.0, count_time, count_time)
	return tween
