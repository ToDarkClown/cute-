extends "res://scripts/garden_guard/s4_frozen/camp_goals.gd"
const PetProfiles = preload("res://scripts/garden_guard/s5_pet_profiles.gd")
const Routes=preload("res://scripts/garden_guard/s5_routes.gd")
const Arcade=preload("res://scripts/garden_guard/s5_arcade.gd")
const Levels=preload("res://scripts/garden_guard/s5_procedural_levels.gd")
const MarbleLevels=preload("res://scripts/garden_guard/s5_marble_levels.gd")
const Garden=preload("res://scripts/garden_guard/s5_garden.gd")
const AFFECTION_GREETING = 2
const AFFECTION_MAX = 5
const TOYS = {
	"bell_ball": {"name": "小铃球", "price": 30, "description": "拖开再松手，铃球滚回来，伙伴会追着它看。"},
	"pinwheel": {"name": "纸风车", "price": 45, "description": "点一下或拖动，让风车转起来。"},
	"bubbles": {"name": "泡泡水", "price": 35, "description": "吹起泡泡，小伙伴会追过去戳破。"},
	"feather": {"name": "羽毛棒", "price": 40, "description": "拖动羽毛棒，小伙伴会跟着跑。"},
	"yarn": {"name": "毛线球", "price": 45, "description": "向前滚动，等伙伴扑上来。"},
	"music_box": {"name": "音乐盒", "price": 60, "description": "打开盒盖，陪伙伴听一段旋律。"},
}
const REACTIONS = {
	"bigmouth": {"close": "celebrate", "reply": "大嘴高兴地蹦了一下", "neighbor": "healer",
		"photo": {"title": "挨在一起", "clip": "pet_end", "frame": 2, "text": "大嘴把脸凑过来，和团子兔挤在镜头前。", "x": 149}},
	"healer": {"close": "pet_end", "reply": "医师朝你轻轻点头", "neighbor": "bigmouth",
		"photo": {"title": "叶帽和小兔", "clip": "celebrate", "frame": 2, "text": "叶帽医师举起叶帽，团子兔在旁边抬头看。", "x": 169}},
	"longneck": {"close": "pet_end", "reply": "长颈探头来看分数", "neighbor": "fog", "trim": "rapid_icon",
		"photo": {"title": "把头凑低一点", "clip": "pet_start", "frame": 1, "text": "长颈把头放低，等团子兔也凑进镜头。", "x": 145}},
	"fog": {"close": "play", "reply": "雾团轻轻晃了两下", "neighbor": "longneck", "trim": "slow_icon",
		"photo": {"title": "雾里挨着坐", "clip": "play", "frame": 2, "text": "雾团贴在团子兔旁边，一起朝镜头看。", "x": 148}},
	"mushroom": {"close": "celebrate", "reply": "蘑菇抖了抖伞帽", "neighbor": "bell", "trim": "flower_decoration",
		"photo": {"title": "伞帽下的合照", "clip": "celebrate", "frame": 2, "text": "蘑菇投手摆好伞帽，团子兔在旁边等快门。", "x": 154}},
	"bell": {"close": "play", "reply": "团子摇铃回应", "neighbor": "healer",
		"photo": {"title": "铃声里的合照", "clip": "play", "frame": 2, "text": "铃铛响了一声，团子兔正好转过头来。", "x": 175}},
	"deepseek": {"close": "play", "reply": "篮球鸡得意地拍了两下球", "neighbor": "claude", "trim": "s5_hanging_deepseek",
		"photo": {"title": "小院里的投篮", "clip": "play", "frame": 3, "text": "篮球鸡拍了拍球，团子兔在旁边等着接。", "x": 158}},
	"claude": {"close": "play", "reply": "萝卜猫碰了碰纸巾，尾巴悄悄往回勾", "neighbor": "deepseek", "trim": "s5_hanging_claude",
		"photo": {"title": "萝卜还是纸巾", "clip": "play", "frame": 3, "text": "萝卜猫的爪子伸向纸巾盒，尾巴已经把萝卜勾回了身边。", "x": 157}},
}
var animation_revision := 0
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

func buy_toy(id: String) -> String:
	if not TOYS.has(id):
		return "找不到这件玩具"
	var collection: Array = m.state.camp.companion_affection.toys
	if id in collection:
		return "已经拥有这件玩具"
	var cost: int = TOYS[id].price
	if m.state.profile.coins < cost:
		return "还差 %d 金币" % (cost - m.state.profile.coins)
	m.state.profile.coins -= cost
	collection.append(id)
	return ""

func buy_furniture(id: String) -> String:
	if not PetProfiles.FURNITURE_ART.has(id):
		return "找不到这件家具"
	var owned: Array = m.state.camp.pet_life.furniture
	if id in owned:
		return "已经拥有这件家具"
	var cost: int = PetProfiles.FURNITURE[id].price
	if m.state.profile.coins < cost:
		return "还差 %d 金币" % (cost - m.state.profile.coins)
	m.state.profile.coins -= cost
	owned.append(id)
	return ""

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
func meal_total() -> int:
	var n=0
	for v in m.state.camp.meals.values():n+=v
	return n
func farm(crop_id: String = "daikon", gift: bool = false) -> String:
	var camp: Dictionary = m.state.camp
	if not camp.crop or gift:
		return super.farm(crop_id, gift)
	var name: String = m.crop_name(camp.crop_id)
	if camp.remaining > 0:
		return name + "正在慢慢长大"
	if camp.cycle in camp.harvested:
		return "已经收下这一株"

	camp.crop = false
	camp.harvested.append(camp.cycle)
	if camp.harvested.size() > 128:
		camp.harvested = camp.harvested.slice(-128)
	var material := Garden.material(camp.crop_id)
	var stock: int = camp.materials.get(material, 0)
	var message := "已收获" + name
	if stock < Garden.CAPACITY:
		camp.materials[material] = stock + 1
		message = name + " +1"
	if m.state.profile.supply < 3:
		m.state.profile.supply += 1
		message += " · 补给 +1"
	m.add_coins(m.Progress.HARVEST_COINS)
	m.state.profile.garden_harvests += 1
	m.update_achievements()
	return message + " · 金币 +%d" % m.Progress.HARVEST_COINS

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
	if (kind not in Arcade.NAMES and kind not in Arcade.Slots.NAMES) or not c.activity.is_empty():return false
	if starting_stage < 1:return false
	if starting_stage > 1 and kind not in ["play_ball", "play_marble"]:return false
	if kind == "play_ball" and starting_stage > breakout_checkpoint():return false
	# 连珠小径 is an endless ladder: the save decides which level is next.
	if kind == "play_marble" and starting_stage <= 1:
		starting_stage = maxi(1, int(Levels.progress(c, kind).get("level", 1)))
	c.sleep=false
	c.activity_counter+=1;c.activity_result={}
	if kind in Arcade.Slots.NAMES:
		c.activity=Arcade.Slots.new_game(kind,randi())
		if kind==Arcade.Slots.FRUIT and c.has("fruit_last_bets"):
			c.activity.repeat_bets=c.fruit_last_bets.duplicate()
	else:
		c.activity=Arcade.new_game(kind,Routes.stream(c.activity_counter,"camp",kind),easy,starting_stage,
			Levels.world(c))
	c.activity.id=c.activity_counter;c.activity.actor=c.selected_companion_id;animate("idle");return true
func breakout_checkpoint() -> int:
	return m.state.camp.get("breakout_checkpoint", 1)
func start_activity_legacy(kind: String, easy: bool = false) -> bool:
	var c=m.state.camp
	if not kind in ["play_pea","play_ball"]+Arcade.KINDS or busy() or c.sleep:return false
	c.activity_counter+=1;var id=c.activity_counter
	c.activity_result={}
	if kind in Arcade.KINDS:
		c.activity=Arcade.legacy_new_game(kind,Routes.stream(id,"camp",kind),easy);c.activity.id=id;c.activity.actor=c.selected_companion_id;animate("idle");return true
	c.activity={"version":2,"id":id,"kind":kind,"actor":c.selected_companion_id,"elapsed":0.0,"duration":30.0,"score":0,"easy":easy,"paused":false,"spawn":0,"pea":{},"bowl_x":160.0,"ball":[160.0,145.0],"pet_x":160.0,"rng":Routes.stream(id,"camp",kind),"velocity":[85.0,-115.0],"spawn_in":.3,"lives":3,"feedback":"","feedback_for":0.0,"bricks":[]}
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
	var c: Dictionary=m.state.camp
	var a: Dictionary=c.activity
	if a.get("kind")==Arcade.Slots.FRUIT:
		Arcade.Slots.refund_bets(a,m.state.profile)
		if a.spun:c.fruit_last_bets=a.staked.duplicate()
	c.activity={};c.activity_result={};animate("idle")
func activity_feedback(message: String) -> void:
	var a=m.state.camp.activity;a.feedback=message;a.feedback_for=.65
func finish_activity() -> void:
	var c=m.state.camp;var a=c.activity
	if a.is_empty() or Arcade.Slots.is_slot(a) or a.id in c.activity_done:return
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
	var reached := Arcade.reward_rank(a.kind, reward_score)
	var coins: int=m.Progress.ARCADE_COINS[reached]
	var previous_coins: int = m.state.profile.coins
	m.add_coins(coins)
	coins = m.state.profile.coins - previous_coins
	if a.kind == "play_ball":
		if a.has("breakout"):
			var next: int = mini(Arcade.Deluxe.Breakout.Data.LEVELS.size(), a.stage + int(a.breakout.left == 0))
			if next > breakout_checkpoint():
				c.breakout_checkpoint = next
	m.state.profile.arcade_completed+=1
	var record={"id":a.id,"kind":a.kind,"actor":a.actor,"score":a.score,"reward":awarded,"full":full,"coins":coins}
	if a.get("version") == 4 and m.Cosmetics.grant_arcade_token(m.state.profile, a.kind, a.score):
		record.token_earned = true
	if a.get("version")==4:
		record.version=4
		record.stage=a.stage
		record.best_combo=a.best_combo
		record.won=a.won
		if a.kind == "play_marble":
			# The ladder remembers the level it was on, and the best one cleared.
			record.level = int(a.get("level", 1))
			record.wave = int(a.get("stage", 1))
			record.waves = MarbleLevels.waves_of(a.get("marble_cfg", {})).size()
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
		record.bubble = {"max_pop": a.bubble.max_pop, "max_fall": a.bubble.max_fall,
			"credit": a.bubble.credit, "record": a.score > previous_best, "best": c.bubble_best,
			"reason": a.feedback}
	var best=c.get("arcade_best",{});best[a.kind]=maxi(best.get(a.kind,0),reward_score);c.arcade_best=best
	c.activity_records.push_front(record.duplicate(true));c.activity_records=c.activity_records.slice(0,16)
	c.activity_result=record;c.activity={};m.update_achievements();animate("celebrate","idle")
func activity_tick(dt: float) -> void:
	var c=m.state.camp;var a=c.activity
	if a.is_empty() or a.paused or Arcade.Slots.is_slot(a):return
	if Arcade.is_modern(a):
		Arcade.tick(a,dt)
		# A failed marble level holds the round open so the player can retry it.
		if a.ended and a.get("end_for",0)<=0 and not a.get("hold_result",false):finish_activity()
		return
	# A saved activity from 1.3.0-1.3.2 is upgraded without replaying rewards.
	if a.get("version",1)!=2:
		var previous=a.duplicate(true);c.activity={};animate("idle");start_activity_legacy(previous.kind,previous.easy)
		a=c.activity;a.id=previous.id;a.elapsed=previous.elapsed;a.score=previous.score;a.paused=previous.paused
	# Fixed small collision steps prevent tunnelling after a slow render frame.
	var remaining=minf(dt,30-a.elapsed)
	while remaining>0:
		var step=minf(remaining,1.0/120);remaining-=step;a.elapsed=minf(30,a.elapsed+step);a.feedback_for=maxf(0,a.feedback_for-step)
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
	if a.elapsed>=30-.000001:a.elapsed=30;finish_activity()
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

func advance_garden(dt: float) -> void:
	var camp: Dictionary = m.state.camp
	camp.online += dt
	camp.care_in = maxf(0.0, camp.care_in - dt)
	if camp.crop:
		camp.remaining = maxf(0.0, camp.remaining - dt)
	if not camp.visitor.is_empty():
		camp.raid_elapsed = minf(8.0, camp.raid_elapsed + dt)
	else:
		camp.raid_in = maxf(0.0, camp.raid_in - dt)
		if camp.raid_in <= 0.0:
			camp.visitor = m.rules.visitors[camp.visitor_counter % m.rules.visitors.size()].id
			camp.visitor_counter += 1
			camp.raid_id += 1
			camp.raid_elapsed = 0.0
	camp.auto_status = auto_plant() if camp.auto_care else "自动种植已关闭"

func auto_plant() -> String:
	var camp: Dictionary = m.state.camp
	if camp.auto_mode == "wish":
		deliver()
	if camp.crop:
		if camp.remaining > 0:
			if not camp.watered and water():
				return "已自动浇水"
			return m.crop_name(camp.crop_id) + "正在生长"
		return farm(camp.crop_id)
	return farm(auto_seed())

func tick(dt: float, visible: bool = true) -> void:
	if dt>2 or dt<0:return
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
	# The arcade clock also runs while the companion window is hidden.
	activity_tick(dt)
