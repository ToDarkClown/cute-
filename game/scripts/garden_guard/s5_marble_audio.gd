extends Node
## Cabinet-local voices for 连珠小径: crisp jade/glass clacks, magnetic zip pull,
## thud-clack reverse collisions, and ascending 2-octave pentatonic chain chimes.

const CUES := {
	"shoot": [preload("res://assets/audio/s3/pod_snap.wav"), 1.32, .34],
	"attach": [preload("res://assets/audio/s4/aid_pop.wav"), 1.18, .30],
	"pop": [preload("res://assets/audio/s3/spore_pop.wav"), 1.22, .44],
	"chain": [preload("res://assets/audio/s3/bell_chime.wav"), 1.04, .46],
	"grand": [preload("res://assets/audio/s4/wish_complete.wav"), 1.34, .34],
	"merge": [preload("res://assets/audio/s3/pod_snap.wav"), .88, .30],
	"bomb": [preload("res://assets/audio/s3/spore_pop.wav"), .70, .70],
	"freeze": [preload("res://assets/audio/s4/heal_blossom.wav"), 1.22, .44],
	"retro": [preload("res://assets/audio/s4/split_soft.wav"), .82, .42],
	"warn": [preload("res://assets/audio/s4/focus_whistle.wav"), .82, .40],
	"clear": [preload("res://assets/audio/s4/wish_complete.wav"), 1.02, .60],
	"stage": [preload("res://assets/audio/s5/route_gate.wav"), 1.10, .40],
	"finish": [preload("res://assets/audio/s4/wish_complete.wav"), .94, .55],
	"miss": [preload("res://assets/audio/s4/dig_soft.wav"), 1.28, .20],
	"hurt": [preload("res://assets/audio/s4/dig_soft.wav"), .68, .52],
	"swap": [preload("res://assets/audio/click.wav"), 1.24, .26],
	"load": [preload("res://assets/audio/click.wav"), .94, .18],
	"coin": [preload("res://assets/audio/s3/bell_chime.wav"), 1.48, .50],
}
const GAP := {
	"pop": 40, "merge": 48, "attach": 42, "chain": 75, "coin": 65, "miss": 85, "shoot": 35,
	"load": 110, "grand": 160, "mag_pull": 70, "gap_shot": 100, "berry_hit": 100, "rainbow_ready": 150, "heartbeat": 380
}
const RATE := 22050
const PENTATONIC := [1.0, 1.12246, 1.25992, 1.49831, 1.68179, 2.0, 2.24492, 2.51984]
var service: Node
var voices: Array[AudioStreamPlayer] = []
var after := {}
var muted := false
var _synth := {}

func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		return
	for i in range(8):
		var player := AudioStreamPlayer.new()
		add_child(player)
		voices.append(player)

func set_muted(value: bool) -> void:
	if value and not muted:
		for player in voices:
			player.stop()
	muted = value

func cue(key: String, amount: int) -> void:
	if muted or voices.is_empty() or service == null or service.volume <= 0.0:
		return
	var now := Time.get_ticks_msec()
	if now < int(after.get(key, 0)):
		return
	# Use procedural bespoke jade/magnetic PCM voices for Zuma's tactile signature cues!
	var custom := _custom_stream(key)
	if custom != null:
		var pitch := 1.0
		var gain := 0.44
		match key:
			"attach":
				pitch = 0.96 + float(amount % 4) * 0.04
				gain = 0.42
			"merge":
				pitch = 1.08 if amount >= 2 else 0.92
				gain = 0.50 if amount >= 2 else 0.36
			"mag_pull":
				pitch = 1.0 + minf(0.35, float(amount) * 0.08)
				gain = 0.40
			"chain":
				pitch = PENTATONIC[clampi(amount - 1, 0, PENTATONIC.size() - 1)]
				gain = 0.48
			"gap_shot", "berry_hit", "rainbow_ready":
				pitch = 1.0
				gain = 0.52
			"heartbeat":
				pitch = 1.0 + clampf(float(amount) * 0.02, 0.0, 0.25)
				gain = 0.36
		for player in voices:
			if player.playing:
				continue
			after[key] = now + int(GAP.get(key, 50))
			service.play_effect(player, custom, pitch, gain)
			return
		return
	if not CUES.has(key):
		return
	var spec: Array = CUES[key]
	for player in voices:
		if player.playing:
			continue
		after[key] = now + int(GAP.get(key, 55))
		var rise := 0.0
		if key == "pop":
			rise = minf(0.28, float(maxi(0, amount - 3)) * 0.03)
		service.play_effect(player, spec[0], float(spec[1]) + rise, float(spec[2]))
		return

func _custom_stream(key: String) -> AudioStreamWAV:
	if not key in ["attach", "merge", "mag_pull", "chain", "gap_shot", "berry_hit", "rainbow_ready", "heartbeat"]:
		return null
	if _synth.has(key):
		return _synth[key]
	var wav: AudioStreamWAV
	match key:
		"attach":
			# Crisp porcelain/jade marble clack (1850Hz + 3320Hz sharp transient)
			wav = _build_clack(1820.0, 3380.0, 0.068, 48.0)
		"merge":
			# Heavy magnetic thud-clack when front slams back into rear segment!
			wav = _build_thud_clack()
		"mag_pull":
			# Rising magnetic whoosh/zip as matching beads pull together
			wav = _build_mag_zip()
		"chain":
			# Jade temple bell chime for pentatonic chains
			wav = _build_jade_chime(523.25, 0.34)
		"gap_shot":
			# Crisp double-octave sniper glint chime
			wav = _build_fanfare([783.99, 1046.5, 1567.98], 0.035, 0.34)
		"berry_hit":
			# Sparkling golden fruit burst arpeggio
			wav = _build_fanfare([659.25, 880.0, 1174.66, 1567.98], 0.030, 0.38)
		"rainbow_ready":
			# Morning dew rainbow charge shimmer
			wav = _build_fanfare([523.25, 659.25, 783.99, 987.77, 1318.5], 0.028, 0.42)
		"heartbeat":
			# Low double-thump danger heartbeat near the burrow
			wav = _build_heartbeat()
	if wav != null:
		_synth[key] = wav
	return wav

func _pack(samples: PackedFloat32Array) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in samples.size():
		bytes.encode_s16(i * 2, clampi(roundi(clampf(samples[i], -0.96, 0.96) * 32767.0), -32768, 32767))
	var wav := AudioStreamWAV.new()
	wav.data = bytes
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.stereo = false
	return wav

func _build_clack(f1: float, f2: float, dur: float, decay: float) -> AudioStreamWAV:
	var n := roundi(dur * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var t := float(i) / float(RATE)
		var env := (1.0 - exp(-t * 600.0)) * exp(-t * decay)
		var click := sin(TAU * f1 * t) * 0.58 + sin(TAU * f2 * t) * 0.32 + sin(TAU * (f1 * 0.42) * t) * 0.28
		out[i] = click * env * 0.65
	return _pack(out)

func _build_thud_clack() -> AudioStreamWAV:
	var dur := 0.13
	var n := roundi(dur * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var t := float(i) / float(RATE)
		var thud := sin(TAU * lerpf(210.0, 74.0, clampf(t / 0.08, 0.0, 1.0)) * t) * exp(-t * 28.0) * 0.68
		var clack := (sin(TAU * 1950.0 * t) * 0.5 + sin(TAU * 3600.0 * t) * 0.3) * exp(-t * 54.0) * 0.52
		out[i] = clampf((thud + clack) * 0.72, -0.95, 0.95)
	return _pack(out)

func _build_mag_zip() -> AudioStreamWAV:
	var dur := 0.40
	var n := roundi(dur * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase := 0.0
	for i in n:
		var t := float(i) / float(RATE)
		var p := clampf(t / dur, 0.0, 1.0)
		var freq := lerpf(250.0, 900.0, p * p)
		phase += TAU * freq / float(RATE)
		var env := sin(PI * pow(p, 0.75)) * 0.54
		out[i] = (sin(phase) * 0.68 + sin(phase * 1.5) * 0.24 + sin(phase * 0.5) * 0.16) * env
	return _pack(out)

func _build_jade_chime(f0: float, dur: float) -> AudioStreamWAV:
	var n := roundi(dur * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var t := float(i) / float(RATE)
		var env := (1.0 - exp(-t * 260.0)) * exp(-t * 7.8)
		var s := sin(TAU * f0 * t) * 0.65 + sin(TAU * f0 * 2.0 * t) * 0.25 + sin(TAU * f0 * 3.01 * t) * 0.10
		out[i] = s * env * 0.58
	return _pack(out)

func _build_fanfare(notes: Array, step: float, dur: float) -> AudioStreamWAV:
	var n := roundi(dur * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var t := float(i) / float(RATE)
		var s := 0.0
		for k in notes.size():
			var dt := t - float(k) * step
			if dt < 0.0:
				continue
			var f: float = notes[k]
			var env := (1.0 - exp(-dt * 240.0)) * exp(-dt * 8.5)
			s += (sin(TAU * f * dt) * 0.7 + sin(TAU * f * 2.0 * dt) * 0.24) * env
		out[i] = clampf(s * 0.28, -0.92, 0.92)
	return _pack(out)

func _build_heartbeat() -> AudioStreamWAV:
	var dur := 0.26
	var n := roundi(dur * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var t := float(i) / float(RATE)
		var b1 := sin(TAU * 72.0 * t) * exp(-t * 26.0) * 0.68
		var t2 := t - 0.11
		var b2 := (sin(TAU * 62.0 * t2) * exp(-t2 * 24.0) * 0.52) if t2 > 0.0 else 0.0
		out[i] = (b1 + b2) * 0.68
	return _pack(out)
