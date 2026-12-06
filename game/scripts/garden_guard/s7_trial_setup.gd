extends RefCounted

const Growth := preload("res://scripts/garden_guard/s7_growth.gd")
const Profiles := preload("res://scripts/garden_guard/s7_growth_profiles.gd")
const Wallet := preload("res://scripts/garden_guard/economy/wallet.gd")
const TARGETS := ["battle", "main", "talents", "partners", "garden", "editor"]
const LIMITS := {"progress_after":4096, "starting_coins":Wallet.MAX_BALANCE, "partner_stars":3}

static func validate(options: Dictionary) -> String:
	var growth: Variant = options.get("growth", "C")
	if not growth is String or (not growth.is_empty() and not Profiles.PROFILES.has(growth)):
		return "未知成长档案"
	if options.get("recruits", "natural") not in ["natural", "all"]:
		return "未知守卫解锁方式"
	if options.get("target", "battle") not in TARGETS:
		return "未知试炼入口"
	if options.get("block_rules", "S7-3C") not in ["S7-3B", "S7-3C"]:
		return "未知阻挡规则"
	var opening: Variant = options.get("opening", [])
	if not opening is Array or opening.size() > 8:
		return "开场布阵需要守卫和草垫编号"
	for placement in opening:
		if not placement is Dictionary or not placement.get("actor") is String or not placement.get("pad") is int:
			return "开场布阵需要守卫和草垫编号"
	for field in LIMITS:
		var value: Variant = options.get(field)
		var maximum: int = LIMITS[field]
		if value != null and (not value is int or value < 0 or value > maximum):
			return "%s 需要 0–%d 的整数" % [field, maximum]
	if options.get("partner_ranks") != null and options.get("partner_stars") != null:
		return "请在统一星级和单独专精中选择一种"
	for category in ["talents", "partners"]:
		var field: String = {"talents":"talent_ranks", "partners":"partner_ranks"}[category]
		var ranks: Variant = options.get(field)
		if ranks == null:
			continue
		if not ranks is Dictionary:
			return "成长等级需要使用节点编号与等级对应表"
		if category == "talents" and (options.get("max_talents", false) or options.get("legacy_full", false)):
			return "请在满天赋和自定义天赋中选择一种"
		for key in ranks:
			var item: Dictionary = Growth.items().get(key, {})
			if item.get("kind") != category or not ranks[key] is int or ranks[key] < 0 or ranks[key] > item.levels.size():
				return "未知成长节点或超出等级上限：" + str(key)
	return ""

static func apply_growth(model: RefCounted, options: Dictionary) -> void:
	var ranks: Dictionary = options.get("talent_ranks") if options.get("talent_ranks") != null else {}
	ranks = ranks.duplicate()
	if options.get("max_talents", false):
		for key in Growth.items():
			var item: Dictionary = Growth.items()[key]
			if item.kind == "talents":
				ranks[key] = item.levels.size()
	for key in ranks:
		if ranks[key] > 0:
			grant_talent(model, key, ranks[key])
	var partners: Dictionary = options.get("partner_ranks") if options.get("partner_ranks") != null else {}
	partners = partners.duplicate()
	if options.get("partner_stars") != null:
		for key in Growth.config().partners:
			partners[key] = options.partner_stars
	for key in partners:
		if partners[key] > 0:
			model.state.profile.growth_ranks[key] = partners[key]
	if options.get("starting_coins") != null:
		model.add_coins(int(options.starting_coins) - int(model.state.profile.coins))

static func grant_talent(model: RefCounted, id: String, rank: int) -> void:
	var parent: String = Growth.items()[id].parent
	if not parent.is_empty() and Growth.rank(model.state.profile, parent) == 0:
		grant_talent(model, parent, 1)
	model.grant_tree_node(id)
	model.state.profile.growth_ranks[id] = maxi(rank, Growth.rank(model.state.profile, id))
