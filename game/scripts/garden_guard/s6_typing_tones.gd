extends AudioStreamPlayer
## S6 typing only. One short mono voice, no key codes, file I/O or input subscription.
## All four transients are synthesized here once per selected finish.
const RATE := 24000
const MIN_GAP_MS := 86
const LENGTH_MS := {"keyboard": 58, "paw": 68, "bubble": 76, "feather": 78}
var prepared := ""
var next_at := 0

func _init() -> void:
	max_polyphony = 1
	volume_db = -8.0

func tap(tone: String, target: StringName) -> void:
	var now := Time.get_ticks_msec()
	# Dropped, never enqueued. Do not steal an active voice or retrigger a held key.
	if now < next_at or playing or not LENGTH_MS.has(tone):
		return
	if prepared != tone:
		stream = build(tone)
		prepared = tone
	bus = target
	next_at = now + MIN_GAP_MS
	play()

static func build(tone: String) -> AudioStreamWAV:
	if not LENGTH_MS.has(tone):
		return null
	var frames := roundi(float(LENGTH_MS[tone]) * RATE / 1000.0)
	var pcm := PackedByteArray()
	pcm.resize(2 * frames)
	var noise := RandomNumberGenerator.new()
	noise.seed = 61425
	var low := 0.0
	var high := 0.0
	var phase := 0.0
	var air := 0.0
	var slope := 0.0
	for i in frames:
		var t := float(i) / RATE
		var x := float(i) / (frames - 1)
		var sample := noise.randf_range(-1.0, 1.0)
		low += .115 * (sample - low)
		high += .44 * (sample - high)
		var y := 0.0
		match tone:
			"keyboard":
				# A damped wooden bottom-out, then a much softer return.
				phase += TAU * (360.0 + 180.0 * exp(-t * 220.0)) / RATE
				y = (.33 * sin(phase) + .12 * sin(phase * 2.23) + .31 * high) * exp(-t * 110.0)
				if t > .017:
					var tail := t - .017
					y += (.16 * sin(TAU * 670.0 * tail) + .14 * high) * smoothstep(0.0, .002, tail) * exp(-tail * 114.0)
			"paw":
				# Rounded contact: low body, felt, no sharp high click.
				phase += TAU * (137.0 + 104.0 * exp(-t * 108.0)) / RATE
				y = (.43 * sin(phase) + .11 * sin(phase * 2.05) + .28 * low) * smoothstep(0.0, .004, t) * exp(-t * 61.0)
			"bubble":
				# One quick upward pitch bend, not a ringing notification.
				phase += TAU * (439.0 + 480.0 * smoothstep(0.0, .047, t)) / RATE
				y = (.28 * sin(phase) + .032 * sin(2.0 * phase)) * smoothstep(0.0, .006, t) * exp(-t * 42.0)
			"feather":
				# Soft brushed air with two overlapping strokes. No sustained note.
				var frequency := 640.0 + 925.0 * smoothstep(.10, .94, x)
				var f := 2.0 * sin(PI * frequency / RATE)
				air += f * slope
				slope += f * (low - air - .42 * slope)
				var brush := sin(PI*x) * (.70 + .30 * sin(TAU * x * 1.7))
				y = (.98 * air + .10 * (high - low)) * brush * exp(-x * 1.15)
		y *= smoothstep(0.0, .0015, t) * (1.0 - smoothstep(.69, 1.0, x))
		pcm.encode_s16(i * 2, roundi(clampf(y, -.60, .60) * 32767.0))
	var clip := AudioStreamWAV.new()
	clip.format = AudioStreamWAV.FORMAT_16_BITS
	clip.mix_rate = RATE
	clip.stereo = false
	clip.loop_mode = AudioStreamWAV.LOOP_DISABLED
	clip.data = pcm
	return clip
