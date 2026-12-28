extends RefCounted
## Generated M13 runtime projection; source of truth: tests/rework_route_catalog.gd
## Isolated T7 rulebook. Does not mutate formal encounter tables or pick RNG.
const RELAY_REACH := 126.0 # diagonal of a 2 x 1 rectangle on the 56 px grid
const ROUTES = {
	"bigmouth_bump":{"up2":"反撞再推远一截，最远推回 48。","actor":"bigmouth","name":"反撞护田","mark":"撞","base":"医师奶到大嘴，下一口撞向后队。","up":"每波首次有效反撞再把后面那只推回去。"},
	"bigmouth_cover":{"up2":"代挡架势延长至 1 秒。","actor":"bigmouth","name":"替身护卫","mark":"护","base":"拦怪时，每波替身旁最近的后排挡一次普通投掷。","up":"代挡前摆好架势，减轻这次伤害。"},
	"healer_relay":{"up2":"第三跳治疗从首跳的 25% 增至 40%。","actor":"healer","name":"接力救护","mark":"接","base":"治疗后，叶子跳给附近另一名伤员。","up":"每波首次还能再传一人，可传出医师射程。"},
	"healer_leaf":{"up2":"急救先送 6 点盾，原来是 4 点。","actor":"healer","name":"留一片叶","mark":"叶","base":"空闲两秒存一片叶；队友受伤跌破三成半血时急救。","up":"叶子救人前先给一层小盾；每波一片。"},
	"longneck_pierce":{"up2":"第二个穿透目标也吃到七成伤害。","actor":"longneck","name":"穿垄叶刃","mark":"穿","base":"第四发沿直线再穿一个敌人。","up":"穿得更远，还能再穿第二个。"},
	"longneck_snipe":{"up2":"每波能打断两次果壳蓄力。","actor":"longneck","name":"摘掉后援","mark":"瞄","base":"第四发优先点正在施法的投手或后援。手动集火优先。","up":"每波首次命中蓄力的果壳投手，打断这次投掷。"},
	"fog_corridor":{"up2":"每波第一条长雾带多留 1 秒。","actor":"fog","name":"留雾走廊","mark":"雾","base":"三只来客聚齐时，在最靠前的一段路留下两秒雾带。","up":"每波第一条雾带向来路多铺一段。"},
	"fog_runner":{"up2":"传雾时补回最多 0.6 秒。","actor":"fog","name":"压住领跑","mark":"绊","base":"不再群体喷雾，改用浓雾压住未被拦下的加速来客。","up":"每波首次可把没散的浓雾传给下一只领跑者。"},
	"mushroom_burst":{"up2":"后队的次爆由七成变为全额伤害。","actor":"mushroom","name":"拦截爆散","mark":"爆","base":"优先打被大嘴拦下的来客；手动集火优先。","up":"每波首次炸中拦截点，还能在第一圈外再炸一次后队。"},
	"mushroom_mat":{"up2":"旧菌毯一次最多炸五只。","actor":"mushroom","name":"菌毯接力","mark":"菌","base":"普攻稍弱，命中处留下两秒减速菌毯。","up":"每波首次移毯时，引爆仍有来客的旧毯，最多炸三只。"},
	"deepseek_rebound":{"up2":"篮板落点冲击由六成增至八成半。","actor":"deepseek","name":"回场篮板","mark":"弹","base":"拍球最多推五只；每只推得稍近。","up":"每波首次推回两只后，在实际落点再砸一次小范围冲击。"},
	"deepseek_pool":{"up2":"球印跟得更远，由 64 增至 88。","actor":"deepseek","name":"缓冲球印","mark":"印","base":"不再推敌，改在脚下留三秒减速球印。","up":"每波首次有来客向仓库走出球印，球印顺路跟一小段。"},
	"claude_fold":{"up2":"纸盾被打破后，递给队友 5 点盾。","actor":"claude","name":"折纸护角","mark":"折","base":"纸阵缩小，集中为一名伙伴套更厚的盾。","up":"每波首次纸盾被打破，给旁边另一名缺盾伙伴递一片盾。"},
	"claude_trap":{"up2":"后排两只多慢 1.5 秒。","actor":"claude","name":"绊脚纸带","mark":"纸","base":"不再套盾，纸带铺得更宽，拖得更久。","up":"每波首次绊到同路一串来客，后面两只多慢一秒。"},
	"bell_duet":{"up2":"合奏兑现，两名伙伴提早七成攻击间隔。","actor":"bell","name":"双人合奏","mark":"奏","base":"钟声集中给两名伙伴，更快出手。","up":"两名受益者都真打中或治到后，每波首次让两人下一次出手更早。"},
	"bell_watch":{"up2":"两名伙伴受伤，下一声护盾铃提早 1.5 秒。","actor":"bell","name":"守望铃","mark":"铃","base":"节拍不再加速，改给缺盾的伙伴发盾。","up":"每波首次有两名伙伴一秒内掉血，下次护盾节拍提前一秒。"},
}

static func all(include_tier_ii:bool=false)->Dictionary:
	var book=ROUTES.duplicate(true)
	if not include_tier_ii:
		for route in book.values():route.erase("up2")
	return book

static func feasible(m,id:String,prospect:Dictionary={})->bool:
	if not ROUTES.has(id):return false
	if m.get("m8_enabled")==true:return preload("res://scripts/garden_guard/m13/generated/core/m8_draft_rules.gd").allows(m,id,prospect)
	var b=m.state.battle
	var team=b.get("guardians",[]).filter(func(g):return g.hp>0)
	if not prospect.is_empty():team.append(prospect) # value object; never deploy or mutate the actual battle
	var owners=team.filter(func(g):return g.actor==ROUTES[id].actor)
	if owners.is_empty():return false
	var queue=m.wave_queue()
	var foes=queue.map(func(s):return s.get("enemy",""))
	var ranged=foes.any(func(a):return a in ["shell_thrower","chestnut_slinger"] )
	for g in owners:
		var center=m.pad_position(g.pad)
		var friends=team.filter(func(o):return o.id!=g.id and m.pad_position(o.pad).distance_to(center)<=m.guardian_stats(g).radius)
		match id:
			"bigmouth_bump":
				if queue.size()>=2 and team.any(func(o):return o.actor=="healer" and m.pad_position(o.pad).distance_to(center)<=m.guardian_stats(o).radius):return true
			"bigmouth_cover":
				if "shell_thrower" in foes and team.any(func(o):return o.id!=g.id and o.actor!="bigmouth" and m.pad_position(o.pad).distance_to(center)<=176):return true
			"healer_leaf":
				if not friends.is_empty():return true
			"healer_relay":
				for a in friends:
					if friends.any(func(o):return o.id!=a.id and m.pad_position(o.pad).distance_to(m.pad_position(a.pad))<=RELAY_REACH):return true
			"longneck_pierce":
				if queue.size()>=2:return true
			"longneck_snipe":
				if ranged or foes.any(func(a):return a in ["brass_beetle","wind_hare","frost_moth","clover_medic"]):return true
			"fog_runner":
				if "roller" in foes or "wind_hare" in foes:return true
			"mushroom_burst":
				if team.any(func(o):return o.actor=="bigmouth" and m.pad_position(o.pad).distance_to(center)<=m.guardian_stats(g).radius+m.guardian_stats(o).radius):return true
			"bell_duet":
				if m.combat.bell_targets(g,team,false).size()>=2:return true
			"bell_watch":
				if not m.combat.bell_targets(g,team,true).is_empty():return true
			"fog_corridor":
				if queue.size()>=3:return true
			_:
				if not queue.is_empty():return true
	return false
