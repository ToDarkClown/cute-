extends RefCounted
## 复古街机播报：只播报已经确认的特殊派奖类型，不参与任何结算。
## 资源缺失时返回 null，时间轴据此退化为「无语音等待」，不会让演出卡住。
##
## 第四阶段：幸运送灯永久不播报。判定走 `voice_enabled` 显式配置，
## 不是靠文件恰好缺失——即使资源目录里出现 `lucky_lamp.wav`，也不会自动恢复。
##
## V4.1：三条冗余播报永久静音——「幸运送灯」「幸运派奖」「恭喜中奖」。
## 拦截放在**播放层**，是统一过滤：配置被改回 true、录音文件存在，都不出声；
## `stream()` 返回 null 时时间轴按「没有这句语音」处理，不会留下额外等待。

const Fruit := preload("res://scripts/garden_guard/s6_fruit_rules.gd")

## 永久静音名单。写在代码里，任何配置改动都不能让它重新出声。
const MUTED := ["lucky_lamp", "bonus_trigger", "congratulations"]

static var cache: Dictionary = {}

func binding(kind: String) -> Dictionary:
	return Fruit.config.awards.get(kind, Fruit.config.notices.get(kind, {}))

func enabled(kind: String) -> bool:
	if kind in MUTED:
		return false
	return bool(binding(kind).get("voice_enabled", true))

func path(kind: String) -> String:
	return str(binding(kind).get("voice_path", ""))

func line(kind: String) -> String:
	return str(binding(kind).get("voice_text", ""))

func has(kind: String) -> bool:
	return stream(kind) != null

func stream(kind: String) -> AudioStream:
	if cache.has(kind):
		return cache[kind]
	var resource: AudioStream = null
	if enabled(kind):
		var location := path(kind)
		if not location.is_empty() and ResourceLoader.exists(location):
			resource = load(location) as AudioStream
	cache[kind] = resource
	return resource

func length(kind: String) -> float:
	var clip := stream(kind)
	return 0.0 if clip == null else clip.get_length()
