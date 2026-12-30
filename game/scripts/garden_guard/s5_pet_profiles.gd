extends RefCounted

const MODES := {"free": "自由活动", "quiet": "安静陪伴", "focus": "专注陪伴", "rest": "休息模式"}
const ACTIVITY := {"quiet": "安静陪伴", "natural": "自然活动", "lively": "活泼互动"}
const TEMPO := {"quiet": 2.0, "natural": 1.0, "lively": .66}
const INTERVALS := {
	"blink": Vector2(4, 9), "walk": Vector2(45, 120), "toy": Vector2(55, 130),
	"furniture": Vector2(60, 180), "special": Vector2(90, 240), "rest": Vector2(65, 135)
}
const TIME_BUDGET := {"quiet": .70, "subtle": .15, "explore": .10, "active": .05}
const PERSONALITY := {
	"bigmouth": {"idle": Vector2(25, 48), "walk": .9, "sleep": 1.0, "prop": "bowl", "special": .6},
	"healer": {"idle": Vector2(32, 62), "walk": .75, "sleep": 1.0, "prop": "plant", "special": .5},
	"fog": {"idle": Vector2(42, 80), "walk": .45, "sleep": 1.5, "prop": "cushion", "special": .4},
	"bell": {"idle": Vector2(22, 46), "walk": 1.25, "sleep": .8, "prop": "music_box", "special": 1.0},
	"longneck": {"idle": Vector2(26, 52), "walk": 1.05, "sleep": .9, "prop": "plant", "special": .8},
	"deepseek": {"idle": Vector2(24, 48), "walk": 1.2, "sleep": .85, "prop": "bell_ball", "special": 1.2},
	"claude": {"idle": Vector2(20, 43), "walk": 1.25, "sleep": 1.05, "prop": "bell_ball", "special": 1.25},
	"mushroom": {"idle": Vector2(48, 85), "walk": .55, "sleep": 1.25, "prop": "cushion", "special": .5},
}
# Entries refer to original frame indices so outfit masks and accessories stay registered.
const DESK_ART := {
	"claude": {"idle": 1, "blink": 2, "walk_fps": 10.0, "eat_baked": true, "breath": .008, "period": 4.7,
		"paw": Vector2(27, -9), "clearance": 48.0, "toy_scale": .81, "tempo": .95},
	"bigmouth": {"idle": 0, "blink": 2, "walk_fps": 8.0, "breath": .008, "period": 4.6,
		"paw": Vector2(36, -9), "clearance": 56.0, "toy_scale": .88, "tempo": 1.04},
	"healer": {"idle": 0, "blink": 2, "walk_fps": 8.5, "breath": .007, "period": 5.0,
		"paw": Vector2(21, -12), "clearance": 50.0, "toy_scale": .78, "tempo": 1.16},
	"fog": {"idle": 0, "blink": -1, "walk_fps": 0.0, "breath": .005, "period": 5.5,
		"paw": Vector2(28, -20), "clearance": 55.0, "toy_scale": .76, "tempo": 1.2},
	"bell": {"idle": 0, "blink": 2, "walk_fps": 9.5, "breath": .009, "period": 4.1,
		"paw": Vector2(23, -17), "clearance": 45.0, "toy_scale": .78, "tempo": .92, "auto_special": true},
	"longneck": {"idle": 0, "blink": 2, "walk_fps": 8.0, "breath": .005, "period": 5.4,
		"paw": Vector2(16, -9), "clearance": 50.0, "toy_scale": .75, "tempo": 1.08},
	"deepseek": {"idle": 1, "blink": -1, "walk_fps": 0.0, "breath": .009, "period": 4.2,
		"paw": Vector2(24, -13), "clearance": 46.0, "toy_scale": .82, "tempo": .9},
	"mushroom": {"idle": 0, "blink": 2, "walk_fps": 7.5, "breath": .007, "period": 5.0,
		"paw": Vector2(24, -10), "clearance": 55.0, "toy_scale": .82, "tempo": 1.23, "auto_special": true},
}
const ACTORS := {
	"bigmouth": {"move": "hop", "speed": 24.0, "head": -65.0, "mouth": Vector2(-22, -48), "effect": "crumb", "toy": "bell_ball", "furniture": "cushion", "food": "daikon"},
	"healer": {"move": "walk", "speed": 18.0, "head": -82.0, "mouth": Vector2(6, -46), "effect": "leaf", "toy": "pinwheel", "furniture": "plant", "food": "leafy"},
	"fog": {"move": "float", "speed": 17.0, "head": -55.0, "mouth": Vector2(0, -36), "effect": "mist", "toy": "bubbles", "furniture": "cushion", "food": "edamame"},
	"bell": {"move": "hop", "speed": 30.0, "head": -79.0, "mouth": Vector2(-12, -45), "effect": "chime", "toy": "music_box", "furniture": "music_box", "food": "edamame"},
	"longneck": {"move": "walk", "speed": 21.0, "head": -87.0, "mouth": Vector2(6, -69), "effect": "curious", "toy": "bubbles", "furniture": "plant", "food": "leafy"},
	"deepseek": {"move": "walk", "speed": 39.0, "head": -74.0, "mouth": Vector2(9, -49), "effect": "ball", "toy": "bell_ball", "furniture": "music_box", "food": "daikon"},
	"claude": {"move": "dash", "speed": 44.0, "head": -64.0, "mouth": Vector2(11, -47), "effect": "pounce", "toy": "yarn", "furniture": "cushion", "food": "daikon"},
	"mushroom": {"move": "walk", "speed": 15.0, "head": -82.0, "mouth": Vector2(-3, -40), "effect": "spore", "toy": "pinwheel", "furniture": "plant", "food": "edamame"},
}
# Desktop logical pixels measured against each clean default pose. Footprint is
# the support area, while body width/height reserve space for the silhouette.
const FURNITURE_FIT := {
	"claude": {"footprint": 48.0, "body": Vector2(84, 84), "seat": Vector2(0, 0), "rest": Vector2(-2, 0), "pad_margin": 52.0, "arc": Vector2(.36, 17), "exit": Vector2(.32, 10), "shadow": 22.0, "lip": 0.5},
	"bigmouth": {"footprint": 78.0, "body": Vector2(112, 84), "seat": Vector2(0, -1), "rest": Vector2(1, 0), "pad_margin": 49.0, "arc": Vector2(.40, 19), "exit": Vector2(.34, 11), "shadow": 34.0, "lip": 1.0},
	"healer": {"footprint": 65.0, "body": Vector2(102, 104), "seat": Vector2(-2, 0), "rest": Vector2(0, 0), "pad_margin": 49.0, "arc": Vector2(.34, 13), "exit": Vector2(.30, 9), "shadow": 28.0, "lip": 0.5},
	"fog": {"footprint": 60.0, "body": Vector2(108, 78), "seat": Vector2(0, -2), "rest": Vector2(1, 0), "pad_margin": 60.0, "arc": Vector2(.45, 13), "exit": Vector2(.44, 8), "shadow": 34.0, "lip": -0.5},
	"bell": {"footprint": 46.0, "body": Vector2(78, 104), "seat": Vector2(0, 0), "rest": Vector2(-2, 0), "pad_margin": 45.0, "arc": Vector2(.31, 14), "exit": Vector2(.28, 10), "shadow": 21.0, "lip": 0.5},
	"longneck": {"footprint": 49.0, "body": Vector2(94, 105), "seat": Vector2(0, 0), "rest": Vector2(2, 0), "pad_margin": 39.0, "arc": Vector2(.36, 11), "exit": Vector2(.34, 7), "shadow": 22.0, "lip": 0.0},
	"deepseek": {"footprint": 39.0, "body": Vector2(72, 93), "seat": Vector2(0, 0), "rest": Vector2(0, 0), "pad_margin": 52.0, "arc": Vector2(.34, 14), "exit": Vector2(.31, 8), "shadow": 20.0, "lip": 0.5},
	"mushroom": {"footprint": 55.0, "body": Vector2(109, 104), "seat": Vector2(-1, 0), "rest": Vector2(-2, 0), "pad_margin": 63.0, "arc": Vector2(.38, 13), "exit": Vector2(.35, 8), "shadow": 26.0, "lip": 0.0},
}
# Measured idle alpha bounds (>48/255), expressed in a 128px life cell.
# Use one world unit for all furniture. Preserve species silhouettes (tall neck,
# broad fog), and never scale a furnishing again just because the pet changed.
const LIFE_BODY := {
	"bigmouth": Vector2(84,84), "healer": Vector2(99,102), "longneck": Vector2(89,103),
	"fog": Vector2(105,76), "mushroom": Vector2(106,101), "bell": Vector2(76,101),
	"deepseek": Vector2(63,90), "claude": Vector2(80,81),
}
static func life_multiplier(actor: String, art) -> float:
	if not LIFE_BODY.has(actor) or not art.has_method("m16_life_active") or not art.m16_life_active():
		return 1.0
	var extent: Vector2 = LIFE_BODY[actor]
	return clampf(90.0 / sqrt(extent.x * extent.y), .92, 1.16)

# Character geometry is expressed in the authored 128-unit cell, not the
# physical HD atlas dimensions. Mirroring and node transforms must agree with
# the actual frame that is on screen, including pickup tilt and breathing.
static func mouth_global(actor: String, body: AnimatedSprite2D, art) -> Vector2:
	if not is_instance_valid(body) or body.sprite_frames == null or not body.sprite_frames.has_animation(body.animation) or body.sprite_frames.get_frame_count(body.animation) <= body.frame:
		return Vector2.INF
	var tex: Texture2D = body.sprite_frames.get_frame_texture(body.animation, body.frame)
	if tex == null:
		return Vector2.INF
	var landmark := Vector2.INF
	if body.sprite_frames.has_meta(&"m18_skin"):
		var coords: Array = body.sprite_frames.get_meta(&"m18_mouth", {}).get(String(body.animation), [])
		if body.frame < coords.size(): landmark = coords[body.frame]
	elif art.has_method("m16_life_active") and art.m16_life_active():
		landmark = art.m16_life_anchor(actor, String(body.animation), body.frame, "mouth")
	if not landmark.is_finite():
		landmark = Vector2(ACTORS[actor].mouth) + Vector2(0, 47.5 if actor in ["claude","deepseek"] else 48.0)
	var local := landmark * tex.get_size() / 128.0
	if body.flip_h: local.x = -local.x
	if body.flip_v: local.y = -local.y
	if not body.centered: local += tex.get_size() * .5
	return body.to_global(local + body.offset)

static func rest_foot(actor: String, art, frames: SpriteFrames = null) -> float:
	if frames != null and frames.has_meta(&"m18_skin"):
		var base: Array = frames.get_meta(&"m18_sole", {}).get("idle", [])
		return float(base[0]) if not base.is_empty() else (47.5 if actor in ["deepseek","claude"] else 48.0)
	if actor == "bigmouth" and art.has_method("m16_life_active") and art.m16_life_active():
		var p: Vector2 = art.m16_life_anchor(actor, "idle", 0, "foot")
		if p.is_finite(): return p.y
	return 47.5 if actor in ["deepseek","claude"] else 48.0

const FURNITURE_ART := {
	"cushion": {"texture": "s5_pet_cushion", "back": "s5_pet_cushion_back", "front": "s5_pet_cushion_front",
		"size": Vector2(105, 49), "ground": Vector2(.5, .90), "seat": Vector2(.50, .56),
		"occupancy": Rect2(.25, .80, .50, .19), "hit": Rect2(.04, .07, .92, .90)},
	"plant": {"texture": "s5_pet_plant", "size": Vector2(39, 49),
		"ground": Vector2(.5, .91), "seat": Vector2(.5, .91),
		"occupancy": Rect2(.23, .82, .54, .16), "hit": Rect2(.04, .05, .92, .91)},
	"music_box": {"texture": "s5_pet_music_box", "size": Vector2(44, 51),
		"ground": Vector2(.5, .90), "seat": Vector2(.5, .90),
		"occupancy": Rect2(.17, .79, .66, .19), "hit": Rect2(.04, .05, .92, .91)},
}
const FURNITURE := {
	"bowl": {"name": "食盆", "icon": "food_bowl", "price": 30, "hint": "伙伴偶尔过来吃一点免费点心"},
	"bell_ball": {"name": "小铃球", "icon": "s5_basket_ok", "price": 0, "hint": "单击拨动，伙伴也会过来推球"},
	"cushion": {"name": "软垫", "icon": "s5_pet_cushion", "price": 35, "action": "rest", "time": 22.0, "hint": "在软垫上安静歇一会儿"},
	"bed": {"name": "小床", "icon": "rest_mat", "price": 35, "action": "sleep", "time": 10.0, "offset": -42.0, "hint": "在小床旁安稳打个盹"},
	"plant": {"name": "盆栽", "icon": "s5_pet_plant", "price": 30, "action": "tend", "time": 5.6, "hint": "走到盆栽旁观察花叶"},
	"basket": {"name": "玩具篮", "icon": "s5_basket_ok", "price": 45, "action": "fetch", "time": 2.3, "offset": -42.0, "hint": "伙伴会从这里找出喜欢的玩具"},
	"music_box": {"name": "音乐盒", "icon": "s5_pet_music_box", "price": 55, "action": "listen", "time": 5.8, "hint": "点击播放或关闭一小段旋律"},
	"tea": {"name": "茶桌", "icon": "s5_meal_garden_plate", "price": 45, "action": "watch", "time": 6.0, "offset": -48.0, "hint": "在茶点旁安静坐一会儿"},
	"chair": {"name": "摇椅", "icon": "rest_mat", "price": 50, "action": "rock", "time": 7.0, "offset": -46.0, "hint": "靠近后慢慢摇晃休息"},
}
const EVENTS := {
	"stroke": "第一次摸头", "hungry": "主动讨食", "meal": "吃过小院食物", "favorite": "发现喜欢的食物",
	"toy": "一起玩桌面玩具", "bubbles": "追逐浮起来的泡泡", "bed": "在小床边睡着", "nap": "玩累了打盹",
	"furniture": "发现桌面家具", "special": "看见专属动作", "bond": "成为亲密伙伴", "memento": "收到伙伴纪念徽记",
	"toy:bell_ball": "偏爱小铃球", "toy:bubbles": "偏爱泡泡", "toy:feather": "偏爱羽毛棒",
	"toy:pinwheel": "偏爱纸风车", "toy:yarn": "偏爱毛线球", "toy:music_box": "偏爱音乐盒",
	"furniture:cushion": "喜欢在软垫上休息", "furniture:bed": "偏爱小床", "furniture:plant": "偏爱盆栽", "furniture:basket": "偏爱玩具篮",
	"furniture:music_box": "偏爱桌面音乐盒", "furniture:tea": "偏爱茶桌", "furniture:chair": "偏爱摇椅",
}
const REWARDS := {"stroke": 2, "meal": 2, "favorite": 2, "toy": 2, "furniture": 1, "company": 1}
const BOND_SPECIAL := 6
const BOND_MEMENTO := 20

static func install(camp: Dictionary) -> void:
	if not camp.has("pet_life"):
		camp.pet_life = {"mode": "free", "actors": {}, "furniture": [], "placed": "", "furniture_x": .86, "toy": "", "toy_x": .2, "activity": "natural"}
	elif camp.pet_life is Dictionary:
		if not camp.pet_life.has("activity"):
			camp.pet_life.activity = "natural"
		var old_x: Variant = camp.pet_life.get("furniture_x")
		if not (old_x is int or old_x is float) or not is_finite(old_x) or old_x < 0.0 or old_x > 1.0:
			camp.pet_life.furniture_x = .86

static func actor_record(life: Dictionary, actor: String) -> Dictionary:
	if not life.actors.has(actor):
		life.actors[actor] = {"bond": 0, "mood": 72.0, "fullness": 76.0, "energy": 82.0, "seen": []}
	return life.actors[actor]

static func discover(record: Dictionary, event: String) -> bool:
	if event in record.seen:
		return false
	record.seen.append(event)
	return true

static func reward(record: Dictionary, event: String) -> void:
	if event != "company":
		discover(record, event)
	record.bond = mini(100, record.bond + int(REWARDS.get(event, 0)))
	if record.bond >= BOND_MEMENTO:
		discover(record, "bond")

