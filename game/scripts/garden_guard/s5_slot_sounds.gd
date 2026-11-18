extends RefCounted
## Original chip tones and coin transients for the cabinet. Times are seconds.
# Open with the cabinet's alert, then score-count percussion and a held chord.
# Fruit cabinet demonstrations: https://www.bilibili.com/video/BV1GGR8YUEUo/
# and https://www.bilibili.com/video/BV1k3RbY8ER9/
const RATE = 22050
const CUES = {
	"coin": [[0.0, .10, 1450.0, .43, "coin"], [.034, .11, 2130.0, .38, "coin"]],
	"coin_count": [[0.0, .044, 1260.0, .46, "coin"], [.011, .033, 2040.0, .29, "coin"]],
	"award_fly": [[0.0, .17, 420.0, .40, "siren"], [.13, .07, 910.0, .23, "bell"]],
	"train_move": [[0.0, .16, 112.0, .60, "impact"], [.046, .105, 283.0, .31, "brass"]],
	"refund": [[0.0, .075, 1120.0, .30, "coin"], [.036, .075, 760.0, .29, "coin"]],
	"start": [[0.0, .07, 187.0, .50, "body"], [.055, .08, 468.0, .28, "chip"], [.115, .08, 698.0, .29, "chip"]],
	"fruit_start": [[0.0, .16, 87.0, .80, "impact"], [.04, .17, 390.0, .51, "brass"], [.12, .22, 520.0, .44, "bell"]],
	"tick": [[0.0, .044, 620.0, .61, "chip"], [.012, .026, 140.0, .29, "kick"], [.030, .029, 1000.0, .26, "chip"]],
	"reel_stop": [[0.0, .085, 125.0, .53, "body"], [.013, .042, 541.0, .28, "coin"]],
	"lamp_stop": [[0.0, .22, 77.0, .88, "impact"], [0.0, .10, 190.0, .48, "snare"], [.028, .17, 620.0, .58, "brass"]],
	"gift": [[0.0, .12, 145.0, .46, "kick"], [.02, .10, 760.0, .47, "brass"], [.12, .18, 1140.0, .49, "bell"]],
	"miss": [[0.0, .09, 391.99, .30, "chip"], [.085, .14, 293.66, .29, "chip"]],
	"win": [[0.0, .12, 523.25, .40, "chip"], [.09, .12, 659.25, .40, "chip"],
		[.18, .14, 783.99, .39, "chip"], [.29, .30, 1046.50, .38, "chip"],
		[.29, .31, 523.25, .20, "body"], [.39, .21, 1600.0, .25, "coin"], [.48, .22, 2220.0, .25, "coin"]],
	"jackpot": [[0.0, .12, 523.25, .40, "chip"], [.09, .11, 659.25, .42, "chip"],
		[.18, .11, 783.99, .43, "chip"], [.27, .14, 1046.50, .44, "chip"], [.38, .14, 1318.51, .42, "chip"],
		[.49, .33, 1567.98, .37, "chip"], [.49, .40, 783.99, .25, "body"], [.49, .33, 1046.50, .20, "chip"],
		[.57, .22, 1710.0, .23, "coin"], [.68, .22, 2140.0, .26, "coin"], [.78, .27, 2660.0, .24, "coin"]],
	"fruit_special": [[0.0, .24, 174.0, .58, "kick"], [.025, .32, 495.0, .55, "siren"],
		[.36, .18, 660.0, .46, "bell"], [.48, .21, 498.0, .39, "bell"]],
	"fruit_win": [[0.0, .20, 94.0, .81, "impact"], [.015, .16, 523.25, .62, "brass"],
		[.16, .16, 659.25, .55, "brass"], [.32, .17, 783.99, .58, "brass"], [.32, .11, 206.0, .35, "snare"],
		[.49, .37, 1046.50, .57, "brass"], [.49, .35, 523.25, .32, "bell"],
		[.58, .20, 1905.0, .38, "coin"], [.69, .23, 2330.0, .37, "coin"]],
	"fruit_jackpot_25": [[0.0, .23, 84.0, .86, "impact"], [.025, .34, 590.0, .61, "siren"],
		[.34, .19, 523.25, .42, "brass"], [.50, .19, 659.25, .48, "brass"], [.66, .22, 783.99, .52, "brass"],
		[.66, .13, 188.0, .43, "snare"], [.86, .21, 135.0, .62, "kick"],
		[.86, .75, 1046.50, .55, "brass"], [.86, .65, 659.25, .33, "bell"],
		[.98, .23, 1450.0, .51, "coin"], [1.13, .20, 1920.0, .46, "coin"], [1.28, .29, 2480.0, .44, "coin"]],
	"fruit_jackpot_50": [[0.0, .26, 74.0, .93, "impact"], [.023, .40, 555.0, .67, "siren"],
		[.38, .17, 206.0, .48, "snare"], [.41, .18, 590.0, .51, "brass"], [.57, .18, 740.0, .54, "brass"],
		[.72, .20, 880.0, .56, "brass"], [.88, .24, 1175.0, .53, "brass"],
		[1.12, .23, 125.0, .70, "kick"], [1.12, .88, 1480.0, .53, "brass"],
		[1.12, .76, 587.0, .41, "bell"], [1.12, .64, 880.0, .32, "brass"],
		[1.23, .35, 1690.0, .49, "coin"], [1.40, .30, 2230.0, .46, "coin"], [1.59, .37, 2600.0, .40, "coin"]],
	"fruit_jackpot": [[0.0, .30, 66.0, .96, "impact"], [.012, .15, 205.0, .49, "snare"],
		[.018, .43, 570.0, .67, "siren"], [.46, .29, 760.0, .61, "siren"],
		[.69, .22, 142.0, .61, "kick"], [.71, .20, 523.25, .59, "brass"], [.87, .20, 659.25, .58, "brass"],
		[1.03, .19, 783.99, .60, "brass"], [1.03, .16, 190.0, .43, "snare"],
		[1.20, .22, 1046.50, .62, "brass"], [1.40, .28, 1318.51, .59, "brass"],
		[1.64, .31, 120.0, .72, "kick"], [1.64, .17, 195.0, .50, "snare"],
		[1.64, 1.14, 1567.98, .61, "brass"], [1.64, .92, 1046.50, .40, "brass"],
		[1.64, .93, 783.99, .35, "bell"], [1.64, .72, 261.63, .32, "brass"],
		[1.77, .38, 1600.0, .51, "coin"], [1.93, .40, 2140.0, .50, "coin"],
		[2.08, .36, 2480.0, .48, "coin"], [2.23, .43, 1960.0, .47, "coin"],
		[2.38, .31, 2650.0, .43, "coin"], [2.52, .52, 2870.0, .46, "bell"]],
	"train_step": [[0.0, .16, 95.0, .78, "impact"], [.025, .12, 490.0, .52, "brass"]],
	"fruit_train": [[0.0, .22, 76.0, .93, "impact"], [.03, .35, 360.0, .68, "brass"],
		[.14, .24, 470.0, .55, "brass"], [.32, .21, 83.0, .75, "impact"], [.38, .26, 470.0, .60, "brass"],
		[.65, .20, 97.0, .72, "impact"], [.69, .24, 588.0, .57, "brass"], [.92, .20, 132.0, .66, "impact"],
		[.96, .64, 760.0, .64, "brass"], [.96, .48, 380.0, .48, "brass"], [1.10, .23, 1550.0, .55, "coin"],
		[1.32, .28, 2290.0, .57, "coin"], [1.55, .39, 2570.0, .51, "bell"]],
	"fruit_small_triple": [[0.0, .23, 89.0, .89, "impact"], [.02, .28, 494.0, .63, "brass"],
		[.28, .20, 103.0, .77, "impact"], [.30, .28, 659.0, .62, "brass"], [.57, .22, 121.0, .74, "impact"],
		[.58, .52, 988.0, .65, "brass"], [.58, .51, 494.0, .39, "bell"],
		[.84, .34, 1720.0, .56, "coin"], [1.13, .40, 2310.0, .49, "bell"]],
	"fruit_large_triple": [[0.0, .27, 70.0, .97, "impact"], [.02, .33, 460.0, .66, "siren"],
		[.36, .24, 84.0, .83, "impact"], [.36, .36, 615.0, .69, "brass"],
		[.73, .28, 94.0, .83, "impact"], [.73, .38, 920.0, .71, "brass"], [.85, .24, 205.0, .58, "snare"],
		[1.10, .31, 65.0, .92, "impact"], [1.10, .83, 1228.0, .64, "brass"], [1.10, .78, 616.0, .45, "brass"],
		[1.25, .28, 1500.0, .57, "coin"], [1.51, .31, 2011.0, .53, "coin"], [1.77, .43, 2750.0, .52, "bell"]],
	"fruit_super": [[0.0, .37, 59.0, 1.08, "impact"], [.016, .20, 188.0, .53, "snare"],
		[.018, .50, 410.0, .74, "siren"], [.37, .27, 66.0, .85, "impact"], [.48, .43, 610.0, .76, "siren"],
		[.84, .30, 71.0, .96, "impact"], [.86, .23, 440.0, .66, "brass"], [1.04, .23, 554.0, .69, "brass"],
		[1.20, .22, 208.0, .50, "snare"], [1.21, .23, 660.0, .73, "brass"], [1.39, .25, 880.0, .73, "brass"],
		[1.58, .34, 65.0, 1.06, "impact"], [1.60, .32, 1760.0, .71, "brass"], [1.60, .35, 880.0, .52, "brass"],
		[2.00, .45, 56.0, 1.05, "impact"], [2.02, 1.40, 1760.0, .65, "brass"], [2.02, 1.04, 1319.0, .44, "brass"],
		[2.02, 1.20, 440.0, .45, "brass"], [2.09, .39, 1710.0, .62, "coin"], [2.29, .37, 1990.0, .58, "coin"],
		[2.47, .42, 2470.0, .60, "coin"], [2.65, .24, 73.0, .69, "impact"], [2.78, .42, 2680.0, .56, "coin"],
		[3.01, .38, 2110.0, .59, "coin"], [3.23, .63, 2810.0, .56, "bell"]],
}
var streams: Dictionary = {}

func clip(cue: String) -> AudioStreamWAV:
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
		var noise := 2351 + offset
		for i in range(length):
			var phase := i * phase_step
			var progress := float(i) / length
			var envelope := minf(1.0, i / 60.0) * pow(1.0 - progress, 1.6)
			var wave := sin(phase)
			match note[4]:
				"chip":
					wave = .72 * wave + .19 * sin(phase * 3.0) + .09 * sin(phase * 5.0)
				"coin":
					wave = .49 * wave + .34 * sin(phase * 1.47) + .17 * sin(phase * 2.63)
					envelope *= exp(-progress * 5.0)
				"body":
					wave = .75 * sin(phase * (1.0 - progress * .26)) + .25 * sin(phase * 2.0)
				"brass":
					phase += .12 * sin(i * TAU * 6.7 / RATE)
					wave = .59 * sin(phase) + .20 * sin(2 * phase) + .13 * sin(3 * phase) + .08 * sin(5 * phase)
					envelope = minf(i / 200.0, 1.0) * minf((1.0 - progress) * 4.0, 1.0) * (1.0 - .55 * progress)
				"siren":
					phase *= 1.0 + progress * .56
					wave = .68 * sin(phase) + .23 * sin(phase * 3.0) + .09 * sin(phase * 5.0)
					envelope = minf(i / 145.0, 1.0) * minf((1.0 - progress) * 6.0, 1.0)
				"bell":
					wave = .55 * wave + .29 * sin(phase * 2.76) * exp(-2.0 * progress) + .16 * sin(phase * 4.05)
				"kick":
					wave = sin(phase + 11.0 * (1.0 - exp(-17.0 * progress)))
					envelope *= exp(-3.0 * progress)
				"impact":
					phase += 12.0 * (1.0 - exp(-15.0 * progress))
					wave = .65 * sin(phase) + .24 * sin(phase * 2.04) + .11 * sin(phase * 3.7)
					envelope = minf(i / 48.0, 1.0) * exp(-5.5 * progress) * (1.0 - progress)
				"snare":
					noise = (noise * 48271) % 2147483647
					wave = .83 * (noise / 1073741824.0 - 1.0) + .17 * wave
					envelope *= exp(-4.5 * progress)
			samples[offset + i] += wave * envelope * note[3]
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
