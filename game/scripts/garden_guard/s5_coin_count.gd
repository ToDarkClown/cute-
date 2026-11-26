extends RefCounted
## Timing and pitch shared by the fruit machine and card pack payouts.

const DURATION := 0.82
const TICK_INTERVAL := 0.047

static func amount_at(total: int, elapsed: float) -> int:
	return floori(total * ease(clampf(elapsed / DURATION, 0.0, 1.0), 0.66))

static func tick_pitch(amount: int, total: int) -> float:
	return lerpf(0.9, 1.24, clampf(float(amount) / maxf(1.0, total), 0.0, 1.0))
