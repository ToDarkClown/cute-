extends RefCounted

# 萝卜空战 V4 音频：全部由本项目合成，无外部音源。
# 音效走既有 6 路播放池，音乐由空战视图自带的两个播放器交叉淡入。

const RATE := 16000
const CUES := {
	"shot": [520.0, .050, -.30, .06, .10],
	"shot_heavy": [336.0, .065, -.34, .18, .13],
	"blade": [460.0, .085, .38, .14, .12],
	"prism": [760.0, .065, .22, .08, .11],
	"hit": [300.0, .048, -.40, .10, .20],
	"hit_heavy": [178.0, .080, -.30, .28, .24],
	"pop": [140.0, .180, -.55, .38, .30],
	"pop_mid": [108.0, .260, -.50, .46, .32],
	"elite": [86.0, .380, -.50, .56, .36],
	"boss_boom": [54.0, .700, -.42, .62, .40],
	"final": [42.0, .900, -.35, .66, .42],
	"missile": [240.0, .200, .50, .30, .18],
	"laser": [520.0, .120, -.10, .22, .10],
	"chain": [360.0, .140, .55, .30, .20],
	"hurt": [120.0, .300, -.40, .45, .26],
	"shield_break": [390.0, .240, -.48, .30, .24],
	"upgrade": [523.25, .300, .00, .20, .20],
	"one_up": [659.25, .420, .45, .06, .24],
	"pickup": [660.0, .160, .35, .10, .16],
	"medal": [880.0, .180, .42, .05, .18],
	"graze": [1120.0, .045, .30, .08, .08],
	"boost": [260.0, .480, .85, .26, .22],
	"combo": [440.0, .160, .25, .05, .12],
	"charge": [200.0, .340, .90, .22, .16],
	"super": [70.0, .600, -.30, .50, .34],
	"ready": [740.0, .260, .30, .05, .18],
	"warning": [240.0, .500, .00, .30, .10],
	"tell": [700.0, .100, .15, .15, .06],
	"boss_ready": [90.0, .500, .50, .40, .26],
	"phase": [130.0, .380, .35, .50, .28],
	"win": [523.0, .800, .40, .05, .28],
	"lose": [220.0, .900, -.55, .25, .26],
	"ui": [600.0, .050, .00, .05, .08],
}
const PRIORITY := ["final", "boss_boom", "super", "win", "lose", "one_up", "boost", "warning", "boss_ready", "hurt",
	"shield_break", "phase", "ready", "upgrade", "medal", "pickup", "elite", "combo", "charge", "laser",
	"chain", "missile", "blade", "prism", "pop_mid", "pop", "tell", "hit_heavy", "hit", "graze",
	"shot_heavy", "shot", "ui"]
const SHOT_CUES := ["shot", "shot_heavy", "blade", "prism", "laser"]
const IMPACT_CUES := ["graze", "hit", "hit_heavy", "pop", "pop_mid", "chain"]
const FREQUENT := ["shot", "shot_heavy", "blade", "prism", "graze", "hit", "hit_heavy", "pop", "pop_mid", "laser", "chain"]
const MUSIC_BPM := {"stage": 132.0, "boss": 152.0}

var cooldowns := {}
static var clips := {}
static var music := {}
var sequence := 0
var frame_count := 0

func prepare() -> void:
	if DisplayServer.get_name() == "headless":
		return
	if not clips.is_empty():
		return
	for cue in CUES:
		clips[cue] = synth(cue)

func music_stream(kind: String) -> AudioStreamWAV:
	if not music.has(kind):
		music[kind] = bake_music(kind)
	return music[kind]

func play(batch: Array[String], audio, clock: float, combo: int, muted: bool) -> bool:
	if batch.is_empty():
		return false
	if muted or audio == null or audio.volume <= 0 or clips.is_empty():
		batch.clear()
		return false
	frame_count += 1
	var played := 0
	var shot_played := 0
	var impact_played := 0
	var loud := false
	for cue in PRIORITY:
		if not cue in batch:
			continue
		if clock < float(cooldowns.get(cue, 0.0)):
			continue
		var is_shot: bool = cue in SHOT_CUES
		var is_impact: bool = cue in IMPACT_CUES
		var is_frequent: bool = is_shot or is_impact
		if played >= 3:
			continue
		if is_shot and (shot_played >= 1 or played >= 2):
			continue
		if is_impact and impact_played >= 1:
			continue
		var player: AudioStreamPlayer = audio.free_effect()
		if player == null:
			break
		sequence += 1
		var pitch := .965 + float(sequence % 7) * .011
		if cue == "combo":
			pitch *= pow(1.04, mini(combo, 10))
		elif is_frequent:
			pitch *= .98 + float(sequence % 3) * .012
		audio.play_effect(player, clips[cue], pitch, float(CUES[cue][4]))
		cooldowns[cue] = clock + (.085 if is_impact else (.10 if is_shot else .22))
		played += 1
		if is_shot:
			shot_played += 1
		elif is_impact:
			impact_played += 1
		if not is_frequent:
			loud = true
	batch.clear()
	return loud

static func synth(cue: String) -> AudioStreamWAV:
	var spec: Array = CUES[cue]
	var count := maxi(8, roundi(float(spec[1]) * RATE))
	var bytes := PackedByteArray()
	bytes.resize(count * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(cue)
	var phase := 0.0
	var noise := 0.0
	for index in range(count):
		var t := float(index) / count
		var frequency: float = spec[0] * (1.0 + float(spec[2]) * t)
		if cue in ["upgrade", "one_up", "pickup", "medal", "ready", "combo", "win"]:
			frequency *= [1.0, 1.25, 1.5, 2.0][mini(3, int(t * 4))]
		phase = fposmod(phase + frequency / RATE, 1.0)
		noise = lerpf(noise, rng.randf_range(-1, 1), .24)
		var tone := sin(phase * TAU) + .19 * sin(phase * TAU * 2.0) + .11 * sin(phase * TAU * 3.01)
		if cue == "warning":
			tone *= .48 + .52 * pow(sin(t * TAU * 1.5), 2)
		elif cue == "lose":
			tone *= .7 + .3 * pow(sin(t * TAU * 4.0), 2)
		var wave := lerpf(tone, noise * 2.7, float(spec[3]))
		var envelope := minf(1.0, t * 72.0) * pow(1.0 - t, 1.78)
		bytes.encode_s16(index * 2, roundi(clampf(wave * envelope * .58, -1, 1) * 32767))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.data = bytes
	return stream

# ── 音乐：四小节循环，和声进行 Am–F–C–G（Boss 为 Am–B♭–Am–E） ──
const NOTE_TONE := [[57, 60, 64], [53, 57, 60], [60, 64, 67], [55, 59, 62]]
const NOTE_BOSS := [[57, 60, 64], [58, 62, 65], [57, 60, 64], [56, 59, 64]]
const LEAD := [[69, -1, 72, 74, 72, -1, 69, 67], [65, -1, 69, 72, 69, -1, 65, 64],
	[67, -1, 72, 76, 74, 72, 69, 67], [62, -1, 67, 71, 69, 67, 64, 62]]

static func bake_music(kind: String) -> AudioStreamWAV:
	var boss := kind == "boss"
	var beat := 60.0 / float(MUSIC_BPM.get(kind, 132.0))
	var bars := 4
	var total := int(beat * 4.0 * float(bars) * RATE)
	var buffer := PackedFloat32Array()
	buffer.resize(total)
	var chords: Array = NOTE_BOSS if boss else NOTE_TONE
	var roots := [33, 34, 33, 28] if boss else [45, 41, 48, 43]
	for bar in range(bars):
		var chord: Array = chords[bar]
		var root: int = roots[bar]
		var base := int(beat * 4.0 * float(bar) * RATE)
		for step in range(8):
			var at := base + int(beat * .5 * float(step) * RATE)
			var note: int = root + (12 if step % 4 == 3 else 0)
			add_tone(buffer, at, int(beat * .48 * RATE), midi(note), 0, .16, 1.4)
		for step in range(16):
			var at := base + int(beat * .25 * float(step) * RATE)
			var tone: int = chord[step % 3] + (12 if step >= 12 else 0)
			add_tone(buffer, at, int(beat * .21 * RATE), midi(tone), 1, .12, 1.8)
		for step in [0, 2]:
			add_tone(buffer, base + int(beat * float(step) * RATE), int(beat * .18 * RATE), 55.0, 2, .34, 2.6)
		if boss:
			for step in [1, 3]:
				add_noise(buffer, base + int(beat * float(step) * RATE), int(beat * .16 * RATE), .20, 2.2)
		for step in range(8):
			var at := base + int(beat * .5 * float(step) * RATE)
			add_noise(buffer, at, int(beat * .09 * RATE), .07 if step % 2 == 0 else .11, 3.0)
		if (not boss and bar % 2 == 0) or (boss and bar >= 2):
			var phrase: Array = LEAD[bar]
			for step in range(8):
				var note: int = phrase[step]
				if note < 0:
					continue
				var at := base + int(beat * .5 * float(step) * RATE)
				add_tone(buffer, at, int(beat * .46 * RATE), midi(note + (-12 if boss else 0)), 3, .13, 1.5)
	var bytes := PackedByteArray()
	bytes.resize(total * 2)
	for index in range(total):
		bytes.encode_s16(index * 2, roundi(clampf(buffer[index] * .82, -1, 1) * 32767))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.data = bytes
	return stream

static func midi(note: int) -> float:
	return 440.0 * pow(2.0, (float(note) - 69.0) / 12.0)

static func add_tone(buffer: PackedFloat32Array, start: int, length: int, frequency: float,
		wave: int, gain: float, decay: float) -> void:
	if length <= 0 or start >= buffer.size():
		return
	var phase := 0.0
	var step := frequency / RATE
	var end := mini(buffer.size(), start + length)
	for index in range(maxi(0, start), end):
		var t := float(index - start) / float(length)
		var value := 0.0
		match wave:
			0:
				value = 1.0 if phase < .5 else -1.0
			1:
				value = 4.0 * absf(phase - .5) - 1.0
			2:
				value = sin(phase * TAU)
			_:
				value = phase * 2.0 - 1.0
		phase = fposmod(phase + step, 1.0)
		buffer[index] += value * gain * pow(1.0 - t, decay)

static func add_noise(buffer: PackedFloat32Array, start: int, length: int, gain: float, decay: float) -> void:
	if length <= 0 or start >= buffer.size():
		return
	var state := 7919
	var end := mini(buffer.size(), start + length)
	for index in range(maxi(0, start), end):
		state = (state * 1103515245 + 12345) & 0x7fffffff
		var value := float(state) / 1073741823.5 - 1.0
		var t := float(index - start) / float(length)
		buffer[index] += value * gain * pow(1.0 - t, decay)
