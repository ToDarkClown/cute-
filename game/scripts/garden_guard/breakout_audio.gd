extends Node

const Data = preload("res://scripts/garden_guard/breakout_catalog.gd")
# Original synthesis parameters: fundamental, end ratio, seconds, noise, overtone, gain.
const VOICES := {
	"paddle": [248.0, .74, .094, .14, .33, .72],
	"rail": [565.0, .85, .047, .22, .28, .36],
	"fruit": [734.0, .53, .098, .33, .18, .65],
	"wood": [210.0, .55, .081, .23, .17, .63],
	"crack": [154.0, .55, .136, .66, .23, .63],
	"stone": [342.0, .95, .09, .38, .58, .55],
	"gold": [932.0, .99, .23, .04, .52, .67],
	"burst": [90.0, .49, .26, .58, .20, .82],
	"power": [523.25, 1.40, .225, .025, .25, .68],
	"split": [403.0, 1.42, .16, .14, .46, .58],
	"combo": [659.25, 1.27, .20, .02, .34, .62],
	"lost": [335.0, .50, .23, .085, .16, .51],
	"clear": [523.25, 1.50, .36, .02, .27, .71],
	"finish": [392.0, 1.50, .37, .02, .31, .61],
	"shot": [318.0, 1.40, .065, .25, .34, .31],
	"net": [262.0, 1.31, .13, .14, .37, .52],
}
const RATE := 24000
const MAX_VOICES := 7
static var clips: Dictionary = {}
var audio: Node
var players: Array[AudioStreamPlayer] = []
var priorities: Array[int] = []
var after := {}

func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		return
	if clips.is_empty():
		for key in VOICES:
			clips[key] = synthesize(key)
	for i in range(MAX_VOICES):
		var player := AudioStreamPlayer.new()
		player.bus = audio.ARCADE_BUS
		add_child(player)
		players.append(player)
		priorities.append(0)

func cue(e: Dictionary) -> void:
	if players.is_empty() or audio.volume <= 0.0:
		return
	var key: String = e.kind
	var priority := 1
	match e.kind:
		"hit", "break":
			match e.type:
				"W": key = "crack" if e.kind == "break" else "wood"
				"S", "#": key = "crack" if e.kind == "break" else "stone"
				"G": key = "gold" if e.kind == "break" else "stone"
				_: key = "fruit"
			priority = 2 if e.kind == "break" else 1
		"burst", "clear", "finish": priority = 4
		"power", "split", "lost", "combo", "net": priority = 3
		"magnet", "launch": key = "paddle"
	if not clips.has(key):
		return
	var now := Time.get_ticks_msec()
	if now < after.get(key, 0):
		return
	var same := 0
	for player in players:
		same += int(player.playing and player.stream == clips[key])
	if same >= (2 if key in ["fruit", "burst", "gold"] else 1):
		return
	var index := -1
	for i in range(players.size()):
		if not players[i].playing:
			index = i
			break
		if priorities[i] < priority and (index < 0 or priorities[i] < priorities[index]):
			index = i
	if index < 0:
		return
	after[key] = now + (135 if priority >= 3 else 60)
	var player := players[index]
	priorities[index] = priority
	player.stream = clips[key]
	player.pitch_scale = 1.0 + mini(7, int(e.combo)) * .045 if e.kind == "break" else 1.0
	if e.kind == "power":
		player.pitch_scale = .83 + Data.POWERS.keys().find(e.type) * .044
	player.volume_db = linear_to_db(maxf(.0001, float(audio.volume) * float(VOICES[key][5]) * .75))
	player.play()

static func synthesize(key: String) -> AudioStreamWAV:
	var spec: Array = VOICES[key]
	var length := roundi(float(spec[2]) * RATE)
	var pcm := PackedByteArray()
	pcm.resize(length * 2)
	var noise_seed := 17143
	var filtered := 0.0
	var phase := 0.0
	var melodic := key in ["power", "split", "combo", "clear", "finish"]
	for i in range(length):
		var fraction := i / float(length)
		var seconds := i / float(RATE)
		var bend := lerpf(1.0, spec[1], minf(1.0, fraction * 1.45))
		if melodic:
			bend = 1.0 if fraction < .24 else 1.25 if fraction < .50 else float(spec[1])
		phase += TAU * float(spec[0]) * bend / RATE
		noise_seed = (noise_seed * 1664525 + 1013904223) & 0xffffffff
		filtered = lerpf(filtered, noise_seed / 2147483648.0 - 1.0, .10 if key == "burst" else .48)
		var attack := minf(1.0, seconds * (180.0 if key == "burst" else 650.0))
		var envelope := attack * pow(1.0 - fraction, 2.6 if not melodic else 1.4)
		var tone := sin(phase) * .58 + float(spec[4]) * sin(phase * (2.31 if not melodic else 2.0)) * .38
		var noise: float = filtered * float(spec[3]) * (1.0 - fraction)
		var rumble := sin(phase * .57) * .26 if key == "burst" else 0.0
		pcm.encode_s16(i * 2, roundi(clampf((tone + noise + rumble) * envelope * .72, -1, 1) * 32767))
	var stream := AudioStreamWAV.new()
	stream.mix_rate = RATE
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.data = pcm
	return stream
