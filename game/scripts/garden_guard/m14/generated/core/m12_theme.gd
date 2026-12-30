extends RefCounted

## M12 display catalogue only. G/packet identity, route geometry, timing and
## all resource transactions stay in the actual inherited model.
const ROOT="res://data/m14/runtime/"
const Words=preload("res://scripts/garden_guard/m14/generated/core/m45_goal_words.gd")
static var registry:Dictionary={}

static func on(m)->bool:
	return m!=null and m.has_method("m12_active") and m.m12_active()

static func levels()->Dictionary:
	if registry.is_empty():
		var source:Variant=JSON.parse_string(FileAccess.get_file_as_string(ROOT+"m12_theme_index.json"))
		if not source is Dictionary or source.get("schema")!="m12.theme/1":return {}

		if not preload("res://scripts/garden_guard/m14/resource_catalog.gd").verify_registry():return {}
		if source.get("levels",{}).size()!=300:return {}
		var course:Dictionary=preload("res://scripts/garden_guard/m14/resource_catalog.gd").read_map("G003").get("wave",{})
		if course.get("revision")=="m16.double-corgi/2":
			if course.waves.size()!=4 or source.levels.G003.wave_names.size()!=5:return {}
			source.levels.G003.intro="两路合到温室旁的田里，四波里试试让同一位守卫进化两次。"
			source.levels.G003.wave_names=source.levels.G003.wave_names.slice(0,4)
		registry=source.levels
	return registry

static func entry(gid:String,candidate_id:String="")->Dictionary:
	var row:Dictionary=levels().get(gid,{})
	if row.get("id")!=gid or (not candidate_id.is_empty() and row.get("candidate_id")!=candidate_id):return {}
	return row

static func heading(gid:String,candidate_id:String="")->String:
	var row:=entry(gid,candidate_id)
	return "" if row.is_empty() else gid+" · "+str(row.name)

static func intro(gid:String)->String:
	return str(entry(gid).get("intro",""))

static func apply_plan(maps:Dictionary,c:Dictionary)->bool:
	if maps.size()!=300 or str(c.get("candidate_id","")).is_empty() or entry(str(c.get("id","")),str(c.get("candidate_id",""))).is_empty():return false
	for id in maps:
		var row:=entry(str(id))
		if row.is_empty() or str(maps[id].get("source",""))!=str(id):return false
	for id in maps:
		maps[id].title=heading(str(id))
		maps[id].m12_intro=intro(str(id))
	return true

static func dual_names(gid:String)->Array:
	var row:=entry(gid)
	var cells:Array=row.get("special",{}).get("home_cells",[])
	if cells.size()!=2:return []
	return Words.basket_names(int(cells[0]),int(cells[1]))

static func actual_label(w:Dictionary,mouths:Array,area:String)->String:
	var seen:Dictionary={}
	var lanes:Dictionary={}
	for x:Dictionary in w.spawns:
		seen[x.enemy]=true
		lanes[int(x.lane)]=true
	var inlets:Dictionary={}
	for mouth:Dictionary in mouths:
		for lane in mouth.lanes:
			if lanes.has(int(lane)):inlets[mouth.cell]=true
	var old:String=str(w.get("name","田间来客"))
	var wrong:bool=old in ["多口轮攻","两翼接力"] and inlets.size()<2
	wrong=wrong or (old=="春垄连阵" and area!="spring")
	var needs:Dictionary={"掘地绕后":["burrow_mole"],"火栗错峰":["chestnut_slinger"],"果壳远投":["shell_thrower"],"远火穿插":["shell_thrower","chestnut_slinger"],"重甲慢推":["armadillo","shell_slime"],"重壳掩护":["armadillo","shell_slime"],"高速突破":["wind_hare","roller"],"支援混编":["wind_hare","herb_snail","clover_medic","brass_beetle"],"援队接阵":["wind_hare","clover_medic","herb_snail","brass_beetle"]}
	if needs.has(old):
		var found:=false
		for actor in needs[old]:
			if seen.has(actor):found=true
		wrong=wrong or not found
	if not wrong:return old
	if seen.has("shell_thrower") and seen.has("chestnut_slinger"):return "果壳与火栗"
	if seen.has("shell_thrower"):return "果壳远投"
	if seen.has("chestnut_slinger"):return "火栗来袭"
	if seen.has("burrow_mole"):return "掘地绕后"
	if seen.has("wind_hare"):return "疾行来客"
	return "分路来客" if inlets.size()>1 else "田间来客"

static func objective(gid:String)->String:
	var row:=entry(gid)
	match row.get("kind",""):
		"dual":
			var names:=dual_names(gid)
			if names.size()==2:return "%s、%s各有耐久，都要守住。"%names
		"escort":
			var s:Dictionary=row.special
			var drives:=PackedStringArray()
			for wave in s.drive:drives.append(str(int(wave)))
			return "全程%d站，共%d波；第%s波行车，其余波驻站或清尾，保护菜车并守住仓库。"%[int(s.stations),row.wave_names.size(),"、".join(drives)]
		"boss":
			return "第%d波迎战首领，第%d波清尾；击败首领并守住仓库。"%[int(row.special.boss_wave),int(row.special.cleanup_wave)]
		"outpost":
			var reward:=int(preload("res://scripts/garden_guard/m14/generated/core/m45_treasure_reward.gd").policy().outpost.survive_and_win)
			if Engine.get_meta("garden_guard_m14_campaign",false)==true:
				return preload("res://scripts/garden_guard/campaign_player_words.gd").outpost_rule(reward)
			return "守住仓库即可通关；前哨存活并通关额外获得%d模拟金币，按首次领取规则结算。"%reward
		"counterraid":return "第一波后选一处窝断援，该路对应援军不再出现；仍需守住仓库。"
		"sluice":return "自动水闸改变来路，留意切换预警与浅水减速；守住仓库。"
		"harvest":return "完成本关实际收获或交货目标，同时守住仓库。"
		"multilane":return "留意各入口的来客，覆盖各条来路并守住仓库。"
	return "守住仓库。"

static func apply_stage(stage:Dictionary,c:Dictionary)->bool:
	var row:=entry(str(c.get("id","")),str(c.get("candidate_id","")))
	if row.is_empty() or int(row.wave_names.size())!=stage.waves.size() or stage.get("id")!=c.id:return false
	stage.name=heading(c.id,c.candidate_id)
	if row.kind=="dual":stage.note="、".join(PackedStringArray(dual_names(c.id)))+"都要守住"
	for i in stage.waves.size():
		# Labels are derived from the actual loaded wave, not the historical plan.
		stage.waves[i].name=actual_label(stage.waves[i],c.route.mouths,c.brief.region)
	if row.kind=="dual":
		var names:=dual_names(c.id)
		if names.size()!=2 or stage.mechanics.dual.names!=names:return false
	if stage.has("mechanics") and row.kind!="harvest" and row.kind!="boss":
		stage.mechanics.briefing=objective(c.id)
	return true

static func first_prep(app)->void:
	if not on(app.model) or app.has_meta("m12_intro_seen"):return
	var b:Dictionary=app.model.state.battle
	if b.phase!="prep" or int(b.wave)!=0:return
	var line:=intro(str(b.level))
	if line.is_empty():return
	app.set_meta("m12_intro_seen",true)
	# A short one-time nonblocking notice; the same line is available on demand.
	# Existing teaching/achievement notices retain their own priority.
	app.notify(line)

static func result_caption(app,body,b:Dictionary,won:bool)->void:
	if not on(app.model):return
	var name:=heading(str(b.level))
	if name.is_empty():return
	var label:=Label.new()
	label.name="M12ResultLevel"
	label.text=name
	label.add_theme_font_size_override("font_size",18)
	label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	body.add_child(label)
	if won:
		var next:String=app.next_level_id()
		if not entry(next).is_empty():
			var preview:=Label.new()
			preview.name="M12NextLevel"
			preview.text="下一关 · "+heading(next)
			preview.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
			body.add_child(preview)

static func player_copy(value:String)->String:
	return preload("res://scripts/garden_guard/campaign_player_words.gd").guardian_copy(value)

static func project_popup_copy(menu:PopupMenu)->void:
	# Popup windows are normally hidden until the user opens a dropdown.
	# Relabel existing items only; never rebuild item ids, metadata or selection.
	for i in menu.item_count:
		var old:=menu.get_item_text(i)
		var value:=player_copy(old)
		if old!=value:menu.set_item_text(i,value)
		var tip:=menu.get_item_tooltip(i)
		var new_tip:=player_copy(tip)
		if tip!=new_tip:menu.set_item_tooltip(i,new_tip)

static func project_visible_copy(node:Node)->void:
	# Called only for M12's UI event/refresh; does not change editable text,
	# state dictionaries, internal ids, resource paths or frozen game strings.
	if node is PopupMenu:project_popup_copy(node)
	if node is Control:
		if not node.is_visible_in_tree():return
		if node is OptionButton:
			for i in node.item_count:
				var item:String=node.get_item_text(i)
				var value:=player_copy(item)
				if item!=value:node.set_item_text(i,value)
			project_popup_copy(node.get_popup())
		elif node is MenuButton:
			var title:=player_copy(node.text)
			if title!=node.text:node.text=title
			project_popup_copy(node.get_popup())
		elif node is Label or node is Button or node is RichTextLabel:
			var before:String=node.text
			var after:=player_copy(before)
			if before!=after:node.text=after
		var tooltip:=player_copy(node.tooltip_text)
		if tooltip!=node.tooltip_text:node.tooltip_text=tooltip
		var accessible_name:=player_copy(node.accessibility_name)
		if accessible_name!=node.accessibility_name:node.accessibility_name=accessible_name
		var accessible_detail:=player_copy(node.accessibility_description)
		if accessible_detail!=node.accessibility_description:node.accessibility_description=accessible_detail
	for child in node.get_children():
		project_visible_copy(child)
