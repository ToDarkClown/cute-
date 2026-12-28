extends RefCounted
## 小院重绘素材（yard_v3）的集中入口。旧的 cute_kit 图与登记保持原样；
## 新图缺失或尚未导入时退回旧图，界面仍可使用。

## 显式列出资源路径，供 S5 引用检查和运行时加载共用。
const PATHS := {
	"back_fence": "res://assets/garden_guard/ui/yard_v3/back_fence.png",
	"btn_round_garden_hover": "res://assets/garden_guard/ui/yard_v3/btn_round_garden_hover.png",
	"btn_round_garden_normal": "res://assets/garden_guard/ui/yard_v3/btn_round_garden_normal.png",
	"btn_round_garden_pressed": "res://assets/garden_guard/ui/yard_v3/btn_round_garden_pressed.png",
	"centre_banner": "res://assets/garden_guard/ui/yard_v3/centre_banner.png",
	"chip_garden_hover": "res://assets/garden_guard/ui/yard_v3/chip_garden_hover.png",
	"chip_garden_normal": "res://assets/garden_guard/ui/yard_v3/chip_garden_normal.png",
	"chip_garden_pressed": "res://assets/garden_guard/ui/yard_v3/chip_garden_pressed.png",
	"chip_visitor_hover": "res://assets/garden_guard/ui/yard_v3/chip_visitor_hover.png",
	"chip_visitor_normal": "res://assets/garden_guard/ui/yard_v3/chip_visitor_normal.png",
	"chip_visitor_pressed": "res://assets/garden_guard/ui/yard_v3/chip_visitor_pressed.png",
	"cottage": "res://assets/garden_guard/ui/yard_v3/cottage.png",
	"mailbox": "res://assets/garden_guard/ui/yard_v3/mailbox.png",
	"partner_stage": "res://assets/garden_guard/ui/yard_v3/partner_stage.png",
	"sign": "res://assets/garden_guard/ui/yard_v3/sign.png",
	"sign_hover": "res://assets/garden_guard/ui/yard_v3/sign_hover.png",
	"title_plaque": "res://assets/garden_guard/ui/yard_v3/title_plaque.png",
}
const Journal = preload("res://scripts/garden_guard/s8_journal_ui.gd")

static var _cache: Dictionary = {}

static func texture(id: String, fallback: String = "") -> Texture2D:
	if not _cache.has(id):
		var path: String = PATHS.get(id, "")
		_cache[id] = ResourceLoader.load(path, "Texture2D") if not path.is_empty() and ResourceLoader.exists(path, "Texture2D") else null
	if _cache[id] != null:
		return _cache[id]
	return Journal.texture(fallback) if not fallback.is_empty() else null
