extends RefCounted
## Original synthesis for the optional scenery click. No mixer or gameplay state.
const MIX_RATE := 24000
const SAMPLE_COUNT := 3072 # 128 ms at 24 kHz.
static var _cached: AudioStreamWAV


static func stream() -> AudioStreamWAV:
	if _cached != null:
		return _cached

	var pcm := PackedByteArray()
	pcm.resize(SAMPLE_COUNT * 2)
	var phase := 0.0
	for i in SAMPLE_COUNT:
		var t := float(i) / float(MIX_RATE)
		# A quick pitch drop into the wood, then a smaller, softer rubber rebound.
		var rebound := (t - 0.038) / 0.020
		var hz := 206.0 + 101.0 * exp(-t / 0.010) + 64.0 * exp(-rebound * rebound)
		phase += TAU * hz / float(MIX_RATE)
		var attack := smoothstep(0.0, 0.0045, t)
		var tail := 1.0 - smoothstep(0.086, 0.127, t)
		var body := (sin(phase) + 0.16 * sin(phase * 2.01) * exp(-t / 0.025)) * exp(-t / 0.034)
		# A quiet, fast-decaying woody tap; no noise or bright lingering ring.
		var tap := (sin(TAU * 715.0 * t) + 0.36 * sin(TAU * 1027.0 * t)) * exp(-t / 0.007)
		var sample := attack * tail * (0.47 * body + 0.041 * tap)
		pcm.encode_s16(i * 2, clampi(roundi(sample * 32767.0), -32768, 32767))

	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = MIX_RATE
	wav.stereo = false
	wav.loop_mode = AudioStreamWAV.LOOP_DISABLED
	wav.data = pcm
	_cached = wav
	return _cached
