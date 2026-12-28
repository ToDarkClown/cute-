extends RefCounted
## Pure procedural PCM synthesizer for the Card Pack tabletop ritual.
## Generates tactile foil crinkles, paper snaps, 1-5★ distinct chimes,
## 92-deg golden harp charge, crack-upgrade twist, wax-seal stamp, and soft receipt cues.
## Zero external WAV assets required (respects frozen S5 asset policy).

const RATE := 22050
var _cache: Dictionary = {}

func clip(name: String) -> AudioStreamWAV:
	if _cache.has(name):
		return _cache[name]
	var stream := _synth(name)
	_cache[name] = stream
	return stream

func _synth(name: String) -> AudioStreamWAV:
	match name:
		"foil_step":
			return _build_foil_step()
		"tear_start":
			return _build_tear_start()
		"tear_snap":
			return _build_tear_snap()
		"deal":
			return _build_deal()
		"hover":
			return _build_hover()
		"flip":
			return _build_flip()
		"charge_ssr":
			return _build_charge_ssr()
		"crack_upgrade":
			return _build_crack_upgrade()
		"reveal_1":
			return _build_reveal_1()
		"reveal_2":
			return _build_reveal_2()
		"reveal_3":
			return _build_reveal_3()
		"reveal_4":
			return _build_reveal_4()
		"reveal_5":
			return _build_reveal_5()
		"new_stamp":
			return _build_new_stamp()
		"receipt_soft":
			return _build_receipt_soft()
		_:
			return _build_hover()

func _pack_pcm(samples: PackedFloat32Array) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in samples.size():
		var v := clampi(roundi(clampf(samples[i], -0.98, 0.98) * 32767.0), -32768, 32767)
		bytes.encode_s16(i * 2, v)
	var wav := AudioStreamWAV.new()
	wav.data = bytes
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.stereo = false
	return wav

func _noise(seed_val: int, count: int) -> PackedFloat32Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var out := PackedFloat32Array()
	out.resize(count)
	for i in count:
		out[i] = rng.randf_range(-1.0, 1.0)
	return out

func _build_foil_step() -> AudioStreamWAV:
	# Short metallic foil micro-tear crinkle (58ms high-passed noise + thin metallic ping)
	var dur := 0.058
	var n := roundi(dur * RATE)
	var raw := _noise(8101, n)
	var out := PackedFloat32Array()
	out.resize(n)
	var prev := 0.0
	for i in n:
		var t := float(i) / float(RATE)
		var env := sin(PI * clampf(t / dur, 0.0, 1.0)) * exp(-t * 36.0)
		var hp := raw[i] - prev * 0.84
		prev = raw[i]
		var metallic := sin(TAU * (3100.0 + t * 9000.0) * t) * 0.18
		out[i] = (hp * 0.55 + metallic) * env * 0.42
	return _pack_pcm(out)

func _build_tear_start() -> AudioStreamWAV:
	# Pinching the foil seam: crisp low-mid tap + crinkle burst
	var dur := 0.095
	var n := roundi(dur * RATE)
	var raw := _noise(8102, n)
	var out := PackedFloat32Array()
	out.resize(n)
	var prev := 0.0
	for i in n:
		var t := float(i) / float(RATE)
		var hp := raw[i] - prev * 0.80
		prev = raw[i]
		var tap := sin(TAU * lerpf(260.0, 140.0, t / dur) * t) * exp(-t * 48.0) * 0.35
		var crinkle := hp * exp(-t * 28.0) * 0.45
		out[i] = (tap + crinkle) * 0.58
	return _pack_pcm(out)

func _build_tear_snap() -> AudioStreamWAV:
	# Complete foil snap-off: brisk rip sweep + airy pop + subtle warm shimmer
	var dur := 0.24
	var n := roundi(dur * RATE)
	var raw := _noise(8103, n)
	var out := PackedFloat32Array()
	out.resize(n)
	var prev := 0.0
	for i in n:
		var t := float(i) / float(RATE)
		var hp := raw[i] - prev * 0.78
		prev = raw[i]
		var rip := hp * exp(-t * 18.0) * (1.0 - exp(-t * 140.0)) * 0.52
		var snap := sin(TAU * lerpf(620.0, 190.0, clampf(t / 0.07, 0.0, 1.0)) * t) * exp(-t * 42.0) * 0.44
		var shimmer := (sin(TAU * 1046.5 * t) * 0.14 + sin(TAU * 1567.98 * t) * 0.10) * exp(-maxf(0.0, t - 0.02) * 14.0)
		out[i] = (rip + snap + shimmer) * 0.62
	return _pack_pcm(out)

func _build_deal() -> AudioStreamWAV:
	# Airy parchment card deal whoosh
	var dur := 0.115
	var n := roundi(dur * RATE)
	var raw := _noise(8104, n)
	var out := PackedFloat32Array()
	out.resize(n)
	var lp := 0.0
	for i in n:
		var t := float(i) / float(RATE)
		var p := t / dur
		var env := sin(PI * p) * exp(-t * 15.0)
		lp = lerpf(lp, raw[i], 0.28 + p * 0.22)
		var snap := sin(TAU * (420.0 + 380.0 * p) * t) * exp(-t * 36.0) * 0.15
		out[i] = (lp * 0.52 + snap) * env * 0.45
	return _pack_pcm(out)

func _build_hover() -> AudioStreamWAV:
	# Soft paper brush whisper
	var dur := 0.042
	var n := roundi(dur * RATE)
	var raw := _noise(8105, n)
	var out := PackedFloat32Array()
	out.resize(n)
	var lp := 0.0
	for i in n:
		var t := float(i) / float(RATE)
		var env := sin(PI * (t / dur))
		lp = lerpf(lp, raw[i], 0.25)
		out[i] = (lp * 0.22 + sin(TAU * 920.0 * t) * 0.06) * env * 0.25
	return _pack_pcm(out)

func _build_flip() -> AudioStreamWAV:
	# Crisp heavy card stock turn
	var dur := 0.11
	var n := roundi(dur * RATE)
	var raw := _noise(8106, n)
	var out := PackedFloat32Array()
	out.resize(n)
	var prev := 0.0
	for i in n:
		var t := float(i) / float(RATE)
		var hp := raw[i] - prev * 0.72
		prev = raw[i]
		var body := sin(TAU * lerpf(320.0, 560.0, t / dur) * t) * exp(-t * 35.0) * 0.34
		var flick := hp * exp(-t * 38.0) * 0.36
		out[i] = (body + flick) * 0.54
	return _pack_pcm(out)

func _build_charge_ssr() -> AudioStreamWAV:
	# 92-degree side-edge golden harp shimmer glissando (0.34s)
	var dur := 0.34
	var n := roundi(dur * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var notes := [523.25, 659.25, 783.99, 987.77, 1174.66, 1567.98]
	for i in n:
		var t := float(i) / float(RATE)
		var swell := clampf(t / 0.26, 0.0, 1.0)
		var s := 0.0
		for k in notes.size():
			var dt := t - float(k) * 0.042
			if dt < 0.0:
				continue
			var f: float = notes[k]
			var e := exp(-dt * 7.5) * (1.0 - exp(-dt * 180.0))
			s += (sin(TAU * f * dt) * 0.65 + sin(TAU * f * 2.0 * dt) * 0.22) * e
		# Subtle rising golden air swell
		s += sin(TAU * lerpf(440.0, 880.0, swell) * t) * swell * 0.14
		out[i] = s * 0.24 * (1.0 - maxf(0.0, (t - 0.28) / 0.06))
	return _pack_pcm(out)

func _build_crack_upgrade() -> AudioStreamWAV:
	# Crystalline frame crack + ascending golden breakthrough chord (0.48s)
	var dur := 0.48
	var n := roundi(dur * RATE)
	var raw := _noise(8107, n)
	var out := PackedFloat32Array()
	out.resize(n)
	var prev := 0.0
	var notes := [587.33, 880.0, 1174.66, 1760.0]
	for i in n:
		var t := float(i) / float(RATE)
		var hp := raw[i] - prev * 0.85
		prev = raw[i]
		# Sharp crystal snap at t=0.0 and t=0.055
		var crack := hp * (exp(-t * 58.0) * 0.65 + (exp(-(t - 0.055) * 48.0) * 0.45 if t > 0.055 else 0.0))
		var chime := 0.0
		for k in notes.size():
			var dt := t - 0.06 - float(k) * 0.045
			if dt < 0.0:
				continue
			var f: float = notes[k]
			var e := exp(-dt * 6.2) * (1.0 - exp(-dt * 220.0))
			chime += (sin(TAU * f * dt) + 0.35 * sin(TAU * f * 2.0 * dt) + 0.12 * sin(TAU * f * 3.0 * dt)) * e
		out[i] = (crack * 0.48 + chime * 0.22) * 0.68
	return _pack_pcm(out)

func _build_reveal_1() -> AudioStreamWAV:
	# 1★ Common: gentle warm woodblock tap
	var dur := 0.14
	var n := roundi(dur * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var t := float(i) / float(RATE)
		var e := exp(-t * 28.0) * (1.0 - exp(-t * 240.0))
		out[i] = (sin(TAU * 440.0 * t) * 0.65 + sin(TAU * 880.0 * t) * 0.22) * e * 0.38
	return _pack_pcm(out)

func _build_reveal_2() -> AudioStreamWAV:
	# 2★ Uncommon: fresh emerald two-note celesta chime (C5 -> E5)
	return _arpeggio([523.25, 659.25], 0.055, 0.26, 10.5, 0.36)

func _build_reveal_3() -> AudioStreamWAV:
	# 3★ Rare: sparkling sapphire tri-chime (D5 -> F#5 -> A5)
	return _arpeggio([587.33, 739.99, 880.0], 0.052, 0.38, 7.8, 0.42)

func _build_reveal_4() -> AudioStreamWAV:
	# 4★ Epic: resonant amethyst major-7th swell (F4, A4, C5, E5, A5)
	var dur := 0.56
	var n := roundi(dur * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var notes := [349.23, 440.0, 523.25, 659.25, 880.0]
	for i in n:
		var t := float(i) / float(RATE)
		var s := 0.0
		for k in notes.size():
			var dt := t - float(k) * 0.036
			if dt < 0.0:
				continue
			var f: float = notes[k]
			var e := exp(-dt * 5.2) * (1.0 - exp(-dt * 190.0))
			s += (sin(TAU * f * dt) * 0.65 + sin(TAU * f * 2.0 * dt) * 0.25 + sin(TAU * f * 3.0 * dt) * 0.08) * e
		var thump := sin(TAU * lerpf(160.0, 72.0, clampf(t / 0.10, 0.0, 1.0)) * t) * exp(-t * 24.0) * 0.42
		out[i] = clampf((s * 0.22 + thump * 0.45), -0.95, 0.95) * 0.72
	return _pack_pcm(out)

func _build_reveal_5() -> AudioStreamWAV:
	# 5★ Legendary: warm golden major-9th grand harp + bell bloom (C4, G4, C5, E5, G5, B5, D6)
	var dur := 0.92
	var n := roundi(dur * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var notes := [261.63, 392.00, 523.25, 659.25, 783.99, 987.77, 1174.66]
	for i in n:
		var t := float(i) / float(RATE)
		var s := 0.0
		for k in notes.size():
			var dt := t - float(k) * 0.032
			if dt < 0.0:
				continue
			var f: float = notes[k]
			var decay := 3.2 if k < 3 else 4.2
			var e := exp(-dt * decay) * (1.0 - exp(-dt * 200.0))
			var vibrato := 1.0 + 0.0025 * sin(TAU * 5.5 * dt)
			s += (sin(TAU * f * vibrato * dt) * 0.62
				+ sin(TAU * f * 2.0 * dt) * 0.24
				+ sin(TAU * f * 3.0 * dt) * 0.09) * e
		# Warm golden bass bloom
		var bloom := sin(TAU * lerpf(145.0, 65.4, clampf(t / 0.14, 0.0, 1.0)) * t) * exp(-t * 14.0) * 0.55
		# High bell sparkle tail
		var bell := sin(TAU * 2093.0 * t) * exp(-maxf(0.0, t - 0.08) * 5.5) * (1.0 if t > 0.08 else 0.0) * 0.14
		var tail_fade := clampf((dur - t) / 0.10, 0.0, 1.0)
		out[i] = clampf((s * 0.18 + bloom * 0.42 + bell), -0.95, 0.95) * tail_fade * 0.78
	return _pack_pcm(out)

func _build_new_stamp() -> AudioStreamWAV:
	# Tactile crimson wax seal stamp + bright little confirmation ping
	var dur := 0.19
	var n := roundi(dur * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var t := float(i) / float(RATE)
		var thump := sin(TAU * lerpf(190.0, 82.0, clampf(t / 0.055, 0.0, 1.0)) * t) * exp(-t * 34.0) * 0.52
		var ping_t := t - 0.025
		var ping := 0.0
		if ping_t > 0.0:
			ping = (sin(TAU * 1318.5 * ping_t) * 0.55 + sin(TAU * 1975.5 * ping_t) * 0.25) * exp(-ping_t * 16.0) * 0.34
		out[i] = (thump + ping) * 0.60
	return _pack_pcm(out)

func _build_receipt_soft() -> AudioStreamWAV:
	# Gentle collector journal parchment stamp (warm, never punishing)
	var dur := 0.22
	var n := roundi(dur * RATE)
	var raw := _noise(8108, n)
	var out := PackedFloat32Array()
	out.resize(n)
	var lp := 0.0
	for i in n:
		var t := float(i) / float(RATE)
		lp = lerpf(lp, raw[i], 0.18)
		var paper := lp * exp(-t * 24.0) * 0.24
		var tone := (sin(TAU * 392.0 * t) * 0.5 + sin(TAU * 523.25 * t) * 0.35) * exp(-t * 14.0) * 0.26
		out[i] = (paper + tone) * 0.48
	return _pack_pcm(out)

func _arpeggio(notes: Array, step: float, dur: float, decay: float, gain: float) -> AudioStreamWAV:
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
			var e := exp(-dt * decay) * (1.0 - exp(-dt * 210.0))
			s += (sin(TAU * f * dt) * 0.72 + sin(TAU * f * 2.0 * dt) * 0.22) * e
		out[i] = clampf(s * gain, -0.95, 0.95)
	return _pack_pcm(out)
