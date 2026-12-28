extends PanelContainer
## Generated M13 runtime projection; source of truth: tests/m9_guard_card.gd
## M9-only battlefield journal. A card belongs to one living instance and one
## battle/phase. A successful payment closes it; buying the next tier requires
## another intentional right-click. The M67 board owns all outside input.
const Display=preload("res://scripts/garden_guard/m13/generated/core/m9_guard_card_data.gd")
const Kit=preload("res://scripts/garden_guard/s5_ui_kit.gd")
const Fence=preload("res://scripts/garden_guard/m13/generated/core/rework_ui_tier_fence.gd")
const INK=Color("493a2a")
const SOFT=Color("76624c")
const GREEN=Color("3f6340")
const GOLD=Color("865518")

# Inactive buttons forward hover to their full-size owner. The owner stops
# clicks so the disabled quote never reaches the battlefield beneath it.
static func price_chip(owner:Control,value:String)->Control:
	var panel:=PanelContainer.new()
	var paper:=Kit.paper(Color("fff9ec"),Color("b79a72"),6,1,2)
	paper.content_margin_left=8;paper.content_margin_right=8
	paper.content_margin_top=3;paper.content_margin_bottom=3
	panel.add_theme_stylebox_override("panel",paper)
	var text:=Label.new();text.name="M10PriceLabel";text.text=value
	text.add_theme_font_override("font",owner.get_theme_font("font"))
	text.add_theme_font_size_override("font_size",14)
	text.add_theme_color_override("font_color",INK)
	text.mouse_filter=Control.MOUSE_FILTER_IGNORE
	panel.mouse_filter=Control.MOUSE_FILTER_IGNORE
	panel.add_child(text)
	return panel

class PriceAction extends Button:
	var price_view:Callable
	func _make_custom_tooltip(value:String)->Object:
		return price_view.call(self,value)

class PriceHover extends MarginContainer:
	var price_view:Callable
	func _make_custom_tooltip(value:String)->Object:
		return price_view.call(self,value)

var app
var menu
var v
var m
var battle:Dictionary
var guard:Dictionary
var phase:String
var stage:int
var rid:String
var large:bool
var quotation:Array=[]
var recall_armed:=false
var recall_until:=0
var busy:=false
var columns:Array=[]
var pay:Button
var price_hover:MarginContainer
var m10:=false
var withdraw:Button
var quote_label:Label
var note:Label
var last_food:=-1
var last_stats:Array=[]
var last_tick:=-1
var prep_stats_key:Array=[]

func build(controller,g:Dictionary)->void:
	menu=controller;app=menu.app;m=app.model;v=app.main_view;guard=g;battle=m.state.battle
	v.close_guard_tip()
	name="GuardTip";z_index=32;mouse_filter=Control.MOUSE_FILTER_STOP
	set_meta("m2_guard_id",int(g.id));set_meta("m9_card",true)
	stage=m.tier(g.id);rid=m.route_for(g.id);phase=battle.phase;large=m.state.settings.large_text
	m10=m.has_method("m10_active") and m.m10_active()
	custom_minimum_size.x=384 if large else 342
	var paper:=Kit.paper(Color("fffaef"),Color("b69c77"),10,1,4)
	paper.content_margin_left=11;paper.content_margin_right=11
	paper.content_margin_top=8;paper.content_margin_bottom=8
	add_theme_stylebox_override("panel",paper)
	var box:=VBoxContainer.new()
	box.mouse_filter=Control.MOUSE_FILTER_PASS
	box.add_theme_constant_override("separation",4);add_child(box)
	v.board.add_child(self);v.guard_tip=self
	var route:Dictionary=m.route_info(rid) if not rid.is_empty() else {}
	build_header(box,route)
	build_columns(box)
	var effect:=Display.skill(m,g,route,stage)
	var current:=caption(box,"当前  "+effect,13,INK,"CurrentEffect")
	current.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	current.tooltip_text=str(route.get("base",effect))+("\n"+str(route.up) if stage>=1 and not route.is_empty() else "")+("\n"+str(route.up2) if stage>=2 and not route.is_empty() else "")
	if not route.is_empty() and stage<2:
		var next:=str(route.up if stage==0 else route.up2)
		var inset:=PanelContainer.new()
		var fill:=Kit.paper(Color("eef3e5") if stage==0 else Color("fbefd5"),Color("c2d2b1") if stage==0 else Color("dcc69b"),6,1)
		fill.content_margin_left=7;fill.content_margin_right=7;fill.content_margin_top=3;fill.content_margin_bottom=3
		inset.add_theme_stylebox_override("panel",fill);box.add_child(inset)
		var labels:=VBoxContainer.new();labels.add_theme_constant_override("separation",1);inset.add_child(labels)
		quote_label=caption(labels,Display.gains(m,g,stage),14,GREEN if stage==0 else GOLD,"EvolutionQuote")
		quote_label.visible=not quote_label.text.is_empty()
		var extra:=caption(labels,(("进化  " if stage==0 else "超级进化  ") if m.has_method("m11_active") and m.m11_active() else ("一进  " if stage==0 else "二进  "))+next,13,INK,"NextEffect")
		extra.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;extra.tooltip_text=next
	if phase=="prep":
		var row:=HBoxContainer.new();row.add_theme_constant_override("separation",8);box.add_child(row)
		if not route.is_empty() and stage<2:
			if m10:
				var owner:=PriceHover.new();owner.price_view=price_chip
				owner.name="M10PriceHover";owner.size_flags_horizontal=Control.SIZE_EXPAND_FILL;owner.size_flags_stretch_ratio=1.48
				owner.mouse_filter=Control.MOUSE_FILTER_STOP;owner.set_meta(&"journal_tooltip",true)
				owner.tooltip_text="%d粮"%m.PRICE;row.add_child(owner);price_hover=owner
				var action:=PriceAction.new();action.price_view=price_chip
				action.size_flags_horizontal=Control.SIZE_EXPAND_FILL
				action.set_meta(&"journal_tooltip",true);owner.add_child(action)
				action.pressed.connect(purchase);pay=action
			else:pay=menu.menu_button(row,"",purchase)
			pay.name="Train";pay.custom_minimum_size.y=30;pay.size_flags_stretch_ratio=1.48
			style_action(pay,stage==1)
			var next_form:="%s:%d"%[rid,stage+1]
			if m.has_method("m12_active") and m.m12_active() and load("res://tests/m12_form_view.gd").is_v2_key(next_form):
				pay.icon=load("res://tests/m12_form_view.gd").approved_portrait(next_form)
				pay.add_theme_constant_override("icon_max_width",24)
				pay.set_meta("m12_preview_form",next_form)
		elif stage>=2:
			var done:=caption(row,"✓  已超级进化" if m10 else "✓  已完成二次进化",15,GOLD,"EvolutionComplete")
			done.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		else:
			var wait:=caption(row,"尚未获得进化方向",13,SOFT,"NoRoute")
			wait.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		withdraw=menu.menu_button(row,"撤回 +%d粮"%m.recall_refund(g),recall)
		withdraw.name="Recall";withdraw.custom_minimum_size.y=30
		withdraw.add_theme_font_size_override("font_size",14+(1 if large else 0))
		withdraw.tooltip_text="再点一次才撤回；招募返 %d 粮，已付的进化粮不返还。"%m.recall_refund(g)
	note=caption(box,"",13,Color("974a35"),"CardReason");note.hide()
	v.guard_tip_update=refresh
	refresh()

func caption(parent:Control,value:String,px:int,tint:Color,id:String="")->Label:
	var l:=Label.new();l.text=value;l.add_theme_font_size_override("font_size",px+(2 if large else 0))
	l.add_theme_color_override("font_color",tint)
	l.mouse_filter=Control.MOUSE_FILTER_PASS
	if not id.is_empty():l.name=id
	parent.add_child(l)
	return l

func build_header(box:VBoxContainer,route:Dictionary)->void:
	var head:=HBoxContainer.new();head.add_theme_constant_override("separation",7);box.add_child(head)
	var pic:=TextureRect.new();pic.name="GuardPortrait";pic.texture=Display.portrait(app,guard,rid,stage)
	pic.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;pic.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.custom_minimum_size=Vector2(42,42);pic.mouse_filter=Control.MOUSE_FILTER_IGNORE;head.add_child(pic)
	var identity:=VBoxContainer.new();identity.size_flags_horizontal=Control.SIZE_EXPAND_FILL;identity.add_theme_constant_override("separation",0);head.add_child(identity)
	var title:=caption(identity,str(m.definition(guard.actor).name),19,INK,"GuardianName")
	title.add_theme_font_override("font",Kit.font(title.get_theme_font("font"),.5))
	var role:=str(Display.ROLE.get(guard.actor,""))
	if rid=="deepseek_pool":role="控场"
	var direction:=str(route.get("name",""))
	caption(identity,role+("  /  "+direction if not direction.is_empty() else ""),13,SOFT,"RouteName")
	var chip:=caption(head,(["初始形态","已进化","超级进化"] if m.has_method("m11_active") and m.m11_active() else ["基础","已进化","超级进化"] if m10 else ["基础","一进","二进 · 已成型"])[stage],13,GOLD if stage>=2 else GREEN,"EvolutionStage")
	chip.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	chip.add_theme_stylebox_override("normal",Kit.pill(Color("f5e5bf") if stage>=2 else Color("e3ebd4")))

func build_columns(box:VBoxContainer)->void:
	var tray:=PanelContainer.new();box.add_child(tray)
	var skin:=Kit.borderless(Color("f2ebdc"),6);skin.content_margin_left=6;skin.content_margin_right=6;skin.content_margin_top=3;skin.content_margin_bottom=3
	tray.add_theme_stylebox_override("panel",skin)
	var strip:=HBoxContainer.new();strip.add_theme_constant_override("separation",3);tray.add_child(strip)
	for i in 4:
		if i>0:
			var sep:=VSeparator.new();sep.mouse_filter=Control.MOUSE_FILTER_IGNORE;sep.modulate=Color("d4c7aa");strip.add_child(sep)
		var col:=VBoxContainer.new();col.add_theme_constant_override("separation",0);col.size_flags_horizontal=Control.SIZE_EXPAND_FILL;strip.add_child(col)
		var k:=caption(col,"",12,SOFT);var n:=caption(col,"",15,INK,"Stat%d"%i)
		k.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;n.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		columns.append([k,n])

func style_action(btn:Button,amber:bool)->void:
	btn.theme_type_variation=&"JournalPrimaryAction"
	btn.add_theme_font_size_override("font_size",15+(2 if large else 0))
	for state in ["normal","hover","pressed","disabled"]:
		var c:=Color("cce0ad") if not amber else Color("f3d59f")
		if state=="hover":c=c.lightened(.12 if not m10 else .19)
		if state=="pressed":c=c.darkened(.08 if not m10 else .11)
		if state=="disabled":c=Color("ede6d8")
		var edge:=Color("a48764") if amber else Color("8d9d74")
		if m10 and state=="hover":edge=Color("b58b40") if amber else Color("688c4e")
		var panel:=Kit.paper(c,edge,7,1)
		panel.content_margin_left=8;panel.content_margin_right=8
		btn.add_theme_stylebox_override(state,panel)
	for s in ["font_color","font_hover_color","font_pressed_color","font_focus_color"]:btn.add_theme_color_override(s,GOLD if amber else GREEN)
	btn.add_theme_color_override("font_disabled_color",Color("866b57"))

func refresh()->void:
	if v.guard_tip!=self:return
	if not is_same(battle,m.state.battle) or battle.phase!=phase or app.modal_open or not v.is_visible_in_tree() or guard.hp<=0 or guard not in battle.guardians:
		v.close_guard_tip();return
	if busy:return # A committed purchase may synchronously refresh the view before its UI receipt.
	if m.tier(guard.id)!=stage or m.route_for(guard.id)!=rid:
		menu.guardian(guard);return
	var prep_key:Array=[guard.hp,guard.get("shield",0),guard.pad,battle.food,battle.upgrades.size(),m._revision] if phase=="prep" else []
	if last_tick!=int(battle.tick) or last_stats.is_empty() or prep_key!=prep_stats_key:
		prep_stats_key=prep_key
		var info:=Display.values(m,guard,rid)
		if info!=last_stats:
			for i in columns.size():
				columns[i][0].text=info[i][0];columns[i][1].text=info[i][1]
				columns[i][0].tooltip_text=info[i][2];columns[i][1].tooltip_text=info[i][2]
			last_stats=info
		last_tick=int(battle.tick)
	if is_instance_valid(pay) and (battle.food!=last_food or quotation.is_empty()):
		quotation=m.quote(guard.id);last_food=battle.food
		var missing:=maxi(0,int(m.PRICE)-int(battle.food))
		pay.disabled=busy or missing>0 or quotation.is_empty()
		if m10:
			pay.text="进化" if stage==0 else "超级进化"
			pay.tooltip_text="%d粮"%m.PRICE
			pay.mouse_filter=Control.MOUSE_FILTER_IGNORE if pay.disabled else Control.MOUSE_FILTER_STOP
			pay.mouse_default_cursor_shape=Control.CURSOR_ARROW if pay.disabled else Control.CURSOR_POINTING_HAND
			pay.accessibility_description="%d粮"%m.PRICE
			if pay.disabled:pay.release_focus()
		else:
			pay.text="还差 %d 粮"%missing if missing else ("%d粮进化"%m.PRICE if stage==0 else "%d粮二次进化"%m.PRICE)
			pay.tooltip_text="还差 %d 粮，暂不能进化。"%missing if missing else ("只进化这位守卫。花费后剩 %d 粮。"%maxi(0,int(battle.food)-int(m.PRICE)))
	if recall_armed and Time.get_ticks_msec()>recall_until:disarm()
	var sz:=get_combined_minimum_size()
	if not size.is_equal_approx(sz):size=sz
	v.m2_get_hud().fit_card(v,guard,self)

func disarm()->void:
	recall_armed=false
	if is_instance_valid(withdraw):withdraw.text="撤回 +%d粮"%m.recall_refund(guard)

func recall()->void:
	if busy or v.guard_tip!=self or phase!="prep" or not is_same(battle,m.state.battle) or battle.phase!=phase:return
	if not recall_armed:
		recall_armed=true;recall_until=Time.get_ticks_msec()+2500;withdraw.text="确认撤回？";return
	disarm()
	if m.recall(guard.id):
		if app.guide_enabled("main"):app.guide_mark("recall")
		v.close_guard_tip();v.cancel_drag();app.commit("已撤回守卫")

func purchase()->void:
	if busy or not is_instance_valid(pay) or pay.disabled or v.guard_tip!=self or not pay.is_visible_in_tree():return
	if not is_same(battle,m.state.battle) or battle.phase!="prep":return
	disarm()
	if not app.preview and (app.save_failure or app.store.blocked or m.terminal_payment_pending):
		note.text="当前存储不可用，未花费备粮。";note.show();return
	var evolve=load("res://scripts/garden_guard/m13/generated/core/m9_evolution_fx.gd")
	var before:Dictionary=evolve.capture(app,guard)
	if before.is_empty():
		note.text="无法读取当前形态，未消耗粮。";note.show();return
	busy=true;pay.disabled=true;pay.release_focus()
	if not m.train(quotation):
		busy=false;quotation=[];last_food=-1
		note.text="备粮或守卫状态已变化，请按新报价再试。";note.show();refresh();return
	var hit:=Rect2(pay.get_global_transform_with_canvas()*Vector2.ZERO,Vector2.ZERO)
	hit=hit.expand(pay.get_global_transform_with_canvas()*pay.size).grow(8.)
	var fence:=Fence.new();fence.prior_button=hit;app.add_child(fence)
	if not app.commit("","order"):
		if is_instance_valid(withdraw):withdraw.disabled=true
		note.text="本次已扣粮，但未完成保存。请勿重复支付。";note.show();return
	v.close_guard_tip();evolve.present(app,guard.id,before)

