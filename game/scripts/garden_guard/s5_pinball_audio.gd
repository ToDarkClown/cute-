extends Node
## Short synthesized mechanical and musical cues, shared through the game's effect pool.
const RATE := 22050
const GROUPS := {
	"bounce": "tap", "flipper": "flipper_hit", "sling": "sling", "crop": "crop",
	"bumper": "bumper", "seed_lamp": "bell", "wind": "bell", "turn": "bell",
	"water": "water", "splash": "water", "launch": "spring", "eject": "eject",
	"cave": "cave", "hurt": "drain", "bridge": "bridge_tick", "bridge_exit": "reward",
	"precision": "reward", "mission": "reward", "chain_bonus": "reward", "harvest": "harvest",
	"multiball": "multiball", "shield": "save", "jackpot": "jackpot", "wizard": "wizard",
	"nudge": "nudge", "tilt": "tilt", "mystery": "reward", "lane_shift": "relay"
}
const PENTATONIC := [1.0, 1.1225, 1.2599, 1.4983, 1.6818, 2.0, 2.2449, 2.5198]
static var clips: Dictionary = {}
var audio: Node
var layer: AudioStreamPlayer
var clock := 0.0
var after: Dictionary = {}

func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		return
	layer = AudioStreamPlayer.new()
	layer.bus = audio.ARCADE_BUS
	add_child(layer)

func update(dt: float, active: bool, paused: bool) -> void:
	clock += dt
	if layer == null:
		return
	if active and not paused and audio.volume > 0:
		if layer.stream == null:
			layer.stream = clip("layer")
		layer.volume_db = linear_to_db(maxf(.0001, .15 * float(audio.volume)))
		layer.stream_paused = false
		if not layer.playing:
			layer.play()
	elif active and layer.playing:
		layer.stream_paused = true
	elif layer.playing:
		layer.stop()

func mechanical(kind: String, pitch: float = 1.0) -> void:
	if layer == null or audio.volume <= 0:
		return
	var min_gap := 0.04 if kind in ["plunger_tick", "relay"] else 0.055
	if clock < float(after.get(kind, 0.0)):
		return
	after[kind] = clock + min_gap
	var player: AudioStreamPlayer = audio.free_effect()
	if player == null:
		return
	var gain := 0.22 if kind in ["plunger_tick", "relay", "flipper_down"] else 0.34
	audio.play_effect(player, clip(kind), pitch, gain)

func event(e: Dictionary) -> void:
	if layer == null or audio.volume <= 0:
		return
	if e.kind == "mission" and e.value == 3:
		return
	var group: String = GROUPS.get(e.kind, "")
	if group.is_empty() or clock < float(after.get(group, 0.0)):
		return
	# Never silence multiball / jackpot / wizard behind harvest!
	var gap := 0.045 if group in ["relay", "bridge_tick"] else (0.16 if group in ["reward", "harvest", "multiball", "jackpot", "wizard"] else 0.072)
	after[group] = clock + gap
	var player: AudioStreamPlayer = audio.free_effect()
	if player == null:
		return
	var variation := .96 + .022 * posmod(int(e.seq), 5)
	var pitch := variation
	if group in ["bell", "bumper"]:
		pitch = float(PENTATONIC[clampi(int(e.value), 0, PENTATONIC.size() - 1)])
	elif group == "tilt" and int(e.value) >= 3:
		pitch = 0.78
	var gain := 0.48 if group in ["harvest", "multiball", "jackpot", "wizard"] else (0.40 if group in ["reward", "save", "bumper"] else 0.32)
	audio.play_effect(player, clip(group), pitch, gain)

static func clip(group: String) -> AudioStreamWAV:
	if clips.has(group):
		return clips[group]
	var notes: Array = {
		"tap": [220.0],
		"flipper_up": [165.0, 520.0],
		"flipper_down": [125.0],
		"flipper_hit": [240.0, 480.0],
		"plunger_tick": [740.0],
		"relay": [980.0],
		"sling": [195.0, 390.0],
		"crop": [290.0, 440.0],
		"bumper": [180.0, 587.33],
		"bell": [523.25],
		"water": [420.0],
		"spring": [270.0, 460.0],
		"cave": [320.0, 190.0],
		"eject": [240.0, 540.0],
		"drain": [250.0, 185.0, 130.0],
		"save": [440.0, 587.33, 880.0],
		"bridge_tick": [620.0, 740.0],
		"nudge": [105.0],
		"tilt": [185.0, 135.0, 110.0],
		"reward": [523.25, 659.25, 783.99],
		"harvest": [523.25, 659.25, 783.99, 1046.5],
		"multiball": [523.25, 659.25, 783.99, 1046.5, 1318.5],
		"jackpot": [587.33, 739.99, 880.0, 1174.66, 1479.98],
		"wizard": [523.25, 659.25, 783.99, 1046.5, 1318.5, 1567.98],
		"layer": [261.63, 329.63, 392.0, 523.25, 293.66, 349.23, 440.0, 523.25]
	}.get(group, [320.0])
	var interval := .31 if group == "layer" else (0.018 if group in ["flipper_up", "flipper_hit", "bumper", "sling", "eject"] else 0.068)
	var note_length := .28 if group in ["layer", "harvest", "multiball", "jackpot", "wizard", "reward", "save"] else (.16 if group in ["bell", "bumper", "water", "drain", "tilt"] else .075)
	var count := roundi(((notes.size() - 1) * interval + note_length) * RATE)
	var samples := PackedFloat32Array()
	samples.resize(count)
	for n in range(notes.size()):
		var start := roundi(n * interval * RATE)
		for i in range(mini(roundi(note_length * RATE), count - start)):
			var time := float(i) / RATE
			var t := time / note_length
			var envelope := minf(1.0, time * 420.0) * pow(1.0 - t, 2.2 if group in ["bell", "bumper", "jackpot", "wizard", "save"] else 2.8)
			var sweep := 1.0 + t * (.65 if group in ["spring", "eject", "sling"] else -.36 if group in ["water", "cave", "drain", "tap", "nudge", "flipper_down"] else 0.0)
			var phase := TAU * float(notes[n]) * time * sweep
			var overtone_ratio := 2.74 if group in ["bell", "bumper", "relay"] else 2.0
			var wave := sin(phase) + sin(phase * overtone_ratio) * .28
			if group in ["tap", "water", "flipper_up", "flipper_down", "nudge", "sling", "plunger_tick"]:
				wave += sin(phase * 6.71 + sin(phase * 3.52)) * (1.0 - t) * .42
			if group == "tilt":
				wave = signf(sin(phase)) * 0.55 + sin(phase * 1.41) * 0.35
			samples[start + i] += wave * envelope * .34
	var data := PackedByteArray()
	data.resize(count * 2)
	for i in range(count):
		data.encode_s16(i * 2, roundi(clampf(samples[i], -1.0, 1.0) * 32767))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.data = data
	if group == "layer":
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_end = count
	clips[group] = stream
	return stream
