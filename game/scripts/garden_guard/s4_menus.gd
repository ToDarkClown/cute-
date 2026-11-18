extends RefCounted
var app: Node
var camp_tab="心愿"
var pending_modifier=""
var pending_elite=false
var pending_level=""
func _init(controller: Node) -> void:app=controller

func mission(level_id: String) -> void:
	var m=app.model
	if pending_level!=level_id:pending_level=level_id;pending_modifier="";pending_elite=false
	var body=page("出征 · "+m.level(level_id).name,false,false)
	var box=body.get_parent().get_parent()
	app.button(box,"不带补给 · 出征",Rect2(18,350,230,48),func():app.new_mission(false,level_id),"play_button")
	app.button(box,"带1份补给 · 出征",Rect2(258,350,250,48),func():app.new_mission(true,level_id),"shield_icon").disabled=m.state.profile.supply<1
	app.button(box,"取消",Rect2(524,350,190,48),app.close_modal,"cancel_button")
	text(body,"%d波 · 上场最多%d位 · 初始%d粮和成熟萝卜。" % [m.level(level_id).waves.size(),m.level(level_id).team_cap,m.level(level_id).initial_food+(-1 if pending_modifier=="lean" else 2 if pending_modifier=="rich" else 0)])
	choice(body,"词条：无"+(" ✓" if pending_modifier=="" else ""),func():pending_modifier="";mission(level_id))
	for v in m.rules.modifiers:
		choice(body,v.name+(" ✓" if pending_modifier==v.id else ""),func():pending_modifier=v.id;mission(level_id),"s4_modifier_"+v.id,not level_id in m.state.profile.cleared)
		text(body,v.rule+(" · 已有印记" if level_id+"_"+v.id in m.state.profile.modifier_marks else ""),14)
	choice(body,"精英来访："+("开启" if pending_elite else "关闭"),func():pending_elite=not pending_elite;mission(level_id),"s4_elite_badge",not "L03" in m.state.profile.cleared or level_id in ["L01","L02"])
	text(body,"精英在第2波追加：犰狳生命×1.5、攻击与漏菜+1。击退且守住该波才多给一次普通改良。")
	text(body,"下方出征按钮进入新关卡准备；收获萝卜、布阵后点开始守护。带补给可获得1点仓库盾。",14)
	choice(body,"配置天赋 · 目前%d/2" % m.state.profile.talent_equipped.size(),talents)

func page(title: String, camp: bool = false, dismiss: bool = true) -> VBoxContainer:
	var box=app.open_modal(title);var desktop=app.model.state.mode=="desktop"
	var scroll=ScrollContainer.new();scroll.position=Vector2(18,88 if camp else 54);scroll.size=Vector2(408 if desktop else 704,142 if desktop and camp else 176 if desktop else 280);scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED;box.add_child(scroll)
	var body=VBoxContainer.new();body.size_flags_horizontal=Control.SIZE_EXPAND_FILL;body.add_theme_constant_override("separation",8);scroll.add_child(body)
	if dismiss:app.button(box,"完成",Rect2(300,240,116,32) if desktop else Rect2(554,365,160,40),func():app.close_modal();app.commit("已保存"),"confirm_button")
	if camp:
		var tabs=["心愿","材料","相册","布置","访客","照料"]
		for i in range(tabs.size()):
			var tab=tabs[i];var btn=app.button(box,tab,Rect2(18+i*69,48,65,30),func():camp_tab=tab;camp_menu(),"");btn.add_theme_font_size_override("font_size",13)
	return body

func text(body: VBoxContainer, value: String, font_size: int = 16) -> Label:
	var label=Label.new();label.text=value;label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;label.size_flags_horizontal=Control.SIZE_EXPAND_FILL;label.add_theme_font_size_override("font_size",font_size+ (2 if app.model.state.settings.large_text else 0));body.add_child(label);return label

func choice(body: VBoxContainer, title: String, action: Callable, alias: String = "", disabled: bool = false) -> Button:
	var btn=Button.new();btn.text=title;btn.custom_minimum_size.y=38;btn.size_flags_horizontal=Control.SIZE_EXPAND_FILL;btn.add_theme_font_size_override("font_size",16+(2 if app.model.state.settings.large_text else 0));btn.disabled=disabled;body.add_child(btn);btn.pressed.connect(action)
	if not alias.is_empty():btn.icon=app.art.texture(alias);btn.expand_icon=true;btn.add_theme_constant_override("icon_max_width",30)
	return btn

func talents() -> void:
	var m=app.model;var p=m.state.profile;var body=page("天赋 · 装备 %d/2 · 可用 %d点" % [p.talent_equipped.size(),p.talent_points])
	text(body,"三项基础天赋免费。L01—L09各首通给1点；解锁后每场最多装备两项。本场开战后保持快照。")
	for t in m.rules.talents:
		var owned=t.id in p.talent_owned;var equipped=t.id in p.talent_equipped
		var title=t.branch+" · "+t.name+(" ✓ 已装备" if equipped else " · 装备" if owned else " · 解锁1点")
		choice(body,title,func():
			if owned:
				if not m.equip_talent(t.id):app.notify(m.last_error)
			else:
				if not m.unlock_talent(t.id):app.notify("需要本分支基础天赋与1点")
			app.commit("天赋配置已保存");talents(),t.icon_alias)
		text(body,t.effect,14)
	for entry in [["稳守",["first_shield","refund"]],["收获",["first_harvest","first_shield"]],["巧匠",["refund","first_harvest"]]]:
		choice(body,"推荐 · "+entry[0],func():
			if m.state.battle.get("started",false) and not m.state.battle.phase in ["victory","defeat"]:app.notify("本场装备已锁定");return
			p.talent_equipped=[]
			for id in entry[1]:m.equip_talent(id)
			app.commit("推荐配装已装备");talents())
	choice(body,"免费重置解锁点（当场已锁装备保留）",func():m.respec_talents();app.commit("点数已退还");talents())

func reward() -> void:
	var m=app.model;var b=m.state.battle
	if not m.is_s4() or b.phase!="reward" or b.reward_queue.is_empty():return
	var reward_source=b.reward_queue[0].source
	var body=page("路线改造 · 本场仅选一项" if b.reward_kind=="form" else "守住第%d波 · 选一项改良" % b.wave,false,false)
	app.button(body.get_parent().get_parent(),"稍后选择",Rect2(554,365,160,40),app.close_modal,"cancel_button")
	text(body,b.get("feedback","")+"\n"+("选择后仍可在准备阶段招募对应伙伴。" if b.reward_kind=="form" else "本次出征有效，候选已经保存。"))
	for id in b.candidates:
		var spec=m.lookup(m.rules.forms,id) if b.reward_kind=="form" else m.lookup(m.data.upgrades,id)
		if id=="field_rations":spec=m.lookup(m.rules.form_fallbacks,id)
		var alias=spec.get("icon_alias","")
		choice(body,spec.name,func():
			if b.phase!="reward" or b.reward_queue.is_empty() or b.reward_queue[0].source!=reward_source:return
			if not m.choose_upgrade(id,reward_source):return
			if not app.commit("选择已收下","order"):return
			app.close_modal()
			if b.phase=="reward":reward()
			elif b.phase=="victory":app.show_result(),alias)
		text(body,reward_description(id,b.reward_kind),16)

func reward_description(id: String, kind: String) -> String:
	if id=="field_rations":return "立即获得2筹备粮，占用本场唯一改造机会。" if kind=="form" else "立即获得2筹备粮。"
	if kind=="form":return app.model.lookup(app.model.rules.forms,id).get("effect","")
	var effects={"bite":"大嘴伤害 +1","herbs":"医师每次回复 +1","repair":"仓库立即回复2点生命（最多10点）","double_block":"大嘴阻挡容量 +1（最多2位）","thick_hide":"大嘴生命上限 +8，并立即回复8点","wide_heal":"医师治疗范围 +30","leaf_edge":"长颈伤害 +1","quick_leaf":"长颈攻击间隔缩短10%","thick_fog":"雾团减速增加10个百分点（最多50%）","wide_fog":"雾团作用范围 +25","harvest_bonus":"每格作物收获额外 +1筹备粮","food_bonus":"立即获得2筹备粮","s3_spore_power":"蘑菇孢子伤害 +1","s3_spore_area":"蘑菇爆散半径 +18","s3_bell_range":"铃铛作用范围 +30","s3_bell_group":"铃铛每次受益人数 +1"}
	return effects.get(id,"本次出征有效。")

func command_targets(id: String) -> void:
	var m=app.model;var b=m.state.battle
	if not m.is_s4() or b.phase!="battle":app.notify("新规则战斗中才能使用指令");return
	app.paused=true;app.accumulator=0;var body=page("选目标 · 剩余共享 %d次 · Esc取消" % b.commands_left)
	text(body,"当前保持暂停。成功施放后仍暂停，点继续守护恢复。哨声仅优先攻击自身射程内的目标。")
	var entities=b.enemies if id=="whistle_focus" else b.guardians
	for e in entities:
		var valid=m.targetable(e) if id=="whistle_focus" else e.hp>0 and e.hp<m.stats(e.actor).hp
		var spec=m.definition(e.actor,id!="whistle_focus")
		choice(body,spec.name+" #%d · HP%d" % [e.id,e.hp],func():
			if m.command(id,e.id):app.commit("指令已生效","focus_whistle" if id=="whistle_focus" else "aid_pop");app.present_events();app.close_modal()
			else:app.notify("目标无效或次数已用完"),"",not valid or b.commands_left<=0)

func presets() -> void:
	var m=app.model;var body=page("三份布阵草案")
	text(body,"只在准备阶段应用，先返还已有伙伴实际费用，再按顺序购买。缺粮保留幽灵草案；作物不会被自动清除。")
	for i in range(3):
		var p=m.state.profile.presets[i]
		text(body,"草案%d · %s" % [i+1,"空" if p.is_empty() else p.map_id+" / "+str(p.units.size())+"位"])
		choice(body,"保存当前到草案%d" % (i+1),func():
			if m.save_preset(i):app.commit("草案已保存");presets()
			else:app.notify("准备阶段才能保存"))
		choice(body,"应用草案%d" % (i+1),func():m.apply_preset(i);app.commit(m.last_error);presets(),"",p.is_empty())
	choice(body,"补齐当前草案",func():
		if m.state.battle.preset_slot>=0:m.apply_preset(m.state.battle.preset_slot,true)
		else:m.fill_ghosts()
		app.commit(m.last_error);presets())

func reports() -> void:
	var m=app.model;var body=page("最近三场战报")
	var reports=m.state.profile.reports.duplicate()
	if m.is_s4() and m.state.battle.has("report") and not m.state.battle.get("report_saved",false):reports.push_front(m.state.battle.report)
	for report in reports.slice(0,3):
		text(body,"%s · 种子%d · %s" % [report.level,report.seed,"同种子重试" if report.retry else "新局"])
		text(body,"有效伤害%d · 有效治疗%d · 敌方治疗%d\n授盾%d · 实际吸收%d · 带增益攻击%d次\n铃铛覆盖%d位 · 减速%d个目标 · 漏菜%d位 · 指令%d次" % [report.damage,report.heal,report.snail_heal,report.shield_granted,report.shield_absorbed,report.buffed_attacks,report.buff_coverage.size(),report.slow_targets.size(),report.leaks.size(),report.commands.size()],14)
		for wave in report.waves:text(body,"第%d波：%s" % [wave.wave,wave.feedback],14)
		for leak in report.leaks:text(body,"%s路 · %s · 第%d波 %.2f秒 · 仓库-%d" % ["上" if leak.lane==0 else "下",m.lookup(m.data.enemies,leak.actor).name,leak.wave+1,leak.tick*.05,leak.amount],14)
	choice(body,"查看草案",presets)

func encounter() -> void:
	var m=app.model;var body=page("下一波 · 实际来客队列")
	var modifier=m.lookup(m.rules.modifiers,m.state.battle.get("modifier",""))
	text(body,"词条："+modifier.get("name","无")+" · 精英："+("开启" if m.state.battle.get("elite",false) else "关闭"))
	for s in m.wave_queue():text(body,"%.2f秒 · %s路 · %s%s" % [s.at_tick*.05,"上" if s.lane==0 else "下",m.definition(s.enemy,false).name," ★精英" if s.get("elite",false) else ""],14)

func camp_menu() -> void:
	var m=app.model;var c=m.state.camp;var g=m.camp_goals;var body=page("营地 · "+camp_tab,true)
	if camp_tab=="心愿":
		text(body,g.status());text(body,"当前心愿优先接收新收获；切换保留已交付进度。",14)
		if not g.wish().is_empty():
			choice(body,"交付已有材料",func():app.commit("已交付" if g.deliver() else "没有可交付材料");camp_menu())
			choice(body,"领取收藏",func():
				var w=g.wish().duplicate()
				if g.claim():app.commit("收藏已收下","wish_complete");story(w)
				else:app.notify("材料和一次互动齐全后可领取"),"s4_wish_card",not g.ready())
		for w in m.rules.wishes:
			choice(body,w.title+(" ✓" if w.id in c.claimed else " · 当前" if c.active_wish==w.id else ""),func():
				if w.id in c.claimed:story(w)
				elif g.select_wish(w.id):app.commit("心愿已选好");camp_menu(),"",not g.available(w))
			text(body,w.request+" · "+m.lookup(m.data.guardians,w.actor).name+"第%d阶段" % w.tier,14)
	elif camp_tab=="材料":
		text(body,"叶菜→叶片，萝卜→根菜，毛豆→豆粒；各最多3份。材料用于心愿和访客赠礼，不是主线筹备粮。")
		for material in ["leaf","root","bean"]:text(body,{"leaf":"叶片","root":"根菜","bean":"豆粒"}[material]+" %d/3" % c.materials[material])
		text(body,"补给 %d/3：出征可带1份抵1仓库伤害。满补给仍能交心愿或收材料。" % m.state.profile.supply)
		choice(body,"送出成熟作物，不增加奖励",func():app.confirm("将成熟作物送给伙伴？不增加材料、补给或心愿进度。",func():app.commit(g.farm(c.crop_id,true));camp_menu()),"",not c.crop or c.remaining>0)
	elif camp_tab=="相册":
		for w in m.rules.wishes:
			if w.id in c.claimed:choice(body,w.title+" · "+{"photo":"照片","hanging":"挂饰","theme":"配色"}[w.reward_kind],func():story(w),w.reward_alias)
		if c.collections.is_empty():text(body,"完成第一条伙伴心愿，就会收到第一张照片。")
	elif camp_tab=="布置":
		for actor in m.state.profile.unlocked:choice(body,"值班 · "+m.lookup(m.data.guardians,actor).name+(" ✓" if actor==c.guardian else ""),func():c.guardian=actor;app.commit("值班已更换");camp_menu())
		for slot in ["A","B","C"]:choice(body,"编辑摆件槽 "+slot,func():decor(slot))
		choice(body,"默认岛配色",func():c.theme="";app.commit("配色已更换");app.refresh_text_size();app.apply_mode();camp_menu())
		for id in c.collections:
			if id.begins_with("s4_theme_"):choice(body,"配色 · "+m.lookup(m.data.guardians,id.trim_prefix("s4_theme_")).name,func():c.theme=id;app.commit("配色已更换");app.refresh_text_size();app.apply_mode();camp_menu(),id)
	elif camp_tab=="访客":
		if not c.visitor.is_empty():
			var v=m.lookup(m.rules.visitors,c.visitor);text(body,v.name+"\n"+v.story)
			for entry in [["免费打招呼","hello"],["赠送1份"+v.gift_material,"gift"],["请它下次再来","later"]]:
				choice(body,entry[0],func():
					if g.visitor_interact(entry[1]):app.commit("访客记录已保存","visitor_note");camp_menu()
					else:app.notify("指定材料不足"))
		else:text(body,"访客每120有效在线秒来一次；没有期限，不会偷菜。")
		for v in m.rules.visitors:
			if v.id in c.visitor_seen:text(body,v.name+"\n"+v.story+("\n"+v.reply if v.id in c.visitor_gifted else ""),14)
	elif camp_tab=="照料":
		text(body,c.auto_status+"\n六位伙伴照料效率相同。可见在线才推进，最小化、休眠和退出均暂停。")
		choice(body,"托管："+("开启" if c.auto_care else "关闭"),func():c.auto_care=not c.auto_care;app.commit("托管设置已保存");camp_menu(),"s4_auto_care")
		choice(body,"跟随当前心愿",func():c.auto_mode="wish";app.commit("已跟随心愿");camp_menu())
		for id in m.state.profile.crops:choice(body,"固定种植"+m.crop_name(id)+" · %d秒" % m.crop(id).desktop_seconds,func():c.auto_mode="fixed";c.auto_seed=id;app.commit("种子已选好");camp_menu())
		choice(body,"重看三步引导",guide)

func decor(slot: String) -> void:
	var m=app.model;var body=page("摆件槽 "+slot)
	choice(body,"清空",func():m.set_decor(slot,"");app.commit("已清空");camp_menu())
	for id in m.state.profile.decor:choice(body,id,func():m.set_decor(slot,id);app.commit("摆件已搬到"+slot);camp_menu(),id)

func story(w: Dictionary) -> void:
	var body=page(w.title);text(body,w.story)
	if w.reward_kind=="photo":
		var image=TextureRect.new();image.texture=app.art.texture(w.reward_alias);image.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;image.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED;image.custom_minimum_size=Vector2(360,220);body.add_child(image)
	else:choice(body,"已收藏",func():camp_menu(),w.reward_alias)

func guide() -> void:
	var body=page("小院生活 · 三步就好")
	text(body,"1 · 在营地选一条伙伴心愿，看看需要什么菜、哪次互动和收藏奖励。\n\n2 · 点田地选种子，或在照料页明确开启托管；只在桌边可见时生长。\n\n3 · 材料和一次互动齐全后，回营地点击领取。没有期限，可以随时休息。")
	app.model.state.camp.guide_seen=true;choice(body,"去选心愿 / 跳过引导",func():camp_tab="心愿";camp_menu())
