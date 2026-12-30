extends "res://scripts/garden_guard/s4_frozen/camp_goals.gd"
const PetProfiles = preload("res://scripts/garden_guard/s5_pet_profiles.gd")
const FunShop18 = preload("res://scripts/garden_guard/m18_fun_shop.gd")
const Routes=preload("res://scripts/garden_guard/s5_routes.gd")
const Arcade=preload("res://scripts/garden_guard/s5_arcade.gd")
const Levels=preload("res://scripts/garden_guard/s5_procedural_levels.gd")
const MarbleLevels=preload("res://scripts/garden_guard/s5_marble_levels.gd")
const Garden=preload("res://scripts/garden_guard/s5_garden.gd")
const Growth=preload("res://scripts/garden_guard/s7_growth.gd")
const SkyProgress = preload("res://scripts/garden_guard/sky_progress.gd")
var sky_run: RefCounted
const Economy := preload("res://scripts/garden_guard/economy/rules.gd")
const Registry := preload("res://scripts/garden_guard/economy/arcade_registry.gd")
const Wallet := preload("res://scripts/garden_guard/economy/wallet.gd")
const AFFECTION_GREETING = 2
const AFFECTION_MAX = 5
const VISITOR_MATERIAL_NAMES := {"leaf": "叶菜", "root": "萝卜", "bean": "毛豆"}
const TOYS = {
	"bell_ball": {"name": "小铃球", "price": 30, "description": "拖开再松手，铃球滚回来，伙伴会追着它看。"},
	"pinwheel": {"name": "纸风车", "price": 45, "description": "点一下或拖动，让风车转起来。"},
	"bubbles": {"name": "泡泡水", "price": 35, "description": "吹起泡泡，小伙伴会追过去戳破。"},
	"feather": {"name": "羽毛棒", "price": 40, "description": "拖动羽毛棒，小伙伴会跟着跑。"},
	"yarn": {"name": "毛线球", "price": 45, "description": "向前滚动，等伙伴扑上来。"},
	"music_box": {"name": "音乐盒", "price": 60, "description": "打开盒盖，陪伙伴听一段旋律。"},
}
const REACTIONS = {
	"bigmouth": {"close": "celebrate", "reply": "大嘴高兴地蹦了一下", "comfort": "大嘴把脑袋靠过来，等你再来一局", "neighbor": "healer",
		"photo": {"title": "挨在一起", "clip": "pet_end", "frame": 2, "text": "大嘴把脸凑过来，和团子兔挤在镜头前。", "x": 149}},
	"healer": {"close": "pet_end", "reply": "医师朝你轻轻点头", "comfort": "医师收好叶帽，说下次稳一点", "neighbor": "bigmouth",
		"photo": {"title": "叶帽和小兔", "clip": "celebrate", "frame": 2, "text": "叶帽医师举起叶帽，团子兔在旁边抬头看。", "x": 169}},
	"longneck": {"close": "pet_end", "reply": "长颈探头来看分数", "comfort": "长颈把脖子放低，安静陪你坐一会儿", "neighbor": "fog", "trim": "rapid_icon",
		"photo": {"title": "把头凑低一点", "clip": "pet_start", "frame": 1, "text": "长颈把头放低，等团子兔也凑进镜头。", "x": 145}},
	"fog": {"close": "play", "reply": "雾团轻轻晃了两下", "comfort": "雾团靠在你手边，慢慢散开又聚起来", "neighbor": "longneck", "trim": "slow_icon",
		"photo": {"title": "雾里挨着坐", "clip": "play", "frame": 2, "text": "雾团贴在团子兔旁边，一起朝镜头看。", "x": 148}},
	"mushroom": {"close": "celebrate", "reply": "蘑菇抖了抖伞帽", "comfort": "蘑菇把伞帽压低，替你挡了挡风", "neighbor": "bell", "trim": "flower_decoration",
		"photo": {"title": "伞帽下的合照", "clip": "celebrate", "frame": 2, "text": "蘑菇投手摆好伞帽，团子兔在旁边等快门。", "x": 154}},
	"bell": {"close": "play", "reply": "团子摇铃回应", "comfort": "团子轻轻摇了下铃，没有多说什么", "neighbor": "healer",
		"photo": {"title": "铃声里的合照", "clip": "play", "frame": 2, "text": "铃铛响了一声，团子兔正好转过头来。", "x": 175}},
	"deepseek": {"close": "play", "reply": "鸡太美得意地拍了两下球", "comfort": "鸡太美把球抱在怀里，等你下次投", "neighbor": "claude", "trim": "s5_hanging_deepseek",
		"photo": {"title": "小院里的投篮", "clip": "play", "frame": 3, "text": "鸡太美拍了拍球，团子兔在旁边等着接。", "x": 158}},
	"claude": {"close": "play", "reply": "萝卜猫碰了碰纸巾，尾巴悄悄往回勾", "comfort": "萝卜猫把纸巾推过来，尾巴盖住爪子", "neighbor": "deepseek", "trim": "s5_hanging_claude",
		"photo": {"title": "萝卜还是纸巾", "clip": "play", "frame": 3, "text": "萝卜猫的爪子伸向纸巾盒，尾巴已经把萝卜勾回了身边。", "x": 157}},
}
var animation_revision := 0
## 结算页的伙伴一句话：cheer 报喜，comfort 只做轻量鼓励（失败、零金币时用）。
static func reaction_line(actor: String, mood: String = "cheer") -> String:
	var entry: Dictionary = REACTIONS.get(actor, {})
	if entry.is_empty():
		return ""
	if mood == "comfort":
		return str(entry.get("comfort", entry.get("reply", "")))
	return str(entry.get("reply", ""))
var auto_retry_after: Dictionary = {}
var reaction_food := ""
var affection_pose := ""
var pending_affection := ""
var pending_affection_actor := ""

static func install_affection(camp: Dictionary) -> void:
	PetProfiles.install(camp)
	if not camp.has("companion_affection"):
		camp.companion_affection = {"experiences": {}, "photos": [], "toys": []}

static func install_s5(s: Dictionary, new_profile: bool = false) -> void:
	var c=s.camp
	install_affection(c)
	c.selected_companion_id=c.get("guardian","bigmouth");c.friendship.deepseek=0;c.friendship.claude=0
	c.meals={"leaf_roll":0,"root_bun":0,"bean_cookie":0,"garden_plate":0};c.tastes=[];c.activity={};c.activity_counter=0;c.activity_done=[];c.activity_records=[]
	c.cooking={"recipe":"","steps":0,"id":0};c.cooking_counter=0;c.cooked=[];c.life_clip="idle";c.life_elapsed=0.0;c.life_follow="";c.intro_seen=false;c.intro_seeded=false
	s.profile.s5_events=[];s.profile.route_history=[];s.profile.tools=["whistle_focus","radish_aid"]
	s.settings.auto_aim_pause=false;s.settings.easy_play=false;s.settings.pet_large=false;s.settings.companion_window={};s.settings.s5_tutorials=[]
	if new_profile:
		c.crop=true;c.crop_id="daikon";c.remaining=0.0;c.watered=false;c.cycle+=1;c.intro_seeded=true;c.active_wish="wish_bigmouth_1"
func select_actor(id: String) -> bool:
	if not id in m.state.profile.unlocked or not m.state.camp.activity.is_empty():return false
	if id != m.state.camp.selected_companion_id:
		pending_affection = ""
	var c=m.state.camp;c.selected_companion_id=id;c.guardian=id;c.sleep=false;animate("idle");return true
func select_wish(id: String) -> bool:
	var w=m.lookup(m.rules.wishes,id)
	if w.is_empty() or not available(w) or not m.state.camp.activity.is_empty():return false
	if not super.select_wish(id):return false
	return select_actor(w.actor)
func action(kind: String) -> void:
	var w=wish()
	if kind=="visitor" or (not w.is_empty() and w.actor==m.state.camp.selected_companion_id):super.action(kind)
func status() -> String:
	var w=wish()
	if w.is_empty():return "从下方选一个伙伴心愿。"
	if ready():return w.title+" · 已完成，可领取奖励"
	var parts: Array[String] = []
	for id in Garden.CROP_MATERIALS:
		var material: String = Garden.material(id)
		if need(material) > 0:
			parts.append("%s %d 份" % [m.crop_name(id), need(material)])
	var lines: Array[String] = [w.title]
	if not parts.is_empty():lines.append("还需交付："+"、".join(parts))
	if not progress(w.id).action:
		lines.append("还需互动："+{"pet":"摸摸伙伴","feed":"喂免费点心","water":"给作物浇水","visitor":"招呼访客","meal":"喂料理","play_pea":"玩接种子","play_ball":"玩弹球消砖"}.get(w.action,w.action))
	return "\n".join(lines)
func animate(clip: String, follow: String = "") -> void:
	var c=m.state.camp
	if clip != "celebrate" or c.life_clip != "eat":
		reaction_food = ""
	affection_pose = ""
	c.life_clip=clip;c.life_elapsed=0.0;c.life_follow=follow;animation_revision+=1

func knows_favorite(actor: String) -> bool:
	return ("%s|%s" % [actor, m.s5.favorite_meals[actor]]) in m.state.camp.tastes

func affection(actor: String) -> int:
	if actor not in m.s5.companions:
		return 0
	var camp: Dictionary = m.state.camp
	var total: int = camp.companion_affection.experiences.get(actor, []).size()
	for food in m.s5.recipes:
		if actor + "|" + food.id in camp.tastes:
			total += 1
	return mini(AFFECTION_MAX, total)

func record_experience(actor: String, experience: String) -> void:
	if actor not in m.s5.companions:
		return
	var before := affection(actor)
	var records: Dictionary = m.state.camp.companion_affection.experiences
	var seen: Array = records.get(actor, [])
	if experience not in seen and before < AFFECTION_MAX:
		seen.append(experience)
		records[actor] = seen
		affection_milestone(actor, before)

func affection_milestone(actor: String, before: int) -> void:
	var after := affection(actor)
	if before < AFFECTION_MAX and after >= AFFECTION_MAX:
		pending_affection = "close"
	elif before < AFFECTION_GREETING and after >= AFFECTION_GREETING:
		pending_affection = "greet"
	else:
		return
	pending_affection_actor = actor

func show_affection(kind: String) -> bool:
	var c: Dictionary = m.state.camp
	var actor: String = c.selected_companion_id
	if not REACTIONS.has(actor) or not c.activity.is_empty() or c.life_clip == "held":
		return false
	if affection(actor) < (AFFECTION_GREETING if kind == "greet" else AFFECTION_MAX):
		return false
	if pending_affection == kind and pending_affection_actor == actor:
		pending_affection = ""
	c.sleep = false
	animate("wake" if kind == "greet" else REACTIONS[actor].close, "idle")
	affection_pose = kind
	return true

func take_photo(actor: String) -> bool:
	var c: Dictionary = m.state.camp
	if actor != c.selected_companion_id or not c.activity.is_empty() or affection(actor) < AFFECTION_MAX:
		return false
	if actor not in c.companion_affection.photos:
		c.companion_affection.photos.append(actor)
	return true

func toy_catalog() -> Dictionary:
	if not FunShop18.active():
		return TOYS
	var all := TOYS.duplicate(true)
	all.merge(FunShop18.EXTRA_TOYS, true)
	return all

func buy_toy(id: String) -> String:
	var catalog := toy_catalog()
	if not catalog.has(id):
		return "找不到这件玩具"
	var collection: Array = m.state.camp.companion_affection.toys
	if id in collection:
		return "已经拥有这件玩具"
	var entry: Dictionary = catalog[id]
	var cost: int = int(entry.price) if bool(entry.get("fixed_price", false)) else Economy.shop_price(entry.price)
	if m.state.profile.coins < cost:
		m.report_economy_rejection("funds")
		return "还差 %s 金币" % Economy.format(cost - m.state.profile.coins)
	var before: Dictionary = m.state.duplicate(true)
	if not Wallet.spend(m.state.profile, cost, "toy", "toy/"+id).ok:
		return "购买未完成"
	collection.append(id)
	return "" if m.commit_economy(before) else m.last_error

func buy_furniture(id: String) -> String:
	var allowed := ["cushion", "plant", "music_box", "bowl"]
	if FunShop18.active():
		allowed.append_array(FunShop18.EXTRA_FURNITURE.keys())
	if id not in allowed:
		return "找不到这件家具"
	var owned: Array = m.state.camp.pet_life.furniture
	if id in owned:
		return "已经拥有这件家具"
	var entry: Dictionary = FunShop18.EXTRA_FURNITURE[id] if FunShop18.EXTRA_FURNITURE.has(id) else PetProfiles.FURNITURE[id]
	var cost: int = int(entry.price) if bool(entry.get("fixed_price", false)) else Economy.shop_price(entry.price)
	if m.state.profile.coins < cost:
		m.report_economy_rejection("funds")
		return "还差 %s 金币" % Economy.format(cost - m.state.profile.coins)
	var before: Dictionary = m.state.duplicate(true)
	if not Wallet.spend(m.state.profile, cost, "furniture", "furniture/"+id).ok:
		return "购买未完成"
	owned.append(id)
	return "" if m.commit_economy(before) else m.last_error

func place_owned_ball() -> bool:
	var camp: Dictionary = m.state.camp
	if "bell_ball" not in camp.companion_affection.toys:
		return false
	if "bell_ball" not in camp.pet_life.furniture:
		camp.pet_life.furniture.append("bell_ball")
	return true

func feed_crop(id: String) -> bool:
	var camp: Dictionary = m.state.camp
	var material := Garden.material(id)
	if m.crop(id).is_empty() or camp.materials.get(material, 0) < 1:
		return false
	if not camp.activity.is_empty() or camp.life_clip == "held":
		return false
	camp.materials[material] -= 1
	camp.sleep = false
	action("feed")
	animate("eat", "idle")
	reaction_food = id
	return true

func play_together(with_leaf: bool = false) -> bool:
	var c: Dictionary = m.state.camp
	if not c.activity.is_empty() or c.life_clip == "held":
		return false
	c.sleep = false
	if with_leaf:
		record_experience(c.selected_companion_id, "leaf")
	animate("play", "idle")
	return true
func busy() -> bool:
	var c=m.state.camp
	return not c.activity.is_empty() or c.life_clip in ["held","eat","pet_start","pet_loop","pet_end","land","celebrate","wake","sleep_start"]
func care(kind: String) -> bool:
	var c=m.state.camp
	if kind=="sleep":
		if not c.activity.is_empty() or c.life_clip=="held":return false
		c.sleep=not c.sleep;animate("sleep_start" if c.sleep else "wake","sleep_loop" if c.sleep else "idle");return true
	if not kind in ["pet","feed"] or not c.activity.is_empty() or c.life_clip=="held":return false
	if kind == "pet" and c.life_clip in ["pet_start", "pet_loop", "pet_end"]:
		return false
	c.sleep=false
	c.care_in=20.0;action(kind)
	record_experience(c.selected_companion_id, "pet" if kind == "pet" else "snack")
	c.pet_release=false;c.pet_held=false;animate("pet_start" if kind=="pet" else "eat","pet_loop" if kind=="pet" else "idle");return true
func end_pet() -> void:
	var c=m.state.camp
	c.pet_held=false
	if c.life_clip=="pet_start" or (c.life_clip=="pet_loop" and c.life_elapsed<.8):c.pet_release=true
	elif c.life_clip=="pet_loop":animate("pet_end","idle")
func claim() -> bool:
	if not super.claim():return false
	animate("celebrate","idle");return true

static func visitor_material_name(material: String) -> String:
	return String(VISITOR_MATERIAL_NAMES.get(material, material))

static func visitor_reply_text(visitor: Dictionary) -> String:
	return String(visitor.get("reply", "")).trim_prefix("赠送后的额外回信：")

func visitor_gift_stock(visitor: Dictionary) -> int:
	return int(m.state.camp.materials.get(String(visitor.get("gift_material", "")), 0))

func wish_needs_visitor() -> bool:
	var w := wish()
	return not w.is_empty() and not w.id in m.state.camp.claimed \
		and String(w.get("action", "")) == "visitor" and not bool(progress(w.id).get("action", false))

func visitor_interact(kind: String) -> bool:
	if not super.visitor_interact(kind):
		return false
	var c: Dictionary = m.state.camp
	if kind != "later" and c.activity.is_empty() and c.life_clip != "held":
		c.sleep = false
		animate("celebrate" if kind == "gift" else "wake", "idle")
	return true

func visitor_feedback(visitor: Dictionary, kind: String, wish_done: bool, first_seen: bool) -> String:
	var name := String(visitor.get("name", "访客"))
	if kind == "later":
		return "已请 %s 下次再来" % name
	if kind == "gift":
		var mat := visitor_material_name(String(visitor.get("gift_material", "")))
		var reply := visitor_reply_text(visitor)
		var text := "已送出 1 份%s · %s" % [mat, reply] if not reply.is_empty() else "已向 %s 送出 1 份%s" % [name, mat]
		return text + " · 心愿互动已完成" if wish_done else text
	var suffix := "当前心愿互动已完成" if wish_done else "已记入访客册" if first_seen else "下次再来串门"
	return "已向 %s 打招呼 · %s" % [name, suffix]
func meal_total() -> int:
	var n=0
	for v in m.state.camp.meals.values():n+=v
	return n
func farm(crop_id: String = "daikon", gift: bool = false, automatic: bool = false) -> String:
	var camp: Dictionary = m.state.camp
	if not camp.crop:
		var result := super.farm(crop_id, gift)
		if camp.crop:
			camp.remaining = production_seconds(crop_id)
		return result
	if gift:
		var result := super.farm(crop_id, gift)
		if not camp.crop:
			reset_reserve(camp)
		return result
	var name: String = m.crop_name(camp.crop_id)
	if camp.remaining > 0:
		return name + "正在慢慢长大"
	if camp.cycle in camp.harvested:
		return "已经收下这一株"

	var before: Dictionary = m.state.duplicate(true)
	var units := harvest_units(camp)
	if not consume_automation(camp, units, automatic):
		return "已成熟 · 等待托管额度"
	reset_reserve(camp)
	camp.crop = false
	camp.harvested.append(camp.cycle)
	if camp.harvested.size() > 128:
		camp.harvested = camp.harvested.slice(-128)
	var material := Garden.material(camp.crop_id)
	var stock: int = camp.materials.get(material, 0)
	var message := "已收获" + name
	if stock < Garden.CAPACITY:
		camp.materials[material] = mini(Garden.CAPACITY, stock + units)
		message = name + " +%d" % (camp.materials[material] - stock)
	if m.state.profile.supply < 3:
		var supply := mini(units, 3 - int(m.state.profile.supply))
		m.state.profile.supply += supply
		message += " · 补给 +%d" % supply
	var earned := Wallet.credit(m.state.profile,
		production_coins(camp.crop_id) * units, "garden",
		"garden/1/%d" % camp.cycle, "garden/1", int(camp.cycle))
	if not earned.ok:
		m.rollback_economy(before)
		return "已经收下这一株"
	m.state.profile.garden_harvests += units
	m.update_achievements()
	if automatic:
		camp.crop = true
		camp.crop_id = auto_seed()
		camp.remaining = production_seconds(camp.crop_id)
		camp.watered = false
		camp.cycle += 1
	if not m.commit_economy(before):
		if automatic:auto_retry_after[-1] = m.state.camp.online + 5.0
		return m.last_error
	return message + " · 获得金币 +" + Economy.format(earned.applied)

func begin_cooking(id: String) -> bool:
	if m.lookup(m.s5.recipes,id).is_empty():return false
	var c=m.state.camp
	if c.cooking.recipe==id:return true
	c.cooking_counter+=1;c.cooking={"id":c.cooking_counter,"recipe":id,"steps":0};return true
func stir() -> bool:
	var c=m.state.camp
	if c.cooking.recipe.is_empty() or c.cooking.steps>=3:return false
	c.cooking.steps+=1;return true
func cook() -> bool:
	var c=m.state.camp;var q=c.cooking;var r=m.lookup(m.s5.recipes,q.recipe)
	if r.is_empty() or q.steps!=3 or q.id in c.cooked or meal_total()>=6:return false
	for key in r.materials:
		if c.materials[key]<r.materials[key]:return false
	for key in r.materials:c.materials[key]-=r.materials[key]
	c.meals[r.id]+=1;c.cooked.append(q.id);c.cooked=c.cooked.slice(-128);c.cooking={"id":q.id,"recipe":"","steps":0};return true
func cook_once(id: String) -> bool:
	var r=m.lookup(m.s5.recipes,id);var c=m.state.camp
	if r.is_empty() or meal_total()>=6:return false
	for key in r.materials:
		if c.materials[key]<r.materials[key]:return false
	if not begin_cooking(id):return false
	c.cooking.steps=3
	return cook()
func feed_meal(id: String) -> bool:
	var c=m.state.camp
	if not c.meals.has(id) or c.meals[id]<=0 or not c.activity.is_empty() or c.life_clip=="held":return false
	c.sleep=false
	var before := affection(c.selected_companion_id)
	c.meals[id]-=1;var key=c.selected_companion_id+"|"+id;var first=not key in c.tastes
	if first:c.tastes.append(key)
	if first:
		affection_milestone(c.selected_companion_id, before)
	var favorite=m.s5.favorite_meals[c.selected_companion_id]==id
	action("meal");action("feed");animate("eat","celebrate" if first or favorite else "idle")
	reaction_food = id
	return true
func start_activity(kind: String, easy: bool = false, starting_stage: int = 1) -> bool:
	var c=m.state.camp
	if kind == SkyProgress.KIND:
		if not c.activity.is_empty():
			return false
		c.activity_counter += 1
		c.activity_result = {}
		c.sleep = false
		c.activity = SkyProgress.open(c)
		Levels.world(c)
		sky_run = null
		animate("idle")
		return true
	if (kind not in Arcade.NAMES and kind not in Arcade.Slots.NAMES) or not c.activity.is_empty():return false
	if starting_stage < 1:return false
	if starting_stage > 1 and kind not in ["play_ball", "play_marble", "play_bubble"]:return false
	if kind == "play_ball":
		starting_stage = clampi(starting_stage, 1, Arcade.Deluxe.Breakout.Data.MAX_STAGE)
		if starting_stage > breakout_checkpoint():return false
	# 连珠小径 is an endless ladder: the save decides which level is next.
	if kind == "play_marble" and starting_stage <= 1:
		starting_stage = maxi(1, int(Levels.progress(c, kind).get("level", 1)))
	c.sleep=false
	c.activity_counter+=1;c.activity_result={}
	if kind in Arcade.Slots.NAMES:
		c.activity=Arcade.Slots.new_game(kind,randi())
		if kind == Arcade.Slots.FRUIT:
			var book: Dictionary = c.get("fruit_v4", Arcade.Slots.Fruit.history_default())
			c.activity.repeat_bets = book.bets.duplicate()
	else:
		c.activity=Arcade.new_game(kind,Routes.stream(c.activity_counter,"camp",kind),easy,starting_stage,
			Levels.world(c))
		# 泡泡龙 的关卡纪录和弹球消砖同一种可选条目；旧存档只是缺这个键。
		if kind == "play_bubble" and c.activity.has("bubble"):
			c.activity.bubble.best_stage = bubble_stage_record().reached
	c.activity.id=c.activity_counter;c.activity.actor=c.selected_companion_id;animate("idle");return true
func play_cabinet_round(activity_id: int, revision: int) -> bool:
	var active: Dictionary = m.state.camp.activity
	var rules = Arcade.Slots
	if not rules.is_slot(active) or active.id != activity_id or active.paused or active.round_revision != revision:
		return false
	var stake: int = (rules.bet_total(active.repeat_bets) if active.kind == rules.FRUIT else int(active.stake))
	var profile: Dictionary = m.state.profile
	if stake <= 0 or not rules.valid_stake(active.stake, false, active.kind) or not rules.valid_bets(active.repeat_bets, active.kind):
		return false
	if stake > profile.coins:
		m.report_economy_rejection("funds")
		return false

	var fruit: bool = active.kind == rules.FRUIT
	if fruit:
		m.last_error = ""
	var book: Dictionary = fruit_book() if fruit else {}
	if fruit and int(profile.coins) - stake + rules.Fruit.max_payout(active.repeat_bets, int(book.pool)) > Wallet.MAX_BALANCE:
		m.last_error = "金币即将达到上限，当前无法完整发放本轮派彩"
		return false
	var before: Dictionary = m.state.duplicate(true)
	var watermarks: Dictionary = profile.economy.watermarks
	var seq := maxi(int(watermarks.get("cabinet_stake", 0)), int(watermarks.get("cabinet_return", 0))) + 1
	var tx_id := "%s/%d" % [active.kind, seq]
	if not Wallet.spend(profile, stake, "cabinet_stake", tx_id, "cabinet_stake", seq).ok:
		return false
	var payout: int = rules.fruit_outcome(active, int(book.pool)) if fruit else rules.reel_outcome(active)
	var earned := Wallet.credit(profile, payout, "cabinet_return", tx_id, "cabinet_return", seq)
	if not earned.ok or (fruit and int(earned.applied) != payout):
		m.rollback_economy(before)
		return false
	active.paid = int(earned.applied)
	active.round_revision += 1
	if fruit:
		active.fruit_result.id = seq
		active.fruit_result.balance = int(profile.coins)
		rules.Fruit.record(book, active.fruit_result)
		m.state.camp.fruit_v4 = book
	else:
		var slot_stats: Dictionary = m.state.camp.get("slot_stats", {"spins": 0, "wins": 0, "best_lines": 0}).duplicate()
		var hit_lines := rules.winning_lines(active.grid).size()
		slot_stats.spins = mini(1_000_000_000, int(slot_stats.get("spins", 0)) + 1)
		if hit_lines > 0:
			slot_stats.wins = mini(1_000_000_000, int(slot_stats.get("wins", 0)) + 1)
		slot_stats.best_lines = maxi(int(slot_stats.get("best_lines", 0)), hit_lines)
		m.state.camp.slot_stats = slot_stats
	m.update_achievements()
	# The debit, result and credit are one save. There is no persisted
	# debit-only state for exit or process recovery to settle a second time.
	return m.commit_economy(before)

func fruit_book() -> Dictionary:
	return m.state.camp.fruit_v4 if m.state.camp.has("fruit_v4") else Arcade.Slots.Fruit.history_default()

func fruit_jackpot() -> int:
	return int(m.state.camp.get("fruit_v4", {}).get("pool", Arcade.Slots.Fruit.config.jackpot.seed))

func fruit_catalog() -> Array:
	return Arcade.Slots.Fruit.catalog(fruit_book())

func fruit_history() -> Dictionary:
	return Arcade.Slots.Fruit.history_view(fruit_book())

func fruit_snapshot() -> Dictionary:
	var activity: Dictionary = m.state.camp.activity
	return activity.get("fruit_result", {}).duplicate(true)

func bubble_stage_record() -> Dictionary:
	var entry: Variant = m.state.camp.get("bubble_stage", {})
	if not entry is Dictionary:
		return {"reached": 0, "cleared": 0}
	return {"reached": int(entry.get("reached", 0)), "cleared": int(entry.get("cleared", 0))}
func bubble_checkpoint() -> int:
	var record := bubble_stage_record()
	var reached := int(record.reached)
	var cleared := int(record.cleared)
	if reached <= 0 and cleared <= 0:
		return 1
	return clampi(maxi(reached, cleared + 1), 1, Arcade.Deluxe.Bubble.MAX_STAGE)
func breakout_checkpoint() -> int:
	return m.state.camp.get("breakout_checkpoint", 1)
func checkpoint_for(kind: String) -> int:
	if kind == "play_ball":
		return breakout_checkpoint()
	if kind == "play_bubble":
		return bubble_checkpoint()
	return 1
func breakout_best() -> Dictionary:
	var entry: Variant = m.state.camp.get("breakout_best", {})
	if not entry is Dictionary:
		return {"stage": 0, "combo": 0}
	return {"stage": int(entry.get("stage", 0)), "combo": int(entry.get("combo", 0))}
func start_activity_legacy(kind: String, easy: bool = false) -> bool:
	var c=m.state.camp
	if not kind in ["play_pea","play_ball"]+Arcade.KINDS or busy() or c.sleep:return false
	c.activity_counter+=1;var id=c.activity_counter
	c.activity_result={}
	if kind in Arcade.KINDS:
		c.activity=Arcade.legacy_new_game(kind,Routes.stream(id,"camp",kind),easy);c.activity.id=id;c.activity.actor=c.selected_companion_id;animate("idle");return true
	c.activity={"version":2,"id":id,"kind":kind,"actor":c.selected_companion_id,"elapsed":0.0,"duration":30.0 if kind == "play_pea" else 0.0,"score":0,"easy":easy,"paused":false,"spawn":0,"pea":{},"bowl_x":160.0,"ball":[160.0,145.0],"pet_x":160.0,"rng":Routes.stream(id,"camp",kind),"velocity":[85.0,-115.0],"spawn_in":.3,"lives":3,"feedback":"","feedback_for":0.0,"bricks":[]}
	if kind=="play_ball":
		for row in range(3):
			for column in range(4):c.activity.bricks.append({"x":24+column*70,"y":59+row*19,"hp":1})
	animate("idle");return true
func activity_input(p: Vector2) -> bool:
	var c=m.state.camp;var a=c.activity
	if a.is_empty() or a.paused or Arcade.Slots.is_slot(a):return false
	if a.get("version")==4:return Arcade.input(a,p)
	a.pet_x=clampf(p.x,30,290);a.bowl_x=a.pet_x;return true
func stop_activity() -> void:
	var cabinet: Dictionary = m.state.camp.activity
	if cabinet.get("kind") == Arcade.Slots.FRUIT:
		var book: Dictionary = m.state.camp.get("fruit_v4", Arcade.Slots.Fruit.history_default())
		book.bets = cabinet.repeat_bets.duplicate()
		m.state.camp.fruit_v4 = book
	var c: Dictionary=m.state.camp
	var a: Dictionary=c.activity
	if a.get("kind") == SkyProgress.KIND:
		if sky_run != null and a.phase == "flight":
			if not SkyProgress.settle(m,sky_run.phase in ["death","exit_fly","won"],sky_run.score,sky_run.loadout(),
					sky_run.economy_credit, int(sky_run.economy_seconds * 1000.0), sky_run.boss_cleared):
				return
		sky_run = null
	if not a.is_empty() and not Arcade.Slots.is_slot(a) and a.kind != SkyProgress.KIND:
		if a.kind != "play_pea" or a.get("ended", false):
			if not checkpoint_activity():return
			finish_activity()
			if not m.state.camp.activity.is_empty():
				return
	c.activity={};c.activity_result={};animate("idle")
func activity_feedback(message: String) -> void:
	var a=m.state.camp.activity;a.feedback=message;a.feedback_for=.65
func finish_activity() -> void:
	var c=m.state.camp;var a=c.activity
	if a.is_empty():
		if not c.activity_result.is_empty():m.report_economy_rejection("duplicate")
		return
	if Arcade.Slots.is_slot(a) or a.kind == SkyProgress.KIND:return
	if a.id in c.activity_done:
		if m.economy_dev != null:m.economy_dev.reject("duplicate")
		return
	var settlement_snapshot: Dictionary = m.state.duplicate(true)
	var legacy_rank := Arcade.reward_rank(a.kind, Arcade.Deluxe.Bubble.legacy_equivalent(a.bubble.credit) if a.has("bubble") else a.score)
	var earned := Registry.settle(m.state, a, Registry.credit(a), int(a.get("economy_ms", 0.0)), 0, "end",
		m.Progress.ARCADE_COINS[legacy_rank])
	if not earned.ok:return
	c.activity_done.append(a.id);c.activity_done=c.activity_done.slice(-128)
	if a.actor==c.selected_companion_id:action(a.kind)
	record_experience(a.actor, a.kind)
	var rewards=c.get("play_rewards",[]);var awarded=0;var full=false
	var bubble_run: bool = a.kind == "play_bubble" and a.has("bubble")
	var reward_score: int = Arcade.Deluxe.Bubble.legacy_equivalent(a.bubble.credit) if bubble_run else a.score
	for threshold in Arcade.GOALS[a.kind]:
		var key=a.kind+"_"+str(threshold)
		if reward_score>=threshold and not key in rewards:
			if m.state.profile.supply<3:m.state.profile.supply+=1;rewards.append(key);awarded+=1
			else:full=true
	c.play_rewards=rewards
	var coins: int = a.economy_checkpoint.paid
	var breakout_note := {}
	if a.kind == "play_ball" and a.has("breakout"):
		var stage_reached: int = int(a.stage)
		var next: int = clampi(stage_reached + int(a.breakout.left == 0), 1,
			Arcade.Deluxe.Breakout.Data.MAX_STAGE)
		if next > breakout_checkpoint():
			c.breakout_checkpoint = next
		# Records live in one optional camp entry so older saves simply lack it.
		var before: Dictionary = c.get("breakout_best", {})
		var best_stage := maxi(int(before.get("stage", 0)), stage_reached)
		var best_combo := maxi(int(before.get("combo", 0)), int(a.best_combo))
		var best_cleared := maxi(int(before.get("cleared", 0)), breakout_checkpoint() - 1)
		if a.breakout.left == 0:
			best_cleared = maxi(best_cleared, stage_reached)
		breakout_note = {"stage": stage_reached, "combo": int(a.best_combo),
			"best_stage": best_stage, "best_combo": best_combo, "best_cleared": best_cleared,
			"record": stage_reached > int(before.get("stage", 0))
				or int(a.best_combo) > int(before.get("combo", 0))}
		c.breakout_best = {"stage": best_stage, "combo": best_combo, "cleared": best_cleared}
	m.state.profile.arcade_completed+=1
	var record={"id":a.id,"kind":a.kind,"actor":a.actor,"score":a.score,"reward":awarded,"full":full,"coins":coins,"economy_version":Economy.VERSION}
	if not breakout_note.is_empty():
		record.breakout = breakout_note
	if a.get("version") == 4 and m.Cosmetics.grant_arcade_token(m.state.profile, a.kind, a.score):
		record.token_earned = true
	if a.get("version")==4:
		record.version=4
		record.stage=a.stage
		record.best_combo=a.best_combo
		if a.has("cleared_count"):
			record.cleared_count = int(a.cleared_count)
		record.won=a.won
		if a.kind == "play_marble":
			# The ladder remembers the level it was on, and the best one cleared.
			record.level = int(a.get("level", 1))
			record.wave = int(a.get("stage", 1))
			record.waves = maxi(record.wave, MarbleLevels.waves_of(a.get("marble_cfg", {})).size())
			record.level_done = bool(a.get("level_done", false))
			Levels.note(m.state.camp, "play_marble", int(a.get("level", 1)), bool(a.get("level_done", false)))
		if a.kind == "play_pea":
			record.catches = int(a.get("catches", 0))
			record.goldens = int(a.get("goldens", 0))
			record.harvests = int(a.get("harvests", 0))
		if a.kind == "play_pinball":
			record.missions = a.get("pinball", {}).get("completed", 0)
	if bubble_run:
		var previous_best: int = c.get("bubble_best", 0)
		c.bubble_best = maxi(previous_best, a.score)
		# Reached and cleared are separate records: failing on 10 still means the
		# player reached 10 while only having cleared 9.
		var before := bubble_stage_record()
		var reached := maxi(int(before.reached), int(a.bubble.reached))
		var cleared := maxi(int(before.cleared), int(a.bubble.cleared))
		c.bubble_stage = {"reached": reached, "cleared": cleared}
		record.bubble = {"max_pop": a.bubble.max_pop, "max_fall": a.bubble.max_fall,
			"credit": a.bubble.credit, "record": a.score > previous_best, "best": c.bubble_best,
			"stage": int(a.bubble.reached), "cleared": int(a.bubble.cleared),
			"best_stage": reached, "best_cleared": cleared,
			"fresh": reached > int(before.reached) or cleared > int(before.cleared),
			"reason": a.feedback}
	var best: Dictionary = c.get("arcade_best", {})
	var prev_best := int(best.get(a.kind, 0))
	if not bubble_run and a.kind != "play_ball":
		record.best_before = prev_best
		record.fresh_record = reward_score > prev_best and reward_score > 0
	best[a.kind] = maxi(prev_best, reward_score)
	c.arcade_best = best
	c.activity_records.push_front(record.duplicate(true));c.activity_records=c.activity_records.slice(0,16)
	if m.economy_dev != null:record.economy_elapsed_ms = int(a.get("economy_ms", 0.0))
	c.activity_result=record;c.activity={};m.update_achievements();animate("celebrate","idle")
	m.commit_economy(settlement_snapshot)

func checkpoint_activity() -> bool:
	var c: Dictionary = m.state.camp
	var a: Dictionary = c.activity
	if a.is_empty() or a.get("economy_legacy", false):
		return true
	var stage := Registry.cleared_stage(a)
	var marker := ""
	if stage > 0:
		marker = "clear/%d" % stage
	elif a.has("marble") and a.get("hold_result", false):
		marker = "retry/%d" % int(a.get("economy_attempt", 1))
	elif a.kind == "play_pinball" and int(a.lives) < 3:
		marker = "ball/%d" % int(a.lives)
	if marker.is_empty() or marker == a.get("economy_checkpoint", {}).get("marker", ""):
		return true
	var before: Dictionary = m.state.duplicate(true)
	var earned := Registry.settle(m.state, a, Registry.credit(a), int(a.get("economy_ms", 0.0)), stage, marker)
	if not earned.ok:return false
	if stage > 0:
		match a.kind:
			"play_ball":
				c.breakout_checkpoint = maxi(breakout_checkpoint(), mini(stage + 1, Arcade.Deluxe.Breakout.Data.MAX_STAGE))
			"play_bubble":
				var previous := bubble_stage_record()
				c.bubble_stage = {"reached":maxi(previous.reached, stage),"cleared":maxi(previous.cleared,stage)}
			"play_marble":
				Levels.note(c, "play_marble", stage, true)
	return m.commit_economy(before)
func activity_tick(dt: float) -> void:
	if dt <= 0 or dt > 2.0:return
	var c=m.state.camp;var a=c.activity
	if a.get("kind") == SkyProgress.KIND:
		return
	if a.is_empty() or a.paused or Arcade.Slots.is_slot(a):return
	if Arcade.is_modern(a):
		if not checkpoint_activity():return
		var elapsed: float = a.elapsed
		Arcade.tick(a,dt)
		var simulated := maxf(0.0, float(a.elapsed) - elapsed)
		a.economy_ms = minf(Registry.MAX_ACTIVE_MS, float(a.get("economy_ms", 0.0)) + simulated * 1000.0)
		if not checkpoint_activity():return
		# A failed marble level holds the round open so the player can retry it.
		if a.ended and a.get("end_for",0)<=0 and not a.get("hold_result",false):finish_activity()
		return
	# A saved activity from 1.3.0-1.3.2 is upgraded without replaying rewards.
	if a.get("version",1)!=2:
		var previous=a.duplicate(true);c.activity={};animate("idle");start_activity_legacy(previous.kind,previous.easy)
		a=c.activity;c.activity_counter-=1;a.id=previous.id;a.actor=previous.actor;a.elapsed=previous.elapsed;a.score=previous.score;a.paused=previous.paused
		a.rng=previous.rng;a.ball=previous.ball;a.pet_x=previous.pet_x
		a.economy_legacy = previous.get("economy_legacy", false)
	# Fixed small collision steps prevent tunnelling after a slow render frame.
	var timed: bool = a.kind == "play_pea"
	var remaining=minf(dt,30-a.elapsed) if timed else dt
	while remaining>0:
		var step=minf(remaining,1.0/120);remaining-=step;Arcade.Limits.advance(a,step);a.feedback_for=maxf(0,a.feedback_for-step)
		if a.kind=="play_pea":
			a.spawn_in-=step
			if a.spawn_in<=0 and a.pea.is_empty():
				a.spawn+=1;var rng=[a.rng];a.pea={"x":float(32+Routes.uniform(rng,257)),"y":52.0};a.rng=rng[0];a.spawn_in=.15
			if not a.pea.is_empty():
				a.pea.y+=(95 if a.easy else 125)*step
				if a.pea.y>=150 and a.pea.y<=176 and absf(a.pea.x-a.pet_x)<=(35 if a.easy else 25):
					a.score+=1;a.pea={};activity_feedback("+1 接到了！")
				elif a.pea.y>=193:a.pea={};activity_feedback("差一点 · 接住下一颗")
		else:
			var p=Vector2(a.ball[0],a.ball[1]);var v=Vector2(a.velocity[0],a.velocity[1]);var old=p
			p+=v*step*(.75 if a.easy else 1.0)
			if p.x<15 or p.x>305:p.x=clampf(p.x,15,305);v.x=-v.x
			if p.y<52:p.y=52;v.y=absf(v.y)
			for brick in a.bricks:
				if brick.hp<=0 or not Rect2(brick.x-7,brick.y-7,68,29).has_point(p):continue
				brick.hp=0;a.score+=5
				if old.y<=brick.y-7 or old.y>=brick.y+22:v.y=-v.y
				elif old.x<=brick.x-7 or old.x>=brick.x+61:v.x=-v.x
				else:v.y=-v.y
				activity_feedback("+5 消除！");break
			if v.y>0 and old.y<=176 and p.y>=176 and absf(p.x-a.pet_x)<=(43 if a.easy else 33):
				p.y=176;v=Vector2(clampf((p.x-a.pet_x)/35,-1,1)*120,-130);activity_feedback("接住！")
			if p.y>199:
				a.lives-=1;p=Vector2(a.pet_x,155);v=Vector2(85,-115);activity_feedback("还剩 %d 次" % a.lives)
			a.ball=[p.x,p.y];a.velocity=[v.x,v.y]
			if a.lives<=0 or a.bricks.all(func(brick):return brick.hp==0):finish_activity();return
	if timed and a.elapsed>=30-.000001:a.elapsed=30;finish_activity()
func auto_seed() -> String:
	var camp: Dictionary = m.state.camp
	var unlocked: Array = m.state.profile.crops
	if camp.auto_mode == "fixed":
		return camp.auto_seed if camp.auto_seed in unlocked else camp.crop_id
	var current_wish := wish()
	if current_wish.is_empty():
		return camp.crop_id
	for id in Garden.CROP_MATERIALS:
		if id in unlocked and need(Garden.material(id)) > 0:
			return id
	return camp.crop_id

func production_plots() -> Array:
	return m.state.camp.production_plots

func construction_effect(id: String, key: String) -> int:
	var level := Growth.rank(m.state.profile, id)
	return level * int(Growth.level(id, 1).effects[key]) if level > 0 else 0

func production_seconds(crop_id: String) -> int:
	return maxi(60, int(m.crop(crop_id).desktop_seconds) - construction_effect("irrigation", "seconds"))

func production_coins(crop_id: String) -> int:
	return Economy.harvest(int(m.crop(crop_id).desktop_seconds)) + construction_effect("cultivation", "coins")

func apply_irrigation(seconds: int) -> void:
	var camp: Dictionary = m.state.camp
	for bed in [camp] + production_plots():
		bed.remaining = maxf(0, float(bed.remaining) - seconds)
		# Re-evaluate partial cycles against the shorter period on next update.
		if bed.has("reserve_elapsed"):
			bed.reserve_elapsed = minf(bed.reserve_elapsed, production_seconds(bed.crop_id))

func harvest_units(bed: Dictionary) -> int:
	return 1 + int(bed.get("reserve_ripe", 0))

func reset_reserve(bed: Dictionary) -> void:
	bed.erase("reserve_ripe")
	bed.erase("reserve_elapsed")

func advance_bed(bed: Dictionary, dt: float, capacity: int) -> void:
	var ripe_time := maxf(0, dt - float(bed.remaining))
	bed.remaining = maxf(0, float(bed.remaining) - dt)
	var stored: int = int(bed.get("reserve_ripe", 0))
	if ripe_time <= 0 or stored >= capacity:
		return
	var period := production_seconds(bed.crop_id)
	var elapsed: float = bed.get("reserve_elapsed", 0.0) + ripe_time
	var extra := mini(capacity - stored, floori(elapsed / period))
	bed.reserve_ripe = stored + extra
	bed.reserve_elapsed = elapsed - extra * period if bed.reserve_ripe < capacity else 0.0

func migrate_plot_automation(camp: Dictionary) -> void:
	if camp.auto_care:
		camp.legacy_automation = true
		camp.auto_credit = 1.0
	for bed in camp.production_plots:
		if bed.auto:
			bed.legacy_automation = true
			bed.auto_credit = 1.0

func start_automation() -> void:
	for bed in [m.state.camp] + production_plots():
		bed.auto_credit = maxf(bed.get("auto_credit", 0.0), 1.0)

func automation_rate(bed: Dictionary) -> int:
	return maxi(construction_effect("caretaker", "auto"), 2 if bed.get("legacy_automation", false) else 0)

func consume_automation(bed: Dictionary, units: int, automatic: bool) -> bool:
	if not automatic:
		return true
	var credit: float = bed.get("auto_credit", 0.0)
	if credit < units:
		return false
	bed.auto_credit = credit - units
	return true

func accrue_automation(bed: Dictionary, dt: float) -> void:
	var rate := automation_rate(bed)
	if rate > 0:
		bed.auto_credit = minf(rate + 4.0, float(bed.get("auto_credit", 0.0)) + dt * rate / 3600.0)

func plot_price() -> int:
	var index := production_plots().size()
	var prices: Array = Economy.config().plots
	return int(prices[index]) if index < prices.size() else 0

func buy_plot() -> bool:
	var price := plot_price()
	if price == 0:
		return false
	var before: Dictionary = m.state.duplicate(true)
	var number := production_plots().size() + 2
	if not Wallet.spend(m.state.profile, price, "garden_plot", "garden_plot/%d" % number).ok:
		return false
	production_plots().append({"crop_id": "", "remaining": 0.0, "watered": false,
		"cycle": 0, "harvested": 0, "auto": false,
		"auto_credit": 1.0 if construction_effect("caretaker", "auto") > 0 else 0.0})
	return m.commit_economy(before)

func tend_plot(index: int, crop_id: String = "", automatic: bool = false) -> String:
	var plot: Dictionary = production_plots()[index]
	if plot.crop_id.is_empty():
		if crop_id.is_empty():
			crop_id = auto_seed()
		if crop_id not in m.state.profile.crops:
			return "这种种子还未解锁"
		plot.crop_id = crop_id
		plot.remaining = production_seconds(crop_id)
		plot.watered = false
		plot.cycle += 1
		return "播种了"+m.crop_name(crop_id)
	if plot.remaining > 0.0:
		if plot.watered:
			return "本株已浇水"
		plot.watered = true
		plot.remaining = maxf(0.0, float(plot.remaining) - 15.0)
		action("water")
		return "已浇水"
	if plot.harvested >= plot.cycle:
		return "已经收下这一株"
	var before: Dictionary = m.state.duplicate(true)
	var units := harvest_units(plot)
	if not consume_automation(plot, units, automatic):
		return "已成熟 · 等待托管额度"
	var material := Garden.material(plot.crop_id)
	var amount := production_coins(plot.crop_id) * units
	var channel := "garden/%d" % (index + 2)
	var earned := Wallet.credit(m.state.profile, amount, "garden",
		channel+"/%d" % plot.cycle, channel, int(plot.cycle))
	if not earned.ok:
		m.rollback_economy(before)
		return "已经收下这一株"
	plot.harvested = plot.cycle
	plot.crop_id = ""
	reset_reserve(plot)
	var camp: Dictionary = m.state.camp
	camp.materials[material] = mini(Garden.CAPACITY, int(camp.materials.get(material, 0)) + units)
	m.state.profile.supply = mini(3, m.state.profile.supply + units)
	m.state.profile.garden_harvests += units
	m.update_achievements()
	if automatic:
		plot.crop_id = auto_seed()
		plot.remaining = production_seconds(plot.crop_id)
		plot.watered = false
		plot.cycle += 1
	if not m.commit_economy(before):
		if automatic:auto_retry_after[index] = m.state.camp.online + 5.0
		return m.last_error
	return "已收获 · 获得金币 +" + Economy.format(earned.applied)

func advance_garden(dt: float) -> void:
	var camp: Dictionary = m.state.camp
	var capacity := construction_effect("storage", "reserve")
	camp.online += dt
	camp.care_in = maxf(0.0, camp.care_in - dt)
	if camp.crop:
		advance_bed(camp, dt, capacity)
	if not camp.visitor.is_empty():
		camp.raid_elapsed = minf(8.0, camp.raid_elapsed + dt)
	else:
		camp.raid_in = maxf(0.0, camp.raid_in - dt)
		if camp.raid_in <= 0.0:
			camp.visitor = m.rules.visitors[camp.visitor_counter % m.rules.visitors.size()].id
			camp.visitor_counter += 1
			camp.raid_id += 1
			camp.raid_elapsed = 0.0
	if camp.auto_care:
		accrue_automation(camp, dt)
		camp.auto_status = auto_plant()
	else:
		camp.auto_status = "自动种植已关闭"
	for index in production_plots().size():
		var plot: Dictionary = production_plots()[index]
		if not plot.crop_id.is_empty():
			advance_bed(plot, dt, capacity)
		if not plot.auto:
			continue
		accrue_automation(plot, dt)
		if plot.crop_id.is_empty() or (plot.remaining > 0 and not plot.watered):
			tend_plot(index)
		elif plot.remaining == 0.0 and plot.get("auto_credit", 0.0) >= harvest_units(plot) and camp.online >= auto_retry_after.get(index, 0.0):
			tend_plot(index, "", true)

func auto_plant() -> String:
	var camp: Dictionary = m.state.camp
	if camp.auto_mode == "wish":
		deliver()
	if camp.crop:
		if camp.remaining > 0:
			if not camp.watered and water():
				return "已自动浇水"
			return m.crop_name(camp.crop_id) + "正在生长"
		if camp.get("auto_credit", 0.0) < harvest_units(camp):
			return "已成熟 · 等待托管额度" if automation_rate(camp) > 0 else "已成熟 · 可手动收获"
		if camp.online < auto_retry_after.get(-1, 0.0):
			return "已成熟 · 等待保存重试"
		return farm(camp.crop_id, false, true)
	return farm(auto_seed())

func tick(dt: float, visible: bool = true) -> void:
	if dt>2.0 or dt<=0:return
	if m.state.mode in ["desktop","garden","pet"]:
		advance_garden(dt)
		var c=m.state.camp;c.life_elapsed+=dt
		if not c.life_follow.is_empty():
			var matches=m.s5.life_clips.filter(func(clip):return clip.name==c.life_clip)
			var spec=matches[0] if not matches.is_empty() else {}
			if not spec.is_empty() and c.life_elapsed>=float(spec.frames)/spec.fps/.7:animate(c.life_follow,"idle" if c.life_follow=="celebrate" else "")
		if c.life_clip=="pet_loop" and not c.get("pet_held",false) and c.life_elapsed>=(.8 if c.get("pet_release",false) else 1.1):animate("pet_end","idle")
		if visible and c.get("activity_result", {}).is_empty() and c.life_clip == "idle" and not c.sleep and pending_affection_actor == c.selected_companion_id and not pending_affection.is_empty():
			show_affection(pending_affection)
	if visible:
		activity_tick(dt)
