extends Node
## Existing effects, with cabinet-local voices and rate limits.

const CUES := {
	"shoot": [preload("res://assets/audio/click.wav"), 1.26, .32],
	"bounce": [preload("res://assets/audio/s3/pod_snap.wav"), 1.48, .24],
	"attach": [preload("res://assets/audio/s3/pod_snap.wav"), 1.04, .33],
	"swap": [preload("res://assets/audio/s4/split_soft.wav"), 1.1, .35],
	"pop": [preload("res://assets/audio/s4/aid_pop.wav"), 1.05, .52],
	"drop_land": [preload("res://assets/audio/s3/root_rustle.wav"), 1.14, .28],
	"bomb": [preload("res://assets/audio/s3/spore_pop.wav"), .74, .72],
	"rainbow": [preload("res://assets/audio/s3/bell_chime.wav"), 1.28, .51],
	"warn": [preload("res://assets/audio/s4/focus_whistle.wav"), .79, .47],
	"descend": [preload("res://assets/audio/s4/dig_soft.wav"), .74, .53],
	"combo": [preload("res://assets/audio/s3/bell_chime.wav"), 1.10, .49],
	"power_ready": [preload("res://assets/audio/s4/visitor_note.wav"), 1.03, .41],
	"clear": [preload("res://assets/audio/s4/wish_complete.wav"), 1.0, .67],
	"reward": [preload("res://assets/audio/s3/bell_chime.wav"), 1.42, .53],
	"coin": [preload("res://assets/audio/s3/bell_chime.wav"), 1.52, .58],
	"gold": [preload("res://assets/audio/s4/heal_blossom.wav"), 1.31, .48],
	"energy": [preload("res://assets/audio/s4/aid_pop.wav"), 1.36, .17],
	"harvest": [preload("res://assets/audio/s4/wish_complete.wav"), 1.06, .5],
	"fail": [preload("res://assets/audio/s4/dig_soft.wav"), .70, .5],
}
const RATE := 22050
## 2-octave C-major pentatonic ratios for crystal waterdrop & lily-pad avalanche scales.
const PENTATONIC := [1.0, 1.12246, 1.25992, 1.49831, 1.68179, 2.0, 2.24492, 2.51984, 2.99661, 3.36359]
var service: Node
var voices: Array[AudioStreamPlayer] = []
var after := {}
var muted := false
var _synth_cache := {}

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
	if muted or voices.is_empty() or not CUES.has(key) or service.volume <= 0.0:
		return
	var now := Time.get_ticks_msec()
	if now < after.get(key, 0):
		return
	var spec: Array = CUES[key]
	for player in voices:
		if player.playing:
			continue
		after[key] = now + (85 if key == "drop_land" else 52)
		var rise := 0.0
		if key in ["pop", "combo", "drop_land"]:
			rise = mini(16, amount) * .024
		service.play_effect(player, spec[0], spec[1] + rise, spec[2])
		return

## Procedural crystal dewdrop / lily-pad marimba / combo chord layer.
## Kept separate from CUES so strict coin-bell test contracts remain exact while
## every individual bubble pop, wall bounce, combo, and avalanche splash sings.
func play_tone(kind: String, step: int = 0) -> void:
	if muted or voices.is_empty() or service == null or service.volume <= 0.0:
		return
	var now := Time.get_ticks_msec()
	var gate_key := "tone_" + kind
	var min_gap := 24 if kind in ["pop_note", "lily_splash"] else 55
	if now < after.get(gate_key, 0):
		return
	var stream := _tone_stream(kind)
	if stream == null:
		return
	var pitch := 1.0
	var gain := 0.42
	match kind:
		"pop_note":
			pitch = PENTATONIC[clampi(step, 0, PENTATONIC.size() - 1)]
			gain = 0.36
		"lily_splash":
			pitch = PENTATONIC[clampi(step, 0, PENTATONIC.size() - 1)] * 0.94
			gain = 0.40
		"combo_chord":
			pitch = clampf(1.0 + float(maxi(0, step - 2)) * 0.075, 1.0, 1.55)
			gain = 0.44
		"wall_bounce":
			pitch = 1.08 + float(step % 3) * 0.06
			gain = 0.30
		"breeze_clear":
			pitch = 1.0
			gain = 0.48
	for player in voices:
		if player.playing:
			continue
		after[gate_key] = now + min_gap
		service.play_effect(player, stream, pitch, gain)
		return

func _tone_stream(kind: String) -> AudioStreamWAV:
	if _synth_cache.has(kind):
		return _synth_cache[kind]
	var wav: AudioStreamWAV
	match kind:
		"pop_note":
			# Upward water-droplet chirp (523Hz -> 784Hz)
			wav = _build_droplet(523.25, 840.0, 0.095, 22.0)
		"lily_splash":
			# Resonant pond marimba drop with gentle splash harmonic
			wav = _build_marimba_splash(440.0, 0.16)
		"combo_chord":
			# Bright airy triad chime (C5-E5-G5)
			wav = _build_chord([523.25, 659.25, 783.99, 1046.5], 0.026, 0.30)
		"wall_bounce":
			# Soft crisp water-bead tap
			wav = _build_droplet(360.0, 510.0, 0.065, 34.0)
		"breeze_clear":
			# Morning breeze harp sweep across pond
			wav = _build_chord([523.25, 587.33, 659.25, 783.99, 1046.5, 1318.5], 0.032, 0.44)
	if wav != null:
		_synth_cache[kind] = wav
	return wav

func _pack_pcm(samples: PackedFloat32Array) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in samples.size():
		var v := clampi(roundi(clampf(samples[i], -0.96, 0.96) * 32767.0), -32768, 32767)
		bytes.encode_s16(i * 2, v)
	var wav := AudioStreamWAV.new()
	wav.data = bytes
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.stereo = false
	return wav

func _build_droplet(f0: float, f1: float, dur: float, decay: float) -> AudioStreamWAV:
	var n := roundi(dur * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase := 0.0
	for i in n:
		var t := float(i) / float(RATE)
		var p := clampf(t / dur, 0.0, 1.0)
		var freq := lerpf(f0, f1, p * p)
		phase += TAU * freq / float(RATE)
		var env := (1.0 - exp(-t * 280.0)) * exp(-t * decay)
		out[i] = (sin(phase) * 0.78 + sin(phase * 2.0) * 0.16) * env * 0.62
	return _pack_pcm(out)

func _build_marimba_splash(base_f: float, dur: float) -> AudioStreamWAV:
	var n := roundi(dur * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var t := float(i) / float(RATE)
		var env := (1.0 - exp(-t * 240.0)) * exp(-t * 14.5)
		var body := sin(TAU * base_f * t) * 0.72 + sin(TAU * base_f * 3.98 * t) * exp(-t * 36.0) * 0.25
		var drop := sin(TAU * (base_f * 1.5 + t * 1800.0) * t) * exp(-t * 28.0) * 0.24
		out[i] = (body + drop) * env * 0.58
	return _pack_pcm(out)

func _build_chord(notes: Array, step: float, dur: float) -> AudioStreamWAV:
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
			var env := (1.0 - exp(-dt * 210.0)) * exp(-dt * 9.0)
			s += (sin(TAU * f * dt) * 0.7 + sin(TAU * f * 2.0 * dt) * 0.22) * env
		out[i] = clampf(s * 0.25, -0.92, 0.92)
	return _pack_pcm(out)
