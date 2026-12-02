extends Node
## Short synthesized mechanical and musical cues, shared through the game's effect pool.
const RATE := 16000
const GROUPS := {
	"bounce": "tap", "flipper": "tap", "sling": "tap", "crop": "tap",
	"bumper": "bell", "seed_lamp": "bell", "wind": "bell", "turn": "bell",
	"water": "water", "splash": "water", "launch": "spring", "eject": "spring",
	"cave": "sink", "hurt": "sink", "bridge": "bell", "bridge_exit": "bell",
	"precision": "reward", "mission": "reward", "chain_bonus": "reward", "harvest": "harvest",
	"multiball": "reward", "shield": "spring"
}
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

func event(e: Dictionary) -> void:
	if layer == null or audio.volume <= 0:
		return
	if e.kind == "mission" and e.value == 3:
		return
	var group: String = GROUPS.get(e.kind, "")
	if group.is_empty() or clock < after.get(group, 0.0):
		return
	if group == "harvest":
		after["reward"] = clock + .45
	after[group] = clock + (.21 if group in ["reward", "harvest"] else .087)
	var player: AudioStreamPlayer = audio.free_effect()
	if player == null:
		return
	var variation := .95 + .025 * posmod(int(e.seq), 5)
	var pitch := pow(1.059463, mini(7, int(e.value))) if group == "bell" else variation
	audio.play_effect(player, clip(group), pitch, .45 if group in ["reward", "harvest"] else .33)

static func clip(group: String) -> AudioStreamWAV:
	if clips.has(group):
		return clips[group]
	var notes: Array = {
		"tap": [210.0], "bell": [523.25], "water": [420.0], "spring": [270.0],
		"sink": [265.0], "reward": [523.25, 659.25, 783.99],
		"harvest": [523.25, 659.25, 783.99, 1046.5, 1174.7],
		"layer": [261.63, 329.63, 392.0, 523.25, 293.66, 349.23, 440.0, 523.25]
	}[group]
	var interval := .31 if group == "layer" else .078
	var note_length := .28 if group in ["layer", "harvest", "reward"] else .17 if group in ["bell", "water"] else .095
	var count := roundi(((notes.size() - 1) * interval + note_length) * RATE)
	var samples := PackedFloat32Array()
	samples.resize(count)
	for n in range(notes.size()):
		var start := roundi(n * interval * RATE)
		for i in range(mini(roundi(note_length * RATE), count - start)):
			var time := float(i) / RATE
			var t := time / note_length
			var envelope := minf(1, time * 350) * pow(1.0 - t, 2.45)
			var sweep := 1.0 + t * (.7 if group == "spring" else -.33 if group in ["water", "sink", "tap"] else 0.0)
			var phase := TAU * float(notes[n]) * time * sweep
			var wave := sin(phase) + sin(phase * (2.68 if group == "bell" else 2.0)) * .26
			if group == "tap" or group == "water":
				wave += sin(phase * 6.71 + sin(phase * 3.52)) * (1 - t) * .36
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
