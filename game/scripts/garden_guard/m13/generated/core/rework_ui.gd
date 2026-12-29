extends Node
## Generated M13 runtime projection; source of truth: tests/rework_ui.gd
## Installation is explicit and confined to the test launcher; there is no autoload.
const ReworkMenu=preload("res://scripts/garden_guard/m13/generated/core/rework_ui_menu.gd")
const Marks=preload("res://scripts/garden_guard/m13/generated/core/rework_ui_marks.gd")
const Hunt=preload("res://scripts/garden_guard/m13/generated/core/rework_ui_hunt.gd")

var app
var current_board
var current_model
var current_run:=""
var marks
var guardian_fx
var growth_stream:Dictionary={}
var hunt
var last_cards:=""
var original_menu
var experimental_menu
var result_modal
var result_line

static func install(game):
	if game==null or "--test-user" not in OS.get_cmdline_user_args():return null
	if not game.model.has_method("route_info"):return null
	var existing=game.get_node_or_null("ReworkPresentation")
	if existing:return existing
	var node=load("res://scripts/garden_guard/m13/generated/core/rework_ui.gd").new()
	node.name="ReworkPresentation"
	node.app=game
	node.original_menu=game.s4_menu
	node.experimental_menu=ReworkMenu.new(game)
	game.add_child(node)
	node.sync()
	return node

func clear_board():
	if is_instance_valid(app.main_view) and is_instance_valid(guardian_fx):
		app.main_view.trial_guard_fx=Callable()
		app.main_view.trial_guard_legacy=Callable()
		app.main_view.trial_guard_reset=Callable()
	for layer in [marks,hunt,guardian_fx]:
		if is_instance_valid(layer):
			layer.hide()
			layer.set_process(false)
			layer.queue_free()
	if is_instance_valid(app.main_view) and is_instance_valid(hunt) and app.main_view.trial_click==Callable(hunt,"pick"):
		app.main_view.trial_click=Callable()
	marks=null;hunt=null;guardian_fx=null;current_board=null;current_model=null;current_run="";last_cards=""

func _process(_delta):
	if not is_instance_valid(app) or not is_instance_valid(app.main_view):return
	sync()

func sync():
	if not is_instance_valid(app.main_view):return
	var m=app.model
	var b:Dictionary=m.state.battle
	var on=m.has_method("route_info") and m.active() and not b.is_empty()
	if not on:
		if current_model!=null:clear_board()
		if app.s4_menu==experimental_menu:app.s4_menu=original_menu
		return
	var board=app.main_view.board
	if not is_instance_valid(board):return
	if app.s4_menu!=experimental_menu:app.s4_menu=experimental_menu
	if current_board!=board or current_model!=m or current_run!=str(b.id):
		if current_model!=m or current_run!=str(b.id):
			var timeline:Array=m.route_events
			growth_stream={"seq":int(timeline[-1].seq) if not timeline.is_empty() else -1}
		clear_board()
		current_board=board;current_model=m;current_run=str(b.id)
		marks=Marks.new();marks.app=app;marks.growth_cursor=growth_stream;board.add_child(marks)
		var primary_ink:bool=("t10_fx" in m and m.t10_fx)
		var chest_ink:bool=("t10_r2_hunt" in m and m.get("t10_r2_hunt"))
		if primary_ink or chest_ink:
			guardian_fx=load("res://scripts/garden_guard/m13/generated/core/rework_t10_fx.gd").new()
			guardian_fx.app=app;guardian_fx.chips_only=not primary_ink;board.add_child(guardian_fx)
			if primary_ink:
				app.main_view.trial_guard_fx=Callable(guardian_fx,"ingest")
				app.main_view.trial_guard_legacy=Callable(guardian_fx,"own_legacy")
			app.main_view.trial_guard_reset=Callable(guardian_fx,"reset_view")
		if m.hunt_active() and not m.points.is_empty():
			if app.main_view.has_method("m3c_enabled") and app.main_view.m3c_enabled():
				hunt=load("res://scripts/garden_guard/m13/generated/core/m3c_hunt_ink.gd").new()
			else:
				hunt=load("res://scripts/garden_guard/m13/generated/core/m1_g134_hunt_ink.gd").new() if m.has_method("m1_active") and m.m1_active() else Hunt.new()
			hunt.app=app;board.add_child(hunt)
			if chest_ink and is_instance_valid(guardian_fx):guardian_fx.chest_contact.connect(hunt.settled_contact)
	var stamp:=str([str(b.id),m.selected_cards.size(),m.chosen_routes.size(),b.get("wave",0)])
	if last_cards!=stamp:
		last_cards=stamp
		# The formal icon row caches form/upgrades/history; re-evaluate after an
		# out-of-band experimental pick without mutating the formal reward history.
		app.main_view.shown_route_form="__rework_refresh__"
		app.main_view.refresh_route_upgrades(b)
	if b.phase in ["defeat","victory"] and app.modal_open and is_instance_valid(app.content_body):
		show_outcome(b)

func show_outcome(b:Dictionary):
	# Search the result card once per modal generation (not while viewing other menus).
	if app.content_body==result_modal and is_instance_valid(result_line):return
	var parent=app.content_body.find_child("ResultSummary",true,false)
	if not parent:return
	result_modal=app.content_body
	result_line=parent.get_node_or_null("ReworkSummary")
	if is_instance_valid(result_line):return
	var m=app.model
	var names:=PackedStringArray()
	for k in m.chosen_routes:
		names.append(str(m.route_info(m.chosen_routes[k]).get("name","")))
	var trained:=0
	for g in b.guardians:
		if g.hp>0 and m.is_trained(g.id):trained+=1
	var note:String="本局未选方向" if names.is_empty() else "%s  ·  在场已进化 %d 位" % ["、".join(names),trained]
	if not names.is_empty() and "training_receipts" in m:
		note+="（本局进化 %d 次）" % m.training_receipts.size()
	var real_wallet:bool=m.has_method("m14_pending")
	if m.hunt_active() and not real_wallet:
		note+="\n寻宝   "+("本次新获 %d 模拟金币（不进正式钱包）" % int(m.paid) if b.phase=="victory" else "本局不计收益，重试可再寻宝")
		if b.phase=="victory" and m.has_method("session_coins"):note+=" · 试玩累计 %d" % int(m.session_coins())
	if b.has("outpost") and m.has_method("outpost_reward_status"):
		var ost:Dictionary=m.outpost_reward_status()
		var rew:int=int(ost.get("reward",0))
		if real_wallet:
			note+="\n前哨保护   "+preload("res://scripts/garden_guard/campaign_player_words.gd").outpost_result(b.phase=="victory",b.get("m14_reward_receipt",{}),ost)
		elif b.phase=="victory":
			if int(ost.get("settled_award",0))>0:
				note+="\n前哨保护   前哨存活，本次额外获得 +%d 模拟金币（隔离试玩预览，不进正式钱包）"%int(ost.settled_award)
			elif bool(ost.get("alive",false)) and bool(ost.get("claimed",false)):
				note+="\n前哨保护   前哨存活（本测试档已领过 +%d 模拟金币谢礼，不重复发放）"%rew
			elif bool(ost.get("alive",false)) and int(ost.get("award_now",0))>0:
				note+="\n前哨保护   前哨存活，可获 +%d 模拟金币（隔离试玩预览，不进正式钱包）"%int(ost.award_now)
			else:
				note+="\n前哨保护   前哨已退场，本局无额外前哨奖励（仍已守仓通关）"
		else:
			note+="\n前哨保护   本局未通关，不发放前哨奖励（+%d 模拟金币），重试可再试"%rew
	if m.has_method("m11_active") and m.m11_active():note=note.replace("在场已进化","存活且已进化").replace("试玩累计","隔离寻宝累计")
	result_line=app.s4_menu.text(parent,note,15)
	result_line.name="ReworkSummary"
	result_line.add_theme_color_override("font_color",Color("2f6855"))
	app.queue_modal_fit()
