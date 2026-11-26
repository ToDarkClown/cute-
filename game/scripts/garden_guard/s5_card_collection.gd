extends RefCounted

const Balance = preload("res://scripts/garden_guard/s5_balance.gd")
const Card = preload("res://scripts/card_pack/card_data.gd")
const Payload = preload("res://scripts/card_pack/pack_payload.gd")

const NAME = "萝卜卡包"
const PACKS = {
	"normal": {"name":"普通卡包","price":19,"weights":[77,12,9,1,1]},
	"premium": {"name":"高级卡包","price":29,"weights":[53,26,16,3,2]},
	"deluxe": {"name":"豪华卡包","price":59,"weights":[0,10,79,6,5]},
}
const LEGACY_PACK_PRICES = {"normal": 20, "premium": 30, "deluxe": 59}
const PAYOUTS = [2, 5, 8, 28, 66]
const PREVIOUS_PAYOUTS = [1, 2, 4, 18, 70]
const LEGACY_DUPLICATE_PAYOUTS = [3, 9, 22, 90, 350]
const COUNT_LIMIT = 1000000000
const PAGE_SIZE := 9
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
	var legacy: bool = value.has("bonus")
	if (legacy and not value.bonus in [0, 30]) or not value.get("cards") is Array or value.cards.size() != 5:
		return false
	var seen := {}
	for card in value.cards:
		if not card is Dictionary or not card.get("id") is String or seen.has(card.id):
			return false
		if not number.call(card.get("star"), 1, PAYOUTS.size(), true) or not has_cell(dex, card.id, int(card.star)):
			return false
		var tier := int(card.star) - 1
		var allowed := [0, LEGACY_DUPLICATE_PAYOUTS[tier]] if legacy else [PAYOUTS[tier], PREVIOUS_PAYOUTS[tier]]
		if not card.get("coins") in allowed:
			return false
		seen[card.id] = true
	return true

static func pending_record(payload: Resource) -> Dictionary:
	var cards: Array = []
	for card in payload.cards:
		cards.append({"id": String(card.card_id), "star": card.star, "coins": card.coin_value})
	return {"id": String(payload.pack_id), "style": payload.pack_style, "price": payload.meta.price, "cards": cards}

static func restore_pending(record: Dictionary, art: RefCounted) -> Resource:
	var payload := Payload.new()
	payload.pack_id = StringName(record.id)
	payload.pack_style = record.style
	var entries := {}
	for entry in catalog():
		entries[entry.id] = entry
	var refund := 0
	for saved in record.cards:
		var card := make_card(entries[saved.id], int(saved.star), art)
		# 旧包保留已标明的金额，原本没有返币的卡按现行星级金额结算。
		card.coin_value = int(saved.coins) if saved.coins > 0 else PAYOUTS[card.star - 1]
		refund += card.coin_value
		payload.cards.append(card)
	var pack: Dictionary = PACKS[record.style]
	var price := int(record.get("price", LEGACY_PACK_PRICES[record.style]))
	payload.meta = {"title": pack.name, "price": price, "coin_total": refund}
	return payload

static func make_card(entry: Dictionary, star: int, art: RefCounted) -> Resource:
	var card := Card.new()
	card.card_id = StringName(entry.id)
	card.display_name = entry.name
	card.kind = entry.kind
	card.role_text = entry.role
	card.front_texture = art.card_portrait(entry.actor)
	card.star = star
	return card

static func roll_star(weights: Array) -> int:
	var roll := randi_range(1,100)
	for i in weights.size():
		roll-=int(weights[i])
		if roll<=0:return i+1
	return weights.size()

# 购买时登记卡牌并确定返还金额，调用方在翻完后入账。
static func collect(model: RefCounted, art: RefCounted, style: String, pack_id: StringName) -> Resource:
	var profile: Dictionary = model.state.profile
	var dex: Dictionary = profile.card_dex
	var pack: Dictionary = PACKS[style]
	var payload := Payload.new()
	payload.pack_id=pack_id
	payload.pack_style=style
	var pool := catalog()
	pool.shuffle()
	var refund := 0
	var new_ids: Array = []
	for entry in pool.slice(0,5):
		var id: String = entry.id
		var card := make_card(entry, roll_star(pack.weights), art)
		card.coin_value = PAYOUTS[card.star - 1]
		refund += card.coin_value
		payload.cards.append(card)
		if dex.has(id):
			var stars: Array = dex[id].get("stars", [int(dex[id].best_star)])
			if card.star not in stars:
				stars.append(card.star)
			dex[id].stars = stars
			dex[id].count=mini(COUNT_LIMIT,int(dex[id].count)+1)
			dex[id].best_star=maxi(dex[id].best_star,card.star)
		else:
			dex[id]={"count":1,"best_star":card.star,"stars":[card.star]}
			profile.card_dex_new.append(id)
			new_ids.append(id)
	payload.meta={"title":pack.name,"price":pack.price,"coin_total":refund,
		"balance":profile.coins,"new_ids":new_ids,"close_label":"返回机台"}
	return payload
