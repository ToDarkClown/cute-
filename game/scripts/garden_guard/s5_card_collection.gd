extends RefCounted

const Economy = preload("res://scripts/garden_guard/economy/rules.gd")
const Balance = preload("res://scripts/garden_guard/s5_balance.gd")
const Card = preload("res://scripts/card_pack/card_data.gd")
const Payload = preload("res://scripts/card_pack/pack_payload.gd")

const NAME = "撕卡包"
const Random = preload("res://scripts/garden_guard/s5_slot_rules.gd")
const COUNT_LIMIT := 1_000_000_000
static var PACKS: Dictionary = Economy.config().packs
static var card_rules: Dictionary = Economy.config().card_rules
static var CARDS_PER_PACK: int = int(card_rules.cards_per_pack)
static var PAGE_SIZE: int = int(card_rules.page_size)

static func page_reward() -> int:
	return int(Economy.config().card_page_per_star)

static func pack_price(style: String) -> int:
	return int(PACKS[style].price)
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
	if not profile.has("card_dex_new"):profile.card_dex_new=[]
	if not profile.has("card_pack_rng"):
		profile.card_pack_rng = maxi(1, randi())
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
	if not dex is Dictionary or not fresh is Array or not number.call(profile.get("card_pack_rng"), 1, 0xffffffff, true):return false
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
	var pack: Dictionary = PACKS[value.style]
	if value.get("price") != pack.price or not value.get("cards") is Array or value.cards.size() != CARDS_PER_PACK:
		return false
	var seen := {}
	var quality_met := false
	for card in value.cards:
		if not card is Dictionary or not card.get("id") is String or seen.has(card.id):
			return false
		if not number.call(card.get("star"), 1, pack.pay.size(), true) or not has_cell(dex, card.id, int(card.star)):
			return false
		if not card.get("first_copy") is bool or card.get("coins") != card_payout(int(pack.pay[int(card.star) - 1]), card.first_copy):
			return false
		quality_met = quality_met or card.star >= card_rules.floor_star
		seen[card.id] = true
	return quality_met

static func pending_record(payload: Resource) -> Dictionary:
	var cards: Array = []
	for card in payload.cards:
		var id := String(card.card_id)
		cards.append({"id": id, "star": card.star, "coins": card.coin_value, "first_copy": id in payload.meta.new_ids})
	return {"id": String(payload.pack_id), "style": payload.pack_style, "price": payload.meta.price, "cards": cards}

static func pending_total(record: Dictionary) -> int:
	return record.cards.reduce(func(total, saved): return total + int(saved.coins), 0)

static func restore_pending(record: Dictionary, art: RefCounted) -> Resource:
	var payload := Payload.new()
	payload.pack_id = StringName(record.id)
	payload.pack_style = record.style
	var entries := {}
	for entry in catalog():
		entries[entry.id] = entry
	var new_ids: Array = []
	for saved in record.cards:
		var card := make_card(entries[saved.id], int(saved.star), art)
		card.coin_value = int(saved.coins)
		payload.cards.append(card)
		if saved.first_copy:
			new_ids.append(saved.id)
	payload.meta = {"title": PACKS[record.style].name, "price": record.price,
		"coin_total": pending_total(record), "new_ids": new_ids}
	return payload

# Normalized focal points in the approved 384 x 256 garden illustrations.
const ALBUM_CENTER := {
	"bigmouth": Vector2(.54,.52), "healer": Vector2(.68,.46),
	"longneck": Vector2(.60,.46), "fog": Vector2(.39,.55),
	"bell": Vector2(.56,.51), "mushroom": Vector2(.59,.46),
}

## Appearance-only adapter. Do not remap permanent monster slot IDs through MONSTER_ART.
static func shown_name(entry: Dictionary, art: Object) -> String:
	if entry.kind == "guard" and art != null and art.has_method("arcade_partner_name"):
		return art.arcade_partner_name(str(entry.id), str(entry.name))
	return str(entry.name)

static func make_card(entry: Dictionary, star: int, art: RefCounted) -> Resource:
	var card := make_card_with_portrait(entry, star, art.card_portrait(entry.actor))
	card.display_name = shown_name(entry, art)
	if ALBUM_CENTER.has(entry.actor) and art.has_method("texture"):
		card.album_print = art.texture("s4_photo_" + entry.actor)
		card.album_center = ALBUM_CENTER[entry.actor]
	return card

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

static func roll_star(weights: Array, rng: Dictionary) -> int:
	var roll := 1 + Random.random_index(rng, weight_total(weights))
	for i in weights.size():
		roll-=int(weights[i])
		if roll<=0:return i+1
	return weights.size()

static func weight_total(weights: Array) -> int:
	var total := 0
	for weight in weights:
		total += int(weight)
	return total

static func roll_pack_detail(style: String, missed: int, rng: Dictionary = {}) -> Dictionary:
	if rng.is_empty():
		rng = {"rng": maxi(1, randi())}
	var pack: Dictionary = PACKS[style]
	var stars: Array[int] = []
	var upgrades: Dictionary = {}
	for i in CARDS_PER_PACK:
		stars.append(roll_star(pack.weights, rng))
	if stars.count(1) == CARDS_PER_PACK:
		var floor_idx := Random.random_index(rng, CARDS_PER_PACK)
		var floor_to := int(card_rules.floor_star)
		upgrades[floor_idx] = {"from": stars[floor_idx], "to": floor_to, "reason": "floor"}
		stars[floor_idx] = floor_to
	if missed + 1 >= int(pack.pity) and not 5 in stars:
		var pity_idx := Random.random_index(rng, CARDS_PER_PACK)
		var pity_to: int = int(pack.weights.size())
		upgrades[pity_idx] = {"from": stars[pity_idx], "to": pity_to, "reason": "pity"}
		stars[pity_idx] = pity_to
	return {"stars": stars, "upgrades": upgrades}

static func roll_pack(style: String, missed: int, rng: Dictionary = {}) -> Array[int]:
	return roll_pack_detail(style, missed, rng).stars

static func pity_after(missed: int, stars: Array[int]) -> int:
	return 0 if 5 in stars else missed + 1

static func card_payout(base: int, first_copy: bool) -> int:
	@warning_ignore("integer_division")
	var ratio: Array = card_rules.first_copy
	return (int(ratio[0]) * base + int(ratio[1]) - 1) / int(ratio[1]) if first_copy else base

static func stand_item(style: String, missed: int) -> Dictionary:
	var pack: Dictionary = PACKS[style]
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
	var floor_gain := pow(probabilities[0], CARDS_PER_PACK) * float(pack.pay[int(card_rules.floor_star) - 1] - pack.pay[0])
	var replaced_mean := (mean - five * float(pack.pay[4])) / (1.0 - five)
	replaced_mean += floor_gain / (no_five * CARDS_PER_PACK)
	var pack_mean := CARDS_PER_PACK * mean + floor_gain + forced * (float(pack.pay[4]) - replaced_mean)
	return {"style":style,"name":pack.name,"price":pack_price(style),"pay":PACKS[style].pay,
		"probabilities":probabilities,"card_five":five,"pack_five":next_five,
		"five_star":long_run_five,"next_five":1.0 if missed + 1 >= limit else next_five,
		"missed":missed,"pity":limit,"rtp":pack_mean / float(pack.price),
		"card_count":CARDS_PER_PACK,"floor_star":int(card_rules.floor_star),"page_reward":page_reward(),
		"first_ratio":float(card_rules.first_copy[0]) / float(card_rules.first_copy[1])}

# 购买时登记卡牌并确定返还金额，调用方在翻完后入账。
static func collect(model: RefCounted, art: RefCounted, style: String, pack_id: StringName) -> Resource:
	var profile: Dictionary = model.state.profile
	var dex: Dictionary = profile.card_dex
	var pack: Dictionary = PACKS[style]
	var payload := Payload.new()
	payload.pack_id=pack_id
	payload.pack_style=style
	var pool := catalog()
	var rng := {"rng": int(profile.card_pack_rng)}
	var missed: int = profile.card_pity[style]
	var detail := roll_pack_detail(style, missed, rng)
	var stars: Array[int] = detail.stars
	profile.card_pity[style] = pity_after(missed, stars)
	var refund := 0
	var new_ids: Array = []
	for i in CARDS_PER_PACK:
		var entry: Dictionary = pool.pop_at(Random.random_index(rng, pool.size()))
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
	profile.card_pack_rng = rng.rng
	payload.meta={"title":pack.name,"price":pack_price(style),"coin_total":refund,
		"balance":profile.coins,"new_ids":new_ids,"upgrades":detail.upgrades,
		"pity_after":profile.card_pity[style],"pity_limit":int(pack.pity),"close_label":"返回机台"}
	return payload
