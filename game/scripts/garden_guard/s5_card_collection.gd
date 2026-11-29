extends RefCounted

const Economy = preload("res://scripts/garden_guard/economy/rules.gd")
const Balance = preload("res://scripts/garden_guard/s5_balance.gd")
const Card = preload("res://scripts/card_pack/card_data.gd")
const Payload = preload("res://scripts/card_pack/pack_payload.gd")

const NAME = "萝卜卡包"
## 三档是一条"稳 → 均衡 → 赌"的阶梯，不是同一件东西三个价：
## 单张五星 0.4%/0.6%/1.0%，每包含金 5.0%/6.6%/9.8%，五星返币 3.6/4.2/4.3 倍包价，
## 保底 25/20/14 包，最低返还 63%/46%/41%。越贵越空、越贵越赌、也越贵越容易见到金卡。
const PACKS = {
	"normal": {"name":"普通卡包","price":19,"weights":[665,265,50,16,4],"pay":[2,4,5,14,68],"pity":25},
	"premium": {"name":"高级卡包","price":39,"weights":[648,252,72,22,6],"pay":[3,6,11,30,164],"pity":20},
	"deluxe": {"name":"豪华卡包","price":79,"weights":[630,252,88,20,10],"pay":[6,8,12,34,340],"pity":14},
}
const CARDS_PER_PACK := 5
const PENDING_PAY_VERSION := 2
const LEGACY_PACK_PRICES = {"normal": 20, "premium": 30, "deluxe": 59}
const PAYOUTS = [2, 5, 8, 28, 66]
const PREVIOUS_PAYOUTS = [1, 2, 4, 18, 70]
const LEGACY_DUPLICATE_PAYOUTS = [3, 9, 22, 90, 350]
const COUNT_LIMIT = 1000000000
const PAGE_SIZE := 9
static func page_reward() -> int:
	return int(Economy.config().card_page_per_star)

static func pack_price(style: String) -> int:
	return int(Economy.config().packs[style].price)
## The keys are permanent collection slots, including already purchased packs.
const MONSTER_ART = {
	"slime": ["shell_thrower", "果壳投筐怪", "远投后排"],
	"armadillo": ["wind_hare", "顺风哨兔", "同路加速"],
	"shell_slime": ["brass_beetle", "铜铃甲虫", "干扰攻速"],
	"roller": ["wind_hare/wind_hare_twilight", "晚风哨兔", "同路加速"],
	"sprout_slime": ["brass_beetle/brass_beetle_rose", "玫瑰铜铃", "干扰攻速"],
	"herb_snail": ["clover_medic", "三叶药果", "后排治疗"],
	"burrow_mole": ["frost_moth", "霜扇蛾", "冻结控制"],
}

static func catalog() -> Array[Dictionary]:
	var config := Balance.config()
	var entries: Array[Dictionary] = []
	for group in ["guardians","enemies"]:
		for entry in config[group]:
			if not entry.get("spawn_only",false):
				var display: Array = MONSTER_ART.get(entry.id, [entry.actor, Balance.GUARDIAN_DISPLAY_NAMES.get(entry.id, entry.name), entry.role])
				entries.append({"id":entry.id,"actor":display[0],"kind":"guard" if group=="guardians" else "monster",
					"name":display[1],"role":display[2]})
	return entries

static func install(profile: Dictionary) -> void:
	if not profile.has("card_dex"):profile.card_dex={}
	if profile.card_dex is Dictionary:
		for record in profile.card_dex.values():
			if record is Dictionary and not record.has("stars"):
				record["stars"] = [record.get("best_star", 1)]
	if not profile.has("card_dex_new"):profile.card_dex_new=[]
	if not profile.has("card_dex_pages"):profile.card_dex_pages=[]
	if not profile.has("card_dex_completed_seen"):profile.card_dex_completed_seen=[]
	if not profile.has("card_pity"):
		profile.card_pity = {}
		for style in PACKS:
			profile.card_pity[style] = 0

## 同一张卡每个星级各占一格：15 张 × 5 星 = 75 格，按星级分册，每册 9 格
static func dex_pages() -> Array:
	var entries := catalog()
	var out: Array = []
	for star in range(1, 6):
		var i := 0
		while i < entries.size():
			var slice := entries.slice(i, mini(i + PAGE_SIZE, entries.size()))
			var page: Array = []
			for entry in slice:
				page.append({"id": entry.id, "star": star, "entry": entry})
			out.append(page)
			i += PAGE_SIZE
	return out

static func has_cell(dex: Dictionary, id: String, star: int) -> bool:
	var record = dex.get(id, null)
	if not record is Dictionary:
		return false
	var stars = record.get("stars", [])
	return star in stars

static func page_complete(page: Array, dex: Dictionary) -> bool:
	for cell in page:
		if not has_cell(dex, str(cell.id), int(cell.star)):
			return false
	return true

## 守卫按招募耗粮展示，来客按收藏状态展示。
static func sort_page(page: Array, dex: Dictionary, guardian_order: Array = []) -> Array:
	var copy := page.duplicate()
	var order := Balance.guardian_ids_by_food() if guardian_order.is_empty() else guardian_order
	copy.sort_custom(func(a, b) -> bool:
		if a.entry.kind != b.entry.kind:
			return a.entry.kind == "guard"
		if a.entry.kind == "guard":
			return order.find(a.id) < order.find(b.id)
		var ha := has_cell(dex, str(a.id), int(a.star))
		var hb := has_cell(dex, str(b.id), int(b.star))
		if ha != hb:
			return ha
		return str(a.id) < str(b.id))
	return copy

static func valid(profile: Dictionary, number: Callable) -> bool:
	var dex = profile.card_dex
	var fresh = profile.card_dex_new
	if not dex is Dictionary or not fresh is Array:return false
	var ids := catalog().map(func(entry):return entry.id)
	for id in dex:
		var entry = dex[id]
		if id not in ids or not entry is Dictionary:return false
		if not number.call(entry.get("best_star"),1,5,true) or not number.call(entry.get("count"),1,COUNT_LIMIT,true):return false
		var stars = entry.get("stars", [])
		if not stars is Array or stars.is_empty():return false
		for st in stars:
			if not number.call(st,1,5,true):return false
	var seen := {}
	var pages = profile.get("card_dex_pages", [])
	if not pages is Array:return false
	for idx in pages:
		if not number.call(idx,0,999,true):return false
	var completed_seen = profile.get("card_dex_completed_seen", [])
	if not completed_seen is Array:return false
	if not completed_seen.is_empty():
		var page_count := dex_pages().size()
		var completion_ids := {}
		for idx in completed_seen:
			if not number.call(idx,0,page_count-1,true) or completion_ids.has(int(idx)):return false
			completion_ids[int(idx)] = true
	for id in fresh:
		if not id is String or not dex.has(id) or seen.has(id):return false
		seen[id]=true
	var pity = profile.get("card_pity")
	if not pity is Dictionary or pity.size() != PACKS.size():
		return false
	for style in PACKS:
		if not number.call(pity.get(style), 0, int(PACKS[style].pity) - 1, true):
			return false
	return valid_pending(profile.get("card_pack_pending", {}), dex, number)

static func valid_pending(value: Variant, dex: Dictionary, number: Callable) -> bool:
	if not value is Dictionary:
		return false
	if value.is_empty():
		return true
	if not value.get("id") is String or value.id.is_empty() or not PACKS.has(value.get("style")):
		return false
	if value.has("price") and not number.call(value.price, 1, COUNT_LIMIT, true):
		return false
	var current: bool = value.has("pay_version")
	var legacy: bool = value.has("bonus")
	var pack: Dictionary = PACKS[value.style]
	var schedule: Dictionary = Economy.config().packs[value.style] if value.get("pay_version") == PENDING_PAY_VERSION else pack
	if current and (value.pay_version not in [1, PENDING_PAY_VERSION] or value.get("price") != schedule.price or legacy):
		return false
	if (legacy and not value.bonus in [0, 30]) or not value.get("cards") is Array or value.cards.size() != CARDS_PER_PACK:
		return false
	var seen := {}
	for card in value.cards:
		if not card is Dictionary or not card.get("id") is String or seen.has(card.id):
			return false
		if not number.call(card.get("star"), 1, pack.pay.size(), true) or not has_cell(dex, card.id, int(card.star)):
			return false
		var tier := int(card.star) - 1
		if current:
			if not card.get("first_copy") is bool or card.get("coins") != card_payout(schedule.pay[tier], card.first_copy):
				return false
		else:
			var allowed := [0, LEGACY_DUPLICATE_PAYOUTS[tier]] if legacy else [PAYOUTS[tier], PREVIOUS_PAYOUTS[tier]]
			if not card.get("coins") in allowed:
				return false
		seen[card.id] = true
	return true

static func pending_record(payload: Resource) -> Dictionary:
	var cards: Array = []
	var record := {"id": String(payload.pack_id), "style": payload.pack_style, "price": payload.meta.price, "cards": cards}
	if payload.meta.has("pay_version"):
		record.pay_version = payload.meta.pay_version
	for card in payload.cards:
		var saved := {"id": String(card.card_id), "star": card.star, "coins": card.coin_value}
		if record.has("pay_version"):
			saved.first_copy = saved.id in payload.meta.new_ids
		cards.append(saved)
	return record

static func frozen_amount(record: Dictionary, saved: Dictionary) -> int:
	var original := int(saved.coins) if saved.coins > 0 else int(PAYOUTS[int(saved.star) - 1])
	return original if record.get("pay_version") == PENDING_PAY_VERSION else original * int(Economy.config().legacy_multiplier)

static func pending_total(record: Dictionary) -> int:
	var total := 0
	for saved in record.cards:
		total += frozen_amount(record, saved)
	return total

static func restore_pending(record: Dictionary, art: RefCounted) -> Resource:
	var payload := Payload.new()
	payload.pack_id = StringName(record.id)
	payload.pack_style = record.style
	var entries := {}
	for entry in catalog():
		entries[entry.id] = entry
	var refund := 0
	var new_ids: Array = []
	for saved in record.cards:
		var card := make_card(entries[saved.id], int(saved.star), art)
		# 历史零金额沿用改版前的恢复规则。其余金额直接使用购买记录。
		card.coin_value = frozen_amount(record, saved)
		refund += card.coin_value
		payload.cards.append(card)
		if saved.get("first_copy", false):
			new_ids.append(saved.id)
	var pack: Dictionary = PACKS[record.style]
	var price := int(record.get("price", LEGACY_PACK_PRICES[record.style]))
	if record.get("pay_version") != PENDING_PAY_VERSION:
		price *= int(Economy.config().legacy_multiplier)
	payload.meta = {"title": pack.name, "price": price, "coin_total": refund}
	if record.has("pay_version"):
		payload.meta.pay_version = record.pay_version
		payload.meta.new_ids = new_ids
	return payload

static func make_card(entry: Dictionary, star: int, art: RefCounted) -> Resource:
	return make_card_with_portrait(entry, star, art.card_portrait(entry.actor))

static func make_card_with_portrait(entry: Dictionary, star: int, portrait: Texture2D) -> Resource:
	var card := Card.new()
	card.card_id = StringName(entry.id)
	card.display_name = entry.name
	card.kind = entry.kind
	card.role_text = entry.role
	card.front_texture = portrait
	var adjustment: Dictionary = Card.ART_ADJUSTMENTS.get(entry.id, {})
	card.card_art_scale = adjustment.get("scale", 1.0)
	card.card_art_offset = adjustment.get("offset", Vector2.ZERO)
	card.card_art_rotation = adjustment.get("rotation", 0.0)
	card.star = star
	return card

static func roll_star(weights: Array) -> int:
	var roll := randi_range(1, weight_total(weights))
	for i in weights.size():
		roll-=int(weights[i])
		if roll<=0:return i+1
	return weights.size()

static func weight_total(weights: Array) -> int:
	var total := 0
	for weight in weights:
		total += int(weight)
	return total

static func roll_pack(style: String, missed: int) -> Array[int]:
	var pack: Dictionary = PACKS[style]
	var stars: Array[int] = []
	for i in CARDS_PER_PACK:
		stars.append(roll_star(pack.weights))
	if stars.count(1) == CARDS_PER_PACK:
		stars[randi_range(0, CARDS_PER_PACK - 1)] = 2
	if missed + 1 >= int(pack.pity) and not 5 in stars:
		stars[randi_range(0, CARDS_PER_PACK - 1)] = 5
	return stars

static func pity_after(missed: int, stars: Array[int]) -> int:
	return 0 if 5 in stars else missed + 1

static func card_payout(base: int, first_copy: bool) -> int:
	@warning_ignore("integer_division")
	return (3 * base + 1) / 2 if first_copy else base

static func stand_item(style: String, missed: int) -> Dictionary:
	var pack: Dictionary = Economy.config().packs[style]
	var probabilities: Array[float] = []
	var total := float(weight_total(pack.weights))
	var mean := 0.0
	for i in pack.weights.size():
		var probability := float(pack.weights[i]) / total
		probabilities.append(probability)
		mean += probability * float(pack.pay[i])
	var five := probabilities[4]
	var no_five := pow(1.0 - five, CARDS_PER_PACK)
	var limit: int = pack.pity
	var next_five := 1.0 - no_five
	# Each renewal cycle ends with a natural 5★ or with the hard guarantee.
	var long_run_five := next_five / (1.0 - pow(no_five, limit))
	var forced := long_run_five * pow(no_five, limit)
	var floor_gain := pow(probabilities[0], CARDS_PER_PACK) * float(pack.pay[1] - pack.pay[0])
	var replaced_mean := (mean - five * float(pack.pay[4])) / (1.0 - five)
	replaced_mean += floor_gain / (no_five * CARDS_PER_PACK)
	var pack_mean := CARDS_PER_PACK * mean + floor_gain + forced * (float(pack.pay[4]) - replaced_mean)
	return {"style":style,"name":pack.name,"price":pack_price(style),"pay":Economy.config().packs[style].pay,
		"probabilities":probabilities,"card_five":five,"pack_five":next_five,
		"five_star":long_run_five,"next_five":1.0 if missed + 1 >= limit else next_five,
		"missed":missed,"pity":limit,"rtp":pack_mean / float(pack.price)}

# 购买时登记卡牌并确定返还金额，调用方在翻完后入账。
static func collect(model: RefCounted, art: RefCounted, style: String, pack_id: StringName) -> Resource:
	var profile: Dictionary = model.state.profile
	var dex: Dictionary = profile.card_dex
	var pack: Dictionary = Economy.config().packs[style]
	var payload := Payload.new()
	payload.pack_id=pack_id
	payload.pack_style=style
	var pool := catalog()
	pool.shuffle()
	var missed: int = profile.card_pity[style]
	var stars := roll_pack(style, missed)
	profile.card_pity[style] = pity_after(missed, stars)
	var refund := 0
	var new_ids: Array = []
	for i in CARDS_PER_PACK:
		var entry := pool[i]
		var id: String = entry.id
		var card := make_card(entry, stars[i], art)
		var first_copy := not has_cell(dex, id, card.star)
		card.coin_value = card_payout(pack.pay[card.star - 1], first_copy)
		if first_copy:
			new_ids.append(id)
		refund += card.coin_value
		payload.cards.append(card)
		if dex.has(id):
			var collected_stars: Array = dex[id].get("stars", [int(dex[id].best_star)])
			if card.star not in collected_stars:
				collected_stars.append(card.star)
			dex[id].stars = collected_stars
			dex[id].count=mini(COUNT_LIMIT,int(dex[id].count)+1)
			dex[id].best_star=maxi(dex[id].best_star,card.star)
		else:
			dex[id]={"count":1,"best_star":card.star,"stars":[card.star]}
			profile.card_dex_new.append(id)
	payload.meta={"title":pack.name,"price":pack_price(style),"coin_total":refund,
		"balance":profile.coins,"new_ids":new_ids,"close_label":"返回机台","pay_version":PENDING_PAY_VERSION}
	return payload
