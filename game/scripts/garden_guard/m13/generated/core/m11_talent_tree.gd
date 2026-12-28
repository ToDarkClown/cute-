extends "res://scripts/garden_guard/m13/generated/core/m8_talent_tree.gd"
## Generated M13 runtime projection; source of truth: tests/m11_talent_tree.gd
## Opt-in talent-tree scene. A recommendation is not an award, and dismissing
## advice is not a purchase. The only debit is the existing tree purchase().
const SkillPolicy=preload("res://scripts/garden_guard/m13/generated/core/m11_skill_rules.gd")
const DISMISS:="m11.talent.help.dismissed"
const BOUGHT:="m11.talent.help.purchased"
var lesson_offer:Dictionary={}
var coach:HBoxContainer
var words:Label
var ok:Button
var ring:Panel
var completed:=false

func setup(controller:Node, initial:String="", preview_only:=false)->void:
	super.setup(controller,initial,preview_only)
	if preview_only or not controller.model.has_method("m11_active") or not controller.model.m11_active():return
	var b:Dictionary=controller.model.state.battle
	if b.level!="G003" or b.phase!="prep" or b.level in controller.model.state.profile.cleared:return
	if not controller.guide_enabled("main") or not controller.guide_enabled("growth"):return
	if controller.model.read_lessons.has(DISMISS) or controller.model.read_lessons.has(BOUGHT):return
	lesson_offer=SkillPolicy.talent_recommendation(controller.model)
	if lesson_offer.is_empty():return
	coach=HBoxContainer.new()
	coach.name="M11TalentCoach"
	add_child(coach)
	coach.add_theme_constant_override("separation",8)
	words=Label.new()
	words.name="M11TalentInstruction"
	words.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	words.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	words.add_theme_color_override("font_color",Kit.INK)
	words.mouse_filter=Control.MOUSE_FILTER_IGNORE
	coach.add_child(words)
	ok=controller.s4_menu.menu_button(coach,"知道了",dismiss_coach)
	ok.name="M11TalentAcknowledge"
	ok.size_flags_horizontal=Control.SIZE_SHRINK_END
	ok.custom_minimum_size.x=76
	if load("res://scripts/garden_guard/m13/generated/core/m12_theme.gd").on(controller.model):
		# Hold the acknowledgement intact even at the narrower viewport and
		# larger font; the instructional label is the element allowed to wrap.
		ok.autowrap_mode=TextServer.AUTOWRAP_OFF
		ok.text_overrun_behavior=TextServer.OVERRUN_NO_TRIMMING
		var font_px:int=ok.get_theme_font_size("font_size")
		var text_width:float=ok.get_theme_font("font").get_string_size(ok.text,HORIZONTAL_ALIGNMENT_LEFT,-1,font_px).x
		var padding:float=ok.get_theme_stylebox("normal").get_minimum_size().x
		ok.custom_minimum_size.x=maxf(96.0,ceilf(text_width+padding+8.0))
	var target:Button=buttons[lesson_offer.id]
	ring=Panel.new()
	ring.name="M11TalentTargetRing"
	ring.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var ink:=StyleBoxFlat.new()
	ink.bg_color=Color.TRANSPARENT
	ink.border_color=Color("439258")
	ink.set_border_width_all(4);ink.set_corner_radius_all(21)
	ink.shadow_color=Color("ffedacc9");ink.shadow_size=6
	ring.add_theme_stylebox_override("panel",ink)
	target.add_child(ring)
	ring.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ring.offset_left=-7;ring.offset_right=7;ring.offset_top=-7;ring.offset_bottom=7
	if lesson_offer.affordable:
		words.text="双击绿框里的「%s」：%d金币（现有%d）。%s" % [lesson_offer.label,lesson_offer.cost,lesson_offer.coins,lesson_offer.gain]
	else:
		words.text="「%s」需要%d金币，现有%d。可以先关闭天赋树，继续守护。" % [lesson_offer.label,lesson_offer.cost,lesson_offer.coins]
	focus_node.call_deferred(str(lesson_offer.id))
	if is_instance_valid(controller.field_guide):controller.field_guide.clear()

func explain_open_talent()->void:
	if lesson_offer.is_empty():super.explain_open_talent()

func update_selection()->void:
	super.update_selection()
	if inspected=="commands" and app!=null and app.model.has_method("m11_active") and app.model.m11_active() and is_instance_valid(tip):
		var offer:Dictionary=app.model.growth_offer("commands")
		if offer.active:tip.total.text=SkillPolicy.COMMANDS_TEXT
		if not offer.maxed:
			tip.future.text=SkillPolicy.COMMANDS_TEXT
			tip.effect.text=SkillPolicy.COMMANDS_TEXT

func purchase(id:String)->void:
	var offer_before:Dictionary=app.model.growth_offer(id)
	var coins_before:int=app.model.state.profile.coins
	super.purchase(id)
	if not is_instance_valid(coach) or not coach.visible or lesson_offer.is_empty() or completed:return
	var after:Dictionary=app.model.growth_offer(id)
	if not offer_before.get("ready",false) or int(after.get("rank",0))!=int(offer_before.rank)+1:return
	if coins_before-int(app.model.state.profile.coins)!=int(offer_before.price):return
	completed=true
	app.model.read_lessons[BOUGHT]=true
	if is_instance_valid(ring):ring.hide()
	words.text="学会了「%s」：%s  花费%d金币。关闭天赋树，回到战场吧。" % [Growth.items()[id].name,offer_before.next.text,offer_before.price]
	ok.grab_focus()
	if app.campaign_host!=null:app.campaign_host.save_checkpoint()

func dismiss_coach()->void:
	if completed:
		app.close_modal()
		return
	app.model.read_lessons[DISMISS]=true
	if app.campaign_host!=null:app.campaign_host.save_checkpoint()
	if is_instance_valid(coach):coach.hide()
	if is_instance_valid(ring):ring.hide()

