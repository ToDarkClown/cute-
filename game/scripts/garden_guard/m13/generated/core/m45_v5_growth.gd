extends RefCounted
## Generated M13 runtime projection; source of truth: tests/m45_v5_growth.gd
## Q-only V5 sandbox. stats_at transforms a fresh per-guardian stats copy; no actor definition or save is modified.
const FILE := "res://tests/m45_v5_growth_rules.json"
static var _rules: Dictionary = {}
static func rules() -> Dictionary:
	if _rules.is_empty():
		_rules = JSON.parse_string(FileAccess.get_file_as_string(FILE))
	return _rules

static func gcd(a: int, b: int) -> int:
	while b != 0:
		var tail := a % b
		a = b
		b = tail
	return maxi(1, absi(a))

static func ratio(old: Vector2i) -> Vector2i:
	if old.x >= old.y: return old
	var restore: Array = rules().food_restore
	var numer := old.x * int(restore[1]) + (old.y-old.x)*int(restore[0])
	var denom := old.y * int(restore[1])
	var g := gcd(numer, denom)
	return Vector2i(numer/g, denom/g)

static func harvest(base: int, crop_food: int, old: Vector2i, remainder: Vector2i) -> Dictionary:
	var f := ratio(old)
	var common := gcd(f.y, remainder.y)
	var den: int = (f.y/common) * remainder.y
	var raw: int = crop_food * f.x * (den/f.y) + remainder.x * (den/remainder.y)
	var whole: int = raw / den
	var rem: int = raw % den
	var g := gcd(rem, den)
	return {"base":base, "amount":whole+base-crop_food, "remainder":0, "v5_num":rem/g, "v5_den":den/g,
			"old_ratio":[old.x,old.y], "ratio":[f.x,f.y], "main":crop_food, "bonus":base-crop_food}

static func stats_at(d: Dictionary, actor: String, route: String, stage: int, high: int) -> Dictionary:
	# d is a private copy with terrain included. Deal with stage 0's branch modifier *before*
	# scaling, and add the high ground bonus just once, after rounding the base radius.
	if route=="mushroom_mat": d.damage=maxi(1,int(d.damage)-2)
	var level := clampi(stage,0,2)
	if level == 0: return d
	var r := rules()
	var p := float(r.power_pct[level])/100.0
	var radius: int = roundi(float(d.radius)) - high
	d.radius = radius + int(r.melee_range_delta[level]) if actor=="bigmouth" else roundi(radius * float(r.range_pct[level])/100.0)
	d.radius += high
	if actor=="healer":
		d.heal = roundi(float(d.heal)*p)
	elif actor!="bell" and int(d.get("damage",0))>0:
		d.damage = maxi(1,roundi(float(d.damage)*p))
	return d

static func ordinary_hp(base: int, wave0: int) -> int:
	return maxi(1, roundi(base*float(rules().ordinary_hp_pct[0 if wave0<=0 else 1])/100.0))
