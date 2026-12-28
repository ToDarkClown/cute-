extends RefCounted
## Generated M13 runtime projection; source of truth: tests/m11_copy.gd
## Human-facing strings for the M11 sandbox. Never changes the battle.
static func on(m)->bool:
	return m!=null and m.has_method("m11_active") and m.m11_active()

static func mission(m,gid:String,row:Dictionary)->String:
	if load("res://scripts/garden_guard/m13/generated/core/m12_theme.gd").on(m):
		return load("res://scripts/garden_guard/m13/generated/core/m12_theme.gd").intro(gid)+"\n"+mission_rules(m,gid,row)
	return mission_rules(m,gid,row)

static func mission_rules(m,gid:String,row:Dictionary)->String:
	var kind:String=row.get("goal_kind","warehouse")
	if load("res://scripts/garden_guard/m13/generated/core/m12_theme.gd").on(m) and kind in ["dual","escort","outpost"]:
		return load("res://scripts/garden_guard/m13/generated/core/m12_theme.gd").objective(gid)
	var raw:Variant=JSON.parse_string(FileAccess.get_file_as_string(str(row.source_path))) if row.has("source_path") else {}
	var special:Dictionary={}
	var count:=0
	if kind in ["escort","boss"]:
		var p:Variant=JSON.parse_string(FileAccess.get_file_as_string("res://tests/m9_waves/"+gid+".json"))
		if p is Dictionary:
			special=p.get("special",{})
			count=p.get("wave",{}).get("waves",[]).size()
	match kind:
		"escort":return "全程%d站，共%d波。沿途驻守，末波护送运菜车入仓。"%[special.get("stations",[]).size(),count]
		"boss":
			var id:String=special.get("boss",{}).get("id","")
			var spec:Dictionary=preload("res://scripts/garden_guard/s7_2_mechanics.gd").boss_definition(id)
			var boss_index:Variant=JSON.parse_string(FileAccess.get_file_as_string("res://tests/campaign_codex/index.json"))
			var tag:Array=boss_index.get("bosses",{}).get(gid,[]) if boss_index is Dictionary else []
			var tip:String=str(tag[1]) if tag.size()>1 else ""
			return "第%d波迎战%s。%s击败首领后还要清完余敌。%s"%[special.get("boss_wave",0),spec.get("name","首领"),tip+"。" if not tip.is_empty() else "","低雾会削弱远程物理攻击。" if "low_fog" in special.get("rules",[]) else ""]
		"harvest":
			var orders:Dictionary=raw.get("mechanics",{}).get("orders",{}) if raw is Dictionary else {}
			if orders.is_empty():return "守住仓库，收获至少%d株成熟作物。"%int(raw.get("goal",{}).get("count",2) if raw is Dictionary and raw.get("goal") is Dictionary else 2)
			var needs:=PackedStringArray()
			for id in orders:needs.append("%s%d株"%[m.crop_name(id),orders[id]])
			return "守住仓库，交齐%s。交货不加粮。"%("、".join(needs))
		"outpost":return "守住仓库即可过关，保住前哨还能获得额外谢礼。"
		"counterraid":return "按提示拆掉一处老窝，另一队照常来。"
		"sluice":return "看闸牌和亮起的水路，水闸会自动切换。"
		"dual":return "上下粮筐分别扣耐久，两边都得守住。"
		"multilane":return "留意每波亮起的来路，守住汇合口，也别忘了支路。"
	return "沿来路布防，清完各波来客，守住仓库。"

static func resource_hint(m,fallback:String)->String:
	var b:Dictionary=m.state.battle
	var soon:=999
	for i in b.plots.size():
		if m.mature(i):return "先收成熟的菜，再招募守卫。"
		if int(b.plots[i])>=0:soon=mini(soon,int(m.crop(b.plot_crops[i]).main_waves)-int(b.plots[i]))
	if soon<999:return "还差%d波收菜。每壶可提前一波，也可重开本关。"%maxi(1,soon)
	return "先播种，再浇水催熟；也可以重开本关。" if not fallback.is_empty() else ""

static func recruit_role(m,actor:String,stats:Dictionary)->String:
	var chosen:String=m.chosen_routes.get(actor,"")
	match actor:
		"claude":return "火萝卜 · 灼烧%s\n抛出火萝卜，沿路燃烧两次。%s"%[" · 火伤%d"%stats.damage if stats.has("damage") else "","命中的来客离火仍会带走余火。" if chosen=="claude_trap" else "留在火路上才会吃到后续地火。"]
		"fog":return "薄雾与阵雨 · 范围减速\n薄雾拖慢附近来客。雨云有目标就能飞往路面降雨，多种减速只取最强。"
		"bell":
			if chosen=="bell_watch":return "守望铃 · 群体护盾\n给圈内最多三位队友发盾，不再加速。"
		"deepseek":
			if chosen=="deepseek_pool":return "缓冲球印 · 减速\n球印使来客减速，不再后推。"
	return ""

static func lesson(h:Dictionary)->Dictionary:
	if h.is_empty():return h
	var out:=h.duplicate()
	for field in ["copy","extra"]:
		if not out.has(field):continue
		var s:=str(out[field])
		if "纸封" in s:s="萝卜猫会投出火萝卜。选能覆盖长路的位置，让来客多踩一会儿火。"
		s=s.replace("选一块空草垫","选一块空草地").replace("受伤伙伴旁的草垫上","能治疗到受伤队友的空地上")
		s=s.replace("路旁的草垫","路旁空草地").replace("其他空草垫","其他空草地").replace("大嘴守卫旁的草垫上","能让医师治疗到大嘴的空草地上").replace("二次进化","超级进化").replace("悬停按钮查看效果。","在属性卡上查看变化。").replace("第一进完成","进化完成").replace("招募新伙伴，点倒地位置替补","备战时选守卫，点倒地处花粮替补").replace("不占守卫名额","只是临时驻守，不是永久招募")
		out[field]=s
	return out

static func route_copy(paths:Dictionary)->void:
	for spec in [["bell_watch","up","1.5秒内两位不同队友受伤或各自的护铃盾受击，下一声最多提前1秒。"],["healer_leaf","base","圈内有队友且全员满血2秒，存一片叶。队友受击跌破35%生命且仍存活时急救。"],["mushroom_mat","up","菌毯铺下1.4秒后，有来客踩中就引爆。每波最多成功引爆两块。"],["fog_runner","base","追赶移动中的普通来客，优先追加速者。"],["fog_runner","up2","接棒后至少还能追雨1秒。"],["longneck_snipe","up","每次出手优先截下射程内还没投出的果壳或火栗。"],["longneck_snipe","up2","成功打断后快速补一箭，优先追另一名投手。追击不连发。"]]:
		if paths.has(spec[0]):paths[spec[0]][spec[1]]=spec[2]

static func guide_card(title:String,description:String)->Array:
	if title.contains("路线改造"):return ["第3关 · 守卫进化","守住第一波，有合适方向就能免费选一个。本局同类共享，备战时每只可花4粮进化，再花4粮超级进化。"]
	if title=="换位和撤回":return ["上阵和撤回","备战时从右侧选守卫，点空草地招募，可以相邻。上阵后位置固定，右键查看返粮，确认撤回后可重新招募。"]
	if title.contains("主动技能"):return [title,"装备后按Q或W瞄准，左键释放，右键或Esc取消。每次释放花2粮；学会对应天赋，本关第一次少花1粮。"]
	return [title,description.replace("来路旁的草垫","空草地")]

static func escort_lines(b:Dictionary,plan:Dictionary,stops:Array,cfg:Dictionary,arrived:bool)->Array:
	var rows:Array=cfg.wave_plan
	var n:int=int(b.wave)+1
	var drives:=PackedStringArray()
	var next:Dictionary={}
	for step:Dictionary in rows:
		if step.get("mode")=="drive":
			drives.append(str(step.wave))
			if int(step.wave)>n and next.is_empty():next=step
	var prefix:="第%d/%d波 · "%[n,rows.size()]
	var status:=prefix+("运菜车已入仓" if arrived else ("驶向" if plan.mode=="drive" else "驻守")+"第%d站"%int(plan.station_num))
	var detail:="清理剩余来客，护住仓库。" if arrived else "守住车旁，留意伏击预警。"
	if not arrived and not next.is_empty():
		detail+="第%d波驶向第%d站（%s）。"%[next.wave,next.station_num,stops[int(next.station_index)].name]
	return [status,detail,"第%s波行车，其余波驻守。"%("、".join(drives))]
