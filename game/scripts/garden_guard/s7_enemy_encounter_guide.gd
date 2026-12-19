extends RefCounted
## UI-only first encounter ledger. Does not interpret the wave queue as a spawn.
const SETTING := "s5_enemy_encounters"
const PREFIX := "encounter1."
const COPY := {
	"slime": "慢悠悠地沿路走。别让它溜到仓库；大嘴可以拦住它。",
	"armadillo": "走得比史莱姆快。合流前留个守卫，别等它跑到仓库门口。",
	"shell_slime": "外壳会挡掉一部分普通攻击。用术式打它，或让大嘴拦住慢慢磨。",
	"roller": "缩成一团就要沿路冲撞。前排留点血，看到它蓄力也可以打断。",
	"sprout_slime": "打散后会蹦出两只小花苞。让一个守卫拦、另一个补伤害，别只盯着大的。",
	"herb_snail": "给附近掉血的来客回一口血。先赶走它，或者趁药篓蓄力时打断。",
	"burrow_mole": "遇到拦路的大嘴会尝试钻地，每只只用一次。后面留个守卫，等它出土。",
	"shell_thrower": "射程内会优先打后排，没有后排也会打大嘴。大嘴拦住它，它也能投；医师别站太近。",
	"chestnut_slinger": "热栗打到守卫后还会烧一阵。同一名守卫挨第二颗会续上灼烧，记得留治疗。",
	"wind_hare": "给同一路附近的来客加速。听到集合声，先看这条路的拦位够不够。",
	"brass_beetle": "摇铃会让附近守卫出手变慢。别把火力全堆一处，也可以打断它摇铃。",
	"clover_medic": "能救同路的来客，也能自救。大嘴拦不住它备药；看到叶帽发亮，可以打断。",
	"frost_moth": "蓄力后会短暂冻住附近守卫。把伙伴分开站，别一起被冻住。",
}
const BOSS_COPY := {
	"iron_shell": "缩在壳里会挡伤，张壳时才是好机会。前排拦住，等它露出弱点再打。",
	"furrow_ram": "缩身蓄力后会沿路冲撞，第二阶段撞得更重。可用控制打断，撞完记得给前排补血。",
	"bramble_caller": "会召帮手，后段还有治疗援军。先赶走治疗，再用范围攻击清理小怪。",
	"lantern_warden": "林雾会削弱远程物理攻击。等它张壳再打；看到它蓄力反击，能打断就打断。",
	"frost_ram": "会长距离冲撞，后段还会冻住拦路的守卫。别只留一个前排，提前准备打断。",
	"root_caller": "不断召来同伴，后段还会带上药篓蜗牛。先赶走治疗，再用范围攻击扫援军。",
}
var battle: Dictionary={}
var pending: Array[Dictionary]=[]
var restored := false

static func family(enemy: Dictionary) -> String:
	if enemy.has("boss"):
		var boss: Dictionary=enemy.boss
		var key: String=boss.get("id","")
		return "boss."+key if BOSS_COPY.has(key) else ""
	var actor: String=enemy.get("actor","")
	# The sprout entry already explicitly describes its two small children.
	if actor=="slimelet":return "sprout_slime"
	# Old formats attach the same actual throw skill to a different art alias.
	if enemy.has("throw_damage"):return "shell_thrower"
	return actor if COPY.has(actor) else ""

static func valid_list(raw: Variant) -> bool:
	if not raw is Array or raw.size()>COPY.size()+BOSS_COPY.size():return false
	var unique: Dictionary={}
	for text: Variant in raw:
		if not text is String or not text.begins_with(PREFIX) or unique.has(text):return false
		var key: String=text.trim_prefix(PREFIX)
		if not COPY.has(key) and (not key.begins_with("boss.") or not BOSS_COPY.has(key.trim_prefix("boss."))):return false
		unique[text]=true
	return true

static func acknowledged(settings: Dictionary,key: String) -> bool:
	return PREFIX+key in settings.get(SETTING,[])

static func acknowledge(settings: Dictionary,key: String) -> bool:
	if acknowledged(settings,key) or not valid_list([PREFIX+key]):return false
	if not settings.has(SETTING):settings[SETTING]=[]
	settings[SETTING].append(PREFIX+key)
	return true

func sync(current: Dictionary)->bool:
	if is_same(current,battle):return false
	battle=current
	pending.clear()
	restored=false
	return true

func record(current: Dictionary,enemy: Dictionary,at: Vector2,settings: Dictionary)->void:
	sync(current)
	var key:=family(enemy)
	if key.is_empty() or acknowledged(settings,key) or pending.any(func(row):return row.key==key):return
	pending.append({"key":key,"id":int(enemy.id),"actor":str(enemy.actor),"at":at})

func recover_live(b: Dictionary,model: RefCounted)->void:
	if restored or b.phase!="battle":return
	restored=true
	# Rebuild in true spawn order, not lane, progress or planned wave order.
	# If the first of a family left, a later living one may teach it instead.
	# No survivors means nothing is shown or acknowledged.
	pending.clear()
	var alive: Array=b.enemies.filter(func(e):return e.hp>0)
	alive.sort_custom(func(a,z):return a.id<z.id)
	for e in alive:
		record(b,e,model.enemy_position(e),model.state.settings)

func consume()->void:
	if not pending.is_empty():pending.pop_front()
