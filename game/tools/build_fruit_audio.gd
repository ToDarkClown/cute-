extends SceneTree
## 构建期音频预生成工具（V4 第四阶段）。
##
## 目的：胜利曲与开火车整段音轨原本在首次触发时用 GDScript 逐样本合成，
## 实测单次 0.66 s（胜利曲）与 0.23–0.47 s（开火车），会卡住一帧以上。
## 这里用**同一份**合成代码在构建期把结果写成 WAV，运行期只做一次文件读取，
## 音色、旋律、音量、节奏与实时合成逐字节相同。
##
## 用法（在工程根目录）：
##   godot --path game --headless --script res://tools/build_fruit_audio.gd
##   godot --path game --headless --import
##
## 生成后 `s5_fruit_audio_test` 会重新合成一遍并逐字节比对，防止两处漂移。

const Sounds = preload("res://scripts/garden_guard/s5_slot_sounds.gd")
const SlotView = preload("res://scripts/garden_guard/s5_slot_view.gd")

## 末尾保留斜杠：素材校验只要求「指向文件」的路径必须存在。
const ROOT := "res://assets/audio/s5/fruit_machine_v3/"
const TRAIN_DIR := ROOT + "train/"

func _initialize() -> void:
	var sounds := Sounds.new()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(TRAIN_DIR))
	var written := 0
	var total := 0
	var started := Time.get_ticks_usec()
	var victory := sounds.fruit_victory()
	written += save(victory, ROOT + "fruit_victory.wav")
	total += victory.data.size()
	for count in range(2, 25):
		var landings := SlotView.train_landings(count)
		var stream := sounds.train_run(landings)
		written += save(stream, "%strain_%02d.wav" % [TRAIN_DIR, count])
		total += stream.data.size()
	var super_landings := SlotView.train_landings(24)
	var super_stream := sounds.train_run(super_landings)
	written += save(super_stream, TRAIN_DIR + "super_24.wav")
	total += super_stream.data.size()
	print("FRUIT_AUDIO files=%d bytes=%d ms=%.0f" % [written, total,
		(Time.get_ticks_usec() - started) / 1000.0])
	quit(0 if written == 25 else 1)

func save(stream: AudioStreamWAV, path: String) -> int:
	var result := stream.save_to_wav(path)
	if result != OK:
		push_error("save failed %s -> %d" % [path, result])
		return 0
	return 1
