extends RefCounted

const Routes = preload("res://scripts/garden_guard/s5_routes.gd")
const RANGED = ["longneck", "mushroom", "deepseek", "claude"]
const SKILL_CARDS = {"whistle_focus":"route_whistle", "bean_bomb":"route_bomb", "radish_aid":"route_aid"}
const FORM_RARITIES = {
	"bigmouth_bastion":"blue", "bigmouth_counter":"purple",
	"mushroom_chain":"purple", "mushroom_mycelium":"blue",
	"bell_resonance":"blue", "bell_calm":"purple",
	"deepseek_fan":"blue", "deepseek_pool":"purple",
	"claude_fold":"blue", "claude_trap":"purple",
}
const CARDS = {
	"route_ranged":{"title":"远程火力","change":"远程守卫普通攻击力 +3。","icon":"leaf_projectile","rarity":"green","weight":24},
	"route_attack":{"title":"全队火力","change":"所有攻击型守卫普通攻击力 +3。","icon":"attack_icon","rarity":"purple","weight":9},
	"route_speed":{"title":"快攻节奏","change":"攻击型守卫普攻攻速 +15%。","icon":"s4_speed","rarity":"blue","weight":16},
	"route_heal":{"title":"强化治疗","change":"叶帽医师普通治疗量 +4。","icon":"s4_command_aid","rarity":"green","weight":20},
	"route_health":{"title":"厚实防线","change":"守卫生命上限 +8，存活守卫同时恢复 8 生命。","icon":"shield_icon","rarity":"green","weight":20},
	"route_recruit":{"title":"招募折扣","change":"此后招募守卫少花 1 粮，最低 1 粮。","icon":"supply_satchel","rarity":"blue","weight":12},
	"route_facility":{"title":"设施折扣","change":"此后布设设施少花 1 粮，最低 1 粮。","icon":"s3_pod_ready","rarity":"green","weight":16},
	"route_whistle":{"title":"强袭哨声","change":"主动技能「哨声集火」伤害 +8。","icon":"s4_command_focus","rarity":"blue","weight":14},
	"route_bomb":{"title":"强效爆豆","change":"主动技能「爆豆荚」对每个命中来客的伤害 +10。","icon":"s5_tool_bomb","rarity":"purple","weight":10},
	"route_aid":{"title":"强化急救","change":"主动技能「萝卜急救」治疗量 +10。","icon":"s4_command_aid","rarity":"blue","weight":14},
	"route_rainbow":{"title":"齐力攻势","change":"攻击型守卫普通攻击力 +3，普攻攻速 +15%。","icon":"attack_icon","rarity":"rainbow","weight":3},
}

static func display(m: RefCounted, id: String) -> Dictionary:
	var card: Dictionary = CARDS[id].duplicate()
	if not m.new_skill_kit():return card
	match id:
		"route_whistle":card.merge({"title":"结实豆车","change":"主动技能「顺垄豆车」对每个命中目标的物理伤害 +8。"},true)
		"route_bomb":card.merge({"title":"鼓声更久","change":"主动技能「开工鼓」的攻速提升多持续半秒。"},true)
		"route_aid":card.merge({"title":"萝卜浓汤","change":"主动技能「萝卜汤」的即时治疗多回 10 点。"},true)
	return card

static func rarity(id: String) -> String:
	return CARDS.get(id, {}).get("rarity", FORM_RARITIES.get(id, "white"))

static func attack_bonus(id: String, actor: String) -> int:
	return 3 if id in ["route_attack", "route_rainbow"] or (id == "route_ranged" and actor in RANGED) else 0

static func attack_rate(id: String, damage: int) -> float:
	return 1.15 if damage > 0 and id in ["route_speed", "route_rainbow"] else 1.0

static func draw(pool: Array, rng: Array) -> String:
	var total := 0
	for id in pool:
		total += CARDS.get(id, {}).get("weight", 24)
	var roll := Routes.uniform(rng, total)
	for id in pool:
		roll -= CARDS.get(id, {}).get("weight", 24)
		if roll < 0:
			return id
	return ""

static func candidates(m: RefCounted, survivors: Array, rng: Array) -> Array:
	var b: Dictionary = m.state.battle
	var guards := survivors.filter(func(guard): return guard.actor in m.state.profile.unlocked)
	var actors := guards.map(func(guard): return guard.actor)
	var forms: Array = m.rules.forms.filter(func(form):
		if not form.actor in actors or not m.Balance.form_allowed(m, form.id):
			return false
		if form.actor != "bell":
			return true
		var calm: bool = form.id == "bell_calm"
		return guards.any(func(guard):
			return guard.actor == "bell" and m.combat.bell_targets(guard, guards, calm).size() >= (1 if calm else 2)))
	var result: Array = []
	if not forms.is_empty():
		# Draw the actor first so each deployed guard type has an equal chance.
		var form_actors: Array = []
		for form in forms:
			if not form.actor in form_actors:
				form_actors.append(form.actor)
		var actor: String = form_actors[Routes.uniform(rng, form_actors.size())]
		forms = forms.filter(func(form): return form.actor == actor)
		result.append(forms[Routes.uniform(rng, forms.size())].id)

	var tactics: Array = ["route_health"]
	if actors.any(func(actor): return m.stats(actor).damage > 0):
		tactics.append_array(["route_attack", "route_speed", "route_rainbow"])
	if actors.any(func(actor): return actor in RANGED):
		tactics.append("route_ranged")
	if "healer" in actors:
		tactics.append("route_heal")
	for skill in SKILL_CARDS:
		# Early campaign slots already hold the default skills while their
		# buttons are locked. Query the same expedition snapshot as the HUD.
		if skill in b.tools and m.tool_open(skill):
			tactics.append(SKILL_CARDS[skill])
	while result.size() < 2 and not tactics.is_empty():
		var id := draw(tactics, rng)
		result.append(id)
		tactics.erase(id)
		# Keep the second tactical choice distinct when there is no mechanism card.
		if id in ["route_ranged", "route_attack", "route_rainbow"]:
			tactics.erase("route_attack")
			tactics.erase("route_ranged")
			tactics.erase("route_rainbow")
			if id == "route_rainbow":
				tactics.erase("route_speed")
		elif id == "route_speed":
			tactics.erase("route_rainbow")

	var economy: Array = ["field_rations"]
	if m.facilities_open(): economy.append("route_facility")
	if m.state.profile.unlocked.any(func(actor): return m.definition(actor).cost > 1):
		economy.append("route_recruit")
	while result.size() < 3:
		var id := "field_rations" if actors.is_empty() and "field_rations" in economy else draw(economy, rng)
		result.append(id)
		economy.erase(id)
	return result
