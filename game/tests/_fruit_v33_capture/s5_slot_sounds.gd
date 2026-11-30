extends RefCounted
## Original chip tones and coin transients for the cabinet. Times are seconds.
const RATE = 22050
const FRUIT_SPIN = preload("res://assets/audio/s5/fruit_machine_v3/01_spin_accelerate_decelerate.wav")
const FRUIT_DRAW = preload("res://assets/audio/s5/fruit_machine_v3/02_bonus_hit_flash.wav")
const FRUIT_AWARDS = [
	[preload("res://assets/audio/s5/fruit_machine_v3/03a_bonus_1_spawn.wav"),
		preload("res://assets/audio/s5/fruit_machine_v3/03b_bonus_1_travel.wav"),
		preload("res://assets/audio/s5/fruit_machine_v3/03c_bonus_1_hit.wav")],
	[preload("res://assets/audio/s5/fruit_machine_v3/04a_bonus_2_spawn.wav"),
		preload("res://assets/audio/s5/fruit_machine_v3/04b_bonus_2_travel.wav"),
		preload("res://assets/audio/s5/fruit_machine_v3/04c_bonus_2_hit.wav")],
]
const FRUIT_WIN = preload("res://assets/audio/s5/fruit_machine_v3/05_win_jingle.wav")
const CUES = {
	"coin": [[0.0, .10, 1450.0, .43, "coin"], [.034, .11, 2130.0, .38, "coin"]],
	"coin_count": [[0.0, .044, 1260.0, .46, "coin"], [.011, .033, 2040.0, .29, "coin"]],
	"refund": [[0.0, .075, 1120.0, .30, "coin"], [.036, .075, 760.0, .29, "coin"]],
	"start": [[0.0, .07, 187.0, .50, "body"], [.055, .08, 468.0, .28, "chip"], [.115, .08, 698.0, .29, "chip"]],
	"tick": [[0.0, .044, 620.0, .61, "chip"], [.012, .026, 140.0, .29, "kick"], [.030, .029, 1000.0, .26, "chip"]],
	"reel_stop": [[0.0, .085, 125.0, .53, "body"], [.013, .042, 541.0, .28, "coin"]],
	"reel_line_start": [[0.0, .064, 535.0, .31, "sweep"]],
	"reel_cell_hit": [[0.0, .068, 785.0, .29, "coin"], [0.0, .038, 235.0, .22, "body"]],
	"reel_line_complete": [[0.0, .081, 933.0, .37, "bell"], [0.0, .057, 184.0, .28, "body"]],
	"reel_intersection": [[0.0, .09, 100.0, .41, "kick"], [.015, .085, 1190.0, .33, "coin"]],
	"reel_coin_burst": [[0.0, .067, 1020.0, .37, "coin"], [.032, .079, 1550.0, .31, "coin"]],
	"reel_coin_collect": [[0.0, .073, 1660.0, .38, "coin"], [.027, .06, 2020.0, .28, "coin"]],
	"reel_confirm": [[0.0, .085, 350.0, .33, "body"]],
	"reel_win_small": [[0.0, .16, 783.99, .44, "bell"]],
	"reel_win_double": [[0.0, .14, 659.25, .41, "chip"], [.067, .21, 987.77, .40, "bell"],
		[.067, .19, 493.88, .19, "body"]],
	"reel_win_big": [[0.0, .12, 523.25, .37, "chip"], [.085, .12, 659.25, .36, "chip"],
		[.17, .13, 783.99, .38, "bell"], [.26, .29, 1046.5, .44, "bell"],
		[.26, .28, 523.25, .25, "body"], [.26, .25, 659.25, .19, "chip"]],
	"reel_win_super": [[0.0, .15, 392.0, .38, "body"], [0.0, .17, 783.99, .37, "chip"],
		[.10, .14, 987.77, .38, "chip"], [.19, .16, 1174.66, .40, "bell"],
		[.29, .17, 1567.98, .41, "bell"], [.49, .32, 1174.66, .38, "bell"],
		[.49, .33, 987.77, .21, "chip"], [.49, .33, 392.0, .26, "body"]],
	"reel_win_full_board": [[0.0, .23, 196.0, .43, "body"], [0.0, .12, 587.33, .35, "chip"],
		[.12, .16, 783.99, .35, "chip"], [.23, .15, 1046.50, .38, "bell"],
		[.33, .17, 1174.66, .36, "bell"], [.45, .18, 1567.98, .40, "bell"],
		[.60, .40, 1567.98, .42, "bell"], [.60, .38, 1174.66, .25, "chip"],
		[.60, .38, 987.77, .22, "chip"], [.60, .40, 392.0, .29, "body"]],
	"lamp_stop": [[0.0, .16, 1190.0, .48, "cabinet"], [0.0, .12, 595.0, .20, "bell"]],
	"miss": [[0.0, .09, 391.99, .30, "chip"], [.085, .14, 293.66, .29, "chip"]],
	# 中奖但没赚到 / 收支持平：金币确实到账，所以有金属声，但不给庆祝旋律。
	"payout_short": [[0.0, .085, 622.25, .34, "coin"], [.062, .10, 466.16, .26, "coin"]],
	"payout_even": [[0.0, .09, 659.25, .32, "coin"], [.055, .085, 659.25, .22, "coin"]],
	"win": [[0.0, .12, 523.25, .40, "chip"], [.09, .12, 659.25, .40, "chip"],
		[.18, .14, 783.99, .39, "chip"], [.29, .30, 1046.50, .38, "chip"],
		[.29, .31, 523.25, .20, "body"], [.39, .21, 1600.0, .25, "coin"], [.48, .22, 2220.0, .25, "coin"]],
	"jackpot": [[0.0, .12, 523.25, .40, "chip"], [.09, .11, 659.25, .42, "chip"],
		[.18, .11, 783.99, .43, "chip"], [.27, .14, 1046.50, .44, "chip"], [.38, .14, 1318.51, .42, "chip"],
		[.49, .33, 1567.98, .37, "chip"], [.49, .40, 783.99, .25, "body"], [.49, .33, 1046.50, .20, "chip"],
		[.57, .22, 1710.0, .23, "coin"], [.68, .22, 2140.0, .26, "coin"], [.78, .27, 2660.0, .24, "coin"]],
	"fruit_special": [[0.0, .14, 1190.0, .44, "bell"], [.14, .23, 795.0, .36, "cabinet"]],
}
# The generated streams are immutable and keyed by the fixed cue list.
static var streams: Dictionary = {}

func clip(cue: String) -> AudioStreamWAV:
	if cue == "fruit_win":
		return FRUIT_WIN
	if not streams.has(cue):
		streams[cue] = synthesize(CUES[cue])
	return streams[cue]

func synthesize(notes: Array) -> AudioStreamWAV:
	var sample_count := 0
	for note in notes:
		sample_count = maxi(sample_count, ceili((note[0] + note[1]) * RATE))
	var samples := PackedFloat32Array()
	samples.resize(sample_count)
	for note in notes:
		var offset := int(note[0] * RATE)
		var length := int(note[1] * RATE)
		var phase_step: float = TAU * note[2] / RATE
		var gain: float = note[3]
		var voice: String = note[4]
		for i in range(length):
			var phase := i * phase_step
			var progress := float(i) / length
			var envelope := minf(1.0, i / 60.0) * pow(1.0 - progress, 1.6)
			var wave := sin(phase)
			match voice:
				"chip":
					wave = .72 * wave + .19 * sin(phase * 3.0) + .09 * sin(phase * 5.0)
				"sweep":
					var glide := phase * (1.0 + progress * .65)
					wave = .63 * sin(glide) + .26 * sin(glide * 2.16) + .11 * sin(glide * 3.51)
				"coin":
					wave = .49 * wave + .34 * sin(phase * 1.47) + .17 * sin(phase * 2.63)
					envelope *= exp(-progress * 5.0)
				"body":
					wave = .75 * sin(phase * (1.0 - progress * .26)) + .25 * sin(phase * 2.0)
				"cabinet":
					wave = .74 * sin(phase) + .20 * sin(phase * 3.0) + .06 * sin(phase * 5.0)
					envelope = minf(i / 90.0, 1.0) * minf((1.0 - progress) * 5.0, 1.0) * (1.0 - .38 * progress)
				"bell":
					wave = .55 * wave + .29 * sin(phase * 2.76) * exp(-2.0 * progress) + .16 * sin(phase * 4.05)
				"kick":
					wave = sin(phase + 11.0 * (1.0 - exp(-17.0 * progress)))
					envelope *= exp(-3.0 * progress)
			samples[offset + i] += wave * envelope * gain
	var pcm := PackedByteArray()
	pcm.resize(sample_count * 2)
	for i in range(sample_count):
		var sample := samples[i]
		if absf(sample) > .74:
			sample = signf(sample) * (.74 + .23 * tanh((absf(sample) - .74) / .23))
		pcm.encode_s16(i * 2, roundi(sample * 32767.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.data = pcm
	return stream
