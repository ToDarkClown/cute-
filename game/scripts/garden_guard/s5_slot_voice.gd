extends RefCounted
## 复古街机播报：只播报已经确认的特殊派奖类型，不参与任何结算。
## 资源缺失时返回 null，时间轴据此退化为「无语音等待」，不会让演出卡住。

const DIR := "res://assets/audio/s5/fruit_machine_v3/voice/"

## 资源名与真实玩法类型一一对应。语音文本只用于制作说明与字幕核对。
const CLIPS := {
	"random_big": {"file": "fruit_voice_random_big.wav", "line": "随机大图！"},
	"train": {"file": "fruit_voice_train.wav", "line": "开火车！"},
	"small_triple": {"file": "fruit_voice_small_triple.wav", "line": "小三元！"},
	"large_triple": {"file": "fruit_voice_big_triple.wav", "line": "大三元！"},
	"super": {"file": "fruit_voice_super_jackpot.wav", "line": "超级大奖！"},
}

## 载入结果按类型缓存；null 表示当前资源不可用。
static var cache: Dictionary = {}

func path(kind: String) -> String:
	var entry: Dictionary = CLIPS.get(kind, {})
	return DIR + str(entry.get("file", "")) if not entry.is_empty() else ""

func line(kind: String) -> String:
	return str(CLIPS.get(kind, {}).get("line", ""))

func has(kind: String) -> bool:
	return stream(kind) != null

func stream(kind: String) -> AudioStream:
	if cache.has(kind):
		return cache[kind]
	var resource: AudioStream = null
	var location := path(kind)
	if not location.is_empty() and ResourceLoader.exists(location):
		resource = load(location) as AudioStream
	cache[kind] = resource
	return resource

func length(kind: String) -> float:
	var clip := stream(kind)
	return 0.0 if clip == null else clip.get_length()
