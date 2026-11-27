extends RefCounted

const RADIUS := 5.8
const SHOOTER := Vector2(359, 322)
const PIVOTS := [Vector2(157, 306), Vector2(289, 306)]
const FLIPPER_LENGTH := 55.0
const REST := .32
const RAISED := -.54
const FLOWERS := [Vector2(184, 139), Vector2(263, 145), Vector2(222, 191)]
const SEEDS := [Vector2(121, 110), Vector2(156, 101), Vector2(293, 101), Vector2(325, 123)]
const CROPS := [Vector2(196, 77), Vector2(222, 73), Vector2(248, 77)]
const WIND := Vector2(222, 118)
const WATER := Vector2(135, 157)
const CAVE := Vector2(290, 205)
const BRIDGE_MOUTH := Vector2(120, 211)
const BRIDGE_EXIT := Vector2(307, 133)
const BRIDGE := [BRIDGE_MOUTH, Vector2(116, 186), Vector2(119, 157), Vector2(133, 128),
	Vector2(157, 108), Vector2(187, 97), Vector2(222, 94), Vector2(257, 97),
	Vector2(282, 108), Vector2(299, 120), BRIDGE_EXIT]
const WALLS := [
	[Vector2(101, 250), Vector2(101, 101), Vector2(121, 72), Vector2(164, 58),
		Vector2(274, 58), Vector2(317, 64), Vector2(344, 79), Vector2(359, 102)],
	[Vector2(344, 79), Vector2(343, 110), Vector2(343, 250), PIVOTS[1]],
	[Vector2(101, 250), PIVOTS[0]],
	[Vector2(374, 92), Vector2(374, 340)],
	[Vector2(343, 250), Vector2(343, 340)],
	[Vector2(108, 274), Vector2(148, 321), Vector2(177, 347)],
	[Vector2(336, 274), Vector2(297, 321), Vector2(268, 347)],
]
const SLINGS := [
	[Vector2(121, 222), Vector2(154, 271), Vector2(115, 252), Vector2(121, 222)],
	[Vector2(323, 225), Vector2(292, 271), Vector2(330, 252), Vector2(323, 225)],
]

static func tip(side: int, angle: float) -> Vector2:
	var direction := Vector2.from_angle(angle)
	direction.x *= 1.0 if side == 0 else -1.0
	return PIVOTS[side] + direction * FLIPPER_LENGTH

static func bridge_point(t: float) -> Vector2:
	var along := clampf(t, 0.0, 1.0) * (BRIDGE.size() - 1)
	var segment := mini(floori(along), BRIDGE.size() - 2)
	return BRIDGE[segment].lerp(BRIDGE[segment + 1], along - segment)

static func launch_point(t: float, power: float) -> Vector2:
	if t <= .74:
		return SHOOTER.lerp(Vector2(359, 106), t / .74)
	var bend := (t - .74) / .26
	return Vector2(359 - 43 * bend * bend, 106 - 7 * sin(PI * bend) + (power - .6) * 19 * bend)
