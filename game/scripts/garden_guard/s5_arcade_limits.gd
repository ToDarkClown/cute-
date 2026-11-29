extends RefCounted

# Bounds shared by gameplay and JSON validation. Integers remain exactly
# representable even when decoded as doubles, with room for rule arithmetic.
const COUNTER := 1_000_000_000_000
const SCORE := 999_999_999
const STAGE := 1_000_000_000
const ELAPSED := 1e12

static func advance(activity: Dictionary, dt: float) -> void:
	activity.elapsed = minf(ELAPSED, float(activity.elapsed) + dt)
