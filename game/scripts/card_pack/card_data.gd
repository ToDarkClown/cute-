extends Resource
## 卡牌展示数据：只描述"怎么演"，不参与抽卡、扣费或奖励结算。
## 星级 1..5 同时承担稀有度语义，演出档位由 REVEAL_TIERS 映射到四档特效。
const STAR_COUNT := 5
const STAR_TITLES := ["普通", "精良", "稀有", "史诗", "传说"]
## 1 白 / 2 绿 / 3 蓝 / 4 紫 / 5 金
const STAR_COLORS := [
	Color("f2f4f6"), Color("74cf94"), Color("6fb2ec"), Color("b184f0"), Color("f5c542"),
]
## 可为角色配置 scale、offset（卡面像素）和 rotation（角度）。
const ART_ADJUSTMENTS := {"longneck": {"scale": 0.92}, "bigmouth": {"scale": 1.05}}
## 下标 = 星级-1；值 = 演出档（0 普通 / 1 稀有 / 2 SR / 3 SSR）
const REVEAL_TIERS := [0, 0, 1, 2, 3]

@export var card_id: StringName
@export var display_name := ""
@export_range(1, 5) var star := 1
@export_enum("guard", "monster") var kind := "guard"
@export var role_text := ""
@export var front_texture: Texture2D
# Optional album print for the opened card only. Thumbnails retain the isolated portrait.
var album_print: Texture2D
var album_center := Vector2(.5,.5)
@export_range(0.5, 1.5, 0.01) var card_art_scale := 1.0
@export var card_art_offset := Vector2.ZERO
@export var card_art_rotation := 0.0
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

func star_title() -> String:
	return STAR_TITLES[star_index()]

func star_marks() -> String:
	return "★".repeat(clampi(star, 1, STAR_COUNT))
