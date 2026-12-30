extends RefCounted
## M18 Procedural Abstract SFX Packs (100% original 16-bit PCM AudioStreamWAV).
## Zero third-party audio dependencies; instant generation and static caching.

const SAMPLE_RATE := 22050
static var _cache: Dictionary = {}


static func _pack_pcm(samples: PackedFloat32Array) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in samples.size():
		var v := clampi(roundi(samples[i] * 32767.0), -32767, 32767)
		bytes.encode_s16(i * 2, v)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = bytes
	return wav


static func _build_muyu(variant: int) -> AudioStreamWAV:
	var dur := 0.13
	var n := int(SAMPLE_RATE * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var f0 := 560.0 + float(variant) * 34.0
	var f1 := f0 * 1.98
	var f2 := f0 * 3.12
	for i in n:
		var t := float(i) / float(SAMPLE_RATE)
		var env := exp(-t * 28.0) * minf(1.0, t / 0.002)
		var knock := exp(-t * 180.0) * sin(TAU * 1850.0 * t) * 0.42
		var body := sin(TAU * f0 * t) * 0.65 + sin(TAU * f1 * t) * 0.25 + sin(TAU * f2 * t) * 0.10
		out[i] = clampf((body * env + knock) * 0.78, -0.95, 0.95)
	return _pack_pcm(out)


static func _build_keyboard(variant: int) -> AudioStreamWAV:
	var dur := 0.085
	var n := int(SAMPLE_RATE * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4091 + variant * 137
	var click_f := 3100.0 + float(variant) * 260.0
	var thock_f := 390.0 + float(variant) * 28.0
	for i in n:
		var t := float(i) / float(SAMPLE_RATE)
		var click_env := exp(-t * 240.0)
		var click := (sin(TAU * click_f * t) * 0.55 + rng.randf_range(-1.0, 1.0) * 0.45) * click_env
		var t2 := maxf(0.0, t - 0.012)
		var thock := (sin(TAU * thock_f * t2) * 0.65 + rng.randf_range(-0.3, 0.3)) * exp(-t2 * 95.0) * (1.0 if t >= 0.012 else 0.0)
		out[i] = clampf((click * 0.85 + thock * 0.55) * 0.82, -0.95, 0.95)
	return _pack_pcm(out)


static func _build_cartoon(variant: int) -> AudioStreamWAV:
	var dur := 0.165
	var n := int(SAMPLE_RATE * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var base_f := 250.0 + float(variant) * 45.0
	var phase := 0.0
	for i in n:
		var t := float(i) / float(SAMPLE_RATE)
		var p := t / dur
		var freq := base_f + p * 410.0 + sin(TAU * 24.0 * t) * (110.0 * (1.0 - p * 0.5))
		phase += TAU * freq / float(SAMPLE_RATE)
		var env := sin(minf(1.0, t / 0.008) * PI * 0.5) * exp(-t * 14.0)
		out[i] = clampf((sin(phase) * 0.78 + sin(phase * 2.0) * 0.22) * env * 0.75, -0.95, 0.95)
	return _pack_pcm(out)


static func stream_for(pack_id: String, seed_index: int = 0) -> AudioStreamWAV:
	if pack_id.is_empty():
		return null
	var v := posmod(seed_index, 3)
	var key := "%s:%d" % [pack_id, v]
	if _cache.has(key):
		return _cache[key]
	var wav: AudioStreamWAV = null
	match pack_id:
		"m18_sfx_muyu": wav = _build_muyu(v)
		"m18_sfx_keyboard": wav = _build_keyboard(v)
		"m18_sfx_cartoon": wav = _build_cartoon(v)
		_: return null
	_cache[key] = wav
	return wav
