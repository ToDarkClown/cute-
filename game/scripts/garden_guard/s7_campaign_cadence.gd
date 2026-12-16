extends RefCounted
## Original four-part farm cadence. Deterministic, one-shot, no samples, no game RNG.
## Each beat is [start, frequency, length, level, voice]. Seconds at real speed.
const RATE := 24000
const LOSS_SECONDS := 5.0
enum Voice { WOOD, REED, PLUCK, GLASS }
const WIN_KNOCK := [
	[0.000, 211.0, .128, .54, Voice.WOOD],
	[0.059, 485.0, .161, .37, Voice.WOOD],
	[0.091, 1291.0, .197, .075, Voice.GLASS],
]
const LOSS_KNOCK := [
	[0.000, 142.0, .235, .53, Voice.WOOD],
	[0.037, 332.0, .084, .14, Voice.WOOD],
	[0.135, 94.0, .243, .34, Voice.WOOD],
]
# "Home": a rising plucked G / B / D, then a bright, open G6.
const HOME := [
	[.082, 392.00, .392, .38, Voice.PLUCK],
	[.121, 196.00, .584, .24, Voice.REED],
	[.222, 493.88, .415, .35, Voice.PLUCK],
	[.359, 587.33, .423, .33, Voice.PLUCK],
	[.563, 196.00, .778, .23, Voice.REED],
	[.572, 392.00, .739, .22, Voice.PLUCK],
	[.583, 493.88, .777, .17, Voice.PLUCK],
	[.601, 783.99, .832, .34, Voice.GLASS],
	[.804, 659.26, .561, .13, Voice.GLASS],
]
# "Dusk": the same two timbres relax down a third, a low suspended answer.
const DUSK := [
	[.089, 440.00, .503, .31, Voice.PLUCK],
	[.130, 220.00, .564, .21, Voice.REED],
	[.316, 349.23, .519, .33, Voice.PLUCK],
	[.562, 146.83, .636, .26, Voice.REED],
	[.579, 293.66, .669, .31, Voice.PLUCK],
	[.621, 440.00, .538, .14, Voice.GLASS],
	# Let the first falling phrase breathe, then answer it. No loop, padded
	# silence, stretched sample or repeated impact in the five-second hold.
	[1.014, 220.00, 1.172, .155, Voice.REED],
	[1.136, 329.63, .673, .185, Voice.PLUCK],
	[1.511, 349.23, .710, .237, Voice.PLUCK],
	[1.574, 174.61, 1.018, .167, Voice.REED],
	[1.956, 392.00, .848, .176, Voice.GLASS],
	[2.208, 130.81, 1.168, .191, Voice.REED],
	[2.321, 261.63, .697, .214, Voice.PLUCK],
	[2.743, 329.63, .828, .165, Voice.PLUCK],
	[2.985, 220.00, .955, .155, Voice.REED],
	[3.048, 440.00, .886, .219, Voice.PLUCK],
	[3.488, 349.23, .765, .211, Voice.PLUCK],
	[3.864, 146.83, 1.136, .253, Voice.REED],
	[3.931, 293.66, 1.069, .245, Voice.PLUCK],
	[4.051, 440.00, .920, .104, Voice.GLASS],
	[4.242, 220.00, .758, .146, Voice.REED],
]
static var _clips := {}

# A wooden double tap, a skipping plucked phrase and one answering glass bell.
# Short enough to sit over the preparation music without becoming a second loop.
static func fair_arrival() -> AudioStreamWAV:
	if not _clips.has("fair"):
		_clips["fair"] = _render([
			[0.000, 262.0, .108, .29, Voice.WOOD],
			[0.038, 523.25, .246, .30, Voice.PLUCK],
			[0.151, 392.0, .094, .18, Voice.WOOD],
			[0.168, 659.26, .218, .24, Voice.PLUCK],
			[0.290, 783.99, .285, .28, Voice.PLUCK],
			[0.514, 659.26, .158, .16, Voice.REED],
			[0.645, 392.0, .342, .19, Voice.PLUCK],
			[0.651, 1046.50, .644, .24, Voice.GLASS],
			[0.770, 783.99, .428, .105, Voice.GLASS],
		], 1.30)
	return _clips["fair"]

static func streams(won: bool) -> Array:
	if not _clips.has(won):
		_clips[won] = [
			_render(WIN_KNOCK if won else LOSS_KNOCK, .30 if won else .39),
			_render(HOME if won else DUSK, 1.45 if won else LOSS_SECONDS)
		]
	return _clips[won]

static func _render(notes: Array, length: float) -> AudioStreamWAV:
	var samples := PackedFloat32Array()
	samples.resize(roundi(length * RATE))
	for note in notes:
		_add(samples, note[0], note[1], note[2], note[3], note[4])
	var pcm := PackedByteArray()
	pcm.resize(samples.size() * 2)
	for i in samples.size():
		pcm.encode_s16(i * 2, roundi(32767.0 * clampf(samples[i], -.97, .97)))
	var clip := AudioStreamWAV.new()
	clip.format = AudioStreamWAV.FORMAT_16_BITS
	clip.stereo = false
	clip.loop_mode = AudioStreamWAV.LOOP_DISABLED
	clip.mix_rate = RATE
	clip.data = pcm
	return clip

static func _add(dst: PackedFloat32Array, offset: float, hz: float, length: float, gain: float, voice: int) -> void:
	var start := roundi(offset * RATE)
	var count := mini(dst.size() - start, roundi(length * RATE))
	var attack := .002
	var decay := 4.5
	var harmonic := 2.01
	var colour := .32
	match voice:
		Voice.WOOD:
			attack = .0008
			decay = 6.5
			harmonic = 2.67
			colour = .50
		Voice.REED:
			attack = .058
			decay = 1.9
			colour = .15
		Voice.GLASS:
			attack = .007
			decay = 3.55
			harmonic = 3.014
			colour = .17
	for i in count:
		var t := float(i) / RATE
		var age := float(i) / count
		var phase := TAU * hz * t
		if voice == Voice.WOOD:
			phase += 3.4 * (1.0 - exp(-t * 193.0))
		var env := smoothstep(0.0, attack, t) * exp(-decay * age) * (1.0 - smoothstep(.65, 1.0, age))
		var upper := sin(phase * harmonic) + .24 * sin(phase * 4.17)
		dst[start + i] += gain * env * (sin(phase) + colour * exp(-age * 9.0) * upper)
