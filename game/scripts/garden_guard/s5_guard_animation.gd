extends RefCounted
## Battle presentation only. Durations are in presentation seconds, independent
## of SpriteFrames FPS and of the model's fixed 50 ms step.
const PROFILES := {
	# idle rate, windup, release hold, recovery, impact frame, foot, special interval
	"bigmouth": [.62, .16, .14, .22, 3, 62.0, 6.8],
	"healer": [.68, .18, .16, .42, 1, 61.0, 8.2],
	"longneck": [.64, .19, .13, .21, 2, 61.0, 7.6],
	"fog": [.72, .12, .14, .22, 1, 47.0, 6.2],
	"mushroom": [.65, .18, .14, .40, 2, 52.0, 8.8],
	"bell": [.68, .16, .17, .38, 2, 52.0, 7.4],
	"deepseek": [.50, .16, .14, .30, 1, 48.0, 9.1],
	"claude": [.50, .15, .14, .30, 1, 48.0, 9.5],
}
const TERMINAL := [&"death", &"retire"]
const HURT_SECONDS := .17
const MAX_ACTION_RATE := 2.4

class Profile:
	var idle_rate: float
	var windup: float
	var release_hold: float
	var recovery: float
	var impact_frame: int
	var foot: float
	var special_interval: float

	func _init(row: Array) -> void:
		idle_rate = row[0]
		windup = row[1]
		release_hold = row[2]
		recovery = row[3]
		impact_frame = row[4]
		foot = row[5]
		special_interval = row[6]

var profile: Profile
var state: StringName = &"idle"
var clip: StringName = &"idle"
var age := 0.0
var duration := 0.0
var idle_age := 0.0
var idle_clock := 0.0
var hurt_left := 0.0
var last_wave := -1
var last_tick := -1
var last_actions: Array[StringName] = []

func _init(actor: String) -> void:
	profile = Profile.new(PROFILES[actor])

func enter(next: StringName, animation: StringName, time: float) -> void:
	state = next
	clip = animation
	age = 0.0
	duration = time
	if next == &"idle":
		idle_age = 0.0

func windup(action: StringName, remaining: float) -> void:
	if state == &"attack_windup":
		if remaining < 0.0:
			enter(&"idle", &"idle", 0.0)
		return
	if state in [&"idle", &"idle_special"] and remaining >= 0.0 and remaining <= profile.windup:
		enter(&"attack_windup", action, profile.windup)
		age = duration - remaining

func release(action: StringName, wave: int, tick: int) -> bool:
	if state in TERMINAL or wave < last_wave or (wave == last_wave and tick < last_tick):
		return false
	if wave != last_wave or tick != last_tick:
		last_wave = wave
		last_tick = tick
		last_actions.clear()
	if action in last_actions:
		return false
	last_actions.append(action)
	var special := action not in [&"attack", &"heal"]
	if state == &"skill" or (clip == action and state in [&"attack_release", &"heal"]):
		return false
	if special:
		enter(&"skill", action, .62)
	elif action == &"heal":
		enter(&"heal", action, profile.recovery + profile.release_hold)
	else:
		enter(&"attack_release", action, profile.release_hold)
	return true

func finish(action: StringName) -> void:
	if state in TERMINAL:
		return
	enter(action, &"retreat" if action == &"retire" else &"hurt", .32)

func advance(delta: float, action_rate: float, awake: bool, reduced: bool) -> void:
	if not awake:
		return
	var action_delta := delta * clampf(action_rate, 0.0, MAX_ACTION_RATE)
	hurt_left = maxf(0.0, hurt_left - action_delta)
	if state == &"idle":
		if reduced:
			return
		idle_clock = fmod(idle_clock + delta, TAU * 4.0)
		idle_age += delta
		if idle_age >= profile.special_interval:
			enter(&"idle_special", &"idle", .55)
		return
	age = minf(duration, age + (delta if state in [&"spawn", &"idle_special", &"celebrate"] else action_delta))
	if age < duration or state in TERMINAL:
		return
	if state == &"attack_release":
		enter(&"attack_recovery", clip, profile.recovery)
	else:
		enter(&"idle", &"idle", 0.0)

func progress() -> float:
	return clampf(age / maxf(duration, .001), 0.0, 1.0)
