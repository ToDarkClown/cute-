extends Resource
## 卡牌展示数据：只描述"怎么演"，不参与抽卡、扣费或奖励结算。
## 星级 1..5 同时承担稀有度语义，演出档位由 REVEAL_TIERS 映射到四档特效。
const STAR_COUNT := 5
const STAR_TITLES := ["普通", "精良", "稀有", "史诗", "传说"]
## 1 白 / 2 绿 / 3 蓝 / 4 紫 / 5 金
const STAR_COLORS := [
	Color("f2f4f6"), Color("74cf94"), Color("6fb2ec"), Color("b184f0"), Color("f5c542"),
]
## 卡面底色 = 白 混 品质色，比例随星级升高，低星保持干净的白
const STAR_BG_MIX := [0.03, 0.1, 0.14, 0.17, 0.16]
## 下标 = 星级-1；值 = 演出档（0 普通 / 1 稀有 / 2 SR / 3 SSR）
const REVEAL_TIERS := [0, 0, 1, 2, 3]

@export var card_id: StringName
@export var display_name := ""
@export_range(1, 5) var star := 1
@export_enum("guard", "monster") var kind := "guard"
@export var role_text := ""
@export var front_texture: Texture2D
@export var back_texture: Texture2D
@export var foil_mask: Texture2D
@export var accent_color := Color.WHITE
## 这张卡折算的金币，由调用方按返还表填；0 表示不显示价格
@export var coin_value := 0

func star_index() -> int:
	return clampi(star, 1, STAR_COUNT) - 1

func tier() -> int:
	return REVEAL_TIERS[star_index()]

func star_color() -> Color:
	return STAR_COLORS[star_index()]

func bg_mix() -> float:
	return STAR_BG_MIX[star_index()]

func star_title() -> String:
	return STAR_TITLES[star_index()]

func star_marks() -> String:
	return "★".repeat(clampi(star, 1, STAR_COUNT))
