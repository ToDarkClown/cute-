extends Node
## 接种子「丰收果园」专属程序化五声音阶音频声部。
## 全部音色由纯 PCM AudioStreamWAV 内存合成并静态缓存，零新增磁盘音频资源；
## 采用 8 声道 + 优先级抢占机制，确保丰收高频接取时关键音（丰收/金果/妙手/受伤）永不丢失。

const RATE := 22050
const VOICES := 8

## 声道优先级：3 关键反馈 > 2 节拍与状态提示 > 1 高频基础音。
const PRIO := {
	"harvest": 3, "finale": 3, "gold": 3, "gold_king": 3, "perfect": 3,
	"wrong": 3, "thorn": 3, "hurt": 3, "harvest_end": 3, "finish": 3, "coin": 3,
	"combo": 2, "energy": 2, "harvest_warn": 2, "stage": 2, "near_miss": 2, "halve": 2,
	"catch": 1, "switch": 1, "switch_red": 1, "switch_green": 1, "miss": 1,
}

## 最短触发间隔（毫秒），抑制同音同帧堆叠爆音。
const GAP := {
	"catch": 42, "gold": 95, "gold_king": 120, "perfect": 75, "near_miss": 110,
	"combo": 130, "halve": 150, "wrong": 140, "thorn": 140, "hurt": 140,
	"switch": 48, "switch_red": 48, "switch_green": 48, "miss": 120,
	"energy": 55, "coin": 65, "stage": 260, "harvest": 300, "finale": 300,
	"harvest_warn": 360, "harvest_end": 280, "finish": 380,
}

## 跨两八度 C 大调五声音阶相对 C5 (523.25Hz) 的频率比（G4..A6 共 11 级，柔和清亮不刺耳）。
const PENTA_RATIOS := [
	0.74915, 0.84090, 1.00000, 1.12246, 1.25992,
	1.49831, 1.68179, 2.00000, 2.24492, 2.51984,
	2.99661,
]

## 芽苞充能 9 格五声音阶爬升比（C5..A6）。
const ENERGY_RATIOS := [
	1.00000, 1.12246, 1.25992, 1.49831, 1.68179,
	2.00000, 2.24492, 2.51984, 2.99661,
]

static var _streams: Dictionary = {}

var service: Node
var voices: Array[AudioStreamPlayer] = []
var voice_prio: Array[int] = []
var voice_time: Array[int] = []
var after: Dictionary = {}
var muted := false

func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		return
	for i in range(VOICES):
		var player := AudioStreamPlayer.new()
		add_child(player)
		voices.append(player)
		voice_prio.append(0)
		voice_time.append(0)

func set_muted(value: bool) -> void:
	if value and not muted:
		for i in range(voices.size()):
			voices[i].stop()
			voice_prio[i] = 0
	muted = value

func cue(key: String, level: int = 0) -> void:
	if muted or voices.is_empty() or not PRIO.has(key) or service == null or service.playback_muted():
		return
	var now := Time.get_ticks_msec()
	if now < int(after.get(key, 0)):
		return
	var prio: int = int(PRIO[key])
	var slot := _pick_voice(prio)
	if slot < 0:
		return
	var resolved := _resolve(key, level)
	var stream: AudioStreamWAV = resolved.stream
	if stream == null:
		return
	after[key] = now + int(GAP.get(key, 60))
	voice_prio[slot] = prio
	voice_time[slot] = now
	service.play_effect(voices[slot], stream, float(resolved.pitch), float(resolved.gain))

func _pick_voice(prio: int) -> int:
	for i in range(voices.size()):
		if not voices[i].playing:
			return i
	var best := -1
	var best_prio := 99
	var oldest := 1 << 60
	for i in range(voices.size()):
		var p := voice_prio[i]
		if p < prio or (prio >= 3 and p == prio):
			if p < best_prio or (p == best_prio and voice_time[i] < oldest):
				best = i
				best_prio = p
				oldest = voice_time[i]
	return best

static func _resolve(key: String, level: int) -> Dictionary:
	var n := maxi(0, level)
	match key:
		"catch":
			# 0..9 基础木琴，10..19 叠五度泛音，20..29 叠八度清铃，30+ 叠三和弦星铃，彻底打破 12 连封顶。
			var tier := 3 if n >= 30 else (2 if n >= 20 else (1 if n >= 10 else 0))
			var step_idx := n if n < PENTA_RATIOS.size() else (2 + (n - PENTA_RATIOS.size()) % (PENTA_RATIOS.size() - 2))
			var pitch: float = float(PENTA_RATIOS[clampi(step_idx, 0, PENTA_RATIOS.size() - 1)])
			if tier >= 2:
				pitch = clampf(pitch * 0.84, 0.75, 2.25)
			return {"stream": get_stream("marimba_t%d" % tier), "pitch": pitch, "gain": 0.34}
		"switch":
			return {"stream": get_stream("switch_green" if level == 1 else "switch_red"), "pitch": 1.0, "gain": 0.25}
		"switch_red":
			return {"stream": get_stream("switch_red"), "pitch": 1.0, "gain": 0.25}
		"switch_green":
			return {"stream": get_stream("switch_green"), "pitch": 1.0, "gain": 0.25}
		"perfect":
			var boost := clampf(1.0 + float(mini(n, 20)) * 0.012, 1.0, 1.24)
			return {"stream": get_stream("perfect"), "pitch": boost, "gain": 0.42}
		"near_miss":
			return {"stream": get_stream("near_miss"), "pitch": 1.0, "gain": 0.32}
		"energy":
			var idx := clampi(n - 1, 0, ENERGY_RATIOS.size() - 1)
			return {"stream": get_stream("energy"), "pitch": float(ENERGY_RATIOS[idx]), "gain": 0.22}
		"gold":
			return {"stream": get_stream("gold"), "pitch": 1.0, "gain": 0.48}
		"gold_king":
			return {"stream": get_stream("gold_king"), "pitch": 1.0, "gain": 0.56}
		"coin":
			return {"stream": get_stream("coin"), "pitch": 1.0 + float(n % 4) * 0.04, "gain": 0.36}
		"combo":
			var cid := "combo_3" if n >= 50 else ("combo_2" if n >= 20 else "combo_1")
			return {"stream": get_stream(cid), "pitch": 1.0, "gain": 0.42}
		"halve":
			return {"stream": get_stream("halve"), "pitch": 1.0, "gain": 0.30}
		"miss":
			return {"stream": get_stream("miss"), "pitch": 1.0, "gain": 0.20}
		"wrong":
			return {"stream": get_stream("wrong"), "pitch": 1.0, "gain": 0.32}
		"thorn", "hurt":
			return {"stream": get_stream("thorn"), "pitch": 1.0, "gain": 0.40}
		"harvest":
			return {"stream": get_stream("harvest"), "pitch": 1.0, "gain": 0.52}
		"finale":
			return {"stream": get_stream("finale"), "pitch": 1.0, "gain": 0.55}
		"harvest_warn":
			return {"stream": get_stream("harvest_warn"), "pitch": 1.0, "gain": 0.32}
		"harvest_end":
			return {"stream": get_stream("harvest_end"), "pitch": 1.0, "gain": 0.44}
		"stage":
			return {"stream": get_stream("stage"), "pitch": 1.0, "gain": 0.34}
		"finish":
			return {"stream": get_stream("finish"), "pitch": 1.0, "gain": 0.54}
	return {"stream": null, "pitch": 1.0, "gain": 0.3}

## 公开的纯程序化合成入口：惰性缓存，零磁盘文件，无头测试可直接校验全部音色。
static func get_stream(name: String) -> AudioStreamWAV:
	if _streams.has(name):
		return _streams[name]
	var notes: Array = _recipe(name)
	if notes.is_empty():
		return null
	var stream := _synthesize(notes)
	_streams[name] = stream
	return stream

static func known_streams() -> Array[String]:
	return [
		"marimba_t0", "marimba_t1", "marimba_t2", "marimba_t3",
		"switch_red", "switch_green", "perfect", "near_miss", "energy",
		"gold", "gold_king", "coin", "combo_1", "combo_2", "combo_3",
		"halve", "miss", "wrong", "thorn",
		"harvest", "finale", "harvest_warn", "harvest_end", "stage", "finish",
	]

## 音符数组格式：[start_s, duration_s, freq_hz, gain, voice, end_freq_hz(可选)]
static func _recipe(name: String) -> Array:
	match name:
		"marimba_t0":
			return [
				[0.0, 0.21, 523.25, 0.68, "marimba"],
				[0.0, 0.04, 1569.75, 0.14, "wood"],
			]
		"marimba_t1":
			# 10+ 连击：叠加纯五度暖泛音
			return [
				[0.0, 0.22, 523.25, 0.58, "marimba"],
				[0.008, 0.20, 783.99, 0.28, "marimba"],
				[0.0, 0.04, 1569.75, 0.14, "wood"],
			]
		"marimba_t2":
			# 20+ 连击：叠纯五度 + 高八度风铃清光
			return [
				[0.0, 0.23, 523.25, 0.50, "marimba"],
				[0.006, 0.21, 783.99, 0.26, "marimba"],
				[0.012, 0.24, 1046.50, 0.24, "chime"],
			]
		"marimba_t3":
			# 30+ 连击：大三度 + 五度 + 高八度星铃和声
			return [
				[0.0, 0.24, 523.25, 0.44, "marimba"],
				[0.005, 0.22, 659.25, 0.22, "marimba"],
				[0.010, 0.22, 783.99, 0.24, "marimba"],
				[0.014, 0.26, 1046.50, 0.28, "chime"],
			]
		"switch_red":
			# 红篮：清亮高音暖木咔嗒（D5 + A5）
			return [
				[0.0, 0.062, 587.33, 0.56, "wood"],
				[0.004, 0.055, 880.00, 0.26, "marimba"],
			]
		"switch_green":
			# 绿篮：温润低音竹筒轻叩（A4 + E5）
			return [
				[0.0, 0.068, 440.00, 0.58, "wood"],
				[0.005, 0.058, 659.25, 0.24, "marimba"],
			]
		"perfect":
			# 刹那换色「妙手！」：双音晶莹风铃泛音
			return [
				[0.0, 0.22, 1318.51, 0.44, "chime"],
				[0.036, 0.28, 1975.53, 0.40, "chime"],
				[0.052, 0.24, 2637.02, 0.20, "chime"],
			]
		"near_miss":
			# 灵巧擦刺：微风掠叶 + 轻快上扬风哨
			return [
				[0.0, 0.14, 783.99, 0.34, "breeze", 1174.66],
				[0.015, 0.13, 1567.98, 0.20, "chime"],
			]
		"energy":
			# 芽苞充能水滴叮咚
			return [
				[0.0, 0.13, 523.25, 0.48, "drop", 587.33],
				[0.012, 0.11, 1046.50, 0.18, "chime"],
			]
		"gold":
			return [
				[0.0, 0.16, 1046.50, 0.40, "chime"],
				[0.045, 0.20, 1567.98, 0.40, "chime"],
				[0.095, 0.28, 2093.00, 0.34, "chime"],
			]
		"gold_king":
			# 金橡果王：暖木托底 + 璀璨四音金钟庆贺
			return [
				[0.0, 0.32, 261.63, 0.36, "marimba"],
				[0.0, 0.22, 783.99, 0.34, "marimba"],
				[0.042, 0.24, 1046.50, 0.38, "chime"],
				[0.088, 0.28, 1318.51, 0.38, "chime"],
				[0.136, 0.38, 1567.98, 0.42, "chime"],
				[0.160, 0.36, 2093.00, 0.26, "coin"],
			]
		"coin":
			return [
				[0.0, 0.095, 1480.0, 0.44, "coin"],
				[0.036, 0.125, 2217.46, 0.40, "coin"],
			]
		"combo_1":
			return [
				[0.0, 0.13, 659.25, 0.36, "marimba"],
				[0.055, 0.15, 783.99, 0.36, "marimba"],
				[0.110, 0.24, 1046.50, 0.42, "chime"],
			]
		"combo_2":
			return [
				[0.0, 0.12, 783.99, 0.34, "marimba"],
				[0.050, 0.14, 1046.50, 0.36, "marimba"],
				[0.100, 0.16, 1318.51, 0.38, "chime"],
				[0.150, 0.28, 1567.98, 0.42, "chime"],
			]
		"combo_3":
			return [
				[0.0, 0.28, 523.25, 0.28, "marimba"],
				[0.0, 0.12, 1046.50, 0.34, "chime"],
				[0.048, 0.14, 1318.51, 0.36, "chime"],
				[0.096, 0.16, 1567.98, 0.38, "chime"],
				[0.144, 0.32, 2093.00, 0.42, "chime"],
			]
		"halve":
			return [
				[0.0, 0.11, 783.99, 0.36, "marimba"],
				[0.068, 0.15, 587.33, 0.34, "marimba"],
			]
		"miss":
			return [
				[0.0, 0.17, 659.25, 0.34, "sigh", 466.16],
			]
		"wrong":
			return [
				[0.0, 0.11, 220.0, 0.52, "thud", 155.0],
				[0.02, 0.08, 311.13, 0.24, "wood"],
			]
		"thorn":
			return [
				[0.0, 0.14, 174.61, 0.56, "thud", 110.0],
				[0.0, 0.085, 920.0, 0.26, "thorn_snap"],
			]
		"harvest":
			return [
				[0.0, 0.34, 261.63, 0.32, "marimba"],
				[0.0, 0.14, 523.25, 0.36, "marimba"],
				[0.065, 0.15, 659.25, 0.38, "marimba"],
				[0.130, 0.17, 783.99, 0.40, "chime"],
				[0.200, 0.38, 1046.50, 0.46, "chime"],
				[0.215, 0.34, 1567.98, 0.26, "chime"],
			]
		"finale":
			return [
				[0.0, 0.42, 261.63, 0.34, "marimba"],
				[0.0, 0.11, 523.25, 0.34, "marimba"],
				[0.055, 0.12, 659.25, 0.36, "marimba"],
				[0.110, 0.13, 783.99, 0.38, "chime"],
				[0.165, 0.15, 1046.50, 0.42, "chime"],
				[0.225, 0.42, 1318.51, 0.42, "chime"],
				[0.245, 0.44, 1567.98, 0.34, "chime"],
			]
		"harvest_warn":
			return [
				[0.0, 0.10, 880.00, 0.36, "chime"],
				[0.11, 0.13, 880.00, 0.36, "chime"],
			]
		"harvest_end":
			return [
				[0.0, 0.14, 783.99, 0.36, "marimba"],
				[0.075, 0.16, 659.25, 0.34, "marimba"],
				[0.150, 0.30, 1046.50, 0.40, "chime"],
			]
		"stage":
			return [
				[0.0, 0.12, 523.25, 0.32, "marimba"],
				[0.070, 0.13, 587.33, 0.34, "marimba"],
				[0.145, 0.26, 783.99, 0.38, "chime"],
			]
		"finish":
			return [
				[0.0, 0.48, 261.63, 0.34, "marimba"],
				[0.0, 0.13, 523.25, 0.34, "marimba"],
				[0.075, 0.13, 659.25, 0.34, "marimba"],
				[0.150, 0.14, 783.99, 0.36, "marimba"],
				[0.225, 0.16, 880.00, 0.38, "chime"],
				[0.310, 0.46, 1046.50, 0.46, "chime"],
				[0.325, 0.42, 1567.98, 0.28, "chime"],
			]
	return []

static func _synthesize(notes: Array) -> AudioStreamWAV:
	var sample_count := 0
	for note in notes:
		sample_count = maxi(sample_count, ceili((float(note[0]) + float(note[1])) * RATE))
	var samples := PackedFloat32Array()
	samples.resize(sample_count)
	for note in notes:
		var offset := int(float(note[0]) * RATE)
		var length := maxi(1, int(float(note[1]) * RATE))
		var freq: float = float(note[2])
		var gain: float = float(note[3])
		var voice: String = str(note[4])
		var end_freq: float = float(note[5]) if note.size() > 5 else freq
		var phase := 0.0
		for i in range(length):
			var p := float(i) / float(length)
			var inst_freq := lerpf(freq, end_freq, p)
			phase += TAU * inst_freq / RATE
			var env := minf(1.0, float(i) / 48.0) * pow(1.0 - p, 1.8)
			var wave := 0.0
			match voice:
				"marimba":
					# 温润马林巴木琴：基频主导 + 3.98x 木片特征泛音快速衰减 + 极柔和二次谐波
					var hit := exp(-p * 18.0) * 0.20 * sin(phase * 3.98)
					wave = 0.78 * sin(phase) + 0.12 * sin(phase * 2.0) * exp(-p * 5.0) + hit
					env = minf(1.0, float(i) / 28.0) * exp(-p * 4.4) * (1.0 - p * 0.25)
				"wood":
					# 干脆竹木轻叩
					wave = 0.68 * sin(phase) + 0.22 * sin(phase * 2.65) + 0.10 * sin(phase * 4.8)
					env = minf(1.0, float(i) / 18.0) * exp(-p * 9.5)
				"chime":
					# 晶莹田园风铃：清透基频 + 2.756x 玻璃风铃泛音 + 微柔颤光
					var shimmer := 1.0 + 0.04 * sin(TAU * 6.5 * float(i) / RATE)
					wave = (0.58 * sin(phase) + 0.27 * sin(phase * 2.756) * exp(-p * 2.4)
						+ 0.15 * sin(phase * 4.07) * exp(-p * 4.5)) * shimmer
					env = minf(1.0, float(i) / 26.0) * exp(-p * 3.6) * (1.0 - smoothstep(0.72, 1.0, p))
				"coin":
					wave = 0.50 * sin(phase) + 0.33 * sin(phase * 1.49) + 0.17 * sin(phase * 2.68)
					env = minf(1.0, float(i) / 20.0) * exp(-p * 5.2)
				"drop":
					# 芽苞充能水滴叮咚
					wave = 0.82 * sin(phase) + 0.18 * sin(phase * 2.0) * exp(-p * 6.0)
					env = minf(1.0, float(i) / 24.0) * exp(-p * 5.0)
				"breeze":
					# 微风掠叶清哨（确定性轻噪 + 柔笛滑音）
					var n_val := float(((i * 16807) ^ ((i * 48271) >> 5)) & 65535) / 32768.0 - 1.0
					var air := n_val * 0.26 * sin(p * PI)
					wave = 0.72 * sin(phase) + 0.16 * sin(phase * 2.0) + air
					env = sin(p * PI) * exp(-p * 1.6)
				"sigh":
					# 漏接轻叹：柔笛滑降
					wave = 0.84 * sin(phase) + 0.16 * sin(phase * 2.0) * (1.0 - p)
					env = smoothstep(0.0, 0.14, p) * (1.0 - smoothstep(0.35, 1.0, p))
				"thud":
					wave = 0.78 * sin(phase) + 0.22 * sin(phase * 1.5)
					env = minf(1.0, float(i) / 22.0) * exp(-p * 6.5)
				"thorn_snap":
					var n_val := float(((i * 19937) ^ ((i * 31337) >> 4)) & 65535) / 32768.0 - 1.0
					wave = 0.65 * n_val + 0.35 * sin(phase * 1.7)
					env = minf(1.0, float(i) / 14.0) * exp(-p * 11.0)
				_:
					wave = sin(phase)
			var idx := offset + i
			if idx < sample_count:
				samples[idx] += wave * env * gain
	var pcm := PackedByteArray()
	pcm.resize(sample_count * 2)
	for i in range(sample_count):
		var s := samples[i]
		if absf(s) > 0.76:
			s = signf(s) * (0.76 + 0.21 * tanh((absf(s) - 0.76) / 0.21))
		pcm.encode_s16(i * 2, roundi(s * 32767.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.data = pcm
	return stream
