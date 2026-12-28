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
	"dry_latch": [[0.0, .064, 146.0, .28, "body"]],
	# 派奖完成：一段很短的上行双音，小奖用亮铃、大奖多一个低音底。
	"award_done": [[0.0, .10, 1046.50, .24, "bell"], [.07, .13, 1567.98, .20, "bell"]],
	"award_done_big": [[0.0, .12, 783.99, .26, "bell"], [.08, .13, 1046.50, .24, "bell"],
		[.16, .30, 1567.98, .26, "bell"], [.16, .28, 392.00, .18, "body"]],
	"hit_small_triple": [[0.0, .078, 224.0, .46, "kick"], [.035, .14, 654.0, .25, "bell"]],
	"hit_large_triple": [[0.0, .18, 144.0, .40, "cabinet"], [.048, .20, 432.0, .28, "bell"]],
	"hit_super": [[0.0, .084, 392.0, .26, "body"], [.021, .16, 990.0, .28, "bell"]],
	# 方案 A 叠加打击感音色：不改动已有冻结 WAV，只在现有音轨上增添层次与爽感。
	"hit_climb": [[0.0, .09, 880.0, .26, "bell"], [.012, .07, 1760.0, .14, "coin"]],
	"hit_heavy": [[0.0, .18, 128.0, .44, "kick"], [.018, .22, 1046.50, .28, "bell"], [.04, .24, 1567.98, .18, "bell"]],
	"slam_x2": [[0.0, .32, 108.0, .52, "kick"], [.015, .18, 196.0, .34, "body"],
		[.02, .38, 523.25, .24, "brass"], [.035, .40, 783.99, .24, "brass"],
		[.05, .44, 1046.50, .30, "bell"], [.065, .46, 1567.98, .26, "bell"]],
	"climax_boom": [[0.0, .38, 98.0, .46, "kick"], [.015, .26, 261.63, .22, "body"],
		[.03, .36, 1046.50, .24, "bell"], [.06, .42, 1567.98, .24, "bell"], [.09, .45, 2093.0, .18, "coin"]],
	"wallet_ding": [[0.0, .075, 1567.98, .26, "coin"], [.018, .09, 2093.0, .22, "bell"]],
	# T1 小奖专属轻脆亮音：清甜铃 coin 质感，绝不带低音重击，保持和大奖的听觉落差。
	"small_spark": [[0.0, .07, 1174.66, .20, "bell"], [.028, .10, 1567.98, .22, "coin"]],
	"small_wallet": [[0.0, .065, 1396.91, .18, "coin"], [.016, .07, 1760.0, .15, "bell"]],
	# 摇杆老虎机 C+B 融合精修专属合成音色（纯程序合成，零新增 WAV 资产）。
	"reel_tease_tick": [[0.0, .062, 520.0, .26, "chip"], [.012, .052, 1040.0, .14, "bell"]],
	"reel_tease_hot": [[0.0, .085, 112.0, .34, "kick"], [.008, .065, 620.0, .28, "chip"], [.02, .06, 1240.0, .16, "bell"]],
	"reel_charge_arc": [[0.0, .075, 680.0, .26, "sweep"], [.018, .065, 1360.0, .16, "coin"]],
	"reel_orb_launch": [[0.0, .18, 360.0, .34, "sweep"], [.03, .16, 720.0, .24, "sweep"]],
	"reel_orb_slam": [[0.0, .36, 94.0, .54, "kick"], [.014, .22, 196.0, .34, "body"],
		[.02, .38, 523.25, .24, "brass"], [.038, .42, 783.99, .24, "brass"],
		[.056, .46, 1046.5, .30, "bell"], [.076, .48, 1567.98, .26, "bell"]],
	"reel_tier_bump": [[0.0, .15, 128.0, .42, "kick"], [.016, .19, 880.0, .30, "bell"], [.042, .24, 1318.51, .28, "bell"]],
	"reel_double_pop": [[0.0, .13, 659.25, .34, "bell"], [.052, .15, 783.99, .34, "bell"],
		[.105, .26, 1046.50, .40, "bell"], [.105, .20, 392.00, .20, "body"], [.14, .15, 1567.98, .22, "coin"]],
}
# The generated streams are immutable and keyed by the fixed cue list.
static var streams: Dictionary = {}
## 第四阶段：长音轨在构建期用同一份合成代码预生成，运行期只做一次文件读取。
## 这样首次触发的发声路径不再有逐样本合成，音色仍是逐字节相同的同一份结果。
## 末尾保留斜杠：素材校验只要求「指向文件」的路径必须存在。
const GENERATED := "res://assets/audio/s5/fruit_machine_v3/"
static var generated: Dictionary = {}

func clip(cue: String) -> AudioStreamWAV:
	if cue == "fruit_win":
		return FRUIT_WIN
	if cue == "fruit_victory":
		return victory()
	if not streams.has(cue):
		streams[cue] = synthesize(CUES[cue])
	return streams[cue]

## 胜利曲：优先读预生成的 WAV；资源缺失时退回实时合成，
## 宁可回到第三阶段那次卡顿，也不能让大奖没声音。
func victory() -> AudioStreamWAV:
	if generated.has("fruit_victory"):
		return generated["fruit_victory"]
	var stream := pregenerated("fruit_victory", false)
	if stream == null:
		stream = fruit_victory()
	generated["fruit_victory"] = stream
	return stream

## 开火车的整段音轨：`count` 与 `train` 唯一决定落点，所以按它们缓存。
## 找不到预生成文件时退回 `train_run()`，落点仍然与灯位时间轴一致。
func train_track(count: int, train: bool, landings: PackedFloat32Array) -> AudioStreamWAV:
	var key := "%s_%02d" % ["train" if train else "super", count]
	if generated.has(key):
		return generated[key]
	var stream := pregenerated("train/" + key, false)
	if stream == null:
		stream = train_run(landings)
	generated[key] = stream
	return stream

func pregenerated(name: String, remember: bool = true) -> AudioStreamWAV:
	if remember and generated.has(name):
		return generated[name]
	var location := GENERATED + name + ".wav"
	var stream: AudioStreamWAV = load(location) as AudioStreamWAV if ResourceLoader.exists(location) else null
	if remember:
		generated[name] = stream
	return stream

## Original major-key fanfare, with brass calls, a snare build and a full-band final chord.
func fruit_victory() -> AudioStreamWAV:
	const BEAT := .425
	var notes: Array = []
	# Entries are beat, length in beats and MIDI note.
	for lead in [[0.0, .68, 67], [.75, .23, 67], [1.0, .91, 72], [2.0, .7, 76],
			[2.75, .23, 76], [3.0, .85, 79], [4.0, .72, 81], [4.75, .24, 79],
			[5.0, .84, 77], [6.0, .45, 74], [6.5, .45, 79], [7.0, .42, 83], [8.0, 2.05, 84]]:
		notes.append([lead[0] * BEAT, lead[1] * BEAT, midi_frequency(lead[2]), .43, "brass"])
	for chord in [[0.0, .72, [36, 48, 60, 64]], [1.0, .9, [36, 55, 64, 67]],
			[2.0, .72, [36, 55, 60, 67]], [3.0, .9, [40, 52, 60, 72]],
			[4.0, .72, [41, 53, 65, 72]], [5.0, .82, [41, 53, 60, 69]],
			[6.0, .88, [43, 55, 65, 71]], [7.0, .48, [43, 55, 62, 77]],
			[8.0, 2.05, [36, 48, 60, 64, 67, 72]]]:
		for pitch: int in chord[2]:
			notes.append([chord[0] * BEAT, chord[1] * BEAT, midi_frequency(pitch),
				.24 if pitch < 48 else .13, "cabinet" if pitch < 60 else "brass"])
	for beat in [0.0, 1.0, 2.0, 3.0, 4.0, 5.0, 6.0, 8.0]:
		notes.append([beat * BEAT, .16, 84.0, .37, "kick"])
	for beat in [1.0, 3.0, 5.0, 6.5, 6.75, 7.0, 7.25, 7.5, 7.75]:
		notes.append([beat * BEAT, .12, 186.0, .25, "snare"])
	notes.append([8.0 * BEAT, .57, 4110.0, .26, "snare"])
	notes.append([8.0 * BEAT, .77, midi_frequency(96), .20, "bell"])
	return synthesize(notes)

static func midi_frequency(pitch: int) -> float:
	return 440.0 * pow(2.0, (pitch - 69) / 12.0)

## Build one playback stream from the picture's landing times. The motor stays
## under the wheels and the hit at each landing never restarts the phase player.
func train_run(landings: PackedFloat32Array) -> AudioStreamWAV:
	var end := landings[-1]
	var notes: Array = [[0.0, end + .24, 62.0, .17, "cabinet"],
		[0.0, .15, 92.0, .28, "kick"], [end + .15, .18, 109.0, .22, "body"]]
	var previous := 0.0
	for landing in landings:
		notes.append([lerpf(previous, landing, .53), .064, 98.0, .29, "kick"])
		notes.append([landing, .089, 177.0, .27, "body"])
		previous = landing
	var result := synthesize(notes)
	var data := result.data
	var hit: AudioStreamWAV = FRUIT_AWARDS[1][2]
	var source := hit.data
	# Keep the original attack intact and fade its tail before the next car.
	if hit.format == AudioStreamWAV.FORMAT_16_BITS and not hit.stereo:
		var count := mini(floori(.16 * RATE), floori(float(source.size()) * RATE / (2.0 * hit.mix_rate)))
		for index in range(landings.size()):
			var offset := int(landings[index] * RATE)
			for i in range(count):
				var read_at := floori(float(i) * hit.mix_rate / RATE) * 2
				var write_at := (offset + i) * 2
				var accent := source.decode_s16(read_at) * (1.0 - smoothstep(.58, 1.0, float(i) / count))
				var mixed := (data.decode_s16(write_at) + accent) / 32768.0
				if absf(mixed) > .82:
					mixed = signf(mixed) * (.82 + .17 * tanh((absf(mixed) - .82) / .17))
				data.encode_s16(write_at, roundi(mixed * 32767.0))
		result.data = data
	return result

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
				"brass":
					var vibrato := phase + .11 * smoothstep(.25, 1.0, progress) * sin(TAU * 5.5 * i / RATE)
					wave = .55 * sin(vibrato) + .26 * sin(vibrato * 2.0) + .13 * sin(vibrato * 3.0) + .06 * sin(vibrato * 4.0)
					envelope = smoothstep(0.0, .017, float(i) / RATE) * (1.0 - smoothstep(.55, 1.0, progress))
				"snare":
					# Deterministic noise avoids touching the game's random state.
					var noise := float((i * 16807 ^ (i * 48271 >> 5) ^ (i * 9973 >> 11)) & 65535) / 32768.0 - 1.0
					wave = .8 * noise + .2 * sin(phase * (1.0 - .4 * progress))
					envelope *= exp(-progress * 4.0)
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
