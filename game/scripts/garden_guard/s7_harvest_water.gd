extends RefCounted

## Consumable watering is independent of the trial that unlocks guard pads with grain.
const PRICE := 6000
const ID := "field_water"
const PREP_ONLY := "水壶只能在备战时使用"
const Wallet = preload("res://scripts/garden_guard/economy/wallet.gd")

static func stock(p: Dictionary) -> int:
	return int(p.get("field_water_stock", 0))

static func buy(m: RefCounted) -> String:
	var p: Dictionary = m.state.profile
	if p.coins < PRICE:
		m.report_economy_rejection("funds")
		return "金币不足"
	var before: Dictionary = m.state.duplicate(true)
	var serial := int(p.get("field_water_bought", 0)) + 1
	if not Wallet.spend(p, PRICE, "shop", "field_water/%d" % serial).ok:
		return "购买未完成"
	p.field_water_bought = serial
	p.field_water_stock = stock(p) + 1
	return "" if m.commit_economy(before) else m.last_error

static func use(m: RefCounted, plot: int) -> String:
	var b: Dictionary = m.state.battle
	var p: Dictionary = m.state.profile
	if not m.is_s5() or not m.campaign.entries.has(b.get("level","")) or b.get("phase", "") != "prep":
		return PREP_ONLY
	if plot < 0 or plot >= b.plots.size() or b.plots[plot] < 0 or m.mature(plot):
		return "只能浇正在生长的作物"
	if stock(p) <= 0:
		var remaining := maxi(1, int(m.crop(b.plot_crops[plot]).main_waves) - int(b.plots[plot]))
		return "还有 %d 波才能收菜\n可从商城购买田园浇水壶，提前一波收菜" % remaining
	var before: Dictionary = m.state.duplicate(true)
	p.field_water_stock = stock(p) - 1
	b.field_water_used = int(b.get("field_water_used", 0)) + 1
	b.plots[plot] += 1
	return "" if m.commit_economy(before) else m.last_error

static func refund_rolled_back(original: Dictionary, restored: Dictionary) -> int:
	return maxi(0, int(original.get("field_water_used", 0)) - int(restored.get("field_water_used", 0)))

static func valid(p: Dictionary, b: Dictionary) -> bool:
	var bought: Variant = p.get("field_water_bought", 0)
	var held: Variant = p.get("field_water_stock", 0)
	var used: Variant = b.get("field_water_used", 0)
	if not (bought is int and held is int and used is int and bought >= 0 and held >= 0 and used >= 0 and held + used <= bought):
		return false
	# Earlier G017 trial saves may still carry this marker. It no longer gates a pad.
	return not b.has("harvest_ridge_open") or (b.get("level") == "G017" and b.harvest_ridge_open is bool)
