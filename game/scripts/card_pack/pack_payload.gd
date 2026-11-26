extends Resource
## 一次开包的输入。结果由调用方预先决定并传入，模块内不重新随机、不结算奖励。
var pack_id: StringName
## 卡包档位标识，仅用于演示外观与标题，不参与概率计算。
var pack_style := "normal"
var cards: Array = []
## 展示用附加信息（金币合计、新卡 id 等）。模块只读不写，结算留在调用方。
var meta := {}

func is_valid() -> bool:
	return not cards.is_empty()

func guard_count() -> int:
	var n := 0
	for c in cards:
		if c != null and c.kind == "guard":
			n += 1
	return n
